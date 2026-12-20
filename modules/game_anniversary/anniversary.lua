-- Anniversary Calendar (Winter Update 2026): one reward a day, +1% XP for each reward claimed. The server sends the calendar in the
-- packet 0x5A and the client claims a day with 0x5E (see data/modules/scripts/anniversary_calendar of the Canary).

anniversaryController = Controller:new()

local OPCODE_CALENDAR = 0x5A
local OPCODE_CLAIM = 0x5E
local CLAIM_WINDOW = 2 * 86400 -- as in the server
local REQUIRED_DEFAULT = 30
local IMAGES = '/game_rewardwall/images/'

-- official reward types (enum table of client.exe 15.40)
local KIND = {
    BOUNTY_POINTS = 0, COSMETIC_TOKENS = 1, PREY_WILDCARDS = 2, PROFICIENCY_XP = 3, HUNTING_POINTS = 4, PRESENTS = 5,
    BONUS_LOOT = 6, BESTIARY_PROGRESS = 7, BOUNTY_TASK_XP = 8, TRANSCENDENCE = 9, ONSLAUGHT = 10, RUSE = 11,
    MOMENTUM = 12, AMPLIFICATION = 13
}
local UNIT_PERCENT = 37 -- '%': the unit character of the packet makes the amount a percentage
-- the official client has the titles of the days fixed (December 01 ...): the date is not in the packet
local START_YEAR, START_MONTH, START_DAY = 2026, 12, 1
-- official sheet rewardmonth/icons-reward-month.png (16 icons of 32x32); the reward type -> icon pairing is ASSUMED(15.40)
local ICON_SHEET = '/game_anniversary/images/icons-reward-month'
local ICON_INDEX = {
    [KIND.COSMETIC_TOKENS] = 1,
    [KIND.PROFICIENCY_XP] = 9,
    [KIND.HUNTING_POINTS] = 3,
    [KIND.TRANSCENDENCE] = 7,
    [KIND.PRESENTS] = 4,
    [KIND.PREY_WILDCARDS] = 0,
    [KIND.BOUNTY_POINTS] = 14,
    [KIND.BOUNTY_TASK_XP] = 2,
    [KIND.BONUS_LOOT] = 8,
    [KIND.BESTIARY_PROGRESS] = 12,
    [KIND.ONSLAUGHT] = 5,
    [KIND.RUSE] = 11,
    [KIND.MOMENTUM] = 10,
    [KIND.AMPLIFICATION] = 13
}
local ICON_COMBO = 15 -- day with more than one reward, ASSUMED(15.40)
local CHECKMARK = '/game_rewardwall/images/icon-checkmark'
local STATE = { LOCKED = 0, AVAILABLE = 1, CLAIMED = 2, EXPIRED = 3 }

local MONTHS = { 'January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October',
    'November', 'December' }

local window, calendarButton
local data -- { claims, required, days = { { rewards, state, day, month, seconds } }, receivedAt }
local cards = {}
local timerEvent

-- ---------------------------------------------------------------- state and texts

local function formatTime(seconds)
    seconds = math.max(0, math.floor(seconds))
    local hours = math.floor(seconds / 3600)
    local minutes = math.floor((seconds % 3600) / 60)
    return string.format('%dh %dmin', hours, minutes)
end

local function lastDayText()
    local count = data and #data.days or 0
    if count == 0 then
        return ''
    end
    local date = os.date('*t', os.time({ year = START_YEAR, month = START_MONTH, day = START_DAY + count - 1, hour = 12 }))
    return string.format('%s %d', tr(MONTHS[date.month] or ''), date.day)
end

-- the state and the remaining time of a day now, from what the server sent and the time that went by
local function currentState(day)
    local elapsed = g_clock.seconds() - data.receivedAt
    if not day.hasTimer then
        return day.state, 0
    end
    local remaining = day.seconds - elapsed
    if day.state == STATE.LOCKED then
        if remaining <= 0 then
            -- it unlocked after the packet: available for what is left of the claim window
            return STATE.AVAILABLE, CLAIM_WINDOW + remaining
        end
        return STATE.LOCKED, remaining
    elseif day.state == STATE.AVAILABLE then
        if remaining <= 0 then
            return STATE.EXPIRED, 0
        end
        return STATE.AVAILABLE, remaining
    end
    return day.state, 0
end

-- the amount and the text are two columns (the text wraps under itself, not under the amount)
local function rewardAmount(reward)
    if reward.unit == UNIT_PERCENT then
        -- the official client divides a percentage by 10.0 (FUN_140567270): 35 = 3.5%
        return string.format('+%s%%', tostring(reward.amount / 10))
    end
    return string.format('+%d x', reward.amount)
end
local TEXT_COLUMN, TEXT_GAP, TEXT_RIGHT = 52, 15, 278

local function drawCardState(card, day)
    local state, remaining = currentState(day)
    local claim = card.claim
    claim:setEnabled(state == STATE.AVAILABLE)
    claim:setText(state == STATE.CLAIMED and tr('Claimed') or tr('Claim'))
    claim:setIcon(state == STATE.CLAIMED and CHECKMARK or '')
    claim:setTextOffset({ x = state == STATE.CLAIMED and 10 or 0, y = 0 })
    -- the official client shows the countdown only on the next locked day and on the day that can be claimed
    local showTimer = day.hasTimer and (state == STATE.LOCKED or state == STATE.AVAILABLE)
    card.timer:setVisible(showTimer)
    card.stateText:setVisible(showTimer or state == STATE.EXPIRED)
    if state == STATE.LOCKED and not day.hasTimer then
        card.stateText:setText('')
    elseif state == STATE.LOCKED then
        card.stateText:setText(tr('Unlocks in:'))
        card.timer:setText(formatTime(remaining))
    elseif state == STATE.AVAILABLE then
        card.stateText:setText(tr('Available for:'))
        card.timer:setText(formatTime(remaining))
    elseif state == STATE.EXPIRED then
        card.stateText:setText(tr('Expired'))
    else
        card.stateText:setText('')
    end
    -- colours in anniversary.otui (AnniversaryTimer, AnniversaryOutline)
    card.timer:setOn(state == STATE.AVAILABLE)
    card.outline:setOn(state == STATE.AVAILABLE)
    card.outline:setChecked(state == STATE.CLAIMED)
    card.hoverOutline:setVisible(card.hovered == true)
end

-- rows of the official progress bar (measured on the 15.40 prints): grey track and green fill, 18 rows of 1 px
local function drawProgress()
    local claims = data.claims
    local required = math.max(1, data.required)
    window.content.counter:setText(tostring(claims))
    window.content.xp:setText(string.format('+%d%%', claims))
    window.content.bar:setValue(math.min(claims, required), 0, required)
    window.content.intro:setText(tr('Claim at least %d rewards by %s to become eligible for the Anniversary Mount.',
        required, lastDayText()) .. '\n' .. tr('Receive bonus XP gain rate for each day you claim a reward!'))
end

local function buildTicks()
    local bar = window.content.bar
    local required = math.max(1, data.required)
    for _, child in ipairs(window.content.ticks or {}) do
        child:destroy()
    end
    window.content.ticks = {}
    for step = 0, required, 5 do
        local x = math.floor(537 * step / required) -- 537 px between the first and the last mark, as in the official bar
        if step > 0 and step < required then
            -- a dark column and a light one beside it
            for offset, style in ipairs({ 'AnniversaryTickDark', 'AnniversaryTickLight' }) do
                local line = g_ui.createWidget(style, bar)
                line:setSize({ width = 1, height = bar:getHeight() - 1 })
                line:addAnchor(AnchorTop, 'parent', AnchorTop)
                line:addAnchor(AnchorLeft, 'parent', AnchorLeft)
                line:setMarginTop(1)
                line:setMarginLeft(x + offset - 1)
                line:setPhantom(true)
                table.insert(window.content.ticks, line)
            end
        end
        local label = g_ui.createWidget('TibiaText', window.content)
        label:setText(tostring(step))
        label:addAnchor(AnchorTop, bar:getId(), AnchorBottom)
        label:addAnchor(AnchorHorizontalCenter, bar:getId(), AnchorLeft)
        label:setTextAutoResize(true)
        label:setMarginTop(2)
        label:setMarginLeft(x - 1)
        table.insert(window.content.ticks, label)
    end
end

local function createCards()
    local list = window.content.area.list
    list:destroyChildren()
    cards = {}
    for index, day in ipairs(data.days) do
        local card = g_ui.createWidget('AnniversaryCard', list)
        local date = os.date('*t', os.time({ year = START_YEAR, month = START_MONTH, day = START_DAY + index - 1, hour = 12 }))
        card.title:setText(string.format('%s %02d', tr(MONTHS[date.month] or ''), date.day))
        local reward = day.rewards[1]
        if reward then
            local amount, text = rewardAmount(reward), trServer(reward.text)
            local index = ICON_INDEX[reward.kind]
            if #day.rewards > 1 then
                -- several rewards in one day (forge combo, last day): one line with all of them. ASSUMED(15.40):
                -- how the official card shows it
                local parts = {}
                for _, entry in ipairs(day.rewards) do
                    parts[#parts + 1] = rewardAmount(entry) .. ' ' .. trServer(entry.text)
                end
                amount, text, index = '', table.concat(parts, ', '), ICON_COMBO
                card:setTooltip(table.concat(parts, '\n'))
            end
            card.amount:setText(amount)
            local left = amount == '' and TEXT_COLUMN or TEXT_COLUMN + card.amount:getTextSize().width + TEXT_GAP
            card.text:setMarginLeft(left)
            card.text:setWidth(TEXT_RIGHT - left)
            card.text:setText(text)
            if index then
                card.icon:setImageSource(ICON_SHEET)
                card.icon:setImageClip({ x = index * 32, y = 0, width = 32, height = 32 })
                card.icon:setImageSize({ width = 32, height = 32 })
            end
            card.icon:setVisible(index ~= nil)
        end
        local dayIndex = index - 1
        card.claim.onClick = function()
            anniversaryController:claim(dayIndex)
        end
        card.title:setTextOffset({ x = 0, y = 0 })
        card.onHoverChange = function(widget, hovered)
            widget.hovered = hovered
            drawCardState(widget, data.days[index])
        end
        cards[index] = card
        drawCardState(card, day)
    end
end

local function refreshCards()
    for index, card in ipairs(cards) do
        drawCardState(card, data.days[index])
    end
end

local function tick()
    timerEvent = nil
    if not window or not window:isVisible() or not data then
        return
    end
    refreshCards()
    timerEvent = scheduleEvent(tick, 1000)
end

-- ---------------------------------------------------------------- window

local function showWindow()
    window:show()
    window:raise()
    window:focus()
    if calendarButton then
        calendarButton:setOn(true)
    end
    if timerEvent then
        removeEvent(timerEvent)
    end
    timerEvent = scheduleEvent(tick, 1000)
end

function anniversaryController:close()
    if window then
        window:hide()
    end
    if calendarButton then
        calendarButton:setOn(false)
    end
end

function anniversaryController:toggle()
    if not window or not data then
        return
    end
    if UIDialogStack.bringToFront(window) then
        return
    end
    if window:isVisible() then
        self:close()
    else
        refreshCards()
        showWindow()
    end
end

local confirmBox

-- official limit; a reward above it loses the wildcards that do not fit
local PREY_WILDCARD_LIMIT = 50
local KIND_PREY_WILDCARDS = 2

-- rewardmonth_claim_reward_text, rewardmonth_hint_text: +1% XP for each claimed day, until the server save of January 15
local MAX_EXPERIENCE_BONUS = 30

function getExperienceBonus()
    local date = os.date('*t')
    if not data or not (date.month == 12 or date.month == 1 and date.day < 15) then
        return 0
    end
    return math.min(MAX_EXPERIENCE_BONUS, data.claims)
end

-- how many wildcards of the reward would be lost
local function discardedWildcards(day)
    local amount = 0
    for _, reward in ipairs(day.rewards) do
        if reward.kind == KIND_PREY_WILDCARDS then
            amount = amount + reward.amount
        end
    end
    local player = g_game.getLocalPlayer()
    if amount <= 0 or not player then
        return 0
    end
    local owned = player:getResourceBalance(ResourceTypes.PREY_WILDCARDS) or 0
    return math.min(amount, math.max(0, owned + amount - PREY_WILDCARD_LIMIT))
end

local function sendClaim(dayIndex)
    local protocol = g_game.getProtocolGame()
    if not protocol then
        return
    end
    local msg = OutputMessage.create()
    msg:addU8(OPCODE_CLAIM)
    msg:addU8(dayIndex)
    protocol:send(msg)
end

-- Windows never overlap: the calendar leaves the screen while the question is open and comes back when it closes.
local function closeConfirm(keepHidden)
    if not confirmBox then
        return
    end
    confirmBox:destroy()
    confirmBox = nil
    if not keepHidden and window and data and g_game.isOnline() then
        showWindow()
    end
end

function anniversaryController:claim(dayIndex)
    local day = data and data.days[dayIndex + 1]
    local discarded = day and discardedWildcards(day) or 0
    if not day or not day.needsConfirmation and discarded == 0 then
        return sendClaim(dayIndex)
    end
    -- client.en.qm rewardmonth_confirmationdialog_*: the limit of Prey Wildcards, or the first bool of the day (a new
    -- temporary bonus replaces the one that is running)
    local caption = tr('Replace Active Bonus?')
    local text = tr('Claiming this reward will replace your currently active temporary bonus effect.')
    if discarded > 0 then
        caption = tr('Prey Wildcard Limit Reached')
        text = tr('Claiming this reward will exceed your Prey Wildcard limit. %d Prey Wildcard(s) from this reward will be discarded. Do you still want to claim it?', discarded)
    end
    closeConfirm(true)
    local function no()
        closeConfirm()
    end
    local function yes()
        closeConfirm()
        sendClaim(dayIndex)
    end
    anniversaryController:close()
    confirmBox = displayGeneralBox(caption, text,
        { { text = tr('Yes'), callback = yes }, { text = tr('No'), callback = no } }, yes, no)
end

-- ---------------------------------------------------------------- packet

-- 15.40 (client.exe): the amount is an s32; Lua only has getU32, so fold it back to signed
local function getS32(msg)
    local value = msg:getU32()
    if value >= 2147483648 then
        value = value - 4294967296
    end
    return value
end

local function readCalendar(msg)
    -- 15.40 (client.exe 140676940): open, isToday and hasTimer are bools read as != 0; needsConfirmation is read as
    -- == 1 (a byte 2 does not ask for confirmation)
    local result = { open = msg:getU8() ~= 0, claims = msg:getU8(), required = msg:getU8(), days = {}, receivedAt = g_clock.seconds() }
    for _ = 1, msg:getU8() do
        local day = { rewards = {} }
        for _ = 1, msg:getU8() do
            -- official 15.40 order: s32 amount, u8 unit character, string tooltip, u8 reward type (official numbers)
            local reward = { amount = getS32(msg), unit = msg:getU8(), text = msg:getString() }
            reward.kind = msg:getU8()
            table.insert(day.rewards, reward)
        end
        day.state = msg:getU8()
        day.needsConfirmation = msg:getU8() == 1
        day.isToday = msg:getU8() ~= 0
        day.hasTimer = msg:getU8() ~= 0
        day.seconds = day.hasTimer and msg:getU32() or 0
        table.insert(result.days, day)
    end
    return result
end

-- No control button: the official client only opens this window by itself at login.

local function onCalendarPacket(_, msg)
    data = readCalendar(msg)
    if modules.game_skills and modules.game_skills.refreshExperienceRate then
        modules.game_skills.refreshExperienceRate()
    end
    if not window then
        return true
    end
    drawProgress()
    buildTicks()
    createCards()
    if confirmBox then
        -- the question is on screen: the calendar comes back when it closes
        return true
    end
    if data.open and not window:isVisible() then
        showWindow()
    elseif window:isVisible() then
        showWindow()
    end
    return true
end

-- ---------------------------------------------------------------- lifecycle

function anniversaryController:onInit()
    anniversaryController:loadUI('anniversary')
    window = anniversaryController.ui
    if not window then
        g_logger.error('[game_anniversary] failed to load anniversary.otui')
        return
    end
    window:hide()
    ProtocolGame.unregisterOpcode(OPCODE_CALENDAR)
    ProtocolGame.registerOpcode(OPCODE_CALENDAR, onCalendarPacket)
end

function anniversaryController:onGameEnd()
    closeConfirm(true)
    data = nil
    cards = {}
    if window then
        window:hide()
        window.content.area.list:destroyChildren()
    end
    if calendarButton then
        calendarButton:destroy()
        calendarButton = nil
    end
    if timerEvent then
        removeEvent(timerEvent)
        timerEvent = nil
    end
end

function anniversaryController:onTerminate()
    ProtocolGame.unregisterOpcode(OPCODE_CALENDAR)
    if timerEvent then
        removeEvent(timerEvent)
        timerEvent = nil
    end
    if calendarButton then
        calendarButton:destroy()
        calendarButton = nil
    end
    window = nil
    cards = {}
end

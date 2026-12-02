-- Anniversary Calendar (Winter Update 2026): one reward a day, +1% XP for each reward claimed. The server sends the calendar in the
-- packet 0x5A and the client claims a day with 0x5E (see data/modules/scripts/anniversary_calendar of the Canary).

anniversaryController = Controller:new()

local OPCODE_CALENDAR = 0x5A
local OPCODE_CLAIM = 0x5E
local CLAIM_WINDOW = 2 * 86400 -- as in the server
local REQUIRED_DEFAULT = 30
local IMAGES = '/game_rewardwall/images/'

local KIND = { COSMETIC_TOKENS = 1, PROFICIENCY_XP = 2, HUNTING_POINTS = 3, TRANSCENDENCE = 4, PRESENTS = 5, PREY_WILDCARDS = 6 }
local PERCENT_KINDS = { [KIND.PROFICIENCY_XP] = true, [KIND.TRANSCENDENCE] = true }
local ICONS = {
    [KIND.COSMETIC_TOKENS] = '/images/icons/icon-cosmetic-token',
    [KIND.PROFICIENCY_XP] = '/game_proficiency/images/icon-masterylevel-1',
    [KIND.HUNTING_POINTS] = '/game_taskboard/assets/images/icon-huntingtaskshop',
    [KIND.TRANSCENDENCE] = '/game_proficiency/images/icon-masterylevel-4-gold',
    [KIND.PREY_WILDCARDS] = IMAGES .. 'icon-reward-wildcard'
}
local PRESENT_ITEM_ID = 3599 -- candy cane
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
    return string.format('%dh %02dmin', hours, minutes)
end

local function lastDayText()
    local days = data and data.days or {}
    local last = days[#days]
    if not last then
        return ''
    end
    return string.format('%s %d', tr(MONTHS[last.month] or ''), last.day)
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

local function rewardText(reward)
    if PERCENT_KINDS[reward.kind] then
        return string.format('+%d%%  %s', reward.amount, reward.text)
    end
    return string.format('+%d x  %s', reward.amount, reward.text)
end

local function drawCardState(card, day)
    local state, remaining = currentState(day)
    local claim = card.claim
    claim:setEnabled(state == STATE.AVAILABLE)
    claim:setText(state == STATE.CLAIMED and tr('Claimed') or tr('Claim'))
    card.timer:setVisible(state == STATE.LOCKED or state == STATE.AVAILABLE)
    card.stateText:setVisible(state ~= STATE.CLAIMED)
    if state == STATE.LOCKED then
        card.stateText:setText(tr('Unlocks in:'))
        card.timer:setText(formatTime(remaining))
        card.timer:setColor('#f4f4f4')
    elseif state == STATE.AVAILABLE then
        card.stateText:setText(tr('Available for:'))
        card.timer:setText(formatTime(remaining))
        card.timer:setColor('#4cd44c')
    elseif state == STATE.EXPIRED then
        card.stateText:setText(tr('Expired'))
    else
        card.stateText:setText('')
    end
    card:setBorderColor(state == STATE.AVAILABLE and '#f2e24a' or '#00000000')
    card:setBorderWidth(state == STATE.AVAILABLE and 1 or 0)
end

local function drawProgress()
    local claims = data.claims
    local required = math.max(1, data.required)
    window.content.counter:setText(tostring(claims))
    window.content.xp:setText(string.format('+%d%%', claims))
    local bar = window.content.bar
    local width = math.floor((bar:getWidth() - 2) * math.min(claims, required) / required)
    bar.fill:setWidth(width)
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
        local x = math.floor((bar:getWidth() - 2) * step / required)
        if step > 0 and step < required then
            local line = g_ui.createWidget('UIWidget', bar)
            line:setBackgroundColor('#0d0d0d')
            line:setSize({ width = 1, height = bar:getHeight() - 2 })
            line:addAnchor(AnchorTop, 'parent', AnchorTop)
            line:addAnchor(AnchorLeft, 'parent', AnchorLeft)
            line:setMarginTop(1)
            line:setMarginLeft(1 + x)
            line:setPhantom(true)
            table.insert(window.content.ticks, line)
        end
        local label = g_ui.createWidget('Label', window.content)
        label:setText(tostring(step))
        label:setFont('Verdana Bold-11px')
        label:setColor('#c0c0c0')
        label:addAnchor(AnchorTop, bar:getId(), AnchorBottom)
        label:addAnchor(AnchorLeft, bar:getId(), AnchorLeft)
        label:setMarginTop(2)
        label:setMarginLeft(x - 2)
        table.insert(window.content.ticks, label)
    end
end

local function createCards()
    local list = window.content.area.list
    list:destroyChildren()
    cards = {}
    for index, day in ipairs(data.days) do
        local card = g_ui.createWidget('AnniversaryCard', list)
        card.title:setText(string.format('%s %02d', tr(MONTHS[day.month] or ''), day.day))
        local reward = day.rewards[1]
        if reward then
            card.text:setText(rewardText(reward))
            if reward.kind == KIND.PRESENTS then
                card.item:setItemId(PRESENT_ITEM_ID)
                card.item:setVisible(true)
                card.icon:setVisible(false)
            else
                card.icon:setImageSource(ICONS[reward.kind] or '')
                card.icon:setImageSize({ width = 32, height = 32 })
                card.icon:setVisible(true)
                card.item:setVisible(false)
            end
        end
        local dayIndex = index - 1
        card.claim.onClick = function()
            anniversaryController:claim(dayIndex)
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
    if window:isVisible() then
        self:close()
    else
        refreshCards()
        showWindow()
    end
end

function anniversaryController:claim(dayIndex)
    local protocol = g_game.getProtocolGame()
    if not protocol then
        return
    end
    local msg = OutputMessage.create()
    msg:addU8(OPCODE_CLAIM)
    msg:addU8(dayIndex)
    protocol:send(msg)
end

-- ---------------------------------------------------------------- packet

local function readCalendar(msg)
    local result = { open = msg:getU8() == 1, claims = msg:getU8(), required = msg:getU8(), days = {}, receivedAt = g_clock.seconds() }
    for _ = 1, msg:getU8() do
        local day = { rewards = {} }
        for _ = 1, msg:getU8() do
            local reward = { amount = msg:getU32(), kind = msg:getU8(), text = msg:getString() }
            msg:getU8() -- reserved
            table.insert(day.rewards, reward)
        end
        day.state = msg:getU8()
        day.day = msg:getU8()
        day.month = msg:getU8()
        day.hasTimer = msg:getU8() == 1
        day.seconds = day.hasTimer and msg:getU32() or 0
        table.insert(result.days, day)
    end
    return result
end

local function ensureButton()
    if calendarButton or not modules.game_mainpanel then
        return
    end
    calendarButton = modules.game_mainpanel.addToggleButton('anniversaryButton', tr('Anniversary Calendar'),
        '/images/options/button_reward_wall', function()
            anniversaryController:toggle()
        end, false, 1007)
end

local function onCalendarPacket(_, msg)
    data = readCalendar(msg)
    if not window then
        return true
    end
    ensureButton()
    drawProgress()
    buildTicks()
    createCards()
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

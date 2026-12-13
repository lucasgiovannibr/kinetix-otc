-- Reward Wall (Daily Reward). The server sends the seven rewards (0xE4), the wall state (0xE2)
-- and the history (0xE5); one click claims the reward of the day.

rewardWallController = Controller:new()

local OPCODE_DAILY_REWARD = 228
local DAILY_REWARD_CYCLE = 86400
local MAX_STREAK_CHANCE = 7
local IMAGES = '/game_rewardwall/images/'

-- bundle types of the reward packet
local BUNDLE = {
    ITEM = 1,
    PREY_WILDCARDS = 2,
    XP_BOOST = 3,
    COSMETIC_TOKENS = 4
}

-- EDailyRewardState, byte after the day of 0xE2. What each one does to a claim: client.exe FUN_140486780
local DAY_WARNING = 1
local DAY_NOT_COLLECTABLE = 2

-- EDailyRewardStreakState of 0xE2 (numbers from the texts of client.exe FUN_140486930)
local STREAK = {
    COLLECTED = 0,
    EXPIRED = 1,
    RUNNING = 2,
    FROZEN = 3,
    NEVER_COLLECTED = 4
}

-- official fillSource of the bars, and the images over them
local BAR_ORANGE = '/images/bars/progressbar-orange-large'
local BAR_GREY = '/images/bars/horizontal_health_progressbar_grey_large'
local ICON_CHECK = IMAGES .. 'icon-checkmark'
local ICON_LOCK = '/images/icons/icon-lock-red'

local window, rewardButton, messageBox
-- day (or bar under it) with the mouse over it: the text beside the Premium button
local hoveredDay, hoveredState
-- the current day was drawn as locked
local drawnLocked
local days = {}
-- 15.40: Reward Streak Bonus table of 0xE4 (chance of double weapon proficiency XP by streak)
local streakBonuses = {}
local state = {}
local slots = {}
local timerEvent, claimTimeoutEvent
local claimPending = false
-- a wall asked by the client itself (Store purchase, countdown over) must not reopen a closed
-- window; the mark expires, so an answer that never comes does not swallow a later click
local REFRESH_WINDOW = 5000
local refreshUntil = 0
-- next reward time already asked for: the server keeps sending the same past time until its
-- next server save, or when the computer clock is ahead of the server
local requestedRewardTime = 0
local serverErrorConnected = false
-- 0xDE: a reward is waiting (kept apart from the wall state: it comes at login, before the button exists)
local rewardWaiting = false
local TEMPLE_TELEPORT_SCROLL = 25718
local MAX_JOKERS = 3

local function getPlayer()
    return g_game.getLocalPlayer()
end

local function isPremium()
    local player = getPlayer()
    return player ~= nil and player:isPremium()
end

local function getBalance(resource)
    local player = getPlayer()
    return player and player:getResourceBalance(resource) or 0
end

local function destroyMessageBox()
    if messageBox then
        messageBox:destroy()
        messageBox = nil
    end
end

local function requestRewardWall()
    g_game.sendOpenRewardWall()
end

-- asks for the wall again without bringing it back if the player closes it meanwhile
local function refreshRewardWall()
    refreshUntil = g_clock.millis() + REFRESH_WINDOW
    requestRewardWall()
end

-- ---------------------------------------------------------------- packets

-- 15.40 (official format): no redeem mode byte, always "click to redeem all"; types 1 item (u16 id, string, u8),
-- 2 Prey Wildcards (u8), 3 XP Boost (u16 minutes, u16 percent) and 4 Cosmetic Tokens (u8)
local function readRewardDay(msg)
    local day = {}
    for _ = 1, msg:getU8() do
        local bundle = { type = msg:getU8() }
        if bundle.type == BUNDLE.ITEM then
            bundle.itemId = msg:getU16()
            bundle.name = msg:getString()
            bundle.count = msg:getU8()
        elseif bundle.type == BUNDLE.XP_BOOST then
            bundle.minutes = msg:getU16()
            bundle.percent = msg:getU16()
        elseif bundle.type == BUNDLE.PREY_WILDCARDS or bundle.type == BUNDLE.COSMETIC_TOKENS then
            bundle.count = msg:getU8()
        else
            -- a type that is not known has an unknown size: the rest of the packet cannot be read
            g_logger.warning(string.format('[game_rewardwall] unknown reward type %d in 0xE4', bundle.type))
            return day, false
        end
        table.insert(day, bundle)
    end
    return day, true
end

-- defined with the drawing functions below
local redrawOpenWall

local function onDailyRewardPacket(_, msg)
    days = {}
    for index = 1, msg:getU8() do
        local free, freeOk = readRewardDay(msg)
        local premium, premiumOk = readRewardDay(msg)
        days[index] = { free = free, premium = premium }
        if not (freeOk and premiumOk) then
            redrawOpenWall()
            return true
        end
    end

    -- official client (TDailyRewardStorage): table of the Reward Streak Bonus, read as
    -- table[min(streak, n)], and the current reward streak (same value as the last u16 of 0xE2)
    streakBonuses = {}
    for index = 1, msg:getU8() do
        streakBonuses[index] = msg:getU32()
    end
    state.streak = msg:getU16()

    -- new rewards with the wall on screen (they come once at login, or when the server changes them)
    redrawOpenWall()
    return true
end

-- ---------------------------------------------------------------- texts

-- short times of the bars (client.exe FUN_140621850) and long ones of the texts (FUN_140621750)
local function formatTime(seconds, long)
    local hours = math.floor(seconds / 3600)
    local minutes = math.floor(seconds % 3600 / 60)
    local unit = long and 'min' or 'm'
    if hours == 0 then
        return string.format('%d%s', minutes, unit)
    end
    return string.format('%dh %d%s', hours, minutes, unit)
end

-- text of a running bar: nothing once the time is over
local function formatTimeLeft(seconds)
    if seconds < 0 then
        return ''
    end
    return seconds < 60 and '< 1 min' or formatTime(seconds)
end

local function secondsToReward()
    return state.nextRewardTime - os.time()
end

local function secondsToKeepStreak()
    return state.deadline - os.time()
end

-- official isDailyRewardLocked: only the time of the next reward counts (client.exe FUN_140488b70)
local function isLocked()
    return secondsToReward() > 0
end

local function jokerName(count)
    return count == 1 and tr('Daily Reward Joker') or tr('Daily Reward Jokers')
end

local function describeBundle(bundle)
    -- official texts (client.en.qm, keys rewardwall_daily_*)
    if bundle.type == BUNDLE.COSMETIC_TOKENS then
        return tr('%d Cosmetic Tokens', bundle.count)
    elseif bundle.type == BUNDLE.PREY_WILDCARDS then
        return bundle.count == 1 and tr('%dx Prey Wildcard', bundle.count) or tr('%dx Prey Wildcards', bundle.count)
    elseif bundle.type == BUNDLE.ITEM then
        if bundle.itemId == TEMPLE_TELEPORT_SCROLL and bundle.count == 1 then
            return tr('1 Temple Teleport Scroll')
        end
        return string.format('%dx %s', bundle.count, bundle.name)
    end
    return tr('%d minutes XP Boost %d%%', bundle.minutes, bundle.percent)
end

-- what a Premium account gets more of, or nil
local function premiumTeaser(free, premium)
    if not premium or free.type ~= premium.type then
        return nil
    end
    if free.type == BUNDLE.XP_BOOST then
        return free.percent < premium.percent and premium.percent .. '%' or nil
    end
    return free.type ~= BUNDLE.ITEM and free.count < premium.count and tostring(premium.count) or nil
end

-- client.exe FUN_140487b80 and FUN_140488c20: "You get:" and one line for each reward
local function getRewardText(index)
    local day = days[index]
    if not day then
        return ''
    end
    local premium = isPremium()
    local lines = { tr('You get:') }
    for position, bundle in ipairs(premium and day.premium or day.free) do
        local line = describeBundle(bundle)
        local teaser = not premium and premiumTeaser(bundle, day.premium[position])
        if teaser then
            line = line .. tr(' (with Premium: %s)', teaser)
        end
        table.insert(lines, '\149 ' .. line)
    end
    return table.concat(lines, '\n')
end

-- client.exe FUN_140487da0: text of the bar or button under a day
local function getDayStateText(index)
    if index < state.current then
        return tr('You have already collected this daily reward.\nThe daily rewards follow a specific cycle where each day you claim it, you get another reward. The cycle repeats after 7 claimed rewards. You will be able to claim this daily reward again as soon as you have reached this postion in the next cycle.')
    elseif index > state.current then
        return tr('This daily reward is still locked.\nFirst collect the previous daily rewards of this cycle.')
    elseif isLocked() then
        return tr('Come back in %s to claim your daily reward (after the next regular server save).',
            formatTime(secondsToReward()))
    end
    local lines = {
        tr('The daily reward can be claimed now.'),
        state.fromShrine and
            tr("Lucky you! You are collecting your daily reward at a reward shrine. So it's absolutely free!") or
            tr('If you claim this reward now, it will cost you one Instant Reward Access. Get your daily reward for free by visiting a reward shrine.')
    }
    local left = secondsToKeepStreak()
    if left >= 0 then
        table.insert(lines, tr('Hurry! Claim your daily reward at latest in %s (before the next regular server save) to raise your reward streak by one.',
            formatTime(left, true)))
    end
    return table.concat(lines, '\n')
end

-- client.exe FUN_140486930: help of the streak bar
local function getStreakStateText()
    if state.streakState == STREAK.COLLECTED then
        return tr('Congratulations! You claimed your daily reward in time. Come back after the next regular server save for more rewards.')
    elseif state.streakState == STREAK.EXPIRED then
        return tr('Oh no! You are too late! You did not claim your daily reward before server save. Your reward streak will be reset to 1 as you do not have at least %d %s to keep the streak going.',
            state.jokersNeeded, jokerName(state.jokersNeeded))
    elseif state.streakState == STREAK.FROZEN then
        return tr('Your reward streak is currently paused. It will continue as soon as you claim your daily reward. Remember to claim your rewards on a daily basis.')
    elseif state.streakState == STREAK.NEVER_COLLECTED then
        return tr('Welcome to the Reward Wall! Here you can collect your daily reward every day after regular server save. Go on and collect your very first daily reward right now.')
    end
    local left = secondsToKeepStreak()
    local text = tr('Hurry! Claim your daily reward at latest in %s (before the next regular server save) to raise your reward streak by one.',
        left > 60 and formatTime(left, true) or tr('less than one minute'))
    if state.jokersNeeded > 0 then
        text = text .. '\n' .. tr('To prevent a reset of your reward streak, %d %s will be used.', state.jokersNeeded,
            jokerName(state.jokersNeeded))
    end
    return text
end

-- ---------------------------------------------------------------- cards

local function getCardArt(bundle)
    if bundle.type == BUNDLE.COSMETIC_TOKENS then
        return 'icon-reward-cosmetic', 'x' .. bundle.count
    elseif bundle.type == BUNDLE.PREY_WILDCARDS then
        return 'icon-reward-wildcard', 'x' .. bundle.count
    elseif bundle.type == BUNDLE.ITEM then
        return 'icon-reward-temple-teleport', 'x' .. bundle.count
    end
    return 'icon-reward-xp-boost', bundle.percent .. '%'
end

-- QML: the text of the bar wins over the one of the day
local function updateInfo()
    window.daily.info:setText(hoveredState and getDayStateText(hoveredState) or
        hoveredDay and getRewardText(hoveredDay) or '')
end

local function claimReward()
    if claimPending then
        return
    end

    claimPending = true
    -- an answer that never comes must not block the wall forever
    claimTimeoutEvent = scheduleEvent(function()
        claimTimeoutEvent = nil
        claimPending = false
    end, 5000)

    g_game.requestGetRewardDaily(state.fromShrine and 0 or 1, {})
end

local function showInfoBox(title, text)
    destroyMessageBox()
    messageBox = displayGeneralBox(title, text, { { text = tr('Ok'), callback = destroyMessageBox } },
        destroyMessageBox, destroyMessageBox)
end

local function showConfirmBox(title, text, onConfirm)
    destroyMessageBox()
    messageBox = displayGeneralBox(title, text, {
        { text = tr('Ok'), callback = function()
            destroyMessageBox()
            onConfirm()
        end },
        { text = tr('Cancel'), callback = destroyMessageBox }
    }, nil, destroyMessageBox)
end

-- free at a shrine, one Instant Reward Access anywhere else (client.exe FUN_140488820 and FUN_1404895c0)
local function confirmClaim()
    if state.fromShrine then
        claimReward()
        return
    end

    -- official texts (client.en.qm, keys rewardwall_warning_* and rewardwall_confirm_instant_reward_access_*)
    local access = getBalance(ResourceTypes.DAILYREWARD_STREAK)
    local reminder = tr('Remember! You can always collect your daily reward for free by visiting a reward shrine!') .. '\n\n'
    if access < 1 then
        showInfoBox(tr('Warning: No Sufficient Instant Reward Access'),
            reminder .. tr('You do not have an Instant Reward Access.\n\nVisit the Store to buy more!'))
        return
    end
    showConfirmBox(tr('Confirmation of Using Instant Reward Access'), reminder .. (access == 1 and
        tr('Do you really want to claim your daily reward now using your last Instant Reward Access?\n\nVisit the Store to buy more!') or
        tr('You currently own %dx Instant Reward Access. Do you really want to use one to claim your daily reward now?', access)),
        claimReward)
end

local function onClickClaim()
    if isLocked() or claimPending then
        return
    end

    -- client.exe FUN_140486780: the server may ask for a confirmation or refuse, with its own message
    if state.dayState == DAY_NOT_COLLECTABLE then
        showInfoBox(tr('Reward Not Collectable'), state.message)
    elseif state.dayState == DAY_WARNING then
        showConfirmBox(tr('Warning'), state.message, confirmClaim)
    else
        confirmClaim()
    end
end

local function createSlots()
    local daily = window.daily
    local function add(style, id, top, left)
        local widget = g_ui.createWidget(style, daily)
        widget:setId(id)
        widget:addAnchor(AnchorTop, 'parent', AnchorTop)
        widget:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        widget:setMarginTop(top)
        widget:setMarginLeft(left)
        return widget
    end

    for index = 1, 7 do
        local left = 13 + (index - 1) * 71
        local card = add('RewardDaySlot', 'day' .. index, 22, left)
        local bar = add('RewardStateBar', 'state' .. index, 93, left)
        local claim = add('RewardClaimButton', 'claim' .. index, 93, left)
        local arrow = index < 7 and add('RewardDayArrow', 'arrow' .. index, 51, left + 66) or nil

        -- official: the amount is 1 px to the left in the button
        card.button.content.amount:setMarginRight(2)

        local function onHoverDay(_, hovered)
            if hovered then
                hoveredDay = index
            elseif hoveredDay == index then
                hoveredDay = nil
            end
            updateInfo()
        end
        local function onHoverState(_, hovered)
            if hovered then
                hoveredState = index
            elseif hoveredState == index then
                hoveredState = nil
            end
            updateInfo()
        end
        card.frame.onHoverChange = onHoverDay
        card.button.onHoverChange = onHoverDay
        bar.onHoverChange = onHoverState
        claim.onHoverChange = onHoverState
        card.button.onClick = onClickClaim
        claim.onClick = onClickClaim

        slots[index] = { card = card, bar = bar, claim = claim, arrow = arrow }
    end
end

-- ---------------------------------------------------------------- bars and countdown

-- fraction of the day (0 to 1), image of the fill, icon and text over it
local function setBar(bar, fraction, fill, icon, text)
    bar:setFillSource(fill)
    bar:setValue(math.max(0, math.min(fraction, 1)) * DAILY_REWARD_CYCLE, 0, DAILY_REWARD_CYCLE)
    bar.icon:setImageSource(icon or '')
    bar.time:setText(text or '')
end

local function drawDayBar(index)
    local bar = slots[index].bar
    if index < state.current then
        setBar(bar, 0, BAR_GREY, ICON_CHECK)
    elseif index > state.current then
        setBar(bar, 1, BAR_GREY, ICON_LOCK)
    else
        local left = secondsToReward()
        setBar(bar, left / DAILY_REWARD_CYCLE, BAR_ORANGE, nil, formatTimeLeft(left))
    end
end

local function drawStreakBar()
    local bar = window.bonus.claimState
    local streakState = state.streakState
    if streakState == STREAK.RUNNING then
        local left = secondsToKeepStreak()
        setBar(bar, left / DAILY_REWARD_CYCLE, BAR_ORANGE, nil, left < 60 and '< 1 min' or formatTimeLeft(left))
    elseif streakState == STREAK.EXPIRED then
        setBar(bar, 0, BAR_GREY, nil, tr('expired'))
    else
        setBar(bar, 1, BAR_GREY, streakState == STREAK.FROZEN and ICON_LOCK or ICON_CHECK)
    end
    window.bonus.claimInfo:setTooltip(getStreakStateText())
end

local function stopTimer()
    if timerEvent then
        removeEvent(timerEvent)
        timerEvent = nil
    end
end

-- defined with the drawing functions below
local drawCards

local function updateCountdowns()
    if not window or not window:isVisible() then
        return
    end

    -- the reward was just unlocked: the button takes the place of the bar
    if drawnLocked ~= isLocked() then
        drawCards()
    end
    if slots[state.current] then
        drawDayBar(state.current)
    end
    drawStreakBar()
    updateInfo()

    -- once per time: the answer may carry the same time, already past for this clock
    if state.nextRewardTime > 0 and not isLocked() and requestedRewardTime ~= state.nextRewardTime then
        requestedRewardTime = state.nextRewardTime
        refreshRewardWall()
    end
end

-- ---------------------------------------------------------------- drawing

local function drawDayContent(content, bundle, premium)
    if bundle then
        local icon, amount = getCardArt(bundle)
        content.icon:setImageSource(IMAGES .. icon)
        content.amount:setText(amount)
    else
        content.icon:setImageSource('')
        content.amount:setText('')
    end
    content.banner:setVisible(premium)
end

drawCards = function()
    local premium = isPremium()
    drawnLocked = isLocked()
    for index, slot in ipairs(slots) do
        local day = days[index]
        local bundle = day and (premium and day.premium or day.free)[1]
        local isCurrent = state.current == index
        local ready = isCurrent and not drawnLocked

        drawDayContent(slot.card.frame.content, bundle, premium)
        drawDayContent(slot.card.button.content, bundle, premium)
        slot.card.frame:setVisible(not ready)
        slot.card.button:setVisible(ready)
        slot.card.dither:setVisible(not isCurrent)
        if slot.arrow then
            slot.arrow:setImageSource(IMAGES .. 'icon-rewardarrow-' .. (index < state.current and 'active' or 'inactive'))
        end
        slot.bar:setVisible(not ready)
        slot.claim:setVisible(ready)
        drawDayBar(index)
    end
    -- the cycle started again (not for the very first reward)
    window.daily.loop:setImageSource(IMAGES .. 'icon-rewardarrow-loop-' ..
        (state.streak ~= 0 and state.current == 1 and 'active' or 'inactive'))
end

local function drawPremium()
    local daily = window.daily
    local premium = isPremium()
    -- the official icon has "Get Premium"/"Premium" written in English in every language
    daily.premiumButton:setHasPremium(premium)

    daily.premiumText:setText(premium and
        tr('Great! You benefit from the maximum number of rewards thanks to your Premium status.') or
        tr('With a Premium account, you would receive even more rewards.'))
end

local function getStreakIcon(streak)
    if streak >= 100 then
        return 'icon-rewardstreak-gold'
    elseif streak >= 50 then
        return 'icon-rewardstreak-silver'
    elseif streak >= 25 then
        return 'icon-rewardstreak-bronze'
    end
    return 'icon-rewardstreak-default'
end

-- official client: table[min(streak, n)] of 0xE4, nothing with streak 0; older servers send no table
local function getStreakChance()
    if state.streak < 1 then
        return 0
    end
    if #streakBonuses == 0 then
        return math.min(state.streak, MAX_STREAK_CHANCE)
    end
    return streakBonuses[math.min(state.streak, #streakBonuses)]
end

local function drawBalances()
    local jokers = getBalance(ResourceTypes.DAILYREWARD_JOKERS)
    window.cosmetics:setText(getBalance(ResourceTypes.COSMETIC_TOKENS))
    window.jokerBalance:setText(jokers)
    window.accessBalance:setText(getBalance(ResourceTypes.DAILYREWARD_STREAK))
    window.bonus.jokers:setText(state.jokersNeeded > MAX_JOKERS and '>' .. MAX_JOKERS or state.jokersNeeded)
    window.bonus.jokers:setTooLowBalance(jokers < state.jokersNeeded)
end

local function drawStreak()
    local bonus = window.bonus
    local chance = getStreakChance()
    bonus.streak:setImageSource(IMAGES .. getStreakIcon(state.streak))
    bonus.streak:setText(state.streak)
    bonus.bonusText:setText(chance > 0 and
        tr('Your reward streak currently grants you a %d%% chance to gain double weapon proficiency XP.', chance) or
        tr('You currently have no Reward Streak Bonus.'))
end

local function draw()
    drawCards()
    drawPremium()
    drawStreak()
    drawBalances()

    stopTimer()
    updateCountdowns()
    timerEvent = cycleEvent(updateCountdowns, 1000)
end

redrawOpenWall = function()
    if window and window:isVisible() then
        drawCards()
    end
end

local function showHistory(visible)
    window.history:setVisible(visible)
    window.daily:setVisible(not visible)
    window.bonus:setVisible(not visible)
    window.arrow:setVisible(not visible)
    window.historyButton:setText(visible and tr('Back') or tr('History'))
    -- official 43 px; a longer translation widens it
    window.historyButton:setWidth(math.max(43, window.historyButton:getTextSize().width + 6))
end

-- ---------------------------------------------------------------- window

local function onServerError(_, message)
    -- only the answer to a claim: errors of other windows keep their own boxes
    if not claimPending then
        return
    end
    claimPending = false
    if claimTimeoutEvent then
        removeEvent(claimTimeoutEvent)
        claimTimeoutEvent = nil
    end
    showInfoBox(tr('Reward Wall'), message)
end

local function setServerErrorConnected(connected)
    if serverErrorConnected == connected then
        return
    end

    serverErrorConnected = connected
    if connected then
        connect(g_game, { onServerError = onServerError })
    else
        disconnect(g_game, { onServerError = onServerError })
    end
end

local function showWindow()
    window:show()
    window:raise()
    window:focus()
    setServerErrorConnected(true)
    if rewardButton then
        rewardButton:setOn(true)
    end
end

local function hideWindow()
    stopTimer()
    showHistory(false)
    hoveredDay, hoveredState = nil, nil
    window:hide()
    if rewardButton then
        rewardButton:setOn(false)
    end
end

local function closeWindow()
    destroyMessageBox()
    hideWindow()
    setServerErrorConnected(false)
end

local function resetState()
    state = {
        current = 1,
        dayState = 0,
        message = '',
        streakState = STREAK.COLLECTED,
        fromShrine = false,
        nextRewardTime = 0,
        deadline = 0,
        jokersNeeded = 0,
        streak = 0
    }
end

local function onOpenRewardWall(bonusShrine, nextRewardTime, dayStreakDay, dayState, message, jokersNeeded, timeLeft,
    dayStreakLevel, streakState)
    -- a refresh asked by the client must not reopen a closed wall
    local quiet = refreshUntil > g_clock.millis()
    refreshUntil = 0
    if quiet and not window:isVisible() then
        return
    end

    claimPending = false
    if claimTimeoutEvent then
        removeEvent(claimTimeoutEvent)
        claimTimeoutEvent = nil
    end

    state.current = math.max(0, math.min(dayStreakDay or 0, 6)) + 1
    state.dayState = dayState or 0
    state.message = message or ''
    state.fromShrine = bonusShrine == 1
    state.nextRewardTime = nextRewardTime or 0
    state.deadline = timeLeft or 0
    -- jokers needed to keep the streak (client.exe FUN_140486930); the balance is the resource 0x15
    state.jokersNeeded = jokersNeeded or 0
    state.streak = dayStreakLevel or 0
    state.streakState = streakState or STREAK.COLLECTED
    -- the Canary sends "expired" after the reward was collected, where the official number is 0
    if state.streakState == STREAK.EXPIRED and isLocked() then
        state.streakState = STREAK.COLLECTED
    end

    if not quiet then
        destroyMessageBox()
        showHistory(false)
        showWindow()
    end
    draw()
end

local function onRewardHistory(history)
    if not window:isVisible() then
        return
    end

    local view = window.history.table
    view:clearData()
    for _, entry in ipairs(history) do
        -- time, changed by the customer support, text, streak
        local row = view:addRow({ os.date('%Y-%m-%d, %H:%M:%S', entry[1]),
            { text = tostring(entry[4]), style = 'RewardHistoryStreakCell' }, entry[3] })
        local streak, event = row:getChildByIndex(2), row:getChildByIndex(3)
        streak:setOn(entry[2] == true)
        event:setOn(entry[2] == true)
        if entry[2] == true then
            streak:setPhantom(false)
            streak:setTooltip(tr('Reward streak adjusted by Tibia customer support'))
        end
        -- more than the two lines of the row
        if event:getTextSize().height > row:getHeight() then
            event:setPhantom(false)
            event:setTooltip(entry[3])
        end
    end
    view:selectFirstRow()
end

local function onStorePurchaseComplete()
    -- Instant Reward Access purchases do not push the new balance
    if window:isVisible() and not claimPending then
        refreshRewardWall()
    end
end

-- Cosmetic Tokens and Instant Reward Access change without a new wall (Store, rewards)
local function onResourceBalance(_, _, resourceType)
    if window and window:isVisible() and
        (resourceType == ResourceTypes.COSMETIC_TOKENS or resourceType == ResourceTypes.DAILYREWARD_STREAK or
            resourceType == ResourceTypes.DAILYREWARD_JOKERS) then
        drawBalances()
    end
end

-- Golden frame and passing light of the main panel button (both come with MainToggleButton) while a reward is
-- waiting. Official tooltip: "Whenever a reward is waiting for you, this button will be highlighted."
local function updateButtonHighlight()
    if not rewardButton then
        return
    end
    for _, id in ipairs({ 'brightButton', 'highlight' }) do
        local effect = rewardButton:getChildById(id)
        if effect then
            effect:setVisible(rewardWaiting)
        end
    end
end

-- 0xDE is a bool in the official client; the Canary sends 1 while the reward of the current window was not
-- collected. ASSUMED(15.40): which of the two values means "waiting"
local function onDailyRewardCollectionState(collectionState)
    rewardWaiting = collectionState == 1
    updateButtonHighlight()
end

-- 15.40 sends only "in a resting area"; the bonuses follow the account (Premium: all, Free: HP and mana),
-- the same rule the Canary uses for the older formats
local function getRestingAreaText()
    if not isPremium() then
        return tr('Active Resting Area Bonuses: \nHit Points Regeneration,\nMana Points Regeneration.')
    end
    return tr('Active Resting Area Bonuses: \nDouble Hit Points Regeneration,\nDouble Mana Points Regeneration,\nStamina Points Regeneration,\nSoul Points Regeneration.')
end

local function onRestingAreaState(zone, _, message)
    if message == nil or message == '' then
        message = getRestingAreaText()
    end

    local key = zone .. message
    if rewardWallController.lastZone == key then
        return
    end
    rewardWallController.lastZone = key

    local gameInterface = modules.game_interface
    if zone == 1 then
        gameInterface.processIcon(30, function(icon)
            icon:setTooltip(message)
        end, true)
    else
        gameInterface.processIcon('condition_Rewards', function(icon)
            icon:destroy()
        end)
    end
end

function toggle()
    if not window then
        return
    end

    if window:isVisible() then
        closeWindow()
    else
        requestRewardWall()
    end
end

function show()
    if window and not window:isVisible() then
        requestRewardWall()
    end
end

function hide()
    if window then
        closeWindow()
    end
end

function rewardWallController:onClickClose()
    closeWindow()
end

function rewardWallController:onClickHistory()
    local visible = not window.history:isVisible()
    if visible then
        window.history.table:clearData()
        g_game.requestOpenRewardHistory()
    end
    showHistory(visible)
end

function rewardWallController:onClickPremium()
    if isPremium() then
        return
    end
    closeWindow()
    modules.game_store.openShortcut(function()
        g_game.requestStoreOffers('Premium Time', '', 0, 1)
    end)
end

function rewardWallController:onClickStore()
    closeWindow()
    modules.game_store.openShortcut(function()
        g_game.sendRequestUsefulThings(StoreConst.INSTANT_REWARD)
    end)
end

function rewardWallController:onInit()
    resetState()
    rewardWallController:loadUI('game_rewardwall')
    window = rewardWallController.ui
    if not window then
        g_logger.error('[game_rewardwall] failed to load game_rewardwall.otui')
        return
    end
    window:hide()

    -- official 150: the first pixel of the official table is the left border
    window.history.table:setColumns({
        { text = tr('Date'), width = 149 },
        { text = tr('Streak'), width = 50 },
        { text = tr('Event') }
    })
    -- official text (rewardwall_jokers_explanation)
    window.bonus.jokerInfo:setTooltip(tr("%s help you to keep your reward streak. If there is a day on which you're unable to claim your daily reward, you can use a joker to continue your streak. The more jokers you have, the more days you can cover.\nEvery character will receive a %s on the first day of each month. Characters can have up to %d jokers.\nTo be on the safe side, remember to collect your reward on a daily basis.",
        tr('Daily Reward Jokers'), tr('Daily Reward Joker'), MAX_JOKERS))
    createSlots()

    ProtocolGame.unregisterOpcode(OPCODE_DAILY_REWARD)
    ProtocolGame.registerOpcode(OPCODE_DAILY_REWARD, onDailyRewardPacket)

    rewardWallController:registerEvents(g_game, {
        onOpenRewardWall = onOpenRewardWall,
        onCloseRewardWall = closeWindow,
        onRewardHistory = onRewardHistory,
        onDailyRewardCollectionState = onDailyRewardCollectionState,
        onRestingAreaState = onRestingAreaState,
        onParseStoreGetPurchaseStatus = onStorePurchaseComplete,
        onResourcesBalanceChange = onResourceBalance
    })
end

function rewardWallController:onTerminate()
    ProtocolGame.unregisterOpcode(OPCODE_DAILY_REWARD)
    stopTimer()
    destroyMessageBox()
    setServerErrorConnected(false)
    if rewardButton then
        rewardButton:destroy()
        rewardButton = nil
    end
    window = nil
    slots = {}
end

function rewardWallController:onGameStart()
    if not rewardButton then
        rewardButton = modules.game_mainpanel.addToggleButton('rewardWall', tr('Open reward wall'),
            '/images/options/button_reward_wall', toggle, false, 21)
    end
    updateButtonHighlight()
end

function rewardWallController:onGameEnd()
    if claimTimeoutEvent then
        removeEvent(claimTimeoutEvent)
        claimTimeoutEvent = nil
    end
    claimPending = false
    refreshUntil = 0
    requestedRewardTime = 0
    rewardWallController.lastZone = nil
    rewardWaiting = false
    updateButtonHighlight()
    closeWindow()
    resetState()
    days = {}
    streakBonuses = {}
    if window then
        window.history.table:clearData()
    end
end

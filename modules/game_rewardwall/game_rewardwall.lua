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
    XP_BOOST_LEGACY = 3,
    COSMETIC_TOKENS = 4,
    BOUNTY_REROLL = 5,
    XP_BOOST = 6
}

-- first row of rewardButton.png used by each state of the box under a card
local BOX_CLIP = {
    locked = '0 0 66 20',
    claimed = '0 20 66 20',
    collected = '0 40 66 20',
    empty = '0 60 66 20'
}

local window, rewardButton, messageBox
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

-- 15.40 (official format): no redeem mode byte, always "click to redeem all"; wire types 1 item (u16 id, string, u8),
-- 2 Prey Wildcards (u8), 3 XP Boost (u16 minutes, u16 percent) and 4 Cosmetic Tokens (u8)
local OFFICIAL_BUNDLE = {
    [1] = BUNDLE.ITEM,
    [2] = BUNDLE.PREY_WILDCARDS,
    [3] = BUNDLE.XP_BOOST,
    [4] = BUNDLE.COSMETIC_TOKENS
}

local function isOfficialFormat()
    return g_game.getClientVersion() >= 1540
end

local function readOfficialRewardDay(msg)
    local day = {}
    for _ = 1, msg:getU8() do
        local wireType = msg:getU8()
        local bundle = { type = OFFICIAL_BUNDLE[wireType] }
        if bundle.type == BUNDLE.ITEM then
            bundle.itemId = msg:getU16()
            bundle.name = msg:getString()
            bundle.count = msg:getU8()
        elseif bundle.type == BUNDLE.XP_BOOST then
            bundle.minutes = msg:getU16()
            bundle.percent = msg:getU16()
        elseif bundle.type then
            bundle.count = msg:getU8()
        else
            -- a type that is not known has an unknown size: the rest of the packet cannot be read
            g_logger.warning(string.format('[game_rewardwall] unknown reward type %d in 0xE4', wireType))
            return day, false
        end
        table.insert(day, bundle)
    end
    return day, true
end

local function readRewardDay(msg)
    if isOfficialFormat() then
        return readOfficialRewardDay(msg)
    end

    local day = {}
    local redeemMode = msg:getU8()
    if redeemMode == 1 then
        -- old format (pick items from a list): read and ignore the list
        msg:getU8()
        for _ = 1, msg:getU8() do
            msg:getU16()
            msg:getString()
            msg:getU32()
        end
        return day, true
    end

    for _ = 1, msg:getU8() do
        local bundle = { type = msg:getU8() }
        if bundle.type == BUNDLE.ITEM then
            bundle.itemId = msg:getU16()
            bundle.name = msg:getString()
            bundle.count = msg:getU8()
        elseif bundle.type == BUNDLE.XP_BOOST then
            bundle.minutes = msg:getU16()
            bundle.percent = msg:getU8()
        elseif bundle.type == BUNDLE.XP_BOOST_LEGACY then
            bundle.minutes = msg:getU16()
            bundle.percent = 50
        else
            -- the known count types carry one byte; a new type with other data would misread
            -- everything after it, so it is reported
            if bundle.type ~= BUNDLE.PREY_WILDCARDS and bundle.type ~= BUNDLE.COSMETIC_TOKENS and
                bundle.type ~= BUNDLE.BOUNTY_REROLL then
                g_logger.warning(string.format('[game_rewardwall] unknown reward type %d in 0xE4, read as a count',
                    bundle.type))
            end
            bundle.count = msg:getU8()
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

    if isOfficialFormat() then
        -- official client (TDailyRewardStorage): table of the Reward Streak Bonus, read as
        -- table[min(streak, n)], and the current reward streak (same value as the last u16 of 0xE2)
        streakBonuses = {}
        for index = 1, msg:getU8() do
            streakBonuses[index] = msg:getU32()
        end
        state.streak = msg:getU16()
    else
        -- resting area bonuses and the number of "dragons", not shown
        streakBonuses = {}
        for _ = 1, msg:getU8() do
            msg:getString()
            msg:getU8()
        end
        msg:getU8()
    end

    -- new rewards with the wall on screen (they come once at login, or when the server changes them)
    redrawOpenWall()
    return true
end

-- ---------------------------------------------------------------- texts

local function describeBundle(bundle)
    -- official texts (client.en.qm, keys rewardwall_daily_*)
    if bundle.type == BUNDLE.COSMETIC_TOKENS then
        return tr('%d Cosmetic Tokens', bundle.count)
    elseif bundle.type == BUNDLE.PREY_WILDCARDS then
        return bundle.count == 1 and tr('%dx Prey Wildcard', bundle.count) or tr('%dx Prey Wildcards', bundle.count)
    elseif bundle.type == BUNDLE.BOUNTY_REROLL then
        return tr('%dx Bounty Reroll Token', bundle.count)
    elseif bundle.type == BUNDLE.ITEM then
        if bundle.itemId == TEMPLE_TELEPORT_SCROLL and bundle.count == 1 then
            return tr('1 Temple Teleport Scroll')
        end
        return string.format('%dx %s', bundle.count, bundle.name)
    end
    return tr('%d minutes XP Boost %d%%', bundle.minutes, bundle.percent)
end

local function describeRewards(title, bundles)
    local lines = { title }
    for _, bundle in ipairs(bundles) do
        table.insert(lines, describeBundle(bundle))
    end
    return table.concat(lines, '\n')
end

-- ---------------------------------------------------------------- cards

local function getMainBundle(bundles)
    for _, bundle in ipairs(bundles) do
        if bundle.type ~= BUNDLE.BOUNTY_REROLL then
            return bundle
        end
    end
    return nil
end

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

local function clearCardInfo()
    window.content.daily.freeInfo:setText('')
    window.content.daily.premiumInfo:setText('')
end

local function showCardInfo(index)
    local day = days[index]
    if not day then
        return
    end

    local daily = window.content.daily
    local premium = isPremium()
    daily.freeInfo:setText(describeRewards(tr('Free Account:'), day.free))
    daily.premiumInfo:setText(describeRewards(tr('Premium Account:'), day.premium))
    daily.freeInfo:setColor(premium and '#707070' or '#c0c0c0')
    daily.premiumInfo:setColor(premium and '#c0c0c0' or '#707070')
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

local function onClickClaim()
    if not state.canClaim or claimPending then
        return
    end

    if state.fromShrine then
        claimReward()
        return
    end

    -- official texts (client.en.qm, keys rewardwall_warning_* and rewardwall_confirm_instant_reward_access_*)
    local access = getBalance(ResourceTypes.DAILYREWARD_STREAK)
    if access < 1 then
        destroyMessageBox()
        messageBox = displayGeneralBox(tr('Warning: No Sufficient Instant Reward Access'),
            tr('You do not have an Instant Reward Access.\n\nVisit the Store to buy more!'),
            { { text = tr('Ok'), callback = destroyMessageBox } }, destroyMessageBox, destroyMessageBox)
        return
    end

    destroyMessageBox()
    messageBox = displayGeneralBox(tr('Confirmation of Using Instant Reward Access'),
        access == 1 and
        tr('Do you really want to claim your daily reward now using your last Instant Reward Access?\n\nVisit the Store to buy more!') or
        tr('You currently own %dx Instant Reward Access. Do you really want to use one to claim your daily reward now?', access), {
            { text = tr('Ok'), callback = function()
                destroyMessageBox()
                claimReward()
            end },
            { text = tr('Cancel'), callback = destroyMessageBox }
        }, nil, destroyMessageBox)
end

local function createSlots()
    local daily = window.content.daily
    for index = 1, 7 do
        local left = 13 + (index - 1) * 71

        local card = g_ui.createWidget('RewardDaySlot', daily)
        card:setId('day' .. index)
        card:addAnchor(AnchorTop, 'parent', AnchorTop)
        card:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        card:setMarginTop(22)
        card:setMarginLeft(left)

        local box = g_ui.createWidget('RewardStateBox', daily)
        box:setId('state' .. index)
        box:addAnchor(AnchorTop, 'parent', AnchorTop)
        box:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        box:setMarginTop(93)
        box:setMarginLeft(left)

        local arrow
        if index < 7 then
            arrow = g_ui.createWidget('RewardDayArrow', daily)
            arrow:setId('arrow' .. index)
            arrow:addAnchor(AnchorTop, 'parent', AnchorTop)
            arrow:addAnchor(AnchorLeft, 'parent', AnchorLeft)
            arrow:setMarginTop(51)
            arrow:setMarginLeft(left + 66)
        end

        card.onHoverChange = function(widget, hovered)
            if hovered then
                showCardInfo(index)
            else
                clearCardInfo()
            end
            widget.highlight:setVisible(hovered and state.canClaim and state.current == index)
        end
        card.onClick = function()
            if state.current == index then
                onClickClaim()
            end
        end

        slots[index] = { card = card, box = box, arrow = arrow }
    end
end

-- ---------------------------------------------------------------- state boxes and countdown

local function formatTimeLeft(seconds)
    if seconds < 60 then
        return '< 1m'
    end

    local hours = math.floor(seconds / 3600)
    local minutes = math.floor(seconds % 3600 / 60)
    if hours == 0 then
        return string.format('%dm', minutes)
    end
    return string.format('%dh %dm', hours, minutes)
end

local function setBox(box, clip)
    box:setImageClip(torect(clip))
    box.progress:setVisible(false)
    box.text:setText('')
    box.cost:setVisible(false)
    box.costIcon:setVisible(false)
    box:removeTooltip()
end

local function setBoxCountdown(box, deadline)
    local remaining = math.max(0, deadline - os.time())
    local width = math.min(64, math.floor(remaining * 64 / DAILY_REWARD_CYCLE + 0.5))
    box.progress:setVisible(width > 0)
    box.progress:setWidth(width)
    box.text:setText(formatTimeLeft(remaining))
end

local function stopTimer()
    if timerEvent then
        removeEvent(timerEvent)
        timerEvent = nil
    end
end

-- defined with the streak panel below
local getClaimInfoText

local function updateCountdowns()
    if not window or not window:isVisible() then
        return
    end

    -- claimed: time until the next reward; not claimed: time left to keep the streak
    if state.nextRewardTime > 0 and slots[state.current] then
        setBoxCountdown(slots[state.current].box, state.nextRewardTime)
        -- once per time: the answer may carry the same time, already past for this clock
        if state.nextRewardTime <= os.time() and requestedRewardTime ~= state.nextRewardTime then
            requestedRewardTime = state.nextRewardTime
            refreshRewardWall()
        end
    end

    if state.canClaim and state.deadline > 0 then
        setBoxCountdown(window.content.bonus.claimState, state.deadline)
        window.content.bonus.claimInfo:setTooltip(getClaimInfoText())
    end
end

-- ---------------------------------------------------------------- drawing

local function drawCards()
    local premium = isPremium()
    for index, slot in ipairs(slots) do
        local card = slot.card
        local day = days[index]
        local bundle = day and getMainBundle(premium and day.premium or day.free)
        local isCurrent = state.current == index

        if bundle then
            local icon, amount = getCardArt(bundle)
            card.icon:setImageSource(IMAGES .. icon)
            card.amount:setText(amount)
        else
            card.icon:setImageSource('')
            card.amount:setText('')
        end

        card.banner:setVisible(premium)
        card.dither:setVisible(not isCurrent)

        if slot.arrow then
            slot.arrow:setImageSource(IMAGES .. 'icon-rewardarrow-' .. (index < state.current and 'active' or 'inactive'))
        end

        local box = slot.box
        if index < state.current then
            setBox(box, BOX_CLIP.collected)
            box:setTooltip(tr('You have already collected this daily reward.\nThe daily rewards follow a specific cycle where each day you claim it, you get another reward. The cycle repeats after 7 claimed rewards. You will be able to claim this daily reward again as soon as you have reached this postion in the next cycle.'))
        elseif not isCurrent then
            setBox(box, BOX_CLIP.locked)
            box:setTooltip(tr('This daily reward is still locked.\nFirst collect the previous daily rewards of this cycle.'))
        elseif state.canClaim then
            setBox(box, BOX_CLIP.empty)
            box.cost:setText('1')
            box.cost:setFont(state.fromShrine and 'Verdana-11px-lowspace-strikeout' or 'Verdana Bold-11px')
            box.cost:setColor(state.fromShrine and '#707070' or '#c0c0c0')
            box.cost:setVisible(true)
            box.costIcon:setVisible(true)
            -- the two official sentences shown together: ASSUMED(15.40), the official dialog is QML
            box:setTooltip(tr('The daily reward can be claimed now.') .. '\n' .. (state.fromShrine and
                tr("Lucky you! You are collecting your daily reward at a reward shrine. So it's absolutely free!") or
                tr('If you claim this reward now, it will cost you one Instant Reward Access. Get your daily reward for free by visiting a reward shrine.')))
        else
            setBox(box, BOX_CLIP.empty)
            box:setTooltip(tr('Come back in %s to claim your daily reward (after the next regular server save).',
                formatTimeLeft(math.max(0, state.nextRewardTime - os.time()))))
        end
    end
end

local function drawPremium()
    local daily = window.content.daily
    local premium = isPremium()
    local button = daily.premiumButton
    local locales = modules.client_locales
    local locale = locales and locales.getCurrentLocale and locales.getCurrentLocale()
    local english = not locale or locale.name == 'en'

    -- the official image is written in English; other languages draw the text over a plain button
    local written = english or premium
    daily.premiumButton:setVisible(written)
    daily.premiumButton:setOn(not premium)
    daily.premiumPlain:setVisible(not written)
    daily.premiumPlain.caption:setText(tr('Get Premium'))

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

getClaimInfoText = function()
    if not state.canClaim then
        return tr('Congratulations! You claimed your daily reward in time. Come back after the next regular server save for more rewards.')
    end
    return tr('Hurry! Claim your daily reward at latest in %s (before the next regular server save) to raise your reward streak by one.',
        formatTimeLeft(math.max(0, state.deadline - os.time())))
end

local function drawStreak()
    local bonus = window.content.bonus
    local chance = getStreakChance()
    -- official text (client.en.qm, key rewardwall_reward_streak)
    local streakText = tr('Claim your daily reward once between two regular server saves to keep your streak rising. Your streak grants a chance of up to 7%% to gain double weapon proficiency XP.')

    bonus.streak:setImageSource(IMAGES .. getStreakIcon(state.streak))
    bonus.streak:setText(state.streak)
    bonus.streak:setTooltip(streakText)
    bonus.jokers.value:setText(state.jokersNeeded)
    bonus.bonusText:setText(chance > 0 and
        tr('Your reward streak currently grants you a %d%% chance to gain double weapon proficiency XP.', chance) or
        tr('You currently have no Reward Streak Bonus.'))

    local claim = bonus.claimState
    if state.canClaim then
        setBox(claim, BOX_CLIP.empty)
        if state.deadline > 0 then
            setBoxCountdown(claim, state.deadline)
        end
    else
        setBox(claim, BOX_CLIP.claimed)
    end
    bonus.claimInfo:setTooltip(getClaimInfoText())

    -- official text (rewardwall_jokers_explanation); the limit of 3 is the one of the server
    local jokerText = tr("%s help you to keep your reward streak. If there is a day on which you're unable to claim your daily reward, you can use a joker to continue your streak. The more jokers you have, the more days you can cover.\nEvery character will receive a %s on the first day of each month. Characters can have up to %d jokers.\nTo be on the safe side, remember to collect your reward on a daily basis.",
        tr('Daily Reward Jokers'), tr('Daily Reward Joker'), MAX_JOKERS)
    if state.jokersNeeded > 0 then
        jokerText = tr('To prevent a reset of your reward streak, %d %s will be used.', state.jokersNeeded,
            state.jokersNeeded == 1 and tr('Daily Reward Joker') or tr('Daily Reward Jokers')) .. '\n\n' .. jokerText
    end
    bonus.jokerInfo:setTooltip(jokerText)
    bonus.bonusInfo:setTooltip(streakText)
end

local function drawBalances()
    local content = window.content
    content.cosmetics.value:setText(getBalance(ResourceTypes.COSMETIC_TOKENS))
    content.jokerBalance.value:setText(isOfficialFormat() and getBalance(ResourceTypes.DAILYREWARD_JOKERS) or
        state.jokers or 0)
    content.accessBalance.value:setText(getBalance(ResourceTypes.DAILYREWARD_STREAK))
end

local function draw()
    drawCards()
    drawPremium()
    drawStreak()
    drawBalances()
    clearCardInfo()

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
    local content = window.content
    content.history:setVisible(visible)
    content.daily:setVisible(not visible)
    content.bonus:setVisible(not visible)
    content.arrow:setVisible(not visible)
    content.historyButton:setText(visible and tr('Back') or tr('History'))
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
    destroyMessageBox()
    messageBox = displayGeneralBox(tr('Reward Wall'), message, { { text = tr('Ok'), callback = destroyMessageBox } },
        destroyMessageBox, destroyMessageBox)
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
        canClaim = false,
        fromShrine = false,
        nextRewardTime = 0,
        deadline = 0,
        jokers = 0,
        jokersNeeded = 0,
        streak = 0
    }
end

local function onOpenRewardWall(bonusShrine, nextRewardTime, dayStreakDay, wasDailyRewardTaken, _, tokens, timeLeft,
    dayStreakLevel, canGetReward)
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

    local taken = (wasDailyRewardTaken or 0) ~= 0
    state.current = math.max(0, math.min(dayStreakDay or 0, 6)) + 1
    state.canClaim = not taken and (canGetReward == nil or canGetReward == 2)
    state.fromShrine = bonusShrine == 1
    state.nextRewardTime = nextRewardTime or 0
    state.deadline = timeLeft or 0
    -- 15.40 (client.exe): this u16 is the number of jokers needed to keep the streak and the balance is the
    -- resource 0x15; before it was the balance. ASSUMED(15.40): field identified by the dialog property names
    local jokers = (tokens and tokens <= 999999) and tokens or 0
    state.jokers = isOfficialFormat() and 0 or jokers
    state.jokersNeeded = isOfficialFormat() and jokers or 0
    state.streak = dayStreakLevel or 0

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

    local list = window.content.history.box.list
    list:destroyChildren()
    for index, entry in ipairs(history) do
        local row = g_ui.createWidget('RewardHistoryRow', list)
        row.date:setText(os.date('%Y-%m-%d, %H:%M:%S', entry[1]))
        row.streak:setText(entry[4])
        row.event:setText(entry[3])
        row.onFocusChange = function(widget, focused)
            local color = focused and '#f4f4f4' or '#c0c0c0'
            widget.date:setColor(color)
            widget.streak:setColor(color)
            widget.event:setColor(color)
        end
        if index % 2 == 0 then
            row:setBackgroundColor('#484848')
        end
    end

    local first = list:getFirstChild()
    if first then
        list:focusChild(first, ActiveFocusReason)
    end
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
    local visible = not window.content.history:isVisible()
    if visible then
        window.content.history.box.list:destroyChildren()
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

    local content = window.content
    content.daily.title:setText(tr('Daily Rewards'))
    content.bonus.title:setText(tr('Reward Streak Bonus'))
    content.history.title:setText(tr('History'))
    content.history.box.header.date:setText(tr('Date'))
    content.history.box.header.streak:setText(tr('Streak'))
    content.history.box.header.event:setText(tr('Event'))
    content.cosmetics.icon:setImageSource('/images/icons/icon-cosmetic-token')
    content.cosmetics:setTooltip(tr('Cosmetic Tokens: bound to this character, for cosmetic items of the Store.'))
    content.jokerBalance.icon:setImageSource(IMAGES .. 'icon-daily-reward-joker')
    content.jokerBalance.icon:setSize({ width = 11, height = 11 })
    content.jokerBalance:setTooltip(tr('Daily Reward Jokers'))
    content.accessBalance.icon:setImageSource(IMAGES .. 'instant-reward-access-icon')
    content.accessBalance.icon:setSize({ width = 11, height = 11 })
    content.accessBalance:setTooltip(tr('Instant Reward Access'))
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
    if g_game.getClientVersion() > 1140 then
        if not rewardButton then
            rewardButton = modules.game_mainpanel.addToggleButton('rewardWall', tr('Open reward wall'),
                '/images/options/button_reward_wall', toggle, false, 21)
        end
        updateButtonHighlight()
    else
        scheduleEvent(function()
            g_modules.getModule('game_rewardwall'):unload()
        end, 100)
    end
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
        window.content.history.box.list:destroyChildren()
    end
end

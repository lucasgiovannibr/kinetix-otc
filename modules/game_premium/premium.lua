-- Premium Features panel (official PremiumPanel.qml and TPremiumPanelController): reasons to have Premium time, sent
-- by the server in 0x9E, in the main right panel.

local OPCODE_PREMIUM_TRIGGER = 0x9E -- u8 count, count * u8 message
local OPCODE_PLAYER_DATA = 0x9F -- bool premium, u32 end of the premium time, ...

local DAY = 86400
local RENEW = 13 -- the message with the days left
local LAST_DAYS = 4 -- the panel shows with less days than this
local HIGHLIGHT_NEW, HIGHLIGHT_STORE = 5000, 600000

local ICON_SIZE = 20
local NARROW, RELATED = 2, 5 -- marginNarrow, marginRelated
local FRAME = 1
local HEADER_HEIGHT = 18
local LIST_TOP = 21

local MESSAGES = {
    [0] = 'Access Premium areas',
    [1] = 'No level cap while training your skills offline',
    [2] = 'Cast all powerful spells',
    [3] = 'Tame mounts to travel faster',
    [4] = 'Wear Premium outfits',
    [5] = '50%% XP boost for 3 hours every day',
    [6] = 'Lose 30%% less on death with a promotion',
    [7] = 'Create Market offers',
    [8] = 'Own and decorate houses',
    [9] = 'Add up to 100 players to your VIP list',
    [10] = 'Store up to 15,000 items in your depot',
    [11] = 'Invite friends to private chats',
    [12] = 'Get stronger with a promotion',
    [14] = 'Fight in PvP and PvE arenas',
    [15] = 'Use two prey slots for free',
    [16] = 'Imbue items with stronger effects',
    [17] = 'Get better daily rewards',
    [18] = 'Use advanced analytics features',
    [19] = 'Solve exclusive quests for the best rewards',
    [20] = 'Benefit of priority login',
    [21] = 'Use mighty summons',
    [22] = 'Create and lead powerful guilds',
    [23] = 'Earn addons to spice up outfits',
    [24] = 'Be the first on new game worlds',
    [25] = 'Regenerate even faster with a promotion.',
    [26] = 'Get a skill bonus through loyalty',
    [27] = 'Track up to 50 items',
    [28] = 'Enhance your soul points with a promotion',
    [29] = 'Add groups to organise your VIP list',
    [30] = 'Track up to 20 quests',
    [31] = 'Customise quick looting to your liking',
    [32] = 'Use up to 6 charms at the same time',
    [33] = 'Organise characters and creatures nearby in secondary battle lists',
    [34] = 'Find teammates for your hunts and quests using the handy Team Finder',
    [35] = 'Use the Wheel of Destiny to greatly increase your power!'
}

local state
local highlightEvent

local function resetState()
    state = { messages = {}, premium = false, premiumEnd = 0, known = false, maximized = false, highlight = false,
        highlightEnd = 0, reachedMain = true }
end
resetState()

premiumController = Controller:new()
premiumController:setUI('premium', modules.game_interface.getMainRightPanel())

local function daysLeft()
    return math.max(0, math.floor((state.premiumEnd - os.time()) / DAY))
end

local function messageText(id)
    if id ~= RENEW then
        return tr(MESSAGES[id])
    end
    local days = daysLeft()
    if days == 1 then
        return tr('Your Premium time will expire in %s day. Renew your Premium time now.', days)
    end
    return tr('Your Premium time will expire in %s days. Renew your Premium time now.', days)
end

-- never had Premium time, or it ends in less than 4 days (premium without an end is for good). The official panel is
-- empty until 0x9E arrives; here it waits for it, as a server without the packet would leave it empty forever
function isPanelWanted()
    if not state.known or #state.messages == 0 then
        return false
    end
    local tutorial = modules.game_tutorial
    if tutorial and tutorial.isSessionActive and tutorial.isSessionActive() then
        return false
    end
    if state.premiumEnd == 0 then
        return not state.premium
    end
    return state.premium and daysLeft() < LAST_DAYS
end

local function updateButtons()
    local ui = premiumController.ui
    ui.minButton:setVisible(state.maximized)
    ui.maxButton:setVisible(not state.maximized)
    ui.maxButton:setSource('/images/ui/miniwindow/max-button-small' .. (state.highlight and '-highlight' or ''))
end

local function setHighlight(highlight)
    if not highlight then
        removeEvent(highlightEvent)
        highlightEvent = nil
        state.highlightEnd = 0
    end
    if state.highlight ~= highlight then
        state.highlight = highlight
        updateButtons()
    end
end

-- the button stays golden for this time; a shorter time does not cut a longer one
local function startHighlight(duration)
    local finish = g_clock.millis() + duration
    if state.maximized or finish <= state.highlightEnd then
        return
    end
    state.highlightEnd = finish
    removeEvent(highlightEvent)
    highlightEvent = scheduleEvent(function() setHighlight(false) end, duration)
    setHighlight(true)
end

local function buildList()
    local list = premiumController.ui.list
    list:destroyChildren()
    local width = premiumController.ui:getWidth() - 16 - 2 * FRAME
    local top = FRAME + NARROW
    for index, id in ipairs(state.messages) do
        local entry = g_ui.createWidget('PremiumMessage', list)
        local label, icon = entry.message, entry.icon
        icon:setImageClip({ x = id * ICON_SIZE, y = 0, width = ICON_SIZE, height = ICON_SIZE })
        label:setWidth(width - 3 * NARROW - ICON_SIZE)
        label:setText(messageText(id))
        local textHeight = label:getTextSize().height
        label:setHeight(textHeight)

        local rowTop = index > 1 and entry.separator:getHeight() + NARROW or 0
        local rowHeight = math.max(ICON_SIZE, textHeight)
        entry.separator:setVisible(index > 1)
        icon:setMarginTop(rowTop + math.floor((rowHeight - ICON_SIZE) / 2))
        label:setMarginTop(rowTop + math.floor((rowHeight - textHeight) / 2))

        entry:addAnchor(AnchorTop, 'parent', AnchorTop)
        entry:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        entry:addAnchor(AnchorRight, 'parent', AnchorRight)
        entry:setMarginTop(top)
        entry:setMarginLeft(FRAME)
        entry:setMarginRight(FRAME)
        entry:setHeight(rowTop + rowHeight)
        top = top + rowTop + rowHeight + RELATED
    end
    list:setHeight(top - RELATED + NARROW + FRAME)
end

local function refresh()
    local ui = premiumController.ui
    if not ui then
        return
    end
    updateButtons()
    ui.list:setVisible(state.maximized)
    if state.maximized then
        buildList()
    end
    ui.panelHeight = state.maximized and LIST_TOP + ui.list:getHeight() + NARROW or HEADER_HEIGHT
    ui:setVisible(isPanelWanted())
    if modules.game_mainpanel then
        modules.game_mainpanel.reloadMainPanelSizes(true)
    end
end

function setMaximized(maximized)
    if state.maximized ~= maximized then
        state.maximized = maximized
        setHighlight(false)
        refresh()
    end
end

function onPremiumTrigger(_, msg)
    local messages, seen = {}, {}
    for _ = 1, msg:getU8() do
        local id = msg:getU8()
        -- a message sent twice shows once
        if (MESSAGES[id] or id == RENEW) and not seen[id] then
            seen[id] = true
            messages[#messages + 1] = id
        end
    end
    state.messages = messages
    refresh()
    startHighlight(HIGHLIGHT_NEW)
end

-- false for a character that has not reached the main continent yet: Prey and Task Board do not open
function hasReachedMain()
    return state.reachedMain
end

-- only looks at the premium time and at the main continent: the engine reads the packet
function onPlayerData(_, msg)
    local premium, premiumEnd = msg:getU8() ~= 0, msg:getU32()
    msg:getU8() -- vocation
    -- ASSUMED(15.40): the boolean after the vocation is the one the official client asks for before these windows
    state.reachedMain = msg:getU8() ~= 0
    if not state.known or premium ~= state.premium or premiumEnd ~= state.premiumEnd then
        state.known, state.premium, state.premiumEnd = true, premium, premiumEnd
        refresh()
    end
    return false
end

-- ASSUMED(15.40): the second number the official client tests is the source, the last byte of 0xA8
local function onStoreDeepLink(actionType, _, _, _, _, source)
    if actionType ~= 0 and source ~= 1 then
        startHighlight(HIGHLIGHT_STORE)
    end
end

local function onLanguageChanged()
    if state.maximized then
        refresh()
    end
end

function premiumController:onInit()
    self.ui.maxButton.onClick = function() setMaximized(true) end
    self.ui.minButton.onClick = function() setMaximized(false) end
    -- they arrive during the login, before onGameStart
    ProtocolGame.registerOpcode(OPCODE_PREMIUM_TRIGGER, onPremiumTrigger)
    ProtocolGame.registerOpcode(OPCODE_PLAYER_DATA, onPlayerData)
    connect(g_game, { onStoreDeepLink = onStoreDeepLink })
    connect(g_app, { onLanguageChanged = onLanguageChanged })
end

function premiumController:onGameStart()
    refresh()
end

function premiumController:onGameEnd()
    setHighlight(false)
    resetState()
    refresh()
end

function premiumController:onTerminate()
    removeEvent(highlightEvent)
    highlightEvent = nil
    ProtocolGame.unregisterOpcode(OPCODE_PREMIUM_TRIGGER)
    ProtocolGame.unregisterOpcode(OPCODE_PLAYER_DATA)
    disconnect(g_game, { onStoreDeepLink = onStoreDeepLink })
    disconnect(g_app, { onLanguageChanged = onLanguageChanged })
end

-- window, tabs and life cycle of the Social window

Tabs = {} -- filled by the tab_*.lua files: Tabs.name = { create, show, reset }

local TabOrder = {
    { id = 'join', title = 'Join Team', icon = 'icon-findpartygroup' },
    { id = 'assemble', title = 'Assemble Team', icon = 'icon-createpartygroup' },
    { id = 'friends', title = 'Friend List', icon = 'icon-friends-friendlist' },
    { id = 'invites', title = 'Invitations', icon = 'icon-friends-invites' },
    { id = 'search', title = 'Search', icon = 'icon-friends-accountsearch' },
    { id = 'badges', title = 'Badges', icon = 'icon-friends-badges' },
    { id = 'config', title = 'Friends Config', icon = 'icon-friends-configuration' },
}

local window
local button
local panels = {}
local tabButtons = {}
local currentTab = 'join'

-- a picture of this module by name, or a shared one by its full path (/images/icons/...)
function socialImage(name)
    return name:sub(1, 1) == '/' and name or '/game_social/images/' .. name
end

function isPremium()
    local player = g_game.getLocalPlayer()
    return player ~= nil and player:isPremium()
end

function openPremiumStore()
    hide()
    if modules.game_store then
        modules.game_store.show()
        g_game.requestStoreOffers('Premium Time', '', 0, 1)
    end
end

local function layoutTabs()
    local x = 1
    for _, tab in ipairs(TabOrder) do
        local widget = tabButtons[tab.id]
        local selected = tab.id == currentTab
        local width = selected and 150 or 34
        widget:setStyle(selected and 'SocialTabActive' or 'SocialTab')
        place(widget, x, 1, width, 34)
        widget.icon:setMarginLeft(selected and 6 or 1)
        widget.title:setVisible(selected)
        widget:setTooltip(selected and '' or tab.title)
        x = x + width
    end
end

function selectTab(id)
    currentTab = id
    layoutTabs()
    for name, panel in pairs(panels) do
        panel:setVisible(name == id)
    end
    window.refreshButton:setVisible(id == 'join')
    window.refreshButton:setEnabled(isPremium())
    if Tabs[id].show then
        Tabs[id].show()
    end
end

function getPanel(id)
    return panels[id]
end

function isTabShown(id)
    return window ~= nil and window:isVisible() and currentTab == id
end

local function createWindow()
    window = g_ui.createWidget('SocialWindow', rootWidget)
    window:hide()

    for _, tab in ipairs(TabOrder) do
        local widget = g_ui.createWidget('SocialTab', window.tabBar)
        widget.icon:setImageSource('/game_social/images/' .. tab.icon)
        widget.title:setText(tr(tab.title))
        widget.onClick = function()
            selectTab(tab.id)
        end
        tabButtons[tab.id] = widget
    end
    -- the two smaller icons keep their own size
    tabButtons.search.icon:setHeight(28)
    tabButtons.badges.icon:setHeight(30)

    for _, tab in ipairs(TabOrder) do
        local panel = create('SocialPanel', window, -1, 69, 750, 421)
        panels[tab.id] = panel
        panel:setVisible(false)
        Tabs[tab.id].create(panel)
    end
end

local function resetTabs()
    for _, tab in pairs(Tabs) do
        if tab.reset then
            tab.reset()
        end
    end
end

function show()
    if not g_game.isOnline() then
        return
    end
    if not window then
        createWindow()
    end
    window:show()
    window:raise()
    window:focus()
    selectTab(currentTab)
    if button then
        button:setOn(true)
    end
end

function hide()
    if window then
        window:hide()
    end
    if button then
        button:setOn(false)
    end
end

function toggle()
    if window and window:isVisible() then
        hide()
    else
        show()
    end
end

function refresh()
    if currentTab == 'join' then
        Tabs.join.show()
    end
end

local function destroyWindow()
    if window then
        window:destroy()
        window = nil
    end
    panels = {}
    tabButtons = {}
    currentTab = 'join'
end

local function onGameStart()
    if g_game.getClientVersion() < 1250 then
        return
    end
    registerTeamFinderProtocol()
    button = modules.game_mainpanel.addToggleButton('socialButton', tr('Open Social dialog'),
        '/game_social/images/button-social', toggle, false)
    button:setOn(false)
end

local function onGameEnd()
    hide()
    resetTabs()
    destroyWindow()
    unregisterTeamFinderProtocol()
end

local function onBadges(showAccountInformation, online, premium, loyaltyTitle, badges)
    Tabs.badges.setUnlocked(badges)
end

local function onPremiumChange()
    if window and window:isVisible() then
        selectTab(currentTab)
    end
end

function init()
    g_ui.importStyle('styles')
    connect(g_game, {
        onGameStart = onGameStart,
        onGameEnd = onGameEnd,
        onParseCyclopediaCharacterBadges = onBadges,
    })
    connect(LocalPlayer, { onPremiumChange = onPremiumChange })
    if g_game.isOnline() then
        onGameStart()
    end
end

function terminate()
    disconnect(g_game, {
        onGameStart = onGameStart,
        onGameEnd = onGameEnd,
        onParseCyclopediaCharacterBadges = onBadges,
    })
    disconnect(LocalPlayer, { onPremiumChange = onPremiumChange })
    onGameEnd()
    if button then
        button:destroy()
        button = nil
    end
end

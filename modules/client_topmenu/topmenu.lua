-- private variables
local topMenu
local extraButtonsPanel
local PingWidget
local pingImg
local pingText
local fpsText

local zoomInButton = nil
local zoomOutButton = nil
local zoomLevel = 2

-- [URLS] of the official client (twitchTibiaUrl, youTubeTibiaUrl); Services.twitch and Services.youtube of init.lua or
-- twitch_link and youtube_link of the "cacheinfo" answer replace them
local liveUrls = {
    twitch = 'https://www.twitch.tv/directory/game/Tibia',
    youtube = 'https://www.youtube.com/channel/UCg5vFOB3tN8KGcJDyk6QQzQ/home',
    discord = nil
}
-- private functions
local function addButton(id, description, icon, callback, panel, toggle, front)
    local class
    if toggle then
        class = 'MainToggleButton'
    else
        class = 'Button'
    end

    local button = panel:getChildById(id)
    if not button then
        button = g_ui.createWidget(class)
        if front then
            panel:insertChild(1, button)
        else
            panel:addChild(button)
        end
    end
    button:setId(id)
    button:setTooltip(description)
    if toggle then
        button:setIcon(resolvepath(icon, 3))
    else
        button:setText(description)
    end
    button.onMouseRelease = function(widget, mousePos, mouseButton)
        if widget:containsPoint(mousePos) and mouseButton ~= MouseMidButton then
            callback()
            return true
        end
    end
    return button
end

local function updateZoomButtons()
    if zoomInButton then
        zoomInButton:setEnabled(zoomLevel < 6)
    end
    if zoomOutButton then
        zoomOutButton:setEnabled(zoomLevel > 1.5)
    end
end

local function setZoom(value)
    local oldValue = zoomLevel
    zoomLevel = math.max(1.5, math.min(6, value))
    modules.client_options.setOption('hudScale', zoomLevel)
    updateZoomButtons()
    return oldValue ~= zoomLevel
end

-- public functions
function init()
    connect(g_game, {
        onGameStart = online,
        onGameEnd = offline,
        onPingBack = updatePing
    })
    connect(g_app, {
        onFps = updateFps
    })

    topMenu = g_ui.displayUI('topmenu')
    extraButtonsPanel = topMenu:getChildById('extraButtonsPanel')

    setPlayersOnline(0)
    for name in pairs({ twitch = true, youtube = true, discord = true }) do
        setLiveUrl(name, Services and Services[name])
    end

    Keybind.new("UI", "Toggle Top Menu", "Ctrl+Shift+T", "")
    Keybind.bind("UI", "Toggle Top Menu", {
      {
        type = KEY_DOWN,
        callback = toggle,
      }
    })
    if g_platform.isMobile() then
        zoomInButton = modules.client_topmenu.addLeftToggleButton('zoomInButton', 'Zoom In',
            '/images/topbuttons/zoomin', function()
                setZoom(zoomLevel + 0.5)
            end)

        zoomOutButton = modules.client_topmenu.addLeftToggleButton('zoomOutButton', 'Zoom Out',
            '/images/topbuttons/zoomout', function()
                setZoom(zoomLevel - 0.5)
            end)
        updateZoomButtons()
    end
    -- module reloaded during a game
    if g_game.isOnline() then
        online()
        addEvent(hide)
    end
end

function terminate()
    disconnect(g_game, {
        onGameStart = online,
        onGameEnd = offline,
        onPingBack = updatePing
    })
    disconnect(g_app, {
        onFps = updateFps
    })

    topMenu:destroy()
    if PingWidget and not PingWidget:isDestroyed() then
        PingWidget:destroy()
        PingWidget = nil
    end
    if g_platform.isMobile() then
        if zoomInButton and not zoomOutButton:isDestroyed() then
            zoomInButton:destroy()
            zoomInButton= nil
        end
        if zoomOutButton and not zoomOutButton:isDestroyed() then
            zoomOutButton:destroy()
            zoomOutButton= nil
        end
    end

    Keybind.delete("UI", "Toggle Top Menu")
end

function hide()
    topMenu:hide()
    modules.game_interface.getRootPanel():addAnchor(AnchorTop, 'parent', AnchorTop)
end

function show()
    topMenu:show()
    topMenu:raise()
    topMenu:focus()
    if modules.game_interface.currentViewMode == 2 then
        modules.game_interface.getRootPanel():addAnchor(AnchorTop, 'topMenu', AnchorBottom)
    end
end

function online()
    topMenu:getChildById('logoutButton'):setTooltip(tr('Logout'))

    addEvent(function()
        -- the bar itself leaves with the start screen (EnterGame.hidePanels, onMapReady)
        local showPing = modules.client_options.getOption('showPing')

        if not PingWidget then
            PingWidget = g_ui.loadUI("pingFps", modules.game_interface.getMapPanel())
            pingImg = PingWidget:recursiveGetChildById('pingIcon')
            pingText = PingWidget:recursiveGetChildById('pingText')
            fpsText = PingWidget:recursiveGetChildById('fpsText')
            -- the icon is not phantom (it carries the tooltip) and sits on the map: an item dropped on it
            -- falls on the map, as in the official client (Tooltip.qml only watches the hover)
            pingImg.onDrop = function(_, widget, mousePos)
                local map = modules.game_interface.getMapPanel()
                if map and map.onDrop then
                    return map:onDrop(widget, mousePos)
                end
                return false
            end
            -- no answer yet: "Measuring lag..." with the high icon (FpsLatencyIndicator.qml MEASURING_LATENCY)
            applyLatency(pingImg, pingText, -1)
        end

        local pingVisible = showPing
        pingText:setVisible(pingVisible)
        pingImg:setVisible(pingVisible)

        fpsText:setVisible(modules.client_options.getOption('showFps'))
    end)
end

function offline()
    topMenu:getChildById('logoutButton'):setTooltip(tr('Quit'))
    if pingText then
        pingText:hide()
        pingImg:hide()
    end
end

function updateFps(fps, exactFps)
    if fpsText and fpsText:isVisible() and g_game.isOnline() then
        fpsText:setText(string.format('%.2f fps', exactFps or fps))
    end
end

-- FpsLatencyIndicator.qml: state low/medium/high/measuring; measuring uses the high icon
-- (rcc images/latency/*.png, 15x15)
LATENCY_IMAGES = {
    low = '/images/latency/latency-low',
    medium = '/images/latency/latency-medium',
    high = '/images/latency/latency-high',
    measuring = '/images/latency/latency-high'
}
-- client.en.qm latency_low/latency_medium/latency_high/latency_measuring
LATENCY_NAMES = { low = 'Low lag', medium = 'Medium lag', high = 'High lag', measuring = 'Measuring lag...' }
-- ASSUMED(15.40): the official thresholds are not in the QML; 250 and 500 ms kept from this client
LATENCY_MEDIUM_MS = 250
LATENCY_HIGH_MS = 500

function getLatencyState(ping)
    if not ping or ping < 0 then
        return 'measuring'
    elseif ping >= LATENCY_HIGH_MS then
        return 'high'
    elseif ping >= LATENCY_MEDIUM_MS then
        return 'medium'
    end
    return 'low'
end

-- %L2 of latency_text: the number with the thousands separator of the English locale
local function formatLatency(value)
    local text = tostring(math.floor(value))
    local formatted
    repeat
        text, formatted = text:gsub('^(%d+)(%d%d%d)', '%1,%2')
    until formatted == 0
    return text
end

-- latency_text '%1 (%L2 ms)' in every state, MEASURING_LATENCY included (FpsLatencyIndicator.qml).
-- ASSUMED(15.40): while measuring there is no answer yet, so the value shown is 0.
function getLatencyText(ping)
    local state = getLatencyState(ping)
    local value = state == 'measuring' and 0 or ping
    return tr('%s (%s ms)', tr(LATENCY_NAMES[state]), formatLatency(value))
end

-- icon, its tooltip and the text show the same thing (FpsLatencyIndicator.qml latencyDisplay.text = latencyTooltip.text)
function applyLatency(icon, label, ping)
    local text = getLatencyText(ping)
    icon:setImageSource(LATENCY_IMAGES[getLatencyState(ping)])
    icon:setTooltip(text)
    label:setText(text)
end

function updatePing(ping)
    if pingText and pingText:isVisible() then
        applyLatency(pingImg, pingText, ping)
    end
end

function setPingVisible(enable)
    if pingText then
        pingText:setVisible(enable)
        pingImg:setVisible(enable)
    end
end

function setFpsVisible(enable)
    if fpsText then
        fpsText:setVisible(enable)
    end
end

local function setLiveCount(section, id, value)
    topMenu:getChildById(section):getChildById(id):setText(tostring(value or 0))
end

-- live_info_players_online '%1 Players online'; 0 until the server answers
function setPlayersOnline(value)
    local section = topMenu:getChildById('playersOnline')
    local label = section:getChildById('playersOnlineLabel')
    label:setText(tr('%s Players online', tostring(value or 0)))
    label:setWidth(label:getTextSize().width)
    -- icon 11, marginRelated 5 and the text, centred together
    section:setWidth(16 + label:getWidth())
end

function setTwitchStreams(value)
    setLiveCount('twitchInfo', 'streams', value)
end

function setTwitchViewers(value)
    setLiveCount('twitchInfo', 'viewers', value)
end

function setYoutubeStreams(value)
    setLiveCount('youtubeInfo', 'streams', value)
end

function setYoutubeViewers(value)
    setLiveCount('youtubeInfo', 'viewers', value)
end

function setDiscordStreams(value)
    setLiveCount('discordInfo', 'streams', value)
end

-- name: twitch, youtube or discord. No address keeps the one in use
function setLiveUrl(name, url)
    if type(url) == 'string' and url ~= '' then
        liveUrls[name] = url
    end
    if name == 'discord' then
        topMenu:getChildById('discordInfo'):setVisible(liveUrls.discord ~= nil)
        topMenu:getChildById('discordInfo'):getChildById('viewers'):hide()
        topMenu:getChildById('discordInfo'):getChildById('viewersIcon'):hide()
    end
end

function setLinkYoutube(value)
    setLiveUrl('youtube', value)
end

function setLinkDiscord(value)
    setLiveUrl('discord', value)
end

function openTwitch()
    g_platform.openUrl(liveUrls.twitch)
end

function openYoutube()
    g_platform.openUrl(liveUrls.youtube)
end

function openDiscord()
    if liveUrls.discord then
        g_platform.openUrl(liveUrls.discord)
    end
end

-- the official buttons of the bar empty the login fields (gamewindow.qml clearLoginMask), except "Mute Anthem"
local function clearLoginMask()
    if EnterGame and not g_game.isOnline() then
        EnterGame.clearLoginMask()
    end
end

function manageAccountPressed()
    CharacterList.manageAccount()
    clearLoginMask()
end

-- the official button opens the launcher, which this client does not have: the address of init.lua takes its place
function manageClientsPressed()
    local url = Services and Services.manageClients
    if url and url ~= '' then
        g_platform.openUrl(url)
    else
        displayInfoBox(tr('Information'), tr('Client download URL not configured. Please contact the server administrator.'))
    end
    clearLoginMask()
end

function optionsPressed()
    modules.client_options.toggle()
    clearLoginMask()
end

function quitPressed()
    clearLoginMask()
    if modules.game_interface then
        modules.game_interface.tryLogout()
    else
        g_app.exit()
    end
end

function addLeftButton(id, description, icon, callback, front)
    return addButton(id, description, icon, callback, extraButtonsPanel, false, front)
end

function addLeftToggleButton(id, description, icon, callback, front)
    return addButton(id, description, icon, callback, extraButtonsPanel, true, front)
end

function addRightButton(id, description, icon, callback, front)
    return addButton(id, description, icon, callback, extraButtonsPanel, false, front)
end

function addRightToggleButton(id, description, icon, callback, front)
    return addButton(id, description, icon, callback, extraButtonsPanel, true, front)
end

function addLeftGameButton(id, description, icon, callback, front, index)
    if not g_modules.getModule("game_mainpanel"):isLoaded() then
        -- Temp fix. game_mainpanel is not loaded if called from a client_XXX.
        scheduleEvent(function()
            return modules.game_mainpanel.addSpecialToggleButton(id, description, icon, callback, front, index)
        end, 100)
    else
        return modules.game_mainpanel.addSpecialToggleButton(id, description, icon, callback, front, index)

    end
end

function addLeftGameToggleButton(id, description, icon, callback, front, index)
    if not g_modules.getModule("game_mainpanel"):isLoaded() then
        -- Temp fix. game_mainpanel is not loaded if called from a client_XXX.
        scheduleEvent(function()
            return modules.game_mainpanel.addSpecialToggleButton(id, description, icon, callback, front, index)
        end, 100)
    else
        return modules.game_mainpanel.addSpecialToggleButton(id, description, icon, callback, front, index)

    end
end

function addRightGameButton(id, description, icon, callback, front, index)
    if not g_modules.getModule("game_mainpanel"):isLoaded() then
        -- Temp fix. game_mainpanel is not loaded if called from a client_XXX.
        scheduleEvent(function()
            return modules.game_mainpanel.addToggleButton(id, description, icon, callback, front, index)
        end, 100)
    else
        return modules.game_mainpanel.addToggleButton(id, description, icon, callback, front, index)

    end
end

function addRightGameToggleButton(id, description, icon, callback, front, index)
    if not g_modules.getModule("game_mainpanel"):isLoaded() then
        -- Temp fix. game_mainpanel is not loaded if called from a client_XXX.
        scheduleEvent(function()
            return modules.game_mainpanel.addToggleButton(id, description, icon, callback, front, index)
        end, 100)
    else
        return modules.game_mainpanel.addToggleButton(id, description, icon, callback, front, index)

    end

end

function addTopRightRegularButton(id, description, icon, callback, front)
    return addButton(id, description, icon, callback, extraButtonsPanel, false, front)
end

function addTopRightToggleButton(id, description, icon, callback, front)
    return addButton(id, description, icon, callback, extraButtonsPanel, true, front)
end

function getButton(id)
    return topMenu:recursiveGetChildById(id)
end

function getTopMenu()
    return topMenu
end

function getRightGameButtonsPanel()
    return extraButtonsPanel
end

function toggle()
    if not topMenu then
        return
    end

    if topMenu:isVisible() then
        hide()
    else
        show()
    end
end

function extendedView(extendedView)
    if not topMenu then
        return
    end
    topMenu:breakAnchors()
    topMenu:addAnchor(AnchorTop, 'parent', AnchorTop)
    if extendedView then
        topMenu:show()
        topMenu:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        topMenu:addAnchor(AnchorRight, 'parent', AnchorRight)
        modules.game_interface.getRootPanel():addAnchor(AnchorTop, 'topMenu', AnchorBottom)
    else
        if g_game.isOnline() then
            topMenu:hide()
        end
        topMenu:addAnchor(AnchorHorizontalCenter, 'parent', AnchorHorizontalCenter)
        modules.game_interface.getRootPanel():addAnchor(AnchorTop, 'parent', AnchorTop)
        topMenu:setWidth(1024)
    end
    -- in the extended view the bar holds the game buttons: what belongs to the login screen goes away
    for _, id in ipairs({ 'twitchInfo', 'youtubeInfo', 'playersOnline' }) do
        topMenu:getChildById(id):setVisible(not extendedView)
    end
    topMenu:getChildById('discordInfo'):setVisible(not extendedView and liveUrls.discord ~= nil)
    for _, id in ipairs({ 'manageAccountButton', 'manageClientsButton' }) do
        local button = topMenu:getChildById(id)
        button:setVisible(not extendedView)
        button:setWidth(extendedView and 0 or 108)
    end
end

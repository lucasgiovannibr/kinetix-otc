unjustifiedPointsWindow = nil
unjustifiedPointsButton = nil
contentsPanel = nil

openPvpSituationsLabel = nil
currentSkullWidget = nil
skullTimeLabel = nil

-- period -> row of the window (bar and skull that comes next)
rows = {}

function init()
    connect(g_game, {
        onGameStart = online,
        onGameEnd = offline,
        onUnjustifiedPointsChange = onUnjustifiedPointsChange,
        onOpenPvpSituationsChange = onOpenPvpSituationsChange
    })
    connect(LocalPlayer, {
        onSkullChange = onSkullChange
    })

    unjustifiedPointsWindow = g_ui.loadUI('unjustifiedpoints')
    unjustifiedPointsWindow:disableResize()
    unjustifiedPointsWindow:setup()

    contentsPanel = unjustifiedPointsWindow:getChildById('contentsPanel')

    openPvpSituationsLabel = contentsPanel:getChildById('openPvpSituationsLabel')
    currentSkullWidget = contentsPanel:getChildById('currentSkullWidget')
    skullTimeLabel = contentsPanel:getChildById('skullTimeLabel')

    for _, period in ipairs({ 'day', 'week', 'month' }) do
        rows[period] = contentsPanel:getChildById(period .. 'Row')
    end

    -- Hide buttons as requested
    local toggleFilterButton = unjustifiedPointsWindow:recursiveGetChildById('toggleFilterButton')
    if toggleFilterButton then
        toggleFilterButton:setVisible(false)
    end
    
    local contextMenuButton = unjustifiedPointsWindow:recursiveGetChildById('contextMenuButton')
    if contextMenuButton then
        contextMenuButton:setVisible(false)
    end
    
    local newWindowButton = unjustifiedPointsWindow:recursiveGetChildById('newWindowButton')
    if newWindowButton then
        newWindowButton:setVisible(false)
    end

    -- Position lockButton where toggleFilterButton was (to the left of minimize button)
    local lockButton = unjustifiedPointsWindow:recursiveGetChildById('lockButton')
    local minimizeButton = unjustifiedPointsWindow:recursiveGetChildById('minimizeButton')
    
    if lockButton and minimizeButton then
        lockButton:breakAnchors()
        lockButton:addAnchor(AnchorTop, minimizeButton:getId(), AnchorTop)
        lockButton:addAnchor(AnchorRight, minimizeButton:getId(), AnchorLeft)
        lockButton:setMarginRight(1) -- touching, as the official buttons: the whole caption fits
        lockButton:setMarginTop(0)
    end

    if unjustifiedPointsButton then
        unjustifiedPointsButton:setOn(true)
    end

    if g_game.isOnline() then
        online()
    end
end

function terminate()
    disconnect(g_game, {
        onGameStart = online,
        onGameEnd = offline,
        onUnjustifiedPointsChange = onUnjustifiedPointsChange,
        onOpenPvpSituationsChange = onOpenPvpSituationsChange
    })
    disconnect(LocalPlayer, {
        onSkullChange = onSkullChange
    })

    unjustifiedPointsWindow:destroy()
    if unjustifiedPointsButton then
        unjustifiedPointsButton:destroy()
        unjustifiedPointsButton = nil
    end
end

function onMiniWindowOpen()
    if unjustifiedPointsButton then
        unjustifiedPointsButton:setOn(true)
    end
end

function onMiniWindowClose()
    if unjustifiedPointsButton then
        unjustifiedPointsButton:setOn(false)
    end
end

function toggle()
    if unjustifiedPointsButton:isOn() then
        unjustifiedPointsWindow:close()
        unjustifiedPointsButton:setOn(false)
    else
        if not unjustifiedPointsWindow:getParent() then
            local panel = modules.game_interface.findContentPanelAvailable(unjustifiedPointsWindow, unjustifiedPointsWindow:getMinimumHeight())
            if not panel then
                return
            end

            panel:addChild(unjustifiedPointsWindow)
        end
        unjustifiedPointsWindow:open()
        unjustifiedPointsButton:setOn(true)
    end
end

function online()
    if not unjustifiedPointsButton then
        unjustifiedPointsWindow:setupOnStart() -- load character window configuration
        unjustifiedPointsButton = modules.game_mainpanel.addToggleButton('unjustifiedPointsButton',
        tr('Unjustified Points'), '/images/options/button_frags', toggle)
        unjustifiedPointsButton:setOn(false)
    end

    refresh()
end

function offline()
    unjustifiedPointsWindow:setParent(nil, true)
end

function refresh()
    local localPlayer = g_game.getLocalPlayer()

    local unjustifiedPoints = g_game.getUnjustifiedPoints()
    onUnjustifiedPointsChange(unjustifiedPoints)

    onSkullChange(localPlayer, localPlayer:getSkull())
    onOpenPvpSituationsChange(g_game.getOpenPvpSituations())
end

function onSkullChange(localPlayer, skull)
    if not localPlayer:isLocalPlayer() then
        return
    end

    -- official texts: current_skull_tooltip, no_skull_tooltip
    if skull == SkullRed or skull == SkullBlack then
        currentSkullWidget:setSkull(getSkullImagePath(skull))
        currentSkullWidget:setTooltip(tr('This is your current skull.'))
    else
        currentSkullWidget:setSkull(nil)
        currentSkullWidget:setTooltip(tr('You currently have no red or black skull.'))
    end

    local nextSkull = getSkullImagePath(getNextSkullId(skull))
    for _, row in pairs(rows) do
        row.skull:setSkull(nextSkull)
    end
end

function onOpenPvpSituationsChange(amount)
    -- This shows the actual open PvP situations count
    local validAmount = tonumber(amount) or 0
    openPvpSituationsLabel:setText(tr('Open: %d', validAmount))
end

-- Official texts: unjustified_point_24h_tooltip, unjustified_point_7days_tooltip, unjustified_point_30days_tooltip.
local TOOLTIPS = {
    day = { 'UPs gained in 24h. %d full kill left.', 'UPs gained in 24h. %d full kills left.' },
    week = { 'UPs gained in 7 days. %d full kill left.', 'UPs gained in 7 days. %d full kills left.' },
    month = { 'UPs gained in 30 days. %d full kill left.', 'UPs gained in 30 days. %d full kills left.' }
}

-- progress: 0 to 100, as sent by the server in 0xB7 (percentage of the bar).
local function setRow(period, progress, killsLeft)
    local row = rows[period]
    killsLeft = tonumber(killsLeft) or 0
    row.bar:setProgress(progress, killsLeft)
    row:setTooltip(tr(TOOLTIPS[period][killsLeft == 1 and 1 or 2], killsLeft))
end

function onUnjustifiedPointsChange(unjustifiedPoints)
    unjustifiedPoints = unjustifiedPoints or {}

    -- official texts: skull_time_left, skull_time_left_plural; without a skull the line is not drawn
    local skullTime = tonumber(unjustifiedPoints.skullTime) or 0
    skullTimeLabel:setText(tr(skullTime > 1 and '%d days' or '%d day', skullTime))
    skullTimeLabel:setVisible(skullTime > 0)

    setRow('day', unjustifiedPoints.killsDay, unjustifiedPoints.killsDayRemaining)
    setRow('week', unjustifiedPoints.killsWeek, unjustifiedPoints.killsWeekRemaining)
    setRow('month', unjustifiedPoints.killsMonth, unjustifiedPoints.killsMonthRemaining)
end

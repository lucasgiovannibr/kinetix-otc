unjustifiedPointsWindow = nil
unjustifiedPointsButton = nil
contentsPanel = nil

openPvpSituationsLabel = nil
currentSkullWidget = nil
skullTimeLabel = nil

dayProgressBar = nil
weekProgressBar = nil
monthProgressBar = nil

dayProgressBarBackground = nil
weekProgressBarBackground = nil
monthProgressBarBackground = nil

daySkullWidget = nil
weekSkullWidget = nil
monthSkullWidget = nil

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

    -- Set the title and icon in the header elements
    local titleWidget = unjustifiedPointsWindow:getChildById('miniwindowTitle')
    if titleWidget then
        titleWidget:setText('Unjustified Points')
    else
        -- Fallback to old method if miniwindowTitle doesn't exist
        unjustifiedPointsWindow:setText('Unjustified Points')
    end

    local iconWidget = unjustifiedPointsWindow:getChildById('miniwindowIcon')
    if iconWidget then
        iconWidget:setImageSource('/images/icons/icon-unjustified-points-widget')
    end

    openPvpSituationsLabel = contentsPanel:getChildById('openPvpSituationsLabel')
    currentSkullWidget = contentsPanel:getChildById('currentSkullWidget')
    skullTimeLabel = contentsPanel:getChildById('skullTimeLabel')

    dayProgressBar = contentsPanel:getChildById('dayProgressBar')
    weekProgressBar = contentsPanel:getChildById('weekProgressBar')
    monthProgressBar = contentsPanel:getChildById('monthProgressBar')
    
    dayProgressBarBackground = contentsPanel:getChildById('dayProgressBarBackground')
    weekProgressBarBackground = contentsPanel:getChildById('weekProgressBarBackground')
    monthProgressBarBackground = contentsPanel:getChildById('monthProgressBarBackground')
    
    daySkullWidget = contentsPanel:getChildById('daySkullWidget')
    weekSkullWidget = contentsPanel:getChildById('weekSkullWidget')
    monthSkullWidget = contentsPanel:getChildById('monthSkullWidget')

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
        lockButton:setMarginRight(7)  -- Same margin as toggleFilterButton had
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

    if skull == SkullRed or skull == SkullBlack then
        currentSkullWidget:setIcon(getSkullImagePath(skull))
        currentSkullWidget:setTooltip(tr('Remaining skull time.'))
    else
        currentSkullWidget:setIcon('')
        currentSkullWidget:setTooltip(tr('You currently have no red or black skull.'))
    end

    daySkullWidget:setIcon(getSkullImagePath(getNextSkullId(skull)))
    weekSkullWidget:setIcon(getSkullImagePath(getNextSkullId(skull)))
    monthSkullWidget:setIcon(getSkullImagePath(getNextSkullId(skull)))
end

function onOpenPvpSituationsChange(amount)
    -- This shows the actual open PvP situations count
    local validAmount = tonumber(amount) or 0
    openPvpSituationsLabel:setText('Open: ' .. validAmount)
end

-- Official 15.40 (client.en.qm, unjustified_lenshelp): the bar colour depends on how many full unjustified kills are
-- left before the next skull. Green: at least 2 kills can still be made; yellow: 2 to 1 left; red: 1 or less.
-- ASSUMED(15.40): with whole numbers from 0xB7 the limits are read as >2 green, 2 yellow, <=1 red.
local function getBarImageByKillsLeft(killsLeft)
    if killsLeft <= 1 then
        return '/images/ui/unjustified-points-bar-texture-red'
    elseif killsLeft <= 2 then
        return '/images/ui/unjustified-points-bar-texture-yellow'
    end
    return '/images/ui/unjustified-points-bar-texture-green'
end

-- progress: 0 to 100, as sent by the server in 0xB7 (percentage of the bar).
local function setProgressBar(progressBar, progressBarBackground, progress, killsLeft, tooltip)
    progressBar:setTooltip(tooltip)
    progressBarBackground:setTooltip(tooltip)

    progress = math.max(0, math.min(100, tonumber(progress) or 0))
    if progress == 0 then
        progressBar:setImageSource('')
        progressBar:setVisible(false)
        return
    end

    progressBar:setVisible(true)
    progressBar:breakAnchors()
    progressBar:addAnchor(AnchorTop, progressBarBackground:getId(), AnchorTop)
    progressBar:addAnchor(AnchorLeft, progressBarBackground:getId(), AnchorLeft)
    progressBar:setWidth(math.floor(progressBarBackground:getWidth() * progress / 100))
    progressBar:setHeight(progressBarBackground:getHeight())

    progressBar:setImageSource(getBarImageByKillsLeft(killsLeft))
    progressBar:setImageBorder(1)
    progressBar:setImageBorderTop(1)
    progressBar:setImageBorderBottom(1)
end

-- Official texts: unjustified_point_24h_tooltip, unjustified_point_7days_tooltip, unjustified_point_30days_tooltip.
local function killsLeftTooltip(period, killsLeft)
    if killsLeft == 1 then
        return tr('UPs gained in %s. %d full kill left.', period, killsLeft)
    end
    return tr('UPs gained in %s. %d full kills left.', period, killsLeft)
end

function onUnjustifiedPointsChange(unjustifiedPoints)
    unjustifiedPoints = unjustifiedPoints or {}

    -- Official texts: skull_time_left ("%1 day"), skull_time_left_plural ("%1 days"), skull_time_left_tooltip.
    local skullTime = tonumber(unjustifiedPoints.skullTime) or 0
    if skullTime == 1 then
        skullTimeLabel:setText(tr('%d day', skullTime))
    else
        skullTimeLabel:setText(tr('%d days', skullTime))
    end
    if skullTime == 0 then
        skullTimeLabel:setTooltip(tr('You currently have no red or black skull.'))
    else
        skullTimeLabel:setTooltip(tr('Remaining skull time.'))
    end

    local dayLeft = tonumber(unjustifiedPoints.killsDayRemaining) or 0
    local weekLeft = tonumber(unjustifiedPoints.killsWeekRemaining) or 0
    local monthLeft = tonumber(unjustifiedPoints.killsMonthRemaining) or 0

    setProgressBar(dayProgressBar, dayProgressBarBackground, unjustifiedPoints.killsDay, dayLeft,
                   killsLeftTooltip('24h', dayLeft))
    setProgressBar(weekProgressBar, weekProgressBarBackground, unjustifiedPoints.killsWeek, weekLeft,
                   killsLeftTooltip('7 days', weekLeft))
    setProgressBar(monthProgressBar, monthProgressBarBackground, unjustifiedPoints.killsMonth, monthLeft,
                   killsLeftTooltip('30 days', monthLeft))
end

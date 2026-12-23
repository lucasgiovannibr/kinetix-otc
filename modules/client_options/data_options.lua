-- channel of the engine each volume slider rules; the gain is the slider times the master volume
local soundVolumeChannels = {
    soundMusic = 'Music',
    soundAmbience = 'Ambient',
    soundItems = 'Item',
    soundEventVolume = 'Event',
    soundUI = 'SoundUI',
    battleSoundOwnBattle = 'OwnBattles',
    battleSoundOtherPlayers = 'OthersPlayers',
    battleSoundCreature = 'Creature'
}

-- "Frame Rate Limit:" of OptionsPageGraphics.qml: minimumValue 10, maximumValue 200
local FRAME_RATE_LIMIT_MIN = 10
local FRAME_RATE_LIMIT_MAX = 200

local function clampFrameRateLimit(value)
    value = tonumber(value) or FRAME_RATE_LIMIT_MAX
    return math.max(FRAME_RATE_LIMIT_MIN, math.min(FRAME_RATE_LIMIT_MAX, value))
end

local function applySoundVolumes(options)
    if not g_sounds then
        return
    end

    local master = options.soundMaster.value / 100
    local gains = {}
    for key, channelName in pairs(soundVolumeChannels) do
        gains[channelName] = options[key].value / 100
    end
    for channelName, channelId in pairs(SoundChannels) do
        local channel = g_sounds.getChannel(channelId)
        if channel then
            channel:setGain((gains[channelName] or 1) * master)
        end
    end
end

local function refreshArcs()
    local healthCircle = modules.game_healthcircle
    if healthCircle and healthCircle.refreshArcs then
        healthCircle.refreshArcs()
    end
end

-- official rules (FUN_140704f10, FUN_140705710, CreatureHUD.qml): the first box of each column turns everything of that
-- group off and keeps the marks of the others; Show Bars is for health, mana and harmony under the name, not for the arcs
local function refreshHud(_, options, _, panels)
    local function flags(master, parts)
        local value = 0
        for key, flag in pairs(parts) do
            if options[master].value and options[key].value then
                value = value + flag
            end
        end
        return value
    end

    local own = flags('playerHudEnabled', { playerShowName = HudFlags.Name, playerShowMarks = HudFlags.Marks })
    local bars = flags('playerHudEnabled', {
        playerShowHealth = HudFlags.HealthBar, displayMana = HudFlags.ManaBar, displayHarmony = HudFlags.Harmony
    })
    local creatures = flags('creatureHudEnabled', {
        displayNames = HudFlags.Name, displayHealth = HudFlags.HealthBar, creatureShowMarks = HudFlags.Marks,
        creatureShowNpcIcon = HudFlags.NpcIcon
    })
    panels.gameMapPanel:setHudFlags(own + (options.playerHudShowBars.value and bars or 0), creatures)

    local healthCircle = modules.game_healthcircle
    if healthCircle and healthCircle.refreshHudShown then
        healthCircle.refreshHudShown()
    end

    for column, master in pairs({ ownHud = 'playerHudEnabled', otherHud = 'creatureHudEnabled' }) do
        for i, line in ipairs(panels.interfaceHUD:recursiveGetChildById(column):getChildren()) do
            line:setEnabled(i == 1 or options[master].value)
        end
    end

    if g_gameConfig.isDrawingInformationByWidget() then
        modules.game_creatureinformation.toggleInformation()
    end
end

-- the time and the level also change in the lines already written in the chat
-- Game Window rows that only count with Show Messages (enabled: showMessages.checked)
local SCREEN_MESSAGE_OPTIONS = { 'showPrivateMessagesOnScreen', 'showPotionMessagesOnScreen', 'showOwnSpellsOnScreen',
    'showOthersSpellsOnScreen', 'showHotkeyUsageOnScreen', 'showLootMessagesOnScreen', 'showBoostedCreatureOnScreen',
    'showOfflineTrainingOnScreen', 'showStoreMessagesOnScreen' }

local function refreshConsoleLines()
    local console = modules.game_console
    if console and console.refreshLines then
        console.refreshLines()
    end
end

-- official: the boxes under "Spells" and "Console Messages" are only disabled with it and keep their marks
local function soundParentCheck(panelName, childId)
    return {
        value = true,
        action = function(value, options, controller, panels, extraWidgets)
            panels[panelName]:recursiveGetChildById(childId):setEnabled(value)
        end
    }
end

local function soundVolume(value, onChange)
    return {
        value = value,
        action = function(newValue, options, controller, panels, extraWidgets)
            if onChange then
                onChange(newValue > 0, panels)
            end
            applySoundVolumes(options)
        end
    }
end

-- OptionsPageControls.qml: below 250 ms the slider text and the "i" are orange, below 50 ms red; nothing while the
-- default delay is used. The colours are states of KeyboardDelaySlider (styles/controls/general.otui)
local function updateKeyboardDelayWarning(options, panels)
    local slider = panels.generalPanel:recursiveGetChildById('keyboardDelay')
    local delay = options.keyboardDelay.value
    local critical = delay < 50
    slider:setOn(delay < 250)
    slider:setChecked(critical)
    if options.useDefaultKeyDelay.value or delay >= 250 then
        slider:setGuiHelp(nil)
        return
    end
    slider:setGuiHelp(critical and tr('The selected keyboard delay is very low. It is very likely that you will experience problems moving your character.') or tr('The selected keyboard delay is quite low. It is possible that you experience problems moving your character.'))
    slider.guiHelp:setImageSource(critical and '/images/icons/show-gui-help-red' or
        '/images/icons/show-gui-help-orange')
end

-- "Allow All to Inspect Me" (OptionsPageGameplay.qml allowAllToInspectPlayer) goes to the server in 0xCE
-- INSPECTPLAYER, action 6 (on) or 7 (off), when it changes and at each login (client.exe 14045a230 and 1406f01c0)
local function sendAllowAllToInspect(value)
    if g_game.isOnline() then
        g_game.inspectCharacter(0, value and InspectPlayerAction.AllowAll or InspectPlayerAction.RevokeAll)
    end
end

-- "Always turn towards the direction of movement" is the option 0 of 0x2E SETCLIENTOPTIONS (ClientOptionSetMovement),
-- sent when it changes and at each login (client.exe 14045a3b0): the server turns the character when a step is refused
local CLIENT_OPTION_MOVEMENT = 0

local function sendAlwaysTurn(value)
    if g_game.isOnline() then
        g_game.sendClientOption(CLIENT_OPTION_MOVEMENT, value and true or false)
    end
end

-- the default of each option is the factory value of client.exe (table filled by 1400f9420)
-- "Show Expiry On Unused Items" only makes sense with the expiry shown somewhere
local function updateExpiryOnUnused(options, panels)
    panels.interface:recursiveGetChildById('showExpiryOnUnusedItems'):setEnabled(options.showExpiryInInvetory.value or
        options.showExpiryInContainers.value)
end

return {
    allowAllToInspectPlayer           = {
        value = false,
        action = function(value, options, controller, panels, extraWidgets)
            sendAllowAllToInspect(value)
        end
    },
    vsync                             = {
        value = false,
        action = function(value, options, controller, panels, extraWidgets)
            g_window.setVerticalSync(value)
        end
    },
    showFps                           = {
        value = false,
        action = function(value, options, controller, panels, extraWidgets)
            modules.client_topmenu.setFpsVisible(value)
        end
    },
    showPing                          = {
        value = false,
        action = function(value, options, controller, panels, extraWidgets)
            modules.client_topmenu.setPingVisible(value)
        end
    },
    fullscreen                        = {
        value = false,
        action = function(value, options, controller, panels, extraWidgets)
            g_window.setFullscreen(value)
        end
    },
    classicControl                    = {
        value = g_platform.isMobile() and true or false,
        action = function(value, options, controller, panels, extraWidgets)
            -- Update the mouseControlMode based on this option
            -- 0 = Regular Controls, 1 = Classic Controls, 2 = Left Smart-Click
            local mouseControlMode = 0
            if value == true then
                mouseControlMode = 1 -- Classic Controls
            elseif options.smartLeftClick.value == true then
                mouseControlMode = 2 -- Left Smart-Click
            else
                mouseControlMode = 0 -- Regular Controls
            end
            
            -- Update the value in options table first
            options.mouseControlMode.value = mouseControlMode
            
            -- Then update settings
            g_settings.set('mouseControlMode', mouseControlMode)
            
            -- Update loot control visibility (only visible for Classic Controls)
            local lootControlModeCombobox = panels.generalPanel:recursiveGetChildById('lootControlMode')
            if lootControlModeCombobox then
                lootControlModeCombobox:setVisible(mouseControlMode == 1)
            end
            
            -- Update the combobox UI
            local mouseControlModeCombobox = panels.generalPanel:recursiveGetChildById('mouseControlMode')
            if mouseControlModeCombobox then
                mouseControlModeCombobox:setCurrentOption(mouseControlMode, true)
            end
        end
    },
    smartLeftClick                    = {
        value = false,
        action = function(value, options, controller, panels, extraWidgets)
            -- Update the mouseControlMode based on this option
            -- 0 = Regular Controls, 1 = Classic Controls, 2 = Left Smart-Click
            local mouseControlMode = 0
            if options.classicControl.value == true then
                mouseControlMode = 1 -- Classic Controls
            elseif value == true then
                mouseControlMode = 2 -- Left Smart-Click
            else
                mouseControlMode = 0 -- Regular Controls
            end
            
            -- Update the value in options table first
            options.mouseControlMode.value = mouseControlMode
            
            -- Then update settings
            g_settings.set('mouseControlMode', mouseControlMode)
            
            -- Update loot control visibility (only visible for Classic Controls)
            local lootControlModeCombobox = panels.generalPanel:recursiveGetChildById('lootControlMode')
            if lootControlModeCombobox then
                lootControlModeCombobox:setVisible(mouseControlMode == 1)
            end
            
            -- Update the combobox UI
            local mouseControlModeCombobox = panels.generalPanel:recursiveGetChildById('mouseControlMode')
            if mouseControlModeCombobox then
                mouseControlModeCombobox:setCurrentOption(mouseControlMode, true)
            end
        end
    },
    mouseControlMode                  = {
        value = 0, -- Default to "Regular Controls"
        action = function(value, options, controller, panels, extraWidgets)
            -- Update the underlying options values first
            -- 0 = Regular Controls, 1 = Classic Controls, 2 = Left Smart-Click
            if value == 0 then
                options.classicControl.value = false
                options.smartLeftClick.value = false
                g_settings.set('classicControl', false)
                g_settings.set('smartLeftClick', false)
            elseif value == 1 then
                options.classicControl.value = true
                options.smartLeftClick.value = false
                g_settings.set('classicControl', true)
                g_settings.set('smartLeftClick', false)
            elseif value == 2 then
                options.classicControl.value = false
                options.smartLeftClick.value = true
                g_settings.set('classicControl', false)
                g_settings.set('smartLeftClick', true)
            end
            
            addEvent(function() modules.client_options.updateMouseHelp() end)

            -- Schedule UI updates to ensure they happen after value updates
            scheduleEvent(function()
                -- Update the mouseControlMode combobox
                local mouseControlModeCombobox = panels.generalPanel:recursiveGetChildById('mouseControlMode')
                if mouseControlModeCombobox then
                    -- Force the combobox to select the right option
                    for i = 0, 2 do
                        if i == value then
                            mouseControlModeCombobox:setCurrentOptionByData(i)
                            break
                        end
                    end
                end
                
                -- Update loot control mode visibility (only visible for Classic Controls)
                local lootControlModeCombobox = panels.generalPanel:recursiveGetChildById('lootControlMode')
                if lootControlModeCombobox then
                    lootControlModeCombobox:setVisible(value == 1)
                end
            end, 50)
        end
    },
    lootControlMode                   = {
        value = 0, -- Default to "Loot: Right"
        action = function(value, options, controller, panels, extraWidgets)
            addEvent(function() modules.client_options.updateMouseHelp() end)

            -- We need a small delay to ensure the UI updates correctly
            scheduleEvent(function()
                -- Update the lootControlMode combobox - get it fresh each time
                local lootControlModeCombobox = panels.generalPanel:recursiveGetChildById('lootControlMode')
                if lootControlModeCombobox then
                    -- Force the combobox to select the right option
                    for i = 0, 2 do
                        if i == value then
                            lootControlModeCombobox:setCurrentOptionByData(i)
                            break
                        end
                    end
                end
            end, 50)
        end
    },
    returnDisablesChat                = false,
    -- Quick Loot Nearby Corpses (OptionsPageGameplay.qml quickLootAllCorpsesInArea): the quick loot on a corpse of
    -- the map sends 0x8F variant 1 when on and 0 when off (game_interface)
    quickLootAllCorpsesInArea         = true,
    smartWalk                         = false,
    autoChaseOverride                 = true,
    -- the Store asks before buying; "Do not show this dialog again!" turns it off
    confirmStorePurchases             = true,
    talkOnRightClick                  = false,
    moveStack                         = {
        value = false,
        action = function(value, options, controller, panels, extraWidgets)
            panels.generalPanel:recursiveGetChildById('holdCtrlStack'):setChecked(not value)
        end
    },
    useDefaultKeyDelay                = {
        value = true,
        action = function(value, options, controller, panels, extraWidgets)
            local widget = panels.generalPanel:recursiveGetChildById('useDefaultKeyDelay')
            widget:setChecked(value)
            panels.generalPanel:recursiveGetChildById('keyboardDelay'):setEnabled(not value)
            updateKeyboardDelayWarning(options, panels)
            if modules.game_walk then
                addEvent(function() modules.game_walk.applyKeyboardSettings() end)
            end
        end
    },
    keyboardDelay                     = {
        value = 250,
        action = function(value, options, controller, panels, extraWidgets)
            updateKeyboardDelayWarning(options, panels)
            if modules.game_walk then
                addEvent(function() modules.game_walk.applyKeyboardSettings() end)
            end
        end
    },
    rotateWithCtrl                    = {
        value = true,
        action = function(value, options, controller, panels, extraWidgets)
            panels.generalPanel:recursiveGetChildById('rotateWithCtrl'):setChecked(value)
            if modules.game_walk then
                addEvent(function() modules.game_walk.applyKeyboardSettings() end)
            end
        end
    },
    rotateWithShift                   = {
        value = false,
        action = function(value, options, controller, panels, extraWidgets)
            panels.generalPanel:recursiveGetChildById('rotateWithShift'):setChecked(value)
            if modules.game_walk then
                addEvent(function() modules.game_walk.applyKeyboardSettings() end)
            end
        end
    },
    rotateWithAlt                     = {
        value = false,
        action = function(value, options, controller, panels, extraWidgets)
            panels.generalPanel:recursiveGetChildById('rotateWithAlt'):setChecked(value)
            if modules.game_walk then
                addEvent(function() modules.game_walk.applyKeyboardSettings() end)
            end
        end
    },
    showStatusMessagesInConsole       = true,
    showEventMessagesInConsole        = true,
    showInfoMessagesInConsole         = true,
    showTimestampsInConsole           = {
        value = true,
        action = function(value, options, controller, panels)
            panels.interfaceConsole:recursiveGetChildById('showTimestampsSeconds'):setEnabled(value)
            refreshConsoleLines()
        end
    },
    showLevelsInConsole               = { value = true, action = refreshConsoleLines },
    -- names of the official options set (OptionsPage*.qml); the defaults keep what the client did before them
    openNewPrivateMessagesInNewTab    = false,
    showTimestampsSeconds             = { value = false, action = refreshConsoleLines },
    showLinkCopyWarning               = true,
    alwaysTurnTowardsMoveDirection    = {
        value = false,
        action = function(value, options, controller, panels, extraWidgets)
            sendAlwaysTurn(value)
        end
    },
    askBeforeStowContainerContent     = true,
    askBeforeSortContainerRecursive   = true,
    askBeforeMoveContainerContentToManagedContainersRecursive = true,
    -- the same setting as the "Stay logged in" box of the login window
    stayLoggedInByDefault             = {
        value = g_settings.getBoolean('staylogged', true),
        action = function(value, options, controller, panels, extraWidgets)
            g_settings.set('staylogged', value)
            if EnterGame and EnterGame.setStayLogged then
                EnterGame.setStayLogged(value)
            end
        end
    },
    showOthersStatusMessagesInConsole = true,
    -- Game Window: what is shown over the map (game_textmessage.isShownOnScreen)
    showPrivateMessagesOnScreen       = true,
    showPotionMessagesOnScreen        = true,
    showOwnSpellsOnScreen             = true,
    showOthersSpellsOnScreen          = true,
    showHotkeyUsageOnScreen           = true,
    showLootMessagesOnScreen          = true,
    showBoostedCreatureOnScreen       = true,
    showOfflineTrainingOnScreen       = true,
    showStoreMessagesOnScreen         = true,
    showHighlightedUnderline          = {
        value = false,
        action = function(value, options, controller, panels, extraWidgets)
            local settings = g_settings.getNode('game_console') or {}
            settings.showHighlightedUnderline = value
            g_settings.setNode('game_console', settings)
            if modules and modules.game_console and modules.game_console.setShowHighlightedUnderline then
                modules.game_console.setShowHighlightedUnderline(value)
            end
        end
    },
    -- client.exe 15.40: CHAT/maxChatBacklogLength, default 1000
    consoleMaxLines                   = {
        value = 1000,
        action = function(value, options, controller, panels, extraWidgets)
            if modules and modules.game_console and modules.game_console.setMaxLines then
                modules.game_console.setMaxLines(value)
            end
        end
    },
    showOutfitsOnList                 = {
        value = true,
        action = function(value, options, controller, panels, extraWidgets)
            CharacterList.updateCharactersAppearances(value)
        end
    },
    openMaximized                     = false,
    -- OptionsPageGraphics.qml l.204-216: "Frame Rate Limit:" from 10 to 200, disabled while "No Frame Rate Limit" is
    -- checked; only the box turns the limit off
    noFrameLimit                      = {
        value = false,
        action = function(value, options, controller, panels, extraWidgets)
            panels.graphicsPanel:recursiveGetChildById('backgroundFrameRate'):setEnabled(not value)
            local rate = options.backgroundFrameRate
            rate = type(rate) == 'table' and rate.value or rate
            g_app.setMaxFps(value and 0 or clampFrameRateLimit(rate))
        end
    },
    backgroundFrameRate               = {
        value = 60,
        action = function(value, options, controller, panels, extraWidgets)
            local unlimited = options.noFrameLimit
            if type(unlimited) == 'table' then
                unlimited = unlimited.value
            end
            g_app.setMaxFps(unlimited and 0 or clampFrameRateLimit(value))
        end
    },
    -- Kept only so g_sounds.setAudioEnabled has a persisted default at client startup;
    -- muting/unmuting at runtime is handled by the master volume slider (see soundMaster below).
    enableAudio                       = true,
    enableLights                      = {
        value = true,
        action = function(value, options, controller, panels, extraWidgets)
            panels.gameMapPanel:setDrawLights(value)
            for _, id in ipairs({ 'ambientLight', 'shadowFloorIntensity', 'lightAttenuationCloudsIndoor' }) do
                panels.graphicsEffectsPanel:recursiveGetChildById(id):setEnabled(value)
            end
        end
    },
    limitVisibleDimension             = {
        value = false,
        action = function(value, options, controller, panels, extraWidgets)
            panels.gameMapPanel:setLimitVisibleDimension(value)
        end
    },
    floatingEffect                    = {
        value = false,
        action = function(value, options, controller, panels, extraWidgets)
            g_map.setFloatingEffect(value)
        end
    },
    ambientLight                      = {
        value = 25,
        action = function(value, options, controller, panels, extraWidgets)
            panels.gameMapPanel:setMinimumAmbientLight(value / 100)
            panels.gameMapPanel:setDrawLights(options.enableLights.value)
        end
    },
    -- HUD over the own character and over the other creatures
    playerHudEnabled                  = { value = true, action = refreshHud },
    playerHudShowBars                 = { value = true, action = refreshHud },
    playerShowName                    = { value = true, action = refreshHud },
    playerShowHealth                  = { value = true, action = refreshHud },
    displayMana                       = { value = true, action = refreshHud },
    playerShowMarks                   = { value = true, action = refreshHud },
    displayHarmony                    = { value = true, action = refreshHud },
    playerHudHarmonyLeft              = {
        value = true,
        action = function()
            refreshArcs()
            local healthCircle = modules.game_healthcircle
            if healthCircle and healthCircle.refreshHarmonySide then
                healthCircle.refreshHarmonySide()
            end
        end
    },
    playerHudArcSize                  = { value = 'default', action = refreshArcs },
    playerHudArcDistance              = { value = 25, action = refreshArcs },
    playerHudArcOpacity               = { value = 100, action = refreshArcs },
    creatureHudEnabled                = { value = true, action = refreshHud },
    displayNames                      = { value = true, action = refreshHud },
    displayHealth                     = { value = true, action = refreshHud },
    creatureShowMarks                 = { value = true, action = refreshHud },
    creatureShowNpcIcon               = { value = true, action = refreshHud },
    -- damage, healing and experience numbers over the heads
    showTextualEffects                = {
        value = true,
        action = function(value)
            g_app.setDrawTexts(value)
        end
    },
    displayText                       = {
        value = true,
        action = function(value, options, controller, panels, extraWidgets)
            for _, id in ipairs(SCREEN_MESSAGE_OPTIONS) do
                panels.gameWindow:recursiveGetChildById(id):setEnabled(value)
            end
        end
    },
    walkTurnDelay                     = {
        value = 100,
        action = function(value, options, controller, panels, extraWidgets)
        end
    },
    walkTeleportDelay                 = {
        value = 50,
        action = function(value, options, controller, panels, extraWidgets)
        end
    },
    walkStairsDelay                   = {
        value = 50,
        action = function(value, options, controller, panels, extraWidgets)
        end
    },
    hotkeyDelay                       = {
        value = 70,
        action = function(value, options, controller, panels, extraWidgets)
        end
    },
    crosshair                         = {
        value = 'default',
        action = function(value, options, controller, panels, extraWidgets)
            local crossPath = '/images/game/crosshair/'
            local newValue = value
            if newValue == 'disabled' then
                newValue = nil
            end

            panels.gameMapPanel:setCrosshairTexture(newValue and crossPath .. newValue or nil)
            panels.interface:recursiveGetChildById('crosshair'):setCurrentOptionByData(newValue, true)
        end
    },
    nativeCursor = {
        value = false,
        action = function(value, options, controller, panels, extraWidgets)
            if value then
                -- Disable animated cursor when native cursor is enabled
                if options.showAnimatedCursor.value then
                    options.showAnimatedCursor.value = false
                    g_settings.set('showAnimatedCursor', false)
                    panels.gameMapPanel:setCursorAnimations(false)
                    -- Update the UI checkbox
                    local widget = panels.interface:recursiveGetChildById('showAnimatedCursor')
                    if widget then
                        widget:setChecked(false)
                    end
                end
                -- Set native cursor mode flag
                g_mouse.setUseNativeCursor(true)
                -- Push cursor to mark as changed (prevents game from overriding)
                g_mouse.pushCursor('window')
                -- Then restore to native Windows cursor
                g_window.restoreMouseCursor()
            else
                g_mouse.setUseNativeCursor(false)
                g_mouse.popCursor('window')
            end
        end
    },
    enableHighlightMouseTarget        = {
        value = true,
        action = function(value, options, controller, panels, extraWidgets)
            panels.gameMapPanel:setDrawHighlightTarget(value)
        end
    },
    showAnimatedCursor = {
        value = true,
        action = function(value, options, controller, panels, extraWidgets)
            if value then
                -- Disable native cursor when animated cursor is enabled
                if options.nativeCursor.value then
                    options.nativeCursor.value = false
                    g_settings.set('nativeCursor', false)
                    g_mouse.popCursor('window')
                    -- Update the UI checkbox
                    local widget = panels.interface:recursiveGetChildById('nativeCursor')
                    if widget then
                        widget:setChecked(false)
                    end
                end
            end
            panels.gameMapPanel:setCursorAnimations(value)
        end
    },
    -- the same cursors two times larger; the cursor of the system keeps its size
    showBigCursor       = {
        value = false,
        action = function(value, options, controller, panels, extraWidgets)
            g_mouse.setBigCursor(value)
        end
    },
    showDragIcon        = {
        value = true,
    },
    antialiasingMode                  = {
        value = 2,
        action = function(value, options, controller, panels, extraWidgets)
            panels.gameMapPanel:setAntiAliasingMode(value)
            panels.graphicsPanel:recursiveGetChildById('antialiasingMode'):setCurrentOptionByData(value, true)
        end
    },
    -- project feature (not in the official client): the filter replaces the antialiasing, which waits disabled
    hdMode                            = {
        value = false,
        action = function(value, options, controller, panels, extraWidgets)
            if not panels.gameMapPanel.setHDMode then return end -- executable from before 2026-12-15
            panels.gameMapPanel:setHDMode(value)
            panels.graphicsPanel:recursiveGetChildById('antialiasingMode'):setEnabled(not value)
        end
    },
    shadowFloorIntensity              = {
        value = 80,
        action = function(value, options, controller, panels, extraWidgets)
            panels.gameMapPanel:setShadowFloorIntensity(1 - (value / 100))
        end
    },
    -- official: each point takes 0.5 % of the world light under the clouds (0 is off, 50 from the factory)
    lightAttenuationCloudsIndoor      = {
        value = 50,
        action = function(value, options, controller, panels, extraWidgets)
            if not panels.gameMapPanel.setLightAttenuation then return end -- executable from before 2026-12-20
            panels.gameMapPanel:setLightAttenuation(1 - value * 0.005)
        end
    },
    optimizeFps                       = {
        value = true,
        action = function(value, options, controller, panels, extraWidgets)
            g_app.optimize(value)
        end
    },
    forceEffectOptimization           = {
        value = false,
        action = function(value, options, controller, panels, extraWidgets)
            g_app.forceEffectOptimization(value)
        end
    },
    drawEffectOnTop                   = {
        value = false,
        action = function(value, options, controller, panels, extraWidgets)
            g_app.setDrawEffectOnTop(value)
        end
    },
    floorViewMode                     = {
        value = 1,
        action = function(value, options, controller, panels, extraWidgets)
            panels.gameMapPanel:setFloorViewMode(value)
            panels.graphicsPanel:recursiveGetChildById('floorViewMode'):setCurrentOptionByData(value, true)

            local fadeMode = value == 1
            panels.graphicsPanel:recursiveGetChildById('floorFading'):setEnabled(fadeMode)
        end
    },
    floorFading                       = {
        value = 500,
        action = function(value, options, controller, panels, extraWidgets)
            panels.gameMapPanel:setFloorFading(tonumber(value))
        end
    },
    asyncTxtLoading                   = {
        value = false,
        action = function(value, options, controller, panels, extraWidgets)
            if g_game.isUsingProtobuf() then
                value = true
            elseif g_app.isEncrypted() then
                local asyncWidget = panels.graphicsPanel:recursiveGetChildById('asyncTxtLoading')
                asyncWidget:setEnabled(false)
                asyncWidget:setChecked(false)
                return
            end

            g_app.setLoadingAsyncTexture(value)
        end
    },
    hudScale                          = {
        event = nil,
        value = g_platform.isMobile() and 2 or 0,
        action = function(value, options, controller, panels, extraWidgets)
            value = value / 2

            if options.hudScale.event ~= nil then
                removeEvent(options.hudScale.event)
            end

            options.hudScale.event = scheduleEvent(function()
                g_app.setHUDScale(math.max(value + 0.5, 1))
                options.hudScale.event = nil
            end, 250)

            local hudWidget = panels.interface:recursiveGetChildById('hudScale')
            hudWidget:setText(tr('HUD Scale: %sx', math.max(value + 0.5, 1)))
        end
    },
    creatureInformationScale          = {
        value = g_platform.isMobile() and 2 or 0,
        action = function(value, options, controller, panels, extraWidgets)
            if value == 0 then
                value = g_window.getDisplayDensity() - 0.5
            else
                value = value / 2
            end
            g_app.setCreatureInformationScale(math.max(value + 0.5, 1))
            panels.interface:recursiveGetChildById('creatureInformationScale'):setText(tr(
                'Creature Information Scale: %sx', math.max(value + 0.5, 1)))
        end
    },
    staticTextScale                   = {
        value = g_platform.isMobile() and 2 or 0,
        action = function(value, options, controller, panels, extraWidgets)
            if value == 0 then
                value = g_window.getDisplayDensity() - 0.5
            else
                value = value / 2
            end
            g_app.setStaticTextScale(math.max(value + 0.5, 1))
            panels.interface:recursiveGetChildById('staticTextScale'):setText(tr('Message Scale: %sx',
                math.max(value + 0.5, 1)))
        end
    },
    animatedTextScale                 = {
        value = g_platform.isMobile() and 2 or 0,
        action = function(value, options, controller, panels, extraWidgets)
            if value == 0 then
                value = g_window.getDisplayDensity() - 0.5
            else
                value = value / 2
            end
            g_app.setAnimatedTextScale(math.max(value + 0.5, 1))
            panels.interface:recursiveGetChildById('animatedTextScale'):setText(
                tr('Animated Message Scale: %sx', math.max(value + 0.5, 1)))
        end
    },
    -- The side panel options are the single source of truth for the left/right
    -- columns: game_interface.setSidePanelVisible() applies the visibility,
    -- relocates the parked mini windows and refreshes the top bar arrows.
    showLeftExtraPanel                = {
        value = false,
        action = function(value, options, controller, panels, extraWidgets)
            if not modules.game_interface then
                return
            end
            modules.game_interface.setSidePanelVisible(modules.game_interface.getLeftExtraPanel(), value)
        end
    },
    showLeftPanel                     = {
        value = true,
        action = function(value, options, controller, panels, extraWidgets)
            if not modules.game_interface then
                return
            end
            modules.game_interface.setSidePanelVisible(modules.game_interface.getLeftPanel(), value)
        end
    },
    showRightExtraPanel               = {
        value = false,
        action = function(value, options, controller, panels, extraWidgets)
            if not modules.game_interface then
                return
            end
            modules.game_interface.setSidePanelVisible(modules.game_interface.getRightExtraPanel(), value)
        end
    },
    showSpellGroupCooldowns           = {
        value = true,
        action = function(value, options, controller, panels, extraWidgets)
            modules.game_cooldown.setSpellGroupCooldownsVisible(value)
        end
    },
    dontStretchShrink                 = {
        value = false,
        action = function(value, options, controller, panels, extraWidgets)
            addEvent(function()
                modules.game_interface.updateStretchShrink()
            end)
        end
    },
    -- "Scale Using Only Integral Multiples" (OptionsPageGraphics.qml scaleOnlyByEvenMultiples); the scale itself is
    -- worked out by game_interface.updateStretchShrink
    scaleOnlyIntegralMultiples        = {
        value = false,
        action = function(value, options, controller, panels, extraWidgets)
            addEvent(function()
                modules.game_interface.updateStretchShrink()
            end)
        end
    },
    profile                           = {
        value = 1,
    },
    rightJoystick                     = {
        value = false,
        action = function(value, options, controller, panels, extraWidgets)
            if not g_platform.isMobile() then return end
            if value == true then
                modules.game_shortcuts.getPanel():breakAnchors()
                modules.game_shortcuts.getPanel():addAnchor(AnchorBottom, "parent", AnchorBottom)
                modules.game_shortcuts.getPanel():addAnchor(AnchorLeft, "parent", AnchorLeft)

                modules.game_joystick.getPanel():breakAnchors()
                modules.game_joystick.getPanel():addAnchor(AnchorBottom, "parent", AnchorBottom)
                modules.game_joystick.getPanel():addAnchor(AnchorRight, "parent", AnchorRight)
            else
                modules.game_joystick.getPanel():breakAnchors()
                modules.game_joystick.getPanel():addAnchor(AnchorBottom, "parent", AnchorBottom)
                modules.game_joystick.getPanel():addAnchor(AnchorLeft, "parent", AnchorLeft)

                modules.game_shortcuts.getPanel():breakAnchors()
                modules.game_shortcuts.getPanel():addAnchor(AnchorBottom, "parent", AnchorBottom)
                modules.game_shortcuts.getPanel():addAnchor(AnchorRight, "parent", AnchorRight)
            end
        end
    },
    showExpiryInInvetory              = {
        value = true,
        event = nil,
        action = function(value, options, controller, panels, extraWidgets)
            updateExpiryOnUnused(options, panels)
            if options.showExpiryInInvetory.event ~= nil then
                removeEvent(options.showExpiryInInvetory.event)
            end
            options.showExpiryInInvetory.event = scheduleEvent(function()
                modules.game_inventory.reloadInventory()
                options.showExpiryInInvetory.event = nil
            end, 100)
        end
    },
    showExpiryInContainers            = {
        value = false,
        event = nil,
        action = function(value, options, controller, panels, extraWidgets)
            updateExpiryOnUnused(options, panels)
            if options.showExpiryInContainers.event ~= nil then
                removeEvent(options.showExpiryInContainers.event)
            end
            options.showExpiryInContainers.event = scheduleEvent(function()
                modules.game_containers.reloadContainers()
                options.showExpiryInContainers.event = nil
            end, 100)
        end
    },
    showExpiryOnUnusedItems           = {
        value = true,
        event = nil,
        action = function(value, options, controller, panels, extraWidgets)
            removeEvent(options.showExpiryOnUnusedItems.event)
            options.showExpiryOnUnusedItems.event = scheduleEvent(function()
                modules.game_inventory.reloadInventory()
                modules.game_containers.reloadContainers()
                options.showExpiryOnUnusedItems.event = nil
            end, 100)
        end
    },
    framesRarity                      = {
        value = 'frames',
        event = nil,
        action = function(value, options, controller, panels, extraWidgets)
            local newValue = value
            if newValue == 'None' then
                newValue = nil
            end
            panels.interface:recursiveGetChildById('frames'):setCurrentOptionByData(newValue, true)
            if options.framesRarity.event ~= nil then
                removeEvent(options.framesRarity.event)
            end
            options.framesRarity.event = scheduleEvent(function()
                modules.game_containers.reloadContainers()
                options.framesRarity.event = nil
            end, 100)
        end
    },
    autoSwitchPreset                  = false,
    listKeybindsPanel                 = {
        action = function(value, options, controller, panels, extraWidgets)
            listKeybindsComboBox(value)
        end
    },
    -- Sound routing is handled by C++ SoundManager (protocol + filters).
    battleSoundOwnBattlesubChannelsSpells = soundParentCheck('battleSoundsPanel', 'panelOwnBattleSubChannels'),
    battleSoundOwnBattleSubChannelsAttack = true,
    battleSoundOwnBattleSoundSubChannelsHealing = true,
    battleSoundOwnBattleSoundSubChannelsSupport = true,
    battleSoundOwnBattleSoundSubChannelsWeapons = true,
    battleSoundOtherPlayersSubChannelsSpells = soundParentCheck('battleSoundsPanel', 'panelOtherPlayersSubChannels'),
    battleSoundOtherPlayersSubChannelsAttack = true,
    battleSoundOtherPlayersSubChannelsHealing = true,
    battleSoundOtherPlayersSubChannelsSupport = true,
    battleSoundOtherPlayersSubChannelsWeapons = true,
    battleSoundCreatureSubChannelsNoises = true,
    battleSoundCreatureSubChannelsNoisesDeath = true,
    battleSoundCreatureSubChannelsAttacksAndSpells = true,
    soundAnthem = {
        value = true,
        action = function(value, options, controller, panels, extraWidgets)
            extraWidgets.updateAnthemButton()
        end
    },
    soundFoodAndBeverages = true,
    soundMoveItem = true,
    soundUIsubChannelsInteractions = true,
    soundUIsubChannelsJoinLeaveParty = true,
    soundUIsubChannelsVipLoginLogout = true,
    soundNotificationConsoleMessages = soundParentCheck('iuSoundPanel', 'soundNotification'),
    soundNotificationsubChannelsParty = true,
    soundNotificationsubChannelsGuild = true,
    soundNotificationsubChannelsLocalChat = true,
    soundNotificationsubChannelsPrivateMessages = true,
    soundNotificationsubChannelsNPC = true,
    soundNotificationsubChannelsGlobal = true,
    soundNotificationsubChannelsTeamFinder = true,
    soundNotificationsubChannelsRaidAnnouncements = true,
    soundNotificationsubChannelsSystemAnnouncements = true,
    battleSoundOwnBattle = soundVolume(100, function(on, panels)
        panels.battleSoundsPanel:recursiveGetChildById('battleSoundOwnBattleChannels'):setEnabled(on)
    end),
    battleSoundOtherPlayers = soundVolume(100, function(on, panels)
        panels.battleSoundsPanel:recursiveGetChildById('battleSoundOtherPlayersChannels'):setEnabled(on)
    end),
    battleSoundCreature = soundVolume(100, function(on, panels)
        panels.battleSoundsPanel:recursiveGetChildById('battleSoundCreatureChannels'):setEnabled(on)
    end),
    soundUI = soundVolume(100, function(on, panels)
        panels.iuSoundPanel:recursiveGetChildById('soundUIChannels'):setEnabled(on)
    end),
    soundDevice = {
        value = '(auto-select)',
        action = function(value, options, controller, panels, extraWidgets)
            if not g_sounds or not g_sounds.setAudioDevice then
                return
            end
            g_sounds.setAudioDevice(value)
            local soundDeviceCombobox = panels.soundPanel:recursiveGetChildById('soundDevice')
            if soundDeviceCombobox then
                soundDeviceCombobox:setCurrentOptionByData(value, true)
            end
        end
    },
    soundMaster = {
        value = 100,
        action = function(value, options, controller, panels, extraWidgets)
            local soundOn = value > 0
            -- the pages show the official warning and turn everything below it off
            panels.soundPanel:recursiveGetChildById('soundChannels'):setEnabled(soundOn)
            for _, panel in ipairs({ panels.battleSoundsPanel, panels.iuSoundPanel }) do
                panel:recursiveGetChildById('content'):setEnabled(soundOn)
                panel:recursiveGetChildById('info'):setVisible(not soundOn)
            end
            extraWidgets.updateAnthemButton()

            applySoundVolumes(options)
            if g_sounds and g_sounds.isAudioEnabled() ~= soundOn then
                g_sounds.setAudioEnabled(soundOn)
            end
        end
    },
    soundMusic = {
        value = 50,
        action = function(value, options, controller, panels, extraWidgets)
            panels.soundPanel:recursiveGetChildById('soundAnthem'):setEnabled(value > 0)
            extraWidgets.updateAnthemButton()
            applySoundVolumes(options)
        end
    },
    soundAmbience = soundVolume(100),
    soundItems = soundVolume(100, function(on, panels)
        panels.soundPanel:recursiveGetChildById('soundFoodAndBeverages'):setEnabled(on)
        panels.soundPanel:recursiveGetChildById('soundMoveItem'):setEnabled(on)
    end),
    soundEventVolume = soundVolume(100),
    graphicalCooldown = {
        value = true,
        action = function(value)
            modules.game_actionbar.toggleCooldownOption()
        end,
    },
    cooldownSecond = {
        value = true,
        action = function(value)
            modules.game_actionbar.toggleCooldownOption()
        end,
    },
    actionBarShowBottom1 = {
        value = true,
        action = function(value)
            local allBox = modules.client_options.getOption("allActionBar13") or false
            modules.game_actionbar.configureActionBar('actionBarShowBottom1', allBox and value)
        end,
    },
    actionBarShowBottom2 = {
        value = false,
        action = function(value)
            local allBox = modules.client_options.getOption("allActionBar13") or false
            modules.game_actionbar.configureActionBar('actionBarShowBottom2', allBox and value)
        end,
    },
    actionBarShowBottom3 = {
        value = false,
        action = function(value)
            local allBox = modules.client_options.getOption("allActionBar13") or false
            modules.game_actionbar.configureActionBar('actionBarShowBottom3', allBox and value)
        end,
    },
    actionBarShowLeft1 = {
        value = false,
        action = function(value)
            local allBox = modules.client_options.getOption("allActionBar46") or false
            modules.game_actionbar.configureActionBar('actionBarShowLeft1', allBox and value)
        end,
    },
    actionBarShowLeft2 = {
        value = false,
        action = function(value)
            local allBox = modules.client_options.getOption("allActionBar46") or false
            modules.game_actionbar.configureActionBar('actionBarShowLeft2', allBox and value)
        end,
    },
    actionBarShowLeft3 = {
        value = false,
        action = function(value)
            local allBox = modules.client_options.getOption("allActionBar46") or false
            modules.game_actionbar.configureActionBar('actionBarShowLeft3', allBox and value)
        end,
    },
    actionBarShowRight1 = {
        value = false,
        action = function(value)
            local allBox = modules.client_options.getOption("allActionBar79") or false
            modules.game_actionbar.configureActionBar('actionBarShowRight1', allBox and value)
            return true
        end,
    },
    actionBarShowRight2 = {
        value = false,
        action = function(value)
            local allBox = modules.client_options.getOption("allActionBar79") or false
            modules.game_actionbar.configureActionBar('actionBarShowRight2', allBox and value)
        end,
    },
    actionBarShowRight3 = {
        value = false,
        action = function(value)
            local allBox = modules.client_options.getOption("allActionBar79") or false
            modules.game_actionbar.configureActionBar('actionBarShowRight3', allBox and value)
        end,
    },
    allActionBar46 = {
        value = true,
        action = function(value)
            local huds = {"actionBarShowLeft1", "actionBarShowLeft2", "actionBarShowLeft3"}
            for _, actionBar in pairs(huds) do
                local hud =  panels.actionbars:recursiveGetChildById(actionBar)
                hud:setOn(not value)
                modules.game_actionbar.configureActionBar(actionBar, (value and hud:isChecked()))
            end
        end,
    },
    allActionBar13 = {
        value = true,
        action = function(value)
            local huds = {"actionBarShowBottom1", "actionBarShowBottom2", "actionBarShowBottom3"}
            for _, actionBar in pairs(huds) do
                local hud =  panels.actionbars:recursiveGetChildById(actionBar)
                hud:setOn(not value)
                modules.game_actionbar.configureActionBar(actionBar, (value and hud:isChecked()))
            end
        end,
    },
    allActionBar79 = {
        value = false,
        action = function(value)
            local huds = {"actionBarShowRight1", "actionBarShowRight2", "actionBarShowRight3"}
            for _, actionBar in pairs(huds) do
                local hud = panels.actionbars:recursiveGetChildById(actionBar)
                hud:setOn(not value)
                modules.game_actionbar.configureActionBar(actionBar, (value and hud:isChecked()))
            end
        end,
    },
    actionTooltip = {
        value = true,
        action = function(value)
            modules.game_actionbar.updateVisibleOptions('tooltip', value)
        end,
    },
    -- read when a spell is learnt: modules/game_actionbar/logics/AutoInsertSpells.lua
    autoInsertSpells = {
        value = true,
    },
    showSpellParameters = {
        value = true,
        action = function(value)
            modules.game_actionbar.updateVisibleOptions('parameter', value)
        end,
    },
    showHKObjectsBars = {
        value = true,
        action = function(value)
            modules.game_actionbar.updateVisibleOptions('amount', value)
        end,
    },
    showAssignedHKButton = {
        value = true,
        action = function(value)
            modules.game_actionbar.updateVisibleOptions('hotkey', value)
        end,
    },
    actionBarBottomLocked = false,
    actionBarLeftLocked = false,
    actionBarRightLocked = false,
    setOwnSpellEffectAlphaScroll = {
        value = 100,
        action = function(value, options, controller, panels, extraWidgets)
            g_client.setOwnSpellEffectAlpha(value / 100)
        end
    },
    setOtherPlayerSpellEffectAlphaScroll = {
        value = 100,
        action = function(value, options, controller, panels, extraWidgets)
           g_client.setOtherPlayerSpellEffectAlpha(value / 100)
        end
    },
    setCreatureSpellEffectAlphaScroll = {
        value = 100,
        action = function(value, options, controller, panels, extraWidgets)
            g_client.setCreatureSpellEffectAlpha(value / 100)
        end
    },
    setBossAreaCreatureEffectAlphaScroll = {
        value = 100,
        action = function(value, options, controller, panels, extraWidgets)
           g_client.setBossAreaCreatureEffectAlpha(value / 100)
        end
    },
    showInfoBanner = {
        value = true,
        action = function(value)
            -- the official client closes the open banner
            if not value and modules.game_notifications then
                modules.game_notifications.closeInfoBanners()
            end
        end
    },
    showAttackAnimation = true,
    -- official optionsmenu_show_frames_pvp: draws the yellow, orange and brown PvP frames (0x93)
    showPvpFrames = {
        value = true,
        action = function(value)
            g_game.setShowPvpFrames(value)
        end
    },
    showCombatFrames = {
        value = true,
        action = function(value)
            g_game.setShowCombatFrames(value)
        end
    },
    showLootHighlighting = {
        value = true,
        action = function(value)
            g_game.setShowLootHighlight(value)
        end
    },
    -- 1 frame and highlight, 2 frame, 3 highlight, 4 none
    markTarget = {
        value = 1,
        action = function(value, options, controller, panels)
            panels.gameWindow:recursiveGetChildById('markTarget'):setCurrentOptionByData(value, true)
            g_game.setShowTargetFrame(value == 1 or value == 2)
            g_game.setShowTargetHighlight(value == 1 or value == 3)
            if modules.game_battle and modules.game_battle.refreshTargetMarks then
                modules.game_battle.refreshTargetMarks()
            end
        end
    },
}

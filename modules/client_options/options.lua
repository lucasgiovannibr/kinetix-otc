local options = dofile("data_options")
for k, obj in pairs(options) do
    if type(obj) ~= "table" then
        options[k] = { value = obj }
    end
end

-- values shipped with the client, used by the Reset button
local defaultValues = {}
for k, obj in pairs(options) do
    defaultValues[k] = obj.value
end

-- what each mouse preset actually does (see game_interface processMouseAction)
local mouseHelpTexts = {
    [0] = { 'Left-click on the ground', 'Shift + click', 'Ctrl + click (use), Alt + click (attack)',
        'Right-click', '-' },
    [1] = { 'Left-click on the ground', 'Left and right click together', 'Right-click on the target',
        'Ctrl + click on the target' },
    [2] = { 'Left-click on the ground', 'Shift + click', 'Left-click on the target', 'Right-click',
        'Left-click on the corpse' }
}
local classicLootTexts = {
    [0] = 'Right-click on the corpse',
    [1] = 'Shift + right-click on the corpse',
    [2] = 'Left-click on the corpse'
}
local mouseHelpRows = { { 'walk', 'Walk' }, { 'look', 'Look' }, { 'use', 'Use / Attack' }, { 'menu', 'Context Menu' },
    { 'loot', 'Quick Loot' } }

panels = {
    generalPanel = nil,
    graphicsPanel = nil,
    soundPanel = nil,
    gameMapPanel = nil,
    graphicsEffectsPanel = nil,
    interfaceHUD = nil,
    gameWindow = nil,
    gameplay = nil,
    interface = nil,
    misc = nil,
    miscHelp = nil,
    keybindsPanel = nil,
    battleSoundsPanel = nil,
    iuSoundPanel = nil,
}

-- Hook into application exit to ensure settings are saved
local function onAppExit()
    g_settings.save()
end

-- Register the exit hook when the module is loaded
connect(g_app, { onExit = onAppExit })

-- LuaFormatter off
local buttons = { {

    text = "Controls",
    icon = "/images/icons/icon_controls",
    open = "generalPanel",
    subCategories = { {
        text = "General Hotkeys",
        open = "keybindsPanel",
        callbackFunc = function() setHotkeyPage('general') end
    }, {
        text = "Action Bar Hotkeys",
        open = "keybindsPanel",
        callbackFunc = function() setHotkeyPage('actionbar') end
    }, {
        text = "Custom Hotkeys",
        open = "keybindsPanel",
        callbackFunc = function() setHotkeyPage('custom') end
    } }
}, {
    text = "Interface",
    icon = "/images/icons/icon_interface",
    open = "interface",
    subCategories = { {
        text = "HUD",
        open = "interfaceHUD"
    }, {
        text = "Console",
        open = "interfaceConsole"
    }, {
        text = "Game Window",
        open = "gameWindow"
    }, {
        text = "Action Bars",
        open = "actionbars"
    } }
}, {
    text = "Graphics",
    icon = "/images/icons/icon_graphics",
    open = "graphicsPanel",
    subCategories = { {
        text = "Effects",
        open = "graphicsEffectsPanel"
    } }
}, {
    text = "Sound",
    icon = "/images/icons/icon_sound",
    open = "soundPanel",
    subCategories = {{
        text = "Battle Sounds",
        open = "battleSoundsPanel"
    }, {
        text = "UI Sounds",
        open = "iuSoundPanel"
    }} 
}, {
    text = "Recordings",
    icon = "/images/icons/icon_misc",
    disabled = true
}, {
    text = "Misc.",
    icon = "/images/icons/icon_misc",
    open = "misc",
    subCategories = { {
        text = "Gameplay",
        open = "gameplay"
    }, {
        text = "Help",
        open = "miscHelp"
    } }
} }

-- LuaFormatter on
local extraWidgets = {
    anthemButton = nil,
    optionsButton = nil,
    logoutButton = nil,
    optionsButtons = nil
}

-- check boxes the engine reads to filter the sounds (the volumes go through the channels)
local protocolSoundSettingsKeys = {
    soundAnthem = true,
    battleSoundOwnBattlesubChannelsSpells = true,
    battleSoundOtherPlayersSubChannelsSpells = true,
    battleSoundOwnBattleSubChannelsAttack = true,
    battleSoundOwnBattleSoundSubChannelsHealing = true,
    battleSoundOwnBattleSoundSubChannelsSupport = true,
    battleSoundOwnBattleSoundSubChannelsWeapons = true,
    battleSoundOtherPlayersSubChannelsAttack = true,
    battleSoundOtherPlayersSubChannelsHealing = true,
    battleSoundOtherPlayersSubChannelsSupport = true,
    battleSoundOtherPlayersSubChannelsWeapons = true,
    battleSoundCreatureSubChannelsNoises = true,
    battleSoundCreatureSubChannelsNoisesDeath = true,
    battleSoundCreatureSubChannelsAttacksAndSpells = true,
    soundFoodAndBeverages = true,
    soundMoveItem = true,
    soundUIsubChannelsInteractions = true,
    soundUIsubChannelsJoinLeaveParty = true,
    soundUIsubChannelsVipLoginLogout = true,
    soundNotificationConsoleMessages = true,
    soundNotificationsubChannelsParty = true,
    soundNotificationsubChannelsGuild = true,
    soundNotificationsubChannelsLocalChat = true,
    soundNotificationsubChannelsPrivateMessages = true,
    soundNotificationsubChannelsNPC = true,
    soundNotificationsubChannelsGlobal = true,
    soundNotificationsubChannelsTeamFinder = true,
    soundNotificationsubChannelsRaidAnnouncements = true,
    soundNotificationsubChannelsSystemAnnouncements = true,
}

local function syncProtocolSoundSettings(key)
    if key and not protocolSoundSettingsKeys[key] then
        return
    end

    if g_sounds and g_sounds.refreshProtocolSoundSettings then
        g_sounds.refreshProtocolSoundSettings()
    end
end

-- Ctrl+N: names off, only names, nothing, all; the own character follows the other creatures
local function toggleDisplays()
    local function set(keys, value)
        for _, key in ipairs(keys) do
            setOption(key, value)
        end
    end

    local names = { 'displayNames', 'playerShowName' }
    local bars = { 'displayHealth', 'playerShowHealth', 'displayMana', 'displayHarmony' }
    if getOption('displayHealth') then
        if getOption('displayNames') then
            set(names, false)
        else
            set(bars, false)
        end
    elseif getOption('displayNames') then
        set(bars, true)
    else
        set(names, true)
    end
end

local function toggleOption(key)
    setOption(key, not getOption(key))
end

-- Toggles mute without discarding the user's previously saved master volume
local function toggleMute()
    local current = getOption('soundMaster')
    if current <= 0 then
        local restoreVolume = g_settings.getNumber('soundMasterLastVolume', 100)
        setOption('soundMaster', restoreVolume > 0 and restoreVolume or 100)
    else
        g_settings.set('soundMasterLastVolume', current)
        setOption('soundMaster', 0)
    end
end

-- "Mute Anthem" of the login bar (gamewindow.qml): pressed while the anthem is muted, and disabled while the master
-- or the music volume is off
function extraWidgets.updateAnthemButton()
    local button = extraWidgets.anthemButton
    if not button then
        return
    end

    local musicMuted = getOption('soundMaster') <= 0 or getOption('soundMusic') <= 0
    local muted = musicMuted or not getOption('soundAnthem')
    button:setEnabled(not musicMuted)
    button:setOn(muted)
    if musicMuted then
        button:setIcon('/images/topbuttons/button_mute_pressed_disabled')
        button:setTooltip(tr('The master and/or music volume is currently turned off. Increase the master and/or music volume in the "Sound" menu to be able to listen to the anthem.'))
    else
        button:setIcon(muted and '/images/topbuttons/button_mute_pressed' or '/images/topbuttons/button_mute_up')
        button:setTooltip(muted and tr('Unmute Anthem') or tr('Mute Anthem'))
    end
end

-- Once: "off" was saved as 1 %, and unticking "Spells" or "Console Messages" used to save the boxes under it as unticked
local function migrateSoundSettings()
    if g_settings.getNumber('soundSettingsRevision', 0) >= 1 then
        return
    end
    g_settings.set('soundSettingsRevision', 1)

    if g_settings.getNumber('soundMaster', 100) == 1 then
        g_settings.set('soundMaster', 0)
    end

    local groups = {
        battleSoundOwnBattlesubChannelsSpells = { 'battleSoundOwnBattleSubChannelsAttack',
            'battleSoundOwnBattleSoundSubChannelsHealing', 'battleSoundOwnBattleSoundSubChannelsSupport' },
        battleSoundOtherPlayersSubChannelsSpells = { 'battleSoundOtherPlayersSubChannelsAttack',
            'battleSoundOtherPlayersSubChannelsHealing', 'battleSoundOtherPlayersSubChannelsSupport' },
        soundNotificationConsoleMessages = { 'soundNotificationsubChannelsParty', 'soundNotificationsubChannelsGuild',
            'soundNotificationsubChannelsLocalChat', 'soundNotificationsubChannelsPrivateMessages',
            'soundNotificationsubChannelsNPC', 'soundNotificationsubChannelsGlobal',
            'soundNotificationsubChannelsTeamFinder', 'soundNotificationsubChannelsRaidAnnouncements',
            'soundNotificationsubChannelsSystemAnnouncements' }
    }
    for parent, children in pairs(groups) do
        local allOff = not g_settings.getBoolean(parent, true)
        for _, key in ipairs(children) do
            allOff = allOff and not g_settings.getBoolean(key, true)
        end
        if allOff then
            for _, key in ipairs(children) do
                g_settings.set(key, true)
            end
        end
    end
end

local function setupComboBox()
    local crosshairCombo = panels.interface:recursiveGetChildById('crosshair')
    local antialiasingModeCombobox = panels.graphicsPanel:recursiveGetChildById('antialiasingMode')
    local floorViewModeCombobox = panels.graphicsPanel:recursiveGetChildById('floorViewMode')
    local framesRarityCombobox = panels.interface:recursiveGetChildById('frames')
    local vocationPresetsCombobox = panels.keybindsPanel:recursiveGetChildById('list')
    local listKeybindsPanel = panels.keybindsPanel:recursiveGetChildById('list')
    local mouseControlModeCombobox = panels.generalPanel:recursiveGetChildById('mouseControlMode')
    local lootControlModeCombobox = panels.generalPanel:recursiveGetChildById('lootControlMode')

    for k, v in pairs({ { 'Disabled', 'disabled' }, { 'Default', 'default' }, { 'Full', 'full' }, { 'Animation', 'animation' } }) do
        crosshairCombo:addOption(tr(v[1]), v[2])
    end

    crosshairCombo.onOptionChange = function(comboBox, option)
        setOption('crosshair', comboBox:getCurrentOption().data)
    end

    mouseControlModeCombobox:addOption(tr('Regular Controls'), 0)
    mouseControlModeCombobox:addOption(tr('Classic Controls'), 1)
    mouseControlModeCombobox:addOption(tr('Left Smart-Click'), 2)

    lootControlModeCombobox:addOption(tr('Loot: Right'), 0)
    lootControlModeCombobox:addOption(tr('Loot: SHIFT+Right'), 1)
    lootControlModeCombobox:addOption(tr('Loot: Left'), 2)
    
    lootControlModeCombobox.onOptionChange = function(comboBox, option)
        setOption('lootControlMode', comboBox:getCurrentOption().data)
    end

    mouseControlModeCombobox.onOptionChange = function(comboBox, option)
        local selectedOption = comboBox:getCurrentOption().data
        setOption('mouseControlMode', selectedOption)
        
        -- The mouseControlMode action handler will take care of updating
        -- classicControl and smartLeftClick, and their UI visibility
    end

    for k, t in pairs({ 'None', 'Antialiasing', 'Smooth Retro' }) do
        antialiasingModeCombobox:addOption(tr(t), k - 1)
    end

    antialiasingModeCombobox.onOptionChange = function(comboBox, option)
        setOption('antialiasingMode', comboBox:getCurrentOption().data)
    end


    for k, t in pairs({ 'Normal', 'Fade', 'Locked', 'Always', 'Always with transparency' }) do
        floorViewModeCombobox:addOption(tr(t), k - 1)
    end

    floorViewModeCombobox.onOptionChange = function(comboBox, option)
        setOption('floorViewMode', comboBox:getCurrentOption().data)
    end

    for k, v in pairs({ { 'None', 'none' }, { 'Frames', 'frames' }, { 'Corners', 'corners' } }) do
        framesRarityCombobox:addOption(tr(v[1]), v[2])
    end

    -- official order of the list (optionsmenu_show_target_*)
    local markTargetCombobox = panels.gameWindow:recursiveGetChildById('markTarget')
    for i, text in ipairs({ 'Frame & Highlight', 'Frame Only', 'Highlight Only', 'None' }) do
        markTargetCombobox:addOption(tr(text), i)
    end
    markTargetCombobox.onOptionChange = function(comboBox)
        setOption('markTarget', comboBox:getCurrentOption().data)
    end

    framesRarityCombobox.onOptionChange = function(comboBox, option)
        setOption('framesRarity', comboBox:getCurrentOption().data)
    end

    local profileCombobox = panels.misc:recursiveGetChildById('profile')

    for i = 1, 10 do
        profileCombobox:addOption(tostring(i), i)
    end

    profileCombobox.onOptionChange = function(comboBox, option)
        setOption('profile', comboBox:getCurrentOption().data)
    end

    local soundDeviceCombobox = panels.soundPanel:recursiveGetChildById('soundDevice')
    if soundDeviceCombobox then
        soundDeviceCombobox:clearOptions()
        soundDeviceCombobox:addOption(tr('(auto-select)'), '(auto-select)')
        if g_sounds and g_sounds.getAudioDevices then
            local devices = g_sounds.getAudioDevices()
            for _, device in ipairs(devices) do
                local displayName = device:gsub('^OpenAL Soft on%s*', '')
                soundDeviceCombobox:addOption(displayName, device)
            end
        end

        soundDeviceCombobox.onOptionChange = function(comboBox, option)
            local current = comboBox:getCurrentOption()
            if current then
                setOption('soundDevice', current.data)
            end
        end

        local currentDevice = '(auto-select)'
        if options.soundDevice and options.soundDevice.value and options.soundDevice.value ~= '' then
            currentDevice = options.soundDevice.value
        end
        soundDeviceCombobox:setCurrentOptionByData(currentDevice, true)
    end

    for _, preset in ipairs(Keybind.presets) do
        listKeybindsPanel:addOption(preset)
    end
    listKeybindsPanel.onOptionChange = function(comboBox, option)
        setOption('listKeybindsPanel', option)
    end
    panels.keybindsPanel.presets.list:setCurrentOption(Keybind.currentPreset)
end

local function setup()
    panels.gameMapPanel = modules.game_interface.getMapPanel()

    setupComboBox()
    migrateSoundSettings()

    -- load options
    for k, obj in pairs(options) do
        -- an option may either be a bare value or a table with an 'action'
        -- an "and/or" chain cannot be used here: a default of 'false' would
        -- fall through to the table and the option would never be loaded
        local v
        if type(obj) == 'table' then
            v = obj.value
        else
            v = obj
        end

        if type(v) == 'boolean' then
            local value = g_settings.getBoolean(k, v)
            setOption(k, value, true)
        elseif type(v) == 'number' then
            local value = g_settings.getNumber(k, v)
            setOption(k, value, true)
        elseif type(v) == 'string' then
            local value = g_settings.getString(k, v)
            setOption(k, value, true)
        end
    end

    -- official: the whole Sound page is disabled when the sound engine did not start
    if not g_sounds or not g_sounds.isAudioAvailable() then
        panels.soundPanel:recursiveGetChildById('column'):setEnabled(false)
    end

    -- Every persisted option has been applied, so widgets that mirror option
    -- values outside of the options panels (e.g. the game_interface top bar
    -- arrows) can now sync themselves with the loaded state.
    if modules.game_interface and modules.game_interface.onOptionsLoaded then
        modules.game_interface.onOptionsLoaded()
    end
    
    -- Special handling for mouseControlMode to ensure it's in sync with the underlying options
    local mouseControlMode = g_settings.getNumber('mouseControlMode')
    if mouseControlMode ~= nil then
        setOption('mouseControlMode', mouseControlMode, true)
    else
        -- Derive from classicControl and smartLeftClick if mouseControlMode isn't set
        local classicControl = g_settings.getBoolean('classicControl')
        local smartLeftClick = g_settings.getBoolean('smartLeftClick')
        
        if classicControl then
            setOption('mouseControlMode', 1, true)
        elseif smartLeftClick then
            setOption('mouseControlMode', 2, true)
        else
            setOption('mouseControlMode', 0, true)
        end
    end
    
    -- Schedule combobox updates to ensure they happen after UI setup is complete
    scheduleEvent(function()
        local mouseControlModeCombobox = panels.generalPanel:recursiveGetChildById('mouseControlMode')
        local lootControlModeCombobox = panels.generalPanel:recursiveGetChildById('lootControlMode')
        
        if mouseControlModeCombobox then
            -- Use setCurrentOptionByData for more precise control
            for i = 0, 2 do
                if i == options.mouseControlMode.value then
                    mouseControlModeCombobox:setCurrentOptionByData(i)
                    break
                end
            end
        end
        
        if lootControlModeCombobox then
            -- Use setCurrentOptionByData for more precise control
            for i = 0, 2 do
                if i == options.lootControlMode.value then
                    lootControlModeCombobox:setCurrentOptionByData(i)
                    break
                end
            end
        end

        local soundDeviceCombobox = panels.soundPanel:recursiveGetChildById('soundDevice')
        if soundDeviceCombobox and options.soundDevice and options.soundDevice.value then
            soundDeviceCombobox:setCurrentOptionByData(options.soundDevice.value, true)
        end
        
        -- Update loot control mode visibility
        if lootControlModeCombobox and mouseControlModeCombobox then
            if options.mouseControlMode.value == 1 then
                lootControlModeCombobox:setVisible(true)
            else
                lootControlModeCombobox:setVisible(false)
            end
        end
    end, 100)


end


controller = Controller:new()
controller:setUI('options')

function controller:onInit()
    for k, obj in pairs(options) do
        if type(obj) ~= "table" then
            obj = { value = obj }
            options[k] = obj
        end
        g_settings.setDefault(k, obj.value)
    end

    extraWidgets.anthemButton = modules.client_topmenu.addTopRightToggleButton('muteAnthemButton', tr('Mute Anthem'),
        '/images/topbuttons/button_mute_up', function() toggleOption('soundAnthem') end)

    extraWidgets.optionsButton = modules.client_topmenu.addTopRightToggleButton('optionsButton', tr('Options'),
        '/images/topbuttons/button_options', toggle)

    extraWidgets.logoutButton = modules.client_topmenu.addTopRightToggleButton('logoutButton', tr('Exit'),
        '/images/topbuttons/logout', toggle)

    panels.generalPanel = g_ui.loadUI('styles/controls/general', controller.ui.optionsTabContent)
    panels.keybindsPanel = g_ui.loadUI('styles/controls/keybinds', controller.ui.optionsTabContent)

    panels.graphicsPanel = g_ui.loadUI('styles/graphics/graphics', controller.ui.optionsTabContent)
    panels.graphicsEffectsPanel = g_ui.loadUI('styles/graphics/effects', controller.ui.optionsTabContent)

    panels.interface = g_ui.loadUI('styles/interface/interface', controller.ui.optionsTabContent)
    panels.interfaceConsole = g_ui.loadUI('styles/interface/console', controller.ui.optionsTabContent)
    panels.interfaceHUD = g_ui.loadUI('styles/interface/HUD', controller.ui.optionsTabContent)
    panels.gameWindow = g_ui.loadUI('styles/interface/gamewindow', controller.ui.optionsTabContent)
    panels.actionbars = g_ui.loadUI('styles/interface/actionbars', controller.ui.optionsTabContent)

    panels.soundPanel = g_ui.loadUI('styles/sound/sound', controller.ui.optionsTabContent)
    panels.battleSoundsPanel = g_ui.loadUI('styles/sound/battleSounds', controller.ui.optionsTabContent)
    panels.iuSoundPanel = g_ui.loadUI('styles/sound/uiSounds', controller.ui.optionsTabContent)

    panels.misc = g_ui.loadUI('styles/misc/misc', controller.ui.optionsTabContent)
    panels.miscHelp = g_ui.loadUI('styles/misc/help', controller.ui.optionsTabContent)
    panels.gameplay = g_ui.loadUI('styles/misc/gameplay', controller.ui.optionsTabContent)

    controller:cycleEvent(function()
        if panels.graphicsPanel:isVisible() then
            panels.graphicsPanel:recursiveGetChildById('currentFrameRate'):setText(tr('Current Frame Rate: %d fps',
                g_app.getFps()))
        end
    end, 500)

    self.ui:hide()

    configureCharacterCategories()

    controller.ui.versionLabel:setText(tr('Version: %s', g_app.getVersion()))
    local locale = modules.client_locales and modules.client_locales.getCurrentLocale()
    if locale then
        controller.ui.languageButton.flag:setImageSource('/images/flags/' .. locale.name)
    end

    addEvent(setup)
    
    -- Add a special delayed event to update comboboxes after everything is loaded
    scheduleEvent(function()
        local mouseControlModeCombobox = panels.generalPanel:recursiveGetChildById('mouseControlMode')
        local lootControlModeCombobox = panels.generalPanel:recursiveGetChildById('lootControlMode')
        
        if mouseControlModeCombobox then
            for i = 0, 2 do
                if i == options.mouseControlMode.value then
                    mouseControlModeCombobox:setCurrentOptionByData(i)
                    break
                end
            end
        end
        
        if lootControlModeCombobox then
            for i = 0, 2 do
                if i == options.lootControlMode.value then
                    lootControlModeCombobox:setCurrentOptionByData(i)
                    break
                end
            end
        end

        local soundDeviceCombobox = panels.soundPanel:recursiveGetChildById('soundDevice')
        if soundDeviceCombobox and options.soundDevice and options.soundDevice.value then
            soundDeviceCombobox:setCurrentOptionByData(options.soundDevice.value, true)
        end
    end, 1000)  -- 1 second delay to make sure everything is loaded
    
    init_binds()

    Keybind.new("UI", "Toggle Fullscreen", "Ctrl+Shift+F", "")
    Keybind.bind("UI", "Toggle Fullscreen", {
        {
            type = KEY_DOWN,
            callback = function() toggleOption('fullscreen') end,
        }
    })
    Keybind.new("UI", "Show/hide FPS / lag indicator", "", "")
    Keybind.bind("UI", "Show/hide FPS / lag indicator", { {
        type = KEY_DOWN,
        callback = function()
            toggleOption('showPing')
            toggleOption('showFps')
        end
    } })

    Keybind.new("UI", "Show/hide Creature Names and Bars", "Ctrl+N", "")
    Keybind.bind("UI", "Show/hide Creature Names and Bars", {
        {
            type = KEY_DOWN,
            callback = toggleDisplays,
        }
    })

    Keybind.new("Sound", "Mute/unmute", "", "")
    Keybind.bind("Sound", "Mute/unmute", {
        {
            type = KEY_DOWN,
            callback = toggleMute,
        }
    })
end

function controller:onTerminate()
    -- Make sure all settings are saved before terminating
    g_settings.save()
    
    -- Disconnect from app exit
    disconnect(g_app, { onExit = onAppExit })
    
    extraWidgets.optionsButton:destroy()
    extraWidgets.anthemButton:destroy()
    panels = {}
    extraWidgets = {}
    buttons = {}
    Keybind.delete("UI", "Toggle Fullscreen")
    Keybind.delete("UI", "Show/hide Creature Names and Bars")
    Keybind.delete("UI", "Show/hide FPS / lag indicator")
    Keybind.delete("Sound", "Mute/unmute")

    terminate_binds()
end

function controller:onGameStart()
    if g_settings.getBoolean("autoSwitchPreset") then
        local name = g_game.getCharacterName()
        if Keybind.selectPreset(name) then
            panels.keybindsPanel.presets.list:setCurrentOption(name, true)
            updateKeybinds()
            if modules.game_actionbar and modules.game_actionbar.selectHotkeySet then
                if not modules.game_actionbar.selectHotkeySet(name) then
                    g_logger.warning(string.format("[client_options] Failed to sync action bar hotkey set '%s' on startup.", name))
                end
            end
        end
    end
    -- the per source sliders are always used; the global ones stay hidden
    g_client.setEffectAlpha(1)
    g_client.setMissileAlpha(1)
    panels.graphicsEffectsPanel:recursiveGetChildById('spellEffectGroup'):setVisible(true)
    panels.graphicsEffectsPanel:recursiveGetChildById('globalEffectGroup'):setVisible(false)
end

function setOption(key, value, force)
    if not modules.game_interface then
        return
    end

    local option = options[key]
    if option == nil then
        g_logger.warning(string.format("[client_options] Attempted to set unknown option: '%s'", key))
        return
    end

    if type(option) ~= 'table' then
        option = { value = option }
        options[key] = option
    end

    if not force and option.value == value then
        return
    end

    option.value = value

    if option.action then
        option.action(value, options, controller, panels, extraWidgets)
    end


    -- change value for keybind updates
    for _, panel in pairs(panels) do
        local widget = panel:recursiveGetChildById(key)
        if widget then
            local class = widget:getStyle().__class
            if class == 'UICheckBox' or class == 'UIMenuOptionCheckBox' then
                widget:setChecked(value)
            elseif widget:getStyle().__class == 'UIScrollBar' then
                widget:setValue(value)
            elseif widget:recursiveGetChildById('valueBar') then
                widget:recursiveGetChildById('valueBar'):setValue(value)
            elseif widget.setCurrentOptionByData then
                widget:setCurrentOptionByData(value, true)
            end
            break
        end
    end

    g_settings.set(key, value)
    syncProtocolSoundSettings(key)
end

function setupOptionsMainButton()
    if extraWidgets.optionsButtons then
        return
    end

    extraWidgets.optionsButtons = modules.game_mainpanel.addSpecialToggleButton('optionsMainButton', tr('Options'),
        '/images/options/button_options', toggle, true)
end

function getOption(key)
    local option = options[key]
    if option == nil then
        g_logger.warning(string.format("[client_options] Attempted to get unknown option: '%s'", key))
        return nil
    end

    -- an option may either be a bare value or a table with an 'action'
    -- a plain "and/or" chain cannot be used here: a stored 'false' would fall
    -- through to 'option' and make every caller see a truthy table
    if type(option) == 'table' then
        return option.value
    end

    return option
end

function show()
    controller.ui:show()
    controller.ui:raise()
    controller.ui:focus()
    if extraWidgets.optionsButton then
        extraWidgets.optionsButton:setOn(true)
    end
end

-- "Clear" buttons of the Action Bars page, in the order of the bars (1 to 9). As in the official client they only stay
-- pressed: the bars are cleared by Ok or Apply, and closing the window gives up.
local CLEAR_BAR_BUTTONS = { 'clearBottomBar1', 'clearBottomBar2', 'clearBottomBar3', 'clearLeftBar1', 'clearLeftBar2',
    'clearLeftBar3', 'clearRightBar1', 'clearRightBar2', 'clearRightBar3' }

-- unmarks the buttons and returns the bars that were marked
local function takeMarkedBars()
    local bars = {}
    for bar, id in ipairs(CLEAR_BAR_BUTTONS) do
        local button = panels.actionbars and panels.actionbars:recursiveGetChildById(id)
        if button and button:isChecked() then
            bars[#bars + 1] = bar
            button:setChecked(false)
        end
    end
    return bars
end

-- "Clear All Bars": marks every bar, or none when all are marked
function toggleClearAllBars()
    local mark = #takeMarkedBars() < #CLEAR_BAR_BUTTONS
    for _, id in ipairs(CLEAR_BAR_BUTTONS) do
        panels.actionbars:recursiveGetChildById(id):setChecked(mark)
    end
end

function hide()
    takeMarkedBars()
    controller.ui:hide()
    if extraWidgets.optionsButton then
        extraWidgets.optionsButton:setOn(false)
    end
end

function saveOptions()
    local bars = takeMarkedBars()
    if #bars > 0 then
        modules.game_actionbar.clearActionBars(bars)
    end
    g_settings.save()
end

function toggle()
    if controller.ui:isVisible() then
        hide()
        return
    end
    if not controller.ui.openedCategory then
        local firstCategory = controller.ui.optionsTabBar:getChildByIndex(1)
        controller.ui.openedCategory = firstCategory
        firstCategory.Button:onClick()
        local panelToShow = panels[firstCategory.open]
        if panelToShow then
            panelToShow:show()
            controller.ui.selectedOption = panelToShow
        end
    end
    show()
    updateKeybinds()
end

function addTab(name, panel, icon)
    print("to prevent the error use Ex = g_ui.loadUI('my_options',modules.client_options:getPanel()) ")
end

function removeTab(v)
    print("to prevent the error use Ex   modules.client_options.addButton('Interface', 'My Page', optionPanel)")
end

function updateMouseHelp()
    local help = panels.generalPanel and panels.generalPanel:recursiveGetChildById('mouseHelp')
    if not help then
        return
    end

    local mode = options.mouseControlMode.value
    local texts = mouseHelpTexts[mode] or mouseHelpTexts[1]
    for i, row in ipairs(mouseHelpRows) do
        local text = texts[i]
        if row[1] == 'loot' and mode == 1 then
            text = classicLootTexts[options.lootControlMode.value]
        end

        local widget = help:getChildById(row[1])
        widget.action:setText(tr(row[2]))
        widget.binding:setText(text and tr(text) or '-')
    end
end

-- "No Frame Rate Limit": 501 is the value the framerate option treats as unlimited
function setNoFrameLimit(unlimited)
    local value = options.backgroundFrameRate.value
    if unlimited and value <= 500 then
        setOption('backgroundFrameRate', 501)
    elseif not unlimited and value > 500 then
        setOption('backgroundFrameRate', 200)
    end
end

-- Reset button of an options page: back to the shipped values
local resetBox = nil

local function closeResetBox()
    if resetBox then
        resetBox:destroy()
        resetBox = nil
    end
end

-- official FUN_14045a4f0: every Reset asks first, Enter is Ok and Esc is Cancel. The official text goes on saying that the
-- Options also have to be left with Ok or Apply; here the options take effect at once, so that part is left out.
-- warning: replaces the text of the section (hotkey pages)
function requestReset(action, warning)
    closeResetBox()
    local function accept()
        closeResetBox()
        action()
    end
    warning = warning or tr('You are about to reset all options in the current section to their default value.')
    resetBox = displayGeneralBox(tr('Reset Options'),
        warning .. '\n\n' .. tr('To confirm these changes, click on "Ok" below.'), {
            { text = tr('Cancel'), callback = closeResetBox },
            { text = tr('Ok'), callback = accept }
        }, accept, closeResetBox)
    if modules.game_interface then
        modules.game_interface.blockInterfaceBehind(resetBox)
    end
end

function resetOptions(keys)
    for _, key in ipairs(keys) do
        setOption(key, defaultValues[key])
    end
end

function resetControls()
    resetOptions({ 'mouseControlMode', 'lootControlMode', 'moveStack', 'useDefaultKeyDelay', 'keyboardDelay',
        'rotateWithCtrl', 'rotateWithShift', 'rotateWithAlt', 'returnDisablesChat', 'hotkeyDelay', 'walkTurnDelay',
        'walkTeleportDelay', 'walkStairsDelay' })
end

local function toggleSubCategories(parent, isOpen)
    for subId, _ in ipairs(parent.subCategories) do
        local subWidget = parent:getChildById(subId)
        if subWidget then
            subWidget:setVisible(isOpen)
        end
    end
    parent:setHeight(isOpen and parent.openedSize or parent.closedSize)
    parent.opened = isOpen
    parent.Button.Arrow:setVisible(not isOpen)
end

local function close(parent)
    if parent.subCategories then
        toggleSubCategories(parent, false)
    end
end

local function open(parent)
    local oldOpen = controller.ui.openedCategory
    if oldOpen and oldOpen ~= parent then
        close(oldOpen)
    end
    toggleSubCategories(parent, true)
    controller.ui.openedCategory = parent
end

function selectCharacterPage()
    local selectedOption = controller.ui.selectedOption
    if selectedOption then
        selectedOption:hide()
    end
    if controller.ui.InfoBase then
        controller.ui.InfoBase:setVisible(true)
        controller.ui.InfoBase:show()
    end
end

local function createSubWidget(parent, subId, subButton)
    local subWidget = g_ui.createWidget("OptionsSubCategory", parent)
    subWidget:setId(subId)
    subWidget.Button.Icon:setIcon(subButton.icon)
    subWidget.text = subButton.text
    subWidget.Button.Title:setText(tr(subButton.text))
    subWidget:setVisible(false)
    if subButton.disabled then
        subWidget.Button:setEnabled(false)
        subWidget:setOpacity(0.5)
    end
    subWidget.open = subButton.open
    subWidget.callbackFunc = subButton.callbackFunc

    function subWidget.Button.onClick()
        local selectedOption = controller.ui.selectedOption
        closeCharacterButtons()
        parent.Button:setChecked(false)
        parent.Button.Arrow:setVisible(true)
        parent.Button.Arrow:setImageSource("")
        subWidget.Button:setChecked(true)
        subWidget.Button.Arrow:setVisible(true)
        subWidget.Button.Arrow:setImageSource("/images/ui/icon-arrow7x7-right")

        if selectedOption then
            selectedOption:hide()
        end

        local panelToShow = panels[subWidget.open]
        if panelToShow then
            panelToShow:show()
            panelToShow:setVisible(true)
            controller.ui.selectedOption = panelToShow
        else
            print("Error: panelToShow is nil or does not exist in panels")
        end
        if subWidget.callbackFunc then
            subWidget.callbackFunc()
        end
    end

    subWidget:addAnchor(AnchorHorizontalCenter, "parent", AnchorHorizontalCenter)
    if subId == 1 then
        subWidget:addAnchor(AnchorTop, "parent", AnchorTop)
        subWidget:setMarginTop(20)
    else
        subWidget:addAnchor(AnchorTop, "prev", AnchorBottom)
        subWidget:setMarginTop(-1)
    end

    return subWidget
end

function configureCharacterCategories()
    controller.ui.optionsTabBar:destroyChildren()

    for id, button in ipairs(buttons) do
        local widget = g_ui.createWidget("OptionsCategory", controller.ui.optionsTabBar)
        widget:setId(id)
        widget.Button.Icon:setIcon(button.icon)
        widget.text = button.text
        widget.Button.Title:setText(tr(button.text))
        widget.open = button.open
        if button.disabled then
            widget.Button:setEnabled(false)
            widget.Button.Arrow:setVisible(true)
            widget:setOpacity(0.5)
        end

        if button.subCategories then
            widget.subCategories = button.subCategories
            widget.subCategoriesSize = #button.subCategories
            widget.Button.Arrow:setVisible(true)

            for subId, subButton in ipairs(button.subCategories) do
                createSubWidget(widget, subId, subButton)
            end
        end

        widget:addAnchor(AnchorHorizontalCenter, "parent", AnchorHorizontalCenter)
        if id == 1 then
            widget:addAnchor(AnchorTop, "parent", AnchorTop)
            widget:setMarginTop(7)
        else
            widget:addAnchor(AnchorTop, "prev", AnchorBottom)
            -- marginUnrelated; the anchor to the bottom of a sibling starts on its last pixel
            widget:setMarginTop(11)
        end

        function widget.Button.onClick()
            local parent = widget
            local oldOpen = controller.ui.openedCategory

            if oldOpen and oldOpen ~= parent then
                if oldOpen.Button then
                    oldOpen.Button:setChecked(false)
                    oldOpen.Button.Arrow:setImageSource("/images/ui/icon-arrow7x7-down")
                end

                close(oldOpen)
            end

            if parent.subCategoriesSize then
                parent.closedSize = parent.closedSize or parent:getHeight()
                -- the header (22) plus 20 per sub button
                parent.openedSize = parent.openedSize or 22 + parent.subCategoriesSize * 20

                if not parent.opened then
                    open(parent)
                end
            end

            widget.Button:setChecked(true)
            widget.Button.Arrow:setImageSource("/images/ui/icon-arrow7x7-right")
            widget.Button.Arrow:setVisible(true)

            if controller.ui.selectedOption then
                controller.ui.selectedOption:hide()
            end

            local panelToShow = panels[parent.open]
            if panelToShow then
                closeCharacterButtons()
                panelToShow:show()
                panelToShow:setVisible(true)
                controller.ui.selectedOption = panelToShow
            else
                print("Error: panelToShow is nil or does not exist in panels")
            end

            controller.ui.openedCategory = parent
        end
    end
end

function closeCharacterButtons()
    for i = 1, controller.ui.optionsTabBar:getChildCount() do
        local widget = controller.ui.optionsTabBar:getChildByIndex(i)
        if widget and widget.subCategories then
            for subId, _ in ipairs(widget.subCategories) do
                local subWidget = widget:getChildById(subId)
                if subWidget then
                    subWidget.Button:setChecked(false)
                    subWidget.Button.Arrow:setVisible(false)
                end
            end
        end
    end
end

function createCategory(text, icon, openPanel, subCategories)
    local newCategory = {
        text = text,
        icon = icon,
        open = type(openPanel) == "string" and openPanel or getPanelName(openPanel),
        subCategories = subCategories
    }
    table.insert(buttons, newCategory)
    if type(openPanel) ~= "string" then
        panels[getPanelName(openPanel)] = openPanel
    end
    configureCharacterCategories()
end

function removeCategory(categoryText, subcategoryText)
    for i, category in ipairs(buttons) do
        if category.text == categoryText then
            if subcategoryText then
                if category.subCategories then
                    for j, subcategory in ipairs(category.subCategories) do
                        if subcategory.text == subcategoryText then
                            panels[subcategory.open] = nil
                            table.remove(category.subCategories, j)
                            break
                        end
                    end
                end
            else
                panels[category.open] = nil
                if category.subCategories then
                    for _, subcategory in ipairs(category.subCategories) do
                        panels[subcategory.open] = nil
                    end
                end
                table.remove(buttons, i)
            end
            configureCharacterCategories()
            return
        end
    end
end

function removeButton(categoryText, buttonText)
    for _, category in ipairs(buttons) do
        if category.text == categoryText then
            if category.subCategories then
                for i, subcategory in ipairs(category.subCategories) do
                    if subcategory.text == buttonText then
                        panels[subcategory.open] = nil
                        table.remove(category.subCategories, i)
                        configureCharacterCategories()
                        return
                    end
                end
            end
        end
    end
end

function addButton(categoryText, buttonText, openPanel, callback)
    for _, category in ipairs(buttons) do
        if category.text == categoryText then
            if not category.subCategories then
                category.subCategories = {}
            end
            local panelName = type(openPanel) == "string" and openPanel or getPanelName(openPanel)
            table.insert(category.subCategories, {
                text = buttonText,
                open = panelName,
                callbackFunc = callback
            })
            if type(openPanel) ~= "string" then
                panels[panelName] = openPanel
            end
            configureCharacterCategories()
            return
        end
    end
end

function getPanelName(panel)
    for name, p in pairs(panels) do
        if p == panel then
            return name
        end
    end
    return "panel_" .. tostring(panel):match("userdata: 0x(%x+)")
end

function addSubcategoryToCategory(categoryText, newSubcategory)
    addButtonToCategory(categoryText, newSubcategory)
end

function getPanel()
    return controller.ui.optionsTabContent
end

function openOptionsCategory(category, subcategory)
    if not controller.ui:isVisible() then
        show()
    end
    for i = 1, controller.ui.optionsTabBar:getChildCount() do
        local widget = controller.ui.optionsTabBar:getChildByIndex(i)
        if widget and (widget.text == category or tr(widget.text) == category) then
            widget.Button:onClick()
            if subcategory and widget.subCategories then
                for subId, _ in ipairs(widget.subCategories) do
                    local subWidget = widget:getChildById(subId)
                    if subWidget and (subWidget.text == subcategory or tr(subWidget.text) == subcategory) then
                        subWidget.Button:onClick()
                        return true
                    end
                end
            end
            return true
        end
    end
    return false
end

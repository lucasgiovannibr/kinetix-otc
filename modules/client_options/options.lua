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
    basicPanel = nil,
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
-- menu of OptionsMenuDialog.qml 79-117: the entries with `basic = true` are the simple menu (Show Advanced Options off),
-- the others the advanced one. `link` points at a sub entry another module adds (the Shortcuts page is game_mainpanel's
-- "Control Buttons"); without it the entry stays disabled.
local buttons = { {
    text = "Options",
    icon = "/images/icons/icon_options",
    open = "basicPanel",
    basic = true
}, {
    text = "Hotkeys",
    icon = "/images/icons/icon_controls",
    open = "keybindsPanel",
    callbackFunc = function() setHotkeyPage('general') end,
    basic = true
}, {
    text = "Shortcuts",
    icon = "/images/icons/icon_interface",
    link = { "Interface", "Control Buttons" },
    basic = true
}, {
    text = "Help",
    icon = "/images/icons/icon_help",
    open = "miscHelp",
    basic = true
}, {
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

-- "Show Advanced Options" (OptionsMenuDialog.qml 266-276). It is kept apart from the options table: the official
-- checkbox acts at once and Cancel does not undo it. ASSUMED(15.40): default on, so the full menu of the project stays
-- as it was; the official default was not read from the client.
local SHOW_ADVANCED_KEY = 'optionsShowAdvancedOptions'
local showAdvanced = true
local syncingAdvanced = false

-- Cancel (OptionsMenuDialog.qml 20-36): the values when the window opened (or at the last Apply). classicControl and
-- smartLeftClick follow mouseControlMode; the hotkey preset is changed by the hotkey pages, which Cancel does not undo.
local NOT_REVERTED = { classicControl = true, smartLeftClick = true, listKeybindsPanel = true }
-- state kept in client_options that is not an option of the sections (profile of client_profiles and the bot, side
-- panels opened by the arrows of game_interface, maximized window, joystick): Cancel and Reset All leave it alone
local NOT_OPTIONS = { profile = true, showLeftPanel = true, showLeftExtraPanel = true, showRightExtraPanel = true,
    openMaximized = true, rightJoystick = true }
local snapshot = nil

local function takeSnapshot()
    snapshot = {}
    for key, obj in pairs(options) do
        -- not "and/or": a value of false would give the table
        local value = obj
        if type(obj) == 'table' then
            value = obj.value
        end
        if value ~= nil and not NOT_REVERTED[key] and not NOT_OPTIONS[key] then
            snapshot[key] = value
        end
    end
end

-- keys whose value differs from the snapshot, sorted so the restore order is always the same
function getChangedOptions()
    local changed = {}
    if not snapshot then
        return changed
    end
    for key, value in pairs(snapshot) do
        if getOption(key) ~= value then
            changed[#changed + 1] = key
        end
    end
    table.sort(changed)
    return changed
end

local function restoreSnapshot()
    if not snapshot then
        return
    end
    for _, key in ipairs(getChangedOptions()) do
        setOption(key, snapshot[key])
    end
end

-- Basic page: controls that mirror state the options table does not hold
local BAR_BOX_IDS = { 'actionBarShowBottom1', 'actionBarShowBottom2', 'actionBarShowBottom3', 'actionBarShowLeft1',
    'actionBarShowLeft2', 'actionBarShowLeft3', 'actionBarShowRight1', 'actionBarShowRight2', 'actionBarShowRight3' }
local syncingBasic = false

function syncBasicMirrors()
    local basic = panels.basicPanel
    if not basic or syncingBasic then
        return
    end
    syncingBasic = true
    local hudArcs = panels.interfaceHUD and panels.interfaceHUD:recursiveGetChildById('showArcsCheckBox')
    local arcs = basic:recursiveGetChildById('basicShowArcs')
    if hudArcs and arcs then
        arcs:setChecked(hudArcs:isChecked())
    end
    -- "All" unticked greys the bars (OptionBarCheckBox $on), as on the Action Bars page
    for _, id in ipairs(BAR_BOX_IDS) do
        local from = panels.actionbars and panels.actionbars:recursiveGetChildById(id)
        local to = basic:recursiveGetChildById(id)
        if from and to then
            to:setOn(from:isOn())
        end
    end
    local loot = basic:recursiveGetChildById('lootControlMode')
    if loot then
        loot:setVisible(getOption('mouseControlMode') == 1)
    end
    syncingBasic = false
end

-- "Show Arcs" of the Basic page drives the box of the HUD page (game_healthcircle owns the arcs)
function setBasicShowArcs(checked)
    if syncingBasic then
        return
    end
    local hudArcs = panels.interfaceHUD and panels.interfaceHUD:recursiveGetChildById('showArcsCheckBox')
    if hudArcs and hudArcs:isChecked() ~= checked then
        hudArcs:setChecked(checked)
    end
    syncBasicMirrors()
end

function resetBasicPage()
    resetOptions({ 'mouseControlMode', 'lootControlMode', 'allowAllToInspectPlayer', 'autoChaseOverride',
        'quickLootAllCorpsesInArea', 'playerHudShowBars', 'allActionBar13', 'allActionBar46', 'allActionBar79',
        'actionBarShowBottom1',
        'actionBarShowBottom2', 'actionBarShowBottom3', 'actionBarShowLeft1', 'actionBarShowLeft2', 'actionBarShowLeft3',
        'actionBarShowRight1', 'actionBarShowRight2', 'actionBarShowRight3', 'framesRarity', 'antialiasingMode',
        'fullscreen', 'soundMaster' })
end

local function setupBasicComboBoxes()
    local basic = panels.basicPanel
    local mouse = basic:recursiveGetChildById('mouseControlMode')
    local loot = basic:recursiveGetChildById('lootControlMode')
    local frames = basic:recursiveGetChildById('framesRarity')
    local antialiasing = basic:recursiveGetChildById('antialiasingMode')

    -- the same lists and data as the advanced pages, so setOption finds the same value in both
    mouse:addOption(tr('Regular Controls'), 0)
    mouse:addOption(tr('Classic Controls'), 1)
    mouse:addOption(tr('Left Smart-Click'), 2)
    loot:addOption(tr('Loot: Right'), 0)
    loot:addOption(tr('Loot: SHIFT+Right'), 1)
    loot:addOption(tr('Loot: Left'), 2)
    for _, v in ipairs({ { 'None', 'none' }, { 'Frames', 'frames' }, { 'Corners', 'corners' } }) do
        frames:addOption(tr(v[1]), v[2])
    end
    for k, t in ipairs({ 'None', 'Antialiasing', 'Smooth Retro' }) do
        antialiasing:addOption(tr(t), k - 1)
    end

    mouse.onOptionChange = function(comboBox) setOption('mouseControlMode', comboBox:getCurrentOption().data) end
    loot.onOptionChange = function(comboBox) setOption('lootControlMode', comboBox:getCurrentOption().data) end
    frames.onOptionChange = function(comboBox) setOption('framesRarity', comboBox:getCurrentOption().data) end
    antialiasing.onOptionChange = function(comboBox) setOption('antialiasingMode', comboBox:getCurrentOption().data) end
end

-- Help page (OptionsPageHelp.qml)
local MANUAL_URL = 'https://www.tibia.com/gameguides/?subtopic=manual' -- 15.40 (client.exe)
local FAQ_URL = 'https://www.tibia.com/support/?subtopic=faq' -- 15.40 (client.exe)

-- The official buttons open a file dialog (zip). Here the player picks a folder and the files go to it as they are;
-- a copy also stays in backup/, in the folder of the user files, which is the only place used where the system has no
-- folder picker.
local BACKUP_OPTIONS_DIR = '/backup/options'
local BACKUP_MINIMAP_DIR = '/backup/minimap'
local PENDING_IMPORT_DIR = '/backup/pending-import'
local OPTIONS_FILES = { { '/config.otml', 'config.otml' }, { '/settings/clientoptions.json', 'clientoptions.json' } }
local MINIMAP_FILE = { '/minimap.otmm', 'minimap.otmm' }
local IMPORT_DONE_KEY = 'optionsImportCompleted'

local infoBox = nil

local function closeInfoBox()
    if infoBox then
        infoBox:destroy()
        infoBox = nil
    end
end

local function showInfo(caption, text)
    closeInfoBox()
    infoBox = displayGeneralBox(caption, text, { { text = tr('Ok'), callback = closeInfoBox } }, closeInfoBox,
        closeInfoBox)
    if modules.game_interface then
        modules.game_interface.blockInterfaceBehind(infoBox)
    end
    return infoBox
end

-- folder of the user files as the system shows it
local function systemPath(path)
    local dir = g_resources.getWriteDir() or ''
    if dir ~= '' and not dir:match('[/\\]$') then
        dir = dir .. '/'
    end
    return dir .. (path:gsub('^/', ''))
end

local function copyResource(from, to)
    if not g_resources.fileExists(from) then
        return false
    end
    local ok, data = pcall(g_resources.readFileContents, from)
    if not ok or not data then
        return false
    end
    return g_resources.writeFileContents(to, data) and true or false
end

function refreshHelpPage()
    local page = panels.miscHelp
    if not page then
        return
    end
    -- controller.isInGame: Client Help and Compendium only while logged in
    local online = g_game.isOnline()
    for _, id in ipairs({ 'clientHelpRow', 'inGameSpacer', 'compendiumRow' }) do
        local widget = page:recursiveGetChildById(id)
        if widget then
            widget:setVisible(online)
        end
    end
end

-- controller.activateLensehelp: the window leaves the screen, so that the lens can reach what is behind it
function startClientHelp()
    if not g_game.isOnline() or not modules.game_lenshelp then
        return
    end
    hide()
    modules.game_lenshelp.startLensHelp()
end

function showCompendium()
    if modules.game_compendium and modules.game_compendium.show then
        modules.game_compendium.show()
    end
end

function showRuleViolationsText()
    return showInfo(tr('Reporting Rule Violations'), tr('To report violations against the Tibia Rules click\non a character or a statement in the chat console.\nSelect the appropriate "Report" option in the menu,\nthen follow the instructions to specify your report.'))
end

function openManualUrl()
    g_platform.openUrl(MANUAL_URL)
end

function openFaqUrl()
    g_platform.openUrl(FAQ_URL)
end

local ABOUT_WEBSITE_URL = 'https://www.tibia.com' -- the www.tibia.com button of AboutDialog.qml

-- AboutDialog.qml: caption "Info", the client type, "Version %1", the official website and Ok (Enter and Esc close it)
function showAboutDialog()
    closeInfoBox()
    local dialog = g_ui.loadUI('styles/misc/about', rootWidget)
    infoBox = dialog
    local frame = dialog:getChildById('infoFrame')
    frame:getChildById('clientType'):setText(g_app.getName())
    frame:getChildById('clientVersion'):setText(tr('Version %s', g_app.getVersion()))
    local commit = g_app.getBuildCommit and g_app.getBuildCommit() or ''
    local commitLine = frame:getChildById('buildCommit')
    commitLine:setText(commit)
    commitLine:setVisible(commit ~= '')
    frame:getChildById('buildInfo'):setText(string.format('%s %s', g_app.getBuildCompiler(), g_app.getBuildDate()))
    frame:getChildById('websiteRow'):getChildById('websiteButton').onClick = function()
        g_platform.openUrl(ABOUT_WEBSITE_URL)
    end
    dialog:getChildById('okButton').onClick = closeInfoBox
    dialog.onEnter = closeInfoBox
    dialog.onEscape = closeInfoBox
    -- the frame fits its lines; the dialog grows to the frame, the separator and Ok. The fit of the frame ends only
    -- in a later layout pass (its height right after the load is still the old one), so the dialog follows it
    local okButton = dialog:getChildById('okButton')
    local function fitDialog()
        dialog:setHeight(dialog:getPaddingTop() + frame:getHeight() + 10 + 2 + 10 + okButton:getHeight() +
            dialog:getPaddingBottom())
    end
    frame.onGeometryChange = fitDialog
    frame:getLayout():update()
    fitDialog()
    if modules.game_interface then
        modules.game_interface.blockInterfaceBehind(dialog)
    end
    dialog:raise()
    dialog:focus()
    return dialog
end

-- the folder comes in UTF-8 and the texts of the client are latin1
local function displayPath(path)
    return (path:gsub('([\194\195])([\128-\191])', function(lead, char)
        return lead == '\195' and string.char(char:byte() + 64) or char
    end))
end

-- calls callback with the folder the player picked, or with nil where there is no picker; nothing when cancelled
local function pickFolder(title, callback)
    if not g_platform.openFolderDialog or not g_platform.openFolderDialog(title) then
        if g_platform.isFolderDialogOpen and g_platform.isFolderDialogOpen() then
            return
        end
        return callback(nil)
    end
    local function wait()
        if g_platform.isFolderDialogOpen() then
            return controller:scheduleEvent(wait, 100)
        end
        local folder = g_platform.getDialogFolder()
        if folder ~= '' then
            callback((folder:gsub('[/\\]$', '')))
        end
    end
    wait()
end

local function exportFiles(files, dir)
    g_resources.makeDir(dir)
    local copied = 0
    for _, file in ipairs(files) do
        if copyResource(file[1], dir .. '/' .. file[2]) then
            copied = copied + 1
        end
    end
    return copied > 0
end

local function export(files, dir)
    local ok = exportFiles(files, dir)
    pickFolder(tr('Select export folder...'), function(folder)
        local target = folder or systemPath(dir)
        if folder and ok then
            for _, file in ipairs(files) do
                local copy = dir .. '/' .. file[2]
                if g_resources.fileExists(copy) then
                    ok = g_platform.copyFile(systemPath(copy), folder .. '/' .. file[2]) and ok
                end
            end
        end
        if ok then
            return showInfo(tr('Info'), tr('Export completed.') .. '\n\n' .. displayPath(target))
        end
        showInfo(tr('Export Error'), tr('The files could not be written to:') .. '\n' .. displayPath(target))
    end)
end

function requestExportAllOptions()
    g_settings.save()
    export(OPTIONS_FILES, BACKUP_OPTIONS_DIR)
end

function requestExportMinimap()
    -- what is explored in this session is still in memory: write it first, as game_minimap does at logout
    if g_game.isOnline() then
        g_minimap.saveOtmm(MINIMAP_FILE[1])
    end
    export({ MINIMAP_FILE }, BACKUP_MINIMAP_DIR)
end

-- backup files found in the folder (or in backup/ without one), as { from, to, name } for the import
local function findBackupFiles(folder)
    local found = {}
    if folder then
        for _, file in ipairs({ OPTIONS_FILES[1], OPTIONS_FILES[2], MINIMAP_FILE }) do
            local from = folder .. '/' .. file[2]
            if g_platform.fileExists(from) then
                found[#found + 1] = { from, file[1], file[2], external = true }
            end
        end
        return found
    end
    for _, file in ipairs(OPTIONS_FILES) do
        local from = BACKUP_OPTIONS_DIR .. '/' .. file[2]
        if g_resources.fileExists(from) then
            found[#found + 1] = { from, file[1], file[2] }
        end
    end
    local minimap = BACKUP_MINIMAP_DIR .. '/' .. MINIMAP_FILE[2]
    if g_resources.fileExists(minimap) then
        found[#found + 1] = { minimap, MINIMAP_FILE[1], MINIMAP_FILE[2] }
    end
    return found
end

-- The files go to backup/pending-import and the client restarts: the modules save their own files when they close
-- (action bars, minimap, settings), so they are put in place on the next start, before those modules load
-- (applyPendingImport).
local function confirmImport(folder)
    local found = findBackupFiles(folder)
    if #found == 0 then
        return showInfo(tr('Import Error'), tr('No backup was found in:') .. '\n' .. displayPath(folder or systemPath('/backup')))
    end
    closeInfoBox()
    local function accept()
        closeInfoBox()
        g_resources.makeDir(PENDING_IMPORT_DIR)
        for _, file in ipairs(found) do
            local pending = PENDING_IMPORT_DIR .. '/' .. file[3]
            if file.external then
                g_platform.copyFile(file[1], systemPath(pending))
            else
                copyResource(file[1], pending)
            end
        end
        controller:scheduleEvent(function()
            g_app.restart()
        end, 500)
    end
    local names = {}
    for _, file in ipairs(found) do
        names[#names + 1] = file[3]
    end
    infoBox = displayGeneralBox(tr('Import Options/Minimap'),
        tr('Restore either your minimap files or all your client options as well as per-character configuration files from a previously created backup. Warning! If you restore your client options, all of your current settings will be lost!') ..
        '\n\n' .. table.concat(names, ', ') .. '\n\n' .. tr('The client will restart afterwards.'), {
            { text = tr('Cancel'), callback = closeInfoBox },
            { text = tr('Ok'), callback = accept }
        }, accept, closeInfoBox)
    if modules.game_interface then
        modules.game_interface.blockInterfaceBehind(infoBox)
    end
    return infoBox
end

function requestImportAllOptions()
    pickFolder(tr('Select import folder...'), confirmImport)
end

-- called at the start of the module, before the options are read and before game_actionbar and game_minimap load
local function applyPendingImport()
    local applied = false
    for _, file in ipairs(OPTIONS_FILES) do
        local pending = PENDING_IMPORT_DIR .. '/' .. file[2]
        if copyResource(pending, file[1]) then
            g_resources.deleteFile(pending)
            applied = true
            if file[1] == '/config.otml' then
                g_configs.loadSettings('/config.otml')
            end
        end
    end
    local pendingMinimap = PENDING_IMPORT_DIR .. '/' .. MINIMAP_FILE[2]
    if copyResource(pendingMinimap, MINIMAP_FILE[1]) then
        g_resources.deleteFile(pendingMinimap)
        applied = true
    end
    if applied then
        g_settings.set(IMPORT_DONE_KEY, true)
    end
end

local function showImportDone()
    if not g_settings.getBoolean(IMPORT_DONE_KEY, false) then
        return
    end
    g_settings.remove(IMPORT_DONE_KEY)
    showInfo(tr('Info'), tr('Import completed.'))
end

-- every option of every page except the hotkeys and the action bar contents (optionsmenu_reset_all_options_warning)
function getResetAllKeys()
    local keys = {}
    for key, value in pairs(defaultValues) do
        if value ~= nil and not NOT_REVERTED[key] and not NOT_OPTIONS[key] then
            keys[#keys + 1] = key
        end
    end
    table.sort(keys)
    return keys
end

function requestResetAllOptions()
    requestReset(function()
        resetOptions(getResetAllKeys())
    end, tr('You are about to reset the options of all sections to their default value. Note, however, that hotkeys and all actions bound to the action bars will not be changed.'))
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

    setupBasicComboBoxes()
end

-- Saved values of the old slider (10 to 501, 501 = no limit): 501 becomes the box, anything above 200 becomes 200
-- (OptionsPageGraphics.qml: 10 to 200)
function migrateFrameRateLimit()
    if not g_settings.exists('backgroundFrameRate') then
        return
    end
    local saved = g_settings.getNumber('backgroundFrameRate', 200)
    -- before 13-N1 the box only mirrored backgroundFrameRate == 501 and noFrameLimit was never saved: keep the
    -- limit the player had (60 stays 60, 501 or 0 stays without a limit)
    if not g_settings.exists('noFrameLimit') then
        g_settings.set('noFrameLimit', saved >= 501 or saved <= 0)
    end
    -- the slider goes from 10 to 200
    if saved > 200 then
        g_settings.set('backgroundFrameRate', 200)
    elseif saved < 10 then
        g_settings.set('backgroundFrameRate', 10)
    end
end

-- The chat backlog default went from 100 to the official 1000 (CHAT/maxChatBacklogLength): every client saved the old
-- default at its first start, so a saved 100 is moved once to 1000
function migrateConsoleMaxLines()
    if g_settings.getNumber('consoleMaxLinesRevision', 0) >= 1 then
        return
    end
    if g_settings.exists('consoleMaxLines') and g_settings.getNumber('consoleMaxLines', 1000) == 100 then
        g_settings.set('consoleMaxLines', 1000)
    end
    g_settings.set('consoleMaxLinesRevision', 1)
end

local function setup()
    panels.gameMapPanel = modules.game_interface.getMapPanel()

    setupComboBox()
    migrateSoundSettings()
    migrateFrameRateLimit()
    migrateConsoleMaxLines()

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
    applyPendingImport()
    showAdvanced = g_settings.getBoolean(SHOW_ADVANCED_KEY, true)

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

    panels.basicPanel = g_ui.loadUI('styles/basic/basic', controller.ui.optionsTabContent)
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

    syncingAdvanced = true
    controller.ui.showAdvancedCheckBox:setChecked(showAdvanced)
    syncingAdvanced = false
    -- the frame keeps its 175 px and grows to the left when a translation is longer (the pt text is wider)
    local advancedBox = controller.ui.showAdvancedCheckBox
    advancedBox:setWidth(math.max(advancedBox:getWidth(),
        advancedBox:getTextOffset().x + advancedBox:getTextSize().width + 6))
    configureCharacterCategories()
    refreshHelpPage()

    controller.ui.versionLabel:setText(tr('Version: %s', g_app.getVersion()))
    local locale = modules.client_locales and modules.client_locales.getCurrentLocale()
    if locale then
        controller.ui.languageButton.flag:setImageSource('/images/flags/' .. locale.name)
    end

    addEvent(setup)
    scheduleEvent(showImportDone, 1500)
    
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
    closeInfoBox()
    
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
    refreshHelpPage()
    sendClientOptions()
end

-- 0x2E SETCLIENTOPTIONS on login: the server keeps no copy of "Allow All to Inspect Me" (valid for every character of
-- this client, help text of the official option), so it is sent again at each game start. ASSUMED(15.40)
function sendClientOptions()
    local option = options.allowAllToInspectPlayer
    option.action(option.value, options, controller, panels, extraWidgets)
end

function controller:onGameEnd()
    refreshHelpPage()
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


    -- every page that shows the option follows it (the Basic page repeats controls of the advanced pages)
    for _, panel in pairs(panels) do
        local widget = panel:recursiveGetChildById(key)
        if widget then
            local class = widget:getStyle().__class
            if class == 'UICheckBox' or class == 'UIMenuOptionCheckBox' then
                widget:setChecked(value)
            elseif class == 'UIScrollBar' then
                widget:setValue(value)
            elseif widget:recursiveGetChildById('valueBar') then
                widget:recursiveGetChildById('valueBar'):setValue(value)
            elseif widget.setCurrentOptionByData then
                widget:setCurrentOptionByData(value, true)
            end
        end
    end

    g_settings.set(key, value)
    syncProtocolSoundSettings(key)
    syncBasicMirrors()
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
    if not controller.ui:isVisible() then
        -- the hotkey dialogs hide the window for a moment and show it again: the snapshot of the first opening stays
        if not snapshot then
            takeSnapshot()
        end
        refreshHelpPage()
        syncBasicMirrors()
    end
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

-- closes without undoing and keeps the snapshot (the hotkey dialogs hide the window for a while); the window is left
-- through okOptions or cancelOptions
function hide()
    takeMarkedBars()
    controller.ui:hide()
    if extraWidgets.optionsButton then
        extraWidgets.optionsButton:setOn(false)
    end
end

-- Ok and Apply (OptionsMenuDialog.qml okButtonClicked/applyButtonClicked): the values in force become the ones Cancel
-- goes back to
function saveOptions()
    local bars = takeMarkedBars()
    if #bars > 0 then
        modules.game_actionbar.clearActionBars(bars)
    end
    g_settings.save()
    if controller.ui:isVisible() then
        takeSnapshot()
    end
end

-- Cancel (cancelButtonClicked): every control applies at once as a preview; leaving with Cancel puts the values of
-- the snapshot back
function cancelOptions()
    restoreSnapshot()
    snapshot = nil
    hide()
end

-- Ok (okButtonClicked); Enter does nothing in OptionsMenuDialog.qml (onReturnPressedFunction undefined)
function okOptions()
    saveOptions()
    snapshot = nil
    hide()
end

function toggle()
    if controller.ui:isVisible() then
        cancelOptions()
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

-- "No Frame Rate Limit" is its own option (OptionsPageGraphics.qml noFpsLimitEnabled); kept for old callers
function setNoFrameLimit(unlimited)
    setOption('noFrameLimit', unlimited and true or false)
end


-- Reset button of an options page: back to the shipped values
local resetBox = nil

local function closeResetBox()
    if resetBox then
        resetBox:destroy()
        resetBox = nil
    end
end

-- official FUN_14045a4f0: every Reset asks first, Enter is Ok and Esc is Cancel. The reset values are a preview like any
-- other change: Cancel of the Options window undoes them (optionsmenu_reset_confirmation).
-- warning: replaces the text of the section (hotkey pages, Reset All Options)
function requestReset(action, warning)
    closeResetBox()
    local function accept()
        closeResetBox()
        action()
    end
    warning = warning or tr('You are about to reset all options in the current section to their default value.')
    resetBox = displayGeneralBox(tr('Reset Options'),
        warning .. '\n\n' .. tr('To confirm these changes, click on "Ok" below.') .. ' ' ..
        tr('In order to save these changes, you also need to leave the Options menu by clicking on "Ok" or "Apply".'), {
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

-- Help page "Clear Cache": wipes every saved setting and restarts, so it asks first
-- (only Yes runs it; No, Enter and Esc keep everything)
function requestClearCache()
    closeResetBox()
    local function accept()
        closeResetBox()
        g_settings.clear()
        controller:scheduleEvent(function()
            g_app.restart()
        end, 1000)
    end
    resetBox = displayGeneralBox(tr('Clear Cache'),
        tr('You are about to delete every saved setting of the client. The client will restart afterwards.') ..
        '\n\n' .. tr('Do you want to continue?'), {
            { text = tr('Yes'), callback = accept },
            { text = tr('No'), callback = closeResetBox }
        }, closeResetBox, closeResetBox)
    if modules.game_interface then
        modules.game_interface.blockInterfaceBehind(resetBox)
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

-- sub entry `subText` of the category `categoryText`, as another module added it
local function findSubButton(categoryText, subText)
    for _, category in ipairs(buttons) do
        if category.text == categoryText and category.subCategories then
            for _, sub in ipairs(category.subCategories) do
                if sub.text == subText then
                    return sub
                end
            end
        end
    end
end

function configureCharacterCategories()
    controller.ui.optionsTabBar:destroyChildren()
    -- the old category widgets are gone
    controller.ui.openedCategory = nil

    local id = 0
    for _, button in ipairs(buttons) do
        if (button.basic and not showAdvanced) or (not button.basic and showAdvanced) then
            id = id + 1
            createCategoryWidget(id, button)
        end
    end
end

function isShowingAdvancedOptions()
    return showAdvanced
end

-- "Show Advanced Options": the menu changes at once and the first page of the new menu opens
-- persist false: only the menu changes, the choice the user made in the box stays saved (a page opened from
-- another module; in the official client the box changes only by the user's click)
local persistAdvanced = true

function setShowAdvancedOptions(value, persist)
    value = value and true or false
    local box = controller.ui.showAdvancedCheckBox
    if box:isChecked() ~= value then
        -- the box calls back here with the same value
        local previousPersist = persistAdvanced
        persistAdvanced = persist ~= false
        box:setChecked(value)
        persistAdvanced = previousPersist
        return
    end
    if syncingAdvanced or showAdvanced == value then
        return
    end
    showAdvanced = value
    if persistAdvanced and persist ~= false then
        g_settings.set(SHOW_ADVANCED_KEY, value)
    end

    if controller.ui.selectedOption then
        controller.ui.selectedOption:hide()
        controller.ui.selectedOption = nil
    end
    configureCharacterCategories()
    local first = controller.ui.optionsTabBar:getChildByIndex(1)
    if first and controller.ui:isVisible() then
        first.Button:onClick()
    end
end

function createCategoryWidget(id, button)
    do
        local widget = g_ui.createWidget("OptionsCategory", controller.ui.optionsTabBar)
        widget:setId(id)
        widget.Button.Icon:setIcon(button.icon)
        widget.text = button.text
        widget.Button.Title:setText(tr(button.text))
        widget.open = button.open
        widget.callbackFunc = button.callbackFunc
        widget.link = button.link
        if button.link then
            local sub = findSubButton(button.link[1], button.link[2])
            widget.open = sub and sub.open
            widget.callbackFunc = sub and sub.callbackFunc
        end
        if button.disabled or (button.link and not widget.open) then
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
            if parent.callbackFunc then
                parent.callbackFunc()
            end
            if parent.open == 'basicPanel' then
                syncBasicMirrors()
            end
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

function openOptionsCategory(category, subcategory, triedOtherMenu)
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
    -- an entry of the current menu that opens the same page (Shortcuts -> Interface / Control Buttons)
    for i = 1, controller.ui.optionsTabBar:getChildCount() do
        local widget = controller.ui.optionsTabBar:getChildByIndex(i)
        local link = widget and widget.link
        if link and link[1] == category and link[2] == subcategory and widget.open and widget.Button:isEnabled() then
            widget.Button:onClick()
            return true
        end
    end
    -- the page is only in the other menu (e.g. "Interface" while the simple menu is shown): the menu changes, the
    -- saved choice of the box does not
    if not triedOtherMenu then
        local previous = showAdvanced
        setShowAdvancedOptions(not previous, false)
        if openOptionsCategory(category, subcategory, true) then
            return true
        end
        setShowAdvancedOptions(previous, false)
    end
    return false
end

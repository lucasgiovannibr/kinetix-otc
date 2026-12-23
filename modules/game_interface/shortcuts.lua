-- Game actions of the official client that open a window or switch something kept by another module. The names are the
-- ones of client.en.qm and the keys the default ones of client.exe 15.40 ("hotkeySets"/"GlobalShortcuts"). The other
-- actions are registered by the module they belong to (console, minimap, battle, walk...).

local function call(moduleName, functionName, ...)
    local module = modules[moduleName]
    if module and module[functionName] then
        return module[functionName](...)
    end
end

-- a function to be called with these arguments when the key is pressed (the module may be loaded later)
local function open(moduleName, functionName, ...)
    local args = { ... }
    return function() call(moduleName, functionName, unpack(args)) end
end

local function toggleOption(key)
    return function()
        local options = modules.client_options
        options.setOption(key, not options.getOption(key))
    end
end

-- { category, action, key with the chat on, key with the chat off, function }
local SHORTCUTS = {
    { 'Battle List', 'Attack Next Target', '', 'Space', open('game_battle', 'attackNext') },
    { 'Battle List', 'Attack Previous Target', '', 'Ctrl+Space', open('game_battle', 'attackNext', true) },
    { 'Combat', 'Toggle Chase Mode', '', '', open('game_hotkeys', 'toggleChaseMode') },
    { 'Containers', 'Toggle Manual Sort Mode', '', 'Shift+S', open('game_containers', 'toggleManualSortMode') },

    { 'Dialogs', 'Open Compendium', '', '', open('game_compendium', 'show') },
    { 'Dialogs', 'Open Cyclopedia - Bestiary', '', '', open('game_cyclopedia', 'openPage', 'bestiary') },
    { 'Dialogs', 'Open Cyclopedia - Character', '', '', open('game_cyclopedia', 'openPage', 'character') },
    { 'Dialogs', 'Open Cyclopedia - Charms', '', '', open('game_cyclopedia', 'openPage', 'charms') },
    { 'Dialogs', 'Open Cyclopedia - Items', '', '', open('game_cyclopedia', 'openPage', 'items') },
    { 'Dialogs', 'Open Cyclopedia - Magical Archive', '', '', open('game_cyclopedia', 'openPage', 'magicalArchives') },
    { 'Dialogs', 'Open Cyclopedia - Map', '', 'M', open('game_cyclopedia', 'openPage', 'map') },
    { 'Dialogs', 'Open Exaltation Forge', '', '', function()
        local forge = modules.game_forge and modules.game_forge.ForgeController
        if forge then forge:toggle() end
    end },
    { 'Dialogs', 'Open Options', '', '', open('client_options', 'toggle') },
    { 'Dialogs', 'Open Options - Custom Hotkeys', 'Ctrl+K', 'Ctrl+K', open('client_options', 'openCustomHotkeys') },
    { 'Dialogs', 'Open Prey Dialog', 'Ctrl+Y', 'Ctrl+Y', open('game_prey', 'toggle') },
    { 'Dialogs', 'Open Reward Wall', '', '', open('game_rewardwall', 'toggle') },
    { 'Dialogs', 'Open Social - Join Team', '', '', open('game_social', 'openTab', 'join') },
    { 'Dialogs', 'Open Social - Assemble Team', '', '', open('game_social', 'openTab', 'assemble') },
    { 'Dialogs', 'Open Social - Friend List', '', '', open('game_social', 'openTab', 'friends') },
    { 'Dialogs', 'Open Social - Friends Invitations', '', '', open('game_social', 'openTab', 'invites') },
    { 'Dialogs', 'Open Social - Friends Search', '', '', open('game_social', 'openTab', 'search') },
    { 'Dialogs', 'Open Social - Badges', '', '', open('game_social', 'openTab', 'badges') },
    { 'Dialogs', 'Open Social - Friends Config', '', '', open('game_social', 'openTab', 'config') },
    { 'Dialogs', 'Open Weapon Proficiency', '', '', open('game_proficiency', 'toggle') },
    { 'Dialogs', 'Open Wheel of Destiny', '', '', open('game_wheel', 'toggle') },

    { 'Misc.', 'Activate Lenshelp', 'Ctrl+H', 'Ctrl+H', open('game_lenshelp', 'toggleLensHelp') },
    { 'Misc.', 'Customise Character', '', '', function() g_game.requestOutfit() end },
    { 'Misc.', 'Next Hotkey Preset', 'Ctrl+J', 'Ctrl+J', open('client_options', 'switchHotkeyPreset', 1) },
    { 'Misc.', 'Previous Hotkey Preset', '', '', open('client_options', 'switchHotkeyPreset', -1) },

    { 'Windows', 'Show/hide analytics selector', '', '', open('game_analyser', 'toggle') },
    { 'Windows', 'Show/hide hunting analyser', '', '', open('game_analyser', 'toggleAnalyserWidget', 'huntingButton') },
    { 'Windows', 'Show/hide loot analyser', '', '', open('game_analyser', 'toggleAnalyserWidget', 'lootButton') },
    { 'Windows', 'Show/hide supply analyser', '', '', open('game_analyser', 'toggleAnalyserWidget', 'supplyButton') },
    { 'Windows', 'Show/hide impact analyser', '', '', open('game_analyser', 'toggleAnalyserWidget', 'impactButton') },
    { 'Windows', 'Show/hide input analyser', '', '', open('game_analyser', 'toggleAnalyserWidget', 'damageButton') },
    { 'Windows', 'Show/hide XP analyser', '', '', open('game_analyser', 'toggleAnalyserWidget', 'xpButton') },
    { 'Windows', 'Show/hide drop tracker', '', '', open('game_analyser', 'toggleAnalyserWidget', 'dropButton') },
    { 'Windows', 'Show/hide boss cooldowns', '', '', open('game_analyser', 'toggleAnalyserWidget', 'bossButton') },
    { 'Windows', 'Show/hide imbuement tracker', '', '', open('game_imbuementtracker', 'toggle') },
    { 'Windows', 'Show/hide player guide', '', '', open('game_playerguide', 'toggle') },
    { 'Windows', 'Show/hide quest tracker', '', '', function()
        local questLog = modules.game_questlog and modules.game_questlog.questLogController
        if questLog then questLog:toggleMiniWindowsTracker() end
    end }
}

for _, side in ipairs({ { 'Bottom', 'allActionBar13' }, { 'Left', 'allActionBar46' }, { 'Right', 'allActionBar79' } }) do
    for bar = 1, 3 do
        table.insert(SHORTCUTS, { 'Action Bar', string.format('Show/hide %s Action Bar %d', side[1], bar), '', '',
            toggleOption('actionBarShow' .. side[1] .. bar) })
    end
    table.insert(SHORTCUTS, { 'Action Bar', string.format('Show/hide %s Action Bars', side[1]), '', '',
        toggleOption(side[2]) })
end

-- a letter, number or space typed in a field of a window on the screen (the search of a mini window) is only text
function isTypingKey(keyCode)
    local modifiers = g_keyboard.getModifiers()
    if modifiers ~= KeyboardNoModifier and modifiers ~= KeyboardShiftModifier then
        return false
    end
    if not keyCode or #(KeyCodeDescs[keyCode] or '') ~= 1 and keyCode ~= KeySpace then
        return false
    end
    local widget = rootWidget
    while widget:getFocusedChild() do
        widget = widget:getFocusedChild()
    end
    return widget:getClassName() == 'UITextEdit' and widget:isEditable()
end

-- a default key of this list does not work while the player uses the same key in something else: an action button, a
-- hotkey of its own or another action
local function takenByPlayer(index, keyCombo)
    if Keybind.configs.keybinds[Keybind.currentPreset]:getNode(index) then
        return false
    end
    for other, keybind in pairs(Keybind.defaultKeybinds) do
        if other ~= index then
            local keys = Keybind.getKeybindKeys(keybind.category, keybind.action)
            if keys.primary == keyCombo or keys.secondary == keyCombo then
                return true
            end
        end
    end
    if call('game_actionbar', 'isActionBarHotkey', keyCombo) or call('game_hotkeys', 'isHotkeyUsedByManager', keyCombo) then
        return true
    end
    for _, hotkey in ipairs(Keybind.hotkeys[Keybind.chatMode][Keybind.currentPreset] or {}) do
        if hotkey.primary == keyCombo or hotkey.secondary == keyCombo then
            return true
        end
    end
    return false
end

function registerShortcuts()
    for _, shortcut in ipairs(SHORTCUTS) do
        local category, action, callback = shortcut[1], shortcut[2], shortcut[5]
        Keybind.new(category, action, { [CHAT_MODE.ON] = shortcut[3], [CHAT_MODE.OFF] = shortcut[4] }, '')
        Keybind.bind(category, action, { {
            type = KEY_DOWN,
            callback = function(_, keyCode)
                if not g_game.isOnline() or isTypingKey(keyCode) then
                    return
                end
                if keyCode and takenByPlayer(category .. '_' .. action,
                    determineKeyComboDesc(keyCode, g_keyboard.getModifiers())) then
                    return
                end
                callback()
            end
        } }, gameRootPanel)
    end
end

function unregisterShortcuts()
    for _, shortcut in ipairs(SHORTCUTS) do
        Keybind.delete(shortcut[1], shortcut[2])
    end
end

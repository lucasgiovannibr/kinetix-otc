-- Shortcuts offline tests: names and default keys of the game actions of client.exe 15.40, one pressed key for each
-- function, keys of the player kept (renamed actions, keys already in use) and the walking keys.
--   powershell -File tools\run_lua_tests.ps1 -Suite atalhos
-- Each result goes to the log as "LUATEST PASS|FAIL <name>". Nothing here talks to a server.

local passed, failed = 0, 0

local function test(name, fn)
    local ok, err = pcall(fn)
    if ok then passed = passed + 1 else failed = failed + 1 end
    g_logger.info('LUATEST ' .. (ok and 'PASS ' or 'FAIL ') .. name .. (ok and '' or ' ' .. tostring(err)))
end

local function eq(actual, expected, label)
    if actual ~= expected then
        error((label or 'value') .. ': expected ' .. tostring(expected) .. ', got ' .. tostring(actual), 2)
    end
end

-- replaces functions while fn runs
local function with(list, fn)
    local old = {}
    for i, entry in ipairs(list) do
        old[i] = entry[1][entry[2]]
        entry[1][entry[2]] = entry[3]
    end
    local ok, err = pcall(fn)
    for i, entry in ipairs(list) do entry[1][entry[2]] = old[i] end
    if not ok then error(err, 0) end
end

local function press(index)
    local keybind = Keybind.defaultKeybinds[index]
    assert(keybind, 'not registered: ' .. index)
    for _, callback in ipairs(keybind.callbacks) do
        if callback.type ~= KEY_UP then callback.callback(nil, nil) end
    end
end

local function online(fn, extra)
    local list = { { g_game, 'isOnline', function() return true end } }
    for _, entry in ipairs(extra or {}) do table.insert(list, entry) end
    with(list, fn)
end

local ON, OFF = CHAT_MODE.ON, CHAT_MODE.OFF

-- { action, chat on, chat off, secondary }
local KEYS = {
    { 'Battle List_Attack Next Target', '', 'Space' }, { 'Battle List_Attack Previous Target', '', 'Ctrl+Space' },
    { 'Containers_Toggle Manual Sort Mode', '', 'Shift+S' }, { 'Dialogs_Open Cyclopedia - Map', '', 'M' },
    { 'Dialogs_Open Options - Custom Hotkeys', 'Ctrl+K', 'Ctrl+K' }, { 'Dialogs_Open Prey Dialog', 'Ctrl+Y', 'Ctrl+Y' },
    { 'Dialogs_Open Questlog', 'Ctrl+U', 'Ctrl+U' }, { 'Misc._Activate Lenshelp', 'Ctrl+H', 'Ctrl+H' },
    { 'Misc._Next Hotkey Preset', 'Ctrl+J', 'Ctrl+J' }, { 'Misc._Logout', 'Ctrl+L', 'Ctrl+L', 'Ctrl+Q' },
    { 'UI_Toggle Fullscreen', 'Ctrl+F', 'Ctrl+F', 'Alt+Enter' },
    { 'UI_Show/hide FPS / lag indicator', 'Alt+F8', 'Alt+F8' }, { 'Chat Text_Copy to clipboard', 'Ctrl+C', 'Ctrl+C' },
    { 'Chat Text_Select All', 'Ctrl+A', '' }, { 'Movement_Go North', '', 'W' }, { 'Movement_Go West', '', 'A' },
    { 'Movement_Go South', '', 'S' }, { 'Movement_Go East', '', 'D' }, { 'Movement_Go North-West', '', 'Q' },
    { 'Movement_Go South-West', '', 'Z' }, { 'Movement_Go North-East', '', 'E' }, { 'Movement_Go South-East', '', 'C' },
    { 'Windows_Show/hide skills window', 'Alt+S', 'Alt+S' }, { 'Dialogs_Open Task Board', '', '' },
    { 'Dialogs_Open Manage Containers', '', '' }, { 'Windows_Show/hide Hotkeys', '', '' }
}

local function run()
    test('official names and default keys', function()
        local wrong = {}
        for _, entry in ipairs(KEYS) do
            local keybind = Keybind.defaultKeybinds[entry[1]]
            local got = keybind and string.format('%s|%s|%s', tostring(keybind.keys[ON].primary or ''),
                tostring(keybind.keys[OFF].primary or ''), tostring(keybind.keys[OFF].secondary or '')) or 'missing'
            local want = string.format('%s|%s|%s', entry[2], entry[3], entry[4] or '')
            if got ~= want then wrong[#wrong + 1] = entry[1] .. ' ' .. got .. ' (want ' .. want .. ')' end
        end
        assert(#wrong == 0, table.concat(wrong, '; '))
    end)

    test('no default key belongs to two actions', function()
        for _, mode in ipairs({ ON, OFF }) do
            local owner = {}
            for index, keybind in pairs(Keybind.defaultKeybinds) do
                for _, key in pairs(keybind.keys[mode]) do
                    if key ~= '' then
                        assert(not owner[key], key .. ': ' .. index .. ' and ' .. tostring(owner[key]))
                        owner[key] = index
                    end
                end
            end
        end
    end)

    test('every shortcut calls its function, and none of them offline', function()
        local calls = {}
        local function spy(moduleName, name)
            local module = modules[moduleName]
            assert(module and type(module[name]) == 'function', moduleName .. '.' .. name .. ' does not exist')
            return { module, name, function(...) table.insert(calls, name .. ':' .. table.concat({ ... }, ',')) end }
        end
        local spies = {
            spy('game_battle', 'attackNext'), spy('game_hotkeys', 'toggleChaseMode'),
            spy('game_containers', 'toggleManualSortMode'), spy('game_compendium', 'show'),
            spy('game_cyclopedia', 'openPage'), spy('client_options', 'toggle'),
            spy('client_options', 'openCustomHotkeys'), spy('client_options', 'switchHotkeyPreset'),
            spy('game_prey', 'toggle'), spy('game_rewardwall', 'toggle'), spy('game_social', 'openTab'),
            spy('game_proficiency', 'toggle'), spy('game_wheel', 'toggle'), spy('game_lenshelp', 'toggleLensHelp'),
            spy('game_analyser', 'toggle'), spy('game_analyser', 'toggleAnalyserWidget'),
            spy('game_imbuementtracker', 'toggle'), spy('game_playerguide', 'toggle')
        }
        table.insert(spies, { g_game, 'requestOutfit', function() table.insert(calls, 'requestOutfit') end })
        local expected = {
            ['Battle List_Attack Next Target'] = 'attackNext:', ['Combat_Toggle Chase Mode'] = 'toggleChaseMode:',
            ['Containers_Toggle Manual Sort Mode'] = 'toggleManualSortMode:', ['Dialogs_Open Compendium'] = 'show:',
            ['Dialogs_Open Cyclopedia - Magical Archive'] = 'openPage:magicalArchives',
            ['Dialogs_Open Options'] = 'toggle:', ['Dialogs_Open Options - Custom Hotkeys'] = 'openCustomHotkeys:',
            ['Dialogs_Open Prey Dialog'] = 'toggle:', ['Dialogs_Open Reward Wall'] = 'toggle:',
            ['Dialogs_Open Social - Friends Config'] = 'openTab:config', ['Dialogs_Open Weapon Proficiency'] = 'toggle:',
            ['Dialogs_Open Wheel of Destiny'] = 'toggle:', ['Misc._Activate Lenshelp'] = 'toggleLensHelp:',
            ['Misc._Customise Character'] = 'requestOutfit', ['Misc._Next Hotkey Preset'] = 'switchHotkeyPreset:1',
            ['Misc._Previous Hotkey Preset'] = 'switchHotkeyPreset:-1', ['Windows_Show/hide analytics selector'] = 'toggle:',
            ['Windows_Show/hide input analyser'] = 'toggleAnalyserWidget:damageButton',
            ['Windows_Show/hide imbuement tracker'] = 'toggle:', ['Windows_Show/hide player guide'] = 'toggle:'
        }
        for index, call in pairs(expected) do
            calls = {}
            with(spies, function() press(index) end)
            eq(#calls, 0, index .. ' offline')
            online(function() press(index) end, spies)
            eq(table.concat(calls, ' '), call, index)
        end
        assert(modules.game_forge.ForgeController.toggle and
            modules.game_questlog.questLogController.toggleMiniWindowsTracker, 'forge or quest tracker')
    end)

    test('the ids of the pages, tabs and analysers exist', function()
        for _, id in ipairs({ 'join', 'assemble', 'friends', 'invites', 'search', 'badges', 'config' }) do
            with({ { g_game, 'isOnline', function() return true end }, { modules.game_social, 'show', function() end } },
                function() assert(modules.game_social.openTab(id), 'social ' .. id) end)
        end
        eq(modules.game_social.openTab('nothing'), false)
    end)

    test('action bars: each shortcut turns its option on and off', function()
        local options = modules.client_options
        for _, entry in ipairs({ { 'Bottom', 'allActionBar13' }, { 'Left', 'allActionBar46' }, { 'Right', 'allActionBar79' } }) do
            for bar = 0, 3 do
                local key = bar == 0 and entry[2] or 'actionBarShow' .. entry[1] .. bar
                local index = 'Action Bar_Show/hide ' .. entry[1] .. ' Action Bar' .. (bar == 0 and 's' or ' ' .. bar)
                local before = options.getOption(key)
                assert(before ~= nil, 'no option ' .. key)
                online(function() press(index) end)
                eq(options.getOption(key), not before, index)
                online(function() press(index) end)
                eq(options.getOption(key), before, index .. ' again')
            end
        end
    end)

    test('manual sort mode goes on and off', function()
        local containers = modules.game_containers
        eq(containers.toggleManualSortMode(), true)
        local first = (g_settings.getNode('containers') or {}).useManualSortMode
        containers.toggleManualSortMode()
        assert((g_settings.getNode('containers') or {}).useManualSortMode ~= first, 'did not change')
    end)

    test('presets: next and previous go around the list', function()
        local start = Keybind.currentPreset
        local seen = {}
        for _ = 1, #Keybind.presets do
            seen[Keybind.currentPreset] = true
            eq(modules.client_options.switchHotkeyPreset(1), true)
        end
        eq(Keybind.currentPreset, start, 'full turn')
        for _, name in ipairs(Keybind.presets) do assert(seen[name], name) end
        modules.client_options.switchHotkeyPreset(-1)
        modules.client_options.switchHotkeyPreset(1)
        eq(Keybind.currentPreset, start, 'back')
    end)

    test('Custom Hotkeys opens its page', function()
        modules.client_options.openCustomHotkeys()
        local ui = modules.client_options.controller and modules.client_options.controller.ui
        assert(not ui or ui:isVisible(), 'hidden')
        modules.client_options.hide()
    end)

    test('keys saved with an old name follow the new one', function()
        local nodes = { ['Misc_Logout'] = { a = '1' }, ['Windows_Show/hide quest Log'] = { a = '2' },
            ['Dialogs_Open Questlog'] = { a = '3' } }
        local config = {
            getNode = function(_, k) return nodes[k] end,
            setNode = function(_, k, v) nodes[k] = v end,
            remove = function(_, k) nodes[k] = nil end
        }
        Keybind.migrateNames(config)
        eq(nodes['Misc._Logout'].a, '1')
        eq(nodes['Dialogs_Open Questlog'].a, '3', 'the new one wins')
        assert(not nodes['Misc_Logout'] and not nodes['Windows_Show/hide quest Log'], 'old names left')
    end)

    test('a default key gives way to a key of the player', function()
        local calls = 0
        local callback = Keybind.defaultKeybinds['Dialogs_Open Prey Dialog'].callbacks[1].callback
        local spy = { modules.game_prey, 'toggle', function() calls = calls + 1 end }
        local ctrl = { g_keyboard, 'getModifiers', function() return KeyboardCtrlModifier end }
        online(function() callback(nil, KeyY) end, { spy, ctrl })
        eq(calls, 1, 'free key')
        online(function() callback(nil, KeyY) end, { spy, ctrl,
            { modules.game_actionbar, 'isActionBarHotkey', function(key) return key == 'Ctrl+Y' end } })
        eq(calls, 1, 'key of an action button')
    end)

    test('letters typed in a field do nothing else', function()
        local interface = modules.game_interface
        local field = g_ui.createWidget('TextEdit', rootWidget)
        field:focus()
        with({ { g_keyboard, 'getModifiers', function() return KeyboardNoModifier end } }, function()
            eq(interface.isTypingKey(KeyM), true, 'M')
            eq(interface.isTypingKey(KeySpace), true, 'space')
            eq(interface.isTypingKey(KeyF8), false, 'F8')
        end)
        with({ { g_keyboard, 'getModifiers', function() return KeyboardCtrlModifier end } }, function()
            eq(interface.isTypingKey(KeyM), false, 'Ctrl+M')
        end)
        field:setEditable(false)
        with({ { g_keyboard, 'getModifiers', function() return KeyboardNoModifier end } }, function()
            eq(interface.isTypingKey(KeyM), false, 'read only')
        end)
        field:destroy()
    end)

    test('walking keys only with the chat off, and none left behind', function()
        local console, panel = modules.game_console, modules.game_interface.getRootPanel()
        local function bound(list, key)
            local slot = panel[list] and panel[list][key]
            return type(slot) == 'table' and #slot or slot and 1 or 0
        end
        local wasOn = console.isChatEnabled()
        for round = 1, 3 do
            console.switchChat(false)
            eq(bound('boundAloneKeyDownCombos', 'W'), 1, 'down ' .. round)
            eq(bound('boundAloneKeyUpCombos', 'W'), 1, 'up ' .. round)
            eq(bound('boundKeyPressCombos', 'W'), 1, 'press ' .. round)
            eq(bound('boundKeyDownCombos', 'Ctrl+W'), 1, 'turn ' .. round)
            console.switchChat(true)
            eq(bound('boundAloneKeyDownCombos', 'W'), 0, 'down off ' .. round)
            eq(bound('boundAloneKeyUpCombos', 'W'), 0, 'up off ' .. round)
            eq(bound('boundKeyPressCombos', 'W'), 0, 'press off ' .. round)
            eq(bound('boundKeyDownCombos', 'Ctrl+W'), 0, 'turn off ' .. round)
        end
        console.switchChat(wasOn)
    end)

    test('a key given to another action leaves the first one', function()
        local preset = Keybind.currentPreset
        local config = Keybind.configs.keybinds[preset]
        local index = 'Dialogs_Open Prey Dialog'
        local before = config:getNode(index)
        Keybind.releaseKeyCombo('Ctrl+Y', ON)
        local got = tostring(Keybind.getKeybindKeys('Dialogs', 'Open Prey Dialog', ON).primary or '')
        local other = tostring(Keybind.getKeybindKeys('Dialogs', 'Open Prey Dialog', OFF).primary or '')
        Keybind.unbind('Dialogs', 'Open Prey Dialog')
        config:remove(index)
        if before then config:setNode(index, before) end
        local keybind = Keybind.defaultKeybinds[index]
        Keybind.bind('Dialogs', 'Open Prey Dialog', keybind.callbacks, keybind.widget)
        eq(got, '', 'chat on')
        eq(other, 'Ctrl+Y', 'chat off')
    end)

    test('a key taken in the Options leaves the action button', function()
        local bar, preset = modules.game_actionbar, Keybind.currentPreset
        local before = bar.getActionBarHotkeys(preset, 'chatOn')['1.1'] or ''
        bar.setActionBarHotkey('chatOn', 1, 1, 'Ctrl+F9')
        eq(bar.getActionBarHotkeys(preset, 'chatOn')['1.1'], 'Ctrl+F9')
        bar.releaseActionBarHotkey(preset, 'chatOn', 'Ctrl+F9')
        eq(bar.getActionBarHotkeys(preset, 'chatOn')['1.1'], nil, 'button')
        bar.setActionBarHotkey('chatOn', 1, 1, before)
    end)

    test('New Action adds one row to customise, kept until something is chosen', function()
        local options = modules.client_options
        options.openCustomHotkeys()
        local list = Keybind.hotkeys[CHAT_MODE.ON][Keybind.currentPreset]
        local chatMode = CHAT_MODE.ON
        if not options.controller.ui then error('no window') end
        local rows
        for _, widget in ipairs(rootWidget:recursiveGetChildren()) do
            if widget:getId() == 'keybinds' and widget.dataSpace then rows = widget end
        end
        assert(rows, 'table')
        local before = #rows.dataSpace:getChildren()
        options.newHotkeyAction()
        options.newHotkeyAction()
        local children = rows.dataSpace:getChildren()
        eq(#children, before + 1, 'one empty row')
        local row = children[#children]
        eq(row:getChildByIndex(1):getText(), tr('>> Click to customise'))
        eq(row:isChecked(), true, 'chosen')
        eq(row:getChildByIndex(1).edit:isExplicitlyVisible(), true, 'edit button')
        row:getChildByIndex(1).edit.onClick(row:getChildByIndex(1).edit)
        local menu = rootWidget:getChildByIndex(-1)
        local texts = {}
        for _, child in ipairs(menu:recursiveGetChildren()) do texts[child:getText()] = true end
        for _, text in ipairs({ 'Assign Spell', 'Assign Object', 'Assign Text' }) do assert(texts[tr(text)], text) end
        menu:destroy()
        for mode = CHAT_MODE.ON, CHAT_MODE.OFF do
            local hotkeys = Keybind.hotkeys[mode][Keybind.currentPreset] or {}
            for id = #hotkeys, 1, -1 do
                if hotkeys[id].action == HOTKEY_ACTION.EMPTY then
                    Keybind.hotkeyCallback(id, mode) -- its key does nothing
                    Keybind.editHotkey(id, HOTKEY_ACTION.USE_CURSOR, { itemId = 3155 }, mode)
                    options.updateKeybinds()
                    local rowsNow = rows.dataSpace:getChildren()
                    eq(rowsNow[#rowsNow]:getChildByIndex(1):getText(), tr('(use object at mouse cursor)'))
                    Keybind.removeHotkey(id, mode)
                end
            end
        end
        options.hide()
    end)

    test('use at the cursor: the object on the map, "Invalid target." outside of it', function()
        local thing, used, said = {}, {}, {}
        local inside = false
        local panel = { containsPoint = function() return inside end, getPosition = function() return { x = 5, y = 5, z = 7 } end }
        local tile = { getTopMultiUseThing = function() return thing end, getTopUseThing = function() return thing end }
        local item = Item.create(3155)
        local bar = modules.game_actionbar
        with({ { modules.game_interface, 'getMapPanel', function() return panel end },
            { modules.game_textmessage, 'displayStatusMessage', function(text) said[#said + 1] = text end },
            { g_game, 'getLocalPlayer', function() return { getPosition = function() return { x = 1, y = 1, z = 7 } end } end },
            { g_map, 'getTile', function() return tile end },
            { g_game, 'useWith', function(_, target) used[#used + 1] = target end } }, function()
            eq(bar.useItemAtCursor(item, -1), false)
            eq(said[1], tr('Invalid target.'))
            inside = true
            eq(bar.useItemAtCursor(item, -1), true)
            eq(used[1], thing, 'target')
            tile = nil
            bar.useItemAtCursor(item, -1)
            eq(#said, 2, 'no tile')
            eq(#used, 1, 'used once')
        end)
    end)

    test('the names fit in the list and are translated', function()
        local label, cut = g_ui.createWidget('KeybindsTableColumn', rootWidget), {}
        for _, keybind in pairs(Keybind.defaultKeybinds) do
            label:setText(tr(keybind.category) .. ': ' .. tr(keybind.action))
            if label:getTextSize().width > 284 then cut[#cut + 1] = label:getText() end
        end
        label:destroy()
        assert(#cut == 0, table.concat(cut, ' | '))
    end)
end

function init()
    scheduleEvent(function()
        local ok, err = pcall(run)
        if not ok then
            failed = failed + 1
            g_logger.info('LUATEST FAIL run ' .. tostring(err))
        end
        g_logger.info(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
        scheduleEvent(function() g_app.exit() end, 300)
    end, 2500)
end

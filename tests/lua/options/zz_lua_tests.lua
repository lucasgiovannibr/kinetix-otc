-- Options window offline tests: every page is opened, measured and captured, plus the hotkey dialogs, no server.
--   powershell -File tools\run_lua_tests.ps1 -Suite options
-- Screenshots go to the client config folder as wtest_opt_<locale>_<page>.png.

local passed, failed = 0, 0
local function report(name, ok, detail)
    if ok then passed = passed + 1; g_logger.info('LUATEST PASS ' .. name)
    else failed = failed + 1; g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(detail or '')) end
end
local function test(name, fn) report(name, pcall(fn)) end
local function eq(a, b, label)
    if a ~= b then error((label or 'value') .. ': expected ' .. tostring(b) .. ', got ' .. tostring(a), 2) end
end

local options = modules.client_options
local steps = {}
local function step(fn) steps[#steps + 1] = fn end
local function ui() return options.controller.ui end

-- tab index, sub button index (0 = the category itself), name of the capture
local PAGES = {
    { 1, 0, 'controls' }, { 1, 1, 'hotkeys' }, { 1, 2, 'hotkeysbar' }, { 1, 3, 'hotkeyscustom' },
    { 2, 0, 'interface' }, { 2, 1, 'hud' }, { 2, 2, 'console' }, { 2, 3, 'gamewindow' }, { 2, 4, 'actionbars' },
    { 3, 0, 'graphics' }, { 3, 1, 'effects' },
    { 4, 0, 'sound' }, { 4, 1, 'battlesounds' }, { 4, 2, 'uisounds' },
    { 6, 0, 'misc' }, { 6, 1, 'gameplay' }, { 6, 2, 'help' },
}
local function openPage(page)
    local tab = ui().optionsTabBar:getChildByIndex(page[1])
    tab.Button:onClick()
    if page[2] > 0 then tab:getChildById(tostring(page[2])).Button:onClick() end
end

local function page(name) return options.panels[name] end
local function find(panel, id) return page(panel):recursiveGetChildById(id) end
local function shot(name) g_app.doScreenshot('wtest_opt_' .. modules.client_locales.getCurrentLocale().name .. '_' .. name .. '.png') end

local saved = {}
-- the test writes real options: what it changes goes back at the end
local TOUCHED = { 'hdMode', 'keyboardDelay', 'useDefaultKeyDelay', 'soundMaster', 'soundMusic', 'soundUI', 'battleSoundOwnBattle',
    'battleSoundOwnBattlesubChannelsSpells', 'backgroundFrameRate', 'confirmStorePurchases',
    'openNewPrivateMessagesInNewTab', 'showTimestampsSeconds', 'showTimestampsInConsole', 'showLinkCopyWarning',
    'alwaysTurnTowardsMoveDirection', 'askBeforeStowContainerContent', 'askBeforeSortContainerRecursive',
    'askBeforeMoveContainerContentToManagedContainersRecursive', 'stayLoggedInByDefault' }
step(function()
    for _, key in ipairs(TOUCHED) do saved[key] = options.getOption(key) end
    if EnterGame and EnterGame.hide then EnterGame.hide() end
    options.toggle()
end)

-- every page keeps its column above the buttons of the bottom
for _, entry in ipairs(PAGES) do
    step(function() openPage(entry) end)
    step(function()
        shot(entry[3])
        test('page fits: ' .. entry[3], function()
            local panel = ui().selectedOption
            assert(panel and panel:isVisible(), 'page not visible')
            local column = panel:getChildById('column')
            if column then
                local limit = panel:getY() + panel:getHeight() - 20
                assert(column:getY() + column:getHeight() <= limit,
                    'column ends at ' .. (column:getY() + column:getHeight()) .. ', limit ' .. limit)
            end
            -- a text wider than its widget is cut by the engine
            local function check(widget)
                if not widget:isVisible() then return end
                local class = widget:getStyle().__class
                if widget:getText() ~= '' and (class == 'UICheckBox' or class == 'UIMenuOptionCheckBox' or class == 'UIButton'
                        or class == 'UIGuiHelpFrame') then
                    local room = widget:getWidth() - (class == 'UIButton' and 0 or 15)
                    assert(widget:getTextSize().width <= room, string.format('"%s" needs %d of %d', widget:getText(),
                        widget:getTextSize().width, room))
                elseif class == 'UIMenuSlider' then
                    local right = widget:getX() + widget:getTextOffset().x + widget:getTextSize().width
                    assert(right <= widget:getChildById('valueBar'):getX(), '"' .. widget:getText() .. '" under the slider')
                end
                for _, child in ipairs(widget:getChildren()) do check(child) end
            end
            check(panel)
        end)
    end)
end

test('window measures of the official dialog', function()
    eq(ui():getWidth(), 685, 'width')
    eq(ui().optionsTabBar:getWidth(), 129, 'menu')
    eq(ui().optionsTabContent:getWidth(), 519, 'content')
    eq(ui().optionsTabContent:getHeight(), 470, 'content height')
end)

step(function()
    test('keyboard delay: colour and help by value', function()
        local slider = find('generalPanel', 'keyboardDelay')
        options.setOption('useDefaultKeyDelay', false, true)
        for _, case in ipairs({ { 300, false, false, false }, { 200, true, false, true }, { 30, true, true, true } }) do
            options.setOption('keyboardDelay', case[1], true)
            eq(slider:getValue(), case[1], 'value')
            eq(slider:isOn(), case[2], 'warning at ' .. case[1])
            eq(slider:isChecked(), case[3], 'critical at ' .. case[1])
            eq(slider.guiHelp:isExplicitlyVisible(), case[4], 'help at ' .. case[1])
            eq(slider:getText(), tr('Keyboard Delay:') .. ' ' .. case[1] .. ' ms', 'text')
        end
        eq(slider:isEnabled(), true, 'enabled')
        openPage(PAGES[1])
    end)
end)
step(function() shot('delay_critical') end)
step(function()
    test('default keyboard delay turns the slider and the warning off', function()
        options.setOption('useDefaultKeyDelay', true, true)
        local slider = find('generalPanel', 'keyboardDelay')
        eq(slider:isEnabled(), false, 'enabled')
        eq(slider.guiHelp:isExplicitlyVisible(), false, 'help')
    end)
    test('master volume off: official warning and pages turned off', function()
        options.setOption('soundMaster', 0, true)
        eq(find('soundPanel', 'soundMaster'):getText(), tr('Master Volume:') .. ' 0 % ' .. tr('(off)'), 'text')
        for _, name in ipairs({ 'battleSoundsPanel', 'iuSoundPanel' }) do
            eq(find(name, 'info'):isExplicitlyVisible(), true, name .. ' warning')
            eq(find(name, 'content'):isEnabled(), false, name .. ' content')
        end
        eq(find('soundPanel', 'soundChannels'):isEnabled(), false, 'channels')
        openPage({ 4, 1 })
    end)
end)
step(function() shot('battlesounds_off'); openPage({ 4, 2 }) end)
step(function() shot('uisounds_off') end)
step(function()
    test('master volume back: warning hidden, pages on', function()
        options.setOption('soundMaster', 25, true)
        for _, name in ipairs({ 'battleSoundsPanel', 'iuSoundPanel' }) do
            eq(find(name, 'info'):isExplicitlyVisible(), false, name .. ' warning')
            eq(find(name, 'content'):isEnabled(), true, name .. ' content')
        end
    end)
    test('a volume at zero turns its own boxes off', function()
        options.setOption('soundMusic', 0, true)
        eq(find('soundPanel', 'soundAnthem'):isEnabled(), false, 'anthem off')
        options.setOption('soundMusic', 50, true)
        eq(find('soundPanel', 'soundAnthem'):isEnabled(), true, 'anthem on')
        options.setOption('soundUI', 0, true)
        eq(find('iuSoundPanel', 'soundUIChannels'):isEnabled(), false, 'ui off')
        options.setOption('soundUI', 50, true)
        eq(find('iuSoundPanel', 'soundUIChannels'):isEnabled(), true, 'ui on')
        options.setOption('battleSoundOwnBattle', 0, true)
        eq(find('battleSoundsPanel', 'battleSoundOwnBattleChannels'):isEnabled(), false, 'own off')
        options.setOption('battleSoundOwnBattle', 50, true)
        eq(find('battleSoundsPanel', 'battleSoundOwnBattleChannels'):isEnabled(), true, 'own on')
    end)
    test('spells off disables attack, healing and support and keeps their marks', function()
        options.setOption('battleSoundOwnBattlesubChannelsSpells', false, true)
        eq(find('battleSoundsPanel', 'panelOwnBattleSubChannels'):isEnabled(), false, 'sub off')
        eq(options.getOption('battleSoundOwnBattleSubChannelsAttack'), true, 'attack')
        options.setOption('battleSoundOwnBattlesubChannelsSpells', true, true)
        eq(find('battleSoundsPanel', 'panelOwnBattleSubChannels'):isEnabled(), true, 'sub on')
    end)
    -- 13-N1 (Phase 4): only "No Frame Rate Limit" turns the limit off; the slider keeps its value (10..200)
    test('frame rate: off without limit', function()
        options.setOption('noFrameLimit', false, true)
        options.setOption('backgroundFrameRate', 200, true)
        find('graphicsPanel', 'noFrameLimit'):setChecked(true)
        eq(find('graphicsPanel', 'noFrameLimit'):isChecked(), true, 'box')
        eq(find('graphicsPanel', 'backgroundFrameRate'):isEnabled(), false, 'slider')
        eq(g_app.getMaxFps(), 0, 'no limit')
        find('graphicsPanel', 'noFrameLimit'):setChecked(false)
        eq(options.getOption('backgroundFrameRate'), 200, 'limit')
        eq(g_app.getMaxFps(), 200, 'limit back')
    end)
    test('HD Mode reaches the map and replaces the antialiasing mode', function()
        local box, combo = find('graphicsPanel', 'hdMode'), find('graphicsPanel', 'antialiasingMode')
        local map = modules.game_interface.getMapPanel()
        options.resetOptions({ 'hdMode' })
        eq(box:isEnabled(), true, 'box enabled'); eq(box:isChecked(), false, 'default off')
        box:setChecked(true)
        eq(options.getOption('hdMode'), true, 'option'); eq(map:isHDMode(), true, 'map'); eq(combo:isEnabled(), false, 'combo')
        options.resetOptions({ 'hdMode' })
        eq(box:isChecked(), false, 'reset'); eq(map:isHDMode(), false, 'map off'); eq(combo:isEnabled(), true, 'combo back')
    end)
    test('a box writes its option and Reset brings the default back', function()
        options.resetOptions({ 'confirmStorePurchases' })
        local box = find('misc', 'confirmStorePurchases')
        eq(box:isChecked(), true, 'default')
        box:setChecked(false)
        eq(options.getOption('confirmStorePurchases'), false, 'written')
        options.resetOptions({ 'confirmStorePurchases' })
        eq(box:isChecked(), true, 'reset')
    end)
    test('an unavailable option does not react and keeps its help', function()
        local count = 0
        for _, child in ipairs(page('misc').column:getChildren()) do
            if child:getStyle().__class == 'UIGuiHelpFrame' and child:getId() ~= 'profileGroup' then
                count = count + 1
                -- the official help, when there is one, comes before it
                eq(child.guiHelp:getTooltip():sub(-#tr('Not available yet.')), tr('Not available yet.'), 'help')
                eq(child:isChecked(), false, 'checked')
            end
        end
        eq(count, 3, 'unavailable lines')
    end)
    test('categories open by their English name in any language', function()
        eq(options.openOptionsCategory('Interface', 'Console'), true, 'found')
        eq(page('interfaceConsole'):isVisible(), true, 'page')
        eq(options.openOptionsCategory('Nothing'), false, 'unknown')
    end)
    test('special conditions: chosen row and arrows', function()
        openPage({ 2, 1 })
        local list = find('interfaceHUD', 'conditionsList')
        local first, second = list:getChildByIndex(1), list:getChildByIndex(2)
        list:focusChild(second, MouseFocusReason)
        eq(second:isChecked(), true, 'chosen')
        eq(first:isChecked(), false, 'other')
        eq(find('interfaceHUD', 'upButton'):isEnabled(), true, 'up')
        list:focusChild(first, MouseFocusReason)
        eq(find('interfaceHUD', 'upButton'):isEnabled(), false, 'up on the first')
    end)
    test('special conditions: Up, Down, Page Up and Page Down', function()
        local list = find('interfaceHUD', 'conditionsList')
        -- as the mouse press and the key press of the engine: the focus goes up to the root, the key comes from the last focused one
        local widget = list:getChildByIndex(1)
        while widget:getParent() do
            if widget:isFocusable() then widget:getParent():focusChild(widget, MouseFocusReason) end
            widget = widget:getParent()
        end
        local function press(key)
            local chain, focused = {}, rootWidget
            while focused do table.insert(chain, 1, focused); focused = focused:getFocusedChild() end
            for _, target in ipairs(chain) do
                if target.onKeyPress and target:onKeyPress(key, KeyboardNoModifier, 0) then break end
            end
            return list:getChildIndex(list:getFocusedChild())
        end
        eq(press(KeyDown), 2, 'down'); eq(press(KeyUp), 1, 'up'); eq(press(KeyUp), 1, 'top')
        eq(press(KeyPageDown), 13, 'page down')
        local row, area = list:getFocusedChild(), list:getPaddingRect()
        eq(row:getY() >= area.y and row:getY() + row:getHeight() <= area.y + area.height, true, 'in sight')
        press(KeyPageDown); press(KeyPageDown); eq(press(KeyPageDown), list:getChildCount(), 'bottom')
        press(KeyPageUp); press(KeyPageUp); press(KeyPageUp); eq(press(KeyPageUp), 1, 'back')
    end)
end)

-- the eight options of the official set that were drawn as unavailable
local LIVE = {
    { 'misc', 'askBeforeStowContainerContent' }, { 'misc', 'askBeforeSortContainerRecursive' },
    { 'misc', 'askBeforeMoveContainerContentToManagedContainersRecursive' }, { 'misc', 'stayLoggedInByDefault' },
    { 'interfaceConsole', 'openNewPrivateMessagesInNewTab' }, { 'interfaceConsole', 'showTimestampsSeconds' },
    { 'interface', 'showLinkCopyWarning' }, { 'generalPanel', 'alwaysTurnTowardsMoveDirection' },
}
step(function()
    test('eight official options: live boxes, checked and unchecked write the option', function()
        for _, entry in ipairs(LIVE) do
            local box = find(entry[1], entry[2])
            assert(box, entry[2] .. ' missing')
            assert(box:getStyle().__class ~= 'UIGuiHelpFrame', entry[2] .. ' still unavailable')
            assert(box.guiHelp and box.guiHelp:getTooltip() ~= tr('Not available yet.'), entry[2] .. ' help')
            box:setChecked(true)
            eq(options.getOption(entry[2]), true, entry[2] .. ' checked')
            box:setChecked(false)
            eq(options.getOption(entry[2]), false, entry[2] .. ' unchecked')
        end
    end)
    test('Stay Logged In for Session is the box of the login window', function()
        local keep = g_settings.getBoolean('staylogged')
        options.setOption('stayLoggedInByDefault', true)
        eq(g_settings.getBoolean('staylogged'), true, 'setting on')
        local box = EnterGame and rootWidget:recursiveGetChildById('stayLoggedBox')
        if box then eq(box:isChecked(), true, 'login box on') end
        options.setOption('stayLoggedInByDefault', false)
        eq(g_settings.getBoolean('staylogged'), false, 'setting off')
        if box then eq(box:isChecked(), false, 'login box off') end
        g_settings.set('staylogged', keep)
    end)
    test('Show Seconds in Timestamps: hh:mm:ss only when checked', function()
        local console = modules.game_console
        local buffer = console.defaultTab.tabPanel:getChildById('consoleBuffer')
        options.setOption('showTimestampsInConsole', true)
        options.setOption('showTimestampsSeconds', false)
        console.addTabText('wtest minutes', console.SpeakTypesSettings.say, console.defaultTab)
        local last = buffer:getChildByIndex(buffer:getChildCount())
        assert(last:getText():match('^%d%d:%d%d wtest minutes'), 'without seconds: ' .. last:getText())
        options.setOption('showTimestampsSeconds', true)
        console.addTabText('wtest seconds', console.SpeakTypesSettings.say, console.defaultTab)
        last = buffer:getChildByIndex(buffer:getChildCount())
        assert(last:getText():match('^%d%d:%d%d:%d%d wtest seconds'), 'with seconds: ' .. last:getText())
    end)
    test('Open New Tabs When Receiving Private Messages: tab of its own or Default', function()
        local console = modules.game_console
        options.setOption('openNewPrivateMessagesInNewTab', false)
        console.addPrivateText('hi', modules.game_console.SpeakTypesSettings.privatePlayerToPlayer, 'Wtest Alpha', false, 'Wtest Alpha')
        eq(console.getTab('Wtest Alpha'), nil, 'unchecked: no tab')
        options.setOption('openNewPrivateMessagesInNewTab', true)
        console.addPrivateText('hi', modules.game_console.SpeakTypesSettings.privatePlayerToPlayer, 'Wtest Beta', false, 'Wtest Beta')
        local tab = console.getTab('Wtest Beta')
        assert(tab, 'checked: tab of its own')
        console.removeTab(tab)
    end)
    test('Show Link Copy Warning: official dialog before a link, nothing for plain text', function()
        local console = modules.game_console
        local copied
        local original = g_window.setClipboardText
        g_window.setClipboardText = function(text) copied = text end
        options.setOption('showLinkCopyWarning', true)
        console.copyToClipboard('plain words')
        eq(copied, 'plain words', 'plain text copied')
        copied = nil
        console.copyToClipboard('see https://www.tibia.com now')
        eq(copied, nil, 'copied before the answer')
        local box
        for _, child in ipairs(rootWidget:getChildren()) do
            if child.title and child.title:getText() == tr('Link Copy Warning') then box = child end
        end
        assert(box, 'warning dialog')
        signalcall(box.onEnter, box)
        eq(copied, 'see https://www.tibia.com now', 'copied after Yes')
        copied = nil
        options.setOption('showLinkCopyWarning', false)
        console.copyToClipboard('www.tibia.com')
        eq(copied, 'www.tibia.com', 'unchecked: copied without asking')
        g_window.setClipboardText = original
    end)
end)
-- the two dialogs drawn on screen (the capture is taken on the next frame)
local shownDialogs = {}
step(function()
    options.setOption('showLinkCopyWarning', true)
    shownDialogs.original = g_window.setClipboardText
    g_window.setClipboardText = function() end
    modules.game_console.copyToClipboard('see https://www.tibia.com now')
    for _, child in ipairs(rootWidget:getChildren()) do
        if child.title and child.title:getText() == tr('Link Copy Warning') then shownDialogs.link = child end
    end
end)
step(function() g_app.doScreenshot('wtest_opt_linkwarning.png') end)
step(function()
    if shownDialogs.link then signalcall(shownDialogs.link.onEscape, shownDialogs.link) end
    g_window.setClipboardText = shownDialogs.original
    options.setOption('askBeforeStowContainerContent', true)
    modules.game_containers.confirmStowContainer(function() end)
end)
step(function() g_app.doScreenshot('wtest_opt_stowconfirm.png') end)
step(function()
    for _, child in ipairs(rootWidget:getChildren()) do
        if child:getStyleName() == 'NestedConfirmWindow' then child:getChildById('noButton').onClick() end
    end
end)

-- every Reset asks first
local function resetBoxes()
    local list = {}
    for _, child in ipairs(rootWidget:getChildren()) do
        if child.title and child.title:getText() == tr('Reset Options') then list[#list + 1] = child end
    end
    return list
end
step(function()
    openPage({ 1, 1 }) -- an empty list of custom hotkeys has nothing to reset
    test('Reset of every page asks first and Esc changes nothing', function()
        local pages = 0
        for name, panel in pairs(options.panels) do
            for _, child in ipairs(panel:recursiveGetChildren()) do
                if child:getStyleName() == 'OptionResetButton' then
                    pages = pages + 1
                    local asked = false
                    local old = child.onReset
                    if old then child.onReset = function() asked = true end end
                    child:onClick()
                    eq(#resetBoxes(), 1, name .. ' box'); eq(asked, false, name .. ' ran before the answer')
                    signalcall(resetBoxes()[1].onEscape, resetBoxes()[1])
                    eq(#resetBoxes(), 0, name .. ' closed'); eq(asked, false, name .. ' ran on Esc')
                    if old then
                        child:onClick(); signalcall(resetBoxes()[1].onEnter, resetBoxes()[1])
                        eq(asked, true, name .. ' Ok'); eq(#resetBoxes(), 0, name .. ' closed by Ok')
                        child.onReset = old
                    end
                end
            end
        end
        g_logger.info('LUATEST reset pages ' .. pages)
        eq(pages >= 14, true, 'pages ' .. pages)
    end)
    openPage({ 6, 0 })
    options.setOption('confirmStorePurchases', false)
    for _, child in ipairs(page('misc'):recursiveGetChildren()) do
        if child:getStyleName() == 'OptionResetButton' then child:onClick(); child:onClick() end
    end
end)
step(function()
    shot('reset')
    test('Reset box: one at a time, Cancel keeps the value, Ok restores it', function()
        eq(#resetBoxes(), 1, 'boxes'); eq(ui():isVisible(), true, 'options stay open')
        local function press(text)
            for _, button in ipairs(resetBoxes()[1].holder:getChildren()) do
                if button:getText() == text then return signalcall(button.onClick, button) end
            end
            error('no button ' .. text)
        end
        press(tr('Cancel')); eq(options.getOption('confirmStorePurchases'), false, 'Cancel')
        for _, child in ipairs(page('misc'):recursiveGetChildren()) do
            if child:getStyleName() == 'OptionResetButton' then child:onClick() end
        end
        press(tr('Ok')); eq(options.getOption('confirmStorePurchases'), true, 'Ok'); eq(#resetBoxes(), 0, 'closed')
        eq(rootWidget:getChildById('modalBlocker'), nil, 'blocker')
    end)
end)

-- names of the actions: translated on the screen, English in what is saved, searched in both languages
step(function()
    openPage({ 1, 1 })
    test('hotkey list: shown names, saved names and search', function()
        local locales = modules.client_locales
        local before = locales.getCurrentLocale().name
        locales.setLocale('pt')
        local ok, err = pcall(function()
            options.updateKeybinds()
            local rows = find('keybindsPanel', 'keybinds').dataSpace:getChildren()
            local translation = locales.getCurrentLocale().translation
            local field = find('keybindsPanel', 'search').field
            local function found(text)
                field:setText(text)
                options.performeSearchActions()
                local names = {}
                for _, row in ipairs(rows) do
                    if row:isExplicitlyVisible() then names[#names + 1] = row.action end
                end
                return table.concat(names, '|')
            end
            for _, row in ipairs(rows) do
                assert(Keybind.getAction(row.category, row.action), 'saved name: ' .. row.action)
                assert(translation[row.category] and translation[row.action], 'no pt entry: ' .. row.englishName)
            end
            eq(found('next channel'), 'Next Channel', 'English')
            eq(found(translation['Next Channel']), 'Next Channel', 'Portuguese')
            eq(found('mensagens do servidor'), 'Show/hide Show Server messages in current channel', 'words of the translated name')
            eq(found('(zz'), '', 'no pattern')
            field:setText('')
        end)
        locales.setLocale(before)
        options.updateKeybinds()
        assert(ok, err)
    end)
end)
-- hotkey dialogs
step(function()
    openPage({ 1, 1 })
    options.addNewPreset()
end)
step(function()
    shot('preset')
    options.cancelPresetWindow()
    options.removePreset()
end)
step(function()
    shot('preset_remove')
    options.cancelPresetWindow()
end)
step(function()
    local table_ = find('keybindsPanel', 'keybinds')
    local row
    for _, child in ipairs(table_.dataSpace:getChildren()) do
        if child.action == 'Attack First Target' then row = child break end
    end
    test('key dialog opens for an action without key', function()
        assert(row, 'no row')
        table_:selectRow(row)
        local cell = row:getChildByIndex(2)
        eq(cell.edit:isVisible(), true, 'edit button of the chosen row')
        options.editKeybindPrimary(cell.edit)
    end)
end)
step(function()
    shot('key_edit')
    test('key dialog: used key and free key', function()
        local window
        for _, child in ipairs(rootWidget:getChildren()) do
            if child.keyCombo and child.used then window = child end
        end
        assert(window, 'no window')
        eq(window:getWidth(), 400, 'width')
        eq(window.used:getOpacity(), 0, 'warning hidden')
        options.editKeybindKeyDown(window, KeyO, KeyboardCtrlModifier)
        saved.used = window.used:getOpacity()
        eq(saved.used, 1, 'warning for a used key')
        -- RecordKeyboardShortcutDialog.qml: only a hardcoded key turns Ok off, a used one is overwritten
        eq(window.buttons.ok:isEnabled(), true, 'ok')
        options.editKeybindKeyDown(window, KeyUp, KeyboardNoModifier)
        eq(window.used:getOpacity(), 1, 'warning for a fixed key')
        eq(window.buttons.ok:isEnabled(), false, 'ok with a fixed key')
        saved.window = window
    end)
end)
step(function()
    shot('key_used')
    test('key dialog: free key', function()
        options.editKeybindKeyDown(saved.window, KeyF9, KeyboardCtrlShiftModifier)
        eq(saved.window.used:getOpacity(), 0, 'warning')
        eq(saved.window.buttons.ok:isEnabled(), true, 'ok')
        saved.window.buttons.cancel:onClick()
    end)
end)

-- pages of other modules, filled only in game
local isOnline = g_game.isOnline
step(function()
    g_game.isOnline = function() return true end
    pcall(modules.game_mainpanel.initControlButtons)
    openPage({ 2, 5 })
end)
step(function()
    shot('controlbuttons')
    modules.game_notifications.screenshot_onGameStart()
end)
step(function()
    test('screenshots page opens', function() eq(options.openOptionsCategory('Misc.', 'Screenshots'), true, 'found') end)
end)
step(function()
    shot('screenshots')
    test('screenshots: 17 events', function()
        local page = ui().selectedOption
        eq(#page:recursiveGetChildById('firstColumn'):getChildren() +
            #page:recursiveGetChildById('secondColumn'):getChildren(), 17, 'events')
    end)
    modules.game_notifications.destroyOptionsModule()
    g_game.isOnline = isOnline
end)
step(function()
    for _, key in ipairs(TOUCHED) do options.setOption(key, saved[key], true) end
end)
step(function()
    g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
    g_app.exit()
end)

function init()
    local i = 0
    local function nextStep()
        i = i + 1
        if steps[i] then
            local ok, err = pcall(steps[i])
            if not ok then report('step ' .. i, false, err) end
            scheduleEvent(nextStep, 400)
        end
    end
    scheduleEvent(nextStep, 3000)
end

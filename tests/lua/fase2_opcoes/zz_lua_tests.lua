-- Phase 2, group G8 (audit 2026-12-17): Options Basic page and "Show Advanced Options" (13-9), Help page with the
-- official buttons (13-10), Cancel that undoes the changes (13-18) and "Scale Using Only Integral Multiples" (02-8).
-- No server: everything is local to the client. g_platform.openUrl and game_interface.updateStretchShrink are replaced
-- while they are tested; the Export test puts back whatever backup/ held before.
--   powershell -File tools\run_lua_tests.ps1 -Suite fase2_opcoes
-- Each result goes to the log as "LUATEST PASS|FAIL <name>".

local passed, failed = 0, 0
local function report(name, ok, detail)
    if ok then passed = passed + 1; g_logger.info('LUATEST PASS ' .. name)
    else failed = failed + 1; g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(detail or '')) end
end
local function test(name, fn) report(name, pcall(fn)) end
local function eq(a, b, label)
    if a ~= b then error((label or 'value') .. ': expected ' .. tostring(b) .. ', got ' .. tostring(a), 2) end
end

local steps = {}
local function step(fn) steps[#steps + 1] = fn end

local options = modules.client_options
local function ui() return options.controller.ui end
local function page(name) return options.panels[name] end
local function find(panel, id) return page(panel):recursiveGetChildById(id) end
local function tabTexts()
    local texts = {}
    for _, tab in ipairs(ui().optionsTabBar:getChildren()) do texts[#texts + 1] = tab.text end
    return texts
end
local function findBox(title)
    for _, child in ipairs(rootWidget:getChildren()) do
        if child.title and child.title:getText() == title then return child end
    end
end
local function press(box, text)
    for _, button in ipairs(box.holder:getChildren()) do
        if button:getText() == text then return signalcall(button.onClick, button) end
    end
    error('no button ' .. text)
end
-- the column of a page stays above the Reset button (same check as the options suite)
local function columnFits(panel)
    local column = panel:getChildById('column')
    assert(column, 'no column')
    local limit = panel:getY() + panel:getHeight() - 20
    assert(column:getY() + column:getHeight() <= limit,
        'column ends at ' .. (column:getY() + column:getHeight()) .. ', limit ' .. limit)
end

local saved = {}
local TOUCHED = { 'autoChaseOverride', 'antialiasingMode', 'mouseControlMode', 'lootControlMode', 'playerHudShowBars',
    'framesRarity', 'scaleOnlyIntegralMultiples', 'soundMaster' }
local savedAdvanced

step(function()
    for _, key in ipairs(TOUCHED) do saved[key] = options.getOption(key) end
    savedAdvanced = options.isShowingAdvancedOptions()
    if EnterGame and EnterGame.hide then EnterGame.hide() end
end)

-- 13-9: Basic page and Show Advanced Options
step(function()
    test('13-9 Show Advanced Options: checkbox with the official text', function()
        local box = ui().showAdvancedCheckBox
        assert(box, 'no checkbox')
        eq(box:getText(), tr('Show Advanced Options'), 'text')
        eq(box:isChecked(), options.isShowingAdvancedOptions(), 'checked = state')
    end)
    test('13-9 Basic page: the controls of OptionsPageBasic.qml', function()
        local basic = page('basicPanel')
        assert(basic, 'no Basic page')
        for _, id in ipairs({ 'mouseControlMode', 'lootControlMode', 'autoChaseOverride', 'playerHudShowBars',
            'basicShowArcs', 'allActionBar13', 'actionBarShowBottom1', 'actionBarShowRight3', 'framesRarity',
            'antialiasingMode', 'fullscreen', 'soundMaster', 'gameplaySection', 'interfaceSection', 'graphicsSection',
            'soundSection' }) do
            assert(basic:recursiveGetChildById(id), 'missing ' .. id)
        end
        eq(find('basicPanel', 'gameplaySection').title:getText(), tr('Gameplay'), 'caption Gameplay')
        eq(find('basicPanel', 'soundSection').title:getText(), tr('Sound'), 'caption Sound')
    end)
    options.setShowAdvancedOptions(false)
    options.toggle()
end)
step(function()
    test('13-9 simple menu: Options, Hotkeys, Shortcuts and Help', function()
        eq(options.isShowingAdvancedOptions(), false, 'state')
        eq(ui().showAdvancedCheckBox:isChecked(), false, 'checkbox')
        local texts = tabTexts()
        eq(#texts, 4, 'entries')
        eq(texts[1], 'Options'); eq(texts[2], 'Hotkeys'); eq(texts[3], 'Shortcuts'); eq(texts[4], 'Help')
        eq(ui().selectedOption, page('basicPanel'), 'first page shown')
        assert(page('basicPanel'):isVisible(), 'Basic page visible')
    end)
end)
step(function()
    g_app.doScreenshot('wtest_fase2_basic.png')
    test('13-9 Basic page fits above the Reset button', function() columnFits(page('basicPanel')) end)
    test('13-9 Basic page mirrors the advanced pages', function()
        options.setOption('autoChaseOverride', false)
        eq(find('basicPanel', 'autoChaseOverride'):isChecked(), false, 'basic box')
        eq(find('gameplay', 'autoChaseOverride'):isChecked(), false, 'Gameplay page box')
        options.setOption('autoChaseOverride', true)
        eq(find('basicPanel', 'autoChaseOverride'):isChecked(), true, 'basic box back')
        options.setOption('antialiasingMode', 2)
        eq(find('basicPanel', 'antialiasingMode'):getCurrentOption().data, 2, 'basic combo')
        eq(find('graphicsPanel', 'antialiasingMode'):getCurrentOption().data, 2, 'Graphics page combo')
        options.setOption('playerHudShowBars', not saved.playerHudShowBars)
        eq(find('basicPanel', 'playerHudShowBars'):isChecked(), not saved.playerHudShowBars, 'Show Bars basic')
        eq(find('interfaceHUD', 'playerHudShowBars'):isChecked(), not saved.playerHudShowBars, 'Show Bars HUD')
    end)
    test('13-9 Basic page: a change in the basic combo reaches the option', function()
        local combo = find('basicPanel', 'antialiasingMode')
        combo:setCurrentOptionByData(0)
        eq(options.getOption('antialiasingMode'), 0, 'option')
        eq(find('graphicsPanel', 'antialiasingMode'):getCurrentOption().data, 0, 'Graphics page combo')
    end)
    test('13-9 Basic page: loot combo only with Classic Controls', function()
        options.setOption('mouseControlMode', 1)
        eq(find('basicPanel', 'lootControlMode'):isExplicitlyVisible(), true, 'classic')
        options.setOption('mouseControlMode', 0)
        eq(find('basicPanel', 'lootControlMode'):isExplicitlyVisible(), false, 'regular')
    end)
    test('13-9 Basic page: Show Arcs drives the HUD page and follows it', function()
        local hud = find('interfaceHUD', 'showArcsCheckBox')
        local basic = find('basicPanel', 'basicShowArcs')
        local original = hud:isChecked()
        local ok, err = pcall(function()
            -- Basic -> HUD (setBasicShowArcs)
            basic:setChecked(not original)
            eq(hud:isChecked(), not original, 'HUD box after the Basic box')
            -- HUD -> Basic, seen when the Options entry of the simple menu opens the Basic page
            hud:setChecked(original)
            options.setShowAdvancedOptions(false)
            ui().optionsTabBar:getChildByIndex(1).Button:onClick()
            eq(basic:isChecked(), original, 'Basic box after the HUD box')
        end)
        hud:setChecked(original)
        assert(ok, err)
    end)
end)
step(function()
    test('13-9 advanced menu: the full tree comes back', function()
        ui().showAdvancedCheckBox:setChecked(true)
        eq(options.isShowingAdvancedOptions(), true, 'state')
        local texts = tabTexts()
        eq(texts[1], 'Controls', 'first entry')
        for _, text in ipairs(texts) do assert(text ~= 'Options', 'basic entry in the advanced menu') end
        eq(g_settings.getBoolean('optionsShowAdvancedOptions'), true, 'saved')
    end)
    test('13-9 openOptionsCategory switches to the menu that has the page, without saving the box', function()
        options.setShowAdvancedOptions(false)
        eq(g_settings.getBoolean('optionsShowAdvancedOptions'), false, 'saved simple')
        assert(options.openOptionsCategory('Interface', 'HUD'), 'not opened')
        eq(options.isShowingAdvancedOptions(), true, 'advanced menu')
        eq(ui().selectedOption, page('interfaceHUD'), 'HUD page')
        eq(g_settings.getBoolean('optionsShowAdvancedOptions'), false, 'the choice of the box is kept')
    end)
    test('13-9 Control Buttons from the simple menu opens through the Shortcuts entry', function()
        options.setShowAdvancedOptions(false)
        local shortcuts = ui().optionsTabBar:getChildByIndex(3)
        if not (shortcuts.open and shortcuts.Button:isEnabled()) then
            return -- game_mainpanel did not add Control Buttons offline: nothing to open
        end
        assert(options.openOptionsCategory('Interface', 'Control Buttons'), 'not opened')
        eq(options.isShowingAdvancedOptions(), false, 'simple menu kept')
        eq(ui().openedCategory, shortcuts, 'Shortcuts entry')
    end)
end)

-- 13-10: Help page
local openedUrls = {}
local realOpenUrl
step(function()
    options.setShowAdvancedOptions(false)
    local help = ui().optionsTabBar:getChildByIndex(4)
    help.Button:onClick()
end)
step(function()
    g_app.doScreenshot('wtest_fase2_help.png')
    test('13-10 Help page: official buttons and texts', function()
        eq(ui().selectedOption, page('miscHelp'), 'Help page from the simple menu')
        local expected = {
            clientHelpButton = 'Client Help', compendiumButton = 'Compendium', ruleViolationsButton = 'Rule Violations',
            manualButton = 'Manual', faqButton = 'FAQ', infoButton = 'Info', exportAllButton = 'Export All Options',
            exportMinimapButton = 'Export Minimap', importButton = 'Import Options/Minimap',
            resetAllButton = 'Reset All Options'
        }
        for id, text in pairs(expected) do
            local button = find('miscHelp', id)
            assert(button, 'missing ' .. id)
            eq(button:getText(), tr(text), id)
            eq(button:getWidth(), 128, id .. ' width (buttonWidthWidest)')
        end
        eq(find('miscHelp', 'exportAllButton'):getTooltip(), tr('Export all client options to a location of your choice'),
            'Export tooltip')
    end)
    test('13-10 Help page fits', function() columnFits(page('miscHelp')) end)
    test('13-10 Client Help and Compendium only in game', function()
        local online = g_game.isOnline()
        eq(find('miscHelp', 'clientHelpRow'):isExplicitlyVisible(), online, 'Client Help')
        eq(find('miscHelp', 'compendiumRow'):isExplicitlyVisible(), online, 'Compendium')
    end)
    test('13-10 Rule Violations: official caption and text', function()
        options.showRuleViolationsText()
        local box = findBox(tr('Reporting Rule Violations'))
        assert(box, 'no box')
        eq(box.content:getText(), tr('To report violations against the Tibia Rules click\non a character or a statement in the chat console.\nSelect the appropriate "Report" option in the menu,\nthen follow the instructions to specify your report.'), 'text')
        press(box, tr('Ok'))
        eq(findBox(tr('Reporting Rule Violations')), nil, 'closed')
    end)
    test('13-10 Manual and FAQ: official addresses of the client.exe', function()
        realOpenUrl = g_platform.openUrl
        g_platform.openUrl = function(url) openedUrls[#openedUrls + 1] = url end
        find('miscHelp', 'manualButton'):onClick()
        find('miscHelp', 'faqButton'):onClick()
        g_platform.openUrl = realOpenUrl
        eq(openedUrls[1], 'https://www.tibia.com/gameguides/?subtopic=manual', 'manual')
        eq(openedUrls[2], 'https://www.tibia.com/support/?subtopic=faq', 'faq')
    end)
    test('13-10 Info: version of the client', function()
        -- since Phase 3 part 2 (01-14) Info opens the About dialog of AboutDialog.qml, not a message box
        local dialog = options.showAboutDialog()
        assert(dialog and not dialog:isDestroyed(), 'no dialog')
        eq(dialog:getText(), tr('Info'), 'caption')
        local version = dialog:getChildById('infoFrame'):getChildById('clientVersion'):getText()
        assert(version:find(g_app.getVersion(), 1, true), 'version')
        dialog:getChildById('okButton'):onClick()
        assert(dialog:isDestroyed(), 'Ok closes it')
    end)
    test('13-10 Reset All Options: asks with the official warning, Cancel keeps everything', function()
        local keys = options.getResetAllKeys()
        local has = {}
        for _, key in ipairs(keys) do has[key] = true end
        assert(has.fullscreen and has.soundMaster and has.autoChaseOverride, 'options of the pages')
        assert(not has.classicControl and not has.smartLeftClick and not has.listKeybindsPanel, 'derived keys')
        for _, key in ipairs({ 'profile', 'showLeftPanel', 'showLeftExtraPanel', 'showRightExtraPanel', 'openMaximized',
            'rightJoystick' }) do
            assert(not has[key], 'not an option of the sections: ' .. key)
        end
        options.setOption('autoChaseOverride', false)
        options.requestResetAllOptions()
        local box = findBox(tr('Reset Options'))
        assert(box, 'no box')
        -- the official warning (in the locale of the run) opens the text; the box adds how to confirm after it
        assert(box.content:getText():find(tr('You are about to reset the options of all sections to their default value. Note, however, that hotkeys and all actions bound to the action bars will not be changed.'), 1, true), 'warning')
        press(box, tr('Cancel'))
        eq(options.getOption('autoChaseOverride'), false, 'nothing reset')
        -- Ok is checked with resetOptions replaced: the real one would reset every option of the client
        local realReset = options.resetOptions
        local resetKeys
        options.resetOptions = function(list) resetKeys = list end
        options.requestResetAllOptions()
        local ok, err = pcall(press, findBox(tr('Reset Options')), tr('Ok'))
        options.resetOptions = realReset
        assert(ok, err)
        assert(resetKeys, 'Ok did not reset')
        eq(#resetKeys, #keys, 'every key of getResetAllKeys')
        options.setOption('autoChaseOverride', true)
    end)
end)

-- Export All Options: the files of backup/options are kept and put back afterwards
local EXPORTED = { '/backup/options/config.otml', '/backup/options/clientoptions.json' }
local before = {}
-- the folder picker of the system is replaced: it answers at once
local picker = { openFolderDialog = g_platform.openFolderDialog, isFolderDialogOpen = g_platform.isFolderDialogOpen,
    getDialogFolder = g_platform.getDialogFolder }
local picked = ''
step(function()
    test('13-10 the engine has the folder picker', function() assert(picker.openFolderDialog, 'old executable') end)
    g_platform.openFolderDialog = function() return true end
    g_platform.isFolderDialogOpen = function() return false end
    g_platform.getDialogFolder = function() return picked end
    local copyFile, copies = g_platform.copyFile, {}
    test('13-10 Export and import use the folder picked by the player, nothing when cancelled', function()
        for _, path in ipairs(EXPORTED) do
            if g_resources.fileExists(path) then before[path] = g_resources.readFileContents(path) end
        end
        g_platform.copyFile = function(from, to) copies[#copies + 1] = { from, to }; return true end
        options.requestExportAllOptions()
        eq(#copies, 0, 'cancelled'); eq(findBox(tr('Info')), nil, 'no window when cancelled')
        picked = 'D:\\Meus Arquivos\\'
        options.requestExportAllOptions()
        assert(#copies >= 1, 'copied'); eq(copies[1][2], 'D:\\Meus Arquivos/config.otml')
        assert(copies[1][1]:find('backup/options/config.otml', 1, true), copies[1][1])
        local box = findBox(tr('Info'))
        assert(box.content:getText():find('D:\\Meus Arquivos', 1, true), box.content:getText())
        press(box, tr('Ok'))
        local exists = g_platform.fileExists
        g_platform.fileExists = function() return false end
        options.requestImportAllOptions()
        g_platform.fileExists = exists
        press(findBox(tr('Import Error')), tr('Ok'))
    end)
    g_platform.copyFile = copyFile
    g_platform.openFolderDialog = function() return false end
    test('13-10 Export All Options: config.otml copied to backup/options', function()
        options.requestExportAllOptions()
        local box = findBox(tr('Info'))
        assert(box, 'no Info box')
        assert(box.content:getText():find(tr('Export completed.'), 1, true), 'official text')
        press(box, tr('Ok'))
        assert(g_resources.fileExists('/backup/options/config.otml'), 'config.otml')
    end)
    test('13-10 Import: asks first, Cancel stages nothing', function()
        options.requestImportAllOptions()
        local box = findBox(tr('Import Options/Minimap'))
        assert(box, 'no box')
        assert(box.content:getText():find('config.otml', 1, true), 'lists the files')
        press(box, tr('Cancel'))
        eq(g_resources.fileExists('/backup/pending-import/config.otml'), false, 'nothing staged')
    end)
    for _, path in ipairs(EXPORTED) do
        if before[path] then g_resources.writeFileContents(path, before[path])
        elseif g_resources.fileExists(path) then g_resources.deleteFile(path) end
    end
    for name, original in pairs(picker) do g_platform[name] = original end
end)

-- 13-18: Cancel undoes, Apply and Ok keep
step(function()
    options.cancelOptions()
    options.setOption('autoChaseOverride', true)
    options.toggle()
end)
step(function()
    test('13-18 Cancel puts back the value of the opening', function()
        options.setOption('autoChaseOverride', false)
        eq(#options.getChangedOptions(), 1, 'one change')
        options.cancelOptions()
        eq(options.getOption('autoChaseOverride'), true, 'undone')
        eq(ui():isVisible(), false, 'closed')
        eq(find('gameplay', 'autoChaseOverride'):isChecked(), true, 'box undone')
    end)
    test('13-18 Apply keeps: Cancel goes back to the applied value', function()
        options.toggle()
        options.setOption('autoChaseOverride', false)
        options.saveOptions()
        eq(#options.getChangedOptions(), 0, 'nothing pending after Apply')
        -- the value saved by the user is not always 0: change it to a different one
        local antialiasing = options.getOption('antialiasingMode')
        options.setOption('antialiasingMode', antialiasing == 1 and 0 or 1)
        options.cancelOptions()
        eq(options.getOption('autoChaseOverride'), false, 'applied value kept')
        eq(options.getOption('antialiasingMode'), antialiasing, 'later change undone')
    end)
    test('13-18 Ok keeps the change', function()
        options.toggle()
        options.setOption('autoChaseOverride', true)
        options.okOptions()
        eq(options.getOption('autoChaseOverride'), true, 'kept')
        eq(ui():isVisible(), false, 'closed')
    end)
    test('13-18 Escape and the menu button cancel too', function()
        options.toggle()
        options.setOption('autoChaseOverride', false)
        signalcall(ui().onEscape, ui())
        eq(options.getOption('autoChaseOverride'), true, 'Escape undid')
        options.toggle()
        options.setOption('autoChaseOverride', false)
        options.toggle()
        eq(options.getOption('autoChaseOverride'), true, 'menu button undid')
    end)
    test('13-18 a page Reset is undone by Cancel (optionsmenu_reset_confirmation)', function()
        options.toggle()
        options.setOption('autoChaseOverride', false)
        options.saveOptions()
        options.resetOptions({ 'autoChaseOverride' })
        eq(options.getOption('autoChaseOverride'), true, 'reset')
        options.cancelOptions()
        eq(options.getOption('autoChaseOverride'), false, 'reset undone')
        options.setOption('autoChaseOverride', true)
    end)
    test('13-18 the hotkey dialogs hide and show the window without losing the snapshot', function()
        options.toggle()
        options.setOption('autoChaseOverride', false)
        options.hide()
        options.show()
        options.cancelOptions()
        eq(options.getOption('autoChaseOverride'), true, 'undone after hide/show')
    end)
end)

-- 02-8: Scale Using Only Integral Multiples
local stretchCalls = 0
local realStretch
step(function()
    test('02-8 option on the Graphics page with the official text', function()
        local box = find('graphicsPanel', 'scaleOnlyIntegralMultiples')
        assert(box, 'no checkbox')
        eq(box:getStyle().__class, 'UIMenuOptionCheckBox', 'class (no longer UnavailableCheck)')
        eq(box:getText(), tr('Scale Using Only Integral Multiples'), 'text')
        eq(box:isEnabled(), true, 'enabled')
    end)
    realStretch = modules.game_interface.updateStretchShrink
    modules.game_interface.updateStretchShrink = function() stretchCalls = stretchCalls + 1 end
    options.setOption('scaleOnlyIntegralMultiples', not saved.scaleOnlyIntegralMultiples)
end)
step(function()
    test('02-8 changing it recomputes the game window size', function()
        assert(stretchCalls >= 1, 'updateStretchShrink not called')
        eq(find('graphicsPanel', 'scaleOnlyIntegralMultiples'):isChecked(), not saved.scaleOnlyIntegralMultiples, 'box')
        eq(g_settings.getBoolean('scaleOnlyIntegralMultiples'), not saved.scaleOnlyIntegralMultiples, 'saved')
    end)
    modules.game_interface.updateStretchShrink = realStretch
end)

step(function()
    for _, key in ipairs(TOUCHED) do options.setOption(key, saved[key], true) end
    options.setShowAdvancedOptions(savedAdvanced)
    if ui():isVisible() then options.okOptions() end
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

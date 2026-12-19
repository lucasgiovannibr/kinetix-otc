-- Phase 4, group "dialogos_e_barra" (docs/projeto/auditoria-2026-12-17): offline tests.
--   14-12 server modal dialog (ServerModalDialog.qml): list of 3 to 10 rows of 16 (+2), official TibiaTableView
--         colours (#484848/#414141, selection #585858, TextFieldText / TextFieldTextSelected), no red hover
--   14-19 button bar tooltips (ButtonBarPanel.qml, client.en.qm buttonbar_*_tooltip): open / close by the on state
--   15-4/15-18 dialogs, info banner, text window, NPC trade, tutorial, Compendium and lens help: TibiaText and
--         tokens instead of Label and hex colours (only the literal QML colours stay)
--   powershell -File tools\run_lua_tests.ps1 -Suite fase4_dialogos_e_barra
-- Each result goes to the log as "LUATEST PASS|FAIL <name>". Nothing here talks to a real server.

local passed, failed = 0, 0

local function report(name, ok, detail)
    if ok then
        passed = passed + 1
        g_logger.info('LUATEST PASS ' .. name)
    else
        failed = failed + 1
        g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(detail or ''))
    end
end

local function test(name, fn)
    local ok, err = pcall(fn)
    report(name, ok, err)
end

local function eq(actual, expected, label)
    if actual ~= expected then
        error((label or 'value') .. ': expected ' .. tostring(expected) .. ', got ' .. tostring(actual), 2)
    end
end

-- Phase 5 translated these texts: a widget made at module load keeps the locale of the user (pt) even after the
-- suite turns to en, so the official English text or its pt entry both pass
local function ptText(english, norm)
    norm = norm or function(s) return s end
    local pt = modules.client_locales.getInstalledLocales().pt
    if not pt or english == nil then return nil end
    local direct = pt.translation[english]
    if direct then return norm(direct) end
    for key, value in pairs(pt.translation) do
        if type(value) == 'string' and norm(key) == english then return norm(value) end
    end
end
local function eqText(actual, english, label, norm)
    if actual == english or (actual ~= nil and actual == ptText(english, norm)) then return end
    error((label or 'value') .. ': expected ' .. tostring(english) .. ' (or its pt entry), got ' .. tostring(actual), 2)
end

local function root()
    return g_ui.getRootWidget()
end

-- '#rrggbb' of a colour table (alpha left out)
local function hex(color)
    return colortostring(color):lower():sub(1, 7)
end

-- --------------------------------------------------------------------- source checks

local function readSource(path)
    local data = g_resources.readFileContents(path)
    assert(data and #data > 0, 'cannot read ' .. path)
    return data
end

local function stripComments(text, otui)
    text = text:gsub('/%*.-%*/', ''):gsub('<!%-%-.-%-%->', '')
    if otui then
        text = text:gsub('//[^\n]*', '')
    end
    return text
end

-- hex colours (#rgb, #rrggbb, #rrggbbaa) left in a file, comments left out
local function hexColors(path)
    local text = stripComments(readSource(path), path:find('%.otui$') ~= nil)
    local found = {}
    for value, after in text:gmatch('#(%x+)(.?)') do
        local n = #value
        if (n == 3 or n == 6 or n == 8) and not after:match('[%w_]') then
            table.insert(found, '#' .. value:lower())
        end
    end
    return found
end

local function legacyLabels(path)
    local count = 0
    for line in (stripComments(readSource(path), true) .. '\n'):gmatch('([^\n]*)\n') do
        if line:match('^%s*Label%s*$') then
            count = count + 1
        end
    end
    return count
end

local SOURCES = {
    { '/game_modaldialog/modaldialog.html', {} },
    { '/game_npctrade/templates/game_npctrader.html', {} },
    { '/game_npctrade/styles/largetrade.otui', {} },
    { '/game_textwindow/textwindow.otui', {} },
    -- InfoBannerAnimation.qml caption colour "#ffe1b5" (literal, not a TibiaStyle role)
    { '/game_notifications/templates/infobanner.otui', { ['#ffe1b5'] = true } },
    { '/game_compendium/game_compendium.css', {} },
    { '/game_tutorial/template/html/tutorial.html', {} },
    { '/game_tutorial/template/welcome_to_tibia.otui', {} },
    { '/game_tutorial/template/world_awaits.otui', {} },
    -- DawnportTutorialPopup.qml literal line colours
    { '/game_tutorial/template/dawnport_popup.otui', { ['#646464'] = true, ['#767676'] = true } },
    -- tutorialBackgroundColor and lenshelpBorderColor (no token yet)
    { '/game_tutorial/template/tutorial_styles.otui', { ['#00a000aa'] = true, ['#808080'] = true } },
    -- lenshelpBackgroundColor and lenshelpBorderColor (no token yet)
    { '/game_lenshelp/lenshelp.otui', { ['#00000080'] = true, ['#808080'] = true } }
}

local function testSources()
    for _, entry in ipairs(SOURCES) do
        local path, allowed = entry[1], entry[2]
        test('no loose hex colour in ' .. path, function()
            local left = {}
            for _, value in ipairs(hexColors(path)) do
                if not allowed[value] then
                    table.insert(left, value)
                end
            end
            eq(#left, 0, 'hex colours left (' .. table.concat(left, ' ') .. ')')
        end)
        if path:find('%.otui$') then
            test('no legacy Label in ' .. path, function()
                eq(legacyLabels(path), 0, 'Label widgets')
            end)
        end
    end

    test('modal dialog has no hover colour', function()
        local text = stripComments(readSource('/game_modaldialog/modaldialog.html'))
        eq(text:find(':hover', 1, true), nil, ':hover rule')
        assert(text:find('1pixel%-down%-frame'), 'TibiaFrame1PixelDown image')
    end)

    test('tutorial html buttons use the official green and darkgrey images', function()
        local text = stripComments(readSource('/game_tutorial/template/html/tutorial.html'))
        assert(text:find('%.actionButton%s*{[^}]*button%-green%-up'), 'green up')
        assert(text:find('%.actionButton:pressed%s*{[^}]*button%-green%-down'), 'green down')
        assert(text:find('%.actionButton:checked%s*{[^}]*button%-darkgrey%-down'), 'darkgrey checked')
        eq(text:find('--image-color', 1, true), nil, 'no tinted grey image')
    end)

    test('npc trade frames use the official 1 px down frame', function()
        local text = stripComments(readSource('/game_npctrade/templates/game_npctrader.html'))
        assert(text:find('%.frame1Down%s*{[^}]*1pixel%-down%-frame'), 'frame1Down')
        assert(text:find('%.tradeFocusFrame%s*{[^}]*%-%-border%-width:%s*2'), 'focus frame 2 px')
    end)
end

-- --------------------------------------------------------------------- 14-19 button bar tooltips

local function testButtonBar()
    local M = modules.game_mainpanel
    assert(M and M.buttonBarTooltip, 'game_mainpanel not loaded')

    test('button bar tooltip texts', function()
        eq(M.buttonBarTooltip('battleButton', false), 'Open battle list', 'battle closed')
        eq(M.buttonBarTooltip('battleButton', true), 'Close battle list', 'battle open')
        eq(M.buttonBarTooltip('skillsButton', true), 'Close skills window', 'skills open')
        eq(M.buttonBarTooltip('vipListButton', false), 'Open VIP list', 'vip')
        eq(M.buttonBarTooltip('QuestLogTracker', true), 'Close quest tracker window', 'quest tracker')
        eq(M.buttonBarTooltip('taskboardTrackerButton', false), 'Open Kill Tracker window', 'kill tracker')
        eq(M.buttonBarTooltip('analyzerButton', true), 'Close analytics selector window', 'analytics')
        -- dialogs: only the "open" text, whatever the state
        eq(M.buttonBarTooltip('questLogButton', true), 'Open quest log', 'quest log')
        eq(M.buttonBarTooltip('CyclopediaButton', false), 'Open Tibia Cyclopedia', 'cyclopedia')
        eq(M.buttonBarTooltip('compendiumButton', true), 'Open compendium', 'compendium')
        eq(M.buttonBarTooltip('preyButton', false), 'Open prey dialog', 'prey')
        eq(M.buttonBarTooltip('zzNotABarButton', false), nil, 'unknown id')
    end)

    test('button bar tooltip follows setOn', function()
        M.BUTTON_BAR_TOOLTIPS.zzTestBarButton = { 'Open test window', 'Close test window' }
        local button
        local ok, err = pcall(function()
            button = M.addToggleButton('zzTestBarButton', 'Test (Ctrl+T)', '/images/options/button_skills', function() end)
            assert(button, 'button')
            eq(button:getTooltip(), 'Open test window', 'tooltip of the module replaced')
            button:setOn(true)
            eq(button:isOn(), true, 'on state kept')
            eq(button:getTooltip(), 'Close test window', 'open window')
            button:setOn(false)
            eq(button:getTooltip(), 'Open test window', 'closed window')
            -- a second add of the same id keeps a single hook
            local again = M.addToggleButton('zzTestBarButton', 'Test', '/images/options/button_skills', function() end)
            eq(again, button, 'same button')
            again:setOn(true)
            eq(again:getTooltip(), 'Close test window', 'after the second add')
        end)
        M.BUTTON_BAR_TOOLTIPS.zzTestBarButton = nil
        if button and not button:isDestroyed() then
            button:destroy()
        end
        assert(ok, err)
    end)

    test('button bar buttons of the modules carry the official tooltip', function()
        local checked = 0
        for id in pairs(M.BUTTON_BAR_TOOLTIPS) do
            local ok, button = pcall(M.getButton, id)
            if ok and button then
                eqText(button:getTooltip(), M.buttonBarTooltip(id, button:isOn()), id)
                checked = checked + 1
            end
        end
        assert(checked > 0, 'no button bar button found')
    end)
end

-- --------------------------------------------------------------------- 15-4/15-18 OTUI screens

local function testScreens()
    test('info banner texts', function()
        g_ui.importStyle('/game_notifications/templates/infobanner')
        local banner = g_ui.createWidget('InfoBannerWindow', root())
        local ok, err = pcall(function()
            local title = banner:recursiveGetChildById('title')
            local desc = banner:recursiveGetChildById('desc')
            eq(title:getStyleName(), 'TibiaText', 'title component')
            eq(hex(title:getColor()), '#ffe1b5', 'caption colour of InfoBannerAnimation.qml')
            eq(desc:getStyleName(), 'TibiaTextWrap', 'text component')
            eq(hex(desc:getColor()), '#c0c0c0', 'Dialog colour')
            eq(desc:isTextWrap(), true, 'wrap')
            eq(desc:getWidth(), 196, 'text width')
        end)
        banner:destroy()
        assert(ok, err)
    end)

    test('text window texts', function()
        g_ui.importStyle('/game_textwindow/textwindow')
        local window = g_ui.createWidget('TextWindow', root())
        local ok, err = pcall(function()
            local description = window:getChildById('description')
            eq(description:getStyleName(), 'TibiaText', 'description component')
            eq(hex(description:getColor()), '#c0c0c0', 'Dialog')
            local phishing = window:getChildById('phishingWarning'):getChildById('warningText')
            eq(phishing:getStyleName(), 'TibiaText', 'phishing component')
            eq(hex(phishing:getColor()), '#d33c3c', 'MessageCritical')
            local traded = window:getChildById('recentlyTradedWarning'):getChildById('warningText')
            eq(hex(traded:getColor()), '#ff9854', 'MessageWarning')
        end)
        window:destroy()
        assert(ok, err)
    end)

    test('npc large trade warning text', function()
        g_ui.importStyle('/game_npctrade/styles/largetrade')
        local window = g_ui.createWidget('NpcLargeTradeWindow', root())
        local ok, err = pcall(function()
            local message = window:getChildById('message')
            eq(message:getStyleName(), 'TibiaText', 'component')
            eq(hex(message:getColor()), '#c0c0c0', 'Dialog')
            eq(message:isTextWrap(), true, 'wrap')
        end)
        window:destroy()
        assert(ok, err)
    end)

    local function checkStartButton(button, label)
        assert(button, label .. ' missing')
        eq(button:getStyleName(), 'TibiaButtonGreen', label .. ' component')
        eq(button:getWidth(), 108, label .. ' width (buttonWidthWider)')
        eq(button:getHeight(), 20, label .. ' height (buttonHeightDefault)')
        assert(tostring(button:getImageSource()):find('button%-green%-up'), label .. ' green image')
        local decoration = button:getChildById('decoration')
        assert(decoration, label .. ' decoration')
        eq(decoration:getWidth(), 120, label .. ' frame width')
        eq(decoration:getHeight(), 33, label .. ' frame height')
        eq(decoration:getMarginLeft(), -6, label .. ' startplayingDecorationMargin')
        eq(decoration:getMarginTop(), -6, label .. ' startplayingDecorationMargin top')
        eq(decoration:isPhantom(), true, label .. ' frame lets the click through')
    end

    test('tutorial hint buttons', function()
        local T = modules.game_tutorial and modules.game_tutorial.TutorialController
        assert(T, 'game_tutorial not loaded')
        local close = modules.game_tutorial.closeHintWindows
        local ok, err = pcall(function()
            T:onTutorialHint(13)
            local welcome = root():getChildById('welcomeToTibiaWindow')
            assert(welcome, 'Welcome to Tibia')
            checkStartButton(welcome:recursiveGetChildById('journeyOnButton'), 'Journey on')
            eq(hex(welcome:recursiveGetChildById('mapViewport'):getBackgroundColor()), '#000000', 'map backdrop')
            close()
            T:onTutorialHint(14)
            local awaits = root():getChildById('worldAwaitsWindow')
            assert(awaits, 'The World Awaits')
            checkStartButton(awaits:recursiveGetChildById('worldAwaitsStartButton'), 'Start')
        end)
        if close then close() end
        assert(ok, err)
    end)
end

-- --------------------------------------------------------------------- 14-12 modal dialog (asynchronous)

local function modalWidgets()
    local C = modules.game_modaldialog.controllerModal
    return C, C.ui, C:findWidget('#choiceList'), C:findWidget('#messageLabel')
end

local function choices(count)
    local list = {}
    for i = 1, count do
        list[i] = { i, 'Choice ' .. i }
    end
    return list
end

local BUTTONS = { { 0, 'Ok' }, { 1, 'Cancel' } }

local function testModal(finish)
    local M = modules.game_modaldialog
    if not (M and M.modalChoiceListHeight) then
        report('setup modal dialog', false, 'game_modaldialog not loaded')
        return finish()
    end

    test('modal list height (minimumRows 3, maximumRows 10, lineHeight 16, padding 2)', function()
        eq(M.modalChoiceListHeight(0), 0, 'no choices')
        eq(M.modalChoiceListHeight(1), 50, '1 choice shows 3 rows')
        eq(M.modalChoiceListHeight(3), 50, '3 rows')
        eq(M.modalChoiceListHeight(5), 82, '5 rows')
        eq(M.modalChoiceListHeight(10), 162, '10 rows')
        eq(M.modalChoiceListHeight(12), 162, 'at most 10 rows')
    end)

    local opened = pcall(M.onModalDialog, 7, 'Title', 'Message of the server.', BUTTONS, 0, 1, choices(2), false)
    test('modal dialog with 2 choices', function()
        assert(opened, 'onModalDialog failed')
        local _, ui, list, message = modalWidgets()
        assert(ui and list, 'dialog')
        eq(list:getHeight(), 50, 'list of 3 rows')
        eq(list:getChildCount(), 2, 'rows')
        eq(hex(message:getColor()), '#c0c0c0', 'message in Dialog')
        local first, second = list:getChildByIndex(1), list:getChildByIndex(2)
        eq(first:getHeight(), 16, 'row height')
        eq(hex(first:getBackgroundColor()), '#484848', 'first row tableViewItemBackgroundColor')
        assert(tostring(list:getImageSource()):find('1pixel%-down%-frame'), 'TibiaFrame1PixelDown')
    end)

    -- the dialog shows itself and selects the first row after 222 ms
    scheduleEvent(function()
        test('modal dialog selects the first row', function()
            local _, ui, list = modalWidgets()
            assert(ui and list, 'dialog')
            eq(ui:isVisible(), true, 'shown')
            local first = list:getChildByIndex(1)
            eq(list:getFocusedChild(), first, 'first row selected')
            eq(hex(first:getBackgroundColor()), '#585858', 'tableViewSelectionColor')
            eq(hex(first:getColor()), '#f4f4f4', 'TextFieldTextSelected')
            -- before the dialog shows up the last row created holds the focus: the second row is checked here
            local second = list:getChildByIndex(2)
            eq(hex(second:getBackgroundColor()), '#414141', 'second row tableViewAlternateBackgroundColor')
            eq(hex(second:getColor()), '#c0c0c0', 'TextFieldText')
        end)

        local reopened = pcall(M.onModalDialog, 8, 'Title', 'Message', BUTTONS, 0, 1, choices(12), false)
        test('modal dialog with 12 choices', function()
            assert(reopened, 'onModalDialog failed')
            local _, _, list = modalWidgets()
            eq(list:getHeight(), 162, 'list of 10 rows')
            eq(list:getChildCount(), 12, 'rows')
        end)

        scheduleEvent(function()
            local C = modules.game_modaldialog.controllerModal
            if C.ui then
                C:unloadHtml()
            end
            finish()
        end, 400)
    end, 400)
end

local function run(finish)
    g_game.setClientVersion(g_game.getFixedClientVersion())
    g_game.setProtocolVersion(1540)
    modules.client_locales.setLocale('en')

    local suites = {
        { 'sources', testSources },
        { 'button bar', testButtonBar },
        { 'screens', testScreens }
    }
    for _, suite in ipairs(suites) do
        local ok, err = pcall(suite[2])
        if not ok then
            report('setup ' .. suite[1], false, err)
        end
    end
    local ok, err = pcall(testModal, finish)
    if not ok then
        report('setup modal dialog', false, err)
        finish()
    end
end

function init()
    scheduleEvent(function()
        local done = false
        local function finish()
            if done then return end
            done = true
            g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
            scheduleEvent(function() g_app.exit() end, 300)
        end
        local ok, err = pcall(run, finish)
        if not ok then
            failed = failed + 1
            g_logger.info('LUATEST FAIL setup ' .. tostring(err))
            finish()
        end
    end, 3000)
end

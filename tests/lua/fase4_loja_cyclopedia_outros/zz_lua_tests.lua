-- Phase 4 (audit 2026-12-17), group "loja_cyclopedia_outros": item 15-4/15-18 (old Label and loose hex colours
-- replaced by the design system components and tokens) in Character Auction, Bug Report, Highscores, Try Hireling,
-- Store and Loot Splitter.
--   powershell -File tools\run_lua_tests.ps1 -Suite fase4_loja_cyclopedia_outros
-- Expected colours are the official TibiaStyle.qml textColors and tableView* colours (data/styles/0-tokens.otui);
-- frames and lines are the official images of graphics_resources.rcc (1pixel-*-frame, *_line_bright).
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
    report(name, pcall(fn))
end

local function eq(actual, expected, label)
    if actual ~= expected then
        error((label or 'value') .. ': expected ' .. tostring(expected) .. ', got ' .. tostring(actual), 2)
    end
end

local function hex(color)
    return colortostring(color):lower():sub(1, 7)
end
local function color(widget) return hex(widget:getColor()) end
local function background(widget) return hex(widget:getBackgroundColor()) end
local function styleColor(style)
    local node = g_ui.getStyle(style)
    assert(node, 'style ' .. style .. ' missing')
    return tostring(node.color):lower()
end
local function has(text, part, label)
    if not tostring(text):find(part, 1, true) then
        error((label or 'value') .. ': expected to contain ' .. part .. ', got ' .. tostring(text), 2)
    end
end

-- official colours (TibiaStyle.qml)
local DIALOG, DEFAULT, WHITE, DISABLED = '#c0c0c0', '#f4f4f4', '#ffffff', '#707070'
local NEGATIVE, CAPTION, VIP_ONLINE = '#d33c3c', '#909090', '#60f860'
local TABLE_ITEM, TABLE_ALTERNATE, TABLE_SELECTION, TABLE_HEADER = '#484848', '#414141', '#585858', '#363636'
local TEXTFIELD_BACKGROUND = '#363636'

local created = {}
local function make(style, parent)
    local widget = g_ui.createWidget(style, parent or rootWidget)
    assert(widget, 'cannot create ' .. style)
    created[#created + 1] = widget
    return widget
end

local function readSource(path)
    local ok, content = pcall(g_resources.readFileContents, path)
    assert(ok and content, 'cannot read ' .. path)
    return content
end

-- code lines (comments taken away) of a source file
local function codeLines(path)
    local lines = {}
    local isLua = path:sub(-4) == '.lua'
    for line in (readSource(path) .. '\n'):gmatch('([^\n]*)\n') do
        local code = line:gsub('\r', '')
        if isLua then
            code = code:gsub('%-%-.*$', '')
        else
            code = code:gsub('^%s*//.*$', '')
        end
        lines[#lines + 1] = code
    end
    return lines
end

local function testStaticSources()
    -- the files of this group must not create or declare the old Label any more
    local files = {
        '/modules/game_store/game_store.lua',
        '/modules/game_store/purchasedata.lua',
        '/modules/game_store/style/ui.otui',
        '/modules/game_store/style/tryhireling.otui',
        '/modules/game_charactertrade/charactertrade.otui',
        '/modules/game_charactertrade/charactertrade.lua',
        '/modules/game_bugreport/report.otui',
        '/modules/game_bugreport/report.lua',
        '/modules/game_highscore/game_highscore.otui',
        '/modules/game_highscore/game_highscore.lua',
        '/modules/game_lootsplitter/lootsplitter.otui',
        '/modules/game_lootsplitter/advanced.otui'
    }
    test('15-4: no old Label in the migrated files', function()
        for _, path in ipairs(files) do
            for number, line in ipairs(codeLines(path)) do
                if line:match('^%s*Label%s*$') or line:match('<%s*Label%s*$') or line:find("createWidget%(['\"]Label['\"]") then
                    error(path .. ':' .. number .. ' still uses Label')
                end
            end
        end
    end)

    -- loose hex colours that stay on purpose: no official token holds them (see the phase 4 report)
    local allowed = {
        ['/modules/game_charactertrade/charactertrade.otui'] = { ['#373737'] = 2 }
    }
    test('15-18: no loose hex colour left in the migrated files (except the listed ones)', function()
        for _, path in ipairs(files) do
            local counts = {}
            for number, line in ipairs(codeLines(path)) do
                for value in line:gmatch('#%x%x%x%x%x%x') do
                    local key = value:lower()
                    counts[key] = (counts[key] or 0) + 1
                    local limit = allowed[path] and allowed[path][key]
                    if not limit then
                        error(path .. ':' .. number .. ' has the loose colour ' .. value)
                    end
                end
            end
            for value, limit in pairs(allowed[path] or {}) do
                assert((counts[value] or 0) <= limit, path .. ': ' .. value .. ' used more than ' .. limit .. ' times')
            end
        end
    end)
end

local function testRoleStyles()
    -- the Lua of Character Auction, Bug Report and Highscores reads its colours from these styles
    test('15-18: role styles read by the Lua resolve to the official colours', function()
        eq(styleColor('TibiaText'), DIALOG, 'Dialog')
        eq(styleColor('TibiaTextDefault'), DEFAULT, 'Default')
        eq(styleColor('TibiaTextWhite'), WHITE, 'White')
        eq(styleColor('TibiaTextNegative'), NEGATIVE, 'Negative')
        eq(styleColor('CharacterTradeDimmedText'), DISABLED, 'Disabled (locked card)')
        eq(styleColor('HighscoreOwnText'), VIP_ONLINE, 'VipOnline (own character)')
        local row = g_ui.getStyle('TibiaTableRow')
        eq(tostring(row['odd-background-color']):lower(), TABLE_ITEM, 'tableViewItemColor')
        eq(tostring(row['even-background-color']):lower(), TABLE_ALTERNATE, 'tableViewAlternateColor')
    end)
end

local function testCharacterTrade()
    assert(modules.game_charactertrade, 'game_charactertrade not loaded')

    test('15-4 Character Auction: lines and arguments are TibiaText (Dialog, disabled grey)', function()
        local line = make('CharacterTradeLine')
        eq(line.text:getClassName(), 'UILabel', 'class')
        eq(line.text:getStyleName(), 'TibiaText', 'style')
        eq(color(line.text), DIALOG, 'line colour')
        eq(line.text:getFont(), 'Verdana Bold-11-px-lowspace', 'line font (kept)')
        line.text:setEnabled(false)
        eq(color(line.text), DISABLED, 'disabled line colour')

        local argument = make('CharacterTradeArgument')
        eq(argument.text:getStyleName(), 'TibiaText', 'argument style')
        eq(argument.text:getFont(), 'Verdana Bold-11px', 'argument font ($font-default)')
        eq(color(argument.text), DIALOG, 'argument colour')
        eq(argument.text:getHeight(), 14, 'argument height')
    end)

    test('15-18 Character Auction: category and entries in the TibiaTableView colours, all states', function()
        local category = make('CharacterTradeCategory')
        eq(background(category), TEXTFIELD_BACKGROUND, 'category background (textFieldBackgroundColor)')
        eq(category.text:getStyleName(), 'TibiaText', 'category text style')
        eq(color(category.text), DIALOG, 'category text')
        eq(category:getHeight(), 26, 'category height')

        local entry = make('CharacterTradeEntry')
        eq(entry:getFont(), 'Verdana Bold-11px', 'entry font')
        eq(color(entry), DIALOG, 'entry text')
        eq(background(entry), TABLE_ITEM, 'entry background')
        entry:setOn(true)
        eq(background(entry), TABLE_ALTERNATE, 'alternate entry')
        entry:setChecked(true)
        eq(background(entry), TABLE_SELECTION, 'chosen entry')
        eq(color(entry), WHITE, 'chosen entry text')
        entry:setChecked(false)
        entry:setOn(false)
        eq(background(entry), TABLE_ITEM, 'entry back to normal')
        eq(color(entry), DIALOG, 'entry text back to normal')

        local cell = make('CharacterTradeCell')
        eq(hex(cell.mark:getBorderTopColor()), DEFAULT, 'mark of the chosen item')
    end)

    test('15-4 Character Auction: window texts, Confirm button and date hint', function()
        local window = make('CharacterTradeWindow')
        local content = window:recursiveGetChildById('price'):getParent()
        eq(color(content.price), WHITE, 'price')
        eq(color(content.endText), WHITE, 'end date')
        eq(color(content.problem), NEGATIVE, 'problem text')
        local hint = window:recursiveGetChildById('dateSelector').hint
        eq(hint:getStyleName(), 'TibiaText', 'date hint style')
        eq(color(hint), DIALOG, 'date hint colour')

        -- TibiaButton: buttonFont, text Dialog (#FFFFFF over the grey-painted cipsoftFont), Disabled without fading
        local confirm = window:recursiveGetChildById('confirmButton')
        eq(confirm:getFont(), 'cipsoftFont', 'button font')
        eq(color(confirm), '#ffffff', 'button text')
        eq(confirm:getImageSource():find('button%-blue%-up') ~= nil, true, 'blue image')
        confirm:setEnabled(false)
        eq(color(confirm), '#959595', 'disabled button text ($font-small-disabled)')
        eq(confirm:getOpacity(), 1, 'the image does not fade when disabled')
        -- CharacterTradeDialog.qml l.338: grey when disabled
        eq(confirm:getImageSource():find('button%-grey%-up') ~= nil, true, 'grey image when disabled')
        confirm:setEnabled(true)
    end)
end

local function testBugReport()
    assert(modules.game_bugreport, 'game_bugreport not loaded')

    test('15-18 Bug Report: boxes are the official sunken frame over the text field background', function()
        local box = make('ReportBox')
        has(box:getImageSource(), '1pixel-down-frame', 'frame image')
        eq(box:getBorderTopWidth(), 0, 'no hand-drawn border')
        eq(background(box), TEXTFIELD_BACKGROUND, 'box background')
        local list = make('ReportList')
        has(list:getImageSource(), '1pixel-down-frame', 'list frame image')
        eq(background(list), '#404040', 'list background (tableViewBackgroundColor)')
        local field = make('ReportField')
        eq(field:getFont(), 'Verdana Bold-11px', 'field font')
        eq(color(field), DIALOG, 'field text')
        eq(field:getHeight(), 16, 'field height')
    end)

    test('15-18 Bug Report: the reason and comment warnings are textColors "Error" (#C04040)', function()
        local lua = readSource('/modules/game_bugreport/report.lua')
        assert(lua:find("empty and 'TibiaTextError' or 'TibiaText'", 1, true), 'comment notice role')
        eq(styleColor('TibiaTextError'), '#c04040', 'Error')
        assert(readSource('/modules/game_bugreport/report.otui'):find('color: $text-error', 1, true), 'reasonError')
    end)

    test('15-18 Bug Report: rows in the TibiaTableView colours, chosen and back', function()
        -- rows are created in an emptied panel: the first one is child 1 (the engine's "alternate")
        local holder = make('UIWidget')
        local row = make('ReportRow', holder)
        local second = make('ReportRow', holder)
        eq(row:getHeight(), 16, 'row height')
        eq(row:getFont(), 'Verdana Bold-11px', 'row font')
        eq(color(row), DIALOG, 'row text')
        eq(background(row), TABLE_ITEM, 'row background')
        row:setChecked(true)
        eq(background(row), TABLE_SELECTION, 'chosen row')
        eq(color(row), DEFAULT, 'chosen row text (TextFieldTextSelected)')
        row:setChecked(false)
        eq(background(row), TABLE_ITEM, 'row back')
        eq(background(second), TABLE_ALTERNATE, 'second row')
    end)
end

local function testHighscores()
    local highscore = modules.game_highscore
    assert(highscore and highscore.onProcessHighscores, 'game_highscore not loaded')
    local ui = highscore.highscoreController.ui

    test('15-18 Highscores: header, column lines and last update text', function()
        for _, id in ipairs({ 'sepName', 'sepVoc', 'sepWorld', 'sepLevel', 'sepLoyalty' }) do
            local line = ui:recursiveGetChildById(id)
            eq(line:getStyleName(), 'TibiaVerticalSeparator', id .. ' component')
            eq(line:getWidth(), 2, id .. ' width (dark + bright)')
            has(line:getChildById('bright'):getImageSource(), 'vertical_line_bright', id)
        end
        eq(color(ui:recursiveGetChildById('last_update')), CAPTION, 'last update (Caption)')
    end)

    test('15-18 Highscores: alternating rows and the own character from the styles', function()
        highscore.onProcessHighscores('Canary', 'Canary', 0, 0, { { 1, 'Knight' } },
            { { 0, 'Experience Points' } }, 1, 1, {
                { 1, 'Fenrir Vox', '', 1, 'Canary', 400, 0, 5000 },
                { 2, 'Fase Quatro', '', 1, 'Canary', 300, 1, 4000 },
                { 3, 'Other', '', 1, 'Canary', 200, 0, 3000 }
            }, os.time())
        local rows = ui.data:getChildren()
        eq(#rows, 3, 'rows')
        eq(background(rows[1]), TABLE_ITEM, 'row 1')
        eq(background(rows[2]), TABLE_ALTERNATE, 'row 2')
        eq(background(rows[3]), TABLE_ITEM, 'row 3')
        eq(color(rows[1].name), DIALOG, 'other character')
        eq(color(rows[2].name), VIP_ONLINE, 'own character')
        eq(color(rows[2].points), VIP_ONLINE, 'own character points')
    end)
end

local function testTryHireling()
    test('15-18 Try Hireling: the colour frame is the official raised frame under the tab bar', function()
        local window = g_ui.displayUI('/game_store/style/tryhireling')
        assert(window, 'tryhireling.otui not loaded')
        created[#created + 1] = window
        local frame = window:recursiveGetChildById('colorFrame')
        has(frame:getImageSource(), '1pixel-up-frame', 'frame image')
        eq(frame:getWidth(), 253, 'frame width')
        eq(frame:getHeight(), 96, 'frame height')
        -- its top line must stay under the tab bar (300 + 18): the bar is declared after it and covers row 317
        local bar
        for _, child in ipairs(window:getChildren()) do
            if child:getStyleName() == 'TibiaTabBar' then bar = child end
        end
        assert(bar, 'tab bar')
        eq(window:getChildIndex(bar) > window:getChildIndex(frame), true, 'bar drawn over the frame')
        eq(bar:getMarginTop() + bar:getHeight() - 1, frame:getMarginTop(), 'bar covers the top line of the frame')
    end)
end

local function testStoreAndLootSplitter()
    test('15-4 Store: TibiaText measures the tooltip lines with its font', function()
        local measure = make('TibiaText')
        measure:setFont('Verdana Bold-11px-new')
        measure:setText('Buy')
        assert(measure:getTextSize().width > 0, 'no width measured')
    end)

    test('15-4 Loot Splitter: titles and player name are TibiaText (Dialog)', function()
        local window = g_ui.loadUI('/game_lootsplitter/lootsplitter', rootWidget)
        assert(window, 'lootsplitter.otui not loaded')
        created[#created + 1] = window
        for _, id in ipairs({ 'nameLabel0', 'nameLabel1' }) do
            local label = window:recursiveGetChildById(id)
            eq(label:getStyleName(), 'TibiaText', id .. ' style')
            eq(label:getFont(), 'Verdana Bold-11px', id .. ' font')
            eq(color(label), DIALOG, id .. ' colour')
        end
        local advanced = g_ui.loadUI('/game_lootsplitter/advanced', rootWidget)
        if advanced then created[#created + 1] = advanced end
        local info = make('PlayerOptionInfo')
        eq(info.playerNameLabel:getStyleName(), 'TibiaText', 'player name style')
        eq(color(info.playerNameLabel), DIALOG, 'player name colour')
    end)
end

local function finish()
    for index = #created, 1, -1 do
        pcall(function() created[index]:destroy() end)
    end
    g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
    scheduleEvent(function() g_app.exit() end, 300)
end

function init()
    scheduleEvent(function()
        local ok, err = pcall(function()
            g_game.setClientVersion(g_game.getFixedClientVersion())
            g_game.setProtocolVersion(1540)
            modules.client_locales.setLocale('en')
            testStaticSources()
            testRoleStyles()
            testCharacterTrade()
            testBugReport()
            testHighscores()
            testTryHireling()
            testStoreAndLootSplitter()
        end)
        if not ok then
            failed = failed + 1
            g_logger.info('LUATEST FAIL setup ' .. tostring(err))
        end
        finish()
    end, 3000)
end

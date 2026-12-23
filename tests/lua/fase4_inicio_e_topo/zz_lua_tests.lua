-- Phase 4, group "inicio_e_topo" (01-17, 01-18, 02-10 and the 15-4/15-18 batch of the start screens), offline:
--   powershell -File tools\run_lua_tests.ps1 -Suite fase4_inicio_e_topo
-- Sources: TibiaStyle.qml (clientMinWidth/Height, textColors), clientwindow.qml, gamewindow.qml (hint area),
-- FpsLatencyIndicator.qml and client.en.qm (latency_*, hint_area_title, default_hint); rcc images/latency/*.png.
-- Not covered offline: the picture itself (capture before/after) and updatePing while online (the indicator lives
-- in the map panel, hidden offline; the same applyLatency is tested on a copy of pingFps.otui).
-- Each result goes to the log as "LUATEST PASS|FAIL <name>".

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

local function colorOf(widget)
    return colortostring(widget:getColor()):lower():sub(1, 7)
end

local function read(path)
    return g_resources.readFileContents(path)
end

-- TibiaText "Dialog": defaultTextFont, textColors.Dialog #C0C0C0
local function isDialogText(widget, label)
    eq(widget:getFont(), 'Verdana Bold-11px', label .. ' font')
    eq(colorOf(widget), '#c0c0c0', label .. ' colour')
end

local function textureSize(path)
    local w = g_ui.createWidget('UIWidget', rootWidget)
    w:setImageSource(path)
    local size = { width = w:getImageTextureWidth(), height = w:getImageTextureHeight() }
    w:destroy()
    return size
end

local function run()
    -- 01-17 --------------------------------------------------------------------------------------------------------
    test('01-17 minimum and first window size 1020x650 (TibiaStyle.qml clientMinWidth/clientMinHeight)', function()
        local code = read('/modules/startup/startup.lua')
        assert(code:find('local minSize = { width = 1020, height = 650 }', 1, true), 'minimum size')
        assert(code:find('local size = { width = 1020, height = 650 }', 1, true), 'first size')
        assert(not code:find('644', 1, true), 'old height 644 still there')
    end)

    test('01-17 start screen shows only the image: no particles widget nor effect loop', function()
        local background = modules.client_background.getBackground()
        assert(background, 'background not loaded')
        eq(background:getChildById('particles'), nil, 'particles widget')
        eq(modules.client_background.startBackgroundEffectLoop, nil, 'effect loop')
        eq(background:getImageSource() ~= '', true, 'title image')
    end)

    test('start screen has no project title nor build label, as the official one', function()
        eq(modules.client_background.getBackground():getChildCount(), 0, 'texts over the image')
        assert(not read('/modules/client_bottommenu/bottommenu.otui'):find('OTClient', 1, true), 'title')
    end)

    -- 01-18 --------------------------------------------------------------------------------------------------------
    test('01-18 default hint is the official one (hint_area_title / default_hint), no link to the mehah wiki', function()
        local code = read('/modules/client_bottommenu/bottommenu.lua')
        assert(code:find("Title = 'Hint'", 1, true), 'caption Hint')
        assert(code:find('The best way to stay informed about Tibia is to check the latest news on www.tibia.com regularly.',
            1, true), 'default_hint')
        assert(not code:find('github.com/mehah', 1, true), 'old wiki link')
        assert(not code:find('Enabling Boosted Creature Panel', 1, true), 'old hint')
        eq(g_resources.fileExists('/modules/client_bottommenu/images/randomhint.png'), false, 'old hint picture')
        assert(read('/modules/client_bottommenu/bottommenu.otui'):find("tr('Hint')", 1, true), 'caption in the otui')
    end)

    test('15-4 bottom menu: captions TibiaTextCaption, Boosted names TibiaText, hint text Dialog', function()
        local menu = rootWidget:recursiveGetChildById('bottomMenu')
        assert(menu, 'bottom menu not found')
        local caption = menu:recursiveGetChildById('showOffWindowText')
        eq(caption:getStyleName(), 'BottomMenuTitle', 'caption style')
        eq(caption:getFont(), 'Verdana Bold-11px', 'caption font')
        eq(colorOf(caption), '#909090', 'caption colour (textColors.Caption)')
        local boosted = menu:recursiveGetChildById('boostedWindow')
        local names = 0
        for _, child in ipairs(boosted:getChildren()) do
            if child:getStyleName() == 'BoostedLabel' then
                isDialogText(child, 'boosted name')
                names = names + 1
            end
        end
        eq(names, 2, 'Creature and Boss names')
        local highlight = menu:recursiveGetChildById('breathingHighlight')
        eq(colortostring(highlight:getBorderTopColor()):lower(), '#00000000', 'breathing highlight starts transparent')
    end)

    test('15-4 hint row: picture holder is a plain widget, text in Dialog colour with 13 px lines', function()
        local row = g_ui.createWidget('ShowOffWidget', rootWidget)
        local ok, err = pcall(function()
            eq(row:getChildById('image'):getClassName(), 'UIWidget', 'picture holder class')
            local text = row:getChildById('description')
            eq(text:getFont(), 'Verdana Bold-11px-13line', 'hint font')
            eq(colorOf(text), '#c0c0c0', 'hint colour')
        end)
        row:destroy()
        assert(ok, err)
    end)

    -- 02-10 --------------------------------------------------------------------------------------------------------
    test('02-10 official latency pictures (rcc images/latency, 15x15); old 17x17 pictures removed', function()
        for _, name in ipairs({ 'latency-low', 'latency-medium', 'latency-high', 'optimized-connection-stability' }) do
            local path = '/images/latency/' .. name
            eq(g_resources.fileExists(path .. '.png'), true, name)
            local size = textureSize(path)
            eq(size.width, 15, name .. ' width')
            eq(size.height, 15, name .. ' height')
        end
        for _, name in ipairs({ 'low_ping', 'medium_ping', 'high_ping' }) do
            eq(g_resources.fileExists('/images/ui/' .. name .. '.png'), false, name)
        end
    end)

    test('02-10 latency state and text (latency_text "%1 (%L2 ms)")', function()
        local top = modules.client_topmenu
        local cases = {
            { -1, 'measuring', 'Measuring lag... (0 ms)', '/images/latency/latency-high' },
            { 0, 'low', 'Low lag (0 ms)', '/images/latency/latency-low' },
            { 199, 'low', 'Low lag (199 ms)', '/images/latency/latency-low' },
            { 200, 'medium', 'Medium lag (200 ms)', '/images/latency/latency-medium' },
            { 499, 'medium', 'Medium lag (499 ms)', '/images/latency/latency-medium' },
            { 500, 'high', 'High lag (500 ms)', '/images/latency/latency-high' },
            { 1234, 'high', 'High lag (1,234 ms)', '/images/latency/latency-high' },
        }
        for _, case in ipairs(cases) do
            eq(top.getLatencyState(case[1]), case[2], 'state ' .. case[1])
            -- English texts of client.en.qm; another language goes through tr() piece by piece
            local name, value = case[3]:match('^(.-) %((.+) ms%)$')
            local expected = name and tr('%s (%s ms)', tr(name), value) or tr(case[3])
            eq(top.getLatencyText(case[1]), expected, 'text ' .. case[1])
            eq(top.LATENCY_IMAGES[case[2]], case[4], 'image ' .. case[1])
        end
    end)

    test('02-10 indicator layout: icon 15x15 with tooltip, outline Default text at marginRelated', function()
        local panel = g_ui.loadUI('/modules/client_topmenu/pingFps', rootWidget)
        local ok, err = pcall(function()
            local icon = panel:recursiveGetChildById('pingIcon')
            local text = panel:recursiveGetChildById('pingText')
            local fps = panel:recursiveGetChildById('fpsText')
            eq(icon:getWidth(), 15, 'icon width')
            eq(icon:getHeight(), 15, 'icon height')
            eq(icon:isPhantom(), false, 'icon takes the mouse (tooltip)')
            eq(panel:recursiveGetChildById('pingStabilityIcon'):isExplicitlyVisible(), false, 'stability mark hidden')
            eq(text:getFont(), 'Verdana Bold-11px-outline', 'text font (TibiaCachedOutlineText)')
            eq(colorOf(text), '#f4f4f4', 'text colour (textColors.Default)')
            eq(fps:getFont(), 'Verdana Bold-11px-outline', 'fps font')
            eq(text:getParent():getMarginLeft(), 4 + 15 + 5, 'text after the icon at marginRelated')

            modules.client_topmenu.applyLatency(icon, text, 300)
            eq(icon:getImageSource(), '/images/latency/latency-medium', 'medium icon')
            eq(text:getText(), modules.client_topmenu.getLatencyText(300), 'text')
            eq(icon:getTooltip(), text:getText(), 'tooltip equals the text')

            modules.client_topmenu.applyLatency(icon, text, -1)
            eq(icon:getImageSource(), '/images/latency/latency-high', 'measuring icon')
            eq(icon:getTooltip(), tr('%s (%s ms)', tr('Measuring lag...'), '0'), 'measuring tooltip')
        end)
        panel:destroy()
        assert(ok, err)
    end)

    -- 15-4 / 15-18 -------------------------------------------------------------------------------------------------
    test('15-4 top bar texts are TibiaText (Dialog)', function()
        local bar = modules.client_topmenu.getTopMenu()
        for id, widget in pairs({ players = bar:recursiveGetChildById('playersOnlineLabel'),
            twitch = bar:getChildById('twitchInfo'):getChildById('streams'),
            youtube = bar:getChildById('youtubeInfo'):getChildById('viewers') }) do
            assert(widget, id .. ' not found')
            eq(widget:getStyleName(), 'TibiaText', id .. ' style')
            isDialogText(widget, id)
        end
        eq(g_ui.getStyle('PingWidget'), nil, 'dead PingWidget style removed')
    end)

    test('15-4 server list row: TibiaText Dialog, White when chosen, official selection colour', function()
        local row = g_ui.createWidget('ServerWidget', rootWidget)
        local ok, err = pcall(function()
            local details = row:getChildById('details')
            local protocol = row:getChildById('protocol')
            -- a row created in the root takes the focus (chosen): check the normal state first
            details:setOn(false)
            protocol:setOn(false)
            isDialogText(details, 'details')
            isDialogText(protocol, 'protocol')
            details:setOn(true)
            protocol:setOn(true)
            eq(colorOf(details), '#ffffff', 'details chosen')
            eq(colorOf(protocol), '#ffffff', 'protocol chosen')
            assert(read('/modules/client_serverlist/serverlist.otui'):find('background-color: $tableview-selection', 1, true),
                'chosen row (tableViewSelectionColor)')
            -- a long address ends before the protocol (TibiaTextElide), never over it
            row:setWidth(320)
            details:setText('http://localhost:8080/login.php:7171')
            protocol:setText('1540')
            row:getLayout():update()
            eq(details:getStyleName(), 'TibiaTextElide', 'details style')
            assert(details:getX() + details:getWidth() <= protocol:getX(),
                'details ends at ' .. (details:getX() + details:getWidth()) .. ', protocol starts at ' .. protocol:getX())
        end)
        row:destroy()
        assert(ok, err)
    end)

    test('15-4 New Server dialog labels are TibiaText', function()
        local window = rootWidget:recursiveGetChildById('addServerWindow')
        assert(window, 'addServerWindow not found')
        for _, id in ipairs({ 'hostLabel', 'portLabel' }) do
            local widget = window:getChildById(id)
            eq(widget:getStyleName(), 'TibiaText', id .. ' style')
            isDialogText(widget, id)
        end
    end)

    test('15-18 no loose hex colour nor old Label left in the migrated .otui files', function()
        local files = {
            '/modules/client_topmenu/topmenu.otui', '/modules/client_topmenu/pingFps.otui',
            '/modules/client_bottommenu/bottommenu.otui', '/modules/client_serverlist/serverlist.otui',
            '/modules/client_serverlist/addserver.otui', '/modules/client_locales/localeselector.otui',
        }
        for _, path in ipairs(files) do
            local code = read(path)
            for line in code:gmatch('[^\n]+') do
                if not line:find('^%s*//') then
                    assert(not line:find('#%x%x%x'), path .. ': hex colour in "' .. line .. '"')
                    assert(not line:find('^%s*Label%s*$') and not line:find('< Label') and not line:find('FlatLabel')
                        and not line:find('GameLabel'), path .. ': old label in "' .. line .. '"')
                end
            end
        end
    end)

    test('Boosted: question mark and official tooltip without a race, both back when the race goes away', function()
        local bottom = modules.client_bottommenu
        local window = rootWidget:recursiveGetChildById('boostedWindow')
        local function state(id, image)
            local outfit = window:recursiveGetChildById(id)
            return outfit:isExplicitlyVisible(), window:recursiveGetChildById(image):isExplicitlyVisible(),
                outfit:getParent():getTooltip()
        end
        local empty, none = tr('There is no boosted creature at the moment.'), tr('Currently, no boss is boosted.')
        local shown, mark, text = state('creature', 'monsterImage')
        assert(text and text ~= '', 'tooltip from the start')
        bottom.setBoostedCreatureAndBoss({ creatureraceid = 35, bossraceid = 0 })
        if modules.game_things.isLoaded() then
            shown, mark, text = state('creature', 'monsterImage')
            eq(shown, true, 'creature')
            eq(mark, false, 'its question mark')
            assert(text:lower():find('demon', 1, true), 'name in the tooltip: ' .. text)
            shown, mark, text = state('boss', 'bossImage')
            eq(shown, false, 'boss 0')
            eq(mark, true, 'boss question mark')
            eq(text, none, 'boss tooltip')
            bottom.setBoostedCreatureAndBoss({})
        else
            g_logger.warning('assets not loaded: only the first state was checked')
        end
        shown, mark, text = state('creature', 'monsterImage')
        eq(shown, false, 'no creature')
        eq(mark, true, 'question mark')
        eq(text, empty, 'creature tooltip')
    end)

    test('exit window: official caption, text and buttons; Esc closes it', function()
        local interface = modules.game_interface
        interface.tryExit()
        local window = interface.exitWindow
        assert(window, 'no window')
        eq(window:getChildById('title'):getText(), tr('Warning'), 'caption')
        local names = {}
        for _, button in ipairs(window:getChildById('holder'):getChildren()) do
            table.insert(names, button:getText())
        end
        eq(table.concat(names, ' '), table.concat({ tr('Exit'), tr('Logout'), tr('Cancel') }, ' '), 'buttons')
        assert(tr('Exit') ~= tr('Logout'), 'the two buttons need different names')
        signalcall(window.onEscape, window)
        eq(interface.exitWindow, nil, 'closed')
        interface.tryExit()
    end)
end

function init()
    scheduleEvent(function()
        local ok, err = pcall(run)
        if not ok then
            failed = failed + 1
            g_logger.info('LUATEST FAIL setup ' .. tostring(err))
        end
        g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
        scheduleEvent(function() g_app.doScreenshot('wtest_exit.png') end, 300)
        scheduleEvent(function() g_app.exit() end, 1800)
    end, 3000)
end

-- Top bar of the login screen (gamewindow.qml liveInfoAndButtonsTopBar), offline:
--   powershell -File tools\run_lua_tests.ps1 -Suite topmenu
-- Expected positions follow the QML: bar 1024x33 at y -2, contents 2 px above its middle, 7 px from the sides.
-- Addresses are never opened: g_platform.openUrl is replaced during the run.
local passed, failed = 0, 0
local function test(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        g_logger.info('LUATEST PASS ' .. name)
    else
        failed = failed + 1
        g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(err))
    end
end
local function eq(actual, expected, label)
    if actual ~= expected then
        error((label or 'value') .. ': expected ' .. tostring(expected) .. ', got ' .. tostring(actual), 2)
    end
end

local top = modules.client_topmenu
local bar
local function get(id) return bar:recursiveGetChildById(id) end
local function place(widget, x, y, w, h, label)
    eq(widget:getX() - bar:getX(), x, label .. ' x')
    eq(widget:getY(), y, label .. ' y')
    eq(widget:getWidth(), w, label .. ' width')
    eq(widget:getHeight(), h, label .. ' height')
end
local function inTheMiddle(widget)
    return rootWidget:recursiveGetChildByPos({ x = widget:getX() + widget:getWidth() / 2,
        y = widget:getY() + widget:getHeight() / 2 }, false)
end

local steps = {}
local function step(fn, delay) steps[#steps + 1] = { fn, delay or 300 } end
local oldLocale, anthem, master

step(function()
    oldLocale = modules.client_locales.getCurrentLocale().name
    anthem, master = modules.client_options.getOption('soundAnthem'), modules.client_options.getOption('soundMaster')
    bar = top.getTopMenu()
    test('bar: official frame, 1024x33, 2 px above the screen, centred', function()
        eq(bar:getImageSource(), '/images/ui/2pixel-up-frame-borderimage', 'frame')
        place(bar, 0, -2, 1024, 33, 'bar')
        eq(bar:getX(), math.floor((rootWidget:getWidth() - 1024) / 2), 'centred')
    end)
    test('Twitch and YouTube: logo, two icons and two numbers each', function()
        place(get('twitchInfo'), 7, -1, 118, 28, 'twitch')
        place(get('youtubeInfo'), 130, -1, 142, 28, 'youtube')
        for id, width in pairs({ twitchInfo = 47, youtubeInfo = 71 }) do
            local section = get(id)
            place(section:getChildById('logo'), section:getX() - bar:getX(), 5, width, 16, id .. ' logo')
            eq(section:getChildById('streamsIcon'):getX(), section:getX() + width + 5, id .. ' streams icon')
            eq(section:getChildById('streams'):getX(), section:getX() + width + 21, id .. ' streams')
            eq(section:getChildById('viewers'):getX(), section:getX() + width + 21, id .. ' viewers')
            eq(section:getChildById('streams'):getText(), '0', id .. ' before the answer')
            eq(inTheMiddle(section), section, id .. ' takes the click')
        end
        eq(get('discordInfo'):isExplicitlyVisible(), false, 'Discord hidden without an address')
    end)
    test('buttons: order, sizes and 2 px between them', function()
        eq(get('logoutButton'):getTooltip(), tr('Quit'), 'logout tooltip')
        eq(get('optionsButton'):getTooltip(), tr('Open options'), 'options tooltip')
        place(get('logoutButton'), 997, 3, 20, 20, 'logout')
        place(get('optionsButton'), 975, 3, 20, 20, 'options')
        place(get('muteAnthemButton'), 953, 3, 20, 20, 'mute')
        place(get('manageClientsButton'), 843, 3, 108, 20, 'clients')
        place(get('manageAccountButton'), 733, 3, 108, 20, 'account')
        for _, id in ipairs({ 'logoutButton', 'optionsButton', 'muteAnthemButton', 'manageClientsButton', 'manageAccountButton' }) do
            eq(inTheMiddle(get(id)), get(id), id .. ' is on top')
        end
    end)
    test('project buttons stay at the left of the official ones', function()
        local extra = get('extraButtonsPanel')
        assert(extra:getChildById('terminalButton'), 'Terminal')
        eq(extra:getX() + extra:getWidth(), get('manageAccountButton'):getX() - 10, 'end')
        eq(extra:getY(), 3, 'y')
        eq(extra:getHeight(), 20, 'height')
        eq(inTheMiddle(extra:getChildById('terminalButton')), extra:getChildById('terminalButton'), 'takes the click')
    end)
end)

step(function()
    modules.client_locales.setLocale('en')
    test('players online: text, 0 without an answer, centred', function()
        for _, case in ipairs({ { nil, '0 Players online' }, { 7, '7 Players online' }, { 12345, '12345 Players online' } }) do
            top.setPlayersOnline(case[1])
            local section = get('playersOnline')
            eq(get('playersOnlineLabel'):getText(), case[2], 'text')
            eq(get('playersOnlineLabel'):getX(), section:getX() + 16, 'text 5 px after the icon')
            section:getParent():getLayout():update()
            local middle = section:getX() + section:getWidth() / 2 - bar:getX()
            assert(math.abs(middle - 512) <= 1, 'middle at ' .. middle)
            eq(section:getY(), 6, 'y')
        end
    end)
    test('numbers of the cacheinfo answer', function()
        top.setTwitchStreams(85); top.setTwitchViewers(4312); top.setYoutubeStreams(12); top.setYoutubeViewers(1207)
        eq(get('twitchInfo'):getChildById('streams'):getText(), '85', 'twitch streams')
        eq(get('twitchInfo'):getChildById('viewers'):getText(), '4312', 'twitch viewers')
        eq(get('youtubeInfo'):getChildById('streams'):getText(), '12', 'youtube streams')
        eq(get('youtubeInfo'):getChildById('viewers'):getText(), '1207', 'youtube viewers')
    end)
    test('clicks: addresses and the login fields emptied', function()
        local opened
        local openUrl, services = g_platform.openUrl, { manageAccount = Services.manageAccount, manageClients = Services.manageClients }
        local clearLoginMask, cleared = EnterGame.clearLoginMask, 0
        g_platform.openUrl = function(url) opened = url end
        EnterGame.clearLoginMask = function() cleared = cleared + 1 end
        local ok, err = pcall(function()
            get('twitchInfo'):onClick()
            eq(opened, 'https://www.twitch.tv/directory/game/Tibia', 'twitch')
            get('youtubeInfo'):onClick()
            eq(opened, 'https://www.youtube.com/channel/UCg5vFOB3tN8KGcJDyk6QQzQ/home', 'youtube')
            eq(cleared, 0, 'the logos keep the fields')
            Services.manageAccount, Services.manageClients = 'http://a/account', 'http://a/download'
            get('manageAccountButton'):onClick()
            eq(opened, 'http://a/account', 'account')
            get('manageClientsButton'):onClick()
            eq(opened, 'http://a/download', 'clients')
            get('optionsButton'):onClick()
            eq(modules.client_options.controller.ui:isVisible(), true, 'options open')
            get('optionsButton'):onClick()
            eq(cleared, 4, 'fields emptied')
            top.setLiveUrl('discord', 'http://a/discord')
            eq(get('discordInfo'):isVisible(), true, 'Discord with an address')
            get('discordInfo'):onClick()
            eq(opened, 'http://a/discord', 'discord')
        end)
        g_platform.openUrl, EnterGame.clearLoginMask = openUrl, clearLoginMask
        Services.manageAccount, Services.manageClients = services.manageAccount, services.manageClients
        assert(ok, err)
    end)
    test('Quit asks the game interface to leave', function()
        local old, asked = modules.game_interface.tryLogout, 0
        modules.game_interface.tryLogout = function() asked = asked + 1 end
        local ok, err = pcall(function() get('logoutButton'):onClick() end)
        modules.game_interface.tryLogout = old
        assert(ok, err)
        eq(asked, 1, 'asked')
    end)
end)
step(function() g_app.doScreenshot('wtest_topmenu_discord.png') end)
step(function()
    get('discordInfo'):hide()
    modules.client_options.setOption('soundMaster', 100)
    modules.client_options.setOption('soundAnthem', true)
end)
step(function() g_app.doScreenshot('wtest_topmenu_en.png') end)

step(function()
    local button = get('muteAnthemButton')
    test('Mute Anthem: the click turns the anthem off and the button stays down', function()
        eq(button:isOn(), false, 'idle')
        button:onClick()
        eq(modules.client_options.getOption('soundAnthem'), false, 'option')
        eq(button:isOn(), true, 'down')
        eq(button:getTooltip(), tr('Unmute Anthem'), 'tooltip')
        eq(button:getImageSource(), '/images/ui/buttons/button-grey-down', 'background')
    end)
end)
step(function() g_app.doScreenshot('wtest_topmenu_muted.png') end)
step(function()
    modules.client_options.setOption('soundMaster', 0)
    test('Mute Anthem with the volume off: disabled, and the reason reaches the mouse', function()
        local button = get('muteAnthemButton')
        eq(button:isEnabled(), false, 'disabled')
        eq(inTheMiddle(button), get('muteAnthemItem'), 'under the mouse')
        assert(get('muteAnthemItem'):getTooltip():find('master and/or', 1, true) or
            get('muteAnthemItem'):getTooltip() == button:getTooltip(), 'reason')
    end)
end)
step(function() g_app.doScreenshot('wtest_topmenu_disabled.png') end)
step(function()
    test('extended view: only the game buttons stay; normal view brings the rest back', function()
        top.extendedView(true)
        for _, id in ipairs({ 'twitchInfo', 'youtubeInfo', 'playersOnline', 'manageAccountButton', 'manageClientsButton' }) do
            eq(get(id):isExplicitlyVisible(), false, id)
        end
        top.extendedView(false)
        bar:getParent():getLayout():update()
        for _, id in ipairs({ 'twitchInfo', 'youtubeInfo', 'playersOnline', 'manageAccountButton', 'manageClientsButton' }) do
            eq(get(id):isExplicitlyVisible(), true, id)
        end
        place(bar, 0, -2, 1024, 33, 'bar')
        place(get('manageAccountButton'), 733, 3, 108, 20, 'account')
    end)
end)
-- clientwindow.qml title. Only the handlers of the startup module run: firing g_game.onGameStart opens the whole game
step(function()
    test('window title: "KinetixOTC", with the character while in the game', function()
        local startup = modules.startup
        local setTitle, title = g_window.setTitle, nil
        local function handler(event)
            local list = g_game[event]
            for _, fn in ipairs(type(list) == 'table' and list or { list }) do
                if getfenv(fn) == startup or debug.getinfo(fn).source:find('startup', 1, true) then return fn end
            end
        end
        local getName = g_game.getCharacterName
        g_window.setTitle = function(value) title = value end
        g_game.getCharacterName = function() return 'Night Knight' end
        local ok, err = pcall(function()
            handler('onGameStart')()
            eq(title, 'KinetixOTC - Night Knight', 'in the game')
            handler('onGameEnd')()
            eq(title, 'KinetixOTC', 'back to the login')
        end)
        g_window.setTitle, g_game.getCharacterName = setTitle, getName
        assert(ok, err)
    end)
    modules.startup.updateWindowTitle('Jo\227o Teste')
end, 6000)
step(function() modules.startup.updateWindowTitle() end)
step(function()
    modules.client_options.setOption('soundMaster', master)
    modules.client_options.setOption('soundAnthem', anthem)
    modules.client_locales.setLocale(oldLocale)
    g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
    scheduleEvent(function() g_app.exit() end, 300)
end)

function init()
    local i = 0
    local function nextStep()
        i = i + 1
        local current = steps[i]
        if not current then return end
        local ok, err = pcall(current[1])
        if not ok then
            failed = failed + 1
            g_logger.info('LUATEST FAIL step ' .. i .. ' ' .. tostring(err))
        end
        scheduleEvent(nextStep, current[2])
    end
    scheduleEvent(nextStep, 3000)
end

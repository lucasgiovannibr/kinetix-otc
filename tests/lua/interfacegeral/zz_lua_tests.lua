-- General interface as the official 15.40: tooltips, menus, refusals of a click, chat messages, reports, waiting
-- windows of the connection and the box of a broken configuration file. Simulated session.
--   powershell -File tools\run_lua_tests.ps1 -Suite interfacegeral
-- The captures wtest_interfacegeral_*.png are checked by eye.

local passed, failed = 0, 0
local function report(name, ok, detail)
    if ok then passed = passed + 1; g_logger.info('LUATEST PASS ' .. name)
    else failed = failed + 1; g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(detail or '')) end
end
local function test(name, fn) report(name, pcall(fn)) end
local function eq(a, b, label)
    if a ~= b then error((label or 'value') .. ': expected ' .. tostring(b) .. ', got ' .. tostring(a), 2) end
end
local function has(text, part, label)
    if not tostring(text):find(part, 1, true) then
        error((label or 'text') .. ': "' .. part .. '" not in "' .. tostring(text) .. '"', 2)
    end
end

local RECORD = 'records/zz_interfacegeral.txt'
local steps, language, saved = {}, nil, {}
local function step(fn) steps[#steps + 1] = fn end
local function shot(name) step(function() g_app.doScreenshot('wtest_interfacegeral_' .. name .. '.png') end) end
local gi, text = modules.game_interface, modules.game_textmessage

local function menu()
    for _, w in ipairs(g_ui.getRootWidget():getChildren()) do
        if w:getClassName() == 'UIPopupMenu' then return w end
    end
end
local function option(name)
    for _, w in ipairs(menu() and menu():getChildren() or {}) do
        if w:getText() == name then return w end
    end
end
local function closeMenu() if menu() then menu():destroy() end end
local function window(id) return g_ui.getRootWidget():getChildById(id) end
local function box(title)
    for _, w in ipairs(g_ui.getRootWidget():getChildren()) do
        if w.title and w.title:getText() == title then return w end
    end
end
-- replaces functions while fn runs, and gives them back even when it fails
local function with(changes, fn)
    local old = {}
    for i, c in ipairs(changes) do old[i] = c[1][c[2]]; c[1][c[2]] = c[3] end
    local ok, err = pcall(fn)
    for i, c in ipairs(changes) do c[1][c[2]] = old[i] end
    if not ok then error(err, 0) end
end

local HERE = { x = 100, y = 100, z = 7 }
local function npc(x, y, z, hireling)
    local thing = Npc.create()
    thing.isNpc = function() return true end
    thing.getName = function() return 'Zz Npc' end
    thing.getPosition = function() return { x = x, y = y, z = z } end
    thing.getIcon = function() return hireling and NpcIconHireling or 0 end
    return thing
end

step(function()
    g_minimap.saveOtmm = function() end -- the explored minimap of the user stays as it is
    language = modules.client_locales.getCurrentLocale().name
    modules.client_locales.changeLocale('en')
    g_game.setClientVersion(g_game.getFixedClientVersion())
    if EnterGame and EnterGame.hide then EnterGame.hide() end
    local file = assert(io.open(RECORD, 'w'))
    file:write('< 100 000F\n< 200000 1D\n')
    file:close()
    g_game.playRecord('zz_interfacegeral.txt')
end)
step(function() end)
step(function()
    assert(g_game.isOnline(), 'not online')
    os.remove(RECORD)
    saved.position = LocalPlayer.getPosition
    LocalPlayer.getPosition = function() return HERE end
end)

step(function()
    local M = modules.game_mainpanel
    local shrink = g_settings.getBoolean('mainpanel_shrink_options')
    test('button of the shortcuts says what it does', function()
        local resizer = g_ui.getRootWidget():recursiveGetChildById('resizer')
        for _ = 1, 2 do
            M.changeOptionsSize()
            eq(resizer:getTooltip(), resizer:isOn() and 'Hide shortcuts' or 'Show shortcuts')
        end
    end)
    g_settings.set('mainpanel_shrink_options', shrink)
    test('logout asks as the official button', function()
        gi.tryLogout()
        local b = assert(box('Warning'), 'no box')
        eq(b.content:getText(), 'Are you sure you want to leave Tibia?')
    end)
end)
shot('sair')
step(function()
    test('logout: No keeps the character', function()
        for _, button in ipairs(box('Warning').holder:getChildren()) do
            if button:getText() == 'No' then signalcall(button.onClick, button); break end
        end
        eq(box('Warning'), nil); eq(g_game.isOnline(), true)
    end)
end)

step(function()
    local status, greeted = {}, 0
    test('talk: 3 fields on each axis and the same floor', function()
        with({ { text, 'displayStatusMessage', function(m) status[#status + 1] = m end },
            { g_game, 'npcGreet', function() greeted = greeted + 1 end } }, function()
            gi.greetNpc(npc(103, 97, 7)); eq(greeted, 1); eq(#status, 0)
            gi.greetNpc(npc(104, 100, 7)); gi.greetNpc(npc(100, 104, 7)); gi.greetNpc(npc(100, 100, 6))
            eq(greeted, 1, 'nothing sent'); eq(#status, 3); eq(status[1], 'You are too far away.')
        end)
    end)
    test('look at nothing', function()
        local shown, looked = {}, 0
        with({ { text, 'displayMessage', function(mode, m) shown[#shown + 1] = { mode, m } end },
            { g_game, 'look', function() looked = looked + 1 end },
            { g_keyboard, 'getModifiers', function() return KeyboardShiftModifier end } }, function()
            for _, classic in ipairs({ true, false }) do
                local before = modules.client_options.getOption('classicControl')
                modules.client_options.setOption('classicControl', classic)
                local ok, err = pcall(function()
                    gi.processMouseAction({ x = 1, y = 1 }, MouseLeftButton, { x = 105, y = 100, z = 7 })
                    gi.processMouseAction({ x = 1, y = 1 }, MouseLeftButton, nil) -- not a field of the map
                    gi.processMouseAction({ x = 1, y = 1 }, MouseLeftButton, HERE, npc(100, 100, 7))
                end)
                modules.client_options.setOption('classicControl', before)
                assert(ok, err)
            end
            eq(#shown, 2); eq(shown[1][1], MessageModes.Look); eq(shown[1][2], "You can't see anything."); eq(looked, 2)
        end)
    end)
    test('walk refusals: floor first, then 111 fields', function()
        local function why(x, y, z) return getAutoWalkRefusal(HERE, { x = x, y = y, z = z }) end
        eq(why(900, 100, 6), 'First go upstairs.'); eq(why(100, 100, 8), 'First go downstairs.')
        eq(why(211, 100, 7), 'Destination is out of range.'); eq(why(100, 211, 7), 'Destination is out of range.')
        eq(why(210, 210, 7), nil)
        local shown = {}
        with({ { text, 'displayFailureMessage', function(m) shown[#shown + 1] = m end } }, function()
            local player = g_game.getLocalPlayer()
            signalcall(player.onAutoWalkFail, player, 4, { x = 100, y = 100, z = 6 })
            signalcall(player.onAutoWalkFail, player, 4, { x = 120, y = 100, z = 7 })
            signalcall(player.onAutoWalkFail, player, 4)
        end)
        eq(table.concat(shown, '|'), 'First go upstairs.|There is no way.|There is no way.')
    end)
    test('the engine hands over the destination of a walk that failed', function()
        saved.shown = {}
        saved.failure = text.displayFailureMessage
        text.displayFailureMessage = function(m) saved.shown[#saved.shown + 1] = m end
        g_game.getLocalPlayer():autoWalk({ x = 101, y = 100, z = 8 })
    end)
end)
step(function() end)
step(function()
    test('the engine hands over the destination: message', function()
        eq(table.concat(saved.shown, '|'), 'First go downstairs.')
    end)
    text.displayFailureMessage = saved.failure
end)

step(function()
    test('hireling: Change Name/Sex (Store)', function()
        closeMenu(); gi.createThingMenu({ x = 300, y = 200 }, nil, nil, npc(101, 100, 7))
        eq(option('Change Name/Sex'), nil, 'plain NPC'); closeMenu()
        gi.createThingMenu({ x = 300, y = 200 }, nil, nil, npc(101, 100, 7, true))
        local entry = assert(option('Change Name/Sex'), 'no option')
        eq(entry:getChildByIndex(1):getText(), '(Store)')
        local link
        with({ { modules.game_store, 'openCategoryLink', function(v) link = v end } }, function()
            saved.hireling = entry.onClick
            entry.onClick(entry)
        end)
        eq(link, 7, 'Extra Services')
        gi.createThingMenu({ x = 300, y = 200 }, nil, nil, npc(101, 100, 7, true))
    end)
end)
shot('hireling')

step(function()
    while menu() do closeMenu() end
    local console = modules.game_console
    local lines = {}
    test('ignore and unignore say so in the Server Log', function()
        with({ { text, 'displayLocalMessage', function(m) lines[#lines + 1] = m end } }, function()
            console.addIgnoredPlayer('Zz Teste'); console.addIgnoredPlayer('Zz Teste')
            console.removeIgnoredPlayer('Zz Teste'); console.removeIgnoredPlayer('Zz Teste')
        end)
        eq(table.concat(lines, '|'), 'You are now ignoring player Zz Teste.|You are no longer ignoring player Zz Teste.')
    end)
    local tab = console.getTab('Server Log')
    test('Report Message only for what no player said', function()
        console.processMessageMenu({ x = 300, y = 200 }, MouseRightButton, 'Zz Player', 'Zz Player: hi', nil, tab)
        eq(option('Report Message'), nil, 'player'); closeMenu()
        console.processMessageMenu({ x = 300, y = 200 }, MouseRightButton, g_game.getCharacterName(), 'me: hi', nil, tab)
        eq(option('Report Message'), nil, 'own message'); closeMenu()
        console.processMessageMenu({ x = 300, y = 200 }, MouseRightButton, nil, 'You see nothnig.', nil, tab)
        assert(option('Report Message'), 'no option')
    end)
end)
shot('menu_chat')
step(function()
    test('Report Message: Typo with the speaker and the message', function()
        ProtocolGame.create():parseTestBuffer('\26\0') -- 0x1A: bug reports allowed
        local entry = option('Report Message'); entry.onClick(entry)
        local w = modules.game_bugreport.bugReportWindow
        eq(w:isVisible(), true)
        eq(w:getChildById('categories'):getChildById('rows'):getChildByIndex(2):isChecked(), true, 'Typo')
        w:recursiveGetChildById('comment'):getChildById('input'):setText('nothing')
    end)
end)
shot('report')
step(function()
    test('0xE6 carries both texts, and an own report empty ones', function()
        local sent = {}
        local B = modules.game_bugreport
        with({ { g_game, 'getProtocolGame', function()
            return { send = function(_, out) sent[#sent + 1] = out:getBuffer() end }
        end } }, function()
            B.doReport()
            B.showTypoReport('Zz Npc', 'Hallo'); B.bugReportWindow:recursiveGetChildById('comment'):getChildById('input'):setText('x')
            B.doReport()
        end)
        has(sent[1], '\1\7\0nothing\0\0\16\0You see nothnig.'); has(sent[2], '\1\1\0x\6\0Zz Npc\5\0Hallo')
        B.show()
        eq(B.bugReportWindow:getChildById('categories'):getChildById('rows'):getChildByIndex(1):isChecked(), true, 'Map again')
        B.bugReportWindow:hide()
    end)
end)

step(function()
    test('currency tooltips', function()
        eq(CurrencyDetails.MonsterBonusPoints[2], 'Charm Points\n\nEarned by unlocking entries in the Bestiary.')
        eq(CurrencyDetails.MinorCharmEchoes[2], 'Minor Charm Echoes\n\nEarned by unlocking or upgrading Major Charms and promoting your character.')
    end)
    test('why the daily token cannot be claimed', function()
        local T = modules.game_taskboard.TaskBoardController
        local old = T.rerollMode
        T.rerollMode = 1; eq(T:getClaimRefusal(true), 'Already claimed today.')
        T.rerollMode = 2; eq(T:getClaimRefusal(false), 'Limit reached.')
        T.rerollMode = 0; eq(T:getClaimRefusal(false), 'No reroll tokens.')
        T.rerollMode = nil
        eq(T:getClaimRefusal(true), 'Limit reached.'); eq(T:getClaimRefusal(false), 'Already claimed today.')
        T.rerollMode = old
    end)
    test('broken image file: once a session', function()
        local lines = {}
        with({ { modules.game_console, 'addText', function(m) lines[#lines + 1] = m end } }, function()
            signalcall(g_game.onImageFileError); signalcall(g_game.onImageFileError)
        end)
        eq(#lines, 1); has(lines[1], 'Could not load an image file.')
    end)
    test('configuration file that cannot be read', function()
        g_resources.writeFileContents('/zz_broken.otml', 'a: 1\n      b: 2\n   c\n\t- x: [')
        local ok = g_configs.load('/zz_broken.otml')
        g_resources.deleteFile('/zz_broken.otml')
        eq(ok, nil, 'the engine refuses it')
    end)
end)

step(function()
    test('silent server: wait window', function()
        signalcall(g_game.onConnectionFailing, true)
        local w = assert(window('notRespondingWindow'), 'no window')
        eq(w:getText(), 'Warning'); eq(w:getChildById('infoLabel'):getText(), 'Connection lost. Please wait.')
        has(w:getChildById('timeLabel'):getText(), 'Waiting another '); has(w:getChildById('timeLabel'):getText(), ' before closing.')
    end)
end)
shot('sem_resposta')
step(function()
    test('silent server: it answers again', function()
        signalcall(g_game.onConnectionFailing, false); eq(window('notRespondingWindow'), nil)
    end)
    test('silent server: Abort closes the connection', function()
        local closed = 0
        signalcall(g_game.onConnectionFailing, true)
        with({ { g_game, 'forceLogout', function() closed = closed + 1 end } }, function()
            local button = window('notRespondingWindow'):getChildById('buttonAbort')
            button.onClick(button)
        end)
        eq(closed, 1); eq(window('notRespondingWindow'), nil)
    end)
end)

-- a login that never reaches the server
step(function()
    LocalPlayer.getPosition = saved.position
    g_game.forceLogout()
end)
step(function() end)
step(function()
    saved.login, saved.delays, saved.schedule = g_game.loginWorld, {}, scheduleEvent
    saved.logins = 0
    g_game.loginWorld = function() saved.logins = saved.logins + 1 end
    G.characters = { { name = 'Zz Um', worldName = 'Zz', worldIp = '127.0.0.1', worldPort = 1, level = 1 } }
    CharacterList.create(G.characters, { status = 0, subStatus = 0, premDays = 0 })
    CharacterList.show(); CharacterList.doLogin()
    signalcall(g_game.onConnectionError, 'Connection refused', 111)
    test('failed login: first attempt', function()
        local w = assert(window('waitingWindow'), 'no window')
        eq(w:getText(), 'Please wait')
        eq(w:getChildById('infoLabel'):getText(), 'Failed to establish connection to the game server.\nFailed attempts so far: 1')
        eq(w:getChildById('timeLabel'):getText(), 'Trying to reconnect in 1 second.')
        eq(box('Connection failed'), nil)
    end)
end)
shot('tentativa')
step(function() end)
step(function() end)
step(function()
    test('failed login: tries again by itself, 9 in all', function()
        eq(saved.logins, 2, 'second attempt after 1 s')
        eq(window('waitingWindow'), nil)
        local seconds = {}
        for _ = 2, 8 do
            signalcall(g_game.onConnectionError, 'Connection refused', 111)
            local w = assert(window('waitingWindow'), 'no window')
            seconds[#seconds + 1] = w:getChildById('timeLabel'):getText():match('%d+')
            w:destroy()
        end
        eq(table.concat(seconds, ','), '1,1,2,4,5,5,5')
        signalcall(g_game.onConnectionError, 'Connection refused', 111)
        assert(box('Connection failed'), 'no error box')
    end)
end)
shot('falhou')
step(function()
    local b = box('Connection failed')
    if b then b:destroy() end
    CharacterList.cancelWait(); CharacterList.hide(false)
    g_game.loginWorld = saved.login
end)

step(function()
    modules.client_locales.changeLocale(language)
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
            scheduleEvent(nextStep, 350)
        end
    end
    scheduleEvent(nextStep, 3000)
end

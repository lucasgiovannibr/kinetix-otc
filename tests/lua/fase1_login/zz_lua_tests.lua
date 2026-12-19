-- Phase 1 web login offline tests (client_entergame + init.lua):
--   * Servers_init has a single entry, the local web login (no "ip.net" with the binary login on 7171);
--   * EnterGame.doLogin always goes to the web login, whatever the port field holds (never ProtocolLogin);
--   * EnterGame.tryHttpLogin keeps the LoginHttp object in G.loginHttp until the answer and never asks
--     plain HTTP for an https:// address (15.40 logs in over HTTPS only).
--   powershell -File tools\run_lua_tests.ps1 -Suite fase1_login
-- LoginHttp.create, ProtocolLogin.create and the assets/things checks are replaced by fakes: nothing is sent.
-- The C++ side (shared_ptr held by the tasks, errorCode read without exceptions, no HTTP fallback, certificate
-- check) is checked by compiling and logging in on the local site. Not covered offline: the C++ part of 01-27
-- (readErrorCode and the try/catch; the 01-27 test below only checks the Lua text, which already existed) and the
-- end of the plain HTTP fallback of 01-4 (the Lua side already sent https as HTTPS before phase 1).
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

local LOCAL_LOGIN = 'http://127.0.0.1:8000/api/login'

-- replaces fields of tables and gives back a function that puts the originals back
local function patch(list)
    local saved = {}
    for index, item in ipairs(list) do
        local target, key, value = item[1], item[2], item[3]
        saved[index] = { target, key, target[key] }
        target[key] = value
    end
    return function()
        for index = #saved, 1, -1 do
            local item = saved[index]
            item[1][item[2]] = item[3]
        end
    end
end

-- top-level widgets created while fn runs (message boxes) are destroyed afterwards
local function withoutNewBoxes(fn)
    -- by id: each getChildren() gives new userdata for the same widgets, so they cannot be table keys
    local before = {}
    for _, child in ipairs(rootWidget:getChildren()) do
        before[child:getId()] = true
    end
    local ok, err = pcall(fn)
    for _, child in ipairs(rootWidget:getChildren()) do
        if not before[child:getId()] and not child:isDestroyed() then
            child:destroy()
        end
    end
    assert(ok, err)
end

local function window()
    local w = rootWidget:recursiveGetChildById('enterGame')
    assert(w, 'entergame window not found')
    return w
end

local function setFields(host, port, httpBox)
    local w = window()
    w:recursiveGetChildById('serverHostTextEdit'):setText(host)
    w:recursiveGetChildById('serverPortTextEdit'):setText(port)
    w:recursiveGetChildById('httpLoginBox'):setChecked(httpBox)
    w:recursiveGetChildById('accountNameTextEdit'):setText('tester@example.com')
    w:recursiveGetChildById('accountPasswordTextEdit'):setText('not-a-real-password')
end

-- runs EnterGame.doLogin with the window fields; returns the tryHttpLogin calls and the ProtocolLogin.create calls
local function doLogin(host, port, httpBox)
    local httpCalls, binaryCalls = {}, {}
    local restore = patch({
        { EnterGame, 'tryHttpLogin', function(version, httpLogin) httpCalls[#httpCalls + 1] = { version, httpLogin } end },
        -- Phase 5 (01-16): protocollogin.lua went to the backup and ProtocolLogin no longer exists; a fake global
        -- still records any call the login would make to it
        { _G, 'ProtocolLogin', { create = function(self) binaryCalls[#binaryCalls + 1] = true; return self end } },
        { g_game, 'isOnline', function() return false end },
    })
    local assets = modules.client_assets
    local restoreAssets = assets and assets.isClientVersionInstalled and
        patch({ { assets, 'isClientVersionInstalled', function() return true end } })
    local ok, err = pcall(function()
        setFields(host, port, httpBox)
        EnterGame.doLogin()
    end)
    if restoreAssets then restoreAssets() end
    restore()
    assert(ok, err)
    return httpCalls, binaryCalls
end

-- runs EnterGame.tryHttpLogin with a fake LoginHttp; returns the fake (args of httpLogin in fake.args)
local function tryHttpLogin(host, port, httpLogin)
    local fake = { args = nil }
    function fake:httpLogin(...)
        self.args = { ... }
    end
    local restore = patch({
        { LoginHttp, 'create', function() return fake end },
        { modules.game_things, 'isLoaded', function() return true end },
    })
    local ok, err = pcall(function()
        G.host, G.port = host, port
        G.account, G.password, G.authenticatorToken = 'tester@example.com', 'not-a-real-password', nil
        EnterGame.tryHttpLogin(g_game.getFixedClientVersion(), httpLogin)
    end)
    restore()
    assert(ok, err)
    assert(fake.args, 'LoginHttp:httpLogin was not called')
    return fake
end

-- fields of LoginHttp:httpLogin: host, path, port, email, password, request id, plain HTTP, extra fields (JSON of
-- EnterGame.buildLoginFields since Phase 3 part 2, 01-5: official keys of the request; no token without one)
local function argsAre(fake, host, path, port, httpLogin)
    eq(fake.args[1], host, 'host')
    eq(fake.args[2], path, 'path')
    eq(fake.args[3], port, 'port')
    eq(fake.args[6], G.requestId, 'request id')
    eq(fake.args[7], httpLogin, 'plain HTTP')
    local fields = fake.args[8]
    eq(type(fields), 'string', 'extra fields')
    assert(fields:find('"clientversion":"15.40"', 1, true), 'clientversion in ' .. fields)
    assert(fields:find('"clienttype":"Client"', 1, true), 'clienttype in ' .. fields)
    assert(not fields:find('"token"', 1, true), 'no token key without a token: ' .. fields)
end

local function run(finish)
    local savedHost, savedPort = g_settings.get('host'), g_settings.get('port')

    -- N-1: init.lua
    test('N-1 Servers_init has a single entry: the local web login', function()
        assert(type(Servers_init) == 'table', 'Servers_init missing')
        eq(table.size(Servers_init), 1, 'entries')
        local server = Servers_init[LOCAL_LOGIN]
        assert(server, 'no entry ' .. LOCAL_LOGIN)
        eq(server.httpLogin, true, 'httpLogin')
        eq(Servers_init['ip.net'], nil, 'ip.net entry')
        for host in pairs(Servers_init) do
            assert(host:find('^https?://'), 'entry without a web address: ' .. host)
        end
    end)

    test('N-1 setUniqueServer: the window opens on the single server, without the server fields', function()
        local w = window()
        eq(w:recursiveGetChildById('serverHostTextEdit'):getText(), LOCAL_LOGIN, 'host field')
        eq(w:recursiveGetChildById('serverOptions'):isExplicitlyVisible(), false, 'server options visible')
        eq(w:recursiveGetChildById('httpLoginBox'):isChecked(), true, 'HTTP box')
    end)

    -- N-1: doLogin never takes the binary login
    for _, case in ipairs({
        { 'port 7171', LOCAL_LOGIN, '7171', true },
        { 'port 7175 of init.lua', LOCAL_LOGIN, '7175', true },
        { 'empty port', LOCAL_LOGIN, '', false },
        { 'host without scheme on port 7171', '127.0.0.1', '7171', false },
    }) do
        test('N-1 doLogin with ' .. case[1] .. ' goes to the web login, never ProtocolLogin', function()
            local httpCalls, binaryCalls = doLogin(case[2], case[3], case[4])
            eq(#binaryCalls, 0, 'ProtocolLogin.create calls')
            eq(#httpCalls, 1, 'tryHttpLogin calls')
            eq(httpCalls[1][1], g_game.getFixedClientVersion(), 'client version')
            eq(httpCalls[1][2], case[4], 'HTTP box passed on')
        end)
    end

    -- 01-1: the object stays referenced until the answer
    test('01-1 tryHttpLogin keeps the LoginHttp object in G.loginHttp', function()
        withoutNewBoxes(function()
            local fake = tryHttpLogin(LOCAL_LOGIN, 7175, true)
            eq(G.loginHttp, fake, 'G.loginHttp')
            argsAre(fake, '127.0.0.1', '/api/login', 8000, true)
            EnterGame.loginFailed(G.requestId, 'Account name or password is not correct.', 3)
        end)
    end)

    test('01-1 the late answer of a cancelled request keeps G.loginHttp; the own answer releases it', function()
        withoutNewBoxes(function()
            tryHttpLogin(LOCAL_LOGIN, 7175, true)
            local firstId = G.requestId
            G.requestId = 0 -- Cancel, as the loading box does
            local fake = tryHttpLogin(LOCAL_LOGIN, 7175, true)
            assert(G.requestId ~= firstId, 'the retry reused the id ' .. tostring(firstId))
            EnterGame.loginFailed(firstId, 'late answer', 3)
            eq(G.loginHttp, fake, 'G.loginHttp after the late answer of the first request')
            EnterGame.loginFailed(G.requestId, 'Account name or password is not correct.', 3)
            eq(G.loginHttp, nil, 'G.loginHttp after the own answer')
        end)
    end)

    -- 01-4: the address scheme decides; https never turns into plain HTTP
    test('01-4 https:// address asks HTTPS even with the HTTP box on', function()
        withoutNewBoxes(function()
            local fake = tryHttpLogin('https://login.example.com/login.php', nil, true)
            argsAre(fake, 'login.example.com', '/login.php', 443, false)
            EnterGame.loginFailed(G.requestId, 'x', 3)
        end)
    end)

    test('01-4 http:// address asks plain HTTP even with the HTTP box off (local Canary site)', function()
        withoutNewBoxes(function()
            local fake = tryHttpLogin(LOCAL_LOGIN, 7175, false)
            argsAre(fake, '127.0.0.1', '/api/login', 8000, true)
            EnterGame.loginFailed(G.requestId, 'x', 3)
        end)
    end)

    test('01-4 address without scheme follows the HTTP box', function()
        withoutNewBoxes(function()
            local fake = tryHttpLogin('127.0.0.1', 8000, false)
            argsAre(fake, '127.0.0.1', '/', 8000, false)
            EnterGame.loginFailed(G.requestId, 'x', 3)
            fake = tryHttpLogin('127.0.0.1', 8000, true)
            argsAre(fake, '127.0.0.1', '/', 8000, true)
            EnterGame.loginFailed(G.requestId, 'x', 3)
        end)
    end)

    -- 01-27: what the C++ sends when the answer is not valid (status -1) shows the official text
    test('01-27 (Lua only) an invalid answer shows the official login failed text', function()
        withoutNewBoxes(function()
            tryHttpLogin(LOCAL_LOGIN, 7175, true)
            local shown
            local restore = patch({ { _G, 'displayErrorBox', function(title, text)
                shown = text
                return g_ui.createWidget('UIWidget', rootWidget)
            end } })
            local ok, err = pcall(EnterGame.loginFailed, G.requestId,
                'Invalid response received from server (expected JSON).', -1)
            restore()
            assert(ok, err)
            eq(shown, tr('Login failed. Tibia might currently be down for maintenance. Please try again later.'), 'text')
        end)
    end)

    g_settings.set('host', savedHost)
    g_settings.set('port', savedPort)
    G.loginHttp = nil
    G.requestId = 0
    finish()
end

function init()
    scheduleEvent(function()
        local ok, err = pcall(run, function()
            g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
            scheduleEvent(function() g_app.exit() end, 300)
        end)
        if not ok then
            failed = failed + 1
            g_logger.info('LUATEST FAIL setup ' .. tostring(err))
            g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
            scheduleEvent(function() g_app.exit() end, 300)
        end
    end, 3000)
end

-- Store button deeplink offline tests: 0xA8 goes through the C++ reader with the byte layout of the official 15.40
-- client (u8 type, its data, u8, u8) and a 0x19 after it catches a byte read too many or too few.
--   powershell -File tools\run_lua_tests.ps1 -Suite storedeeplink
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

local function b8(v) return string.char(v % 256) end
local function b16(v) return b8(v) .. b8(math.floor(v / 256)) end
local function b32(v) return b16(v % 65536) .. b16(math.floor(v / 65536)) end
local function bstr(s) return b16(#s) .. s end

-- parses the bytes and returns the 0xA8 and 0x19 events, in order, as { name, args... }
local function parse(bytes)
    local events = {}
    local handlers = {}
    for _, name in ipairs({ 'onStoreDeepLink', 'onStoreButtonIndicators' }) do
        handlers[name] = function(...) events[#events + 1] = { name, ... } end
    end
    connect(g_game, handlers)
    local ok, err = pcall(function() ProtocolGame.create():parseTestBuffer(bytes) end)
    disconnect(g_game, handlers)
    assert(ok, err)
    return events
end

-- 0x19 with sale on and new off: it only parses right when the 0xA8 before it consumed exactly its bytes
local tail = b8(0x19) .. b8(1) .. b8(0)
local function checkTail(event)
    assert(event, 'the packet after 0xA8 was not parsed')
    eq(event[1], 'onStoreButtonIndicators', 'tail event')
    eq(event[2], true, 'tail sale')
    eq(event[3], false, 'tail new')
end

-- fields of g_game.onStoreDeepLink: action type, number, text, subtext, sort order, service type
local function deepLinkIs(event, expected)
    assert(event, 'no onStoreDeepLink')
    eq(event[1], 'onStoreDeepLink', 'event')
    for index, value in ipairs(expected) do
        eq(event[index + 1], value, 'field ' .. index)
    end
end

local function run(finish)
    g_game.setClientVersion(g_game.getFixedClientVersion())
    g_game.setProtocolVersion(1540)

    local cases = {
        { 'type 0 (home) reads only the two trailing u8', b8(0) .. b8(3) .. b8(1), { 0, 0, '', '', 3, 1 } },
        { 'type 1 (premium boost) reads a u8', b8(1) .. b8(7) .. b8(0) .. b8(1), { 1, 7, '', '', 0, 1 } },
        { 'type 2 (category) reads two strings', b8(2) .. bstr('Mounts') .. bstr('Rideable') .. b8(2) .. b8(0),
          { 2, 0, 'Mounts', 'Rideable', 2, 0 } },
        { 'type 2 with empty strings', b8(2) .. bstr('') .. bstr('') .. b8(0) .. b8(1), { 2, 0, '', '', 0, 1 } },
        { 'type 3 (useful things) reads a u8', b8(3) .. b8(255) .. b8(1) .. b8(1), { 3, 255, '', '', 1, 1 } },
        { 'type 4 (offer) reads a u32', b8(4) .. b32(3000000001) .. b8(0) .. b8(1), { 4, 3000000001, '', '', 0, 1 } },
        { 'type 5 (search) reads a string', b8(5) .. bstr('demon') .. b8(1) .. b8(0), { 5, 0, 'demon', '', 1, 0 } },
        { 'unknown type 9 reads only the two trailing u8', b8(9) .. b8(4) .. b8(5), { 9, 0, '', '', 4, 5 } },
    }
    for _, case in ipairs(cases) do
        test('C++ 0xA8 ' .. case[1], function()
            local events = parse(b8(0xA8) .. case[2] .. tail)
            eq(#events, 2, 'events')
            deepLinkIs(events[1], case[3])
            checkTail(events[2])
        end)
    end

    test('C++ 0xA8 twice in a row keeps the second one aligned', function()
        local events = parse(b8(0xA8) .. b8(4) .. b32(42) .. b8(0) .. b8(1) ..
            b8(0xA8) .. b8(2) .. bstr('Boosts') .. bstr('') .. b8(1) .. b8(0) .. tail)
        eq(#events, 3, 'events')
        deepLinkIs(events[1], { 4, 42, '', '', 0, 1 })
        deepLinkIs(events[2], { 2, 0, 'Boosts', '', 1, 0 })
        checkTail(events[3])
    end)

    -- the Store button (modules.game_store.toggle) opens the page of the last 0xA8; the requests are recorded, not sent
    local store = modules.game_store
    assert(store and store.controllerShop and store.controllerShop.ui, 'game_store not loaded')
    local names = { 'openStore', 'sendRequestStoreHome', 'sendRequestStorePremiumBoost', 'requestStoreOffers',
        'sendRequestUsefulThings', 'sendRequestStoreOfferById', 'sendRequestStoreSearch' }
    local function click(bytes)
        if bytes then
            ProtocolGame.create():parseTestBuffer(bytes)
        end
        local calls, real = {}, {}
        for _, name in ipairs(names) do
            real[name] = g_game[name]
            g_game[name] = function(...) calls[#calls + 1] = { name, ... } end
        end
        local ok, err = pcall(store.toggle)
        local visible = store.controllerShop.ui:isVisible()
        pcall(store.hide)
        for _, name in ipairs(names) do
            g_game[name] = real[name]
        end
        assert(ok, err)
        assert(visible, 'the Store did not open')
        return calls
    end
    -- the request after openStore, as { name, args... }
    local function requestIs(calls, expected)
        eq(calls[1] and calls[1][1], 'openStore', 'first call')
        eq(#calls, expected and 2 or 1, 'calls')
        if expected then
            for index, value in ipairs(expected) do
                eq(calls[2][index], value, 'request field ' .. index)
            end
        end
    end
    local function link(body) return b8(0xA8) .. body end

    test('Store button: without 0xA8 it opens the Home (no request)', function()
        store.controllerShop:onGameEnd()
        requestIs(click(nil), nil)
    end)
    test('Store button: type 1 asks the Premium Boost', function()
        requestIs(click(link(b8(1) .. b8(1) .. b8(0) .. b8(1))), { 'sendRequestStorePremiumBoost' })
    end)
    test('Store button: type 2 asks the category, subcategory, sort and service', function()
        requestIs(click(link(b8(2) .. bstr('Mounts') .. bstr('Rideable') .. b8(2) .. b8(0))),
            { 'requestStoreOffers', 'Mounts', 'Rideable', 2, 0 })
    end)
    test('Store button: type 3 asks the Useful Things with its u8', function()
        requestIs(click(link(b8(3) .. b8(4) .. b8(0) .. b8(1))), { 'sendRequestUsefulThings', 4 })
    end)
    test('Store button: type 4 asks the offer by id', function()
        requestIs(click(link(b8(4) .. b32(123456) .. b8(1) .. b8(1))), { 'sendRequestStoreOfferById', 123456, 1, 1 })
    end)
    test('Store button: type 5 asks the search', function()
        requestIs(click(link(b8(5) .. bstr('demon') .. b8(0) .. b8(1))), { 'sendRequestStoreSearch', 'demon', 0, 1 })
    end)
    test('Store button: the target stays for the next click', function()
        requestIs(click(nil), { 'sendRequestStoreSearch', 'demon', 0, 1 })
    end)
    test('Store button: type 0 goes back to the Home', function()
        requestIs(click(link(b8(0) .. b8(0) .. b8(1))), nil)
    end)
    test('Store button: the end of the game forgets the target', function()
        click(link(b8(4) .. b32(9) .. b8(0) .. b8(1)))
        store.controllerShop:onGameEnd()
        requestIs(click(nil), nil)
    end)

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

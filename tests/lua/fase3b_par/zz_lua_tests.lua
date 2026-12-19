-- Phase 3 part 2 offline tests, audit 2026-12-17, group "par_protocolo" (client protocolgame and Canary together).
-- Readers (server -> client) go through ProtocolGame:parseTestBuffer with the bytes exactly as the changed Canary
-- writes them (each test names the Canary function and line, D:/OT SERVER/meu-server/canary/canary-main) or, where
-- the Canary writer belongs to another group (0xE1, data/libs/gamestore/senders.lua), as the official 15.40 .txt
-- (pacotes 1540) lays it out. Every packet is followed by a 0xEF world time "sentinel": when the reader takes the
-- right number of bytes the sentinel arrives with its values.
-- Writers (client -> server) are captured with setTestCapture/takeTestSent and compared byte by byte.
--   powershell -File tools\run_lua_tests.ps1 -Suite fase3b_par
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
local function bs32(v) return b32(v < 0 and v + 4294967296 or v) end
local function bstr(s) return b16(#s) .. s end

-- 0xEF world time: u8 hour, u8 minute
local function sentinel(hour, minute) return b8(0xEF) .. b8(hour) .. b8(minute) end

local function newProtocol()
    local protocol = ProtocolGame.create()
    protocol.onOpcode = function() return false end
    return protocol
end

-- parses the bytes and returns the calls of the g_game events named, plus "sentinel" (calls of onChangeWorldTime)
local function parse(bytes, names, protocol)
    local calls = { sentinel = {} }
    local handlers = {
        onChangeWorldTime = function(hour, minute) table.insert(calls.sentinel, { hour, minute }) end
    }
    for _, name in ipairs(names or {}) do
        calls[name] = {}
        handlers[name] = function(...)
            table.insert(calls[name], { n = select('#', ...), ... })
        end
    end
    connect(g_game, handlers, true)
    local ok, err = pcall(function() (protocol or newProtocol()):parseTestBuffer(bytes) end)
    disconnect(g_game, handlers)
    assert(ok, err)
    return calls
end

local function sentinelArrived(calls, hour, minute)
    eq(#calls.sentinel, 1, 'sentinel count (message out of step)')
    eq(calls.sentinel[1][1], hour, 'sentinel hour')
    eq(calls.sentinel[1][2], minute, 'sentinel minute')
end

--------------------------------------------------------------------------- 01-7: OS and the OTClient hello

local function testHello()
    test('01-7: the 0x0A OS is the official value (5 Windows/Linux, 6 Mac), no more 10/11/12', function()
        g_game.setCustomOs(OsTypes.None)
        local os = g_game.getOs()
        assert(os == 5 or os == 6, 'os ' .. tostring(os))
        eq(OsTypes.Windows, 5, 'OsTypes.Windows')
        eq(OsTypes.Linux, 4, 'OsTypes.Linux')
        eq(OsTypes.Mac, 6, 'OsTypes.Mac')
        eq(OsTypes.OtclientWindows, nil, 'OtclientWindows removed')
    end)

    test('01-7: setCustomOs(None) no longer turns into 65535', function()
        g_game.setCustomOs(OsTypes.Windows)
        eq(g_game.getOs(), 5, 'custom Windows')
        g_game.setCustomOs(OsTypes.None)
        assert(g_game.getOs() ~= 65535, 'os 65535')
    end)

    -- 0x17 (official 15.40, FUN_14065f3e0): u32 id, u16 beat, 3 doubles, bool, bool, string, u16, u8.
    -- After it the client sends 0x32 u8 0 string16 "OTCR" once; the Canary parseExtendedOpcode
    -- (protocolgame.cpp:11124) answers with 0x43 and 0x32 opcode 0 (sendExtendedOpcodeEnable, protocolgame.cpp:12944).
    local function dbl() return b8(3) .. b32(2147483647) end
    local loginSuccess = b8(0x17) .. b32(0x10000099) .. b16(50) .. dbl() .. dbl() .. dbl() .. b8(0) .. b8(0) ..
        bstr('http://127.0.0.1:8000/images/store/') .. b16(25) .. b8(0)

    test('01-7: after the 0x17 the client sends 0x32 opcode 0 "OTCR" once', function()
        local protocol = newProtocol()
        protocol:setTestCapture(true)
        local calls = parse(loginSuccess .. sentinel(7, 30), {}, protocol)
        sentinelArrived(calls, 7, 30)
        eq(protocol:takeTestSent(), b8(0x32) .. b8(0) .. bstr('OTCR'), 'hello')
        parse(loginSuccess, {}, protocol)
        eq(protocol:takeTestSent(), '', 'second 0x17 sends nothing')
        protocol:setTestCapture(false)
    end)

    -- the 0x0F (game start) comes before the 0x32 opcode 0 that enables the extended opcodes: what a module sends in
    -- onGameStart (the locale of client_locales) waits in a queue and goes when the enable arrives
    test('01-7: extended opcodes sent before the 0x32 opcode 0 are queued and sent after it', function()
        local protocol = newProtocol()
        protocol:setTestCapture(true)
        protocol:sendExtendedOpcode(1, 'pt')
        eq(protocol:takeTestSent(), '', 'nothing before the enable')
        parse(b8(0x32) .. b8(0) .. bstr('') .. sentinel(7, 31), {}, protocol)
        eq(protocol:takeTestSent(), b8(0x32) .. b8(1) .. bstr('pt'), 'queued opcode after the enable')
        protocol:sendExtendedOpcode(1, 'en')
        eq(protocol:takeTestSent(), b8(0x32) .. b8(1) .. bstr('en'), 'sent at once after the enable')
        protocol:setTestCapture(false)
    end)

    test('01-7: OTCR features stay off until the 0x43 (official reading before it)', function()
        for _, feature in ipairs({ GameItemShader, GameCreatureShader, GameCreatureAttachedEffect, GameWingsAurasEffectsShader, GameCreaturePaperdoll }) do
            if feature then
                eq(g_game.getFeature(feature), false, 'feature ' .. tostring(feature))
            end
        end
    end)
end

--------------------------------------------------------------------------- 07-6: 0xE1

local function testRequestPurchaseData()
    -- official 0xE1 (servidor_para_cliente/store/0xE1_REQUESTPURCHASEDATA.txt, client.exe 14066f4e0); the Canary
    -- writer is data/libs/gamestore/senders.lua (group store), which writes this layout
    test('07-6: 0xE1 type 2 (world transfer) read to the end', function()
        local bytes = b8(0xE1) .. b32(77) .. b8(1) .. b8(2) ..
            b8(1) .. b8(2) ..
            bstr('Antica') .. b8(1) .. b8(0) .. b8(2) ..
            bstr('Secura') .. b8(0) .. b8(1) .. b8(0) ..
            b8(1) .. b8(0) .. b8(1) .. b8(1) .. b8(0) ..
            sentinel(1, 2)
        local calls = parse(bytes, { 'onRequestPurchaseData' })
        sentinelArrived(calls, 1, 2)
        local c = calls.onRequestPurchaseData[1]
        assert(c, 'no onRequestPurchaseData')
        eq(c[1], 77, 'offer id'); eq(c[2], true, 'flag'); eq(c[3], 2, 'type')
        local d = c[4]
        eq(d.express, true, 'express')
        eq(#d.worlds, 2, 'worlds')
        eq(d.worlds[1].name, 'Antica', 'world 1'); eq(d.worlds[1].premiumOnly, true, 'premium 1')
        eq(d.worlds[1].locked, false, 'locked 1'); eq(d.worlds[1].pvpType, 2, 'pvp 1')
        eq(d.worlds[2].name, 'Secura', 'world 2'); eq(d.worlds[2].locked, true, 'locked 2')
        eq(#d.conditions, 5, 'conditions')
        eq(d.conditions[1], true, 'c1'); eq(d.conditions[2], false, 'c2'); eq(d.conditions[5], false, 'c5')
    end)

    test('07-6: 0xE1 type 4 (main character change) read to the end', function()
        local bytes = b8(0xE1) .. b32(78) .. b8(0) .. b8(4) ..
            b8(2) ..
            bstr('Knight One') .. bstr('Antica') .. bstr('Elite Knight') .. b16(312) ..
            bstr('Druid Two') .. bstr('Secura') .. bstr('Druid') .. b16(8) ..
            sentinel(3, 4)
        local calls = parse(bytes, { 'onRequestPurchaseData' })
        sentinelArrived(calls, 3, 4)
        local d = calls.onRequestPurchaseData[1][4]
        eq(calls.onRequestPurchaseData[1][2], false, 'flag')
        eq(#d.characters, 2, 'characters')
        eq(d.characters[1].name, 'Knight One', 'name'); eq(d.characters[1].world, 'Antica', 'world')
        eq(d.characters[1].vocation, 'Elite Knight', 'vocation'); eq(d.characters[1].level, 312, 'level')
        eq(d.characters[2].level, 8, 'level 2')
    end)

    test('07-6: 0xE1 type 6 (string) and a type without data', function()
        local calls = parse(b8(0xE1) .. b32(79) .. b8(0) .. b8(6) .. bstr('Hireling Bob') .. sentinel(5, 6), { 'onRequestPurchaseData' })
        sentinelArrived(calls, 5, 6)
        eq(calls.onRequestPurchaseData[1][4].text, 'Hireling Bob', 'text')

        calls = parse(b8(0xE1) .. b32(80) .. b8(0) .. b8(1) .. sentinel(7, 8), { 'onRequestPurchaseData' })
        sentinelArrived(calls, 7, 8)
        eq(calls.onRequestPurchaseData[1][3], 1, 'type 1')
        eq(next(calls.onRequestPurchaseData[1][4]), nil, 'empty data')
    end)
end

--------------------------------------------------------------------------- 05-5: 0xAE

local function testGuildMessage()
    -- Canary ProtocolGame::sendEditGuildMessage (protocolgame.cpp:3518): 0xAE string16
    test('05-5: 0xAE reaches g_game.onEditGuildMessage (text and empty)', function()
        local calls = parse(b8(0xAE) .. bstr('Hunt at 20:00') .. sentinel(9, 10), { 'onEditGuildMessage' })
        sentinelArrived(calls, 9, 10)
        eq(calls.onEditGuildMessage[1][1], 'Hunt at 20:00', 'text')

        calls = parse(b8(0xAE) .. bstr('') .. sentinel(11, 12), { 'onEditGuildMessage' })
        sentinelArrived(calls, 11, 12)
        eq(calls.onEditGuildMessage[1][1], '', 'empty text')
    end)
end

--------------------------------------------------------------------------- 14-15: 0x75

local function testGameEvents()
    -- Canary ProtocolGame::sendGameEvent (protocolgame.cpp:12303), one case per type
    local cases = {
        { 'title (3)', b8(3) .. bstr('Big Spender'), { 3, 'Big Spender' } },
        { 'bosstiary (7)', b8(7) .. b16(1234) .. b8(2), { 7, 1234, 2 } },
        { 'quest (8)', b8(8) .. bstr('The Paradox Tower') .. b8(1), { 8, 'The Paradox Tower', 1 } },
        { 'cosmetic (9)', b8(9) .. b16(1107) .. bstr('Citizen') .. b8(1), { 9, 1107, 'Citizen', 1 } },
        { 'proficiency (10)', b8(10) .. b16(3279) .. bstr('War Hammer'), { 10, 3279, 'War Hammer' } },
        { 'bounty (11)', b8(11) .. b16(5), { 11, 5 } },
        { 'weekly (12)', b8(12) .. b16(21), { 12, 21 } },
        { 'spell (13)', b8(13) .. bs32(170), { 13, 170 } },
        { 'leader monster (14)', b8(14) .. b16(21) .. bs32(15), { 14, 21, 15 } },
        { 'subarea (15)', b8(15) .. b16(300), { 15, 300 } },
        { 'area (16)', b8(16) .. b16(301), { 16, 301 } },
    }
    for i, case in ipairs(cases) do
        test('14-15: 0x75 ' .. case[1] .. ' read as the Canary writes it', function()
            local calls = parse(b8(0x75) .. case[2] .. sentinel(i, i + 1), { 'onClientEvent' })
            sentinelArrived(calls, i, i + 1)
            local c = calls.onClientEvent[1]
            assert(c, 'no onClientEvent')
            for k, v in ipairs(case[3]) do
                eq(c[k], v, 'arg ' .. k)
            end
        end)
    end
end

--------------------------------------------------------------------------- 07-10: opcode names

local function testOpcodeNames()
    test('07-10: 0xE8/0xE9 names; 0xCA/0xCE official names; no debug report', function()
        eq(ClientOpcodes.ClientGetOfferDescription, 232, '0xE8')
        eq(ClientOpcodes.ClientStoreEvent, 233, '0xE9')
        eq(ClientOpcodes.ClientExivaRestrictions, 202, '0xCA')
        eq(ClientOpcodes.ClientInspectPlayer, 206, '0xCE')
        eq(ClientOpcodes.ClientDebugReport, nil, 'ClientDebugReport removed')
        eq(ClientOpcodes.ClientRefreshContainer, nil, 'ClientRefreshContainer removed')
        eq(ClientOpcodes.ClientInspectionCharacter, nil, 'ClientInspectionCharacter removed')
        eq(g_game.debugReport, nil, 'g_game.debugReport')
    end)
end

local function run()
    g_game.setClientVersion(g_game.getFixedClientVersion())
    g_game.setProtocolVersion(1540)
    pcall(function() g_game.loginWorld('a', 'b', 'Test', '127.0.0.1', 1, 'Tester', '', '', '') end)
    testHello()
    testRequestPurchaseData()
    testGuildMessage()
    testGameEvents()
    testOpcodeNames()
end

function init()
    scheduleEvent(function()
        local ok, err = pcall(run)
        if not ok then
            failed = failed + 1
            g_logger.info('LUATEST FAIL setup ' .. tostring(err))
        end
        g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
        scheduleEvent(function() g_app.exit() end, 1200)
    end, 3000)
end

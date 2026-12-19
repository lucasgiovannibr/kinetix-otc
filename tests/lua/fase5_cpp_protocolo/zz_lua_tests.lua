-- Phase 5 offline tests, audit 2026-12-17, group "cpp_protocolo" (items NOVO-1 (06), 16-10, 16-11, 16-N1/02-15,
-- 01-16, 16-13, 11-10, 06-16, 09-13, 10-4, 16-19). Official sources:
--   pacotes 1540/servidor_para_cliente/market/0xCD (u16 n {u16 item, [u8 tier if classified], u64 price})
--   pacotes 1540/servidor_para_cliente/market/0xF9_MARKETBROWSE.txt (u8 type 1/2/3; own offers carry item and tier)
--   pacotes 1540/INDICE.md (0x84 REMOVEGRAPHICALEFFECT, 0x8B CREATUREUPDATE, no 0x11 server -> client)
--   qml/CombatControls.qml (no fight mode); 0xA0_SETTACTICS.txt only gives the opcode; Canary parseFightModes
--   (TacticsWithoutFightMode) reads u8 chase, u8 secure, u8 pvp
--   powershell -File tools\run_lua_tests.ps1 -Suite fase5_cpp_protocolo
-- Readers go through ProtocolGame:parseTestBuffer followed by a 0xEF world time "sentinel": when the reader takes the
-- right number of bytes the sentinel arrives with its values. Each result goes to the log as "LUATEST PASS|FAIL
-- <name>". Nothing here talks to a server. Needs the otclient.exe built with this phase's C++.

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

local function truthy(value, label)
    if not value then
        error((label or 'value') .. ' should be true', 2)
    end
end

local function b8(v) return string.char(v % 256) end
local function b16(v) return b8(v) .. b8(math.floor(v / 256)) end
local function b32(v) return b16(v % 65536) .. b16(math.floor(v / 65536)) end
local function b64(v) return b32(v) .. b32(0) end

local function sentinel(hour, minute) return b8(0xEF) .. b8(hour) .. b8(minute) end

-- a protocol of its own; the Lua opcode handlers of the modules are skipped so the C++ reader runs
local function newProtocol()
    local protocol = ProtocolGame.create()
    protocol.onOpcode = function() return false end
    return protocol
end

local function parse(bytes, names)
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
    local ok, err = pcall(function() newProtocol():parseTestBuffer(bytes) end)
    disconnect(g_game, handlers)
    assert(ok, err)
    return calls
end

local function sentinelArrived(calls, hour, minute)
    eq(#calls.sentinel, 1, 'sentinel count (message out of step)')
    eq(calls.sentinel[1][1], hour, 'sentinel hour')
    eq(calls.sentinel[1][2], minute, 'sentinel minute')
end

local function capture(fn)
    local protocol = ProtocolGame.create()
    protocol:setTestCapture(true)
    fn(protocol)
    local sent = protocol:takeTestSent()
    protocol:setTestCapture(false)
    return sent
end

-- one item with an upgrade classification (it carries the tier byte) and one without
local function findItems()
    local classified, plain
    for id = 3000, 40000 do
        local t = g_things.getThingType(id, ThingCategoryItem)
        if t and t:getId() == id then
            if t:getClassification() > 0 then
                classified = classified or id
            else
                plain = plain or id
            end
            if classified and plain then
                break
            end
        end
    end
    return classified, plain
end

local function testMarket(classified, plain)
    -- NOVO-1: the tier byte follows the thing type, without creating an Item per entry
    test('NOVO-1: 0xCD reads the tier only for classified items and keeps the tier 0 prices', function()
        local bytes = b8(0xCD) .. b16(5) ..
            b16(plain) .. b64(1234) ..
            b16(classified) .. b8(0) .. b64(5000) ..
            b16(classified) .. b8(2) .. b64(9999) .. -- tier 2: not a tier 0 price
            b16(0) .. b64(77) ..                    -- made-up id 0: no tier byte
            b16(65000) .. b64(88) ..                -- id above the .dat range: no tier byte, no log error
            sentinel(11, 22)
        local calls = parse(bytes, { 'onItemsPrice' })
        sentinelArrived(calls, 11, 22)
        eq(#calls.onItemsPrice, 1, 'onItemsPrice calls')
        local prices = calls.onItemsPrice[1][1]
        eq(prices[plain], 1234, 'plain item price')
        eq(prices[classified], 5000, 'classified item tier 0 price')
        eq(prices[0], 77, 'made-up id price')
        eq(prices[65000], 88, 'out of range id price')
    end)

    -- 06-16: only the 15.40 request types 1 (history) and 2 (own offers) carry item and tier per offer
    test('06-16: 0xF9 type 2 (own offers) reads item, tier, no state, no name', function()
        local bytes = b8(0xF9) .. b8(2) ..
            b32(1) .. b32(1700000000) .. b16(7) .. b16(classified) .. b8(1) .. b16(3) .. b64(450) ..
            b32(0) .. sentinel(1, 2)
        local calls = parse(bytes, { 'onMarketBrowse' })
        sentinelArrived(calls, 1, 2)
        eq(#calls.onMarketBrowse, 1, 'onMarketBrowse calls')
        local offer = calls.onMarketBrowse[1][1][1]
        eq(offer[2], 3, 'amount')
        eq(offer[3], 7, 'counter')
        eq(offer[4], classified, 'item id')
        eq(offer[5], 450, 'price')
        eq(offer[9], 1, 'tier')
        eq(calls.onMarketBrowse[1][2][1], '', 'no player name')
        eq(calls.onMarketBrowse[1][3], 2, 'request type')
    end)

    test('06-16: 0xF9 type 1 (history) reads the state after the price', function()
        local bytes = b8(0xF9) .. b8(1) ..
            b32(0) .. b32(1) .. b32(1700000000) .. b16(9) .. b16(plain) .. b16(1) .. b64(10) .. b8(2) ..
            sentinel(3, 4)
        local calls = parse(bytes, { 'onMarketBrowse' })
        sentinelArrived(calls, 3, 4)
        local offer = calls.onMarketBrowse[1][1][1]
        eq(offer[4], plain, 'item id')
        eq(offer[6], 2, 'state')
    end)

    test('06-16: 0xF9 type 3 (item browse) reads the player name', function()
        local bytes = b8(0xF9) .. b8(3) .. b16(plain) ..
            b32(1) .. b32(1700000000) .. b16(1) .. b16(2) .. b64(30) .. b16(3) .. 'Bob' ..
            b32(0) .. sentinel(5, 6)
        local calls = parse(bytes, { 'onMarketBrowse' })
        sentinelArrived(calls, 5, 6)
        eq(calls.onMarketBrowse[1][2][1], 'Bob', 'player name')
        eq(calls.onMarketBrowse[1][1][1][4], plain, 'item id')
    end)
end

local function testStats()
    -- 16-10: same records with the stats running; nothing recorded while paused (the default)
    test('16-10: AutoStat records the packet only while the stats run', function()
        local packets = 6 -- STATS_PACKETS
        local many = string.rep(sentinel(7, 8), 3000)
        g_stats.clear(packets)
        g_stats.pause()
        newProtocol():parseTestBuffer(many)
        eq(g_stats.get(packets, 100, false), '', 'paused stats')
        g_stats.resume()
        local ok, err = pcall(function() newProtocol():parseTestBuffer(many) end)
        local text = g_stats.get(packets, 100, false)
        g_stats.pause()
        g_stats.clear(packets)
        assert(ok, err)
        truthy(text:find('239 (0xEF)', 1, true), 'packet description recorded: ' .. text:sub(1, 200))
    end)
end

local function testOpcodeLookup()
    -- 16-11: direct table access gives the same answers as the old loop
    test('16-11: ProtocolGame:onOpcode calls the registered handler and honours false', function()
        local opcode = 0x07
        local seen = 0
        ProtocolGame.registerOpcode(opcode, function(protocol, msg)
            seen = seen + 1
            if seen == 1 then
                return nil
            end
            return false
        end)
        local ok, err = pcall(function()
            local protocol = ProtocolGame.create()
            eq(protocol:onOpcode(opcode, nil), true, 'handler returning nil takes the packet')
            eq(protocol:onOpcode(opcode, nil), false, 'handler returning false leaves the packet')
            eq(protocol:onOpcode(0x08, nil), false, 'unregistered opcode')
        end)
        ProtocolGame.unregisterOpcode(opcode)
        assert(ok, err)
        eq(seen, 2, 'handler calls')
    end)
end

local function testRemovals()
    test('16-N1: GameMapMovePosition, GamePVPMode, GameTacticsWithoutFightMode removed without renumbering', function()
        eq(GameMapMovePosition, nil, 'GameMapMovePosition')
        eq(GamePVPMode, nil, 'GamePVPMode')
        eq(GameTacticsWithoutFightMode, nil, 'GameTacticsWithoutFightMode')
        eq(GameChangeMapAwareRange, 30, 'GameChangeMapAwareRange')
        eq(GameAttackSeq, 32, 'GameAttackSeq')
    end)

    test('02-15: 0x84 and 0x8B carry the official names', function()
        eq(GameServerOpcodes.GameServerRemoveGraphicalEffect, 132, '0x84')
        eq(GameServerOpcodes.GameServerCreatureUpdate, 139, '0x8B')
        eq(GameServerOpcodes.GameServerTextEffect, nil, 'old 0x84 name')
        eq(GameServerOpcodes.GameServerCreatureData, nil, 'old 0x8B name')
        eq(GameServerOpcodes.GameServerUpdateNeeded, nil, '0x11 (not sent by 15.40)')
        eq(GameServerOpcodes.GameServerTournamentLeaderboard, nil, 'duplicate 197')
        eq(GameServerOpcodes.GameServerGemAtelierResponse, 197, '0xC5')
    end)

    test('16-N1: walking the map still reads no position (0x65)', function()
        -- 0x65 on an empty map: one tile then 0xFFFF skips 255 tiles, more than the whole row of every floor
        -- (8 floors x the aware width). With a position read (old GameMapMovePosition branch) the 5 position
        -- bytes would be taken from the skip and the sentinel, and the sentinel would not arrive.
        local saved = g_map.getCentralPosition()
        g_map.setCentralPosition({ x = 1000, y = 1000, z = 7 })
        local ok, err = pcall(function()
            local calls = parse(b8(0x65) .. b16(0xFFFF) .. sentinel(5, 6))
            sentinelArrived(calls, 5, 6)
            local pos = g_map.getCentralPosition()
            eq(pos.x, 1000, 'central x')
            eq(pos.y, 999, 'central y moved one north')
            eq(pos.z, 7, 'central z')
        end)
        -- offline the central position starts invalid (nil in Lua): put the invalid position back
        g_map.setCentralPosition(saved or { x = 65535, y = 65535, z = 255 })
        assert(ok, err)
    end)

    test('01-16: ProtocolLogin is gone and no module needs it', function()
        eq(ProtocolLogin, nil, 'ProtocolLogin')
        eq(g_resources.fileExists('/modules/gamelib/protocollogin.lua'), false, 'protocollogin.lua')
        local gamelib = g_modules.getModule('gamelib')
        truthy(gamelib and gamelib:isLoaded(), 'gamelib loaded')
        eq(type(ProtocolGame.registerOpcode), 'function', 'protocolgame.lua loaded')
        local entergame = g_modules.getModule('client_entergame')
        truthy(not entergame or entergame:isLoaded(), 'client_entergame loaded')
    end)

    test('11-10: no fight mode left in the API', function()
        eq(g_game.setFightMode, nil, 'setFightMode')
        eq(g_game.getFightMode, nil, 'getFightMode')
        eq(FightOffensive, nil, 'FightOffensive')
        eq(FightBalanced, nil, 'FightBalanced')
        eq(FightDefensive, nil, 'FightDefensive')
        eq(type(g_game.setChaseMode), 'function', 'setChaseMode')
        eq(type(g_game.setSafeFight), 'function', 'setSafeFight')
        eq(type(g_game.setPVPMode), 'function', 'setPVPMode')
    end)

    test('11-10: 0xA0 writes chase, secure and pvp mode only', function()
        local sent = capture(function(p) p:sendChangeFightModes(ChaseOpponent, true, PVPRedFist) end)
        eq(sent, b8(0xA0) .. b8(ChaseOpponent) .. b8(1) .. b8(PVPRedFist), '0xA0')
        sent = capture(function(p) p:sendChangeFightModes(DontChase, false, PVPWhiteDove) end)
        eq(sent, b8(0xA0) .. b8(DontChase) .. b8(0) .. b8(PVPWhiteDove), '0xA0 defaults')
    end)

    test('11-10: 0xA7 still sets chase, secure and pvp mode', function()
        local calls = parse(b8(0xA7) .. b8(1) .. b8(0) .. b8(2) .. sentinel(9, 10),
            { 'onChaseModeChange', 'onSafeFightChange', 'onPVPModeChange', 'onFightModeChange' })
        sentinelArrived(calls, 9, 10)
        eq(#calls.onFightModeChange, 0, 'onFightModeChange')
        eq(calls.onChaseModeChange[1][1], 1, 'chase')
        eq(calls.onSafeFightChange[1][1], false, 'secure')
        eq(calls.onPVPModeChange[1][1], 2, 'pvp')
    end)

    test('09-13: the old wheel writer is gone, the 15.40 one stays', function()
        eq(g_game.sendApplyWheelPoints, nil, 'sendApplyWheelPoints')
        eq(type(g_game.sendApplyWheelVessels), 'function', 'sendApplyWheelVessels')
    end)

    test('09-13: 0x5F without view permission only fires onDestinyWheelVessels', function()
        local calls = parse(b8(0x5F) .. b32(77) .. b8(0) .. sentinel(12, 13),
            { 'onDestinyWheelVessels', 'onDestinyWheel' })
        sentinelArrived(calls, 12, 13)
        eq(#calls.onDestinyWheelVessels, 1, 'onDestinyWheelVessels')
        eq(#calls.onDestinyWheel, 0, 'old onDestinyWheel')
        eq(calls.onDestinyWheelVessels[1][1], 77, 'player id')
    end)

    test('10-4: 0xE4 is left to the Lua reader (no C++ case)', function()
        eq(GameServerOpcodes.GameServerSendDailyReward, 228, 'opcode kept')
        -- without the Lua handler the engine no longer reads 0xE4: the sentinel after it is not reached
        local calls = parse(b8(0xE4) .. b8(0) .. sentinel(14, 15), { 'onDailyReward' })
        eq(#calls.onDailyReward, 0, 'onDailyReward')
        eq(#calls.sentinel, 0, 'packet stops at the unknown opcode')
    end)

    test('16-13: protobuf is used by the fixed version unless the feature asks for .spr', function()
        eq(g_game.isUsingProtobuf(), not g_game.getFeature(GameLoadSprInsteadProtobuf), 'isUsingProtobuf')
    end)
end

local function testMeta()
    test('16-19: meta.lua declares the bindings and drops the stale ones', function()
        if not g_resources.fileExistsInWorkDir('meta.lua') then
            g_logger.info('LUATEST INFO meta.lua not in the work dir, skipped')
            return
        end
        local text = g_resources.readFileContentsFromWorkDir('meta.lua')
        for _, gone in ipairs({ 'g_game.setScheduleLastWalk', 'g_game.getLastWalkDir', 'g_game.setFightMode',
            'g_game.getFightMode', 'g_game.sendApplyWheelPoints' }) do
            eq(text:find('function ' .. gone .. '(', 1, true), nil, gone)
        end
        for _, kept in ipairs({ 'g_stats.get', 'ThingType:getClassification', 'ProtocolGame:sendChangeFightModes',
            'g_game.sendApplyWheelVessels', 'g_html.load' }) do
            truthy(text:find('function ' .. kept .. '(', 1, true), kept)
        end
    end)
end

local function run()
    g_game.setClientVersion(g_game.getFixedClientVersion())
    g_game.setProtocolVersion(1540)
    pcall(function() g_game.loginWorld('a', 'b', 'Test', '127.0.0.1', 1, 'Tester', '', '', '') end)
    local classified, plain = findItems()
    assert(classified and plain, 'no item with and without classification found')
    g_logger.info(string.format('LUATEST INFO classified item %d, plain item %d', classified, plain))
    testMarket(classified, plain)
    testStats()
    testOpcodeLookup()
    testRemovals()
    testMeta()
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

-- Phase 3 offline tests, audit 2026-12-17, group "protocolo_par" (client protocolgame and Canary protocolgame together).
-- Readers (server -> client) go through ProtocolGame:parseTestBuffer with the bytes exactly as the corrected Canary
-- writes them (each test names the Canary function and line) or, where
-- the Canary cannot send a case, as the official 15.40 .txt (pacotes 1540) lays it out. Every packet is followed by a
-- 0xEF world time "sentinel": when the reader takes the right number of bytes the sentinel arrives with its values.
-- Writers (client -> server) are captured with setTestCapture/takeTestSent and compared byte by byte.
--   powershell -File tools\run_lua_tests.ps1 -Suite fase3_protocolo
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
local function bs16(v) return b16(v < 0 and v + 65536 or v) end
local function b32(v) return b16(v % 65536) .. b16(math.floor(v / 65536)) end
local function b64(v) return b32(v) .. b32(0) end
local function bstr(s) return b16(#s) .. s end
local function pos(x, y, z) return b16(x) .. b16(y) .. b8(z) end
-- Canary NetworkMessage::addDouble (precision 4): u8 precision, u32 value * 10^4 + INT32_MAX
local function bdouble(v) return b8(4) .. b32(math.floor(v * 10000 + 0.5) + 2147483647) end

local CITIZEN = 128
local RAT = 21

-- 0xEF world time: u8 hour, u8 minute
local function sentinel(hour, minute) return b8(0xEF) .. b8(hour) .. b8(minute) end

-- a protocol of its own; the Lua opcode handlers of the modules are skipped so the C++ reader runs
local function newProtocol()
    local protocol = ProtocolGame.create()
    protocol.onOpcode = function() return false end
    return protocol
end

-- parses the bytes and returns the calls of the g_game events named, plus "sentinel" (calls of onChangeWorldTime)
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

-- writer capture
local function capture(fn)
    local protocol = ProtocolGame.create()
    protocol:setTestCapture(true)
    fn(protocol)
    local sent = protocol:takeTestSent()
    protocol:setTestCapture(false)
    return sent
end

-- a message that checks the type of each read: every item is { type, value } (for the Lua readers)
local function fakeMessage(items)
    local at = 0
    local msg = {}
    local function take(kind)
        at = at + 1
        local item = items[at]
        if not item then
            error('read past the end of the packet (item ' .. at .. ', wanted ' .. kind .. ')', 3)
        end
        if item[1] ~= kind then
            error('item ' .. at .. ' is ' .. item[1] .. ' but the client read ' .. kind, 3)
        end
        return item[2]
    end
    msg.getU8 = function() return take('u8') end
    msg.getU16 = function() return take('u16') end
    msg.getU32 = function() return take('u32') end
    msg.getString = function() return take('str') end
    msg.consumed = function() return at == #items end
    return msg
end

-- the Lua handler that registerFn installs for opcode
local function captureHandler(opcode, registerFn)
    local handler
    local register = ProtocolGame.registerOpcode
    ProtocolGame.registerOpcode = function(op, callback)
        if op == opcode then
            handler = callback
        end
        return register(op, callback)
    end
    local ok, err = pcall(registerFn)
    ProtocolGame.registerOpcode = register
    assert(ok, err)
    assert(handler, string.format('no handler registered for 0x%02X', opcode))
    return handler
end

-- tails some OTClient features add to the creature structure (all off in a plain 15.40 session)
local function creatureTail()
    local tail = ''
    if g_game.getFeature(GameCreaturePaperdoll) then tail = tail .. b8(0) end
    if g_game.getFeature(GameCreatureShader) then tail = tail .. bstr('') end
    if g_game.getFeature(GameCreatureAttachedEffect) then tail = tail .. b8(0) end
    return tail
end

local function withFeature(feature, on, fn)
    local had = g_game.getFeature(feature)
    if on then g_game.enableFeature(feature) else g_game.disableFeature(feature) end
    local ok, err = pcall(fn)
    if had then g_game.enableFeature(feature) else g_game.disableFeature(feature) end
    assert(ok, err)
end

--------------------------------------------------------------------------- 02-N1, 02-4, 16-1: 0xC2

local function testCreaturePodium()
    local at = pos(1000, 2000, 7)

    -- ProtocolGame::sendMonsterPodiumWindow (protocolgame.cpp:11850) and sendPodiumDetails (:11806): the u16 count
    -- is the number of races written; a race without a monster type is no longer counted
    test('02-N1/02-4: 0xC2 boss podium, two bosses, visual with colours and with item id', function()
        local bytes = b8(0xC2)
            .. b16(CITIZEN) .. b8(1) .. b8(2) .. b8(3) .. b8(4) .. b8(0) -- boss on the podium (looktype, colours, addons)
            .. b16(0)                                                   -- unknown list size (+0x38)
            .. b8(1)                                                    -- bosstiary
            .. b16(2)                                                   -- races really written
            .. b16(1001) .. bstr('Boss A') .. b16(CITIZEN) .. b8(5) .. b8(6) .. b8(7) .. b8(8) .. b8(1)
            .. b16(1002) .. bstr('Tentugly') .. b16(0) .. b16(39003)    -- looktype 0: u16 item id
            .. at .. b16(35974) .. b8(1)                                -- position, podium item, stackpos
            .. b8(1) .. b8(1) .. b8(2)                                  -- podium visible, creature visible, direction
        local calls = parse(bytes .. sentinel(1, 2), { 'onConfigureCreaturePodium' })
        sentinelArrived(calls, 1, 2)
        eq(#calls.onConfigureCreaturePodium, 1, 'calls')
        local args = calls.onConfigureCreaturePodium[1]
        eq(args.n, 10, 'argument count')
        eq(args[1].type, CITIZEN, 'current looktype'); eq(args[1].body, 2, 'current body')
        eq(args[2], 0, 'unknown u16')
        eq(args[3], true, 'boss podium')
        eq(#args[4], 2, 'entries')
        eq(args[4][1][1], 1001, 'race 1'); eq(args[4][1][2], 'Boss A', 'name 1'); eq(args[4][1][3].type, CITIZEN, 'look 1')
        eq(args[4][1][3].feet, 8, 'feet 1')
        eq(args[4][2][1], 1002, 'race 2'); eq(args[4][2][3].type, 0, 'look 2 looktype'); eq(args[4][2][3].auxType, 39003, 'look 2 item')
        eq(args[5].x, 1000, 'x'); eq(args[5].y, 2000, 'y'); eq(args[5].z, 7, 'z')
        eq(args[6], 35974, 'item'); eq(args[7], 1, 'stackpos')
        eq(args[8], true, 'podium visible'); eq(args[9], true, 'creature visible'); eq(args[10], 2, 'direction')
    end)

    test('02-N1/02-4: 0xC2 bestiary podium (bool 0): entries are only the race, no boss chosen', function()
        local bytes = b8(0xC2)
            .. b16(0) .. b16(0)       -- no boss: looktype 0 and item 0 (sendMonsterPodiumWindow else branch)
            .. b16(0) .. b8(0)        -- unknown list, bestiary
            .. b16(3) .. b16(21) .. b16(22) .. b16(23)
            .. at .. b16(35973) .. b8(2)
            .. b8(0) .. b8(0) .. b8(3)
        local calls = parse(bytes .. sentinel(3, 4), { 'onConfigureCreaturePodium' })
        sentinelArrived(calls, 3, 4)
        local args = calls.onConfigureCreaturePodium[1]
        eq(args[3], false, 'bestiary')
        eq(#args[4], 3, 'entries'); eq(args[4][3][1], 23, 'race 3'); eq(args[4][3][2], '', 'no name')
        eq(args[8], false, 'podium hidden'); eq(args[9], false, 'creature hidden'); eq(args[10], 3, 'direction')
    end)

    -- Canary parseSetMonsterPodium (protocolgame.cpp:11909): u32, position, u16, u8, u8 direction, u8, u8
    test('02-4/16-1: 0x9F writes u32 race, position, item, stackpos, direction and the two bools', function()
        local sent = capture(function(p)
            p:sendSetCreaturePodium(1001, { x = 1000, y = 2000, z = 7 }, 35974, 1, 2, true, false)
        end)
        eq(sent, b8(0x9F) .. b32(1001) .. at .. b16(35974) .. b8(1) .. b8(2) .. b8(1) .. b8(0), '0x9F')
    end)
end

--------------------------------------------------------------------------- 11-N1, 11-3, 11-26: 0x2C and 0x2D

local function testTeamFinder()
    local social = modules.game_social
    assert(social and social.registerTeamFinderProtocol, 'game_social not loaded')
    social.unregisterTeamFinderProtocol()
    local leaderHandler = captureHandler(0x2C, social.registerTeamFinderProtocol)
    social.unregisterTeamFinderProtocol()
    local listHandler = captureHandler(0x2D, social.registerTeamFinderProtocol)

    local ownTeam, teamList
    local realOwn, realList = social.onOwnTeam, social.onTeamList
    social.onOwnTeam = function(team) ownTeam = team end
    social.onTeamList = function(list) teamList = list end
    local ok, err = pcall(function()
        -- ProtocolGame::sendLeaderTeamFinder (protocolgame.cpp:4009): no u8 count; the u16 is written at the end
        -- with the entries really sent, the leader first
        test('11-N1/11-3: 0x2C reads u16 n and n members, the leader first, no extra u8', function()
            ownTeam = nil
            local msg = fakeMessage({
                { 'u8', 0 },
                { 'u16', 100 }, { 'u16', 150 }, { 'u8', 15 }, { 'u16', 5 }, { 'u16', 3 }, { 'u32', 1700000000 },
                { 'u8', 2 }, { 'u16', 1 }, { 'u16', 44 },                     -- hunt: type and area
                { 'u16', 2 },
                { 'u32', 10 }, { 'str', 'Leader' }, { 'u16', 120 }, { 'u8', 1 }, { 'u8', 3 },
                { 'u32', 11 }, { 'str', 'Member' }, { 'u16', 110 }, { 'u8', 2 }, { 'u8', 1 },
            })
            leaderHandler(nil, msg)
            assert(msg.consumed(), 'bytes left over or missing')
            assert(ownTeam, 'onOwnTeam not called')
            eq(#ownTeam.members, 2, 'members')
            eq(ownTeam.members[1].leader, true, 'first is the leader')
            eq(ownTeam.members[1].name, 'Leader', 'leader name')
            eq(ownTeam.members[2].leader, nil, 'second is not')
            eq(ownTeam.members[2].id, 11, 'member id'); eq(ownTeam.members[2].status, 1, 'member status')
            eq(ownTeam.activityId, 44, 'hunt area')
        end)

        test('11-N1: 0x2C reset (u8 1) reads nothing else', function()
            ownTeam = 'not called'
            local msg = fakeMessage({ { 'u8', 1 } })
            leaderHandler(nil, msg)
            assert(msg.consumed(), 'bytes left over')
            eq(ownTeam, nil, 'own team cleared')
        end)

        -- ProtocolGame::sendTeamFinderList (protocolgame.cpp:3925): a team without leader online is skipped and the
        -- u16 is the number of teams written
        test('11-26: 0x2D with one team as the Canary now writes it', function()
            teamList = nil
            local msg = fakeMessage({
                { 'u8', 0 }, { 'u16', 1 },
                { 'u32', 10 }, { 'str', 'Leader' }, { 'u16', 100 }, { 'u16', 150 }, { 'u8', 15 }, { 'u16', 5 },
                { 'u16', 2 }, { 'u32', 1700000000 }, { 'u8', 1 }, { 'u16', 1234 }, { 'u8', 3 },
            })
            listHandler(nil, msg)
            assert(msg.consumed(), 'bytes left over or missing')
            eq(#teamList.teams, 1, 'teams')
            eq(teamList.teams[1].usedSlots, 2, 'used slots')
            eq(teamList.teams[1].activityId, 1234, 'boss')
            eq(teamList.teams[1].status, 3, 'status')
        end)
    end)
    social.onOwnTeam, social.onTeamList = realOwn, realList
    social.unregisterTeamFinderProtocol()
    assert(ok, err)
end

--------------------------------------------------------------------------- 02-1, 11-34: creature icons

local function testCreatureIcons()
    local id = 0x40001234
    -- ProtocolGame::AddCreature (protocolgame.cpp:10034) with addCreatureIcon(msg, creature, true) (:4859): per icon
    -- u8, u8, u16 and the bool; after the list the extra list (empty from the Canary; two values here, as the .txt)
    local function creature(icons, extras)
        -- 0x6A: position, stackpos, then the thing: u16 0x61 (unknown creature), u32 remove, u32 id, u8 type, name
        return b8(0x6A) .. pos(1000, 1000, 7) .. b8(1) .. b16(0x61)
            .. b32(0) .. b32(id) .. b8(1) .. bstr('Rat') .. b8(100) .. b8(2)
            .. b16(RAT) .. b8(0) .. b8(0) .. b8(0) .. b8(0) .. b8(0) .. b16(0) -- outfit, no mount
            .. b8(0) .. b8(0) .. b16(220)                                     -- light, speed
            .. icons .. extras
            .. b8(0) .. b8(0) .. b8(0) .. b8(1)                               -- skull, shield, emblem, type monster
            .. b8(0) .. b8(255) .. b8(0) .. b8(1)                             -- npc icon, mark, inspection, unpassable
            .. creatureTail()
    end

    test('02-1: creature structure reads the bool of each icon and the extra list', function()
        withFeature(GameWingsAurasEffectsShader, false, function()
            local icons = b8(2) .. b8(5) .. b8(0) .. b16(3) .. b8(1) .. b8(7) .. b8(1) .. b16(0) .. b8(0)
            local calls = parse(creature(icons, b8(2) .. b8(9) .. b8(8)) .. sentinel(5, 6))
            sentinelArrived(calls, 5, 6)
            local rat = g_map.getCreatureById(id)
            assert(rat, 'creature not created')
            local list = rat:getIcons()
            eq(#list, 2, 'icons'); eq(list[1][1], 5, 'icon 1'); eq(list[1][3], 3, 'value 1'); eq(list[2][1], 7, 'icon 2')
            eq(rat:getSpeed(), 220, 'speed read before the icons')
            eq(rat:isLeaderMonster(), false, 'unknown marks are ignored')
        end)
    end)

    test('02-1: creature structure as the Canary writes it (no icons, empty extra list)', function()
        withFeature(GameWingsAurasEffectsShader, false, function()
            sentinelArrived(parse(creature(b8(0), b8(0)) .. sentinel(7, 8)), 7, 8)
        end)
    end)

    -- ProtocolGame::sendCreatureIcon (protocolgame.cpp:4896): type 14, the icon list with the bool, no extra list
    test('11-34: 0x8B type 14 reads the bool of each icon', function()
        local bytes = b8(0x8B) .. b32(id) .. b8(14) .. b8(1) .. b8(4) .. b8(1) .. b16(9) .. b8(0)
        sentinelArrived(parse(bytes .. sentinel(9, 10)), 9, 10)
        local rat = g_map.getCreatureById(id)
        if rat then
            eq(#rat:getIcons(), 1, 'icons'); eq(rat:getIcons()[1][3], 9, 'value')
        end
    end)

    -- marks of an Echo Raid: 0 the Echo Warden, 1 a creature it empowers. The glow of the name follows them
    test('11-34: 0x8B type 15 sets and clears the marks and the glow of the name', function()
        local rat = g_map.getCreatureById(id)
        assert(rat, 'creature not created')
        local function marks(list, hour)
            sentinelArrived(parse(b8(0x8B) .. b32(id) .. b8(15) .. list .. sentinel(hour, 12)), hour, 12)
        end
        parse(b8(0x8B) .. b32(id) .. b8(14) .. b8(0) .. sentinel(10, 1))
        marks(b8(1) .. b8(0), 11)
        eq(rat:isLeaderMonster(), true, 'warden'); eq(rat:isLeaderMinionMonster(), false, 'warden is no minion')
        eq(rat:getNameShader(), 'Text - Echo Warden', 'warden glow')
        marks(b8(1) .. b8(1), 12)
        eq(rat:isLeaderMonster(), false, 'no warden'); eq(rat:isLeaderMinionMonster(), true, 'minion')
        eq(rat:getNameShader(), 'Text - Echo Minion', 'minion glow')
        -- fiendish (icon 5 of the category 1) comes before both, and the mark shows again without it
        parse(b8(0x8B) .. b32(id) .. b8(14) .. b8(1) .. b8(5) .. b8(1) .. b16(0) .. b8(0) .. sentinel(13, 1))
        eq(rat:getNameShader(), 'Text - Gold Outline', 'fiendish glow')
        parse(b8(0x8B) .. b32(id) .. b8(14) .. b8(0) .. sentinel(14, 1))
        eq(rat:getNameShader(), 'Text - Echo Minion', 'minion glow again')
        marks(b8(2) .. b8(1) .. b8(0), 15)
        eq(rat:getNameShader(), 'Text - Echo Warden', 'warden before minion')
        marks(b8(0), 16)
        eq(rat:isLeaderMonster(), false, 'cleared'); eq(rat:getNameShader(), 'Text - Default', 'no glow')
    end)

    test('11-34: 0x8B type 14 for an unknown creature still reads the whole list', function()
        local bytes = b8(0x8B) .. b32(0x40009999) .. b8(14) .. b8(2) .. b8(1) .. b8(0) .. b16(1) .. b8(1) ..
            b8(2) .. b8(0) .. b16(2) .. b8(0)
        sentinelArrived(parse(bytes .. sentinel(13, 14)), 13, 14)
    end)

    g_map.removeCreatureById(id)
end

--------------------------------------------------------------------------- 11-2, 13-1, 03-6

local function testSmallReaders()
    -- ProtocolGame::sendCancelTarget (protocolgame.cpp:8465): u32 0 and, in the 15.40 profile, a second u32 0
    test('11-2/16-2: 0xA3 takes 8 bytes', function()
        sentinelArrived(parse(b8(0xA3) .. b32(0) .. b32(0) .. sentinel(15, 16)), 15, 16)
    end)

    -- ProtocolGame::sendUpdateImpactTracker (protocolgame.cpp:10847): type 1 = u32 physical, u32 elemental, u8 element
    test('13-1: 0xCC type 1 reads the u32 before the element and passes it as the 5th argument', function()
        local calls = parse(b8(0xCC) .. b8(1) .. b32(500) .. b32(77) .. b8(3) .. sentinel(17, 18), { 'onImpactTracker' })
        sentinelArrived(calls, 17, 18)
        local args = calls.onImpactTracker[1]
        eq(args[1], 1, 'type'); eq(args[2], 500, 'physical'); eq(args[3], 3, 'element'); eq(args[4], '', 'target')
        eq(args[5], 77, 'elemental')
    end)

    -- client.exe 14065d3b0: DELTA (1) u8, DELAY (2) u16, EFFECT (3) u16 and u8, missile (4) u16, s8, s8, u8
    test('0x83: DELTA, DELAY, effect and missile entries keep the message in step', function()
        sentinelArrived(parse(b8(0x83) .. pos(1000, 1000, 7) .. b8(1) .. b8(20) .. b8(2) .. b16(30) ..
            b8(3) .. b16(3) .. b8(0) .. b8(1) .. b8(200) .. b8(1) .. b8(100) .. b8(4) .. b16(1) .. b8(2) .. b8(255) .. b8(0) ..
            b8(0) .. sentinel(23, 24)), 23, 24)
    end)

    test('13-1: 0xCC type 0 (healing) and type 2 keep their layout', function()
        local calls = parse(b8(0xCC) .. b8(0) .. b32(40) .. b8(0xCC) .. b8(2) .. b32(60) .. b8(1) .. bstr('Rat') ..
            sentinel(19, 20), { 'onImpactTracker' })
        sentinelArrived(calls, 19, 20)
        eq(#calls.onImpactTracker, 2, 'calls')
        eq(calls.onImpactTracker[2][4], 'Rat', 'target')
    end)

    -- ProtocolGame::AddPlayerStats (protocolgame.cpp:10154): after the mana shield, the percent and the seconds of the Daily
    -- Reward boost and the Calendar bonus
    test('03-6: 0xA0 reads the three closing u16', function()
        local bytes = b8(0xA0) .. b32(150) .. b32(200) .. b32(120000) .. b64(1000) .. b16(8) .. b16(5000) ..
            b16(100) .. b16(0) .. b16(0) .. b16(100) ..
            b32(40) .. b32(50) .. b8(100) .. b16(2520) .. b16(220) .. b16(0) .. b16(0) .. b16(0) .. b8(1) ..
            b32(0) .. b32(0) .. b16(50) .. b16(1741) .. b16(7)
        sentinelArrived(parse(bytes .. sentinel(21, 22)), 21, 22)
        eq(g_game.getLocalPlayer():getDailyExpBoostTime(), 1741, 'seconds left of the Daily Reward boost')
    end)
end

--------------------------------------------------------------------------- 08-1, 08-2, 08-3, 08-10: bestiary

local function testBestiary()
    -- ProtocolGame::parseBestiarySendCreatures, 0xD6 (protocolgame.cpp:4469): race, bool 0, progress; with progress
    -- the difficulty and the occurrence; u16 animus bonus; u16 animus points at the end
    test('08-3: 0xD6 reads the bool and the two u8 of a known race', function()
        local bytes = b8(0xD6) .. bstr('Mammals') .. b16(2) ..
            b16(21) .. b8(0) .. b8(0) .. b16(0) ..
            b16(22) .. b8(1) .. b8(3) .. b8(5) .. b8(2) .. b16(15) ..
            b16(77)
        local calls = parse(bytes .. sentinel(23, 24), { 'onParseBestiaryOverview' })
        sentinelArrived(calls, 23, 24)
        local args = calls.onParseBestiaryOverview[1]
        eq(args[1], 'Mammals', 'class'); eq(#args[2], 2, 'races'); eq(args[3], 77, 'animus points')
        eq(args[2][1].currentLevel, 0, 'race 1 level'); eq(args[2][1].occurrence, 0, 'race 1 occurrence')
        eq(args[2][2].leaderKilled, true, 'race 2 Echo Warden defeated'); eq(args[2][2].currentLevel, 3, 'race 2 level')
        eq(args[2][2].occurrence, 2, 'race 2 occurrence'); eq(args[2][2].difficulty, 5, 'race 2 difficulty')
        eq(args[2][2].creatureAnimusMasteryBonus, 15, 'race 2 bonus')
    end)

    -- ProtocolGame::parseBestiarysendMonsterData, 0xD7 (protocolgame.cpp:3780)
    local function head(level)
        return b8(0xD7) .. b16(21) .. bstr('Mammals') .. b8(level) .. b16(0) .. b16(0) .. b32(42) ..
            b16(25) .. b16(250) .. b16(500) .. b8(0)
    end
    local function lootBlock()
        -- stars, occurrence, two loot entries: hidden (id 0) and shown (SHOW_LOOTS_IN_BESTIARY)
        return b8(2) .. b8(1) .. b8(2) .. b16(0) .. b8(1) .. b8(0) .. b16(3031) .. b8(0) .. b8(0) .. bstr('gold coin') .. b8(1)
    end
    local function charmBlock()
        return b16(5) .. b8(1) .. b8(2) .. b32(8) .. b32(5) .. b16(150) .. b16(2) .. bdouble(1.5)
    end
    local function elementsBlock()
        return b8(2) .. b8(0) .. bs16(-10) .. b8(1) .. bs16(25) .. b16(1) .. bstr('Rookgaard, Thais')
    end
    local function monster(bytes, hour, minute)
        local calls = parse(bytes .. sentinel(hour, minute), { 'onUpdateBestiaryMonsterData' })
        sentinelArrived(calls, hour, minute)
        return calls.onUpdateBestiaryMonsterData[1][1]
    end

    test('08-1/08-2: 0xD7 level 0 ends after the bool of the three limits', function()
        local data = monster(head(0), 25, 26)
        eq(data.currentLevel, 0, 'level'); eq(data.leaderKilled, false, 'Echo Warden defeated'); eq(#data.loot, 0, 'loot')
    end)

    test('08-1/08-2: 0xD7 level 1 has stars, occurrence and loot only', function()
        local data = monster(head(1) .. lootBlock(), 27, 28)
        eq(data.difficulty, 2, 'stars'); eq(data.ocorrence, 1, 'occurrence'); eq(#data.loot, 2, 'loot')
        eq(data.loot[2].name, 'gold coin', 'loot name')
        eq(data.charmValue, nil, 'no charm block')
    end)

    test('08-1/08-2: 0xD7 level 2 adds the charm block', function()
        local data = monster(head(2) .. lootBlock() .. charmBlock(), 29, 30)
        eq(data.charmValue, 5, 'charm points'); eq(data.maxHealth, 8, 'health')
        assert(math.abs(data.mitigation - 1.5) < 0.001, 'mitigation ' .. tostring(data.mitigation))
        eq(data.combat, nil, 'no elements')
    end)

    test('08-1/08-2: 0xD7 level 3 reads elements as s16 and the list of locations', function()
        local data = monster(head(3) .. lootBlock() .. charmBlock() .. elementsBlock(), 31, 32)
        eq(data.combat[1], -10, 'negative element')
        eq(data.combat[2], 25, 'positive element')
        eq(#data.locations, 1, 'locations'); eq(data.locations[1], 'Rookgaard, Thais', 'location 1')
        eq(data.location, 'Rookgaard, Thais', 'joined location')
    end)

    test('08-1/08-2: 0xD7 with two locations (official list) joins them for the Lua', function()
        local bytes = head(3) .. lootBlock() .. charmBlock() .. b8(0) .. b16(2) .. bstr('Thais') .. bstr('Venore')
        local data = monster(bytes, 33, 34)
        eq(#data.locations, 2, 'locations'); eq(data.location, 'Thais, Venore', 'joined')
    end)

    -- ProtocolGame::sendBestiaryCharms, 0xD8 (protocolgame.cpp:4360): final list u16 race, bool 1, bool 0
    test('08-10: 0xD8 final list is u16, bool, bool and the u8 only with the second bool', function()
        local bytes = b8(0xD8) .. b64(100000) .. b8(1) .. b8(1) .. b8(0) .. b8(0) .. b8(4) ..
            b16(2) .. b16(21) .. b8(1) .. b8(0) .. b16(22) .. b8(0) .. b8(1) .. b8(6)
        local calls = parse(bytes .. sentinel(35, 36), { 'onUpdateBestiaryCharmsData' })
        sentinelArrived(calls, 35, 36)
        local data = calls.onUpdateBestiaryCharmsData[1][1]
        eq(#data.finishedMonsters, 2, 'races'); eq(data.finishedMonsters[1], 21, 'race 1'); eq(data.finishedMonsters[2], 22, 'race 2')
        eq(data.finishedMonsterEntries[1].onlyMinor, true, 'only for minor charms')
        eq(data.finishedMonsterEntries[2].hasCharm, true, 'has a charm')
        eq(data.finishedMonsterEntries[2].charmCategory, 6, 'category of its charm')
    end)
end

--------------------------------------------------------------------------- 08-4, 08-22, 08-6: Highscores and 0xDA

local function testCyclopedia()
    -- official 0xB1 (cyclopedia/0xB1_HIGHSCORES.txt): the Canary (sendHighscores, protocolgame.cpp:3587) sends one
    -- world and no world types; two of each here to prove the lists are read by their counters
    test('08-4/08-22: 0xB1 with two worlds and two world types', function()
        local bytes = b8(0xB1) .. b8(0) ..
            b8(2) .. bstr('First') .. bstr('Second') .. bstr('Second') ..
            b8(2) .. b8(0) .. b8(2) .. b8(255) ..
            b8(2) .. b32(0xFFFFFFFF) .. bstr('(all)') .. b32(1) .. bstr('Knight') .. b32(1) ..
            b8(2) .. b8(0) .. bstr('Experience Points') .. b8(1) .. bstr('Fist Fighting') .. b8(1) ..
            b16(1) .. b16(3) ..
            b8(1) .. b32(1) .. bstr('Fenrir') .. bstr('Hero') .. b8(1) .. bstr('Second') .. b16(400) .. b8(1) .. b64(5000) ..
            b8(0) .. b8(1) .. b8(2) .. b32(1700000000)
        local calls = parse(bytes .. sentinel(37, 38), { 'onProcessHighscores' })
        sentinelArrived(calls, 37, 38)
        local args = calls.onProcessHighscores[1]
        eq(#args[1], 2, 'worlds'); eq(args[1][2], 'Second', 'world 2'); eq(args[2], 'Second', 'selected world')
        eq(#args[3], 2, 'world types'); eq(args[3][2], 2, 'type 2'); eq(args[4], -1, 'selected BattlEye (s8)')
        eq(#args[5], 2, 'vocations (the all entry included)'); eq(args[5][1][1], -1, 'all as s32')
        eq(#args[6], 2, 'categories'); eq(args[7], 1, 'page'); eq(args[8], 3, 'total pages')
        eq(#args[9], 1, 'entries'); eq(args[9][1][7], true, 'own character bool'); eq(args[9][1][8], 5000, 'points')
        eq(args[10], 1700000000, 'last update')
        eq(args[11], 1, 'selected vocation'); eq(args[12], 1, 'selected category'); eq(args[13], true, 'title column')
        eq(args[14], 0, 'selected row'); eq(args[15], 2, 'value type')
    end)

    -- ProtocolGame::sendHighscores as the Canary writes it: one world, no world types, BattlEye s8 0
    test('08-4: 0xB1 as the Canary sends it', function()
        local bytes = b8(0xB1) .. b8(0) .. b8(1) .. bstr('Canary') .. bstr('Canary') .. b8(0) .. b8(0) ..
            b8(1) .. b32(0xFFFFFFFF) .. bstr('(all)') .. b32(0xFFFFFFFF) ..
            b8(1) .. b8(0) .. bstr('Experience Points') .. b8(0) .. b16(1) .. b16(1) .. b8(0) ..
            b8(255) .. b8(0) .. b8(1) .. b32(1700000000)
        local calls = parse(bytes .. sentinel(39, 40), { 'onProcessHighscores' })
        sentinelArrived(calls, 39, 40)
        local args = calls.onProcessHighscores[1]
        eq(#args[3], 0, 'no world types'); eq(args[11], -1, 'all vocations selected'); eq(args[13], false, 'title column'); eq(args[14], -1, 'no selected row')
    end)

    -- ProtocolGame::sendHighscoresNoData (protocolgame.cpp:3576)
    test('08-4: 0xB1 status 1 calls onProcessHighscoresNoData and reads nothing else', function()
        local calls = parse(b8(0xB1) .. b8(1) .. sentinel(41, 42), { 'onProcessHighscoresNoData', 'onProcessHighscores' })
        sentinelArrived(calls, 41, 42)
        eq(#calls.onProcessHighscoresNoData, 1, 'no data event'); eq(#calls.onProcessHighscores, 0, 'no list event')
    end)

    -- ProtocolGame::sendCyclopediaCharacterGeneralStats (protocolgame.cpp:5094): u8 8 skills (magic level id 1 and
    -- the seven hardcoded ids), u8 n specialized magic levels (s16), three u16 0 at the end
    test('08-6: 0xDA type 1 reads the skills by count, s16 bonuses and the three closing u16', function()
        local bytes = b8(0xDA) .. b8(1) .. b8(0) ..
            b64(1000) .. b16(8) .. b16(5000) .. b16(100) .. b16(0) .. b16(0) .. b16(150) .. b16(0) .. b8(1) ..
            b32(150) .. b32(200) .. b32(40) .. b32(50) .. b8(100) .. b16(2520) .. b16(0) .. b16(0) ..
            b16(220) .. b16(110) .. b32(40000) .. b32(40000) .. b32(39000) ..
            b8(8) .. b8(1) .. b16(5) .. b16(4) .. b16(0) .. b16(5000)
        for _, skillId in ipairs({ 11, 9, 8, 10, 7, 6, 13 }) do
            bytes = bytes .. b8(skillId) .. b16(10) .. b16(10) .. b16(0) .. b16(2500)
        end
        bytes = bytes .. b8(2) .. b8(1) .. bs16(3) .. b8(2) .. bs16(-2) .. b16(0) .. b16(0) .. b16(0)
        local calls = parse(bytes .. sentinel(43, 44), { 'onParseCyclopediaCharacterGeneralStats' })
        sentinelArrived(calls, 43, 44)
        local args = calls.onParseCyclopediaCharacterGeneralStats[1]
        eq(args[1].magicLevel, 5, 'magic level'); eq(args[1].magicLevelPercent, 5000, 'magic level percent')
        eq(#args[2], 7, 'skills'); eq(args[2][1][1], 10, 'skill level'); eq(args[2][1][3], 25, 'skill percent')
        eq(#args[3], 2, 'specialized'); eq(args[3][2][2], -2, 'negative s16')
        eq(#args[4], 3, 'closing u16')
    end)
end

--------------------------------------------------------------------------- 03-2, 03-27, 03-8: 0xC8

local function testOutfitWindow()
    -- ProtocolGame::sendOutfitWindow (protocolgame.cpp:9371): official visual (no lookTypeEx), mount + 4 colours
    -- always, familiar, lists, mode 0, mounted, random mount; with feature 118 the OTCR block after the end
    local function official(modeBytes)
        return b8(0xC8) .. b16(CITIZEN) .. b8(1) .. b8(2) .. b8(3) .. b8(4) .. b8(3) ..
            b16(0) .. b8(11) .. b8(12) .. b8(13) .. b8(14) ..
            b16(0) ..
            b16(1) .. b16(CITIZEN) .. bstr('Citizen') .. b8(3) .. b8(0) ..
            b16(0) .. b16(0) ..
            modeBytes
    end

    test('03-2: 0xC8 official without the feature 118', function()
        withFeature(GameWingsAurasEffectsShader, false, function()
            local calls = parse(official(b8(0) .. b8(0) .. b8(1)) .. sentinel(45, 46),
                { 'onOpenOutfitWindow', 'onOutfitWindowMountState' })
            sentinelArrived(calls, 45, 46)
            local outfit = calls.onOpenOutfitWindow[1][1]:getOutfit()
            eq(outfit.type, CITIZEN, 'looktype'); eq(outfit.mountHead, 11, 'mount colours always read')
            eq(calls.onOutfitWindowMountState[1][2], true, 'random mount')
        end)
    end)

    test('03-2: 0xC8 official with the feature 118 reads the OTCR block after the official end', function()
        withFeature(GameWingsAurasEffectsShader, true, function()
            local tail = b16(7) .. b16(8) .. b16(9) .. bstr('') ..
                b8(1) .. b16(7) .. bstr('Wing') .. b8(0) .. b8(1) .. b16(9) .. bstr('Effect') .. b8(0)
            local calls = parse(official(b8(0) .. b8(1) .. b8(0)) .. tail .. sentinel(47, 48), { 'onOpenOutfitWindow' })
            sentinelArrived(calls, 47, 48)
            local args = calls.onOpenOutfitWindow[1]
            eq(#args[2], 1, 'outfits'); eq(#args[6], 1, 'wings'); eq(args[6][1][2], 'Wing', 'wing name')
            eq(#args[8], 1, 'effects')
        end)
    end)

    test('03-8: 0xC8 podium (mode 5) with the feature 118 carries the empty OTCR block too', function()
        withFeature(GameWingsAurasEffectsShader, true, function()
            -- ProtocolGame::sendPodiumWindow (protocolgame.cpp:9619)
            local mode = b8(5) .. b8(0) .. b16(0) .. pos(100, 200, 7) .. b16(1234) .. b8(2) .. b8(1) .. b8(1) .. b8(2)
            local tail = b16(0) .. b16(0) .. b16(0) .. b16(0) .. b8(0) .. b8(0) .. b8(0) .. b8(0)
            local calls = parse(official(mode) .. tail .. sentinel(49, 50), { 'onOutfitWindowMode' })
            sentinelArrived(calls, 49, 50)
            eq(calls.onOutfitWindowMode[1][1], 5, 'mode'); eq(calls.onOutfitWindowMode[1][5], 1234, 'podium item')
        end)
    end)

    -- Player:sendHirelingOutfitWindow (data/libs/systems/hireling.lua:602): mode 3 with the hireling id
    test('03-27/03-8: 0xC8 mode 3 (hireling) passes the u32 id', function()
        withFeature(GameWingsAurasEffectsShader, true, function()
            local bytes = b8(0xC8) .. b16(1107) .. b8(10) .. b8(20) .. b8(30) .. b8(40) .. b8(0) ..
                b16(0) .. b8(0) .. b8(0) .. b8(0) .. b8(0) .. b16(0) ..
                b16(1) .. b16(1107) .. bstr('Hireling Banker') .. b8(0) .. b8(0) ..
                b16(0) .. b16(0) .. b8(3) .. b8(0) .. b32(4242) ..
                b16(0) .. b16(0) .. b16(0) .. b16(0) .. b8(0) .. b8(0) .. b8(0) .. b8(0)
            local calls = parse(bytes .. sentinel(51, 52), { 'onOutfitWindowMode' })
            sentinelArrived(calls, 51, 52)
            eq(calls.onOutfitWindowMode[1][1], 3, 'mode'); eq(calls.onOutfitWindowMode[1][2], 4242, 'hireling id')
        end)
    end)

    test('03-27: 0xC8 looktype 0 carries no item id', function()
        withFeature(GameWingsAurasEffectsShader, false, function()
            local bytes = b8(0xC8) .. b16(0) .. b16(0) .. b8(0) .. b8(0) .. b8(0) .. b8(0) .. b16(0) ..
                b16(0) .. b16(0) .. b16(0) .. b8(0) .. b8(0) .. b8(0)
            sentinelArrived(parse(bytes .. sentinel(53, 54)), 53, 54)
        end)
    end)

    -- hireling_module.lua (Canary) reads 0xD3 type 1: u16, 4 colours, addons, u32
    test('03-8: 0xD3 type 1 writes the outfit and the u32 hireling id', function()
        local sent = capture(function(p)
            p:sendChangeHirelingOutfit({ type = 1107, head = 10, body = 20, legs = 30, feet = 40, addons = 0 }, 4242)
        end)
        eq(sent, b8(0xD3) .. b8(1) .. b16(1107) .. b8(10) .. b8(20) .. b8(30) .. b8(40) .. b8(0) .. b32(4242), '0xD3 type 1')
    end)
end

--------------------------------------------------------------------------- writers

local function testWriters()
    -- Canary parseSetClientOptions (protocolgame.cpp:3347): u8, u8
    test('13-4: 0x2E writes u8 option id and bool', function()
        eq(capture(function(p) p:sendClientOption(0, true) end), b8(0x2E) .. b8(0) .. b8(1), 'on')
        eq(capture(function(p) p:sendClientOption(0, false) end), b8(0x2E) .. b8(0) .. b8(0), 'off')
    end)

    -- Canary parseInspectPlayer (protocolgame.cpp:3545): u32 only for types 1 to 5
    test('03-10: 0xCE writes the u32 only for types 1 to 5', function()
        eq(capture(function(p) p:sendInspectCharacter(0x10000001, 0) end), b8(0xCE) .. b8(0), 'type 0')
        eq(capture(function(p) p:sendInspectCharacter(0x10000001, 1) end), b8(0xCE) .. b8(1) .. b32(0x10000001), 'type 1')
        eq(capture(function(p) p:sendInspectCharacter(0x10000001, 5) end), b8(0xCE) .. b8(5) .. b32(0x10000001), 'type 5')
        eq(capture(function(p) p:sendInspectCharacter(0x10000001, 6) end), b8(0xCE) .. b8(6), 'type 6')
    end)

    -- Canary parseSendBuyCharmRune (protocolgame.cpp:4285): charm if action ~= 3, race if action == 1
    test('08-11: 0xE4 writes only the fields of the action', function()
        eq(capture(function(p) p:sendBuyCharmRune(0, 7, 0) end), b8(0xE4) .. b8(0) .. b8(7), 'unlock')
        eq(capture(function(p) p:sendBuyCharmRune(1, 7, 21) end), b8(0xE4) .. b8(1) .. b8(7) .. b16(21), 'assign')
        eq(capture(function(p) p:sendBuyCharmRune(2, 7, 0) end), b8(0xE4) .. b8(2) .. b8(7), 'remove one')
        eq(capture(function(p) p:sendBuyCharmRune(3, 0, 0) end), b8(0xE4) .. b8(3), 'remove all')
    end)

    -- client.exe 140687dc0: u8 type, u8 category, u32 vocation, string, u8 n x u8 world type, s8 BattlEye, [u16 page], u8 lines
    test('08-5: 0xB1 writes the list of world types and the BattlEye', function()
        eq(capture(function(p) p:sendHighscoreInfo(0, 1, 0xFFFFFFFF, 'Canary', { 0, 3 }, 2, 2, 20) end),
            b8(0xB1) .. b8(0) .. b8(1) .. b32(0xFFFFFFFF) .. bstr('Canary') .. b8(2) .. b8(0) .. b8(3) .. b8(2) .. b16(2) .. b8(20),
            'entries')
        eq(capture(function(p) p:sendHighscoreInfo(1, 1, 1, 'Canary', {}, -1, 1, 20) end),
            b8(0xB1) .. b8(1) .. b8(1) .. b32(1) .. bstr('Canary') .. b8(0) .. b8(255) .. b8(20), 'own rank')
    end)

    -- Canary parseBugReport (protocolgame.cpp:4514): category 1 reads two strings
    test('14-4: 0xE6 Typo writes the two strings; Map writes the position', function()
        local bug = modules.game_bugreport
        assert(bug and bug.doReport, 'game_bugreport not loaded')
        local sent = {}
        local realProtocol, realOnline = g_game.getProtocolGame, g_game.isOnline
        g_game.getProtocolGame = function() return { send = function(_, out) sent[#sent + 1] = out:getBuffer() end } end
        g_game.isOnline = function() return true end
        local ok, err = pcall(function()
            ProtocolGame.create():parseTestBuffer(b8(0x1A) .. b8(0)) -- bug reports allowed
            bug.show({ x = 100, y = 200, z = 7 })
            local window = bug.bugReportWindow
            local input = window:recursiveGetChildById('comment'):getChildById('input')
            input:setText('map text')
            bug.doReport()
            bug.show({ x = 100, y = 200, z = 7 })
            local rows = window:getChildById('categories'):getChildById('rows'):getChildren()
            rows[2].onClick()
            input:setText('typo text')
            bug.doReport()
            eq(#sent, 2, 'reports')
            local map, typo = sent[1], sent[2]
            assert(map:sub(-(1 + 2 + 8 + 5)) == b8(0) .. bstr('map text') .. pos(100, 200, 7), 'map layout')
            assert(typo:sub(-(1 + 2 + 9 + 4)) == b8(1) .. bstr('typo text') .. bstr('') .. bstr(''), 'typo layout')
            eq(input:getMaxLength(), 1024, 'maximum length')
        end)
        g_game.getProtocolGame, g_game.isOnline = realProtocol, realOnline
        if bug.bugReportWindow then bug.bugReportWindow:hide() end
        assert(ok, err)
    end)

    test('api: new g_game calls are bound, reportBug is gone', function()
        for _, name in ipairs({ 'setCreaturePodium', 'changeHirelingOutfit', 'sendClientOption', 'BuyCharmRune' }) do
            eq(type(g_game[name]), 'function', name)
        end
        eq(g_game.reportBug, nil, 'reportBug (fixed category 3) removed')
        -- offline canPerformGameAction() is false: these return before writing anything
        assert(pcall(g_game.sendClientOption, 0, true))
        assert(pcall(g_game.changeHirelingOutfit, { type = 1107 }, 4242))
        assert(pcall(g_game.setCreaturePodium, 1001, { x = 1, y = 2, z = 7 }, 35974, 1, 2, true, true))
    end)
end

local function run()
    g_game.setClientVersion(g_game.getFixedClientVersion())
    g_game.setProtocolVersion(1540)
    pcall(function() g_game.loginWorld('a', 'b', 'Test', '127.0.0.1', 1, 'Tester', '', '', '') end)
    testCreaturePodium()
    testTeamFinder()
    testCreatureIcons()
    testSmallReaders()
    testBestiary()
    testCyclopedia()
    testOutfitWindow()
    testWriters()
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

-- Phase 2 offline tests, audit 2026-12-17 group G1 (C++ protocol, bindings and the podium on the map).
-- Readers (server -> client) go through ProtocolGame:parseTestBuffer with the official 15.40 layout (pacotes 1540)
-- and are followed by a 0xEF world time "sentinel": when the reader takes the right number of bytes the sentinel
-- arrives with its values. Writers (client -> server) are captured with setTestCapture/takeTestSent and compared
-- byte by byte.
--   powershell -File tools\run_lua_tests.ps1 -Suite fase2_protocolo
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
local function b64(v) return b32(v) .. b32(0) end
local function bstr(s) return b16(#s) .. s end
local function pos(x, y, z) return b16(x) .. b16(y) .. b8(z) end

local GOLD = 3031
local CITIZEN = 128 -- male citizen looktype
local REWARD_CHEST = 19250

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

local function sameList(actual, expected, label)
    eq(type(actual), 'table', label .. ' type')
    eq(#actual, #expected, label .. ' size')
    for i = 1, #expected do
        eq(actual[i], expected[i], label .. '[' .. i .. ']')
    end
end

-- first podium whose item structure has nothing but the podium block (no count, container, tier, expire...)
local PODIUM
local function plainPodium()
    if PODIUM then return PODIUM end
    for id = 100, 60000 do
        local ok, thing = pcall(function() return g_things.getThingType(id, ThingCategoryItem) end)
        if ok and thing and thing:getId() == id and thing:isPodium() and not thing:isStackable()
            and not thing:isFluidContainer() and not thing:isSplash() and not thing:isChargeable()
            and not thing:isContainer() and thing:getClassification() == 0 and not thing:hasWearOut()
            and not thing:hasClockExpire() and not thing:hasExpire() and not thing:hasExpireStop() then
            PODIUM = id
            break
        end
    end
    assert(PODIUM, 'no podium in the things')
    g_logger.info('LUATEST podium item ' .. PODIUM)
    return PODIUM
end

-- strings the item structure may carry at its end in this build (both features are off in 15.40)
local function itemTail()
    local tail = ''
    if g_game.getFeature(GameItemShader) then tail = tail .. bstr('') end
    if GameItemTooltipV8 and g_game.getFeature(GameItemTooltipV8) then tail = tail .. bstr('') end
    return tail
end

-- 0x78 SETINVENTORY: u8 slot, item; returns the item the local player got in the slot
local INVENTORY_SLOT = 10
local function parseInventoryItem(player, itemBytes, hour, minute)
    sentinelArrived(parse(b8(0x78) .. b8(INVENTORY_SLOT) .. itemBytes .. itemTail() .. sentinel(hour, minute)), hour, minute)
    local item = player:getInventoryItem(INVENTORY_SLOT)
    assert(item, 'no item in the inventory slot')
    return item
end

local function run()
    g_game.setClientVersion(g_game.getFixedClientVersion())
    g_game.setProtocolVersion(1540)
    -- the local player only exists while a login is under way; this machine refuses the connection
    pcall(function() g_game.loginWorld('a', 'b', 'Test', '127.0.0.1', 1, 'Tester', '', '', '') end)
    local player = g_game.getLocalPlayer()

    -- opcodes --------------------------------------------------------------------------------------------------
    test('protocol.lua: 0x86, 0xEE and 0xFF client opcodes; 0xB0 server opcode', function()
        eq(ClientOpcodes.ClientConfigureShowOffSocket, 0x86)
        eq(ClientOpcodes.ClientGreet, 0xEE)
        eq(ClientOpcodes.ClientGatherAll, 0xFF)
        eq(GameServerOpcodes.GameServerOutfitMemorial, 0xB0)
    end)

    -- 13-5: 0xAF ----------------------------------------------------------------------------------------------
    test('13-5: 0xAF reads s64 raw and s64 final experience and calls onUpdateExperience', function()
        local calls = parse(b8(0xAF) .. b64(1234) .. b64(2468) .. sentinel(1, 2), { 'onUpdateExperience' })
        sentinelArrived(calls, 1, 2)
        eq(#calls.onUpdateExperience, 1, 'calls')
        eq(calls.onUpdateExperience[1][1], 1234, 'raw')
        eq(calls.onUpdateExperience[1][2], 2468, 'final')
    end)

    -- 03-3: 0xB0 ----------------------------------------------------------------------------------------------
    test('03-3: 0xB0 reads prices and owners of the Golden Outfit and the Royal Costume', function()
        local bytes = b8(0xB0) .. b32(500000000) .. b32(750000000) .. b32(1000000000) ..
            b16(2) .. bstr('Ana') .. bstr('Bob') .. b16(0) .. b16(1) .. bstr('Cid') ..
            b16(10000) .. b16(20000) .. b16(30000) .. b16(40000) .. b16(50000) .. b16(60000) ..
            b16(0) .. b16(1) .. bstr('Dan') .. b16(0) .. sentinel(3, 4)
        local calls = parse(bytes, { 'onOutfitMemorial' })
        sentinelArrived(calls, 3, 4)
        eq(#calls.onOutfitMemorial, 1, 'calls')
        local args = calls.onOutfitMemorial[1]
        eq(args.n, 4, 'argument count')
        sameList(args[1], { 500000000, 750000000, 1000000000 }, 'golden prices')
        eq(#args[2], 3, 'golden levels')
        sameList(args[2][1], { 'Ana', 'Bob' }, 'golden basic owners')
        sameList(args[2][2], {}, 'golden one addon owners')
        sameList(args[2][3], { 'Cid' }, 'golden full owners')
        sameList(args[3], { 10000, 20000, 30000, 40000, 50000, 60000 }, 'royal costume prices')
        eq(#args[4], 3, 'royal costume levels')
        sameList(args[4][1], {}, 'royal basic owners')
        sameList(args[4][2], { 'Dan' }, 'royal one addon owners')
        sameList(args[4][3], {}, 'royal full owners')
    end)

    test('03-3: 0xB0 with every list empty keeps the message in step', function()
        local bytes = b8(0xB0) .. b32(0) .. b32(0) .. b32(0) .. b16(0) .. b16(0) .. b16(0) ..
            b16(0) .. b16(0) .. b16(0) .. b16(0) .. b16(0) .. b16(0) .. b16(0) .. b16(0) .. b16(0) .. sentinel(5, 6)
        sentinelArrived(parse(bytes, { 'onOutfitMemorial' }), 5, 6)
    end)

    -- 05-6: 0x7A ----------------------------------------------------------------------------------------------
    test('05-6: 0x7A passes the currency and its name to onOpenNpcTrade', function()
        local bytes = b8(0x7A) .. bstr('Rashid') .. b16(22118) .. bstr('tibia coin') .. b16(1) ..
            b16(GOLD) .. b8(1) .. bstr('gold coin') .. b32(10) .. b32(5) .. b32(4294967295) .. sentinel(7, 8)
        local calls = parse(bytes, { 'onOpenNpcTrade' })
        sentinelArrived(calls, 7, 8)
        eq(#calls.onOpenNpcTrade, 1, 'calls')
        local args = calls.onOpenNpcTrade[1]
        eq(args.n, 3, 'argument count')
        eq(#args[1], 1, 'items')
        eq(args[1][1][2], 'gold coin', 'item name')
        eq(args[1][1][4], 5, 'buy price')
        eq(args[1][1][5], 0, 'sell price (UINT32_MAX means not sold)')
        eq(args[2], 22118, 'currency')
        eq(args[3], 'tibia coin', 'currency name')
    end)

    -- 09-9: 0x5F ----------------------------------------------------------------------------------------------
    test('09-9: 0x5F passes scroll points, monk quest and hunting task shop points at the end', function()
        local bytes = b8(0x5F) .. b32(1) .. b8(1) .. b8(0) .. b8(1) .. b16(10) .. b16(2)
        for _ = 1, 36 do bytes = bytes .. b16(0) end
        bytes = bytes .. b16(2) .. b16(5) .. b8(3) .. b16(6) .. b8(4) -- scrolls {id, points}
            .. b8(1) .. b16(77) -- monk quest, hunting task shop points
            .. b8(0) .. b16(0) .. b8(0) .. b8(0) -- vessels, revealed gems, basic and supreme mods
            .. sentinel(9, 10)
        local calls = parse(bytes, { 'onDestinyWheelVessels' })
        sentinelArrived(calls, 9, 10)
        eq(#calls.onDestinyWheelVessels, 1, 'calls')
        local args = calls.onDestinyWheelVessels[1]
        eq(args.n, 15, 'argument count (the 12 older ones first)')
        sameList(args[8], { 5, 6 }, 'used promotion scrolls')
        eq(#args[13], 2, 'scroll points')
        eq(args[13][1][1], 5, 'first scroll id')
        eq(args[13][1][2], 3, 'first scroll points')
        eq(args[13][2][1], 6, 'second scroll id')
        eq(args[13][2][2], 4, 'second scroll points')
        eq(args[14], true, 'monk quest')
        eq(args[15], 77, 'hunting task shop points')
    end)

    -- 02-5: podium visual in the item structure -----------------------------------------------------------------
    test('02-5: Thing:isPodium on a podium and on gold', function()
        assert(Item.create(plainPodium()):isPodium(), 'podium')
        assert(not Item.create(GOLD):isPodium(), 'gold')
    end)

    if not player then
        report('02-5: podium item read (needs the local player)', false, 'no local player')
    else
        test('02-5: podium with outfit, mount, direction and "Show Floor" off', function()
            local item = parseInventoryItem(player, b16(plainPodium()) ..
                b16(CITIZEN) .. b8(1) .. b8(2) .. b8(3) .. b8(4) .. b8(3) .. -- looktype, colors, addons
                b16(0) .. -- no mount
                b8(1) .. b8(0), 11, 12) -- east, podium hidden
            assert(item:hasPodiumVisual(), 'has visual')
            local outfit = item:getPodiumOutfit()
            eq(outfit.type, CITIZEN, 'looktype')
            eq(outfit.head, 1, 'head')
            eq(outfit.body, 2, 'body')
            eq(outfit.legs, 3, 'legs')
            eq(outfit.feet, 4, 'feet')
            eq(outfit.addons, 3, 'addons')
            eq(outfit.mount, 0, 'mount')
            eq(item:getPodiumDirection(), 1, 'direction')
            eq(item:isPodiumVisible(), false, 'podium visible')
        end)

        test('02-5: podium with mount colors reads the 4 colors of the mount', function()
            local item = parseInventoryItem(player, b16(plainPodium()) ..
                b16(CITIZEN) .. b8(0) .. b8(0) .. b8(0) .. b8(0) .. b8(0) ..
                b16(368) .. b8(5) .. b8(6) .. b8(7) .. b8(8) .. -- mount and its colors
                b8(2) .. b8(1), 13, 14)
            local outfit = item:getPodiumOutfit()
            eq(outfit.mount, 368, 'mount')
            eq(outfit.mountHead, 5, 'mount head')
            eq(outfit.mountFeet, 8, 'mount feet')
            eq(item:getPodiumDirection(), 2, 'direction')
            eq(item:isPodiumVisible(), true, 'podium visible')
        end)

        test('02-5: podium showing only the mount keeps the outfit read from the packet', function()
            local item = parseInventoryItem(player, b16(plainPodium()) ..
                b16(0) .. b16(0) .. -- looktype 0, no item: outfit hidden
                b16(368) .. b8(5) .. b8(6) .. b8(7) .. b8(8) ..
                b8(2) .. b8(1), 17, 18)
            assert(item:hasPodiumVisual(), 'has visual (the mount)')
            local outfit = item:getPodiumOutfit()
            eq(outfit.type, 0, 'looktype stays 0')
            eq(outfit.mount, 368, 'mount')
            eq(outfit.mountBody, 6, 'mount body')
        end)

        test('02-5: podium showing an item (looktype 0, u16 item)', function()
            local item = parseInventoryItem(player, b16(plainPodium()) ..
                b16(0) .. b16(GOLD) .. b16(0) .. b8(3) .. b8(1), 15, 16)
            assert(item:hasPodiumVisual(), 'has visual')
            local outfit = item:getPodiumOutfit()
            eq(outfit.type, 0, 'looktype')
            eq(outfit.auxType, GOLD, 'item shown')
            eq(item:getPodiumDirection(), 3, 'direction')
        end)

        test('02-5: empty podium (no outfit, item or mount) has no visual', function()
            local item = parseInventoryItem(player, b16(plainPodium()) ..
                b16(0) .. b16(0) .. b16(0) .. b8(2) .. b8(1), 17, 18)
            assert(not item:hasPodiumVisual(), 'no visual')
            eq(item:isPodiumVisible(), true, 'podium visible')
        end)
    end

    -- writers --------------------------------------------------------------------------------------------------
    local at = { x = 1000, y = 2000, z = 7 }
    local atBytes = pos(1000, 2000, 7)

    test('05-3: 0xEE GREET writes the u32 creature id', function()
        local protocol = ProtocolGame.create()
        protocol:setTestCapture(true)
        protocol:sendGreet(0x10000001)
        local sent = protocol:takeTestSent()
        protocol:setTestCapture(false)
        eq(sent, b8(0xEE) .. b32(0x10000001), 'greet')
    end)

    test('14-7: 0xFF GATHER_ALL writes position, u16 item and u8 stackpos', function()
        local protocol = ProtocolGame.create()
        protocol:setTestCapture(true)
        protocol:sendGatherAll(at, REWARD_CHEST, 2)
        local sent = protocol:takeTestSent()
        protocol:setTestCapture(false)
        eq(sent, b8(0xFF) .. atBytes .. b16(REWARD_CHEST) .. b8(2), 'gather all')
    end)

    test('14-6: 0x86 CONFIGURE_SHOW_OFF_SOCKET writes position, u16 item and u8 stackpos', function()
        local protocol = ProtocolGame.create()
        protocol:setTestCapture(true)
        protocol:sendConfigureShowOffSocket(at, 35973, 1)
        local sent = protocol:takeTestSent()
        protocol:setTestCapture(false)
        eq(sent, b8(0x86) .. atBytes .. b16(35973) .. b8(1), 'configure show off socket')
    end)

    test('03-8: 0xD3 type 2 writes outfit, position, item, stackpos, mount, direction and visible', function()
        local protocol = ProtocolGame.create()
        protocol:setTestCapture(true)
        protocol:sendChangePodiumOutfit({ type = CITIZEN, head = 1, body = 2, legs = 3, feet = 4, addons = 3,
            mount = 368, mountHead = 5, mountBody = 6, mountLegs = 7, mountFeet = 8 }, at, 35973, 1, 2, true)
        local sent = protocol:takeTestSent()
        protocol:setTestCapture(false)
        eq(sent, b8(0xD3) .. b8(2) .. b16(CITIZEN) .. b8(1) .. b8(2) .. b8(3) .. b8(4) .. b8(3) ..
            atBytes .. b16(35973) .. b8(1) ..
            b16(368) .. b8(5) .. b8(6) .. b8(7) .. b8(8) .. b8(2) .. b8(1), 'podium outfit')
    end)

    test('03-8: 0xD3 type 2 with outfit and mount hidden and "Show Floor" off', function()
        local protocol = ProtocolGame.create()
        protocol:setTestCapture(true)
        protocol:sendChangePodiumOutfit({ type = 0, mount = 0 }, at, 35973, 1, 3, false)
        local sent = protocol:takeTestSent()
        protocol:setTestCapture(false)
        eq(sent, b8(0xD3) .. b8(2) .. b16(0) .. b8(0) .. b8(0) .. b8(0) .. b8(0) .. b8(0) ..
            atBytes .. b16(35973) .. b8(1) ..
            b16(0) .. b8(0) .. b8(0) .. b8(0) .. b8(0) .. b8(3) .. b8(0), 'hidden podium outfit')
    end)

    test('api: g_game podium, greet and reward chest calls are bound and safe offline', function()
        for _, name in ipairs({ 'npcGreet', 'rewardChestCollect', 'changePodiumOutfit', 'configureShowOffSocket' }) do
            eq(type(g_game[name]), 'function', name)
        end
        -- offline canPerformGameAction() is false: these return before writing anything
        local item = Item.create(plainPodium())
        assert(pcall(g_game.rewardChestCollect, Item.create(REWARD_CHEST)))
        assert(pcall(g_game.configureShowOffSocket, item))
        -- the same arguments game_outfit (sendPodium) passes: the podium as the 0xC8 mode 5 gives it
        assert(pcall(g_game.changePodiumOutfit, { type = CITIZEN }, { x = at.x, y = at.y, z = at.z }, 35973, 1, 2, true))
        assert(pcall(g_game.npcGreet, nil))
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
        scheduleEvent(function() g_app.exit() end, 1200)
    end, 3000)
end

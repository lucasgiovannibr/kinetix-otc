-- Phase 1 offline tests of the C++ readers (server -> client), audit 2026-12-17 group G1: each packet goes through
-- ProtocolGame:parseTestBuffer with the official 15.40 layout (pacotes 1540) and is followed by a 0xEF world time
-- "sentinel": when the reader takes the right number of bytes the sentinel arrives with its values.
--   powershell -File tools\run_lua_tests.ps1 -Suite fase1_leitura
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

-- 0xEF world time: u8 hour, u8 minute
local function sentinel(hour, minute) return b8(0xEF) .. b8(hour) .. b8(minute) end

-- a protocol of its own; the Lua opcode handlers of the modules (0xDA, 0xC3...) are skipped so the C++ reader runs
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

-- first item ids with and without a classification (tier byte only for the classified one)
local CLASSIFIED
local function classifiedItem()
    if CLASSIFIED then return CLASSIFIED end
    for id = 3000, 45000 do
        local ok, thing = pcall(function() return g_things.getThingType(id, ThingCategoryItem) end)
        if ok and thing and thing:getClassification() > 0 then
            CLASSIFIED = id
            break
        end
    end
    assert(CLASSIFIED, 'no classified item in the things')
    g_logger.info('LUATEST classified item ' .. CLASSIFIED)
    return CLASSIFIED
end

local function run()
    g_game.setClientVersion(g_game.getFixedClientVersion())
    g_game.setProtocolVersion(1540)
    -- the local player only exists while a login is under way; this machine refuses the connection
    pcall(function() g_game.loginWorld('a', 'b', 'Test', '127.0.0.1', 1, 'Tester', '', '', '') end)
    local player = g_game.getLocalPlayer()

    test('things: gold has no classification', function()
        eq(g_things.getThingType(GOLD, ThingCategoryItem):getClassification(), 0, 'gold')
        assert(classifiedItem() > 0)
    end)

    -- 02-6, 16-6 -------------------------------------------------------------------------------------------------
    test('protocol.lua: names of the official opcodes 0x01, 0x02, 0x05 and 0xBC', function()
        eq(GameServerOpcodes.GameServerKeyframeBegin, 1)
        eq(GameServerOpcodes.GameServerKeyframeEnd, 2)
        eq(GameServerOpcodes.GameServerSessionDumpMarker, 5)
        eq(GameServerOpcodes.GameServerStop, 188)
    end)

    test('02-6: 0x01, 0x02, 0xBC and 0xC9 are only the opcode', function()
        sentinelArrived(parse(b8(0x01) .. b8(0x02) .. b8(0xBC) .. b8(0xC9) .. sentinel(1, 2)), 1, 2)
    end)

    test('02-6: 0x04 reads u32, u16 and three doubles (u8 precision + u32)', function()
        local double = b8(2) .. b32(2147483747)
        sentinelArrived(parse(b8(0x04) .. b32(7) .. b16(9) .. double .. double .. double .. sentinel(3, 4)), 3, 4)
    end)

    test('02-6: 0x05 reads the bool only when the u8 is 0', function()
        sentinelArrived(parse(b8(0x05) .. b8(0) .. b8(1) .. b8(0x05) .. b8(1) .. sentinel(5, 6)), 5, 6)
    end)

    test('02-6: 0xAE reads a string16', function()
        sentinelArrived(parse(b8(0xAE) .. bstr('guild message of the day') .. sentinel(7, 8)), 7, 8)
    end)

    test('02-6: 0xE3 closes the reward wall and 0xF7 leaves the market', function()
        local calls = parse(b8(0xE3) .. b8(0xF7) .. sentinel(9, 10), { 'onCloseRewardWall', 'onMarketLeave' })
        eq(#calls.onCloseRewardWall, 1, 'onCloseRewardWall')
        eq(#calls.onMarketLeave, 1, 'onMarketLeave')
        sentinelArrived(calls, 9, 10)
    end)

    -- 02-7 + 0x03: a creature of an invalid type (no creature object) that says it is a player (vocation byte)
    test('02-7: 0x03 with an invalid creature type does not crash and stays in step', function()
        local creature = b32(0) .. b32(0x10000001) .. b8(9) .. bstr('Ghost') .. b8(100) .. b8(2) ..
            b16(0) .. b16(0) .. -- looktype 0, item look 0
            b16(0) .. -- mount
            b8(0) .. b8(0) .. b16(220) .. -- light, speed
            b8(0) .. -- icons
            b8(0) .. b8(0) .. b8(0) .. -- skull, shield, emblem
            b8(0) .. b8(1) .. -- type player and its vocation
            b8(0) .. b8(0) .. b8(0) .. b8(0) -- npc icon, mark, inspection, unpassable
        sentinelArrived(parse(b8(0x03) .. creature .. sentinel(11, 12)), 11, 12)
    end)

    -- 02-3, 02-2, 16-15 --------------------------------------------------------------------------------------------
    test('02-3: 0x83 delay is u16, delta u8, invalid effect and missile ids keep the message in step', function()
        local bytes = b8(0x83) .. pos(100, 100, 7) ..
            b8(2) .. b16(500) .. -- delay
            b8(1) .. b8(3) .. -- delta
            b8(3) .. b16(0xFFFF) .. b8(0) .. -- invalid effect
            b8(4) .. b16(0xFFFF) .. b8(1) .. b8(1) .. b8(0) .. -- invalid missile
            b8(0) -- end
        sentinelArrived(parse(bytes .. sentinel(13, 14)), 13, 14)
    end)

    -- 07-1, 07-2, 07-31 --------------------------------------------------------------------------------------------
    test('07-1: 0xFB ends with the category list', function()
        local bytes = b8(0xFB) .. b16(2) ..
            bstr('Main') .. b8(0) .. b8(1) .. bstr('main.png') .. bstr('') ..
            bstr('Sub') .. b8(1) .. b8(0) .. bstr('Main')
        local calls = parse(bytes .. sentinel(15, 16), { 'onParseStoreGetCategories' })
        eq(#calls.onParseStoreGetCategories, 1, 'categories event')
        local categories = calls.onParseStoreGetCategories[1][1]
        eq(#categories, 2, 'categories')
        eq(categories[1].name, 'Main', 'first')
        eq(categories[2].name, 'Sub', 'second')
        sentinelArrived(calls, 15, 16)
    end)

    test('07-2, 07-31: 0xF2 is a bool and the 0xDF after it stores the three balances', function()
        local bytes = b8(0xF2) .. b8(0) .. b8(0xF2) .. b8(1) .. b8(0xDF) .. b8(1) .. b32(1000) .. b32(250) .. b32(75)
        local calls = parse(bytes .. sentinel(17, 18),
            { 'onStoreBalanceUpdating', 'onParseStoreGetCoin', 'onResourcesBalanceChange' })
        eq(#calls.onStoreBalanceUpdating, 2, 'updating events')
        eq(calls.onStoreBalanceUpdating[1][1], false, 'first is off')
        eq(calls.onStoreBalanceUpdating[2][1], true, 'second is on')
        eq(#calls.onParseStoreGetCoin, 1, 'coin event')
        eq(calls.onParseStoreGetCoin[1][1], 1000, 'coins')
        eq(calls.onParseStoreGetCoin[1][2], 250, 'transferable')
        local byType = {}
        for _, call in ipairs(calls.onResourcesBalanceChange) do byType[call[3]] = call[1] end
        eq(byType[ResourceTypes.COIN_NORMAL], 1000, 'normal coins')
        eq(byType[ResourceTypes.COIN_TRANSFERRABLE], 250, 'transferable coins')
        eq(byType[ResourceTypes.COIN_AUCTION], 75, 'reserved coins')
        sentinelArrived(calls, 17, 18)
    end)

    -- 07-4, 07-5 ---------------------------------------------------------------------------------------------------
    test('07-4: 0xFC bundle entries are string16 + look (item, outfit, hireling)', function()
        local header = b8(0xFC) .. bstr('Potions') .. b32(0) .. b8(0) .. b8(0) .. bstr('') .. b16(0)
        local offer = bstr('Bundle') ..
            b8(1) .. b32(501) .. b16(1) .. b32(250) .. b8(0) .. b8(0) .. b8(0) .. b8(0) .. -- one quantity
            b8(3) .. b16(GOLD) .. -- look: item
            b8(0) .. bstr('') .. b16(10) .. b32(0) .. b8(0) .. -- try on, group, popularity, new until, configurable
            b16(3) ..
            bstr('Gold') .. b8(3) .. b16(GOLD) ..
            bstr('Citizen') .. b8(2) .. b16(128) .. b8(1) .. b8(2) .. b8(3) .. b8(4) ..
            bstr('Butler') .. b8(4) .. b8(1) .. b16(1107) .. b16(1108) .. b8(5) .. b8(6) .. b8(7) .. b8(8)
        local calls = parse(header .. b16(1) .. offer .. sentinel(19, 20), { 'onParseStoreCreateProducts' })
        eq(#calls.onParseStoreCreateProducts, 1, 'products event')
        local data = calls.onParseStoreCreateProducts[1][1]
        local product = data.offers[1]
        eq(product.itemId, GOLD, 'look of the offer')
        eq(product.productsCapacity, 3, 'capacity')
        eq(#product.bundle, 3, 'bundle')
        eq(product.bundle[1].name, 'Gold'); eq(product.bundle[1].type, 3); eq(product.bundle[1].id, GOLD)
        eq(product.bundle[2].type, 2); eq(product.bundle[2].id, 128); eq(product.bundle[2].feet, 4)
        eq(product.bundle[3].sex, 1); eq(product.bundle[3].femaleOutfitId, 1108); eq(product.bundle[3].feet, 8)
        sentinelArrived(calls, 19, 20)
    end)

    test('07-5: 0xFC Home banners of types 1 to 5', function()
        local header = b8(0xFC) .. bstr('Home') .. b32(0) .. b8(0) .. b8(0) .. bstr('') .. b16(0) .. b16(0)
        local banners = b8(5) ..
            bstr('b1.png') .. b8(1) .. b8(9) .. b8(0) .. b8(0) ..
            bstr('b2.png') .. b8(2) .. bstr('top') .. bstr('bottom') .. b8(0) .. b8(0) ..
            bstr('b3.png') .. b8(3) .. b8(4) .. b8(0) .. b8(0) ..
            bstr('b4.png') .. b8(4) .. b32(77) .. b8(1) .. b8(2) ..
            bstr('b5.png') .. b8(5) .. bstr('only') .. b8(0) .. b8(0) ..
            b8(6) -- delay
        local calls = parse(header .. banners .. sentinel(21, 22), { 'onParseStoreCreateHome' })
        eq(#calls.onParseStoreCreateHome, 1, 'home event')
        local data = calls.onParseStoreCreateHome[1][1]
        eq(#data.banners, 5, 'banners')
        eq(data.banners[1].value, 9, 'type 1 value')
        eq(data.banners[2].text1, 'top'); eq(data.banners[2].text2, 'bottom')
        eq(data.banners[3].value, 4, 'type 3 value')
        eq(data.banners[4].offerId, 77, 'type 4 offer'); eq(data.banners[4].sortOrder, 1, 'sort'); eq(data.banners[4].source, 2, 'source')
        eq(data.banners[5].text1, 'only', 'type 5 text')
        eq(data.bannerDelay, 6, 'delay')
        sentinelArrived(calls, 21, 22)
    end)

    -- 03-1 ---------------------------------------------------------------------------------------------------------
    test('03-1: 0xEE reads 0x3C, 0x50, 0x58 and 0x5A as 4 bytes, 0x02 as 8', function()
        local bytes = b8(0xEE) .. b8(0x3C) .. b32(111) .. b8(0xEE) .. b8(0x50) .. b32(222) ..
            b8(0xEE) .. b8(0x58) .. b32(333) .. b8(0xEE) .. b8(0x5A) .. b32(444) ..
            b8(0xEE) .. b8(0x02) .. b32(555) .. b32(0)
        local calls = parse(bytes .. sentinel(23, 24), { 'onResourcesBalanceChange' })
        local byType = {}
        for _, call in ipairs(calls.onResourcesBalanceChange) do byType[call[3]] = call[1] end
        eq(byType[0x3C], 111, 'npc storage trade')
        eq(byType[0x50], 222, 'wheel points')
        eq(byType[ResourceTypes.BOUNTY_REROLL_TOKENS], 333, 'bounty reroll tokens')
        eq(byType[ResourceTypes.ELITE_BOUNTY_POINTS], 444, 'elite bounty points')
        eq(byType[ResourceTypes.GUILD_BANK_BALANCE], 555, 'guild bank')
        sentinelArrived(calls, 23, 24)
    end)

    -- 03-2, 03-22, 03-27 -------------------------------------------------------------------------------------------
    test('03-27, 03-2: 0xC8 with looktype 0 has no item look; mode 0 reads the random mount', function()
        local bytes = b8(0xC8) .. b16(0) .. -- looktype 0, nothing else
            b16(0) .. b8(1) .. b8(2) .. b8(3) .. b8(4) .. -- mount and its colours
            b16(0) .. -- familiar
            b16(0) .. b16(0) .. b16(0) .. -- outfits, mounts, familiars
            b8(0) .. b8(1) .. b8(1) -- mode 0, mounted, random mount
        local calls = parse(bytes .. sentinel(25, 26), { 'onOutfitWindowMountState', 'onOutfitWindowMode' })
        eq(#calls.onOutfitWindowMountState, 1, 'mount state')
        eq(calls.onOutfitWindowMountState[1][1], true, 'mounted')
        eq(calls.onOutfitWindowMountState[1][2], true, 'random mount')
        eq(calls.onOutfitWindowMode[1][1], 0, 'mode')
        sentinelArrived(calls, 25, 26)
    end)

    test('03-2, 03-22: 0xC8 podium (mode 5) is read to the end', function()
        local bytes = b8(0xC8) .. b16(128) .. b8(1) .. b8(2) .. b8(3) .. b8(4) .. b8(3) ..
            b16(0) .. b8(0) .. b8(0) .. b8(0) .. b8(0) ..
            b16(0) ..
            b16(0) .. b16(0) .. b16(0) ..
            b8(5) .. b8(0) .. -- mode 5, not mounted
            b16(1) .. b16(10) .. b16(20) .. -- one pair
            pos(100, 200, 7) .. b16(1234) .. b8(2) .. b8(1) .. b8(0) .. b8(3)
        local calls = parse(bytes .. sentinel(27, 28), { 'onOutfitWindowMode' })
        eq(#calls.onOutfitWindowMode, 1, 'mode event')
        local args = calls.onOutfitWindowMode[1]
        eq(args[1], 5, 'mode')
        eq(#args[3], 1, 'pairs'); eq(args[3][1][1], 10, 'pair first'); eq(args[3][1][2], 20, 'pair second')
        eq(args[4].x, 100, 'podium x'); eq(args[4].y, 200, 'podium y'); eq(args[4].z, 7, 'podium z')
        eq(args[5], 1234, 'podium item'); eq(args[6], 2, 'stackpos')
        eq(args[7], true, 'visible'); eq(args[8], false, 'show outfit'); eq(args[9], 3, 'direction')
        sentinelArrived(calls, 27, 28)
    end)

    -- 0xC8 with the OTCR feature 118 on: the provisional Canary layout of phase 1 was removed in phase 3; the
    -- Canary sends the official 0xC8 and the OTCR block after its end. tests/lua/fase3_protocolo checks it (official
    -- with and without the feature 118, podium mode 5, hireling mode 3 and looktype 0)

    -- 03-4, 05-7 ---------------------------------------------------------------------------------------------------
    test('03-4: 0x7B count is u16 (258 goods)', function()
        local bytes = b8(0x7B) .. b16(258)
        for _ = 1, 258 do bytes = bytes .. b16(GOLD) .. b16(1) end
        local calls = parse(bytes .. sentinel(29, 30), { 'onPlayerGoods' })
        eq(#calls.onPlayerGoods, 1, 'goods event')
        eq(#calls.onPlayerGoods[1][2], 258, 'goods')
        sentinelArrived(calls, 29, 30)
    end)

    -- 03-5 ---------------------------------------------------------------------------------------------------------
    test('03-5: 0xA0 does not reset the total capacity', function()
        assert(player, 'no local player (login under way expected)')
        player:setTotalCapacity(5000)
        local bytes = b8(0xA0) .. b32(150) .. b32(200) .. b32(120000) .. b64(1000) .. b16(8) .. b16(50) ..
            b16(100) .. b16(0) .. b16(0) .. b16(100) .. -- experience rates
            b32(40) .. b32(50) .. b8(100) .. b16(2520) .. b16(220) .. b16(0) .. b16(0) .. b16(0) .. b8(0) ..
            b32(0) .. b32(0) .. -- mana shield
            b16(0) .. b16(0) .. b16(0) -- three u16 at the end of the official layout
        parse(bytes)
        eq(player:getTotalCapacity(), 5000, 'total capacity')
        eq(player:getFreeCapacity(), 1200, 'free capacity')
    end)

    -- 03-9 ---------------------------------------------------------------------------------------------------------
    test('03-9: 0x76 item inspection reads every entry; the window gets the first one', function()
        local bytes = b8(0x76) .. b8(0) .. b8(0) .. b32(0) .. b8(2) ..
            bstr('first') .. b16(GOLD) .. b8(5) .. b8(0) .. b8(1) .. bstr('k') .. bstr('v') ..
            bstr('second') .. b16(GOLD) .. b8(6) .. b8(1) .. b16(10) .. b8(0)
        local calls = parse(bytes .. sentinel(31, 32), { 'onParseItemDetail' })
        eq(#calls.onParseItemDetail, 1, 'detail events')
        eq(calls.onParseItemDetail[1][1].name, 'first', 'name')
        sentinelArrived(calls, 31, 32)
    end)

    -- 11-20, 13-7 --------------------------------------------------------------------------------------------------
    test('11-20: two 0x2B in a row both reach the analyser, with the names', function()
        local function analyser(withNames)
            local out = b8(0x2B) .. b32(60) .. b32(0x10000002) .. b8(0) .. b8(1) ..
                b32(0x10000002) .. b8(1) .. b64(10) .. b64(20) .. b64(30) .. b64(40)
            if withNames then
                return out .. b8(1) .. b8(1) .. b32(0x10000002) .. bstr('Leader')
            end
            return out .. b8(0)
        end
        local calls = parse(analyser(false) .. analyser(true) .. sentinel(33, 34), { 'onPartyAnalyzer' })
        eq(#calls.onPartyAnalyzer, 2, 'analyser events')
        eq(#calls.onPartyAnalyzer[2][5], 1, 'names in the second')
        sentinelArrived(calls, 33, 34)
    end)

    -- 09-3 ---------------------------------------------------------------------------------------------------------
    test('09-3: 0x87 fusion entry holds a list of items (tier only when classified)', function()
        local item = classifiedItem()
        local bytes = b8(0x87) .. b16(1) ..
            b8(2) .. b16(item) .. b8(2) .. b16(5) .. b16(GOLD) .. b16(7) ..
            b16(0) .. b8(0) .. b8(0) .. b8(225) -- convergence fusion, transfers, convergence transfers, dust limit level
        local calls = parse(bytes .. sentinel(35, 36), { 'onOpenForge' })
        eq(#calls.onOpenForge, 1, 'forge event')
        local data = calls.onOpenForge[1][1]
        eq(#data.fusionItems, 1, 'fusion items')
        eq(data.fusionItems[1].id, item, 'id'); eq(data.fusionItems[1].tier, 2, 'tier'); eq(data.fusionItems[1].count, 5)
        eq(data.dustLimitLevel, 225, 'level'); eq(getForgeDustLimit(data.dustLimitLevel), 4600, 'limit')
        sentinelArrived(calls, 35, 36)
    end)

    test('09-1: 0x86 is four tables and the level of the dust limit', function()
        local bytes = b8(0x86) .. b8(1) .. b8(4) .. b8(1) .. b8(0) .. b64(5000) .. -- class 4, tier 0
            b8(1) .. b8(1) .. b8(2) .. -- tier 1: 2 cores
            b8(1) .. b8(0) .. b64(55) .. b8(1) .. b8(1) .. b64(65) .. b8(13)
        local calls = parse(bytes .. sentinel(35, 37), { 'forgeData' })
        eq(#calls.forgeData, 1, 'forge data event')
        local data = calls.forgeData[1][1]
        eq(data.classPrices[1].tiers[1].price, 5000, 'price'); eq(data.fusionGrades[1].exaltedCores, 2, 'cores')
        eq(data.convergenceFusionPrices[1].price, 55); eq(data.convergenceTransferPrices[1].price, 65)
        eq(data.dustLimitLevel, 13, 'level'); eq(getForgeDustLimit(13), 360, 'limit'); eq(getForgeDustLimit(0), 100, 'first')
        sentinelArrived(calls, 35, 37)
    end)

    -- N2 (09) ------------------------------------------------------------------------------------------------------
    test('N2: 0x8A reads the tier only for a classified item', function()
        local item = classifiedItem()
        local bytes = b8(0x8A) .. b8(0) .. b8(0) .. b8(1) ..
            b16(GOLD) .. -- left, no tier
            b16(item) .. b8(3) .. -- right with tier
            b8(4) .. b16(item) .. b8(2) -- bonus 4: item and tier
        local calls = parse(bytes .. sentinel(37, 38), { 'forgeResultData' })
        eq(#calls.forgeResultData, 1, 'result event')
        local result = calls.forgeResultData[1][1]
        eq(result.rightItemId, item, 'right'); eq(result.rightTier, 3, 'right tier')
        eq(result.leftItemId, item, 'bonus item'); eq(result.leftTier, 2, 'bonus tier')
        sentinelArrived(calls, 37, 38)
    end)

    -- 09-6 ---------------------------------------------------------------------------------------------------------
    test('09-6: 0xEB type 0 has the bool and both lists', function()
        local bytes = b8(0xEB) .. b8(0) .. b8(1) .. b16(0) .. b32(2) .. b16(GOLD) .. b16(5) .. b16(GOLD) .. b16(1)
        local calls = parse(bytes .. sentinel(39, 40), { 'onOpenImbuementWindow' })
        eq(#calls.onOpenImbuementWindow, 1, 'window event')
        eq(calls.onOpenImbuementWindow[1][1], true, 'empty scrolls')
        eq(#calls.onOpenImbuementWindow[1][3], 2, 'needed items')
        sentinelArrived(calls, 39, 40)
    end)

    test('09-6: 0xEB type 2 and an unknown type read the lists', function()
        local bytes = b8(0xEB) .. b8(2) .. b8(0) .. b8(1) .. b8(0) .. b16(0) .. b32(0) ..
            b8(0xEB) .. b8(7) .. b8(0) .. b16(0) .. b32(0)
        local calls = parse(bytes .. sentinel(41, 42), { 'onImbuementScroll' })
        eq(#calls.onImbuementScroll, 1, 'scroll event')
        sentinelArrived(calls, 41, 42)
    end)

    -- 10-17 --------------------------------------------------------------------------------------------------------
    test('10-17: 0x5B unknown subtype drops the rest without breaking the next message', function()
        local calls = parse(b8(0x5B) .. b8(9) .. b8(1) .. b8(2) .. sentinel(43, 44))
        eq(#calls.sentinel, 0, 'the rest is dropped')
        sentinelArrived(parse(sentinel(45, 46)), 45, 46)
    end)

    test('0x5B bounty: the mode of the daily token reaches the window', function()
        for mode = 0, 2 do
            local bytes = b8(0x5B) .. b8(0) .. b8(0) .. b8(3) .. b8(mode) .. b8(1) .. b8(0)
            for _ = 1, 4 do bytes = bytes .. b16(1) .. b8(0) .. b16(5) end
            local calls = parse(bytes .. b8(0) .. b8(10) .. sentinel(49, 50), { 'onBountyTaskData' })
            sentinelArrived(calls, 49, 50)
            local header = calls.onBountyTaskData[1][1]
            eq(header.rerollMode, mode, 'mode'); eq(header.claimDaily, mode == 0 and 1 or 0, 'claim')
        end
    end)

    -- N-1 (10) -----------------------------------------------------------------------------------------------------
    test('N-1: 0xD0 any value other than 0 is the full list', function()
        local bytes = b8(0xD0) .. b8(2) .. b8(5) .. b8(1) .. b16(301) .. b16(30) .. bstr('Quest') .. bstr('Mission') ..
            bstr('Description')
        local calls = parse(bytes .. sentinel(47, 48), { 'onQuestTracker', 'onUpdateQuestTracker' })
        eq(#calls.onQuestTracker, 1, 'full list')
        eq(#calls.onUpdateQuestTracker, 0, 'no single entry')
        eq(#calls.onQuestTracker[1][2], 1, 'missions')
        sentinelArrived(calls, 47, 48)
    end)

    -- 14-1 ---------------------------------------------------------------------------------------------------------
    test('14-1: 0xED reads the extra u8 (0x5A) and u32 (0x50)', function()
        local bytes = b8(0xED) .. b8(0x5A) .. bstr('a') .. b8(7) ..
            b8(0xED) .. b8(0x50) .. bstr('b') .. b32(1234) ..
            b8(0xED) .. b8(0x14) .. bstr('c')
        local calls = parse(bytes .. sentinel(49, 50), { 'onServerError' })
        eq(#calls.onServerError, 3, 'errors')
        eq(calls.onServerError[1][3], 7, 'u8 extra')
        eq(calls.onServerError[2][3], 1234, 'u32 extra')
        eq(calls.onServerError[3][2], 'c', 'plain text')
        sentinelArrived(calls, 49, 50)
    end)

    -- 14-3 ---------------------------------------------------------------------------------------------------------
    test('14-3: 0x1A 0x00 allows bug reports, 0x01 turns them off', function()
        parse(b8(0x1A) .. b8(0))
        eq(g_game.canReportBugs(), true, '0x00')
        parse(b8(0x1A) .. b8(1))
        eq(g_game.canReportBugs(), false, '0x01')
    end)

    -- 04-27 --------------------------------------------------------------------------------------------------------
    test('04-27: 0xF5 four byte count keeps the low bits of the first byte', function()
        assert(player, 'no local player (login under way expected)')
        parse(b8(0xF5) .. b16(1) .. b16(GOLD) .. b8(0) .. b8(0x81) .. b8(2) .. b8(3) .. b8(4))
        eq(player:getInventoryCount(GOLD, 0), 16909060, 'count')
    end)

    -- 05-8 ---------------------------------------------------------------------------------------------------------
    test('05-8: 0xAA modes 12 and 6 have no extra field, 7 has the channel, unknown modes do not throw', function()
        local function talk(mode, text, extra)
            return b8(0xAA) .. b32(0) .. bstr('Bob') .. b16(10) .. b8(mode) .. (extra or '') .. bstr(text)
        end
        local bytes = talk(12, 'to npc') .. talk(6, 'management') .. talk(7, 'channel', b16(5)) .. talk(45, 'unknown') ..
            talk(1, 'say', pos(100, 100, 7))
        local calls = parse(bytes .. sentinel(51, 52), { 'onTalk' })
        eq(#calls.onTalk, 5, 'talks')
        eq(calls.onTalk[1][4], 'to npc'); eq(calls.onTalk[2][4], 'management')
        eq(calls.onTalk[3][4], 'channel'); eq(calls.onTalk[3][5], 5, 'channel id')
        eq(calls.onTalk[4][4], 'unknown'); eq(calls.onTalk[5][4], 'say')
        sentinelArrived(calls, 51, 52)
    end)

    -- 05-17 --------------------------------------------------------------------------------------------------------
    test('05-17: 0xB4 with a mode this client does not know reads the text and goes on', function()
        sentinelArrived(parse(b8(0xB4) .. b8(45) .. bstr('unknown mode') .. sentinel(53, 54)), 53, 54)
    end)

    -- 06-1, 06-3, 06-13 --------------------------------------------------------------------------------------------
    test('06-1: 0xF9 empty answer still says the request type', function()
        local calls = parse(b8(0xF9) .. b8(1) .. b32(0) .. b32(0) .. sentinel(55, 56), { 'onMarketBrowse' })
        eq(#calls.onMarketBrowse, 1, 'browse event')
        eq(calls.onMarketBrowse[1][3], 1, 'request type')
        sentinelArrived(calls, 55, 56)
    end)

    test('06-3, 06-13: 0xF9 item browse gives the item and its tier to the offers', function()
        local item = classifiedItem()
        local bytes = b8(0xF9) .. b8(3) .. b16(item) .. b8(4) .. b32(0) .. b32(1) ..
            b32(1700000000) .. b16(1) .. b16(2) .. b64(5000) .. bstr('Seller')
        local calls = parse(bytes .. sentinel(57, 58), { 'onMarketBrowse' })
        eq(#calls.onMarketBrowse, 1, 'browse event')
        local args = calls.onMarketBrowse[1]
        eq(args[3], 3, 'request type'); eq(args[4], item, 'item'); eq(args[5], 4, 'tier')
        eq(#args[1], 1, 'offers'); eq(args[1][1][9], 4, 'offer tier'); eq(args[2][1], 'Seller', 'seller')
        sentinelArrived(calls, 57, 58)
    end)

    -- 08-7, 08-8, 08-9, 08-17 --------------------------------------------------------------------------------------
    test('08-17: 0xDA type 5 (achievements) is read to the end', function()
        local bytes = b8(0xDA) .. b8(5) .. b8(0) .. b16(100) .. b16(1) .. b16(2) ..
            b16(1) .. b32(1700000000) .. b8(0) ..
            b16(2) .. b32(1700000001) .. b8(1) .. bstr('Secret') .. bstr('desc') .. b8(3)
        sentinelArrived(parse(bytes .. sentinel(59, 0)), 59, 0)
    end)

    test('08-8: 0xDA type 8 hireling outfits are string16 + u8', function()
        local bytes = b8(0xDA) .. b8(8) .. b8(0) .. b32(10) .. b32(20) ..
            b8(1) .. bstr('Twist of Fate') .. b8(1) ..
            b8(3) .. b8(2) .. b8(1) .. b8(0) .. b8(1) .. b8(2) .. -- prey slots, wildcards, weekly, instant, charm, hirelings
            b8(1) .. b8(5) .. -- hireling skills
            b8(1) .. bstr('Butler') .. b8(1) .. -- hireling outfits
            b16(1) .. b16(1234) .. bstr('Bed') .. b8(2) -- house items
        local calls = parse(bytes .. sentinel(1, 3), { 'onParseCyclopediaStoreSummary' })
        eq(#calls.onParseCyclopediaStoreSummary, 1, 'summary event')
        local houseItems = calls.onParseCyclopediaStoreSummary[1][11]
        eq(#houseItems, 1, 'house items'); eq(houseItems[1][2], 'Bed', 'house item name')
        sentinelArrived(calls, 1, 3)
    end)

    test('08-7: 0xDA type 10 reads nothing more when the first bool is 0', function()
        local bytes = b8(0xDA) .. b8(10) .. b8(0) .. b8(0) ..
            b8(0xDA) .. b8(10) .. b8(0) .. b8(1) .. b8(1) .. b8(0) .. bstr('Squire') .. b8(1) .. b32(5) .. bstr('Badge')
        local calls = parse(bytes .. sentinel(2, 3), { 'onParseCyclopediaCharacterBadges' })
        eq(#calls.onParseCyclopediaCharacterBadges, 2, 'badge events')
        eq(calls.onParseCyclopediaCharacterBadges[1][4], '', 'no title')
        eq(calls.onParseCyclopediaCharacterBadges[2][4], 'Squire', 'title')
        eq(#calls.onParseCyclopediaCharacterBadges[2][5], 1, 'badges')
        sentinelArrived(calls, 2, 3)
    end)

    test('08-9: 0xDA type 11 titles carry the u8 id', function()
        local bytes = b8(0xDA) .. b8(11) .. b8(0) .. b8(1) .. b8(1) ..
            b8(1) .. bstr('Title') .. bstr('desc') .. b8(1) .. b8(0)
        sentinelArrived(parse(bytes .. sentinel(4, 3)), 4, 3)
    end)

    test('08-17: 0xC3 reads the bool only for an accepted bid', function()
        local bytes = b8(0xC3) .. b32(5) .. b8(1) .. b8(0) .. b8(1) ..
            b8(0xC3) .. b32(5) .. b8(1) .. b8(3) ..
            b8(0xC3) .. b32(5) .. b8(2) .. b8(0)
        sentinelArrived(parse(bytes .. sentinel(5, 3)), 5, 3)
    end)

    -- 12-1 ---------------------------------------------------------------------------------------------------------
    test('12-1: 0x5E gives the ability id; type 1 reaches the Lua with its two bytes', function()
        local bytes = b8(0x5E) .. b8(7) .. b8(0) .. b32(10) .. b32(20) .. b8(1) ..
            b8(0x5E) .. b8(7) .. b8(1) .. b8(3) .. b8(4)
        local calls = parse(bytes .. sentinel(6, 3), { 'onPassiveData', 'onPassiveCounter' })
        eq(#calls.onPassiveData, 1, 'data event')
        eq(calls.onPassiveData[1][1], 10, 'current'); eq(calls.onPassiveData[1][2], 20, 'max')
        eq(calls.onPassiveData[1][3], true, 'can decay'); eq(calls.onPassiveData[1][4], 7, 'ability id')
        eq(#calls.onPassiveCounter, 1, 'counter event')
        eq(calls.onPassiveCounter[1][1], 7, 'ability id'); eq(calls.onPassiveCounter[1][2], 3, 'current'); eq(calls.onPassiveCounter[1][3], 4, 'maximum')
        sentinelArrived(calls, 6, 3)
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
        scheduleEvent(function() g_app.exit() end, 300)
    end, 3000)
end

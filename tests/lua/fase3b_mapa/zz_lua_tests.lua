-- Phase 3 part 2 Cyclopedia Map offline tests (08-12). The bytes of each 0xDD are the ones the new Canary writes in
-- D:/OT SERVER/meu-server/canary/canary-main/data/libs/systems/cyclopedia_map.lua (function named in each test), in the
-- official 15.40 order (client.exe 0x1406693f0; pacotes 1540/servidor_para_cliente/cyclopedia/0xDD_CYCLOPEDIAMAPDATA.txt;
-- position = u16 x, u16 y, u8 z). 0xDB: client.exe 0x140687a10.
--   powershell -File tools\run_lua_tests.ps1 -Suite fase3b_mapa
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
    local ok, err = pcall(fn)
    report(name, ok, err)
end

local function eq(actual, expected, label)
    if actual ~= expected then
        error((label or 'value') .. ': expected ' .. tostring(expected) .. ', got ' .. tostring(actual), 2)
    end
end

-- message that hands out typed values in order and fails when the reader asks for another type
local function fakeMessage(values)
    local i = 0
    local msg = {}
    local function take(kind)
        i = i + 1
        local entry = values[i]
        if not entry then
            error('read past the end (' .. kind .. ' #' .. i .. ')', 3)
        end
        if entry[1] ~= kind then
            error('field #' .. i .. ': read ' .. kind .. ', written ' .. entry[1], 3)
        end
        return entry[2]
    end
    function msg:getU8() return take('u8') end
    function msg:getU16() return take('u16') end
    function msg:getU32() return take('u32') end
    function msg:getU64() return take('u64') end
    function msg:getString() return take('string') end
    function msg.consumed() return i == #values end
    return msg
end

local function pos(x, y, z)
    return { 'u16', x }, { 'u16', y }, { 'u8', z }
end

local function concat(...)
    local out = {}
    for _, part in ipairs({ ... }) do
        if type(part[1]) == 'table' then
            for _, v in ipairs(part) do
                out[#out + 1] = v
            end
        else
            out[#out + 1] = part
        end
    end
    return out
end

local function run()
    local cyclopedia = modules.game_cyclopedia
    assert(cyclopedia and cyclopedia.Cyclopedia, 'game_cyclopedia not loaded')
    local C = cyclopedia.Cyclopedia
    assert(C.readMapData and C.onMapDataPacket and C.applyMapData, 'map data reader missing')
    C.resetMapExploration()

    test('08-12 the 0xDD handler is registered', function()
        -- registerOpcode refuses a second callback: the map tab owns 0xDD
        local ok = pcall(ProtocolGame.registerOpcode, 0xDD, function() end)
        eq(ok, false, 'second registration')
    end)

    test('08-12 subtype 0 goes back to the C++ reader (marker)', function()
        local msg = fakeMessage({ { 'u8', 0 } })
        eq(C.onMapDataPacket(nil, msg), false, 'handled')
    end)

    test('08-12 unknown subtype 12 is not read (the C++ reader raises the error)', function()
        local msg = fakeMessage({ { 'u8', 12 } })
        eq(C.onMapDataPacket(nil, msg), false, 'handled')
        assert(msg.consumed(), 'only the subtype is read')
    end)

    -- CyclopediaMap.sendDiscoveryData: u16 n x {u16 area, u8 0, u8 percent}, u16 n x u16, u16 n x u16
    test('08-12 subtype 1 discovery data (sendDiscoveryData)', function()
        local msg = fakeMessage({ { 'u8', 1 },
            { 'u16', 2 }, { 'u16', 24 }, { 'u8', 0 }, { 'u8', 50 }, { 'u16', 5 }, { 'u8', 0 }, { 'u8', 255 },
            { 'u16', 1 }, { 'u16', 28 },
            { 'u16', 2 }, { 'u16', 101 }, { 'u16', 102 } })
        eq(C.onMapDataPacket(nil, msg), true, 'handled')
        assert(msg.consumed(), 'bytes left over or missing')
        local e = C.getMapExploration()
        eq(e.hasDiscovery, true, 'server supports exploration')
        eq(e.areas[24].percent, 0.5, 'Thais 50%')
        assert(e.areas[5].percent > 1, 'Dawnport not explorable (above 1)')
        eq(e.complete[28], true, 'complete subarea')
        eq(e.locked[101], true, 'locked subarea')
        eq(C.subareaState({ id = 28 }), 'complete', 'colour of a complete subarea')
        eq(C.subareaState({ id = 101 }), 'locked', 'colour of a locked subarea')
        eq(C.subareaState({ id = 29 }), 'unexplored', 'colour of an untouched subarea')
    end)

    -- CyclopediaMap.sendActiveRaid: position, u8
    test('08-12 subtype 2 active raid (sendActiveRaid)', function()
        local msg = fakeMessage(concat({ { 'u8', 2 } }, { pos(32369, 32241, 7) }, { { 'u8', 3 } }))
        eq(C.onMapDataPacket(nil, msg), true, 'handled')
        assert(msg.consumed(), 'bytes left over or missing')
        eq(C.getMapExploration().activeRaids['32369:32241:7'].kind, 3, 'raid kind')
    end)

    -- CyclopediaMap.sendImminentRaids: u16 + u8 (3 area, 4 subarea)
    test('08-12 subtypes 3 and 4 imminent raids (sendImminentRaids)', function()
        local a = fakeMessage({ { 'u8', 3 }, { 'u16', 24 }, { 'u8', 2 } })
        local b = fakeMessage({ { 'u8', 4 }, { 'u16', 29 }, { 'u8', 1 } })
        eq(C.onMapDataPacket(nil, a), true)
        eq(C.onMapDataPacket(nil, b), true)
        assert(a.consumed() and b.consumed(), 'bytes left over or missing')
        eq(C.getMapExploration().imminentAreas[24], 2, 'area raids')
        eq(C.getMapExploration().imminentSubareas[29], 1, 'subarea raids')
    end)

    -- CyclopediaMap.sendSubarea: u16, bool, u8 total, u8 n x {position, u8}
    test('08-12 subtype 5 subarea points of interest (sendSubarea)', function()
        local msg = fakeMessage(concat({ { 'u8', 5 }, { 'u16', 29 }, { 'u8', 0 }, { 'u8', 7 }, { 'u8', 2 } },
            { pos(32300, 32100, 7) }, { { 'u8', 0 } }, { pos(32310, 32110, 7) }, { { 'u8', 0 } }))
        eq(C.onMapDataPacket(nil, msg), true, 'handled')
        assert(msg.consumed(), 'bytes left over or missing')
        local info = C.getMapExploration().subareas[29]
        eq(info.total, 7, 'points')
        eq(#info.found, 2, 'found')
        eq(info.found[2].x, 32310, 'second point')
        eq(C.subareaState({ id = 29 }), 'inProgress', 'colour while discovering')
    end)

    -- CyclopediaMap.sendPassage: position, u8 n x u16
    test('08-12 subtype 6 passage (sendPassage)', function()
        local msg = fakeMessage(concat({ { 'u8', 6 } }, { pos(32350, 32220, 7) }, { { 'u8', 2 }, { 'u16', 28 }, { 'u16', 29 } }))
        eq(C.onMapDataPacket(nil, msg), true, 'handled')
        assert(msg.consumed(), 'bytes left over or missing')
        local passage = C.getMapExploration().passages['32350:32220:7']
        eq(#passage.subareas, 2, 'reachable subareas')
        local tooltip = C.passageTooltip(passage)
        eq(tooltip:find(tr('Passage to: %s', ''), 1, true), 1, 'official text: ' .. tooltip)
    end)

    -- CyclopediaMap.sendSubareaCreatures: u8 n x {u16, u8 n x {u16, bool, u8}}
    test('08-12 subtype 7 creatures of a subarea (sendSubareaCreatures)', function()
        local msg = fakeMessage({ { 'u8', 7 }, { 'u8', 1 }, { 'u16', 29 }, { 'u8', 2 },
            { 'u16', 35 }, { 'u8', 1 }, { 'u8', 0 }, { 'u16', 36 }, { 'u8', 0 }, { 'u8', 2 } })
        eq(C.onMapDataPacket(nil, msg), true, 'handled')
        assert(msg.consumed(), 'bytes left over or missing')
        local list = C.getMapExploration().creatures[29]
        eq(#list, 2, 'creatures')
        eq(list[1].flag, true, 'bool')
        eq(list[2].occurrence, 2, 'rare')
    end)

    -- CyclopediaMap.sendCreatureBestiary: u16 + bool
    test('08-12 subtype 8 creature in the Bestiary (sendCreatureBestiary)', function()
        local msg = fakeMessage({ { 'u8', 8 }, { 'u16', 35 }, { 'u8', 1 } })
        eq(C.onMapDataPacket(nil, msg), true, 'handled')
        assert(msg.consumed(), 'bytes left over or missing')
        eq(C.getMapExploration().bestiary[35], true, 'known')
    end)

    -- CyclopediaMap.sendDonations: u64, u8 n x {u16, bool, u64}
    test('08-12 subtype 9 donations (sendDonations)', function()
        local msg = fakeMessage({ { 'u8', 9 }, { 'u64', 1000000 }, { 'u8', 1 }, { 'u16', 24 }, { 'u8', 0 }, { 'u64', 250000 } })
        eq(C.onMapDataPacket(nil, msg), true, 'handled')
        assert(msg.consumed(), 'bytes left over or missing')
        local d = C.getMapExploration().donations
        eq(d.threshold, 1000000, 'threshold')
        eq(d.areas[24].donated, 250000, 'donated')
        eq(d.areas[24].won, false, 'won')
    end)

    -- CyclopediaMap.sendCurrentArea and sendExploringSubarea: u16
    test('08-12 subtypes 10 and 11 current area and subarea being discovered', function()
        local a = fakeMessage({ { 'u8', 10 }, { 'u16', 29 } })
        local b = fakeMessage({ { 'u8', 11 }, { 'u16', 29 } })
        eq(C.onMapDataPacket(nil, a), true)
        eq(C.onMapDataPacket(nil, b), true)
        assert(a.consumed() and b.consumed(), 'bytes left over or missing')
        eq(C.getMapExploration().currentArea, 29, 'current area')
        eq(C.getMapExploration().exploring, 29, 'exploring')
    end)

    test('08-12 a complete subarea (subtype 5 bool) turns green', function()
        local msg = fakeMessage({ { 'u8', 5 }, { 'u16', 30 }, { 'u8', 1 }, { 'u8', 7 }, { 'u8', 0 } })
        eq(C.onMapDataPacket(nil, msg), true)
        eq(C.subareaState({ id = 30 }), 'complete')
    end)

    test('08-12 game start forgets the exploration of the previous character', function()
        C.resetMapExploration()
        local e = C.getMapExploration()
        eq(e.hasDiscovery, false)
        eq(e.exploring, 0)
        eq(next(e.passages), nil, 'passages')
    end)

    -- 0xDB: u8 action, u16 (0 and 2) or u16 + u32 (1); read by CyclopediaMap.parseAction in the Canary
    test('08-12 0xDB actions in the official layout', function()
        local sent = {}
        local createOriginal = OutputMessage.create
        local protocolOriginal = g_game.getProtocolGame
        OutputMessage.create = function()
            local out = { bytes = {} }
            function out:addU8(v) self.bytes[#self.bytes + 1] = { 'u8', v } end
            function out:addU16(v) self.bytes[#self.bytes + 1] = { 'u16', v } end
            function out:addU32(v) self.bytes[#self.bytes + 1] = { 'u32', v } end
            return out
        end
        g_game.getProtocolGame = function()
            return { send = function(_, out) sent[#sent + 1] = out.bytes end }
        end
        local ok, err = pcall(function()
            C.sendMapAction(0, 29)
            C.sendMapAction(1, 24, 123456789)
            C.sendMapAction(2, 29)
        end)
        OutputMessage.create = createOriginal
        g_game.getProtocolGame = protocolOriginal
        assert(ok, err)
        eq(#sent, 3, 'packets')
        local start, donate, reset = sent[1], sent[2], sent[3]
        eq(#start, 3, 'start size')
        eq(start[1][2], 0xDB, 'opcode')
        eq(start[2][2], 0, 'start action')
        eq(start[3][1], 'u16', 'subarea type')
        eq(start[3][2], 29, 'subarea')
        eq(#donate, 4, 'donate size')
        eq(donate[2][2], 1, 'donate action')
        eq(donate[3][2], 24, 'area')
        eq(donate[4][1], 'u32', 'gold type')
        eq(donate[4][2], 123456789, 'gold')
        eq(#reset, 3, 'reset size')
        eq(reset[2][2], 2, 'reset action')
    end)

    C.resetMapExploration()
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

-- Phase 3 part 2 Cyclopedia Map offline tests (08-12). The bytes of each 0xDD are the ones the new Canary writes in
-- data/libs/systems/cyclopedia_map.lua (function named in each test), in the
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

-- the open tab: boxes, marks and lists made from the packets
local function runScreen(cyclopedia, C)
    local controller = cyclopedia.controllerCyclopedia
    g_minimap.saveOtmm = function() end
    modules.game_interface.getRootPanel():show()
    local sent = {}
    local sendOriginal = C.sendMapAction
    C.sendMapAction = function(action, id) sent[#sent + 1] = action .. ':' .. id end
    local openedCreature
    local openOriginal = C.openBestiaryCreatureDetail
    C.openBestiaryCreatureDetail = function(race) openedCreature = race end
    local function find(id) return controller.ui:recursiveGetChildById(id) end
    local function packet(...) return C.onMapDataPacket(nil, fakeMessage(concat(...))) end
    local function mark(tooltip)
        for _, widget in ipairs(find('minimap'):getChildren()) do
            if widget.pos and widget:getTooltip() == tooltip then return widget end
        end
    end

    local data = cyclopedia.CyclopediaMapData.get(1540)
    local city, outside
    for _, area in pairs(data.areas) do
        if area.name == 'Thais City' then city = area elseif area.name == 'Thais Surroundings' then outside = area end
    end
    local thais = city.parent
    local function discovery(grade, percent, unlocked, unlockable)
        local function ids(list)
            local out = { { 'u16', #list } }
            for _, id in ipairs(list) do out[#out + 1] = { 'u16', id } end
            return out
        end
        packet({ { 'u8', 1 }, { 'u16', 1 }, { 'u16', thais.id }, { 'u8', grade }, { 'u8', percent } }, ids(unlocked), ids(unlockable))
    end

    cyclopedia.show('map')
    C.focusMap({ x = 32369, y = 32241, z = 7 })
    controller.ui:show()
    controller.ui:raise()
    local panel = find('SubareaBase')
    local box = panel.Content
    local shown = function(id) return box:recursiveGetChildById(id):isExplicitlyVisible() end

    test('tab: selecting a subarea asks for its points, and the box waits for them', function()
        discovery(0, 0, {}, { city.id, outside.id })
        C.selectSubarea({ x = 32369, y = 32241, z = 7 })
        eq(sent[1], '2:' .. city.id, 'RETRIEVE_SUBAREA_EXPLORATION_PROGRESS')
        eq(box.AreaName:getText(), thais.name)
        eq(box.SubareaName:getText(), 'Thais City')
        eq(shown('PointsOfInterest'), false, 'bar before the answer')
        eq(shown('NotDiscoverable'), false, 'text')
        eq(shown('DonateRow'), false, 'donation without data')
        packet({ { 'u8', 5 }, { 'u16', city.id }, { 'u8', 0 }, { 'u8', 7 }, { 'u8', 0 } })
        eq(box.PointsOfInterest.label:getText(), '0 / 7')
        eq(shown('ResetPointsButton'), false, 'only for the subarea being discovered')
        eq(box.AreaProgress.label:getText(), '0%')
    end)

    test('tab: Donation Overview on the label of the donations', function()
        local function donations(list)
            local rows = {}
            for _, d in ipairs(list) do
                rows[#rows + 1] = { 'u16', d[1] }; rows[#rows + 1] = { 'u8', 0 }; rows[#rows + 1] = { 'u64', d[2] }
            end
            packet({ { 'u8', 9 }, { 'u64', 1000000 }, { 'u8', #list } }, rows)
            return box:recursiveGetChildById('RespawnLabel'):getTooltip()
        end
        local other
        for _, area in pairs(data.areas) do
            if area.type == 1 and area ~= thais then other = area; break end
        end
        eq(donations({ { thais.id, 0 }, { other.id, 0 } }), tr('No donations yet.'))
        eq(donations({ { thais.id, 1500 }, { other.id, 2500000 } }),
            tr('Donation Overview:') .. '\n' .. other.name .. ': 2,500,000\n' .. thais.name .. ': 1,500')
        C.getMapExploration().donations = nil
    end)

    test('tab: subarea being discovered, points on the map and reset', function()
        packet({ { 'u8', 5 }, { 'u16', city.id }, { 'u8', 1 }, { 'u8', 7 }, { 'u8', 2 } },
            { pos(32360, 32230, 7) }, { { 'u8', 1 } }, { pos(32380, 32250, 7) }, { { 'u8', 1 } })
        eq(box.PointsOfInterest.label:getText(), '2 / 7')
        eq(shown('ResetPointsButton'), true, 'reset')
        assert(mark(tr('Discovered point of interest')), 'point on the map')
        box.ResetPointsButton.onClick()
        local yes
        for _, w in ipairs(rootWidget:recursiveGetChildren()) do
            if w:getText() == tr('Yes') and w:isVisible() then yes = w end
        end
        signalcall(yes.onClick, yes)
        eq(sent[2], '0:' .. city.id, 'RESET_VIEWPOINTS')
    end)

    test('tab: NPCs only from the first grade on', function()
        find('MarkList'):getChildById('npc'):setChecked(true)
        local npc
        for _, n in ipairs(data.npcs) do
            if n.pos.z == 7 and n.area == city.id then npc = n break end
        end
        assert(npc, 'an NPC of the city')
        eq(mark(npc.name), nil, '0%')
        discovery(1, 30, {}, { city.id, outside.id })
        assert(mark(npc.name), '30%')
    end)

    test('tab: raids on the map and on the names', function()
        packet({ { 'u8', 2 } }, { pos(32390, 32220, 7) }, { { 'u8', 0 } })
        assert(mark(tr('Active raid')), 'active raid')
        packet({ { 'u8', 4 }, { 'u16', city.id }, { 'u8', 1 } })
        assert(mark(tr('%s has %s imminent raid', 'Thais City', 1)), 'one raid')
        packet({ { 'u8', 4 }, { 'u16', city.id }, { 'u8', 2 } })
        assert(mark(tr('%s has %s imminent raids', 'Thais City', 2)), 'two raids')
        packet({ { 'u8', 3 }, { 'u16', thais.id }, { 'u8', 2 } })
    end)

    test('tab: creatures of a complete subarea, known and unknown', function()
        discovery(3, 100, { city.id, outside.id }, {})
        packet({ { 'u8', 7 }, { 'u8', 2 },
            { 'u16', city.id }, { 'u8', 7 },
            { 'u16', 35 }, { 'u8', 1 }, { 'u8', 0 }, { 'u16', 21 }, { 'u8', 1 }, { 'u8', 0 }, { 'u16', 56 }, { 'u8', 0 }, { 'u8', 0 },
            { 'u16', 45 }, { 'u8', 1 }, { 'u8', 0 }, { 'u16', 43 }, { 'u8', 1 }, { 'u8', 0 },
            { 'u16', 34 }, { 'u8', 0 }, { 'u8', 1 }, { 'u16', 39 }, { 'u8', 1 }, { 'u8', 2 },
            { 'u16', outside.id }, { 'u8', 1 }, { 'u16', 27 }, { 'u8', 1 }, { 'u8', 0 } })
        eq(box.PointsOfInterest.label:getText(), tr('Complete'))
        eq(shown('ResetPointsButton'), false, 'reset')
        local texts, cells = {}, {}
        for _, w in ipairs(box.Creatures:getChildren()) do
            if w.race then cells[#cells + 1] = w else texts[#texts + 1] = w:getText() end
        end
        eq(table.concat(texts, ' '), table.concat({ tr('Common:'), tr('Rare:'), tr('Varying:') }, ' '))
        eq(#cells, 7)
        eq(cells[5]:getMarginTop() - cells[1]:getMarginTop(), 34, 'four in a row')
        eq(cells[1].Button:isEnabled(), true, 'known')
        eq(cells[3].Button:isEnabled(), false, 'unknown')
        packet({ { 'u8', 8 }, { 'u16', 56 }, { 'u8', 1 } })
        eq(box.Creatures:getChildren()[4].Button:isEnabled(), true, 'revealed by the first kill')
        assert(panel:getHeight() > 250, 'the panel grows: ' .. panel:getHeight())
    end)

    test('tab: box of a creature whose idle sprite is smaller than the walking one', function()
        local box = g_things.getThingType(g_things.getRaceData(1503).outfit.type, ThingCategoryCreature):getIdleBoundingBox(South)
        assert(box.x >= 32 and box.y >= 32, 'orc cultist: ' .. box.x .. ',' .. box.y)
    end)

    test('tab: passage selected', function()
        packet({ { 'u8', 6 } }, { pos(32341, 32215, 7) }, { { 'u8', 1 }, { 'u16', outside.id } })
        local flag = mark(C.passageTooltip(C.getMapExploration().passages['32341:32215:7']))
        assert(flag, 'passage mark')
        C.selectPassage('32341:32215:7')
        eq(panel:getText(), tr('Passage'))
        eq(shown('AreaName'), false, 'area name')
        eq(box.Creatures:getChildren()[1]:getText(), 'Thais Surroundings')
        eq(box.Creatures:getChildCount(), 3, 'name, category and one creature')
    end)

    test('tab: speed bonus in the help', function()
        packet({ { 'u8', 11 }, { 'u16', 145 } })
        assert(find('InfoIcon'):getTooltip():find('145', 1, true), find('InfoIcon'):getTooltip())
    end)

    local scroll = find('MapScrollBar')
    scroll:setValue(scroll:getMaximum())
    scheduleEvent(function() g_app.doScreenshot('wtest_map_passage.png') end, 700)
    scheduleEvent(function()
        C.selectSubarea({ x = 32369, y = 32241, z = 7 })
        scheduleEvent(function() scroll:setValue(scroll:getMaximum()) end, 100)
    end, 1000)
    scheduleEvent(function() g_app.doScreenshot('wtest_map_subarea.png') end, 1900)
    scheduleEvent(function()
        test('tab: a click on a creature opens its Bestiary page', function()
            local cell = box.Creatures:getChildren()[2]
            cell.Button.onClick(cell.Button)
        end)
    end, 2100)
    scheduleEvent(function()
        test('tab: Bestiary of the creature', function() eq(openedCreature, 35) end)
        C.sendMapAction, C.openBestiaryCreatureDetail = sendOriginal, openOriginal
        controller.ui:hide()
    end, 2500)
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

    -- CyclopediaMap.sendDiscoveryData: u16 n x {u16 area, u8 grade, u8 percent}, u16 n x u16 unlocked, u16 n x u16 unlockable
    test('08-12 subtype 1 discovery data (sendDiscoveryData)', function()
        local msg = fakeMessage({ { 'u8', 1 },
            { 'u16', 2 }, { 'u16', 24 }, { 'u8', 1 }, { 'u8', 50 }, { 'u16', 5 }, { 'u8', 0 }, { 'u8', 255 },
            { 'u16', 1 }, { 'u16', 28 },
            { 'u16', 2 }, { 'u16', 101 }, { 'u16', 102 } })
        eq(C.onMapDataPacket(nil, msg), true, 'handled')
        assert(msg.consumed(), 'bytes left over or missing')
        local e = C.getMapExploration()
        eq(e.hasDiscovery, true, 'server supports exploration')
        eq(e.areas[24].percent, 0.5, 'Thais 50%')
        assert(e.areas[5].percent > 1, 'Dawnport not explorable (above 1)')
        eq(e.complete[28], true, 'complete subarea')
        eq(e.areas[24].grade, 1, 'EXPLORE_GRADE_ONE')
        eq(e.unlockable[101], true, 'subarea that can be discovered')
        eq(C.subareaState({ id = 28 }), 'complete', 'colour of a complete subarea')
        eq(C.subareaState({ id = 101, image = {} }), 'unexplored', 'colour of a subarea that can be discovered')
        eq(C.subareaState({ id = 29, image = {} }), 'locked', 'outside the two lists: cannot be discovered')
    end)

    -- CyclopediaMap.sendActiveRaid: position, u8 RAID_CHANGE_ADD (0) or RAID_CHANGE_REMOVE (1)
    test('08-12 subtype 2 adds and removes an active raid (sendActiveRaid)', function()
        local msg = fakeMessage(concat({ { 'u8', 2 } }, { pos(32369, 32241, 7) }, { { 'u8', 0 } }))
        eq(C.onMapDataPacket(nil, msg), true, 'handled')
        assert(msg.consumed(), 'bytes left over or missing')
        eq(C.getMapExploration().activeRaids['32369:32241:7'].x, 32369, 'raid')
        C.onMapDataPacket(nil, fakeMessage(concat({ { 'u8', 2 } }, { pos(32369, 32241, 7) }, { { 'u8', 1 } })))
        eq(C.getMapExploration().activeRaids['32369:32241:7'], nil, 'raid over')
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

    -- CyclopediaMap.sendSubarea: u16, bool current, u8 total, u8 n x {position, u8 VIEWPOINT_TYPE (0 close, 1 reached)}
    test('08-12 subtype 5 subarea points of interest (sendSubarea)', function()
        C.getMapExploration().unlockable[29] = true
        local msg = fakeMessage(concat({ { 'u8', 5 }, { 'u16', 29 }, { 'u8', 1 }, { 'u8', 7 }, { 'u8', 3 } },
            { pos(32300, 32100, 7) }, { { 'u8', 1 } }, { pos(32310, 32110, 7) }, { { 'u8', 1 } },
            { pos(32320, 32120, 7) }, { { 'u8', 0 } }))
        eq(C.onMapDataPacket(nil, msg), true, 'handled')
        assert(msg.consumed(), 'bytes left over or missing')
        local e = C.getMapExploration()
        eq(e.subareas[29].total, 7, 'points')
        eq(#e.subareas[29].found, 2, 'only the reached ones count')
        eq(e.subareas[29].found[2].x, 32310, 'second point')
        eq(e.exploring, 29, 'the bool makes it the one being discovered')
        eq(C.subareaState({ id = 29, image = {} }), 'inProgress', 'colour while discovering')
        -- the answer about another one (selected on the map) does not change it
        C.onMapDataPacket(nil, fakeMessage({ { 'u8', 5 }, { 'u16', 30 }, { 'u8', 0 }, { 'u8', 7 }, { 'u8', 0 } }))
        eq(e.exploring, 29, 'still the same')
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

    -- CyclopediaMap.sendSubareaCreatures: u8 n x {u16, u8 n x {u16 race, bool known, u8 occurrence}}
    test('08-12 subtype 7 creatures of a subarea (sendSubareaCreatures)', function()
        local msg = fakeMessage({ { 'u8', 7 }, { 'u8', 1 }, { 'u16', 29 }, { 'u8', 2 },
            { 'u16', 35 }, { 'u8', 1 }, { 'u8', 0 }, { 'u16', 36 }, { 'u8', 0 }, { 'u8', 2 } })
        eq(C.onMapDataPacket(nil, msg), true, 'handled')
        assert(msg.consumed(), 'bytes left over or missing')
        local list = C.getMapExploration().creatures[29]
        eq(#list, 2, 'creatures')
        eq(list[1].known, true, 'known')
        eq(list[2].occurrence, 2, 'varying')
        eq(C.getMapExploration().bestiary[36], false, 'silhouette')
    end)

    -- ProtocolGame::sendCyclopediaMapMonster: u16 + bool
    test('08-12 subtype 8 creature in the Bestiary (sendCyclopediaMapMonster)', function()
        local msg = fakeMessage({ { 'u8', 8 }, { 'u16', 36 }, { 'u8', 1 } })
        eq(C.onMapDataPacket(nil, msg), true, 'handled')
        assert(msg.consumed(), 'bytes left over or missing')
        eq(C.getMapExploration().bestiary[36], true, 'known')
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

    -- CyclopediaMap.sendCurrentArea and sendExplorationReward: u16
    test('08-12 subtypes 10 and 11 current area and speed bonus', function()
        local a = fakeMessage({ { 'u8', 10 }, { 'u16', 29 } })
        local b = fakeMessage({ { 'u8', 11 }, { 'u16', 105 } })
        eq(C.onMapDataPacket(nil, a), true)
        eq(C.onMapDataPacket(nil, b), true)
        assert(a.consumed() and b.consumed(), 'bytes left over or missing')
        eq(C.getMapExploration().currentArea, 29, 'current area')
        eq(C.getMapExploration().speedBonus, 105, 'speed')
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
        local reset, donate, progress = sent[1], sent[2], sent[3]
        eq(#reset, 3, 'reset size')
        eq(reset[1][2], 0xDB, 'opcode')
        eq(reset[2][2], 0, 'RESET_VIEWPOINTS')
        eq(reset[3][1], 'u16', 'subarea type')
        eq(reset[3][2], 29, 'subarea')
        eq(#donate, 4, 'donate size')
        eq(donate[2][2], 1, 'donate action')
        eq(donate[3][2], 24, 'area')
        eq(donate[4][1], 'u32', 'gold type')
        eq(donate[4][2], 123456789, 'gold')
        eq(#progress, 3, 'progress size')
        eq(progress[2][2], 2, 'RETRIEVE_SUBAREA_EXPLORATION_PROGRESS')
    end)

    runScreen(cyclopedia, C)
end

function init()
    scheduleEvent(function()
        g_game.setClientVersion(1540)
        g_game.setProtocolVersion(1540)
        -- builds the window; the Controller does it in a later event
        modules.game_cyclopedia.controllerCyclopedia:onGameStart()
    end, 2000)
    scheduleEvent(function()
        local ok, err = pcall(run)
        if not ok then
            failed = failed + 1
            g_logger.info('LUATEST FAIL setup ' .. tostring(err))
        end
        -- the tests of the open tab end a little later
        scheduleEvent(function()
            g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
            scheduleEvent(function() g_app.exit() end, 500)
        end, 3500)
    end, 3000)
end

-- Phase 3 offline tests, audit 2026-12-17, items 02-4 and 16-1 (window): "Customise Podium" of a creature
-- (modules/game_creaturepodium, ConfigureCreaturePodiumDialog.qml), opened by 0xC2 and answered with 0x9F, and the
-- menu option "Customise Podium" on every podium (modules/game_interface/gameinterface.lua, addItemRequestOptions).
--   powershell -File tools\run_lua_tests.ps1 -Suite fase3_podio
-- Each result goes to the log as "LUATEST PASS|FAIL|SKIP <name>". Nothing here talks to a real server:
-- g_game.setCreaturePodium and g_things.getRaceData are replaced by stubs during the run.

local passed, failed, skipped = 0, 0, 0

local function report(name, ok, detail)
    if ok then
        passed = passed + 1
        g_logger.info('LUATEST PASS ' .. name)
    else
        failed = failed + 1
        g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(detail or ''))
    end
end

local function eq(actual, expected, label)
    if actual ~= expected then
        error((label or 'value') .. ': expected ' .. tostring(expected) .. ', got ' .. tostring(actual), 2)
    end
end

local function b8(v) return string.char(v % 256) end
local function b16(v) return b8(v) .. b8(math.floor(v / 256)) end
local function bstr(s) return b16(#s) .. s end

local steps = {}
local function test(name, fn)
    steps[#steps + 1] = { name = name, fn = fn }
end

--------------------------------------------------------------------------- data

-- races of the stubbed static data (bestiary entries bring only the race id)
local RACES = {
    [21] = { raceId = 21, name = 'rat', outfit = { type = 21, head = 0, body = 0, legs = 0, feet = 0, addons = 0 } },
    [35] = { raceId = 35, name = 'demon', outfit = { type = 35, head = 0, body = 0, legs = 0, feet = 0, addons = 0 } },
    [36] = { raceId = 36, name = 'cave rat', outfit = { type = 56, head = 0, body = 0, legs = 0, feet = 0, addons = 0 } }
}

local POS = { x = 1000, y = 2000, z = 7 }
local TENACITY, VIGOUR = 38706, 38707

local sent

local function podium()
    return modules.game_creaturepodium
end

local function window()
    return podium().getWindow()
end

local function get(id)
    return window():recursiveGetChildById(id)
end

local function check(frameId)
    return get(frameId).check
end

local function cells()
    return get('list'):getChildren()
end

local function cellOf(raceId)
    for _, cell in ipairs(cells()) do
        if cell.raceId == raceId then
            return cell
        end
    end
    error('no cell for race ' .. tostring(raceId), 2)
end

local function visibleCells()
    local count = 0
    for _, cell in ipairs(cells()) do
        if cell:isExplicitlyVisible() then
            count = count + 1
        end
    end
    return count
end

-- 0xC2 as the engine gives it: outfit, chosen race, boss list, list, position, item, stackpos, podium visible,
-- creature visible, direction
-- each entry as the engine gives it: an array { raceId, '', Outfit }, the Outfit of a bestiary entry being the default
-- one of the constructor (a table with type 0), not nil
local function noLook()
    return { type = 0, auxType = 0, head = 0, body = 0, legs = 0, feet = 0, addons = 0 }
end

local function openBestiary(chosen, podiumVisible, creatureVisible, direction)
    signalcall(g_game.onConfigureCreaturePodium, { type = 0, auxType = 0 }, chosen or 0, false,
        { { 21, '', noLook() }, { 35, '', noLook() }, { 36, '', noLook() } }, POS, TENACITY, 1,
        podiumVisible ~= false, creatureVisible == true, direction or Directions.South)
end

local function openBoss(chosen, podiumVisible, creatureVisible)
    signalcall(g_game.onConfigureCreaturePodium, { type = 35, head = 0, body = 0, legs = 0, feet = 0, addons = 0 },
        chosen or 0, true, {
            { raceId = 1086, name = 'Ferumbras Mortal Shell', outfit = { type = 229, head = 0, body = 0, legs = 0, feet = 0, addons = 0 } },
            { raceId = 1220, name = 'the time guardian', outfit = { type = 945, head = 1, body = 2, legs = 3, feet = 4, addons = 0 } }
        }, POS, VIGOUR, 2, podiumVisible ~= false, creatureVisible == true, Directions.West)
end

--------------------------------------------------------------------------- window

local function windowTests()
    test('02-4: bestiary list opens "Customise Podium" with the official texts and the packet states', function()
        openBestiary(35, true, true, Directions.South)
        eq(window() ~= nil and window():isVisible(), true, 'open')
        eq(window():getText(), tr('Customise Podium'), 'caption')
        eq(window():getWidth(), 754, 'official width')
        eq(get('configurePanel'):getText(), tr('Configure'), 'Configure caption')
        eq(get('previewPanel'):getText(), tr('Preview'), 'Preview caption')
        eq(get('filterPanel'):getText(), tr('Filter Creatures'), 'filter caption')
        eq(check('showCreatureFrame'):getText(), tr('Show Creature'))
        eq(check('showPodiumFrame'):getText(), tr('Show Podium'))
        eq(check('showFloorFrame'):getText(), tr('Show Floor'))
        eq(check('showCreatureFrame'):isChecked(), true, 'Show Creature from 0xC2')
        eq(check('showPodiumFrame'):isChecked(), true, 'Show Podium from 0xC2')
        eq(#cells(), 3, 'three races')
        eq(cellOf(36).name:getText(), 'Cave Rat', 'name from the static data')
        eq(cellOf(36).outfit:getCreature():getOutfit().type, 56, 'look from the static data')
        eq(cellOf(35).outfit:getCreature():getOutfit().type, 35, 'look of the chosen race')
        eq(get('view').creature:isExplicitlyVisible(), true, 'chosen race on the preview')
        eq(get('view').creature:getCreature():getOutfit().type, 35, 'preview look from the static data')
        eq(cellOf(35).selection:isVisible(), true, 'chosen race marked')
        eq(cellOf(21).selection:isVisible(), false, 'other race not marked')
        eq(get('view'):getLookDirection(), Directions.South, 'direction from 0xC2')
        eq(get('okButton'):isEnabled(), true, 'Ok')
        local socket = get('view'):getChildById('podiumSocket')
        eq(socket ~= nil and socket:isExplicitlyVisible(), true, 'podium drawn')
        eq(socket:getItemId(), TENACITY, 'the podium being customised')
    end)

    test('02-4: Ok sends 0x9F with race, podium, direction and the two checks', function()
        sent = nil
        openBestiary(35, true, true, Directions.South)
        cellOf(21):onClick()
        eq(cellOf(21).selection:isVisible(), true, 'clicked race marked')
        eq(cellOf(35).selection:isVisible(), false, 'old race unmarked')
        podium().rotate(-1) -- right arrow: South -> East
        check('showPodiumFrame'):setChecked(false)
        podium().accept()
        eq(sent ~= nil, true, 'sent')
        eq(sent.raceId, 21, 'race'); eq(sent.pos.x, 1000); eq(sent.pos.y, 2000); eq(sent.pos.z, 7)
        eq(sent.itemId, TENACITY, 'item'); eq(sent.stackpos, 1, 'stackpos')
        eq(sent.direction, Directions.East, 'direction after the right arrow')
        eq(sent.podiumVisible, false, 'podium hidden'); eq(sent.creatureVisible, true, 'creature shown')
        eq(window(), nil, 'closed after Ok')
    end)

    test('02-4: Ok is off when neither the podium nor a creature would be shown', function()
        openBestiary(0, true, true)
        eq(get('okButton'):isEnabled(), true, 'podium alone')
        check('showPodiumFrame'):setChecked(false)
        eq(get('okButton'):isEnabled(), false, 'nothing chosen, podium hidden')
        cellOf(35):onClick()
        eq(get('view').creature:isExplicitlyVisible(), true, 'chosen creature on the preview')
        eq(get('okButton'):isEnabled(), true, 'creature chosen and shown')
        check('showCreatureFrame'):setChecked(false)
        eq(get('okButton'):isEnabled(), false, 'creature hidden, podium hidden')
        sent = nil
        podium().accept() -- Enter with Ok off: nothing goes
        eq(sent, nil, 'nothing sent'); eq(window() ~= nil, true, 'still open')
        check('showPodiumFrame'):setChecked(true)
        eq(get('okButton'):isEnabled(), true, 'podium shown again')
        podium().close()
    end)

    test('02-4: boss list uses the names and looks of the packet; direction West', function()
        sent = nil
        openBoss(1220, true, true)
        eq(#cells(), 2, 'two bosses')
        eq(cellOf(1086).name:getText(), 'Ferumbras Mortal Shell')
        eq(cellOf(1220).name:getText(), 'The Time Guardian')
        eq(cellOf(1220).selection:isVisible(), true, 'chosen boss')
        eq(get('view'):getLookDirection(), Directions.West)
        local creature = get('view').creature
        eq(creature:isExplicitlyVisible(), true, 'boss on the preview')
        eq(creature:getCreature():getOutfit().type, 945, 'look of the chosen boss')
        check('showCreatureFrame'):setChecked(false)
        eq(get('view').creature:isExplicitlyVisible(), false, 'Show Creature off hides it')
        podium().rotate(1) -- left arrow: West -> North
        podium().accept()
        eq(sent.raceId, 1220); eq(sent.itemId, VIGOUR); eq(sent.stackpos, 2)
        eq(sent.direction, Directions.North); eq(sent.podiumVisible, true); eq(sent.creatureVisible, false)
    end)

    test('02-4: a boss shown as an item (looktype 0) does not turn Ok on with the podium hidden (QML: outfitID == 0)', function()
        signalcall(g_game.onConfigureCreaturePodium, { type = 0, auxType = 0 }, 1400, true, {
            { 1400, 'tentugly', { type = 0, auxType = 39003, head = 0, body = 0, legs = 0, feet = 0, addons = 0 } }
        }, POS, VIGOUR, 2, false, true, Directions.South)
        eq(check('showCreatureFrame'):isChecked(), true, 'Show Creature')
        eq(check('showPodiumFrame'):isChecked(), false, 'Show Podium')
        eq(get('okButton'):isEnabled(), false, 'Ok off: looktype 0')
        check('showPodiumFrame'):setChecked(true)
        eq(get('okButton'):isEnabled(), true, 'podium shown')
        podium().close()
    end)

    test('02-4: Filter Creatures hides the names that do not contain the text', function()
        openBestiary(0)
        get('search'):setText('RAT')
        eq(visibleCells(), 2, 'rat and cave rat')
        eq(cellOf(35):isExplicitlyVisible(), false, 'demon hidden')
        get('search'):setText('')
        eq(visibleCells(), 3, 'all again')
        podium().close()
    end)

    test('02-4: Cancel and Escape close without sending', function()
        sent = nil
        openBestiary(35)
        get('cancelButton'):onClick()
        eq(window(), nil, 'Cancel')
        openBestiary(35)
        window():onEscape()
        eq(window(), nil, 'Escape')
        eq(sent, nil, 'nothing sent')
    end)

    test('02-4: Show Floor shows the floor of the preview', function()
        openBestiary(35)
        check('showFloorFrame'):setChecked(true)
        eq(get('view').floor:isExplicitlyVisible(), true, 'floor on')
        check('showFloorFrame'):setChecked(false)
        eq(get('view').floor:isExplicitlyVisible(), false, 'floor off')
        podium().close()
    end)
end

--------------------------------------------------------------------------- reader (needs the 0xC2 reader of group protocolo_par)

-- parses the bytes and tells whether the 0xEF world time placed after the packet arrived as (1, 2)
local function parseWithSentinel(bytes)
    local arrived = false
    local handlers = { onChangeWorldTime = function(hour, minute) arrived = hour == 1 and minute == 2 end }
    connect(g_game, handlers)
    local protocol = ProtocolGame.create()
    protocol.onOpcode = function() return false end
    local ok, err = pcall(function() protocol:parseTestBuffer(bytes) end)
    disconnect(g_game, handlers)
    assert(ok, err)
    return arrived
end

local function readerTests()
    test('16-1: 0xC2 as the Canary writes it opens the window', function()
        if not ProtocolGame or not ProtocolGame.create then
            skipped = skipped + 1
            g_logger.info('LUATEST SKIP 16-1 reader: no ProtocolGame')
            return
        end
        podium().close()
        -- Canary src/server/network/protocol/protocolgame.cpp, ProtocolGame::sendMonsterPodiumWindow (about lines
        -- 11780-11830): 0xC2, visual u16 looktype 0 + u16 item 0, u16 0 (chosen race), u8 0 (bestiary), then
        -- sendPodiumDetails (about lines 11730-11775): u16 n, n x u16 race; addPosition (u16 x, u16 y, u8 z), u16 item,
        -- u8 stackpos, u8 podium visible, u8 creature visible (lookType set), u8 direction
        local bytes = b8(0xC2) .. b16(0) .. b16(0) .. b16(0) .. b8(0) ..
            b16(2) .. b16(21) .. b16(35) ..
            b16(1000) .. b16(2000) .. b8(7) .. b16(TENACITY) .. b8(1) .. b8(1) .. b8(0) .. b8(2) ..
            b8(0xEF) .. b8(1) .. b8(2) -- world time after it: the reader must stop exactly at the end of 0xC2
        -- (not a ping 0x1D: offline the ping reader takes the client down, there is no connection to answer)
        eq(parseWithSentinel(bytes), true, 'sentinel 0xEF read after 0xC2')
        eq(window() ~= nil, true, 'window opened by the 0xC2 reader')
        eq(#cells(), 2, 'two races')
        eq(cellOf(21).name:getText(), 'Rat', 'name from the static data')
        eq(cellOf(35).outfit:getCreature():getOutfit().type, 35, 'look from the static data, not the empty Outfit')
        eq(check('showPodiumFrame'):isChecked(), true); eq(check('showCreatureFrame'):isChecked(), false)
        eq(get('view'):getLookDirection(), Directions.South)
        podium().close()
    end)

    test('16-1: boss 0xC2 with names and looks', function()
        if not ProtocolGame or not ProtocolGame.create then
            skipped = skipped + 1
            g_logger.info('LUATEST SKIP 16-1 boss reader: no ProtocolGame')
            return
        end
        podium().close()
        -- same function of the Canary with the Podium of Vigour: u8 1 and each boss as u16 race, string16 name,
        -- visual (u16 looktype, 4 x u8 colours, u8 addons)
        local bytes = b8(0xC2) .. b16(229) .. b8(0) .. b8(0) .. b8(0) .. b8(0) .. b8(0) .. b16(0) .. b8(1) ..
            b16(1) .. b16(1086) .. bstr('Ferumbras Mortal Shell') .. b16(229) .. b8(0) .. b8(0) .. b8(0) .. b8(0) .. b8(0) ..
            b16(1000) .. b16(2000) .. b8(7) .. b16(VIGOUR) .. b8(2) .. b8(0) .. b8(1) .. b8(3) ..
            b8(0xEF) .. b8(1) .. b8(2)
        eq(parseWithSentinel(bytes), true, 'sentinel 0xEF read after 0xC2')
        eq(window() ~= nil, true, 'window opened by the 0xC2 reader')
        eq(cellOf(1086).name:getText(), 'Ferumbras Mortal Shell')
        eq(check('showPodiumFrame'):isChecked(), false); eq(check('showCreatureFrame'):isChecked(), true)
        eq(get('view'):getLookDirection(), Directions.West)
        podium().close()
    end)
end

--------------------------------------------------------------------------- menu option

local function fakeItem(id)
    return {
        isPodium = function() return true end,
        getId = function() return id end,
        getPosition = function() return { x = 100, y = 100, z = 7 } end,
        isLyingCorpse = function() return false end,
        getParentContainer = function() return nil end
    }
end

local function fakeMenu()
    local menu = { options = {} }
    function menu:addOption(text, callback)
        self.options[#self.options + 1] = { text = text, callback = callback }
    end
    function menu:find(text)
        for _, option in ipairs(self.options) do
            if option.text == text then
                return option
            end
        end
    end
    return menu
end

local function menuTests()
    test('16-1: Customise Podium on the Podium of Tenacity and of Vigour too (no Renown-only list)', function()
        local gi = modules.game_interface
        eq(gi.PODIUM_OF_RENOWN, nil, 'list removed')
        local realConfigure = g_game.configureShowOffSocket
        local configured
        g_game.configureShowOffSocket = function(thing) configured = thing end
        local ok, err = pcall(function()
            for _, id in ipairs({ 35973, TENACITY, VIGOUR }) do
                local item = fakeItem(id)
                local menu = fakeMenu()
                gi.addItemRequestOptions(menu, item)
                local option = menu:find(tr('Customise Podium'))
                eq(option ~= nil, true, 'option on ' .. id)
                configured = nil
                option.callback()
                eq(configured, item, '0x86 with the item ' .. id)
            end
        end)
        g_game.configureShowOffSocket = realConfigure
        if not ok then error(err, 0) end
    end)
end

--------------------------------------------------------------------------- run

local realSetCreaturePodium, realGetRaceData

local function setup()
    assert(podium() and podium().open, 'game_creaturepodium is not loaded')
    realGetRaceData = g_things.getRaceData
    g_things.getRaceData = function(raceId)
        return RACES[raceId] or { raceId = 0, name = '', outfit = { type = 0 } }
    end
    realSetCreaturePodium = g_game.setCreaturePodium
    -- same signature as the C++ binding of group protocolo_par (0x9F); replaced to see the values
    g_game.setCreaturePodium = function(raceId, pos, itemId, stackpos, direction, podiumVisible, creatureVisible)
        sent = { raceId = raceId, pos = pos, itemId = itemId, stackpos = stackpos, direction = direction,
            podiumVisible = podiumVisible, creatureVisible = creatureVisible }
    end
    g_settings.set('creaturePodiumShowFloor', false)

    windowTests()
    readerTests()
    menuTests()
end

local function finish()
    pcall(function() podium().close() end)
    g_things.getRaceData = realGetRaceData
    g_game.setCreaturePodium = realSetCreaturePodium
    g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d skipped=%d', passed, failed, skipped))
    scheduleEvent(function() g_app.exit() end, 300)
end

local function runStep(index)
    local step = steps[index]
    if not step then
        return finish()
    end
    local before = skipped
    local ok, err = pcall(step.fn)
    if skipped == before then
        report(step.name, ok, err)
    end
    scheduleEvent(function() runStep(index + 1) end, 10)
end

function init()
    scheduleEvent(function()
        local ok, err = pcall(setup)
        if not ok then
            failed = failed + 1
            g_logger.info('LUATEST FAIL setup ' .. tostring(err))
            return finish()
        end
        runStep(1)
    end, 3000)
end

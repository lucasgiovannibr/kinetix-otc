-- Phase 2, group G2 (docs/projeto/auditoria-2026-12-17): offline tests of the map render fixes.
--   02-9  numbers of the same tile side by side, as NumericalEffectsTemplate.qml (15.40): nothing is summed or
--         stacked; the first is centered (x = -width / 2), each next one 2 px to the right of the previous; once
--         the used width reaches 48 px the rest waits hidden (offset 0,0) until an earlier number goes away
--   powershell -File tools\run_lua_tests.ps1 -Suite fase2_render
-- The numbers come from simulated 0xB4 heal messages (mode 0x19) in a simulated session; each new text is caught
-- by the g_map.onAddAnimatedText signal. The capture wtest_fase2_render_numbers.png shows them on the map.

local passed, failed = 0, 0
local function report(name, ok, detail)
    if ok then passed = passed + 1; g_logger.info('LUATEST PASS ' .. name)
    else failed = failed + 1; g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(detail or '')) end
end
local function test(name, fn) report(name, pcall(fn)) end
local function eq(a, b, label)
    if a ~= b then error((label or 'value') .. ': expected ' .. tostring(b) .. ', got ' .. tostring(a), 2) end
end

local RECORD = 'records/zz_fase2_render.txt'
local HERE = { x = 1000, y = 1000, z = 7 }
local protocol
local steps = {}
local function step(fn) steps[#steps + 1] = fn end

local function b8(v) return string.char(v % 256) end
local function b16(v) return b8(v) .. b8(math.floor(v / 256)) end
local function b32(v) return b16(v % 65536) .. b16(math.floor(v / 65536)) end

-- texts caught by tile ("x,y")
local caught = {}
local function key(pos) return pos.x .. ',' .. pos.y end
local function onAdd(txt, pos)
    local k = key(pos)
    caught[k] = caught[k] or {}
    table.insert(caught[k], txt)
end

-- 0xB4 heal (mode 0x19): position, u32 value, u8 color, string
local function heal(dx, dy, value, color)
    protocol:parseTestBuffer(b8(0xB4) .. b8(0x19) .. b16(HERE.x + dx) .. b16(HERE.y + dy) .. b8(HERE.z) ..
        b32(value) .. b8(color or 30) .. b16(0))
end

local function texts(dx, dy) return caught[key({ x = HERE.x + dx, y = HERE.y + dy })] or {} end

step(function()
    g_minimap.saveOtmm = function() end -- the explored minimap of the user stays as it is
    g_game.setClientVersion(g_game.getFixedClientVersion())
    if EnterGame and EnterGame.hide then EnterGame.hide() end
    local file = assert(io.open(RECORD, 'w'))
    file:write('< 100 000F\n< 200000 1D\n')
    file:close()
    g_game.playRecord('zz_fase2_render.txt')
end)
step(function() end)
step(function()
    os.remove(RECORD)
    test('simulated session', function() eq(g_game.isOnline(), true, 'online') end)
    protocol = ProtocolGame.create()
    for x = -10, 10 do for y = -8, 8 do
        g_map.addThing(Item.create(4515, 1), { x = HERE.x + x, y = HERE.y + y, z = HERE.z }, 0)
    end end
    -- own character in the middle, so the map is drawn around HERE
    protocol:parseTestBuffer(b8(0x6A) .. b16(HERE.x) .. b16(HERE.y) .. b8(HERE.z) .. b8(1) .. b16(0x61) ..
        b32(0) .. b32(101) .. b8(0) .. b16(6) .. 'Player' .. b8(100) .. b8(2) ..
        b16(128) .. b8(1) .. b8(2) .. b8(3) .. b8(4) .. b8(0) .. b16(0) .. b8(0) .. b8(0) .. b16(100) ..
        b8(0) .. b8(0) .. -- icons, extra list after the icons (15.40)
        b8(0) .. b8(0) .. b8(0) .. b8(0) .. b8(1) .. b8(0) .. b8(255) .. b8(0) .. b8(1))
    local map = modules.game_interface.getMapPanel()
    if g_game.getLocalPlayer() then map:followCreature(g_game.getLocalPlayer()) end
    g_app.setDrawTexts(true)
    connect(g_map, { onAddAnimatedText = onAdd })
end)

-- A: three equal numbers on one tile stay three texts, side by side, at the same height
-- B: a wide number (more than 48 px) hides the next one of its tile
-- C: a hidden number is shown, centered, once the wide one before it goes away
step(function()
    heal(-2, 0, 10); heal(-2, 0, 10); heal(-2, 0, 10)
    heal(2, 0, 4294967295); heal(2, 0, 5)
    heal(0, 2, 4294967295)
    scheduleEvent(function() heal(0, 2, 5) end, 300)

    scheduleEvent(function()
        g_app.doScreenshot('wtest_fase2_render_numbers.png')
        test('02-9 three numbers are not summed', function()
            local list = texts(-2, 0)
            eq(#list, 3, 'texts on the tile')
            for i = 1, 3 do eq(list[i]:getText(), '10', 'text ' .. i) end
        end)
        test('02-9 first centered, next ones 2 px to the right', function()
            local list = texts(-2, 0)
            local a, b, c = list[1]:getOffset(), list[2]:getOffset(), list[3]:getOffset()
            local width = b.x - a.x - 2
            assert(width > 0, 'width ' .. width)
            eq(a.x, -math.floor(width / 2), 'first x')
            eq(c.x - b.x, b.x - a.x, 'same step')
            eq(a.y, 0, 'first y'); eq(b.y, 0, 'second y'); eq(c.y, 0, 'third y')
        end)
        test('02-9 past 48 px the next number waits hidden', function()
            local list = texts(2, 0)
            eq(#list, 2, 'texts on the tile')
            local wide, small = list[1]:getOffset(), list[2]:getOffset()
            assert(wide.x <= -23, 'wide x ' .. wide.x)
            eq(small.x, 0, 'hidden x'); eq(small.y, 0, 'hidden y')
            eq(list[1]:isVisible(), true, 'wide visible')
            eq(list[2]:isVisible(), false, 'next one hidden')
            local progress = list[1]:getProgress()
            assert(progress > 0 and progress < 1, 'progress ' .. progress)
        end)
    end, 200)

    scheduleEvent(function()
        test('02-9 hidden while the wide number lives', function()
            local list = texts(0, 2)
            eq(#list, 2, 'texts on the tile')
            eq(list[2]:getOffset().x, 0, 'hidden x')
            eq(list[2]:isVisible(), false, 'hidden')
        end)
    end, 420)
end)
step(function() end)
step(function()
    -- about 1.6 s after the wide number of C: it is gone (1 s), the small one took its place
    test('02-9 shown and centered after the earlier one goes away', function()
        local list = texts(0, 2)
        eq(#list, 2, 'texts on the tile')
        assert(list[2]:getOffset().x < 0, 'x ' .. list[2]:getOffset().x)
        eq(list[2]:isVisible(), true, 'shown')
    end)
end)
step(function()
    disconnect(g_map, { onAddAnimatedText = onAdd })
    g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
    g_app.exit()
end)

function init()
    local i = 0
    local function nextStep()
        i = i + 1
        if steps[i] then
            local ok, err = pcall(steps[i])
            if not ok then report('step ' .. i, false, err) end
            scheduleEvent(nextStep, 800)
        end
    end
    scheduleEvent(nextStep, 3000)
end

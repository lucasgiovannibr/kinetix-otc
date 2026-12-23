-- Floor fading: the colored parts of an outfit must fade together with the floor above. Simulated map, no server.
--   powershell -File tools\run_lua_tests.ps1 -Suite floorfade
-- Captures wtest_fade_<ms>.png (fade of 3000 ms) and wtest_fade_end.png: near the end of the fade the picture has to be
-- almost the one of the end; the pixels are compared by tools, not here.

local passed, failed = 0, 0
local function report(name, ok, detail)
    if ok then passed = passed + 1; g_logger.info('LUATEST PASS ' .. name)
    else failed = failed + 1; g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(detail or '')) end
end
local function test(name, fn) report(name, pcall(fn)) end
local function eq(a, b, label)
    if a ~= b then error((label or 'value') .. ': expected ' .. tostring(b) .. ', got ' .. tostring(a), 2) end
end

local options = modules.client_options
local map = modules.game_interface.getMapPanel()
local RECORD = 'records/zz_floorfade.txt'
local HERE = { x = 1000, y = 1000, z = 7 }
local FADE = 3000
local SHOTS = { 300, 900, 1500, 2100, 2700, 2900 }
local saved = {}
local npc

local function capture(name) g_app.doScreenshotArea('wtest_fade_' .. name .. '.png', map:getRect()) end

local steps = {}
local function step(delay, fn) steps[#steps + 1] = { delay, fn } end

step(1200, function()
    for _, key in ipairs({ 'enableLights', 'floorViewMode', 'floorFading' }) do saved[key] = options.getOption(key) end
    g_minimap.saveOtmm = function() end -- the explored minimap of the user stays as it is
    g_game.setClientVersion(g_game.getFixedClientVersion())
    if EnterGame and EnterGame.hide then EnterGame.hide() end
    local file = assert(io.open(RECORD, 'w'))
    file:write('< 100 000F\n< 200000 1D\n')
    file:close()
    g_game.playRecord('zz_floorfade.txt')
end)
step(1500, function()
    os.remove(RECORD)
    test('simulated session', function() eq(g_game.isOnline(), true, 'online') end)
    options.setOption('enableLights', false)
    options.setOption('floorViewMode', 1)
    map:setFloorFading(FADE)
    g_map.setCentralPosition(HERE)
    for x = -12, 12 do for y = -10, 10 do
        g_map.addThing(Item.create(4515, 1), { x = HERE.x + x, y = HERE.y + y, z = HERE.z }, 0)
    end end
    -- the floor above starts three squares to the east: one step and the camera is under it
    for x = 3, 9 do for y = -5, 5 do
        g_map.addThing(Item.create(4515, 1), { x = HERE.x + x, y = HERE.y + y, z = HERE.z - 1 }, 0)
    end end
    npc = Creature.create()
    npc:setOutfit({ type = 128, head = 79, body = 94, legs = 86, feet = 0, addons = 3 })
    g_map.addThing(npc, { x = HERE.x + 5, y = HERE.y, z = HERE.z - 1 }, -1)
    map:setCameraPosition(HERE)
end)
step(FADE + 1500, function() capture('before') end)
step(FADE + 1500, function()
    map:setCameraPosition({ x = HERE.x + 1, y = HERE.y, z = HERE.z })
    for _, ms in ipairs(SHOTS) do
        scheduleEvent(function() capture(string.format('%04d', ms)) end, ms)
    end
end)
step(500, function() capture('end') end)
step(500, function()
    for key, value in pairs(saved) do options.setOption(key, value, true) end
    test('still in the session', function() eq(g_game.isOnline(), true, 'online') end)
    g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
    g_app.exit()
end)

function init()
    local i = 0
    local function nextStep()
        i = i + 1
        if steps[i] then
            local ok, err = pcall(steps[i][2])
            if not ok then report('step ' .. i, false, err) end
            scheduleEvent(nextStep, steps[i][1])
        end
    end
    scheduleEvent(nextStep, 3000)
end

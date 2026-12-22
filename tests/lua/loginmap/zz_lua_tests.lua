-- Login: the start screen stays until the sprites of the place are loaded. Recorded session with a simulated map, no server.
--   powershell -File tools\run_lua_tests.ps1 -Suite loginmap

local passed, failed = 0, 0
local function report(name, ok, detail)
    if ok then passed = passed + 1; g_logger.info('LUATEST PASS ' .. name)
    else failed = failed + 1; g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(detail or '')) end
end
local function test(name, fn) report(name, pcall(fn)) end
local function eq(a, b, label)
    if a ~= b then error((label or 'value') .. ': expected ' .. tostring(b) .. ', got ' .. tostring(a), 2) end
end

local map = modules.game_interface.getMapPanel()
local background = modules.client_background.getBackground()
local topMenu = modules.client_topmenu.getTopMenu and modules.client_topmenu.getTopMenu()
local HERE = { x = 1000, y = 1000, z = 7 }
local started, ready, readyCount, frames
local steps = {}
local function step(fn) steps[#steps + 1] = fn end

-- many different sprites, none of them drawn before in this run
local ids, used = {}, 0
local function fillMap(count)
    for x = -9, 9 do for y = -7, 7 do
        local n = ((x + 9) * 15 + (y + 7)) % count
        g_map.addThing(Item.create(ids[used + n + 1], 1), { x = HERE.x + x, y = HERE.y + y, z = HERE.z }, 0)
    end end
    used = used + count
end

local function login(count)
    started, ready, readyCount, frames = nil, nil, 0, 0
    local file = assert(io.open('records/zz_loginmap.txt', 'w'))
    -- 0x17: player id, server beat, 3 speeds (precision + u32), 2 pvp flags, store address, coin package, exiva; then 0x0F
    file:write('< 100 0017' .. '01000010' .. '3200' .. ('0300000080'):rep(3) .. '0000' .. '0000' .. '1900' .. '00' .. '0F\n< 200000 1D\n')
    file:close()
    -- runs right after game_interface: the map comes in the same message as the start of the game
    local onStart
    onStart = function()
        disconnect(g_game, { onGameStart = onStart })
        started = g_clock.realMillis()
        g_map.setCentralPosition(HERE) -- the server sends it with the map; without it the engine hangs cleaning the tiles
        local player = g_game.getLocalPlayer()
        player:setOutfit({ type = 128, head = 78, body = 69, legs = 58, feet = 76, addons = 0 })
        if count then
            fillMap(count)
            g_map.addThing(player, HERE, -1)
        else
            player:setPosition(HERE)
        end
        map:setCameraPosition(HERE)
        test('the start screen covers the game at the start', function()
            eq(background:isVisible(), true, 'background')
            eq(background:getChildIndex() > modules.game_interface.getRootPanel():getChildIndex(), true, 'over the game')
            eq(map:isReady(), false, 'ready')
        end)
        local function snap()
            if ready and g_clock.realMillis() - ready > 60 then return end
            g_app.doScreenshotArea(string.format('zzlogin_%03d_%04d_%s.png', count or 0, g_clock.realMillis() - started,
                ready and 'game' or 'wait'), map:getRect())
            scheduleEvent(snap, 10)
        end
        if count then snap() end
    end
    connect(g_game, { onGameStart = onStart })
    g_game.playRecord('zz_loginmap.txt')
end

local function onReady()
    readyCount = readyCount + 1
    ready = ready or g_clock.realMillis()
end

local function checkReady(name, least, most)
    step(function() end) step(function() end) step(function() end)
    step(function()
        os.remove('records/zz_loginmap.txt')
        test(name, function()
            eq(g_game.isOnline(), true, 'online')
            eq(readyCount, 1, 'signals')
            local waited = ready - started
            g_logger.info('LUATEST INFO ' .. name .. ': ' .. waited .. ' ms')
            eq(waited >= least and waited <= most, true, 'waited ' .. waited)
            eq(background:isVisible(), false, 'background')
        end)
    end)
end

local function logout()
    step(function()
        g_game.safeLogout()
    end)
    step(function()
        test('the start screen comes back at the end', function()
            eq(g_game.isOnline(), false, 'online')
            eq(background:isVisible(), true, 'background')
        end)
    end)
end

step(function()
    modules.client_options.setOption('enableLights', false)
    g_minimap.saveOtmm = function() end -- the explored minimap of the user stays as it is
    g_game.setClientVersion(g_game.getFixedClientVersion())
    if EnterGame and EnterGame.hide then EnterGame.hide() end
    local grounds = {}
    for _, t in ipairs(g_things.getThingTypes(ThingCategoryItem)) do
        if t:isGround() then grounds[#grounds + 1] = t:getId() end
    end
    for i = 1, #grounds, 6 do ids[#ids + 1] = grounds[i] end
    connect(g_game, { onMapReady = onReady })
end)
step(function() login(200) end)
checkReady('200 different sprites: revealed when they are loaded', 5, 900)
logout()
step(function() login(100) end)
checkReady('second login of the same run', 5, 900)
logout()
step(function() login(nil) end)
checkReady('a map that never comes: revealed at the limit', 950, 1200)
logout()
step(function()
    login(nil)
    scheduleEvent(function() g_game.safeLogout() end, 400)
end)
step(function() end) step(function() end) step(function() end) step(function() end)
step(function()
    os.remove('records/zz_loginmap.txt')
    test('connection lost while waiting: no late signal, start screen kept', function()
        eq(readyCount, 0, 'signals')
        eq(background:isVisible(), true, 'background')
    end)
    disconnect(g_game, { onMapReady = onReady })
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
            scheduleEvent(nextStep, 400)
        end
    end
    scheduleEvent(nextStep, 3000)
end

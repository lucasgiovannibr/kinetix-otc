-- The "Astral" set worn on the map, in the four directions and walking, with a simulated session. No server.
--   powershell -File tools\run_lua_tests.ps1 -Suite astralmap
-- The captures wtest_astralmap_*.png are checked by eye.

local passed, failed = 0, 0
local function test(name, fn)
    local ok, err = pcall(fn)
    if ok then passed = passed + 1 else failed = failed + 1 end
    g_logger.warning('LUATEST ' .. (ok and 'PASS ' or 'FAIL ') .. name .. (ok and '' or ' ' .. tostring(err)))
end
local function eq(a, b, label)
    if a ~= b then error((label or 'value') .. ': expected ' .. tostring(b) .. ', got ' .. tostring(a), 2) end
end

local RECORD = 'records/zz_astralmap.txt'
local HERE = { x = 1000, y = 1000, z = 7 }
local protocol
local steps = {}
local function step(fn) steps[#steps + 1] = fn end

local function b8(v) return string.char(v % 256) end
local function b16(v) return b8(v) .. b8(math.floor(v / 256)) end
local function b32(v) return b16(v % 65536) .. b16(math.floor(v / 65536)) end

local id = 100
-- 0x6A with a creature not known yet
local function creature(dx, dy, name, look, direction)
    id = id + 1
    protocol:parseTestBuffer(b8(0x6A) .. b16(HERE.x + dx) .. b16(HERE.y + dy) .. b8(HERE.z) .. b8(1) .. b16(0x61) ..
        b32(0) .. b32(id) .. b8(0) .. b16(#name) .. name .. b8(100) .. b8(direction) ..
        b16(look) .. b8(78) .. b8(69) .. b8(58) .. b8(76) .. b8(3) .. b16(0) .. b8(0) .. b8(0) .. b16(100) ..
        b8(0) .. b8(0) .. b8(0) .. b8(0) .. b8(0) .. b8(0) .. b8(1) .. b8(0) .. b8(255) .. b8(0) .. b8(1))
    return g_map.getCreatureById(id)
end

local worn = {}

step(function()
    g_minimap.saveOtmm = function() end -- the explored minimap of the user stays as it is
    g_game.setClientVersion(g_game.getFixedClientVersion())
    if EnterGame and EnterGame.hide then EnterGame.hide() end
    local file = assert(io.open(RECORD, 'w'))
    file:write('< 100 0017' .. '01000010' .. '3200' .. ('0300000080'):rep(3) .. '0000' .. '0000' .. '1900' .. '00' .. '0F\n< 200000 1D\n')
    file:close()
    g_game.playRecord('zz_astralmap.txt')
end)
step(function() end)
step(function()
    os.remove(RECORD)
    test('simulated session', function() eq(g_game.isOnline(), true, 'online') end)
    protocol = ProtocolGame.create()
    g_map.setCentralPosition(HERE)
    for x = -10, 10 do for y = -8, 8 do
        g_map.addThing(Item.create(4515, 1), { x = HERE.x + x, y = HERE.y + y, z = HERE.z }, 0)
    end end
    local player = g_game.getLocalPlayer()
    player:setOutfit({ type = 128, head = 78, body = 69, legs = 58, feet = 76, addons = 3 })
    g_map.addThing(player, { x = HERE.x, y = HERE.y - 3, z = HERE.z }, -1)
    test('worn in the four directions', function()
        for i, look in ipairs({ 128, 131, 1021, 1174 }) do
            local direction = ({ South, North, East, West })[i]
            local wearer = creature(({ 0, -5, 5, 0 })[i], ({ 0, 0, 0, 3 })[i], 'Player ' .. i, look, direction)
            for _, effect in ipairs({ 12, 13, 14 }) do wearer:attachEffect(g_attachedEffects.getById(effect)) end
            -- the fourth one wears another shader drawn in a buffer of its own: both used to close the client on the map
            wearer:setShader(i == 4 and 'Outfit - Outline' or 'Outfit - Starlight')
            eq(wearer:getAttachedEffectById(12):getDirection(), direction, 'direction')
            worn[i] = wearer
        end
    end)
    modules.game_interface.getMapPanel():setCameraPosition(HERE)
    protocol:parseTestBuffer(b8(0x82) .. b8(255) .. b8(215)) -- light of the world: day
    for _, child in ipairs(rootWidget:getChildren()) do -- the start screen would cover the wearers
        if child ~= modules.game_interface.getRootPanel() then child:hide() end
    end
end)
step(function() end)
step(function() g_app.doScreenshot('wtest_astralmap_day.png') end)
step(function()
    test('the wings turn with the creature', function()
        for i, direction in ipairs({ North, South, West, East }) do
            worn[i]:setDirection(direction)
            eq(worn[i]:getAttachedEffectById(12):getDirection(), direction)
        end
    end)
end)
step(function() g_app.doScreenshot('wtest_astralmap_turned.png') end)
step(function()
    test('taken off', function()
        worn[1]:clearAttachedEffects()
        eq(#worn[1]:getAttachedEffects(), 0)
    end)
    protocol:parseTestBuffer(b8(0x82) .. b8(40) .. b8(215)) -- light of the world: night
end)
step(function() end)
step(function() g_app.doScreenshot('wtest_astralmap_night.png') end)
step(function()
    g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
    scheduleEvent(function() g_app.exit() end, 500)
end)

function init()
    local i = 0
    local function nextStep()
        i = i + 1
        if steps[i] then
            local ok, err = pcall(steps[i])
            if not ok then test('step ' .. i, function() error(err, 0) end) end
            scheduleEvent(nextStep, 700)
        end
    end
    scheduleEvent(nextStep, 3000)
end

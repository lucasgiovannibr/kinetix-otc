-- Clouds & Indoor Effect offline tests: option, sliders and the light of a simulated map (a house in a field). No server.
--   powershell -File tools\run_lua_tests.ps1 -Suite lightclouds
-- Captures wtest_light_*.png: the pixels of the house and of the field are compared by tools, not here.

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
local RECORD = 'records/zz_light.txt'
local HERE = { x = 1000, y = 1000, z = 7 }
local KEYS = { 'enableLights', 'ambientLight', 'shadowFloorIntensity', 'lightAttenuationCloudsIndoor',
    'setOwnSpellEffectAlphaScroll' }
local SUB = { 'ambientLight', 'shadowFloorIntensity', 'lightAttenuationCloudsIndoor' }
local protocol, setEffectAlpha, ownAlpha
local steps, saved = {}, {}
local function step(fn) steps[#steps + 1] = fn end
local function shot(name) step(function() end) step(function() g_app.doScreenshot('wtest_light_' .. name .. '.png') end) end
local function slider(key) return options.panels.graphicsEffectsPanel:recursiveGetChildById(key) end

local function b8(v) return string.char(v % 256) end
local function b16(v) return b8(v) .. b8(math.floor(v / 256)) end
local function b32(v) return b16(v % 65536) .. b16(math.floor(v / 65536)) end

local id = 100
-- 0x6A with a creature not known yet
local function creature(dx, dy, kind, name, marks)
    marks, id = marks or {}, id + 1
    local master = kind == 3 and b32(id - 1) or ''
    protocol:parseTestBuffer(b8(0x6A) .. b16(HERE.x + dx) .. b16(HERE.y + dy) .. b8(HERE.z) .. b8(1) .. b16(0x61) ..
        b32(0) .. b32(id) .. b8(kind) .. master .. b16(#name) .. name .. b8(70) .. b8(2) ..
        b16(128) .. b8(1) .. b8(2) .. b8(3) .. b8(4) .. b8(0) .. b16(0) .. b8(0) .. b8(0) .. b16(100) ..
        (marks.icon and b8(1) .. b8(marks.icon) .. b8(0) .. b16(3) .. b8(0) or b8(0)) .. b8(0) .. -- icons {u8, u8, u16, bool}, extra list (15.40)
        b8(marks.skull or 0) .. b8(marks.shield or 0) .. b8(marks.emblem or 0) .. b8(kind) .. master ..
        (kind == 0 and b8(1) or '') .. b8(marks.npc or 0) .. b8(255) .. b8(0) .. b8(1))
    return g_map.getCreatureById(id)
end


local function worldLight(level) protocol:parseTestBuffer(b8(0x82) .. b8(level) .. b8(215)) end

step(function()
    for _, key in ipairs(KEYS) do saved[key] = options.getOption(key) end
    g_minimap.saveOtmm = function() end -- the explored minimap of the user stays as it is
    g_game.setClientVersion(g_game.getFixedClientVersion())
    if EnterGame and EnterGame.hide then EnterGame.hide() end
    local file = assert(io.open(RECORD, 'w'))
    file:write('< 100 000F\n< 200000 1D\n')
    file:close()
    options.setOption('setOwnSpellEffectAlphaScroll', 30)
    setEffectAlpha = g_client.setEffectAlpha
    g_client.setEffectAlpha = function(value) ownAlpha = value end
    g_game.playRecord('zz_light.txt')
end)
step(function() end)
step(function()
    os.remove(RECORD)
    test('simulated session', function() eq(g_game.isOnline(), true, 'online') end)
    protocol = ProtocolGame.create()
    for x = -12, 12 do for y = -10, 10 do
        g_map.addThing(Item.create(4515, 1), { x = HERE.x + x, y = HERE.y + y, z = HERE.z }, 0)
    end end
    -- the roof: a floor right above, over the character
    for x = -2, 2 do for y = -2, 2 do
        g_map.addThing(Item.create(4515, 1), { x = HERE.x + x, y = HERE.y + y, z = HERE.z - 1 }, 0)
    end end
    creature(0, 0, 0, 'Player')
    map:followCreature(g_game.getLocalPlayer())
    for _, key in ipairs(KEYS) do if key ~= 'setOwnSpellEffectAlphaScroll' then options.resetOptions({ key }) end end
    options.setOption('enableLights', true)
    options.setOption('ambientLight', 0)
    worldLight(250)
    test('the opacity of the own spells survives the login', function()
        eq(ownAlpha, nil, 'changed by the login')
        g_client.setEffectAlpha = setEffectAlpha
    end)
end)
step(function()
    test('factory value: 50 %', function() eq(slider('lightAttenuationCloudsIndoor'):getValue(), 50) end)
    test('in daylight the light map is drawn for the clouds', function() eq(map:isDrawingLights(), true) end)
    options.setOption('lightAttenuationCloudsIndoor', 0)
    test('0 is off: label and no light map in daylight', function()
        eq(slider('lightAttenuationCloudsIndoor'):getText():find(tr('(off)'), 1, true) ~= nil, true, 'label')
        eq(map:isDrawingLights(), false, 'drawing')
    end)
end)
shot('day_off')
step(function() options.setOption('lightAttenuationCloudsIndoor', 50) end)
shot('day_50')
step(function() options.setOption('lightAttenuationCloudsIndoor', 100) end)
shot('day_100')
step(function() end) step(function() end) step(function() end) step(function() end) step(function() end)
shot('day_100_later')
step(function() worldLight(120) end)
shot('night_100')
step(function()
    options.setOption('enableLights', false)
    test('without lights the three sliders are off and nothing is drawn', function()
        for _, id in ipairs(SUB) do eq(slider(id):isEnabled(), false, id) end
        eq(map:isDrawingLights(), false, 'drawing')
    end)
    options.setOption('enableLights', true)
    test('with lights the three sliders answer', function()
        for _, id in ipairs(SUB) do eq(slider(id):isEnabled(), true, id) end
        eq(map:isDrawingLights(), true, 'drawing')
    end)
    test('Reset: 50 % again', function()
        options.resetOptions({ 'lightAttenuationCloudsIndoor' })
        eq(slider('lightAttenuationCloudsIndoor'):getValue(), 50)
    end)
    test('opacity goes down to 0 %', function()
        slider('setOwnSpellEffectAlphaScroll'):setValue(0)
        eq(options.getOption('setOwnSpellEffectAlphaScroll'), 0)
    end)
end)
step(function()
    -- underground there is no sky
    for x = -12, 12 do for y = -10, 10 do
        g_map.addThing(Item.create(4515, 1), { x = HERE.x + x, y = HERE.y + y, z = 8 }, 0)
    end end
    worldLight(250)
    options.setOption('ambientLight', 100)
    map:setCameraPosition({ x = HERE.x, y = HERE.y, z = 8 })
end)
step(function()
    test('underground with full ambient light: no light map', function() eq(map:isDrawingLights(), false) end)
end)
step(function()
    for _, key in ipairs(KEYS) do options.setOption(key, saved[key], true) end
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

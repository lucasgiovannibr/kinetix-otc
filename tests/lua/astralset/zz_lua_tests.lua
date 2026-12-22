-- The "Astral" set (wings 12, aura 13, effect 14, shader 'Outfit - Starlight') in the Customise Character window, and the
-- figures that pass the 64x64 box.
--   powershell -File tools\run_lua_tests.ps1 -Suite astralset
-- Leaves the captures wtest_astral_<name>.png in the folder of the settings. Nothing here talks to a real server.

local passed, failed = 0, 0

local function test(name, fn)
    local ok, err = pcall(fn)
    if ok then passed = passed + 1 else failed = failed + 1 end
    g_logger.info('LUATEST ' .. (ok and 'PASS ' or 'FAIL ') .. name .. (ok and '' or ' ' .. tostring(err)))
end

local function eq(actual, expected, label)
    if actual ~= expected then
        error((label or 'value') .. ': expected ' .. tostring(expected) .. ', got ' .. tostring(actual), 2)
    end
end

local module, effects

local function get(id)
    return rootWidget:getChildById('outfitWindow'):recursiveGetChildById(id)
end

local function open(worn)
    module.destroy()
    signalcall(g_game.onOutfitWindowMountState, false, false)
    local outfit = { type = 128, head = 78, body = 69, legs = 58, feet = 76, addons = 3, mount = 0, familiar = 0,
        wings = 0, auras = 0, effects = 0, shaders = 'Outfit - Default' }
    for k, v in pairs(worn or {}) do outfit[k] = v end
    module.create({ getOutfit = function() return outfit end },
        { { 128, 'Citizen', 3, 0 }, { 131, 'Knight', 3, 0 }, { 1021, 'Herbalist', 3, 0 }, { 1174, 'Owl Keeper', 3, 0 },
            { 1161, 'Percht Raider', 3, 0 }, { 324, 'Yalaharian', 3, 0 } },
        nil, { { 368, 'Widow Queen', 0 }, { 728, 'Batcat', 0 } }, {},
        { { 2, 'Bat Wings' }, { 12, 'Astral Wings' } }, { { 8, 'Ki' }, { 13, 'Astral Circle' } },
        { { 7, 'Pentagram' }, { 14, 'Astral Orbit' } }, { { 6, 'Outfit - Starlight' }, { 5, 'Outfit - Outline' } })
end

local steps = {}
local function step(name, fn) steps[#steps + 1] = { name, fn } end
local function shot(name) g_app.doScreenshot('wtest_astral_' .. name .. '.png') end

local ALL = { wings = 12, auras = 13, effects = 14, shaders = 'Outfit - Starlight' }

step('registered', function()
    module, effects = modules.game_outfit, modules.game_attachedeffects
    g_game.getCharacterName = function() return 'Astral Test' end
    g_game.getLocalPlayer = function() return { isMounted = function() return false end } end
    module.saveSettings = function() end
    g_game.enableFeature(GameWingsAurasEffectsShader)
    effects.controller:onGameStart() -- the callbacks onAttach and onDetach
    eq(effects.getName(12), 'Astral Wings'); eq(effects.getName(13), 'Astral Circle'); eq(effects.getName(14), 'Astral Orbit')
    for _, id in ipairs({ 12, 13, 14 }) do eq(g_attachedEffects.getById(id) ~= nil, true, id) end
    eq(effects.getIconClip(12).width, 104); eq(effects.getIconClip(13), nil)
end)
step('whole set', function() open(ALL) end)
step('the direction of the wings follows the figure', function()
    local creature = get('view').creature:getCreature()
    local wings = creature:getAttachedEffectById(12)
    for _, dir in ipairs({ North, East, South, West }) do
        get('view').creature:setDirection(dir)
        eq(wings:getDirection(), dir, 'wings')
    end
    eq(#creature:getAttachedEffects(), 3)
    get('view').creature:setDirection(South)
end)
for name, dir in pairs({ south = South, north = North, east = East, west = West }) do
    step('turn ' .. name, function() get('view'):setLookDirection(dir) end)
    step('shot ' .. name, function() shot(name) end)
end
for _, id in ipairs({ 'wings', 'auras', 'effects', 'shaders' }) do
    step('list ' .. id, function() get('view'):setLookDirection(South) get('rows'):getChildById(id).radio:onClick() end)
    step('shot list ' .. id, function() shot('list_' .. id) end)
end
step('large outfits', function() open({ type = 1021 }) end)
step('shot large outfits', function() shot('large') end)
step('only shader', function() open({ type = 131, shaders = 'Outfit - Starlight' }) end)
for i = 1, 4 do step('shot shader ' .. i, function() shot('shader' .. i) end) end

function init()
    local function run(i)
        if not steps[i] then
            pcall(module.destroy)
            g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
            scheduleEvent(function() g_app.exit() end, 500)
            return
        end
        test(steps[i][1], steps[i][2])
        scheduleEvent(function() run(i + 1) end, 600)
    end
    scheduleEvent(function() run(1) end, 4000)
end

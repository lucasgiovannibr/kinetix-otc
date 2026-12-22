-- The medieval set (dragon wings 15 and 16, auras 17 to 20, effects 21 to 24, shader 'Outfit - Embers') in the Customise
-- Character window.
--   powershell -File tools\run_lua_tests.ps1 -Suite vocationset
-- Leaves the captures wtest_vocation_<name>.png in the folder of the settings. Nothing here talks to a real server.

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
        { { 15, 'Dragon Wings' }, { 16, 'Frost Dragon Wings' } },
        { { 17, 'Ring of Fire' }, { 18, 'Crown of Thorns' }, { 19, 'Chains of War' }, { 20, 'Holy Sun' } },
        { { 21, 'Fireballs' }, { 22, 'Ice Shards' }, { 23, 'Dancing Weapons' }, { 24, 'Holy Arrows' } },
        { { 7, 'Outfit - Embers' } })
end

local steps = {}
local function step(name, fn) steps[#steps + 1] = { name, fn } end
local function shot(name) g_app.doScreenshot('wtest_vocation_' .. name .. '.png') end

local NAMES = { [15] = 'Dragon Wings', [16] = 'Frost Dragon Wings', [17] = 'Ring of Fire', [18] = 'Crown of Thorns',
    [19] = 'Chains of War', [20] = 'Holy Sun', [21] = 'Fireballs', [22] = 'Ice Shards', [23] = 'Dancing Weapons',
    [24] = 'Holy Arrows' }
local EMBERS = 'Outfit - Embers'

step('registered', function()
    module, effects = modules.game_outfit, modules.game_attachedeffects
    g_game.getCharacterName = function() return 'Vocation Test' end
    g_game.getLocalPlayer = function() return { isMounted = function() return false end } end
    module.saveSettings = function() end
    g_game.enableFeature(GameWingsAurasEffectsShader)
    effects.controller:onGameStart() -- the callbacks onAttach and onDetach
    for id, name in pairs(NAMES) do
        eq(effects.getName(id), name)
        eq(g_attachedEffects.getById(id) ~= nil, true, id)
        if id > 16 then eq(g_resources.fileExists(effects.getIcon(id) .. '.png'), true, name .. ' icon') end
    end
    eq(effects.getIconClip(15).width, 64); eq(effects.getIconClip(17), nil)
end)
for _, worn in ipairs({
    { 'sorcerer', 130, 15, 17, 21 }, { 'druid', 144, 16, 18, 22 }, { 'knight', 131, 15, 19, 23 }, { 'paladin', 129, 0, 20, 24 }
}) do
    step(worn[1], function()
        open({ type = worn[2], wings = worn[3], auras = worn[4], effects = worn[5] })
        eq(#get('view').creature:getCreature():getAttachedEffects(), worn[3] > 0 and 3 or 2)
        get('view'):setLookDirection(South)
    end)
    step('shot ' .. worn[1], function() shot(worn[1]) end)
end
for name, dir in pairs({ north = North, east = East }) do
    step('turn ' .. name, function()
        if name then open({ type = 131, wings = 15, auras = 19, effects = 23 }) end
        get('view'):setLookDirection(dir)
    end)
    step('shot ' .. name, function() shot(name) end)
end
for _, id in ipairs({ 'wings', 'auras', 'effects', 'shaders' }) do
    step('list ' .. id, function() get('rows'):getChildById(id).radio:onClick() end)
    step('shot list ' .. id, function() shot('list_' .. id) end)
end
step('only shader', function() open({ type = 131, shaders = EMBERS }) end)
for i = 1, 3 do step('shot shader ' .. i, function() shot('shader' .. i) end) end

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

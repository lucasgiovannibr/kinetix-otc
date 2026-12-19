-- Phase 2, group G7 (audit 2026-12-17): spells.lua against spells.json of the 15.40 client (12-2, 12-9), official
-- spell group texts (12-3) and the action bar slot count and scroll step of ActionBar.qml (12-12). No server needed.
--   powershell -File tools\run_lua_tests.ps1 -Suite fase2_magias
-- Each result goes to the log as "LUATEST PASS|FAIL <name>".

local passed, failed = 0, 0
local function report(name, ok, detail)
    if ok then passed = passed + 1; g_logger.info('LUATEST PASS ' .. name)
    else failed = failed + 1; g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(detail or '')) end
end
local function test(name, fn) report(name, pcall(fn)) end
local function eq(a, b, label)
    if a ~= b then error((label or 'value') .. ': expected ' .. tostring(b) .. ', got ' .. tostring(a), 2) end
end
local function has(list, value)
    for _, v in ipairs(list or {}) do
        if v == value then return true end
    end
    return false
end

local steps = {}
local function step(fn) steps[#steps + 1] = fn end

-- every entry of the Default profile with this id
local function entriesWithId(id)
    local found = {}
    for name, info in pairs(SpellInfo['Default']) do
        if info.id == id then found[#found + 1] = name end
    end
    return found
end

-- 12-2: ids missing from spells.json 15.40 were kept in phase 2 while the local Canary registered them; phase 3
-- removed them from SpellInfo and unregistered them in the Canary (tests/lua/fase3_magias checks the removal)
step(function()
    local REMOVED = { 48, 79, 95, 108, 109, 191, 277 }
    test('12-2 SpellInfo: the 7 spells outside spells.json 15.40 are gone (phase 3)', function()
        for _, id in ipairs(REMOVED) do
            eq(#entriesWithId(id), 0, 'entries with id ' .. id)
        end
    end)
end)

-- 12-9: Monk on runes 30 and 78; id 172 is only Mud Attack, Magic Patch is 174
step(function()
    test('12-9 Destroy Field Rune (30) and Disintegrate Rune (78) allow Monk', function()
        for _, name in ipairs({ 'Destroy Field Rune', 'Disintegrate Rune' }) do
            local info = SpellInfo['Default'][name]
            eq(info ~= nil, true, name .. ' exists')
            eq(has(info.vocations, 9), true, name .. ' Monk')
            eq(has(info.vocations, 10), true, name .. ' Exalted Monk')
        end
        eq(SpellInfo['Default']['Destroy Field Rune'].id, 30, 'Destroy Field id')
        eq(SpellInfo['Default']['Disintegrate Rune'].id, 78, 'Disintegrate id')
    end)
    test('12-9 id 172 is Mud Attack and Magic Patch is 174', function()
        local with172 = entriesWithId(172)
        eq(#with172, 1, 'entries with id 172')
        eq(with172[1], 'Mud Attack', 'name of 172')
        eq(SpellInfo['Default']['Magic Patch'].id, 174, 'Magic Patch id')
        eq(SpellInfo['Default']['Magic Patch'].clientId, 130, 'Magic Patch icon')
    end)
end)

-- 12-3: group texts of client.en.qm; SpellGroups stays the widget id
step(function()
    test('12-3 SpellGroupNames: official texts', function()
        eq(SpellGroupNames[8], 'Ultimate Strikes', '8')
        eq(SpellGroupNames[9], 'Great Beams', '9')
        eq(SpellGroupNames[10], 'Bursts of Nature', '10')
        eq(SpellGroupNames[11], 'Stance', '11')
        eq(SpellGroupNames[1], 'Attack', '1')
        eq(Spells.getGroupName(99), '', 'unknown group')
    end)
    test('12-3 SpellGroups keeps the widget ids of the cooldown bar', function()
        eq(SpellGroups[8], 'UltimateStrikes', '8')
        eq(SpellGroups[11], 'Virtue', '11')
    end)
    test('12-3 getGroupTexts shows the spaced names', function()
        local names, cooldowns = Spells.getGroupTexts({ id = -1, group = { [1] = 2000, [9] = 6000 } })
        eq(names, tr('Attack') .. ' / ' .. tr('Great Beams'), 'names')
        eq(cooldowns, Spells.formatCooldown(2000) .. ' / ' .. Spells.formatCooldown(6000), 'cooldowns')
        names = Spells.getGroupTexts({ id = -1, group = { [11] = 2000 } })
        eq(names, tr('Stance'), 'stance')
    end)
    test('12-3 cooldown bar tooltips use the official names', function()
        local cd = modules.game_cooldown
        local panel = cd and cd.contentsPanel
        if not panel then error('game_cooldown not loaded') end
        eq(panel:getChildById('progressRectUltimateStrikes'):getTooltip(), tr('Ultimate Strikes'), 'ultimate')
        eq(panel:getChildById('progressRectBurstsOfNature'):getTooltip(), tr('Bursts of Nature'), 'bursts')
        eq(panel:getChildById('progressRectVirtue'):getTooltip(), tr('Stance'), 'stance')
    end)
end)

-- 12-12: numVisibleSlots = floor((space + 2) / 36) and a scroll step of one slot (34 + 2)
step(function()
    local bar = modules.game_actionbar
    test('12-12 visible slots as ActionBar.qml', function()
        eq(bar.SLOT_STEP, 36, 'step')
        eq(bar.getVisibleSlotCount(0), 1, 'no space still shows one')
        eq(bar.getVisibleSlotCount(34), 1, '1 slot')
        eq(bar.getVisibleSlotCount(69), 1, 'one pixel short of 2')
        eq(bar.getVisibleSlotCount(70), 2, '2 slots = 2*34 + 2')
        eq(bar.getVisibleSlotCount(106), 3, '3 slots = 3*34 + 2*2')
        eq(bar.getVisibleSlotCount(105), 2, 'one pixel short of 3')
    end)
    test('12-12 horizontal bar scroll step is 36', function()
        local widget = g_ui.loadUI('/modules/game_actionbar/otui/actionbar', rootWidget)
        local ok, err = pcall(function()
            eq(widget:getChildById('actionScroll'):getStep(), 36, 'step')
        end)
        widget:destroy()
        if not ok then error(err) end
    end)
    test('12-12 side bar scroll step is 36', function()
        local widget = g_ui.loadUI('/modules/game_actionbar/otui/sideactionbar', rootWidget)
        local ok, err = pcall(function()
            eq(widget:getChildById('tabBar').ownScrollBarStep, 36, 'scroll-bar-step')
            local scroll = widget:getChildById('actionScroll')
            if scroll then eq(scroll:getStep(), 36, 'bar step') end
        end)
        widget:destroy()
        if not ok then error(err) end
    end)
end)

step(function()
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

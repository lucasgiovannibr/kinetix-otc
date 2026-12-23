-- Phase 3, group magias_1540 (audit 2026-12-17, item 12-2): spells 48, 79, 95, 108, 109, 191 and 277 are not in
-- spells.json of the 15.40 client (client.exe). The client drops them from SpellInfo and the local Canary no longer
-- registers them (data/scripts/spells/conjuring/conjure_*.lua and support/mentor_other.lua: "-- spell:register()"),
-- so they never come in 0xA4 or 0x2E. No server needed.
--   powershell -File tools\run_lua_tests.ps1 -Suite fase3_magias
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

local steps = {}
local function step(fn) steps[#steps + 1] = fn end

-- not in spells.json 15.40 (client.exe)
local REMOVED = {
    { id = 48, name = 'Conjure Poisoned Arrow', words = 'exevo con pox' },
    { id = 79, name = 'Conjure Bolt', words = 'exevo con mort' },
    { id = 95, name = 'Conjure Power Bolt', words = 'exevo con vis' },
    { id = 108, name = 'Conjure Sniper Arrow', words = 'exevo con hur' },
    { id = 109, name = 'Conjure Piercing Bolt', words = 'exevo con grav' },
    { id = 191, name = 'Conjure Royal Star', words = 'exevo gran con grav' },
    { id = 277, name = 'Mentor Other', words = 'uteta tio' },
}

local function isRemovedId(id)
    for _, spell in ipairs(REMOVED) do
        if tonumber(id) == spell.id then return true end
    end
    return false
end

local function countEntries(data)
    local n = 0
    for _ in pairs(data) do n = n + 1 end
    return n
end

-- 12-2: SpellInfo and the lookups
step(function()
    test('12-2 SpellInfo: no entry with the 7 ids or names, in any profile', function()
        for profile, data in pairs(SpellInfo) do
            for name, info in pairs(data) do
                eq(isRemovedId(info.id), false, profile .. ' ' .. name .. ' id ' .. tostring(info.id))
            end
            for _, spell in ipairs(REMOVED) do
                eq(data[spell.name], nil, profile .. ' ' .. spell.name)
            end
        end
    end)
    test('12-2 lookups by server id (0xA4) and by words find nothing', function()
        for _, spell in ipairs(REMOVED) do
            eq(Spells.getSpellByIcon(spell.id), nil, 'icon ' .. spell.id)
            eq(Spells.getSpellByWords(spell.words), nil, 'words ' .. spell.words)
            eq((Spells.getSpellDataByParamWords(spell.words)), nil, 'param words ' .. spell.words)
        end
    end)
    test('12-2 the official neighbours stay (Conjure Explosive Arrow 49, Enchant Spear 110, Focus Harmony 279)', function()
        eq(SpellInfo['Default']['Conjure Explosive Arrow'].id, 49, 'Conjure Explosive Arrow')
        eq(SpellInfo['Default']['Enchant Spear'].id, 110, 'Enchant Spear')
        eq(SpellInfo['Default']['Focus Harmony'].id, 279, 'Focus Harmony')
    end)
    test('12-2 no rune of SpellRunesData points to the 7 ids', function()
        for itemId, data in pairs(SpellRunesData) do
            eq(isRemovedId(data.id), false, 'rune ' .. itemId)
        end
    end)
end)

-- 12-2: the Spell List builds its rows from SpellInfo without error and without the 7 spells
step(function()
    test('12-2 Spell List loads and lists every SpellInfo entry, none of the 7', function()
        g_modules.ensureModuleLoaded('game_spelllist')
        local window = modules.game_spelllist.spelllistWindow
        assert(window, 'spell list window')
        local list = window:recursiveGetChildById('list')
        assert(list, 'list')
        local rows = list:getChildren()
        eq(#rows, countEntries(SpellInfo['Default']), 'rows')
        for _, row in ipairs(rows) do
            assert(SpellInfo['Default'][row:getId()], 'row without SpellInfo: ' .. row:getId())
        end
        for _, spell in ipairs(REMOVED) do
            eq(list:getChildById(spell.name), nil, 'row ' .. spell.name)
        end
    end)
end)

-- spelllistwidget.qml: Group, Cooldown and Mana / SP explain themselves
step(function()
    test('Spell List captions with the official tooltips', function()
        local window = modules.game_spelllist.spelllistWindow
        local list = window:recursiveGetChildById('list')
        list:focusChild(nil)
        list:focusChild(list:getFirstChild())
        local info = window:recursiveGetChildById('info')
        for id, text in pairs({ group = 'Spell Group', cooldown = 'Spell / Primary Spell Group / Secondary Spell Group',
            mana = 'Mana / Soul Points', level = '' }) do
            local caption = info:getChildById(id):getChildById('caption')
            eq(caption:getTooltip() or '', text ~= '' and tr(text) or '', id)
            eq(caption:isPhantom(), false, id .. ' takes the mouse')
        end
    end)
end)

-- 12-2: the action bar Assign Spell window lists every spell offline (no character) without the 7
step(function()
    test('12-2 action bar Assign Spell loads without the 7 spells', function()
        g_modules.ensureModuleLoaded('game_actionbar')
        local mod = modules.game_actionbar
        local closed = false
        local ok, err = pcall(function()
            mod.assignSpell(nil, nil, { onAccept = function() end, onClose = function() closed = true end })
            local win = mod.getAssignWindow()
            assert(win, 'assign window')
            local spellList = win:recursiveGetChildById('spellList')
            local rows = spellList:getChildren()
            eq(#rows, countEntries(SpellInfo['Default']), 'rows (no character: all spells)')
            for _, row in ipairs(rows) do
                eq(isRemovedId(row:getId()), false, 'row id ' .. row:getId())
            end
        end)
        mod.closeAssignWindow()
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

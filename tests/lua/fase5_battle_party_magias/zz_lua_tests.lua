-- Phase 5 offline tests, group "battle_party_magias":
--   11-18 the Battle List re-sorts by distance once per 100 ms window instead of on every step;
--         the Party List 500 ms cycle runs only in a party with the window visible
--   12-10 spell lookups by words/id read an index (same results as the old linear search);
--         the action bar keeps the spell of each multi action until its text changes
--   16-12 the ASSUMED(15.40) of the area stay (no proof in battlelist.qml, spelllistwidget.qml,
--         client.en.qm nor the decompiled client.exe)
--   powershell -File tools\run_lua_tests.ps1 -Suite fase5_battle_party_magias
-- Each result goes to the log as "LUATEST PASS|FAIL <name>".

local passed, failed = 0, 0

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

local function test(name, fn)
    local ok, err = pcall(fn)
    report(name, ok, err)
end

-- replaces tbl[name] while fn runs, restoring it even on error
local function withField(tbl, name, stub, fn)
    local real = tbl[name]
    tbl[name] = stub
    local ok, err = pcall(fn)
    tbl[name] = real
    if not ok then error(err, 0) end
end

local function source(path)
    local text = g_resources.readFileContents(path)
    assert(text and #text > 0, 'cannot read ' .. path)
    return text
end

local function count(text, pattern)
    local n = 0
    for _ in text:gmatch(pattern) do n = n + 1 end
    return n
end

-- old linear search of gamelib/spells.lua, kept here as the reference
local function linearByWords(words)
    for profile, data in pairs(SpellInfo) do
        for k, spell in pairs(data) do
            if spell.words == words then return spell, profile, k end
        end
    end
end

local function linearById(id)
    for profile, data in pairs(SpellInfo) do
        for k, spell in pairs(data) do
            if spell.id == id then return spell, profile, k end
        end
    end
end

local function linearByParamWords(words)
    for _, data in pairs(SpellInfo) do
        for _, spell in pairs(data) do
            local inputWords = words:lower()
            local spellWords = spell.words:lower()
            local quoteStartIndex = inputWords:find('%"')
            if not spell.parameter then
                if inputWords == spellWords then return spell, nil end
            elseif quoteStartIndex then
                local spellPart = inputWords:sub(1, quoteStartIndex - 1):match('^%s*(.-)%s*$')
                if spellPart == spellWords then return spell, inputWords:sub(quoteStartIndex + 1) end
            elseif inputWords == spellWords then
                return spell, nil
            end
        end
    end
    return nil, nil
end

local function runSpells()
    test('12-10 spells: index by words and by id gives the same result as the linear search', function()
        Spells.resetIndex()
        local checked = 0
        for _, data in pairs(SpellInfo) do
            for _, spell in pairs(data) do
                local a, ap, ak = Spells.getSpellByWords(spell.words)
                local b, bp, bk = linearByWords(spell.words)
                eq(a, b, 'byWords ' .. spell.words)
                eq(ap, bp, 'profile ' .. spell.words)
                eq(ak, bk, 'key ' .. spell.words)
                local c, cp, ck = Spells.getSpellByIcon(spell.id)
                local d, dp, dk = linearById(spell.id)
                eq(c, d, 'byId ' .. spell.id)
                eq(cp, dp, 'profile id ' .. spell.id)
                eq(ck, dk, 'key id ' .. spell.id)
                eq(Spells.getSpellDataById(spell.id), d, 'getSpellDataById ' .. spell.id)
                eq(Spells.getSpellProfileById(spell.id), dp, 'getSpellProfileById ' .. spell.id)
                eq(Spells.getSpellDataByWords(spell.words), b, 'getSpellDataByWords ' .. spell.words)
                eq(Spells.getSpellProfileByWords(spell.words), bp, 'getSpellProfileByWords ' .. spell.words)
                eq(Spells.getSpellNameByWords(spell.words), bk, 'getSpellNameByWords ' .. spell.words)
                local p, pp = Spells.getSpellDataByParamWords(spell.words)
                local q, qp = linearByParamWords(spell.words)
                eq(p, q, 'byParamWords ' .. spell.words)
                eq(pp, qp, 'param ' .. spell.words)
                checked = checked + 1
            end
        end
        assert(checked > 100, 'too few spells: ' .. checked)
    end)

    test('12-10 spells: getSpellByWords trims and lowers the input, unknown words give nil', function()
        local spell, profile, key = Spells.getSpellByWords('  EXURA  ')
        eq(key, 'Light Healing', 'key')
        eq(profile, 'Default', 'profile')
        eq(spell and spell.id, 1, 'id')
        eq(Spells.getSpellByWords('exura nothing'), nil, 'unknown')
        eq(Spells.getSpellByIcon(-1), nil, 'unknown id')
        -- getSpellDataByWords stays exact, as before
        eq(Spells.getSpellDataByWords('EXURA'), nil, 'exact words')
    end)

    test('12-10 spells: words with a parameter ("exiva "name")', function()
        local cases = { 'exiva "Bob', 'EXIVA "Some Name', 'exiva', 'exura "x', 'utevo res "rat', 'exiva  "bob',
            'nothing "x', '' }
        for _, words in ipairs(cases) do
            local a, ap = Spells.getSpellDataByParamWords(words)
            local b, bp = linearByParamWords(words)
            eq(a, b, 'spell of ' .. words)
            eq(ap, bp, 'parameter of ' .. words)
        end
        local spell, parameter = Spells.getSpellDataByParamWords('exiva "Bob')
        eq(spell and spell.name, 'Find Person', 'exiva spell')
        eq(parameter, 'bob', 'exiva parameter')
        eq(Spells.getSpellDataByParamWords('exura "x'), nil, 'no parameter spell')
    end)

    test('12-10 spells: the index follows a replaced SpellInfo', function()
        local real = SpellInfo
        SpellInfo = { Test = { ['Fake'] = { id = 99999, name = 'Fake', words = 'fake words', parameter = false } } }
        local ok, err = pcall(function()
            eq(Spells.getSpellDataById(99999).name, 'Fake', 'fake by id')
            eq(Spells.getSpellDataById(1), nil, 'old id gone')
        end)
        SpellInfo = real
        Spells.resetIndex()
        if not ok then error(err, 0) end
        eq(Spells.getSpellDataById(1).name, 'Light Healing', 'back to the real table')
    end)
end

local function runActionBar()
    local actionbar = modules.game_actionbar
    test('12-10 action bar: the spell of a multi action is parsed once until its text changes', function()
        assert(actionbar and actionbar.getMultiActionSpell, 'getMultiActionSpell missing')
        local calls = 0
        local real = Spells.getSpellDataByParamWords
        withField(Spells, 'getSpellDataByParamWords', function(words)
            calls = calls + 1
            return real(words)
        end, function()
            local action = { chatText = 'Exura' }
            eq(actionbar.getMultiActionSpell(action).name, 'Light Healing', 'first')
            eq(actionbar.getMultiActionSpell(action).name, 'Light Healing', 'second')
            eq(calls, 1, 'parsed once')
            action.chatText = 'exiva "bob'
            eq(actionbar.getMultiActionSpell(action).name, 'Find Person', 'after the text changed')
            eq(calls, 2, 'parsed again after the change')
            local plain = { chatText = 'hello there' }
            eq(actionbar.getMultiActionSpell(plain), nil, 'not a spell')
            eq(actionbar.getMultiActionSpell(plain), nil, 'not a spell, cached')
            eq(calls, 3, 'a text that is not a spell is cached too')
        end)
    end)

    test('12-10 action bar: cooldown handlers use the cache, not a parse per button', function()
        local text = source('/modules/game_actionbar/game_actionbar.lua')
        eq(count(text, 'getSpellDataByParamWords%(actionData'), 0, 'direct parse in the cooldown loop')
        eq(count(text, 'getMultiActionSpell%(actionData%)'), 3, 'definition + onSpellCooldown + onSpellGroupCooldown')
    end)
end

local function fakeBattleInstance(battle, creatures)
    local instance = setmetatable({
        panel = {},
        binaryTree = {},
        battleButtons = {},
        corrected = 0
    }, { __index = battle.BattleListInstance })
    instance.getSortType = function() return 'distance' end
    instance.correctBattleButtons = function(self) self.corrected = self.corrected + 1 end
    for _, c in ipairs(creatures) do
        local mob = { getPosition = function() return c.pos end }
        instance.binaryTree[#instance.binaryTree + 1] = { id = c.id, distance = c.distance }
        instance.battleButtons[c.id] = { creature = mob, data = { distance = c.distance } }
    end
    return instance
end

local function runBattle()
    local battle = modules.game_battle
    test('11-18 battle: walking re-sorts by distance once, not inside each step event', function()
        local text = source('/modules/game_battle/battle.lua')
        eq(count(text, 'instance:scheduleDistanceResort%(%)'), 1, 'step handler schedules')
        assert(not text:find('TODO: If the amount of creatures is higher', 1, true), 'old per-step sort still there')
        assert(text:find('self:cancelDistanceResort()', 1, true), 'destroy cancels the pending re-sort')
    end)

    test('11-18 battle: many steps inside 100 ms give one re-sort with the right order', function()
        assert(battle and battle.BattleListInstance and battle.BattleListInstance.scheduleDistanceResort,
            'scheduleDistanceResort missing')
        local player = { getPosition = function() return { x = 100, y = 100, z = 7 } end }
        local instance = fakeBattleInstance(battle, {
            { id = 1, distance = 1, pos = { x = 105, y = 100, z = 7 } }, -- now 5
            { id = 2, distance = 2, pos = { x = 101, y = 100, z = 7 } }, -- now 1
            { id = 3, distance = 3, pos = { x = 103, y = 102, z = 7 } }  -- now 3
        })
        local scheduled = {}
        withField(_G, 'scheduleEvent', function(fn, delay)
            scheduled[#scheduled + 1] = { fn = fn, delay = delay }
            return #scheduled
        end, function()
            withField(g_game, 'getLocalPlayer', function() return player end, function()
                for _ = 1, 6 do
                    instance:scheduleDistanceResort()
                end
                eq(#scheduled, 1, 'one event for six steps')
                eq(scheduled[1].delay, 100, 'delay')
                eq(instance.corrected, 0, 'nothing sorted before the event')
                scheduled[1].fn()
                eq(instance.corrected, 1, 'sorted once')
                eq(instance.distanceResortEvent, nil, 'event cleared')
                eq(instance.binaryTree[1].id, 2, 'nearest first')
                eq(instance.binaryTree[2].id, 3, 'middle')
                eq(instance.binaryTree[3].id, 1, 'farthest last')
                -- getDistanceBetween of battle.lua: |dx|-1 + |dy|-1 (each only when > 0), so (5, 0) is 4
                eq(instance.battleButtons[1].data.distance, 4, 'button distance updated')
                instance:scheduleDistanceResort()
                eq(#scheduled, 2, 'a new step after the re-sort schedules again')
            end)
        end)
    end)

    test('11-18 battle: an attack shortcut right after a step sees the new order', function()
        local text = source('/modules/game_battle/battle.lua')
        eq(count(text, 'primary:flushDistanceResort%(%)'), 1, 'Attack First Target flushes the re-sort')
        eq(count(text, 'mainInstance:flushDistanceResort%(%)'), 1, 'attack next/previous flushes the re-sort')
        local player = { getPosition = function() return { x = 100, y = 100, z = 7 } end }
        local instance = fakeBattleInstance(battle, {
            { id = 1, distance = 1, pos = { x = 106, y = 100, z = 7 } },
            { id = 2, distance = 5, pos = { x = 101, y = 100, z = 7 } }
        })
        local removed
        withField(_G, 'scheduleEvent', function() return 'evt' end, function()
            withField(_G, 'removeEvent', function(e) removed = e end, function()
                withField(g_game, 'getLocalPlayer', function() return player end, function()
                    instance:scheduleDistanceResort()
                    instance:flushDistanceResort()
                    eq(removed, 'evt', 'pending event cancelled')
                    eq(instance.corrected, 1, 'sorted at once')
                    eq(instance.binaryTree[1].id, 2, 'nearest first right away')
                    instance:flushDistanceResort()
                    eq(instance.corrected, 1, 'nothing pending: no second sort')
                end)
            end)
        end)
    end)

    test('11-18 battle: cancelDistanceResort removes the pending event', function()
        local instance = fakeBattleInstance(battle, {})
        local removed
        withField(_G, 'scheduleEvent', function() return 'evt' end, function()
            withField(_G, 'removeEvent', function(e) removed = e end, function()
                instance:scheduleDistanceResort()
                instance:cancelDistanceResort()
            end)
        end)
        eq(removed, 'evt', 'removed event')
        eq(instance.distanceResortEvent, nil, 'cleared')
        eq(instance.distanceDirty, false, 'not dirty')
    end)

    test('11-18 battle: re-sort without a player or with another sort does nothing', function()
        local instance = fakeBattleInstance(battle, { { id = 1, distance = 1, pos = { x = 1, y = 1, z = 7 } } })
        withField(g_game, 'getLocalPlayer', function() return nil end, function()
            eq(instance:resortByDistance(), false, 'no player')
        end)
        instance.getSortType = function() return 'name' end
        eq(instance:resortByDistance(), false, 'sorted by name')
        eq(instance.corrected, 0, 'no correction')
    end)
end

local function runParty()
    test('11-18 party: the 500 ms cycle starts only through updateCycle (party + visible window)', function()
        local text = source('/modules/game_partylist/partylist.lua')
        eq(count(text, 'startCycle%(%)'), 2, 'definition + the call in updateCycle')
        assert(text:find('addEvent(updateCycle)', 1, true), 'onOpen goes through updateCycle')
        assert(text:find("window:isVisible() and g_game.isOnline() and isInParty()", 1, true), 'cycle condition')
        assert(text:find('window.onVisibilityChange', 1, true), 'hiding the window stops the cycle')
        assert(text:find('creature:isLocalPlayer() and updateCycle', 1, true), 'shield change of the player')
    end)

    test('11-18 party: the cycle follows the party and the window; back out of a party the list is emptied', function()
        local party = modules.game_partylist
        assert(party and party.getWindow and party.isCycleRunning, 'test hooks missing')
        local window = party.getWindow()
        assert(window, 'party window missing')
        local wasVisible = window:isVisible()
        local shield = ShieldYellow
        local player = { getShield = function() return shield end }
        local refreshes = 0
        withField(g_game, 'isOnline', function() return true end, function()
            withField(g_game, 'getLocalPlayer', function() return player end, function()
                withField(party, 'refresh', function() refreshes = refreshes + 1 end, function()
                    window:setVisible(false)
                    eq(party.isCycleRunning(), false, 'no cycle with the window hidden')
                    refreshes = 0
                    window:setVisible(true)
                    eq(party.isCycleRunning(), true, 'cycle starts: in party and window visible')
                    eq(refreshes, 1, 'first refresh when the cycle starts')
                    window:setVisible(false)
                    eq(party.isCycleRunning(), false, 'hiding the window stops the cycle')
                    -- the player leaves the party while the list is hidden
                    shield = ShieldNone
                    refreshes = 0
                    window:setVisible(true)
                    eq(party.isCycleRunning(), false, 'no cycle out of a party')
                    eq(refreshes, 1, 'shown again out of a party: one refresh empties the list')
                    -- in a party again, then out of it with the list visible
                    shield = ShieldBlue
                    window:setVisible(false)
                    window:setVisible(true)
                    eq(party.isCycleRunning(), true, 'cycle back in a party')
                    shield = ShieldNone
                    refreshes = 0
                    party.getWindow().onVisibilityChange(window, true)
                    eq(party.isCycleRunning(), false, 'leaving the party stops the cycle')
                    eq(refreshes, 1, 'one last refresh after leaving the party')
                    window:setVisible(false)
                end)
            end)
        end)
        window:setVisible(wasVisible)
        eq(party.isCycleRunning(), false, 'no cycle left after the test')
    end)
end

local function runAssumed()
    -- no proof found for these in battlelist.qml, spelllistwidget.qml, client.en.qm or the decompiled client.exe
    test('16-12 battle/party/spells: the ASSUMED(15.40) markers without proof stay', function()
        eq(count(source('/modules/game_battle/battle.lua'), 'ASSUMED%(15%.40%)'), 0, 'battle.lua')
        eq(count(source('/modules/game_battle/battle.otui'), 'ASSUMED%(15%.40%)'), 1, 'battle.otui')
        eq(count(source('/modules/game_partylist/partylist.lua'), 'ASSUMED%(15%.40%)'), 0, 'partylist.lua')
        eq(count(source('/modules/game_spelllist/spelllist.lua'), 'ASSUMED%(15%.40%)'), 2, 'spelllist.lua')
    end)
end

local function run()
    runSpells()
    runActionBar()
    runBattle()
    runParty()
    runAssumed()
end

function init()
    scheduleEvent(function()
        local ok, err = pcall(run)
        if not ok then
            failed = failed + 1
            g_logger.info('LUATEST FAIL setup ' .. tostring(err))
        end
        g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
        scheduleEvent(function() g_app.exit() end, 1200)
    end, 3000)
end

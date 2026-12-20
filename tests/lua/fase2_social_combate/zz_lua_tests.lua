-- Phase 2 (G5) offline tests: NPC currency (05-6), Exiva whitelist and shortcuts (05-9), primary battle list and
-- list limit (11-15), Party List premium/limit (11-19), shared XP range of the Team Finder (11-23), shortcuts
-- (11-33) and Raw XP from 0xAF (13-5).
--   powershell -File tools\run_lua_tests.ps1 -Suite fase2_social_combate
-- Each result goes to the log as "LUATEST PASS|FAIL <name>". Offline, canPerformGameAction() is false, so the real
-- g_game senders return before writing; the tests stub them to capture the arguments.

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

local function withStub(name, stub, fn)
    withField(g_game, name, stub, fn)
end

local function fakePlayer(premium, resources, stock)
    return {
        isPremium = function() return premium end,
        getResourceBalance = function(_, kind) return (resources or {})[kind] or 0 end,
        getInventoryCount = function() return stock or 0 end,
        getLevel = function() return 100 end,
        getExperience = function() return 0 end
    }
end

-- captures the failure / game messages and the info boxes
local function captureMessages(fn)
    local messages = {}
    local textmessage = modules.game_textmessage
    withField(textmessage, 'displayFailureMessage', function(text) messages[#messages + 1] = text end, function()
        withField(textmessage, 'displayGameMessage', function(text) messages[#messages + 1] = text end, function()
            withField(_G, 'displayInfoBox', function(title, text) messages[#messages + 1] = title .. '|' .. text end, fn)
        end)
    end)
    return messages
end

local function run()
    -- 05-6 NPC currency ------------------------------------------------------------------------------------------
    local npc = modules.game_npctrade.controllerNpcTrader

    test('05-6 npc: empty currency name falls back (gold -> Gold Coin, other -> item name)', function()
        eq(npc:resolveCurrencyName(3031, ''), 'Gold Coin', 'gold')
        eq(npc:resolveCurrencyName(22118, 'Silver Token'), 'Silver Token', 'name sent')
        local name = npc:resolveCurrencyName(22118, '')
        assert(type(name) == 'string' and name ~= '', 'item name expected, got ' .. tostring(name))
        eq(npc:resolveCurrencyName(nil, nil), 'Gold Coin', 'nothing sent')
    end)

    test('05-6 npc: non-gold currency shows "Stock:" and the stock of the currency item', function()
        local old = { currencyId = npc.currencyId, playerItems = npc.playerItems, playerMoney = npc.playerMoney }
        npc.currencyId = 22118
        npc.playerItems = { ['22118_0'] = 7, ['22118_1'] = 2, ['3031_0'] = 500 }
        npc.playerMoney = 123456
        local ok, err = pcall(function()
            withStub('getLocalPlayer', function() return fakePlayer(true) end, function()
                eq(npc:isGoldCurrency(), false, 'isGold')
                eq(npc:getBalanceLabel(), tr('Stock:'), 'label')
                eq(npc:getCurrencyStock(), 9, 'stock from 0x7B goods')
                eq(npc:getPlayerMoney(), 9, 'balance is the stock, not the gold')
                eq(npc:getBalanceTooltip(), '', 'no cash/bank tooltip')
            end)
            withStub('getLocalPlayer', function() return fakePlayer(true, nil, 40) end,
                function()
                    eq(npc:getCurrencyStock(), 40, 'stock from the inventory list')
                end)
            npc.currencyId = 3031
            eq(npc:getBalanceLabel(), tr('Gold:'), 'gold label')
            eq(npc:getPlayerMoney(), 123456, 'gold balance')
        end)
        npc.currencyId, npc.playerItems, npc.playerMoney = old.currencyId, old.playerItems, old.playerMoney
        assert(ok, err)
    end)

    -- 05-9 Exiva ---------------------------------------------------------------------------------------------------
    local console = modules.game_console

    test('05-9 exiva: shortcuts Open Exiva Options and Allow/disallow all exist', function()
        assert(Keybind.getAction('Dialogs', 'Open Exiva Options'), 'Dialogs: Open Exiva Options')
        assert(Keybind.getAction('Misc.', 'Allow/disallow all characters to Exiva me'), 'Misc.: Allow/disallow')
    end)

    test('05-9 exiva: outside Optional PvP the shortcut shows "Exiva Options Not Available"', function()
        local messages
        withStub('isOnline', function() return true end, function()
            withStub('canExivaOptions', function() return false end, function()
                messages = captureMessages(function()
                    console.requestExivaOptions()
                    eq(console.toggleExivaAllowAll(), false, 'toggle refused')
                end)
            end)
        end)
        eq(#messages, 2, 'messages')
        eq(messages[1], tr('Exiva Options Not Available') .. '|' ..
            tr('Exiva Options are only available on Optional PvP game worlds.'), 'box')
    end)

    test('05-9 exiva: add/remove one name sends 0xCA with only that name', function()
        local sent = {}
        withStub('canExivaOptions', function() return true end, function()
            withStub('sendExivaOptions', function(...) sent[#sent + 1] = { ... } end, function()
                eq(console.isOnExivaWhitelist('Zed Test'), false, 'not listed yet')
                eq(console.addToExivaWhitelist('Zed Test'), true, 'add')
                eq(#sent, 1, 'add sends')
                eq(#sent[1], 10, 'argument count')
                eq(sent[1][7][1], 'Zed Test', 'added block')
                eq(#sent[1][8], 0, 'removed block')
                -- the server answers 0xCA with the name in the added block
                console.onReceiveExivaOptions(false, false, false, false, true, false, { 'Zed Test' }, {}, {}, {})
                eq(console.isOnExivaWhitelist('zed test'), true, 'listed (case-insensitive)')
                eq(console.addToExivaWhitelist('Zed Test'), false, 'already listed')
                eq(console.removeFromExivaWhitelist('Zed Test'), true, 'remove')
                eq(#sent, 2, 'remove sends')
                eq(#sent[2][7], 0, 'added block on remove')
                eq(sent[2][8][1], 'Zed Test', 'removed block')
                console.onReceiveExivaOptions(false, false, false, false, true, false, {}, { 'Zed Test' }, {}, {})
                eq(console.isOnExivaWhitelist('Zed Test'), false, 'removed')
            end)
        end)
    end)

    test('05-9 exiva: toggle allow-all flips the flag, sends it and writes the official text', function()
        local sent, messages = {}, nil
        local before = console.isExivaAllowAll()
        withStub('isOnline', function() return true end, function()
            withStub('canExivaOptions', function() return true end, function()
                withStub('sendExivaOptions', function(...) sent[#sent + 1] = { ... } end, function()
                    messages = captureMessages(function()
                        eq(console.toggleExivaAllowAll(), true, 'first toggle')
                        eq(console.toggleExivaAllowAll(), true, 'second toggle')
                    end)
                end)
            end)
        end)
        eq(console.isExivaAllowAll(), before, 'back to the start')
        eq(#sent, 2, 'sends')
        eq(sent[1][1], not before, 'first flag')
        eq(sent[2][1], before, 'second flag')
        local onText = tr('You are now allowing all characters to use the spell Exiva on your character.')
        local offText = tr('You no longer allow all characters to use the spell Exiva on your character.')
        eq(messages[1], before and offText or onText, 'first text')
        eq(messages[2], before and onText or offText, 'second text')
    end)

    test('05-9 vip: menu offers "Add/Remove %s to/from Exiva whitelist" on Optional PvP', function()
        local vip = modules.game_viplist
        local function menuTexts()
            local texts = {}
            local realCreate = g_ui.createWidget
            g_ui.createWidget = function(style, parent)
                local widget = realCreate(style, parent)
                if style == 'VipPopupMenu' then
                    widget.addOption = function(_, text) texts[#texts + 1] = text end
                    widget.display = function(self) self:destroy() end
                end
                return widget
            end
            local ok, err = pcall(vip.onVipListLabelMousePress, { vipId = 99001 }, { x = 0, y = 0 }, MouseRightButton)
            g_ui.createWidget = realCreate
            assert(ok, err)
            return table.concat(texts, ';')
        end
        local ok, err = pcall(function()
            withStub('canExivaOptions', function() return true end, function()
                vip.onAddVip(99001, 'Zed Test', VipState.Offline, '', 0, false, {})
                local texts = menuTexts()
                assert(texts:find(tr('Add %s to Exiva whitelist', 'Zed Test'), 1, true), 'add option: ' .. texts)
                console.onReceiveExivaOptions(false, false, false, false, true, false, { 'Zed Test' }, {}, {}, {})
                texts = menuTexts()
                assert(texts:find(tr('Remove %s from Exiva whitelist', 'Zed Test'), 1, true), 'remove option: ' .. texts)
            end)
            withStub('canExivaOptions', function() return false end, function()
                local texts = menuTexts()
                assert(not texts:find('Exiva', 1, true), 'no Exiva option outside Optional PvP: ' .. texts)
            end)
        end)
        console.onReceiveExivaOptions(false, false, false, false, true, false, {}, { 'Zed Test' }, {}, {})
        withStub('removeVip', function() end, function() vip.removeVip(99001) end)
        assert(ok, err)
    end)

    -- 11-15 / 11-33 Battle List ------------------------------------------------------------------------------------
    local battle = modules.game_battle

    test('11-33 battle: shortcuts Attack First Target and Open secondary battle list exist', function()
        assert(Keybind.getAction('Battle List', 'Attack First Target'), 'Attack First Target')
        assert(Keybind.getAction('Windows', 'Open secondary battle list'), 'Open secondary battle list')
        eq(battle.attackFirstTarget(), false, 'offline does nothing')
    end)

    -- fake open lists fill the limit without creating windows
    local function fakeInstance(id)
        return {
            id = id,
            window = { isVisible = function() return true end },
            getName = function() return 'Fake' end,
            isHidingFilters = function() return false end,
            saveFilters = function() end,
            saveHideButtonStates = function() end,
            saveLockState = function() end
        }
    end

    test('11-15 battle: above the limit "You cannot open more battle lists."', function()
        local instances = battle.getBattleListInstances()
        local fakes = {}
        local id = 90000
        while battle.getOpenBattleListCount() < battle.getMaxBattleLists() do
            instances[id] = fakeInstance(id)
            fakes[#fakes + 1] = id
            id = id + 1
        end
        local result
        local ok, err = pcall(function()
            local messages = captureMessages(function()
                withStub('getLocalPlayer', function() return fakePlayer(true) end, function()
                    result = battle.openSecondaryBattleList()
                end)
            end)
            eq(result, false, 'refused')
            eq(messages[1], tr('You cannot open more battle lists.'), 'message')
            eq(battle.canOpenMoreBattleLists(), false, 'canOpenMore')
        end)
        for _, fakeId in ipairs(fakes) do
            instances[fakeId] = nil
        end
        assert(ok, err)
    end)

    test('11-15 battle: "Set as primary battle list" moves the primary and falls back to the main list', function()
        local instances = battle.getBattleListInstances()
        local main = instances[0]
        assert(main, 'main list')
        eq(battle.getPrimaryBattleList(), main, 'main is primary at start')
        local fake = fakeInstance(90100)
        fake.window = nil
        instances[90100] = fake
        local ok, err = pcall(function()
            eq(battle.setPrimaryBattleList(fake), true, 'set')
            eq(battle.getPrimaryBattleList(), fake, 'primary')
            eq(battle.setPrimaryBattleList(fake), false, 'already primary')
            eq(battle.setPrimaryBattleList(main), true, 'back to main')
            eq(battle.getPrimaryBattleList(), main, 'main primary again')
        end)
        instances[90100] = nil
        assert(ok, err)
    end)

    -- 11-19 Party List -----------------------------------------------------------------------------------------------
    local party = modules.game_partylist

    test('11-19 party: without Premium the list does not open', function()
        local result
        local messages = captureMessages(function()
            withStub('getLocalPlayer', function() return fakePlayer(false) end, function()
                result = party.canOpenPartyList()
            end)
        end)
        eq(result, false, 'refused')
        eq(messages[1], tr('You need to have Premium Time to use this feature.'), 'message')
    end)

    test('11-19 party: counts in the limit of battle lists', function()
        local result
        local messages = captureMessages(function()
            withStub('getLocalPlayer', function() return fakePlayer(true) end, function()
                withField(battle, 'canOpenMoreBattleLists', function() return false end, function()
                    result = party.canOpenPartyList()
                end)
            end)
        end)
        eq(result, false, 'refused')
        eq(messages[1], tr('You cannot open the party list if there are too many battle lists open. Close a battle list first.'),
            'message')
        withStub('getLocalPlayer', function() return fakePlayer(true) end, function()
            withField(battle, 'canOpenMoreBattleLists', function() return true end, function()
                eq(party.canOpenPartyList(true), true, 'premium and room')
            end)
        end)
    end)

    -- 11-23 Team Finder ----------------------------------------------------------------------------------------------
    local social = modules.game_social

    test('11-23 team finder: shared XP range = floor(leader*6/5) and floor(max*2/3)', function()
        local cases = { { 100, 80, 120 }, { 250, 200, 300 }, { 7, 5, 8 }, { 1, 0, 1 }, { 333, 266, 399 } }
        for _, case in ipairs(cases) do
            local minLevel, maxLevel = social.sharedXpLevelRange(case[1])
            eq(minLevel, case[2], 'min of ' .. case[1])
            eq(maxLevel, case[3], 'max of ' .. case[1])
        end
        eq(social.sharedXpLevelRange(0), nil, 'no level')
    end)

    -- 13-5 / 11-33 analysers -----------------------------------------------------------------------------------------
    local analyser = modules.game_analyser

    test('11-33 analyser: shortcut Show/hide party hunt analyser exists', function()
        assert(Keybind.getAction('Windows', 'Show/hide party hunt analyser'), 'Show/hide party hunt analyser')
    end)

    test('13-5 analyser: 0xAF raw and final XP go to Raw XP Gain and XP Gain, the total change adds nothing', function()
        local H, X = analyser.HuntingAnalyser, analyser.XPAnalyser
        local fields = { 'rawXPGain', 'xpGain', 'lastExp', 'startExp', 'launchTime' }
        local saved = {}
        for _, f in ipairs(fields) do
            saved[f] = { H[f], X[f] }
        end
        local ok, err = pcall(function()
            local h0raw, h0xp, x0raw, x0xp = H.rawXPGain, H.xpGain, X.rawXPGain, X.xpGain
            analyser.onUpdateExperience(100, 150)
            eq(H.rawXPGain - h0raw, 100, 'hunting raw')
            eq(H.xpGain - h0xp, 150, 'hunting xp')
            eq(X.rawXPGain - x0raw, 100, 'xp analyser raw')
            eq(X.xpGain - x0xp, 150, 'xp analyser xp')
            analyser.onExperienceChange(nil, (H.lastExp or 0) + 150)
            eq(H.xpGain - h0xp, 150, 'not counted twice (hunting)')
            eq(X.xpGain - x0xp, 150, 'not counted twice (xp analyser)')
            eq(H.rawXPGain - h0raw, 100, 'raw not counted twice')
            -- a loss: raw 0, final negative
            analyser.onUpdateExperience(0, -50)
            eq(H.xpGain - h0xp, 100, 'loss')
            eq(H.rawXPGain - h0raw, 100, 'raw unchanged by the loss')
        end)
        for _, f in ipairs(fields) do
            H[f], X[f] = saved[f][1], saved[f][2]
        end
        assert(ok, err)
    end)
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

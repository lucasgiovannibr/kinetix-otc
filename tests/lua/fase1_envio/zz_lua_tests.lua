-- Phase 1 (G2) offline tests: the client->server writers live in C++ (protocolgamesend.cpp) and cannot be captured
-- from Lua, so this suite covers what Lua can see:
--   * the g_game API after the cleanup (removed and changed bindings, new arguments accepted);
--   * the Lua callers, with g_game stubbed, sending the arguments the 15.40 layout needs.
-- The bytes themselves are checked in game with the Canary log (0x2B, 0xEF, 0xC0, 0xBF, 0xED, 0xD2, 0x5F, 0xF3,
-- 0x8F, 0xAB/0xAC).
--   powershell -File tools\run_lua_tests.ps1 -Suite fase1_envio
-- Each result goes to the log as "LUATEST PASS|FAIL <name>". Offline, canPerformGameAction() is false, so the real
-- g_game calls below return before writing anything.
-- NOTE: the "api:" tests only prove the binder arity (the same calls also passed before phase 1); no test here
-- checks the written bytes. The bytes of every sender are checked in game with the Canary log.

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

-- replaces g_game[name] while fn runs, restoring it even on error
local function withStub(name, stub, fn)
    local real = g_game[name]
    g_game[name] = stub
    local ok, err = pcall(fn)
    g_game[name] = real
    if not ok then error(err, 0) end
end

local function run()
    test('api: refreshContainer and debugReport are gone (0xCA/0xE8 mean other things in 15.40)', function()
        eq(g_game.refreshContainer, nil, 'refreshContainer')
        eq(g_game.debugReport, nil, 'debugReport')
    end)

    test('api: the senders kept by phase 1 are still bound', function()
        for _, name in ipairs({ 'sendPartyAnalyzerReset', 'sendPartyAnalyzerPriceType', 'sendPartyAnalyzerPriceValue',
            'transferCoins', 'sendForgeBrowseHistoryRequest', 'forgeRequest', 'preyRequest', 'openPortableForgeRequest',
            'requestOutfit', 'taskHuntingShopPurchase', 'requestItemInfo', 'sendQuickLoot', 'inviteToOwnChannel',
            'excludeFromOwnChannel' }) do
            eq(type(g_game[name]), 'function', name)
        end
    end)

    -- offline these return at canPerformGameAction(); they only prove the binder arity, not the bytes
    test('api (arity only): 0x2B price type takes the requested type', function()
        local ok, err = pcall(g_game.sendPartyAnalyzerPriceType, PriceTypeEnum.Leader)
        assert(ok, err)
        -- the price list goes from a Lua table to the std::map of the binding
        ok, err = pcall(g_game.sendPartyAnalyzerPriceValue, { [3031] = 1, [3035] = 100 })
        assert(ok, err)
    end)

    test('api: 0xF3 requestItemInfo takes only the item', function()
        local ok, err = pcall(g_game.requestItemInfo, Item.create(3031, 1))
        assert(ok, err)
    end)

    test('api (arity only): 0x8F variant 2 without an item', function()
        local ok, err = pcall(g_game.sendQuickLoot, 2)
        assert(ok, err)
    end)

    -- PartyHuntAnalyser menu: the option of the prices sends its type (the opposite of the current lootType)
    local analyser = modules.game_analyser
    local function partyMenu(lootType)
        local party = analyser.PartyHuntAnalyser
        local oldType = party.lootType
        party.lootType = lootType
        local options = {}
        local realCreate = g_ui.createWidget
        g_ui.createWidget = function(style, parent)
            local widget = realCreate(style, parent)
            if style == 'PopupMenu' then
                widget.addOption = function(_, text, callback) options[#options + 1] = { text = text, callback = callback } end
                widget.addSeparator = function() end
                widget.display = function() end
            end
            return widget
        end
        local ok, err
        withStub('getLocalPlayer', function()
            return { getShield = function() return ShieldYellow end }
        end, function()
            ok, err = pcall(analyser.onPartyHuntExtra, { x = 0, y = 0 })
        end)
        g_ui.createWidget = realCreate
        party.lootType = oldType
        assert(ok, err)
        for _, option in ipairs(options) do
            if option.text == tr('Use Leader Configured Values') or option.text == tr('Use Market Value') then
                return option
            end
        end
        error('no option of the prices')
    end

    for _, case in ipairs({ { PriceTypeEnum.Market, 'Use Leader Configured Values', PriceTypeEnum.Leader },
        { PriceTypeEnum.Leader, 'Use Market Value', PriceTypeEnum.Market } }) do
        test('party analyser: lootType ' .. case[1] .. ' -> "' .. case[2] .. '" sends type ' .. case[3], function()
            local option = partyMenu(case[1])
            eq(option.text, tr(case[2]), 'text')
            local count, sent
            withStub('sendPartyAnalyzerPriceType', function(...) count, sent = select('#', ...), ... end, function()
                option.callback()
            end)
            eq(count, 1, 'argument count')
            eq(sent, case[3], 'price type')
        end)
    end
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

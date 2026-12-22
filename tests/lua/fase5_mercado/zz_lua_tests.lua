-- Phase 5 offline tests, group "mercado" (audit 2026-12-17, area 06):
--   06-9  the item list is built once per session, not at each 0xF6; the Locker counts come from a map built once
--         per 0xF6 and give the same numbers as the old linear search
--   06-16 the 0xFFFE/0xFFFF requests and the unused Market constants and helpers are gone, what is used stays;
--         Tibia Coins are found by category (23), not by the fixed id 22118
--   06-20 the ASSUMED(15.40) markers that had no proof stay in t_market.lua
--   powershell -File tools\run_lua_tests.ps1 -Suite fase5_mercado
-- Each result goes to the log as "LUATEST PASS|FAIL <name>". Nothing here talks to a server.

local passed, failed = 0, 0

local SWORD = 3264
local HEALTH_POTION = 266
local TIBIA_COIN = 22118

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

local function runMarket()
    local market = modules.game_market
    assert(market and market.marketWindow, 'market not loaded')
    local panel = market.marketWindow.contentPanel

    market.sendMarketAction = function() end
    market.sendMarketLeave = function() end
    market.getTotalMoney = function() return 1000000000 end

    -- counts the builds of the item list without changing what it does
    local realConfigure = market.configureList
    local builds = 0
    market.configureList = function(...)
        builds = builds + 1
        return realConfigure(...)
    end

    local function fresh()
        market.onMarketGameEnd()
        builds = 0
    end

    test('06-9: two 0xF6 in a row build the item list once', function()
        fresh()
        market.onMarketEnter({ { SWORD, 0, 4 } }, 0, 0, 0)
        eq(builds, 1, 'first 0xF6')
        assert(market.marketWindow:isVisible(), 'window open after the first 0xF6')
        local rows = #panel.category.rows
        assert(rows > 0, 'categories listed')
        -- the server sends 0xF6 again after an offer is created or accepted
        market.onMarketEnter({ { SWORD, 0, 3 } }, 1, 0, 0)
        market.onMarketEnter({ { SWORD, 0, 2 } }, 2, 0, 0)
        eq(builds, 1, 'no new build for the next 0xF6')
        eq(market.getDepotItemCount(SWORD, 0), 2, 'count of the last 0xF6')
        eq(#panel.category.rows, rows, 'same categories')
    end)

    test('06-9: closing and opening again keeps the list, the game end drops it', function()
        fresh()
        market.onMarketEnter({ { SWORD, 0, 4 } }, 0, 0, 0)
        local rows = #panel.category.rows
        market.hide()
        market.onMarketEnter({ { SWORD, 0, 4 } }, 0, 0, 0)
        eq(builds, 1, 'list kept between two openings of the same session')
        eq(#panel.category.rows, rows, 'categories of the cached list')
        assert(market.getItemNameById(SWORD) ~= '', 'item names from the cached list')
        market.onMarketGameEnd()
        assert(not market.marketWindow:isVisible(), 'window closed at the game end')
        eq(market.getDepotItemCount(SWORD, 0), 0, 'depot emptied at the game end')
        market.onMarketEnter({ { SWORD, 0, 4 } }, 0, 0, 0)
        eq(builds, 2, 'next session builds the list again')
    end)

    test('06-9: Locker counts by item and tier as the old linear search', function()
        fresh()
        market.onMarketEnter({
            { SWORD, 0, 4 },
            { SWORD, 2, 7 },
            { SWORD, 0, 99 }, -- a repeated item and tier: the first entry wins, as before
            { HEALTH_POTION, nil, 12 } -- no tier byte: tier 0
        }, 0, 0, 0)
        eq(market.getDepotItemCount(SWORD, 0), 4, 'tier 0')
        eq(market.getDepotItemCount(SWORD, nil), 4, 'nil tier is tier 0')
        eq(market.getDepotItemCount(SWORD, 2), 7, 'tier 2')
        eq(market.getDepotItemCount(SWORD, 1), 0, 'tier not in the Locker')
        eq(market.getDepotItemCount(HEALTH_POTION, 0), 12, 'entry without tier')
        eq(market.getDepotItemCount(1, 0), 0, 'item not in the Locker')
        market.hide()
        eq(market.getDepotItemCount(SWORD, 2), 0, 'hide() empties the counts')
    end)

    test('06-16: Tibia Coins row count same as before (regression; the category lookup is checked by 06-20)', function()
        local thing = g_things.getThingType(TIBIA_COIN, ThingCategoryItem)
        local data = thing and thing:getMarketData()
        assert(data and data.category == MarketCategory.TibiaCoins, 'item 22118 is in category 23 of the assets')
        fresh()
        market.onMarketEnter({}, 0, 0, 0)
        eq(market.getDepotItemCount(TIBIA_COIN, 0), 250, 'transferable coins (resource 91)')
        -- the row refresh after a 0xF6 shows the same number (it used the fixed id 22118 before)
        market.onShowRedirect(Item.create(TIBIA_COIN))
        local shown
        for _, row in ipairs(panel.itemList:getChildren()) do
            if row:isVisible() and row.item:getItemId() == TIBIA_COIN then
                market.onUpdateChildItem(TIBIA_COIN, 0)
                shown = row.item:getItem():getCount()
                break
            end
        end
        eq(shown, 250, 'count of the coin row')
        market.hide()
    end)

    test('06-16: 0xFFFE/0xFFFF requests and unused Market tables are gone', function()
        eq(MarketRequest.OldMyOffers, nil, 'OldMyOffers')
        eq(MarketRequest.OldMyHistory, nil, 'OldMyHistory')
        eq(MarketRequest.MyHistory, 1)
        eq(MarketRequest.MyOffers, 2)
        eq(MarketRequest.BrowseItem, 3)
        for _, name in ipairs({ 'MarketMaxAmount', 'MarketMaxAmountStackable', 'MarketMaxPrice', 'MarketMaxOffers',
            'MarketOfferState', 'MarketOfferStateString', 'MarketCategoryWeapons', 'MarketItemDescriptionStrings',
            'getMarketDescriptionName', 'MarketSlotFilters', 'MarketFilters', 'getMarketSlotFilterId',
            'getMarketSlotFilterName', 'getMarketCategoryId' }) do
            eq(rawget(_G, name), nil, name)
        end
    end)

    test('06-16: what the Market and the Depot Search use stays', function()
        eq(MarketAction.Buy, 0)
        eq(MarketAction.Sell, 1)
        eq(MarketCategory.First, MarketCategory.Armors)
        eq(MarketCategory.Last, MarketCategory.FistWeapons)
        eq(getMarketCategoryName(MarketCategory.TibiaCoins), 'Tibia Coins')
        eq(#market.MarketDetailNames, 26, 'captions of 0xF8 (module env)')
    end)

    test('06-16: dead helpers of market_helpers.lua are gone, the used ones stay', function()
        local env = market
        for _, name in ipairs({ 'convertGold', 'getCoinStepValue', 'MarketSellStatus', 'MarketBuyStatus' }) do
            eq(rawget(env, name), nil, name)
        end
        -- the global ones of gamelib/util.lua are not shadowed by the Market any more
        for _, name in ipairs({ 'convertLongGold', 'setStringColor', 'translateWheelVocation' }) do
            eq(rawget(env, name), nil, 'market copy of ' .. name)
            eq(type(rawget(_G, name)), 'function', 'global ' .. name)
        end
        assert(market.matchText('Magic Plate Armor', 'plate'), 'matchText')
        assert(not market.matchText('Sword', 'axe'), 'matchText no match')
        eq(type(rawget(env, 'getTotalMoney')), 'function', 'getTotalMoney')
        eq(type(rawget(env, 'getTransferableTibiaCoins')), 'function', 'getTransferableTibiaCoins')
    end)

    test('06-20: the ASSUMED(15.40) markers without proof stay', function()
        local text = g_resources.readFileContents('/modules/game_market/t_market.lua')
        local _, count = text:gsub('ASSUMED%(15%.40%)', '')
        eq(count, 3, 'markers in t_market.lua')
        assert(not text:find('22118', 1, true), 'no fixed Tibia Coin id')
    end)

    market.configureList = realConfigure
    market.onMarketGameEnd()
end

local function run()
    local locale = modules.client_locales.getCurrentLocale and modules.client_locales.getCurrentLocale().name
    modules.client_locales.setLocale('en')
    local realPlayer = g_game.getLocalPlayer
    local player = {
        isPremium = function() return true end,
        getName = function() return 'Tester' end,
        getLevel = function() return 500 end,
        getVocation = function() return 1 end,
        getResourceBalance = function(_, kind) return kind == ResourceTypes.COIN_TRANSFERRABLE and 250 or 0 end,
        getOutfit = function() return { type = 128, head = 1, body = 2, legs = 3, feet = 4 } end,
    }
    g_game.getLocalPlayer = function() return player end
    local ok, err = pcall(runMarket)
    g_game.getLocalPlayer = realPlayer
    if locale then modules.client_locales.setLocale(locale) end
    if not ok then error(err, 0) end
end

function init()
    scheduleEvent(function()
        local ok, err = pcall(run)
        if not ok then
            failed = failed + 1
            g_logger.info('LUATEST FAIL setup ' .. tostring(err))
        end
        g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
        scheduleEvent(function() g_app.exit() end, 300)
    end, 3000)
end

-- Phase 1 (audit 2026-12-17, group G4): answers of the Market (0xF9 by request type, tier, items that are no longer
-- chosen, own offers, accept and cancel answers, hide) and of the Store (bundle contents, banner kinds).
--   powershell -File tools\run_lua_tests.ps1 -Suite fase1_store_market
-- The tests named "C++ ..." feed official 15.40 bytes through ProtocolGame:parseTestBuffer and need the readers of
-- group G1 (0xF9 passes the request type, item and tier; 0xFC reads the bundle as {string, Visual}).
-- Each result goes to the log as "LUATEST PASS|FAIL <name>". Nothing here talks to a server.

local passed, failed = 0, 0

local SWORD = 3264
local HEALTH_POTION, MANA_POTION = 266, 268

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

-- little-endian writers for the test packets
local function b8(v) return string.char(v % 256) end
local function b16(v) return b8(v) .. b8(math.floor(v / 256)) end
local function b32(v) return b16(v % 65536) .. b16(math.floor(v / 65536)) end
local function b64(v) return b32(v % 4294967296) .. b32(math.floor(v / 4294967296)) end
local function bstr(s) return b16(#s) .. s end

-- a market item of class 2 or more (the redirect lists tiers 0 to the class), found in the loaded assets
local function findClassifiedItem()
    for _, thing in pairs(g_things.findThingTypeByAttr(ThingAttrMarket, ThingCategoryItem) or {}) do
        local id = thing:getId()
        if thing:getClassification() >= 2 and id ~= 49870 and id ~= 14258 then
            local data = thing:getMarketData()
            if data and data.category and data.category > 0 and data.category <= 31 and data.showAs == id then
                return id
            end
        end
    end
end

-- ------------------------------------------------------------------------------------------------ Market
local function runMarket(player)
    local market = modules.game_market
    assert(market and market.marketWindow, 'market not loaded')
    local panel = market.marketWindow.contentPanel
    local main = panel.mainMarket
    local category, list = panel.category, panel.itemList

    local sentActions, accepted, cancelled = {}, {}, {}
    market.sendMarketAction = function(...) table.insert(sentActions, { ... }) end
    market.sendMarketLeave = function() end
    market.sendMarketAcceptOffer = function(timestamp, counter, amount)
        table.insert(accepted, { timestamp = timestamp, counter = counter, amount = amount })
    end
    market.sendMarketCancelOffer = function(timestamp, counter)
        table.insert(cancelled, { timestamp = timestamp, counter = counter })
    end
    market.getTotalMoney = function() return 1000000000 end

    local function open(items)
        market.onMarketEnter(items or { { SWORD, 0, 4 } }, 0, 0, 0)
    end

    local function findRow(itemId, tier)
        for _, row in ipairs(list:getChildren()) do
            if row.item:getItemId() == itemId and row.item:getItem():getTier() == (tier or 0) then
                return row
            end
        end
    end

    local function chooseItem(itemId, tier)
        market.onShowRedirect(Item.create(itemId))
        local row = findRow(itemId, tier)
        assert(row, 'no row for ' .. itemId .. ' tier ' .. tostring(tier or 0))
        list:focusChild(row)
    end

    -- offers as the C++ reader hands them over, one by one, then the answer itself
    -- each offer: { action (0 buy, 1 sell), amount, price, counter, state }
    local function answer(kind, itemId, tier, offers)
        for _, o in ipairs(offers or {}) do
            local var = (kind == 1 or kind == 2) and kind or itemId
            market.onMarketReadOffer(o[1], o[2], o[4], itemId, o[1] == 0 and 'Buyer' or 'Seller', o[3], o[5] or 0,
                1700000000 + o[4], var, 0)
        end
        market.onMarketBrowse({}, {}, kind, kind == 3 and itemId or 0, kind == 3 and (tier or 0) or 0)
    end

    open()

    test('06-1: an empty own-offers answer (type 2) empties My Offers', function()
        chooseItem(SWORD)
        answer(3, SWORD, 0, { { 0, 10, 300, 1 } })
        eq(#main.buyOffersList.rows, 1, 'item offers')
        panel.myOffersButton:onClick()
        answer(2, SWORD, 0, { { 1, 3, 500, 9 } })
        eq(panel.ownOffers.sellOffersLabel:getText(), 'Sell Offers (1):')
        answer(2, SWORD, 0, {})
        eq(panel.ownOffers.sellOffersLabel:getText(), 'Sell Offers (0):')
        eq(#panel.ownOffers.sellOffersList.rows, 0)
        eq(#main.buyOffersList.rows, 1, 'the offers of the item stay')
    end)

    test('06-1: an empty history answer (type 1) empties Offer History', function()
        panel.historyButton:onClick()
        answer(1, SWORD, 0, { { 0, 3, 500, 9, 3 }, { 1, 3, 500, 10, 1 } })
        eq(#panel.offerHistory.buyOffersList.rows, 1)
        answer(1, SWORD, 0, {})
        eq(#panel.offerHistory.buyOffersList.rows, 0)
        eq(#panel.offerHistory.sellOffersList.rows, 0)
        eq(panel.offerHistory.buyOffersLabel:getText(), 'Buy Offers (0):')
        eq(#main.buyOffersList.rows, 1, 'the offers of the item stay')
        market.cancelButtonAction()
    end)

    test('06-1: an empty item answer (type 3) empties the offers of the item', function()
        answer(3, SWORD, 0, {})
        eq(#main.buyOffersList.rows, 0)
        eq(#main.sellOffersList.rows, 0)
    end)

    test('06-2: My Offers keeps its only offer when the list comes again', function()
        panel.myOffersButton:onClick()
        answer(2, SWORD, 0, { { 1, 3, 500, 9 } })
        eq(panel.ownOffers.sellOffersLabel:getText(), 'Sell Offers (1):')
        market.cancelButtonAction()
        panel.myOffersButton:onClick()
        answer(2, SWORD, 0, { { 1, 3, 500, 9 } })
        eq(panel.ownOffers.sellOffersLabel:getText(), 'Sell Offers (1):', 'reopened')
    end)

    test('06-2: the answer to a cancel (that offer alone) takes only it out', function()
        answer(2, SWORD, 0, { { 1, 3, 500, 9 }, { 1, 4, 600, 11 } })
        eq(panel.ownOffers.sellOffersLabel:getText(), 'Sell Offers (2):')
        local own = panel.ownOffers.sellOffersList
        own:selectRow(own.rows[1])
        market.cancelOwnOffer(true)
        local sent = cancelled[#cancelled]
        assert(sent, 'cancel sent')
        local counter = sent.counter
        local other = counter == 9 and 11 or 9
        -- the Canary answers a cancel with that offer alone and amount 0 (game.cpp: offer.amount = 0)
        answer(2, SWORD, 0, { { 1, 0, counter == 9 and 500 or 600, counter } })
        eq(panel.ownOffers.sellOffersLabel:getText(), 'Sell Offers (1):')
        eq(own.rows[1].counter, other, 'the other offer stays')
        market.cancelButtonAction()
    end)

    test('06-2: two cancels in a row, the second refused (exhausted): only the answered one leaves', function()
        panel.myOffersButton:onClick()
        answer(2, SWORD, 0, { { 1, 3, 500, 41 }, { 1, 4, 600, 42 }, { 1, 5, 700, 43 } })
        local own = panel.ownOffers.sellOffersList
        own:selectRow(own.rows[1])
        market.cancelOwnOffer(true)
        local first = cancelled[#cancelled]
        own:selectRow(own.rows[2])
        market.cancelOwnOffer(true)
        local second = cancelled[#cancelled]
        assert(first and second and first.counter ~= second.counter, 'two cancels sent')
        -- only the answer of the first arrives; the second was refused without an answer
        answer(2, SWORD, 0, { { 1, 0, 1, first.counter } })
        eq(panel.ownOffers.sellOffersLabel:getText(), 'Sell Offers (2):')
        local left = {}
        for _, row in ipairs(own.rows) do left[row.counter] = true end
        assert(left[second.counter], 'the refused cancel keeps its offer')
        assert(not left[first.counter], 'the cancelled offer leaves')
        market.cancelButtonAction()
    end)

    test('06-2: a refused cancel does not take the offer out of the next whole list', function()
        panel.myOffersButton:onClick()
        answer(2, SWORD, 0, { { 1, 3, 500, 51 } })
        local own = panel.ownOffers.sellOffersList
        own:selectRow(own.rows[1])
        market.cancelOwnOffer(true)
        -- refused: no answer; the next whole list (My Offers asked again) has the offer still active
        panel.myOffersButton:onClick()
        answer(2, SWORD, 0, { { 1, 3, 500, 51 } })
        eq(panel.ownOffers.sellOffersLabel:getText(), 'Sell Offers (1):', 'the active offer stays')
        market.cancelButtonAction()
    end)

    test('06-4: a whole list with one offer replaces the list (no accept pending)', function()
        answer(3, SWORD, 0, { { 1, 5, 100, 21 }, { 1, 5, 120, 22 } })
        eq(#main.sellOffersList.rows, 2)
        answer(3, SWORD, 0, { { 1, 5, 100, 21 } })
        eq(#main.sellOffersList.rows, 1, 'the offer that is gone leaves')
    end)

    test('06-4: the answer to an accept (that offer alone) updates it in the list', function()
        answer(3, SWORD, 0, { { 1, 5, 100, 21 }, { 1, 5, 120, 22 } })
        local sell = main.sellOffersList
        sell:selectRow(sell.rows[1])
        main.sellHeader.amountSlider:setValue(2)
        main.sellHeader.acceptButton:onClick()
        local sent = accepted[#accepted]
        assert(sent, 'accept sent')
        local price = sent.counter == 21 and 100 or 120
        answer(3, SWORD, 0, { { 1, 5 - sent.amount, price, sent.counter } })
        eq(#sell.rows, 2, 'the other offer stays')
        local found
        for _, row in ipairs(sell.rows) do
            if row.counter == sent.counter then found = row end
        end
        assert(found, 'accepted offer still listed')
        eq(found:getChildByIndex(2):getText(), tostring(5 - sent.amount), 'amount left')
    end)

    test('06-13: an item answer for another item is not shown', function()
        answer(3, SWORD, 0, { { 0, 1, 50, 31 } })
        eq(#main.buyOffersList.rows, 1)
        answer(3, SWORD + 1, 0, { { 0, 1, 50, 32 }, { 0, 1, 60, 33 } })
        eq(#main.buyOffersList.rows, 1, 'answer of another item dropped')
    end)

    test('06-13: details (0xF8) of another item are not shown', function()
        market.onMarketDetail(SWORD, { [1] = '10' }, {}, {}, 0)
        eq(panel.detailsMarket.detailsList:getText(), 'Armor: 10')
        market.onMarketDetail(SWORD + 1, { [1] = '99' }, {}, {}, 0)
        eq(panel.detailsMarket.detailsList:getText(), 'Armor: 10', 'other item')
    end)

    local classified = findClassifiedItem()
    test('06-3 / 06-13: tier of a type 3 answer and of 0xF8', function()
        assert(classified, 'no classified market item in the assets')
        market.hide()
        -- 3 of tier 2 and 9 of tier 0 in the depot
        open({ { classified, 2, 3 }, { classified, 0, 9 } })
        chooseItem(classified, 2)
        -- the reader of each offer gives tier 0: the tier is the one of the answer
        answer(3, classified, 2, { { 0, 10, 100, 41 } })
        local buy = main.buyOffersList
        eq(#buy.rows, 1)
        buy:selectRow(buy.rows[1])
        eq(main.buyHeader.amountSlider:getMaximum(), 3, 'maximum from the tier-2 items')
        -- the same item with another tier is another answer
        answer(3, classified, 0, { { 0, 10, 100, 42 }, { 0, 10, 100, 43 } })
        eq(#buy.rows, 1, 'tier 0 answer dropped')
        market.onMarketDetail(classified, { [1] = '7' }, {}, {}, 2)
        eq(panel.detailsMarket.detailsList:getText(), 'Armor: 7')
        market.onMarketDetail(classified, { [1] = '8' }, {}, {}, 0)
        eq(panel.detailsMarket.detailsList:getText(), 'Armor: 7', 'tier 0 details dropped')
    end)

    test('NOVO-3: hide() leaves nothing of the answers for the next opening', function()
        market.hide()
        open()
        chooseItem(SWORD)
        -- an own offer read but never answered, then the window closes
        market.onMarketReadOffer(1, 3, 51, SWORD, '', 500, 0, 1700000051, 2, 0)
        market.hide()
        eq(market.getDepotItemCount(SWORD, 0), 0, 'depot emptied')
        open()
        eq(market.getDepotItemCount(SWORD, 0), 4, 'depot of the new 0xF6')
        panel.myOffersButton:onClick()
        market.onMarketBrowse({}, {}, 2, 0, 0)
        eq(panel.ownOffers.sellOffersLabel:getText(), 'Sell Offers (0):')
        market.cancelButtonAction()
    end)

    test('06-6: Class back to All undoes the class filter', function()
        local scroll = market.marketWindow:recursiveGetChildById('itemListScroll')
        for _, row in ipairs(category.rows) do
            if row.categoryId == 1 then row:focus() end
        end
        local all = scroll:getMaximum()
        local classFilter = panel.classFilter
        eq(classFilter:getCurrentOption().text, 'All')
        classFilter:setCurrentIndex(6) -- Class 4
        local class4 = scroll:getMaximum()
        assert(class4 < all, string.format('Class 4 filters (%d of %d)', class4, all))
        classFilter:setCurrentIndex(1) -- All
        eq(scroll:getMaximum(), all, 'whole list again')
    end)

    -- ---------------------------------------------------------------- official bytes (readers of group G1)
    local captured
    local function capture(...) captured = { ... } end
    connect(g_game, { onMarketBrowse = capture })

    test('C++ 0xF9: an empty answer of type 2 carries its type', function()
        market.hide()
        open()
        panel.myOffersButton:onClick()
        answer(2, SWORD, 0, { { 1, 3, 500, 9 } })
        captured = nil
        ProtocolGame.create():parseTestBuffer(b8(0xF9) .. b8(2) .. b32(0) .. b32(0))
        assert(captured, 'onMarketBrowse not called')
        eq(captured[3], 2, 'request type')
        eq(panel.ownOffers.sellOffersLabel:getText(), 'Sell Offers (0):')
        market.cancelButtonAction()
    end)

    test('C++ 0xF9: type 3 carries the item and the tier', function()
        chooseItem(SWORD)
        captured = nil
        -- the tier byte follows the item only when the item is classified (15.40 client.exe, 0xF9_MARKETBROWSE,
        -- item_e_tier); weapons such as SWORD carry a classification in the 15.40 assets
        local thing = g_things.getThingType(SWORD, ThingCategoryItem)
        local tierByte = (thing and thing:getClassification() > 0) and b8(0) or ''
        ProtocolGame.create():parseTestBuffer(b8(0xF9) .. b8(3) .. b16(SWORD) .. tierByte .. b32(0) .. b32(1) ..
            b32(1700000061) .. b16(61) .. b16(7) .. b64(250) .. bstr('Seller'))
        assert(captured, 'onMarketBrowse not called')
        eq(captured[3], 3, 'request type')
        eq(captured[4], SWORD, 'item')
        eq(captured[5], 0, 'tier')
        eq(#main.sellOffersList.rows, 1)
        eq(main.sellOffersList.rows[1]:getChildByIndex(2):getText(), '7')
    end)

    disconnect(g_game, { onMarketBrowse = capture })
    market.hide()
end

-- ------------------------------------------------------------------------------------------------ Store
local function runStore(player)
    local store = modules.game_store
    assert(store, 'store not loaded')
    local ui = store.controllerShop.ui
    local calls = {}
    local real = {}
    local function fake(name)
        real[name] = g_game[name]
        g_game[name] = function(...) calls[#calls + 1] = { name, ... } end
    end
    for _, name in ipairs({ 'sendRequestStoreOfferById', 'sendRequestStoreHome', 'requestStoreOffers',
                            'sendRequestStoreSearch', 'buyStoreOffer', 'requestStoreCategoryLink' }) do
        fake(name)
    end
    real.isOnline = g_game.isOnline
    g_game.isOnline = function() return true end
    ui:show()
    ui:raise()

    local function product(name, extra)
        local data = { name = name, itemId = 3288, subOffers = { { id = 1, price = 100, basePrice = 100, count = 1,
            state = 0, validUntil = 0, coinType = 1, disabled = false } } }
        for key, value in pairs(extra or {}) do data[key] = value end
        return data
    end
    local function showProducts(products)
        store.onParseStoreCreateProducts({ categoryName = 'Potions', offers = products, menuFilter = {} })
        ui.panelItem.listProduct:focusChild(ui.panelItem.listProduct:getFirstChild())
    end
    local function bundleRows()
        local rows = {}
        for _, child in ipairs(ui.panelItem.descriptionPanel.descriptionScrollArea:getChildren()) do
            if child:getId() == 'bundleEntry' then table.insert(rows, child) end
        end
        return rows
    end

    test('07-4: the products of a bundle are listed below the description', function()
        showProducts({ product('Potion Bundle', { bundle = {
            { name = 'Health Potion', type = 3, id = HEALTH_POTION },
            { name = 'Mana Potion', type = 3, id = MANA_POTION } } }) })
        local rows = bundleRows()
        eq(#rows, 2)
        eq(rows[1]:getChildById('name'):getText(), 'Health Potion')
        eq(rows[2]:getChildById('name'):getText(), 'Mana Potion')
        eq(rows[1]:getHeight(), 64)
        local picture = rows[1]:getChildById('picture'):getFirstChild()
        assert(picture, 'picture')
        eq(picture:getItemId(), HEALTH_POTION)
        local found
        for _, child in ipairs(ui.panelItem.descriptionPanel.descriptionScrollArea:getChildren()) do
            if child.text and child.text:getText() == tr('This package contains:') then found = true end -- store_offer_bundle_contents (Phase 5)
        end
        eq(found, true, 'caption')
    end)

    test('07-4: no bundle block for an offer that is not a bundle', function()
        showProducts({ product('Great Health Potion') })
        eq(#bundleRows(), 0)
    end)

    test('07-5: a banner opens the page it names', function()
        local banner = ui.HomePanel.bannerFrame.HomeImagen
        store.onParseStoreCreateHome({ offers = {}, banners = { { image = 'a.png', bannerType = 1, value = 3 } },
            bannerDelay = 0 })
        local before = #calls
        banner:onClick()
        eq(calls[#calls][1], 'requestStoreCategoryLink', 'kind 1: category link')
        eq(calls[#calls][2], 3)
        before = #calls
        store.onParseStoreCreateHome({ offers = {}, banners = { { image = 'b.png', bannerType = 2, text1 = 'x',
            text2 = 'y' } }, bannerDelay = 0 })
        banner:onClick()
        eq(calls[#calls][1], 'requestStoreOffers', 'kind 2: category')
        eq(calls[#calls][2], 'x')
        before = #calls
        -- the kind chooses the page, not the offer id
        store.onParseStoreCreateHome({ offers = {}, banners = { { image = 'd.png', bannerType = 2, text1 = 'x',
            text2 = 'y', offerId = 55 } }, bannerDelay = 0 })
        banner:onClick()
        eq(calls[#calls][1], 'requestStoreOffers', 'kind 2 with an offer id')
        store.onParseStoreCreateHome({ offers = {}, banners = { { image = 'c.png', bannerType = 4, offerId = 55 } },
            bannerDelay = 0 })
        banner:onClick()
        eq(calls[#calls][1], 'sendRequestStoreOfferById')
        eq(calls[#calls][2], 55)
    end)

    test('C++ 0xFC: bundle read as {string, Visual} and shown', function()
        local got
        local function grab(data) got = data end
        connect(g_game, { onParseStoreCreateProducts = grab })
        local visualItem = function(id) return b8(3) .. b16(id) end
        local offer = bstr('Potion Bundle') ..
            b8(1) .. b32(77) .. b16(1) .. b32(100) .. b8(1) .. b8(0) .. b8(0) .. b8(0) .. -- one price
            visualItem(HEALTH_POTION) ..
            b8(0) .. bstr('') .. b16(0) .. b32(0) .. b8(0) .. -- try on, group, popularity, new until, configurable
            b16(2) .. bstr('Health Potion') .. visualItem(HEALTH_POTION) ..
            bstr('Gold Outfit') .. b8(2) .. b16(128) .. b8(1) .. b8(2) .. b8(3) .. b8(4)
        local ok, err = pcall(function()
            ProtocolGame.create():parseTestBuffer(b8(0xFC) .. bstr('Potions') .. b32(0) .. b8(0) .. b8(0) ..
                bstr('') .. b16(0) .. b16(1) .. offer)
        end)
        disconnect(g_game, { onParseStoreCreateProducts = grab })
        assert(ok, err)
        assert(got, 'onParseStoreCreateProducts not called')
        local bundle = got.offers[1].bundle
        eq(#bundle, 2)
        eq(bundle[1].name, 'Health Potion'); eq(bundle[1].type, 3); eq(bundle[1].id, HEALTH_POTION)
        eq(bundle[2].type, 2); eq(bundle[2].id, 128); eq(bundle[2].feet, 4)
        showProducts(got.offers)
        eq(#bundleRows(), 2)
        eq(bundleRows()[2]:getChildById('name'):getText(), 'Gold Outfit')
    end)

    ui:hide()
    for name, fn in pairs(real) do g_game[name] = fn end
end

local function run()
    modules.client_locales.setLocale('en')
    local realPlayer = g_game.getLocalPlayer
    local player = {
        isPremium = function() return true end,
        getName = function() return 'Tester' end,
        getLevel = function() return 500 end,
        getVocation = function() return 1 end,
        getResourceBalance = function() return 0 end,
        getOutfit = function() return { type = 128, head = 1, body = 2, legs = 3, feet = 4 } end,
    }
    g_game.getLocalPlayer = function() return player end
    local ok, err = pcall(runMarket, player)
    if not ok then report('market setup', false, err) end
    ok, err = pcall(runStore, player)
    if not ok then report('store setup', false, err) end
    g_game.getLocalPlayer = realPlayer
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

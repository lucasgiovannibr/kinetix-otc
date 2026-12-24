-- Market offline tests: states and colours of the category list, the item list and the Details page, as in the
-- official QML (MarketCategorySelection, MarketOffersView, MarketDetailsView).
--   powershell -File tools\run_lua_tests.ps1 -Suite market
-- Each result goes to the log as "LUATEST PASS|FAIL <name>". Nothing here talks to a server.

local passed, failed = 0, 0

local DIALOG, SELECTED, DISABLED = '#c0c0c0', '#f4f4f4', '#707070'
local LIST_BACKGROUND, ROW_SELECTED = '#404040', '#585858'
local SWORD, SWORDS_CATEGORY = 3264, 104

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

local function color(widget)
    return colortostring(widget:getColor()):sub(1, 7)
end

local function background(widget)
    return colortostring(widget:getBackgroundColor())
end

local function run()
    modules.client_locales.setLocale('en')
    g_game.setClientVersion(1540)
    g_game.setProtocolVersion(1540)

    local market = modules.game_market
    local sent = {}
    market.sendMarketAction = function(...) table.insert(sent, { ... }) end
    market.sendMarketLeave = function() end
    market.getTotalMoney = function() return 5000 end
    -- without a player the filters refuse every item
    market.checkSortMarketOptions = function() return true end

    local panel = market.marketWindow.contentPanel
    local category, list = panel.category, panel.itemList

    local function open()
        market.onMarketEnter({ { SWORD, 0, 4 } }, 0, 0, 0)
    end

    local function choose(categoryId)
        for _, row in ipairs(category.rows) do
            if row.categoryId == categoryId then
                row:focus()
                return row
            end
        end
    end

    local function findRow(itemId)
        for _, row in ipairs(list:getChildren()) do
            if row.item:getItemId() == itemId then
                return row
            end
        end
    end

    open()

    test('category: official order, nothing chosen on opening', function()
        eq(category.rows[1]:getChildByIndex(1):getText(), 'Armors')
        eq(category.rows[2]:getChildByIndex(1):getText(), 'Amulets')
        local names = {}
        for i, row in ipairs(category.rows) do
            names[i] = row:getChildByIndex(1):getText()
        end
        eq(table.concat(names, ','), 'Armors,Amulets,Boots,Containers,Creature Products,Decoration,Food,' ..
            'Helmets and Hats,Legs,Others,Potions,Quivers,Rings,Runes,Shields,Soul Cores,Tibia Coins,Tools,Valuables,' ..
            'Weapons: Ammo,Weapons: Axes,Weapons: Clubs,Weapons: Distance,Weapons: Fist,Weapons: Swords,' ..
            'Weapons: Wands,Weapons: All')
        eq(category:getSelectedRow(), nil)
        eq(list:getChildCount(), 0)
    end)

    test('category: the chosen row is marked and fills the item list', function()
        local row = choose(SWORDS_CATEGORY)
        eq(background(row):sub(1, 7), ROW_SELECTED)
        eq(color(row:getChildByIndex(1)), SELECTED)
        eq(list:getChildCount() > 0, true)
        eq(panel.oneButton:isEnabled(), true)
        local armors = choose(1)
        eq(color(row:getChildByIndex(1)), DIALOG)
        eq(color(armors:getChildByIndex(1)), SELECTED)
        eq(panel.oneButton:isEnabled(), false)
    end)

    test('items: none in the Locker is at 50% with the disabled colour, the others are not', function()
        panel.searchText:setText('sword')
        local without
        for _, row in ipairs(list:getChildren()) do
            if row.item:getItemId() ~= SWORD then
                without = row
                break
            end
        end
        eq(color(without.name), DISABLED)
        eq(without.item:getOpacity(), 0.5)
        eq(without.itemBackground:getOpacity(), 0.5)
        panel.searchText:setText('')
        market.onShowRedirect(Item.create(SWORD))
        local row = findRow(SWORD)
        eq(color(row.name), DIALOG)
        eq(row.item:getOpacity(), 1)
        eq(row.itemBackground:getOpacity(), 1)
    end)

    test('items: only the chosen row is marked and the list keeps its background', function()
        choose(SWORDS_CATEGORY)
        local first, second = list:getChildByIndex(1), list:getChildByIndex(2)
        eq(background(list):sub(1, 7), LIST_BACKGROUND)
        list:focusChild(first)
        eq(background(first):sub(1, 7), ROW_SELECTED)
        list:focusChild(second)
        eq(first:isOn(), false)
        eq(second:isOn(), true)
        eq(background(second):sub(1, 7), ROW_SELECTED)
        eq(background(list):sub(1, 7), LIST_BACKGROUND, 'list')
        eq(sent[#sent][2], second.item:getItemId())
    end)

    test('items: the mark follows the item when the list scrolls', function()
        local id = list:getChildByIndex(2).item:getItemId()
        local scroll = market.marketWindow:recursiveGetChildById('itemListScroll')
        scroll:setValue(2)
        eq(list:getChildByIndex(1).item:getItemId(), id)
        eq(list:getChildByIndex(1):isOn(), true)
        eq(list:getChildByIndex(2):isOn(), false)
        scroll:setValue(20)
        for _, row in ipairs(list:getChildren()) do
            eq(row:isOn(), false)
        end
        scroll:setValue(1)
        eq(list:getChildByIndex(2):isOn(), true)
    end)

    test('search: takes the mark from the category', function()
        panel.searchText:setText('sword')
        eq(category:getSelectedRow(), nil)
        eq(list:getChildCount() > 0, true)
        choose(1)
        eq(panel.searchText:getText(), '')
        eq(category:getSelectedRow().categoryId, 1)
    end)

    test('details: fields in the order of the packet with the official captions', function()
        market.onMarketDetail(SWORD, { [1] = '10', [10] = 'knights', [15] = '35.00 oz', [26] = 'x', [2] = '' }, {}, {}, 0)
        eq(panel.detailsMarket.detailsList:getText(),
            'Armor: 10\nVocations: knights\nWeight: 35.00 oz\nImbuement Effect: x')
        eq(color(panel.detailsMarket.detailsList), DIALOG)
        eq(panel.detailsMarket.detailsList:isEditable(), false)
    end)

    test('details: statistics, with and without transactions', function()
        market.onMarketDetail(SWORD, {}, { { 0, 0, 10, 12000, 1500, 800 } }, { { 0, 0, 0, 0, 0, 0 } }, 0)
        eq(panel.detailsMarket.statisticsList:getText(), table.concat({
            'Buy Offers:', '  Number of Transactions: 10', '  Highest Price: 1,500 gold', '  Average Price: 1,200 gold',
            '  Lowest Price: 800 gold', 'Sell Offers:', '  Number of Transactions: 0', '  Highest Price: 0 gold',
            '  Average Price: 0 gold', '  Lowest Price: 0 gold' }, '\n'))
    end)

    -- ------------------------------------------------------------ rules of the offers and of Create Offer
    local COIN = 22118
    local function offer(action, amount, price, counter, name)
        return { action, amount, counter, 0, price, 0, 1700000000 + counter, 3, 0 }, name or 'Seller'
    end
    local function browse(itemId, buys, sells)
        for _, o in ipairs(buys) do
            market.onMarketReadOffer(0, o[2], o[4], itemId, o[5] or 'Buyer', o[3], 0, 1700000000 + o[4], 3, 0)
        end
        for _, o in ipairs(sells) do
            market.onMarketReadOffer(1, o[2], o[4], itemId, o[5] or 'Seller', o[3], 0, 1700000000 + o[4], 3, 0)
        end
        market.onMarketBrowse({}, {})
    end
    local function chooseItem(itemId)
        market.onShowRedirect(Item.create(itemId))
        list:focusChild(findRow(itemId))
    end
    local main = panel.mainMarket
    local realPlayer = g_game.getLocalPlayer
    local premium = { isPremium = function() return true end, getName = function() return 'Tester' end }
    g_game.getLocalPlayer = function() return premium end

    test('fee: 2.5%, at least 20 and at most 2,500,000', function()
        eq(market.getMarketFee(1, 100), 20)
        eq(market.getMarketFee(10, 1000), 250)
        eq(market.getMarketFee(1, 999999999999), 2500000)
        eq(market.getMarketFee(0, 100), 0)
    end)

    test('accept: maximum from the money (sell offers) and from the depot (buy offers); dimmed when 0', function()
        market.hide(); open(); market.onStoreInit('', 25)
        chooseItem(SWORD)
        -- money 5000: a sell offer of 2000 each can be bought 2 times; the depot has 4 swords
        browse(SWORD, { { 0, 10, 300, 1 } }, { { 1, 5, 2000, 2 }, { 1, 3, 9000, 3 } })
        local sell = main.sellOffersList
        eq(#sell.rows, 2)
        sell:selectRow(sell.rows[1])
        eq(main.sellHeader.amountSlider:getMaximum(), 2)
        eq(main.sellHeader.amountSlider:getValue(), 1)
        eq(main.sellHeader.totalValue:getText(), '2,000')
        eq(main.sellHeader.acceptButton:isEnabled(), true)
        eq(sell.rows[2]:getChildByIndex(1):isOn(), true, 'dimmed')
        eq(color(sell.rows[2]:getChildByIndex(1)), '#808080')
        main.buyOffersList:selectRow(main.buyOffersList.rows[1])
        eq(main.buyHeader.amountSlider:getMaximum(), 4)
        sell:selectRow(nil)
        eq(main.sellHeader.acceptButton:isEnabled(), false)
        eq(main.sellHeader.amountValue:getText(), '0')
    end)

    test('tibia coins: amounts in packs of 25 (coinsPacketSize)', function()
        market.getTransferableTibiaCoins = function() return 130 end
        market.getTotalMoney = function() return 10000000 end
        chooseItem(COIN)
        browse(COIN, { { 0, 100, 40000, 4 } }, { { 1, 60, 41000, 5 } })
        main.sellOffersList:selectRow(main.sellOffersList.rows[1])
        local bar = main.sellHeader.amountSlider
        eq(bar:getMinimum(), 25); eq(bar:getMaximum(), 50); eq(bar:getStep(), 25)
        main.buyOffersList:selectRow(main.buyOffersList.rows[1])
        eq(main.buyHeader.amountSlider:getMaximum(), 100, 'coins 130 -> 100')
        -- create: sell up to 125 (130 transferable)
        main.offerTypeGroup:selectWidget(main.createOfferSell)
        main.piecePriceCreate:setText('40000')
        eq(main.createAmountSlider:getMinimum(), 25)
        eq(main.createAmountSlider:getMaximum(), 125)
        eq(main.createAmountValue:getText(), '25')
        main.createAmountSlider:setValue(37)
        eq(main.createAmountValue:getText(), '25', 'pack below')
        market.getTotalMoney = function() return 5000 end
    end)

    test('create: summary of a sell and of a buy offer, Create only with amount and price', function()
        chooseItem(SWORD)
        browse(SWORD, {}, {})
        main.offerTypeGroup:selectWidget(main.createOfferSell)
        eq(main.createButton:isEnabled(), false)
        main.piecePriceCreate:setText('1000')
        eq(main.createAmountSlider:getMaximum(), 4)
        main.createAmountSlider:setValue(4)
        local summary = main.summary
        eq(summary.grossRow.label:getText(), 'Gross Profit:')
        eq(summary.grossRow.value:getText(), '4,000')
        eq(summary.feeRow.value:getText(), '100')
        eq(summary.totalRow.label:getText(), 'Total Profit:')
        eq(summary.totalRow.value:getText(), '3,900')
        main.piecePriceCreate:setText('12a3')
        eq(main.piecePriceCreate:getText(), '123')
        main.offerTypeGroup:selectWidget(main.createOfferBuy)
        eq(main.piecePriceCreate:getText(), '', 'type change empties the price')
        main.piecePriceCreate:setText('1000')
        -- money 5000: 4 x 1000 + fee 100 = 4100 fits, 5 x 1000 + 125 does not
        eq(main.createAmountSlider:getMaximum(), 4)
        eq(summary.grossRow.label:getText(), 'Price:')
        eq(summary.totalRow.label:getText(), 'Total Price:')
    end)

    test('create: no new offer with 100 active offers', function()
        market.onMarketEnter({ { SWORD, 0, 4 } }, 100, 0, 0)
        main.offerTypeGroup:selectWidget(main.createOfferSell)
        main.piecePriceCreate:setText('1000')
        eq(main.createButton:isEnabled(), false)
        market.onMarketEnter({ { SWORD, 0, 4 } }, 3, 0, 0)
        main.piecePriceCreate:setText('1000')
        eq(main.createButton:isEnabled(), true)
    end)

    test('dubious: 25% away from the average with enough statistics', function()
        local stats = {}
        for day = 1, 5 do table.insert(stats, { day, 0, 2, 2000, 1000, 1000 }) end
        market.onMarketDetail(SWORD, {}, stats, stats, 0)
        browse(SWORD, { { 0, 1, 750, 6 }, { 0, 1, 900, 7 } }, { { 1, 1, 1250, 8 } })
        local buy, sell = main.buyOffersList, main.sellOffersList
        eq(buy.rows[1].dubious, true); eq(buy.rows[2].dubious, false); eq(sell.rows[1].dubious, true)
        eq(color(sell.rows[1]:getChildByIndex(1)), '#c87d7d')
        sell:selectRow(sell.rows[1])
        eq(color(sell.rows[1]:getChildByIndex(1)), '#b01111')
    end)

    test('states: Details, My Offers and History; Esc goes back to the offers', function()
        panel.detailsButton:onClick()
        eq(main:isVisible(), false); eq(panel.detailsMarket:isVisible(), true)
        eq(panel.closeButton:getText(), 'Market')
        market.cancelButtonAction()
        eq(main:isVisible(), true); eq(panel.closeButton:getText(), 'Close')
        panel.myOffersButton:onClick()
        eq(market.marketWindow:getText(), 'My Offers')
        eq(panel.ownOffers:isVisible(), true); eq(panel.category:isVisible(), false)
        eq(panel.currentOffersButton:isVisible(), true); eq(panel.offersButton:isVisible(), false)
        market.onMarketReadOffer(1, 3, 9, SWORD, '', 500, 0, 1700000100, 2, 0)
        market.onMarketBrowse({}, {})
        eq(panel.ownOffers.sellOffersLabel:getText(), 'Sell Offers (1):')
        -- 64 of the official, wider only when the translation asks for it
        local cancel = panel.ownOffers.sellCancelOffer
        assert(cancel:getWidth() == math.max(64, cancel:getTextSize().width + cancel:getPaddingLeft() +
            cancel:getPaddingRight() + 6), 'cancel width ' .. cancel:getWidth())
        panel.historyButton:onClick()
        eq(market.marketWindow:getText(), 'Offer History')
        market.onMarketReadOffer(0, 3, 9, SWORD, '', 500, 3, 1700000100, 1, 0)
        market.onMarketReadOffer(1, 3, 10, SWORD, '', 500, 1, 1700000100, 1, 0)
        market.onMarketBrowse({}, {})
        eq(panel.offerHistory.buyOffersList.rows[1]:getChildByIndex(6):getText(), 'bought')
        eq(panel.offerHistory.sellOffersList.rows[1]:getChildByIndex(6):getText(), 'cancelled')
        market.cancelButtonAction()
        eq(market.marketWindow:getText(), 'Market'); eq(panel.category:isVisible(), true)
    end)

    test('layout: Create Offer parts do not overlap', function()
        local field, summary = main.piecePriceCreate:getRect(), main.summary:getRect()
        eq(field.x + field.width + 15 <= summary.x, true,
            string.format('field before summary (%d+%d, %d)', field.x, field.width, summary.x))
        eq(main.anonymous:getRect().y >= summary.y + summary.height, true, 'anonymous below summary')
        eq(panel.coinPanel:getWidth(), 104)
    end)

    g_game.getLocalPlayer = realPlayer

    test('opening again: no category of the last time', function()
        choose(SWORDS_CATEGORY)
        market.hide()
        open()
        eq(category:getSelectedRow(), nil)
        panel.lockerOnly:setChecked(true)
        panel.lockerOnly:setChecked(false)
        eq(list:getChildCount(), 0)
    end)

    market.hide()
end

-- screenshots: the window with a sword, offers (one dimmed, one dubious) and an offer being created; then Details and
-- Offer History. Each one is taken a frame later, so they go one after another.
local function captures(done)
    local market = modules.game_market
    local panel = market.marketWindow.contentPanel
    local main = panel.mainMarket
    local realPlayer = g_game.getLocalPlayer
    g_game.getLocalPlayer = function()
        return { isPremium = function() return true end, getName = function() return 'Tester' end }
    end
    market.onMarketEnter({ { 3264, 0, 4 } }, 2, 0, 0)
    for _, row in ipairs(panel.category.rows) do
        if row.categoryId == 104 then row:focus() end
    end
    market.onShowRedirect(Item.create(3264))
    panel.itemList:focusChild(panel.itemList:getFirstChild())
    local stats = {}
    for day = 1, 5 do table.insert(stats, { day, 0, 4, 4000, 1200, 800 }) end
    market.onMarketDetail(3264, { [1] = '3', [2] = '14', [4] = '12', [10] = 'knights', [15] = '35.00 oz' }, stats, stats, 0)
    market.onMarketReadOffer(0, 12, 1, 3264, 'Buyer Name', 700, 0, 1765000000, 3, 0)
    market.onMarketReadOffer(0, 3, 2, 3264, 'Another Buyer', 950, 0, 1765000300, 3, 0)
    market.onMarketReadOffer(1, 5, 3, 3264, 'Seller Name', 1100, 0, 1765000600, 3, 0)
    market.onMarketReadOffer(1, 2, 4, 3264, 'Rich Seller', 9000, 0, 1765000900, 3, 0)
    market.onMarketBrowse({}, {})
    main.sellOffersList:selectRow(main.sellOffersList.rows[1])
    main.piecePriceCreate:setText('1000')
    main.createAmountSlider:setValue(3)
    g_game.getLocalPlayer = realPlayer
    local steps = {
        function() end,
        function() g_app.doScreenshot('wtest_market_offers.png') end,
        function() panel.detailsButton:onClick() end,
        function() g_app.doScreenshot('wtest_market_details.png') end,
        function()
            panel.myOffersButton:onClick()
            market.onMarketReadOffer(1, 3, 9, 3264, '', 500, 0, 1765000100, 2, 0)
            market.onMarketReadOffer(0, 20, 10, 3264, '', 450, 0, 1765000200, 2, 0)
            market.onMarketBrowse({}, {})
        end,
        function() g_app.doScreenshot('wtest_market_myoffers.png') end,
        function()
            panel.historyButton:onClick()
            market.onMarketReadOffer(0, 3, 9, 3264, '', 500, 3, 1765000100, 1, 0)
            market.onMarketReadOffer(1, 3, 10, 3264, '', 500, 1, 1765000100, 1, 0)
            market.onMarketBrowse({}, {})
        end,
        function() g_app.doScreenshot('wtest_market_history.png') end,
        function() market.hide(); done() end
    }
    local i = 0
    local function nextStep()
        i = i + 1
        if steps[i] then
            steps[i]()
            scheduleEvent(nextStep, 900)
        end
    end
    nextStep()
end

function init()
    scheduleEvent(function()
        local ok, err = pcall(run)
        if not ok then
            failed = failed + 1
            g_logger.info('LUATEST FAIL setup ' .. tostring(err))
        end
        captures(function()
            g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
            scheduleEvent(function() g_app.exit() end, 300)
        end)
    end, 2500)
end

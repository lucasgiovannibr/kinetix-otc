-- Market (0xF6 enter, 0xF8 detail, 0xF9 browse, 0xF7 leave; client 0xF4 to 0xF8). Montagem e regras tiradas do
-- QML oficial do 15.40 (market.qml, MarketOffersView, MarketCategorySelection, MarketDetailsView, MarketOwnOffers,
-- MarketHistoryView) e do controlador C++ do client.exe (TDisplayMarketOffer).
marketWindow = nil

-- item list of every category: built from the loaded assets (findThingTypeByAttr), which do not change while the
-- game runs, so it is built once per session and not again at each 0xF6 (the Canary sends one after every offer
-- created or accepted)
local marketItems = {}
local marketItemsReady = false
local categoryList = {}
local depotLockerItems = {}
-- count of each item in the Locker by "itemId:tier", built once from each 0xF6 (getDepotItemCount reads it)
local depotCountByKey = {}
local buyOffers = {}
local sellOffers = {}

local lastSelectedItem = {}

local showLockerOnly = false
local mainMarket = nil

local lastItemID = 0
local lastItemTier = 0
-- own offers shown in My Offers (MarketOwnOffers.qml); the whole list comes in each 0xF9 type 2
local myBuyOffers = {}
local mySellOffers = {}
-- offers sent in 0xF8 accept / 0xF7 cancel, waiting for their answer: the local Canary answers each with a 0xF9 that
-- carries only that offer (type 3 after an accept, type 2 after a cancel, with amount 0), every other 0xF9 is a whole
-- list. The Canary may refuse a request (isUIExhausted) without answering, so each request is kept on its own (key
-- timestamp:counter), only the one answered is taken out, and a request with no answer expires.
local pendingAccepts = {}
local pendingCancels = {}
local PENDING_ANSWER_TIMEOUT = 5000

local function pendingKey(offer)
    return tostring(offer.timestamp) .. ':' .. tostring(offer.counter)
end

local function addPending(set, offer)
    set[pendingKey(offer)] = g_clock.millis()
end

-- true (and the request is taken out) when the offer answers a pending request; expired requests are dropped
local function takePending(set, offer)
    local now = g_clock.millis()
    for key, at in pairs(set) do
        if now - at > PENDING_ANSWER_TIMEOUT then
            set[key] = nil
        end
    end
    local key = pendingKey(offer)
    if set[key] then
        set[key] = nil
        return true
    end
    return false
end
-- empties the state of the 0xF9 answers (defined with that state, further down)
local clearAnswerState
local isSearching = false
local isRebuildingCategory = false
-- item of "Show in Market", waiting for the market to open
REDIRECT_TIMEOUT = 5000 -- read by game_stash, which waits as long for the Market to open
local redirectItem
local redirectEvent

-- dialog state (market.qml): OFFERS, DETAILS, MYOFFERS, OFFERHISTORY
local marketState = 'OFFERS'
-- active offers of the player (first byte of 0xF6)
local activeOfferCount = 0
-- size of a Tibia Coin pack (login packet, "coinsPacketSize"); the sliders move in packs of it
local coinPacketSize = 1
-- statistics of the chosen item (0xF8), used for the dubious offers
local itemStatistics = { buy = {}, sell = {} }

-- official limits (tibia.com manual, Trading > The Market, read 2026-12-17): 100 active offers, 64,000 objects per
-- offer, piece price up to 12 digits (999,999,999,999)
local MAX_ACTIVE_OFFERS = 100
local MAX_AMOUNT_PER_OFFER = 64000
local MAX_PIECE_PRICE_DIGITS = 12
-- fee of an offer: 2.5% of the total price, at least 20 and at most 2,500,000 gold (manual; in force since the server
-- save of 2026-10-06, before it was 2% and 1,000,000). It is not paid back when the offer is cancelled or ends.
local FEE_PER_MILLE = 25
local FEE_MIN = 20
local FEE_MAX = 2500000

-- colours of TDisplayMarketOffer (MarketOffersView.qml itemDelegate): styles of t_market.otui, never a hex here
local function styleColor(styleName)
    local style = g_ui.getStyle(styleName)
    return style and style.color
end

local cache = {
    SCROLL_MARKET_ITEMS = {
        listMin = 0,
        listMax = 0,
        listFit = 0,
        listPool = 14,
        listData = {},
        offset = 0,
        scrollDelay = 0
    }
}

local sortButtons = {
    ["levelButton"] = false,
    ["vocButton"] = false,
    ["oneButton"] = false,
    ["twoButton"] = false,
    ["classFilter"] = -1,
    ["tierFilter"] = 0
}

-- Categories that enable hand filter (one-handed/two-handed weapons)
local enableCategories = {17, 18, 19, 20, 21, 27, 32, MarketCategoryWeaponsAxes, MarketCategoryWeaponsClubs,
                          MarketCategoryWeaponsDistance, MarketCategoryWeaponsSwords, MarketCategoryWeaponsWands,
                          MarketCategoryWeaponsAll}
-- Categories that enable classification/tier filters
local enableClassification = {1, 3, 7, 8, 13, 15, 17, 18, 19, 20, 21, 24, 25, 27, 31, 32, MarketCategoryWeaponsAxes,
                              MarketCategoryWeaponsClubs, MarketCategoryWeaponsDistance, MarketCategoryWeaponsSwords,
                              MarketCategoryWeaponsWands, MarketCategoryWeaponsAll}

-- MarketCategorySelection.qml (15.40): the Class combo is enabled only with enableTierAndClassificationSelection
-- (the category has classified items, or a search is typed) and the Tier combo only with that and
-- enableTierSelection; the Tier options are availableTiers. ASSUMED(15.40): the C++ controller decides both. Here a
-- tier can be chosen unless the class is "None" (class 0 has no tier), and the options go up to the highest tier of
-- the chosen class, as the Exaltation Forge allows (class n -> tier n, class 4 -> tier 10; "All" -> 10).
local MAX_TIER = 10

function getMarketTierLimit(classFilter)
    if classFilter == 0 then
        return nil
    end
    if classFilter == nil or classFilter < 0 or classFilter >= 4 then
        return MAX_TIER
    end
    return classFilter
end

-- fills a combo without firing onOptionChange
local function refillCombo(combo, texts, current)
    local handler = combo.onOptionChange
    combo.onOptionChange = nil
    combo:clearOptions()
    for _, text in ipairs(texts) do
        combo:addOption(text, nil, true)
    end
    if current and texts[current] then
        combo:setCurrentOption(texts[current], true)
    end
    combo.onOptionChange = handler
end

-- the Tier combo follows the chosen class: options 0..limit, disabled without tiers; a tier above the limit goes back
-- to 0
function updateMarketTierFilter(enabled)
    local panel = marketWindow and marketWindow.contentPanel
    if not panel then
        return
    end
    local limit = getMarketTierLimit(sortButtons["classFilter"])
    local tierEnabled = enabled and limit ~= nil
    if not tierEnabled or sortButtons["tierFilter"] > (limit or 0) then
        sortButtons["tierFilter"] = 0
    end
    local texts = {}
    for i = 0, limit or 0 do
        table.insert(texts, tr('Tier %s', i)) -- market_filter_tier "Tier %1"
    end
    refillCombo(panel.tierFilter, texts, sortButtons["tierFilter"] + 1)
    panel.tierFilter:setEnabled(tierEnabled)
end

-- Class combo: All, None, Class 1..4; disabled (only the text greys, as TibiaComboBox) without classified items
function updateMarketClassFilter(enabled)
    local panel = marketWindow and marketWindow.contentPanel
    if not panel then
        return
    end
    if not enabled then
        sortButtons["classFilter"] = -1
    end
    local texts = { tr('All'), tr('None') }
    for i = 1, 4 do
        table.insert(texts, tr('Class %s', i))
    end
    -- option 1 is "All" (-1), option 2 "None" (class 0), option n + 2 "Class n"
    refillCombo(panel.classFilter, texts, sortButtons["classFilter"] + 2)
    panel.classFilter:setEnabled(enabled)
    updateMarketTierFilter(enabled)
end

-- categories with the "Buy %1" button that opens the Store on the same category (showStoreDeeplink)
-- ASSUMED(15.40): the controller decides it in C++; the project had the button only for Potions
local storeDeeplinkCategories = {
    [MarketCategory.Potions] = 'Potions'
}

local function isTibiaCoin(itemId)
    local thing = itemId and itemId > 0 and g_things.getThingType(itemId, ThingCategoryItem)
    if not thing then
        return false
    end
    local data = thing:getMarketData()
    return data and data.category == MarketCategory.TibiaCoins
end

-- tradePacketSize of the QML: the amount sliders move in packs of it and never go below one pack
local function getTradePacketSize(itemId)
    return isTibiaCoin(itemId) and math.max(1, coinPacketSize) or 1
end

local function floorToPacket(value, packet)
    return value - (value % packet)
end

-- MarketOffersView.qml: minimumValue = packet when there is a maximum, maximumValue = maximum without the rest
local function setPacketRange(slider, maximum, packet)
    local top = floorToPacket(math.max(0, maximum), packet)
    slider:setStep(packet)
    slider:setIncrementStep(packet)
    if top <= 0 then
        slider:setRange(0, 0)
    else
        slider:setRange(packet, top)
    end
end

-- the handle can stop anywhere: the value is taken at the pack below
local function sliderValue(slider)
    local packet = slider:getIncrementValue() or 1
    local value = math.floor(slider:getValue())
    if packet > 1 then
        value = math.max(slider:getMinimum(), floorToPacket(value, packet))
    end
    return value
end

local function getMaximumAmountPerOffer(itemId)
    return MAX_AMOUNT_PER_OFFER
end

-- fee of a new offer (MarketOffersView: getMarketFeeMultistring)
function getMarketFee(amount, piecePrice)
    if amount <= 0 or piecePrice <= 0 then
        return 0
    end
    local fee = math.ceil(amount * piecePrice * FEE_PER_MILLE / 1000)
    return math.max(FEE_MIN, math.min(FEE_MAX, fee))
end

-- categoryId of the chosen category (the category list is a TibiaTableView), nil while the search is in use
local function getSelectedCategoryId()
    local row = marketWindow.contentPanel.category:getSelectedRow()
    return row and row.categoryId or nil
end

function onMarketErrorMessage(messageMode, message)
    displayInfoBox(tr('Market Message'), message)
end

function onStoreInit(url, coinsPacketSize)
    if coinsPacketSize and coinsPacketSize > 0 then
        coinPacketSize = coinsPacketSize
    end
end

function init()
    marketWindow = g_ui.displayUI('t_market')
    mainMarket = marketWindow.contentPanel.mainMarket
    setupOfferTables()
    setupCreateOffer()
    setupButtons()
    marketWindow.contentPanel.lockerOnly.onCheckChange = function(self, checked)
        toggleShowLockerOnly(self, checked)
    end

    marketWindow:hide()
    connect(g_game, {
        onGameEnd = onMarketGameEnd,
        onGameStart = hide,
        onStoreInit = onStoreInit,
        onMarketEnter = onMarketEnter,
        onMarketBrowse = onMarketBrowse,
        onMarketDetail = onMarketDetail,
        onMarketReadOffer = onMarketReadOffer,
        onResourcesBalanceChange = onResourcesBalanceChange,
        onMarketLeave = hide
    })

    registerMessageMode(MessageModes.Market, onMarketErrorMessage)
end

function terminate()
    removeEvent(redirectEvent)
    redirectEvent, redirectItem = nil, nil
    disconnect(g_game, {
        onGameEnd = onMarketGameEnd,
        onGameStart = hide,
        onStoreInit = onStoreInit,
        onMarketEnter = onMarketEnter,
        onMarketBrowse = onMarketBrowse,
        onMarketDetail = onMarketDetail,
        onMarketReadOffer = onMarketReadOffer,
        onResourcesBalanceChange = onResourcesBalanceChange,
        onMarketLeave = hide
    })

    unregisterMessageMode(MessageModes.Market, onMarketErrorMessage)

    if marketWindow then
        marketWindow:destroy()
        marketWindow = nil
    end
end

function toggle()
    if UIDialogStack.bringToFront(marketWindow) then
        return
    end
    if marketWindow:isVisible() then
        closeMarket()
    else
        show()
    end
end

-- closes the window without telling the server (the server closed it, or the game ended)
function hide()
    if not marketWindow then
        return
    end
    setMarketState('OFFERS', true)
    onClearMainMarket(true)
    marketWindow:hide()
    marketWindow:unlock()
    onClearSearch()
    lastSelectedItem = {}
    clearAnswerState()
    if modules.game_interface and modules.game_interface.getRootPanel then
        modules.game_interface.getRootPanel():focus()
    end
end

function show()
    marketWindow:lock()
    marketWindow:show(true)
    marketWindow.contentPanel.searchText:focus()
    sortButtons["classFilter"] = -1
    sortButtons["tierFilter"] = 0
end

-- Close button and Esc on the offers: the market closes and the server is told (0xF4)
function closeMarket()
    if not marketWindow or not marketWindow:isVisible() then
        return
    end
    if g_game.isOnline() then
        sendMarketLeave()
    end
    hide()
end

-- market.qml cancelButtonAction: Esc and the Close button go back to the offers first, then close
function cancelButtonAction()
    if marketState ~= 'OFFERS' then
        setMarketState('OFFERS')
    else
        closeMarket()
    end
end

function buyPoints()
    if modules.game_store and modules.game_store.show then
        closeMarket()
        modules.game_store.show()
    elseif Services.getCoinsUrl and Services.getCoinsUrl ~= "" then
        g_platform.openUrl(Services.getCoinsUrl)
    end
end

-- ------------------------------------------------------------------ states (market.qml)
local function setButtonsGroup(myOffers)
    local panel = marketWindow.contentPanel
    panel.offersButton:setVisible(not myOffers)
    panel.detailsButton:setVisible(not myOffers)
    panel.myOffersButton:setVisible(not myOffers)
    panel.currentOffersButton:setVisible(myOffers)
    panel.historyButton:setVisible(myOffers)
end

-- noRequest: only the widgets change (the window is closing)
function setMarketState(state, noRequest)
    if not marketWindow then
        return
    end
    local panel = marketWindow.contentPanel
    local own = state == 'MYOFFERS' or state == 'OFFERHISTORY'
    marketState = state

    -- left column and offers or details (categoryAndOfferView); My Offers and History use the whole width
    for _, child in ipairs(panel:getChildren()) do
        if child.marketLeftColumn then
            child:setVisible(not own)
        end
    end
    mainMarket:setVisible(state == 'OFFERS')
    panel.detailsMarket:setVisible(state == 'DETAILS')
    panel.ownOffers:setVisible(state == 'MYOFFERS')
    panel.offerHistory:setVisible(state == 'OFFERHISTORY')
    setButtonsGroup(own)

    if state == 'MYOFFERS' then
        marketWindow:setText(tr('My Offers'))
    elseif state == 'OFFERHISTORY' then
        marketWindow:setText(tr('Offer History'))
    else
        marketWindow:setText(tr('Market'))
    end
    panel.closeButton:setText(state == 'OFFERS' and tr('Close') or tr('Market'))

    if noRequest then
        return
    end
    if state == 'OFFERS' then
        -- onMarketRefreshOffers: the offers of the chosen item come again
        if not table.empty(lastSelectedItem) then
            sendMarketAction(3, lastSelectedItem.itemId, lastSelectedItem.tier or 0)
        end
    elseif state == 'MYOFFERS' then
        sendMarketAction(2)
    elseif state == 'OFFERHISTORY' then
        sendMarketAction(1)
    end
end

function setupButtons()
    local panel = marketWindow.contentPanel
    panel.offersButton.onClick = function()
        setMarketState('OFFERS')
    end
    panel.detailsButton.onClick = function()
        setMarketState('DETAILS')
    end
    panel.myOffersButton.onClick = function()
        setMarketState('MYOFFERS')
    end
    panel.currentOffersButton.onClick = function()
        setMarketState('MYOFFERS')
    end
    panel.historyButton.onClick = function()
        setMarketState('OFFERHISTORY')
    end
    panel.closeButton.onClick = function()
        cancelButtonAction()
    end
    panel.getCoins.onClick = function()
        buyPoints()
    end
    for _, button in ipairs({ mainMarket.storeButton, panel.detailsMarket.storeButton }) do
        button.onClick = function()
            openStoreDeeplink()
        end
    end
    -- the widgets of the left column hide in My Offers and Offer History
    local left = { 'category', 'levelButton', 'vocButton', 'oneButton', 'twoButton', 'classFilter', 'tierFilter',
                   'lockerOnly', 'itemList', 'selectedItem', 'searchText', 'clearSearchButton' }
    for _, id in ipairs(left) do
        local widget = panel:getChildById(id)
        if widget then
            widget.marketLeftColumn = true
        end
    end
    for _, child in ipairs(panel:getChildren()) do
        -- captions and the frame of the chosen item have no id
        if child:getId() == '' or child:getId():find('^widget') then
            child.marketLeftColumn = true
        end
    end
    local scroll = panel:recursiveGetChildById('itemListScroll')
    if scroll and scroll:getParent() == panel then
        scroll.marketLeftColumn = true
    end
end

-- ------------------------------------------------------------------ Store deeplink ("Buy %1")
function updateStoreButton(categoryId)
    local name = categoryId and storeDeeplinkCategories[categoryId]
    for _, button in ipairs({ mainMarket.storeButton, marketWindow.contentPanel.detailsMarket.storeButton }) do
        button:setVisible(name ~= nil)
        if name then
            button:setText(tr('Buy %s', tr(name)))
        end
    end
    mainMarket.storeButton.categoryName = name
end

function openStoreDeeplink()
    local name = mainMarket.storeButton.categoryName
    if not name or not modules.game_store then
        return
    end
    closeMarket()
    if modules.game_store.openStoreCategory then
        modules.game_store.openStoreCategory(name)
    elseif modules.game_store.show then
        modules.game_store.show()
    end
end

local function depotKey(itemId, tier)
    return tostring(itemId) .. ':' .. tostring(tier or 0)
end

-- 0xF6 items are {itemId, tier, count}; the first entry of an item and tier wins, as the old linear search did
local function setDepotLockerItems(items)
    depotLockerItems = items or {}
    depotCountByKey = {}
    for _, data in pairs(depotLockerItems) do
        local key = depotKey(data[1], data[2])
        if depotCountByKey[key] == nil then
            depotCountByKey[key] = data[3] or 0
        end
    end
end

function getDepotItemCount(itemId, tier)
    local count = depotCountByKey[depotKey(itemId, tier)]
    if count ~= nil then
        return count
    end

    if isTibiaCoin(itemId) then
        return getTransferableTibiaCoins()
    end

    return 0
end

-- ------------------------------------------------------------------ offers read from 0xF9
local marketOffersBuy = {}
local marketOffersSell = {}
local marketHistoryBuy = {}
local marketHistorySell = {}
local marketMyOffersBuy = {}
local marketMyOffersSell = {}
-- kind of the last offer read; only used when onMarketBrowse comes without the request type
local lastBrowseKind = 0

-- the offers of one 0xF9 are read one by one (onMarketReadOffer) and used once, in onMarketBrowse
local function clearReadOffers()
    marketOffersBuy, marketOffersSell = {}, {}
    marketHistoryBuy, marketHistorySell = {}, {}
    marketMyOffersBuy, marketMyOffersSell = {}, {}
    lastBrowseKind = 0
end

-- state of the answers: nothing of the last opening is kept for the next one
clearAnswerState = function()
    clearReadOffers()
    myBuyOffers, mySellOffers = {}, {}
    setDepotLockerItems({})
    pendingAccepts, pendingCancels = {}, {}
end

function onMarketReadOffer(action, amount, counter, itemId, playerName, price, state, timestamp, var, itemTier)
    local offer = {
        timestamp = timestamp,
        counter = counter,
        action = action,
        itemId = itemId,
        amount = amount,
        price = price,
        holder = playerName,
        state = state,
        var = var,
        tier = itemTier or 0,
        itemTier = itemTier or 0
    }

    local buy = action == MarketAction.Buy
    if var == MarketRequest.MyHistory then
        lastBrowseKind = MarketRequest.MyHistory
        table.insert(buy and marketHistoryBuy or marketHistorySell, offer)
    elseif var == MarketRequest.MyOffers then
        lastBrowseKind = MarketRequest.MyOffers
        table.insert(buy and marketMyOffersBuy or marketMyOffersSell, offer)
    else
        lastBrowseKind = 3
        table.insert(buy and marketOffersBuy or marketOffersSell, offer)
    end
end

function onResourcesBalanceChange(value, oldBalance, resourceType)
    if not marketWindow or not marketWindow:isVisible() then
        return
    end
    -- the money or the transferable coins changed: what can be accepted and created changes too
    if resourceType == ResourceTypes.BANK_BALANCE or resourceType == ResourceTypes.GOLD_EQUIPPED
        or resourceType == ResourceTypes.COIN_TRANSFERRABLE then
        refreshOffers()
        requestMaximumOfferCreationAmount()
        updateSummaryValues()
    end
end

-- ------------------------------------------------------------------ item list (MarketCategorySelection.qml)
-- official delegate of the item list: with none of the item in the Locker the slot is at 50% and the name in the
-- disabled colour (states of MarketItemList)
local function setItemRowCount(row, count)
    row.item:getItem():setCount(count)
    row.item:setOn(count == 0)
    row.itemBackground:setEnabled(count > 0)
    row.name:setEnabled(count > 0)
end

local function setItemRowTooltip(row, name, count)
    row.item:setTooltip(tr("%s%s%s%s", comma_value(count), "x", (count > 65000 and "+ " or " "), name))
end

-- one row of the item list; index is the place in cache.SCROLL_MARKET_ITEMS.listData
local function updateItemRow(row, itemInfo, index)
    local itemId = itemInfo.thingType:getId()
    local tier = itemInfo.tier or sortButtons["tierFilter"] or 0
    local count = getDepotItemCount(itemId, tier)

    row.item:setItemId(itemId)
    row.item.itemIndex = index
    row.item:getItem():setTier(tier)
    ItemsDatabase.setTier(row.item, tier, true)
    ItemsDatabase.setRarityItem(row.itemBackground, row.item:getItem())
    row.name:setText(itemInfo.marketData.name)
    setItemRowCount(row, count)
    setItemRowTooltip(row, itemInfo.marketData.name, count)
    row:setOn(lastSelectedItem.itemId == itemId and (lastSelectedItem.tier or 0) == tier)
end

-- categoryId of the chosen category (the category list is a TibiaTableView), nil while the search is in use
local function getSelectedCategoryId()
    local row = marketWindow.contentPanel.category:getSelectedRow()
    return row and row.categoryId or nil
end

function configureList()
    marketItems = {}
    -- Initialize all categories from 1 to 31 (including Soul Cores)
    for c = 1, 31 do
        marketItems[c] = {}
    end

    -- Initialize weapon subcategories
    marketItems[MarketCategoryWeaponsAmmo] = {}
    marketItems[MarketCategoryWeaponsAxes] = {}
    marketItems[MarketCategoryWeaponsClubs] = {}
    marketItems[MarketCategoryWeaponsDistance] = {}
    marketItems[MarketCategoryWeaponsSwords] = {}
    marketItems[MarketCategoryWeaponsWands] = {}
    marketItems[MarketCategoryWeaponsAll] = {}
    marketItems[MarketCategoryFistWeapons] = {}

    local types = g_things.findThingTypeByAttr(ThingAttrMarket, ThingCategoryItem)
    if not types then
        marketItemsReady = false
        return
    end

    for _, itemType in pairs(types) do
        if itemType:getId() ~= 49870 and itemType:getId() ~= 14258 then
            local item = Item.create(itemType:getId())
            if item then
                local marketData = itemType:getMarketData()
                if not table.empty(marketData) then
                    item:setId(marketData.showAs)
                    local marketItem = {
                        displayItem = item,
                        thingType = itemType,
                        marketData = marketData
                    }
                    if marketItems[marketData.category] ~= nil then
                        table.insert(marketItems[marketData.category], marketItem)
                    end
                end
            end
        end
    end

    -- Populate weapon subcategories
    if marketItems[MarketCategory.Ammunition] then
        for _, data in pairs(marketItems[MarketCategory.Ammunition]) do
            table.insert(marketItems[MarketCategoryWeaponsAmmo], data)
            table.insert(marketItems[MarketCategoryWeaponsAll], data)
        end
    end

    if marketItems[MarketCategory.Axes] then
        for _, data in pairs(marketItems[MarketCategory.Axes]) do
            table.insert(marketItems[MarketCategoryWeaponsAxes], data)
            table.insert(marketItems[MarketCategoryWeaponsAll], data)
        end
    end

    if marketItems[MarketCategory.Clubs] then
        for _, data in pairs(marketItems[MarketCategory.Clubs]) do
            table.insert(marketItems[MarketCategoryWeaponsClubs], data)
            table.insert(marketItems[MarketCategoryWeaponsAll], data)
        end
    end

    if marketItems[MarketCategory.DistanceWeapons] then
        for _, data in pairs(marketItems[MarketCategory.DistanceWeapons]) do
            table.insert(marketItems[MarketCategoryWeaponsDistance], data)
            table.insert(marketItems[MarketCategoryWeaponsAll], data)
        end
    end

    if marketItems[MarketCategory.Swords] then
        for _, data in pairs(marketItems[MarketCategory.Swords]) do
            table.insert(marketItems[MarketCategoryWeaponsSwords], data)
            table.insert(marketItems[MarketCategoryWeaponsAll], data)
        end
    end

    if marketItems[MarketCategory.WandsRods] then
        for _, data in pairs(marketItems[MarketCategory.WandsRods]) do
            table.insert(marketItems[MarketCategoryWeaponsWands], data)
            table.insert(marketItems[MarketCategoryWeaponsAll], data)
        end
    end

    -- Weapons: Fist (category 27) also goes into Weapons: All
    if marketItems[MarketCategory.FistWeapons] then
        for _, data in pairs(marketItems[MarketCategory.FistWeapons]) do
            table.insert(marketItems[MarketCategoryWeaponsAll], data)
        end
    end

    local function compareMarketItemsByNameCaseInsensitive(a, b)
        local nameA = string.lower(a.marketData.name)
        local nameB = string.lower(b.marketData.name)
        return nameA < nameB
    end

    -- Sort all categories from 1 to 31
    for c = 1, 31 do
        if marketItems[c] then
            table.sort(marketItems[c], compareMarketItemsByNameCaseInsensitive)
        end
    end

    -- Sort weapon subcategories
    for _, c in ipairs({MarketCategoryWeaponsAmmo, MarketCategoryWeaponsAxes, MarketCategoryWeaponsClubs,
                        MarketCategoryWeaponsDistance, MarketCategoryWeaponsSwords, MarketCategoryWeaponsWands,
                        MarketCategoryWeaponsAll}) do
        if marketItems[c] then
            table.sort(marketItems[c], compareMarketItemsByNameCaseInsensitive)
        end
    end

    categoryList = {}
    -- Add all categories from 1 to 31
    for i = 1, 31 do
        -- Skip weapon categories as they will be added as subcategories
        if i >= MarketCategory.Ammunition and i <= MarketCategory.WandsRods then
            -- Skip these, we'll add them as "Weapons: X" format
        else
            local categoryName = getMarketCategoryName(i)
            if categoryName then
                table.insert(categoryList, {i, categoryName})
            end
        end
    end

    -- Add weapon subcategories with proper naming
    table.insert(categoryList, {MarketCategoryWeaponsAmmo, "Weapons: Ammo"})
    table.insert(categoryList, {MarketCategoryWeaponsAxes, "Weapons: Axes"})
    table.insert(categoryList, {MarketCategoryWeaponsClubs, "Weapons: Clubs"})
    table.insert(categoryList, {MarketCategoryWeaponsDistance, "Weapons: Distance"})
    table.insert(categoryList, {MarketCategoryWeaponsSwords, "Weapons: Swords"})
    table.insert(categoryList, {MarketCategoryWeaponsWands, "Weapons: Wands"})
    table.insert(categoryList, {MarketCategoryWeaponsAll, "Weapons: All"})

    table.sort(categoryList, function(a, b)
        return a[2] < b[2]
    end)
    marketItemsReady = true
end

-- the next session may load other assets: the list is built again at its first 0xF6
function resetMarketItems()
    marketItems = {}
    categoryList = {}
    marketItemsReady = false
end

local function cancelRedirect()
    -- a 'Show in Market' pending from this session must not open the Market of the next one
    removeEvent(redirectEvent)
    redirectEvent, redirectItem = nil, nil
end

function onMarketGameEnd()
    cancelRedirect()
    hide()
    resetMarketItems()
end

function onItemListValueChange(scroll, value, delta)
    -- Ensure we have a valid pool
    if #cache.SCROLL_MARKET_ITEMS.listPool == 0 or #cache.SCROLL_MARKET_ITEMS.listData == 0 then
        return
    end

    local startLabel = math.max(1, value)
    local endLabel = startLabel + #cache.SCROLL_MARKET_ITEMS.listPool - 1

    if endLabel > cache.SCROLL_MARKET_ITEMS.listMax then
        endLabel = cache.SCROLL_MARKET_ITEMS.listMax
        startLabel = math.max(1, endLabel - #cache.SCROLL_MARKET_ITEMS.listPool + 1)
    end

    -- Calculate virtual offset for smooth scrolling
    local maxScrollValue = cache.SCROLL_MARKET_ITEMS.listMax - #cache.SCROLL_MARKET_ITEMS.listPool + 1

    if value == 0 or value == 1 then
        cache.SCROLL_MARKET_ITEMS.offset = 0
    elseif value >= maxScrollValue - 1 then
        cache.SCROLL_MARKET_ITEMS.offset = 28
    else
        cache.SCROLL_MARKET_ITEMS.offset = cache.SCROLL_MARKET_ITEMS.offset + ((value % 5) * 2)
        if cache.SCROLL_MARKET_ITEMS.offset > 20 then
            cache.SCROLL_MARKET_ITEMS.offset = 0
        end
    end

    local list = marketWindow:recursiveGetChildById("itemList")
    list:setVirtualOffset({
        x = 0,
        y = cache.SCROLL_MARKET_ITEMS.offset
    })

    for i, widget in ipairs(cache.SCROLL_MARKET_ITEMS.listPool) do
        local index = startLabel + i - 1
        local data = cache.SCROLL_MARKET_ITEMS.listData[index]
        if data and widget.item then

            updateItemRow(widget, data, index)
        end
    end

    -- Ensure scrollbar range stays correct
    local correctMax = math.max(1, cache.SCROLL_MARKET_ITEMS.listMax - #cache.SCROLL_MARKET_ITEMS.listPool + 1)
    if scroll:getMaximum() ~= correctMax then
        scroll:setMaximum(correctMax)
    end
end

-- fills the item list with the chosen category; keepFilter: the Class and Tier filters stay as they are
function onSelectChildCategory(keepFilter)
    if isRebuildingCategory then
        return true
    end

    local categoryId = getSelectedCategoryId()
    if not categoryId then
        return true
    end

    local itemList = marketWindow:recursiveGetChildById("itemList")
    if not itemList then
        return true
    end

    isRebuildingCategory = true

    cache.SCROLL_MARKET_ITEMS.listFit = math.floor(itemList:getHeight() / 36) + 1
    cache.SCROLL_MARKET_ITEMS.listMin = 1
    cache.SCROLL_MARKET_ITEMS.listPool = {}
    cache.SCROLL_MARKET_ITEMS.listData = {}


    itemList:destroyChildren()

    for _, child in ipairs(itemList:getChildren()) do
        child:destroy()
    end

    local clearHands = not table.contains(enableCategories, categoryId)

    lastSelectedItem = {}
    onClearSearch(clearHands)
    onClearMainMarket(true)

    if table.contains(enableCategories, categoryId) then
        marketWindow.contentPanel.oneButton:setEnabled(true)
        marketWindow.contentPanel.twoButton:setEnabled(true)
    else
        onClearHandFilter()
    end

    if not keepFilter then
        sortButtons["classFilter"] = -1
        sortButtons["tierFilter"] = 0
        updateMarketClassFilter(table.contains(enableClassification, categoryId))
    end

    marketWindow.contentPanel.selectedItem:setItemId(0)
    itemList.onChildFocusChange = function(self, selected, oldFocus)
        onSelectChildItem(self, selected, oldFocus)
    end

    local tier = sortButtons["tierFilter"] or 0

    for i, itemInfo in ipairs(marketItems[categoryId]) do
        if checkSortMarketOptions(itemInfo) and
            not (showLockerOnly and getDepotItemCount(itemInfo.thingType:getId(), tier) == 0) then
            table.insert(cache.SCROLL_MARKET_ITEMS.listData, itemInfo)
        end
    end

    for i, itemInfo in ipairs(cache.SCROLL_MARKET_ITEMS.listData) do
        if #cache.SCROLL_MARKET_ITEMS.listPool >= cache.SCROLL_MARKET_ITEMS.listFit then
            break
        end

        local widget = g_ui.createWidget('MarketItemList', itemList)
        updateItemRow(widget, itemInfo, i)

        table.insert(cache.SCROLL_MARKET_ITEMS.listPool, widget)
    end

    cache.SCROLL_MARKET_ITEMS.listMin = #cache.SCROLL_MARKET_ITEMS.listData > 0 and 1 or 0
    cache.SCROLL_MARKET_ITEMS.listMax = #cache.SCROLL_MARKET_ITEMS.listData

    local itemListScroll = marketWindow:recursiveGetChildById("itemListScroll")
    itemListScroll:setValue(cache.SCROLL_MARKET_ITEMS.listMin)
    itemListScroll:setMinimum(cache.SCROLL_MARKET_ITEMS.listMin)
    itemListScroll:setMaximum(math.max(cache.SCROLL_MARKET_ITEMS.listMin,
        cache.SCROLL_MARKET_ITEMS.listMax - #cache.SCROLL_MARKET_ITEMS.listPool + 1))
    itemListScroll.onValueChange = function(self, value, delta)
        onItemListValueChange(self, value, delta)
    end

    itemList:setVirtualOffset({
        x = 0,
        y = 0
    })

    updateStoreButton(categoryId)

    isRebuildingCategory = false

    -- Force scrollbar range after UI initialization
    scheduleEvent(function()
        local scroll = marketWindow:recursiveGetChildById("itemListScroll")
        if scroll and #cache.SCROLL_MARKET_ITEMS.listData > 0 then
            local correctMin = 1
            local correctMax = math.max(1, cache.SCROLL_MARKET_ITEMS.listMax - #cache.SCROLL_MARKET_ITEMS.listPool + 1)
            scroll:setMinimum(correctMin)
            scroll:setMaximum(correctMax)
        end
    end, 50)
end

function toggleShowLockerOnly(widget, checked)
    showLockerOnly = checked
    if not getSelectedCategoryId() then
        if #marketWindow.contentPanel.searchText:getText() > 0 then
            onSearchItem(marketWindow.contentPanel.searchText)
        end
        return true
    end

    onSelectChildCategory(true)
end

function onSearchItem(textField)
    if isSearching then
        return
    end
    isSearching = true

    lastSelectedItem = {}
    if #textField:getText() == 0 then
        onClearSearch()
        isSearching = false
        return
    end

    marketWindow.contentPanel.category:selectRow(nil)
    -- official: with text in the search the 1H and 2H filters can be used (weaponCategorySelected = true)
    marketWindow.contentPanel.oneButton:setEnabled(true)
    marketWindow.contentPanel.twoButton:setEnabled(true)

    local itemList = marketWindow:recursiveGetChildById("itemList")
    if not itemList then
        isSearching = false
        return true
    end

    itemList:setVirtualOffset({
        x = 0,
        y = 0
    })

    cache.SCROLL_MARKET_ITEMS.listFit = math.floor(itemList:getHeight() / 36) + 1
    cache.SCROLL_MARKET_ITEMS.listMin = 0
    cache.SCROLL_MARKET_ITEMS.listPool = {}
    cache.SCROLL_MARKET_ITEMS.listData = {}

    itemList:destroyChildren()

    for _, child in ipairs(itemList:getChildren()) do
        child:destroy()
    end

    onClearMainMarket(true)

    updateStoreButton(nil)
    marketWindow.contentPanel.selectedItem:setItemId(0)

    itemList.onChildFocusChange = function(self, selected, oldFocus)
        onSelectChildItem(self, selected, oldFocus)
    end

    -- a typed search lists items of every category: Class and Tier can be used
    updateMarketClassFilter(true)

    local tier = sortButtons["tierFilter"] or 0
    -- Search in all categories from 1 to 31 (includes Soul Cores)
    for c = 1, 31 do
        local marketItem = marketItems[c]
        if marketItem then
            for _, data in ipairs(marketItem) do
                if checkSortMarketOptions(data) and
                    not (showLockerOnly and getDepotItemCount(data.thingType:getId(), tier) == 0) then
                    if matchText(data.marketData.name, textField:getText()) then
                        table.insert(cache.SCROLL_MARKET_ITEMS.listData, data)
                    end
                end
            end
        end
    end

    for i, itemInfo in ipairs(cache.SCROLL_MARKET_ITEMS.listData) do
        if #cache.SCROLL_MARKET_ITEMS.listPool >= cache.SCROLL_MARKET_ITEMS.listFit then
            break
        end

        local widget = g_ui.createWidget('MarketItemList', itemList)
        updateItemRow(widget, itemInfo, i)

        table.insert(cache.SCROLL_MARKET_ITEMS.listPool, widget)
    end

    cache.SCROLL_MARKET_ITEMS.listMin = #cache.SCROLL_MARKET_ITEMS.listData > 0 and 1 or 0
    cache.SCROLL_MARKET_ITEMS.listMax = #cache.SCROLL_MARKET_ITEMS.listData

    local sellScrollbar = marketWindow:recursiveGetChildById("itemListScroll")
    sellScrollbar:setValue(cache.SCROLL_MARKET_ITEMS.listMin)
    sellScrollbar:setMinimum(cache.SCROLL_MARKET_ITEMS.listMin)
    sellScrollbar:setMaximum(math.max(cache.SCROLL_MARKET_ITEMS.listMin,
        cache.SCROLL_MARKET_ITEMS.listMax - #cache.SCROLL_MARKET_ITEMS.listPool + 1))

    sellScrollbar.onValueChange = function(self, value, delta)
        onItemListValueChange(self, value, delta)
    end
    itemList:setVirtualOffset({
        x = 0,
        y = 0
    })

    isSearching = false
end

function onShowRedirect(item)
    lastSelectedItem = {}

    marketWindow.contentPanel.category:selectRow(nil)

    local itemList = marketWindow:recursiveGetChildById("itemList")
    if not itemList then
        return true
    end

    itemList:setVirtualOffset({
        x = 0,
        y = 0
    })

    cache.SCROLL_MARKET_ITEMS.listFit = math.floor(itemList:getHeight() / 36) + 1
    cache.SCROLL_MARKET_ITEMS.listMin = 0
    cache.SCROLL_MARKET_ITEMS.listPool = {}
    cache.SCROLL_MARKET_ITEMS.listData = {}

    itemList:destroyChildren()

    for _, child in ipairs(itemList:getChildren()) do
        child:destroy()
    end

    onClearMainMarket(true)

    updateStoreButton(nil)
    marketWindow.contentPanel.selectedItem:setItemId(0)

    itemList.onChildFocusChange = function(self, selected, oldFocus)
        onSelectChildItem(self, selected, oldFocus)
    end

    -- "Show in Market": no category is chosen, as with a search; Class and Tier start at All / Tier 0
    sortButtons["classFilter"] = -1
    sortButtons["tierFilter"] = 0
    updateMarketClassFilter(true)

    -- Search in all categories from 1 to 31 (includes Soul Cores)
    local itemFound = false
    for c = 1, 31 do
        local marketItem = marketItems[c]
        if marketItem and not itemFound then
            for _, data in ipairs(marketItem) do
                if item:getId() == data.thingType:getId() then
                    local tierCount = item:getClassification()
                    if tierCount == 4 then
                        tierCount = 10
                    end

                    for i = 0, tierCount do
                        local tableCopy = table.copy(data)
                        tableCopy.tier = i
                        table.insert(cache.SCROLL_MARKET_ITEMS.listData, tableCopy)
                    end

                    itemFound = true
                    break
                end
            end
        end
    end

    for i, itemInfo in ipairs(cache.SCROLL_MARKET_ITEMS.listData) do
        if #cache.SCROLL_MARKET_ITEMS.listPool >= cache.SCROLL_MARKET_ITEMS.listFit then
            break
        end

        local widget = g_ui.createWidget('MarketItemList', itemList)
        updateItemRow(widget, itemInfo, i)

        table.insert(cache.SCROLL_MARKET_ITEMS.listPool, widget)
    end

    cache.SCROLL_MARKET_ITEMS.listMin = #cache.SCROLL_MARKET_ITEMS.listData > 0 and 1 or 0
    cache.SCROLL_MARKET_ITEMS.listMax = #cache.SCROLL_MARKET_ITEMS.listData

    local sellScrollbar = marketWindow:recursiveGetChildById("itemListScroll")
    sellScrollbar:setValue(cache.SCROLL_MARKET_ITEMS.listMin)
    sellScrollbar:setMinimum(cache.SCROLL_MARKET_ITEMS.listMin)
    sellScrollbar:setMaximum(math.max(cache.SCROLL_MARKET_ITEMS.listMin,
        cache.SCROLL_MARKET_ITEMS.listMax - #cache.SCROLL_MARKET_ITEMS.listPool + 1))

    sellScrollbar.onValueChange = function(self, value, delta)
        onItemListValueChange(self, value, delta)
    end
    itemList:setVirtualOffset({
        x = 0,
        y = 0
    })

    itemList:focusChild(itemList:getFirstChild())
end

function onClearHandFilter()
    marketWindow.contentPanel.oneButton:setEnabled(false)
    marketWindow.contentPanel.oneButton:setChecked(false)
    marketWindow.contentPanel.twoButton:setEnabled(false)
    marketWindow.contentPanel.twoButton:setChecked(false)
    sortButtons["oneButton"] = false
    sortButtons["twoButton"] = false
end

function checkSortMarketOptions(itemData)
    local player = g_game.getLocalPlayer()
    if not player then
        return false
    end

    local playerLevel = player:getLevel()
    local playerVocationId = player:getVocation()

    if sortButtons["levelButton"] then
        if itemData.marketData.requiredLevel > playerLevel then
            return false
        end
    end

    if sortButtons["vocButton"] then
        local itemVocation = itemData.marketData.restrictVocation
        if itemVocation > 0 then
            local demotedVoc = playerVocationId > 10 and (playerVocationId - 10) or playerVocationId
            local vocBitMask = Bit.bit(demotedVoc)
            if not Bit.hasBit(itemVocation, vocBitMask) then
                return false
            end
        end
    end

    if sortButtons["oneButton"] then
        if itemData.thingType:getClothSlot() ~= 6 then
            return false
        end
    end

    if sortButtons["twoButton"] then
        if itemData.thingType:getClothSlot() ~= 0 then
            return false
        end
    end

    if sortButtons["classFilter"] ~= -1 then
        if itemData.thingType:getClassification() ~= sortButtons["classFilter"] then
            return false
        end
    end

    if sortButtons["tierFilter"] > 0 and itemData.thingType:getClassification() == 0 then
        return false
    end

    return true
end

function onSortMarketFields(widget, checked)
    if table.contains({'oneButton', 'twoButton'}, widget:getId()) then
        widget:setChecked(not checked)
        sortButtons[widget:getId()] = not checked
        if widget:getId() == 'oneButton' then
            sortButtons["twoButton"] = false
            marketWindow.contentPanel.twoButton:setChecked(false)
        elseif widget:getId() == 'twoButton' then
            marketWindow.contentPanel.oneButton:setChecked(false)
            sortButtons["oneButton"] = false
        end
    elseif table.contains({'classFilter', 'tierFilter'}, widget:getId()) then
        if widget:getId() == "classFilter" then
            -- option 1 is "All" (MarketCategorySelection.qml): no class filter; "None" is class 0, "Class n" is n
            sortButtons["classFilter"] = checked > 1 and (checked - 2) or -1
            -- the Tier options follow the class (availableTiers / enableTierSelection)
            updateMarketTierFilter(widget:isEnabled())
        elseif widget:getId() == "tierFilter" then
            sortButtons["tierFilter"] = checked - 1
        end
    elseif table.contains({'levelButton', 'vocButton'}, widget:getId()) then
        widget:setChecked(not checked)
        sortButtons[widget:getId()] = not checked
    end

    if not getSelectedCategoryId() then
        if #marketWindow.contentPanel.searchText:getText() > 0 then
            onSearchItem(marketWindow.contentPanel.searchText)
        end
        return true
    end

    local preservedItemId = lastSelectedItem.itemId
    local preservedItemTier = lastSelectedItem.tier

    lastSelectedItem = {}
    onClearMainMarket(true)
    onSelectChildCategory(true)

    if preservedItemId then
        scheduleEvent(function()
            local itemList = marketWindow:recursiveGetChildById("itemList")
            if itemList then
                for _, widget in pairs(itemList:getChildren()) do
                    if widget.item:getItemId() == preservedItemId and widget.item:getItem():getTier() ==
                        (preservedItemTier or 0) then
                        itemList:focusChild(widget)
                        break
                    end
                end
            end
        end, 50)
    end
end

function focusPrevItemWidget(list)
    if cache.SCROLL_MARKET_ITEMS.scrollDelay >= g_clock.millis() then
        return
    end

    local c = list:getFocusedChild()
    if not c then
        return
    end
    local cIndex = list:getChildIndex(c)
    local scrollbar = marketWindow:recursiveGetChildById('itemListScroll')
    if scrollbar:getMaximum() > 0 and cIndex == 1 and scrollbar:getValue() == scrollbar:getMinimum() then
        return
    end

    if cIndex > 1 then
        if cIndex < 3 then
            list:setVirtualOffset({
                x = 0,
                y = 0
            })
        end
        list:focusPreviousChild(KeyboardFocusReason)
    else
        scrollbar:setValue(scrollbar:getValue() - 1)
        if cIndex == 1 then
            local a = list:getFocusedChild()
            local nextChild = list:getChildByIndex(cIndex + 1)
            if nextChild then
                list:focusChild(nextChild)
            end
            list:focusChild(a)
            list:setVirtualOffset({
                x = 0,
                y = 0
            })
        end
    end

    cache.SCROLL_MARKET_ITEMS.scrollDelay = g_clock.millis() + 30
end

function focusNextItemWidget(list)
    if cache.SCROLL_MARKET_ITEMS.scrollDelay >= g_clock.millis() then
        return
    end

    local c = list:getFocusedChild()
    local cIndex = list:getChildIndex(c)
    local cCount = list:getChildCount()
    local scrollbar = marketWindow:recursiveGetChildById('itemListScroll')

    -- Force correct scrollbar range
    if #cache.SCROLL_MARKET_ITEMS.listData > 0 and #cache.SCROLL_MARKET_ITEMS.listPool > 0 then
        local correctMax = math.max(1, cache.SCROLL_MARKET_ITEMS.listMax - #cache.SCROLL_MARKET_ITEMS.listPool + 1)
        if scrollbar:getMaximum() ~= correctMax then
            scrollbar:setMaximum(correctMax)
        end
    end

    if scrollbar:getMaximum() > 0 and cIndex == cCount and scrollbar:getValue() == scrollbar:getMaximum() then
        return
    end

    if cIndex < (cCount - 1) then
        list:focusNextChild(KeyboardFocusReason)
    else
        -- Force correct max before incrementing
        local correctMax = math.max(1, cache.SCROLL_MARKET_ITEMS.listMax - #cache.SCROLL_MARKET_ITEMS.listPool + 1)
        scrollbar:setMaximum(correctMax)
        scrollbar:setValue(scrollbar:getValue() + 1)

        if cIndex == (cCount - 1) then
            list:focusNextChild(KeyboardFocusReason)
            if scrollbar:getMaximum() > 0 then
                list:setVirtualOffset({
                    x = 0,
                    y = 28
                })
            end
        elseif cIndex == cCount then
            if scrollbar:getMaximum() > 0 then
                list:setVirtualOffset({
                    x = 0,
                    y = 28
                })
            end

            local prevChild = list:getChildByIndex(cIndex - 1)
            if prevChild then
                list:focusChild(prevChild)
            end
            list:focusChild(c)
        end
    end

    cache.SCROLL_MARKET_ITEMS.scrollDelay = g_clock.millis() + 30
end

function getItemNameById(itemId)
    -- Search in all categories from 1 to 31 (includes Soul Cores)
    for c = 1, 31 do
        local marketItem = marketItems[c]
        if marketItem then
            for _, data in pairs(marketItem) do
                if data.thingType:getId() == itemId then
                    return data.marketData.name
                end
            end
        end
    end

    return ''
end

function onUpdateChildItem(itemID, tier)
    for _, widget in pairs(marketWindow.contentPanel.itemList:getChildren()) do
        if widget.item:getItem():getId() == itemID and widget.item:getItem():getTier() == tier then
            -- Tibia Coins (category 23, not a fixed id) show the transferable coins, as before
            local count = isTibiaCoin(itemID) and getTransferableTibiaCoins() or getDepotItemCount(itemID, tier)

            local itemInfo = cache.SCROLL_MARKET_ITEMS.listData[widget.item.itemIndex]
            if itemInfo then
                setItemRowTooltip(widget, itemInfo.marketData.name, count)
            end
            setItemRowCount(widget, count)
            break
        end
    end
    -- the depot count or the money may have changed: dim the offers again and refresh the chosen one
    refreshOffersTable(mainMarket.sellOffersList, true)
    refreshOffersTable(mainMarket.buyOffersList, false)
end

-- ------------------------------------------------------------------ market enter (0xF6)
function onMarketEnter(items, offerCount, balance, vocation)
    if not marketItemsReady then
        configureList()
    end
    setDepotLockerItems(items)
    if offerCount and offerCount >= 0 then
        activeOfferCount = offerCount
    end

    if marketWindow:isVisible() then
        -- the server sends 0xF6 again after an offer is created or accepted: counts and limits change
        if not table.empty(lastSelectedItem) then
            onUpdateChildItem(lastSelectedItem.itemId, lastSelectedItem.tier or 0)
        end
        requestMaximumOfferCreationAmount()
        updateCreateButton()
        return
    end

    -- official order: "Armors" before "Amulets", and "Weapons: All" is the last one
    local category = marketWindow.contentPanel.category
    local categories = table.copy(categoryList)
    if #categories > 1 then
        categories[1], categories[2] = categories[2], categories[1]
    end
    for i, pair in ipairs(categories) do
        if pair[2] == 'Weapons: All' then
            table.insert(categories, table.remove(categories, i))
            break
        end
    end

    category.onSelectionChange = nil
    category:setColumns({ { text = '' } })
    category:clearData()
    for _, pair in ipairs(categories) do
        local row = category:addRow({ tr(pair[2]) })
        row.categoryId = pair[1]
    end
    -- official: no category chosen when the window opens
    category:selectRow(nil)
    category:scrollToTop()

    -- no category chosen when the window opens: Class and Tier disabled
    sortButtons["classFilter"] = -1
    sortButtons["tierFilter"] = 0
    updateMarketClassFilter(false)

    local itemListScroll = marketWindow:recursiveGetChildById("itemListScroll")
    itemListScroll:setValue(0)
    itemListScroll:setMinimum(0)
    itemListScroll:setMaximum(0)
    itemListScroll.onValueChange = nil

    local itemList = marketWindow:recursiveGetChildById("itemList")
    if itemList then
        -- virtual scrolling: the range of the bar is set by hand
        itemList.updateScrollBars = function()
        end
    end

    setMarketState('OFFERS', true)
    updateStoreButton(nil)
    -- official: Sell is chosen when the window opens
    mainMarket.offerTypeGroup:selectWidget(mainMarket.createOfferSell, true)
    resetOfferCreation()
    show()
    marketWindow:focus()
    category.onSelectionChange = function(_, row)
        if row then
            onSelectChildCategory()
        end
    end

    if redirectItem then
        local item = redirectItem
        redirectItem = nil
        onShowRedirect(item)
    end
end

-- ------------------------------------------------------------------ browse answers (0xF9)
local function sameOffer(a, b)
    return a.counter == b.counter and a.timestamp == b.timestamp
end

-- one offer alone for the item shown is the answer to an accept: it is updated (or removed with amount 0)
local function mergeOffer(list, update)
    for i, data in ipairs(list) do
        if sameOffer(data, update) then
            if update.amount == 0 then
                table.remove(list, i)
            else
                list[i] = update
            end
            return true
        end
    end
    return false
end

-- 0xF9: requestType is the u8 that always opens the packet (1 history, 2 own offers, 3 offers of an item), even with
-- no offers; itemId and itemTier come with type 3 (15.40 client.exe, 0xF9_MARKETBROWSE). Without requestType (an
-- executable that does not pass it) the kind of the offers read decides, as before.
function onMarketBrowse(intOffers, nameOffers, requestType, itemId, itemTier)
    local kind = requestType or lastBrowseKind
    local historyBuy, historySell = marketHistoryBuy, marketHistorySell
    local ownBuy, ownSell = marketMyOffersBuy, marketMyOffersSell
    local buyData, sellData = marketOffersBuy, marketOffersSell
    clearReadOffers()

    if kind == MarketRequest.MyHistory then
        onParseMarketHistory(historyBuy, historySell)
        return
    end

    if kind == MarketRequest.MyOffers then
        onParseMyOffers(ownBuy, ownSell)
        return
    end

    if table.empty(lastSelectedItem) then
        return
    end

    local itemID = lastSelectedItem.itemId
    local tier = lastSelectedItem.tier or 0
    -- an answer for another item or tier (a quick click on the next item) is not shown
    if itemId and itemId > 0 and (itemId ~= itemID or (itemTier or 0) ~= tier) then
        return
    end
    -- the tier of the offers is the one of the item asked (u8 after the item id in type 3)
    for _, list in ipairs({ buyData, sellData }) do
        for _, offer in ipairs(list) do
            offer.tier, offer.itemTier = tier, tier
        end
    end

    -- the whole list replaces the old one (market.qml onMarketRefreshOffers); only the answer the local Canary sends
    -- to an accept (that offer alone, with the amount left) updates the offer in the list
    local single = #buyData + #sellData == 1 and (buyData[1] or sellData[1])
    local partial = single and lastItemID == itemID and takePending(pendingAccepts, single)
        and lastItemTier == tier
        and ((buyData[1] and mergeOffer(buyOffers, buyData[1])) or (sellData[1] and mergeOffer(sellOffers, sellData[1])))
    if not partial then
        buyOffers = buyData
        sellOffers = sellData
        -- onBuyOffersModelChanged / onSellOffersModelChanged: the offer being created starts again
        resetOfferCreation()
    end

    lastItemID = itemID
    lastItemTier = tier
    fillItemOffers()
    onUpdateChildItem(itemID, tier)
end

-- ------------------------------------------------------------------ offers of the chosen item (TDisplayMarketOffer)
-- maximumAcceptAmount: a buy offer takes what the player has of the item, a sell offer what his money pays
local function getMaximumAcceptAmount(offer)
    local maximum
    if offer.action == MarketAction.Buy then
        maximum = getDepotItemCount(offer.itemId, offer.tier)
    else
        maximum = offer.price > 0 and math.floor(getTotalMoney() / offer.price) or 0
    end
    return math.min(offer.amount, maximum)
end

-- isDubious: with at least 10 transactions on at least 5 days, a buy offer at 75% of the average price or less and a
-- sell offer at 125% or more are red (client.exe FUN_140528270; manual: "25% above / below the average")
-- ASSUMED(15.40): which statistics the client uses (here buy offers against the buy statistics and sell offers
-- against the sell statistics, as the manual says "the corresponding average"). FUN_140528270 reads one statistics
-- block (item details + 0x2b0) for both kinds of offer; which block it is was not found, so the marker stays.
local function isDubiousOffer(offer)
    local stats = offer.action == MarketAction.Buy and itemStatistics.buy or itemStatistics.sell
    local days, transactions, total = 0, 0, 0
    for _, entry in ipairs(stats) do
        if (entry[3] or 0) > 0 then
            days = days + 1
            transactions = transactions + entry[3]
            total = total + (entry[4] or 0)
        end
    end
    if transactions < 10 or days < 5 then
        return false
    end
    local average = math.floor(total / transactions)
    if average <= 0 then
        return false
    end
    local quarter = math.floor(average / 4)
    if offer.action == MarketAction.Buy then
        return offer.price <= average - quarter
    end
    return offer.price >= average + quarter
end

-- the text of dubious offers is red; the selection changes it (the style of the cell would put the normal colour back)
local function paintDubiousRows(list)
    for _, row in ipairs(list.rows or {}) do
        if row.dubious then
            local selected = row == list:getSelectedRow()
            for _, cell in ipairs(row:getChildren()) do
                cell:setColor(styleColor(selected and 'MarketDubiousTextSelected' or 'MarketDubiousText'))
            end
        end
    end
end

local function getOfferHeader(selling)
    return selling and mainMarket.sellHeader or mainMarket.buyHeader
end

local function getSelectedOffer(selling)
    local list = selling and mainMarket.sellOffersList or mainMarket.buyOffersList
    local row = list:getSelectedRow()
    local offers = selling and sellOffers or buyOffers
    return row and offers[row.offerId] or nil
end

-- offerAcceptView updateTotalValue
local function updateAcceptTotal(selling)
    local header = getOfferHeader(selling)
    local offer = getSelectedOffer(selling)
    local amount = sliderValue(header.amountSlider)
    header.amountValue:setText(comma_value(amount))
    header.totalValue:setText(offer and amount > 0 and comma_value(offer.price * amount) or '0')
    header.acceptButton:setEnabled(offer ~= nil and amount > 0)
end

-- the amount slider of an offer list: from one pack to the maximum the player can accept
local function updateAcceptSlider(selling)
    local header = getOfferHeader(selling)
    local offer = getSelectedOffer(selling)
    local packet = getTradePacketSize(lastItemID)
    setPacketRange(header.amountSlider, offer and getMaximumAcceptAmount(offer) or 0, packet)
    header.amountSlider:setValue(header.amountSlider:getMinimum())
    updateAcceptTotal(selling)
end

function fillItemOffers()
    for _, selling in ipairs({ true, false }) do
        local list = selling and mainMarket.sellOffersList or mainMarket.buyOffersList
        local offers = selling and sellOffers or buyOffers
        fillOffersTable(list, offers, comma_value)
        refreshOffersTable(list, selling)
    end
end

-- dims the offers that cannot be accepted, paints the dubious ones and sets the sliders again
function refreshOffersTable(list, selling)
    if not list.rows then
        return
    end
    local offers = selling and sellOffers or buyOffers
    for _, row in ipairs(list.rows) do
        local data = offers[row.offerId]
        if data then
            list:setRowDimmed(row, getMaximumAcceptAmount(data) <= 0)
            row.dubious = isDubiousOffer(data)
        end
    end
    paintDubiousRows(list)
    updateAcceptSlider(selling)
end

function refreshOffers()
    if not mainMarket then
        return
    end
    refreshOffersTable(mainMarket.sellOffersList, true)
    refreshOffersTable(mainMarket.buyOffersList, false)
end

local function acceptOffer(selling)
    local offer = getSelectedOffer(selling)
    local header = getOfferHeader(selling)
    local amount = sliderValue(header.amountSlider)
    if not offer or amount <= 0 then
        return
    end
    addPending(pendingAccepts, offer)
    sendMarketAcceptOffer(offer.timestamp, offer.counter, amount)
    -- offerTableComponent.resetSelection()
    local list = selling and mainMarket.sellOffersList or mainMarket.buyOffersList
    list:selectRow(nil)
    updateAcceptSlider(selling)
end

-- ------------------------------------------------------------------ offer tables (TibiaTableView)
-- Official widths: item offers name 244, amount/piece/total 130, ends at 150 (MarketOffersView.qml);
-- My Offers and History: name the rest, amount 60, prices 85 (marketColumnWidth*), date 150 (columnWidthDateTime),
-- status 70 (marketColumnWidthStatus; My Offers leaves that room empty, as the official).
function setupOfferTables()
    local columns = {
        { text = tr('Name'), width = 244 },
        { text = tr('Amount'), width = 130, align = AlignRight },
        { text = tr('Piece Price'), width = 130, align = AlignRight },
        { text = tr('Total Price'), width = 130, align = AlignRight },
        { text = tr('Ends At'), width = 150 }
    }
    for _, selling in ipairs({ true, false }) do
        local list = selling and mainMarket.sellOffersList or mainMarket.buyOffersList
        local header = getOfferHeader(selling)
        list:setColumns(columns)
        list.onSelectionChange = function()
            paintDubiousRows(list)
            updateAcceptSlider(selling)
        end
        header.headerText:setText(selling and tr('Sell Offers:') or tr('Buy Offers:'))
        header.amountSlider.onValueChange = function()
            updateAcceptTotal(selling)
        end
        header.acceptButton.onClick = function()
            acceptOffer(selling)
        end
    end

    local panel = marketWindow.contentPanel
    local itemColumn = { text = tr('Item') }
    -- a translation longer than the official column falls back to the short title
    local amount = { text = tr('Amount'), shortText = tr('Qty.'), width = 60, align = AlignRight }
    local piece = { text = tr('Piece Price'), shortText = tr('Price/Piece'), width = 85, align = AlignRight }
    local total = { text = tr('Total Price'), width = 85, align = AlignRight }
    for _, list in ipairs({ panel.ownOffers.sellOffersList, panel.ownOffers.buyOffersList }) do
        list:setColumns({ itemColumn, amount, piece, total, { text = tr('Ends At'), width = 150 }, { text = '', width = 70 } })
    end
    for _, list in ipairs({ panel.offerHistory.sellOffersList, panel.offerHistory.buyOffersList }) do
        list:setColumns({ itemColumn, amount, piece, total, { text = tr('Ended At'), width = 150 },
            { text = tr('Status'), width = 70 } })
    end

    local own = panel.ownOffers
    own.sellOffersList.onSelectionChange = function(_, row)
        own.sellCancelOffer:setEnabled(row ~= nil)
    end
    own.buyOffersList.onSelectionChange = function(_, row)
        own.buyCancelOffer:setEnabled(row ~= nil)
    end
    own.sellCancelOffer.onClick = function()
        cancelOwnOffer(true)
    end
    own.buyCancelOffer.onClick = function()
        cancelOwnOffer(false)
    end
    setOwnOfferCounts(panel.ownOffers, 0, 0)
    setOwnOfferCounts(panel.offerHistory, 0, 0)
end

-- one row per offer; row.offerId is the index in the offer list. extra: more cells after the date
function fillOffersTable(list, offers, formatGold, nameOf, extra)
    -- the chosen offer stays chosen when the list comes again (an offer accepted or cancelled)
    local previous = list:getSelectedRow()
    local previousKey = previous and previous.offerKey
    list:clearData()
    for i, data in ipairs(offers or {}) do
        local unitPrice = data.price
        local totalPrice = data.price * data.amount
        local cells = {
            { text = nameOf and nameOf(data) or data.holder },
            { text = comma_value(data.amount) },
            { text = formatGold(unitPrice) },
            { text = formatGold(totalPrice) },
            -- official date: "yyyy-MM-dd, HH:mm:ss" (TDisplayMarketOffer)
            { text = os.date("%Y-%m-%d, %H:%M:%S", data.timestamp) }
        }
        if extra then
            table.insert(cells, { text = extra(data) or '' })
        end
        local row = list:addRow(cells)
        row.offerId = i
        row.counter = data.counter
        row.offerKey = tostring(data.timestamp) .. ':' .. tostring(data.counter)
    end
    if previousKey then
        for _, row in ipairs(list.rows) do
            if row.offerKey == previousKey then
                list:selectRow(row)
                break
            end
        end
    end
end

-- item name with the tier, for My Offers and History ("%1 (Tier %2)", market_name_with_tier)
function marketOfferItemName(data)
    local thing = g_things.getThingType(data.itemId, ThingCategoryItem)
    local name = thing and thing:getMarketData().name or ''
    local itemTier = data.itemTier or 0
    if itemTier > 0 then
        name = tr('%s (Tier %d)', name, itemTier)
    end
    return name
end

-- ------------------------------------------------------------------ Create Offer (MarketOffersView.qml)
local maximumOfferCreationAmount = 0

local function isSellOffer()
    return mainMarket.createOfferSell:isChecked()
end

local function getPiecePrice()
    return tonumber(mainMarket.piecePriceCreate:getText()) or 0
end

-- canCreateNewOffer: fewer than 100 active offers and Premium (manual: only Premium players place offers;
-- Free accounts may trade Tibia Coins)
local function canCreateNewOffer()
    if activeOfferCount >= MAX_ACTIVE_OFFERS then
        return false
    end
    local player = g_game.getLocalPlayer()
    if player and not player:isPremium() and not isTibiaCoin(lastSelectedItem.itemId) then
        return false
    end
    return true
end

function updateCreateButton()
    local amount = sliderValue(mainMarket.createAmountSlider)
    mainMarket.createButton:setEnabled(not table.empty(lastSelectedItem) and amount > 0 and getPiecePrice() > 0
        and canCreateNewOffer())
end

-- onMarketOfferMaximumAmountRequest: a sell offer up to what is in the depot (or the transferable coins), a buy offer
-- up to what the money pays with the fee; never more than 64,000
-- ASSUMED(15.40): the client computes it in C++; the fee is counted in the buy offer as the server charges it
function requestMaximumOfferCreationAmount()
    local maximum = 0
    if not table.empty(lastSelectedItem) then
        local itemId = lastSelectedItem.itemId
        local limit = getMaximumAmountPerOffer(itemId)
        if isSellOffer() then
            maximum = math.min(limit, getDepotItemCount(itemId, lastSelectedItem.tier or 0))
        else
            local price = getPiecePrice()
            if price > 0 then
                local money = getTotalMoney()
                maximum = math.min(limit, math.floor(money / price))
                while maximum > 0 and maximum * price + getMarketFee(maximum, price) > money do
                    maximum = maximum - 1
                end
            end
        end
    end
    maximumOfferCreationAmount = maximum
    local slider = mainMarket.createAmountSlider
    local previous = sliderValue(slider)
    setPacketRange(slider, maximum, getTradePacketSize(lastSelectedItem.itemId))
    if previous <= 0 and slider:getMaximum() > 0 then
        slider:setValue(slider:getMinimum())
    end
    mainMarket.createAmountValue:setText(comma_value(sliderValue(slider)))
    updateCreateButton()
end

-- updateSummaryValues: sell = Gross Profit, Fee, Total Profit (gross - fee); buy = Price, Fee, Total Price (+ fee)
function updateSummaryValues()
    local amount = sliderValue(mainMarket.createAmountSlider)
    local price = getPiecePrice()
    local gross = amount * price
    local fee = getMarketFee(amount, price)
    local sell = isSellOffer()
    local summary = mainMarket.summary
    summary.grossRow.label:setText(sell and tr('Gross Profit:') or tr('Price:'))
    summary.feeRow.label:setText(tr('Fee:'))
    summary.totalRow.label:setText(sell and tr('Total Profit:') or tr('Total Price:'))
    summary.grossRow.value:setText(comma_value(gross))
    summary.feeRow.value:setText(comma_value(fee))
    summary.totalRow.value:setText(comma_value(sell and gross - fee or gross + fee))
    for _, row in ipairs({ summary.grossRow, summary.feeRow, summary.totalRow }) do
        row.value:setTooltip(row.value:getText())
    end
    mainMarket.createAmountValue:setText(comma_value(amount))
    updateCreateButton()
end

-- resetOfferCreation: empty price, amount at the start and a new maximum
function resetOfferCreation()
    if not mainMarket then
        return
    end
    mainMarket.piecePriceCreate:setText('')
    mainMarket.createAmountSlider:setValue(0)
    requestMaximumOfferCreationAmount()
    updateSummaryValues()
end

local function onPiecePriceChange(widget)
    -- RegularExpressionValidator /[0-9]{0,12}/
    local text = widget:getText()
    local digits = text:gsub('[^%d]', ''):sub(1, MAX_PIECE_PRICE_DIGITS)
    if digits ~= text then
        widget:setText(digits)
        return
    end
    requestMaximumOfferCreationAmount()
    updateSummaryValues()
end

local function createMarketOffer()
    local amount = sliderValue(mainMarket.createAmountSlider)
    local price = getPiecePrice()
    if table.empty(lastSelectedItem) or amount <= 0 or price <= 0 or not canCreateNewOffer() then
        return
    end
    sendMarketCreateOffer(isSellOffer() and MarketAction.Sell or MarketAction.Buy, lastSelectedItem.itemId,
        lastSelectedItem.tier or 0, amount, price, mainMarket.anonymous:isChecked())
    resetOfferCreation()
end

function setupCreateOffer()
    local group = UIRadioGroup.create()
    group:addWidget(mainMarket.createOfferSell)
    group:addWidget(mainMarket.createOfferBuy)
    group.onSelectionChange = function()
        -- sellOrBuyGroup.onCheckedButtonChanged
        resetOfferCreation()
    end
    mainMarket.offerTypeGroup = group
    group:selectWidget(mainMarket.createOfferSell, true)
    mainMarket.piecePriceCreate.onTextChange = onPiecePriceChange
    mainMarket.createAmountSlider.onValueChange = function()
        updateSummaryValues()
    end
    mainMarket.createButton.onClick = createMarketOffer
end

-- ------------------------------------------------------------------ chosen item
function onClearMainMarket(cleanList)
    buyOffers = {}
    sellOffers = {}
    itemStatistics = { buy = {}, sell = {} }
    lastItemID = 0
    lastItemTier = 0
    mainMarket.sellOffersList:clearData()
    mainMarket.buyOffersList:clearData()
    updateAcceptSlider(true)
    updateAcceptSlider(false)
    resetOfferCreation()

    marketWindow.contentPanel.detailsMarket.detailsList:clearText()
    marketWindow.contentPanel.detailsMarket.statisticsList:clearText()

    if cleanList then
        marketWindow.contentPanel.selectedItem:setItemId(0)
        marketWindow.contentPanel.itemList:destroyChildren()
    end
end

function onSelectChildItem(widget, selected, oldFocus)
    if not selected then
        return
    end

    for _, row in ipairs(cache.SCROLL_MARKET_ITEMS.listPool) do
        row:setOn(row == selected)
    end

    local itemID = selected.item:getItemId()
    local itemTier = selected.item:getItem():getTier()

    if lastSelectedItem.itemId == itemID and (lastSelectedItem.tier or 0) == itemTier then
        return true
    end

    marketWindow.contentPanel.selectedItem:setItemId(itemID)
    marketWindow.contentPanel.selectedItem:getItem():setTier(itemTier)
    marketWindow.contentPanel.selectedItem:getItem():setCount(getDepotItemCount(itemID, itemTier))

    onClearMainMarket(false)
    lastSelectedItem = {
        itemId = itemID,
        tier = itemTier
    }
    -- onSelectedAppearanceTypeIDChanged: the amount starts at the minimum
    requestMaximumOfferCreationAmount()
    updateSummaryValues()

    marketOffersBuy = {}
    marketOffersSell = {}
    sendMarketAction(3, itemID, itemTier)
end

function onClearSearch(clearHands)
    marketWindow.contentPanel.searchText:clearText(true)
    onClearMainMarket(true)
    if clearHands then
        onClearHandFilter()
    end
    -- 06-11: Class and Tier only with a classified category or a search (enableTierAndClassificationSelection);
    -- without both they go back to All / tier 0 and are disabled
    local categoryId = getSelectedCategoryId()
    if not categoryId then
        sortButtons["classFilter"] = -1
        sortButtons["tierFilter"] = 0
        updateMarketClassFilter(false)
    else
        updateMarketClassFilter(table.contains(enableClassification, categoryId))
    end
    marketWindow.contentPanel.itemList:updateScrollBars()
end

-- ------------------------------------------------------------------ Details (0xF8)
-- official Statistics text: the caption of the offers and four lines two spaces in
-- (FUN_14052a5f0: Number of Transactions, Highest, Average, Lowest; numbers in English format)
local function getStatisticsLines(caption, stats)
    local transactions, total, highest, lowest = 0, 0, 0, nil
    for _, entry in ipairs(stats or {}) do
        transactions = transactions + (entry[3] or 0)
        total = total + (entry[4] or 0)
        highest = math.max(highest, entry[5] or 0)
        if (entry[3] or 0) > 0 then
            lowest = lowest and math.min(lowest, entry[6] or 0) or (entry[6] or 0)
        end
    end
    local average = transactions > 0 and math.floor(total / transactions) or 0
    return {
        caption,
        '  ' .. tr('Number of Transactions: %s', comma_value(transactions)),
        '  ' .. tr('Highest Price: %s gold', comma_value(highest)),
        '  ' .. tr('Average Price: %s gold', comma_value(average)),
        '  ' .. tr('Lowest Price: %s gold', comma_value(lowest or 0))
    }
end

-- details: field number (0xF8) -> text; the table has holes, so the fields are read in the order of the packet
function onMarketDetail(itemID, details, purchase, sale, tier)
    -- 0xF8 has the item id and tier (15.40 client.exe): the details of an item that is no longer chosen are dropped
    if not table.empty(lastSelectedItem) then
        if lastSelectedItem.itemId ~= itemID or (lastSelectedItem.tier or 0) ~= (tier or 0) then
            return
        end
        itemStatistics = { buy = purchase or {}, sell = sale or {} }
        refreshOffers()
    end

    local lines = {}
    for i, name in ipairs(MarketDetailNames) do
        if details[i] and #details[i] > 0 then
            table.insert(lines, tr(name) .. details[i])
        end
    end

    local detailsMarket = marketWindow.contentPanel.detailsMarket
    detailsMarket.detailsList:setText(table.concat(lines, '\n'))

    local statistics = getStatisticsLines(tr('Buy Offers:'), purchase)
    table.insertall(statistics, getStatisticsLines(tr('Sell Offers:'), sale))
    detailsMarket.statisticsList:setText(table.concat(statistics, '\n'))
end

function onRedirect(item)
    -- the server answers with the market itself (0xF6): the item is shown when it opens, however long that takes
    redirectItem = item
    removeEvent(redirectEvent)
    redirectEvent = scheduleEvent(function()
        redirectItem, redirectEvent = nil, nil
    end, REDIRECT_TIMEOUT)
    sendMarketAction(3, item:getId(), 0)
end

-- ------------------------------------------------------------------ My Offers and Offer History
-- (myBuyOffers and mySellOffers are declared at the top, so hide() can empty them)

-- "Sell Offers (%L1):" / "Buy Offers (%L1):"
function setOwnOfferCounts(panel, sellCount, buyCount)
    panel.sellOffersLabel:setText(tr('Sell Offers (%s):', comma_value(sellCount)))
    panel.buyOffersLabel:setText(tr('Buy Offers (%s):', comma_value(buyCount)))
end

function onParseMyOffers(buyData, sellData)
    local panel = marketWindow.contentPanel.ownOffers
    -- the answer replaces the whole list (MarketOwnOffers.qml); only the answer the local Canary sends to a cancel
    -- (the cancelled offer alone, with amount 0: game.cpp sets offer.amount = 0 before answering; an active offer
    -- never comes with 0) takes that offer out of the list
    local single = #buyData + #sellData == 1 and (buyData[1] or sellData[1])
    local removed = false
    if single and single.amount == 0 and takePending(pendingCancels, single) then
        local list = buyData[1] and myBuyOffers or mySellOffers
        for i, data in ipairs(list) do
            if sameOffer(data, single) then
                table.remove(list, i)
                removed = true
                break
            end
        end
    end
    if not removed then
        myBuyOffers = buyData
        mySellOffers = sellData
    end

    fillOffersTable(panel.sellOffersList, mySellOffers, comma_value, marketOfferItemName)
    fillOffersTable(panel.buyOffersList, myBuyOffers, comma_value, marketOfferItemName)
    panel.sellCancelOffer:setEnabled(panel.sellOffersList:getSelectedRow() ~= nil)
    panel.buyCancelOffer:setEnabled(panel.buyOffersList:getSelectedRow() ~= nil)
    setOwnOfferCounts(panel, #mySellOffers, #myBuyOffers)
end

function cancelOwnOffer(selling)
    local panel = marketWindow.contentPanel.ownOffers
    local list = selling and panel.sellOffersList or panel.buyOffersList
    local row = list:getSelectedRow()
    local offer = row and (selling and mySellOffers or myBuyOffers)[row.offerId]
    if offer then
        addPending(pendingCancels, offer)
        sendMarketCancelOffer(offer.timestamp, offer.counter)
    end
end

-- status of an ended offer (TDisplayMarketOffer): active, cancelled, expired, and "bought" for a buy offer or "sold"
-- for a sell offer that was accepted
local function offerStatusText(data)
    local state = data.state
    if state == 0 then
        return tr('active')
    elseif state == 1 then
        return tr('cancelled')
    elseif state == 2 then
        return tr('expired')
    elseif state == 3 or state == 255 then
        return data.action == MarketAction.Buy and tr('bought') or tr('sold')
    end
    return tr('unknown')
end

function onParseMarketHistory(buyData, sellData)
    local panel = marketWindow.contentPanel.offerHistory
    fillOffersTable(panel.sellOffersList, sellData, comma_value, marketOfferItemName, offerStatusText)
    fillOffersTable(panel.buyOffersList, buyData, comma_value, marketOfferItemName, offerStatusText)
    setOwnOfferCounts(panel, #sellData, #buyData)
end

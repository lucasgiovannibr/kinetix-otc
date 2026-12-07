-- Trade options (official texts from client.en.qm: npc_trade_sort_*, npc_trade_ignore_capacity,
-- npc_trade_buy_backpacks, npc_trade_sell_equipped, npc_trade_show_name_filter,
-- npc_trade_allow_large_trades_without_warning_context_menue). The menu follows the official builder
-- (client.exe 15.40, TNPCTradeController FUN_140452ae0, used by contextMenuForObject):
--   buy:  Sort by name, Sort by price, Sort by weight | Buy in shopping bags (gold only), Ignore capacity
--   sell: Sort by name, Sort by price, Sort by amount | Sell equipped
--   then  | Show search field, Do not show a warning when trading large amounts
-- The sort is saved per mode (sortFieldWhenBuying / sortFieldWhenSelling).
local SETTINGS_KEY = 'npcTrade'
local SORTS = {
    buy = { { 'name', 'Sort by name' }, { 'price', 'Sort by price' }, { 'weight', 'Sort by weight' } },
    sell = { { 'name', 'Sort by name' }, { 'price', 'Sort by price' }, { 'amount', 'Sort by amount' } },
}

local function validSort(list, value, default)
    for _, sort in ipairs(list) do
        if sort[1] == value then
            return value
        end
    end
    return default
end

function controllerNpcTrader:loadTradeSettings()
    local node = g_settings.getNode(SETTINGS_KEY) or {}
    local function pick(value, default)
        if value == nil then
            return default
        end
        return toboolean(value)
    end
    self.sortByBuy = validSort(SORTS.buy, node.sortByBuy, self.DEFAULT_SORT_BY_BUY)
    self.sortBySell = validSort(SORTS.sell, node.sortBySell, self.DEFAULT_SORT_BY_SELL)
    self.ignoreCapacity = pick(node.ignoreCapacity, self.DEFAULT_IGNORE_CAPACITY)
    self.buyWithBackpack = pick(node.buyInShoppingBags, self.DEFAULT_BUY_WITH_BACKPACK)
    self.ignoreEquipped = not pick(node.sellEquipped, not self.DEFAULT_IGNORE_EQUIPPED)
    self.showSearchField = pick(node.showSearchField, self.DEFAULT_SHOW_SEARCH_FIELD)
    self.noLargeTradeWarning = pick(node.noLargeTradeWarning, self.DEFAULT_NO_LARGE_TRADE_WARNING)
end

function controllerNpcTrader:saveTradeSettings()
    g_settings.setNode(SETTINGS_KEY, {
        sortByBuy = self.sortByBuy,
        sortBySell = self.sortBySell,
        ignoreCapacity = self.ignoreCapacity and true or false,
        buyInShoppingBags = self.buyWithBackpack and true or false,
        sellEquipped = not self.ignoreEquipped,
        showSearchField = self.showSearchField and true or false,
        noLargeTradeWarning = self.noLargeTradeWarning and true or false
    })
end

-- Adds the trade options to a menu (the "configure" button shows only these).
function controllerNpcTrader:addTradeOptions(menu)
    local selling = self.tradeMode == controllerNpcTrader.SELL
    local current = self:getSortBy()
    for _, sort in ipairs(selling and SORTS.sell or SORTS.buy) do
        local key = sort[1]
        menu:addCheckBox(tr(sort[2]), current == key, function()
            self:setSortBy(key)
        end)
    end
    menu:addSeparator()
    if selling then
        menu:addCheckBox(tr('Sell equipped'), not self.ignoreEquipped, function()
            self:toggleIgnoreEquipped()
        end)
    else
        if self:isGoldCurrency() then
            menu:addCheckBox(tr('Buy in shopping bags'), self.buyWithBackpack, function()
                self:toggleBuyWithBackpack()
            end)
        end
        menu:addCheckBox(tr('Ignore capacity'), self.ignoreCapacity, function()
            self:toggleIgnoreCapacity()
        end)
    end
    menu:addSeparator()
    menu:addCheckBox(tr('Show search field'), self.showSearchField, function()
        self:toggleShowSearchField()
    end)
    menu:addCheckBox(tr('Do not show a warning when trading large amounts'), self.noLargeTradeWarning, function()
        self.noLargeTradeWarning = not self.noLargeTradeWarning
        self:saveTradeSettings()
    end)
end

function controllerNpcTrader:onOptionsClick()
    local menu = g_ui.createWidget('PopupMenu')
    menu:setGameMenu(true)
    self:addTradeOptions(menu)
    menu:display()
    return menu
end

-- Right click on a good or on the selected item: Look and Inspect, then the trade options.
-- client.exe 15.40 (contextMenuForObject, FUN_140452ae0): Inspect only when the appearance type has the
-- byte +0x52 set; FUN_140608760 fills it from AppearanceFlags +0x76, which the serializer (FUN_140f14bb0)
-- writes with tag 0x90: field 18, `take` (pickupable). The map menu (FUN_14070a1e0) also asks for no
-- `ignore_look`; the trade menu does not.
function controllerNpcTrader:openGoodsMenu(item, mousePos)
    local menu = g_ui.createWidget('PopupMenu')
    menu:setGameMenu(true)
    if item and item.ptr then
        menu:addOption(tr('Look'), function()
            g_game.inspectNpcTrade(item.ptr)
        end)
        if item.ptr:isPickupable() then
            menu:addOption(tr('Inspect'), function()
                g_game.inspectionObject(InspectObjectTypes.INSPECT_CYCLOPEDIA, item.ptr:getId())
            end)
        end
        menu:addSeparator()
    end
    self:addTradeOptions(menu)
    menu:display(mousePos)
    return menu
end

function controllerNpcTrader:sortTradeItems(items)
    if not items then
        return
    end
    local sortBy = self:getSortBy()
    local amounts = {}
    if sortBy == 'amount' then
        for _, item in ipairs(items) do
            amounts[item] = self:getMaxTradeAmount(item)
        end
    end
    table.sort(items, function(a, b)
        if sortBy == 'price' and a.price ~= b.price then
            return a.price < b.price
        elseif sortBy == 'weight' and a.weight ~= b.weight then
            return a.weight < b.weight
        elseif sortBy == 'amount' and amounts[a] ~= amounts[b] then
            return amounts[a] > amounts[b] -- largest amount first (client.exe FUN_140450770)
        end
        return a.name:lower() < b.name:lower()
    end)
end

-- Sort of the current mode (sortFieldWhenBuying / sortFieldWhenSelling).
function controllerNpcTrader:getSortBy()
    if self.tradeMode == controllerNpcTrader.SELL then
        return self.sortBySell or self.DEFAULT_SORT_BY_SELL
    end
    return self.sortByBuy or self.DEFAULT_SORT_BY_BUY
end

function controllerNpcTrader:setSortBy(sort)
    if self.tradeMode == controllerNpcTrader.SELL then
        self.sortBySell = sort
    else
        self.sortByBuy = sort
    end
    self:saveTradeSettings()
    self:filterTradeList(self.searchText or "")
end

function controllerNpcTrader:toggleIgnoreCapacity()
    self.ignoreCapacity = not self.ignoreCapacity
    self:saveTradeSettings()
    self:refreshTradeRows()
    self:updateAmount(self.amount)
end

function controllerNpcTrader:toggleBuyWithBackpack()
    self.buyWithBackpack = not self.buyWithBackpack
    self:saveTradeSettings()
    self:updateAmount(self.amount)
end

function controllerNpcTrader:toggleIgnoreEquipped()
    self.ignoreEquipped = not self.ignoreEquipped
    self:saveTradeSettings()
    self:refreshPlayerGoods()
    self:updateAmount(self.amount)
end

-- Hiding the field clears the search (onVisibleChanged: clearSearch()).
function controllerNpcTrader:toggleShowSearchField()
    self.showSearchField = not self.showSearchField
    self:saveTradeSettings()
    self:clearSearch()
    self:updateDialogGeometry()
end

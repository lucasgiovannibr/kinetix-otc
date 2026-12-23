stashController = Controller:new()

local SORT_SETTING = 'stashSortOrder'
local COLUMNS = 20
local ROW_HEIGHT = 37
local ROWS_PER_BATCH = 13 -- a full viewport plus overscan
local GOLD_COIN_ID = 3031

-- the lists keep an English key in `data`; what the player reads goes through tr()
local ALL_WEAPONS = 'Weapons: All'
local CATEGORY_ALL, CATEGORY_ASTRAL, CATEGORY_DELIVERY, CATEGORY_WEAPONS = 'all', 'astral', 'delivery', 'weapons'
local NO_TRADER = 'none'
local COMBO_ARROW_WIDTH = 30 -- the combo button keeps its text off the arrow
local OPTION_MARGIN = 6

-- names of the market categories, as the lists of the client show them (client.en.qm market_category_*)
local categoryNames = {
    [1] = 'Armors', [2] = 'Amulets', [3] = 'Boots', [4] = 'Containers', [5] = 'Decoration',
    [6] = 'Food', [7] = 'Helmets and Hats', [8] = 'Legs', [9] = 'Others', [10] = 'Potions',
    [11] = 'Rings', [12] = 'Runes', [13] = 'Shields', [14] = 'Tools', [15] = 'Valuables',
    [16] = 'Weapons: Ammo', [17] = 'Weapons: Axes', [18] = 'Weapons: Clubs',
    [19] = 'Weapons: Distance', [20] = 'Weapons: Swords', [21] = 'Weapons: Wands',
    [22] = 'Premium Scrolls', [23] = 'Tibia Coins', [24] = 'Creature Products', [25] = 'Quivers',
    [26] = 'Soul Cores', [27] = 'Weapons: Fist'
}

local traders = {
    'Alaistar', 'Alesar', 'Alexander', 'Arkulius', 'Asnarus', 'Asphota', 'Augustin', 'Avan',
    'Brengus', 'Chondur', 'Dal the Huntress', 'Domizian', 'Esrik', 'Fadil', 'Fiona', 'Flint',
    'Gladys', 'Gnomission', 'Grizzly Adams', 'Haroun', 'Inigo', 'Irmana', 'Khanna', 'Kiru',
    'Lailene', 'Luna', 'Malunga', 'Mugruu', "Nah'bob", 'Rafzan', 'Rashid',
    'Rock in a Hard Place', 'Talila', 'Tamoril', 'Tamru', 'Telas', 'Tothdral', 'Valindara',
    'Yaman', 'Yasir'
}

local function byName(a, b)
    if a.meta.name == b.meta.name then
        return a.id < b.id
    end
    return a.meta.name < b.meta.name
end

-- highest or lowest first, equal values by name
local function byValue(value, descending)
    return function(a, b)
        local left, right = value(a), value(b)
        if left == right then
            return byName(a, b)
        end
        if descending then
            return left > right
        end
        return left < right
    end
end

local window, toolTip
local blocker -- keeps the rest of the interface out of reach while the stash is up
local searchEvent
local contents = {}  -- { {id, amount} } as last sent by the server
local filtered = {}  -- entries shown, already filtered and sorted
local loaded = 0
local metaCache = {}
local marketPrices = {}
local reopenState    -- filters kept while a window opened from the stash is up
local watched        -- that window and its callback
local sortTrader     -- NPC chosen in the trader list, lower case

local function marketValue(entry)
    return marketPrices[entry.id] or 0
end

-- what the chosen NPC pays or, without one, the best any NPC pays
local function sellValue(entry)
    if sortTrader then
        return entry.meta.buyers[sortTrader] or 0
    end
    return entry.meta.npcValue
end

local function quantity(entry)
    return entry.amount
end

local function total(value)
    return function(entry)
        return value(entry) * entry.amount
    end
end

local sortOrders = {
    { name = 'Name (A-Z)', compare = byName },
    { name = 'Name (Z-A)', compare = function(a, b) return byName(b, a) end },
    { name = 'Market Value (High to Low)', compare = byValue(marketValue, true) },
    { name = 'Market Value (Low to High)', compare = byValue(marketValue, false) },
    { name = 'Total Market Value (High to Low)', compare = byValue(total(marketValue), true) },
    { name = 'Total Market Value (Low to High)', compare = byValue(total(marketValue), false) },
    { name = 'NPC Value (High to Low)', compare = byValue(sellValue, true) },
    { name = 'NPC Value (Low to High)', compare = byValue(sellValue, false) },
    { name = 'Total NPC Value (High to Low)', compare = byValue(total(sellValue), true) },
    { name = 'Total NPC Value (Low to High)', compare = byValue(total(sellValue), false) },
    { name = 'Quantity (High to Low)', compare = byValue(quantity, true) },
    { name = 'Quantity (Low to High)', compare = byValue(quantity, false) }
}

-- lists

local function setElidedText(widget, text, maxWidth)
    widget:setText(text)
    local length = #text
    while length > 1 and widget:getTextSize().width > maxWidth do
        length = length - 1
        widget:setText(text:sub(1, length) .. '...')
    end
    widget.elidedText = { text = text, width = maxWidth, shown = widget:getText() }
end

local function showCurrentOption(combo)
    setElidedText(combo, combo:getCurrentOption().text, combo:getWidth() - COMBO_ARROW_WIDTH)
end

local function openList(combo, mousePos, button)
    UIComboBox.onMousePress(combo, mousePos, button)
    local menu = rootWidget:getChildById(combo:getId() .. 'PopupMenu')
    if not menu then
        return true
    end
    local options = menu.scrollArea and menu.scrollArea:getChildren() or menu:getChildren()
    for index, widget in ipairs(options) do
        setElidedText(widget, combo.options[index].text, combo:getWidth() - OPTION_MARGIN)
        widget:setOn(index == combo.currentIndex)
    end
    menu:setWidth(combo:getWidth())
    return true
end


-- item data

local function getMeta(itemId)
    local meta = metaCache[itemId]
    if meta then
        return meta
    end

    meta = {
        name = '', category = '', weapon = false, buyers = {}, npcValue = 0,
        astral = StashItemGroups.astralSources[itemId] == true,
        delivery = StashItemGroups.deliveryItems[itemId] == true
    }
    local thingType = g_things.getThingType(itemId, ThingCategoryItem)
    if thingType then
        meta.thingType = thingType
        meta.name = (thingType:getName() or ''):lower()
        if thingType:isMarketable() then
            local market = thingType:getMarketData()
            meta.category = categoryNames[market.category] or ''
            meta.weapon = meta.category:find('^Weapons: ') ~= nil
            if meta.name == '' then
                meta.name = (market.name or ''):lower()
            end
        end
        for _, npc in ipairs(thingType:getNpcSaleData() or {}) do
            -- buyPrice is what the NPC pays; only gold counts
            local currency = npc.currencyObjectTypeId or 0
            if npc.buyPrice and npc.buyPrice > 0 and (currency == 0 or currency == GOLD_COIN_ID) then
                local buyer = (npc.name or ''):lower()
                meta.buyers[buyer] = math.max(meta.buyers[buyer] or 0, npc.buyPrice)
                meta.npcValue = math.max(meta.npcValue, npc.buyPrice)
            end
        end
    end

    metaCache[itemId] = meta
    return meta
end

-- tooltip

local function hideToolTip()
    if toolTip then
        toolTip:destroy()
        toolTip = nil
    end
end

local function moveToolTip()
    if not toolTip then
        return
    end

    local pos = g_window.getMousePosition()
    local screen = g_window.getSize()
    local x = pos.x + 11
    local y = pos.y + 11
    if x + toolTip:getWidth() > screen.width - 10 then
        x = pos.x - toolTip:getWidth() - 3
    end
    if y + toolTip:getHeight() > screen.height - 10 then
        y = pos.y - toolTip:getHeight() - 3
    end
    toolTip:setPosition({ x = x, y = y })
end

local function showToolTip(entry)
    hideToolTip()
    toolTip = g_ui.createWidget('StashToolTip', rootWidget)

    local npcValue = entry.meta.npcValue
    local marketValue = marketPrices[entry.id] or 0

    local function part(id, text)
        local widget = toolTip:getChildById(id)
        if text then
            widget:setText(text)
        end
        local width = widget:getTextSize().width
        widget:setWidth(width)
        return widget, width
    end

    local _, nameWidth = part('name', comma_value(entry.amount) .. 'x ' .. entry.meta.name)
    local npcLabel, npcLabelWidth = part('npcLabel')
    local marketLabel, marketLabelWidth = part('marketLabel')
    local npcText, npcTextWidth = part('npcValue', comma_value(npcValue))
    local marketText, marketTextWidth = part('marketValue', comma_value(marketValue))

    -- labels end on the same column, values on another, the coin after them
    local labelRight = 5 + math.max(npcLabelWidth, marketLabelWidth)
    local valueRight = labelRight + 10 + math.max(npcTextWidth, marketTextWidth, 33)
    local width = math.max(valueRight + 4 + 9 + 5, nameWidth + 10)
    valueRight = width - 18

    npcLabel:setMarginLeft(labelRight - npcLabelWidth)
    marketLabel:setMarginLeft(labelRight - marketLabelWidth)
    npcText:setMarginLeft(valueRight - npcTextWidth)
    marketText:setMarginLeft(valueRight - marketTextWidth)
    toolTip:getChildById('npcCoin'):setMarginLeft(valueRight + 4)
    toolTip:getChildById('marketCoin'):setMarginLeft(valueRight + 4)

    -- StashDialog.qml: only for an item traded in the Market; the NPC when it pays strictly more, the Market when
    -- the NPC buys it and the Market average is higher. Equal values or an item outside the Market: no highlight
    local thing = g_things.getThingType(entry.id, ThingCategoryItem)
    local tradeable = thing ~= nil and thing:isMarketable()
    local npcBest = tradeable and npcValue > marketValue
    local marketBest = tradeable and npcValue > 0 and marketValue > npcValue
    -- StashToolTipText $on: PositiveTooltip
    npcLabel:setOn(npcBest)
    marketLabel:setOn(marketBest)

    toolTip:resize(width, 56)
    toolTip:raise()
    moveToolTip()
end

-- withdraw, in the count window shared with every other stack move

local function onRetrieveClosed()
    if window then
        for _, cell in ipairs(window.itemsPanel:getChildren()) do
            cell:setBorderWidth(0)
        end
        blocker:show()
        blocker:raise()
        window:show()
        window:raise()
        window:focus()
    end
end

local function openRetrieveWindow(entry)
    hideToolTip()
    -- the stash leaves the screen meanwhile, so the two windows never overlap
    blocker:hide()
    window:hide()
    modules.game_interface.openCountWindow({
        -- "Retrieve Items" (SelectObjectAmountDialog.qml, client.en.qm selectamount_retrieve_caption)
        mode = 'retrieve',
        height = 143,
        modal = true,
        itemId = entry.id,
        count = entry.amount,
        onClose = onRetrieveClosed,
        onAccept = function(amount)
            g_game.stashWithdraw(entry.id, amount, 1)
        end
    })
end

-- returning from windows opened by the stash

local function stopWatching()
    if watched then
        if not watched.widget:isDestroyed() then
            disconnect(watched.widget, { onVisibilityChange = watched.callback })
        end
        watched = nil
    end
    reopenState = nil
end

local function currentState()
    return {
        search = window.searchEdit:getText(),
        category = window.categoryCombo:getCurrentOption().data,
        trader = window.traderCombo:getCurrentOption().data,
        hideDelivery = window.hideDeliveryCheck:isChecked(),
        hideAstral = window.hideAstralCheck:isChecked(),
        scroll = window.itemsScrollBar:getValue()
    }
end

-- tries: how many times (every 200 ms) to look for the window, which may open only when the server answers
local function reopenWhenClosed(state, getWidget, tries)
    tries = tries or 1
    stashController:scheduleEvent(function()
        local widget = getWidget()
        if not widget or not widget:isVisible() then
            if tries > 1 then
                -- next frame: the controller drops this named event only after the callback returns
                addEvent(function()
                    reopenWhenClosed(state, getWidget, tries - 1)
                end)
            end
            return
        end

        local function callback(_, visible)
            if visible then
                return
            end
            local saved = reopenState
            stopWatching()
            if saved then
                addEvent(function()
                    if g_game.isOnline() then
                        openWindow(saved)
                    end
                end)
            end
        end

        reopenState = state
        watched = { widget = widget, callback = callback }
        connect(widget, { onVisibilityChange = callback })
    end, 200, 'stashWatchWindow')
end

local function showInCyclopedia(name)
    local cyclopedia = modules.game_cyclopedia
    if not cyclopedia then
        return
    end
    local state = currentState()
    closeWindow()
    local ui = cyclopedia.controllerCyclopedia.ui
    if ui and ui:isVisible() then
        cyclopedia.SelectWindow('items', false)
    else
        cyclopedia.show('items')
    end
    stashController:scheduleEvent(function()
        if cyclopedia.Cyclopedia and cyclopedia.Cyclopedia.ItemSearch then
            cyclopedia.Cyclopedia.ItemSearch(name, false)
        end
    end, 100, 'stashCyclopedia')
    reopenWhenClosed(state, function()
        return cyclopedia.controllerCyclopedia.ui
    end)
end

-- as "Show in Market" of the game menu: the item is kept and 0xF5 type 3 is sent; the Market opens with the item when
-- the server answers (0xF6), never locally
local function showInMarket(thingType)
    local market = modules.game_market
    if not market or not market.onRedirect then
        return
    end
    local state = currentState()
    closeWindow()
    market.onRedirect(thingType)
    -- the Market keeps the item for its REDIRECT_TIMEOUT (5000 ms, t_market.lua): wait as long, 200 ms per try
    reopenWhenClosed(state, function()
        return market.marketWindow
    end, math.ceil((market.REDIRECT_TIMEOUT or 5000) / 200))
end

function openManageContainers()
    local quickLoot = modules.game_quickloot
    if not quickLoot or not window then
        return
    end
    local state = currentState()
    closeWindow()
    quickLoot.QuickLoot.toggle()
    reopenWhenClosed(state, function()
        return quickLoot.quickLootController.ui
    end)
end

-- item cells

local function showItemMenu(entry, mousePos)
    hideToolTip()
    local menu = g_ui.createWidget('PopupMenu')
    menu:setGameMenu(true)
    menu:addOption(tr('Retrieve'), function()
        openRetrieveWindow(entry)
    end)
    menu:addSeparator()
    menu:addOption(tr('Cyclopedia'), function()
        showInCyclopedia(entry.meta.name)
    end)
    if entry.meta.thingType and entry.meta.thingType:isMarketable() then
        menu:addSeparator()
        menu:addOption(tr('Show in Market'), function()
            showInMarket(entry.meta.thingType)
        end)
    end
    local quickLoot = modules.game_quickloot and modules.game_quickloot.QuickLoot
    if quickLoot then
        menu:addSeparator()
        if quickLoot.lootExists(entry.id) then
            menu:addOption(tr('Remove from Loot List'), function()
                quickLoot.removeLootList(entry.id)
            end)
        else
            menu:addOption(tr('Add to Loot List'), function()
                quickLoot.addLootList(entry.id)
            end)
        end
    end
    menu:display(mousePos)
end

local function onCellRelease(cell, mousePos, button)
    if not cell:containsPoint(mousePos) then
        return false
    end
    if button == MouseRightButton or (button == MouseLeftButton and g_keyboard.isCtrlPressed()) then
        showItemMenu(cell.entry, mousePos)
        return true
    end
    if button == MouseLeftButton then
        openRetrieveWindow(cell.entry)
        cell:setBorderWidth(1)
        return true
    end
    return false
end

local function onCellHover(cell, hovered)
    if hovered and not g_mouse.isPressed() then
        showToolTip(cell.entry)
    else
        hideToolTip()
    end
end

local function setCell(cell, entry)
    cell.entry = entry
    cell:setItemId(entry.id)
    cell:setItemCount(math.min(entry.amount, 100)) -- piles of stackables
    cell:setDisplayCount(entry.amount)
    cell:setBorderWidth(0)
    cell:setImageClip({ x = 0, y = 0, width = 34, height = 34 })
    cell:setImageSource('/images/ui/item')
    ItemsDatabase.setRarityItem(cell, entry.id)
end

-- the loot value frames follow the player's choices of the Cyclopedia: redraw them when those change
function refreshValueFrames()
    if not window then
        return
    end
    for i = 1, window.itemsPanel:getChildCount() do
        local cell = window.itemsPanel:getChildByIndex(i)
        if cell and cell.entry then
            cell:setImageClip({ x = 0, y = 0, width = 34, height = 34 })
            cell:setImageSource('/images/ui/item')
            ItemsDatabase.setRarityItem(cell, cell.entry.id)
        end
    end
end

local function loadUpTo(count)
    local panel = window.itemsPanel
    count = math.min(count, #filtered)
    for i = loaded + 1, count do
        local cell = panel:getChildByIndex(i)
        if not cell then
            cell = g_ui.createWidget('StashItem', panel)
            cell.onMouseRelease = onCellRelease
            cell.onHoverChange = onCellHover
            cell.onMouseMove = moveToolTip
        end
        setCell(cell, filtered[i])
    end
    loaded = count
end

local function onItemsScroll(_, offset)
    hideToolTip()
    if loaded < #filtered and offset.y + ROWS_PER_BATCH * ROW_HEIGHT >= math.ceil(loaded / COLUMNS) * ROW_HEIGHT then
        loadUpTo(loaded + ROWS_PER_BATCH * COLUMNS)
    end
end

local function matchesCategory(meta, key)
    if key == CATEGORY_ALL then
        return true
    elseif key == CATEGORY_ASTRAL then
        return meta.astral
    elseif key == CATEGORY_DELIVERY then
        return meta.delivery
    elseif key == CATEGORY_WEAPONS then
        return meta.weapon
    end
    return meta.category == key
end

local function refresh(scroll)
    if not window then
        return
    end
    hideToolTip()

    local search = window.searchEdit:getText():lower()
    local category = window.categoryCombo:getCurrentOption().data
    local trader = window.traderCombo:getCurrentOption().data
    local buyer = trader ~= NO_TRADER and trader or nil
    local sortName = window.sortCombo:getCurrentOption().data
    local hideDelivery = window.hideDeliveryCheck:isChecked()
    local hideAstral = window.hideAstralCheck:isChecked()

    filtered = {}
    for _, entry in ipairs(contents) do
        local meta = entry.meta
        -- the two hide boxes apply to every filter, even the one that lists those same items
        local matches = search == '' or meta.name:find(search, 1, true) ~= nil
        if matches and ((hideDelivery and meta.delivery) or (hideAstral and meta.astral)) then
            matches = false
        end
        if matches then
            matches = matchesCategory(meta, category)
        end
        if matches and buyer then
            matches = meta.buyers[buyer] ~= nil
        end
        if matches then
            table.insert(filtered, entry)
        end
    end

    sortTrader = buyer or nil
    for _, order in ipairs(sortOrders) do
        if order.name == sortName then
            table.sort(filtered, order.compare)
            break
        end
    end

    local panel = window.itemsPanel
    while panel:getChildCount() > #filtered do
        panel:getLastChild():destroy()
    end

    local rows = math.ceil((scroll or 0) / ROW_HEIGHT) + ROWS_PER_BATCH
    loaded = 0
    loadUpTo(rows * COLUMNS)
    -- cells beyond the loaded range would still show the previous list
    while panel:getChildCount() > loaded do
        panel:getLastChild():destroy()
    end
    window.itemsPanel:updateLayout()
    window.itemsScrollBar:setValue(scroll or 0)
end

-- window

local function categoryText(key)
    if key == CATEGORY_ALL then
        return tr('Show All')
    elseif key == CATEGORY_ASTRAL then
        return tr('Show Astral Sources')
    elseif key == CATEGORY_DELIVERY then
        return tr('Show Delivery Task Items')
    elseif key == CATEGORY_WEAPONS then
        return tr('Show ' .. ALL_WEAPONS)
    end
    return tr('Show ' .. key)
end

-- "selected" is the key of the option to keep, when it is still in the list
local function fillCategories(selected)
    local present = {}
    local astral, delivery = false, false
    for _, entry in ipairs(contents) do
        local meta = entry.meta
        if meta.category ~= '' then
            present[meta.category] = true
        end
        if meta.weapon then
            present[ALL_WEAPONS] = true
        end
        astral = astral or meta.astral
        delivery = delivery or meta.delivery
    end

    local names = {}
    for name in pairs(present) do
        table.insert(names, name)
    end
    table.sort(names)

    local combo = window.categoryCombo
    combo.onOptionChange = nil
    combo:clearOptions()
    combo:addOption(categoryText(CATEGORY_ALL), CATEGORY_ALL)
    if astral then
        combo:addOption(categoryText(CATEGORY_ASTRAL), CATEGORY_ASTRAL)
    end
    if delivery then
        combo:addOption(categoryText(CATEGORY_DELIVERY), CATEGORY_DELIVERY)
    end
    for _, name in ipairs(names) do
        local key = name == ALL_WEAPONS and CATEGORY_WEAPONS or name
        combo:addOption(categoryText(key), key)
    end
    if selected then
        combo:setCurrentOptionByData(selected, true)
    end
    showCurrentOption(combo)
    combo.onOptionChange = function()
        showCurrentOption(combo)
        refresh()
    end
end

function openWindow(state)
    stopWatching()
    state = state or {}

    if not window then
        window = g_ui.createWidget('StashWindow', rootWidget)
        window.onEscape = closeWindow
        window.closeButton.onClick = closeWindow
        window.manageButton.onClick = openManageContainers

        window.traderCombo:addOption(tr('No Trader Selected'), NO_TRADER)
        for _, name in ipairs(traders) do
            window.traderCombo:addOption(tr('Sell to %s', name), name:lower())
        end

        for _, order in ipairs(sortOrders) do
            window.sortCombo:addOption(tr(order.name), order.name)
        end
        -- the sell-to orders were called "Sell To Value" before the official names were confirmed
        local saved = g_settings.getString(SORT_SETTING):gsub('Sell To Value', 'NPC Value')
        if saved ~= '' then
            window.sortCombo:setCurrentOptionByData(saved, true)
        end

        if state.search then
            window.searchEdit:setText(state.search)
        end
        if state.trader then
            window.traderCombo:setCurrentOptionByData(state.trader, true)
        end
        window.hideDeliveryCheck:setChecked(state.hideDelivery == true)
        window.hideAstralCheck:setChecked(state.hideAstral == true)
        fillCategories(state.category)

        for _, combo in ipairs({ window.categoryCombo, window.traderCombo, window.sortCombo }) do
            combo.onMousePress = openList
        end
        showCurrentOption(window.traderCombo)
        showCurrentOption(window.sortCombo)

        window.traderCombo.onOptionChange = function()
            showCurrentOption(window.traderCombo)
            refresh()
        end
        window.sortCombo.onOptionChange = function(_, _, key)
            g_settings.set(SORT_SETTING, key)
            showCurrentOption(window.sortCombo)
            refresh()
        end
        window.hideDeliveryCheck.onCheckChange = function() refresh() end
        window.hideAstralCheck.onCheckChange = function() refresh() end
        window.searchEdit.onTextChange = function()
            removeEvent(searchEvent)
            searchEvent = scheduleEvent(function() refresh() end, 150)
        end
        window.itemsPanel.onScrollChange = onItemsScroll

        window:show()
        blocker = modules.game_interface.blockInterfaceBehind(window)
        refresh(state.scroll)
    else
        -- the server sends the list again after a withdrawal: keep filters and position
        local scroll = window.itemsScrollBar:getValue()
        fillCategories(window.categoryCombo:getCurrentOption().data)
        refresh(scroll)
    end
end

function closeWindow()
    removeEvent(searchEvent)
    searchEvent = nil
    hideToolTip()
    if not window then
        return
    end
    local current = window
    window = nil
    filtered = {}
    loaded = 0
    modules.game_interface.closeCountWindow()
    current:destroy()
    blocker = nil
    modules.game_interface.getRootPanel():focus()
end

-- server events

local function onSupplyStashEnter(payload)
    contents = {}
    for _, data in ipairs(payload) do
        table.insert(contents, { id = data[1], amount = data[2], meta = getMeta(data[1]) })
    end
    openWindow()
end

local function onItemsPrice(prices)
    marketPrices = prices
end

-- controller

function stashController:onInit()
    g_ui.importStyle('game_stash')
    -- the prices arrive during login, possibly before onGameStart
    connect(g_game, { onItemsPrice = onItemsPrice })
end

function stashController:onGameStart()
    stashController:registerEvents(g_game, { onSupplyStashEnter = onSupplyStashEnter })
end

local function reset()
    stopWatching()
    closeWindow()
    contents = {}
    metaCache = {}
end

function stashController:onGameEnd()
    reset()
    marketPrices = {}
end

function stashController:onTerminate()
    reset()
    disconnect(g_game, { onItemsPrice = onItemsPrice })
end

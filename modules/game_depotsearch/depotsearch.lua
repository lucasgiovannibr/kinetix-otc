local ROW_PITCH = 36
local SLOT_PITCH = 37 -- containerSlotSize + containerSlotsMargin
local SEARCH_DELAY = 150
-- DepotSearchWidget.qml, plus the 19px of header and border: initialContentHeight 350, maxContentHeight 392; the
-- smallest one keeps a list with room for the scroll bar (40px)
local WINDOW_HEIGHT = 369
local WINDOW_MAX_HEIGHT = 411
local WINDOW_MIN_HEIGHT = 302
local ALL_CATEGORIES = 0
local ALL_WEAPONS = 255
local DEPOT_POSITION = 0x20
local INBOX_POSITION = 0x21
local SLOT_TWO_HANDS = 0
local SLOT_ONE_HAND = 6
local ALL_TRADERS = 'All Traders'
local ACTIVE_BORDER = 2
local WATCH_DELAY = 30
local LIST_THUMB = 29 -- the original keeps this thumb however long the list is
-- the server refuses depot search requests less than 500ms apart
local REFRESH_DELAY = 700

local TABS = {
    { id = 'depot', icon = 'icon-depot', size = { width = 31, height = 24 } },
    { id = 'stash', icon = 'icon-supplystash', size = { width = 32, height = 32 } },
    { id = 'inbox', icon = 'icon-inbox', size = { width = 30, height = 25 } }
}

-- isHandWeaponCategory of client.exe (0x1401670d0): every weapon category but the ammunition; "All" is not one
local handCategories = {
    [17] = true, [18] = true, [19] = true, [20] = true, [21] = true, [27] = true, [ALL_WEAPONS] = true
}

local weaponCategories = {
    [16] = true, [17] = true, [18] = true, [19] = true, [20] = true, [21] = true, [27] = true
}

local window
local searchEvent
local catalogue         -- marketable items, built once per game session
local catalogueById
local counts = {}       -- counts[itemId][tier], as the server sent them
local filtered = {}
local category          -- selected category, nil while none is
local selected          -- { entry, tier }
local detail            -- last detail of the selected item
local rows = {}
local currentTab
local active = false    -- the window has the keyboard and the white frame
local focusChain = {}   -- focus changed to show the cursor, to be put back
local watchEvent
local mouseWasPressed = false
local detailWanted = false  -- the player is on, or asked for, the result of an item
local refreshEvent
local lastRequest = 0

local function init_state()
    counts = {}
    filtered = {}
    rows = {}
    category = nil
    selected = nil
    detail = nil
    currentTab = nil
end

-- item data

local function addToCatalogue(thingType)
    local id = thingType:getId()
    if catalogueById[id] then
        return
    end

    local entry = {
        id = id,
        thingType = thingType,
        name = (thingType:getName() or ''):lower(),
        category = -1,
        level = 0,
        vocation = 0,
        slot = thingType:getClothSlot(),
        classification = thingType:getClassification(),
        traders = {}
    }
    if thingType:isMarketable() then
        local market = thingType:getMarketData()
        entry.category = market.category
        entry.level = market.requiredLevel or 0
        entry.vocation = tonumber(market.restrictVocation) or 0
        if market.name and market.name ~= '' then
            entry.name = market.name:lower()
        end
    end
    -- recent assets may keep level and vocation outside the market data
    if entry.level == 0 then
        entry.level = thingType:getMinimumLevel()
    end
    if entry.vocation == 0 then
        for _, profession in ipairs(thingType:getRestrictVocation() or {}) do
            -- knight 1 to monk 5; "none" and "promoted" are not vocations
            if profession >= 1 and profession <= 5 and not Bit.hasBit(entry.vocation, Bit.bit(profession)) then
                entry.vocation = entry.vocation + Bit.bit(profession)
            end
        end
    end
    for _, npc in ipairs(thingType:getNpcSaleData() or {}) do
        if npc.name then
            entry.traders[npc.name] = true
        end
    end

    catalogueById[id] = entry
    table.insert(catalogue, entry)
end

local function sortCatalogue()
    table.sort(catalogue, function(a, b)
        if a.name == b.name then
            return a.id < b.id
        end
        return a.name < b.name
    end)
end

local function buildCatalogue()
    if not catalogue then
        catalogue, catalogueById = {}, {}
        for _, thingType in ipairs(g_things.findThingTypeByAttr(ThingAttrMarket, ThingCategoryItem)) do
            addToCatalogue(thingType)
        end
        sortCatalogue()
    end

    -- the locker may hold things the market does not list
    local added = false
    for id in pairs(counts) do
        if not catalogueById[id] then
            local thingType = g_things.getThingType(id, ThingCategoryItem)
            if thingType then
                addToCatalogue(thingType)
                added = true
            end
        end
    end
    if added then
        sortCatalogue()
    end
end

local function countOf(id, tier)
    return counts[id] and counts[id][tier] or 0
end

-- filters

local function searchText()
    return window:recursiveGetChildById('searchEdit'):getText():lower()
end

local function widgetOf(id)
    return window:recursiveGetChildById(id)
end

-- the list needs a category or a text, "Show Locker only" alone lists nothing
local function hasQuery()
    return category ~= nil or searchText() ~= ''
end

local function currentTier()
    local combo = widgetOf('tierCombo')
    if not combo:isEnabled() then
        return 0
    end
    return combo.currentIndex - 1
end

local function setComboEnabled(combo, enabled)
    combo:setEnabled(enabled)
    local option = combo:getCurrentOption()
    combo:setText(enabled and option and option.text or '')
end

local function updateFilterStates()
    local combos = hasQuery() or widgetOf('lockerOnly'):isChecked()
    local hands = searchText() ~= '' or handCategories[category] == true
    for _, id in ipairs({ 'oneHandButton', 'twoHandButton' }) do
        local button = widgetOf(id)
        button:setEnabled(hands)
        if not hands then
            button:setOn(false)
        end
    end
    setComboEnabled(widgetOf('classCombo'), combos)
    setComboEnabled(widgetOf('tierCombo'), combos)
end

local function matches(entry, filters)
    if filters.text ~= '' and not entry.name:find(filters.text, 1, true) then
        return false
    end

    if category == ALL_WEAPONS then
        if not weaponCategories[entry.category] then
            return false
        end
    elseif category and category ~= ALL_CATEGORIES and entry.category ~= category then
        return false
    end

    if filters.trader and not entry.traders[filters.trader] then
        return false
    end
    if filters.level and entry.level > filters.level then
        return false
    end
    if filters.vocationBit and entry.vocation > 0 and not Bit.hasBit(entry.vocation, filters.vocationBit) then
        return false
    end
    if filters.slot and (not weaponCategories[entry.category] or entry.slot ~= filters.slot) then
        return false
    end
    if filters.classification and entry.classification ~= filters.classification then
        return false
    end
    if filters.tier > 0 and entry.classification == 0 then
        return false
    end
    if filters.lockerOnly and countOf(entry.id, filters.tier) == 0 then
        return false
    end
    return true
end

local function readFilters()
    local filters = {
        text = searchText(),
        tier = currentTier(),
        lockerOnly = widgetOf('lockerOnly'):isChecked()
    }

    local trader = widgetOf('traderCombo'):getCurrentOption().data
    if trader ~= ALL_TRADERS then
        filters.trader = trader
    end

    local player = g_game.getLocalPlayer()
    if player and widgetOf('levelButton'):isOn() then
        filters.level = player:getLevel()
    end
    if player and widgetOf('vocationButton'):isOn() then
        local vocation = player:getVocation()
        filters.vocationBit = Bit.bit(vocation > 10 and vocation - 10 or vocation)
    end

    if widgetOf('oneHandButton'):isOn() then
        filters.slot = SLOT_ONE_HAND
    elseif widgetOf('twoHandButton'):isOn() then
        filters.slot = SLOT_TWO_HANDS
    end

    local classCombo = widgetOf('classCombo')
    -- options: All, None, Class 1..4
    if classCombo:isEnabled() and classCombo.currentIndex > 1 then
        filters.classification = classCombo.currentIndex - 2
    end
    return filters
end

-- item list, only the visible rows exist

local function updateShowButton()
    local button = widgetOf('showButton')
    local enabled = selected ~= nil
    button:setEnabled(enabled)
    button:getChildById('disabledPattern'):setVisible(not enabled)
end

local function setItemFrame(widget, tier)
    ItemsDatabase.setRarityItem(widget, widget:getItem())
    ItemsDatabase.setTier(widget, tier)
end

local function updateSelectedSlot()
    local slot = widgetOf('selectedItem')
    local count = slot:getChildById('count')
    if selected then
        slot:setItemId(selected.entry.id)
        setItemFrame(slot, selected.tier)
        count:setText(tostring(countOf(selected.entry.id, selected.tier)))
    else
        slot:setItem(nil)
        slot:setImageClip(nil)
        slot:setImageSource('/images/ui/item')
        ItemsDatabase.setTier(slot, 0)
        count:setText('')
    end
    updateShowButton()
end

local function renderRows()
    -- the list scrolls by pixel: the first row may be cut at the top
    local offset = widgetOf('itemsScroll'):getValue()
    local first = math.floor(offset / ROW_PITCH)
    local shift = offset % ROW_PITCH
    local tier = currentTier()
    for index, row in ipairs(rows) do
        local entry = filtered[first + index]
        row:setMarginTop((index - 1) * ROW_PITCH - shift)
        row.entry = entry
        row:setVisible(entry ~= nil)
        if entry then
            local count = countOf(entry.id, tier)
            row.item:setItemId(entry.id)
            setItemFrame(row.item, tier)
            row.count:setText(tostring(count))
            row.name:setText(entry.name)
            -- TibiaText: Dialog colour, Disabled colour when there is none of it
            row.name:setEnabled(count > 0)
            row.item:setOpacity(count > 0 and 1 or 0.5)
            row:setOn(selected ~= nil and selected.entry.id == entry.id)
        end
    end
end

local setDetailVisible

local function selectEntry(entry)
    selected = { entry = entry, tier = currentTier() }
    detail = nil
    updateSelectedSlot()
    renderRows()
end

local function openSearch()
    lastRequest = g_clock.millis()
    g_game.openDepotSearch()
end

local function sendDetailRequest()
    lastRequest = g_clock.millis()
    g_game.requestDepotSearchItem(selected.entry.id, selected.tier)
end

local function requestDetail()
    if not selected then
        return
    end
    currentTab = nil
    detailWanted = true
    sendDetailRequest()
end

-- Up and Down of the search field: from no item, Down takes the first one
local function moveSelection(step)
    local index = 0
    for position, entry in ipairs(filtered) do
        if selected and entry.id == selected.entry.id then
            index = position
            break
        end
    end
    index = index + step
    if index < 1 or index > #filtered then
        return
    end
    selectEntry(filtered[index])

    local scrollbar = widgetOf('itemsScroll')
    local top, height = (index - 1) * ROW_PITCH, widgetOf('itemsPanel'):getHeight()
    if top < scrollbar:getValue() then
        scrollbar:setValue(top)
    elseif top + ROW_PITCH > scrollbar:getValue() + height then
        scrollbar:setValue(top + ROW_PITCH - height)
    end
end

local function showRowMenu(entry, mousePos)
    local menu = g_ui.createWidget('PopupMenu')
    menu:setGameMenu(true)
    menu:addOption(tr('Show item'), function()
        selectEntry(entry)
        requestDetail()
    end)
    local cyclopedia = modules.game_cyclopedia
    if cyclopedia then
        menu:addSeparator()
        menu:addOption(tr('Cyclopedia'), function()
            cyclopedia.show('items')
            scheduleEvent(function()
                if cyclopedia.Cyclopedia and cyclopedia.Cyclopedia.ItemSearch then
                    cyclopedia.Cyclopedia.ItemSearch(entry.name, false)
                end
            end, 100)
        end)
    end
    menu:display(mousePos)
end

local function onRowRelease(row, mousePos, button)
    if not row.entry or not row:containsPoint(mousePos) then
        return false
    end
    if button == MouseRightButton then
        showRowMenu(row.entry, mousePos)
    else
        selectEntry(row.entry)
    end
    return true
end

local function onListWheel(_, _, direction)
    local scrollbar = widgetOf('itemsScroll')
    scrollbar:setValue(scrollbar:getValue() + (direction == MouseWheelUp and -ROW_PITCH or ROW_PITCH))
    return true
end

local function layoutRows()
    local panel = widgetOf('itemsPanel')
    -- one more than fits, for the rows cut at both ends
    local needed = math.max(1, math.ceil(panel:getHeight() / ROW_PITCH)) + 1
    while #rows < needed do
        local row = g_ui.createWidget('DepotSearchRow', panel)
        row:addAnchor(AnchorTop, 'parent', AnchorTop)
        row:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        row:addAnchor(AnchorRight, 'parent', AnchorRight)
        row.item = row:getChildById('item')
        row.count = row:getChildById('count')
        row.name = row:getChildById('name')
        row.onMouseRelease = onRowRelease
        row.onMouseWheel = onListWheel
        row.onDoubleClick = function(self)
            if self.entry then
                selectEntry(self.entry)
                requestDetail()
            end
            return true
        end
        table.insert(rows, row)
    end

    local scrollbar = widgetOf('itemsScroll')
    local maximum = math.max(0, #filtered * ROW_PITCH - panel:getHeight())
    -- without anything to scroll the thumb fills the track
    scrollbar.sliderSize = maximum > 0 and LIST_THUMB or nil
    scrollbar:setMaximum(maximum)
    scrollbar:setValue(scrollbar:getValue())
    renderRows()
end

local function updateList(keepPosition)
    if not window then
        return
    end

    updateFilterStates()
    filtered = {}
    if hasQuery() then
        local filters = readFilters()
        for _, entry in ipairs(catalogue) do
            if matches(entry, filters) then
                table.insert(filtered, entry)
            end
        end
    end

    local scrollbar = widgetOf('itemsScroll')
    if not keepPosition then
        scrollbar:setValue(0)
    end
    layoutRows()
end

-- the cursor of a text field only blinks when every panel above it has the focus, which the
-- side panels never take by themselves: focus the way down to it, and undo that afterwards
local function focusSearch(edit)
    local path = {}
    local widget = edit
    while widget:getParent() do
        table.insert(path, 1, widget)
        widget = widget:getParent()
    end

    focusChain = {}
    for _, child in ipairs(path) do
        local parent = child:getParent()
        local previous = parent:getFocusedChild()
        if previous ~= child then
            table.insert(focusChain, { parent = parent, child = child, previous = previous })
            parent:focusChild(child, ActiveFocusReason)
        end
    end
end

local function restoreFocus()
    for index = #focusChain, 1, -1 do
        local link = focusChain[index]
        local parent, previous = link.parent, link.previous
        -- leave it alone where a click already moved the focus somewhere else
        if not parent:isDestroyed() and parent:getFocusedChild() == link.child then
            if previous and not previous:isDestroyed() and previous:getParent() == parent then
                parent:focusChild(previous, ActiveFocusReason)
            else
                parent:focusChild(nil, ActiveFocusReason)
            end
        end
    end
    focusChain = {}
end

-- keyboard focus: the side panels do not take focus, so the keys are grabbed while the window is in use

local function activeBorderColor()
    local style = g_ui.getStyle('DepotSearchActiveBorder')
    return style and style['border-color'] or 'white'
end

local function setActive(value)
    if not window then
        active = false
        return
    end

    local edit = widgetOf('searchEdit')
    if value == active then
        return
    end
    active = value
    if value then
        window:setBorderWidth(ACTIVE_BORDER)
        window:setBorderColor(activeBorderColor())
        focusSearch(edit)
        edit:grabKeyboard()
    else
        edit:ungrabKeyboard()
        restoreFocus()
        window:setBorderWidth(0)
    end
end

-- widgets swallow their own clicks, so the mouse is watched to know where the player is
local function watchMouse()
    local pressed = g_mouse.isPressed(MouseLeftButton) or g_mouse.isPressed(MouseRightButton)
    if pressed and not mouseWasPressed and window then
        local position = g_window.getMousePosition()
        local inside = window:isVisible() and window:containsPoint(position)
        for _, id in ipairs({ 'traderCombo', 'classCombo', 'tierCombo' }) do
            local menu = rootWidget:getChildById(id .. 'PopupMenu')
            inside = inside or (menu ~= nil and menu:containsPoint(position))
        end
        -- the detail has nothing to type in, and a minimized window shows no field
        setActive(inside and not window:isOn() and widgetOf('searchPanel'):isVisible())
    end
    mouseWasPressed = pressed
end

-- the server only resends the item being shown, never the list: ask again after things move

local scheduleRefresh

local function refresh()
    refreshEvent = nil
    if not window then
        return
    end
    -- too close to another request: try again later instead of being refused
    if g_clock.millis() - lastRequest < REFRESH_DELAY - 100 then
        scheduleRefresh()
        return
    end
    if detailWanted and selected then
        sendDetailRequest()
    else
        openSearch()
    end
end

-- several changes in a row give a single request
scheduleRefresh = function()
    if window and not refreshEvent then
        refreshEvent = scheduleEvent(refresh, REFRESH_DELAY)
    end
end

-- detail of one item: where it is and how to get it back

setDetailVisible = function(visible)
    if visible then
        setActive(false)
    end
    widgetOf('searchPanel'):setVisible(not visible)
    widgetOf('bottomPanel'):setVisible(not visible)
    widgetOf('detailPanel'):setVisible(visible)
    widgetOf('backButton'):setVisible(visible and not window:isOn())
    -- the frame of the result takes the corner of the resize mark
    widgetOf('miniborder'):setVisible(not visible and not window:isOn())
end

local function showSlotMenu(item, mousePos)
    local menu = g_ui.createWidget('PopupMenu')
    menu:setGameMenu(true)
    menu:addOption(tr('Look'), function()
        g_game.look(item)
    end)
    menu:addOption(tr('Open item\'s container'), function()
        g_game.openDepotSearchParent(item:getPosition())
    end)
    menu:display(mousePos)
end

-- the number under each tab counts stacks, not units
local function stacksIn(tab)
    if tab == 'depot' then
        return #detail.depotItems
    elseif tab == 'inbox' then
        return #detail.inboxItems
    end
    return #detail.stashItems
end

local function retrieveFromStash(itemId, amount)
    modules.game_interface.openCountWindow({
        -- "Retrieve Items" (SelectObjectAmountDialog.qml, client.en.qm selectamount_retrieve_caption)
        mode = 'retrieve',
        height = 143,
        itemId = itemId,
        count = amount,
        onAccept = function(value)
            g_game.stashWithdraw(itemId, value, 1)
        end
    })
end

-- rows of four
local function placeSlot(slot, index)
    local column = (index - 1) % 4
    local row = math.floor((index - 1) / 4)
    slot:addAnchor(AnchorTop, 'parent', AnchorTop)
    slot:addAnchor(AnchorLeft, 'parent', AnchorLeft)
    slot:setMarginTop(row * SLOT_PITCH)
    slot:setMarginLeft(column * SLOT_PITCH)
end

local function addItemSlot(panel, item, index, position)
    -- the server finds these by container 0x20 (depot) or 0x21 (inbox) and index
    item:setPosition({ x = 0xFFFF, y = position, z = index - 1 })
    local slot = g_ui.createWidget('DepotSearchSlot', panel)
    placeSlot(slot, index)
    slot:setItem(item)
    setItemFrame(slot, item:getTier())
    -- they can be dragged out, nothing can be dropped on them
    slot.canAcceptDrop = function() return false end
    slot.onDrop = function() return false end
    slot.onMouseRelease = function(self, mousePos, button)
        if button == MouseRightButton and self:containsPoint(mousePos) then
            showSlotMenu(item, mousePos)
            return true
        end
        return UIItem.onMouseRelease(self, mousePos, button)
    end
end

local function renderTab()
    local panel = widgetOf('detailItems')
    panel:destroyChildren()
    for _, tab in ipairs(TABS) do
        widgetOf(tab.id .. 'Tab'):setOn(tab.id == currentTab)
    end
    local retrieve = widgetOf('detailRetrieve')
    -- DepotSearchWidget.qml: containers stay where they are, and the disabled button says so
    local container = selected.entry.thingType:isContainer() and currentTab ~= 'stash'
    retrieve:setEnabled(currentTab ~= nil and not container)
    retrieve:setTooltip(container and tr('Containers cannot be retrieved') or nil)
    if not currentTab then
        return
    end

    local itemId, tier = selected.entry.id, selected.tier
    if currentTab == 'stash' then
        for index, stashItem in ipairs(detail.stashItems) do
            local slot = g_ui.createWidget('DepotSearchStashSlot', panel)
            placeSlot(slot, index)
            slot:setItemId(stashItem[1])
            setItemFrame(slot, tier)
            slot:getChildById('count'):setText(tostring(stashItem[2]))
        end
        -- the list of the protocol has one entry for an item, the one being shown
        local first = detail.stashItems[1]
        retrieve.onClick = function()
            retrieveFromStash(first[1], first[2])
        end
        return
    end

    local fromDepot = currentTab == 'depot'
    local items = fromDepot and detail.depotItems or detail.inboxItems
    for index, item in ipairs(items) do
        addItemSlot(panel, item, index, fromDepot and DEPOT_POSITION or INBOX_POSITION)
    end
    retrieve.onClick = function()
        lastRequest = g_clock.millis()
        g_game.retrieveDepotSearchItem(itemId, tier, fromDepot)
    end
end

local function showDetail()
    widgetOf('itemName'):setText(selected.entry.name)

    -- stay on the tab that was open, unless it got empty
    if currentTab and stacksIn(currentTab) == 0 then
        currentTab = nil
    end
    for _, tab in ipairs(TABS) do
        local stacks = stacksIn(tab.id)
        local button = widgetOf(tab.id .. 'Tab')
        button:setEnabled(stacks > 0)
        button:getChildById('disabledPattern'):setVisible(stacks == 0)
        local count = widgetOf(tab.id .. 'Count')
        count:setText(tostring(stacks))
        if stacks == 1 then
            count:setTooltip(tr('This item exists either 1 time or there is 1 stack of it in your %s.', tr(tab.id)))
        else
            local amount = comma_value(stacks)
            count:setTooltip(tr('This item exists either %s times or there are %s stacks of it in your %s.', amount,
                amount, tr(tab.id)))
        end
        currentTab = currentTab or (stacks > 0 and tab.id) or nil
    end

    renderTab()
    setDetailVisible(true)
end

local function setupTabs()
    for _, tab in ipairs(TABS) do
        local button = widgetOf(tab.id .. 'Tab')
        local icon = button:getChildById('icon')
        icon:setImageSource('/images/game/depot/' .. tab.icon)
        icon:resize(tab.size.width, tab.size.height)
        button:setTooltip(tr('Show items stored in your %s', tr(tab.id)))
        button.onClick = function()
            currentTab = tab.id
            renderTab()
        end
    end
end

local function clearCategory()
    category = nil
    for _, label in ipairs(widgetOf('categoryList'):getChildren()) do
        label:setChecked(false)
    end
end

local function resetFilters()
    clearCategory()
    widgetOf('categoryScroll'):setValue(0)
    for _, id in ipairs({ 'traderCombo', 'classCombo', 'tierCombo' }) do
        widgetOf(id):setCurrentIndex(1, true)
    end
    for _, id in ipairs({ 'levelButton', 'vocationButton', 'oneHandButton', 'twoHandButton' }) do
        widgetOf(id):setOn(false)
    end
    widgetOf('lockerOnly'):setChecked(false)
    widgetOf('searchEdit'):clearText()
    selected = nil
    detail = nil
    detailWanted = false
    setDetailVisible(false)
    updateSelectedSlot()
    updateList()
end

-- window

local function destroyWindow()
    removeEvent(searchEvent)
    searchEvent = nil
    removeEvent(watchEvent)
    watchEvent = nil
    removeEvent(refreshEvent)
    refreshEvent = nil
    detailWanted = false
    setActive(false)
    if window then
        local widget = window
        window = nil
        widget:destroy()
    end
    init_state()
end

local function onFilterChanged()
    if not window then
        return
    end
    if widgetOf('detailPanel'):isVisible() then
        detailWanted = false
        setDetailVisible(false)
    end
    -- a new list starts without an item (triggerItemListUpdate of MarketCategorySelection.qml)
    selected = nil
    updateSelectedSlot()
    updateList()
end

local function setupCategories()
    local list = widgetOf('categoryList')
    local options = { { id = ALL_CATEGORIES, name = 'All' } }
    for id = MarketCategory.First, MarketCategory.Last do
        if id ~= MarketCategory.PremiumScrolls and id ~= MarketCategory.TibiaCoins then
            table.insert(options, { id = id, name = getMarketCategoryName(id) })
        end
    end
    table.insert(options, { id = ALL_WEAPONS, name = 'Weapons: All' })

    for _, option in ipairs(options) do
        local label = g_ui.createWidget('DepotSearchCategory', list)
        label:setText(tr(option.name))
        -- row colours and the chosen one come from DepotSearchCategory < TibiaListRow ($alternate, $checked)
        label.onClick = function(self)
            clearCategory()
            category = option.id
            self:setChecked(true)
            -- the category and the text take the place of each other
            widgetOf('searchEdit'):clearText()
            removeEvent(searchEvent)
            searchEvent = nil
            onFilterChanged()
        end
    end
end

local function setupFilters()
    local traderCombo = widgetOf('traderCombo')
    traderCombo:addOption(tr(ALL_TRADERS), ALL_TRADERS)
    local traders, seen = {}, {}
    for _, entry in ipairs(catalogue) do
        for trader in pairs(entry.traders) do
            if not seen[trader] then
                seen[trader] = true
                table.insert(traders, trader)
            end
        end
    end
    table.sort(traders)
    for _, trader in ipairs(traders) do
        traderCombo:addOption(trader, trader)
    end

    local classCombo = widgetOf('classCombo')
    for _, text in ipairs({ 'All', 'None', 'Class 1', 'Class 2', 'Class 3', 'Class 4' }) do
        classCombo:addOption(tr(text))
    end
    local tierCombo = widgetOf('tierCombo')
    for tier = 0, 10 do
        tierCombo:addOption(tr('Tier %d', tier))
    end

    for _, combo in ipairs({ traderCombo, classCombo, tierCombo }) do
        combo.onOptionChange = onFilterChanged
    end

    for _, id in ipairs({ 'levelButton', 'vocationButton' }) do
        widgetOf(id).onClick = function(self)
            self:setOn(not self:isOn())
            onFilterChanged()
        end
    end
    local oneHand, twoHand = widgetOf('oneHandButton'), widgetOf('twoHandButton')
    oneHand.onClick = function(self)
        self:setOn(not self:isOn())
        twoHand:setOn(false)
        onFilterChanged()
    end
    twoHand.onClick = function(self)
        self:setOn(not self:isOn())
        oneHand:setOn(false)
        onFilterChanged()
    end

    widgetOf('lockerOnly').onCheckChange = onFilterChanged
    widgetOf('searchEdit').onTextChange = function(_, text)
        if text ~= '' and category then
            clearCategory()
        end
        removeEvent(searchEvent)
        searchEvent = scheduleEvent(function()
            searchEvent = nil
            onFilterChanged()
        end, SEARCH_DELAY)
    end
end

local function createWindow()
    window = g_ui.createWidget('DepotSearchWindow')
    window:setTranslatedCaption('Search Locker')

    for _, id in ipairs({ 'toggleFilterButton', 'contextMenuButton', 'newWindowButton', 'lockButton' }) do
        local button = window:recursiveGetChildById(id)
        if button then
            button:setVisible(false)
        end
    end
    window.onMaximize = function()
        local detailOpen = widgetOf('detailPanel'):isExplicitlyVisible()
        widgetOf('backButton'):setVisible(detailOpen)
        widgetOf('miniborder'):setVisible(not detailOpen)
    end
    window.onMinimize = function()
        setActive(false)
        widgetOf('backButton'):setVisible(false)
    end
    -- closing it (the X button) ends the search on the server as well
    window.onClose = function()
        setActive(false)
        g_game.closeDepotSearch()
        scheduleEvent(destroyWindow, 0)
    end

    -- destroyed from outside (its panel was cleared): drop timers, keyboard and references
    window.onDestroy = function(self)
        if window == self then
            window = nil
            removeEvent(watchEvent)
            removeEvent(searchEvent)
            removeEvent(refreshEvent)
            watchEvent, searchEvent, refreshEvent = nil, nil, nil
            -- the engine already gave the keyboard back when the field was destroyed
            active = false
            restoreFocus()
            init_state()
        end
    end

    setupCategories()
    setupFilters()
    setupTabs()

    widgetOf('backButton').onClick = function()
        currentTab = nil
        detailWanted = false
        scheduleRefresh()
        setDetailVisible(false)
        updateList(true)
        updateSelectedSlot()
    end
    widgetOf('searchEdit').onKeyPress = function(_, keyCode)
        -- the list waits a moment for the typing to end: these keys need it now
        if searchEvent and (keyCode == KeyEnter or keyCode == KeyUp or keyCode == KeyDown) then
            removeEvent(searchEvent)
            searchEvent = nil
            onFilterChanged()
        end
        if keyCode == KeyEscape then
            -- give the keyboard back to the game
            setActive(false)
        elseif keyCode == KeyEnter then
            requestDetail()
        elseif keyCode == KeyUp then
            moveSelection(-1)
        elseif keyCode == KeyDown then
            moveSelection(1)
        elseif keyCode ~= KeyTab then
            return false
        end
        return true
    end
    mouseWasPressed = true
    watchEvent = cycleEvent(watchMouse, WATCH_DELAY)

    widgetOf('itemsPanel').onMouseWheel = onListWheel
    widgetOf('itemsPanel').onGeometryChange = function()
        addEvent(function()
            if window then
                layoutRows()
            end
        end)
    end
    -- a new scrollbar accepts negative values until its range is given
    local itemsScroll = widgetOf('itemsScroll')
    itemsScroll:setMinimum(0)
    itemsScroll:setMaximum(0)
    itemsScroll.onValueChange = renderRows

    widgetOf('refreshButton').onClick = openSearch
    widgetOf('showButton').onClick = requestDetail

    local panel = modules.game_interface.findContentPanelAvailable(window, WINDOW_HEIGHT)
    panel:addChild(window)

    local resizeBorder = window:getChildById('bottomResizeBorder')
    resizeBorder:setMinimum(WINDOW_MIN_HEIGHT)
    resizeBorder:setMaximum(WINDOW_MAX_HEIGHT)

    window:setup()
    window:setHeight(WINDOW_HEIGHT)
    -- the title bar buttons sit one pixel further in than in the other mini windows
    window:getChildById('closeButton'):setMarginRight(4)
    window:open()
end

-- server

local function onDepotSearchItems(items)
    counts = {}
    for _, item in ipairs(items) do
        local id, tier, count = item[1], item[2], item[3]
        counts[id] = counts[id] or {}
        counts[id][tier] = count
    end

    buildCatalogue()
    if not window then
        createWindow()
        resetFilters()
    else
        updateList(true)
        updateSelectedSlot()
    end
end

local function onDepotSearchDetail(itemId, tier, depotCount, depotItems, inboxCount, inboxItems, stashItems)
    if not window then
        return
    end

    local stashCount = 0
    for _, stashItem in ipairs(stashItems) do
        stashCount = stashCount + stashItem[2]
    end
    counts[itemId] = counts[itemId] or {}
    counts[itemId][tier] = depotCount + inboxCount + stashCount

    -- the server may also send it by itself after the player left the result
    if detailWanted and selected and selected.entry.id == itemId and selected.tier == tier then
        detail = {
            depotCount = depotCount,
            depotItems = depotItems,
            inboxCount = inboxCount,
            inboxItems = inboxItems,
            stashItems = stashItems
        }
        showDetail()
    end
    renderRows()
    updateSelectedSlot()
end

local function onDepotSearchClose()
    destroyWindow()
end

local function onGameEnd()
    destroyWindow()
    catalogue, catalogueById = nil, nil
end

function toggle()
    if window then
        window:close()
    else
        openSearch()
    end
end

local function onPlayerChange()
    scheduleRefresh()
end

local playerEvents = { onFreeCapacityChange = onPlayerChange, onInventoryChange = onPlayerChange }
local containerEvents = { onAddItem = onPlayerChange, onRemoveItem = onPlayerChange, onUpdateItem = onPlayerChange }

function init()
    g_ui.importStyle('depotsearch')
    connect(LocalPlayer, playerEvents)
    connect(Container, containerEvents)
    connect(g_game, {
        onDepotSearchItems = onDepotSearchItems,
        onDepotSearchDetail = onDepotSearchDetail,
        onDepotSearchClose = onDepotSearchClose,
        onGameEnd = onGameEnd
    })
end

function terminate()
    disconnect(LocalPlayer, playerEvents)
    disconnect(Container, containerEvents)
    disconnect(g_game, {
        onDepotSearchItems = onDepotSearchItems,
        onDepotSearchDetail = onDepotSearchDetail,
        onDepotSearchClose = onDepotSearchClose,
        onGameEnd = onGameEnd
    })
    onGameEnd()
end

local IMBUEMENTTRACKER_SLOTS = {
    INVENTORYSLOT_HEAD = 1,
    INVENTORYSLOT_BACKPACK = 3,
    INVENTORYSLOT_ARMOR = 4,
    INVENTORYSLOT_RIGHT = 5,
    INVENTORYSLOT_LEFT = 6,
    INVENTORYSLOT_FEET = 8
}

local IMBUEMENTTRACKER_FILTERS = {
    ["showLessThan1h"] = true,
    ["showBetween1hAnd3h"] = true,
    ["showMoreThan3h"] = true,
    ["showNoImbuements"] = true
}

imbuementTrackerButton = nil
imbuementTrackerMenuButton = nil

function loadFilters()
    local settings = g_settings.getNode("ImbuementTracker")
    if not settings or not settings['filters'] then
        return IMBUEMENTTRACKER_FILTERS
    end
    return settings['filters']
end

function saveFilters()
    g_settings.mergeNode('ImbuementTracker', { ['filters'] = loadFilters() })
end

function getFilter(filter)
    return loadFilters()[filter] or false
end

function setFilter(filter)
    local filters = loadFilters()
    local value = filters[filter]
    if value == nil then
        return false
    end
    
    filters[filter] = not value
    g_settings.mergeNode('ImbuementTracker', { ['filters'] = filters })    
    g_game.imbuementDurations(imbuementTrackerButton:isOn())
end

local FILTER_OPTIONS = {
    { 'showLessThan1h', 'Show imbuements that last less than 1h' },
    { 'showBetween1hAnd3h', 'Show imbuements that last between 1h and 3h' },
    { 'showMoreThan3h', 'Show imbuements that last more than 3h' },
    { 'showNoImbuements', 'Show items with no active imbuement' }
}

local function showFilterMenu(mousePos)
    local menu = g_ui.createWidget('PopupMenu')
    menu:setGameMenu(true)
    for _, option in ipairs(FILTER_OPTIONS) do
        local id = option[1]
        menu:addCheckBox(tr(option[2]), getFilter(id), function()
            setFilter(id)
            menu:destroy()
        end)
    end
    menu:display(mousePos)
end

function initialize()
    g_ui.importStyle('imbuementtracker')
    connect(g_game, {
        onGameStart = onGameStart,
        onGameEnd = onGameEnd,
        onUpdateImbuementTracker = onUpdateImbuementTracker
    })
    
    imbuementTracker = g_ui.createWidget('ImbuementTracker', modules.game_interface.getRightPanel())
    
    -- Set minimum height for imbuement tracker window
    imbuementTracker:setContentMinimumHeight(80)

    -- header (ImbuementTrackerWidget.qml): menu, minimize, close (header-buttons in imbuementtracker.otui)
    local contextMenuButton = imbuementTracker:getChildById('contextMenuButton')
    contextMenuButton:setTooltip(tr('Click here to configure the Imbuement Tracker.'))
    contextMenuButton.onClick = function(_, mousePos)
        showFilterMenu(mousePos)
        return true
    end

    imbuementTracker:setup()
    imbuementTracker:hide()

    -- module reloaded in game (language change): onGameStart does not fire again
    if g_game.isOnline() then
        onGameStart()
    end
end

function onMiniWindowOpen()
    if imbuementTrackerButton then
        imbuementTrackerButton:setOn(true)
    end
end

function onMiniWindowClose()
    local wasOn = imbuementTrackerButton ~= nil and imbuementTrackerButton:isOn()
    if imbuementTrackerButton then
        imbuementTrackerButton:setOn(false)
    end
    -- closed by the X: stop the tracking on the server too (0x60 with bool false, 15.40 client.exe);
    -- toggle() turns the button off first and sends it by itself
    if wasOn and g_game.isOnline() then
        g_game.imbuementDurations(false)
    end
end

-- defined below, with the countdown
local stopCountdown

function terminate()
    stopCountdown()
    disconnect(g_game, {
        onGameStart = onGameStart,
        onGameEnd = onGameEnd,
        onUpdateImbuementTracker = onUpdateImbuementTracker
    })

    if imbuementTrackerButton then
        imbuementTrackerButton:destroy()
        imbuementTrackerButton = nil
    end
    imbuementTracker:destroy()
end

function toggle()
    if imbuementTrackerButton:isOn() then
        imbuementTrackerButton:setOn(false)
        imbuementTracker:close()
    else
        if not imbuementTracker:getParent() then
            local panel = modules.game_interface.findContentPanelAvailable(imbuementTracker, imbuementTracker:getMinimumHeight())
            if not panel then
                return
            end

            panel:addChild(imbuementTracker)
        end
        imbuementTracker:open()
        imbuementTrackerButton:setOn(true)
        -- updateHeight()
    end
    g_game.imbuementDurations(imbuementTrackerButton:isOn())
end

-- order of the list: head, armor, both hands, feet and the backpack last
local SLOT_ORDER = { [1] = 1, [4] = 2, [5] = 3, [6] = 4, [8] = 5, [3] = 6 }

local function getTrackedItems(items)
    local trackedItems = {}
    for _, item in ipairs(items) do
        if table.contains(IMBUEMENTTRACKER_SLOTS, item['slot']) then
            trackedItems[#trackedItems + 1] = item
        end
    end
    table.sort(trackedItems, function(a, b) return SLOT_ORDER[a['slot']] < SLOT_ORDER[b['slot']] end)
    return trackedItems
end

local function itemTitle(item)
    local thing = item and g_things.getThingType(item:getId(), ThingCategoryItem)
    local name = thing and thing:getName() or ''
    return (name:gsub("(%a)([%w']*)", function(first, rest) return first:upper() .. rest end))
end

-- ImbuementTrackerWidget.qml onObjectClicked: a click acts on the item of that inventory slot, as in the inventory
local function onTrackedItemMouseRelease(slot, mousePos, mouseButton)
    local player = g_game.getLocalPlayer()
    local item = player and player:getInventoryItem(slot)
    if not item then
        return false
    end
    local otherButton = mouseButton == MouseLeftButton and MouseRightButton or MouseLeftButton
    if modules.client_options.getOption('classicControl') and g_mouse.isPressed(otherButton) then
        g_game.look(item)
        return true
    end
    return modules.game_interface.processMouseAction(mousePos, mouseButton, nil, item, item, nil, nil) == true
end

local function addTrackedItem(item)
    local trackedItem = g_ui.createWidget('InventoryItem')
    trackedItem.item:setItem(item['item'])
    ItemsDatabase.setTier(trackedItem.item, trackedItem.item:getItem())
    trackedItem.item:setVirtual(true)
    trackedItem.item:setTooltip(itemTitle(item['item']))
    trackedItem.item.onMouseRelease = function(widget, mousePos, mouseButton)
        return widget:containsPoint(mousePos) and onTrackedItemMouseRelease(item['slot'], mousePos, mouseButton)
    end
    local maxDuration = 0
    
    -- Slots imbuidos chegam como slots[id + 1] so para os ocupados: a tabela pode ter buracos
    -- (slot 0 vazio e 1 ocupado), entao pairs, nunca ipairs ou #.
    local activeSlots = {}
    for _, imbuementSlot in pairs(item['slots'] or {}) do
        activeSlots[imbuementSlot['id']] = imbuementSlot
    end
    
    -- ImbuementTrackerWidget.qml: always 3 cells; those past the item's slot count keep their place, unseen
    local totalSlots = item['totalSlots'] or 0
    for slotIndex = 0, 2 do
        local imbuementSlot = activeSlots[slotIndex]
        local cell = g_ui.createWidget('TibiaImbuementInfoCell', trackedItem.imbuementSlots)
        cell:setMarginLeft(3)
        if imbuementSlot then
            cell:setId('slot' .. slotIndex)
            cell:setImbuement(imbuementSlot['iconId'], imbuementSlot['name'], imbuementSlot['duration'])
            imbuementSlot['cell'] = cell
            if imbuementSlot['duration'] > maxDuration then
                maxDuration = imbuementSlot['duration']
            end
        elseif slotIndex < totalSlots then
            cell:setId('inactiveSlot' .. slotIndex)
            cell:setEmpty()
        else
            cell:setId('reservedSlot' .. slotIndex)
            cell:setReserved()
        end
    end

    return trackedItem, maxDuration
end

local COUNTDOWN_INTERVAL = 1000
local countdownEvent = nil
local lastItems = nil -- items of the last 0x5D, with the durations counted down here
local lastTick = 0

function stopCountdown()
    removeEvent(countdownEvent)
    countdownEvent = nil
    lastItems = nil
end

-- 0x5D carries, for each imbuement, the seconds left and whether it is running now. Between two packets the running
-- ones are counted here; the next packet always replaces the values.
local function countDown()
    local elapsed = math.floor((g_clock.millis() - lastTick) / 1000)
    if not lastItems or elapsed < 1 then
        return
    end
    lastTick = lastTick + elapsed * 1000
    local changed = false
    for _, item in ipairs(lastItems) do
        for _, slot in pairs(item['slots'] or {}) do
            if slot['state'] and slot['duration'] > 0 then
                local before = UIImbuementInfoCell.colorFor(slot['duration'])
                slot['duration'] = math.max(0, slot['duration'] - elapsed)
                changed = changed or slot['duration'] == 0 or before ~= UIImbuementInfoCell.colorFor(slot['duration'])
                local cell = slot['cell']
                if cell and not cell:isDestroyed() then
                    cell:setImbuement(slot['iconId'], slot['name'], slot['duration'])
                end
            end
        end
    end
    -- the texts change in place; the list is only built again when an item can enter or leave a filter
    if changed then
        showItems(lastItems)
    end
end

function onUpdateImbuementTracker(items)
    lastItems = items
    lastTick = g_clock.millis()
    if not countdownEvent then
        countdownEvent = cycleEvent(countDown, COUNTDOWN_INTERVAL)
    end
    showItems(items)
end

function showItems(items)
    imbuementTracker.contentsPanel:destroyChildren()
    for _, item in ipairs(getTrackedItems(items)) do
        local trackedItem, duration = addTrackedItem(item)
        local show = true
        local hasActiveImbuements = next(item['slots'] or {}) ~= nil and duration > 0
        local hasSlots = (item['totalSlots'] or 0) > 0
        
        -- Show items based on filters
        if not hasActiveImbuements and hasSlots and not getFilter('showNoImbuements') then
            -- Item has slots but no active imbuements, check showNoImbuements filter
            show = false
        elseif not hasActiveImbuements and not hasSlots then
            -- Item has no slots at all, don't show it
            show = false
        elseif duration > 0 and duration < 3600 and not getFilter('showLessThan1h') then
            show = false
        elseif duration >= 3600 and duration < 10800 and not getFilter('showBetween1hAnd3h') then
            show = false
        elseif duration >= 10800 and not getFilter('showMoreThan3h') then
            show = false
        end
        if show then imbuementTracker.contentsPanel:addChild(trackedItem) end
    end
end

function onGameStart()
    imbuementTrackerButton = modules.game_mainpanel.addToggleButton('imbuementTrackerButton', tr('Imbuement Tracker'), '/images/options/button_imbuementtracker', toggle)
    loadFilters()
    imbuementTracker:setupOnStart()
    imbuementTrackerButton:setOn(imbuementTracker:isExplicitlyVisible())
    -- the server only sends the durations while the window is open
    g_game.imbuementDurations(imbuementTrackerButton:isOn())
end

function onGameEnd()
    stopCountdown()
    imbuementTracker.contentsPanel:destroyChildren()
    saveFilters()
end


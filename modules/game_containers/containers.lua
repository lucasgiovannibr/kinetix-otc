containerSettings = nil

local TITLE_COLOR = '#909090'
local MANUAL_SORT_COLOR = '#c28400' -- measured on the original

-- the server only marks them while the depot search is available, the names do not change
local function isDepotContainer(container)
    if container:hasDepotSearch() then
        return true
    end
    local name = container:getName():lower()
    return name == 'locker' or name == 'depot chest' or name == 'your inbox' or name:find('^depot box ') ~= nil
end

local function updateTitleColor(container)
    local title = container.window and container.window:getChildById('miniwindowTitle')
    if not title then
        return
    end
    -- only the containers that have the sorting menu
    local manual = not isDepotContainer(container) and containerSettings and containerSettings['useManualSortMode'] == 1
    title:setColor(manual and MANUAL_SORT_COLOR or TITLE_COLOR)
end

function updateTitleColors()
    for _, container in pairs(g_game.getContainers()) do
        updateTitleColor(container)
    end
end

local sortConfirm
local menuContainerId -- container whose title bar the menu was opened from

local function closeSortConfirm()
    if sortConfirm and not sortConfirm:isDestroyed() then
        sortConfirm:destroy()
    end
    sortConfirm = nil
end

local lockedEvent
local rejecting -- the locked window something is being dragged over

-- containers like the inbox only give items out: show that, as the official client does
local function showRejection(containerWindow)
    if rejecting == containerWindow then
        return
    end
    local nativeCursor = modules.client_options and modules.client_options.getOption('nativeCursor')
    if rejecting and not rejecting:isDestroyed() then
        rejecting:getChildById('lockedFrame'):setVisible(false)
    end
    if rejecting and not nativeCursor then
        g_mouse.popCursor('target-reject')
    end
    rejecting = containerWindow
    if containerWindow then
        local frame = containerWindow:getChildById('lockedFrame')
        frame:setVisible(true)
        frame:raise()
        if not nativeCursor then
            g_mouse.pushCursor('target-reject')
        end
    end
end

local function updateLockedFeedback()
    local dragging = g_ui.getDraggingWidget()
    local target
    if dragging and dragging.currentDragThing then
        local position = g_window.getMousePosition()
        for _, container in pairs(g_game.getContainers()) do
            local window = container.window
            if window and not container:isUnlocked() and window:isVisible() and not window:isOn() then
                local panel = container.itemsPanel
                local top = panel:getY()
                local over = position.x >= window:getX() and position.x < window:getX() + window:getWidth() and
                    position.y >= top and position.y < top + panel:getHeight()
                -- not over the slot the drag started from
                if over and not dragging:containsPoint(position) then
                    target = window
                    break
                end
            end
        end
    end
    showRejection(target)
end

function init()
    g_ui.importStyle('container')

    -- Initialize container settings
    containerSettings = g_settings.getNode('containers')
    if not containerSettings then
        containerSettings = {}
        -- Set useManualSortMode as default
        containerSettings['useManualSortMode'] = 1
        -- Set default sorting mode to none
        -- Initialize sorting options
        containerSettings['sortContainersFirst'] = 0
        containerSettings['sortNestedContainers'] = 0
        g_settings.setNode('containers', containerSettings)
    end

    -- Ensure all required settings exist
    if containerSettings['sortNestedContainers'] == nil then
        containerSettings['sortNestedContainers'] = 0
    end
    if containerSettings['sortContainersFirst'] == nil then
        containerSettings['sortContainersFirst'] = 0
    end

    connect(Container, {
        onOpen = onContainerOpen,
        onClose = onContainerClose,
        onSizeChange = onContainerChangeSize,
        onUpdateItem = onContainerUpdateItem
    })
    connect(Game, {
        onGameEnd = clean()
    })

    lockedEvent = cycleEvent(updateLockedFeedback, 30)
    connect(g_game, { onGameEnd = closeSortConfirm })
    initSorting()
    reloadContainers()
end

function terminate()
    removeEvent(lockedEvent)
    lockedEvent = nil
    disconnect(g_game, { onGameEnd = closeSortConfirm })
    terminateSorting()
    closeSortConfirm()
    showRejection(nil)
    disconnect(Container, {
        onOpen = onContainerOpen,
        onClose = onContainerClose,
        onSizeChange = onContainerChangeSize,
        onUpdateItem = onContainerUpdateItem
    })
    disconnect(Game, {
        onGameEnd = clean()
    })
end

function reloadContainers()
    clean()
    for _, container in pairs(g_game.getContainers()) do
        onContainerOpen(container)
    end
end

function clean()
    stopSorting()
    for containerid, container in pairs(g_game.getContainers()) do
        destroy(container)
    end
end

function destroy(container)
    if container.window then
        container.window:destroy()
        container.window = nil
        container.itemsPanel = nil
    end
end

function showContainersContextMenu(widget, mousePos, mouseButton)
    local window = widget
    while window and not window:getId():match('^container%d+$') do
        window = window:getParent()
    end
    menuContainerId = window and tonumber(window:getId():match('%d+'))

    local menu = g_ui.createWidget('ContainersSubMenu')
    if not menu then
        return false
    end
    menu:setGameMenu(true)
    for _, choice in ipairs(menu:getChildren()) do
        local choiceId = choice:getId()
        if choiceId and choiceId ~= 'HorizontalSeparator' then
            local widgetClass = choice:getClassName()
            local isSortingAction = choiceId:find('sortAsc') or choiceId:find('sortDesc')
            local isActionButton = isSortingAction or choiceId == 'moveToObtainContainers'
            choice:setEnabled(true)
            choice:setColor('#f7f7f7')
            if isActionButton then
                choice.onClick = function()
                    onContainersMenuAction(choiceId)
                    menu:destroy()
                end
                choice.onMouseRelease = function(widget, mousePos, mouseButton)
                    if mouseButton == MouseLeftButton then
                        onContainersMenuAction(choiceId)
                        menu:destroy()
                        return true
                    end
                    return false
                end
            else
                choice:setChecked(getContainerOptionState(choiceId))
                choice.onCheckChange = function()
                    onContainersMenuAction(choiceId)
                    menu:destroy()
                end
            end
        end
    end
    local buttonPos = widget:getPosition()
    local buttonSize = widget:getSize()
    local menuWidth = menu:getWidth()
    local buttonCenterX = buttonPos.x + buttonSize.width / 2
    local buttonCenterY = buttonPos.y + buttonSize.height / 2
    local menuX = buttonCenterX - menuWidth
    local menuY = buttonCenterY
    menu:display({x = menuX, y = menuY})
    return true
end

function getContainerOptionState(optionId)
    -- Return the current state of container options
    -- These are stored in settings similar to skills module
    if not containerSettings then
        return false
    end

    if optionId == 'sortContainersFirst' then
        return containerSettings['sortContainersFirst'] == 1
    elseif optionId == 'sortNestedContainers' then
        return containerSettings['sortNestedContainers'] == 1
    elseif optionId == 'useManualSortMode' then
        return containerSettings['useManualSortMode'] == 1
    elseif optionId == 'moveNestedContainers' then
        return containerSettings['moveNestedContainers'] == 1
    end
    return false
end

local function applySort(actionId)
    local container = menuContainerId and g_game.getContainer(menuContainerId)
    if not container then
        return
    end

    -- choosing a sorting turns the manual mode off
    if containerSettings['useManualSortMode'] == 1 then
        containerSettings['useManualSortMode'] = 0
        g_settings.setNode('containers', containerSettings)
        updateTitleColors()
    end

    -- "sortAscByName" gives "Name" and ascending
    local order, criterion = actionId:match('^sort(%a-)By(%a+)$')
    startSorting(container, criterion, order == 'Desc', containerSettings['sortContainersFirst'] == 1,
        containerSettings['sortNestedContainers'] == 1)
end

local function confirmNestedSort(onAccept)
    closeSortConfirm()
    local window = g_ui.createWidget('SortNestedConfirmWindow', rootWidget)
    sortConfirm = window

    local function accept()
        if window:recursiveGetChildById('dontShowAgain'):isChecked() then
            containerSettings['hideNestedSortWarning'] = 1
            g_settings.setNode('containers', containerSettings)
        end
        closeSortConfirm()
        onAccept()
    end
    window:getChildById('yesButton').onClick = accept
    window:getChildById('noButton').onClick = closeSortConfirm
    window.onEnter = accept
    window.onEscape = closeSortConfirm

    modules.game_interface.blockInterfaceBehind(window)
end

function onContainersMenuAction(actionId)
    local isToggleOption = actionId == 'sortContainersFirst' or actionId == 'sortNestedContainers' or
                          actionId == 'useManualSortMode' or actionId == 'moveNestedContainers'
    local isActionButton = actionId == 'moveToObtainContainers' or actionId:find('sortAsc') or actionId:find('sortDesc')
    if isActionButton then
        -- Handle action buttons (non-toggle actions)
        if actionId == 'moveToObtainContainers' then
            -- TODO: Need to create function to use quickloot sorting.
            return
        elseif actionId:find('sortAsc') or actionId:find('sortDesc') then
            if containerSettings['sortNestedContainers'] == 1 and containerSettings['hideNestedSortWarning'] ~= 1 then
                confirmNestedSort(function()
                    applySort(actionId)
                end)
            else
                applySort(actionId)
            end
            return
        end
    end

    if isToggleOption then
        -- Toggle options
        local newState = not getContainerOptionState(actionId)

        -- the sorting options count from the next sorting on; 'moveNestedContainers' is only
        -- remembered, nothing acts on it yet

        -- Save the new state to settings
        containerSettings[actionId] = newState and 1 or 0
        g_settings.setNode('containers', containerSettings)
        updateTitleColors()
    end
end

function refreshContainerItems(container)
    for slot = 0, container:getCapacity() - 1 do
        local itemWidget = container.itemsPanel:getChildById('item' .. slot)
        itemWidget:setItem(container:getItem(slot))
        ItemsDatabase.setRarityItem(itemWidget, container:getItem(slot))
        ItemsDatabase.setTier(itemWidget, container:getItem(slot))
        itemWidget:setShowDuration(g_game.getFeature(GameThingClock) and modules.client_options.getOption('showExpiryInContainers'))
        itemWidget:setShowCharges(g_game.getFeature(GameThingCounter) and modules.client_options.getOption('showExpiryInContainers'))
    end

    if container:hasPages() then
        refreshContainerPages(container)
    end
end

function toggleContainerPages(containerWindow, pages)
    local scrollbar = containerWindow:getChildById('miniwindowScrollBar')
    local pagePanel = containerWindow:getChildById('pagePanel')
    local separator = containerWindow:getChildById('separator')
    local contentsPanel = containerWindow:getChildById('contentsPanel')
    local upButton = containerWindow:getChildById('upButton')
    local contextMenuButton = containerWindow:recursiveGetChildById('contextMenuButton')
    local lockButton = containerWindow:recursiveGetChildById('lockButton')
    local minimizeButton = containerWindow:recursiveGetChildById('minimizeButton')

    if pages then
        -- When pages are visible, the scrollbar goes from below the header to the separator
        scrollbar:breakAnchors()
        scrollbar:addAnchor(AnchorTop, 'parent', AnchorTop)
        scrollbar:addAnchor(AnchorRight, 'parent', AnchorRight)
        scrollbar:addAnchor(AnchorBottom, 'separator', AnchorTop)
        scrollbar:setMarginTop(16)
        scrollbar:setMarginRight(4)
        scrollbar:setMarginBottom(1)

        -- Content panel anchors to separator when pages are visible
        contentsPanel:breakAnchors()
        contentsPanel:addAnchor(AnchorTop, 'miniwindowTopBar', AnchorBottom)
        contentsPanel:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        contentsPanel:addAnchor(AnchorRight, 'miniwindowScrollBar', AnchorLeft)
        contentsPanel:addAnchor(AnchorBottom, 'separator', AnchorTop)
        contentsPanel:setMarginLeft(3)
        contentsPanel:setMarginBottom(1)
        contentsPanel:setMarginTop(-2)
        contentsPanel:setMarginRight(1)

        -- When pages are active, move upButton to toggleFilterButton position if it's visible
        if upButton and upButton:isExplicitlyVisible() and contextMenuButton and minimizeButton then
            -- Position upButton where toggleFilterButton was
            upButton:breakAnchors()
            upButton:addAnchor(AnchorTop, minimizeButton:getId(), AnchorTop)
            upButton:addAnchor(AnchorRight, minimizeButton:getId(), AnchorLeft)
            upButton:setMarginRight(7)
            upButton:setMarginTop(0)

            -- Move contextMenuButton to the left of upButton
            contextMenuButton:breakAnchors()
            contextMenuButton:addAnchor(AnchorTop, upButton:getId(), AnchorTop)
            contextMenuButton:addAnchor(AnchorRight, upButton:getId(), AnchorLeft)
            contextMenuButton:setMarginRight(2)
            contextMenuButton:setMarginTop(0)

            -- Position lockButton to the left of contextMenu
            if lockButton then
                lockButton:breakAnchors()
                lockButton:addAnchor(AnchorTop, contextMenuButton:getId(), AnchorTop)
                lockButton:addAnchor(AnchorRight, contextMenuButton:getId(), AnchorLeft)
                lockButton:setMarginRight(2)
                lockButton:setMarginTop(0)
            end
        end
    else
        -- When pages are hidden, use normal bottom anchor
        scrollbar:breakAnchors()
        scrollbar:addAnchor(AnchorTop, 'parent', AnchorTop)
        scrollbar:addAnchor(AnchorRight, 'parent', AnchorRight)
        scrollbar:addAnchor(AnchorBottom, 'parent', AnchorBottom)
        scrollbar:setMarginTop(16)
        scrollbar:setMarginRight(4)
        scrollbar:setMarginBottom(3)

        -- Content panel extends to bottom when pages are hidden
        contentsPanel:breakAnchors()
        contentsPanel:addAnchor(AnchorTop, 'miniwindowTopBar', AnchorBottom)
        contentsPanel:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        contentsPanel:addAnchor(AnchorRight, 'miniwindowScrollBar', AnchorLeft)
        contentsPanel:addAnchor(AnchorBottom, 'parent', AnchorBottom)
        contentsPanel:setMarginLeft(3)
        contentsPanel:setMarginBottom(3)
        contentsPanel:setMarginTop(-2)
        contentsPanel:setMarginRight(1)

        -- When pages are not active, reset button positions based on upButton visibility
        if upButton and contextMenuButton and minimizeButton then
            if upButton:isExplicitlyVisible() then
                -- Reset upButton to original position
                upButton:breakAnchors()
                upButton:addAnchor(AnchorTop, minimizeButton:getId(), AnchorTop)
                upButton:addAnchor(AnchorRight, minimizeButton:getId(), AnchorLeft)
                upButton:setMarginRight(3)
                upButton:setMarginTop(0)

                -- Position contextMenuButton to the left of upButton
                contextMenuButton:breakAnchors()
                contextMenuButton:addAnchor(AnchorTop, upButton:getId(), AnchorTop)
                contextMenuButton:addAnchor(AnchorRight, upButton:getId(), AnchorLeft)
                contextMenuButton:setMarginRight(2)
                contextMenuButton:setMarginTop(0)
            else
                -- Position contextMenuButton where toggleFilterButton was
                contextMenuButton:breakAnchors()
                contextMenuButton:addAnchor(AnchorTop, minimizeButton:getId(), AnchorTop)
                contextMenuButton:addAnchor(AnchorRight, minimizeButton:getId(), AnchorLeft)
                contextMenuButton:setMarginRight(7)
                contextMenuButton:setMarginTop(0)
            end

            -- Position lockButton to the left of contextMenu
            if lockButton then
                lockButton:breakAnchors()
                lockButton:addAnchor(AnchorTop, contextMenuButton:getId(), AnchorTop)
                lockButton:addAnchor(AnchorRight, contextMenuButton:getId(), AnchorLeft)
                lockButton:setMarginRight(2)
                lockButton:setMarginTop(0)
            end
        end
    end

    -- the padding clips the items: with the footer, the smallest window has no room to spare
    contentsPanel:setPaddingBottom(pages and 2 or 8)

    pagePanel:setVisible(pages)
    separator:setVisible(pages)
end

-- cut by width: the room left depends on how many buttons the title bar shows
local function setContainerTitle(containerWindow, titleWidget, name)
    local leftmost = containerWindow:getWidth()
    for _, id in ipairs({ 'searchButton', 'lockButton', 'contextMenuButton', 'upButton', 'minimizeButton' }) do
        local button = containerWindow:recursiveGetChildById(id)
        if button and button:isExplicitlyVisible() and button:getX() > containerWindow:getX() then
            leftmost = math.min(leftmost, button:getX() - containerWindow:getX())
        end
    end
    local room = leftmost - titleWidget:getMarginLeft() - 2
    titleWidget:setMarginRight(containerWindow:getWidth() - leftmost + 2)

    local length = #name
    titleWidget:setText(name)
    while room > 0 and length > 1 and titleWidget:getTextSize().width > room do
        length = length - 1
        titleWidget:setText(name:sub(1, length) .. '...')
    end
end

-- depot containers show only the search, parent, minimize and close buttons
local function setupDepotSearchButton(containerWindow, hasDepotSearch, isDepot)
    local searchButton = containerWindow:getChildById('searchButton')
    searchButton:setVisible(hasDepotSearch)

    local lockButton = containerWindow:recursiveGetChildById('lockButton')
    if not isDepot then
        -- the window may have shown a depot container before
        if containerWindow.hidLockForDepot and lockButton then
            lockButton:setVisible(true)
        end
        containerWindow.hidLockForDepot = nil
        return
    end

    if lockButton and lockButton:isExplicitlyVisible() then
        lockButton:setVisible(false)
        containerWindow.hidLockForDepot = true
    end
    local contextMenuButton = containerWindow:recursiveGetChildById('contextMenuButton')
    if contextMenuButton then
        contextMenuButton:setVisible(false)
    end
    if not hasDepotSearch then
        return
    end

    local upButton = containerWindow:getChildById('upButton')
    if upButton:isExplicitlyVisible() then
        upButton:setMarginRight(1)
    end
    local anchor = upButton:isExplicitlyVisible() and upButton or containerWindow:getChildById('minimizeButton')
    searchButton:breakAnchors()
    searchButton:addAnchor(AnchorTop, anchor:getId(), AnchorTop)
    searchButton:addAnchor(AnchorRight, anchor:getId(), AnchorLeft)
    searchButton:setMarginRight(upButton:isExplicitlyVisible() and 4 or 5)
    searchButton.onClick = function()
        if modules.game_depotsearch then
            modules.game_depotsearch.toggle()
        end
    end
end

function refreshContainerPages(container)
    local currentPage = 1 + math.floor(container:getFirstIndex() / container:getCapacity())
    local pages = 1 + math.floor(math.max(0, (container:getSize() - 1)) / container:getCapacity())
    container.window:recursiveGetChildById('pageLabel'):setText(string.format('Page %i of %i', currentPage, pages))

    local prevPageButton = container.window:recursiveGetChildById('prevPageButton')
    local nextPageButton = container.window:recursiveGetChildById('nextPageButton')

    -- If there's only one page, hide both navigation buttons
    if pages == 1 then
        prevPageButton:setVisible(false)
        nextPageButton:setVisible(false)
    else
        -- Multiple pages logic
        if currentPage == 1 then
            -- Hide the back button when on the first page of multiple pages
            prevPageButton:setVisible(false)
        else
            prevPageButton:setVisible(true)
            prevPageButton:setEnabled(true)
            prevPageButton.onClick = function()
                -- Store current height before page change
                local currentHeight = container.window:getHeight()
                container.window.preservedHeight = currentHeight
                g_game.seekInContainer(container:getId(), container:getFirstIndex() - container:getCapacity())
            end
        end

        if currentPage >= pages then
            nextPageButton:setVisible(false)
        else
            nextPageButton:setVisible(true)
            nextPageButton:setEnabled(true)
            nextPageButton.onClick = function()
                -- Store current height before page change
                local currentHeight = container.window:getHeight()
                container.window.preservedHeight = currentHeight
                g_game.seekInContainer(container:getId(), container:getFirstIndex() + container:getCapacity())
            end
        end
    end
end

local function keepSmallestHeight(containerWindow)
    local smallest = containerWindow.smallestHeight
    if smallest and not containerWindow:isOn() and containerWindow:getHeight() < smallest then
        containerWindow:setHeight(smallest)
    end
end

function onContainerOpen(container, previousContainer)
    local containerWindow
    -- the server sends the whole container again when items are moved into it (and on page
    -- changes): the window the player sized stays as it is
    local resent = previousContainer ~= nil and previousContainer.window ~= nil and
        previousContainer:getName() == container:getName() and
        previousContainer:getContainerItem():getId() == container:getContainerItem():getId()
    -- a window that is reused (going in, back, or resent) keeps the size it has
    local keptHeight, keptSmallest, keptScroll
    if previousContainer ~= nil and previousContainer.window ~= nil then
        keptHeight = previousContainer.window:getHeight()
        keptSmallest = previousContainer.window.smallestHeight
        if resent then
            keptScroll = previousContainer.window:getChildById('miniwindowScrollBar'):getValue()
        end
        -- the option asks for every row of each container that gets opened
        if not resent and modules.client_options.getOption('openMaximized') then
            keptHeight = nil
        end
    end
    if previousContainer then
        containerWindow = previousContainer.window
        previousContainer.window = nil
        previousContainer.itemsPanel = nil
    else
        containerWindow = g_ui.createWidget('ContainerWindow')
    end
    containerWindow:setId('container' .. container:getId())
    local containerPanel = containerWindow:getChildById('contentsPanel')
    local containerItemWidget = containerWindow:getChildById('containerItemWidget')
    containerWindow.onClose = function()
        g_game.close(container)
        containerWindow:hide()
    end

    -- this disables scrollbar auto hiding
    local scrollbar = containerWindow:getChildById('miniwindowScrollBar')
    scrollbar:mergeStyle({
        ['$!on'] = {}
    })

    -- Scrollbar positioning will be handled by toggleContainerPages function

    local upButton = containerWindow:getChildById('upButton')
    upButton.onClick = function()
        g_game.openParent(container)
    end
    -- the server says the locker has a parent (the tile), the official client shows no button there
    local isLocker = container:getName():lower() == 'locker'
    upButton:setVisible(container:hasParent() and not isLocker)

    -- Add minimize/maximize event handlers to manage pagePanel visibility
    containerWindow.onMinimize = function()
        local pagePanel = containerWindow:getChildById('pagePanel')
        if pagePanel and pagePanel:isVisible() then
            pagePanel.wasVisibleBeforeMinimize = true
            pagePanel:setVisible(false)
        end
    end

    containerWindow.onMaximize = function()
        keepSmallestHeight(containerWindow)
        local pagePanel = containerWindow:getChildById('pagePanel')
        if pagePanel and pagePanel.wasVisibleBeforeMinimize then
            pagePanel:setVisible(true)
            pagePanel.wasVisibleBeforeMinimize = nil
        end
    end

    -- Hide toggleFilterButton and adjust button positioning
    local toggleFilterButton = containerWindow:recursiveGetChildById('toggleFilterButton')
    if toggleFilterButton then
        toggleFilterButton:setVisible(false)
        toggleFilterButton:setOn(false)
    end

    -- Hide newWindowButton
    local newWindowButton = containerWindow:recursiveGetChildById('newWindowButton')
    if newWindowButton then
        newWindowButton:setVisible(false)
    end

    local contextMenuButton = containerWindow:recursiveGetChildById('contextMenuButton')
    local lockButton = containerWindow:recursiveGetChildById('lockButton')
    local minimizeButton = containerWindow:recursiveGetChildById('minimizeButton')

    -- Make sure contextMenuButton is visible
    if contextMenuButton then
        contextMenuButton:setVisible(true)
    end

    if contextMenuButton and minimizeButton then
        if upButton:isExplicitlyVisible() then
            -- When upButton is visible, position contextMenuButton to its left
            contextMenuButton:breakAnchors()
            contextMenuButton:addAnchor(AnchorTop, upButton:getId(), AnchorTop)
            contextMenuButton:addAnchor(AnchorRight, upButton:getId(), AnchorLeft)
            contextMenuButton:setMarginRight(2)
            contextMenuButton:setMarginTop(0)
        else
            -- When upButton is not visible, position contextMenuButton where toggleFilterButton was
            contextMenuButton:breakAnchors()
            contextMenuButton:addAnchor(AnchorTop, minimizeButton:getId(), AnchorTop)
            contextMenuButton:addAnchor(AnchorRight, minimizeButton:getId(), AnchorLeft)
            contextMenuButton:setMarginRight(7)
            contextMenuButton:setMarginTop(0)
        end

        -- Position lockButton to the left of contextMenu
        if lockButton then
            lockButton:breakAnchors()
            lockButton:addAnchor(AnchorTop, contextMenuButton:getId(), AnchorTop)
            lockButton:addAnchor(AnchorRight, contextMenuButton:getId(), AnchorLeft)
            lockButton:setMarginRight(2)
            lockButton:setMarginTop(0)
        end

        -- Add onClick handler for context menu
        contextMenuButton.onClick = function(widget, mousePos, mouseButton)
            return showContainersContextMenu(widget, mousePos, mouseButton)
        end
    end

    local name = container:getName()
    name = name:sub(1, 1):upper() .. name:sub(2)
    if isDepotContainer(container) then
        -- "your inbox" is shown as "Your Inbox"
        name = name:gsub('(%s)(%a)', function(space, letter) return space .. letter:upper() end)
    end

    -- Set the title in the new miniwindowTitle element
    local titleWidget = containerWindow:getChildById('miniwindowTitle')
    if titleWidget then
        titleWidget:setText(name)
    else
        -- Fallback to old method if miniwindowTitle doesn't exist
        containerWindow:setText(name)
    end

    containerItemWidget:setItem(container:getContainerItem())
    containerItemWidget:setPhantom(true)

    containerPanel:destroyChildren()
    for slot = 0, container:getCapacity() - 1 do
        local itemWidget = g_ui.createWidget('Item', containerPanel)
        itemWidget:setId('item' .. slot)
        itemWidget:setItem(container:getItem(slot))
        ItemsDatabase.setRarityItem(itemWidget, container:getItem(slot))
        ItemsDatabase.setTier(itemWidget, container:getItem(slot))
        itemWidget:setShowDuration(g_game.getFeature(GameThingClock) and modules.client_options.getOption('showExpiryInContainers'))
        itemWidget:setShowCharges(g_game.getFeature(GameThingCounter) and modules.client_options.getOption('showExpiryInContainers'))
        itemWidget:setMargin(0)
        itemWidget.position = container:getSlotPosition(slot)

        if not container:isUnlocked() then
            itemWidget:setBorderColor('#ff0000')
            -- takes the drop and does nothing with it, so nothing underneath receives it
            itemWidget.onDrop = function(self)
                self:setBorderWidth(0)
                showRejection(nil)
                return true
            end
        end
    end

    container.window = containerWindow
    container.itemsPanel = containerPanel
    updateTitleColor(container)

    toggleContainerPages(containerWindow, container:hasPages())
    refreshContainerPages(container)
    setupDepotSearchButton(containerWindow, container:hasDepotSearch(), isDepotContainer(container))

    local layout = containerPanel:getLayout()
    local cellSize = layout:getCellSize()
    local step = cellSize.height + layout:getCellSpacing()
    local numLines = math.max(layout:getNumLines(), 1)
    -- measured on the original: the smallest window is 66px (84px with pages), and
    -- showing every row takes rows*37+30 (rows*37+54 with pages)
    local chromeHeight = container:hasPages() and 48 or 16
    local smallestHeight = container:hasPages() and 84 or 66
    local frameHeight = containerPanel:getMarginTop() + containerPanel:getMarginBottom() +
        containerPanel:getPaddingTop() + containerPanel:getPaddingBottom()
    containerWindow:setContentMinimumHeight(cellSize.height)

    local resizeBorder = containerWindow:getChildById('bottomResizeBorder')
    if resizeBorder then
        resizeBorder:setMinimum(smallestHeight)
        resizeBorder:setMaximum(numLines * step + chromeHeight + frameHeight)
    end
    -- Enables dragging only when mouse press occurs within window bounds (with tolerance margins)
    -- and not over the containerPanel child widget
    -- On Drop: When an item is dropped, it is placed at the nearest valid parent location, such as in a grid.
    local TOLERANCE_HORIZONTAL = 5
    local TOLERANCE_VERTICAL = 2
    local function isLocked()
        local lockButton = containerWindow:getChildById('lockButton')
        return lockButton ~= nil and lockButton:isOn()
    end
    containerWindow.onMousePress = function(widget, mousePos, mouseButton)
        if mouseButton ~= MouseLeftButton then
            return false
        end
        local winX, winY = containerWindow:getX(), containerWindow:getY()
        local winW, winH = containerWindow:getWidth(), containerWindow:getHeight()
        local inBounds = mousePos.x >= winX + TOLERANCE_HORIZONTAL and
                        mousePos.x <= winX + winW - TOLERANCE_HORIZONTAL and
                        mousePos.y >= winY + TOLERANCE_VERTICAL and
                        mousePos.y <= winY + winH - TOLERANCE_VERTICAL
        containerWindow:setDraggable(not isLocked() and inBounds and
            containerWindow:getChildByPos(mousePos) ~= containerPanel)
        return inBounds
    end
    containerWindow.onMouseRelease = function(widget, mousePos, mouseButton)
        containerWindow:setDraggable(not isLocked())
    end
    local locked = not container:isUnlocked()
    containerWindow.onDrop = function(container, widget, mousePos)
        if locked then
            showRejection(nil)
            return true
        end
        if containerPanel:getChildByPos(mousePos) then
            return false
        end
        local child = containerPanel:getNearestChild(mousePos)
        if child then
            child:onDrop(widget, mousePos, true)
        end
    end

    if not previousContainer then
        local panel = modules.game_interface.findContentPanelAvailable(containerWindow, cellSize.height)
        panel:addChild(containerWindow)
    end

    if not keptHeight then
        -- Always set the content height based on the current container's content, with a minimum of one row
        local minRows = 1
        -- a single row opens in the smallest window, which scrolls a little
        local function showLines(lines)
            containerWindow:setContentHeight(lines > 1 and lines * step + chromeHeight or smallestHeight - frameHeight)
        end
        if modules.client_options.getOption('openMaximized') then
            local numLines = math.max(layout:getNumLines(), minRows)
            showLines(numLines)
        else
            local numColumns = math.max(layout:getNumColumns(), 1)
            local filledLines = math.max(math.ceil(container:getItemsCount() / numColumns), minRows)
            showLines(filledLines)
        end
    end

    containerWindow:setup()
    -- a window reused from a shorter container (the inbox opened inside the locker) kept
    -- its height, which cut the first row: never below the smallest size of this one
    containerWindow.smallestHeight = smallestHeight
    if keptHeight and not containerWindow:isOn() then
        -- with or without the page footer the same rows stay visible; never taller than
        -- the new content
        local height = keptHeight + smallestHeight - (keptSmallest or smallestHeight)
        local resizeBorder = containerWindow:getChildById('bottomResizeBorder')
        if resizeBorder then
            height = math.min(height, math.max(resizeBorder:getMaximum(), smallestHeight))
        end
        containerWindow:setHeight(height)
        if keptScroll then
            -- the scroll range only exists after the items are laid out
            addEvent(function()
                if not containerWindow:isDestroyed() then
                    containerWindow:getChildById('miniwindowScrollBar'):setValue(keptScroll)
                end
            end)
        end
    end
    keepSmallestHeight(containerWindow)
    setupDepotSearchButton(containerWindow, container:hasDepotSearch(), isDepotContainer(container))
    if titleWidget then
        -- the buttons are only in place after the layout pass
        addEvent(function()
            if not containerWindow:isDestroyed() then
                setContainerTitle(containerWindow, titleWidget, name)
            end
        end)
    end

end

function onContainerClose(container)
    destroy(container)
end

function onContainerChangeSize(container, size)
    if not container.window then
        return
    end

    -- Store the current height if one was preserved from page navigation
    local preservedHeight = container.window.preservedHeight

    refreshContainerItems(container)

    -- Restore the preserved height if it exists (from page switching)
    if preservedHeight then
        container.window:setHeight(preservedHeight)
        container.window.preservedHeight = nil -- Clear the preserved height
    end
end

function onContainerUpdateItem(container, slot, item, oldItem)
    if not container.window then
        return
    end
    local itemWidget = container.itemsPanel:getChildById('item' .. slot)
    itemWidget:setItem(item)
    ItemsDatabase.setRarityItem(itemWidget, item)
    ItemsDatabase.setTier(itemWidget, item)
    itemWidget:setShowDuration(g_game.getFeature(GameThingClock) and modules.client_options.getOption('showExpiryInContainers'))
    itemWidget:setShowCharges(g_game.getFeature(GameThingCounter) and modules.client_options.getOption('showExpiryInContainers'))

    -- Note: Removed automatic re-sorting to prevent interference with manual item movement
    -- Sorting should only happen when explicitly requested by the user
end

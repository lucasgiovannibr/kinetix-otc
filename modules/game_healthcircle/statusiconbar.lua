-- Status Icon Bar Module
-- List of special conditions on the map, left of the health arc (specialConditionsBar of HitpointsManaArcHud.qml).
ConditionsHUD = {}
StatusIconBar = {}

local statusIconPanel = nil
local anchor = { x = 0, y = 0 }
local scale = 1
local icons = {}
local backdropEvent = nil
local hudRetryEvents = {}
-- 0xA9: the player has no getter for it
local inRestingArea = false

-- unscaled sizes
local ICON_SIZE = 9
local DOTS_SIZE = { width = 9, height = 3 }
local ICON_SPACING = 4
local PADDING_HORIZONTAL = 2
local PADDING_VERTICAL = 6
local BACKDROP_TIME = 100
-- ASSUMED(15.40): the official page only tells that the dots come after 6; the list is taken as cut there
local MAX_ICONS = 6

local SETTINGS_FILE = '/settings_conditions_hud.json'

local function removeHudRetryEvent(event)
    if not event then
        return
    end
    table.removevalue(hudRetryEvents, event)
end

local function cancelHudRetryEvents()
    for _, event in pairs(hudRetryEvents) do
        removeEvent(event)
    end
    table.clear(hudRetryEvents)
end

local function defaultSettings()
    return {
        ordered = {},
        visibleHud = {},
        visibleBar = {},
        showInHud = false,
        showInBar = true
    }
end

local function normalizeSettings(settings)
    settings = settings or {}

    if type(settings.ordered) ~= 'table' then
        settings.ordered = {}
    end
    if type(settings.visibleHud) ~= 'table' then
        settings.visibleHud = {}
    end
    if type(settings.visibleBar) ~= 'table' then
        settings.visibleBar = {}
    end
    if type(settings.showInHud) ~= 'boolean' then
        settings.showInHud = false
    end
    if type(settings.showInBar) ~= 'boolean' then
        settings.showInBar = true
    end

    return settings
end

-- an unknown id is dropped and a missing one goes to the end, as in the official client
function ConditionsHUD.syncMissingOrderEntries()
    local order = {}
    local seen = {}

    for _, conditionId in ipairs(ConditionsHUD.settings.ordered) do
        if SpecialConditions.get(conditionId) and not seen[conditionId] then
            table.insert(order, conditionId)
            seen[conditionId] = true
        end
    end

    for _, condition in ipairs(SpecialConditions.list) do
        if not seen[condition.id] then
            table.insert(order, condition.id)
        end
    end

    ConditionsHUD.settings.ordered = order
end

function ConditionsHUD.loadSettings()
    ConditionsHUD.settings = defaultSettings()

    if g_resources.fileExists(SETTINGS_FILE) then
        local status, decoded = pcall(function()
            return json.decode(g_resources.readFileContents(SETTINGS_FILE))
        end)

        if status and type(decoded) == 'table' then
            ConditionsHUD.settings = normalizeSettings(decoded)
        else
            ConditionsHUD.settings = defaultSettings()
        end
    end

    ConditionsHUD.syncMissingOrderEntries()
end

function ConditionsHUD.saveSettings()
    local status, encoded = pcall(function()
        return json.encode(ConditionsHUD.settings, 2)
    end)
    if status and encoded then
        g_resources.writeFileContents(SETTINGS_FILE, encoded)
    end
end

function ConditionsHUD.getOrderedConditions()
    ConditionsHUD.syncMissingOrderEntries()

    local ordered = {}
    for _, conditionId in ipairs(ConditionsHUD.settings.ordered) do
        table.insert(ordered, SpecialConditions.get(conditionId))
    end
    return ordered
end

-- the box of the row alone: the list shows it even with the box of the column off
function ConditionsHUD.isConditionChecked(condition, panel)
    local settings = ConditionsHUD.settings
    local value
    if panel == 'hud' then
        value = settings.visibleHud[condition.id]
        if value == nil then
            value = condition.visibleHud
        end
    else
        value = settings.visibleBar[condition.id]
        if value == nil then
            value = true
        end
    end
    return value
end

function ConditionsHUD.isConditionVisible(condition, panel)
    local settings = ConditionsHUD.settings
    local master = settings.showInBar
    if panel == 'hud' then
        master = settings.showInHud
    end
    return master and ConditionsHUD.isConditionChecked(condition, panel)
end

local function getPlayerState(player)
    return {
        states = player:getStates() or 0,
        -- an executable from before 2026-12-15 has no getBakragoreTaint
        taint = player.getBakragoreTaint and player:getBakragoreTaint() or 0,
        skull = player:getSkull(),
        guildWar = player:getEmblem() == EmblemGreen,
        resting = inRestingArea,
        hungry = player:getRegenerationTime() == 0
    }
end

-- Active conditions of a panel ('hud' or 'bar') in the order of the list: { condition, frame, value }.
-- The map and the status bars use this same filter.
function ConditionsHUD.getActiveConditions(panel)
    local player = g_game.isOnline() and g_game.getLocalPlayer()
    if not player then
        return {}
    end

    local state = getPlayerState(player)
    local active = {}
    for _, condition in ipairs(ConditionsHUD.getOrderedConditions()) do
        if ConditionsHUD.isConditionVisible(condition, panel) then
            local frame, value = SpecialConditions.getActive(condition, state)
            if frame then
                table.insert(active, { condition = condition, frame = frame, value = value })
            end
        end
    end
    return active
end

function ConditionsHUD.refresh()
    StatusIconBar.refreshIcons()
    modules.game_interface.StatsBar.refreshConditions()
end

function ConditionsHUD.changeVisibilityInHud(conditionId, checked)
    ConditionsHUD.settings.visibleHud[conditionId] = checked
    ConditionsHUD.saveSettings()
    ConditionsHUD.refresh()
end

function ConditionsHUD.changeVisibilityInBar(conditionId, checked)
    ConditionsHUD.settings.visibleBar[conditionId] = checked
    ConditionsHUD.saveSettings()
    ConditionsHUD.refresh()
end

function ConditionsHUD.refreshRowStyles()
    if not ConditionsHUD.listWidget then
        return
    end

    local selected = ConditionsHUD.selectedWidget
    local childCount = ConditionsHUD.listWidget:getChildCount()
    for i = 1, childCount do
        local child = ConditionsHUD.listWidget:getChildByIndex(i)
        if child then
            child:setChecked(child == selected)
        end
    end
end

function ConditionsHUD.updateMoveButtons()
    if not ConditionsHUD.listWidget or not ConditionsHUD.upButton or not ConditionsHUD.downButton then
        return
    end

    local focused = ConditionsHUD.listWidget:getFocusedChild() or ConditionsHUD.selectedWidget
    if not focused or not ConditionsHUD.listWidget:hasChild(focused) then
        ConditionsHUD.upButton:setEnabled(false)
        ConditionsHUD.downButton:setEnabled(false)
        return
    end

    local index = ConditionsHUD.listWidget:getChildIndex(focused)
    local total = ConditionsHUD.listWidget:getChildCount()
    ConditionsHUD.upButton:setEnabled(index > 1)
    ConditionsHUD.downButton:setEnabled(index < total)
end

function ConditionsHUD.onFocusChanged(widget, focused)
    if not ConditionsHUD.listWidget then
        return
    end

    if focused and widget and ConditionsHUD.listWidget:hasChild(widget) then
        ConditionsHUD.selectedWidget = widget
    elseif ConditionsHUD.selectedWidget == widget then
        ConditionsHUD.selectedWidget = nil
    end

    ConditionsHUD.refreshRowStyles()
    ConditionsHUD.updateMoveButtons()
end

function ConditionsHUD.syncOrderFromList()
    if not ConditionsHUD.listWidget then
        return
    end

    local order = {}
    local childCount = ConditionsHUD.listWidget:getChildCount()
    for i = 1, childCount do
        local child = ConditionsHUD.listWidget:getChildByIndex(i)
        if child then
            local conditionId = child:getId()
            if SpecialConditions.get(conditionId) then
                table.insert(order, conditionId)
            end
        end
    end

    ConditionsHUD.settings.ordered = order
    ConditionsHUD.syncMissingOrderEntries()
end

function ConditionsHUD.moveSelected(delta)
    if not ConditionsHUD.listWidget then
        return
    end

    local focused = ConditionsHUD.listWidget:getFocusedChild() or ConditionsHUD.selectedWidget
    if not focused or not ConditionsHUD.listWidget:hasChild(focused) then
        return
    end

    local currentIndex = ConditionsHUD.listWidget:getChildIndex(focused)
    local targetIndex = currentIndex + delta
    if targetIndex < 1 or targetIndex > ConditionsHUD.listWidget:getChildCount() then
        return
    end

    ConditionsHUD.listWidget:moveChildToIndex(focused, targetIndex)
    ConditionsHUD.listWidget:focusChild(focused, KeyboardFocusReason)
    ConditionsHUD.selectedWidget = focused

    ConditionsHUD.syncOrderFromList()
    ConditionsHUD.saveSettings()
    ConditionsHUD.refreshRowStyles()
    ConditionsHUD.updateMoveButtons()
    -- the list only places the moved row in its next layout
    addEvent(function()
        if ConditionsHUD.listWidget and not focused:isDestroyed() then
            ConditionsHUD.listWidget:ensureChildVisible(focused)
        end
    end)

    ConditionsHUD.refresh()
end

-- the chosen row goes up or down, stopping at the ends
function ConditionsHUD.selectRelative(delta)
    local list = ConditionsHUD.listWidget
    local focused = list and list:getFocusedChild()
    if not focused then
        return
    end

    local index = math.max(1, math.min(list:getChildCount(), list:getChildIndex(focused) + delta))
    local row = list:getChildByIndex(index)
    list:focusChild(row, KeyboardFocusReason)
    list:ensureChildVisible(row)
end

local SELECTION_KEYS = { [KeyUp] = -1, [KeyDown] = 1, [KeyPageUp] = -12, [KeyPageDown] = 12 }

local function onListKeyPress(_, keyCode, keyboardModifiers)
    local delta = keyboardModifiers == KeyboardNoModifier and SELECTION_KEYS[keyCode]
    if not delta then
        return false
    end
    ConditionsHUD.selectRelative(delta)
    return true
end

function ConditionsHUD.updateRowCheckboxesState()
    if not ConditionsHUD.listWidget then
        return
    end

    local childCount = ConditionsHUD.listWidget:getChildCount()
    for i = 1, childCount do
        local child = ConditionsHUD.listWidget:getChildByIndex(i)
        if child then
            local hudCheck = child:getChildById('showInHudCheckBox')
            if hudCheck then
                hudCheck:setEnabled(ConditionsHUD.settings.showInHud)
                hudCheck:setOpacity(ConditionsHUD.settings.showInHud and 1.0 or 0.3)
            end

            local barCheck = child:getChildById('showInBarCheckBox')
            if barCheck then
                barCheck:setEnabled(ConditionsHUD.settings.showInBar)
                barCheck:setOpacity(ConditionsHUD.settings.showInBar and 1.0 or 0.3)
            end
        end
    end
end

local function setupMasterCheckboxes(hudWindow)
    local hudMasterCheckBox = hudWindow:recursiveGetChildById('hudMasterCheckBox')
    if hudMasterCheckBox then
        hudMasterCheckBox:setChecked(ConditionsHUD.settings.showInHud)
        hudMasterCheckBox.onCheckChange = function(_, checked)
            ConditionsHUD.settings.showInHud = checked
            refreshArcStates()
            ConditionsHUD.saveSettings()
            ConditionsHUD.updateRowCheckboxesState()
            ConditionsHUD.refresh()
        end
    end

    local barMasterCheckBox = hudWindow:recursiveGetChildById('barMasterCheckBox')
    if barMasterCheckBox then
        barMasterCheckBox:setChecked(ConditionsHUD.settings.showInBar)
        barMasterCheckBox.onCheckChange = function(_, checked)
            ConditionsHUD.settings.showInBar = checked
            ConditionsHUD.saveSettings()
            ConditionsHUD.updateRowCheckboxesState()
            ConditionsHUD.refresh()
        end
    end
end

local function createConditionRow(condition, parent)
    local widget = g_ui.createWidget('SpecialConditionLabelSettings', parent)
    widget:setId(condition.id)
    widget:setFocusable(true)
    widget.label:setText(SpecialConditions.getName(condition))
    widget:setTooltip(SpecialConditions.getDescription(condition))
    SpecialConditions.applyIcon(widget.icon, condition)

    widget.showInHudCheckBox:setChecked(ConditionsHUD.isConditionChecked(condition, 'hud'))
    widget.showInBarCheckBox:setChecked(ConditionsHUD.isConditionChecked(condition, 'bar'))

    widget.showInHudCheckBox.onCheckChange = function(_, checked)
        ConditionsHUD.changeVisibilityInHud(condition.id, checked)
    end
    widget.showInBarCheckBox.onCheckChange = function(_, checked)
        ConditionsHUD.changeVisibilityInBar(condition.id, checked)
    end

    widget.onClick = function(self)
        if ConditionsHUD.listWidget then
            ConditionsHUD.listWidget:focusChild(self, MouseFocusReason)
        end
    end

    widget.onFocusChange = function(self, focused)
        ConditionsHUD.onFocusChanged(self, focused)
    end

    return widget
end

function ConditionsHUD.setupHudList()
    local hudWindow = modules.client_options and modules.client_options.panels and
                          modules.client_options.panels.interfaceHUD
    if not hudWindow then
        return false
    end

    local listWidget = hudWindow:recursiveGetChildById('conditionsList')
    if not listWidget then
        return false
    end

    ConditionsHUD.listWidget = listWidget
    ConditionsHUD.upButton = hudWindow:recursiveGetChildById('upButton')
    ConditionsHUD.downButton = hudWindow:recursiveGetChildById('downButton')
    ConditionsHUD.selectedWidget = nil

    listWidget:destroyChildren()

    local orderedConditions = ConditionsHUD.getOrderedConditions()
    for _, condition in ipairs(orderedConditions) do
        createConditionRow(condition, listWidget)
    end

    listWidget.onKeyPress = onListKeyPress
    listWidget.onChildFocusChange = function(self, focusedChild, oldFocused, reason)
        if oldFocused then
            ConditionsHUD.onFocusChanged(oldFocused, false)
        end
        if focusedChild then
            ConditionsHUD.onFocusChanged(focusedChild, true)
        end
    end

    if ConditionsHUD.upButton then
        ConditionsHUD.upButton.onClick = function()
            ConditionsHUD.moveSelected(-1)
        end
    end

    if ConditionsHUD.downButton then
        ConditionsHUD.downButton.onClick = function()
            ConditionsHUD.moveSelected(1)
        end
    end

    setupMasterCheckboxes(hudWindow)
    ConditionsHUD.refreshRowStyles()

    local firstChild = listWidget:getChildByIndex(1)
    if firstChild then
        listWidget:focusChild(firstChild, ActiveFocusReason)
        ConditionsHUD.selectedWidget = firstChild
        ConditionsHUD.refreshRowStyles()
    end

    ConditionsHUD.updateRowCheckboxesState()
    ConditionsHUD.updateMoveButtons()
    return true
end

function ConditionsHUD.reset()
    ConditionsHUD.settings = defaultSettings()
    ConditionsHUD.syncMissingOrderEntries()
    ConditionsHUD.saveSettings()
    ConditionsHUD.setupHudList()
    refreshArcStates()
    ConditionsHUD.refresh()
end

local function scaled(value)
    return math.floor(value * scale + 0.5)
end

local function cancelBackdropEvent()
    removeEvent(backdropEvent)
    backdropEvent = nil
end

-- the height of the backdrop changes in 100 ms, the icons at once
local function resizeBackdrop(height)
    cancelBackdropEvent()
    local backdrop = statusIconPanel.backdrop
    local from = backdrop:getHeight()
    backdrop:setWidth(statusIconPanel:getWidth())
    if not statusIconPanel:isVisible() or from < statusIconPanel:getWidth() then
        backdrop:setHeight(height)
        return
    end

    local start = g_clock.millis()
    local function step()
        local progress = math.min(1, (g_clock.millis() - start) / BACKDROP_TIME)
        backdrop:setHeight(math.floor(from + (height - from) * progress + 0.5))
        backdropEvent = progress < 1 and scheduleEvent(step, 10) or nil
    end
    step()
end

local function clearIcons()
    for _, icon in ipairs(icons) do
        icon:destroy()
    end
    icons = {}
end

function StatusIconBar.clearAll()
    cancelBackdropEvent()
    clearIcons()
    if statusIconPanel then
        statusIconPanel:setVisible(false)
    end
end

-- called by refreshArcs: the list follows the scale of the map and the opacity of the arcs
function StatusIconBar.setScale(value, opacity)
    if not statusIconPanel then
        return
    end
    statusIconPanel:setOpacity(opacity)
    if scale ~= value then
        scale = value
        statusIconPanel:setWidth(scaled(ICON_SIZE + PADDING_HORIZONTAL * 2))
        StatusIconBar.refreshIcons()
    end
end

-- left edge and vertical center, chosen by refreshArcs: beside the health arc, shown or not
function StatusIconBar.setAnchor(x, centerY)
    anchor.x, anchor.y = x, centerY
    StatusIconBar.updatePosition()
end

function StatusIconBar.updatePosition()
    if statusIconPanel then
        statusIconPanel:setX(anchor.x)
        statusIconPanel:setY(math.floor(anchor.y - statusIconPanel:getHeight() / 2))
    end
end

function StatusIconBar.refreshIcons()
    if not statusIconPanel then
        return
    end

    local active = ConditionsHUD.getActiveConditions('hud')
    if #active == 0 then
        StatusIconBar.clearAll()
        return
    end

    clearIcons()
    local y = PADDING_VERTICAL
    local function addIcon(width, height)
        local icon = g_ui.createWidget('StatusIcon', statusIconPanel)
        icon:setSize({ width = scaled(width), height = scaled(height) })
        icon:addAnchor(AnchorTop, 'parent', AnchorTop)
        icon:addAnchor(AnchorHorizontalCenter, 'parent', AnchorHorizontalCenter)
        icon:setMarginTop(scaled(y))
        table.insert(icons, icon)
        y = y + height + ICON_SPACING
        return icon
    end

    for index = 1, math.min(#active, MAX_ICONS) do
        local entry = active[index]
        local icon = addIcon(ICON_SIZE, ICON_SIZE)
        icon:setId('stateicon_' .. entry.condition.id)
        SpecialConditions.applyIcon(icon, entry.condition, entry.frame)
    end
    if #active > MAX_ICONS then
        local dots = addIcon(DOTS_SIZE.width, DOTS_SIZE.height)
        dots:setId('dots')
        dots:setImageSource('/images/game/states/icon-dots')
    end

    local height = scaled(y - ICON_SPACING + PADDING_VERTICAL)
    statusIconPanel:setHeight(height)
    StatusIconBar.updatePosition()
    resizeBackdrop(height)
    statusIconPanel:setVisible(true)
end

local function ensureHudSetup(retries)
    retries = retries or 0
    if ConditionsHUD.setupHudList() then
        return
    end

    if retries > 0 then
        local event
        event = scheduleEvent(function()
            removeHudRetryEvent(event)
            ensureHudSetup(retries - 1)
        end, 200)
        table.insert(hudRetryEvents, event)
    end
end

local playerEvents = {
    onStatesChange = ConditionsHUD.refresh,
    onBakragoreTaintChange = ConditionsHUD.refresh,
    onSkullChange = ConditionsHUD.refresh,
    onEmblemChange = ConditionsHUD.refresh,
    onRegenerationChange = ConditionsHUD.refresh
}

local gameEvents = {
    onGameStart = function()
        ConditionsHUD.refresh()
        StatusIconBar.updatePosition()
    end,
    onGameEnd = function()
        inRestingArea = false
        StatusIconBar.clearAll()
    end,
    onRestingAreaState = function(zone)
        inRestingArea = zone == 1
        ConditionsHUD.refresh()
    end
}

function StatusIconBar.init()
    g_ui.importStyle('statusiconbar')
    ConditionsHUD.loadSettings()

    if not statusIconPanel then
        statusIconPanel = g_ui.createWidget('StatusIconPanel', hudPanel)
        statusIconPanel:setWidth(scaled(ICON_SIZE + PADDING_HORIZONTAL * 2))
    end

    connect(LocalPlayer, playerEvents)

    connect(g_game, gameEvents)

    ensureHudSetup(15)

    if g_game.isOnline() then
        gameEvents.onGameStart()
    end
end

function StatusIconBar.terminate()
    disconnect(LocalPlayer, playerEvents)

    disconnect(g_game, gameEvents)

    cancelHudRetryEvents()
    StatusIconBar.clearAll()

    if statusIconPanel then
        statusIconPanel:destroy()
        statusIconPanel = nil
    end

    ConditionsHUD.listWidget = nil
    ConditionsHUD.upButton = nil
    ConditionsHUD.downButton = nil
    ConditionsHUD.selectedWidget = nil
end

function StatusIconBar.getPanel()
    return statusIconPanel
end

function StatusIconBar.isVisible()
    return statusIconPanel and statusIconPanel:isVisible()
end

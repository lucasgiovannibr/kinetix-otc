-- Party List: members of the local player's party (including itself) and their summons.
-- Members and summons stay listed while off screen; the server keeps sending their status.
-- Ordinary monsters never show up here, they belong to the battle list.

local SETTINGS = 'PartyList'
local FILTERS = { 'hidePlayers', 'hideKnights', 'hidePaladins', 'hideDruids', 'hideSorcerers', 'hideMonks', 'hideSummons' }
local VOCATION_FILTERS = {
    hideKnights = 'isKnight',
    hidePaladins = 'isPaladin',
    hideDruids = 'isDruid',
    hideSorcerers = 'isSorcerer',
    hideMonks = 'isMonk'
}
local SORTS = {
    sortAscByDisplayTime = { 'age', false },
    sortDescByDisplayTime = { 'age', true },
    sortAscByDistance = { 'distance', false },
    sortDescByDistance = { 'distance', true },
    sortAscByHitPoints = { 'health', false },
    sortDescByHitPoints = { 'health', true },
    sortAscByName = { 'name', false },
    sortDescByName = { 'name', true }
}
-- battlelist.qml: every row of the party view is 26 px (a summon has no mana bar but keeps the height)
local PLAYER_HEIGHT = 26
local SUMMON_HEIGHT = 26

local window, toggleButton, panel, filterPanel
local config = {}
local tracked = {} -- creature id -> { creature, age }
local showStatus = {} -- creature id -> boolean sent by the server
local gone = {} -- summon ids that were removed from the screen (died or dismissed)
local rows = {} -- creature id -> widget
local lastAge = 0
local refreshEvent, cycle

local function isPartyShield(shield)
    return shield == ShieldYellow or shield == ShieldYellowSharedExp or shield == ShieldYellowNoSharedExp or
        shield == ShieldYellowNoSharedExpBlink or shield == ShieldBlue or shield == ShieldBlueSharedExp or
        shield == ShieldBlueNoSharedExp or shield == ShieldBlueNoSharedExpBlink
end

local function toBool(value)
    return value == true or value == 'true'
end

local function loadConfig()
    local node = g_settings.getNode(SETTINGS) or {}
    config = {
        name = node.name and tostring(node.name) or nil,
        sort = SORTS[node.sort] and node.sort or 'sortAscByDisplayTime',
        hidingFilters = toBool(node.hidingFilters),
        filters = {}
    }
    for _, id in ipairs(FILTERS) do
        config.filters[id] = toBool(node.filters and node.filters[id])
    end
end

local function saveConfig()
    g_settings.setNode(SETTINGS, config)
end

-- tracking -------------------------------------------------------------------

local function track(creature)
    local id = creature:getId()
    local record = tracked[id]
    if record then
        record.creature = creature
    else
        lastAge = lastAge + 1
        tracked[id] = { creature = creature, age = lastAge }
    end
end

local function isOwnSummon(creature)
    local player = g_game.getLocalPlayer()
    return player and creature:getMasterId() == player:getId()
end

local function isSummon(creature)
    local creatureType = creature:getType()
    return creatureType == CreatureTypeSummonOwn or creatureType == CreatureTypeSummonOther
end

local function isCandidate(creature)
    if creature:isPlayer() then
        return isPartyShield(creature:getShield())
    end
    -- only summons of party members (the server sends their status) or our own
    return isSummon(creature) and (showStatus[creature:getId()] == true or isOwnSummon(creature))
end

local function scheduleRefresh()
    if refreshEvent or not window or not window:isVisible() then
        return
    end
    refreshEvent = addEvent(function()
        refreshEvent = nil
        refresh()
    end)
end

local function onCreatureUpdate(creature)
    if tracked[creature:getId()] then
        scheduleRefresh()
    end
end

local updateCycle -- defined after startCycle/stopCycle

local function onCreatureCandidate(creature)
    -- joining or leaving the party changes the local player's shield: start or stop the refresh cycle
    if creature:isLocalPlayer() and updateCycle then
        updateCycle()
    end
    if isCandidate(creature) then
        track(creature)
        scheduleRefresh()
    else
        onCreatureUpdate(creature)
    end
end

local function onCreatureAppear(creature)
    gone[creature:getId()] = nil
    onCreatureCandidate(creature)
end

-- A creature that disappears well inside the screen was removed by the server;
-- one that disappears at the border (or far away) only went out of view.
local function onCreatureDisappear(creature)
    if not tracked[creature:getId()] then
        return
    end
    if not creature:isPlayer() then
        local player = g_game.getLocalPlayer()
        local playerPos = player and player:getPosition()
        local pos = creature:getPosition()
        if playerPos and pos and pos.z == playerPos.z and math.abs(pos.x - playerPos.x) < 7 and
            math.abs(pos.y - playerPos.y) < 5 then
            gone[creature:getId()] = true
        end
    end
    scheduleRefresh()
end

local function onPartyShowStatusChange(creature, show)
    showStatus[creature:getId()] = show
    onCreatureCandidate(creature)
end

local function onOutfitChange(creature)
    local row = rows[creature:getId()]
    if row then
        row.creatureWidget:setOutfit(creature:getOutfit())
    end
end

local creatureEvents = {
    onShieldChange = onCreatureCandidate,
    onTypeChange = onCreatureCandidate, -- a creature that becomes a summon
    onAppear = onCreatureAppear,
    onDisappear = onCreatureDisappear,
    onHealthPercentChange = onCreatureUpdate,
    onManaPercentChange = onCreatureUpdate,
    onCreatureVocationChange = onCreatureUpdate,
    onPartyShowStatusChange = onPartyShowStatusChange,
    onOutfitChange = onOutfitChange
}

-- rows -----------------------------------------------------------------------

-- frames around the outfit and the name colour come from the component (TibiaBattleListEntry)
local function updateRowColor(row)
    row.isHovered = row.hovered == true
    row.isTarget = g_game.getAttackingCreature() == row.creature
    row.isFollowed = g_game.getFollowingCreature() == row.creature
    row:update()
end

local function onRowHoverChange(row, hovered)
    row.hovered = hovered
    updateRowColor(row)
end

local function onRowMouseRelease(row, mousePos, mouseButton)
    local creature = row.creature
    if (g_mouse.isPressed(MouseLeftButton) and mouseButton == MouseRightButton) or
        (g_mouse.isPressed(MouseRightButton) and mouseButton == MouseLeftButton) or
        (mouseButton == MouseLeftButton and g_keyboard.isShiftPressed()) then
        g_game.look(creature, true)
        return true
    elseif mouseButton == MouseRightButton then
        modules.game_interface.createThingMenu(mousePos, nil, nil, creature)
        return true
    elseif mouseButton == MouseLeftButton then
        if not creature:isLocalPlayer() then
            if g_game.getAttackingCreature() == creature then
                g_game.cancelAttack()
            else
                g_game.attack(creature)
            end
        end
        return true
    end
    return false
end

local function createRow()
    local row = g_ui.createWidget('TibiaBattleListEntryParty', panel)
    row.creatureWidget = row:getCreatureWidget()
    row.onHoverChange = onRowHoverChange
    row.onMouseRelease = onRowMouseRelease
    -- keep the right click for the creature menu, not the window menu
    row.onMousePress = function(_, _, mouseButton)
        return mouseButton == MouseRightButton
    end
    return row
end

local function getManaPercent(creature)
    if creature:isLocalPlayer() then
        local maxMana = creature:getMaxMana()
        return maxMana > 0 and math.floor(creature:getMana() * 100 / maxMana) or 100
    end
    local percent = creature:getManaPercent()
    return percent <= 100 and percent or nil -- 101 = never sent
end

local function updateRow(row, creature)
    if row.creature ~= creature then
        row.creature = creature
        row.creatureWidget:setOutfit(creature:getOutfit())
    end

    row:setName(creature:getName())
    row:updateSkull(creature:getSkull())
    row:updateShield(creature:isPlayer() and creature:getShield() or ShieldNone)

    -- the server stops the status outside the shared XP distance: both bars full in #707070
    row:setLifeBarPercent(creature:getHealthPercent())
    row:setManaPercent(creature:isPlayer() and getManaPercent(creature) or nil)
    row:setOutOfRange(showStatus[creature:getId()] == false)

    row:setHeight(creature:isPlayer() and PLAYER_HEIGHT or SUMMON_HEIGHT)
    updateRowColor(row)
end

local function removeRow(id)
    local row = rows[id]
    if not row then
        return
    end
    if row.hovered then
        row.creature:hideStaticSquare()
    end
    row:destroy()
    rows[id] = nil
end

local function removeAllRows()
    for id in pairs(rows) do
        removeRow(id)
    end
end

-- list -----------------------------------------------------------------------

local function passesFilters(creature)
    local filters = config.filters
    if not creature:isPlayer() then
        return not filters.hideSummons
    end
    if filters.hidePlayers then
        return false
    end
    for filter, method in pairs(VOCATION_FILTERS) do
        if filters[filter] and creature[method](creature) then
            return false
        end
    end
    return true
end

local function hasPosition(creature)
    local pos = creature:getPosition()
    return pos and pos.x ~= 65535
end

local function collect()
    local player = g_game.getLocalPlayer()
    if not player or not isPartyShield(player:getShield()) then
        return {}
    end
    track(player)

    local playerPos = player:getPosition()
    local entries = {}
    for id, record in pairs(tracked) do
        -- the server may resend a creature, which creates a new object
        local creature = g_map.getCreatureById(id) or record.creature
        record.creature = creature

        local listed = isCandidate(creature) and creature:getHealthPercent() > 0
        if listed and not creature:isPlayer() then
            listed = not gone[id] and showStatus[id] ~= false
        end

        if listed and passesFilters(creature) then
            local distance = math.huge
            if playerPos and hasPosition(creature) then
                local pos = creature:getPosition()
                distance = math.max(math.abs(pos.x - playerPos.x), math.abs(pos.y - playerPos.y)) +
                    math.abs(pos.z - playerPos.z) * 100
            end
            table.insert(entries, {
                id = id,
                creature = creature,
                age = record.age,
                distance = distance,
                health = creature:getHealthPercent(),
                name = creature:getName():lower()
            })
        end
    end

    local key, descending = unpack(SORTS[config.sort])
    table.sort(entries, function(a, b)
        if a[key] == b[key] then
            return a.age < b.age
        end
        if descending then
            return a[key] > b[key]
        end
        return a[key] < b[key]
    end)
    return entries
end

function refresh()
    if not window or not g_game.isOnline() then
        return
    end

    local entries = collect()
    local listed = {}
    for _, entry in ipairs(entries) do
        listed[entry.id] = true
    end
    for id in pairs(rows) do
        if not listed[id] then
            removeRow(id)
        end
    end

    for index, entry in ipairs(entries) do
        local row = rows[entry.id]
        if not row then
            row = createRow()
            rows[entry.id] = row
        end
        updateRow(row, entry.creature)
        if panel:getChildIndex(row) ~= index then
            panel:moveChildToIndex(row, index)
        end
    end
end

local function startCycle()
    if cycle then
        return
    end
    -- distance sorting, own mana, attack/follow colors
    cycle = cycleEvent(refresh, 500)
    refresh()
end

local function stopCycle()
    removeEvent(cycle)
    removeEvent(refreshEvent)
    cycle = nil
    refreshEvent = nil
end

local function isInParty()
    local player = g_game.getLocalPlayer()
    return player ~= nil and isPartyShield(player:getShield())
end

-- The 500 ms cycle only runs while the list is visible and the player is in a party;
-- out of a party one last refresh empties the list and the cycle stops
updateCycle = function()
    if window and window:isVisible() and g_game.isOnline() and isInParty() then
        startCycle()
    else
        if cycle then
            stopCycle()
        end
        -- also when the list comes back after the player left the party while it was hidden (no cycle then)
        if window and window:isVisible() then
            refresh()
        end
    end
end

-- window ---------------------------------------------------------------------

local function updateTitle()
    window:setCaption(config.name or tr('Party List'))
end

local function applyFilterPanel()
    local hidden = config.hidingFilters
    local minimized = window:isOn()
    local separator = window:getChildById('filterSeparator')
    filterPanel:setVisible(not hidden and not minimized)
    filterPanel:setHeight(hidden and 0 or 20)
    separator:setVisible(not hidden and not minimized)
    separator:setHeight(hidden and 0 or 2)
    separator:setMarginTop(hidden and 0 or 3)
    window:getChildById('toggleFilterButton'):setOn(not hidden)
    -- the scrollbar starts right below the header or the filters
    window:getChildById('miniwindowScrollBar'):setMarginTop(hidden and 16 or 42)
end

local function openEditNameDialog()
    local dialog = g_ui.displayUI('/game_battle/style/changeListName')
    local input = dialog:getChildById('newBattleListName')
    dialog:show()
    input:setText(config.name or '')
    input:focus()
    input:selectAll()

    local function accept()
        local name = input:getText():trim()
        config.name = #name > 0 and name or nil
        saveConfig()
        updateTitle()
        dialog:destroy()
    end

    dialog.buttonOk.onClick = accept
    dialog.onEnter = accept
    dialog.closeButton.onClick = function() dialog:destroy() end
    dialog.onEscape = function() dialog:destroy() end
end

local function showContextMenu(button)
    local menu = g_ui.createWidget('PartyListSubMenu')
    menu:setGameMenu(true)
    menu:getChildById('editName').onClick = function()
        menu:destroy()
        openEditNameDialog()
    end
    for id in pairs(SORTS) do
        local option = menu:getChildById(id)
        option:setChecked(config.sort == id)
        option.onCheckChange = function()
            config.sort = id
            saveConfig()
            menu:destroy()
            refresh()
        end
    end

    local pos = button:getPosition()
    menu:display({ x = pos.x + button:getWidth() / 2 - menu:getWidth(), y = pos.y + button:getHeight() / 2 })
    return true
end

local function setupWindow()
    window = g_ui.loadUI('partylist')
    panel = window:recursiveGetChildById('partyPanel')
    filterPanel = window:getChildById('filterPanel')

    -- the scrollbar stays visible even with an empty list
    window:getChildById('miniwindowScrollBar'):mergeStyle({ ['$!on'] = {} })
    -- recessed so the frame of the list area stays visible
    window:getChildById('miniwindowScrollBar'):setMarginRight(5)
    -- header: battlelist.qml in the party view (no secondary list button), header-buttons in partylist.otui
    window:getChildById('closeButton'):setTooltip(tr('Close party list'))
    window:getChildById('minimizeButton'):setTooltip(tr('Maximise or minimise window'))

    for _, id in ipairs(FILTERS) do
        local button = filterPanel:getChildById(id)
        -- battlelist.qml (also the party view): "Show %1" while the group is hidden, "Hide %1" while it is shown
        button.onCheckChange = function(widget)
            local text = modules.game_battle.getFilterTooltip(widget:getId(), widget:isChecked())
            if text then
                widget:setTooltip(text)
            end
        end
        button:setChecked(config.filters[id])
        button.onCheckChange(button)
        button.onClick = function()
            button:setChecked(not button:isChecked())
            config.filters[id] = button:isChecked()
            saveConfig()
            refresh()
        end
    end
    window:getChildById('contextMenuButton').onClick = showContextMenu
    window:getChildById('toggleFilterButton').onClick = function()
        config.hidingFilters = not config.hidingFilters
        saveConfig()
        applyFilterPanel()
    end
    window.onMousePress = function(_, mousePos, mouseButton)
        if mouseButton ~= MouseRightButton then
            return false
        end
        local menu = g_ui.createWidget('PopupMenu')
        menu:setGameMenu(true)
        menu:addOption(tr('Edit Name'), openEditNameDialog)
        menu:display(mousePos)
        return true
    end

    -- hidden without onClose (e.g. its panel was hidden): stop the cycle; shown again: restart it
    window.onVisibilityChange = function(widget, visible)
        UIMiniWindow.onVisibilityChange(widget, visible)
        if updateCycle then
            updateCycle()
        end
    end

    window:setContentMinimumHeight(60)
    -- the filter row is outside contentsPanel, so minimizing does not hide it
    window.onMinimize = applyFilterPanel
    window.onMaximize = applyFilterPanel
    window:setup()
    updateTitle()
    applyFilterPanel()
end

function onOpen()
    if toggleButton then
        toggleButton:setOn(true)
    end
    if g_game.isOnline() then
        -- the window is not marked visible yet inside onOpen
        addEvent(updateCycle)
    end
end

function onClose()
    if toggleButton then
        toggleButton:setOn(false)
    end
    stopCycle()
    removeAllRows()
end

-- tests only (tests/lua/fase5_battle_party_magias): the window and whether the 500 ms cycle runs
function getWindow()
    return window
end

function isCycleRunning()
    return cycle ~= nil
end

function isPartyListOpen()
    return window ~= nil and window:getParent() ~= nil and window:isVisible()
end

-- the refusal texts go to the status line (TGameActionSetStatusLine of client.exe)
local function showPartyListMessage(text)
    if modules.game_textmessage then
        modules.game_textmessage.displayFailureMessage(text)
    end
end

local function hasPremium()
    local player = g_game.getLocalPlayer()
    return player ~= nil and player:isPremium()
end

-- the party list needs Premium Time (battlelist_party_lenshelp, buttonbar_lenshelp_party) and counts in the limit
-- of battle lists (battlelist_party_can_not_open_more), client.en.qm 15.40
function canOpenPartyList(silent)
    if not hasPremium() then
        if not silent then
            showPartyListMessage(tr('You need to have Premium Time to use this feature.'))
        end
        return false
    end
    local battle = modules.game_battle
    if battle and battle.canOpenMoreBattleLists and not battle.canOpenMoreBattleLists() then
        if not silent then
            showPartyListMessage(tr('You cannot open the party list if there are too many battle lists open. Close a battle list first.'))
        end
        return false
    end
    return true
end

local function openWindow()
    if not window:getParent() then
        local container = modules.game_interface.findContentPanelAvailable(window, window:getMinimumHeight())
        if not container then
            return
        end
        container:addChild(window)
    end
    window:open()
end

function toggle()
    if toggleButton:isOn() then
        window:close()
        return
    end
    if not canOpenPartyList() then
        toggleButton:setOn(false)
        return
    end
    openWindow()
end

-- the list left open in the last session waits for the Premium Time (0x9F comes after the game start)
local reopenWhenPremium = false

local function closeSilently()
    window:close(true)
    window:setVisible(false)
    toggleButton:setOn(false)
end

function onPremiumChange(localPlayer, premium)
    if premium then
        if reopenWhenPremium then
            reopenWhenPremium = false
            if canOpenPartyList(true) then
                openWindow()
            end
        end
    elseif toggleButton:isOn() then
        closeSilently() -- the Premium Time ended
    end
end

-- BattleMonks hides itself when it is created offline
local function applyMonkButton()
    filterPanel:getChildById('hideMonks'):setVisible(true)
    filterPanel:setWidth(152)
end

local function scanSpectators()
    local player = g_game.getLocalPlayer()
    if not player or not player:getPosition() then
        return
    end
    for _, creature in ipairs(g_map.getSpectators(player:getPosition(), true)) do
        if isCandidate(creature) then
            track(creature)
        end
    end
end

function onGameStart()
    applyMonkButton()
    window:setupOnStart()
    -- closed unless the character left it open; open only with Premium Time and within the limit of lists
    reopenWhenPremium = false
    if window:getSettings('closed') ~= false then
        closeSilently()
    elseif not canOpenPartyList(true) then
        reopenWhenPremium = not hasPremium()
        closeSilently()
    end
    scanSpectators()
end

function onGameEnd()
    reopenWhenPremium = false
    stopCycle()
    removeAllRows()
    tracked = {}
    showStatus = {}
    gone = {}
    lastAge = 0
    toggleButton:setOn(false)
    window:setParent(nil, true)
end

function init()
    loadConfig()
    toggleButton = modules.game_mainpanel.addToggleButton('partyListButton', tr('Party List'),
        '/images/options/button_partylist', toggle, false, 4)
    toggleButton:setOn(false)
    setupWindow()

    Keybind.new('Windows', 'Show/hide party list', '', '')
    Keybind.bind('Windows', 'Show/hide party list', { { type = KEY_DOWN, callback = toggle } })

    connect(Creature, creatureEvents)
    connect(g_game, { onGameStart = onGameStart, onGameEnd = onGameEnd })
    connect(LocalPlayer, { onPremiumChange = onPremiumChange })

    if g_game.isOnline() then
        onGameStart()
    end
end

function terminate()
    disconnect(Creature, creatureEvents)
    disconnect(g_game, { onGameStart = onGameStart, onGameEnd = onGameEnd })
    disconnect(LocalPlayer, { onPremiumChange = onPremiumChange })
    Keybind.delete('Windows', 'Show/hide party list')

    stopCycle()
    removeAllRows()
    tracked = {}
    showStatus = {}
    gone = {}

    window:destroy()
    toggleButton:destroy()
    window, toggleButton, panel, filterPanel = nil, nil, nil, nil
end

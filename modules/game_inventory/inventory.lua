local iconTopMenu = nil

local inventoryShrink = false

-- one for each panel (normal and shrunk), both always on the same mode
local pvpModeRadioGroups = {}
local monkMirrorItem = nil

local function getInventoryUi()
    if inventoryShrink then
        return inventoryController.ui.offPanel
    end

    return inventoryController.ui.onPanel
end

local getSlotPanelBySlot = {
    [InventorySlotHead] = function(ui) return ui.helmet, ui.helmet.helmet end,
    [InventorySlotNeck] = function(ui) return ui.amulet, ui.amulet.amulet end,
    [InventorySlotBack] = function(ui) return ui.backpack, ui.backpack.backpack end,
    [InventorySlotBody] = function(ui) return ui.armor, ui.armor.armor end,
    [InventorySlotRight] = function(ui) return ui.shield, ui.shield.shield end,
    [InventorySlotLeft] = function(ui) return ui.sword, ui.sword.sword end,
    [InventorySlotLeg] = function(ui) return ui.legs, ui.legs.legs end,
    [InventorySlotFeet] = function(ui) return ui.boots, ui.boots.boots end,
    [InventorySlotFinger] = function(ui) return ui.ring, ui.ring.ring end,
    [InventorySlotAmmo] = function(ui) return ui.tools, ui.tools.tools end
}

local function isPlayerMonk()
    local player = g_game.getLocalPlayer()
    if not player then
        return false
    end
    return player:isMonk()
end

local function updateMonkMirrorItem(leftItem)
    if inventoryShrink then
        return
    end

    local ui = getInventoryUi()
    if not ui or not ui.shield or not ui.shield.item then
        return
    end

    local shieldSlot = ui.shield
    local shieldItemWidget = shieldSlot.item

    if not isPlayerMonk() then
        if monkMirrorItem then
            monkMirrorItem = nil
        end
        return
    end

    local player = g_game.getLocalPlayer()
    local realShieldItem = player and player:getInventoryItem(InventorySlotRight)

    if realShieldItem then
        monkMirrorItem = nil
        return
    end

    if leftItem then
        monkMirrorItem = leftItem
        shieldItemWidget:setItem(leftItem)
        shieldItemWidget:setOpacity(0.5)
        shieldItemWidget:setDraggable(false)
        shieldItemWidget:setEnabled(false)
        shieldItemWidget:setFlipDirection(FlipDirection.Horizontal)
        shieldSlot.shield:setEnabled(false)
    else
        monkMirrorItem = nil
        shieldItemWidget:setItem(nil)
        shieldItemWidget:setOpacity(1.0)
        shieldItemWidget:setDraggable(true)
        shieldItemWidget:setEnabled(true)
        shieldItemWidget:setFlipDirection(FlipDirection.None)
        shieldSlot.shield:setEnabled(true)
        if shieldItemWidget.tier then
            shieldItemWidget.tier:setVisible(false)
        end
    end
end


local function walkEvent()
    if modules.client_options.getOption('autoChaseOverride') then
        if g_game.isAttacking() and g_game.getChaseMode() == ChaseOpponent then
            selectPosture('stand', false)
        end
    end
end

-- true while the buttons are being set from the game state: their callbacks must not send anything back
local syncingCombatControls = false

local PVP_MODE_BOXES = {
    [PVPWhiteDove] = 'whiteDoveBox',
    [PVPWhiteHand] = 'whiteHandBox',
    [PVPYellowHand] = 'yellowHandBox',
    [PVPRedFist] = 'redFistBox'
}

-- CombatControls.qml buttonSecureMode: tooltipText combatpanel_secure_mode_on, tooltipTextChecked _off (client.en.qm)
SECURE_MODE_TOOLTIPS = {
    on = 'Secure Mode On: You are able to attack only those players\nyour expert mode allows. You risk skulls and protection zone\nblocks depending on your active expert mode.',
    off = 'Secure Mode Off: You are able to attack someone by targeting,\nregardless of your expert mode. You risk white, red and black\nskulls as well as a protection zone block.'
}

local function getPanels()
    return { inventoryController.ui.onPanel, inventoryController.ui.offPanel }
end

local mirroringExpertMode = false

-- the hand buttons are only shown while expert mode is on
local function showPvpModeBoxes(visible)
    for _, panel in ipairs(getPanels()) do
        for _, boxId in pairs(PVP_MODE_BOXES) do
            panel[boxId]:setVisible(visible)
        end
    end
end

-- marks the mode in the two panels, without sending it
local function selectPvpModeBox(boxId)
    for index, panel in ipairs(getPanels()) do
        local group, box = pvpModeRadioGroups[index], panel[boxId]
        if group and group:getSelectedWidget() ~= box then
            group:selectWidget(box, true)
        end
    end
end

local function setPvpIcon(pvpAllowed)
    -- official icons: white hand = secure mode, red fist = PvP allowed
    inventoryController.ui.onPanel.pvp.icon:setImageSource(pvpAllowed and '/images/game/combatmodes/icon-normal-mode' or
        '/images/game/combatmodes/icon-secure-mode')
    -- the button is checked while secure mode is off
    local tooltip = tr(pvpAllowed and SECURE_MODE_TOOLTIPS.off or SECURE_MODE_TOOLTIPS.on)
    for _, panel in ipairs({ inventoryController.ui.onPanel, inventoryController.ui.offPanel }) do
        if panel.pvp then
            panel.pvp:setTooltip(tooltip)
        end
    end
end

-- CombatControls.qml buttonExpert: enabled only where the server allows Expert Mode (Open PvP, 2nd bool of 0x17);
-- elsewhere it stays in place, disabled with rcc button-expert-disabled, and unchecked (onEnabledChanged), so the
-- hand buttons stay hidden. Unchecking here only mirrors the state: nothing is sent.
function applyExpertModeAvailability(available)
    local ui = inventoryController.ui
    if not ui then
        return
    end
    for _, panel in ipairs({ ui.onPanel, ui.offPanel }) do
        local expert = panel.expert
        if expert then
            expert:show()
            expert:setEnabled(available and true or false)
            if not available and expert:isChecked() then
                syncingCombatControls = true
                local ok, err = pcall(expert.setChecked, expert, false)
                syncingCombatControls = false
                assert(ok, err)
            end
        end
    end
end

-- Shows the secure mode and the PvP mode the game has now (0xA7 at login and on change, LastCombatControls, own
-- clicks), without sending them again.
local function syncCombatControls()
    if syncingCombatControls or not inventoryController.ui then
        return
    end
    syncingCombatControls = true
    local ok, err = pcall(function()
        local pvpAllowed = not g_game.isSafeFight()
        for _, panel in ipairs({ inventoryController.ui.onPanel, inventoryController.ui.offPanel }) do
            if panel.pvp and panel.pvp:isChecked() ~= pvpAllowed then
                panel.pvp:setChecked(pvpAllowed)
            end
        end
        setPvpIcon(pvpAllowed)

        selectPvpModeBox(PVP_MODE_BOXES[g_game.getPVPMode()] or 'whiteDoveBox')
    end)
    syncingCombatControls = false
    if not ok then
        g_logger.error('inventory: syncCombatControls: ' .. tostring(err))
    end
end

local function combatEvent()
    if g_game.getChaseMode() == ChaseOpponent then
        selectPosture('follow', true)
    else
        selectPosture('stand', true)
    end
    syncCombatControls()
end

local function inventoryEvent(player, slot, item, oldItem)
    if inventoryShrink then
        return
    end

    local ui = getInventoryUi()
    local getSlotInfo = getSlotPanelBySlot[slot]
    if not getSlotInfo then
        return
    end

    if slot == InventorySlotRight and isPlayerMonk() and not item and monkMirrorItem then
        return
    end

    if slot == InventorySlotRight and item then
        local slotPanel, toggler = getSlotInfo(ui)
        slotPanel.item:setOpacity(1.0)
        slotPanel.item:setDraggable(true)
        slotPanel.item:setEnabled(true)
        slotPanel.item:setFlipDirection(FlipDirection.None)
        monkMirrorItem = nil
    end

    local slotPanel, toggler = getSlotInfo(ui)

    slotPanel.item:setItem(item)
    -- loot/obtain container and wrapped item marker, as in the container slots (inventory.qml ContainerSlot)
    if modules.game_containers and modules.game_containers.updateSlotMarker then
        modules.game_containers.updateSlotMarker(slotPanel.item, item)
    end
    toggler:setEnabled(not item)
    slotPanel.item:setWidth(34)
    slotPanel.item:setHeight(34)
    
    slotPanel.item:setShowDuration(modules.client_options.getOption('showExpiryInInvetory'))
    slotPanel.item:setShowCharges(modules.client_options.getOption('showExpiryInInvetory'))
    ItemsDatabase.setTier(slotPanel.item, item)

    if slot == InventorySlotLeft then
        if item and modules.game_proficiency then
            g_game.sendWeaponProficiencyAction(WeaponProficiency.WEAPON_PROFICIENCY_ITEM_INFO, item:getId())
            modules.game_proficiency.updateTopBarProficiency()
        end
        updateMonkMirrorItem(item)
    end
end

local function onSoulChange(localPlayer, soul)
    local ui = getInventoryUi()
    if not localPlayer then
        return
    end
    if not soul then
        return
    end

    if ui.soulPanel and ui.soulPanel.soul then
        ui.soulPanel.soul:setText(soul)
    end

    if ui.soulAndCapacity and ui.soulAndCapacity.soul then
        ui.soulAndCapacity.soul:setText(soul)
    end
end

-- ------------------------------------------------------------------ capacity warning (inventory.qml)

CAPACITY_WARNING_INTERVAL = 2 * 60 -- TWO_MINUTES, in seconds
CAPACITY_WARNING_WIDTH = 176 -- TibiaStyle.sidebarWidth
CAPACITY_WARNING_TEXT1 = 'Capacity exceeded.\nYou cannot loot items that are too heavy' -- inventory_capacity_warning1
CAPACITY_WARNING_TEXT2 = 'Sell or drop items to free up capacity' -- inventory_capacity_warning2

local capacityWarning = nil
local capacityWarningEvent = nil
local lastCapacityWarning = 0 -- 0: not shown in this session
local lastFreeCapacity = nil

function getCapacityWarning()
    return capacityWarning
end

local function capacityWarningField()
    local ui = getInventoryUi()
    return ui and (ui.capacityPanel or ui.soulAndCapacity)
end

-- under the capacity box, kept inside the game window (the official repositions it every 100 ms)
local function placeCapacityWarning()
    local field = capacityWarningField()
    if not capacityWarning or not field then
        return
    end
    local root = capacityWarning:getParent()
    local x = math.max(0, math.min(field:getX(), root:getWidth() - capacityWarning:getWidth()))
    local y = math.max(0, math.min(field:getY() + field:getHeight(), root:getHeight() - capacityWarning:getHeight()))
    UITooltipTemplate.moveTo(capacityWarning, x, y)
end

local function setCapacityWarningText(text)
    local field = capacityWarningField()
    if not capacityWarning or not field then
        return
    end
    capacityWarning:showUnder(field, tr(text), CAPACITY_WARNING_WIDTH)
    placeCapacityWarning()
end

function hideCapacityWarning()
    if capacityWarningEvent then
        removeEvent(capacityWarningEvent)
        capacityWarningEvent = nil
    end
    if capacityWarning then
        capacityWarning:destroy()
        capacityWarning = nil
    end
end

-- onShowCapacityWarning: at most once every two minutes; the first click shows the second text, the next one closes
function showCapacityWarning()
    local now = g_clock.seconds()
    if lastCapacityWarning > 0 and lastCapacityWarning + CAPACITY_WARNING_INTERVAL >= now then
        return false
    end
    local field = capacityWarningField()
    if not field then
        return false
    end
    lastCapacityWarning = now
    hideCapacityWarning()

    capacityWarning = g_ui.createWidget('CapacityWarningTooltip', g_ui.getRootWidget())
    capacityWarning:setId('capacityWarning')
    capacityWarning.isFirstCapacityWarning = true
    capacityWarning.onClick = function(self)
        if self.isFirstCapacityWarning then
            self.isFirstCapacityWarning = false
            setCapacityWarningText(CAPACITY_WARNING_TEXT2)
        else
            hideCapacityWarning()
        end
        return true
    end
    setCapacityWarningText(CAPACITY_WARNING_TEXT1)
    capacityWarningEvent = cycleEvent(placeCapacityWarning, 100)
    return true
end

-- onGamesessionDisconnected
function resetCapacityWarning()
    lastCapacityWarning = 0
    lastFreeCapacity = nil
    hideCapacityWarning()
end

-- ASSUMED(15.40): the trigger of onShowCapacityWarning is in client.exe; here it is the free capacity reaching 0
-- and the "too heavy" cancel messages of looting and moving (Canary: "... too heavy for you to carry.")
function checkCapacityWarning(freeCapacity)
    local wasFree = lastFreeCapacity == nil or lastFreeCapacity > 0
    lastFreeCapacity = freeCapacity
    if freeCapacity <= 0 and wasFree then
        return showCapacityWarning()
    end
    return false
end

function onCapacityTextMessage(mode, text)
    if type(text) == 'string' and text:find('too heavy for you to carry', 1, true) then
        showCapacityWarning()
    end
end

local function onFreeCapacityChange(player, freeCapacity)
    if not player then
        return
    end

    if not freeCapacity then
        return
    end
    if g_game.isOnline() then
        checkCapacityWarning(freeCapacity)
    end
    -- whole number, as the official client; the box fits 4 digits, so from 10000 on it is shortened ("50k")
    freeCapacity = math.floor(freeCapacity)
    if freeCapacity > 9999 then
        freeCapacity = math.min(999, math.floor(freeCapacity / 1000)) .. "k"
    end
    local ui = getInventoryUi()
    if ui.capacityPanel and ui.capacityPanel.capacity then
        ui.capacityPanel.capacity:setText(freeCapacity)
    end
    if ui.soulAndCapacity and ui.soulAndCapacity.capacity then
        ui.soulAndCapacity.capacity:setText(freeCapacity)
    end
end

function getIconsPanelOn()
    return inventoryController.ui.onPanel.icons
end

function getIconsPanelOff()
    return inventoryController.ui.offPanel.icons
end

local function refreshInventory_panel()
    local player = g_game.getLocalPlayer()
    if player then
        onSoulChange(player, player:getSoul())
        onFreeCapacityChange(player, player:getFreeCapacity())
    end
    if inventoryShrink then
        return
    end

    for i = InventorySlotFirst, InventorySlotPurse do
        if g_game.isOnline() then
            inventoryEvent(player, i, player:getInventoryItem(i))
        else
            inventoryEvent(player, i, nil)
        end
    end
end

local function refreshInventorySizes()
    if inventoryShrink then
        inventoryController.ui:setOn(false)
        inventoryController.ui.onPanel:hide()
        inventoryController.ui.offPanel:show()
    else
        inventoryController.ui:setOn(true)
        inventoryController.ui.onPanel:show()
        inventoryController.ui.offPanel:hide()
        refreshInventory_panel()
    end
    combatEvent()
    walkEvent()
    modules.game_mainpanel.reloadMainPanelSizes()
end

function onSetChaseMode(self, selectedChaseModeButton)
    if selectedChaseModeButton == nil then
        return
    end
    
    local buttonId = selectedChaseModeButton:getId()
    local chaseMode
    if buttonId == 'followPosture' then
        chaseMode = ChaseOpponent
    else
        chaseMode = DontChase
    end
    g_game.setChaseMode(chaseMode)
end

inventoryController = Controller:new()
inventoryController:setUI('inventory', modules.game_interface.getMainRightPanel())
-- the client has no fight mode buttons: the posture buttons take their column,
-- as in the official client
local function placeCombatControls()
    local onPanel = inventoryController.ui.onPanel
    local offPanel = inventoryController.ui.offPanel

    -- right column: 42px wide (measured on the 15.40 client)
    onPanel.standPosture:setMarginRight(30)
    onPanel.pvp:addAnchor(AnchorLeft, 'standPosture', AnchorLeft)
    onPanel.pvp:setWidth(42)
    onPanel.stop:addAnchor(AnchorLeft, 'standPosture', AnchorLeft)
    onPanel.stop:setWidth(42)

    -- shrunk panel, positions measured on the 15.40 client from the top left corner of the "+" button:
    -- Cap/Soul box 32x44 at x=14, the three 20px buttons side by side from x=48, expert button at y=30,
    -- blessings button, condition bar (x=14..107) and Stop (x=118..159) on the same row at y=44
    local function place(widget, x, y)
        widget:breakAnchors()
        widget:addAnchor(AnchorTop, 'changeSize', AnchorTop)
        widget:addAnchor(AnchorLeft, 'changeSize', AnchorLeft)
        widget:setMarginTop(y)
        widget:setMarginLeft(x)
        widget:setMarginRight(0)
        widget:setMarginBottom(0)
    end

    place(offPanel.soulAndCapacity, 14, 0)
    offPanel.soulAndCapacity:setWidth(32)
    place(offPanel.standPosture, 48, 0)
    place(offPanel.followPosture, 68, 0)
    place(offPanel.pvp, 88, 0)
    place(offPanel.expert, 0, 30)
    place(offPanel.blessings, 0, 44)
    place(offPanel.icons, 14, 44)
    offPanel.icons:setSize({ width = 94, height = 13 })
    offPanel.icons:setPadding(2)
    place(offPanel.stop, 118, 44)
    offPanel.stop:setSize({ width = 42, height = 13 })
    -- CombatControls.qml pvpControls: two 20px columns, 2 and 3px apart, against the right side
    place(offPanel.whiteDoveBox, 118, 0)
    place(offPanel.whiteHandBox, 140, 0)
    place(offPanel.yellowHandBox, 118, 23)
    place(offPanel.redFistBox, 140, 23)
end

-- official minimizedInventoryDropArea: slotDragDropped(0). ASSUMED(15.40): slot 0 goes in the move packet as the
-- inventory position, "any place" (the Canary calls it "drop to capacity window")
local function dropOnShrunkInventory(_, item)
    local anywhere = { x = 65535, y = InventorySlotOther, z = 0 }
    if item:getCount() > 1 then
        modules.game_interface.moveStackableItem(item, anywhere)
    else
        g_game.move(item, anywhere, 1)
    end
end

function inventoryController:onInit()
    inventoryController.ui.offPanel.soulAndCapacity.dropArea.onObjectDropped = dropOnShrunkInventory
    refreshInventory_panel()
    local ui = getInventoryUi()

    connect(inventoryController.ui.onPanel.pvp, {
        onCheckChange = onSetSafeFight
    })
    connect(inventoryController.ui.offPanel.pvp, {
        onCheckChange = onSetSafeFight
    })
    for index, panel in ipairs(getPanels()) do
        connect(panel.expert, {
            onCheckChange = expertMode
        })
        local group = UIRadioGroup.create()
        for _, boxId in pairs(PVP_MODE_BOXES) do
            group:addWidget(panel[boxId])
        end
        connect(group, {
            onSelectionChange = onSetPVPMode
        })
        pvpModeRadioGroups[index] = group
    end

    -- Register player events at module init (connected at startup, before any
    -- login). If registered in onGameStart (deferred via addEvent), the login
    -- packet burst can win the race against the connection: LuaObject::callLuaField
    -- negative-caches "no handler" per object/field and never calls Lua again for
    -- that event, leaving the inventory frozen for the whole session (stale slot
    -- widgets + "Sorry, not possible" when dragging them).
    inventoryController:registerEvents(LocalPlayer, {
        onInventoryChange = inventoryEvent,
        onSoulChange = onSoulChange,
        onFreeCapacityChange = onFreeCapacityChange
    })
    registerCombatKeybinds()
end

function inventoryController:onGameStart()
    local player = g_game.getLocalPlayer()
    if player then
        local char = g_game.getCharacterName()
        local lastCombatControls = g_settings.getNode('LastCombatControls')
        if not table.empty(lastCombatControls) then
            if lastCombatControls[char] then
                g_game.setChaseMode(lastCombatControls[char].chaseMode)
                g_game.setSafeFight(lastCombatControls[char].safeFight)
                if lastCombatControls[char].pvpMode then
                    g_game.setPVPMode(lastCombatControls[char].pvpMode)
                end
            end
        end
    end
    syncCombatControls()
    -- LocalPlayer events are registered in onInit (see note there).
    inventoryController:registerEvents(g_game, {
        onWalk = walkEvent,
        onAutoWalk = walkEvent,
        onChaseModeChange = combatEvent,
        onSafeFightChange = combatEvent,
        onPVPModeChange = combatEvent,
        onTextMessage = onCapacityTextMessage
    }):execute()

    inventoryShrink = g_settings.getBoolean('mainpanel_shrink_inventory')
    refreshInventorySizes()
    refreshInventory_panel()

    inventoryController.ui.offPanel.blessings:show()
    inventoryController.ui.onPanel.blessings:show()
    -- Expert Mode exists only in Open PvP: the server says so in the 2nd bool of 0x17; the button stays visible and
    -- disabled in the other world types (CombatControls.qml enabled: exportModeButtonEnable)
    local showPVPMode = g_game.getExpertPvpMode()
    applyExpertModeAvailability(showPVPMode)
    inventoryController.ui.onPanel.purseButton:setVisible(true)

    showPvpModeBoxes(showPVPMode and inventoryController.ui.onPanel.expert:isChecked())

    placeCombatControls()

    if isPlayerMonk() and player then
        local leftItem = player:getInventoryItem(InventorySlotLeft)
        if leftItem then
            updateMonkMirrorItem(leftItem)
        end
    end
end

function inventoryController:onGameEnd()
    monkMirrorItem = nil
    resetCapacityWarning()

    local lastCombatControls = g_settings.getNode('LastCombatControls')
    if not lastCombatControls then
        lastCombatControls = {}
    end
    local player = g_game.getLocalPlayer()
    if player then
        local char = g_game.getCharacterName()
        lastCombatControls[char] = {
            chaseMode = g_game.getChaseMode(),
            safeFight = g_game.isSafeFight()
        }
        lastCombatControls[char].pvpMode = g_game.getPVPMode()
        g_settings.setNode('LastCombatControls', lastCombatControls)
    end
    toggleAdventurerStyle(false)
end

function inventoryController:onTerminate()
    hideCapacityWarning()
    unregisterCombatKeybinds()
    if iconTopMenu then
        iconTopMenu:destroy()
        iconTopMenu = nil
    end
    for _, group in ipairs(pvpModeRadioGroups) do
        disconnect(group, {
            onSelectionChange = onSetPVPMode
        })
        group:destroy()
    end
    pvpModeRadioGroups = {}
end

function onSetSafeFight(self, checked)
    if syncingCombatControls then
        return
    end
    if not checked then
        inventoryController.ui.onPanel.pvp:setChecked(false)
        inventoryController.ui.offPanel.pvp:setChecked(false)
      else
        inventoryController.ui.onPanel.pvp:setChecked(true)  
        inventoryController.ui.offPanel.pvp:setChecked(true)  
      end
    setPvpIcon(checked)
    g_game.setSafeFight(not checked)
    if not checked then
        g_game.cancelAttack()
    end
end

function selectPosture(key, ignoreUpdate)
    local ui = getInventoryUi()
    if key == 'stand' then
        ui.standPosture:setEnabled(false)
        ui.followPosture:setEnabled(true)
        if not ignoreUpdate then
            g_game.setChaseMode(DontChase)
        end
    elseif key == 'follow' then
        ui.standPosture:setEnabled(true)
        ui.followPosture:setEnabled(false)
        if not ignoreUpdate then
            g_game.setChaseMode(ChaseOpponent)
        end
    end
end

-- expertModeEnabled of CombatControls.qml belongs to the two panels: their buttons and hand buttons go together
function expertMode(self, checked)
    if mirroringExpertMode then
        return
    end
    mirroringExpertMode = true
    for _, panel in ipairs(getPanels()) do
        if panel.expert:isChecked() ~= checked then
            panel.expert:setChecked(checked)
        end
    end
    mirroringExpertMode = false
    showPvpModeBoxes(checked)

    -- 15.40 (client.exe), CombatControls.qml: turning Expert Mode off asks for the dove (0xA0 with PvP mode 0)
    if checked == false and not syncingCombatControls then
        g_game.setPVPMode(PVPWhiteDove)
        selectPvpModeBox('whiteDoveBox')
    end
end

function onSetPVPMode(self, selectedPVPButton)
    if selectedPVPButton == nil or syncingCombatControls then
        return
    end

    local buttonId = selectedPVPButton:getId()
    local pvpMode = PVPWhiteDove

    if buttonId == 'whiteDoveBox' then
        pvpMode = PVPWhiteDove
    elseif buttonId == 'whiteHandBox' then
        pvpMode = PVPWhiteHand
    elseif buttonId == 'yellowHandBox' then
        pvpMode = PVPYellowHand
    elseif buttonId == 'redFistBox' then
        pvpMode = PVPRedFist
    end
    selectPvpModeBox(buttonId)
    g_game.setPVPMode(pvpMode)
end

-- ------------------------------------------------------------------ combat hotkeys
-- client.en.qm: "Combat: Toggle Secure Mode", "PvP Mode: Set to Dove|White Hand|Yellow Hand|Red Fist" (no default key).
-- They press the same buttons, so the request is the usual 0xA0 of the combat controls.

COMBAT_KEYBINDS = {
    { category = 'Combat', action = 'Toggle Secure Mode', callback = function() toggleSecureMode() end },
    { category = 'PvP Mode', action = 'Set to Dove', callback = function() setPvpModeHotkey(PVPWhiteDove) end },
    { category = 'PvP Mode', action = 'Set to White Hand', callback = function() setPvpModeHotkey(PVPWhiteHand) end },
    { category = 'PvP Mode', action = 'Set to Yellow Hand', callback = function() setPvpModeHotkey(PVPYellowHand) end },
    { category = 'PvP Mode', action = 'Set to Red Fist', callback = function() setPvpModeHotkey(PVPRedFist) end }
}

function toggleSecureMode()
    if not g_game.isOnline() or not inventoryController.ui then
        return false
    end
    local button = getInventoryUi().pvp
    if not button or not button:isEnabled() then
        return false
    end
    -- onSetSafeFight sends it, keeps both panels in step and cancels the attack when secure mode comes back
    button:setChecked(not button:isChecked())
    return true
end

-- ASSUMED(15.40): the PvP modes exist only where Expert Mode does (Open PvP, 2nd bool of 0x17); a hand or the fist
-- turns Expert Mode on first, as the hand buttons are only shown with it
function setPvpModeHotkey(mode)
    if not g_game.isOnline() or not g_game.getExpertPvpMode() or not pvpModeRadioGroup then
        return false
    end
    local onPanel = inventoryController.ui.onPanel
    local box = onPanel[PVP_MODE_BOXES[mode] or '']
    if not box then
        return false
    end
    if mode ~= PVPWhiteDove and not onPanel.expert:isChecked() then
        onPanel.expert:setChecked(true)
    end
    if pvpModeRadioGroup:getSelectedWidget() ~= box then
        pvpModeRadioGroup:selectWidget(box) -- onSetPVPMode sends the mode
    end
    return true
end

function registerCombatKeybinds()
    for _, keybind in ipairs(COMBAT_KEYBINDS) do
        Keybind.new(keybind.category, keybind.action, '', '')
        Keybind.bind(keybind.category, keybind.action, { {
            type = KEY_DOWN,
            callback = keybind.callback
        } })
    end
end

function unregisterCombatKeybinds()
    for _, keybind in ipairs(COMBAT_KEYBINDS) do
        Keybind.delete(keybind.category, keybind.action)
    end
end

function changeInventorySize()
    inventoryShrink = not inventoryShrink
    g_settings.set('mainpanel_shrink_inventory', inventoryShrink)
    refreshInventorySizes()
    modules.game_mainpanel.reloadMainPanelSizes()
    local player = g_game.getLocalPlayer()
    if player and g_game.isOnline() then
        onFreeCapacityChange(player, player:getFreeCapacity())
        onSoulChange(player, player:getSoul())
    end
end

-- the widget that holds the item of an inventory slot (InventorySlot...)
function getSlotWidget(slot)
    local getSlotInfo = getSlotPanelBySlot[slot]
    return getSlotInfo and (getSlotInfo(getInventoryUi()))
end

function getSlot5()
    return inventoryController.ui.onPanel.shield
end

function reloadInventory()
    if inventoryShrink then
        return
    end

    for slot, getSlotInfo in pairs(getSlotPanelBySlot) do
        local ui = getInventoryUi()
        local slotPanel, toggler = getSlotInfo(ui)
        if slotPanel then
            local player = g_game.getLocalPlayer()
            if player then
                inventoryEvent(player, slot, player:getInventoryItem(slot))
            end
        end
    end
end

function extendedView(extendedView)
    if extendedView then
        if not iconTopMenu then
            iconTopMenu = modules.client_topmenu.addTopRightToggleButton('inventory', tr('Show inventory'),
                '/images/topbuttons/inventory', toggle)
            iconTopMenu:setOn(inventoryController.ui:isVisible())
            inventoryController.ui:setBorderColor('black')
            inventoryController.ui:setBorderWidth(2)
        end
    else
        if iconTopMenu then
            iconTopMenu:destroy()
            iconTopMenu = nil
        end
        inventoryController.ui:setBorderColor('alpha')
        inventoryController.ui:setBorderWidth(0)
        local mainRightPanel = modules.game_interface.getMainRightPanel()
        if not mainRightPanel:hasChild(inventoryController.ui) then
            mainRightPanel:insertChild(3, inventoryController.ui)
        end
        inventoryController.ui:show()
    end
    inventoryController.ui:setFreeMoving(extendedView)

end

function toggle()
    if iconTopMenu:isOn() then
        inventoryController.ui:hide()
        iconTopMenu:setOn(false)
    else
        inventoryController.ui:show()
        iconTopMenu:setOn(true)
    end
end

function toggleAdventurerStyle(hasBlessing)
    -- the slots only exist in the expanded panel (the shrunk one made this fail on logout and on unload)
    local ui = inventoryController.ui.onPanel
    for slot, getSlotInfo in pairs(getSlotPanelBySlot) do
        local slotPanel, toggler = getSlotInfo(ui)
        if slotPanel then
            slotPanel:setOn(hasBlessing)
        end
    end
end

function getButtonBlessings()
    return getInventoryUi().blessings
end

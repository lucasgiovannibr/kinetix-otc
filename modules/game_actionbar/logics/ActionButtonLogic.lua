-- /*=============================================
-- =            util             =
-- =============================================*/
--- checks if string is empty
local function string_empty(str)
    return #str == 0
end

--- Gets a button widget by ID
local function getButtonById(id)
    if not id then
        return nil
    end
    for _, actionbar in pairs(actionBars) do
        for _, button in pairs(actionbar.tabBar:getChildren()) do
            if button:getId() == id then
                return button
            end
        end
    end
    return nil
end

--- Checks if a button is empty
local function buttonIsEmpty(button)
    return button.item:getItemId() == 0 and string_empty(button.item.text:getText()) and
               string_empty(button.item.text:getImageSource())
end

-- used by the Magical Archive: writes the spell on the first free button
function assignSpellToFreeButton(words)
    for _, actionbar in ipairs(activeActionBars) do
        for _, button in ipairs(actionbar.tabBar:getChildren()) do
            if button:isVisible() and buttonIsEmpty(button) then
                local barId, buttonId = button:getId():match("(%d+)%.(%d+)")
                ApiJson.createOrUpdateText(tonumber(barId), tonumber(buttonId), words, true)
                updateButton(button)
                return true
            end
        end
    end
    modules.game_textmessage.displayFailureMessage(tr('There is no free button on the action bars.'))
    return false
end
-- Spells dragged from other windows (Spell List): the button under the mouse, if it can take one
local spellDropButton = nil

local function spellDropTarget(mousePos)
    local widget = gameRootPanel and gameRootPanel:recursiveGetChildByPos(mousePos, false)
    while widget and widget:getParent() and widget:getParent():getId() ~= 'tabBar' do
        widget = widget:getParent()
    end
    if not widget or not widget:getParent() or not widget:isVisible() then
        return nil
    end
    local barId, buttonId = widget:getId():match("^(%d+)%.(%d+)$")
    if not barId or ApiJson.isBarLocked(tonumber(barId)) then
        return nil
    end
    return widget, tonumber(barId), tonumber(buttonId)
end

function clearSpellDropHighlight()
    if spellDropButton and not spellDropButton:isDestroyed() then
        spellDropButton:setBorderWidth(0)
        spellDropButton:setBorderColor('alpha')
    end
    spellDropButton = nil
end

function highlightSpellDrop(mousePos)
    clearSpellDropHighlight()
    spellDropButton = spellDropTarget(mousePos)
    if spellDropButton then
        spellDropButton:setBorderWidth(1)
        spellDropButton:setBorderColor('white')
    end
end

-- writes the spell on the button under the mouse, replacing what it had
function dropSpell(mousePos, words)
    clearSpellDropHighlight()
    local button, barId, buttonId = spellDropTarget(mousePos)
    if not button then
        return false
    end
    if button.item then
        removeCooldown(button)
    end
    ApiJson.createOrUpdateText(barId, buttonId, words, true)
    updateButton(button)
    return true
end

--- Gets the name of an action type
function getActionName(actionType)
    for k, v in pairs(UseTypes) do
        if v == actionType then
            return k
        end
    end
end

local function resolveMultiUseType(useType)
    if type(useType) == "string" and tonumber(useType) == nil then
        return useType
    end
    return getActionName(tonumber(useType) or useType) or "Use"
end

function hasMultiActions(multiActions)
    if type(multiActions) ~= "table" then
        return false
    end
    for i = 1, 3 do
        if type(multiActions[i]) == "table" and not table.empty(multiActions[i]) then
            return true
        end
    end
    return false
end

--- Persists a single multi-action slot to ApiJson
function persistMultiSlot(barId, buttonId, slotIndex, slotData)
    if not slotData or table.empty(slotData) then
        ApiJson.removeMultiAction(barId, buttonId, slotIndex)
        return
    end
    if slotData["chatText"] then
        ApiJson.createOrUpdateMultiText(barId, buttonId, slotIndex,
            slotData["chatText"], slotData["sendAutomatically"], slotData["aimOption"])
    elseif slotData["useObject"] then
        local useTypeName = resolveMultiUseType(slotData["useType"])
        ApiJson.createOrUpdateMultiAction(barId, buttonId, slotIndex,
            useTypeName, slotData["useObject"],
            slotData["upgradeTier"] or 0, slotData["useEquipSmartMode"] or false)
    end
end

--- Gets item name by ID
local function getItemNameById(itemId)
    for _, k in pairs(hotkeyItemList) do
        local item = k[1]
        if item:getId() == itemId then
            return k[2]
        end
    end
    return tr("this object")
end

--- Checks if player can use a spell
local function playerCanUseSpell(spellData)
    if not g_game.isOnline() then
        return
    end

    if not spellData then
        return false
    end

    if spellData.needLearn and not spellListData[tostring(spellData.id)] then
        return false
    end

    if spellData.mana and (player:getMana() < spellData.mana) then
        return false
    end

    if spellData.level and (player:getLevel() < spellData.level) then
        return false
    end

    if spellData.soul and (player:getSoul() < spellData.soul) then
        return false
    end

    if spellData.vocations and (not table.contains(spellData.vocations, translateVocation(player:getVocation()))) then
        return false
    end

    return true
end
-- /*=============================================
-- =            Hotkeys             =
-- =============================================*/
local function onCheckKeyUp(button)
    local cache = getButtonCache(button)
    if cache.isSpell then
        spellGroupPressed[tostring(button.cache.primaryGroup)] = nil
    end
end
local function bindHotkey(button, hotkey)
    if not gameRootPanel or not button or not hotkey or string_empty(hotkey) then
        return
    end

    local combo = hotkey
    g_keyboard.bindKeyPress(combo, function()
        if not modules.game_hotkeys.canPerformKeyCombo(combo) then
            return
        end
        onExecuteAction(button, true)
    end, gameRootPanel)

    g_keyboard.bindKeyDown(combo, function()
        if not modules.game_hotkeys.canPerformKeyCombo(combo) then
            return
        end
        onExecuteAction(button, false)
    end, gameRootPanel)

    g_keyboard.bindKeyUp(combo, function()
        if not modules.game_hotkeys.canPerformKeyCombo(combo) then
            return
        end
        onCheckKeyUp(button)
    end, gameRootPanel)
end

local hotkeyCache = {}
local hotkeyCacheValid = false
local cachedChatMode = nil

--- Updates the hotkey cache
local function updateHotkeyCache()
    hotkeyCache = {}
    local currentChatMode = modules.game_console.isChatEnabled() and 'chatOn' or 'chatOff'
    cachedChatMode = currentChatMode
    hotkeyCacheValid = true
    
    if not ApiJson.hasCurrentHotkeySet() then return end
    
    local entries = ApiJson.getHotkeyEntries(currentChatMode)
    if not entries then return end

    for _, data in pairs(entries) do
        if data["actionsetting"] and data["actionsetting"]["action"] then
            local action = data["actionsetting"]["action"]
            local keySequence = data["keysequence"]
            if keySequence and not string_empty(keySequence) then
                hotkeyCache[action] = keySequence
            end
        end
    end
end

--- Clears the hotkey cache
function clearHotkeyCache()
    hotkeyCache = {}
    hotkeyCacheValid = false
    cachedChatMode = nil
end

--- Sets up hotkey for a button
local function setupHotkeyButton(button)
    if not ApiJson.hasCurrentHotkeySet() then
        return
    end

    local currentChatMode = modules.game_console.isChatEnabled() and 'chatOn' or 'chatOff'

    -- Invalidate/rebuild cache if needed (you might want a better invalidation strategy later)
    -- For now, we rebuild if it's empty, or we could expose a function to clear it
    if not hotkeyCacheValid or cachedChatMode ~= currentChatMode then 
        updateHotkeyCache()
    end
    
    local actionKey = "TriggerActionButton_" .. button:getId()
    local keySequence = hotkeyCache[actionKey]
    
    if keySequence then
        button.cache.hotkey = keySequence
        unbindHotkey(keySequence)
        bindHotkey(button, keySequence)
    end
end

local function executeSpecialAction(specialActionId)
    if not specialActionId then
        return
    end

    if specialActionId == "toggleWasdChatMode" then
        modules.game_console.toggleChat()
    elseif specialActionId == "attackNext" then
        modules.game_battle.attackNext()
    elseif specialActionId == "attackPrevious" then
        modules.game_battle.attackNext(true)
    elseif specialActionId == "toggleChase" then
        modules.game_hotkeys.toggleChaseMode()
    end
end

local function use_item_at_cursor_position(button)
    if not button or not button.item then
        return false
    end

    local item = button.item:getItem()
    if not item then
        return false
    end

    local subType = button.item:getItemSubType() or -1
    local function safeStartUseWith()
        modules.game_interface.startUseWith(item, subType)
        return false
    end

    local mapPanel = modules.game_interface and modules.game_interface.getMapPanel and modules.game_interface.getMapPanel()
    if not mapPanel then
        return safeStartUseWith()
    end

    local mousePosition = g_window.getMousePosition()
    if not mapPanel:containsPoint(mousePosition) then
        return safeStartUseWith()
    end

    local mapPosition = mapPanel:getPosition(mousePosition)
    if not mapPosition then
        return safeStartUseWith()
    end

    local localPlayer = g_game.getLocalPlayer()
    if localPlayer and mapPosition.z ~= localPlayer:getPosition().z then
        local dz = mapPosition.z - localPlayer:getPosition().z
        mapPosition.x = mapPosition.x + dz
        mapPosition.y = mapPosition.y + dz
        mapPosition.z = localPlayer:getPosition().z
    end

    local tile = g_map.getTile(mapPosition)
    if not tile then
        return safeStartUseWith()
    end

    local useThing = nil
    if item:isFluidContainer() or item:isMultiUse() then
        useThing = tile:getTopMultiUseThing()
    else
        useThing = tile:getTopUseThing()
    end

    if not useThing then
        return safeStartUseWith()
    end

    g_game.useWith(item, useThing, subType)
    return true
end
-- Smart mode (official hotkeys_equip_smart_mode): an object that changes when worn (a ring) is unequipped by the same
-- action. The worn object points back to the object of the action (appearance flag changedtoexpire).
local smartModeObjects = nil
function canHaveSmartMode(itemId)
    if not smartModeObjects then
        smartModeObjects = {}
        for _, thing in ipairs(g_things.getThingTypes(ThingCategoryItem)) do
            local former = thing.getFormerObjectTypeId and thing:getFormerObjectTypeId() or 0
            if former > 0 then
                smartModeObjects[former] = true
            end
        end
    end
    return smartModeObjects[itemId] == true
end

-- the worn version of the object of an action, when the player wears it
function getWornSmartModeItem(player, itemId)
    for slot = InventorySlotFirst, InventorySlotLast do
        local item = player:getInventoryItem(slot)
        if item and item.getFormerObjectTypeId and item:getFormerObjectTypeId() == itemId then
            return item
        end
    end
end

-- /*=============================================
-- =            button behavior             =
-- =============================================*/
--- Executes the action assigned to a button
function onExecuteAction(button, isPress)
    local cache = getButtonCache(button)
    if cache.lastClick > g_clock.millis() then
        return true
    end

    if modules.game_interface.getMainRightPanel():isFocusable() or modules.game_interface.getLeftPanel():isFocusable() then
        return true
    end

    if not isPress then
        button.cache.nextDownKey = g_clock.millis() + 500
    end

    if isPress and button.cache.nextDownKey > g_clock.millis() then
        return true
    end

    local cooldown = isPress and 600 or 150
    button.cache.lastClick = g_clock.millis() + cooldown
    local action = button.cache.actionType
    if action == 0 then
        return true
    end

    if action == UseTypes["Equip"] and button.item then
        local tier = button.cache.upgradeTier
        -- smart mode: the worn version is sent, and the server unequips the object it finds in the slot
        local worn = button.cache.smartMode and getWornSmartModeItem(player, button.cache.itemId)
        if worn then
            g_game.equipItemId(worn:getId(), worn:getTier())
            return
        end
        if player:getInventoryCount(button.cache.itemId, tier) == 0 then
            return
        end
        g_game.equipItemId(button.cache.itemId, tier)
    end

    if action == UseTypes["Use"] and button.item then
        if (button.item:getItem():isContainer()) then
            g_game.closeContainerByItemId(button.item:getItemId())
        else
            g_game.useInventoryItem(button.item:getItemId())
        end
    end

    if action == UseTypes["UseOnYourself"] and button.item then
        g_game.useInventoryItemWith(button.item:getItemId(), player, button.item:getItemSubType() or -1)
    end

    if button.item then
        if action == UseTypes["SelectUseTarget"] then
            modules.game_interface.startUseWith(button.item:getItem(), button.item:getItemSubType() or -1)
        end

        if action == UseTypes["UseAtCursorPosition"] then
            use_item_at_cursor_position(button)
        end

        if action == UseTypes["UseOnTarget"] then
            local attackingCreature = g_game.getAttackingCreature()
            if not attackingCreature then
                modules.game_interface.startUseWith(button.item:getItem(), button.item:getItemSubType() or -1)
            else
                g_game.useWith(button.item:getItem(), attackingCreature, button.item:getItemSubType() or -1)
            end
        end
    end

    if action == UseTypes["chatText"] and button.cache.sendAutomatic then
        if button.cache.isSpell then
            spellGroupPressed[tostring(button.cache.primaryGroup)] = true
            -- 15.40: the aim chosen in Target Options of the button goes with the cast
            modules.game_spellaim.castSpell(button.cache.param, button.cache.aimOption)
        else
            -- with the NPC dialog open the text goes to the NPC
            modules.game_console.sendHotkeyText(button.cache.param)
        end

        modules.game_console.getConsole():setText('')
    elseif action == UseTypes["specialAction"] then
        executeSpecialAction(button.cache.specialAction)
    elseif action == UseTypes["chatText"] then
        if modules.game_console.setHotkeyText(button.cache.param) then
            return
        end
        modules.game_console.getConsole():setText(button.cache.param)
        modules.game_console.getConsole():setCursorPos(#button.cache.param)
    end
end

--- Translates hotkey text for display
local function translateDisplayHotkey(text)
    if HotkeyShortcuts[text] then
        text = HotkeyShortcuts[text]
    elseif string.len(text) > 5 then
        text = "..." .. string.sub(text, string.len(text) - 2, string.len(text))
    end
    return text
end

function clearButton(button, removeAction)
    local hotkey = button.cache.hotkey

    if button.cache.cooldownEvent then
        removeEvent(button.cache.cooldownEvent)
    end

    if cacheMultiActionButtons then
        cacheMultiActionButtons[button] = nil
    end
    if clearMultiActionCooldownEvents then
        clearMultiActionCooldownEvents(button:getId())
    end

    removeCooldown(button)
    resetButtonCache(button)

    if hotkey then
        button.cache.hotkey = hotkey
        button.hotkeyLabel:setText(translateDisplayHotkey(button.cache.hotkey))
    end

    setupButtonTooltip(button, true)
    if removeAction then
        local barID, buttonID = string.match(button:getId(), "(.*)%.(.*)")
        ApiJson.removeAction(tonumber(barID), tonumber(buttonID))
    end
end

--- Updates the state of a button
function updateButtonState(button)
    if not button then
        return
    end

    if not player then
        player = g_game.getLocalPlayer()
    end

    if not player then
        return
    end
    if not button.item then
        return
    end

    button:recursiveGetChildById('activeSpell'):setVisible(false)
    if button.cache.isSpell then
        setupButtonTooltip(button, false)
        button.item.text.gray:setVisible(not playerCanUseSpell(button.cache.spellData))
        local spellId = 0
        button:recursiveGetChildById('activeSpell'):setVisible(button.cache.spellData.id == spellId)
    elseif button.cache.itemId ~= 0 then
        local tier = 0
        tier = button.cache.upgradeTier
        local isItemEquipped = player:hasEquippedItemId(button.cache.itemId, tier)
        local itemCount = player:getInventoryCount(button.cache.itemId, tier)

        if button.cache.actionType == UseTypes["Equip"] then
            button.item:setChecked(itemCount ~= 0 and isItemEquipped)
        end

        button.item.gray:setVisible(itemCount == 0)
        if modules.client_options.getOption('showHKObjectsBars') then
            button.item:setDisplayCount(itemCount)
        else
            button.item:setDisplayCount(0)
        end
        setupButtonTooltip(button, false)
    end
end

--- Gets or creates the cache for a button
function getButtonCache(button)
    if not button then
        return {
            cooldownEvent = nil,
            cooldownTime = 0,
            isSpell = false,
            isRuneSpell = false,
            isPassive = false,
            spellID = 0,
            spellData = nil,
            specialAction = nil,
            param = "",
            sendAutomatic = false,
            actionType = 0,
            upgradeTier = 0,
            hotkey = nil,
            lastClick = 0,
            nextDownKey = 0,
            isDragging = false,
            buttonIndex = 0,
            buttonParent = nil,
            itemId = 0,
            multiActions = {{}, {}, {}},
            smartMode = false
        }
    end

    if not button.cache then
        button.cache = {
            cooldownEvent = nil,
            cooldownTime = 0,
            isSpell = false,
            isRuneSpell = false,
            isPassive = false,
            spellID = 0,
            spellData = nil,
            specialAction = nil,
            param = "",
            sendAutomatic = false,
            actionType = 0,
            upgradeTier = 0,
            hotkey = nil,
            lastClick = 0,
            nextDownKey = 0,
            isDragging = false,
            buttonIndex = 0,
            buttonParent = nil,
            itemId = 0,
            multiActions = {{}, {}, {}},
            smartMode = false
        }
    end

    return button.cache
end

--- Resets the cache of a button
function resetButtonCache(button)
    -- Optimize: Check if we really need to clear the item widget cache
    if button.cache and button.cache.itemId > 0 then
        local cachedItem = cachedItemWidget[button.cache.itemId]
        if cachedItem then
            for index, widget in pairs(cachedItem) do
                if button == widget then
                    table.remove(cachedItem, index)
                    break
                end
            end
        end
    end

    if button.item then
        if button.item:getItemId() ~= 0 then button.item:setItemId(0) end
        if button.item:isOn() then button.item:setOn(false) end
        if button.item:isChecked() then button.item:setChecked(false) end
        if button.item:isDraggable() then button.item:setDraggable(false) end
        
        if button.item.gray and button.item.gray:isVisible() then
            button.item.gray:setVisible(false)
        end
        if button.item.text then
            if button.item.text.gray and button.item.text.gray:isVisible() then
                button.item.text.gray:setVisible(false)
            end
            button.item.text:setImageSource('')
            button.item.text:setText('')
        end
    end

    clearNewSpellHighlight(button)

    -- Text updates
    if button.hotkeyLabel then 
    button.hotkeyLabel:setText('')
    end
    if button.parameterText then 
    button.parameterText:setText('')
    end
    if button.cooldown then
        button.cooldown:setPercent(100)
        button.cooldown:setText("")
    end

    -- Event cleanup
    if button.cache and button.cache.removeCooldownEvent then
        removeEvent(button.cache.removeCooldownEvent)
        button.cache.removeCooldownEvent = nil
    end
    
    if not button.cache then
        button.cache = {}
    end
    
    -- Reset fields
    local c = button.cache
    c.cooldownEvent = nil
    c.cooldownTime = 0
    c.isSpell = false
    c.isRuneSpell = false
    c.isPassive = false
    c.spellID = 0
    c.spellData = nil
    c.primaryGroup = nil
    c.specialAction = nil
    c.param = ""
    c.sendAutomatic = false
    c.aimOption = nil
    c.actionType = 0
    c.upgradeTier = 0
    c.hotkey = nil
    c.lastClick = 0
    c.nextDownKey = 0
    c.isDragging = false
    c.buttonIndex = 0
    c.buttonParent = nil
    c.itemId = 0
    c.multiActions = {{}, {}, {}}
    c.smartMode = false
    if button.multiIcon then
        button.multiIcon:setVisible(false)
    end
end

-- /*=============================================
-- =       Tooltip    =
-- =============================================*/
-- time_second_short, time_minutes_short and time_minutes_and_seconds_short
local function cooldownText(milliseconds)
    local total = math.floor((milliseconds or 0) / 1000)
    local minutes, seconds = math.floor(total / 60), total % 60
    if minutes == 0 then
        return seconds .. 's'
    end
    return seconds == 0 and minutes .. 'min' or minutes .. 'min ' .. seconds .. 's'
end

-- rows of the official tooltip (client.exe FUN_140313d20): label and value
local function actionTooltipRows(button, cache)
    local actionType = cache.actionType or 0
    if actionType == 0 then
        return { { label = tr('Action'), info = tr('None') } }
    end

    if actionType == UseTypes["chatText"] then
        local spell = cache.isSpell and cache.spellData
        if not spell then
            return {
                { label = tr('Action'), info = tr('Say "%s"', cache.param) },
                { label = tr('Auto sent'), info = cache.sendAutomatic and tr('Yes') or tr('No') }
            }
        end
        local mana = spell.mana or 0
        local rows = {
            { label = tr('Action'), info = tr('Cast %s', Spells.getSpellNameByWords(spell.words)) },
            { label = tr('Formula'), info = cache.param },
            { label = tr('Cooldown'), info = cooldownText(spell.exhaustion) },
            { label = tr('Mana'), info = mana == 0 and tr('Variable') or tostring(mana) }
        }
        if (spell.soul or 0) ~= 0 then
            rows[#rows + 1] = { label = tr('Soul Points'), info = tostring(spell.soul) }
        end
        return rows
    end

    if actionType == UseTypes["specialAction"] then
        local specialAction = getActionBarSpecialAction(cache.specialAction)
        return { { label = tr('Action'), info = tr(specialAction and specialAction.text or 'Unknown action') } }
    end

    if actionType == UseTypes["passiveAbility"] then
        local passive = PassiveAbilities[cache.passiveId] or PassiveAbilities[1]
        return { { label = tr('Passive Ability'), info = passive.name } }
    end

    local itemId = cache.itemId or 0
    local tier = cache.upgradeTier or 0
    local name = getItemNameById(itemId)
    if tier > 0 then
        name = tr('%s (Tier %s)', name, tier)
    end
    local text = UseTypesTip[actionType] or 'Use %s'
    if actionType == UseTypes["Equip"] then
        text = button.item:isChecked() and 'Unequip %s' or 'Equip %s'
    end
    return {
        { label = tr('Action'), info = tr(text, name) },
        { label = tr('Amount'), info = tostring(player and player:getInventoryCount(itemId, tier) or 0) }
    }
end

--- Sets up the tooltip for a button (none with "Show Action Button Tooltip" off)
function setupButtonTooltip(button, isEmpty)
    if not button.item then
        return true
    end
    if not modules.client_options.getOption('actionTooltip') then
        button.item:removeTooltip()
        return true
    end
    if not g_game.isOnline() then
        return true
    end

    local cache = getButtonCache(button)
    local rows = actionTooltipRows(button, isEmpty and {} or cache)
    -- the slots of a multi-action have neither number nor hotkey
    local bar, number = button:getId():match('^(%d+)%.(%d+)$')
    if bar then
        table.insert(rows, 1, { header = '', info = tr('Action Button %s.%s', bar, string.format('%02d', number)) })
        rows[#rows + 1] = { label = tr('Hotkeys'), info = cache.hotkey or tr('None') }
    end
    button.item.tooltip = nil
    button.item:setSpecialToolTip(rows)
    return true
end

--- Shows or hides the hotkey and the spell parameters of a button, as set in the Options
function applyButtonOptions(button)
    if button.hotkeyLabel then
        button.hotkeyLabel:setVisible(modules.client_options.getOption('showAssignedHKButton'))
    end
    if button.parameterText then
        button.parameterText:setVisible(modules.client_options.getOption('showSpellParameters'))
    end
end

--- Writes the spell parameters, cut with "..." when wider than the button
-- typed: the whole text, to show the parameters with the capital letters of the player (param comes in lower case)
function setParameterText(button, param, typed)
    local start = typed:lower():find(param, (typed:find('[ "]') or 1), true)
    if start then
        param = typed:sub(start, start + #param - 1)
    end
    local label = button.parameterText
    local limit = button:getWidth() - 2
    local text = param
    label:setText(text)
    while label:getTextSize().width > limit and #param > 1 do
        param = param:sub(1, -2)
        text = param .. '...'
        label:setText(text)
    end
end

-- /*=============================================
-- =       Animation Cooldown    =
-- =============================================*/
function checkRemainSpellCooldown(button, spellId)
    if not modules.client_options.getOption("graphicalCooldown") and
        not modules.client_options.getOption("cooldownSecond") then
        return true
    end

    local cooldownData = spellCooldownCache[spellId]
    if not cooldownData then
        return
    end

    if (cooldownData.startTime + cooldownData.exhaustion) < g_clock.millis() then
        return
    end

    button.cache = getButtonCache(button)
    local remainTime = (cooldownData.startTime + cooldownData.exhaustion) - g_clock.millis()

    updateCooldown(button, remainTime)
    if button.cache.removeCooldownEvent then
        removeEvent(button.cache.removeCooldownEvent)
        button.cache.removeCooldownEvent = nil
    end
    button.cache.removeCooldownEvent = scheduleEvent(function()
        removeCooldown(button)
    end, remainTime)
end

function removeCooldown(button)
    if not button or not button.cache then
        return true
    end

    button.cache.removeCooldownEvent = nil
    if button.cooldown then
        button.cooldown:stop()
        button.cooldown:setPercent(100)
        button.cooldown:setText("")
    end
end

-- the progress widget always runs 0 -> 100; startPercent maps it into
-- startPercent -> 100, for a cooldown that is already partly elapsed
local function remapCooldownProgress(widget, percent)
    local startPercent = widget.startPercent
    if startPercent and startPercent > 0 then
        widget:setPercent(startPercent + percent * (100 - startPercent) / 100)
    end
end

function updateCooldown(button, timeMs, startPercent)
    button.cooldown.startPercent = startPercent
    if not button.cooldown.onProgressUpdate then
        button.cooldown.onProgressUpdate = remapCooldownProgress
    end
    button.cooldown:showTime(modules.client_options.getOption("cooldownSecond"))
    button.cooldown:showProgress(modules.client_options.getOption("graphicalCooldown"))
    button.cooldown:setDuration(timeMs)
    button.cooldown:start()
end

-- same text as UIProgressRect::updateProgressText
function formatCooldownText(remainingMs)
    if remainingMs <= 0 then
        return ""
    end
    local seconds = remainingMs / 1000
    if seconds >= 10 then
        return string.format("%.0fs", seconds)
    elseif seconds >= 1 then
        return string.format("%.1fs", seconds)
    end
    return string.format("%.2fs", seconds)
end

-- remaining passive cooldown in ms: a decaying timer kept running since the 0x5E arrived
function getPassiveRemaining()
    local remaining = (passiveData.cooldown or 0) * 1000
    if passiveData.canDecay and passiveData.receivedAt then
        remaining = remaining - (g_clock.millis() - passiveData.receivedAt)
    end
    return math.max(remaining, 0)
end

-- 15.40 (client.exe): the passive shows current/max; canDecay false freezes it there,
-- canDecay true runs it from current/max down to 0 in "current" seconds
local function applyPassiveCooldown(button)
    local cache = button.cache
    if cache.removeCooldownEvent then
        removeEvent(cache.removeCooldownEvent)
        cache.removeCooldownEvent = nil
    end

    local maxMs = (passiveData.max or 0) * 1000
    local remaining = getPassiveRemaining()
    if maxMs <= 0 or remaining <= 0 then
        removeCooldown(button)
        return
    end

    local startPercent = math.max(0, math.min(100, (1 - remaining / maxMs) * 100))
    if not passiveData.canDecay then
        local showTime = modules.client_options.getOption("cooldownSecond")
        button.cooldown.startPercent = nil
        button.cooldown:stop()
        button.cooldown:showTime(showTime)
        button.cooldown:showProgress(modules.client_options.getOption("graphicalCooldown"))
        button.cooldown:setPercent(startPercent)
        button.cooldown:setText(showTime and formatCooldownText(remaining) or "")
        return
    end

    updateCooldown(button, remaining, startPercent)
    cache.removeCooldownEvent = scheduleEvent(function()
        removeCooldown(button)
    end, remaining)
end

-- both cooldown options off: nothing of the cooldown is drawn
local function hidePassiveCooldown(button)
    button.cooldown:showTime(false)
    button.cooldown:showProgress(false)
end

function updateActionPassive(button)
    -- the state is already in passiveData; with both options off only the drawing is skipped
    local draw = modules.client_options.getOption("graphicalCooldown") or
        modules.client_options.getOption("cooldownSecond")

    if not button then
        for _, actionbar in pairs(activeActionBars) do
            for _, button in pairs(actionbar.tabBar:getChildren()) do
                local cache = button.cache
                if cache and cache.isPassive then
                    button.item.text.gray:setVisible(passiveData.max == 0)
                    if not draw then
                        hidePassiveCooldown(button)
                    elseif cache.cooldownEvent == nil then
                        applyPassiveCooldown(button)
                    end
                end
            end
        end
        return true
    end

    if not button.cache or not button.cache.isPassive then
        return true
    end
    button.item.text.gray:setVisible(passiveData.max == 0)
    if draw then
        applyPassiveCooldown(button)
    else
        hidePassiveCooldown(button)
    end
end

-- as in the official client the menu is as wide as its longest option plus a
-- fixed padding, and the separators have a 3px margin
function fitActionMenu(menu)
    local width = 0
    for _, child in ipairs(menu:getChildren()) do
        if child:getText() == '' then
            child:setMarginTop(3)
            child:setMarginBottom(3)
        else
            width = math.max(width, child:getTextSize().width)
        end
    end
    menu:setWidth(width + 49)
end

-- /*=============================================
-- =       right button in an action bar slot    =
-- =============================================*/
function configureButtonMouseRelease(button)
    button.onMouseRelease = function(button, mousePos, mouseButton)
        button.cache = getButtonCache(button)
        if mouseButton == MouseRightButton then
            local menu = g_ui.createWidget('StatusBarMenu')
            menu:setGameMenu(true)
            -- a multi-action button shows one of its slots, which is not
            -- what these options would edit
            local isMulti = hasMultiActions(button.cache.multiActions)
            menu:addOption(button.cache.isSpell and not isMulti and tr('Edit Spell') or tr('Assign Spell'), function()
                assignSpell(button)
            end)
            if not isMulti and button.item and button.item:getItemId() > 100 then
                menu:addOption(tr('Edit Object'), function()
                    assignItem(button, button.item:getItemId())
                end)
            else
                menu:addOption(tr('Assign Object'), function()
                    assignItemEvent(button)
                end)
            end

            local buttonText = ""
            if button.item then
                buttonText = button.item.text:getText()
            end

            menu:addOption(buttonText:len() > 0 and not isMulti and tr('Edit Text') or tr('Assign Text'), function()
                assignText(button)
            end)
            menu:addOption(button.cache.isPassive and tr('Edit Passive Ability') or tr('Assign Passive Ability'),
                function()
                    assignPassive(button)
                end)
            local buttonHasMulti = hasMultiActions(button.cache.multiActions)
            local hasMultiIcon = button.multiIcon and button.multiIcon:isVisible()
            local hasMultiActions = buttonHasMulti
            if assignMultiAction then
                local panelOpen = multiPanel and not multiPanel:isDestroyed() and multiPanel.button == button
                if panelOpen then
                    menu:addOption(tr('Close Multi-Action'), function()
                        closeCurrentMultiActionPanel()
                    end)
                else
                    menu:addOption((hasMultiActions or hasMultiIcon) and tr('Edit Multi-Action') or tr('Assign Multi-Action'),
                        function()
                            assignMultiAction(button)
                        end)
                end
            end

            menu:addOption(button.cache.hotkey and tr('Edit Hotkey') or tr('Assign Hotkey'), function()
                assignHotkey(button)
            end)

            if button.cache.actionType > 0 or hasMultiActions then
                menu:addSeparator()
                menu:addOption(tr('Clear Action'), function()
                    if closeCurrentMultiActionPanel and multiPanel and multiPanel.button == button then
                        closeCurrentMultiActionPanel()
                    end
                    local barID, buttonID = string.match(button:getId(), "(.*)%.(.*)")
                    if hasMultiActions then
                        for i = 1, 3 do
                            ApiJson.removeMultiAction(tonumber(barID), tonumber(buttonID), i)
                        end
                    end
                    clearButton(button, true)
                end)
            end
            if button.item and button.item:getItemId() > 100 then
                if modules.game_bot then
                    menu:addSeparator()
                    local useThingId = button.item:getItemId()
                    menu:addOption("ID: " .. useThingId, function() g_window.setClipboardText(useThingId) end)
                end
            end
            fitActionMenu(menu)
            menu:display(mousePos)
        end
    end
end
-- /*=============================================
-- =       click left in the action bar slot    =
-- =============================================*/
--- Updates the button's visual representation
function updateButton(button)
    local startUpdate = g_clock.millis()
    if not player then
        player = g_game.getLocalPlayer()
    end

    local barID, buttonID = string.match(button:getId(), "(%d+)%.(%d+)")
    local barIndex = tonumber(barID)
    local buttonIndex = tonumber(buttonID)
    local buttonData = nil

    if not button.item then
        local actionId, buttonId = button:getId():match("([^.]+)%.([^.]+)")
        button:destroy()
        local actionbar = actionBars[tonumber(actionId)]
        local layout = tonumber(actionId) < 4 and 'ActionButton' or 'SideActionButton'
        local widget = g_ui.createWidget(layout, actionbar.tabBar)
        actionbar.tabBar:moveChildToIndex(widget, tonumber(buttonId))
        widget:setId(actionId .. "." .. buttonId)
        updateButton(widget)
        return
    end

    if button.multiPanel then
        if closeCurrentMultiActionPanel and multiPanel and button.multiPanel == multiPanel then
            closeCurrentMultiActionPanel()
        else
            button.onGeometryChange = nil
            button.onVisibilityChange = nil
            if not button.multiPanel:isDestroyed() then
                button.multiPanel:destroy()
            end
            button.multiPanel = nil
        end
    end

    applyButtonOptions(button)
    buttonData = ApiJson.getMapping(barIndex, buttonIndex)
    
    local isClean = button.cache and button.cache.actionType == 0 and button.item:getItemId() == 0
    local hasNewData = buttonData and buttonData["actionsetting"]
    
    if isClean and not hasNewData then
         setupHotkeyButton(button)
         if button.cache.hotkey then
             button.item.text:setTextOffset("0 8")
             button.hotkeyLabel:setText(translateDisplayHotkey(button.cache.hotkey))
         else
             button.hotkeyLabel:setText('') -- ensure cleared
         end
         
         setupButtonTooltip(button, true)
         button.item:setDraggable(false)
         configureButtonMouseRelease(button)
         return true
    end

    resetButtonCache(button)
    
    button.item.text:setTextOffset("0 0")
    button.cache = getButtonCache(button) -- Ensure cache is grabbed (resetButtonCache ensures it exists)

    if button.item.getItemId and not button.cache.actionType then
        if button.item:getItemId() ~= 0 then -- Optimization check
            button.item:setItemId(0, true)
        end
        if button.item:isOn() then button.item:setOn(false) end
    end

    setupHotkeyButton(button)
    
    if button.cache.hotkey then
        button.item.text:setTextOffset("0 8")
        button.hotkeyLabel:setText(translateDisplayHotkey(button.cache.hotkey))
    end

    if not buttonData or not buttonData["actionsetting"] then
        local startTips = g_clock.millis()
        setupButtonTooltip(button, true)
        local tipsTime = g_clock.millis() - startTips
        
        button.item:setDraggable(false)
        configureButtonMouseRelease(button)
        return true
    end

    local useAction = buttonData["actionsetting"]["useObject"]
    local sendText = buttonData["actionsetting"]["chatText"]
    local passiveAbility = buttonData["actionsetting"]["passiveAbility"]
    local specialAction = buttonData["actionsetting"]["specialAction"]
    local multiActions = buttonData["actionsetting"]["multiActions"]

    local hasMultiData = type(multiActions) == "table" and hasMultiActions(multiActions) or false

    if hasMultiData then
        button.cache.multiActions = {{}, {}, {}}
        for i = 1, 3 do
            if type(multiActions[i]) == "table" then
                button.cache.multiActions[i] = multiActions[i]
            end
        end
        if button.multiIcon then
            button.multiIcon:setVisible(true)
        end
        if cacheMultiActionButtons then
            cacheMultiActionButtons[button] = true
        end

        if updateMultiButtonState then
            updateMultiButtonState(button)
        end
        if registerMultiActionCooldownEvents then
            registerMultiActionCooldownEvents(button)
        end

        button.item:setDraggable(true)

        local parentButton = button:getParent()
        if parentButton then
            button.cache.buttonIndex = parentButton:getChildIndex(button)
            button.cache.buttonParent = parentButton
        end

        local barIndexLocal = barIndex
        button.item.onDragEnter = function(self, mousePos)
            if ApiJson.isBarLocked(barIndexLocal) then
                return false
            end
            button.cooldown:setBorderWidth(1)
            button.cache.isDragging = true
            dragButton = button
            dragItem = self
            return true
        end
        button.item.onDragMove = function(self, mousePos)
            self:setPhantom(true)
            self:setParent(gameRootPanel)
            self:setX(mousePos.x)
            self:setY(mousePos.y)
            self:setBorderColor('white')
            if lastHighlightWidget then
                lastHighlightWidget:setBorderWidth(0)
                lastHighlightWidget:setBorderColor('alpha')
            end
            local clickedWidget = gameRootPanel:recursiveGetChildByPos(mousePos, false)
            if not clickedWidget or not clickedWidget:backwardsGetWidgetById("tabBar") then
                return true
            end
            lastHighlightWidget = clickedWidget
            lastHighlightWidget:setBorderWidth(1)
            lastHighlightWidget:setBorderColor('white')
        end
        button.item.onDragLeave = function(self, widget, mousePos)
            if not button.cache.isDragging then
                return false
            end
            isLoaded = false
            button.cache.isDragging = false
            onDragItemLeave(self, mousePos, button)
            isLoaded = true
            dragButton = nil
            dragItem = nil
        end

        button.item.onClick = function()
            onExecuteAction(button)
        end
        button.item.text.onClick = function()
            onExecuteAction(button)
        end
        configureButtonMouseRelease(button)
        return true
    end

    if useAction then
        button.item:setItemId(useAction, true)
        button.item:setOn(true)
        local cached = cachedItemWidget[useAction]
        if cached then
            table.insert(cached, button)
        else
            cachedItemWidget[useAction] = {}
            table.insert(cachedItemWidget[useAction], button)
        end
        local spellData = Spells.getRuneSpellByItem(useAction)
        if spellData then
            button.cache.isRuneSpell = true
            button.cache.spellData = spellData
            if spellData.vocations and not table.contains(spellData.vocations, translateVocation(player:getVocation())) then
                button.item.gray:setVisible(true)
            end
        end

        button.cache.itemId = button.item:getItemId()
        button.cache.upgradeTier = buttonData["actionsetting"]["upgradeTier"]
        button.cache.smartMode = buttonData["actionsetting"]["useEquipSmartMode"] == true
        local useTypeName = buttonData["actionsetting"]["useType"]
        button.cache.actionType = UseTypes[useTypeName] or UseTypes["Use"]
        ItemsDatabase.setTier(button.item, button.cache.upgradeTier)
        updateButtonState(button)
    end

    if sendText then
        local spellData, param = Spells.getSpellDataByParamWords(sendText:lower())
        if spellData then
            local spellId = spellData.clientId
            if not spellId then
                print("Warning Spell ID not found L734 modules/game_actionbar/logics/ActionButtonLogic.lua")
                return
            end
            local source = SpelllistSettings['Default'].iconFile
            local clip = Spells.getImageClip(spellId, 'Default')

            button.item.text:setImageSource(source)
            button.item.text:setImageClip(clip)
            button.cache.isSpell = true
            button.cache.spellID = spellData.id
            button.cache.spellData = spellData
            local groupIds = Spells.getGroupIds(spellData)
            button.cache.primaryGroup = groupIds and groupIds[1] or nil

            if param then
                local formatedParam = param:gsub('"', '')
                setParameterText(button, formatedParam, sendText)
                button.cache.castParam = formatedParam
            end

            if not playerCanUseSpell(spellData) then
                button.item.text.gray:setVisible(true)
            end

            checkRemainSpellCooldown(button, spellData.id)
        else
            button.item.text:setText(short_text(sendText, 15))
        end

        button.item:setOn(true)
        button.cache.param = sendText
        button.cache.sendAutomatic = buttonData["actionsetting"]["sendAutomatically"]
        button.cache.aimOption = buttonData["actionsetting"]["aimOption"]
        button.cache.actionType = UseTypes["chatText"]
    end

    if passiveAbility then
        local passive = PassiveAbilities[passiveAbility]
        button.item.text:setImageSource(passive.icon)
        button.item.text:setImageClip("0 0 32 32")
        button.cache.actionType = UseTypes["passiveAbility"]
        button.cache.isPassive = true
        button.cache.passiveId = passiveAbility
        updateActionPassive(button)
    end

    if specialAction then
        local specialActionData = getActionBarSpecialAction(specialAction)
        button.item.text:setText(short_text(specialActionData and specialActionData.text or specialAction, 15))
        button.item:setOn(true)
        button.cache.specialAction = specialAction
        button.cache.actionType = UseTypes["specialAction"]
    end

    button.item:setDraggable(true)
    setupButtonTooltip(button, false)

    local parentButton = button:getParent()
    if parentButton then
        button.cache.buttonIndex = parentButton:getChildIndex(button)
        button.cache.buttonParent = parentButton
    end

    button.item.onDragEnter = function(self, mousePos)
        if ApiJson.isBarLocked(barIndex) then
            return false
        end

        button.cooldown:setBorderWidth(1)
        button.cache.isDragging = true
        dragButton = button
        dragItem = self
        return true
    end
    button.item.onDragMove = function(self, mousePos)
        self:setPhantom(true)
        self:setParent(gameRootPanel)
        self:setX(mousePos.x)
        self:setY(mousePos.y)

        self:setBorderColor('white')

        if lastHighlightWidget then
            lastHighlightWidget:setBorderWidth(0)
            lastHighlightWidget:setBorderColor('alpha')
        end

        local clickedWidget = gameRootPanel:recursiveGetChildByPos(mousePos, false)
        if not clickedWidget or not clickedWidget:backwardsGetWidgetById("tabBar") then
            return true
        end

        lastHighlightWidget = clickedWidget
        lastHighlightWidget:setBorderWidth(1)
        lastHighlightWidget:setBorderColor('white')
    end

    button.item.onDragLeave = function(self, widget, mousePos)
        if not button.cache.isDragging then
            return false
        end
        isLoaded = false
        button.cache.isDragging = false
        onDragItemLeave(self, mousePos, button)
        isLoaded = true
        dragButton = nil
        dragItem = nil
    end

    button.item.onClick = function()
        onExecuteAction(button)
    end
    button.item.text.onClick = function()
        onExecuteAction(button)
    end
    if button.multiIcon then
        button.multiIcon:setVisible(false)
    end
    configureButtonMouseRelease(button)
    ActionBarController:scheduleEvent(function()
        onMultiUseCooldown()
    end, 100)
end
-- /*=============================================
-- =            Mouse Drag Event             =
-- =============================================*/
-- item in UIMap or UIWidget(UIItem) drop in slot actionbar
--- Gets button from widget
local function getButtonFromWidget(widget)
    if not widget then
        return nil
    end

    local widgetId = widget:getId()
    if widgetId and widgetId:match("^%d+%.%d+$") then
        return widget
    end

    return getButtonFromWidget(widget:getParent())
end

--- Resolves dropped item data
local function resolveDroppedItemData(draggedWidget, item)
    if type(item) == 'number' then
        local itemTier = 0
        if draggedWidget and draggedWidget.getItem then
            local draggedItem = draggedWidget:getItem()
            if draggedItem and draggedItem.getTier then
                itemTier = draggedItem:getTier() or 0
            end
        end
        return item, itemTier
    end

    if item and item.getId then
        local itemId = item:getId()
        local itemTier = item.getTier and (item:getTier() or 0) or 0
        return itemId, itemTier
    end

    return nil, 0
end

--- Tries to assign action from a drop event
function tryAssignActionButtonFromDrop(mousePos, draggedWidget, item)
    if not hasAnyActiveActionBar() or not item then
        return false
    end
    if dragButton or not draggedWidget or not gameRootPanel then
        return false
    end

    local className = draggedWidget:getClassName()
    if className ~= 'UIItem' and className ~= 'UIGameMap' then
        return false
    end

    if className == 'UIItem' then
        local parentWidget = draggedWidget:getParent()
        if parentWidget and parentWidget:getId() == 'actionBarPanel' then
            return false
        end
    end

    local clickedWidget = gameRootPanel:recursiveGetChildByPos(mousePos, false)
    if not clickedWidget then
        return false
    end

    if clickedWidget:getParent() then
        local parentId = clickedWidget:getParent():getId() or ""
        local targetIndex = tonumber(string.match(parentId, "^actionButton(%d)$"))
        if targetIndex and targetIndex >= 1 and targetIndex <= 3 then
            local panel = clickedWidget:getParent():getParent()
            if panel and panel.button then
                local itemId, itemTier = resolveDroppedItemData(draggedWidget, item)
                if not itemId then
                    return false
                end
                local thingType = g_things.getThingType(itemId, ThingCategoryItem)
                if not thingType or not thingType:isPickupable() then
                    return false
                end
                if assignMultiItem then
                    assignMultiItem(panel.button, targetIndex, itemId, itemTier, true)
                    return true
                end
                return false
            end
        end
    end

    local tabBar = clickedWidget:backwardsGetWidgetById("tabBar")
    if not tabBar or not tabBar:isVisible() then
        return false
    end

    local button = getButtonFromWidget(clickedWidget)
    if not button or not button:isVisible() then
        return false
    end

    local actionBar = tabBar:getParent()
    if not actionBar or not actionBar:isVisible() then
        return false
    end

    local itemId, itemTier = resolveDroppedItemData(draggedWidget, item)
    if not itemId then
        return false
    end

    local thingType = g_things.getThingType(itemId, ThingCategoryItem)
    if not thingType or not thingType:isPickupable() then
        return false
    end

    assignItem(button, itemId, itemTier)
    return true
end

-- move button to other slot bar 
--- Resets a dragging widget
function resetDragWidget(self, button)
    button.cache = getButtonCache(button)
    local cachedItem = cachedItemWidget[button.cache.itemId]
    if cachedItem then
        for index, widget in pairs(cachedItem) do
            if button == widget then
                table.remove(cachedItem, index)
            end
        end
    end

    self:destroy()
    local barID, buttonID = string.match(button:getId(), "(.*)%.(.*)")
    local style = tonumber(barID) > 3 and "SideActionButton" or "ActionButton"

    button:destroy()

    local destBar = actionBars[tonumber(barID)].tabBar
    local widget = g_ui.createWidget(style, destBar)

    if destBar then
        destBar:moveChildToIndex(widget, buttonID)
    end
    widget:setId(barID .. "." .. buttonID)
    updateButton(widget)
end

--- Handles drag item leave event
function onDragItemLeave(self, mousePos, button)
    if lastHighlightWidget then
        lastHighlightWidget:setBorderWidth(0)
        lastHighlightWidget:setBorderColor('alpha')
    end

    button.cache = getButtonCache(button)

    local clickedWidget = gameRootPanel:recursiveGetChildByPos(mousePos, false)

    if clickedWidget and clickedWidget:getParent() then
        local parentId = clickedWidget:getParent():getId() or ""
        local targetIndex = tonumber(string.match(parentId, "^actionButton(%d)$"))
        if targetIndex and targetIndex >= 1 and targetIndex <= 3 then
            local panel = clickedWidget:getParent():getParent()
            if panel and panel.button then
                local targetButton = panel.button
                if panel.button == button then
                    resetDragWidget(self, button)
                    return true
                end
                local tBarID, tButtonID = string.match(targetButton:getId(), "(.*)%.(.*)")
                local sourceBarID, sourceButtonID = string.match(button:getId(), "(.*)%.(.*)")

                if hasMultiActions(button.cache.multiActions) then
                    targetButton.cache = getButtonCache(targetButton)
                    targetButton.cache.multiActions = {{}, {}, {}}
                    for i = 1, 3 do
                        local slotData = button.cache.multiActions[i] or {}
                        if not table.empty(slotData) then
                            targetButton.cache.multiActions[i] = table.copy(slotData)
                        end
                        persistMultiSlot(tonumber(tBarID), tonumber(tButtonID), i, slotData)
                    end
                elseif button.cache.actionType == UseTypes["chatText"] and button.cache.param and button.cache.param ~= "" then
                    ApiJson.createOrUpdateMultiText(tonumber(tBarID), tonumber(tButtonID), targetIndex,
                        button.cache.param, button.cache.sendAutomatic, button.cache.aimOption)
                    targetButton.cache = getButtonCache(targetButton)
                    targetButton.cache.multiActions = targetButton.cache.multiActions or {{}, {}, {}}
                    targetButton.cache.multiActions[targetIndex] = {
                        chatText = button.cache.param,
                        sendAutomatically = button.cache.sendAutomatic,
                        aimOption = button.cache.aimOption
                    }
                elseif button.cache.itemId and button.cache.itemId > 100 then
                    local useTypeName = resolveMultiUseType(button.cache.actionType)
                    ApiJson.createOrUpdateMultiAction(tonumber(tBarID), tonumber(tButtonID), targetIndex, useTypeName,
                        button.cache.itemId, button.cache.upgradeTier or 0, button.cache.smartMode or false)
                    targetButton.cache = getButtonCache(targetButton)
                    targetButton.cache.multiActions = targetButton.cache.multiActions or {{}, {}, {}}
                    targetButton.cache.multiActions[targetIndex] = {
                        useObject = button.cache.itemId,
                        useType = useTypeName,
                        upgradeTier = button.cache.upgradeTier or 0,
                        useEquipSmartMode = button.cache.smartMode or false
                    }
                else
                    resetDragWidget(self, button)
                    return true
                end

                if targetButton.multiIcon then
                    targetButton.multiIcon:setVisible(true)
                end
                if cacheMultiActionButtons then
                    cacheMultiActionButtons[targetButton] = true
                end

                ApiJson.removeAction(tonumber(sourceBarID), tonumber(sourceButtonID))

                if updateMultiButtonState then
                    updateMultiButtonState(targetButton)
                end
                if registerMultiActionCooldownEvents then
                    registerMultiActionCooldownEvents(targetButton)
                end
                if assignMultiAction and multiPanel and multiPanel.button == targetButton then
                    assignMultiAction(targetButton, true)
                end

                resetDragWidget(self, button)
                return true
            end
        end
    end

    if not clickedWidget or not clickedWidget:backwardsGetWidgetById("tabBar") then
        resetDragWidget(self, button)
        return true
    end

    local destButton = getButtonById(clickedWidget:getParent():getId())
    if not destButton then
        resetDragWidget(self, button)
        return true
    end

    local destButtonCache = destButton.cache

    button.cache = getButtonCache(button)
    local itemId = button.cache.itemId
    local destBarID, destButtonID = string.match(destButton:getId(), "(.*)%.(.*)")
    local draggedBarID, draggedButtonID = string.match(button:getId(), "(.*)%.(.*)")

    local sourceHasMulti = hasMultiActions(button.cache.multiActions)

    if sourceHasMulti then
        local destHasMulti = destButtonCache and hasMultiActions(destButtonCache.multiActions) or false
        if destHasMulti then
            resetDragWidget(self, button)
            return
        end
        local destHasSingleAction = destButtonCache and
                                        ((destButtonCache.actionType == UseTypes["chatText"] and
                                            destButtonCache.param and destButtonCache.param ~= "") or
                                            (destButtonCache.itemId and destButtonCache.itemId > 100))
        if destHasSingleAction then
            resetDragWidget(self, button)
            return true
        end

        for i = 1, 3 do
            persistMultiSlot(tonumber(destBarID), tonumber(destButtonID), i, button.cache.multiActions[i])
        end

        ApiJson.removeAction(tonumber(draggedBarID), tonumber(draggedButtonID))
        if cacheMultiActionButtons then
            cacheMultiActionButtons[button] = nil
        end
        if clearMultiActionCooldownEvents then
            clearMultiActionCooldownEvents(button:getId())
        end

        updateButton(destButton)
        resetDragWidget(self, button)
        self:setBorderColor('alpha')
        return
    end

    local cachedItem = cachedItemWidget[itemId]
    if cachedItem then
        for index, widget in pairs(cachedItem) do
            if button == widget then
                table.remove(cachedItem, index)
            end
        end
    end

    local cachedItem = cachedItemWidget[destButtonCache.itemId]
    if cachedItem then
        for index, widget in pairs(cachedItem) do
            if button == widget then
                table.remove(cachedItem, index)
            end
        end
    end
    local isButtonEmpty = buttonIsEmpty(destButton)
    if button.cache.actionType == UseTypes["chatText"] then
        ApiJson.createOrUpdateText(tonumber(destBarID), tonumber(destButtonID), button.cache.param,
            button.cache.sendAutomatic, button.cache.aimOption)
    elseif button.cache.actionType == UseTypes["specialAction"] then
        ApiJson.createOrUpdateSpecialAction(tonumber(destBarID), tonumber(destButtonID), button.cache.specialAction)
    elseif itemId ~= 0 then
        ApiJson.createOrUpdateAction(tonumber(destBarID), tonumber(destButtonID),
            getActionName(button.cache.actionType), itemId, button.cache.upgradeTier)
    elseif button.cache.isPassive then
        ApiJson.createOrUpdatePassive(tonumber(destBarID), tonumber(destButtonID), 1)
    end
    updateButton(destButton)
    if isButtonEmpty then
        ApiJson.removeAction(tonumber(draggedBarID), tonumber(draggedButtonID))
        removeCooldown(destButton)
        resetDragWidget(self, button)
    else
        if destButtonCache.actionType == UseTypes["chatText"] then
            ApiJson.createOrUpdateText(tonumber(draggedBarID), tonumber(draggedButtonID), destButtonCache.param,
                destButtonCache.sendAutomatic, destButtonCache.aimOption)
        elseif destButtonCache.actionType == UseTypes["specialAction"] then
            ApiJson.createOrUpdateSpecialAction(tonumber(draggedBarID), tonumber(draggedButtonID),
                destButtonCache.specialAction)
        elseif destButtonCache.itemId ~= 0 then
            ApiJson.createOrUpdateAction(tonumber(draggedBarID), tonumber(draggedButtonID),
                getActionName(destButtonCache.actionType), destButtonCache.itemId, destButtonCache.upgradeTier)
        elseif destButtonCache.isPassive then
            ApiJson.createOrUpdatePassive(tonumber(draggedBarID), tonumber(draggedButtonID), 1)
        end

        removeCooldown(destButton)
        resetDragWidget(self, button)
    end
    self:setBorderColor('alpha')
end

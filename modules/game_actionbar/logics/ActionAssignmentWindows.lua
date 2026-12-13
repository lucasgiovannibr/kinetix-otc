-- /*=============================================
-- =            Assignment windows               =
-- =============================================*/
-- Assign Spell, Object, Text and Passive (otui/assign.otui) and Edit Hotkey (logics/ActionHotkeys.lua): one window at
-- a time. The caption names the button ("Assign Spell to Action Button 1.2"); a window opened for something that is
-- not an action button (custom hotkeys of the Options) uses the short caption ("Assign Spell").
local assignWindow = nil

function getAssignWindow()
    return assignWindow
end

-- a window made elsewhere (Edit Hotkey) that the next one closes
function setAssignWindow(window)
    closeAssignWindow()
    assignWindow = window
end

function closeAssignWindow()
    if assignWindow then
        local window = assignWindow
        assignWindow = nil
        window:destroy()
    end
end

-- actionbar_button_identifier: "Action Button %1.%2"
function getActionButtonName(button)
    local bar, slot = button:getId():match('^(%d+)%.(%d+)$')
    return tr('Action Button %s.%s', bar, slot)
end

-- style: one of otui/assign.otui; button: nil for the short caption
function openAssignWindow(style, caption, shortCaption, button)
    closeAssignWindow()
    local window = g_ui.createWidget(style, rootWidget)
    if button then
        window:setText(tr(caption, getActionButtonName(button)))
    else
        window:setText(tr(shortCaption))
    end
    window.buttons = window:recursiveGetChildById('buttons')
    assignWindow = window
    window:raise()
    window:focus()
    return window
end

local function child(window, id)
    return window:recursiveGetChildById(id)
end

-- Ok, Apply and Cancel; Enter is Ok and Esc is Cancel (onReturnPressedFunction and onCancelPressedFunction)
local function bindButtons(window, accept, cancel)
    cancel = cancel or closeAssignWindow
    local buttons = window.buttons
    buttons.ok.onClick = function() accept(true) end
    buttons.apply.onClick = function() accept(false) end
    buttons.cancel.onClick = function() cancel() end
    window.onEnter = function()
        if buttons.ok:isEnabled() then
            accept(true)
        end
    end
    window.onEscape = function() cancel() end
end

local function setAcceptEnabled(window, enabled)
    window.buttons.ok:setEnabled(enabled)
    window.buttons.apply:setEnabled(enabled)
end

-- `custom` (optional) assigns to something that is not an action button:
-- { words, parameter, onAccept(words, parameter), onClose() }
function assignSpell(button, multiSlotIndex, custom)
    if not custom and button:getParent():getParent().locked then
        alert(tr('Action bar is locked'))
        return
    end
    local ui = openAssignWindow('AssignSpellDialog', 'Assign Spell to %s', 'Assign Spell', not custom and button)
    if custom then
        connect(ui, { onDestroy = function() addEvent(custom.onClose) end })
    end

    local spellList = child(ui, 'spellList')
    local preview = child(ui, 'preview')
    local search = child(ui, 'search')
    local paramLabel = child(ui, 'paramLabel')
    local paramText = child(ui, 'paramText')
    local learntBox = child(ui, 'learnt')
    -- 15.40 Target Options: how the spell is aimed (see game_spellaim); saved with the button
    local aimLabel = child(ui, 'aimLabel')
    local aimOptions = child(ui, 'aimOptions')
    local aimGroup
    -- outside the game there is no character to filter by
    local localPlayer = g_game.getLocalPlayer()
    local playerVocation = localPlayer and translateVocation(localPlayer:getVocation()) or 0
    local playerLevel = localPlayer and localPlayer:getLevel() or 0
    local spells = modules.gamelib.SpellInfo['Default']
    local defaultIconsFolder = SpelllistSettings['Default'].iconFile
    local radio

    local preselectSpellData, preselectCastParam, preselectAimOption = nil, nil, nil
    if custom then
        if custom.words then
            preselectSpellData = Spells.getSpellDataByParamWords(custom.words:lower())
            preselectCastParam = custom.parameter
        end
    elseif multiSlotIndex and button.cache and button.cache.multiActions then
        local slot = button.cache.multiActions[multiSlotIndex]
        if slot and slot["chatText"] then
            local spellData, param = Spells.getSpellDataByParamWords(slot["chatText"]:lower())
            if spellData then
                preselectSpellData = spellData
                preselectAimOption = slot["aimOption"]
                if param then
                    preselectCastParam = param:gsub('"', '')
                end
            end
        end
    elseif button.cache.spellData and not button.cache.isRuneSpell then
        preselectSpellData = button.cache.spellData
        preselectCastParam = button.cache.castParam
        preselectAimOption = button.cache.aimOption
    end

    -- name, then the formula with what is typed as parameter (or "No spell selected")
    local function updatePreview()
        local selected = radio and radio:getSelectedWidget()
        if not selected then
            preview.icon:setImageSource('')
            preview.text:setText(tr('No spell selected'))
            return
        end
        local name, words = selected:getText():match('^(.-)\n(.*)$')
        local param = paramText:getText()
        preview.text:setText(name .. '\n' .. words .. (param ~= '' and (' ' .. param) or ''))
        preview.icon:setImageSource(selected.source)
        preview.icon:setImageClip(selected.clip)
    end

    -- Target Options of the selected spell: radios for the spells that can be aimed, "None" for the others.
    -- The saved option only applies to the spell that was saved on the button.
    local function showAimOptions(selected)
        if aimGroup then
            aimGroup:destroy()
            aimGroup = nil
        end
        aimOptions:destroyChildren()
        local words = selected and selected:getText():match("\n(.*)")
        local options = (not custom and words) and modules.game_spellaim.getAimOptions(words) or nil
        aimLabel:setEnabled(options ~= nil)
        if not options then
            local none = g_ui.createWidget('TibiaText', aimOptions)
            none:setHeight(14)
            none:setText(tr('None'))
            none:setEnabled(false)
            return
        end

        local wanted = modules.game_spellaim.getDefaultAimOption(words)
        if preselectSpellData and selected:getId() == tostring(preselectSpellData.id) and preselectAimOption and
            modules.game_spellaim.isValidAimOption(words, preselectAimOption) then
            wanted = preselectAimOption
        end
        aimGroup = UIRadioGroup.create()
        for _, option in ipairs(options) do
            local widget = g_ui.createWidget('TibiaTextRadioButton', aimOptions)
            widget:setText(tr(option.text))
            widget.aimValue = option.value
            aimGroup:addWidget(widget)
            if option.value == wanted then
                aimGroup:selectWidget(widget)
            end
        end
        if not aimGroup:getSelectedWidget() then
            aimGroup:selectWidget(aimOptions:getFirstChild())
        end
    end

    local function showSelected(selected)
        showAimOptions(selected)
        local needsParam = selected and selected.param or false
        paramLabel:setEnabled(needsParam)
        paramText:setEnabled(needsParam)
        paramText:clearText()
        -- parameterHints of the official spells.json; the OTML takes off the outer quotes, hence the doubled ones
        paramText:mergeStyle({ placeholder = needsParam and '""name""' or '' })
        if selected and selected:getText():lower():find("levitate") then
            paramText:setText("up|down")
        end
        setAcceptEnabled(ui, selected ~= nil)
        updatePreview()
    end
    paramText.onTextChange = updatePreview

    local function filter()
        local text = search:getText():lower()
        for _, row in ipairs(spellList:getChildren()) do
            row:setVisible(text == '' or row:getText():lower():find(text, 1, true) ~= nil)
        end
    end
    search.onTextChange = filter

    -- "learnt" lists what the character can already cast: vocation and level
    local function populate(onlyLearnt)
        if radio then
            radio:destroy()
        end
        spellList:destroyChildren()
        radio = UIRadioGroup.create()
        for spellName, spellData in pairs(spells) do
            local usable = playerVocation == 0 or (table.contains(spellData.vocations, playerVocation) and
                               (not spellData.level or playerLevel >= spellData.level))
            if not onlyLearnt or usable then
                local widget = g_ui.createWidget('SpellPreview', spellList)
                radio:addWidget(widget)
                widget:setId(spellData.id)
                widget:setText(spellName .. "\n" .. spellData.words)
                widget.voc = spellData.vocations
                widget.param = spellData.parameter
                widget.source = defaultIconsFolder
                widget.clip = Spells.getImageClip(spellData.clientId)
                widget.image:setImageSource(widget.source)
                widget.image:setImageClip(widget.clip)
                if spellData.level then
                    widget.levelLabel:setVisible(true)
                    widget.levelLabel:setText(tr('Level') .. ': ' .. spellData.level)
                    widget.image.gray:setVisible(playerVocation ~= 0 and playerLevel < spellData.level)
                end
                local primaryGroup = Spells.getPrimaryGroup(spellData)
                if primaryGroup ~= -1 then
                    local offSet = (primaryGroup == 2 and 20) or (primaryGroup == 3 and 40) or 0
                    widget.imageGroup:setImageClip(offSet .. " 0 20 20")
                    widget.imageGroup:setVisible(true)
                end
            end
        end

        local widgets = spellList:getChildren()
        table.sort(widgets, function(a, b)
            return a:getText() < b:getText()
        end)
        for i, widget in ipairs(widgets) do
            spellList:moveChildToIndex(widget, i)
        end
        -- SpellList.qml: marginNarrow above the first icon and below the last one, half of it between rows
        if widgets[1] then
            widgets[1]:setHeight(35)
            widgets[1].image:setMarginTop(2)
            widgets[#widgets]:setHeight(widgets[#widgets]:getHeight() + (#widgets > 1 and 1 or 0))
        end

        radio.onSelectionChange = function(_, selected)
            showSelected(selected)
        end

        for _, widget in ipairs(widgets) do
            if preselectSpellData and widget:getId() == tostring(preselectSpellData.id) then
                radio:selectWidget(widget)
                spellList:ensureChildVisible(widget)
                if preselectSpellData.parameter and preselectCastParam then
                    paramText:setText(preselectCastParam)
                    paramText:setCursorPos(#preselectCastParam)
                end
                return
            end
        end
        if widgets[1] then
            radio:selectWidget(widgets[1])
        else
            showSelected(nil)
        end
    end

    learntBox:setChecked(true)
    learntBox.onCheckChange = function(_, checked)
        populate(checked)
        -- the rebuilt list keeps what is typed in the search field
        filter()
    end
    populate(true)
    search:focus()

    local function okFunc(destroy)
        local selected = radio:getSelectedWidget()
        if not selected then
            closeAssignWindow()
            return
        end

        local param = string.match(selected:getText(), "\n(.*)")
        local paramValue = paramText:getText()
        local check = param .. " " .. paramValue
        if check:find("utevo res ina") then
            param = "utevo res ina"
            paramValue = paramValue:gsub("ina ", "")
        end
        if paramValue:lower():find("up|down") then
            paramValue = ""
        end

        if custom then
            custom.onAccept(param, (paramValue:gsub('"', '')))
        else
            if paramValue ~= '' then
                param = param .. ' "' .. paramValue:gsub('"', '') .. '"'
            end
            local aimSelected = aimGroup and aimGroup:getSelectedWidget()
            local aimOption = aimSelected and aimSelected.aimValue or nil
            local barID, buttonID = string.match(button:getId(), "(.*)%.(.*)")
            if multiSlotIndex then
                if not button.cache.multiActions then button.cache.multiActions = {{}, {}, {}} end
                button.cache.multiActions[multiSlotIndex] = {chatText = param, sendAutomatically = true, aimOption = aimOption}
                ApiJson.createOrUpdateMultiText(tonumber(barID), tonumber(buttonID), multiSlotIndex, param, true, aimOption)
                if updateMultiButtonState then updateMultiButtonState(button) end
                if assignMultiAction then assignMultiAction(button, true) end
            else
                ApiJson.createOrUpdateText(tonumber(barID), tonumber(buttonID), param, true, aimOption)
                updateButton(button)
            end
        end

        if destroy then
            closeAssignWindow()
        end
    end
    bindButtons(ui, okFunc)
end

-- `custom` (optional): { text, sendAutomatically, onAccept(text, sendAutomatically), onClose() }
function assignText(button, multiSlotIndex, custom)
    if not custom and button:getParent():getParent().locked then
        alert(tr('Action bar is locked'))
        return
    end
    local ui = openAssignWindow('AssignTextDialog', 'Assign Text to %s', 'Assign Text', not custom and button)
    if custom then
        connect(ui, { onDestroy = function() addEvent(custom.onClose) end })
    end
    local textWidget = child(ui, 'text')
    local tickWidget = child(ui, 'tick')
    local param = ''
    local sendAuto = false
    if custom then
        param = custom.text or ''
        sendAuto = custom.sendAutomatically
    elseif multiSlotIndex and button.cache and button.cache.multiActions then
        local slot = button.cache.multiActions[multiSlotIndex]
        if slot and slot["chatText"] then
            param = slot["chatText"]
            sendAuto = slot["sendAutomatically"] or false
        end
    else
        param = button.cache.param or ''
        sendAuto = button.cache.sendAutomatic or false
    end
    textWidget:setText(param)
    textWidget:setCursorPos(#param)
    textWidget.onTextChange = function(_, text)
        setAcceptEnabled(ui, #text > 0)
    end
    textWidget:focus()
    local hasText = #param > 0
    -- a new text is sent automatically by default
    tickWidget:setChecked(not hasText or sendAuto or false)
    setAcceptEnabled(ui, hasText)
    local function saveText(closeAfter)
        local autoSay = tickWidget:isChecked()
        local text = textWidget:getText()
        if text == '' then
            return
        end
        if custom then
            custom.onAccept(text, autoSay)
        else
            local formattedText = Spells.getSpellFormatedName(text)
            local barID, buttonID = string.match(button:getId(), "(.*)%.(.*)")
            if multiSlotIndex then
                if not button.cache.multiActions then button.cache.multiActions = {{}, {}, {}} end
                button.cache.multiActions[multiSlotIndex] = {chatText = formattedText, sendAutomatically = autoSay}
                ApiJson.createOrUpdateMultiText(tonumber(barID), tonumber(buttonID), multiSlotIndex, formattedText, autoSay)
                if updateMultiButtonState then updateMultiButtonState(button) end
                if assignMultiAction then assignMultiAction(button, true) end
            else
                ApiJson.createOrUpdateText(tonumber(barID), tonumber(buttonID), formattedText, autoSay)
                updateButton(button)
            end
        end
        if closeAfter then
            closeAssignWindow()
        end
    end
    bindButtons(ui, saveText)
end

-- /*=============================================
-- =            Assign Object                    =
-- =============================================*/
local function canEquipItem(item)
    if item:isContainer() then
        return false
    end
    if item:getClothSlot() == 0 and (item:getClassification() > 0 or item:isAmmo()) then
        return true
    end

    if item:getClothSlot() > 0 or (item:getClothSlot() == 0 and item:hasWearout()) then
        return true
    end
    return false
end

-- the six options of the window, in the official order, and their exclusion
local OBJECT_USE_TYPES = { 'UseOnYourself', 'UseOnTarget', 'SelectUseTarget', 'UseAtCursorPosition', 'Equip', 'Use' }

local function objectOptions(ui)
    local group = UIRadioGroup.create()
    local boxes = {}
    for _, useType in ipairs(OBJECT_USE_TYPES) do
        local box = child(ui, useType)
        box.useType = useType
        box:setEnabled(false)
        box:setChecked(false)
        group:addWidget(box)
        boxes[useType] = box
    end
    connect(ui, { onDestroy = function() group:destroy() end })
    return group, boxes
end

function assignItem(button, itemId, itemTier, dragEvent, multiSlotIndex)
    if not isLoaded then
        return true
    end
    if not button.item then
        local parent = button:getParent()
        local id = button:getId()
        updateButton(button)
        button = parent:getChildById(id)
        if not button or not button.item then
            return
        end
    end
    local item = button.item:getItem()
    local actionbar = button:getParent():getParent()
    if actionbar.locked then
        updateButton(button)
        return
    end
    if dragEvent and not multiSlotIndex then
        updateButton(button)
        return
    end
    local ui = openAssignWindow('AssignObjectDialog', 'Assign Object to %s', 'Assign Object', button)
    local itemWidget = child(ui, 'item')
    child(ui, 'select').onClick = function()
        closeAssignWindow()
        assignItemEvent(button, multiSlotIndex)
    end
    local preselectActionType = nil
    local preselectItemId = nil
    local preselectSmartMode = not multiSlotIndex and button.cache and button.cache.smartMode or false
    if multiSlotIndex and button.cache and button.cache.multiActions then
        local slot = button.cache.multiActions[multiSlotIndex]
        if slot and slot["useObject"] then
            preselectItemId = slot["useObject"]
            preselectActionType = slot["useType"]
            preselectSmartMode = slot["useEquipSmartMode"] == true
        end
    end
    local fromSelect
    if multiSlotIndex then
        fromSelect = preselectItemId and preselectItemId ~= itemId or false
    else
        fromSelect = button.item:getItemId() > 0 and button.item:getItemId() ~= itemId
    end
    itemWidget:setItemId(itemId)
    if not item or item:getId() == 0 then
        item = itemWidget:getItem()
    end
    if item:getClassification() == 0 then
        itemTier = 0
    end
    if itemWidget:getItem() then
        ItemsDatabase.setTier(itemWidget, itemTier, false)
    end

    local group, boxes = objectOptions(ui)
    local activeActionType = multiSlotIndex and preselectActionType or button.cache.actionType
    local function wanted(useType)
        return fromSelect or activeActionType == 0 or activeActionType == useType or
            activeActionType == UseTypes[useType]
    end
    local selectedBox = nil

    -- UseTypes: UseOnYourself=1, UseOnTarget=2, SelectUseTarget=3, UseAtCursorPosition=9
    if item:isMultiUse() then
        local wearable = item:getClothSlot() > 0 or (item:getClothSlot() == 0 and item:getClassification() > 0)
        for _, useType in ipairs({ 'UseOnYourself', 'UseOnTarget', 'SelectUseTarget', 'UseAtCursorPosition' }) do
            boxes[useType]:setEnabled(true)
            if not selectedBox and not wearable and wanted(useType) then
                selectedBox = boxes[useType]
            end
        end
    end
    -- UseTypes: Equip=4
    if canEquipItem(item) then
        boxes.Equip:setEnabled(true)
        if not selectedBox and wanted('Equip') then
            selectedBox = boxes.Equip
        end
    end
    -- UseTypes: Use=5 (usable objects that are not multi-use)
    if (item:isUsable() and not item:isMultiUse()) or item:isContainer() then
        boxes.Use:setEnabled(true)
        if not selectedBox and wanted('Use') then
            selectedBox = boxes.Use
        end
    end
    if not selectedBox then
        for _, useType in ipairs(OBJECT_USE_TYPES) do
            if boxes[useType]:isEnabled() then
                selectedBox = boxes[useType]
                break
            end
        end
    end
    if selectedBox then
        group:selectWidget(selectedBox)
    end
    setAcceptEnabled(ui, item and item:getId() > 100)

    -- official useEquipSmartModeCheckBox: visible for objects that change when worn, enabled with Equip chosen
    local smartBox = child(ui, 'smartMode')
    smartBox:setVisible(canHaveSmartMode(itemId))
    smartBox:setChecked(preselectSmartMode and not fromSelect)
    local function updateSmartBox()
        smartBox:setEnabled(group:getSelectedWidget() == boxes.Equip)
    end
    updateSmartBox()
    connect(group, { onSelectionChange = updateSmartBox })
    -- the row is as high as its taller column (official RowLayout)
    local options, body = child(ui, 'options'), child(ui, 'body')
    local function fitBody()
        body:setHeight(math.max(111, options:getHeight()))
    end
    connect(options, { onGeometryChange = fitBody })
    fitBody()

    local function okFunc(destroy)
        local selectedWidget = group:getSelectedWidget()
        local selected = selectedWidget and selectedWidget.useType
        if not selected then
            return
        end
        local smartMode = selected == 'Equip' and smartBox:isVisible() and smartBox:isChecked()
        local barID, buttonID = string.match(button:getId(), "^(%d+)%.(%d+)$")
        if not barID or not buttonID then
            return
        end
        local cache = getButtonCache(button)
        local cachedItem = cachedItemWidget[cache.itemId]
        if cachedItem then
            for index, widget in pairs(cachedItem) do
                if button == widget then
                    table.remove(cachedItem, index)
                    break
                end
            end
        end
        if multiSlotIndex then
            if not button.cache.multiActions then button.cache.multiActions = {{}, {}, {}} end
            button.cache.multiActions[multiSlotIndex] = {useObject = itemId, useType = selected, upgradeTier = itemTier, useEquipSmartMode = smartMode}
            ApiJson.createOrUpdateMultiAction(tonumber(barID), tonumber(buttonID), multiSlotIndex, selected, itemId, itemTier, smartMode)
            if updateMultiButtonState then updateMultiButtonState(button) end
            if assignMultiAction then assignMultiAction(button, true) end
        else
            ApiJson.createOrUpdateAction(tonumber(barID), tonumber(buttonID), selected, itemId, itemTier, smartMode)
            updateButton(button)
        end

        if destroy then
            closeAssignWindow()
        end
    end
    bindButtons(ui, okFunc, function()
        updateButton(button)
        closeAssignWindow()
    end)
end

-- /*=============================================
-- =            Assign Passive                   =
-- =============================================*/
function assignPassive(button)
    local actionbar = button:getParent():getParent()
    if actionbar.locked then
        alert(tr('Action bar is locked'))
        return
    end
    local ui = openAssignWindow('AssignPassiveDialog', 'Assign Passive to %s', 'Assign Passive', button)
    local radio = UIRadioGroup.create()
    connect(ui, { onDestroy = function() radio:destroy() end })
    local passiveList = child(ui, 'passiveList')
    local preview = child(ui, 'preview')
    local current = button.cache and button.cache.passiveId
    for id, passiveData in pairs(PassiveAbilities) do
        local widget = g_ui.createWidget('PassivePreview', passiveList)
        radio:addWidget(widget)
        widget:setId(id)
        widget:setText(passiveData.name)
        widget.image:setImageSource(passiveData.icon)
        widget.source = passiveData.icon
    end
    local function showSelected(selected)
        preview.text:setText(selected and selected:getText() or tr('No passive ability selected'))
        preview.icon:setImageSource(selected and selected.source or '')
        setAcceptEnabled(ui, selected ~= nil)
        if selected then
            passiveList:ensureChildVisible(selected)
        end
    end
    radio.onSelectionChange = function(_, selected)
        showSelected(selected)
    end
    local passiveChildren = passiveList:getChildren()
    local first = current and passiveList:getChildById(tostring(current)) or passiveChildren[1]
    if first then
        radio:selectWidget(first)
    else
        showSelected(nil)
    end
    local function okFunc(destroy)
        local selected = radio:getSelectedWidget()
        if not selected then
            return
        end
        local barID, buttonID = string.match(button:getId(), "(.*)%.(.*)")
        ApiJson.createOrUpdatePassive(tonumber(barID), tonumber(buttonID), tonumber(selected:getId()))
        updateButton(button)
        if destroy then
            closeAssignWindow()
        end
    end
    bindButtons(ui, okFunc)
end

function assignSpecialAction(button, mousePos)
    local actionbar = button:getParent():getParent()
    if actionbar.locked then
        alert(tr('Action bar is locked'))
        return
    end

    local menu = g_ui.createWidget('PopupMenu')
    menu:setGameMenu(true)

    for _, specialAction in ipairs(ActionBarSpecialActions) do
        menu:addOption(specialAction.text, function()
            local barID, buttonID = string.match(button:getId(), "(.*)%.(.*)")
            ApiJson.createOrUpdateSpecialAction(tonumber(barID), tonumber(buttonID), specialAction.id)
            updateButton(button)
        end)
    end

    if button.cache and button.cache.specialAction then
        menu:addSeparator()
        menu:addOption(tr("Clear Assigned Action"), function()
            clearButton(button, true)
        end)
    end

    menu:display(mousePos)
end

-- /*=============================================
-- =            item Event external          =
-- =============================================*/
-- id and tier of the object picked with the crosshair, nil when it cannot be assigned
local function getPickedObject(target)
    local thing = target and (target.item or (target.tile and target.tile:getTopUseThing()))
    if not thing or not thing:isItem() then
        return nil
    end
    local itemType = g_things.getThingType(thing:getId(), ThingCategoryItem)
    if not itemType or not itemType:isPickupable() then
        return nil
    end
    return thing:getId(), target.item and thing:getTier() or 0
end

function assignItemEvent(button, multiSlotIndex)
    TargetSelection.start(function(target, reason)
        if reason == 'cancelled' then
            return
        end
        local itemId, itemTier = getPickedObject(target)
        if not itemId then
            modules.game_textmessage.displayFailureMessage(tr('Invalid object'))
            return
        end
        assignItem(button, itemId, itemTier, false, multiSlotIndex)
    end)
end

-- /*=============================================
-- =      Custom hotkeys (options window)        =
-- =============================================*/
function assignCustomSpell(words, parameter, onAccept, onClose)
    assignSpell(nil, nil, { words = words, parameter = parameter, onAccept = onAccept, onClose = onClose })
    return assignWindow ~= nil
end

function assignCustomText(text, sendAutomatically, onAccept, onClose)
    assignText(nil, nil, { text = text, sendAutomatically = sendAutomatically, onAccept = onAccept, onClose = onClose })
    return assignWindow ~= nil
end

-- same window the action bar uses, for an object picked with the crosshair
function showCustomObjectWindow(itemId, onAccept, onClose)
    local ui = openAssignWindow('AssignObjectDialog', nil, 'Assign Object')
    local reselecting = false
    connect(ui, { onDestroy = function()
        if not reselecting then
            addEvent(onClose)
        end
    end })

    local itemWidget = child(ui, 'item')
    itemWidget:setItemId(itemId)
    local item = itemWidget:getItem()
    local usable = {
        UseOnYourself = item:isMultiUse(),
        UseOnTarget = item:isMultiUse(),
        SelectUseTarget = item:isMultiUse(),
        UseAtCursorPosition = false, -- not supported by custom hotkeys
        Equip = canEquipItem(item),
        Use = (item:isUsable() and not item:isMultiUse()) or item:isContainer()
    }
    local group, boxes = objectOptions(ui)
    for _, useType in ipairs(OBJECT_USE_TYPES) do
        boxes[useType]:setEnabled(usable[useType] == true)
        if usable[useType] and not group:getSelectedWidget() then
            group:selectWidget(boxes[useType])
        end
    end
    setAcceptEnabled(ui, group:getSelectedWidget() ~= nil)

    local function okFunc(destroy)
        local selected = group:getSelectedWidget()
        if selected then
            onAccept(itemId, selected.useType)
        end
        if destroy then
            closeAssignWindow()
        end
    end
    bindButtons(ui, okFunc)
    child(ui, 'select').onClick = function()
        reselecting = true
        closeAssignWindow()
        if not assignCustomObject(onAccept, onClose) then
            addEvent(onClose)
        end
    end
end

-- returns false when the crosshair cannot be used (outside the game)
function assignCustomObject(onAccept, onClose)
    if not g_game.isOnline() then
        return false
    end

    return TargetSelection.start(function(target, reason)
        local itemId = getPickedObject(target)
        if itemId then
            showCustomObjectWindow(itemId, onAccept, onClose)
            return
        end
        if reason ~= 'cancelled' then
            modules.game_textmessage.displayFailureMessage(tr('Invalid object'))
        end
        addEvent(onClose)
    end)
end

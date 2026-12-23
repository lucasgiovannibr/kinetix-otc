local actionNameLimit = 39
local changedOptions = {}
local changedKeybinds = {}
local changedHotkeys = {}
local presetWindow = nil
local actionSearchEvent
local keyEditWindow = nil
local chatModeGroup
-- which of the three hotkey pages is showing: 'general', 'actionbar' or 'custom'
local hotkeyPage = 'general'
-- text of the action cells: $text-white-caption for the category, $text-textfield for the action
-- colours of the hotkey table (OptionsPageHotkeys.qml: category in white2, action in TibiaText "Dialog"), from the
-- KeybindColor* styles of styles/controls/keybinds.otui (tokens of data/styles/0-tokens.otui)
local function keybindColor(name)
    local style = g_ui.getStyle('KeybindColor' .. name)
    return style and style.color
end
local actionBarNames = { 'Bottom', 'Bottom', 'Bottom', 'Left', 'Left', 'Left', 'Right', 'Right', 'Right' }

-- the English names are the key of the saved hotkeys (Keybind, row.category and row.action): only the shown text is
-- translated
local function keybindName(category, action)
    return string.format('%s: %s', tr(category), tr(action))
end

local function actionBarPrefix(barId)
    return tr(actionBarNames[barId] .. ' Action Bar:')
end

local function getChatModeName()
    return getChatMode() == CHAT_MODE.ON and 'chatOn' or 'chatOff'
end

function setHotkeyPage(page)
    hotkeyPage = page
    local buttons = panels.keybindsPanel.buttons
    buttons.newAction:setVisible(page == 'custom')
    buttons.newAction:setEnabled(page == 'custom')
    buttons.reset:setEnabled(true)
    panels.keybindsPanel.search.field:clearText()
    updateKeybinds()
    panels.keybindsPanel.tablePanel.keybinds:scrollToTop()
end

-- controls and keybinds
function addNewPreset()
    presetWindow:setText(tr('Add hotkey preset'))

    presetWindow.info:setText(tr('Enter a name for the new preset:'))

    presetWindow.field:clearText()
    presetWindow.field:show()
    presetWindow.field:focus()

    presetWindow.action = 'add'

    presetWindow:show()
    presetWindow:raise()
    presetWindow:focus()

    controller.ui:hide()
end

function copyPreset()
    presetWindow:setText(tr('Copy hotkey preset'))

    presetWindow.info:setText(tr('Enter a name for the new preset:'))

    presetWindow.field:clearText()
    presetWindow.field:show()
    presetWindow.field:focus()

    presetWindow.action = 'copy'
    presetWindow:show()
    presetWindow:raise()
    presetWindow:focus()

    controller.ui:hide()
end

function renamePreset()
    presetWindow:setText(tr('Rename hotkey preset'))

    presetWindow.info:setText(tr('Enter a new name for the preset:'))

    presetWindow.field:setText(panels.keybindsPanel.presets.list:getCurrentOption().text)
    presetWindow.field:setCursorPos(1000)
    presetWindow.field:show()
    presetWindow.field:focus()

    presetWindow.action = 'rename'
    presetWindow:show()
    presetWindow:raise()
    presetWindow:focus()

    controller.ui:hide()
end

function removePreset()
    presetWindow:setText(tr('Warning'))

    presetWindow.info:setText(tr('Do you really want to delete the hotkey preset \'%s\'?',
        panels.keybindsPanel.presets.list:getCurrentOption().text))
    presetWindow.field:hide()
    presetWindow.action = 'remove'
    presetWindow:show()
    presetWindow:raise()
    presetWindow:focus()

    controller.ui:hide()
end

function okPresetWindow()
    local presetName = presetWindow.field:getText():trim()
    local selectedPreset = panels.keybindsPanel.presets.list:getCurrentOption().text

    presetWindow:hide()
    show()

    if presetWindow.action == 'add' then
        Keybind.newPreset(presetName)
        if modules.game_actionbar and modules.game_actionbar.createHotkeySet then
            modules.game_actionbar.createHotkeySet(presetName, nil)
        end
        panels.keybindsPanel.presets.list:addOption(presetName)
        panels.keybindsPanel.presets.list:setCurrentOption(presetName)
    elseif presetWindow.action == 'copy' then
        if not Keybind.copyPreset(selectedPreset, presetName) then
            return
        end
        if modules.game_actionbar and modules.game_actionbar.createHotkeySet then
            modules.game_actionbar.createHotkeySet(presetName, selectedPreset)
        end
        panels.keybindsPanel.presets.list:addOption(presetName)
        panels.keybindsPanel.presets.list:setCurrentOption(presetName)
    elseif presetWindow.action == 'rename' then
        if selectedPreset ~= presetName then
            panels.keybindsPanel.presets.list:updateCurrentOption(presetName)
            if changedOptions['currentPreset'] then
                changedOptions['currentPreset'].value = presetName
            end
            Keybind.renamePreset(selectedPreset, presetName)
            if modules.game_actionbar and modules.game_actionbar.renameHotkeySet then
                modules.game_actionbar.renameHotkeySet(selectedPreset, presetName)
            end
        end
    elseif presetWindow.action == 'remove' then
        if Keybind.removePreset(selectedPreset) then
            panels.keybindsPanel.presets.list:removeOption(selectedPreset)
            if modules.game_actionbar and modules.game_actionbar.removeHotkeySet then
                modules.game_actionbar.removeHotkeySet(selectedPreset)
                if modules.game_actionbar.selectHotkeySet then
                    modules.game_actionbar.selectHotkeySet(Keybind.currentPreset)
                end
            end
        end
    end
end

function cancelPresetWindow()
    presetWindow:hide()
    show()
end

-- caption and text of the official RecordKeyboardShortcutDialog
local function setKeyEditName(name)
    keyEditWindow:setText(tr('Edit Hotkey for "%s"', name))
    keyEditWindow.info:setText(
        tr('Click "Ok" to assign the hotkey. Click "Clear" to remove\nthe hotkey from "%s".', name))
end

-- the red text keeps its place while hidden, as in the official dialog
local function setKeyEditUsed(used, fixed)
    keyEditWindow.buttons.ok:setEnabled(not fixed)
    keyEditWindow.used:setText(fixed and tr('This hotkey is already in use and cannot be overwritten.') or
        tr('This hotkey is already in use and will be overwritten.'))
    keyEditWindow.used:setOpacity((used or fixed) and 1 or 0)
end

function getChatModeLabel()
    return tr('Mode: "%s"', getChatMode() == CHAT_MODE.ON and tr('Chat On') or tr('Chat Off'))
end

-- the key belongs to a button of the action bars or to a custom hotkey of the preset shown
local function isKeyOfButtonOrHotkey(keyCombo)
    for _, hotkey in ipairs(Keybind.hotkeys[getChatMode()][Keybind.currentPreset] or {}) do
        if hotkey.primary == keyCombo or hotkey.secondary == keyCombo then
            return true
        end
    end
    local actionBar = modules.game_actionbar
    return actionBar and actionBar.getActionBarHotkeys and
        table.find(actionBar.getActionBarHotkeys(Keybind.currentPreset, getChatModeName()), keyCombo) ~= nil or false
end

-- the action or the hotkey that gets a key takes it from the ones that had it
local function takeKey(keyCombo, exceptIndex, exceptHotkeyId)
    if not keyCombo or keyCombo == '' then
        return
    end
    Keybind.releaseKeyCombo(keyCombo, getChatMode(), exceptIndex, exceptHotkeyId)
    if modules.game_actionbar and modules.game_actionbar.releaseActionBarHotkey then
        modules.game_actionbar.releaseActionBarHotkey(Keybind.currentPreset, getChatModeName(), keyCombo)
    end
end

function editKeybindKeyDown(widget, keyCode, keyboardModifiers)
    keyEditWindow.keyCombo:setText(determineKeyComboDesc(keyCode,
        keyEditWindow.alone:isVisible() and KeyboardNoModifier or keyboardModifiers))

    local category = nil
    local action = nil

    if keyEditWindow.keybind then
        category = keyEditWindow.keybind.category
        action = keyEditWindow.keybind.action
    end

    local keyCombo = keyEditWindow.keyCombo:getText()
    local keyUsed = Keybind.isKeyComboUsed(keyCombo, category, action, getChatMode()) or isKeyOfButtonOrHotkey(keyCombo)
    if not keyUsed then
        for _, change in ipairs(changedHotkeys) do
            if change.primary == keyCombo or change.secondary == keyCombo then
                keyUsed = true
                break
            end
        end
    end

    setKeyEditUsed(keyUsed, Keybind.reservedKeys[keyCombo])
end

function editKeybind(keybind)
    keyEditWindow.buttons.cancel.onClick = function()
        disconnect(keyEditWindow, {
            onKeyDown = editKeybindKeyDown
        })
        keyEditWindow:hide()
        keyEditWindow:ungrabKeyboard()
        show()
    end

    keyEditWindow.mode:setText(getChatModeLabel())
    setKeyEditUsed(false)
    keyEditWindow.alone:setVisible(keybind.alone)

    connect(keyEditWindow, {
        onKeyDown = editKeybindKeyDown
    })

    keyEditWindow:show()
    keyEditWindow:raise()
    keyEditWindow:focus()
    keyEditWindow:grabKeyboard()
    hide()
end

function editKeybindPrimary(button)
    local column = button:getParent()
    local row = column:getParent()
    local index = row.category .. '_' .. row.action
    local keybind = Keybind.getAction(row.category, row.action)
    local preset = panels.keybindsPanel.presets.list:getCurrentOption().text

    keyEditWindow.keybind = {
        category = row.category,
        action = row.action
    }

    setKeyEditName(keybindName(keybind.category, keybind.action))
    keyEditWindow.keyCombo:setText(Keybind.getKeybindKeys(row.category, row.action, getChatMode(), preset).primary)

    editKeybind(keybind)

    keyEditWindow.buttons.ok.onClick = function()
        local keyCombo = keyEditWindow.keyCombo:getText()

        column:setText(keyEditWindow.keyCombo:getText())

        if not changedKeybinds[preset] then
            changedKeybinds[preset] = {}
        end
        if not changedKeybinds[preset][index] then
            changedKeybinds[preset][index] = {}
        end
        changedKeybinds[preset][index].primary = {
            category = row.category,
            action = row.action,
            keyCombo = keyCombo
        }

        disconnect(keyEditWindow, {
            onKeyDown = editKeybindKeyDown
        })
        keyEditWindow:hide()
        keyEditWindow:ungrabKeyboard()
        show()
        applyChangedOptions()
    end

    keyEditWindow.buttons.clear.onClick = function()
        if not changedKeybinds[preset] then
            changedKeybinds[preset] = {}
        end
        if not changedKeybinds[preset][index] then
            changedKeybinds[preset][index] = {}
        end
        changedKeybinds[preset][index].primary = {
            category = row.category,
            action = row.action,
            keyCombo = ''
        }

        column:setText('')

        disconnect(keyEditWindow, {
            onKeyDown = editKeybindKeyDown
        })
        keyEditWindow:hide()
        keyEditWindow:ungrabKeyboard()
        show()
        applyChangedOptions()
    end
end

function editKeybindSecondary(button)
    local column = button:getParent()
    local row = column:getParent()
    local index = row.category .. '_' .. row.action
    local keybind = Keybind.getAction(row.category, row.action)
    local preset = panels.keybindsPanel.presets.list:getCurrentOption().text

    keyEditWindow.keybind = {
        category = row.category,
        action = row.action
    }

    setKeyEditName(keybindName(keybind.category, keybind.action))
    keyEditWindow.keyCombo:setText(Keybind.getKeybindKeys(row.category, row.action, getChatMode(), preset).secondary)

    editKeybind(keybind)

    keyEditWindow.buttons.ok.onClick = function()
        local keyCombo = keyEditWindow.keyCombo:getText()

        column:setText(keyEditWindow.keyCombo:getText())

        if not changedKeybinds[preset] then
            changedKeybinds[preset] = {}
        end
        if not changedKeybinds[preset][index] then
            changedKeybinds[preset][index] = {}
        end
        changedKeybinds[preset][index].secondary = {
            category = row.category,
            action = row.action,
            keyCombo = keyCombo
        }

        disconnect(keyEditWindow, {
            onKeyDown = editKeybindKeyDown
        })
        keyEditWindow:hide()
        keyEditWindow:ungrabKeyboard()
        show()
        applyChangedOptions()
    end

    keyEditWindow.buttons.clear.onClick = function()
        if not changedKeybinds[preset] then
            changedKeybinds[preset] = {}
        end
        if not changedKeybinds[preset][index] then
            changedKeybinds[preset][index] = {}
        end
        changedKeybinds[preset][index].secondary = {
            category = row.category,
            action = row.action,
            keyCombo = ''
        }

        column:setText('')

        disconnect(keyEditWindow, {
            onKeyDown = editKeybindKeyDown
        })
        keyEditWindow:hide()
        keyEditWindow:ungrabKeyboard()
        show()
        applyChangedOptions()
    end
end

-- every page of the hotkeys resets the three lists together: the custom hotkeys are deleted, the general and the action
-- bar ones go back to the default keys
-- ASSUMED(15.40): "all" is the preset shown, with both chat modes; the other presets stay
local function resetAllHotkeys()
    local preset = panels.keybindsPanel.presets.list:getCurrentOption()
    if not preset then
        return
    end
    for _, chatMode in ipairs({ CHAT_MODE.ON, CHAT_MODE.OFF }) do
        Keybind.removeAllHotkeys(chatMode)
    end
    if modules.game_actionbar and modules.game_actionbar.resetActionBarHotkeys then
        for _, chatMode in ipairs({ 'chatOn', 'chatOff' }) do
            modules.game_actionbar.resetActionBarHotkeys(preset.text, chatMode)
        end
    end
    changedOptions['resetKeybinds'] = { value = preset.text }
    updateKeybinds()
    applyChangedOptions()
    updateKeybinds()
end

function resetActions()
    requestReset(resetAllHotkeys,
        tr('You are about to delete all your "%s" and reset all key bindings of "%s" and "%s" to their default values.',
            tr('Custom Hotkeys'), tr('General Hotkeys'), tr('Action Bar Hotkeys')))
end

local function editActionBarKey(button)
    local column = button:getParent()
    local row = column:getParent()
    local chatMode = getChatModeName()
    local name = string.format('%s %s %d.%02d', actionBarPrefix(row.barId), tr('Action Button'), row.barId, row.buttonId)

    keyEditWindow.keybind = nil
    setKeyEditName(name)
    keyEditWindow.keyCombo:setText(column:getText())
    editHotkeyKey(name)

    local function finish(keyCombo)
        disconnect(keyEditWindow, {
            onKeyDown = editKeybindKeyDown
        })
        keyEditWindow:hide()
        keyEditWindow:ungrabKeyboard()
        modules.game_actionbar.setActionBarHotkey(chatMode, row.barId, row.buttonId, keyCombo)
        show()
        updateKeybinds()
    end

    keyEditWindow.buttons.ok.onClick = function()
        Keybind.releaseKeyCombo(keyEditWindow.keyCombo:getText(), getChatMode())
        finish(keyEditWindow.keyCombo:getText())
    end
    keyEditWindow.buttons.clear.onClick = function()
        finish('')
    end
end

local function updateActionBarKeybinds()
    if not (modules.game_actionbar and modules.game_actionbar.getActionBarHotkeys) then
        return
    end

    local preset = panels.keybindsPanel.presets.list:getCurrentOption()
    if not preset then
        return
    end

    local keys = modules.game_actionbar.getActionBarHotkeys(preset.text, getChatModeName())
    local table_ = panels.keybindsPanel.tablePanel.keybinds
    for barId = 1, #actionBarNames do
        for buttonId = 1, 50 do
            local prefix = actionBarPrefix(barId)
            local row = table_:addRow({ {
                coloredText = {
                    text = string.format('[color=%s]%s[/color] %s %d.%02d', keybindColor('Category'), prefix, tr('Action Button'), barId, buttonId),
                    color = keybindColor('Action')
                },
                width = 290
            }, {
                style = 'EditableKeybindsTableColumn',
                text = keys[string.format('%d.%d', barId, buttonId)] or '',
                width = 100
            }, {
                style = 'KeybindsTableColumn',
                text = ''
            } })
            row.barId = barId
            row.buttonId = buttonId
            row.englishName = string.format('%s Action Bar: Action Button %d.%02d', actionBarNames[barId], barId, buttonId)
            row:getChildByIndex(2).edit.onClick = editActionBarKey
        end
    end
end

-- ------------------------------------------------------------ custom hotkeys
-- They are Keybind hotkeys (corelib/keybind.lua): saved per preset and chat mode
-- and executed in game. The assignment windows belong to game_actionbar.
local objectActionNames = {
    [HOTKEY_ACTION.USE_YOURSELF] = '(use object on yourself)',
    [HOTKEY_ACTION.USE_CROSSHAIR] = '(use object with crosshair)',
    [HOTKEY_ACTION.USE_TARGET] = '(use object on target)',
    [HOTKEY_ACTION.USE_CURSOR] = '(use object at mouse cursor)',
    [HOTKEY_ACTION.EQUIP] = '(equip/unequip object)',
    [HOTKEY_ACTION.USE] = '(use object)'
}
local objectUseTypes = {
    UseOnYourself = HOTKEY_ACTION.USE_YOURSELF,
    SelectUseTarget = HOTKEY_ACTION.USE_CROSSHAIR,
    UseOnTarget = HOTKEY_ACTION.USE_TARGET,
    UseAtCursorPosition = HOTKEY_ACTION.USE_CURSOR,
    Equip = HOTKEY_ACTION.EQUIP,
    Use = HOTKEY_ACTION.USE
}

local function getCustomHotkeys()
    local list = Keybind.hotkeys[getChatMode()]
    return list and list[Keybind.currentPreset] or {}
end

local function getCustomText(hotkey)
    local data = hotkey.data or {}
    if hotkey.action == HOTKEY_ACTION.SPELL then
        local text = tostring(data.words or '')
        if data.parameter then
            text = text .. ' ' .. tostring(data.parameter)
        end
        return text
    elseif hotkey.action == HOTKEY_ACTION.TEXT or hotkey.action == HOTKEY_ACTION.TEXT_AUTO then
        return tostring(data.text or '')
    elseif hotkey.action == HOTKEY_ACTION.EMPTY then
        return tr('>> Click to customise')
    end
    return tr(objectActionNames[hotkey.action] or 'Object')
end

-- stores a new custom action, or replaces the one of `hotkeyId`
local function storeCustomAction(hotkeyId, action, data)
    if hotkeyId then
        Keybind.editHotkey(hotkeyId, action, data, getChatMode())
    else
        Keybind.newHotkey(action, data, '', '', getChatMode())
    end
    updateKeybinds()
end

-- the assignment windows are shown instead of the options window
local function assignWithOptionsHidden(open)
    hide()
    local function restore()
        show()
        updateKeybinds()
    end
    if not open(restore) then
        restore()
    end
end

local function assignCustomSpell(hotkeyId)
    local current = hotkeyId and getCustomHotkeys()[hotkeyId]
    local data = current and current.action == HOTKEY_ACTION.SPELL and current.data or nil
    assignWithOptionsHidden(function(onClose)
        return modules.game_actionbar.assignCustomSpell(data and tostring(data.words),
            data and data.parameter and tostring(data.parameter):gsub('"', ''), function(words, parameter)
                local result = { words = words }
                if parameter and parameter ~= '' then
                    result.parameter = '"' .. parameter .. '"'
                end
                storeCustomAction(hotkeyId, HOTKEY_ACTION.SPELL, result)
                hotkeyId = hotkeyId or #getCustomHotkeys()
            end, onClose)
    end)
end

local function assignCustomText(hotkeyId)
    local current = hotkeyId and getCustomHotkeys()[hotkeyId]
    local text, sendAutomatically = '', true
    if current and (current.action == HOTKEY_ACTION.TEXT or current.action == HOTKEY_ACTION.TEXT_AUTO) then
        text = tostring(current.data.text or '')
        sendAutomatically = current.action == HOTKEY_ACTION.TEXT_AUTO
    end
    assignWithOptionsHidden(function(onClose)
        return modules.game_actionbar.assignCustomText(text, sendAutomatically, function(newText, auto)
            storeCustomAction(hotkeyId, auto and HOTKEY_ACTION.TEXT_AUTO or HOTKEY_ACTION.TEXT, { text = newText })
            hotkeyId = hotkeyId or #getCustomHotkeys()
        end, onClose)
    end)
end

local function assignCustomObject(hotkeyId)
    if not g_game.isOnline() then
        displayInfoBox(tr('Assign Object'), tr('Enter the game to select an object.'))
        return
    end
    assignWithOptionsHidden(function(onClose)
        return modules.game_actionbar.assignCustomObject(function(itemId, useType)
            storeCustomAction(hotkeyId, objectUseTypes[useType], { itemId = itemId })
            hotkeyId = hotkeyId or #getCustomHotkeys()
        end, onClose)
    end)
end

-- "New Action" adds a row still without an action, chosen by its edit button; one that is already waiting is used again
function newHotkeyAction()
    local emptyId
    for hotkeyId, hotkey in ipairs(getCustomHotkeys()) do
        if hotkey.action == HOTKEY_ACTION.EMPTY then
            emptyId = hotkeyId
        end
    end
    if not emptyId then
        Keybind.newHotkey(HOTKEY_ACTION.EMPTY, nil, '', '', getChatMode())
        emptyId = #getCustomHotkeys()
    end
    -- a search would hide the new row
    panels.keybindsPanel.search.field:setText('')
    updateKeybinds()

    local keybinds = panels.keybindsPanel.tablePanel.keybinds
    for _, row in ipairs(keybinds.dataSpace:getChildren()) do
        if row.hotkeyId == emptyId then
            keybinds:selectRow(row)
            -- the rows get their place in the next event
            addEvent(function()
                if not row:isDestroyed() then
                    keybinds.dataSpace:ensureChildVisible(row)
                end
            end)
        end
    end
end

local function showCustomActionMenu(button)
    local row = button:getParent():getParent()
    local hotkeyId = row.hotkeyId
    local hotkey = getCustomHotkeys()[hotkeyId]
    if not hotkey then
        return
    end

    local isSpell = hotkey.action == HOTKEY_ACTION.SPELL
    local isText = hotkey.action == HOTKEY_ACTION.TEXT or hotkey.action == HOTKEY_ACTION.TEXT_AUTO
    local menu = g_ui.createWidget('PopupMenu')
    menu:setGameMenu(false)
    menu:addOption(tr(isSpell and 'Edit Spell' or 'Assign Spell'), function() assignCustomSpell(hotkeyId) end)
    local isObject = hotkey.data and hotkey.data.itemId
    menu:addOption(tr(isObject and 'Edit Object' or 'Assign Object'),
        function() assignCustomObject(hotkeyId) end)
    menu:addOption(tr(isText and 'Edit Text' or 'Assign Text'), function() assignCustomText(hotkeyId) end)
    menu:addSeparator()
    menu:addOption(tr('Clear Action'), function()
        Keybind.removeHotkey(hotkeyId, getChatMode())
        updateKeybinds()
    end)
    menu:display(g_window.getMousePosition())
end

local function editCustomKey(button, which)
    local row = button:getParent():getParent()
    local hotkeyId = row.hotkeyId
    local hotkey = getCustomHotkeys()[hotkeyId]
    if not hotkey then
        return
    end

    local chatMode = getChatMode()
    local keys = Keybind.getHotkeyKeys(hotkeyId, Keybind.currentPreset, chatMode)
    local name = getCustomText(hotkey)

    keyEditWindow.keybind = nil
    setKeyEditName(name)
    keyEditWindow.keyCombo:setText(tostring(keys[which] or ''))
    editHotkeyKey(name)

    local function finish(keyCombo)
        disconnect(keyEditWindow, {
            onKeyDown = editKeybindKeyDown
        })
        keyEditWindow:hide()
        keyEditWindow:ungrabKeyboard()

        local primary, secondary = tostring(keys.primary or ''), tostring(keys.secondary or '')
        if which == 'primary' then
            primary = keyCombo
        else
            secondary = keyCombo
        end
        Keybind.editHotkeyKeys(hotkeyId, primary, secondary, chatMode)
        show()
        updateKeybinds()
    end

    keyEditWindow.buttons.ok.onClick = function()
        takeKey(keyEditWindow.keyCombo:getText(), nil, hotkeyId)
        finish(keyEditWindow.keyCombo:getText())
    end
    keyEditWindow.buttons.clear.onClick = function()
        finish('')
    end
end

local function updateCustomHotkeys()
    local table_ = panels.keybindsPanel.tablePanel.keybinds
    local chatMode = getChatMode()
    for hotkeyId, hotkey in ipairs(getCustomHotkeys()) do
        local keys = Keybind.getHotkeyKeys(hotkeyId, Keybind.currentPreset, chatMode)
        local itemId = hotkey.data and tonumber(hotkey.data.itemId)
        local row = table_:addRow({ {
            style = 'EditableHotkeysTableColumn',
            text = getCustomText(hotkey),
            width = 290
        }, {
            style = 'EditableKeybindsTableColumn',
            text = tostring(keys.primary or ''),
            width = 100
        }, {
            style = 'EditableKeybindsTableColumn',
            text = tostring(keys.secondary or '')
        } })
        row.hotkeyId = hotkeyId

        local action = row:getChildByIndex(1)
        if itemId then
            action.item:setItemId(itemId)
            action:setColor(keybindColor('Object'))
        else
            action.item:setVisible(false)
            action:setTextOffset('2 0')
        end
        action.edit.onClick = showCustomActionMenu
        row:getChildByIndex(2).edit.onClick = function(button) editCustomKey(button, 'primary') end
        row:getChildByIndex(3).edit.onClick = function(button) editCustomKey(button, 'secondary') end
    end
end

function updateKeybinds()
    panels.keybindsPanel.tablePanel.keybinds:clearData()

    if hotkeyPage == 'actionbar' then
        return updateActionBarKeybinds()
    elseif hotkeyPage == 'custom' then
        return updateCustomHotkeys()
    end

    local sortedKeybinds = {}

    for index, _ in pairs(Keybind.defaultKeybinds) do
        table.insert(sortedKeybinds, index)
    end

    -- in the order of the names shown
    table.sort(sortedKeybinds, function(a, b)
        local keybindA = Keybind.defaultKeybinds[a]
        local keybindB = Keybind.defaultKeybinds[b]
        local categoryA, categoryB = tr(keybindA.category), tr(keybindB.category)

        if categoryA ~= categoryB then
            return categoryA < categoryB
        end
        return tr(keybindA.action) < tr(keybindB.action)
    end)


    local comboBox = panels.keybindsPanel.presets.list:getCurrentOption()
    if not comboBox then
        return
    end
    for _, index in ipairs(sortedKeybinds) do
        local keybind = Keybind.defaultKeybinds[index]
        local keys = Keybind.getKeybindKeys(keybind.category, keybind.action, getChatMode(), comboBox.text,
            changedOptions['resetKeybinds'])
        addKeybind(keybind.category, keybind.action, keys.primary, keys.secondary)
    end
end

function updateHotkeys()
    panels.keybindsPanel.tablePanel.keybinds:clearData()

    local chatMode = getChatMode()
    local preset = panels.keybindsPanel.presets.list:getCurrentOption().text
    if Keybind.hotkeys[chatMode][preset] then
        for _, hotkey in ipairs(Keybind.hotkeys[chatMode][preset]) do
            addHotkey(hotkey.hotkeyId, hotkey.action, hotkey.data, hotkey.primary, hotkey.secondary)
        end
    end
end

function preAddHotkey(action, data)
    local preset = panels.keybindsPanel.presets.list:getCurrentOption().text
    local chatMode = getChatMode()
    local hotkeyId = #changedHotkeys + 1

    if Keybind.hotkeys[chatMode] and Keybind.hotkeys[chatMode][preset] then
        hotkeyId = hotkeyId + #Keybind.hotkeys[chatMode][preset]
    end

    table.insert(changedHotkeys, {
        hotkeyId = hotkeyId,
        action = action,
        data = data,
        new = true
    })

    addHotkey(hotkeyId, action, data)
end

function addKeybind(category, action, primary, secondary)
    local rawText = keybindName(category, action)
    local categoryColor = keybindColor('Category')
    local text = string.format('[color=%s]%s:[/color] %s', categoryColor, tr(category), tr(action))
    local tooltip = nil

    if rawText:len() > actionNameLimit then
        tooltip = rawText
        -- the colour codes ("[color=...]" and "[/color]") do not count in the limit
        text = text:sub(1, actionNameLimit + #string.format('[color=%s]', categoryColor) + 8) .. '...'
    end

    local row = panels.keybindsPanel.tablePanel.keybinds:addRow({ {
        coloredText = {
            text = text,
            color = keybindColor('Action')
        },
        width = 290
    }, {
        style = 'EditableKeybindsTableColumn',
        text = primary,
        width = 100
    }, {
        style = 'EditableKeybindsTableColumn',
        text = secondary
    } })

    row.category = category
    row.action = action
    row.fullName = rawText
    row.englishName = string.format('%s: %s', category, action)

    if tooltip then
        row:setTooltip(tooltip)
    end

    row:getChildByIndex(2).edit.onClick = editKeybindPrimary
    row:getChildByIndex(3).edit.onClick = editKeybindSecondary
end

function clearHotkey(row)
    table.insert(changedHotkeys, {
        hotkeyId = row.hotkeyId,
        remove = true
    })
    panels.keybindsPanel.tablePanel.keybinds:removeRow(row)
end

function editHotkeyKey(text)
    keyEditWindow.buttons.cancel.onClick = function()
        disconnect(keyEditWindow, {
            onKeyDown = editKeybindKeyDown
        })
        keyEditWindow:hide()
        keyEditWindow:ungrabKeyboard()
        show()
    end

    keyEditWindow.mode:setText(getChatModeLabel())
    setKeyEditUsed(false)
    keyEditWindow.alone:setVisible(false)

    connect(keyEditWindow, {
        onKeyDown = editKeybindKeyDown
    })

    keyEditWindow:show()
    keyEditWindow:raise()
    keyEditWindow:focus()
    keyEditWindow:grabKeyboard()
    hide()
end

function editHotkeyPrimary(button)
    local column = button:getParent()
    local row = column:getParent()
    local text = row:getChildByIndex(1):getText()
    local hotkeyId = row.hotkeyId
    local preset = panels.keybindsPanel.presets.list:getCurrentOption().text

    setKeyEditName(text)
    keyEditWindow.keyCombo:setText(Keybind.getHotkeyKeys(hotkeyId, preset, getChatMode()).primary)

    editHotkeyKey(text)

    keyEditWindow.buttons.ok.onClick = function()
        local keyCombo = keyEditWindow.keyCombo:getText()

        column:setText(keyEditWindow.keyCombo:getText())

        local changed = table.findbyfield(changedHotkeys, 'hotkeyId', hotkeyId)
        if changed then
            changed.primary = keyCombo
            if not changed.secondary then
                changed.secondary = Keybind.getHotkeyKeys(hotkeyId, preset, getChatMode()).secondary
            end
            changed.editKey = true
        else
            table.insert(changedHotkeys, {
                hotkeyId = hotkeyId,
                primary = keyCombo,
                secondary = Keybind.getHotkeyKeys(hotkeyId, preset, getChatMode()).secondary,
                editKey = true
            })
        end

        disconnect(keyEditWindow, {
            onKeyDown = editKeybindKeyDown
        })
        keyEditWindow:hide()
        keyEditWindow:ungrabKeyboard()
        show()
    end

    keyEditWindow.buttons.clear.onClick = function()
        column:setText('')

        local changed = table.findbyfield(changedHotkeys, 'hotkeyId', hotkeyId)
        if changed then
            changed.primary = nil
            if not changed.secondary then
                changed.secondary = Keybind.getHotkeyKeys(hotkeyId, preset, getChatMode()).secondary
            end
            changed.editKey = true
        else
            table.insert(changedHotkeys, {
                hotkeyId = hotkeyId,
                secondary = Keybind.getHotkeyKeys(hotkeyId, preset, getChatMode()).secondary,
                editKey = true
            })
        end

        disconnect(keyEditWindow, {
            onKeyDown = editKeybindKeyDown
        })
        keyEditWindow:hide()
        keyEditWindow:ungrabKeyboard()
        show()
    end
end

function editHotkeySecondary(button)
    local column = button:getParent()
    local row = column:getParent()
    local text = row:getChildByIndex(1):getText()
    local hotkeyId = row.hotkeyId
    local preset = panels.keybindsPanel.presets.list:getCurrentOption().text

    setKeyEditName(text)
    keyEditWindow.keyCombo:setText(Keybind.getHotkeyKeys(hotkeyId, preset, getChatMode()).secondary)

    editHotkeyKey(text)

    keyEditWindow.buttons.ok.onClick = function()
        local keyCombo = keyEditWindow.keyCombo:getText()

        column:setText(keyEditWindow.keyCombo:getText())

        if changedHotkeys[hotkeyId] then
            if not changedHotkeys[hotkeyId].primary then
                changedHotkeys[hotkeyId].primary = Keybind.getHotkeyKeys(hotkeyId, preset, getChatMode()).primary
            end
            changedHotkeys[hotkeyId].secondary = keyCombo
            changedHotkeys[hotkeyId].editKey = true
        else
            table.insert(changedHotkeys, {
                hotkeyId = hotkeyId,
                primary = Keybind.getHotkeyKeys(hotkeyId, preset, getChatMode()).primary,
                secondary = keyCombo,
                editKey = true
            })
        end

        disconnect(keyEditWindow, {
            onKeyDown = editKeybindKeyDown
        })
        keyEditWindow:hide()
        keyEditWindow:ungrabKeyboard()
        show()
    end

    keyEditWindow.buttons.clear.onClick = function()
        column:setText('')

        if changedHotkeys[hotkeyId] then
            if not changedHotkeys[hotkeyId].primary then
                changedHotkeys[hotkeyId].primary = Keybind.getHotkeyKeys(hotkeyId, preset, getChatMode()).primary
            end
            changedHotkeys[hotkeyId].secondary = nil
            changedHotkeys[hotkeyId].editKey = true
        else
            table.insert(changedHotkeys, {
                hotkeyId = hotkeyId,
                primary = Keybind.getHotkeyKeys(hotkeyId, preset, getChatMode()).primary,
                editKey = true
            })
        end

        disconnect(keyEditWindow, {
            onKeyDown = editKeybindKeyDown
        })
        keyEditWindow:hide()
        keyEditWindow:ungrabKeyboard()
        show()
    end
end

function searchActions(field, text, oldText)
    if actionSearchEvent then
        removeEvent(actionSearchEvent)
    end

    actionSearchEvent = scheduleEvent(performeSearchActions, 200)
end

function performeSearchActions()
    local searchText = panels.keybindsPanel.search.field:getText():trim():lower()

    local rows = panels.keybindsPanel.tablePanel.keybinds.dataSpace:getChildren()
    if searchText:len() > 0 then
        for _, row in ipairs(rows) do
            row:hide()
        end

        for _, row in ipairs(rows) do
            -- the whole name (the cell may be shortened) and the English one, by which many players know the action
            local texts = { row.fullName or row:getChildByIndex(1):getText(), row.englishName or '',
                row:getChildByIndex(2):getText(), row:getChildByIndex(3):getText() }
            for _, text in ipairs(texts) do
                if text:lower():find(searchText, 1, true) then
                    row:show()
                    break
                end
            end
        end
    else
        for _, row in ipairs(rows) do
            row:show()
        end
    end

    removeEvent(actionSearchEvent)
    actionSearchEvent = nil
end

function chatModeChange()
    changedHotkeys = {}
    changedKeybinds = {}

    panels.keybindsPanel.search.field:clearText()

    updateKeybinds()
end

function getChatMode()
    if chatModeGroup:getSelectedWidget() == panels.keybindsPanel.panel.chatMode.on then
        return CHAT_MODE.ON
    end

    return CHAT_MODE.OFF
end

function applyChangedOptions()
    local needKeybindsUpdate = false
    local needHotkeysUpdate = false

    for key, option in pairs(changedOptions) do
        if key == 'resetKeybinds' then
            Keybind.resetKeybindsToDefault(option.value, option.chatMode)
            needKeybindsUpdate = true
        end
    end
    changedOptions = {}

    for preset, keybinds in pairs(changedKeybinds) do
        for index, keybind in pairs(keybinds) do
            local keyCombo = (keybind.primary or keybind.secondary or {}).keyCombo
            if preset == Keybind.currentPreset and keyCombo and keyCombo ~= '' then
                takeKey(keyCombo, index)
                needKeybindsUpdate = true
            end
            if keybind.primary then
                if Keybind.setPrimaryActionKey(keybind.primary.category, keybind.primary.action, preset,
                        keybind.primary.keyCombo, getChatMode()) then
                    needKeybindsUpdate = true
                end
            elseif keybind.secondary then
                if Keybind.setSecondaryActionKey(keybind.secondary.category, keybind.secondary.action, preset,
                        keybind.secondary.keyCombo, getChatMode()) then
                    needKeybindsUpdate = true
                end
            end
        end
    end
    changedKeybinds = {}

    if needKeybindsUpdate then
        updateKeybinds()
        refreshMovingKeys()
    end
    g_settings.save()
end

-- Ctrl and the keys of the directions turn the character
function refreshMovingKeys()
    if modules.game_console and modules.game_console.resumeMovingKeys then
        modules.game_console.resumeMovingKeys()
    end
end

function presetOption(widget, key, value, force)
    if not controller.ui:isVisible() then
        return
    end

    changedOptions[key] = { widget = widget, value = value, force = force }
    if key == "currentPreset" then
        Keybind.selectPreset(value)
        panels.keybindsPanel.presets.list:setCurrentOption(value, true)
    end
end

function init_binds()
    chatModeGroup = UIRadioGroup.create()
    chatModeGroup:addWidget(panels.keybindsPanel.panel.chatMode.on)
    chatModeGroup:addWidget(panels.keybindsPanel.panel.chatMode.off)
    chatModeGroup.onSelectionChange = chatModeChange
    chatModeGroup:selectWidget(panels.keybindsPanel.panel.chatMode.on)

    keyEditWindow = g_ui.displayUI("styles/controls/key_edit")
    for _, id in ipairs({ 'mode', 'keyCombo', 'info', 'alone', 'used', 'buttons' }) do
        keyEditWindow[id] = keyEditWindow.content[id]
    end
    keyEditWindow:hide()
    presetWindow = g_ui.displayUI("styles/controls/preset")
    presetWindow.info = presetWindow.content.entry.info
    presetWindow.field = presetWindow.content.entry.field
    presetWindow.buttons = presetWindow.content.buttons
    presetWindow:hide()
    panels.keybindsPanel.presets.add.onClick = addNewPreset
    panels.keybindsPanel.presets.copy.onClick = copyPreset
    panels.keybindsPanel.presets.rename.onClick = renamePreset
    panels.keybindsPanel.presets.remove.onClick = removePreset
    panels.keybindsPanel.buttons.newAction.onClick = newHotkeyAction
    panels.keybindsPanel.buttons.reset.onClick = resetActions
    panels.keybindsPanel.search.field.onTextChange = searchActions
    panels.keybindsPanel.search.clear.onClick = function() panels.keybindsPanel.search.field:clearText() end
    panels.keybindsPanel.tablePanel.keybinds:setColumns({
        { text = tr('Action'), width = 290 },
        { text = tr('First Key'), width = 100 },
        { text = tr('Second Key') }
    })
    presetWindow.onEnter = okPresetWindow
    presetWindow.onEscape = cancelPresetWindow
    presetWindow.buttons.ok.onClick = okPresetWindow
    presetWindow.buttons.cancel.onClick = cancelPresetWindow
    if g_platform.isMobile() then
        panels.keybindsPanel.tablePanel:hide()
    end
end

function terminate_binds()
    if presetWindow then
        presetWindow:destroy()
        presetWindow = nil
    end

    if chatModeGroup then
        chatModeGroup:destroy()
        chatModeGroup = nil
    end

    if keyEditWindow then
        if keyEditWindow:isVisible() then
            keyEditWindow:ungrabKeyboard()
            disconnect(keyEditWindow, { onKeyDown = editKeybindKeyDown })
        end
        keyEditWindow:destroy()
        keyEditWindow = nil
    end

    actionSearchEvent = nil
end

function listKeybindsComboBox(value)
    local widget = panels.keybindsPanel.presets.list
    presetOption(widget, 'currentPreset', value, false)
    if modules.game_actionbar and modules.game_actionbar.selectHotkeySet then
        modules.game_actionbar.selectHotkeySet(value)
    end
    changedKeybinds = {}
    changedHotkeys = {}
    applyChangedOptions()
    updateKeybinds()
end

function debug()
    local currentOptionText = Keybind.currentPreset
    local chatMode = Keybind.chatMode
    local chatModeText = (chatMode == 1) and "Chat mode ON" or (chatMode == 2) and "Chat mode OFF" or "Unknown chat mode"
    print(string.format("The current configuration is: %s, and the mode is: %s", currentOptionText, chatModeText))
end

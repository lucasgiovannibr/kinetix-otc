local function getUsedHotkeyButton(key)
    if not key or key == "" then
        return nil
    end

    local normalizedKey = key:lower()
    for _, actionbar in pairs(activeActionBars) do
        for _, button in pairs(actionbar.tabBar:getChildren()) do
            local hotkey = button.cache and button.cache.hotkey
            if hotkey and hotkey:lower() == normalizedKey then
                return button
            end
        end
    end
    return nil
end

-- the key belongs to a button of the bars on the screen
function isActionBarHotkey(key)
    return getUsedHotkeyButton(key) ~= nil
end

local function invalidateHotkeyButtonCache()
    if clearHotkeyCache then
        clearHotkeyCache()
    end
end

local function isHotkeyUsedInternal(key, chatType, checkSecondary)
    if not key or not ApiJson.hasCurrentHotkeySet() then
        return false
    end

    for _, data in ipairs(ApiJson.getHotkeyEntries(chatType)) do
        if data["actionsetting"] and data["keysequence"] then
            local keyMatch = data["keysequence"]:lower() == key:lower()
            if checkSecondary then
                if data["secondary"] and keyMatch then
                    return true
                end
            elseif not data["secondary"] and keyMatch then
                return true
            end
        end
    end
    return false
end

local function isHotkeyUsed(key, secondary)
    if not secondary then
        secondary = false
    end

    local chatMode = modules.game_console.isChatEnabled() and 'chatOn' or 'chatOff'
    return isHotkeyUsedInternal(key, chatMode, secondary)
end

local function manageKeyPress(window, keyCode, keyboardModifiers, keyText)
    local keyCombo = determineKeyComboDesc(keyCode, keyboardModifiers, keyText)
    local resetCombo = {"Shift", "Ctrl", "Alt"}
    if table.contains(resetCombo, keyCombo) then
        window.display:setText('')
        window.display.combo = ''
        window.warning:setVisible(false)
        window.buttonOk:setEnabled(true)
        return true
    end

    local shortCut = (keyCombo == "HalfQuote" and "'" or keyCombo)
    window.display:setText(shortCut)
    window.display.combo = keyCombo
    window.warning:setVisible(false)
    window.buttonOk:setEnabled(true)
    if isHotkeyUsed(keyCombo) then
        window.warning:setVisible(true)
        window.warning:setText("This hotkey is already in use and will be overwritten.")
    end

    if table.contains(blockedKeys, keyCombo) then
        window.warning:setVisible(true)
        window.warning:setText("This hotkey is already in use and cannot be overwritten.")
        window.buttonOk:setEnabled(false)
    end
    return true
end

-- check game_hotkeys
local function isHotkeyUsedByGameHotkeys(keyCombo)
    if not keyCombo or keyCombo == "" then
        return false
    end

    if modules.game_hotkeys and modules.game_hotkeys.isHotkeyUsedByManager then
        return modules.game_hotkeys.isHotkeyUsedByManager(keyCombo)
    end

    return false
end

local function removeHotkeyFromGameHotkeys(keyCombo)
    if not keyCombo or keyCombo == "" then
        return false
    end

    if modules.game_hotkeys and modules.game_hotkeys.removeHotkeyByCombo then
        return modules.game_hotkeys.removeHotkeyByCombo(keyCombo)
    end

    return false
end

-- check keybind
local function isHotkeyUsedByKeybinds(keyCombo)
    if not keyCombo or keyCombo == "" then
        return false
    end

    if Keybind and Keybind.isKeyComboUsed then
        return Keybind.isKeyComboUsed(keyCombo, nil, nil, Keybind.chatMode)
    end

    return false
end

function removeHotkeyFromActionBar(keyCombo)
    if not keyCombo or keyCombo == "" then
        return false
    end
    local button = getUsedHotkeyButton(keyCombo)
    if button then
        ApiJson.removeHotkey(button:getId())
        unbindHotkey(keyCombo)
        invalidateHotkeyButtonCache()
        updateButton(button)
        return true
    end
    return false
end
-- /*=============================================
-- =            Edit Hotkey                      =
-- =============================================*/
-- RecordKeyboardShortcutDialog: the window of the Options (client_options/styles/controls/key_edit.otui). A key used by
-- another button or by a hotkey is taken from it on Ok; a fixed key of the client cannot be used.
local BAR_SIDES = { 'Bottom', 'Left', 'Right' }

function assignHotkey(button)
    local actionbar = button:getParent():getParent()
    if actionbar.locked then
        alert(tr('Action bar is locked'))
        return
    end
    closeAssignWindow()
    local ui = g_ui.displayUI('/modules/client_options/styles/controls/key_edit')
    local content = ui.content
    local keyCombo, info, used = content.keyCombo, content.info, content.used
    local buttonOk = content.buttons.ok
    ui.hotkeyBlock = modules.game_hotkeys.createHotkeyBlock("actionbar_assign_hotkey")
    connect(ui, { onDestroy = function()
        if ui.hotkeyBlock then
            ui.hotkeyBlock:release()
            ui.hotkeyBlock = nil
        end
    end })
    setAssignWindow(ui)

    local side = BAR_SIDES[math.min(3, math.floor((actionbar.n - 1) / 3) + 1)]
    local name = tr(side .. ' Action Bar') .. ': ' .. getActionButtonName(button)
    ui:setText(tr('Edit Hotkey for "%s"', name))
    info:setText(tr('Click "Ok" to assign the hotkey. Click "Clear" to remove\nthe hotkey from "%s".', name))
    content.mode:setText(tr('Mode: "%s"', modules.game_console.isChatEnabled() and tr('Chat On') or tr('Chat Off')))

    -- the red text keeps its place while hidden, as in the official dialog
    local function warn(text, blocked)
        used:setText(text or '')
        used:setOpacity(text and 1 or 0)
        buttonOk:setEnabled(not blocked)
    end

    local currentHotkey = (button.cache and button.cache.hotkey) or ""
    keyCombo:setText(currentHotkey)
    keyCombo.combo = currentHotkey
    warn(nil)

    ui:grabKeyboard()
    ui.onKeyDown = function(_, keyCode, keyboardModifiers, keyText)
        local combo = determineKeyComboDesc(keyCode, keyboardModifiers, keyText)
        if table.contains({ "Shift", "Ctrl", "Alt" }, combo) then
            keyCombo:setText('')
            keyCombo.combo = ''
            warn(nil)
            return true
        end

        keyCombo:setText(combo == "HalfQuote" and "'" or combo)
        keyCombo.combo = combo
        warn(nil)
        if table.contains(blockedKeys, combo) then
            warn(tr('This hotkey is already in use and cannot be overwritten.'), true)
        elseif isHotkeyUsed(combo) or isHotkeyUsedByGameHotkeys(combo) or isHotkeyUsedByKeybinds(combo) then
            warn(tr('This hotkey is already in use and will be overwritten.'))
        end
        return true
    end

    local function okFunc()
        local lastHotkey = (button.cache and button.cache.hotkey) or ""
        local hotkey = keyCombo.combo or ""

        if hotkey == "" then
            if lastHotkey ~= "" then
                ApiJson.removeHotkey(button:getId())
                unbindHotkey(lastHotkey)
                invalidateHotkeyButtonCache()
                updateButton(button)
            end
            closeAssignWindow()
            return true
        end

        ApiJson.clearHotkey(hotkey)
        Keybind.releaseKeyCombo(hotkey, Keybind.chatMode)
        if isHotkeyUsedByGameHotkeys(hotkey) then
            removeHotkeyFromGameHotkeys(hotkey)
        end
        local usedButton = getUsedHotkeyButton(hotkey)
        if usedButton then
            ApiJson.removeHotkey(usedButton:getId())
        end
        unbindHotkey(hotkey)

        if lastHotkey ~= "" and lastHotkey ~= hotkey then
            ApiJson.removeHotkey(button:getId())
            unbindHotkey(lastHotkey)
        end

        ApiJson.updateActionBarHotkey("TriggerActionButton_" .. button:getId(), hotkey)
        invalidateHotkeyButtonCache()
        if usedButton and usedButton ~= button then
            updateButton(usedButton)
        end
        updateButton(button)
        closeAssignWindow()
    end

    local function clearFunc()
        local assignedHotkey = (button.cache and button.cache.hotkey) or ""
        ApiJson.removeHotkey(button:getId())
        if assignedHotkey ~= '' then
            unbindHotkey(assignedHotkey)
        end
        invalidateHotkeyButtonCache()
        updateButton(button)
        closeAssignWindow()
    end

    buttonOk.onClick = okFunc
    content.buttons.clear.onClick = clearFunc
    content.buttons.cancel.onClick = closeAssignWindow
    ui.onEnter = function()
        if buttonOk:isEnabled() then
            okFunc()
        end
    end
    ui.onEscape = closeAssignWindow
end

function unbindHotkey(hotkey)
    if not gameRootPanel or not hotkey or hotkey == '' then
        return
    end

    g_keyboard.unbindKeyPress(hotkey, nil, gameRootPanel)
    g_keyboard.unbindKeyDown(hotkey, nil, gameRootPanel)
    g_keyboard.unbindKeyUp(hotkey, nil, gameRootPanel)
end

-- Used by the "Action Bar Hotkeys" options page.
-- Returns { ["bar.button"] = key } of a hotkey set for 'chatOn' or 'chatOff'.
function getActionBarHotkeys(setName, chatMode)
    local result = {}
    ApiJson.setCurrentHotkeySetName(setName)
    if not ApiJson.hasCurrentHotkeySet() then
        return result
    end

    for _, data in pairs(ApiJson.getHotkeyEntries(chatMode)) do
        local action = data.actionsetting and data.actionsetting.action
        local id = type(action) == "string" and action:match("^TriggerActionButton_(%d+%.%d+)$")
        if id and data.keysequence and data.keysequence ~= "" then
            result[id] = data.keysequence
        end
    end
    return result
end

-- Takes a key from the buttons of a hotkey set, when an action or a custom hotkey gets it in the Options.
function releaseActionBarHotkey(setName, chatMode, key)
    for id, used in pairs(getActionBarHotkeys(setName, chatMode)) do
        if used == key then
            local barId, buttonId = id:match('^(%d+)%.(%d+)$')
            setActionBarHotkey(chatMode, tonumber(barId), tonumber(buttonId), '')
        end
    end
end

-- Assigns (or clears, with an empty key) the hotkey of one button in the current set.
function setActionBarHotkey(chatMode, barId, buttonId, key)
    if not ApiJson.hasCurrentHotkeySet() then
        return
    end

    local entries = ApiJson.getHotkeyEntries(chatMode)
    local actionName = string.format("TriggerActionButton_%d.%d", barId, buttonId)
    for index = #entries, 1, -1 do
        local data = entries[index]
        local action = data.actionsetting and data.actionsetting.action
        local isButton = type(action) == "string" and action:find("^TriggerActionButton_") ~= nil
        -- drop the button's old key and take the new key away from other buttons
        if action == actionName or (isButton and key ~= "" and data.keysequence == key) then
            table.remove(entries, index)
        end
    end
    if key ~= "" then
        entries[#entries + 1] = { actionsetting = { action = actionName }, keysequence = key }
    end

    ApiJson.saveData()
    -- rebinds the bars that are on screen (no-op outside the game)
    local current = Keybind.currentPreset
    if current then
        selectHotkeySet(current)
    end
end

-- Default of a hotkey set: F1 to F12 on the first 12 buttons of the bottom bar.
function resetActionBarHotkeys(setName, chatMode)
    ApiJson.setCurrentHotkeySetName(setName)
    if not ApiJson.hasCurrentHotkeySet() then
        return
    end

    local entries = ApiJson.getHotkeyEntries(chatMode)
    for index = #entries, 1, -1 do
        local action = entries[index].actionsetting and entries[index].actionsetting.action
        if type(action) == "string" and action:find("^TriggerActionButton_") then
            table.remove(entries, index)
        end
    end
    for button = 1, 12 do
        entries[#entries + 1] = {
            actionsetting = { action = "TriggerActionButton_1." .. button },
            keysequence = "F" .. button
        }
    end

    ApiJson.saveData()
    -- rebinds the bars that are on screen (no-op outside the game)
    selectHotkeySet(setName)
end

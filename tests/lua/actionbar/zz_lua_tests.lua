-- Action bars: buttons, multi-action panels and the assignment windows (spell, object, text, passive, hotkey), with a
-- fake player and the mappings only in memory (nothing is written to clientoptions.json).
--   powershell -File tools\run_lua_tests.ps1 -Suite actionbar
-- Each result goes to the log as "LUATEST PASS|FAIL <name>". Nothing here talks to a real server.

local passed, failed = 0, 0

local function report(name, ok, detail)
    if ok then
        passed = passed + 1
        g_logger.info('LUATEST PASS ' .. name)
    else
        failed = failed + 1
        g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(detail or ''))
    end
end

local function test(name, fn) report(name, pcall(fn)) end

local function eq(actual, expected, label)
    if actual ~= expected then
        error((label or 'value') .. ': expected ' .. tostring(expected) .. ', got ' .. tostring(actual), 2)
    end
end

local steps = {}
local function step(fn) steps[#steps + 1] = fn end

local mod = modules.game_actionbar
local Api = mod.ApiJson
local SHOTS = modules.client_locales.getCurrentLocale().name
local function shot(name) g_app.doScreenshot('wtest_ab_' .. SHOTS .. '_' .. name .. '.png') end

-- great health potion, stamina ring-like item, backpack, sudden death rune, plate armor
local POTION, RING, BACKPACK, RUNE, ARMOR = 239, 3052, 2854, 3155, 3357

local real = {}
local inventory = {}
local counts = { [POTION] = 125, [ARMOR] = 1, [RUNE] = 1500 }
local player = setmetatable({}, { __index = function(_, key)
    if key == 'getInventoryCount' then return function(_, id) return counts[id] or 0 end end
    if key == 'hasEquippedItemId' then return function(_, id) return id == ARMOR end end
    if key == 'getLevel' then return function() return 400 end end
    if key == 'getMana' then return function() return 5000 end end
    if key == 'getSoul' then return function() return 100 end end
    if key == 'getVocation' then return function() return VocationsClient.RoyalPaladin end end
    if key == 'getInventoryItem' then return function(_, slot) return inventory[slot] end end
    if key == 'isDestroyed' then return nil end
    return function() return 0 end
end })

-- a ring that changes when worn (appearance changedtoexpire): the action keeps the unworn one
SMART_RING, WORN_RING = 0, 0
local function findSmartRing()
    for _, thing in ipairs(g_things.getThingTypes(ThingCategoryItem)) do
        local former = thing.getFormerObjectTypeId and thing:getFormerObjectTypeId() or 0
        if former > 0 and thing:getClothSlot() == InventorySlotFinger then
            return former, thing:getId()
        end
    end
    return 0, 0
end

local function button(bar, n) return mod.actionBars[bar].tabBar:getChildById(bar .. '.' .. n) end
local function dialog() return mod.getAssignWindow() end

-- an item that wears out, without a body slot, class or ammunition: only the wear makes it equippable
local function findWearItem()
    local first, count, names = 0, 0, {}
    for _, thing in ipairs(g_things.getThingTypes(ThingCategoryItem)) do
        if thing:hasWearOut() and thing:getClothSlot() == 0 and not thing:isAmmo() and not thing:isContainer()
            and thing:getClassification() == 0 then
            first, count = first > 0 and first or thing:getId(), count + 1
            if #names < 25 then names[#names + 1] = thing:getId() .. ' ' .. thing:getName() end
        end
    end
    g_logger.info('LUATEST INFO wear items ' .. count .. ': ' .. table.concat(names, ', '))
    return first
end

step(function()
    if EnterGame and EnterGame.hide then EnterGame.hide() end
    for _, name in ipairs({ 'getLocalPlayer', 'isOnline' }) do real[name] = g_game[name] end
    Api.saveData = function() end
    g_game.getLocalPlayer = function() return player end
    g_game.isOnline = function() return true end
    mod.player = player
    modules.game_interface.getRootPanel():show()
    modules.client_background.hide()
    if modules.client_bottommenu and modules.client_bottommenu.hide then modules.client_bottommenu.hide() end
    mod.isLoaded = true
    mod.onCreateActionBars()
    for _, bar in ipairs({ 1, 4, 7 }) do
        for i = 1, 50 do Api.removeAction(bar, i) end
        Api.createOrUpdateText(bar, 1, 'exura san', true)
        Api.createOrUpdateText(bar, 2, 'exevo tempo mas san', true, 2)
        Api.createOrUpdateText(bar, 3, 'utani gran hur', true)
        Api.createOrUpdateText(bar, 4, 'exiva "Somebody', true)
        Api.createOrUpdateText(bar, 5, 'hi', true)
        Api.createOrUpdateText(bar, 6, 'bring me to thais', true)
        Api.createOrUpdateAction(bar, 7, 'UseOnYourself', POTION, 0)
        Api.createOrUpdateAction(bar, 8, 'Equip', ARMOR, 0)
        Api.createOrUpdateAction(bar, 9, 'SelectUseTarget', RUNE, 0)
        Api.createOrUpdatePassive(bar, 10, 1)
        Api.createOrUpdateSpecialAction(bar, 11, 'toggleChase')
        Api.createOrUpdateMultiText(bar, 12, 1, 'exori con', true)
        Api.createOrUpdateMultiText(bar, 12, 2, 'exori san', true)
        Api.createOrUpdateMultiAction(bar, 12, 3, 'UseOnYourself', POTION, 0, false)
        Api.createOrUpdateAction(bar, 13, 'Use', BACKPACK, 0)
        mod.configureActionBar(({ 'actionBarShowBottom1', [4] = 'actionBarShowLeft1', [7] = 'actionBarShowRight1' })[bar], true)
    end
end)
step(function() mod.updateVisibleWidgets() end)
step(function()
    shot('bars')
    test('buttons: one style, side bars with the slot margin on top', function()
        local bottom, side = button(1, 1), button(4, 1)
        eq(bottom:getWidth(), 34); eq(bottom:getHeight(), 34); eq(bottom:getMarginLeft(), 2)
        eq(side:getWidth(), 34); eq(side:getMarginTop(), 2); eq(side:getMarginLeft(), 0)
        eq(button(1, 7).item:isOn(), true, 'assigned object is a button')
        eq(button(1, 20).item:isOn(), false, 'empty slot')
        eq(button(4, 6).item.text:getFont(), button(1, 6).item.text:getFont(), 'typed text font')
    end)
    test('lock: tooltip of both states', function()
        local lock = modules.game_interface.getBottomLockPanel()
        local old = Api.getClientOption('actionBarBottomLocked')
        Api.setClientOption('actionBarBottomLocked', true); mod.resizeLockButtons()
        eq(lock:getTooltip(), tr('Action Bars Locked: You cannot assign actions to or switch actions on action buttons by "drag&drop".'))
        Api.setClientOption('actionBarBottomLocked', false); mod.resizeLockButtons()
        eq(lock:getTooltip(), tr('Action Bars Unlocked: You can assign actions to or switch actions on action buttons by "drag&drop".'))
        Api.setClientOption('actionBarBottomLocked', old)
    end)
    mod.assignMultiAction(button(1, 12))
end)
local function panelCheck(name, bar, w, h, dx, dy, order)
    test('multi-action ' .. name .. ': official size, place and order', function()
        local b = button(bar, 12)
        local panel = b.multiPanel
        eq(panel:getWidth(), w); eq(panel:getHeight(), h)
        eq(panel:getX() - b:getX(), dx, 'x'); eq(panel:getY() - b:getY(), dy, 'y')
        local x = {}
        for i = 1, 3 do x[i] = panel:getChildById('actionButton' .. i) end
        for k, id in ipairs(order) do
            local slot = x[id]
            if w > h then
                eq(slot:getX() - panel:getX(), 5 + 36 * (k - 1), 'slot ' .. id .. ' x')
                eq(panel:getY() + h - slot:getY() - 34, 5, 'slot ' .. id .. ' bottom')
            else
                eq(slot:getY() - panel:getY(), 5 + 36 * (k - 1), 'slot ' .. id .. ' y')
                eq(panel:getX() + w - slot:getX() - 34, 5, 'slot ' .. id .. ' right')
            end
        end
        eq(panel:getTooltip(), tr('Assign spells, objects or text to the slots.\nThey activate in order I -> II -> III.\nEach next slot only triggers if the previous one is on cooldown.'))
    end)
end
step(function()
    panelCheck('bottom', 1, 67, 116, -29, -116, { 3, 2, 1 })
    test('multi-action slots: no pressed image (sourceDown = up); bar buttons keep it', function()
        local up, down = '/images/ui/buttons/button-grey-up', '/images/ui/buttons/button-grey-down'
        local slot = button(1, 12).multiPanel:getChildById('actionButton1').item
        local style = slot:getStyle()
        eq(style['$pressed on']['image-source'], up, 'slot pressed')
        eq(style['$checked on']['image-source'], up, 'slot checked')
        eq(button(1, 1).item:getStyle()['$pressed on']['image-source'], down, 'bar pressed')
        slot:setChecked(true)
        eq(slot:getImageSource():find('button-grey-up', 1, true) ~= nil, true, 'slot checked image ' .. slot:getImageSource())
        slot:setChecked(false)
        local bar = button(1, 1).item
        bar:setChecked(true)
        eq(bar:getImageSource():find('button-grey-down', 1, true) ~= nil, true, 'bar checked image ' .. bar:getImageSource())
        bar:setChecked(false)
    end)
    shot('multi_bottom'); mod.assignMultiAction(button(4, 12))
end)
step(function()
    panelCheck('left bar', 4, 116, 67, 34, -29, { 1, 2, 3 })
    shot('multi_left'); mod.assignMultiAction(button(7, 12))
end)
step(function()
    panelCheck('right bar', 7, 116, 67, -116, -29, { 3, 2, 1 })
    shot('multi_right'); mod.closeCurrentMultiActionPanel(); mod.assignSpell(button(1, 2))
end)
local function child(id) return dialog():recursiveGetChildById(id) end
step(function()
    shot('spell')
    test('spell: official width, caption and saved state', function()
        local win = dialog()
        eq(win:getWidth(), 375)
        g_logger.info('LUATEST INFO spell window height ' .. win:getHeight())
        eq(win:getText(), tr('Assign Spell to %s', tr('Action Button %s.%s', 1, 2)))
        eq(child('listFrame'):getHeight(), 365)
        eq(child('preview').text:getText(), 'Divine Grenade\nexevo tempo mas san')
        local radios = child('aimOptions'):getChildren()
        eq(#radios, 4, 'position spell options')
        local chosen
        for _, r in ipairs(radios) do if r:isChecked() then chosen = r.aimValue end end
        eq(chosen, 2, 'saved option')
        eq(win.buttons.ok:isEnabled(), true); eq(win.buttons.apply:isEnabled(), true)
        eq(child('paramText'):isEnabled(), false)
        eq(child('aimLabel'):isEnabled(), true)
        -- the column of the window: 29 above, 16 below
        eq(win:getY() + win:getHeight() - win.buttons:getY() - win.buttons:getHeight(), 16)
    end)
    test('spell: search, learnt filter and Ok', function()
        local list = child('spellList')
        child('search'):setText('exura san')
        local shown = 0
        for _, row in ipairs(list:getChildren()) do if row:isVisible() then shown = shown + 1 end end
        eq(shown, 1, 'rows for "exura san"')
        child('search'):setText('')
        local learnt = #list:getChildren()
        child('learnt'):setChecked(false)
        eq(#list:getChildren() > learnt, true, 'all spells')
        child('learnt'):setChecked(true)
        signalcall(dialog().onEnter, dialog())
        eq(dialog(), nil, 'closed')
        eq(Api.getMapping(1, 2).actionsetting.chatText, 'exevo tempo mas san')
        eq(Api.getMapping(1, 2).actionsetting.aimOption, 2)
    end)
    mod.assignSpell(button(1, 1))
end)
step(function()
    shot('spell_none')
    test('spell without options: "None" disabled and Esc closes', function()
        local options = child('aimOptions'):getChildren()
        eq(#options, 1); eq(options[1]:getText(), tr('None')); eq(options[1]:isEnabled(), false)
        eq(child('aimLabel'):isEnabled(), false)
        signalcall(dialog().onEscape, dialog())
        eq(dialog(), nil)
    end)
    mod.assignText(button(1, 6))
end)
step(function()
    shot('text')
    test('text: official width, caption, Ok only with text', function()
        local win = dialog()
        eq(win:getWidth(), 275)
        g_logger.info('LUATEST INFO text window height ' .. win:getHeight())
        eq(win:getText(), tr('Assign Text to %s', tr('Action Button %s.%s', 1, 6)))
        eq(child('text'):getText(), 'bring me to thais')
        eq(child('tick'):isChecked(), true)
        child('text'):setText('')
        eq(win.buttons.ok:isEnabled(), false); eq(win.buttons.apply:isEnabled(), false)
        child('text'):setText('bring me to venore')
        win.buttons.apply:onClick()
        eq(Api.getMapping(1, 6).actionsetting.chatText, 'bring me to venore')
        eq(dialog(), win, 'Apply keeps the window')
    end)
    mod.assignItem(button(1, 7), POTION, 0)
end)
local function checked()
    for _, id in ipairs({ 'UseOnYourself', 'UseOnTarget', 'SelectUseTarget', 'UseAtCursorPosition', 'Equip', 'Use' }) do
        if child(id):isChecked() then return id end
    end
end
step(function()
    shot('object')
    test('object: official width, caption, options of a potion', function()
        local win = dialog()
        eq(win:getWidth(), 300)
        g_logger.info('LUATEST INFO object window height ' .. win:getHeight())
        eq(win:getText(), tr('Assign Object to %s', tr('Action Button %s.%s', 1, 7)))
        eq(child('itemFrame'):getWidth(), 86); eq(child('select'):getWidth(), 86)
        eq(checked(), 'UseOnYourself')
        eq(child('Equip'):isEnabled(), false); eq(child('Use'):isEnabled(), false)
        child('UseOnTarget'):onClick()
        eq(checked(), 'UseOnTarget', 'one option at a time')
        win.buttons.cancel:onClick()
        eq(dialog(), nil)
    end)
    mod.assignItem(button(1, 8), ARMOR, 0)
end)
step(function()
    test('object: an item that wears out can be equipped', function()
        local id = findWearItem()
        assert(id > 0, 'no such item in the assets')
        local item = Item.create(id)
        eq(item:hasWearOut(), true, 'wears out'); eq(item:isAmmo(), false, 'ammunition')
        dialog():destroy()
        mod.assignItem(button(1, 8), id, 0)
        eq(child('Equip'):isEnabled(), true, 'Equip')
        dialog():destroy()
    end)
    mod.assignItem(button(1, 8), ARMOR, 0)
end)
step(function()
    shot('object_equip')
    test('object: an armor is equipped', function()
        eq(checked(), 'Equip'); eq(child('UseOnYourself'):isEnabled(), false)
        eq(dialog().buttons.ok:isEnabled(), true)
        eq(child('smartMode'):isVisible(), false, 'smart mode for an object that does not change when worn')
    end)
    dialog().buttons.cancel:onClick()
    SMART_RING, WORN_RING = findSmartRing()
    counts[SMART_RING] = 1
    mod.assignItem(button(1, 14), SMART_RING, 0)
end)
step(function()
    shot('object_smart')
    test('object: smart mode of a ring that changes when worn (changedtoexpire)', function()
        assert(SMART_RING > 0, 'no ring with changedtoexpire in the assets')
        local win, box = dialog(), child('smartMode')
        eq(checked(), 'Equip')
        eq(box:isVisible(), true, 'visible'); eq(box:isEnabled(), true, 'enabled with Equip')
        eq(box:isChecked(), false, 'off by default')
        eq(box:getText(), tr('Smart mode'))
        eq(child('body'):getHeight() >= child('options'):getHeight(), true, 'options inside the row')
        box:setChecked(true)
        signalcall(win.onEnter, win)
        eq(dialog(), nil, 'Enter closes')
        eq(Api.getMapping(1, 14).actionsetting.useEquipSmartMode, true, 'saved')
    end)
    test('object: smart mode unequips the worn ring with the same action', function()
        local ring = button(1, 14)
        eq(ring.cache.smartMode, true, 'loaded')
        local realEquip, sentEquip = g_game.equipItemId, nil
        g_game.equipItemId = function(id, tier) sentEquip = { id, tier } end
        inventory[InventorySlotFinger] = Item.create(WORN_RING, 1)
        ring.cache.lastClick, ring.cache.nextDownKey = 0, 0
        mod.onExecuteAction(ring, false)
        eq(sentEquip and sentEquip[1], WORN_RING, 'worn version sent')
        inventory[InventorySlotFinger] = nil
        sentEquip, ring.cache.lastClick, ring.cache.nextDownKey = nil, 0, 0
        mod.onExecuteAction(ring, false)
        eq(sentEquip and sentEquip[1], SMART_RING, 'not worn: the ring of the action is equipped')
        g_game.equipItemId = realEquip
    end)
    test('button menu: the official options, without "Assign Action"', function()
        local ring = button(1, 14)
        ring.onMouseRelease(ring, { x = 100, y = 100 }, MouseRightButton)
        local menu
        for _, widget in ipairs(rootWidget:getChildren()) do
            if widget:getStyleName() == 'StatusBarMenu' then menu = widget end
        end
        assert(menu, 'no menu')
        local texts = {}
        for _, option in ipairs(menu:getChildren()) do
            if option.getText and option:getText() ~= '' then texts[#texts + 1] = option:getText() end
        end
        menu:destroy()
        local all = table.concat(texts, '|')
        eq(all:find(tr('Assign Action'), 1, true), nil, 'Assign Action')
        eq(all:find(tr('Edit Action'), 1, true), nil, 'Edit Action')
        eq(texts[1], tr('Assign Spell')); eq(texts[2], tr('Edit Object'))
        assert(all:find(tr('Assign Hotkey'), 1, true), 'hotkey: ' .. all)
        assert(all:find(tr('Clear Action'), 1, true), 'clear: ' .. all)
    end)
    mod.assignPassive(button(1, 10))
end)
step(function()
    shot('passive')
    test('passive: official width, caption and list', function()
        local win = dialog()
        eq(win:getWidth(), 275)
        g_logger.info('LUATEST INFO passive window height ' .. win:getHeight())
        eq(win:getText(), tr('Assign Passive to %s', tr('Action Button %s.%s', 1, 10)))
        eq(child('passiveList'):getParent():getHeight(), 120)
        eq(child('preview').text:getText(), mod.PassiveAbilities[1].name)
    end)
    mod.assignHotkey(button(1, 3))
end)
step(function()
    shot('hotkey')
    test('hotkey: the Edit Hotkey window of the Options', function()
        local win = dialog()
        eq(win:getWidth(), 400)
        local name = tr('Bottom Action Bar') .. ': ' .. tr('Action Button %s.%s', 1, 3)
        eq(win:getText(), tr('Edit Hotkey for "%s"', name))
        eq(win.content.used:getOpacity(), 0)
        win:onKeyDown(KeyF1, KeyboardNoModifier, '')
        eq(win.content.keyCombo:getText(), 'F1')
        eq(win.content.used:getOpacity(), 1, 'F1 is used by button 1.?')
        eq(win.content.used:getText(), tr('This hotkey is already in use and will be overwritten.'))
        signalcall(win.onEscape, win)
        eq(dialog(), nil)
    end)
end)
step(function()
    test('locked bar: no window', function()
        local realAlert, said = _G.alert, nil
        _G.alert = function(text) said = text end
        mod.actionBars[1].locked = true
        local ok, err = pcall(mod.assignText, button(1, 6))
        mod.actionBars[1].locked = false
        _G.alert = realAlert
        assert(ok, err)
        eq(dialog(), nil)
        eq(said, tr('Action bar is locked'))
    end)
end)

-- Options > Interface > Action Bars
local options = modules.client_options
local function box(id) return options.panels.actionbars:recursiveGetChildById(id) end
local function row(target, label)
    for _, data in ipairs(target.item:getSpecialTooltip() or {}) do
        if data.label == tr(label) then return data.info end
    end
end
step(function()
    test('tooltip: official rows of spell, text, object, passive and empty button', function()
        local rows = button(1, 1).item:getSpecialTooltip()
        eq(rows[1].info, tr('Action Button %s.%s', 1, '01'), 'caption')
        eq(row(button(1, 1), 'Action'), tr('Cast %s', 'Divine Healing'))
        eq(row(button(1, 1), 'Formula'), 'exura san'); eq(row(button(1, 1), 'Cooldown'), '1s')
        eq(row(button(1, 4), 'Formula'), 'exiva "Somebody')
        eq(row(button(1, 5), 'Action'), tr('Say "%s"', 'hi')); eq(row(button(1, 5), 'Auto sent'), tr('Yes'))
        eq(row(button(1, 7), 'Amount'), '125')
        eq(row(button(1, 8), 'Action'), tr('Unequip %s', tr('this object')), 'worn armor')
        eq(row(button(1, 10), 'Passive Ability'), 'Gift of Life')
        eq(row(button(1, 20), 'Action'), tr('None')); eq(row(button(1, 20), 'Hotkeys'), tr('None'))
        g_tooltip.displaySpecial(button(1, 4).item:getSpecialTooltip())
    end)
    test('parameter: cut at the width of the button, without the quote', function()
        local label = button(1, 4).parameterText
        g_logger.info('LUATEST INFO parameter ' .. label:getText())
        eq(label:getText():sub(1, 2), 'So', 'typed letters'); eq(label:getText():sub(-3), '...')
        assert(label:getTextSize().width <= 32, 'width ' .. label:getTextSize().width)
    end)
end)
step(function()
    shot('tooltip')
    g_tooltip.hideSpecial()
    test('options off survive the rebuild of the buttons', function()
        for _, key in ipairs({ 'showAssignedHKButton', 'showSpellParameters', 'actionTooltip' }) do options.setOption(key, false) end
        mod.setupActionBar(1)
        local target = button(1, 4)
        eq(target.hotkeyLabel:isExplicitlyVisible(), false, 'hotkey'); eq(target.parameterText:isExplicitlyVisible(), false, 'parameter')
        eq(target.item:getSpecialTooltip(), nil, 'tooltip'); eq(target.item:getTooltip(), nil, 'plain tooltip')
        for _, key in ipairs({ 'showAssignedHKButton', 'showSpellParameters', 'actionTooltip' }) do options.setOption(key, true) end
        eq(target.hotkeyLabel:isExplicitlyVisible(), true); eq(target.parameterText:isExplicitlyVisible(), true)
        eq(row(target, 'Formula'), 'exiva "Somebody'); eq(row(button(1, 20), 'Action'), tr('None'), 'empty button')
    end)
    test('"All" off: bars hidden, boxes dimmed, clickable and remembered', function()
        options.setOption('allActionBar46', true); options.setOption('actionBarShowLeft1', true, true)
        eq(mod.actionBars[4]:isOn(), true)
        options.setOption('allActionBar46', false)
        eq(mod.actionBars[4]:isOn(), false); eq(box('actionBarShowLeft1'):isEnabled(), true); eq(box('actionBarShowLeft1'):isOn(), true)
        eq(box('actionBarShowLeft1'):isChecked(), true); eq(g_settings.getBoolean('actionBarShowLeft1'), true, 'saved')
        box('actionBarShowLeft2'):setChecked(true)
        eq(mod.actionBars[5]:isOn(), false, 'still hidden')
        options.openOptionsCategory('Interface', 'Action Bars')
        options.show()
        for _, id in ipairs({ 'interface' }) do options.panels[id]:hide() end
        options.controller.ui.selectedOption:hide(); options.panels.actionbars:show()
        box('clearBottomBar1'):onClick()
        eq(box('clearBottomBar1'):isChecked(), true)
        assert(Api.getMapping(1, 1), 'nothing cleared by the click')
    end)
end)
step(function()
    shot('options')
    test('clear: Cancel gives up, Ok clears and keeps the hotkeys', function()
        options.hide()
        eq(box('clearBottomBar1'):isChecked(), false); assert(Api.getMapping(1, 1), 'Cancel')
        options.saveOptions()
        assert(Api.getMapping(1, 1), 'given up')
        button(1, 1).cache.hotkey = 'F9'
        box('clearBottomBar1'):onClick()
        options.saveOptions()
        for i = 1, 14 do
            eq(Api.getMapping(1, i) and Api.getMapping(1, i).actionsetting, nil, 'mapping ' .. i)
            eq(button(1, i).item:isOn(), false, 'button ' .. i); eq(button(1, i).multiIcon:isExplicitlyVisible(), false)
        end
        assert(Api.getMapping(4, 1), 'other bar untouched')
        eq(box('clearBottomBar1'):isChecked(), false, 'button back')
    end)
    test('clear all: marks the nine bars, second click unmarks', function()
        options.toggleClearAllBars(); eq(box('clearRightBar3'):isChecked(), true)
        assert(Api.getMapping(4, 1), 'waits for Ok')
        options.toggleClearAllBars(); eq(box('clearRightBar3'):isChecked(), false)
        options.toggleClearAllBars(); options.saveOptions()
        eq(Api.getMapping(4, 1), nil); eq(Api.getMapping(7, 1), nil)
    end)
end)
step(function() shot('cleared') end)

-- Auto-Insert New Spells: 1 = Light Healing (8), 2 = Intense Healing (20), 6 = Haste (14), 125 = a premium spell
local level = 10
local isPremium = false
local function learn(...) signalcall(g_game.onUnlockedSpells, { ... }) end
local function words(bar, n)
    local mapping = Api.getMapping(bar, n)
    return mapping and mapping.actionsetting and mapping.actionsetting.chatText
end
local function flying()
    local count = 0
    for _, widget in ipairs(mod.gameRootPanel:getChildren()) do
        if widget:getStyleName() == 'FlyingSpell' then count = count + 1 end
    end
    return count
end
local function clearBars()
    mod.endSpellFlights()
    for bar = 1, 9 do mod.resetAction(bar) end
end
local premiumSpell
step(function()
    rawset(player, 'getLevel', function() return level end)
    rawset(player, 'isPremium', function() return isPremium end)
    for _, spell in ipairs(Spells.getSpellList()) do
        if spell.premium and spell.level <= 60 and spell.id ~= 6 then premiumSpell = spell end
    end
    for _, id in ipairs({ 'actionBarShowBottom1', 'actionBarShowBottom2', 'actionBarShowLeft1', 'actionBarShowRight1' }) do
        mod.configureActionBar(id, true)
    end
    mod.updateVisibleWidgets()
end)
step(function()
    clearBars()
    mod.resetAutoInsertSpells()
    test('every spell id belongs to one spell only', function()
        local seen = {}
        for _, spell in ipairs(Spells.getSpellList()) do
            eq(seen[spell.id], nil, spell.words .. ' shares the id ' .. spell.id); seen[spell.id] = spell.words
        end
    end)
    test('auto-insert: the list of the login inserts nothing', function()
        learn(1, 6)
        eq(words(1, 1), nil); eq(flying(), 0)
    end)
    test('auto-insert: on by default, the new spell goes to the first free button', function()
        eq(options.getOption('autoInsertSpells'), true)
        Api.createOrUpdateText(1, 1, 'hi', true); mod.updateButton(button(1, 1))
        level = 60
        learn(1, 2, 6)
        eq(words(1, 1), 'hi'); eq(words(1, 2), 'exura gran'); eq(words(1, 3), 'utani hur', 'Haste: level reached')
        eq(flying(), 2); eq(button(1, 2).item:isExplicitlyVisible(), false, 'empty slot while flying')
        eq(button(1, 2).newSpell, nil, 'no frame while flying')
    end)
end)
step(function() shot('fly') end)
step(function() end)
step(function() end)
step(function()
    shot('new_spell')
    test('auto-insert: after the flight, frame until the mouse passes over', function()
        eq(flying(), 0); eq(button(1, 2).item:isExplicitlyVisible(), true)
        assert(button(1, 2).newSpell, 'frame 1.2'); assert(button(1, 3).newSpell, 'frame 1.3')
        signalcall(button(1, 2).item.onHoverChange, button(1, 2).item, true)
        eq(button(1, 2).newSpell, nil, 'frame gone'); assert(button(1, 3).newSpell, 'the other stays')
    end)
    test('auto-insert: the same list again, a forgotten and relearnt spell insert nothing', function()
        Api.removeAction(1, 2); mod.updateButton(button(1, 2))
        learn(1, 2, 6); learn(1, 6); learn(1, 2, 6)
        eq(words(1, 2), nil)
    end)
    test('auto-insert: a level up brings the spells of the new level', function()
        clearBars(); mod.resetAutoInsertSpells(); level = 10
        learn(1, 2)
        local handlers = type(LocalPlayer.onLevelChange) == 'table' and LocalPlayer.onLevelChange or { LocalPlayer.onLevelChange }
        assert(table.contains(handlers, mod.onAutoInsertLevelChange), 'listens to the level')
        level = 19; mod.onAutoInsertLevelChange(player, 19)
        eq(words(1, 1), nil, 'level 19')
        level = 20; mod.onAutoInsertLevelChange(player, 20)
        eq(words(1, 1), 'exura gran', 'level 20')
    end)
    local function learnNew(prepare, id)
        clearBars(); mod.resetAutoInsertSpells(); level = 60
        prepare()
        learn(1); learn(1, id or 2)
    end
    test('auto-insert: not if the spell is on any bar, hidden or in a multi-action', function()
        learnNew(function() Api.createOrUpdateText(9, 40, 'exura gran', true) end)
        eq(words(1, 1), nil, 'hidden bar')
        learnNew(function() Api.createOrUpdateMultiText(1, 5, 2, 'exura gran', true) end)
        eq(words(1, 1), nil, 'multi-action')
    end)
    test('auto-insert: order of the bars, locked ones skipped', function()
        local function fill(bar) for i = 1, 50 do Api.createOrUpdateText(bar, i, 'hi', true) end end
        learnNew(function() fill(1) end)
        eq(words(4, 1), 'exura gran', 'bottom 1 full: left 1')
        learnNew(function() fill(1); fill(4) end)
        eq(words(7, 1), 'exura gran', 'then right 1')
        learnNew(function() fill(1); fill(4); fill(7) end)
        eq(words(2, 1), 'exura gran', 'then bottom 2')
        local old = Api.isBarLocked(1)
        learnNew(function() Api.setBarLocked(1, true) end)
        Api.setBarLocked(1, old)
        eq(words(1, 1), nil); eq(words(4, 1), 'exura gran', 'locked bar skipped')
        learnNew(function() fill(1); fill(2); fill(4); fill(7) end)
        eq(flying(), 0, 'no room: nothing happens')
    end)
    test('auto-insert: option off', function()
        options.setOption('autoInsertSpells', false)
        learnNew(function() end)
        eq(words(1, 1), nil)
        options.setOption('autoInsertSpells', true)
        learn(1, 2)
        eq(words(1, 1), nil, 'not new anymore')
    end)
    learnNew(function() end, premiumSpell.id)
end)
for _ = 1, 3 do step(function() end) end
step(function()
    test('auto-insert: premium spell of a free account has no frame', function()
        eq(words(1, 1), premiumSpell.words); eq(flying(), 0)
        eq(button(1, 1).newSpell, nil)
    end)
    isPremium = true
    clearBars(); mod.resetAutoInsertSpells(); learn(1); learn(1, premiumSpell.id)
end)
for _ = 1, 3 do step(function() end) end
step(function()
    test('auto-insert: premium account has the frame; leaving the game ends the flights', function()
        assert(button(1, 1).newSpell)
        clearBars(); mod.resetAutoInsertSpells(); learn(1); learn(1, 2)
        eq(flying(), 1)
        mod.resetAutoInsertSpells()
        eq(flying(), 0); eq(button(1, 1).item:isExplicitlyVisible(), true)
    end)
    clearBars()
end)

step(function()
    g_game.isOnline = real.isOnline
    g_game.getLocalPlayer = real.getLocalPlayer
    g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
    g_app.exit()
end)

function init()
    local index = 0
    local function nextStep()
        index = index + 1
        local fn = steps[index]
        if not fn then return end
        local ok, err = pcall(fn)
        if not ok then report('step ' .. index, false, err) end
        scheduleEvent(nextStep, 350)
    end
    scheduleEvent(nextStep, 2500)
end

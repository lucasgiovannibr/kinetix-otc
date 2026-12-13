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

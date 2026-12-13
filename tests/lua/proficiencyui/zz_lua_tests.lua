-- Weapon Proficiency windows (main, Shape, Reshape, Perk Shaping Options): layout, states and captures, with a fake
-- player and simulated data. The rules of the perks are in the suite "proficiency".
--   powershell -File tools\run_lua_tests.ps1 -Suite proficiencyui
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

local mod = modules.game_proficiency
local W = mod.WeaponProficiency
local SHOTS = modules.client_locales.getCurrentLocale().name
local function shot(name) g_app.doScreenshot('wtest_prof_' .. SHOTS .. '_' .. name .. '.png') end

local real = {}
local dust, orbs, states = 5000, 3, PlayerStates.Pz
local player = setmetatable({}, { __index = function(_, key)
    if key == 'getResourceBalance' then return function(_, id) return id == ResourceTypes.FORGE_DUST and dust or 0 end end
    if key == 'getInventoryCount' then return function() return orbs end end
    if key == 'getStates' then return function() return states end end
    if key == 'getLevel' then return function() return 500 end end
    if key == 'getVocation' then return function() return 5 end end
    if key == 'getInventoryItem' then return function() return nil end end
    if key == 'isDestroyed' then return nil end
    return function() return 0 end
end })

local sent = {}

local function choose(id, exp, perks, shaped)
    W.cacheList[id] = { exp = exp, perks = perks, shaped = shaped or {} }
    local item = W:findMarketItem(id)
    W:selectItem(item.displayId or id, item)
end

local function icon(level, position)
    return W.perkPanel:getChildById('perkColumn_' .. level).currentPerkPanel:getChildById('bonusIcon' .. (position - 1))
end

local function press(level, position)
    local widget = icon(level, position)
    widget.onPerkPressed(widget)
end

step(function()
    if EnterGame and EnterGame.hide then EnterGame.hide() end
    for _, name in ipairs({ 'getLocalPlayer', 'isOnline', 'sendWeaponProficiencyAction', 'sendWeaponProficiencyShaping',
        'inspectionObject', 'sendWeaponProficiencyApply' }) do real[name] = g_game[name] end
    g_game.getLocalPlayer = function() return player end
    g_game.isOnline = function() return true end
    g_game.sendWeaponProficiencyAction = function() end
    g_game.inspectionObject = function() end
    g_game.sendWeaponProficiencyApply = function(...) sent[#sent + 1] = { 'apply', ... } end
    g_game.sendWeaponProficiencyShaping = function(...) sent[#sent + 1] = { ... } end
    mod.requestOpenWindow()
end)
step(function() end)
local function child(id) return W.window:recursiveGetChildById(id) end
local function reason(button) return button.disabledReasonArea and button.disabledReasonArea:isExplicitlyVisible()
    and button.disabledReasonArea:getTooltip() or nil end
-- texts in the language the client runs in
local function has(text, key, ...)
    local part = tr(key, ...)
    if not (text or ''):find(part, 1, true) then
        error('"' .. tostring(text) .. '" does not contain "' .. part .. '"', 2)
    end
end
local function size(widget, width, height, label)
    eq(widget:getWidth(), width, label .. ' width')
    eq(widget:getHeight(), height, label .. ' height')
end
local PERKS, ALL = { { 1, 1 }, { 2, 1 }, { 3, 1 } }, 2000000

step(function()
    choose(3066, 10341, { { 1, 1 } })
    test('main window has the official measures', function()
        size(W.window, 1000, 572, 'window')
        size(W.displayItemPanel, 202, 149, 'weapon box')
        size(child('levelProgress'), 756, 20, 'level bar')
        size(child('itemList'), 202, 220, 'grid')
        eq(child('bonusDetailBackground'):getRect().y + 77, child('itemList'):getRect().y + 220, 'both sides end together')
        size(child('modifyCost'), 52, 26, 'price')
        size(child('modifyButton'), 128, 26, 'Modify')
    end)
    test('a chosen weapon has nothing pending', function()
        eq(W:hasPendingChanges(), false)
        eq(child('ok'):isEnabled(), false, 'Ok')
        eq(child('apply'):isEnabled(), false, 'Apply')
        has(reason(child('ok')), 'No changes have been made to your perks.')
        eq(child('close'):getText(), tr('Close'))
        eq(child('reset'):isEnabled(), true, 'Reset')
        eq(reason(child('reset')), nil, 'Reset without reason')
    end)
    test('Modify asks for a perk first', function()
        local tip = reason(child('modifyButton'))
        has(tip, 'Action not possible:')
        has(tip, 'You need to select a perk.')
        has(tip, 'Level %d has not been unlocked yet.', 3)
        eq(child('modifyCost'):getText(), '250')
    end)
end)
step(function()
    press(2, 1)
    test('a perk of a locked level is a reason of its own', function()
        local tip = reason(child('modifyButton'))
        has(tip, 'Perk is not unlocked.')
        eq(tip:find(tr('You need to select a perk.'), 1, true), nil, 'the perk is selected')
        eq(W:hasPendingChanges(), false)
    end)
    press(1, 1)
end)
step(function()
    shot('main')
    choose(3066, ALL, PERKS); press(1, 1)
    test('Modify is free to use when every rule is met', function()
        eq(child('modifyButton'):isEnabled(), true)
        eq(reason(child('modifyButton')), nil)
        eq(child('modifyButton'):getChildById('label'):getText(), tr('Modify'))
    end)
    press(2, 2)
    test('a pending choice turns Close into Cancel and frees Ok and Apply', function()
        eq(child('close'):getText(), tr('Cancel'))
        eq(child('ok'):isEnabled(), true); eq(child('apply'):isEnabled(), true)
        eq(reason(child('ok')), nil)
        has(reason(child('modifyButton')), 'You need to select a perk.')
    end)
    press(2, 1)
    test('going back to the saved perk clears it and keeps the description', function()
        eq(child('close'):getText(), tr('Close')); eq(child('ok'):isEnabled(), false)
        eq(W.bonusDetailPanel:getChildById('bonusDetail_2').lock:isExplicitlyVisible(), false, 'padlock')
    end)
    test('Reset is shown as a pending change and blocks itself', function()
        W:onResetClick()
        eq(child('close'):getText(), tr('Cancel'))
        has(reason(child('reset')), "You don't have any perks to reset.")
        W.pendingReset = false
        W:displayPerks(3066, PERKS, W.selectedMarketItem.displayItem)
        W:updateApplyButtonState()
    end)
    test('low dust', function()
        press(1, 1)
        dust = 249; mod.updateDustFields()
        has(reason(child('modifyButton')), 'Not enough dust available.')
        eq(child('modifyCost'):isOn(), true, 'red price')
        dust = 250; mod.updateDustFields()
        eq(child('modifyButton'):isEnabled(), true); eq(child('modifyCost'):isOn(), false, 'price')
        dust = 5000
    end)
    test('outside a protection zone', function()
        states = 0
        mod.onProficiencyStatesChange(player, 0, PlayerStates.Pz)
        has(reason(child('modifyButton')), 'You can only adjust your perks while in a protection zone.')
        has(reason(child('reset')), 'You can only adjust your perks while in a protection zone.')
        states = PlayerStates.Pz
        mod.onProficiencyStatesChange(player, PlayerStates.Pz, 0)
        eq(child('reset'):isEnabled(), true)
    end)
end)
step(function()
    choose(3066, 100000, PERKS, { [101] = { x = 251, rank = 2 } }); press(2, 1)
    test('the second perk costs 1,000 and needs the mastery', function()
        eq(child('modifyCost'):getText(), '1,000')
        has(reason(child('modifyButton')), 'Mastery has not been achieved.')
    end)
    choose(3066, ALL, PERKS, { [101] = { x = 251, rank = 2 }, [201] = { x = 1, rank = 0 } }); press(3, 1)
    test('a third perk is refused and has no price', function()
        has(reason(child('modifyButton')), 'Only %d perks can be modified.', 2)
        eq(child('modifyCost'):getOpacity(), 0)
    end)
    choose(3066, ALL, PERKS, { [101] = { x = 251, rank = 2 } }); press(1, 1)
    test('a modified perk shows Shape, without the price', function()
        eq(child('modifyButton'):getChildById('label'):getText(), tr('Shape'))
        has(child('modifyButton'):getChildById('icon'):getImageSource(), 'icon_forge')
        eq(child('modifyCost'):isExplicitlyVisible(), false)
        eq(child('modifyButton'):isEnabled(), true)
    end)
end)
step(function()
    test('Shape takes the room of the price', function() size(child('modifyButton'), 185, 26, 'button') end)
    shot('main_shaped')
    W:onModifyClick()
end)

local function shape(id) return W.shapeDialog:recursiveGetChildById(id) end
local function shapedAt(rank)
    W.cacheList[3066].shaped[101].rank = rank
    W:refreshShapeDialog()
end
step(function()
    test('Shape dialog has the official measures', function()
        size(W.shapeDialog, 500, 341, 'window')
        size(shape('card'), 278, 254, 'card'); size(shape('actions'), 180, 254, 'actions')
        size(shape('refineButton'), 92, 26, 'Refine'); size(shape('clearButton'), 149, 26, 'Clear')
        eq(shape('refineButton'):getRect().y, shape('card'):getChildById('description'):getRect().y, 'the text starts with the actions')
        eq(W.window:isVisible(), false, 'main window waits')
        eq(shape('orbBalance'):getText(), '3'); eq(shape('refineCost'):getText(), '275')
        eq(shape('maximiseCost'):getText(), '1'); eq(shape('reshapeCost'):getText(), '250')
    end)
    test('the mouse over Refine and Maximise shows the effect of the rank', function()
        local text = shape('card'):getChildById('description')
        local plain = text:getText()
        local refine, maximise = shape('refineButton'), shape('maximiseButton')
        refine.onHoverChange(refine, true)
        has(text:getText(), 'Effect at rank %d:', 3)
        refine.onHoverChange(refine, false)
        eq(text:getText(), plain)
        maximise.onHoverChange(maximise, true)
        has(text:getText(), 'Effect at rank %d:', 10)
    end)
end)
step(function()
    shot('shape')
    local maximise = shape('maximiseButton')
    maximise.onHoverChange(maximise, false)
    test('no dust, no orbs', function()
        dust, orbs = 10, 0
        W:refreshShapeDialog()
        has(reason(shape('refineButton')), 'Not enough dust available.')
        has(reason(shape('reshapeButton')), 'Not enough dust available.')
        has(reason(maximise), 'Not enough Lunar Ascension Orbs available.')
        eq(shape('refineCost'):isOn(), true); eq(shape('maximiseCost'):isOn(), true)
        eq(shape('clearButton'):isEnabled(), true, 'Clear is free')
    end)
end)
step(function()
    shot('shape_poor')
    dust, orbs = 5000, 3
    test('maximum rank', function()
        shapedAt(10)
        for _, id in ipairs({ 'refine', 'maximise' }) do
            has(reason(shape(id .. 'Button')), 'Maximum rank has been reached.')
            eq(shape(id .. 'Cost'):getOpacity(), 0, id .. ' price')
        end
        eq(shape('reshapeButton'):isEnabled(), true)
        shapedAt(2)
        eq(shape('refineButton'):isEnabled(), true)
    end)
    test('Refine asks and sends; a second click inside one second does nothing', function()
        sent = {}
        shape('refineButton').onClick(shape('refineButton'))
        eq(W.confirmWindow.title:getText(), tr('Refine') .. '?')
        -- official text: the dust icon inside the sentence, not the word
        local content = W.confirmWindow.content
        eq(content:getText():find('<img', 1, true), nil, 'tag left in the text')
        eq(content:getText():find('dust', 1, true), nil, 'word instead of the icon')
        local icon = content:getChildren()[1]
        eq(icon and icon:getImageSource():find('icon-currency-dust', 1, true) ~= nil, true, 'dust icon')
        assert(icon:getX() - content:getX() >= 30 and icon:getX() + icon:getWidth() <= content:getX() + content:getWidth(),
            'icon outside the gap: ' .. (icon:getX() - content:getX()))
        assert(icon:getY() >= content:getY() and icon:getY() + icon:getHeight() <= content:getY() + content:getHeight(),
            'icon outside the line')
        signalcall(W.confirmWindow.onEnter, W.confirmWindow)
        eq(sent[1][1], 5); eq(sent[1][2], 3066); eq(sent[1][3], 0); eq(sent[1][4], 0)
        shape('refineButton').onClick(shape('refineButton'))
        eq(W.confirmWindow, nil, 'locked')
        W.shapeLockedUntil = nil
    end)
    mod.onShapedPerkReshapeOffers(3066, 0, 0, { { 256, 2 }, { 101, 2 }, { 293, 2 } })
end)
step(function()
    local dialog = W.reshapeDialog
    test('Reshape shows the current perk, Keep and the three offers', function()
        size(dialog, 874, 408, 'window')
        size(dialog:getChildById('card3'), 200, 300, 'card')
        eq(dialog:getChildById('card3'):getRect().x + 200, dialog:getRect().x + 874 - 16, 'right margin')
        has(dialog:getChildById('current'):getChildById('description'):getText(), 'Amphibic')
        has(dialog:getChildById('card1'):getChildById('description'):getText(), 'Dragon')
    end)
    shot('reshape')
end)
step(function()
    test('Replace asks and sends the option; Keep sends nothing', function()
        sent = {}
        W.reshapeDialog:getChildById('replace2').onClick()
        signalcall(W.confirmWindow.onEnter, W.confirmWindow)
        eq(sent[1][1], 8); eq(sent[1][5], 1)
        mod.onShapedPerkReshapeOffers(3066, 0, 0, { { 256, 2 }, { 101, 2 } })
        eq(W.reshapeDialog:getChildById('card3'):isExplicitlyVisible(), false, 'two offers')
        eq(W.reshapeDialog:getChildById('replace3'):isExplicitlyVisible(), false)
        sent = {}
        local keep = W.reshapeDialog:getChildById('keep')
        keep.onClick(keep)
        eq(#sent, 0); eq(W.reshapeDialog, nil); eq(W.shapeDialog:isVisible(), true)
    end)
    W:openOptionsDialog()
end)
step(function()
    local dialog = W.optionsDialog
    local list = dialog:getChildById('list')
    test('options table: 184 rows of 119, filtered by the search', function()
        size(dialog, 600, 567, 'window')
        eq(#list.rows, 184); eq(list.rows[1]:getHeight(), 119)
        eq(list.rows[1]:getChildren()[2]:getWidth(), 200)
        eq(list.rows[1]:getChildren()[1]:getWidth(), 154)
        dialog:getChildById('search'):setText('bestiary')
        eq(#list.rows, 21)
        dialog:getChildById('search'):setText('')
        eq(#list.rows, 184)
        eq(list:getSelectedRow(), nil)
    end)
end)
step(function()
    shot('options')
    W:closeOptionsDialog(); W:closeShapeDialog()
    test('closing everything brings the main window back', function()
        eq(W.window:isVisible(), true)
    end)
    -- the tooltip of a blocked button, under the mouse
    dust, states = 10, 0
    choose(3066, 10341, { { 1, 1 } })
    g_tooltip.display(reason(child('modifyButton')))
end)
step(function() shot('tooltip'); g_tooltip.hide(); dust, states = 5000, PlayerStates.Pz end)

step(function()
    for name, value in pairs(real) do g_game[name] = value end
    mod.closeShapeDialogs()
    mod.hide()
end)

step(function()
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

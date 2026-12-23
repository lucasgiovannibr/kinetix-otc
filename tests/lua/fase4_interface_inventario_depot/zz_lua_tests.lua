-- Phase 4, group "interface_inventario_depot" (audit of 2026-12-17): offline tests of the visual fixes.
--   04-8   Manage Containers: confirmation before clearing a loot list, tooltips of the row buttons, clear button
--          enabled by the container of its column, official fallback tooltip, item menu texts
--   04-12  Stash: "Weapons: Axes" and the other market category names
--   04-16  amount window: Left/Right 1, Shift x10, Ctrl x100, PageUp/PageDown 10, digits within 500 ms, captions
--   04-19  Store inbox button: rcc button-store-inbox-up/-down and "Open the Store inbox"
--   11-8   combat controls: official tooltips; Expert visible and disabled outside Open PvP
--   14-18  sidebar arrows: rcc button-sidebar-* images and the official tooltips, also while disabled
--   15-4/15-18 TibiaText and tokens instead of Label and loose hex colours in these screens
--   powershell -File tools\run_lua_tests.ps1 -Suite fase4_interface_inventario_depot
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

local function test(name, fn)
    report(name, pcall(fn))
end

local function eq(actual, expected, label)
    if actual ~= expected then
        error((label or 'value') .. ': expected ' .. tostring(expected) .. ', got ' .. tostring(actual), 2)
    end
end

-- Phase 5 translated these texts: a widget made at module load keeps the locale of the user (pt) even after the
-- suite turns to en, so the official English text or its pt entry both pass
local function ptText(english, norm)
    norm = norm or function(s) return s end
    local pt = modules.client_locales.getInstalledLocales().pt
    if not pt or english == nil then return nil end
    local direct = pt.translation[english]
    if direct then return norm(direct) end
    for key, value in pairs(pt.translation) do
        if type(value) == 'string' and norm(key) == english then return norm(value) end
    end
end
local function eqText(actual, english, label, norm)
    if actual == english or (actual ~= nil and actual == ptText(english, norm)) then return end
    error((label or 'value') .. ': expected ' .. tostring(english) .. ' (or its pt entry), got ' .. tostring(actual), 2)
end

-- replaces fields of a table while fn runs, then puts the originals back
local function withStubs(target, stubs, fn)
    local originals = {}
    for k, v in pairs(stubs) do
        originals[k] = target[k]
        target[k] = v
    end
    local ok, err = pcall(fn)
    for k, _ in pairs(stubs) do
        target[k] = originals[k]
    end
    assert(ok, err)
end

local function colorHex(color)
    if type(color) == 'table' then
        return string.format('#%02x%02x%02x', color.r, color.g, color.b)
    end
    return tostring(color):lower():sub(1, 7)
end

local function readSource(path)
    local ok, content = pcall(g_resources.readFileContents, path)
    assert(ok and content, 'cannot read ' .. path)
    return content
end

local function oneLine(text)
    return (tostring(text or ''):gsub('%s*\n%s*', ' '))
end

local function contains(text, part, label)
    assert(tostring(text or ''):find(part, 1, true), (label or 'text') .. ': "' .. part .. '" not in "' ..
        tostring(text) .. '"')
end

-- creates a widget of a style under the root, runs fn and destroys it
local function withWidget(style, fn)
    local widget = g_ui.createWidget(style, g_ui.getRootWidget())
    assert(widget, 'cannot create ' .. style)
    local ok, err = pcall(fn, widget)
    widget:destroy()
    assert(ok, err)
end

-- client.en.qm texts
local QM = {
    fallback = 'Tick this check box to loot into your main container if you cannot loot into the containers for the ' ..
        'particular loot category and unassigned loot. Note that "Auto-Sort Purchases" and "Auto-Sort Stash into ' ..
        'Containers" are not affected by this option.',
    clearSkippedCaption = 'Confirm Clearing of Skipped Loot List',
    clearSkippedText = 'You are about to delete all objects from your Skipped Loot List.\nIf you click on "Ok", ' ..
        'you will loot all dropped items and gold when using the quick loot function.',
    clearAcceptedCaption = 'Confirm Clearing of Accepted Loot List',
    clearTooltip = 'Remove the loot container from the category "%s".',
    selectTooltip = 'Select a loot container for the category "%s".',
    premiumTooltip = 'This loot category is only available for Premium accounts.',
    removeSkipped = 'Remove from Skipped Loot List',
    removeAccepted = 'Remove from Accepted Loot List',
    storeInbox = 'Open the Store inbox',
    stand = 'Stand while fighting',
    chase = 'Chase opponent',
    expert = 'Toggle expert pvp settings',
    secureOn = 'Secure Mode On: You are able to attack only those players\nyour expert mode allows. You risk skulls ' ..
        'and protection zone\nblocks depending on your active expert mode.',
    secureOff = 'Secure Mode Off: You are able to attack someone by targeting,\nregardless of your expert mode. You ' ..
        'risk white, red and black\nskulls as well as a protection zone block.',
    dove = 'Dove Mode: You are only able to defend yourself against aggressors.\nBe wary, if you use spells that ' ..
        'affect also other characters you may get a red or black skull.',
    whiteHand = 'White Hand Mode: You are able to defend yourself and your\ngroup against aggressors. You risk ' ..
        'getting a yellow skull.\nBe wary, in certain situations you may even get a red or black skull.',
    yellowHand = 'Yellow Hand Mode: You are able to attack any skulled player.\nYou risk getting a yellow skull and ' ..
        'a protection zone block.',
    redFist = 'Red Fist Mode: You are able to attack and block anyone. You risk\nwhite, red and black skulls as well ' ..
        'as a protection zone block.',
    sidebarAdd = 'Open new sidebar',
    sidebarRemove = 'Close this sidebar',
    sidebarAddNot = 'Enlarge client or reduce game window to make room for further sidebar',
    sidebarRemoveNot = 'Last sidebar cannot be closed'
}

-- ------------------------------------------------------------------ 04-8 Manage Containers

local function pressButton(box, text)
    for _, button in ipairs(box.holder:getChildren()) do
        if button:getText() == text then
            signalcall(button.onClick, button)
            return
        end
    end
    error('no button ' .. text)
end

local function fakeThing()
    return {
        getName = function() return 'gold coin' end,
        getMarketData = function() return nil end
    }
end

local function testManageContainers()
    local ql = modules.game_quickloot
    assert(ql and ql.QuickLoot and ql.quickLootController and ql.quickLootController.ui, 'game_quickloot not loaded')
    local QuickLoot = ql.QuickLoot
    local ui = ql.quickLootController.ui
    local savedData = QuickLoot.data

    test('04-8 fallback tooltip is managecontainer_use_main_backpack_as_fallback_tooltip', function()
        eqText(oneLine(ui.fallbackPanel.info:getTooltip()), QM.fallback, 'tooltip', oneLine)
    end)

    local LOOT = 2853
    QuickLoot.start(false, { { 1, LOOT, 0 } })
    local list = ui.containers.list
    local armors = list:getChildById('1')
    local unassigned = list:getChildById('31')
    assert(armors and unassigned, 'category rows')

    test('04-8 each clear button follows the container of its column (isLootContainerSet/isObtainContainerSet)',
        function()
            eq(armors.removeBag2:isEnabled(), true, 'Armors, Loot column with a container')
            eq(armors.removeBag:isEnabled(), false, 'Armors, Obtain column empty')
            eq(unassigned.removeBag2:isEnabled(), false, 'Unassigned, Loot column empty')
            eq(unassigned.removeBag:isEnabled(), false, 'Unassigned, Obtain column empty')
            -- disabled X: button-clear under the TibiaDisabledOverlay, no image of its own
            eq(armors.removeBag.disabledOverlay:isExplicitlyVisible(), true, 'overlay on the disabled X')
            eq(armors.removeBag2.disabledOverlay:isExplicitlyVisible(), false, 'no overlay on the enabled X')
            assert(not readSource('/modules/game_quickloot/quickloot.otui'):find('remove-disabled', 1, true),
                'remove-disabled.png is not official')
            withStubs(g_game, { openContainerQuickLoot = function() end }, function()
                QuickLoot.clearItem(armors.removeBag2)
            end)
            eq(armors.removeBag2:isEnabled(), false, 'Loot clear after removing the container')
        end)

    test('04-8 tooltips of the clear and select buttons, with the category name, and of the premium corner',
        function()
            eq(armors.removeBag2:getTooltip(), string.format(QM.clearTooltip, 'Armors'), 'clear Loot')
            eq(armors.removeBag:getTooltip(), string.format(QM.clearTooltip, 'Armors'), 'clear Obtain')
            eq(armors.selectBag2:getTooltip(), string.format(QM.selectTooltip, 'Armors'), 'select Loot')
            eq(armors.selectBag:getTooltip(), string.format(QM.selectTooltip, 'Armors'), 'select Obtain')
            eq(list:getChildById('7').selectBag:getTooltip(), string.format(QM.selectTooltip, 'Helmets and Hats'),
                'name in one line')
            eq(armors.item.Lock:getTooltip(), QM.premiumTooltip, 'premium corner')
            eq(armors.item.Lock:isPhantom(), false, 'premium corner takes the hover')
        end)

    test('04-8 category rows alternate #484848 / #414141 (tableview tokens)', function()
        local rows = list:getChildren()
        eq(#rows, 26, 'rows')
        for i, row in ipairs(rows) do
            eq(colorHex(row:getBackgroundColor()), i % 2 == 1 and '#484848' or '#414141', 'row ' .. i)
        end
    end)

    test('04-8 clearing a list asks first: Cancel keeps it, Ok empties it and sends 0x91', function()
        local sent = {}
        QuickLoot.data = { filter = 1, loots = { { 3031 }, {} } }
        withStubs(g_game, {
            requestQuickLootBlackWhiteList = function(filter, count) sent[#sent + 1] = { filter, count } end
        }, function()
            withStubs(g_things, { getThingType = fakeThing }, function()
                local box = QuickLoot.clearFilterItems()
                assert(box and not box:isDestroyed(), 'no confirmation')
                eq(box.title:getText(), QM.clearSkippedCaption, 'caption')
                eq(box.content:getText(), QM.clearSkippedText, 'text')
                eq(#QuickLoot.data.loots[1], 1, 'list while asking')
                pressButton(box, 'Cancel')
                eq(box:isDestroyed(), true, 'closed by Cancel')
                eq(#QuickLoot.data.loots[1], 1, 'list after Cancel')
                eq(#sent, 0, 'requests after Cancel')

                box = QuickLoot.clearFilterItems()
                pressButton(box, 'Ok')
                eq(#QuickLoot.data.loots[1], 0, 'list after Ok')
                eq(#sent, 1, 'requests after Ok')
                eq(sent[1][1], 0, 'skipped list (filter byte 0)')
                eq(sent[1][2], 0, 'empty list')

                QuickLoot.data.filter = 2
                box = QuickLoot.clearFilterItems()
                eq(box.title:getText(), QM.clearAcceptedCaption, 'accepted caption')
                pressButton(box, 'Cancel')
            end)
        end)
        QuickLoot.data = savedData
    end)

    test('04-8 remove button of the filter list: tooltip of the current list', function()
        QuickLoot.data = { filter = 1, loots = { { 3031 }, { 3031 } } }
        withStubs(g_things, { getThingType = fakeThing }, function()
            QuickLoot.loadFilterItems()
            local row = ui.ignored.list:getChildren()[1]
            assert(row, 'no row in the skipped list')
            eq(row.removeBag:getTooltip(), QM.removeSkipped, 'skipped')
            QuickLoot.data.filter = 2
            QuickLoot.loadFilterItems()
            eq(ui.ignored.list:getChildren()[1].removeBag:getTooltip(), QM.removeAccepted, 'accepted')
        end)
        QuickLoot.data = savedData
        ui.ignored.list:destroyChildren()
    end)

    test('04-8 item menu: Add to/Remove from Loot List (context_*_loot_blackwhitelist), no "Manage Loot Containers"',
        function()
            local src = readSource('/modules/game_interface/gameinterface.lua')
            assert(not src:find('Manage Loot Containers', 1, true), 'old menu text')
            assert(not src:find(' loot list"', 1, true), 'old "loot list" text')
            contains(src, '"Add to Loot List"', 'gameinterface.lua')
            contains(src, '"Remove from Loot List"', 'gameinterface.lua')
        end)
end

-- ------------------------------------------------------------------ 04-12 Stash

local function testStashCategories()
    test('04-12 Stash market categories as client.en.qm market_category_*', function()
        local src = readSource('/modules/game_stash/game_stash.lua')
        contains(src, "[17] = 'Weapons: Axes'", 'category 17')
        assert(not src:find("'Weapons: Axe'", 1, true), 'old "Weapons: Axe"')
        for _, name in ipairs({ 'Weapons: Ammo', 'Weapons: Clubs', 'Weapons: Distance', 'Weapons: Swords',
            'Weapons: Wands', 'Weapons: Fist', 'Creature Products', 'Helmets and Hats', 'Premium Scrolls',
            'Tibia Coins', 'Quivers', 'Soul Cores' }) do
            contains(src, "'" .. name .. "'", 'game_stash.lua')
        end
    end)
end

-- ------------------------------------------------------------------ 04-16 amount window

local function testCountWindow(continue)
    local gi = modules.game_interface
    assert(gi and gi.getCountWindowStep and gi.getCountWindowDigit and gi.getCountWindowTexts and gi.openCountWindow,
        'game_interface amount window functions')

    test('04-16 steps: Left/Right 1, Shift x10, Ctrl x100, PageUp/PageDown 10', function()
        eq(gi.getCountWindowStep(KeyRight, KeyboardNoModifier), 1, 'Right')
        eq(gi.getCountWindowStep(KeyLeft, KeyboardNoModifier), -1, 'Left')
        eq(gi.getCountWindowStep(KeyRight, KeyboardShiftModifier), 10, 'Shift+Right')
        eq(gi.getCountWindowStep(KeyLeft, KeyboardCtrlModifier), -100, 'Ctrl+Left')
        eq(gi.getCountWindowStep(KeyRight, KeyboardCtrlShiftModifier), 1000, 'Ctrl+Shift+Right')
        eq(gi.getCountWindowStep(KeyPageUp, KeyboardNoModifier), 10, 'PageUp')
        eq(gi.getCountWindowStep(KeyPageDown, KeyboardShiftModifier), -10, 'PageDown with Shift')
        eq(gi.getCountWindowStep(KeyUp, KeyboardNoModifier), nil, 'Up is not a step')
    end)

    test('04-16 digits: top row and keypad, only without modifiers', function()
        eq(gi.getCountWindowDigit(Key5, KeyboardNoModifier), 5, '5')
        eq(gi.getCountWindowDigit(Key0, KeyboardNoModifier), 0, '0')
        eq(gi.getCountWindowDigit(KeyNumpad7, KeyboardNoModifier), 7, 'keypad 7')
        eq(gi.getCountWindowDigit(Key5, KeyboardShiftModifier), nil, 'Shift+5')
        eq(gi.getCountWindowDigit(Key5, KeyboardCtrlModifier), nil, 'Ctrl+5')
        eq(gi.getCountWindowDigit(KeyA, KeyboardNoModifier), nil, 'A')
        eq(gi.COUNT_KEY_COLLECT_DELAY, 500, 'keyPressCollectTimer interval')
    end)

    test('04-16 captions and message by mode (selectamount_*)', function()
        local caption, message = gi.getCountWindowTexts('stow')
        eq(caption, 'Stow Items', 'stow caption')
        eq(message, 'Set or type the number of items you want to stow', 'stow message')
        caption, message = gi.getCountWindowTexts('retrieve')
        eq(caption, 'Retrieve Items', 'retrieve caption')
        eq(message, 'Set or type the number of items you want to retrieve', 'retrieve message')
        caption, message = gi.getCountWindowTexts()
        eq(caption, 'Move Items', 'default caption')
        eq(message, 'Set or type the number of items you want to move', 'default message')
        local src = readSource('/modules/game_interface/gameinterface.lua')
        local stash = src:match('function stashItem%(item%).-\nend')
        assert(stash and stash:find("mode = 'stow'", 1, true), 'Stow opens the window in stow mode')
    end)

    local accepted
    gi.openCountWindow({ mode = 'stow', itemId = 3031, count = 100, onAccept = function(value) accepted = value end })
    local window = gi.countWindow
    assert(window and not window:isDestroyed(), 'amount window not open')
    local keys = window:getChildById('spinBox')
    local bar = window:getChildById('countScrollBar')
    local message = window:getChildById('message')

    test('04-16 window: caption, width 245, message TibiaText (Dialog) that wraps', function()
        eq(window:getText(), 'Stow Items', 'caption')
        eq(window:getWidth(), 245, 'width')
        eq(message:getText(), 'Set or type the number of items you want to stow', 'message')
        eq(colorHex(message:getColor()), '#c0c0c0', 'message colour')
        eq(message:isTextWrap(), true, 'wraps')
        eq(bar:getValue(), 100, 'starts at the maximum')
    end)

    test('04-16 keys move the value with the official steps and stay in the range', function()
        keys.onKeyPress(keys, KeyLeft, KeyboardShiftModifier)
        eq(bar:getValue(), 90, 'Shift+Left')
        keys.onKeyPress(keys, KeyPageDown, KeyboardNoModifier)
        eq(bar:getValue(), 80, 'PageDown')
        keys.onKeyPress(keys, KeyLeft, KeyboardNoModifier)
        eq(bar:getValue(), 79, 'Left')
        keys.onKeyPress(keys, KeyRight, KeyboardCtrlModifier)
        eq(bar:getValue(), 100, 'Ctrl+Right stops at the maximum')
        keys.onKeyPress(keys, KeyLeft, KeyboardCtrlModifier)
        eq(bar:getValue(), 1, 'Ctrl+Left stops at the minimum')
    end)

    test('04-16 digits typed together make one number', function()
        keys.onKeyPress(keys, Key5, KeyboardNoModifier)
        eq(bar:getValue(), 5, 'first digit')
        keys.onKeyPress(keys, Key7, KeyboardNoModifier)
        eq(bar:getValue(), 57, 'second digit')
    end)

    -- after the 500 ms of the official timer a new digit starts a new number
    scheduleEvent(function()
        test('04-16 a digit 500 ms later starts a new number; above the maximum it is clamped', function()
            assert(gi.countWindow == window and not window:isDestroyed(), 'window closed meanwhile')
            keys.onKeyPress(keys, Key3, KeyboardNoModifier)
            eq(bar:getValue(), 3, 'new number')
            keys.onKeyPress(keys, Key9, KeyboardNoModifier)
            keys.onKeyPress(keys, Key9, KeyboardNoModifier)
            eq(bar:getValue(), 100, '399 clamped to the maximum')
            window.onEnter(window)
            eq(accepted, 100, 'Enter accepts the value')
            eq(gi.countWindow, nil, 'window closed')
        end)
        if gi.countWindow then
            gi.closeCountWindow()
        end

        test('04-16 without a mode the window is "Move Items"', function()
            gi.openCountWindow({ itemId = 3031, count = 10, onAccept = function() end })
            local moveWindow = gi.countWindow
            local ok, err = pcall(function()
                eq(moveWindow:getText(), 'Move Items', 'caption')
                eq(moveWindow:getChildById('message'):getText(), 'Set or type the number of items you want to move',
                    'message')
            end)
            gi.closeCountWindow()
            assert(ok, err)
        end)
        continue()
    end, 700)
end

-- ------------------------------------------------------------------ 04-19 Store inbox button

local function testStoreInbox()
    local inv = modules.game_inventory
    assert(inv and inv.inventoryController and inv.inventoryController.ui, 'game_inventory not loaded')
    local button = inv.inventoryController.ui.onPanel.purseButton

    test('04-19 Store inbox button: rcc images, 34x12, "Open the Store inbox"', function()
        eqText(button:getTooltip(), QM.storeInbox, 'tooltip')
        eq(button:getWidth(), 34, 'width')
        eq(button:getHeight(), 12, 'height')
        assert(g_resources.fileExists('/images/inventory/button-store-inbox-up.png'), 'up image missing')
        assert(g_resources.fileExists('/images/inventory/button-store-inbox-down.png'), 'down image missing')
        contains(button:getImageSource(), 'button-store-inbox-up', 'idle image')
        button:setOn(true)
        local down = button:getImageSource()
        button:setOn(false)
        contains(down, 'button-store-inbox-down', 'on image')
        contains(button:getImageSource(), 'button-store-inbox-up', 'image back')
    end)
end

-- ------------------------------------------------------------------ 11-8 combat controls

local function testCombatControls()
    local inv = modules.game_inventory
    assert(inv and inv.applyExpertModeAvailability, 'game_inventory.applyExpertModeAvailability missing')
    local onPanel = inv.inventoryController.ui.onPanel
    local offPanel = inv.inventoryController.ui.offPanel

    test('11-8 tooltips of the posture, Expert and PvP mode buttons (combatpanel_*)', function()
        for _, panel in ipairs({ onPanel, offPanel }) do
            eqText(panel.standPosture:getTooltip(), QM.stand, 'stand')
            eqText(panel.followPosture:getTooltip(), QM.chase, 'chase')
            eqText(panel.expert:getTooltip(), QM.expert, 'expert')
        end
        eqText(onPanel.whiteDoveBox:getTooltip(), QM.dove, 'dove')
        eqText(onPanel.whiteHandBox:getTooltip(), QM.whiteHand, 'white hand')
        eqText(onPanel.yellowHandBox:getTooltip(), QM.yellowHand, 'yellow hand')
        eqText(onPanel.redFistBox:getTooltip(), QM.redFist, 'red fist')
    end)

    test('11-8 secure mode tooltip: on while secure, off while PvP is allowed (tooltipTextChecked)', function()
        local wasSafe = g_game.isSafeFight()
        withStubs(g_game, { setSafeFight = function() end, cancelAttack = function() end }, function()
            inv.onSetSafeFight(onPanel.pvp, true)
            eqText(onPanel.pvp:getTooltip(), QM.secureOff, 'PvP allowed')
            eqText(offPanel.pvp:getTooltip(), QM.secureOff, 'small panel, PvP allowed')
            inv.onSetSafeFight(onPanel.pvp, false)
            eqText(onPanel.pvp:getTooltip(), QM.secureOn, 'secure')
            inv.onSetSafeFight(onPanel.pvp, not wasSafe)
        end)
    end)

    test('11-8 outside Open PvP the Expert button stays, disabled with button-expert-disabled, unchecked, sending nothing',
        function()
            local sent = 0
            withStubs(g_game, { setPVPMode = function() sent = sent + 1 end }, function()
                inv.applyExpertModeAvailability(true)
                onPanel.expert:setChecked(true)
                sent = 0
                inv.applyExpertModeAvailability(false)
                for _, panel in ipairs({ onPanel, offPanel }) do
                    eq(panel.expert:isExplicitlyVisible(), true, panel:getId() .. ' expert visible')
                    eq(panel.expert:isEnabled(), false, panel:getId() .. ' expert disabled')
                    eq(panel.expert:isChecked(), false, panel:getId() .. ' expert unchecked')
                    contains(panel.expert:getImageSource(), '-disabled', panel:getId() .. ' expert image')
                end
                eq(onPanel.whiteDoveBox:isVisible(), false, 'hands hidden')
                eq(sent, 0, 'requests sent')
                inv.applyExpertModeAvailability(true)
                eq(onPanel.expert:isEnabled(), true, 'enabled again')
                assert(not onPanel.expert:getImageSource():find('-disabled', 1, true), 'enabled image')
            end)
            inv.applyExpertModeAvailability(g_game.getExpertPvpMode())
        end)
end

-- ------------------------------------------------------------------ 14-18 sidebar arrows

local function testSidebarArrows()
    local gi = modules.game_interface
    assert(gi and gi.gameRootPanel and gi.setSidebarArrowEnabled, 'game_interface sidebar arrows')
    local root = gi.gameRootPanel
    local arrows = {
        { id = 'leftIncreaseSidePanels', image = 'button-sidebar-left-add', tip = QM.sidebarAdd, notTip = QM.sidebarAddNot },
        { id = 'leftDecreaseSidePanels', image = 'button-sidebar-left-remove', tip = QM.sidebarRemove,
            notTip = QM.sidebarRemoveNot },
        { id = 'rightIncreaseSidePanels', image = 'button-sidebar-right-add', tip = QM.sidebarAdd,
            notTip = QM.sidebarAddNot },
        { id = 'rightDecreaseSidePanels', image = 'button-sidebar-right-remove', tip = QM.sidebarRemove,
            notTip = QM.sidebarRemoveNot }
    }

    test('14-18 the twelve rcc images of the sidebar arrows are installed', function()
        for _, arrow in ipairs(arrows) do
            for _, state in ipairs({ 'up', 'down', 'disabled' }) do
                local path = '/images/sidebar/' .. arrow.image .. '-' .. state .. '.png'
                assert(g_resources.fileExists(path), path .. ' missing')
            end
        end
    end)

    for _, arrow in ipairs(arrows) do
        test('14-18 ' .. arrow.id .. ': 9x27, official image and tooltips, enabled and disabled', function()
            local button = root:getChildById(arrow.id)
            local tip = root:getChildById(arrow.id .. 'DisabledTip')
            assert(button and tip, 'button or tooltip widget missing')
            local ok, err = pcall(function()
                eq(button:getWidth(), 9, 'width')
                eq(button:getHeight(), 27, 'height')
                eqText(button:getTooltip(), arrow.tip, 'tooltip')
                eqText(tip:getTooltip(), arrow.notTip, 'not possible tooltip')
                gi.setSidebarArrowEnabled(button, true)
                contains(button:getImageSource(), arrow.image .. '-up', 'enabled image')
                eq(tip:isExplicitlyVisible(), false, 'not possible tooltip while enabled')
                gi.setSidebarArrowEnabled(button, false)
                contains(button:getImageSource(), arrow.image .. '-disabled', 'disabled image')
                eq(tip:isExplicitlyVisible(), button:isExplicitlyVisible(), 'not possible tooltip while disabled')
            end)
            gi.updateSidePanelButtons()
            assert(ok, err)
        end)
    end
end

-- ------------------------------------------------------------------ 15-4/15-18 design system

local function hexColors(text)
    local found = {}
    for hex in text:gmatch('#%x%x%x%x%x%x') do
        found[#found + 1] = hex:lower()
    end
    return found
end

local function testDesignSystem()
    test('15-4 no loose hex colour in the migrated files', function()
        for _, path in ipairs({
            '/modules/game_inventory/inventory.otui', '/modules/game_containers/container.otui',
            '/modules/game_stash/game_stash.otui', '/modules/game_stash/game_stash.lua',
            '/modules/game_depotsearch/depotsearch.otui', '/modules/game_depotsearch/depotsearch.lua',
            '/modules/game_quickloot/quickloot.otui', '/modules/game_quickloot/quickloot.lua',
            '/modules/game_interface/styles/countwindow.otui' }) do
            local found = hexColors(readSource(path))
            eq(#found, 0, path .. ' hex colours (' .. table.concat(found, ' ') .. ')')
        end
        -- the action bar borders of the game interface have no official token
        for _, hex in ipairs(hexColors(readSource('/modules/game_interface/gameinterface.otui'))) do
            assert(hex == '#292929' or hex == '#747474', 'gameinterface.otui: ' .. hex)
        end
    end)

    test('15-4 no old Label in the migrated screens', function()
        for _, path in ipairs({ '/modules/game_inventory/inventory.otui', '/modules/game_containers/container.otui',
            '/modules/game_interface/styles/countwindow.otui', '/modules/game_interface/gameinterface.otui' }) do
            local src = readSource(path)
            for line in src:gmatch('[^\n]+') do
                assert(not line:match('^%s*Label%s*$') and not line:match('^%s*UILabel%s*$'), path .. ': ' .. line)
            end
        end
    end)

    test('15-18 inventory: Soul and Cap in InventoryOverlay (#bfbfbf), Stop and PvP in the button text colour',
        function()
            local onPanel = modules.game_inventory.inventoryController.ui.onPanel
            local labels = 0
            for _, panel in ipairs({ onPanel.soulPanel, onPanel.capacityPanel }) do
                for _, child in ipairs(panel:getChildren()) do
                    if child:getText() ~= '' then
                        labels = labels + 1
                        eq(colorHex(child:getColor()), '#bfbfbf', 'Soul/Cap text')
                    end
                end
            end
            assert(labels >= 4, 'Soul/Cap texts found: ' .. labels)
            eq(colorHex(onPanel.stop:getColor()), '#c0c0c0', 'Stop (cipsoftFont-wide is white: Dialog colour)')
            eq(colorHex(onPanel.pvp.label:getColor()), '#ffffff', 'PvP')
        end)

    test('inventory tooltips: minimise, maximise, stop, soul points and capacity', function()
        local window = g_ui.loadUI('/game_inventory/inventory', rootWidget)
        local on, off = window:getChildById('onPanel'), window:getChildById('offPanel')
        eq(on.changeSize:getTooltip(), 'Minimise inventory')
        eq(off.changeSize:getTooltip(), 'Maximise inventory')
        eq(on.stop:getTooltip(), 'Stop current action (Esc)')
        eq(off.stop:getTooltip(), 'Stop current action (Esc)')
        -- the button does what Esc does: fighting, following and walking stop
        local cancel, calls = g_game.cancelAttackAndFollow, 0
        g_game.cancelAttackAndFollow = function() calls = calls + 1 end
        local ok, err = pcall(function() on.stop:onClick() off.stop:onClick() end)
        g_game.cancelAttackAndFollow = cancel
        assert(ok, err)
        eq(calls, 2, 'stop buttons')
        eq(on.capacityPanel:getTooltip(), 'Capacity: The amount of weight you are able to carry.')
        assert(on.soulPanel:getTooltip():find('^Soul Points: Needed to cast spells'), on.soulPanel:getTooltip())
        -- the shrunk panel has no text for them (inventoryMinimizedComponent of inventory.qml)
        assert(not off.soulAndCapacity:getTooltip())
        -- the labels inside the box do not take the hover from it
        for _, box in ipairs({ on.soulPanel, on.capacityPanel }) do
            for _, label in ipairs(box:getChildren()) do assert(label:isPhantom(), 'label takes the hover') end
        end
        window:destroy()
    end)

    test('15-18 containers: page label and nested confirmation text are TibiaText (Dialog)', function()
        withWidget('NestedConfirmWindow', function(window)
            local message = window:getChildById('message')
            eq(colorHex(message:getColor()), '#c0c0c0', 'message colour')
            eq(message:getFont(), 'Verdana Bold-11px', 'message font')
        end)
    end)

    test('15-18 Stash: tooltip text $tooltip-text, the higher value in PositiveTooltip', function()
        if not g_ui.getStyle('StashToolTipText') then
            g_modules.ensureModuleLoaded('game_stash')
        end
        withWidget('StashToolTipText', function(label)
            eq(colorHex(label:getColor()), '#3f3f3f', 'normal')
            label:setOn(true)
            eq(colorHex(label:getColor()), '#3c9921', 'PositiveTooltip')
        end)
        withWidget('StashToolTip', function(tip)
            eq(colorHex(tip:getBackgroundColor()), '#c0c0c0', 'tooltip background')
        end)
    end)

    test('15-18 Search Locker: category row tokens and the 1H/2H button text', function()
        g_modules.ensureModuleLoaded('game_depotsearch')
        withWidget('DepotSearchCategory', function(row)
            eq(row:getStyleName(), 'DepotSearchCategory', 'style')
            assert(readSource('/modules/game_depotsearch/depotsearch.otui'):find('DepotSearchCategory < TibiaListRow', 1, true),
                'DepotSearchCategory inherits TibiaListRow')
            eq(colorHex(row:getColor()), '#c0c0c0', 'text')
            row:setChecked(true)
            eq(colorHex(row:getBackgroundColor()), '#585858', 'chosen background')
            eq(colorHex(row:getColor()), '#f4f4f4', 'chosen text')
        end)
        withWidget('DepotSearchToggle', function(button)
            eq(colorHex(button:getColor()), '#ffffff', 'enabled text')
            button:setEnabled(false)
            eq(colorHex(button:getColor()), '#959595', 'disabled text')
        end)
        withWidget('DepotSearchRow', function(row)
            row:setOn(true)
            eq(colorHex(row:getBackgroundColor()), '#585858', 'chosen result row')
            eq(colorHex(row.name:getColor()), '#c0c0c0', 'name with stock')
            row.name:setEnabled(false)
            eq(colorHex(row.name:getColor()), '#707070', 'name without stock')
        end)
        local style = g_ui.getStyle('DepotSearchActiveBorder')
        assert(style and colorHex(style['border-color']) == '#ffffff', 'active border colour')
    end)

    test('15-18 game window scale label is TibiaText (Dialog)', function()
        withWidget('MapScalePopup', function(popup)
            local label = popup:getChildById('scale')
            eq(colorHex(label:getColor()), '#c0c0c0', 'colour')
            eq(label:getFont(), 'Verdana Bold-11px', 'font')
        end)
    end)
end

-- $alternate is applied one frame after the rows are added
local function testAlternateRows(continue)
    g_modules.ensureModuleLoaded('game_depotsearch')
    local parent = g_ui.createWidget('UIWidget', g_ui.getRootWidget())
    parent:setLayout(UIVerticalLayout.create(parent))
    local first = g_ui.createWidget('DepotSearchCategory', parent)
    local second = g_ui.createWidget('DepotSearchCategory', parent)
    scheduleEvent(function()
        test('15-18 Search Locker categories alternate #484848 / #414141 by position', function()
            eq(colorHex(first:getBackgroundColor()), '#484848', 'first')
            eq(colorHex(second:getBackgroundColor()), '#414141', 'second')
        end)
        parent:destroy()
        continue()
    end, 200)
end

local function run(finish)
    g_game.setClientVersion(g_game.getFixedClientVersion())
    g_game.setProtocolVersion(1540)
    modules.client_locales.setLocale('en')

    local suites = {
        { 'manage containers', testManageContainers },
        { 'stash categories', testStashCategories },
        { 'store inbox', testStoreInbox },
        { 'combat controls', testCombatControls },
        { 'sidebar arrows', testSidebarArrows },
        { 'design system', testDesignSystem }
    }
    for _, suite in ipairs(suites) do
        local ok, err = pcall(suite[2])
        if not ok then
            report('setup ' .. suite[1], false, err)
        end
    end

    -- the asynchronous ones, one after the other
    local function afterCount()
        local ok, err = pcall(testAlternateRows, finish)
        if not ok then
            report('setup alternate rows', false, err)
            finish()
        end
    end
    local ok, err = pcall(testCountWindow, afterCount)
    if not ok then
        report('setup amount window', false, err)
        afterCount()
    end
end

function init()
    scheduleEvent(function()
        local ok, err = pcall(run, function()
            g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
            scheduleEvent(function() g_app.exit() end, 300)
        end)
        if not ok then
            failed = failed + 1
            g_logger.info('LUATEST FAIL setup ' .. tostring(err))
            g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
            scheduleEvent(function() g_app.exit() end, 300)
        end
    end, 3000)
end

-- Phase 2, group G3 (docs/projeto/auditoria-2026-12-17): offline tests of the game interface fixes.
--   05-3  'Talk' and Alt+click on an NPC send GREET (g_game.npcGreet), not "hi" in the chat
--   04-6  'Loot' (0x8F variant 0) for an item inside a corpse and for a corpse on the ground, before 'Loot corpse'
--   14-6  'Customise Podium' on a podium (0x86)
--   14-7  'Collect all' on the Reward Chest (0xFF)
--   04-5  Quick Loot: Quivers (25) and Weapons: Fist (27), alphabetical, alternating row colors
--   04-17 inventory 'Capacity exceeded' warning: two texts, click to advance and close, once every 2 minutes
--   04-18 inventory slots use the managed container marker of the container slots
--   02-8  'Scale Using Only Integral Multiples': the game window height becomes a whole multiple of 352
--   11-33 hotkeys Combat: Toggle Secure Mode and PvP Mode: Set to Dove/White Hand/Yellow Hand/Red Fist
--   powershell -File tools\run_lua_tests.ps1 -Suite fase2_interface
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

local function countPlain(text, pattern)
    local count, pos = 0, 1
    while true do
        local s, e = text:find(pattern, pos, true)
        if not s then
            return count
        end
        count = count + 1
        pos = e + 1
    end
end

-- a menu that records its options in order
local function fakeMenu()
    local menu = { options = {} }
    function menu:addOption(text, callback)
        table.insert(self.options, { text = text, callback = callback })
    end
    function menu:find(text)
        for i, option in ipairs(self.options) do
            if option.text == text then
                return option, i
            end
        end
    end
    return menu
end

-- a thing with only the methods the menu code calls
local function fakeItem(fields)
    local item = {}
    local values = {
        id = fields.id or 3031,
        position = fields.position or { x = 100, y = 100, z = 7 },
        lyingCorpse = fields.lyingCorpse or false,
        parent = fields.parent
    }
    function item:getId() return values.id end
    function item:getPosition() return values.position end
    function item:isLyingCorpse() return values.lyingCorpse end
    function item:getParentContainer() return values.parent end
    if fields.podium ~= nil then
        function item:isPodium() return fields.podium end
    end
    return item
end

local function fakeContainerOf(containerItem)
    return { getContainerItem = function() return containerItem end }
end

local INSIDE = { x = 0xffff, y = 0x40, z = 0 }

-- ------------------------------------------------------------------ 05-3 NPC greet

local function testNpcGreet()
    local gi = modules.game_interface
    assert(gi and gi.greetNpc, 'game_interface.greetNpc missing')

    test('05-3 greetNpc sends GREET with the NPC and nothing in the chat', function()
        local greeted, talked = {}, {}
        local npc = { name = 'npc' }
        withStubs(g_game, {
            npcGreet = function(creature) greeted[#greeted + 1] = creature end,
            talk = function(text) talked[#talked + 1] = text end
        }, function()
            gi.greetNpc(npc)
        end)
        eq(#greeted, 1, 'GREET requests')
        eq(greeted[1], npc, 'creature')
        eq(#talked, 0, 'chat messages')
    end)

    test('05-3 the 8 places of Talk and Alt+click call greetNpc, no "hi" left', function()
        local source = readSource('/modules/game_interface/gameinterface.lua')
        eq(countPlain(source, 'greetNpc(creatureThing)'), 8, 'greetNpc calls')
        eq(countPlain(source, 'g_game.talk("hi")'), 0, 'talk("hi") calls')
    end)
end

-- ------------------------------------------------------------------ 04-6, 14-6, 14-7 item options

local function testItemOptions()
    local gi = modules.game_interface
    assert(gi and gi.addItemRequestOptions, 'game_interface.addItemRequestOptions missing')

    local function capture(item, extraStubs)
        local menu = fakeMenu()
        local sent = {}
        local stubs = {
            sendQuickLoot = function(variant, thing) sent[#sent + 1] = { variant = variant, thing = thing } end
        }
        for k, v in pairs(extraStubs or {}) do
            stubs[k] = v
        end
        withStubs(g_game, stubs, function()
            gi.addItemRequestOptions(menu, item)
            for _, option in ipairs(menu.options) do
                if option.text == tr('Loot') or option.text == tr('Loot corpse') then
                    option.callback()
                end
            end
        end)
        return menu, sent
    end

    test('04-6 item inside a corpse: Loot sends 0x8F variant 0 with the item', function()
        local corpse = fakeItem({ lyingCorpse = true })
        local item = fakeItem({ position = INSIDE, parent = fakeContainerOf(corpse) })
        local menu, sent = capture(item)
        assert(menu:find(tr('Loot')), 'no Loot option')
        assert(not menu:find(tr('Loot corpse')), 'Loot corpse shown for an item')
        eq(#sent, 1, 'requests')
        eq(sent[1].variant, 0, 'variant')
        eq(sent[1].thing, item, 'item')
    end)

    test('04-6 corpse on the ground: Loot (variant 0) comes before Loot corpse (variant 1)', function()
        local corpse = fakeItem({ lyingCorpse = true })
        local menu, sent = capture(corpse)
        local _, lootIndex = menu:find(tr('Loot'))
        local _, allIndex = menu:find(tr('Loot corpse'))
        assert(lootIndex and allIndex, 'missing options')
        assert(lootIndex < allIndex, 'Loot must come first')
        eq(sent[1].variant, 0, 'Loot variant')
        eq(sent[2].variant, 1, 'Loot corpse variant')
    end)

    test('04-6 item inside a backpack: no loot option', function()
        local backpack = fakeItem({ id = 2854 })
        local menu, sent = capture(fakeItem({ position = INSIDE, parent = fakeContainerOf(backpack) }))
        eq(#menu.options, 0, 'options')
        eq(#sent, 0, 'requests')
    end)

    test('14-6 podium: Customise Podium calls configureShowOffSocket with the item', function()
        local podium = fakeItem({ podium = true, id = 35973 })
        local configured
        local menu = capture(podium, { configureShowOffSocket = function(thing) configured = thing end })
        local option = menu:find(tr('Customise Podium'))
        assert(option, 'no Customise Podium option')
        withStubs(g_game, { configureShowOffSocket = function(thing) configured = thing end }, option.callback)
        eq(configured, podium, 'item')
        local plain = capture(fakeItem({ podium = false }), { configureShowOffSocket = function() end })
        assert(not plain:find(tr('Customise Podium')), 'shown for an item that is not a podium')
        -- Podium of Vigour: phase 3 reads the 0xC2 answer (game_creaturepodium), so the option is there too
        local vigour = capture(fakeItem({ podium = true, id = 38707 }), { configureShowOffSocket = function() end })
        assert(vigour:find(tr('Customise Podium')), 'missing on the Podium of Vigour (0xC2 is read since phase 3)')
    end)

    test('14-7 Reward Chest 19250: Collect all calls rewardChestCollect', function()
        local chest = fakeItem({ id = 19250 })
        local collected
        local stubs = { rewardChestCollect = function(thing) collected = thing end }
        local menu = capture(chest, stubs)
        local option = menu:find(tr('Collect all'))
        assert(option, 'no Collect all option')
        withStubs(g_game, stubs, option.callback)
        eq(collected, chest, 'item')
        local other = capture(fakeItem({ id = 19251 }), stubs)
        assert(not other:find(tr('Collect all')), 'shown for another item')
    end)
end

-- ------------------------------------------------------------------ 04-5 Quick Loot categories, 04-18 marker

local function testQuickLootCategories()
    local ql = modules.game_quickloot
    assert(ql and ql.QuickLoot and ql.quickLootController and ql.quickLootController.ui, 'game_quickloot not loaded')
    ql.QuickLoot.start(false, {})
    local rows = ql.quickLootController.ui.containers.list:getChildren()

    local function rowIndex(id)
        for i, row in ipairs(rows) do
            if row:getId() == tostring(id) then
                return i
            end
        end
    end

    test('04-5 Quivers (25) between Potions and Rings', function()
        local quivers = rowIndex(25)
        assert(quivers, 'no Quivers row')
        eq(rows[quivers].label:getText(), 'Quivers', 'name')
        eq(rowIndex(10), quivers - 1, 'Potions before')
        eq(rowIndex(11), quivers + 1, 'Rings after')
    end)

    test('04-5 Weapons: Fist (27) between Distance and Swords', function()
        local fist = rowIndex(27)
        assert(fist, 'no Weapons: Fist row')
        eq(rows[fist].label:getText(), 'Weapons:\nFist', 'name')
        eq(rowIndex(19), fist - 1, 'Distance before')
        eq(rowIndex(20), fist + 1, 'Swords after')
    end)

    test('04-5 26 categories and the row colors alternate', function()
        eq(#rows, 26, 'rows')
        for i = 2, #rows do
            assert(colorHex(rows[i]:getBackgroundColor()) ~= colorHex(rows[i - 1]:getBackgroundColor()),
                'rows ' .. (i - 1) .. ' and ' .. i .. ' have the same color')
        end
    end)
end

local function testSlotMarker()
    local containers = modules.game_containers
    assert(containers and containers.updateSlotMarker, 'game_containers.updateSlotMarker is not public')

    local flags = bit.bor(bit.lshift(1, 25), bit.lshift(1, 27))
    local item = {
        getDecoKitItemId = function() return 0 end,
        isContainer = function() return true end,
        getLootContainerFlags = function() return flags end,
        getObtainContainerFlags = function() return 0 end,
        isStackable = function() return false end,
        getCount = function() return 1 end
    }

    test('04-18 marker of a loot container with Quivers and Weapons: Fist, removed when the slot empties', function()
        local slot = g_ui.createWidget('UIItem', g_ui.getRootWidget())
        local ok, err = pcall(function()
            containers.updateSlotMarker(slot, item)
            local marker = slot:getChildById('slotMarker')
            assert(marker, 'no marker')
            local tooltip = marker:getTooltip() or ''
            assert(tooltip:find('Quivers', 1, true), 'Quivers missing in: ' .. tooltip)
            assert(tooltip:find('Weapons: Fist', 1, true), 'Weapons: Fist missing in: ' .. tooltip)
            containers.updateSlotMarker(slot, nil)
            assert(not slot:getChildById('slotMarker'), 'marker kept on an empty slot')
        end)
        slot:destroy()
        assert(ok, err)
    end)

    test('04-18 the inventory slots call updateSlotMarker after setItem', function()
        local source = readSource('/modules/game_inventory/inventory.lua')
        assert(source:find('modules.game_containers.updateSlotMarker(slotPanel.item, item)', 1, true),
            'inventory does not update the marker')
    end)
end

-- ------------------------------------------------------------------ 04-17 capacity warning

local function testCapacityWarning()
    local inv = modules.game_inventory
    assert(inv and inv.showCapacityWarning and inv.checkCapacityWarning, 'game_inventory capacity warning missing')
    inv.resetCapacityWarning()

    local function clickWarning()
        local widget = inv.getCapacityWarning()
        assert(widget, 'no warning')
        widget:onClick({ x = 0, y = 0 })
    end

    local ok, err = pcall(function()
        test('04-17 free capacity above 0 shows nothing', function()
            eq(inv.checkCapacityWarning(100), false, 'shown')
            eq(inv.getCapacityWarning(), nil, 'widget')
        end)
        test('04-17 free capacity 0: first text in MessageCritical red', function()
            eq(inv.checkCapacityWarning(0), true, 'shown')
            local widget = inv.getCapacityWarning()
            assert(widget and widget:isVisible(), 'not visible')
            eq(widget:getText(), tr(inv.CAPACITY_WARNING_TEXT1), 'text')
            eq(colorHex(widget:getColor()), '#d33c3c', 'color')
            assert(widget:getWidth() <= 176, 'wider than the sidebar: ' .. widget:getWidth())
        end)
        test('04-17 first click shows the second text, second click closes', function()
            clickWarning()
            eq(inv.getCapacityWarning():getText(), tr(inv.CAPACITY_WARNING_TEXT2), 'text')
            clickWarning()
            eq(inv.getCapacityWarning(), nil, 'widget after the second click')
        end)
        test('04-17 at most once every two minutes', function()
            eq(inv.showCapacityWarning(), false, 'shown again')
            inv.onCapacityTextMessage(MessageModes and MessageModes.Failure or 0,
                'This object is too heavy for you to carry.')
            eq(inv.getCapacityWarning(), nil, 'shown by the message')
        end)
        test('04-17 a new session resets the timer; the "too heavy" message shows it', function()
            inv.resetCapacityWarning()
            inv.onCapacityTextMessage(0, 'Attention! The loot you are trying to pick up is too heavy for you to carry.')
            assert(inv.getCapacityWarning(), 'not shown by the message')
            inv.resetCapacityWarning()
            eq(inv.getCapacityWarning(), nil, 'kept after the reset')
        end)
    end)
    inv.resetCapacityWarning()
    assert(ok, err)
end

-- ------------------------------------------------------------------ 02-8 integral map scale

local function testIntegralScale()
    local gi = modules.game_interface
    assert(gi and gi.getIntegralMapHeight, 'game_interface.getIntegralMapHeight missing')

    test('02-8 height: largest whole multiple of 352 that fits, at least 176', function()
        eq(gi.getIntegralMapHeight(1000, 800), 704, '1000x800')
        eq(gi.getIntegralMapHeight(480, 800), 352, 'width limits (480 wide)')
        eq(gi.getIntegralMapHeight(300, 300), 176, 'under one multiple')
        eq(gi.getIntegralMapHeight(2000, 1100), 1056, '2000x1100')
    end)

    test('02-8 updateStretchShrink: drawn map (panel minus 2 px border) is a whole multiple, given back after', function()
        -- the game window is what the root (1000 px) leaves after the splitter margin
        local root, margin = 1000, 200
        local splitter = {
            getMarginBottom = function() return margin end,
            setMarginBottom = function(_, value) margin = value end
        }
        local panel = {
            getHeight = function() return root - margin end,
            getWidth = function() return 1000 end,
            getPaddingRect = function() return { x = 0, y = 0, width = 1000, height = root - margin } end,
            getVisibleDimension = function() return { width = 15, height = 11 } end
        }
        local enabled = false
        local getOption = function(key)
            if key == 'scaleOnlyIntegralMultiples' then
                return enabled
            end
            return false
        end
        withStubs(modules.client_options, { getOption = getOption }, function()
            withStubs(gi, { gameMapPanel = panel, bottomSplitter = splitter }, function()
                gi.integralExtraMargin = 0
                gi.updateStretchShrink()
                eq(margin, 200, 'margin with the option off')
                enabled = true
                gi.updateStretchShrink()
                eq(panel.getHeight(), 706, 'panel: 704 drawn + 2 border')
                root = 900; gi.updateStretchShrink()
                eq(panel.getHeight(), 354, 'shrunk: 352 drawn + 2')
                root = 1000; gi.updateStretchShrink()
                eq(panel.getHeight(), 706, 'grown back: 704 drawn again')
                gi.updateStretchShrink()
                eq(panel.getHeight(), 706, 'stable on a second call')
                enabled = false
                gi.updateStretchShrink()
                eq(margin, 200, 'option off gives the margin back')
                eq(gi.integralExtraMargin, 0, 'nothing kept')
            end)
        end)
    end)
end

-- ------------------------------------------------------------------ 11-33 combat hotkeys

local function testCombatHotkeys()
    local inv = modules.game_inventory
    assert(inv and inv.toggleSecureMode and inv.setPvpModeHotkey, 'game_inventory hotkeys missing')

    test('11-33 the five hotkeys are registered with the official names', function()
        for _, name in ipairs({ 'Combat_Toggle Secure Mode', 'PvP Mode_Set to Dove', 'PvP Mode_Set to White Hand',
            'PvP Mode_Set to Yellow Hand', 'PvP Mode_Set to Red Fist' }) do
            assert(Keybind.defaultKeybinds[name], 'missing ' .. name)
        end
    end)

    test('11-33 offline nothing is sent', function()
        local sent = 0
        withStubs(g_game, {
            setSafeFight = function() sent = sent + 1 end,
            setPVPMode = function() sent = sent + 1 end
        }, function()
            eq(inv.toggleSecureMode(), false, 'secure mode')
            eq(inv.setPvpModeHotkey(PVPRedFist), false, 'pvp mode')
        end)
        eq(sent, 0, 'requests')
    end)

    test('11-33 Toggle Secure Mode presses the PvP button (0xA0 secure flag), twice goes back', function()
        -- onSetSafeFight runs for both panels' buttons, so one press may send more than once: compare the last value
        local last
        local first, second
        withStubs(g_game, {
            isOnline = function() return true end,
            setSafeFight = function(value) last = value end,
            cancelAttack = function() end
        }, function()
            eq(inv.toggleSecureMode(), true, 'first')
            first = last
            last = nil
            eq(inv.toggleSecureMode(), true, 'second')
            second = last
        end)
        assert(first ~= nil and second ~= nil, 'no request sent')
        assert(first ~= second, 'the second press must undo the first')
    end)

    test('11-33 PvP mode hotkeys: only with Expert Mode in the world; Red Fist and back to Dove', function()
        local modes = {}
        local stubs = {
            isOnline = function() return true end,
            getExpertPvpMode = function() return false end,
            setPVPMode = function(mode) modes[#modes + 1] = mode end
        }
        withStubs(g_game, stubs, function()
            eq(inv.setPvpModeHotkey(PVPRedFist), false, 'without Expert Mode')
        end)
        eq(#modes, 0, 'requests without Expert Mode')
        stubs.getExpertPvpMode = function() return true end
        local expert = inv.inventoryController.ui.onPanel.expert
        local wasChecked = expert:isChecked()
        withStubs(g_game, stubs, function()
            eq(inv.setPvpModeHotkey(PVPRedFist), true, 'red fist')
            eq(expert:isChecked(), true, 'Expert Mode turned on')
            eq(inv.setPvpModeHotkey(PVPWhiteDove), true, 'dove')
            expert:setChecked(wasChecked)
        end)
        eq(modes[1], PVPRedFist, 'first request')
        eq(modes[2], PVPWhiteDove, 'second request')
    end)
end

local function run(finish)
    g_game.setClientVersion(g_game.getFixedClientVersion())
    g_game.setProtocolVersion(1540)
    modules.client_locales.setLocale('en')

    local suites = {
        { 'npc greet', testNpcGreet },
        { 'item options', testItemOptions },
        { 'quick loot categories', testQuickLootCategories },
        { 'slot marker', testSlotMarker },
        { 'capacity warning', testCapacityWarning },
        { 'integral scale', testIntegralScale },
        { 'combat hotkeys', testCombatHotkeys }
    }
    for _, suite in ipairs(suites) do
        local ok, err = pcall(suite[2])
        if not ok then
            report('setup ' .. suite[1], false, err)
        end
    end
    finish()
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

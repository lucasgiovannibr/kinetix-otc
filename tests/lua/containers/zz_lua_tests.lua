-- Container windows offline tests: 0x6E goes through the C++ reader with the container byte of the item read as
-- the official bit mask, the store inbox categories and the last two flags; the packets sent by the container
-- window (0x75, 0xCC, 0x78) are checked byte by byte against the official 15.40 layout; sizes of the window
-- follow ContainerWidget.qml.
--   powershell -File tools\run_lua_tests.ps1 -Suite containers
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

local function b8(v) return string.char(v % 256) end
local function b16(v) return b8(v) .. b8(math.floor(v / 256)) end
local function b32(v) return b16(v % 65536) .. b16(math.floor(v / 65536)) end
local function bstr(s) return b16(#s) .. s end

local BACKPACK = 2854
local GOLD = 3031
local LOOT_GOLD = 2 ^ 30
local LOOT_DEFAULT = 2 ^ 31

-- a container item: id, the bit mask and the u32 of each bit (1 loot, 2 counter, 8 obtain)
local function containerItem(bits, loot, counter, obtain)
    local out = b16(BACKPACK) .. b8(bits)
    if bits % 2 == 1 then out = out .. b32(loot or 0) end
    if math.floor(bits / 2) % 2 == 1 then out = out .. b32(counter or 0) end
    if math.floor(bits / 8) % 2 == 1 then out = out .. b32(obtain or 0) end
    return out
end

-- 0x6E: id, item, name, capacity, parent, depot search, unlocked, pages, size, first index, items,
-- store inbox category, categories, movable, held
local function openContainer(id, item, name, capacity, items, category, categories, pages, size)
    local out = b8(0x6E) .. b8(id) .. item .. bstr(name) .. b8(capacity) .. b8(0) .. b8(0) .. b8(1) ..
        b8(pages and 1 or 0) .. b16(size or #items) .. b16(0) .. b8(#items)
    for _, entry in ipairs(items) do
        out = out .. entry
    end
    out = out .. b8(category or 0) .. b8(#(categories or {}))
    for _, entry in ipairs(categories or {}) do
        out = out .. b8(entry[1]) .. bstr(entry[2])
    end
    return out .. b8(1) .. b8(1)
end

-- the same packet with the two last flags off
local function withoutFlags(packet) return packet:sub(1, -3) .. b8(0) .. b8(0) end

local function gold(count) return b16(GOLD) .. b8(count) end

local function run(finish)
    g_game.setClientVersion(g_game.getFixedClientVersion())
    g_game.setProtocolVersion(1540)
    g_modules.ensureModuleLoaded('game_interface')
    g_modules.ensureModuleLoaded('game_containers')
    if modules.game_interface and modules.game_interface.show then
        modules.game_interface.show()
    end
    assert(modules.game_containers, 'game_containers not loaded')

    test('things: the backpack is a container and gold is stackable', function()
        assert(g_things.getThingType(BACKPACK, ThingCategoryItem):isContainer(), 'backpack')
        assert(g_things.getThingType(GOLD, ThingCategoryItem):isStackable(), 'gold')
    end)

    local opened = {}
    local handlers = { onOpen = function(container) opened[container:getId()] = container end }
    connect(Container, handlers)

    test('C++ 0x6E: container bits 13 (loot, obtain, highlight), then 10 (counter, obtain) stay in step', function()
        -- the main backpack holds a loot container (gold and unassigned) and 50 gold
        local inner = containerItem(1, LOOT_GOLD + LOOT_DEFAULT)
        ProtocolGame.create():parseTestBuffer(
            openContainer(1, containerItem(13, LOOT_GOLD, nil, 2), 'backpack', 20, { inner, gold(50) }) ..
            openContainer(2, containerItem(10, nil, 77, 2 ^ 16), 'quiver', 8, {}) ..
            openContainer(3, b16(BACKPACK) .. b8(0), 'store inbox', 8, { gold(1) }, 3, { { 0, 'All' }, { 3, 'Animals' } },
                true, 1))
        local first, second, third = opened[1], opened[2], opened[3]
        assert(first and second and third, 'three containers opened')
        eq(first:getContainerItem():getLootContainerFlags(), LOOT_GOLD, 'loot flags')
        eq(first:getContainerItem():getObtainContainerFlags(), 2, 'obtain flags')
        eq(first:getItem(0):getLootContainerFlags(), LOOT_GOLD + LOOT_DEFAULT, 'inner loot flags')
        eq(first:getItem(1):getCount(), 50, 'gold after the inner container')
        eq(second:getContainerItem():getContainerContentCount(), 77, 'counter')
        eq(second:getContainerItem():getObtainContainerFlags(), 2 ^ 16, 'obtain after the counter')
        eq(second:getName(), 'quiver', 'name after bits 10')
        eq(third:getStoreInboxCategory(), 3, 'store inbox category')
        local categories = third:getStoreInboxCategories()
        eq(#categories, 2, 'categories')
        eq(categories[2][1], 3, 'category id'); eq(categories[2][2], 'Animals', 'category name')
        eq(third:canSort(), true, 'sorting'); eq(third:canMoveToObtain(), true, 'move contents')
    end)

    test('menu: the first flag offers the sorting, the second the move, the categories come first', function()
        local function menuIds(flags, categories)
            local packet = openContainer(4, containerItem(0), 'menu', 20, { gold(1) }, categories and 0, categories)
            ProtocolGame.create():parseTestBuffer(packet:sub(1, -3) .. flags)
            local containers = modules.game_containers
            containers.showContainersContextMenu(opened[4].window:recursiveGetChildById('contextMenuButton'))
            local ids = {}
            for _, child in ipairs(g_ui.getRootWidget():getChildren()) do
                local style = child:getStyleName()
                if style == 'ContainersSubMenu' or style == 'PopupMenu' then
                    for index, option in ipairs(child:getChildren()) do ids[index] = option:getId() end
                    child:destroy()
                end
            end
            return ids
        end
        local ids = menuIds(b8(1) .. b8(0))
        eq(#ids, 12, 'eight orders, separator and three options')
        eq(ids[1], 'sortAscByName'); eq(ids[12], 'useManualSortMode')
        ids = menuIds(b8(0) .. b8(1))
        eq(#ids, 2, 'only the move'); eq(ids[1], 'moveToObtainContainers'); eq(ids[2], 'moveNestedContainers')
        eq(#menuIds(b8(1) .. b8(1)), 15, 'both')
        ids = menuIds(b8(0) .. b8(1), { { 0, 'All' }, { 3, 'Animals' } })
        eq(#ids, 5, 'categories, separator and the move')
        eq(ids[3], 'filterSeparator'); eq(ids[4], 'moveToObtainContainers')
        eq(#menuIds(b8(0) .. b8(0), { { 0, 'All' }, { 3, 'Animals' } }), 2, 'only the categories')
    end)

    test('footer: "+" and its tooltip only when the size field is at its limit', function()
        local function open(size)
            ProtocolGame.create():parseTestBuffer(openContainer(4, containerItem(0), 'chest', 20, { gold(1) }, nil, nil,
                true, size))
            return opened[4].window:recursiveGetChildById('pageLabel')
        end
        local label = open(65534)
        eq(label:getText(), tr('Page %d of %d', 1, 3277), 'below the limit')
        eq(label:getTooltip() or '', '', 'no tooltip')
        label = open(65535)
        eq(label:getText(), tr('Page %d of %d', 1, 3277) .. '+', 'at the limit')
        eq(label:getTooltip(), tr('This container has more than %d pages.', 3277), 'tooltip')
        eq(label:isPhantom(), false, 'the mouse reaches the label')
        eq(open(40):getText(), tr('Page %d of %d', 1, 2), 'the window is reused')
    end)

    test('configuration button: a filter or one of the two last flags', function()
        local function button() return opened[4].window:recursiveGetChildById('contextMenuButton') end
        eq(button():isExplicitlyVisible(), true, 'flags on')
        ProtocolGame.create():parseTestBuffer(withoutFlags(openContainer(4, containerItem(0), 'browse field', 20, { gold(1) })))
        eq(button():isExplicitlyVisible(), false, 'flags off')
    end)

    test('slot marker: the loot container shows its categories in the official words', function()
        local window = opened[1].window
        assert(window, 'window')
        local slot = window:recursiveGetChildById('item0')
        local marker = slot:getChildById('slotMarker')
        assert(marker, 'marker')
        local tooltip = marker:getTooltip()
        -- in the locale of the run (the captions and the category names go through tr())
        assert(tooltip:find(tr('Loot container for:'), 1, true), tooltip)
        assert(tooltip:find(tr('Gold'), 1, true) and tooltip:find(tr('Unassigned'), 1, true), tooltip)
        assert(not window:recursiveGetChildById('item1'):getChildById('slotMarker'), 'no marker on gold')
    end)

    test('heights of ContainerWidget.qml: one row 66, empty 60, smallest 60 (84 with pages)', function()
        local one, empty, paged = opened[1].window, opened[2].window, opened[3].window
        eq(one:getHeight(), 66, 'one row')
        eq(empty:getHeight(), 60, 'empty')
        eq(one:getChildById('bottomResizeBorder'):getMinimum(), 60, 'smallest')
        eq(one:getChildById('bottomResizeBorder'):getMaximum(), 5 * 37 + 29, 'largest of 20 slots')
        eq(paged:getChildById('bottomResizeBorder'):getMinimum(), 84, 'smallest with pages')
    end)

    test('tooltips of the title bar buttons', function()
        local window = opened[1].window
        eq(window:recursiveGetChildById('closeButton'):getTooltip(), tr('Close this window'))
        eq(window:recursiveGetChildById('minimizeButton'):getTooltip(), tr('Maximise or minimise window'))
        eq(window:recursiveGetChildById('upButton'):getTooltip(), tr('Show higher container'))
        eq(window:recursiveGetChildById('contextMenuButton'):getTooltip(), '', 'no tooltip for sorting')
        eq(opened[3].window:recursiveGetChildById('contextMenuButton'):getTooltip(),
            tr('Click here to set filters for your Store inbox.'), 'store inbox')
    end)

    test('title bar of TibiaSidebarWidget.qml: 12x12 buttons, touching in a group, 4 px between groups', function()
        local window = opened[1].window
        local function x(id)
            local button = window:recursiveGetChildById(id)
            assert(button:isExplicitlyVisible(), id .. ' hidden')
            eq(button:getWidth(), 12, id .. ' width'); eq(button:getHeight(), 12, id .. ' height')
            return button:getX() - window:getX()
        end
        local width = window:getWidth()
        eq(x('closeButton'), width - 3 - 12, 'close 3 px from the border')
        eq(x('minimizeButton'), width - 3 - 24, 'minimize touching close')
        eq(x('contextMenuButton'), width - 3 - 36 - 4, 'menu 4 px from minimize (no up button)')
        eq(x('lockButton'), width - 3 - 48 - 8, 'lock (OTClient extra) 4 px from the menu')
        eq(window:recursiveGetChildById('closeButton'):getY() - window:getY(), 2, 'centred in the 15 px header')
        -- a container with a parent: the up button joins minimize and close
        ProtocolGame.create():parseTestBuffer(b8(0x6E) .. b8(4) .. b16(BACKPACK) .. b8(0) .. bstr('bag') .. b8(8) ..
            b8(1) .. b8(0) .. b8(1) .. b8(0) .. b16(0) .. b16(0) .. b8(0) .. b8(0) .. b8(0) .. b8(1) .. b8(1))
        local inner = opened[4].window
        assert(inner, 'inner window')
        local innerWidth = inner:getWidth()
        local up = inner:recursiveGetChildById('upButton')
        eq(up:getX() - inner:getX(), innerWidth - 3 - 36, 'up touching minimize')
        eq(inner:recursiveGetChildById('contextMenuButton'):getX() - inner:getX(), innerWidth - 3 - 48 - 4,
            'menu 4 px from up')
    end)

    test('maximize gives back the height of before the minimize, also over a saved height', function()
        local window = opened[1].window
        window:setHeight(140)
        window:minimize(true)
        eq(window:getHeight(), window.minimizedHeight, 'minimized')
        window:setSettings({ height = 300 })
        window:maximize(true)
        eq(window:getHeight(), 140, 'height before the minimize')
        -- new content while minimized: stays minimized, the new size waits for the maximize
        window:minimize(true)
        window:setContentHeight(90)
        eq(window:getHeight(), window.minimizedHeight, 'still minimized')
        window:maximize(true)
        local panel = window:getChildById('contentsPanel')
        eq(window:getHeight(), 90 + panel:getMarginTop() + panel:getMarginBottom() + panel:getPaddingTop() +
            panel:getPaddingBottom(), 'size of the new content')
        window:setHeight(66)
    end)

    test('sends: 0x75 sort and move, 0xCC with the category, 0x78 with the trailing bool', function()
        local protocol = ProtocolGame.create()
        protocol:setTestCapture(true)
        protocol:sendSortContainer(3, 5, true, false)
        eq(protocol:takeTestSent(), b8(0x75) .. b8(3) .. b8(0) .. b8(5) .. b8(1) .. b8(0), 'sort')
        protocol:sendMoveContainerContentToManaged(3, true)
        eq(protocol:takeTestSent(), b8(0x75) .. b8(3) .. b8(1) .. b8(1), 'move to obtain')
        protocol:sendSeekInContainer(3, 20, 7)
        eq(protocol:takeTestSent(), b8(0xCC) .. b8(3) .. b16(20) .. b8(7), 'seek')
        local from = { x = 0xffff, y = 0x41, z = 2 }
        local to = { x = 0xffff, y = 0x42, z = 255 }
        protocol:sendMove(from, GOLD, 2, to, 10, false)
        eq(protocol:takeTestSent(), b8(0x78) .. b16(0xffff) .. b16(0x41) .. b8(2) .. b16(GOLD) .. b8(2) ..
            b16(0xffff) .. b16(0x42) .. b8(255) .. b8(10) .. b8(0), 'move')
        protocol:sendMove(from, GOLD, 2, to, 10, true)
        eq(protocol:takeTestSent():byte(-1), 1, 'manual sort mode')
        protocol:setTestCapture(false)
    end)

    test('confirmation of moving nested containers: official caption and three lines', function()
        local containers = modules.game_containers
        local settings = g_settings.getNode('containers') or {}
        local keep = settings['moveNestedContainers']
        settings['moveNestedContainers'] = 1
        settings['hideNestedMoveWarning'] = nil
        g_settings.setNode('containers', settings)
        local keepAsk = modules.client_options.getOption('askBeforeMoveContainerContentToManagedContainersRecursive')
        modules.client_options.setOption('askBeforeMoveContainerContentToManagedContainersRecursive', true)
        containers.containerSettings = settings
        containerSettings = settings
        local sent
        local original = g_game.moveContainerContentToManaged
        g_game.moveContainerContentToManaged = function(container, nested) sent = { container:getId(), nested } end
        containers.showContainersContextMenu(opened[1].window:recursiveGetChildById('contextMenuButton'))
        for _, child in ipairs(g_ui.getRootWidget():getChildren()) do
            if child:getStyleName() == 'ContainersSubMenu' then child:destroy() end
        end
        containers.onContainersMenuAction('moveToObtainContainers')
        local window
        for _, child in ipairs(g_ui.getRootWidget():getChildren()) do
            if child:getStyleName() == 'NestedConfirmWindow' then window = child end
        end
        assert(window, 'confirmation')
        eq(window:getText(), tr("Confirmation to Move Items to 'Obtain' Containers"))
        eq(window:getHeight(), 127, 'height with three lines')
        g_app.doScreenshot('wtest_containers_confirm.png')
        window:getChildById('yesButton').onClick()
        assert(sent, 'nothing sent')
        eq(sent[1], 1, 'container'); eq(sent[2], true, 'nested')
        eq(modules.client_options.getOption('askBeforeMoveContainerContentToManagedContainersRecursive'), true,
            'option kept without "Don\'t show this again"')

        -- unchecked option (Options > Misc.): moves without asking
        sent = nil
        modules.client_options.setOption('askBeforeMoveContainerContentToManagedContainersRecursive', false)
        containers.onContainersMenuAction('moveToObtainContainers')
        for _, child in ipairs(g_ui.getRootWidget():getChildren()) do
            assert(child:getStyleName() ~= 'NestedConfirmWindow', 'asked with the option unchecked')
        end
        assert(sent, 'unchecked: nothing sent')

        -- "Don't show this again" unchecks the option
        sent = nil
        modules.client_options.setOption('askBeforeMoveContainerContentToManagedContainersRecursive', true)
        containers.onContainersMenuAction('moveToObtainContainers')
        for _, child in ipairs(g_ui.getRootWidget():getChildren()) do
            if child:getStyleName() == 'NestedConfirmWindow' then window = child end
        end
        window:recursiveGetChildById('dontShowAgain'):setChecked(true)
        window:getChildById('yesButton').onClick()
        assert(sent, 'dont show again: nothing sent')
        eq(modules.client_options.getOption('askBeforeMoveContainerContentToManagedContainersRecursive'), false,
            'option unchecked by "Don\'t show this again"')

        -- the old "hide" flag of the containers node becomes the unchecked option once
        modules.client_options.setOption('askBeforeMoveContainerContentToManagedContainersRecursive', true)
        settings['hideNestedMoveWarning'] = 1
        containers.onContainersMenuAction('moveToObtainContainers')
        eq(modules.client_options.getOption('askBeforeMoveContainerContentToManagedContainersRecursive'), false,
            'old flag migrated')
        eq(settings['hideNestedMoveWarning'], nil, 'old flag removed')

        g_game.moveContainerContentToManaged = original
        modules.client_options.setOption('askBeforeMoveContainerContentToManagedContainersRecursive', keepAsk)
        settings['moveNestedContainers'] = keep
        g_settings.setNode('containers', settings)
    end)

    test('stowing a container: official confirmation when the option asks', function()
        local containers = modules.game_containers
        local keepAsk = modules.client_options.getOption('askBeforeStowContainerContent')
        local stowed = 0
        local function find()
            for _, child in ipairs(g_ui.getRootWidget():getChildren()) do
                if child:getStyleName() == 'NestedConfirmWindow' then return child end
            end
        end
        modules.client_options.setOption('askBeforeStowContainerContent', true)
        containers.confirmStowContainer(function() stowed = stowed + 1 end)
        local window = find()
        assert(window, 'confirmation')
        eq(window:getText(), tr("Confirmation of Stowing Container's Content"))
        eq(window:getHeight(), 127, 'height with three lines')
        eq(stowed, 0, 'stowed before the answer')
        g_app.doScreenshot('wtest_containers_stow_confirm.png')
        window:getChildById('noButton').onClick()
        eq(stowed, 0, 'stowed after No')
        assert(not find(), 'closed by No')
        modules.client_options.setOption('askBeforeStowContainerContent', false)
        containers.confirmStowContainer(function() stowed = stowed + 1 end)
        assert(not find(), 'asked with the option unchecked')
        eq(stowed, 1, 'stowed without asking')
        modules.client_options.setOption('askBeforeStowContainerContent', keepAsk)
    end)

    -- dragging an object over a container: TibiaObjectDropArea (the outline) and the marked slot
    local function dragOver(finished)
        -- a container that only gives objects out: the "unlocked" bool is 0
        ProtocolGame.create():parseTestBuffer(b8(0x6E) .. b8(4) .. b16(BACKPACK) .. b8(0) .. bstr('inbox') .. b8(8) ..
            b8(0) .. b8(0) .. b8(0) .. b8(0) .. b16(1) .. b16(0) .. b8(1) .. gold(1) .. b8(0) .. b8(0) .. b8(1) .. b8(1))
        local originalMouse, originalDragging = g_window.getMousePosition, g_ui.getDraggingWidget
        local source = g_ui.createWidget('UIItem', rootWidget)
        source:setItem(Item.create(GOLD, 1))
        source.currentDragThing = source:getItem()
        local mouse = { x = 1, y = 1 }
        g_window.getMousePosition = function() return mouse end
        g_ui.getDraggingWidget = function() return source end

        local function over(container, check)
            local window = container.window
            local slot = container.itemsPanel:getChildById('item0')
            mouse = { x = slot:getX() + 17, y = slot:getY() + 17 }
            scheduleEvent(function() check(window:getChildById('dropArea'), slot) end, 150)
        end

        over(opened[2], function(area, slot)
            test('drag over a container that takes it: white outline and marked slot', function()
                eq(area:isObjectOver(), true, 'over')
                eq(area:getBorderTopWidth(), 1, 'outline'); eq(area:isChecked(), false, 'not refused')
                eq(slot:getBorderTopWidth(), 1, 'marked slot')
                eq(area:onDrop(source, mouse), false, 'the drop goes on to the slots')
            end)
            over(opened[4], function(lockedArea)
                test('drag over a container that only gives out: red outline, the drop is refused', function()
                    eq(area:isObjectOver(), false, 'left the first one')
                    eq(slot:getBorderTopWidth(), 0, 'mark of the first one removed')
                    eq(lockedArea:isObjectOver(), true, 'over'); eq(lockedArea:isChecked(), true, 'refused')
                    eq(lockedArea:onDrop(source, mouse), true, 'taken and ignored')
                    eq(lockedArea.cursorPushed, nil, 'cursor given back')
                end)
                g_window.getMousePosition, g_ui.getDraggingWidget = originalMouse, originalDragging
                source:destroy()
                finished()
            end)
        end)
    end

    scheduleEvent(function()
        g_app.doScreenshot('wtest_containers.png')
        scheduleEvent(function()
            dragOver(function()
                disconnect(Container, handlers)
                finish()
            end)
        end, 600)
    end, 900)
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

-- Phase 5 offline tests, audit 2026-12-17, group "containers_loot" (items 04-21/16-17, 04-20/16-16, 04-10 and the
-- ASSUMED(15.40) review 16-12 of game_containers, game_quickloot and game_stash). Official sources:
--   qml/container.qml (containsDrag: the drop marker only reacts while something is dragged)
--   qml/ManageLootContainerDialog.qml (the 0x91 list request only when the player switches the list)
--   pacotes 1540: cliente_para_servidor/containers_inventario/0x8F_QUICKLOOT, 0x90_MANAGED_CONTAINER;
--   servidor_para_cliente/containers_inventario/0x29_STASH; qml/ContainerSlot.qml l.336, StashDialog.qml l.158
--   powershell -File tools\run_lua_tests.ps1 -Suite fase5_containers_loot
-- Each result goes to the log as "LUATEST PASS|FAIL <name>". Nothing here talks to a server.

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

local function truthy(value, label)
    if not value then
        error((label or 'value') .. ' should be true', 2)
    end
end

local function readSource(path)
    local ok, content = pcall(g_resources.readFileContents, path)
    assert(ok and content, 'cannot read ' .. path)
    return content
end

local function count(text, part)
    local n, from = 0, 1
    while true do
        local s, e = text:find(part, from, true)
        if not s then
            return n
        end
        n, from = n + 1, e + 1
    end
end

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
    if not ok then
        error(err, 0)
    end
end

local function b8(v) return string.char(v % 256) end
local function b16(v) return b8(v) .. b8(math.floor(v / 256)) end
local function bstr(s) return b16(#s) .. s end

local BACKPACK = 2854
local GOLD = 3031

-- 0x6E: id, item (no container bits), name, capacity, no parent, no depot search, unlocked, no pages, size, first
-- index, items, store inbox category, categories, movable, held
local function openContainer(id, name, items)
    local out = b8(0x6E) .. b8(id) .. b16(BACKPACK) .. b8(0) .. bstr(name) .. b8(8) .. b8(0) .. b8(0) .. b8(1) ..
        b8(0) .. b16(#items) .. b16(0) .. b8(#items)
    for _, entry in ipairs(items) do
        out = out .. entry
    end
    return out .. b8(0) .. b8(0) .. b8(1) .. b8(1)
end

local function parse(buffer)
    ProtocolGame.create():parseTestBuffer(buffer)
end

local function gold(n) return b16(GOLD) .. b8(n) end

-- ------------------------------------------------------------------ source checks
local function testSources()
    local containers = readSource('/modules/game_containers/containers.lua')

    test('04-20/16-16: no connect(Game, ...) that ran clean() at once', function()
        eq(count(containers, 'connect(Game'), 0, 'connect/disconnect(Game')
        eq(count(containers, 'onGameEnd = clean()'), 0, 'clean() as a handler')
        truthy(containers:find('connect(g_game, { onGameEnd = onGameEnd })', 1, true), 'game end handler')
    end)

    test('04-21/16-17: the marker returns before the container loop when nothing is dragged', function()
        local body = containers:match('local function updateDropMarker%(%)(.-)\nend\n')
        truthy(body, 'updateDropMarker')
        local drag = body:find('g_ui.getDraggingWidget()', 1, true)
        local loop = body:find('g_game.getContainers()', 1, true)
        truthy(drag and loop and drag < loop, 'drag check before the loop')
        local init = containers:match('\nfunction init%(%)(.-)\nend\n')
        truthy(init, 'init')
        eq(count(init, 'cycleEvent'), 0, 'init starts no timer')
        local open = containers:match('\nfunction onContainerOpen%(.-%)\n(.-)\n')
        eq(open and open:match('^%s*(.-)%s*$'), 'startDropMarker()', 'onContainerOpen starts the marker')
        local gameEnd = containers:match('local function onGameEnd%(%)(.-)\nend\n')
        truthy(gameEnd and gameEnd:find('stopDropMarker()', 1, true), 'game end stops the marker')
    end)

    test('16-12: ASSUMED(15.40) of the area keep their mark and name the official source checked', function()
        local quickloot = readSource('/modules/game_quickloot/quickloot.lua')
        local otui = readSource('/modules/game_quickloot/quickloot.otui')
        local stash = readSource('/modules/game_stash/stash_items.lua')
        eq(count(containers, 'ASSUMED(15.40)'), 1, 'containers.lua')
        eq(count(quickloot, 'ASSUMED(15.40)'), 1, 'quickloot.lua')
        eq(count(otui, 'ASSUMED(15.40)'), 2, 'quickloot.otui')
        eq(count(stash, 'ASSUMED(15.40)'), 1, 'stash_items.lua')
        truthy(containers:find('ContainerSlot.qml l.336', 1, true), 'containers source')
        truthy(quickloot:find('0x8F_QUICKLOOT', 1, true), 'quickloot.lua source')
        truthy(otui:find('0x90_MANAGED_CONTAINER', 1, true), 'quickloot.otui source')
        truthy(stash:find('0x29_STASH', 1, true), 'stash source')
    end)
end

-- ------------------------------------------------------------------ 04-10 Manage Containers
local function testQuickLoot()
    local ql = modules.game_quickloot
    assert(ql and ql.QuickLoot and ql.quickLootController and ql.quickLootController.ui, 'game_quickloot not loaded')
    local QuickLoot = ql.QuickLoot
    local controller = ql.quickLootController
    local ui = controller.ui
    local savedData = QuickLoot.data
    local sent = {}
    local function request(filter, n) sent[#sent + 1] = { filter, n } end

    test('04-10: each 0xC0 only redraws the screen, no 0x91 goes out', function()
        QuickLoot.data = { filter = 2, loots = { {}, { GOLD } } }
        withStubs(g_game, { requestQuickLootBlackWhiteList = request }, function()
            QuickLoot.start(false, { { 1, 2853, 0 } })
            QuickLoot.start(false, { { 1, 2853, 2854 } })
        end)
        eq(#sent, 0, 'requests after two 0xC0')
        eq(ui.filters.accepted:isChecked(), true, 'accepted marked')
        eq(ui.filters.skipped:isChecked(), false, 'skipped not marked')
        eq(ui.filters.add:getText(), tr('Add to Accepted Loot List'), 'add button')
        eq(ui.filters.clear:getText(), tr('Clear Accepted Loot List'), 'clear button')
        eq(ui.ignored.list:getChildCount(), 1, 'items of the accepted list')
        eq(ui.containers.list:getChildById('1').item:getItemId(), 2854, 'Obtain column of the last 0xC0')
    end)

    test('04-10: the fallback value of a 0xC0 marks the box and sends no 0x90', function()
        local opened = 0
        withStubs(g_game, { requestQuickLootBlackWhiteList = request,
            openContainerQuickLoot = function() opened = opened + 1 end }, function()
            QuickLoot.start(true, { { 1, 2853, 0 } })
            eq(ui.fallbackPanel.checkbox:isChecked(), true, 'box marked by fallback=true')
            QuickLoot.start(false, { { 1, 2853, 0 } })
            eq(ui.fallbackPanel.checkbox:isChecked(), false, 'box cleared by fallback=false')
            -- the player's click still sends the 0x90 action 3
            ui.fallbackPanel.checkbox:setChecked(true)
        end)
        eq(opened, 1, '0x90 only from the click')
        sent = {}
    end)

    test('04-10: the game end closes the Clear confirmation', function()
        QuickLoot.data = { filter = 2, loots = { {}, { GOLD } } }
        local onGameEnd = controller.__onGameEnd or controller.onGameEnd
        withStubs(QuickLoot, { save = function() end }, function()
            withStubs(g_game, { requestQuickLootBlackWhiteList = request }, function()
                QuickLoot.clearConfirm = g_ui.createWidget('UIWidget', rootWidget)
                local box = QuickLoot.clearConfirm
                onGameEnd(controller)
                eq(box:isDestroyed(), true, 'confirmation destroyed at the game end')
            end)
        end)
        sent = {}
        QuickLoot.data = { filter = 2, loots = { {}, { GOLD } } }
    end)

    test('04-10: a click on the other list sends the 0x91 of that list once', function()
        sent = {}
        withStubs(g_game, { requestQuickLootBlackWhiteList = request }, function()
            QuickLoot.filter(ui.filters.skipped, true)
        end)
        eq(#sent, 1, 'requests')
        eq(sent[1][1], 0, 'skipped list (filter byte 0)')
        eq(sent[1][2], 0, 'empty list')
        eq(QuickLoot.data.filter, 1, 'filter')
        eq(ui.filters.skipped:isChecked(), true, 'skipped marked')
        eq(ui.filters.accepted:isChecked(), false, 'accepted not marked')
        eq(ui.ignored.list:getChildCount(), 0, 'items of the skipped list')
    end)

    test('04-10: the game end hides Manage Containers and sends nothing', function()
        local onGameEnd = controller.__onGameEnd or controller.onGameEnd
        sent = {}
        QuickLoot.data = { filter = 2, loots = { {}, {} } }
        withStubs(QuickLoot, { save = function() end }, function()
            withStubs(g_game, { requestQuickLootBlackWhiteList = request }, function()
                ui:hide()
                onGameEnd(controller)
                eq(ui:isVisible(), false, 'hidden window stays hidden')
                ui:show()
                onGameEnd(controller)
                eq(ui:isVisible(), false, 'open window is hidden')
            end)
        end)
        eq(#sent, 0, 'requests at the game end')
    end)

    QuickLoot.data = savedData
    ui:hide()
end

-- ------------------------------------------------------------------ 04-21 / 04-20 drop marker timer
local function testMarker(finish)
    g_modules.ensureModuleLoaded('game_interface')
    g_modules.ensureModuleLoaded('game_containers')
    if modules.game_interface and modules.game_interface.show then
        modules.game_interface.show()
    end
    local mod = modules.game_containers
    assert(mod and mod.init and mod.terminate, 'game_containers not loaded')

    -- every timer game_containers creates from here on (the drop areas have a 30 ms poll of their own in corelib)
    local created = {}
    local realCycle = cycleEvent
    cycleEvent = function(callback, interval)
        local event = realCycle(callback, interval)
        local info = debug and debug.getinfo and debug.getinfo(callback, 'S')
        if info and tostring(info.source):find('game_containers', 1, true) then
            created[#created + 1] = event
        end
        return event
    end
    local realMouse, realDragging = g_window.getMousePosition, g_ui.getDraggingWidget
    local function restore()
        cycleEvent = realCycle
        g_window.getMousePosition, g_ui.getDraggingWidget = realMouse, realDragging
    end
    local function live()
        local n = 0
        for _, event in ipairs(created) do
            if not event:isCanceled() then
                n = n + 1
            end
        end
        return n
    end

    local function done()
        restore()
        finish()
    end

    local ok, err = pcall(function()
        test('04-21: with no container open a module reload starts no marker timer', function()
            eq(next(g_game.getContainers()), nil, 'containers open offline')
            mod.terminate()
            mod.init()
            eq(#created, 0, 'timers')
        end)

        test('04-21: the first container starts one timer, the second does not add one', function()
            parse(openContainer(10, 'backpack', { gold(5) }))
            parse(openContainer(11, 'bag', {}))
            eq(#created, 1, 'timers')
            eq(live(), 1, 'running')
        end)
    end)
    if not ok then
        report('marker setup', false, err)
        return done()
    end

    local first = g_game.getContainer(10)
    local source = g_ui.createWidget('UIItem', rootWidget)
    source:setItem(Item.create(GOLD, 1))
    source.currentDragThing = source:getItem()
    local slot = first and first.itemsPanel and first.itemsPanel:getChildById('item0')
    if not slot then
        report('marker slot', false, 'no item0 in container 10')
        source:destroy()
        return done()
    end
    -- the mouse goes over a free slot: over a slot with an object its own hover outline shows it and no slot is marked
    local free = first.itemsPanel:getChildById('item1') or slot
    local mouse = { x = free:getX() + 17, y = free:getY() + 17 }
    g_window.getMousePosition = function() return mouse end
    g_ui.getDraggingWidget = function() return source end

    scheduleEvent(function()
        test('04-21: while dragging over the container the slot is still marked', function()
            eq(first.window:getChildById('dropArea'):isObjectOver(), true, 'over')
            eq(slot:getBorderTopWidth(), 1, 'marked slot')
        end)
        -- the drag ends: the mark goes and the ticks stop asking for the containers
        g_ui.getDraggingWidget = function() return nil end
        local asked = 0
        local realGet = g_game.getContainers
        g_game.getContainers = function(...)
            asked = asked + 1
            return realGet(...)
        end
        scheduleEvent(function()
            g_game.getContainers = realGet
            source:destroy()
            test('04-21: with no drag the tick does not walk the containers and the mark is gone', function()
                eq(asked, 0, 'getContainers calls in 150 ms')
                eq(slot:getBorderTopWidth(), 0, 'mark after the drag')
            end)

            local okReload, errReload = pcall(function()
                test('04-20: a module reload keeps the open containers and their marker timer', function()
                    mod.terminate()
                    eq(live(), 0, 'running after terminate')
                    mod.init()
                    truthy(g_game.getContainer(10).window, 'window of container 10')
                    truthy(g_game.getContainer(11).window, 'window of container 11')
                    eq(live(), 1, 'running after init')
                end)

                test('04-21: closing the containers stops the timer only with the last one', function()
                    parse(b8(0x6F) .. b8(11))
                    eq(live(), 1, 'running with one container')
                    parse(b8(0x6F) .. b8(10))
                    eq(live(), 0, 'running with none')
                end)
            end)
            if not okReload then
                report('marker reload', false, errReload)
            end
            done()
        end, 150)
    end, 150)
end

local function run(finish)
    g_game.setClientVersion(g_game.getFixedClientVersion())
    g_game.setProtocolVersion(1540)
    testSources()
    testQuickLoot()
    testMarker(finish)
end

function init()
    scheduleEvent(function()
        local function finish()
            g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
            scheduleEvent(function() g_app.exit() end, 300)
        end
        local ok, err = pcall(run, finish)
        if not ok then
            failed = failed + 1
            g_logger.info('LUATEST FAIL setup ' .. tostring(err))
            finish()
        end
    end, 3000)
end

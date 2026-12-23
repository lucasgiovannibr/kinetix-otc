-- Phase 1, group G5 (audit of 2026-12-17): offline tests of the Lua interface fixes.
--   11-4  0x2D team list: the u16 and the list only follow when the first byte is 0
--   11-6  combat controls: Expert Mode off asks for the dove; PvP and hand buttons follow the game state
--   11-17 battle list: the onResize guard is installed once per window
--   05-4  Exiva options: 0xCA lists are merged (added/removed); Apply sends only the diff
--   04-4  Manage Containers: the Loot slot opens action 2 and the Obtain slot action 6
--   08-18 Cyclopedia: the Lua handlers of 0xDA, 0xC3 and 0xC7 are dropped when the game ends
--   10-10 0x5A calendar: bools are "non-zero" and the amount is an s32
--   powershell -File tools\run_lua_tests.ps1 -Suite fase1_interface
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

local function sameList(actual, expected, label)
    actual = actual or {}
    eq(#actual, #expected, (label or 'list') .. ' size')
    for i = 1, #expected do
        eq(actual[i], expected[i], (label or 'list') .. '[' .. i .. ']')
    end
end

-- a message that checks the type of each read: every item is { type, value }
local function fakeMessage(items)
    local pos = 0
    local msg = {}
    local function take(kind)
        pos = pos + 1
        local item = items[pos]
        if not item then
            error('read past the end of the packet (item ' .. pos .. ', wanted ' .. kind .. ')', 3)
        end
        if item[1] ~= kind then
            error('item ' .. pos .. ' is ' .. item[1] .. ' but the client read ' .. kind, 3)
        end
        return item[2]
    end
    msg.getU8 = function() return take('u8') end
    msg.getU16 = function() return take('u16') end
    msg.getU32 = function() return take('u32') end
    msg.getString = function() return take('str') end
    msg.consumed = function() return pos == #items end
    return msg
end

-- replaces fields of a table while fn runs, then puts the originals back
local function withStubs(target, stubs, fn)
    local originals = {}
    for k, v in pairs(stubs) do
        originals[k] = target[k]
        target[k] = v
    end
    local ok, err = pcall(fn)
    for k, v in pairs(originals) do
        target[k] = v
    end
    assert(ok, err)
end

-- the Lua handler that registerFn installs for opcode
local function captureHandler(opcode, registerFn)
    local handler
    local register = ProtocolGame.registerOpcode
    ProtocolGame.registerOpcode = function(op, callback)
        if op == opcode then
            handler = callback
        end
        return register(op, callback)
    end
    local ok, err = pcall(registerFn)
    ProtocolGame.registerOpcode = register
    assert(ok, err)
    assert(handler, string.format('no handler registered for 0x%02X', opcode))
    return handler
end

-- ------------------------------------------------------------------ 11-4 team finder 0x2D

local function testTeamList()
    local social = modules.game_social
    assert(social and social.registerTeamFinderProtocol, 'game_social not loaded')
    social.unregisterTeamFinderProtocol()
    local handler = captureHandler(0x2D, social.registerTeamFinderProtocol)

    local received
    local originalOnTeamList = social.onTeamList
    social.onTeamList = function(list) received = list end
    local ok, err = pcall(function()
        test('11-4 0x2D exceeded = 1: nothing is read after the first byte', function()
            received = nil
            local msg = fakeMessage({ { 'u8', 1 } })
            handler(nil, msg)
            assert(msg.consumed(), 'bytes left over or missing')
            assert(received, 'onTeamList was not called')
            eq(received.exceeded, true, 'exceeded')
            eq(#received.teams, 0, 'teams')
        end)
        test('11-4 0x2D exceeded = 2 counts as true (bool)', function()
            received = nil
            local msg = fakeMessage({ { 'u8', 2 } })
            handler(nil, msg)
            assert(msg.consumed(), 'bytes left over or missing')
            eq(received.exceeded, true, 'exceeded')
        end)
        test('11-4 0x2D exceeded = 0: the u16 count and the list follow', function()
            received = nil
            local msg = fakeMessage({ { 'u8', 0 }, { 'u16', 0 } })
            handler(nil, msg)
            assert(msg.consumed(), 'bytes left over or missing')
            eq(received.exceeded, false, 'exceeded')
            eq(#received.teams, 0, 'teams')
        end)
    end)
    social.onTeamList = originalOnTeamList
    social.unregisterTeamFinderProtocol()
    assert(ok, err)
end

-- ------------------------------------------------------------------ 11-6 combat controls

local function testCombatControls()
    local inv = modules.game_inventory
    assert(inv and inv.inventoryController and inv.inventoryController.ui, 'game_inventory not loaded')
    local onPanel = inv.inventoryController.ui.onPanel
    local offPanel = inv.inventoryController.ui.offPanel

    test('11-6 Expert Mode off sends the dove and selects it; on sends nothing', function()
        local sent = {}
        withStubs(g_game, { setPVPMode = function(mode) sent[#sent + 1] = mode end }, function()
            inv.expertMode(nil, true)
            eq(#sent, 0, 'sends when turning Expert Mode on')
            inv.expertMode(nil, false)
            eq(#sent, 1, 'sends when turning Expert Mode off')
            eq(sent[1], PVPWhiteDove, 'mode sent')
            eq(onPanel.whiteDoveBox:isChecked(), true, 'dove selected')
        end)
    end)

    test('11-6 shrunk panel: the Expert button shows the hands and both panels stay equal', function()
        local sent = {}
        withStubs(g_game, { setPVPMode = function(mode) sent[#sent + 1] = mode end }, function()
            inv.applyExpertModeAvailability(true)
            offPanel.expert.onClick(offPanel.expert)
            for _, panel in ipairs({ onPanel, offPanel }) do
                eq(panel.expert:isChecked(), true, panel:getId() .. ' expert on')
                eq(panel.redFistBox:isExplicitlyVisible(), true, panel:getId() .. ' hands')
            end
            eq(#sent, 0, 'nothing sent when turning on')
            offPanel.redFistBox.onClick(offPanel.redFistBox)
            eq(#sent, 1, 'one request') eq(sent[1], PVPRedFist, 'red fist')
            eq(onPanel.redFistBox:isChecked(), true, 'same mode in the normal panel')
            onPanel.expert.onClick(onPanel.expert)
            eq(offPanel.expert:isChecked(), false, 'expert off in the shrunk panel')
            eq(offPanel.redFistBox:isExplicitlyVisible(), false, 'hands hidden')
            eq(#sent, 2, 'one request when turning off') eq(sent[2], PVPWhiteDove, 'dove')
            eq(offPanel.whiteDoveBox:isChecked(), true, 'dove in the shrunk panel')
        end)
    end)

    test('11-6 buttons follow the game state at login and on change, without sending', function()
        local sent = {}
        local safe, mode = false, PVPRedFist
        withStubs(g_game, {
            isSafeFight = function() return safe end,
            getPVPMode = function() return mode end,
            setSafeFight = function(v) sent[#sent + 1] = 'safe' end,
            setPVPMode = function(v) sent[#sent + 1] = 'pvp' end,
            setFightMode = function() end,
            setChaseMode = function() end
        }, function()
            -- the body of onGameStart (the public one is deferred with addEvent); it runs every game handler once
            inv.inventoryController:__onGameStart()
            eq(onPanel.pvp:isChecked(), true, 'PvP button (secure mode off)')
            eq(offPanel.pvp:isChecked(), true, 'small PvP button')
            eq(onPanel.redFistBox:isChecked(), true, 'red fist selected')
            eq(#sent, 0, 'packets sent while syncing')

            -- 0xA7 / own change: the game fires onSafeFightChange and onPVPModeChange
            local handlers
            for _, list in pairs(inv.inventoryController.events) do
                for _, evt in pairs(list) do
                    if evt.actor == g_game and evt.events and evt.events.onPVPModeChange then
                        handlers = evt.events
                    end
                end
            end
            assert(handlers, 'g_game handlers of the inventory')
            safe, mode = true, PVPWhiteHand
            handlers.onSafeFightChange(safe)
            handlers.onPVPModeChange(mode)
            eq(onPanel.pvp:isChecked(), false, 'PvP button (secure mode on)')
            eq(offPanel.pvp:isChecked(), false, 'small PvP button')
            eq(onPanel.whiteHandBox:isChecked(), true, 'white hand selected')
            eq(onPanel.redFistBox:isChecked(), false, 'red fist unselected')
            eq(#sent, 0, 'packets sent while syncing')
        end)
    end)
end

-- ------------------------------------------------------------------ 11-17 battle resize guard

local function testBattleResize()
    local window
    local loadUI = g_ui.loadUI
    g_ui.loadUI = function(name, ...)
        -- this wrapper is now the caller seen by uipathresolver (debug.getinfo), so a bare name would be
        -- resolved against the test folder: give the module path instead
        local path = name
        if type(name) == 'string' and name:sub(1, 1) ~= '/' and
            g_resources.fileExists('/modules/game_battle/' .. name .. '.otui') then
            path = '/modules/game_battle/' .. name
        end
        local widget = loadUI(path, ...)
        if not window and name == 'battle' then
            window = widget
        end
        return widget
    end
    local ok, err = pcall(function() g_modules.getModule('game_battle'):reload() end)
    g_ui.loadUI = loadUI
    assert(ok, err)
    assert(window, 'battle window not captured')

    test('11-17 the guard is installed once', function()
        eq(window.resizeGuarded, true, 'resizeGuarded')
        assert(type(window.onResize) == 'function', 'onResize missing')
    end)
    test('11-17 filter clicks and minimize/maximize do not stack or drop the wrapper', function()
        local guard = window.onResize
        local toggleButton = window:recursiveGetChildById('toggleFilterButton')
        assert(toggleButton and toggleButton.onClick, 'toggleFilterButton')
        toggleButton.onClick()
        toggleButton.onClick()
        eq(window.onResize, guard, 'after two filter clicks')
        window:minimize(true)
        eq(window.onResize, guard, 'after minimize')
        window:maximize(true)
        eq(window.onResize, guard, 'after maximize')
    end)
    test('11-17 the wrapper keeps the minimum only while maximized', function()
        window:minimize(true)
        local minimized = window:getHeight()
        window.onResize(window)
        eq(window:getHeight(), minimized, 'height of the minimized window')
        window:maximize(true)
        window:setHeight(10)
        window.onResize(window)
        assert(window:getHeight() >= 80, 'height below the minimum: ' .. window:getHeight())
    end)
end

-- ------------------------------------------------------------------ 05-4 Exiva options

local function testExiva()
    local console = modules.game_console
    local controller = console.consoleController
    assert(controller and console.onReceiveExivaOptions, 'game_console not loaded')
    controller:closeWindowExiva() -- offline: also clears the lists

    local function text(id)
        return controller:findWidget(id):getText()
    end

    local ok, err = pcall(function()
        test('05-4 0xCA at login: the whole list', function()
            console.onReceiveExivaOptions(false, true, false, false, true, true, { 'Alice', 'Bob' }, {}, { 'Guild A' }, {})
            controller:openWindow()
            eq(text('#charWhiteListTextEdit'), 'Alice\nBob', 'characters')
            eq(text('#guildWhiteListTextEdit'), 'Guild A', 'guilds')
        end)
        test('05-4 0xCA after Apply: added are merged, removed are taken out', function()
            console.onReceiveExivaOptions(false, true, false, false, true, true, { 'Carol' }, { 'alice' }, {}, {})
            eq(text('#charWhiteListTextEdit'), 'Bob\nCarol', 'characters')
            eq(text('#guildWhiteListTextEdit'), 'Guild A', 'guilds untouched')
        end)
        test('05-4 Apply sends only the new names and the removed ones', function()
            controller:findWidget('#charWhiteListTextEdit'):setText('Bob\nDave')
            controller:findWidget('#guildWhiteListTextEdit'):setText('Guild A\nGuild B')
            local args
            withStubs(g_game, { sendExivaOptions = function(...) args = { ... } end }, function()
                controller:onApply()
            end)
            assert(args, 'nothing sent')
            sameList(args[7], { 'Dave' }, 'added characters')
            sameList(args[8], { 'Carol' }, 'removed characters')
            sameList(args[9], { 'Guild B' }, 'added guilds')
            sameList(args[10], {}, 'removed guilds')
        end)
    end)
    controller:closeWindowExiva()
    assert(ok, err)
end

-- ------------------------------------------------------------------ 04-4 Manage Containers

local function testQuickLoot()
    local ql = modules.game_quickloot
    assert(ql and ql.QuickLoot and ql.quickLootController, 'game_quickloot not loaded')
    local QuickLoot = ql.QuickLoot

    -- 0xC0 entry: category 1 (Armors), u16 loot container, u16 obtain container
    local LOOT, OBTAIN = 2853, 2854
    QuickLoot.start(false, { { 1, LOOT, OBTAIN } })
    local row = ql.quickLootController.ui.containers.list:getChildById('1')
    assert(row, 'row of category 1')

    test('04-4 the Loot column shows the loot container and the Obtain column the obtain one', function()
        eq(row.item2:getItemId(), LOOT, 'Loot column (item2)')
        eq(row.item:getItemId(), OBTAIN, 'Obtain column (item)')
    end)
    test('04-4 click actions: Loot = 2, Obtain = 6 (0x90, as the Canary reads them)', function()
        eq(tonumber(row.item2.click), 2, 'item2')
        eq(tonumber(row.removeBag2.click), 2, 'removeBag2')
        eq(tonumber(row.selectBag2.click), 2, 'selectBag2')
        eq(tonumber(row.item.click), 6, 'item')
        eq(tonumber(row.removeBag.click), 6, 'removeBag')
        eq(tonumber(row.selectBag.click), 6, 'selectBag')
    end)
    test('04-4 clicking a slot asks to open the container of its own column', function()
        local calls = {}
        withStubs(g_game, {
            getContainers = function() return {} end,
            openContainerQuickLoot = function(action, category) calls[#calls + 1] = { tonumber(action), tostring(category) } end
        }, function()
            QuickLoot.openContainer(row.item2)
            QuickLoot.openContainer(row.item)
        end)
        eq(#calls, 2, 'requests')
        eq(calls[1][1], 2, 'Loot slot action'); eq(calls[1][2], '1', 'Loot slot category')
        eq(calls[2][1], 6, 'Obtain slot action'); eq(calls[2][2], '1', 'Obtain slot category')
    end)
end

-- ------------------------------------------------------------------ 08-18 Cyclopedia handlers

local function testCyclopediaHandlers()
    local cy = modules.game_cyclopedia
    assert(cy and cy.Cyclopedia, 'game_cyclopedia not loaded')
    local Cyclopedia = cy.Cyclopedia

    test('08-18 unregister functions drop 0xDA, 0xC3 and 0xC7', function()
        assert(Cyclopedia.unregisterCharacterPackets, 'unregisterCharacterPackets missing')
        assert(Cyclopedia.unregisterHousePackets, 'unregisterHousePackets missing')
        local dropped = {}
        local unregister = ProtocolGame.unregisterOpcode
        ProtocolGame.unregisterOpcode = function(op)
            dropped[op] = true
            return unregister(op)
        end
        local ok, err = pcall(function()
            Cyclopedia.unregisterCharacterPackets()
            Cyclopedia.unregisterHousePackets()
        end)
        ProtocolGame.unregisterOpcode = unregister
        assert(ok, err)
        eq(dropped[0xDA], true, '0xDA')
        eq(dropped[0xC3], true, '0xC3')
        eq(dropped[0xC7], true, '0xC7')
    end)

    test('08-18 the game end frees the opcodes (a new registration does not fail)', function()
        local dummy = function() end
        for _, op in ipairs({ 0xDA, 0xC3, 0xC7 }) do
            ProtocolGame.unregisterOpcode(op)
            ProtocolGame.registerOpcode(op, dummy)
        end
        local controller = cy.controllerCyclopedia
        local endOk, endErr = pcall(function()
            if controller.__onGameEnd then
                controller:__onGameEnd()
            else
                controller:onGameEnd()
            end
        end)
        for _, op in ipairs({ 0xDA, 0xC3, 0xC7 }) do
            local ok = pcall(ProtocolGame.registerOpcode, op, dummy)
            ProtocolGame.unregisterOpcode(op)
            assert(ok, string.format('0x%02X still registered after onGameEnd', op))
        end
        assert(endOk, endErr)
    end)
end

-- ------------------------------------------------------------------ 10-10 calendar 0x5A

local function testCalendar()
    local mod = modules.game_anniversary
    assert(mod and mod.anniversaryController, 'game_anniversary not loaded')
    local handler = captureHandler(0x5A, function() g_modules.getModule('game_anniversary'):reload() end)
    local controller = modules.game_anniversary.anniversaryController

    -- help icon = 2, XP percent, limit of Prey Wildcards, 1 day with 1 reward of amount -5 (s32 on the wire), then the day bools with 2
    local msg = fakeMessage({
        { 'u8', 2 }, { 'u8', 0 }, { 'u8', 50 }, { 'u8', 1 },
        { 'u8', 1 }, { 'u32', 4294967291 }, { 'u8', string.byte('x') }, { 'str', 'Hunting Task Points' }, { 'u8', 4 },
        { 'u8', 2 }, { 'u8', 2 }, { 'u8', 1 }, { 'u8', 2 }, { 'u32', 3600 }
    })

    test('10-10 0x5A: hasTimer = 2 still reads the u32 timer', function()
        handler(nil, msg)
        assert(msg.consumed(), 'bytes left over or missing')
    end)
    test('10-10 0x5A: opens the window; help icon = 2 shows it', function()
        eq(controller.ui:isVisible(), true, 'window visible')
        eq(controller.ui.content.hint:isExplicitlyVisible(), true, 'help icon')
    end)
    test('10-10 0x5A: the amount is signed', function()
        local cards = controller.ui.content.area.list:getChildren()
        eq(#cards, 1, 'cards')
        eq(cards[1].amount:getText(), '+-5 x', 'amount')
    end)
    test('10-10 0x5A: needsConfirmation = 2 does not ask (client.exe 140676940 reads it as == 1)', function()
        local sent = {}
        local root = g_ui.getRootWidget()
        local before = root:getChildCount()
        withStubs(g_game, {
            getProtocolGame = function() return { send = function(_, out) sent[#sent + 1] = out end } end
        }, function()
            controller:claim(0)
        end)
        eq(#sent, 1, 'claim sent directly')
        eq(root:getChildCount(), before, 'no confirmation window')
    end)
    controller:close()
end

local function run(finish)
    g_game.setClientVersion(g_game.getFixedClientVersion())
    g_game.setProtocolVersion(1540)
    modules.client_locales.setLocale('en')

    local suites = {
        { 'team finder', testTeamList },
        { 'combat controls', testCombatControls },
        { 'battle resize', testBattleResize },
        { 'exiva', testExiva },
        { 'quick loot', testQuickLoot },
        { 'cyclopedia handlers', testCyclopediaHandlers },
        { 'calendar', testCalendar }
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

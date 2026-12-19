-- Phase 5 (audit 2026-12-17), group cyclopedia_analisadores_topo. No server needed.
--   08-19  Cyclopedia balance: one 0xED (preyRequest) when the window opens, none per tab and none per second;
--          a change of free capacity asks again after 500 ms, one request at a time, only while visible
--          (TibiaCurrentBalanceView.qml has no polling)
--   08-29  Boss Slots: one pending 0xAF refresh at a time, cancelled when the window closes
--   13-21  analysers: the empty 5 s party check is gone; ControllerAnalyser:stopEvent and stopAnalyserEvents
--   14-27  top menu: fpsEvent cancelled in terminate()
--   powershell -File tools\run_lua_tests.ps1 -Suite fase5_cyclopedia_analisadores_topo
-- Each result goes to the log as "LUATEST PASS|FAIL <name>".

local passed, failed = 0, 0
local function report(name, ok, detail)
    if ok then passed = passed + 1; g_logger.info('LUATEST PASS ' .. name)
    else failed = failed + 1; g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(detail or '')) end
end
local function test(name, fn)
    local ok, err = pcall(fn)
    report(name, ok, err)
end
local function eq(a, b, label)
    if a ~= b then error((label or 'value') .. ': expected ' .. tostring(b) .. ', got ' .. tostring(a), 2) end
end
local function source(path)
    local ok, text = pcall(g_resources.readFileContents, path)
    assert(ok and text, 'cannot read ' .. path)
    return text
end
-- body of "function <name>(" up to the next top level "end"
local function functionBody(text, header)
    local start = text:find(header, 1, true)
    assert(start, 'function not found: ' .. header)
    local stop = text:find('\nend', start, true)
    return text:sub(start, stop)
end
local function handlerCount(value)
    if type(value) == 'function' then return 1 end
    if type(value) == 'table' then return #value end
    return 0
end

local steps = {}
local function step(fn) steps[#steps + 1] = fn end
local function wait() step(function() end) end

-- stubs of g_game while the balance tests run (restored at the end)
local saved = {}
local prey, bossSlots = 0, 0
local function stubGame()
    saved.isOnline, saved.preyRequest, saved.requestBossSlootInfo = g_game.isOnline, g_game.preyRequest,
        g_game.requestBossSlootInfo
    g_game.isOnline = function() return true end
    g_game.preyRequest = function() prey = prey + 1 end
    g_game.requestBossSlootInfo = function() bossSlots = bossSlots + 1 end
end
local function restoreGame()
    if saved.isOnline then
        g_game.isOnline, g_game.preyRequest, g_game.requestBossSlootInfo = saved.isOnline, saved.preyRequest,
            saved.requestBossSlootInfo
        saved = {}
    end
end
local function handlerList(value)
    if type(value) == 'function' then return { value } end
    if type(value) == 'table' then return value end
    return {}
end
local function contains(list, fn)
    for _, v in ipairs(list) do
        if v == fn then return true end
    end
    return false
end

local cyclo, C, ui, baseHandlers, balanceHandler, rootWasHidden
-- calls only the handler of the Cyclopedia (the other modules expect a real player)
local function fireCapacity()
    if balanceHandler then balanceHandler(nil, 100) end
end

-- 08-19: source checks
step(function()
    cyclo = modules.game_cyclopedia
    C = cyclo and cyclo.Cyclopedia
    local text = source('/modules/game_cyclopedia/game_cyclopedia.lua')
    test('08-19 SelectWindow no longer asks the balance on each tab', function()
        local body = functionBody(text, 'function SelectWindow(')
        assert(not body:find('requestBalances', 1, true), 'SelectWindow still calls requestBalances')
    end)
    test('08-19 no cycleEvent left in the balance watcher', function()
        local body = functionBody(text, 'local function watchBalances(')
        assert(not body:find('cycleEvent', 1, true), 'watchBalances still polls')
        assert(body:find('onFreeCapacityChange', 1, true), 'watchBalances listens to the free capacity')
    end)
    test('08-19 game_blessing still finds Cyclopedia.watchBalances', function()
        assert(C, 'game_cyclopedia not loaded')
        eq(type(C.watchBalances), 'function', 'watchBalances')
        eq(type(C.stopWatchingBalances), 'function', 'stopWatchingBalances')
        assert(source('/modules/game_blessing/blessing.lua'):find('Cyclopedia.watchBalances()', 1, true),
            'blessing.lua call')
    end)
    test('08-19 a changed Bestiary entry asks the balance again (charm points)', function()
        eq(type(C.scheduleBalanceRefresh), 'function', 'scheduleBalanceRefresh')
        local body = functionBody(source('/modules/game_cyclopedia/tab/bestiary/bestiary.lua'),
            'function Cyclopedia.onBestiaryEntryChanged(')
        assert(body:find('Cyclopedia.scheduleBalanceRefresh()', 1, true), 'onBestiaryEntryChanged call')
    end)
end)

-- 08-19: behaviour, one request on open and nothing per second
step(function()
    ui = cyclo and cyclo.controllerCyclopedia and cyclo.controllerCyclopedia.ui
    if not ui then
        report('08-19 Cyclopedia window loaded', false, 'controllerCyclopedia.ui is nil')
        return
    end
    -- the window lives in the game root panel, hidden on the login screen
    local root = modules.game_interface and modules.game_interface.getRootPanel and modules.game_interface.getRootPanel()
    if root and not root:isVisible() then
        rootWasHidden = root
        root:show()
    end
    stubGame()
    C.stopWatchingBalances()
    baseHandlers = handlerCount(LocalPlayer.onFreeCapacityChange)
    -- a copy: connect() adds to the same table, so the live list would already hold the new handler
    local before = {}
    for _, fn in ipairs(handlerList(LocalPlayer.onFreeCapacityChange)) do table.insert(before, fn) end
    ui:show()
    prey = 0
    C.watchBalances()
    for _, fn in ipairs(handlerList(LocalPlayer.onFreeCapacityChange)) do
        if not contains(before, fn) then balanceHandler = fn end
    end
    test('08-19 opening asks the balance once (0xED)', function()
        eq(prey, 1, 'preyRequest on open')
        eq(handlerCount(LocalPlayer.onFreeCapacityChange), baseHandlers + 1, 'capacity handler connected')
        assert(balanceHandler, 'capacity handler found')
    end)
end)
wait(); wait(); wait() -- 1.2 s with the window open
step(function()
    if not ui then return end
    test('08-19 no polling: still one request after more than 1 s', function()
        eq(prey, 1, 'preyRequest after 1.2 s')
    end)
    -- two changes of capacity in a row give one request
    fireCapacity(); fireCapacity()
    test('08-19 capacity change waits 500 ms before asking', function()
        eq(prey, 1, 'no request right away')
    end)
end)
wait()
step(function()
    if not ui then return end
    test('08-19 two capacity changes in 500 ms: one request', function()
        eq(prey, 2, 'preyRequest after the debounce')
    end)
    -- a request just made: the next one waits until 1 s has passed since it
    C.requestBalances()
    fireCapacity()
end)
wait()
step(function()
    if not ui then return end
    test('08-19 no request within 1 s of the previous one', function()
        eq(prey, 3, 'preyRequest 800 ms after the previous request')
    end)
end)
step(function()
    if not ui then return end
    test('08-19 the held request goes once 1 s has passed', function()
        eq(prey, 4, 'preyRequest 1.2 s after the previous request')
    end)
    -- a changed Bestiary entry schedules the same request; closing the window cancels it
    C.scheduleBalanceRefresh()
    local pending = C._balanceEvent()
    cyclo.hide()
    test('08-19 closing cancels the pending request and drops the capacity handler', function()
        assert(pending, 'request pending before hide')
        assert(pending:isCanceled(), 'pending request cancelled by hide')
        eq(C._balanceEvent(), nil, 'no pending request')
        eq(handlerCount(LocalPlayer.onFreeCapacityChange), baseHandlers, 'handler disconnected')
        assert(not contains(handlerList(LocalPlayer.onFreeCapacityChange), balanceHandler), 'handler gone')
    end)
end)
wait()
step(function()
    if not ui then return end
    test('08-19 nothing is asked after the window closed', function()
        eq(prey, 4, 'preyRequest after hide')
        fireCapacity()
    end)
end)
wait()
step(function()
    if not ui then return end
    test('08-19 a capacity change with the window closed asks nothing', function()
        eq(prey, 4, 'preyRequest with the window hidden')
    end)
end)

-- 08-29: one pending 0xAF at a time
step(function()
    if not C then return end
    test('08-29 refreshBossSlots keeps one pending event', function()
        eq(type(C.cancelBossSlotsRefresh), 'function', 'cancelBossSlotsRefresh')
        C.refreshBossSlots()
        local first = C.bossSlotsRefreshEvent
        assert(first, 'event stored')
        C.refreshBossSlots()
        local second = C.bossSlotsRefreshEvent
        assert(second and second ~= first, 'a new event replaces the old one')
        assert(first:isCanceled(), 'the old one is cancelled')
        C.cancelBossSlotsRefresh()
        eq(C.bossSlotsRefreshEvent, nil, 'cleared')
        assert(second:isCanceled(), 'cancelled')
    end)
    test('08-29 closing the Cyclopedia cancels the pending refresh', function()
        C.refreshBossSlots()
        local event = C.bossSlotsRefreshEvent
        cyclo.hide()
        eq(C.bossSlotsRefreshEvent, nil, 'cleared by hide')
        assert(event:isCanceled(), 'cancelled by hide')
    end)
    restoreGame()
end)

-- 13-21: analysers
step(function()
    local an = modules.game_analyser
    test('13-21 the empty party check and its 5 s timer are gone', function()
        assert(an, 'game_analyser not loaded')
        eq(an.checkPartyMembersChange, nil, 'checkPartyMembersChange')
        eq(an.partyMemberCheckEvent, nil, 'partyMemberCheckEvent')
        local text = source('/modules/game_analyser/analyser.lua')
        assert(not text:find('checkPartyMembersChange', 1, true), 'still referenced in analyser.lua')
    end)
    test('13-21 ControllerAnalyser:stopEvent cancels the four timers', function()
        local CA = an.ControllerAnalyser
        assert(CA and CA.stopEvent, 'ControllerAnalyser:stopEvent')
        CA:startEvent()
        local events = {}
        for _, key in ipairs({ 'event250', 'event1000', 'event2000', 'eventGraph' }) do
            assert(CA[key], key .. ' started')
            events[key] = CA[key]
        end
        CA:stopEvent()
        for key, event in pairs(events) do
            eq(CA[key], nil, key .. ' cleared')
            assert(event:isCanceled(), key .. ' cancelled')
        end
    end)
    test('13-21 stopAnalyserEvents also cancels the Party Hunt timer', function()
        local P = an.PartyHuntAnalyser
        P.event = cycleEvent(function() end, 1000)
        local event = P.event
        an.ControllerAnalyser:startEvent()
        an.stopAnalyserEvents()
        eq(P.event, nil, 'PartyHuntAnalyser.event cleared')
        assert(event:isCanceled(), 'party timer cancelled')
        eq(an.ControllerAnalyser.event1000, nil, 'controller timers cleared')
    end)
    test('13-21 terminate and offlineAnalyser call stopAnalyserEvents', function()
        local text = source('/modules/game_analyser/analyser.lua')
        assert(functionBody(text, 'function terminate('):find('stopAnalyserEvents()', 1, true), 'terminate')
        assert(functionBody(text, 'function offlineAnalyser('):find('stopAnalyserEvents()', 1, true), 'offlineAnalyser')
    end)
end)

-- 14-27: top menu
step(function()
    test('14-27 terminate of the top menu cancels fpsEvent', function()
        local body = functionBody(source('/modules/client_topmenu/topmenu.lua'), 'function terminate(')
        assert(body:find('removeEvent(fpsEvent)', 1, true), 'removeEvent(fpsEvent)')
        assert(body:find('fpsEvent = nil', 1, true), 'fpsEvent = nil')
    end)
end)

step(function()
    restoreGame()
    if rootWasHidden then rootWasHidden:hide() end
    g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
    g_app.exit()
end)

function init()
    local i = 0
    local function nextStep()
        i = i + 1
        if steps[i] then
            local ok, err = pcall(steps[i])
            if not ok then
                restoreGame()
                report('step ' .. i, false, err)
            end
            scheduleEvent(nextStep, 400)
        end
    end
    scheduleEvent(nextStep, 3000)
end

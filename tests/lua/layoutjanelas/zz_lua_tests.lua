-- Saved layout of the mini windows (open windows, panel, order, height, minimized and side panels), one per character:
-- logout and login, another character, a character without a record and the language change in game.
--   powershell -File tools\run_lua_tests.ps1 -Suite layoutjanelas
-- A record without packets is played as the session; nothing here talks to a real server. The language change loads this
-- module again, so the state stays in _G.
_G.zzLayout = _G.zzLayout or { step = 0, passed = 0, failed = 0, char = 'Layout Alice' }
local state = _G.zzLayout
local RECORD = 'records/zz_layout.txt'

local function test(name, fn)
    local ok, err = pcall(fn)
    if ok then state.passed = state.passed + 1; g_logger.info('LUATEST PASS ' .. name)
    else state.failed = state.failed + 1; g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(err)) end
end
local function eq(a, b, label)
    if a ~= b then error((label or 'value') .. ':\n expected ' .. tostring(b) .. '\n got      ' .. tostring(a), 2) end
end
local function b8(v) return string.char(v % 256) end
local function b16(v) return b8(v) .. b8(math.floor(v / 256)) end
local PANELS = { 'gameLeftExtraPanel', 'gameLeftPanel', 'gameRightExtraPanel', 'gameRightPanel' }
-- a side panel, or a mini window in one of them (other widgets have the same ids)
local function find(id)
    local root = modules.game_interface.getRootPanel()
    for _, panelId in ipairs(PANELS) do
        local panel = root:getChildById(panelId)
        if panelId == id then return panel end
        local window = panel:getChildById(id)
        if window then return window end
    end
end

-- "panel: window height-or-min, ..." of the open windows, top to bottom
local function layout()
    local out = {}
    for _, id in ipairs(PANELS) do
        local names = {}
        local panel = find(id)
        for _, child in ipairs(panel:getChildren()) do
            if child:getClassName() == 'UIMiniWindow' and child:isExplicitlyVisible() then
                names[#names + 1] = child:getId() .. ' ' .. (child:isOn() and 'min' or child:getHeight())
            end
        end
        out[#out + 1] = id .. (panel:isOn() and '' or '(closed)') .. ': ' .. table.concat(names, ', ')
    end
    return table.concat(out, ' | ')
end
local function saved(char, id) return ((g_settings.getNode('CharMiniWindows') or {})[char] or {})[id] or {} end
-- what dragging does: another panel and position, saved
local function move(id, panelId, index)
    local window, panel = find(id), find(panelId)
    window:setParent(panel)
    if index then panel:moveChildToIndex(window, index) end
    window:saveParent(panel)
    panel:saveChildren()
end
local function resize(id, height)
    find(id):setHeight(height)
    find(id):setSettings({ height = height })
end
local function login(char)
    state.char = char
    local file = assert(io.open(RECORD, 'w'))
    file:write('< 100 000F\n< 200000 1D\n')
    file:close()
    g_game.playRecord('zz_layout.txt')
end
local function logout() g_game.forceLogout() end
local function openContainer(id)
    ProtocolGame.create():parseTestBuffer(b8(0x6E) .. b8(id) .. b16(2854) .. b8(0) .. b16(8) .. 'backpack' .. b8(20) ..
        b8(0) .. b8(0) .. b8(1) .. b8(0) .. b16(0) .. b16(0) .. b8(0) .. b8(0) .. b8(0) .. b8(1) .. b8(1))
end
local function buttonsInSync()
    for _, pair in ipairs({
        { 'skillWindow', modules.game_skills.skillsButton }, { 'battleWindow', modules.game_battle.battleButton },
        { 'unjustifiedPointsWindow', modules.game_unjustifiedpoints.unjustifiedPointsButton },
        { 'imbuementTracker', modules.game_imbuementtracker.imbuementTrackerButton } }) do
        local window = find(pair[1])
        if pair[2] then
            eq(pair[2]:isOn(), window ~= nil and window:isExplicitlyVisible(), pair[1] .. ' button')
        end
    end
end

local WAIT = 'wait'
local steps = {
    function()
        g_minimap.saveOtmm = function() end -- the explored minimap of the user stays as it is
        g_game.getCharacterName = function() return state.char end
        g_game.setClientVersion(g_game.getFixedClientVersion())
        if EnterGame and EnterGame.hide then EnterGame.hide() end
        for _, node in ipairs({ 'CharMiniWindows', 'CharSidePanels', 'CharBattleLists' }) do g_settings.remove(node) end
        -- default name saved in another language by an older client
        g_settings.mergeNode('BattleList', { customName = 'Lista de Batalha' })
        g_settings.mergeNode('BattleList_0', { customName = 'Lista de Batalha' })
        login('Layout Alice')
    end,
    WAIT, WAIT,
    function()
        test('simulated session', function() eq(g_game.isOnline(), true) end)
        state.first = layout()
        g_logger.info('LUATEST INFO new character ' .. state.first)
        for _, option in ipairs({ 'showLeftPanel', 'showLeftExtraPanel' }) do
            modules.client_options.setOption(option, true)
        end
        modules.client_options.setOption('showRightExtraPanel', true)
        for _, id in ipairs({ 'skillWindow', 'battleWindow', 'vipWindow' }) do
            local window = find(id)
            if window and not window:isExplicitlyVisible() then window:open() end
        end
    end,
    function()
        modules.game_unjustifiedpoints.toggle()
        modules.game_imbuementtracker.toggle()
        modules.game_analyser.toggle()
        modules.game_analyser.toggleAnalysers('lootButton')
        modules.game_analyser.togglePartyHuntAnalyser() -- opens and closes
        modules.game_analyser.togglePartyHuntAnalyser()
        LocalPlayer.isPremium = function() return true end
        modules.game_battle.openSecondaryBattleList()
        openContainer(0)
        -- the trackers go one by one to the extra panel, so that no window is closed for want of room
        modules.game_questlog.questLogController:toggleMiniWindowsTracker()
        move('QuestLogTracker', 'gameRightExtraPanel')
        modules.game_cyclopedia.Cyclopedia.toggleBestiaryTracker()
        move('BestiaryTracker', 'gameRightExtraPanel')
        modules.game_cyclopedia.Cyclopedia.toggleBosstiaryTracker()
        move('BosstiaryTracker', 'gameRightExtraPanel', 1)
        modules.game_taskboard.TaskBoardController:toggleTracker()
        move('taskboardKillTracker', 'gameRightExtraPanel')
    end,
    function()
        move('skillWindow', 'gameLeftPanel')
        move('container0', 'gameLeftPanel', 1)
        move('battleWindow_1', 'gameLeftExtraPanel')
        move('unjustifiedPointsWindow', 'gameLeftExtraPanel', 1)
        resize('skillWindow', 150)
        find('imbuementTracker'):minimize()
    end,
    -- longer than the 3 s of the restoration
    WAIT, WAIT,
    function()
        state.alice = layout()
        g_logger.info('LUATEST INFO layout of the first character ' .. state.alice)
        test('what the player opened is on the screen', function()
            for _, id in ipairs({ 'skillWindow 150', 'container0', 'battleWindow_1', 'unjustifiedPointsWindow',
                'imbuementTracker min', 'analyser', 'QuestLogTracker', 'BestiaryTracker', 'BosstiaryTracker',
                'taskboardKillTracker' }) do
                assert(state.alice:lower():find(id:lower(), 1, true), id .. ' missing in ' .. state.alice)
            end
            buttonsInSync()
        end)
        g_app.doScreenshot('wtest_layout_before.png')
        logout()
    end,
    WAIT,
    function()
        test('logged out, layout kept in the settings and on the disk', function()
            eq(g_game.isOnline(), false, 'online')
            eq(saved('Layout Alice', 'skillWindow').parentId, 'gameLeftPanel', 'skills panel')
            eq(tonumber(saved('Layout Alice', 'skillWindow').height), 150, 'skills height')
            local text = g_resources.readFileContents('/config.otml')
            assert(text:find('Layout Alice', 1, true), 'not in config.otml')
        end)
        login('Layout Alice')
    end,
    function() openContainer(0) end,
    WAIT,
    function()
        test('logout and login: same windows, panels, order, heights', function() eq(layout(), state.alice) end)
        test('buttons follow the windows', buttonsInSync)
        g_app.doScreenshot('wtest_layout_after.png')
        logout()
    end,
    WAIT,
    function() login('Layout Bob') end,
    WAIT, WAIT,
    function()
        test('a character without a record starts with the default windows, not with those of the other', function()
            local windows = layout()
            for _, id in ipairs({ 'battleWindow_1', 'imbuementTracker', 'unjustifiedPointsWindow', 'analyser', 'Tracker' }) do
                assert(not windows:lower():find(id:lower(), 1, true), id .. ' open in ' .. windows)
            end
            buttonsInSync()
        end)
        modules.client_options.setOption('showLeftExtraPanel', false)
        modules.client_options.setOption('showLeftPanel', true)
        find('battleWindow'):open()
        find('skillWindow'):close()
    end,
    function()
        move('battleWindow', 'gameLeftPanel', 1)
        resize('battleWindow', 200)
    end,
    function() state.bob = layout(); logout() end,
    WAIT,
    function() login('Layout Alice') end,
    function() openContainer(0) end,
    WAIT,
    function()
        test('back to the first character: its own layout and side panels', function() eq(layout(), state.alice) end)
        logout()
    end,
    WAIT,
    function() login('Layout Bob') end,
    WAIT, WAIT,
    function()
        test('back to the second character: its own layout and side panels', function() eq(layout(), state.bob) end)
        logout()
    end,
    WAIT,
    function()
        -- the record of the reported case: a window saved below others that are not there any more
        local all = g_settings.getNode('CharMiniWindows')
        all['Layout Bob'].unjustifiedPointsWindow = { parentId = 'gameLeftPanel', index = 9, closed = false }
        g_settings.setNode('CharMiniWindows', all)
        login('Layout Bob')
    end,
    WAIT, WAIT,
    function()
        test('a saved position with a gap still shows the window', function()
            local window = find('unjustifiedPointsWindow')
            assert(window, 'not on the screen')
            eq(window:isExplicitlyVisible(), true, 'visible')
            eq(window:getParent():getId(), 'gameLeftPanel', 'panel')
        end)
        logout()
    end,
    WAIT,
    function() login('Layout Alice') end,
    function() openContainer(0) end,
    WAIT, WAIT,
    function()
        test('ready for the language change', function() eq(layout(), state.alice) end)
        state.locale = modules.client_locales.getCurrentLocale().name
        modules.client_locales.changeLocale(state.locale == 'pt' and 'en' or 'pt')
    end,
    WAIT, WAIT, WAIT, WAIT,
    function()
        test('language changed in game: still online, same layout', function()
            assert(modules.client_locales.getCurrentLocale().name ~= state.locale, 'language')
            eq(g_game.isOnline(), true, 'online')
            eq(layout(), state.alice)
        end)
        test('language changed in game: buttons follow the windows', buttonsInSync)
        test('language changed in game: default names of the battle lists in the new language', function()
            for id, instance in pairs(modules.game_battle.getBattleListInstances()) do
                eq(instance:getName(), tr('Battle List'), 'list ' .. id)
                eq(instance.window.captionText or tr('Battle List'), tr('Battle List'), 'caption ' .. id)
            end
            modules.game_battle.getBattleListInstances()[1]:setName('Bosses')
        end)
        g_app.doScreenshot('wtest_layout_locale.png')
        logout()
    end,
    WAIT,
    function() login('Layout Alice') end,
    function() openContainer(0) end,
    WAIT,
    function()
        test('login after the language change: same layout', function() eq(layout(), state.alice) end)
        test('name given by the player to a battle list comes back', function()
            eq(modules.game_battle.getBattleListInstances()[1]:getName(), 'Bosses')
        end)
        -- closed by the player: it stays closed
        find('skillWindow'):close()
        find('battleWindow_1').closeButton:onClick()
        logout()
    end,
    WAIT,
    function() login('Layout Alice') end,
    WAIT, WAIT,
    function()
        test('windows closed by the player stay closed', function()
            local windows = layout()
            assert(not windows:find('skillWindow', 1, true) and not windows:find('battleWindow_1', 1, true), windows)
        end)
        os.remove(RECORD)
        g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', state.passed, state.failed))
        g_app.exit()
    end,
}

function init()
    local function nextStep()
        state.step = state.step + 1
        local step = steps[state.step]
        if not step then return end
        -- before the step: the language change unloads this module inside it
        state.event = scheduleEvent(nextStep, 700)
        if step ~= WAIT then
            local ok, err = pcall(step)
            if not ok then test('step ' .. state.step, function() error(err) end) end
        end
    end
    removeEvent(state.event)
    state.event = scheduleEvent(nextStep, state.step == 0 and 3000 or 700)
end

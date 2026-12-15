-- Special conditions offline tests: 0xA2 and 0xA9 through the C++ reader, the filter shared by the map and the
-- status bars, icons, texts and the list of the HUD options page (docs/funcionalidades/hud/analise.md), no server.
--   powershell -File tools\run_lua_tests.ps1 -Suite hud

local passed, failed = 0, 0
local function report(name, ok, detail)
    if ok then passed = passed + 1; g_logger.info('LUATEST PASS ' .. name)
    else failed = failed + 1; g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(detail or '')) end
end
local function test(name, fn) report(name, pcall(fn)) end
local function eq(a, b, label)
    if a ~= b then error((label or 'value') .. ': expected ' .. tostring(b) .. ', got ' .. tostring(a), 2) end
end

local options = modules.client_options
local hud = modules.game_healthcircle.ConditionsHUD
local pill = modules.game_healthcircle.StatusIconBar
local protocol = ProtocolGame.create()
local steps = {}
local function step(fn) steps[#steps + 1] = fn end

local function b8(v) return string.char(v % 256) end
local function states(bits, taint)
    local low = 0
    for _, bit in ipairs(bits) do low = low + 2 ^ bit end
    local out = b8(0xA2)
    for _ = 1, 8 do out = out .. b8(low); low = math.floor(low / 256) end
    protocol:parseTestBuffer(out .. b8(taint or 0))
end

local function barPanel() return modules.game_inventory.getIconsPanelOn() end
local function ids(panel)
    local out = {}
    for _, icon in ipairs(panel:getChildren()) do out[#out + 1] = icon:getId():gsub('^condition_', '') end
    return table.concat(out, ' ')
end
local function frame(id)
    local icon = barPanel():getChildById('condition_' .. id) or barPanel():getChildById(id)
    assert(icon, id .. ' missing')
    return icon:getImageSource():match('player%-state%-(.*)') .. ' ' .. icon:getImageClip().x / 9
end
local function onMap()
    local out = {}
    for _, entry in ipairs(hud.getActiveConditions('hud')) do out[#out + 1] = entry.condition.id:gsub('^condition_', '') end
    return table.concat(out, ' ')
end

local saved, online
-- skull, emblem and food have no Lua setter: the reading is replaced in this player and the event is sent
local fake = { skull = 0, emblem = 0, food = 100 }
local function setPlayer(field, value)
    fake[field] = value
    local event = ({ skull = 'onSkullChange', emblem = 'onEmblemChange', food = 'onRegenerationChange' })[field]
    signalcall(LocalPlayer[event], g_game.getLocalPlayer(), value)
end
local function reset(showInHud, showInBar)
    local settings = hud.settings
    settings.ordered, settings.visibleHud, settings.visibleBar = {}, {}, {}
    settings.showInHud, settings.showInBar = showInHud ~= false, showInBar ~= false
    hud.refresh()
end

step(function()
    g_game.setClientVersion(g_game.getFixedClientVersion())
    if EnterGame and EnterGame.hide then EnterGame.hide() end
    modules.game_interface.show()
    -- the local player only exists while a login is under way; this machine refuses the connection
    g_game.loginWorld('a', 'b', 'Test', '127.0.0.1', 1, 'Tester', '', '', '')
    online = g_game.isOnline
    g_game.isOnline = function() return true end
    saved = hud.settings
    hud.settings = {}
    hud.saveSettings = function() end
    local player = g_game.getLocalPlayer()
    player.getSkull = function() return fake.skull end
    player.getEmblem = function() return fake.emblem end
    player.getRegenerationTime = function() return fake.food end
    reset()
end)

step(function()
    test('36 conditions, official order', function()
        local list = hud.getOrderedConditions()
        eq(#list, 36, 'count')
        eq(list[1].name, 'Anniversary Calendar', 'first')
        eq(list[12].name, "Monk's Virtue bonus", '12th')
        eq(list[36].name, 'Hungry', 'last')
    end)
    test('0xA2: icon of each bit in the bar', function()
        states({ 0, 28, 29, 30 })
        eq(ids(barPanel()), 'anniversary poisoned powerless mentored', 'ids')
        eq(frame('powerless'), 'flags 28', 'powerless'); eq(frame('mentored'), 'flags 29', 'virtue')
        eq(frame('anniversary'), 'flags 30', 'anniversary')
        states({})
        eq(ids(barPanel()), '', 'empty')
    end)
    test('protection zone block hides the logout block, bar and map', function()
        states({ 7 }); eq(ids(barPanel()), 'logout_block', 'alone')
        hud.settings.visibleHud = { condition_logout_block = true, condition_RedSwords = true }
        states({ 7, 13 })
        eq(ids(barPanel()), 'RedSwords', 'bar'); eq(onMap(), 'RedSwords', 'map')
        reset()
    end)
    test('one magic shield for both bits', function()
        states({ 4 }); eq(frame('NewManaShield'), 'flags 4', 'old'); eq(onMap(), 'NewManaShield', 'map')
        states({ 4, 26 }); eq(ids(barPanel()), 'NewManaShield', 'both'); eq(frame('NewManaShield'), 'flags 26', 'new')
    end)
    test("Goshnar's Taint: one icon, frame and penalties of the level", function()
        states({ 23 })
        eq(frame('curse'), 'flags 23', 'third')
        local _, lines = barPanel():getFirstChild():getTooltip():gsub('%- ', '')
        eq(lines, 3, 'penalties')
    end)
    test("last byte of 0xA2: Bakragore's Taint", function()
        for level = 1, 9 do
            states({}, level)
            eq(frame('taints'), 'flags-rotten-blood ' .. level - 1, 'level ' .. level)
        end
        local text = barPanel():getFirstChild():getTooltip():gsub('\n', ' ')
        assert(text:find('21%', 1, true) and text:find('9.375%', 1, true), text)
        states({}, 0); eq(ids(barPanel()), '', 'none')
    end)
    test('0xA9: resting area, bar and map', function()
        hud.settings.visibleHud = { condition_restingarea = true }
        protocol:parseTestBuffer(b8(0xA9) .. b8(1))
        eq(frame('restingarea'), 'flags-client 0', 'bar'); eq(onMap(), 'restingarea', 'map')
        assert(barPanel():getFirstChild():getTooltip() ~= '', 'tooltip')
        protocol:parseTestBuffer(b8(0xA9) .. b8(0))
        eq(ids(barPanel()), '', 'left'); reset()
    end)
    test('skulls, guild war and hunger', function()
        for skull = 1, 6 do
            setPlayer('skull', skull)
            eq(barPanel():getFirstChild():getImageClip().x / 9, skull - 1, 'skull ' .. skull)
        end
        setPlayer('skull', 0); setPlayer('emblem', EmblemGreen); eq(frame('emblem'), 'guildwar-flag 0', 'war')
        setPlayer('emblem', 0); setPlayer('food', 0); eq(frame('hungry'), 'flags-client 1', 'hungry')
        setPlayer('food', 100); eq(ids(barPanel()), '', 'fed')
    end)
end)

step(function()
    local panel = options.panels.interfaceHUD
    local list = panel:recursiveGetChildById('conditionsList')
    hud.setupHudList()
    test('Show in Bar: row, column and back', function()
        states({ 0, 1 })
        local poison = list:getChildById('condition_poisoned').showInBarCheckBox
        poison:setChecked(false); eq(ids(barPanel()), 'burning', 'row off'); eq(onMap(), 'poisoned burning', 'map kept')
        local master = panel:recursiveGetChildById('barMasterCheckBox')
        master:setChecked(false); eq(ids(barPanel()), '', 'column off')
        hud.setupHudList()
        eq(list:getChildById('condition_burning').showInBarCheckBox:isChecked(), true, 'row mark kept')
        master:setChecked(true); poison = list:getChildById('condition_poisoned').showInBarCheckBox
        poison:setChecked(true); eq(ids(barPanel()), 'poisoned burning', 'back')
    end)
    test('Show in HUD: column off hides the map only', function()
        local master = panel:recursiveGetChildById('hudMasterCheckBox')
        master:setChecked(false); eq(onMap(), '', 'map'); eq(ids(barPanel()), 'poisoned burning', 'bar')
        master:setChecked(true)
    end)
    test('order of the list is the order of the icons', function()
        list:focusChild(list:getChildById('condition_burning'), MouseFocusReason)
        panel:recursiveGetChildById('upButton'):onClick()
        eq(ids(barPanel()), 'burning poisoned', 'bar'); eq(onMap(), 'burning poisoned', 'map')
        reset(); hud.setupHudList()
    end)
    test('names and texts: translated, no other server, no broken format', function()
        local translated = modules.client_locales.getCurrentLocale().name ~= 'pt'
        for _, condition in ipairs(SpecialConditions.list) do
            local text = SpecialConditions.getDescription(condition)
            assert(#text > 40 and not text:find('Rubin') and not text:find('%%%%'), condition.id)
            assert(translated or tr(condition.description) ~= condition.description:gsub('%%%%', '%%'), condition.id .. ' untranslated')
            assert(translated or tr(condition.name) ~= condition.name or condition.name == 'Hungry', condition.name .. ' untranslated')
        end
        for _, bit in ipairs({ 16, 17, 18 }) do
            states({ bit }); assert(barPanel():getFirstChild():getTooltip():find('(', 1, true), 'hex ' .. bit)
        end
    end)
    states({ 0, 1, 2, 5, 6, 28, 29, 30 }, 6)
end)
step(function()
    test('icons fit the vertical and the horizontal bars', function()
        for _, style in ipairs({ 'compact', 'default', 'large', 'parallel' }) do
            for _, side in ipairs({ 'top', 'bottom', 'left', 'right' }) do
                modules.game_interface.updateStatsBar(style, side)
                eq(barPanel():getChildCount(), 9, style .. ' ' .. side)
            end
        end
        modules.game_interface.updateStatsBar('default', 'top')
    end)
end)
step(function() end)
step(function()
    if EnterGame and EnterGame.hide then EnterGame.hide() end
    local list = pill.getPanel()
    test('map list: 6 icons and the dots, clicks go through', function()
        eq(list:isVisible(), true, 'visible'); eq(list:getChildCount(), 8, 'backdrop, icons and dots')
        eq(list:getChildByIndex(8):getId(), 'dots', 'dots'); eq(list:getChildByIndex(2):isPhantom(), true, 'phantom')
        eq(list:getWidth() < list:getHeight(), true, 'size')
    end)
end)
step(function() g_app.doScreenshot('wtest_hud_game.png') end)
step(function()
    options.toggle()
    local tab = options.controller.ui.optionsTabBar:getChildByIndex(2)
    tab.Button:onClick(); tab:getChildById('1').Button:onClick()
end)
step(function()
    g_app.doScreenshot('wtest_hud_page.png')
    local list = options.panels.interfaceHUD:recursiveGetChildById('conditionsList')
    g_tooltip.display(list:getChildById('condition_curse'):getTooltip())
    list:ensureChildVisible(list:getChildById('condition_hungry'))
end)
step(function() g_app.doScreenshot('wtest_hud_list.png') end)
step(function()
    hud.settings = saved
    states({})
    g_game.isOnline = online
    g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
    g_app.exit()
end)

function init()
    local i = 0
    local function nextStep()
        i = i + 1
        if steps[i] then
            local ok, err = pcall(steps[i])
            if not ok then report('step ' .. i, false, err) end
            scheduleEvent(nextStep, 500)
        end
    end
    scheduleEvent(nextStep, 3000)
end

-- HUD on the map offline tests: the boxes of the own character and of the other creatures (docs/funcionalidades/hud/
-- analise.md), with a simulated session, so the map is really drawn. No server.
--   powershell -File tools\run_lua_tests.ps1 -Suite hudmap
-- The captures wtest_hudmap_*.png show the map of each case; the pixels are checked by eye.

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
local map = modules.game_interface.getMapPanel()
local RECORD = 'records/zz_hudmap.txt'
local HERE = { x = 1000, y = 1000, z = 7 }
local OWN = { 'playerHudEnabled', 'playerHudShowBars', 'playerShowName', 'playerShowHealth', 'displayMana',
    'playerShowMarks', 'displayHarmony' }
local OTHERS = { 'creatureHudEnabled', 'displayNames', 'displayHealth', 'creatureShowMarks', 'creatureShowNpcIcon' }
local protocol
local steps = {}
local function step(fn) steps[#steps + 1] = fn end
local function shot(name) step(function() g_app.doScreenshot('wtest_hudmap_' .. name .. '.png') end) end

local function b8(v) return string.char(v % 256) end
local function b16(v) return b8(v) .. b8(math.floor(v / 256)) end
local function b32(v) return b16(v % 65536) .. b16(math.floor(v / 65536)) end

local id = 100
-- 0x6A with a creature not known yet
local function creature(dx, dy, kind, name, marks)
    marks, id = marks or {}, id + 1
    local master = kind == 3 and b32(id - 1) or ''
    protocol:parseTestBuffer(b8(0x6A) .. b16(HERE.x + dx) .. b16(HERE.y + dy) .. b8(HERE.z) .. b8(1) .. b16(0x61) ..
        b32(0) .. b32(id) .. b8(kind) .. master .. b16(#name) .. name .. b8(70) .. b8(2) ..
        b16(128) .. b8(1) .. b8(2) .. b8(3) .. b8(4) .. b8(0) .. b16(0) .. b8(0) .. b8(0) .. b16(100) ..
        (marks.icon and b8(1) .. b8(marks.icon) .. b8(0) .. b16(3) or b8(0)) ..
        b8(marks.skull or 0) .. b8(marks.shield or 0) .. b8(marks.emblem or 0) .. b8(kind) .. master ..
        (kind == 0 and b8(1) or '') .. b8(marks.npc or 0) .. b8(255) .. b8(0) .. b8(1))
    return g_map.getCreatureById(id)
end

local function set(values)
    for _, list in ipairs({ OWN, OTHERS }) do
        for _, key in ipairs(list) do options.setOption(key, values[key] ~= false) end
    end
end
local function flags() return map:getHudFlags(true), map:getHudFlags(false) end
local function box(key) return options.panels.interfaceHUD:recursiveGetChildById(key) end

step(function()
    g_minimap.saveOtmm = function() end -- the explored minimap of the user stays as it is
    g_game.setClientVersion(g_game.getFixedClientVersion())
    if EnterGame and EnterGame.hide then EnterGame.hide() end
    local file = assert(io.open(RECORD, 'w'))
    file:write('< 100 000F\n< 200000 1D\n')
    file:close()
    g_game.playRecord('zz_hudmap.txt')
end)
step(function() end)
step(function()
    os.remove(RECORD)
    test('simulated session', function() eq(g_game.isOnline(), true, 'online') end)
    protocol = ProtocolGame.create()
    for x = -10, 10 do for y = -8, 8 do
        g_map.addThing(Item.create(4515, 1), { x = HERE.x + x, y = HERE.y + y, z = HERE.z }, 0)
    end end
    creature(0, 0, 0, 'Player', { skull = 3, shield = 4, emblem = 1 })
    test('the own character is the local player', function() eq(g_map.getCreatureById(id), g_game.getLocalPlayer(), 'id') end)
    map:followCreature(g_game.getLocalPlayer())
    creature(-3, -2, 0, 'Knight', { skull = 4, shield = 3, emblem = 2 })
    creature(3, -2, 1, 'Dragon', { icon = 1 })
    creature(-3, 2, 2, 'Merchant', { npc = 2 })
    creature(3, 2, 3, 'Summon')
    local player = g_game.getLocalPlayer()
    player:setHealth(600, 1000); player:setMana(400, 1000); player:setManaShield(300, 600)
    protocol:parseTestBuffer(b8(0x9F) .. b8(1) .. b32(0) .. b8(5) .. b8(0) .. b16(0) .. b8(0))
    protocol:parseTestBuffer(b8(0xC1) .. b8(0) .. b8(3))
    protocol:parseTestBuffer(b8(0xC1) .. b8(1) .. b8(1))
    set({})
end)

step(function()
    test('everything on', function() local own, others = flags(); eq(own, 4 + 8 + 16 + 32 + 64); eq(others, 4 + 8 + 64 + 128) end)
end)
shot('all')
step(function()
    set({ playerHudEnabled = false })
    test('own character off: creatures stay, arcs and conditions go', function()
        local own, others = flags(); eq(own, 0, 'own'); eq(others, 204, 'others')
        eq(modules.game_healthcircle.hudPanel:isVisible(), false, 'arcs')
        eq(box('playerShowName'):isEnabled(), false, 'line'); eq(box('playerShowName'):isChecked(), true, 'mark kept')
        eq(box('playerHudEnabled'):isEnabled(), true, 'first box'); eq(box('displayNames'):isEnabled(), true, 'other column')
    end)
end)
shot('own_off')
step(function()
    set({ creatureHudEnabled = false })
    test('other creatures off: own character stays', function()
        local own, others = flags(); eq(own, 124, 'own'); eq(others, 0, 'others')
        eq(modules.game_healthcircle.hudPanel:isVisible(), true, 'arcs')
        eq(box('creatureShowMarks'):isEnabled(), false, 'line')
    end)
end)
shot('others_off')
step(function() set({ displayHarmony = false, displayMana = false }) end)
shot('only_health')
step(function() g_game.getLocalPlayer():setManaShield(0, 0); set({ playerShowHealth = false }) end)
shot('no_shield')
step(function() g_game.getLocalPlayer():setManaShield(300, 600) end)
step(function()
    set({ playerShowHealth = false, displayNames = false, creatureShowNpcIcon = false })
    test('own health off keeps the mana; names of others only', function()
        local own, others = flags(); eq(own, 120, 'own'); eq(others, 68, 'others')
    end)
end)
shot('no_own_health')
step(function()
    set({ playerHudShowBars = false, playerShowMarks = false, creatureShowMarks = false, displayHealth = false })
    test('Show Bars off keeps name and arcs', function()
        local own, others = flags(); eq(own, 8, 'own'); eq(others, 136, 'others')
        eq(modules.game_healthcircle.hudPanel:isVisible(), true, 'arcs')
    end)
end)
shot('no_bars_marks')
step(function()
    set({ playerShowName = false, playerShowHealth = false, displayMana = false, displayHarmony = false, playerShowMarks = false })
    test('nothing chosen hides the arcs too', function() eq(modules.game_healthcircle.hudPanel:isVisible(), false) end)
    test('Reset brings the whole page back to the official defaults', function()
        local healthCircle = modules.game_healthcircle
        local conditions = healthCircle.ConditionsHUD
        set({ playerHudEnabled = false, creatureShowMarks = false, displayMana = false })
        options.setOption('playerHudArcSize', 'large'); options.setOption('playerHudArcDistance', 70)
        options.setOption('playerHudArcOpacity', 40); options.setOption('playerHudHarmonyLeft', false)
        box('showArcsCheckBox'):setChecked(true); box('experienceCheckBox'):setChecked(true)
        box('hudMasterCheckBox'):setChecked(true); box('barMasterCheckBox'):setChecked(false)
        local list = box('conditionsList')
        local first = list:getChildByIndex(1):getId()
        list:getChildByIndex(1).showInBarCheckBox:setChecked(false)
        list:focusChild(list:getChildByIndex(1), MouseFocusReason); conditions.moveSelected(1)
        box('chooseStatsBarPlacement'):setCurrentOptionByData('bottom'); box('chooseStatsBarDimension'):setCurrentOptionByData('large')
        box('showStatusBarsCheckBox'):setChecked(true)

        for _, widget in ipairs(options.panels.interfaceHUD:getChildren()) do
            if widget:getText() == tr('Reset') then widget:onClick() end
        end
        local own, others = flags(); eq(own, 124, 'own'); eq(others, 204, 'others')
        for key, value in pairs({ playerHudArcSize = 'default', playerHudArcDistance = 25, playerHudArcOpacity = 100, playerHudHarmonyLeft = true }) do
            eq(options.getOption(key), value, key)
        end
        for id, value in pairs({ showArcsCheckBox = false, healthCheckBox = false, experienceCheckBox = false, hudMasterCheckBox = false,
            barMasterCheckBox = true, showCustomStatusBarsCheckBox = true, showStatusBarsCheckBox = false }) do
            eq(box(id):isChecked(), value, id)
        end
        list = box('conditionsList')
        eq(list:getChildCount(), 36, 'rows'); eq(list:getChildByIndex(1):getId(), first, 'order')
        eq(list:getChildByIndex(1).showInBarCheckBox:isChecked(), true, 'row')
        eq(box('chooseStatsBarPlacement'):getCurrentOption().data, 'top', 'side'); eq(box('chooseStatsBarDimension'):getCurrentOption().data, 'default', 'style')
        box('showArcsCheckBox'):setChecked(true); box('hudMasterCheckBox'):setChecked(true)
    end)
    test('Ctrl+N goes through the four states, own character included', function()
        local seen = {}
        for i = 1, 4 do
            Keybind.defaultKeybinds['UI_Show/hide Creature Names and Bars'].callbacks[1].callback()
            local own, others = flags(); seen[i] = own .. '/' .. others
        end
        eq(table.concat(seen, ' '), '116/196 64/192 72/200 124/204')
    end)
end)
local circle = modules.game_healthcircle
local function arc(side) return circle.hudPanel:getChildById(side .. 'Arc') end
local function arcsOptions(size, distance, opacity, left)
    options.setOption('playerHudArcSize', size)
    options.setOption('playerHudArcDistance', distance)
    options.setOption('playerHudArcOpacity', opacity)
    options.setOption('playerHudHarmonyLeft', left)
end
local function shield(value) g_game.getLocalPlayer():setManaShield(value, 600) end

step(function()
    set({})
    shield(0)
    box('healthCheckBox'):setChecked(true); box('manaCheckBox'):setChecked(true); box('experienceCheckBox'):setChecked(false); box('skillCheckBox'):setChecked(false)
    arcsOptions('default', 25, 100, true)
    test('both arcs, same height and level', function()
        eq(arc('left'):isVisible(), true, 'left'); eq(arc('right'):isVisible(), true, 'right'); eq(arc('top'):isVisible(), false, 'top')
        eq(arc('left'):getHeight(), arc('right'):getHeight(), 'height'); eq(arc('left'):getY(), arc('right'):getY(), 'y')
    end)
end)
shot('arc_left')
step(function()
    arcsOptions('default', 25, 100, false)
    test('harmony side follows the option and the radios', function()
        eq(box('harmonyOnManaArc'):isChecked(), true, 'mana'); eq(box('harmonyOnHealthArc'):isChecked(), false, 'health')
        box('harmonyOnHealthArc'):onClick(); eq(options.getOption('playerHudHarmonyLeft'), true, 'click')
        box('harmonyOnManaArc'):onClick(); eq(options.getOption('playerHudHarmonyLeft'), false, 'click back')
    end)
end)
shot('arc_right')
step(function()
    shield(300)
    box('healthCheckBox'):setChecked(false)
    test('health arc off keeps mana and shield', function()
        eq(arc('left'):isVisible(), false, 'left'); eq(arc('right'):isVisible(), true, 'right')
    end)
end)
shot('arc_shield')
step(function()
    box('healthCheckBox'):setChecked(true)
    set({ displayHarmony = false })
    arcsOptions('small', 0, 20, true)
    test('small size, opacity never under 20', function()
        eq(math.floor(arc('left'):getOpacity() * 100 + 0.5), 20, 'opacity')
        options.setOption('playerHudArcOpacity', 5)
        eq(math.floor(arc('left'):getOpacity() * 100 + 0.5), 20, 'clamped')
        eq(arc('right'):getX() - arc('left'):getX() - arc('left'):getWidth() <= 1, true, 'distance 0 joins them')
    end)
end)
shot('arc_small')
step(function()
    set({})
    shield(0)
    box('experienceCheckBox'):setChecked(true); box('skillCheckBox'):setChecked(true)
    arcsOptions('large', 100, 100, true)
    test('large size at 100 % stays inside the map, conditions included', function()
        local x, w = map:getX(), map:getWidth()
        local panel = circle.StatusIconBar.getPanel()
        eq(panel:getX() >= x, true, 'conditions'); eq(panel:getX() + panel:getWidth() <= arc('left'):getX(), true, 'no overlap')
        eq(arc('right'):getX() + arc('right'):getWidth() <= x + w, true, 'right')
    end)
end)
shot('arc_large')
local oldStates
step(function()
    arcsOptions('default', 25, 100, true)
    local player = g_game.getLocalPlayer()
    oldStates = player:getStates()
    player:setStates(1 + 2 + 4 + 8 + 32 + 64 + 256 + 512)
end)
step(function()
    test('more than 6 conditions: dots, beside the arc', function()
        local panel = circle.StatusIconBar.getPanel()
        eq(panel:getChildCount(), 8, 'children'); eq(panel.backdrop:getHeight(), panel:getHeight(), 'backdrop')
        eq(panel:getX() + panel:getWidth() <= arc('left'):getX(), true, 'no overlap')
    end)
end)
shot('conditions')
step(function() g_game.getLocalPlayer():setStates(oldStates) end)
shot('arc_four')
local viewMode
for mode = 0, 2 do
    step(function()
        viewMode = viewMode or modules.game_interface.currentViewMode
        modules.game_interface.setupViewMode(mode)
    end)
    step(function()
        test('view mode ' .. mode .. ': arcs around the center of the map', function()
            local middle = (arc('left'):getX() + arc('right'):getX() + arc('right'):getWidth()) / 2
            local off = map:getX() + map:getWidth() / 2 - middle
            eq(off > 0 and off < 30, true, 'center ' .. off)
        end)
    end)
    shot('view' .. mode)
end
step(function() modules.game_interface.setupViewMode(viewMode) end)
step(function()
    test('sliders stay on with arcs off while Show in HUD is on', function()
        box('showArcsCheckBox'):setChecked(false)
        eq(arc('left'):isVisible() or arc('right'):isVisible() or arc('top'):isVisible(), false, 'arcs')
        eq(box('playerHudArcDistance'):isEnabled(), true, 'on'); eq(circle.StatusIconBar.isVisible(), true, 'conditions')
        box('hudMasterCheckBox'):setChecked(false); eq(box('playerHudArcDistance'):isEnabled(), false, 'off')
        box('hudMasterCheckBox'):setChecked(true)
        box('showArcsCheckBox'):setChecked(true)
    end)
end)
step(function() options.toggle(); local tab = options.controller.ui.optionsTabBar:getChildByIndex(2)
    tab.Button:onClick(); tab:getChildById('1').Button:onClick()
    options.setOption('creatureHudEnabled', false) end)
shot('page')
step(function()
    set({})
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
            scheduleEvent(nextStep, 800)
        end
    end
    scheduleEvent(nextStep, 3000)
end

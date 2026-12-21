-- Echo Raids offline tests: the glow of the Echo Warden and of the creatures it empowers (map and Battle List) and the
-- Echo Warden mark of the Bestiary, with the packets read by the engine in a simulated session. No server.
--   powershell -File tools\run_lua_tests.ps1 -Suite echoraids
-- The captures wtest_echoraids_*.png are checked by eye.

local passed, failed = 0, 0
local function report(name, ok, detail)
    if ok then passed = passed + 1; g_logger.info('LUATEST PASS ' .. name)
    else failed = failed + 1; g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(detail or '')) end
end
local function test(name, fn) report(name, pcall(fn)) end
local function eq(a, b, label)
    if a ~= b then error((label or 'value') .. ': expected ' .. tostring(b) .. ', got ' .. tostring(a), 2) end
end

local RECORD = 'records/zz_echoraids.txt'
local HERE = { x = 1000, y = 1000, z = 7 }
local WARDEN, EMPOWERED = 0, 1
local protocol, steps = nil, {}
local function step(fn) steps[#steps + 1] = fn end
local function shot(name) step(function() g_app.doScreenshot('wtest_echoraids_' .. name .. '.png') end) end

local function b8(v) return string.char(v % 256) end
local function b16(v) return b8(v) .. b8(math.floor(v / 256)) end
local function b32(v) return b16(v % 65536) .. b16(math.floor(v / 65536)) end
local function bstr(s) return b16(#s) .. s end
local function list(values)
    local bytes = b8(#values)
    for _, value in ipairs(values) do bytes = bytes .. b8(value) end
    return bytes
end

local id = 100
-- 0x6A with a creature not known yet
local function creature(dx, dy, kind, name, look, marks, icons)
    id = id + 1
    protocol:parseTestBuffer(b8(0x6A) .. b16(HERE.x + dx) .. b16(HERE.y + dy) .. b8(HERE.z) .. b8(1) .. b16(0x61) ..
        b32(0) .. b32(id) .. b8(kind) .. bstr(name) .. b8(100) .. b8(2) ..
        b16(look) .. b8(0) .. b8(0) .. b8(0) .. b8(0) .. b8(0) .. b16(0) .. b8(0) .. b8(0) .. b16(100) ..
        (icons or b8(0)) .. list(marks or {}) .. b8(0) .. b8(0) .. b8(0) .. b8(kind) ..
        (kind == 0 and b8(1) or '') .. b8(0) .. b8(255) .. b8(0) .. b8(1))
    return g_map.getCreatureById(id)
end
local function sendMarks(target, marks)
    protocol:parseTestBuffer(b8(0x8B) .. b32(target:getId()) .. b8(15) .. list(marks))
end

local warden, minion, fiendish, rat
local function row(target)
    local instance = modules.game_battle.getBattleListInstances()[0]
    return instance.battleButtons[target:getId()]
end
local function glow(target)
    local button = assert(row(target), 'no row for ' .. target:getName())
    return button.nameGlow and colortostring(button.nameGlow[1]:getColor()):sub(1, 7)
end

step(function()
    g_minimap.saveOtmm = function() end -- the explored minimap of the user stays as it is
    g_game.setClientVersion(g_game.getFixedClientVersion())
    if EnterGame and EnterGame.hide then EnterGame.hide() end
    local file = assert(io.open(RECORD, 'w'))
    file:write('< 100 000F\n< 200000 1D\n')
    file:close()
    g_game.playRecord('zz_echoraids.txt')
end)
step(function() end)
step(function()
    os.remove(RECORD)
    protocol = ProtocolGame.create()
    for x = -10, 10 do for y = -8, 8 do
        g_map.addThing(Item.create(4515, 1), { x = HERE.x + x, y = HERE.y + y, z = HERE.z }, 0)
    end end
    creature(0, 0, 0, 'Player', 128)
    modules.game_interface.getMapPanel():followCreature(g_game.getLocalPlayer())
    g_map.addThing(Item.create(54133, 1), { x = HERE.x, y = HERE.y + 3, z = HERE.z }, 1)
    warden = creature(-3, -2, 1, 'Dragon', 34, { WARDEN })
    minion = creature(3, -2, 1, 'Dragon', 34, { EMPOWERED })
    fiendish = creature(-3, 2, 1, 'Dragon', 34, { EMPOWERED }, b8(1) .. b8(5) .. b8(1) .. b16(0) .. b8(0))
    rat = creature(3, 2, 1, 'Rat', 21)
    local battle = modules.game_battle.getBattleListInstances()[0]
    battle.window:open()
    battle:checkCreatures()
end)
step(function()
    test('0x61: marks of the creature structure', function()
        eq(warden:isLeaderMonster(), true, 'warden'); eq(warden:isLeaderMinionMonster(), false, 'warden is no minion')
        eq(minion:isLeaderMonster(), false, 'minion is no warden'); eq(minion:isLeaderMinionMonster(), true, 'minion')
        eq(rat:isLeaderMonster(), false, 'rat'); eq(rat:isLeaderMinionMonster(), false, 'rat')
    end)
    test('names on the map', function()
        eq(warden:getNameShader(), 'Text - Echo Warden'); eq(minion:getNameShader(), 'Text - Echo Minion')
        eq(fiendish:getNameShader(), 'Text - Gold Outline', 'fiendish comes first')
    end)
    test('names in the Battle List', function()
        eq(glow(warden), '#ff2020', 'warden'); eq(glow(minion), '#c850c0', 'minion')
        eq(glow(fiendish), '#ee8413', 'fiendish'); eq(glow(rat), nil, 'rat')
    end)
end)
shot('glow')
step(function()
    test('0x8B type 15: the marks change on the map and in the Battle List', function()
        sendMarks(rat, { EMPOWERED }); eq(glow(rat), '#c850c0', 'empowered')
        sendMarks(rat, { EMPOWERED, WARDEN }); eq(glow(rat), '#ff2020', 'warden comes first')
        sendMarks(rat, {}); eq(glow(rat), nil, 'cleared')
        sendMarks(minion, {}); eq(glow(minion), nil, 'the Echo Warden died')
        eq(minion:getNameShader(), 'Text - Default', 'map')
    end)
end)

local cyclopedia = modules.game_cyclopedia
local function find(name) return cyclopedia.controllerCyclopedia.ui:recursiveGetChildById(name) end
-- 0xD6: { race, defeated, level, difficulty, occurrence }
local RACES = { { 34, 1, 4, 3, 0 }, { 21, 1, 2, 0, 0 }, { 35, 0, 3, 5, 0 }, { 39, 1, 0 }, { 24, 1, 4, 5, 2 } }
step(function() cyclopedia.show('bestiary') end)
step(function()
    local bytes = b8(0xD6) .. bstr('Dragons') .. b16(#RACES)
    for _, race in ipairs(RACES) do
        bytes = bytes .. b16(race[1]) .. b8(race[2]) .. b8(race[3])
        if race[3] > 0 then bytes = bytes .. b8(race[4]) .. b8(race[5]) end
        bytes = bytes .. b16(race[1] == 34 and 20 or 0)
    end
    cyclopedia.Cyclopedia.Bestiary.Stage = 2 -- the creatures of a class
    cyclopedia.Cyclopedia.onStageChange()
    protocol:parseTestBuffer(bytes .. b16(1))
end)
step(function()
    local function text(points)
        local key = 'You received %d Charm Point' .. (points == 1 and '' or 's') ..
            ' for defeating an Echo Warden of this creature type for the first time.'
        return tr(key, points)
    end
    test('0xD6: mark and tooltip in the list, points by difficulty', function()
        local creatures = find('CreatureList')
        local function mark(race) return creatures:getChildById(tostring(race)).LeaderKilled end
        eq(mark(34):isExplicitlyVisible(), true, 'defeated'); eq(mark(34):getTooltip(), text(10), 'medium')
        eq(mark(21):getTooltip(), text(1), 'harmless, singular'); eq(mark(24):getTooltip(), text(30), 'challenging')
        eq(mark(35):isExplicitlyVisible(), false, 'not defeated')
        eq(mark(39):isExplicitlyVisible(), true, 'defeated without progress'); eq(mark(39):getTooltip() or '', '', 'no difficulty')
        local frame, icon = mark(34):getParent().ClassBase, mark(34)
        eq(icon:getWidth(), 20, 'width'); eq(frame:getX() + frame:getWidth() - icon:getX() - 20, 1, 'right margin')
        eq(icon:getY() - frame:getY(), 1, 'top margin')
    end)
end)
shot('list')
local function monsterData(defeated)
    return b8(0xD7) .. b16(34) .. bstr('Dragons') .. b8(1) .. b16(20) .. b16(1) .. b32(42) .. b16(25) .. b16(250) ..
        b16(500) .. b8(defeated) .. b8(3) .. b8(0) .. b8(0)
end
step(function()
    cyclopedia.Cyclopedia.ShowBestiaryCreature()
    protocol:parseTestBuffer(monsterData(1))
end)
step(function()
    test('0xD7: mark on the page of the creature, at the right side of the sprite', function()
        local info = find('CreatureInfo')
        local sprite, icon = info.LeftBase.Sprite, info.LeaderKilled
        eq(icon:isVisible(), true, 'visible')
        eq(icon:getX() + icon:getWidth(), sprite:getX() + sprite:getWidth(), 'right side')
        eq(icon:getTooltip(), tr('You received %d Charm Points for defeating an Echo Warden of this creature type for the first time.', 10))
    end)
end)
shot('page')
step(function()
    protocol:parseTestBuffer(monsterData(0))
    test('0xD7: no mark while the Echo Warden was not defeated', function()
        eq(find('CreatureInfo').LeaderKilled:isExplicitlyVisible(), false)
    end)
end)
step(function()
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
            scheduleEvent(nextStep, 700)
        end
    end
    scheduleEvent(nextStep, 3000)
end

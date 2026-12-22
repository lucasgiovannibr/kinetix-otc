-- Screenshots offline tests: 0x75 delivery, event mapping, settings, real PNG files (full, game window, backlog)
-- and the Screenshots page of the options, no server.
--   powershell -File tools\run_lua_tests.ps1 -Suite screenshots
-- Captures of the page go to the client config folder as wtest_screenshots_<name>.png.

local passed, failed = 0, 0
local function report(name, ok, detail)
    if ok then passed = passed + 1; g_logger.info('LUATEST PASS ' .. name)
    else failed = failed + 1; g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(detail or '')) end
end
local function test(name, fn) report(name, pcall(fn)) end
local function eq(a, b, label)
    if a ~= b then error((label or 'value') .. ': expected ' .. tostring(b) .. ', got ' .. tostring(a), 2) end
end

local function b8(v) return string.char(v % 256) end
local function b16(v) return string.char(v % 256, math.floor(v / 256) % 256) end
local function b32(v) return b16(v % 65536) .. b16(math.floor(v / 65536)) end

local steps = {}
local function step(fn, delay) steps[#steps + 1] = { fn = fn, delay = delay or 100 } end

local shots = nil -- module env of game_notifications
local DIR = '/screenshots'
local created = {}

local EVENT_KEYS = { 'LevelUp', 'SkillUp', 'Achievement', 'BestiaryPartly', 'BestiaryFull', 'RewardChest', 'TrackedLoot',
    'BossKill', 'DeathPvE', 'DeathPvP', 'PlayerKillFull', 'PlayerKillAssist', 'PvPAttack', 'NewMaxDamage', 'NewMaxHealing',
    'LowHitPoints', 'GiftOfLife' }

local function setAll(auto, events)
    g_settings.set('screenshotsAutoScreenshotsEnabled', auto)
    for _, key in ipairs(EVENT_KEYS) do g_settings.set('screenshots' .. key .. 'Enabled', events) end
end

local function listShots(pattern)
    local out = {}
    for _, name in ipairs(g_resources.listDirectoryFiles(DIR) or {}) do
        if name:match(pattern) then out[#out + 1] = name end
    end
    table.sort(out)
    return out
end

local function pngSize(file)
    local data = g_resources.readFileContents(DIR .. '/' .. file)
    local function u32(i) return ((data:byte(i) * 256 + data:byte(i + 1)) * 256 + data:byte(i + 2)) * 256 + data:byte(i + 3) end
    return u32(17), u32(21)
end

local realOnline, realPlayer, realTake

step(function()
    g_game.setClientVersion(g_game.getFixedClientVersion())
    g_game.setProtocolVersion(1540)
    g_modules.ensureModuleLoaded('game_interface')
    if EnterGame and EnterGame.hide then EnterGame.hide() end
    if modules.game_interface and modules.game_interface.show then modules.game_interface.show() end
    shots = modules.game_notifications
    realOnline, realPlayer = g_game.isOnline, g_game.getLocalPlayer
    g_game.isOnline = function() return true end
    g_game.getLocalPlayer = function()
        return {
            getName = function() return 'Tester' end,
            getHealth = function() return 100 end,
            getMaxHealth = function() return 100 end,
        }
    end
end, 500)

step(function()
    local protocol = ProtocolGame.create()
    test('0x75 type 1 reaches LocalPlayer.onTakeScreenshot as (player, subtype)', function()
        local got = {}
        local handler = function(player, eventType) got[#got + 1] = { player, eventType } end
        connect(LocalPlayer, { onTakeScreenshot = handler })
        protocol:parseTestBuffer(b8(0x75) .. b8(1) .. b8(2))
        protocol:parseTestBuffer(b8(0x75) .. b8(1) .. b8(8))
        disconnect(LocalPlayer, { onTakeScreenshot = handler })
        eq(#got, 2, 'calls')
        eq(type(got[1][2]), 'number', 'second argument is the subtype')
        eq(got[1][2], 2, 'Death PvE subtype')
        eq(got[2][2], 8, 'Gift of Life subtype')
    end)
    test('0x75 typed events reach g_game.onClientEvent', function()
        local got = {}
        local handler = function(...) got[#got + 1] = { ... } end
        connect(g_game, { onClientEvent = handler })
        protocol:parseTestBuffer(b8(0x75) .. b8(4) .. b16(321))
        protocol:parseTestBuffer(b8(0x75) .. b8(5) .. b8(2) .. b16(90))
        protocol:parseTestBuffer(b8(0x75) .. b8(6) .. b16(77) .. b8(4))
        disconnect(g_game, { onClientEvent = handler })
        eq(#got, 3, 'calls')
        eq(got[1][1], 4, 'level type'); eq(got[1][2], 321, 'level')
        eq(got[2][1], 5, 'skill type'); eq(got[2][2], 2, 'skill id'); eq(got[2][3], 90, 'skill level')
        eq(got[3][1], 6, 'bestiary type'); eq(got[3][2], 77, 'race'); eq(got[3][3], 4, 'step')
    end)
    -- 15.40: client.exe reads 14 = LeaderMonsterKilled (u16 race, u32 charm points), 15 = SubAreaUnlocked (u16),
    -- 16 = AreaUnlocked (u16); each packet below is followed by a level event to prove the reader stays aligned
    test('0x75 types 14..16 are read with the official layout', function()
        local got = {}
        local handler = function(...) got[#got + 1] = { ... } end
        connect(g_game, { onClientEvent = handler })
        protocol:parseTestBuffer(b8(0x75) .. b8(14) .. b16(1234) .. b32(70000) .. b8(0x75) .. b8(4) .. b16(11))
        protocol:parseTestBuffer(b8(0x75) .. b8(15) .. b16(345) .. b8(0x75) .. b8(4) .. b16(12))
        protocol:parseTestBuffer(b8(0x75) .. b8(16) .. b16(23) .. b8(0x75) .. b8(4) .. b16(13))
        disconnect(g_game, { onClientEvent = handler })
        eq(#got, 6, 'calls')
        eq(got[1][1], 14, 'leader type'); eq(got[1][2], 1234, 'race'); eq(got[1][3], 70000, 'charm points')
        eq(got[2][2], 11, 'aligned after 14')
        eq(got[3][1], 15, 'subarea type'); eq(got[3][2], 345, 'subarea id')
        eq(got[4][2], 12, 'aligned after 15')
        eq(got[5][1], 16, 'area type'); eq(got[5][2], 23, 'area id')
        eq(got[6][2], 13, 'aligned after 16')
    end)
    test('info banners for types 14..16 use the official texts', function()
        local controller = shots.notificationsController
        local mapData = modules.game_cyclopedia.CyclopediaMapData.get(g_game.getClientVersion())
        local areaId, areaName
        for id, area in pairs(mapData.areas) do
            if area.name and area.name ~= '' then areaId, areaName = id, area.name break end
        end
        assert(areaId, 'Cyclopedia map data has areas')
        local shown = {}
        local realShow = controller.show
        controller.show = function(self, title, desc, img) shown[#shown + 1] = { title, desc, img } end
        local ok, err = pcall(function()
            controller:onClientEvent(14, 0, 3)
            controller:onClientEvent(15, areaId)
            controller:onClientEvent(16, areaId)
            controller:onClientEvent(16, 65000) -- unknown area: no banner, like the official
        end)
        controller.show = realShow
        assert(ok, err)
        eq(#shown, 3, 'banners')
        eq(shown[1][1], tr('Echo Warden Killed'), 'leader title')
        eq(shown[1][2], tr('You have received %d Charm Points.', 3), 'leader text')
        eq(shown[2][1], tr('Subarea Unlocked'), 'subarea title')
        eq(shown[2][2], '"' .. areaName .. '"', 'subarea text')
        eq(shown[3][1], tr('Area Unlocked'), 'area title')
        assert(shown[2][3]:find('pointofinterest'), 'point of interest icon')
    end)
end)

step(function()
    realTake = shots.takeScreenshot
    local fired = {}
    shots.takeScreenshot = function(eventFile) fired[#fired + 1] = eventFile end

    test('server and client events map to the official event names', function()
        setAll(true, true)
        for subtype = 1, 8 do shots.onServerScreenshot(nil, subtype) end
        shots.onServerScreenshot(nil, 9) -- attack stopped: not a screenshot
        shots.onScreenshotClientEvent(4, 200)
        shots.onScreenshotClientEvent(5, 1, 80)
        shots.onScreenshotClientEvent(2, 'Name')
        shots.onScreenshotClientEvent(6, 77, 1)
        shots.onScreenshotClientEvent(6, 77, 4)
        shots.onScreenshotClientEvent(3, 'title') -- title: no screenshot in the official list
        local expected = { 'BossDefeated', 'DeathPvE', 'DeathPvP', 'PlayerKillAssist', 'PlayerKill', 'PlayerAttacking',
            'TreasureFound', 'GiftOfLife', 'LevelUp', 'SkillUp', 'Achievement', 'BestiaryEntryUnlocked',
            'BestiaryEntryCompleted' }
        eq(#fired, #expected, 'count')
        for i, name in ipairs(expected) do eq(fired[i], name, 'event ' .. i) end
    end)

    test('low health fires once when entering deep red and again only after leaving it', function()
        fired = {}
        shots.onScreenshotHealthChange(nil, 100, 100)
        shots.onScreenshotHealthChange(nil, 8, 100)
        shots.onScreenshotHealthChange(nil, 5, 100)
        shots.onScreenshotHealthChange(nil, 0, 100)
        shots.onScreenshotHealthChange(nil, 50, 100)
        shots.onScreenshotHealthChange(nil, 3, 100)
        eq(#fired, 2, 'count')
        eq(fired[1], 'LowHealth', 'event')
    end)

    test('local events from the analysers', function()
        fired = {}
        shots.onAutoScreenshotEvent('ValuableLoot')
        shots.onAutoScreenshotEvent('HighestDamageDealt')
        shots.onAutoScreenshotEvent('HighestHealingDone')
        eq(table.concat(fired, ','), 'ValuableLoot,HighestDamageDealt,HighestHealingDone', 'events')
    end)

    test('nothing fires with auto screenshots off or the event unticked', function()
        fired = {}
        setAll(false, true)
        shots.onServerScreenshot(nil, 2)
        setAll(true, false)
        shots.onServerScreenshot(nil, 2)
        eq(#fired, 0, 'count')
    end)

    test('old setting names are moved to the official keys', function()
        g_settings.remove('screenshotsDeathPvPEnabled')
        g_settings.set('DeathPvP', false)
        g_settings.remove('screenshotsOnlyGameWindow')
        g_settings.set('onlyCaptureGameWindow', false)
        shots.screenshot_migrateLegacySettings()
        eq(g_settings.exists('screenshotsDeathPvPEnabled'), true, 'new key')
        eq(g_settings.getBoolean('screenshotsDeathPvPEnabled'), false, 'value kept')
        eq(g_settings.exists('DeathPvP'), false, 'old key removed')
        eq(g_settings.getBoolean('screenshotsOnlyGameWindow'), false, 'only game window kept')
    end)

    shots.takeScreenshot = realTake
end)

-- real files: whole client, then game window only
step(function()
    for _, name in ipairs(listShots('_Tester_')) do g_resources.deleteFile(DIR .. '/' .. name) end
    g_settings.set('screenshotsUseBacklog', false)
    g_settings.set('screenshotsOnlyGameWindow', false)
    shots.takeScreenshot('Hotkey')
end, 1200)
step(function()
    test('whole client capture: official name and the size of the window', function()
        local files = listShots('_Tester_Hotkey%.png$')
        eq(#files, 1, 'files')
        assert(files[1]:match('^%d%d%d%d%-%d%d%-%d%d_%d%d%d%d%d%d%d%d%d_Tester_Hotkey%.png$'), 'name ' .. files[1])
        local w, h = pngSize(files[1])
        local root = g_ui.getRootWidget()
        eq(w, root:getWidth(), 'width'); eq(h, root:getHeight(), 'height')
        for _, f in ipairs(files) do created[#created + 1] = f; g_resources.deleteFile(DIR .. '/' .. f) end
    end)
    g_settings.set('screenshotsOnlyGameWindow', true)
    shots.takeScreenshot('LevelUp')
end, 400)
step(function()
    test('game window capture has the size of the map panel', function()
        local files = listShots('_Tester_LevelUp%.png$')
        eq(#files, 1, 'files')
        local w, h = pngSize(files[1])
        local map = modules.game_interface.getMapPanel()
        eq(w, map:getWidth(), 'width'); eq(h, map:getHeight(), 'height')
        for _, f in ipairs(files) do g_resources.deleteFile(DIR .. '/' .. f) end
    end)
    g_settings.set('screenshotsUseBacklog', true)
    local area = modules.game_interface.getMapPanel():getRect()
    g_app.clearScreenshotBacklog()
    g_app.captureScreenshotBacklog(area)
end, 400)
step(function() g_app.captureScreenshotBacklog(modules.game_interface.getMapPanel():getRect()) end)
step(function() g_app.captureScreenshotBacklog(modules.game_interface.getMapPanel():getRect()) end)
step(function() shots.takeScreenshot('DeathPvE') end)
step(function()
    test('backlog: the 3 cached frames and the current one as _1.._4', function()
        local files = listShots('_Tester_DeathPvE_%d%.png$')
        eq(#files, 4, 'files')
        for i, f in ipairs(files) do
            assert(f:match('_DeathPvE_' .. i .. '%.png$'), 'index ' .. f)
            g_resources.deleteFile(DIR .. '/' .. f)
        end
    end)
    g_app.clearScreenshotBacklog()
    g_settings.set('screenshotsUseBacklog', false)
end, 500)

-- the page in the options window
step(function()
    shots.screenshot_onGameStart()
    setAll(true, false)
    g_settings.set('screenshotsLevelUpEnabled', true)
    g_settings.set('screenshotsDeathPvPEnabled', true)
    shots.resetValues() -- official defaults
    modules.client_options.toggle()
end, 300)
step(function()
    local ui = modules.client_options.controller.ui
    modules.client_options.openOptionsCategory('Misc.', 'Screenshots')
    local page = ui.selectedOption
    test('page opens from Misc. > Screenshots', function()
        assert(page and page:recursiveGetChildById('autoGroup'), 'screenshots page selected')
    end)
    test('official defaults after Reset', function()
        eq(page:recursiveGetChildById('onlyCaptureGameWindow'):isChecked(), true, 'only game window')
        eq(page:recursiveGetChildById('keepBacklog'):isChecked(), false, 'backlog')
        eq(page:recursiveGetChildById('enableScreenshots'):isChecked(), true, 'auto')
        local on = { LevelUp = true, SkillUp = true, Achievement = true, DeathPvE = true, DeathPvP = true, GiftOfLife = true }
        for _, key in ipairs(EVENT_KEYS) do
            eq(page:recursiveGetChildById(key):isChecked(), on[key] == true, key)
        end
    end)
    test('8 events in the first column and 9 in the second, in the QML order', function()
        eq(page:recursiveGetChildById('firstColumn'):getChildCount(), 8, 'first')
        eq(page:recursiveGetChildById('secondColumn'):getChildCount(), 9, 'second')
        eq(page:recursiveGetChildById('firstColumn'):getChildByIndex(1):getId(), 'LevelUp', 'first event')
        eq(page:recursiveGetChildById('secondColumn'):getChildByIndex(9):getId(), 'GiftOfLife', 'last event')
    end)
    test('caption and events are disabled while auto screenshots is off', function()
        page:recursiveGetChildById('enableScreenshots'):setChecked(false)
        eq(page:recursiveGetChildById('eventsLabel'):isEnabled(), false, 'caption')
        eq(page:recursiveGetChildById('LevelUp'):isEnabled(), false, 'event')
    end)
    test('backlog option is a real option now', function()
        local line = page:recursiveGetChildById('keepBacklog')
        eq(line:getStyle().__class, 'UIMenuOptionCheckBox', 'class')
        eq(line:isEnabled(), true, 'enabled')
    end)
    test('event boxes have the checkbox style (no style error, box 14 high, text after the box)', function()
        local box = page:recursiveGetChildById('LevelUp')
        eq(box:getHeight(), 14, 'height')
        eq(box:getTextOffset().x, 15, 'text offset')
        assert(box:getWidth() > 150, 'width ' .. box:getWidth())
    end)
    test('texts fit and the frame holds both columns', function()
        local group = page:recursiveGetChildById('autoGroup')
        local bottom = group:getY() + group:getHeight()
        for _, id in ipairs({ 'firstColumn', 'secondColumn' }) do
            local column = page:recursiveGetChildById(id)
            assert(column:getY() + column:getHeight() <= bottom - 1, id .. ' ends at ' .. (column:getY() + column:getHeight()) .. ', frame ' .. bottom)
            for _, box in ipairs(column:getChildren()) do
                assert(box:getTextSize().width <= box:getWidth() - 15, box:getText() .. ' is cut')
            end
        end
    end)
end, 300)
step(function() g_app.doScreenshot('wtest_screenshots_off.png') end, 300)
step(function()
    local page = modules.client_options.controller.ui.selectedOption
    page:recursiveGetChildById('enableScreenshots'):setChecked(true)
    test('ticking auto screenshots enables the events and saves the key', function()
        eq(page:recursiveGetChildById('LevelUp'):isEnabled(), true, 'event')
        eq(g_settings.getBoolean('screenshotsAutoScreenshotsEnabled'), true, 'saved')
    end)
    page:recursiveGetChildById('BossKill'):setChecked(true)
    test('ticking an event saves its key at once', function()
        eq(g_settings.getBoolean('screenshotsBossKillEnabled'), true, 'saved')
    end)
end, 200)
step(function() g_app.doScreenshot('wtest_screenshots_on.png') end, 300)
step(function()
    modules.client_options.toggle()
    shots.screenshot_onGameEnd()
    g_game.isOnline, g_game.getLocalPlayer = realOnline, realPlayer
end, 300)

local function runSteps(i, finish)
    if i > #steps then return finish() end
    local ok, err = pcall(steps[i].fn)
    if not ok then report('step ' .. i, false, err) end
    scheduleEvent(function() runSteps(i + 1, finish) end, steps[i].delay)
end

function init()
    scheduleEvent(function()
        runSteps(1, function()
            g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
            scheduleEvent(function() g_app.exit() end, 300)
        end)
    end, 3000)
end

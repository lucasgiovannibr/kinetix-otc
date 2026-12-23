-- Phase 2, group G6 (audit of 2026-12-17): offline tests.
--   10-5  Quest Log: hidden and pinned quest lines survive a new 0xF0, with the chosen order and filters
--   09-8  Wheel of another player: caption "%1's Wheel of Destiny", read only, Apply does nothing
--   09-9  promotion points tooltip: scrolls with their points, Path of Insight and Hunting Task Shop
--   09-10 quick copy: the code goes through the export map and imports back to the same wheel
--   09-15 Imbuement Tracker closed by the X sends 0x60 false
--   08-20 Cyclopedia Map does not clean, save or reload the global minimap
--   08-21 Boss Slots: locked slots, "Unlocks at", no boosted slot data, inactive boss
--   08-22 Highscores: Loyalty Title column, own character by the bool, empty page, score titles, world types
--   powershell -File tools\run_lua_tests.ps1 -Suite fase2_progresso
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
local function bstr(s) return b16(#s) .. s end

local QUEST_FILE = '/settings/questtracking.json'
local savedQuestFile = nil
local realGetCharacterName = g_game.getCharacterName
local realGetLocalPlayer = g_game.getLocalPlayer
local realIsOnline = g_game.isOnline

local money = 250000
local player = setmetatable({
    getId = function() return 1 end,
    getName = function() return 'Fenrir Vox' end,
    getVocation = function() return 11 end,
    isPremium = function() return true end,
    hasState = function() return true end,
    getLevel = function() return 412 end,
    getTotalMoney = function() return money end,
    getResourceBalance = function() return money end,
    getPosition = function() return { x = 32369, y = 32241, z = 7 } end,
    getInventoryItem = function() return nil end
}, { __index = function() return function() return 0 end end })

local function color(widget)
    return colortostring(widget:getColor()):sub(1, 7)
end

-- ------------------------------------------------------------------ 10-5 Quest Log

local function questLogPacket(quests)
    local out = b8(0xF0) .. b16(#quests)
    for _, quest in ipairs(quests) do
        out = out .. b16(quest[1]) .. bstr(quest[2]) .. b8(quest[3] and 1 or 0)
    end
    return out
end

local function testQuestLog(protocol)
    local questlog = modules.game_questlog
    assert(questlog and questlog.questLogController.ui, 'game_questlog not loaded')
    local controller = questlog.questLogController
    local list = controller.ui.panelQuestLog.areaPanelQuestList.questList
    local quests = { { 1, 'Alpha Quest', false }, { 2, 'Beta Quest', true }, { 3, 'Gamma Quest', false } }

    controller:onFilterQuestLog({ text = 'Sort by Name (A-Z)' })
    protocol:parseTestBuffer(questLogPacket(quests))
    controller:onFilterQuestLog({ text = 'Sort by Name (Z-A)' })
    list:getChildById('3').iconShow:onClick()
    list:getChildById('1').iconPin:onClick()

    -- the server sends the list again (it does after each quest update)
    protocol:parseTestBuffer(questLogPacket(quests))

    test('10-5 a new 0xF0 keeps the hidden quest hidden and counted', function()
        local gamma = list:getChildById('3')
        eq(gamma.isHiddenQuestLog, true, 'hidden flag')
        eq(gamma:isExplicitlyVisible(), false, 'hidden from the list')
        eq(controller.ui:recursiveGetChildById('lblHiddenNumber'):getText(), '1', 'hidden counter')
        eq(questlog.hasQuestFlag('hidden', 3), true, 'stored by quest id')
    end)

    test('10-5 a new 0xF0 keeps the pinned quest on top and the chosen order (Z-A)', function()
        local alpha = list:getChildById('1')
        eq(alpha.isPinned, true, 'pinned flag')
        eq(list:getChildIndex(alpha), 1, 'pinned first')
        eq(list:getChildIndex(list:getChildById('3')), 2, 'Gamma before Beta (Z-A)')
        eq(list:getChildIndex(list:getChildById('2')), 3, 'Beta last')
        eq(controller.currentSortOrder, 'Sort by Name (Z-A)', 'order kept')
    end)

    test('10-5 unhide and unpin are stored too', function()
        list:getChildById('3').iconShow:onClick()
        list:getChildById('1').iconPin:onClick()
        protocol:parseTestBuffer(questLogPacket(quests))
        eq(list:getChildById('3').isHiddenQuestLog, false, 'not hidden')
        eq(list:getChildById('1').isPinned, false, 'not pinned')
        eq(controller.ui:recursiveGetChildById('lblHiddenNumber'):getText(), '0', 'hidden counter')
    end)

    controller:onFilterQuestLog({ text = 'Sort by Name (A-Z)' })
end

-- ------------------------------------------------------------------ 09-8, 09-9, 09-10 Wheel of Destiny

local function points(values)
    local list = {}
    for i = 1, 36 do
        list[i] = values[i] or 0
    end
    return list
end

local function testWheel()
    local wheel = modules.game_wheel
    assert(wheel and wheel.WheelOfDestiny, 'game_wheel not loaded')
    local W = wheel.WheelOfDestiny
    local window = wheel.wheelWindow
    local realSave, realApply = W.saveWheelPresets, g_game.sendApplyWheelVessels
    local realCreature = g_map.getCreatureById
    local sent = 0
    W.saveWheelPresets = function() end
    g_game.sendApplyWheelVessels = function() sent = sent + 1 end
    g_map.getCreatureById = function() return { getName = function() return 'Bubble' end } end

    local invested = { [15] = 50, [9] = 75, [14] = 30 }
    local function preset()
        return { presetName = 'Main', pointInvested = points(invested), equipedGems = {}, availablePoints = 350, usedPoints = 0 }
    end
    W.internalPreset = { preset() }
    W.currentPreset = W.internalPreset[1]

    local ok, err = pcall(function()
        test('09-8 caption: own, another player and preview (SkillWheelDialog.qml)', function()
            eq(W.getCaption(true, false), 'Wheel of Destiny')
            eq(W.getCaption(true, true), 'Wheel of Destiny - Preview')
            eq(W.getCaption(false, false, 'Bubble'), "Bubble's Wheel of Destiny")
        end)

        test('09-8 wheel of another player: read only, no Ok/Apply/Reset, Apply sends nothing', function()
            W.onDestinyWheel(2, 1, 1, 1, 350, 0, points(invested), {}, {}, {}, {}, {}, 0)
            eq(window:getText(), "Bubble's Wheel of Destiny", 'caption')
            eq(W.isLocalPlayer, false, 'not local')
            eq(W.changeState, 0, 'read only')
            for _, id in ipairs({ 'ok', 'apply', 'reset' }) do
                eq(window:getChildById(id):isExplicitlyVisible(), false, id .. ' hidden')
            end
            eq(window:getChildById('moneyPanel'):isExplicitlyVisible(), false, 'balance hidden')
            wheel.onWheelOfDestinyApply(false)
            eq(sent, 0, '0x62 not sent')
        end)

        test('09-8 own wheel: caption without name and the buttons back', function()
            W.onDestinyWheel(1, 1, 1, 1, 350, 0, points(invested), {}, {}, {}, {}, {}, 0)
            eq(window:getText(), 'Wheel of Destiny', 'caption')
            eq(W.isLocalPlayer, true, 'local')
            eq(window:getChildById('apply'):isExplicitlyVisible(), true, 'apply shown')
            eq(window:getChildById('apply'):isEnabled(), false, 'no changes')
            eq(window:getChildById('apply'):getTooltip(), tr("You haven't made any changes in the Wheel of Destiny."))
        end)

        test('Reset takes all the points away and Close becomes Cancel; without points it is a preview', function()
            local reset, close = window:getChildById('reset'), window:getChildById('close')
            eq(reset:isEnabled(), true, 'enabled without changes')
            eq(close:getText(), tr('Close'), 'nothing to lose')
            wheel.resetWheelPage()
            for i = 1, 36 do
                eq(W.pointInvested[i], 0, 'slice ' .. i)
            end
            eq(window:getChildById('apply'):isEnabled(), true, 'a change to apply')
            eq(close:getText(), tr('Cancel'), 'changes')
            wheel.revertWheelChanges()
            eq(W.pointInvested[9], 75, 'the server state is back')
            W.onDestinyWheel(1, 1, 2, 1, 350, 0, points(invested), {}, {}, {}, {}, {}, 0)
            eq(reset:isEnabled(), false, 'no reduction here')
            W.onDestinyWheel(1, 1, 1, 1, 0, 0, points({}), {}, {}, {}, {}, {}, 0)
            eq(window:getText(), 'Wheel of Destiny - Preview', 'preview')
            eq(reset:isExplicitlyVisible(), false, 'no buttons in the preview')
            W.onDestinyWheel(1, 1, 1, 1, 350, 0, points(invested), {}, {}, {}, {}, {}, 0)
        end)

        test('09-9 promotion points tooltip with scrolls, Path of Insight and Hunting Task Shop', function()
            local realName = W.getBonusItemName
            W.getBonusItemName = function(id) return 'scroll ' .. id end
            local okTip, errTip = pcall(function()
                local text = W.buildPointsTooltip(51, 3, 69, 15, true, { { itemId = 7, points = 5 } }, 4)
                local expected = tr(wheel.WheelPointTooltip, 51, 3, 69, 15) .. ':' ..
                    tr(wheel.WheelPointShrinesTooltip) ..
                    tr(wheel.WheelPointItemsTooltip, tr(wheel.WheelPointItemTooltip, 'scroll 7', 5)) ..
                    tr(wheel.WheelPointHuntingTaskTooltip, 4)
                eq(text, expected, 'full tooltip')
                eq(W.buildPointsTooltip(51, 3, 69, 0, false, {}, 0), tr(wheel.WheelPointTooltip, 51, 3, 69, 0) .. '.',
                    'no bonus ends with a period')

                -- the three fields of the 0x5F reach the window through GemVessels.onDestinyWheel
                wheel.GemVessels.onDestinyWheel(1, 1, 1, 1, 350, 15, points(invested), { 7 }, {}, {}, {}, {},
                    { { 7, 10 } }, 1, 4) -- {itemId, points} pairs, as the C++ vector<tuple<u16, u8>> arrives
                eq(W.fromAchievementType, 1, 'monk quest')
                eq(W.huntingTaskPoints, 4, 'hunting task points')
                eq(W.getBonusItems()[1].points, 10, 'points of the scroll')
                local tooltip = wheel.wheelOfDestinyWindow.selection.points:getTooltip()
                assert(tooltip:find('scroll 7 (10 points)', 1, true), 'item line: ' .. tooltip)
                assert(tooltip:find('Hunting Task Shop.', 1, true), 'hunting line')
                -- no points list: the scroll still shows, with 0 points
                wheel.GemVessels.onDestinyWheel(1, 1, 1, 1, 350, 15, points(invested), { 7 }, {}, {}, {}, {}, {}, 0, 0)
                eq(W.getBonusItems()[1].points, 0, 'no points list')
            end)
            W.getBonusItemName = realName
            assert(okTip, errTip)
        end)

        test('09-10 quick copy: same code as the export and imports back to the same wheel', function()
            local realClip = g_window.setClipboardText
            local copied
            g_window.setClipboardText = function(text) copied = text end
            local okCopy, errCopy = pcall(function()
                local values = {}
                for i = 1, 36 do values[i] = (i * 7) % 10 end
                W.points, W.extraGemPoints, W.scrollPoints, W.vocationId = 300, 0, 0, 1
                W.pointInvested = points(values)
                W.atelierGems = { { gemID = 3, gemType = 0, locked = 0, gemDomain = 0, lesserBonus = 7, regularBonus = 0,
                    supremeBonus = 0 } }
                W.equipedGems = { 3, -1, -1, -1, -1, -1, -1, -1 }
                local code = W.onExportConfig()
                eq(copied, code, 'copied')
                eq(code:sub(1, 2), 'K1', 'vocation and version')
                eq(code, W.getExportCode({ pointInvested = W.pointInvested,
                    equipedGems = W.equipedGems }, 1), 'one export path')
                local imported = wheel.WheelPresetCodes.decode(code)
                for i = 1, 36 do
                    eq(imported.points[i], values[i], 'slice ' .. i)
                end
                eq(imported.mods[1][1], 7, 'mod of the gem of the first vessel')
            end)
            g_window.setClipboardText = realClip
            assert(okCopy, errCopy)
        end)
    end)

    W.saveWheelPresets, g_game.sendApplyWheelVessels, g_map.getCreatureById = realSave, realApply, realCreature
    window:hide()
    assert(ok, err)
end

-- ------------------------------------------------------------------ 09-15 Imbuement Tracker

local function testImbuementTracker()
    local tracker = modules.game_imbuementtracker
    assert(tracker and tracker.onMiniWindowClose, 'game_imbuementtracker not loaded')
    local realDurations = g_game.imbuementDurations
    local sentValues = {}
    g_game.imbuementDurations = function(value) table.insert(sentValues, value) end
    local online = true
    g_game.isOnline = function() return online end

    local ok, err = pcall(function()
        pcall(tracker.onGameStart)
        local button = g_ui.getRootWidget():recursiveGetChildById('imbuementTrackerButton')
        assert(button, 'tracker button')

        test('09-15 closed by the X: 0x60 with false', function()
            button:setOn(true)
            sentValues = {}
            tracker.onMiniWindowClose()
            eq(#sentValues, 1, 'one packet')
            eq(sentValues[1], false, 'bool false')
            eq(button:isOn(), false, 'button off')
        end)

        test('09-15 closed by the button (already off): nothing more is sent here', function()
            button:setOn(false)
            sentValues = {}
            tracker.onMiniWindowClose()
            eq(#sentValues, 0, 'toggle() sends it by itself')
        end)

        test('09-15 offline: nothing is sent', function()
            button:setOn(true)
            online = false
            sentValues = {}
            tracker.onMiniWindowClose()
            eq(#sentValues, 0, 'offline')
        end)
    end)

    g_game.imbuementDurations = realDurations
    g_game.isOnline = function() return false end
    assert(ok, err)
end

-- ------------------------------------------------------------------ 08-22 Highscores

local function testHighscores()
    local highscore = modules.game_highscore
    assert(highscore and highscore.onProcessHighscores, 'game_highscore not loaded')
    local ui = highscore.highscoreController.ui
    local categories = { { 0, 'Experience Points' }, { 1, 'Fist Fighting' } }
    local vocations = { { 1, 'Knight' } }

    test('08-22 Loyalty Title column and the own character by the bool (not by the name)', function()
        highscore.onProcessHighscores('Canary', 'Canary', 0, 0, vocations, categories, 1, 3, {
            { 1, 'Fenrir Vox', 'Hero of Tibia', 1, 'Canary', 400, 0, 5000 },
            { 2, 'Someone Else', '', 1, 'Canary', 300, 1, 4000 }
        }, os.time())
        local rows = ui.data:getChildren()
        eq(#rows, 2, 'rows')
        eq(rows[1].loyalty:isExplicitlyVisible(), true, 'title column')
        eq(rows[1].loyalty:getText(), 'Hero of Tibia', 'title')
        eq(ui:recursiveGetChildById('headerLoyalty'):isExplicitlyVisible(), true, 'title header')
        eq(rows[1].isOwnCharacter, false, 'same name, but not marked')
        eq(rows[2].isOwnCharacter, true, 'marked by the server')
        eq(color(rows[2].name), '#60f860', 'own row colour')
        eq(ui.noData:isExplicitlyVisible(), false, 'no empty text')
    end)

    test('08-22 without titles the column goes away; an empty page with data shows the empty table', function()
        highscore.onProcessHighscores('Canary', 'Canary', 0, 0, vocations, categories, 1, 1, {}, os.time())
        -- HighscorePage.qml: noDataComponent only when dataAvailable is false (status != 0, onProcessHighscoresNoData)
        eq(ui.noData:isExplicitlyVisible(), false, 'no empty text with data available')
        -- the .otui text is set when the window is made, in the locale of the user (the suite turns to en later)
        local text = ui.noData:getText()
        local pt = modules.client_locales.getInstalledLocales().pt
        assert(text == 'No highscores available.' or (pt and text == pt.translation['No highscores available.']), text)
        eq(ui:recursiveGetChildById('headerLoyalty'):isExplicitlyVisible(), false, 'no title header')
    end)

    test('08-22 score column title by value type', function()
        eq(highscore.getScoreTitle(0), tr('Skill Level'))
        eq(highscore.getScoreTitle(1), tr('Points'))
        eq(highscore.getScoreTitle(2), tr('Score'))
    end)

    test('08-22 the five world types are always shown; the list of the packet marks them', function()
        local panel = ui.filters.PanelWorld
        eq(panel:getChildCount(), 5, 'five types even with a count (number)')
        panel.isFilled = false
        highscore.onProcessHighscores('Canary', 'Canary', { 0, 2 }, 0, vocations, categories, 1, 1, {}, os.time())
        eq(panel:getChildCount(), 5, 'five types')
        eq(panel:getChildByIndex(3).text:getText(), tr('Hardcore PvP'))
        eq(panel:getChildByIndex(1).enabled:isChecked(), true, 'Open PvP from the packet')
        eq(panel:getChildByIndex(2).enabled:isChecked(), false, 'Optional PvP not in the packet')
        eq(panel:getChildByIndex(3).enabled:isChecked(), true, 'Hardcore PvP from the packet')
        local second = panel:getChildByIndex(2)
        second.onClick()
        eq(second.enabled:isChecked(), true, 'checked')
        eq(panel:getChildByIndex(1).enabled:isChecked(), true, 'checkboxes, not a radio group')
        panel:destroyChildren()
        panel.isFilled = false
    end)
    ui:hide()
end

-- ------------------------------------------------------------------ 08-20, 08-21 Cyclopedia

local function testCyclopedia()
    local cyclopedia = modules.game_cyclopedia
    local C, controller = cyclopedia.Cyclopedia, cyclopedia.controllerCyclopedia
    local calls = {}
    local real = {}
    for _, name in ipairs({ 'clean', 'saveOtmm', 'loadOtmm' }) do
        real[name] = g_minimap[name]
        g_minimap[name] = function() calls[name] = (calls[name] or 0) + 1 return true end
    end

    local ok, err = pcall(function()
        test('08-20 Map tab: no clean, save or reload of the global minimap', function()
            cyclopedia.show('map')
            local map = controller.ui:recursiveGetChildById('MapBase')
            assert(map and map.minimap, 'map widget')
            cyclopedia.SelectWindow('houses', false)
            cyclopedia.SelectWindow('map', false)
            eq(calls.clean, nil, 'clean')
            eq(calls.saveOtmm, nil, 'saveOtmm')
            eq(calls.loadOtmm, nil, 'loadOtmm')
        end)

        local race = 35
        local function load(data)
            cyclopedia.SelectWindow('bossSlot', false)
            C.loadBossSlots(data)
            return controller.ui:recursiveGetChildById('LeftBase'), controller.ui:recursiveGetChildById('RightBase')
        end

        test('08-21 both slots locked, no boosted slot data', function()
            local left, right = load({
                boostedBossId = race, currentBonus = 25, nextBonus = 26, playerPoints = 320, totalPointsNextBonus = 350,
                isSlotOneUnlocked = false, bossIdSlotOne = 0, isSlotTwoUnlocked = false, bossIdSlotTwo = 1500,
                isTodaySlotUnlocked = false, bossesUnlockedData = {}
            })
            eq(left:getText(), tr('Slot %d: Locked', 1))
            eq(left.LockLabel:isExplicitlyVisible(), true, 'lock text')
            eq(left.LockLabel:getText(), tr('Unlocks if you reach the Prowess level for any boss'))
            eq(right:getText(), tr('Slot %d: Locked', 2))
            eq(right.LockLabel:getText(), tr('Unlocks at %d Boss Points', 1500))
        end)

        test('08-21 inactive boss (boosted today) says so', function()
            local left = load({
                boostedBossId = race, currentBonus = 25, nextBonus = 26, playerPoints = 320, totalPointsNextBonus = 350,
                todaySlotData = { lootBonus = 50, killBonus = 3, bossRace = 2, killCount = 2 },
                isSlotOneUnlocked = true, bossIdSlotOne = race,
                slotOneData = { bossRace = 1, killCount = 12, lootBonus = 25, removePrice = 0, inactive = 1 },
                isSlotTwoUnlocked = false, bossIdSlotTwo = 1500, bossesUnlockedData = {}
            })
            eq(left.ActivedBoss:isExplicitlyVisible(), true, 'active slot')
            eq(left.ActivedBoss.EquipmentLabel:getText(),
                tr('The boss in this slot has been set to inactive because it is boosted today. You can remove this boss from this slot for free.'))
        end)
    end)

    for name, fn in pairs(real) do
        g_minimap[name] = fn
    end
    cyclopedia.hide()
    assert(ok, err)
end

-- ------------------------------------------------------------------ run

local function guarded(name, fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then
        report('setup ' .. name, false, err)
    end
end

local function restore()
    g_game.getCharacterName = realGetCharacterName
    g_game.getLocalPlayer = realGetLocalPlayer
    g_game.isOnline = realIsOnline
    if savedQuestFile then
        g_resources.writeFileContents(QUEST_FILE, savedQuestFile)
    elseif g_resources.fileExists(QUEST_FILE) then
        g_resources.deleteFile(QUEST_FILE)
    end
end

local function finish()
    restore()
    g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
    scheduleEvent(function() g_app.exit() end, 300)
end

local function run()
    g_game.setClientVersion(g_game.getFixedClientVersion())
    g_game.setProtocolVersion(1540)
    modules.client_locales.setLocale('en')
    for _, name in ipairs({ 'game_interface', 'game_questlog', 'game_imbuementtracker', 'game_highscore',
        'game_wheel', 'game_cyclopedia' }) do
        g_modules.ensureModuleLoaded(name)
    end
    if modules.game_interface and modules.game_interface.getRootPanel then
        modules.game_interface.getRootPanel():show()
    end

    savedQuestFile = g_resources.fileExists(QUEST_FILE) and g_resources.readFileContents(QUEST_FILE) or nil
    g_game.getCharacterName = function() return 'Zz Fase2 Quest Test' end
    g_game.getLocalPlayer = function() return player end

    local protocol = ProtocolGame.create()
    guarded('quest log', testQuestLog, protocol)
    guarded('wheel', testWheel)
    guarded('imbuement tracker', testImbuementTracker)
    guarded('highscores', testHighscores)

    -- the Quest Log saves 500 ms after a change and forgets the character at game end
    local questlog = modules.game_questlog
    if questlog and questlog.questLogController then
        pcall(function() questlog.questLogController:onGameEnd() end)
    end

    -- the Cyclopedia only finds its pages at game start, and its styles load in the next cycle
    local controller = modules.game_cyclopedia.controllerCyclopedia
    guarded('cyclopedia start', function() controller.onGameStart(controller) end)
    scheduleEvent(function()
        guarded('cyclopedia', testCyclopedia)
        -- after the deferred save of the Quest Log, so the user's file is the last one written
        scheduleEvent(finish, 700)
    end, 700)
end

function init()
    scheduleEvent(function()
        local ok, err = pcall(run)
        if not ok then
            report('setup', false, err)
            finish()
        end
    end, 3000)
end

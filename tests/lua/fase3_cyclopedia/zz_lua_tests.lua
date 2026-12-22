-- Phase 3 Cyclopedia offline tests (Lua side only). The data is the table the C++ readers hand to Lua for the
-- official 15.40 layouts (client.exe, pacotes 1540):
--   08-2   0xD7 elements are s16 (a negative value is "gets healed") and the locations are u16 n + n string16
--   08-1   0xD7 stage 0 brings no stars, occurrence nor loot
--   08-10  0xD8 finished creatures: the Lua keeps a plain list of race ids
--   08-11  0xE4 "Reset all" is action 3 with no charm (it was charm -58, byte 0xC6)
--   08-4, 08-22  0xB1 world list, world types, selected vocation and category, Loyalty Title bool, no data
--   powershell -File tools\run_lua_tests.ps1 -Suite fase3_cyclopedia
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
    local ok, err = pcall(fn)
    report(name, ok, err)
end

local function eq(actual, expected, label)
    if actual ~= expected then
        error((label or 'value') .. ': expected ' .. tostring(expected) .. ', got ' .. tostring(actual), 2)
    end
end

-- ------------------------------------------------------------------ Bestiary and Charms

local function testBestiary()
    local cyclopedia = modules.game_cyclopedia
    assert(cyclopedia and cyclopedia.Cyclopedia, 'game_cyclopedia not loaded')
    local C = cyclopedia.Cyclopedia
    -- the root panel must be up for the Cyclopedia window
    if modules.game_interface and modules.game_interface.getRootPanel then
        modules.game_interface.getRootPanel():show()
    end

    test('08-2 element s16: a negative value is "gets healed", not "weak"', function()
        -- -10 as s16, and as a reader that still hands over the u16 (65526)
        for _, raw in ipairs({ -10, 65526 }) do
            local v = C.calculateCombatValues(raw)
            eq(v.tooltip, tr('%s%% (gets healed)', -10), 'tooltip of ' .. raw)
            eq(v.color, '#AE0F0F', 'colour of ' .. raw)
            assert(v.margin >= 0 and v.margin <= 65, 'margin inside the bar')
            eq(v.margin, 65, 'gets healed: empty bar (QML fill only with fillPercentage > 0)')
        end
        local deep = C.calculateCombatValues(-200)
        assert(deep.margin >= 0 and deep.margin <= 65, 'margin of -200 inside the bar')
        eq(deep.tooltip, tr('%s%% (gets healed)', -200))
        eq(C.toSignedElement(65436), -100, '-100')
        eq(C.toSignedElement(120), 120, 'positive stays')
    end)

    test('08-2 element s16: immune, strong, neutral and weak keep their labels', function()
        eq(C.calculateCombatValues(0).tooltip, tr('%s%% (immune)', 0))
        eq(C.calculateCombatValues(80).tooltip, tr('%s%% (strong)', 80))
        eq(C.calculateCombatValues(100).tooltip, tr('%s%% (neutral)', 100))
        local weak = C.calculateCombatValues(120)
        eq(weak.tooltip, tr('%s%% (weak)', 120))
        eq(weak.color, '#18CE18', 'weak colour')
    end)

    test('08-2 locations: the u16 list of 3 places, one per line', function()
        eq(C.formatBestiaryLocations({ locations = { 'Thais', 'Venore', 'Edron' } }), 'Thais\nVenore\nEdron')
        -- an older reader gives a single string
        eq(C.formatBestiaryLocations({ location = 'Ab\'Dendriel' }), 'Ab\'Dendriel')
        -- below stage 3 the block is not sent at all
        eq(C.formatBestiaryLocations({ currentLevel = 2 }), '')
        eq(C.formatBestiaryLocations({ locations = {} }), '')
    end)

    test('08-1 stage 0: no loot block, the grouping gives an empty table', function()
        local groups = C.groupBestiaryLoot({ id = 35, currentLevel = 0 })
        eq(type(groups), 'table')
        eq(next(groups), nil, 'no group')
        eq(next(C.groupBestiaryLoot({ currentLevel = 0, loot = {} })), nil, 'empty list')
    end)

    test('08-1 stage 0: no stars nor diamonds filled, "?" in the hints', function()
        -- offline the game start did not run: run the module's own start (the Controller wraps onGameStart and runs it
        -- later) and open the tab (what follows the load in showBestiary needs a player and may fail; the tab is loaded
        -- by then)
        local controller = cyclopedia.controllerCyclopedia
        local root = controller.ui
        local onGameStart = controller.__onGameStart or controller.onGameStart
        local okStart, errStart = pcall(onGameStart, controller)
        if not okStart then g_logger.info('LUATEST note: cyclopedia start: ' .. tostring(errStart)) end
        local container = root:recursiveGetChildById('contentContainer')
        local okShow, errShow = pcall(cyclopedia.show, 'bestiary')
        if not okShow then g_logger.info('LUATEST note: show bestiary: ' .. tostring(errShow)) end
        local info = root:recursiveGetChildById('CreatureInfo')
        assert(info, 'CreatureInfo of the bestiary tab')
        C.loadBestiarySelectedCreature({
            id = 35, currentLevel = 0, difficulty = 5, ocorrence = 3, killCounter = 0, thirdDifficulty = 25,
            secondUnlock = 250, lastProgressKillCount = 1000, attackMode = 0, combat = {}, loot = {}
        })
        eq(info.StarFill:getWidth(), 0, 'no star filled')
        eq(info.DiamondFill:getWidth(), 0, 'no diamond filled')
        eq(info.StarBase:getTooltip(), tr('Difficulty: %s', '?'), 'difficulty hint')
        eq(info.DiamondBase:getTooltip(), tr('Occurrence: %s', '?'), 'occurrence hint')
        -- stage 1 shows what the packet brings
        C.loadBestiarySelectedCreature({
            id = 35, currentLevel = 1, difficulty = 4, ocorrence = 2, killCounter = 30, thirdDifficulty = 25,
            secondUnlock = 250, lastProgressKillCount = 1000, attackMode = 0, combat = {}, loot = {}
        })
        eq(info.StarFill:getWidth(), 44, 'four stars')
        eq(info.StarBase:getTooltip(), tr('Difficulty: %s', tr('Hard')), 'difficulty hint at stage 1')
        container:destroyChildren()
        root:hide()
    end)

    test('08-1 stage 4: loot grouped by difficulty', function()
        local groups = C.groupBestiaryLoot({
            currentLevel = 4,
            loot = {
                { itemId = 3031, diffculty = 0, name = 'gold coin', amount = 1 },
                { itemId = 3577, diffculty = 0, name = 'meat', amount = 0 },
                { itemId = 3409, diffculty = 2, name = 'steel shield', amount = 0 }
            }
        })
        eq(#groups[0], 2, 'common')
        eq(#groups[2], 1, 'rare')
        eq(groups[0][1].stackable, true, 'stackable')
        eq(groups[2][1].id, 3409, 'item id')
    end)

    test('08-10 0xD8 finished creatures: plain race ids, from numbers or from entries', function()
        local ids = C.getFinishedRaceIds({ finishedMonsters = { 35, 41 } })
        eq(#ids, 2) eq(ids[1], 35) eq(ids[2], 41)
        -- {u16 raceId, bool, bool, [u8]} handed over as a table
        ids = C.getFinishedRaceIds({ finishedMonsters = { { raceId = 35, a = true }, { 41, false, true, 3 } } })
        eq(#ids, 2) eq(ids[1], 35) eq(ids[2], 41)
        eq(#C.getFinishedRaceIds({}), 0, 'no list')
    end)

    test('08-11 Reset all sends action 3 with no charm (was -58)', function()
        local real = g_game.BuyCharmRune
        local sent
        g_game.BuyCharmRune = function(...) sent = { ... } end
        local ok, err = pcall(C.sendResetAllCharms)
        g_game.BuyCharmRune = real
        assert(ok, err)
        assert(sent, 'nothing sent')
        eq(sent[1], 3, 'action')
        eq(sent[2], 0, 'charm')
        eq(sent[3], 0, 'race')
    end)
end

-- ------------------------------------------------------------------ Highscores

local function testHighscores()
    local highscore = modules.game_highscore
    assert(highscore and highscore.onProcessHighscores, 'game_highscore not loaded')
    local ui = highscore.highscoreController.ui
    local filters = ui.filters
    -- as the Canary writes them (sendHighscores): the "all" entry first, with id 0xFFFFFFFF and "(all)"
    local vocations = { { 0xFFFFFFFF, '(all)' }, { 1, 'Knight' }, { 2, 'Paladin' } }
    local categories = { { 0, 'Experience Points' }, { 1, 'Fist Fighting' } }
    local entries = {
        { 1, 'Fenrir Vox', 'Hero of Tibia', 1, 'Second', 400, false, 5000 },
        { 2, 'Someone Else', '', 1, 'Second', 300, true, 4000 }
    }

    test('08-4 two worlds: both in the box, the selected one comes from the packet', function()
        highscore.onProcessHighscores({ 'First', 'Second' }, 'Second', { 0, 2 }, 2, vocations, categories, 1, 3,
            entries, os.time(), 1, 1, false, 1, 0)
        eq(#filters.gameWorldBox.options, 3, 'All Game Worlds and the two worlds')
        eq(filters.gameWorldBox.options[1].text, tr('All Game Worlds'), 'first entry')
        eq(#filters.BattlEyeBox.options, 4, 'BattlEye options')
        eq(filters.BattlEyeBox:getCurrentOption().text, tr('Initially Protected'), 'BattlEye of the packet')
        local rows = ui.data:getChildren()
        eq(ui.data.selectedRow, rows[2], 'row of the selected index')
        eq(filters.gameWorldBox:getCurrentOption().text, 'Second', 'selected world')
        eq(filters.PanelWorld:getChildCount(), 5, 'the five world types')
        eq(filters.PanelWorld:getChildByIndex(1).enabled:isChecked(), true, 'Open PvP marked by the packet')
        eq(filters.PanelWorld:getChildByIndex(3).enabled:isChecked(), true, 'Hardcore PvP marked by the packet')
        eq(filters.PanelWorld:getChildByIndex(2).enabled:isChecked(), false, 'Optional PvP not in the packet')
    end)

    test('08-4 selected vocation and category come from the server', function()
        eq(filters.vocationBox:getCurrentOption().text, 'Knight', 'vocation')
        eq(filters.vocationBox:getCurrentOption().data, 1, 'vocation id')
        eq(filters.vocationBox.options[1].text, tr('(all)'), 'the all entry of the packet')
        eq(#filters.vocationBox.options, 3, 'no duplicated all entry')
        eq(filters.categoryBox:getCurrentOption().text, tr('Fist Fighting'), 'category')
        eq(ui:recursiveGetChildById('scoreHeader'):getText(), tr('Skill Level'), 'score title by the value type')
    end)

    test('08-22 Loyalty Title column follows the bool, not the titles', function()
        eq(ui:recursiveGetChildById('headerLoyalty'):isExplicitlyVisible(), false, 'bool false with a title')
        highscore.onProcessHighscores({ 'First', 'Second' }, 'Second', { 0, 2 }, 0, vocations, categories, 1, 3, {
            { 1, 'Fenrir Vox', '', 1, 'Second', 400, false, 5000 }
        }, os.time(), 1, 1, true, -1, 0)
        eq(ui:recursiveGetChildById('headerLoyalty'):isExplicitlyVisible(), true, 'bool true without titles')
        eq(ui.data:getChildren()[1].loyalty:isExplicitlyVisible(), true, 'row column')
    end)

    test('08-4 the request uses the ids of the boxes and the selected world', function()
        local real = g_game.requestHighscore
        local sent
        g_game.requestHighscore = function(...) sent = { ... } end
        local ok, err = pcall(highscore.submit)
        g_game.requestHighscore = real
        assert(ok, err)
        assert(sent, 'nothing requested')
        eq(sent[2], 1, 'category id')
        eq(sent[3], 1, 'vocation id')
        eq(sent[4], 'Second', 'world')
        eq(table.concat(sent[5], ','), '0,2', 'world types: Open PvP and Hardcore PvP')
        eq(sent[6], 0, 'BattlEye'); eq(sent[7], 1, 'page'); eq(sent[8], 20, 'lines per page')
        -- a checkbox changes the request
        filters.PanelWorld:getChildByIndex(2).onClick()
        g_game.requestHighscore = function(...) sent = { ... } end
        ok, err = pcall(highscore.submit)
        g_game.requestHighscore = real
        assert(ok, err)
        eq(table.concat(sent[5], ','), '0,1,2', 'Optional PvP checked too')
        filters.PanelWorld:getChildByIndex(2).onClick()
        g_game.requestHighscore = function(...) sent = { ... } end
        ok, err = pcall(highscore.showOwnRank)
        g_game.requestHighscore = real
        assert(ok, err)
        eq(sent[1], 1, 'own rank'); eq(#sent[5], 0, 'no types'); eq(sent[6], -1, 'any BattlEye')
    end)

    test('08-4 data available with an empty list: the empty table, not "No highscores available."', function()
        highscore.onProcessHighscoresNoData()
        eq(ui.noData:isExplicitlyVisible(), true, 'no data first')
        highscore.onProcessHighscores({ 'First', 'Second' }, 'Second', {}, 0, vocations, categories, 1, 1, {},
            os.time(), 1, 1, false)
        eq(#ui.data:getChildren(), 0, 'no rows')
        eq(ui.noData:isExplicitlyVisible(), false, 'noData hidden with status 0')
        eq(filters.PanelWorld:getChildCount(), 5, 'the five types with an empty list')
        eq(filters.PanelWorld:getChildByIndex(1).enabled:isChecked(), false, 'an empty list marks none')
    end)

    test('08-4 one world and no selection', function()
        highscore.onProcessHighscores({ 'Canary' }, '', {}, -1, { { 1, 'Knight' } }, categories, 1, 1, entries,
            os.time())
        eq(#filters.gameWorldBox.options, 2, 'all and one world')
        eq(filters.gameWorldBox:getCurrentOption().text, tr('All Game Worlds'), 'all worlds chosen')
        eq(filters.PanelWorld:getChildCount(), 5, 'the five world types')
        eq(filters.vocationBox.options[1].text, tr('All Vocations'), 'all entry added')
        eq(ui:recursiveGetChildById('headerLoyalty'):isExplicitlyVisible(), true, 'titles decide without the bool')
    end)

    test('08-4 no data: "No highscores available." and the page buttons off', function()
        assert(highscore.onProcessHighscoresNoData, 'no-data handler')
        highscore.onProcessHighscoresNoData()
        eq(#ui.data:getChildren(), 0, 'rows')
        eq(ui.noData:isExplicitlyVisible(), true, 'empty text')
        eq(ui.noData:getText(), tr('No highscores available.'))
        eq(ui.next:isEnabled(), false, 'next')
        eq(ui.prev:isEnabled(), false, 'prev')
    end)

    filters.PanelWorld:destroyChildren()
    ui:hide()
end

local function run()
    testBestiary()
    testHighscores()
end

function init()
    scheduleEvent(function()
        local ok, err = pcall(run)
        if not ok then
            failed = failed + 1
            g_logger.info('LUATEST FAIL setup ' .. tostring(err))
        end
        g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
        scheduleEvent(function() g_app.exit() end, 1200)
    end, 3000)
end

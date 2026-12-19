-- Pictures of the screens whose own suite takes none, for the cards of docs/catalogo (docs/catalogo/README.md).
--   powershell -File tools\run_lua_tests.ps1 -Suite catalogo
--   python tools/capturas_catalogo.py --suite catalogo
-- Every screen is opened with simulated data, captured as wtest_cat_<name>.png and closed. The place of each one goes to
-- wtest_cat_rects.json, read by capturas_catalogo.py, so these cards need no "recorte".
-- Nothing here talks to a real server.

local passed, failed = 0, 0
local function report(name, ok, detail)
    if ok then passed = passed + 1; g_logger.info('LUATEST PASS ' .. name)
    else failed = failed + 1; g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(detail or '')) end
end

local RECTS_FILE = '/wtest_cat_rects.json'
local shots, rects = {}, {}
-- open() builds the screen and returns the widget (or a rect) to cut; close() puts everything back
local function shot(name, open, close, wait)
    shots[#shots + 1] = { name = name, open = open, close = close, wait = wait or 500 }
end

local function root() return g_ui.getRootWidget() end
local function find(id) return root():recursiveGetChildById(id) end
local function rectOf(widget, margin)
    margin = margin or 0
    if type(widget) ~= 'userdata' then return widget end
    return { x = widget:getX() - margin, y = widget:getY() - margin, width = widget:getWidth() + 2 * margin,
        height = widget:getHeight() + 2 * margin }
end

-- functions replaced while a screen is open
local undo = {}
local function stub(target, values)
    for key, value in pairs(values) do
        table.insert(undo, { target, key, rawget(target, key), target[key] })
        target[key] = value
    end
end
local function restore()
    for i = #undo, 1, -1 do
        undo[i][1][undo[i][2]] = undo[i][3] ~= nil and undo[i][3] or undo[i][4]
    end
    undo = {}
end

-- gold in the hundreds of thousands, every other currency small
local function balanceOf(_, id)
    if id == ResourceTypes.BANK_BALANCE then return 12250000 end
    if id == ResourceTypes.GOLD_EQUIPPED then return 250000 end
    return 12
end

local function fakePlayer(values)
    return setmetatable(values or {}, { __index = function(_, key)
        local known = {
            getId = 1, getName = 'Catalogo Knight', getVocation = 11, getLevel = 412, isPremium = true, isMounted = false,
            getTotalMoney = 250000, isLocalPlayer = true, hasState = true,
            getPosition = { x = 32369, y = 32241, z = 7 },
            getOutfit = { type = 128, head = 78, body = 69, legs = 58, feet = 76, addons = 0 }
        }
        if key == 'isDestroyed' or key == 'getPaperdolls' then return nil end
        if key == 'getInventoryItem' then return function() return nil end end
        if key == 'getResourceBalance' then return balanceOf end
        local value = known[key]
        return function() if value == nil then return 0 end return value end
    end })
end

-- a panel or mini window alone on the screen, over the login background
local function float(window, height)
    window:setParent(root())
    window:show()
    if window.open then window:open() end
    window:setPosition({ x = 300, y = 120 })
    if height then window:setHeight(height) end
    window:raise()
    return window
end

------------------------------------------------------------------------------------------------------------ login
shot('tela_inicial', function()
    if EnterGame.hide then EnterGame.hide() end
    return { x = 0, y = 0, width = root():getWidth(), height = root():getHeight() }
end)

local box
local function closeBox() if box then box:destroy(); box = nil end end

shot('welcome', function()
    stub(CharacterList, { isVisible = function() return false end })
    EnterGame.showWelcome()
    return find('welcomeDialog')
end, function() find('welcomeDialog'):hide(); EnterGame.hide() end)

shot('connecting', function()
    box = displayCancelBox(tr('Connecting'), tr('Your character list is being loaded. Please wait.'))
    return box
end, closeBox)

shot('fila', function()
    signalcall(g_game.onLoginWait, 'Too many players online. You are at place 12 on the waiting list.', 200)
    return find('waitingWindow')
end, function() local w = find('waitingWindow'); stub(CharacterList, { hide = function() end, show = function() end, showAgain = function() end })
    w:getChildById('buttonAbort'):onClick()
end, 3000)

shot('fyi', function()
    local before = {}
    for _, child in ipairs(root():getChildren()) do before[child] = true end
    modules.game_interface.onLoginAdvice('Your Premium Account ends in 3 days.')
    for _, child in ipairs(root():getChildren()) do if not before[child] then box = child end end
    return box
end, closeBox)

--------------------------------------------------------------------------------------------------------- tutorial
local function T() return modules.game_tutorial.TutorialController end
-- the crest of these windows stands above the frame
local CREST = 36
local function withCrest(window)
    -- read when the picture is taken: the window has its place only after the layout
    return function()
        local rect = rectOf(window)
        return { x = rect.x, y = rect.y - CREST, width = rect.width, height = rect.height + CREST }
    end
end
local function closeHints() modules.game_tutorial.closeHintWindows() end

shot('dica_combate', function() T():onTutorialHint(4); return find('combatBasicsWindow') end, closeHints)
shot('dica_arrival', function() T():onTutorialHint(8); return find('arrivalMainWindow') end, closeHints)
shot('dica_welcome', function() T():onTutorialHint(13); return withCrest(find('welcomeToTibiaWindow')) end, closeHints, 1500)
shot('dica_world_awaits', function() T():onTutorialHint(14); return withCrest(find('worldAwaitsWindow')) end, closeHints)
for page, name in ipairs({ 'vocacoes', 'combate', 'loot' }) do
    shot('dawnport_' .. name, function()
        local popup = T():showDawnportPopup()
        T():setDawnportPage(page - 1)
        return withCrest(popup)
    end, function() T():closeDawnportPopup() end, 900)
end

shot('lens_help', function()
    local lens = modules.game_lenshelp
    local caption, text = lens.lensHelpText(lens.LensHelpWidgets.skillWindow)
    lens.showLensHelpBox(caption, text, { x = 600, y = 300 })
    return find('lenshelpBox') or root():getLastChild()
end, function() modules.game_lenshelp.hideLensHelpBox() end)

shot('mensagem', function()
    signalcall(g_game.onServerError, 0x14, 'You cannot do this.')
    return function() return modules.game_resultdialog.getBox() end
end, function() modules.game_resultdialog.getBox():destroy() end)

--------------------------------------------------------------------------------------------------- mini windows
shot('player_guide', function()
    local guide = modules.game_playerguide
    stub(Spells, { isUnlocked = function(info) return info.name ~= 'Light Healing' end })
    guide.showLevelUp(8, guide.getNewSpells(1, 7, 8))
    return float(guide.playerGuideWindow, 330)
end, function() modules.game_playerguide.offline(); modules.game_playerguide.playerGuideWindow:hide() end)

shot('unjustified', function()
    g_modules.ensureModuleLoaded('game_unjustifiedpoints')
    local points = modules.game_unjustifiedpoints
    float(points.unjustifiedPointsWindow)
    points.onUnjustifiedPointsChange({ killsDay = 67, killsDayRemaining = 1, killsWeek = 40, killsWeekRemaining = 3,
        killsMonth = 20, killsMonthRemaining = 8, skullTime = 12 })
    points.onSkullChange({ isLocalPlayer = function() return true end }, SkullRed)
    points.onOpenPvpSituationsChange(2)
    return points.unjustifiedPointsWindow
end, function() modules.game_unjustifiedpoints.unjustifiedPointsWindow:hide() end)

shot('vip', function()
    local vip = modules.game_viplist
    vip.onVipGroupChange({ { 1, 'Enemies', false }, { 2, 'Friends', false }, { 3, 'Trading Partner', false } }, 5)
    vip.onAddVip(1, 'Alba Norte', VipState.Online, 'Druid', 1, false, {})
    vip.onAddVip(2, 'Bruno Vale', VipState.Offline, '', 3, false, {})
    vip.onAddVip(3, 'Celia Brava', VipState.Pending, '', 5, false, {})
    vip.onAddVip(4, 'Dario Monte', VipState.Training, '', 0, false, {})
    return float(vip.vipWindow, 200)
end, function() modules.game_viplist.vipWindow:hide() end)

shot('party', function()
    -- the rows are the component of the list (TibiaBattleListEntryParty): the real members come from the map
    g_modules.ensureModuleLoaded('game_partylist')
    local window = float(modules.game_partylist.getWindow(), 200)
    stub(g_game, { getLocalPlayer = function() return fakePlayer({ getPosition = function() return { x = 100, y = 100, z = 7 } end }) end })
    local function creature(id, name, health, shield, x, look)
        return { getId = function() return id end, getName = function() return name end,
            getOutfit = function() return { type = look } end, getHealthPercent = function() return health end,
            getSkull = function() return SkullNone end, getShield = function() return shield end,
            getEmblem = function() return EmblemNone end, getIcons = function() return {} end,
            isMonster = function() return false end, getPosition = function() return { x = x, y = 101, z = 7 } end,
            showStaticSquare = function() end, hideStaticSquare = function() end }
    end
    local panel = window:recursiveGetChildById('partyPanel') or window:getChildById('contentsPanel')
    for i, data in ipairs({ { 'Alba Norte', 92, ShieldYellowSharedExp, 102, 136, 80 }, { 'Bruno Vale', 55, ShieldBlueSharedExp, 101, 130, 35 },
        { 'Celia Brava', 70, ShieldBlue, 140, 138, 60 } }) do
        local row = g_ui.createWidget('TibiaBattleListEntryParty', panel)
        row:setup(creature(i, data[1], data[2], data[3], data[4], data[5]), true)
        row:setManaPercent(data[6])
        if data[4] > 120 then row:setOutOfRange(true) end
    end
    return window
end, function() modules.game_partylist.getWindow():hide() end)

---------------------------------------------------------------------------------------------------------- outfit
local OUTFITS = { { 128, 'Citizen', 3, 0 }, { 129, 'Hunter', 3, 0 }, { 130, 'Mage', 1, 0 }, { 131, 'Knight', 1, 0 },
    { 132, 'Nobleman', 2, 0 }, { 133, 'Summoner', 0, 0 }, { 134, 'Warrior', 3, 0 }, { 143, 'Barbarian', 3, 0 } }
local MOUNTS = { { 368, 'Widow Queen', 0 }, { 369, 'Racing Bird', 0 }, { 370, 'War Bear', 0 } }
local function outfitWindow(mode, modeValue, podiumItem, outfits, worn)
    stub(g_game, { getLocalPlayer = function() return fakePlayer() end, getCharacterName = function() return 'Catalogo' end })
    g_game.disableFeature(GameWingsAurasEffectsShader)
    modules.game_outfit.saveSettings = function() end
    signalcall(g_game.onOutfitWindowMountState, mode == 5, false)
    signalcall(g_game.onOutfitWindowMode, mode, modeValue, {}, { x = 100, y = 200, z = 7 }, podiumItem, 2, mode == 5, mode == 5, 2)
    modules.game_outfit.create({ getOutfit = function() return worn end }, outfits, nil, mode == 5 and table.copy(MOUNTS) or {},
        {}, {}, {}, {}, {})
    return find('outfitWindow')
end
local function closeOutfit() modules.game_outfit.destroy() end

shot('podio', function()
    return outfitWindow(5, 0, 35973, table.copy(OUTFITS), { type = 128, head = 78, body = 69, legs = 58, feet = 76,
        addons = 3, mount = 368, familiar = 0 })
end, closeOutfit, 900)
shot('hireling', function()
    return outfitWindow(3, 4000000000, 0, { { 1107, 'Hireling Banker', 0, 0 }, { 1108, 'Hireling Cook', 0, 0 },
        { 1109, 'Hireling Trader', 0, 0 } }, { type = 1107, head = 10, body = 20, legs = 30, feet = 40, addons = 0,
        mount = 0, familiar = 0 })
end, closeOutfit, 900)
shot('podio_criatura', function()
    local RACES = { [21] = { 'rat', 21 }, [35] = { 'demon', 35 }, [34] = { 'dragon', 34 }, [39] = { 'dragon lord', 39 },
        [56] = { 'cave rat', 56 }, [26] = { 'rotworm', 26 } }
    stub(g_things, { getRaceData = function(id)
        local race = RACES[id]
        return { raceId = id, name = race and race[1] or '', outfit = { type = race and race[2] or 0, head = 0, body = 0, legs = 0,
            feet = 0, addons = 0 } }
    end })
    local list = {}
    for _, id in ipairs({ 21, 26, 34, 35, 39, 56 }) do
        list[#list + 1] = { id, '', { type = 0, auxType = 0, head = 0, body = 0, legs = 0, feet = 0, addons = 0 } }
    end
    signalcall(g_game.onConfigureCreaturePodium, { type = 0, auxType = 0 }, 35, false, list, { x = 100, y = 200, z = 7 }, 38706,
        1, true, true, Directions.South)
    return modules.game_creaturepodium.getWindow()
end, function() modules.game_creaturepodium.close() end, 900)
shot('memorial', function()
    signalcall(g_game.onOutfitMemorial, 500000000, 750000000, 1000000000, { 'Alba Norte' }, {}, { 'Bruno Vale', 'Celia Brava' },
        10, 20, 30, 40, 50, 60, {}, {}, {})
    return modules.game_outfitmemorial.getWindow()
end, function() modules.game_outfitmemorial.close() end)

-------------------------------------------------------------------------------------------------------- rewards
shot('prey', function()
    stub(g_game, { getLocalPlayer = function() return fakePlayer() end, preyRequest = function() end })
    local function look(id) return { type = id, head = 0, body = 0, legs = 0, feet = 0, addons = 0 } end
    local soon = 3600 * 5
    signalcall(g_game.onPreyRerollPrice, 61800, 1, 5)
    signalcall(g_game.onPreyActive, 0, 'demon', look(35), 0, 25, 10, 5400, soon, 0, 0)
    signalcall(g_game.onPreySelection, 1, { 'rat', 'rotworm', 'dragon', 'dragon lord', 'cyclops', 'orc', 'minotaur', 'ghoul',
        'scorpion' }, { look(21), look(26), look(34), look(39), look(22), look(5), look(25), look(18), look(43) }, 0)
    signalcall(g_game.onPreyLocked, 2, 0, 0)
    modules.game_prey.show()
    return modules.game_prey.preyWindow or find('preyWindow')
end, function() modules.game_prey.hide() end, 900)

shot('highscores', function()
    local ui = modules.game_highscore.highscoreController.ui
    ui:show(); ui:raise()
    return ui
end, function() modules.game_highscore.highscoreController.ui:hide() end, 900)

shot('quest_log', function()
    local controller = modules.game_questlog.questLogController
    stub(g_game, { requestQuestLog = function() end, requestQuestLine = function() end })
    controller:onFilterQuestLog({ text = 'Alphabetically (A-Z)' })
    signalcall(g_game.onQuestLog, { { 1, 'Cults of Tibia', false }, { 2, 'The Dream Courts', false },
        { 3, 'The Explorer Society', true }, { 4, 'The Inquisition', false } })
    -- the options of the order are translated: the choice goes by their data
    local order = controller.ui:recursiveGetChildById('comboBoxFilter')
    for _, option in ipairs({ 'Completed on Top', 'Alphabetically (A-Z)' }) do
        order:setCurrentOptionByData(option)
        assert(controller.currentSortOrder == option, 'order not applied: ' .. option)
        assert(order:getText() ~= option, 'order not translated: ' .. option)
    end
    controller.ui:show(); controller.ui:raise()
    local list = controller.ui.panelQuestLog.areaPanelQuestList.questList
    local row = list:getChildById('4')
    if row then row:onClick() end
    signalcall(g_game.onQuestLine, 4, { { 'Mission 1: Interrogation', 'Your mission is to investigate the 5 guards in Thais '
        .. 'regarding the heretics.', 401 }, { 'Mission 2: Eclipse', 'Use the witches\' grimoire at the coven.', 402 } })
    return controller.ui
end, function() modules.game_questlog.questLogController:close() end, 900)

-- 0xE4 in the official order (tests/lua/rewardwall)
local rewardHandler
shot('reward_wall', function()
    stub(g_game, { getLocalPlayer = function() return fakePlayer({ getResourceBalance = function(_, id)
        return ({ [ResourceTypes.DAILYREWARD_STREAK] = 5, [ResourceTypes.DAILYREWARD_JOKERS] = 2 })[id] or 0 end }) end,
        sendOpenRewardWall = function() end })
    local register = ProtocolGame.registerOpcode
    ProtocolGame.registerOpcode = function(opcode, callback)
        if opcode == 0xE4 then rewardHandler = callback end
        return register(opcode, callback)
    end
    g_modules.getModule('game_rewardwall'):reload()
    ProtocolGame.registerOpcode = register
    modules.game_rewardwall.rewardWallController:onGameStart()
    local p = {}
    local function add(...) for _, value in ipairs({ ... }) do p[#p + 1] = value end end
    local function count(kind, free, premium) add(1, kind, free, 1, kind, premium) end
    add(7); count(4, 2, 4); count(2, 1, 2)
    for _ = 1, 2 do add(1, 1, 25718, 'temple teleport scroll', 1) end
    add(1, 3, 30, 10, 1, 3, 30, 25); count(4, 3, 6); count(2, 1, 2); add(1, 3, 30, 20, 1, 3, 30, 50)
    add(7); for chance = 1, 7 do add(chance) end
    add(5)
    local position = 0
    local function take() position = position + 1; return assert(p[position], 'end of the packet') end
    rewardHandler(nil, { getU8 = take, getU16 = take, getU32 = take, getString = take })
    signalcall(g_game.onOpenRewardWall, 0, 0, 2, 0, '', 0, os.time() + 7200, 5, 2)
    local window = modules.game_rewardwall.rewardWallController.ui
    window:show(); window:raise()
    return window
end, function() modules.game_rewardwall.rewardWallController.ui:hide() end, 900)

-- the real static data is used for the names and looks of the monsters
local BOARD = { [86] = 500, [87] = 20, [88] = 300 }
local function board() return modules.game_taskboard.TaskBoardController end
local function openBoard()
    stub(g_game, { getLocalPlayer = function() return fakePlayer({ getResourceBalance = function(_, id) return BOARD[id] or 0 end }) end,
        bountyTaskAction = function() end, weeklyTaskAction = function() end, taskHuntingShopRequest = function() end,
        bountyPreferredAction = function() end, setBountyState = function() end })
    board().eliteData = nil
    board():show()
    return board().ui
end
local function closeBoard() board():hide() end
shot('task_bounty', function()
    local window = openBoard()
    local function task(index, race, kills, rarity)
        return { taskIndex = index, raceId = race, currentKills = 0, totalKills = kills, rewardXp = 5000 * (index + 1),
            rewardPoints = 7, rewardReroll = 1, rarity = rarity, isActive = 0, isCompleted = 0, isElite = 0, elitePoints = 0, dust = 0 }
    end
    local talismans = {}
    for i = 1, 4 do talismans[i] = { currentValue = 250, nextValue = 300, upgradeCost = 50 } end
    board():onBountyServerData({ rerollPoints = 3, claimDaily = 1, difficulty = 2, eliteEnabled = 0, rerollLimit = 10 },
        { task(0, 35, 400, 0), task(1, 34, 300, 1), task(2, 39, 250, 3) }, talismans)
    return window
end, closeBoard, 900)
shot('task_weekly', function()
    local window = openBoard()
    board():selectTab(board().TAB_WEEKLY)
    board():onWeeklyServerData({ difficulty = 2, currentPlayerLevel = 412, remainingDays = 4, totalTaskSlots = 6, maxExperience = 1000000,
        maxDeliveryExperience = 500000, completedKillTasks = 1, completedDeliveryTasks = 0, pointsEarned = 50, soulsealsEarned = 1,
        extraSlot = 0, unlockedDifficulty = 3, weeklyProgressFinished = 0, resetTimestamp = os.time() + 3 * 86400 },
        { { raceId = 35, current = 120, total = 400, state = 0 }, { raceId = 34, current = 300, total = 300, state = 1 },
            { raceId = 39, current = 1, total = 250, state = 0 } },
        { { slotIndex = 0, itemId = 3031, current = 100, total = 100, claimed = 0, state = 1 },
            { slotIndex = 1, itemId = 3035, current = 5, total = 100, claimed = 0, state = 0 } })
    return window
end, closeBoard, 900)
shot('task_shop', function()
    local window = openBoard()
    board():selectTab(board().TAB_SHOP)
    local function offer(id, kind, extra)
        local o = { id = tostring(id), offerType = tostring(kind), title = '', description = '', price = '100', bought = '0',
            lookType = '0', lookAddons = '0', itemId = '0', maxPurchases = '0', currentPurchases = '0', nextCost = '100', status = '0' }
        for k, v in pairs(extra or {}) do o[k] = v end
        return o
    end
    board():onShopData({ offer(0, 0, { title = 'Crystal Coin', itemId = '3043' }), offer(1, 4, { currentPurchases = '12', nextCost = '200' }),
        offer(2, 5), offer(3, 6, { price = '2500', nextCost = '2500' }), offer(4, 7, { price = '1000', nextCost = '1000' }) })
    return window
end, closeBoard, 900)

------------------------------------------------------------------------------------------------------- imbuing
local IMBUEMENTS = {}
for tier, group in ipairs({ 'Basic', 'Intricate', 'Powerful' }) do
    for i, entry in ipairs({ { 46, 'Vampirism' }, { 49, 'Void' }, { 1, 'Scorch' }, { 70, 'Strike' } }) do
        IMBUEMENTS[#IMBUEMENTS + 1] = { id = tier * 10 + i, name = group .. ' ' .. entry[2], description = '', group = group,
            imageId = entry[1] + tier - 1, duration = 72000, sources = {}, cost = ({ 7500, 60000, 250000 })[tier], premiumOnly = tier > 1 }
    end
end
local function openImbuing(active)
    stub(g_game, { getLocalPlayer = function() return fakePlayer() end })
    signalcall(g_game.onImbuementItem, 3288, 0, 3, active, IMBUEMENTS, {})
    return find('clearPanel'):getParent()
end
local function closeImbuing() find('clearPanel'):getParent():hide() end
shot('imbuing', function() return openImbuing({}) end, closeImbuing, 900)
shot('imbuing_ativo', function() return openImbuing({ [0] = { IMBUEMENTS[1], 36000, 15000 } }) end, closeImbuing, 900)

---------------------------------------------------------------------------------------------------------- wheel
local function openWheel(menu)
    local wheel = modules.game_wheel
    local W = wheel.WheelOfDestiny
    stub(g_game, { getLocalPlayer = function() return fakePlayer() end })
    W.saveWheelPresets = function() end
    local points = {}
    for i = 1, 36 do points[i] = ({ [15] = 50, [9] = 75, [14] = 75, [8] = 100, [16] = 50, [10] = 30 })[i] or 0 end
    local gems = { { gemID = 1, gemType = 2, locked = 0, gemDomain = 0, lesserBonus = 3, regularBonus = 12, supremeBonus = 1 },
        { gemID = 2, gemType = 1, locked = 1, gemDomain = 1, lesserBonus = 5, regularBonus = 8, supremeBonus = 0 },
        { gemID = 3, gemType = 0, locked = 0, gemDomain = 2, lesserBonus = 7, regularBonus = 0, supremeBonus = 0 } }
    W.internalPreset = { { presetName = 'Main', pointInvested = points, equipedGems = {}, availablePoints = 412, usedPoints = 380 } }
    W.currentPreset = W.internalPreset[1]
    W.onDestinyWheel(1, 1, 1, 1, 412, 0, points, {}, {}, gems, { [0] = 1, [1] = 3 }, { [0] = 0 }, 0)
    wheel.wheelWindow:show(); wheel.wheelWindow:raise()
    if menu then wheel.loadMenu(menu) end
    return wheel.wheelWindow
end
local function closeWheel() modules.game_wheel.loadMenu('wheelMenu'); modules.game_wheel.wheelWindow:hide() end
shot('roda', function() return openWheel() end, closeWheel, 1200)
shot('roda_gemas', function() return openWheel('gemMenu') end, closeWheel, 1200)
shot('roda_fragmentos', function() return openWheel('fragmentMenu') end, closeWheel, 1200)

------------------------------------------------------------------------------------------------- cyclopedia map
shot('mapa', function()
    g_minimap.saveOtmm = function() end
    stub(g_game, { getLocalPlayer = function() return fakePlayer() end })
    modules.game_interface.getRootPanel():show()
    local controller = modules.game_cyclopedia.controllerCyclopedia
    controller:onGameStart()
    -- the Controller runs its start in a later event
    scheduleEvent(function() modules.game_cyclopedia.show('map') end, 800)
    return function() return controller.ui end
end, function() modules.game_cyclopedia.controllerCyclopedia.ui:hide(); modules.game_interface.getRootPanel():hide() end, 3000)

------------------------------------------------------------------------------------------------------------- run
-- A caption, button or label of ours must fit in Portuguese: only data (names of spells, creatures, addresses) may end
-- in "...". Looked for in every screen, when its picture is taken.
local DATA = { details = true, name = true, words = true, formula = true, label = true }
local cutTexts = {}
local function findCutTexts(widget)
    if not widget:isExplicitlyVisible() then return end
    local text = widget:getText()
    if text ~= '' and not DATA[widget:getId()] and widget:getClassName() ~= 'UITextEdit' and
        (widget:isTextElided() or text:sub(-3) == '...') and not text:find('^Executioner') then
        cutTexts[widget:getId() .. ': ' .. text] = true
    end
    for _, child in ipairs(widget:getChildren()) do findCutTexts(child) end
end

-- the captions of the mini windows, in the width of a sidebar, with their own buttons
local function checkCaptions()
    local cut = {}
    local function walk(widget)
        local title = widget.captionText and widget:getChildById('miniwindowTitle')
        if title and title:getWidth() > 0 and (title:getText():sub(-3) == '...' or
            title:getTextSize().width > title:getWidth()) then
            cut[#cut + 1] = widget:getId() .. ': ' .. title:getText()
        end
        for _, child in ipairs(widget:getChildren()) do walk(child) end
    end
    walk(root())
    return table.concat(cut, ' | ')
end

-- the Action column of the hotkeys is 290 wide (keybins.lua)
local function checkKeybinds()
    local label, cut = g_ui.createWidget('KeybindsTableColumn', root()), {}
    for _, keybind in pairs(Keybind.defaultKeybinds) do
        local text = tr(keybind.category) .. ': ' .. tr(keybind.action)
        label:setText(text)
        if label:getTextSize().width > 284 then cut[#cut + 1] = text .. ' ' .. label:getTextSize().width end
    end
    -- the actions of the modules that start with the game
    for _, action in ipairs({ 'Show/hide Bestiary Tracker', 'Show/hide Bosstiary Tracker', 'Show/Hide kill tracker',
        'Show/hide Task Board', 'Open secondary battle list' }) do
        label:setText(tr('Windows') .. ': ' .. tr(action))
        if label:getTextSize().width > 284 then cut[#cut + 1] = label:getText() end
    end
    label:destroy()
    return table.concat(cut, ' | ')
end

local index = 0
local function nextShot()
    index = index + 1
    local entry = shots[index]
    if not entry then
        local list = {}
        for text in pairs(cutTexts) do list[#list + 1] = text end
        report('no text of ours is cut', #list == 0, table.concat(list, ' | '))
        for name, check in pairs({ captions = checkCaptions, keybinds = checkKeybinds }) do
            local ok, cut = pcall(check)
            report('no text is cut: ' .. name, ok and cut == '', cut)
        end
        g_resources.writeFileContents(RECTS_FILE, json.encode(rects))
        g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
        return scheduleEvent(function() g_app.exit() end, 1500)
    end
    local ok, target = pcall(entry.open)
    if not ok or not target then
        report(entry.name, false, ok and 'nothing to cut' or target)
        pcall(entry.close or function() end)
        restore()
        return scheduleEvent(nextShot, 100)
    end
    -- the balance boxes follow the packets of the server: read the simulated player now
    local isOnline = g_game.isOnline
    g_game.isOnline = function() return true end
    local refreshed, refreshError = pcall(UICurrentBalanceView.refreshAll)
    g_game.isOnline = isOnline
    if not refreshed then report(entry.name .. ' balances', false, refreshError) end
    scheduleEvent(function()
        local file = 'wtest_cat_' .. entry.name .. '.png'
        local done, err = pcall(function()
            if type(target) == 'function' then target = target() end
            local rect = rectOf(target)
            assert(rect.width > 20 and rect.height > 20, 'empty: ' .. rect.width .. 'x' .. rect.height)
            assert(rect.x >= 0 and rect.y >= 0 and rect.x + rect.width <= root():getWidth() and
                rect.y + rect.height <= root():getHeight(), 'out of the screen')
            findCutTexts(root())
            g_app.doScreenshot(file)
            rects[file] = { rect.x, rect.y, rect.x + rect.width, rect.y + rect.height }
        end)
        report(entry.name, done, err)
        scheduleEvent(function()
            local closed, why = pcall(entry.close or function() end)
            if not closed then report(entry.name .. ' close', false, why) end
            restore()
            scheduleEvent(nextShot, 200)
        end, 400)
    end, entry.wait)
end

function init()
    scheduleEvent(function()
        g_game.setClientVersion(g_game.getFixedClientVersion())
        g_game.setProtocolVersion(1540)
        modules.client_locales.setLocale('pt')
        nextShot()
    end, 3000)
end

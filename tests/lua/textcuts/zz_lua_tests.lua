-- Portuguese texts that must fit in their place, and the shrunk inventory panel with Expert Mode on.
--   powershell -File tools\run_lua_tests.ps1 -Suite textcuts
-- Each result goes to the log as "LUATEST PASS|FAIL <name>"; each screen is also saved as textcuts_<name>.png.

local passed, failed = 0, 0
local steps = {}

local function report(name, ok, detail)
    if ok then passed = passed + 1 else failed = failed + 1 end
    g_logger.info('LUATEST ' .. (ok and 'PASS ' or 'FAIL ') .. name .. ' ' .. (ok and '' or tostring(detail)))
end

-- open() shows the screen; check() runs once it is laid out
local function case(name, open, check)
    steps[#steps + 1] = { name = name, open = open, check = check }
end

local function fits(widget, label)
    local text, space = widget:getTextSize(), widget:getSize()
    g_logger.info(string.format('LUATEST SIZE %s text %dx%d widget %dx%d "%s"', label, text.width, text.height, space.width,
        space.height, widget:getText()))
    -- one line measures 15px, 2 more than the labels made for it
    assert(text.width <= space.width and text.height <= space.height + 2, label .. ' does not fit')
end

local function inside(widget, frame, label)
    local a, b = widget:getRect(), frame:getRect()
    assert(a.x >= b.x and a.x + a.width <= b.x + b.width and a.y + a.height <= b.y + b.height, label .. ' leaves its frame')
end

local function cyclopediaWidget(id)
    return modules.game_cyclopedia.controllerCyclopedia.ui:recursiveGetChildById(id)
end

for _, mode in ipairs({ 'move', 'stow', 'retrieve' }) do
    case('amount_' .. mode, function()
        modules.game_interface.openCountWindow({ mode = mode, itemId = 3031, count = 87, onAccept = function() end })
    end, function()
        local window = modules.game_interface.countWindow
        local message, bar = window:getChildById('message'), window:getChildById('countScrollBar')
        fits(message, 'message')
        local bottom = message:getY() + message:getTextSize().height
        assert(bottom <= bar:getY(), 'the text runs over the bar: ' .. bottom .. ' > ' .. bar:getY())
        modules.game_interface.closeCountWindow()
    end)
end

case('social_search', function()
    local social = modules.game_social
    social.requestTeamList = function() end
    social.sendFriendAction = function() end
    g_game.isOnline = function() return true end
    social.show()
    social.selectTab('search')
end, function()
    local found
    local function search(widget)
        if widget:getText() == tr('Search Character:') then found = widget end
        for _, child in ipairs(widget:getChildren()) do search(child) end
    end
    search(rootWidget)
    assert(found, 'label not found')
    fits(found, 'search label')
    modules.game_social.hide()
end)

case('boss_slots', function()
    local cyclopedia = modules.game_cyclopedia
    local race = 1500
    g_things.getRaceData = function() return { name = 'Brokul', outfit = { type = 1 }, raceId = race } end
    cyclopedia.show('items')
    cyclopedia.SelectWindow('bossSlot', false)
    local slot = { bossRace = 1, killCount = 12, lootBonus = 125, removePrice = 300000 }
    cyclopedia.Cyclopedia.loadBossSlots({
        boostedBossId = race, currentBonus = 125, nextBonus = 126, playerPoints = 320, totalPointsNextBonus = 350,
        todaySlotData = { lootBonus = 150, killBonus = 3, bossRace = 2, killCount = 2 }, bossIdSlotTwo = race,
        bossesUnlockedData = {}, isSlotOneUnlocked = true, bossIdSlotOne = race, slotOneData = slot,
        isSlotTwoUnlocked = true, slotTwoData = slot
    })
end, function()
    local left, right = cyclopediaWidget('LeftBase'), cyclopediaWidget('RightBase')
    for _, base in ipairs({ left, right }) do
        fits(base.ActivedBoss.EquipmentLabel, 'slot bonus')
        inside(base.ActivedBoss.EquipmentLabel, base, 'slot bonus')
    end
    local main = cyclopediaWidget('MainLabel')
    fits(main, 'boosted bonus')
    assert(main:getX() >= left:getX() + left:getWidth() and main:getX() + main:getWidth() <= right:getX(),
        'the bonus of the boosted boss runs over the slots')
    local info, bar = cyclopediaWidget('InfoLabel'), cyclopediaWidget('PointsBar')
    fits(info, 'next bonus')
    assert(info:getX() >= bar:getX() + bar:getWidth(), 'the next bonus runs over the bar')
end)

-- texts that come ready in English from the server, translated by trServer
case('anniversary_cards', function()
    local anniversary = modules.game_anniversary
    local window = anniversary.anniversaryController.ui
    window:show()
    window:raise()
    local list = window.content.area.list
    list:destroyChildren()
    for index, text in ipairs({ 'Presents from Santa Claus', 'Extra Bestiary Progress Chance for 2h', 'Weapon Proficiency XP for 2h',
        'Bounty Task XP for 2h' }) do
        local card = g_ui.createWidget('AnniversaryCard', list)
        card.title:setText('Dezembro 0' .. index)
        card.amount:setText('+100%')
        -- as anniversary.lua does: the text starts after the amount
        local left = 52 + card.amount:getTextSize().width + 4
        card.text:setMarginLeft(left)
        card.text:setWidth(278 - left)
        card.text:setText(trServer(text))
        assert(card.text:getText() ~= text, 'not translated: ' .. text)
    end
    -- the last day has every bonus in one text
    local parts = {}
    for _, text in ipairs({ 'Bonus Loot', 'Bounty Task XP', 'Weapon Proficiency XP', 'Extra Bestiary Progress Chance', 'Onslaught',
        'Ruse', 'Momentum', 'Transcendence', 'Amplification for 2h' }) do
        parts[#parts + 1] = '+100% ' .. trServer(text)
    end
    local last = list:getChildByIndex(4)
    last.amount:setText('')
    last.text:setMarginLeft(52)
    last.text:setWidth(226)
    last.text:setText(table.concat(parts, ', '))
end, function()
    local window = modules.game_anniversary.anniversaryController.ui
    for _, card in ipairs(window.content.area.list:getChildren()) do
        inside(card.text, card.inner, 'reward')
        assert(card.text:getY() + card.text:getTextSize().height <= card.claim:getY() or
            card.text:getX() + card.text:getTextSize().width <= card.claim:getX(), 'the reward runs over the button')
    end
    window:hide()
end)

case('store_description', function()
    local store = modules.game_store
    local ui = store.controllerShop.ui
    ui:show()
    ui:raise()
    local text = '<i>Sleep in a bed to restore soul, mana and hit points and to train your skills!</i>\n\n' ..
        '{house}\n{boxicon}comes in 2 boxes which can only be unwrapped by purchasing character, put the 2 parts together ' ..
        'to get a functional bed\n{useicon}use it to sleep in it\n' ..
        '{usablebyallicon}if not already occupied, it can be used by every Premium character that has access to the house'
    store.onParseStoreCreateProducts({ categoryName = 'Extra Services', menuFilter = {}, offers = {
        { name = 'Character Name Change', itemId = 3288, description = text, subOffers = { { id = 1, price = 100,
            basePrice = 100, count = 1, state = 0, validUntil = 0, coinType = 1, disabled = false } } } } })
    store.onParseStoreOfferDescriptions(1, text)
    ui.panelItem.listProduct:focusChild(ui.panelItem.listProduct:getFirstChild())
end, function()
    local ui = modules.game_store.controllerShop.ui
    assert(ui.panelItem.lblName:getText() == 'Troca de Nome do Personagem', 'name: ' .. ui.panelItem.lblName:getText())
    local all = {}
    for _, line in ipairs(ui.panelItem.descriptionPanel.descriptionScrollArea:getChildren()) do
        all[#all + 1] = line.text:getText()
        fits(line.text, 'description line')
    end
    all = table.concat(all, '|')
    assert(all:find('Durma em uma cama', 1, true), all)
    assert(all:find('vem em 2 caixas', 1, true), all)
    assert(not all:find('Premium character', 1, true), 'English left: ' .. all)
    ui:hide()
end)

case('magical_archive', function()
    modules.game_cyclopedia.SelectWindow('magicalArchives', false)
end, function()
    for _, id in ipairs({ 'leftNames', 'rightNames' }) do
        local text = cyclopediaWidget(id):getChildById('text')
        fits(text, id)
        assert(not text:getText():find('...', 1, true), id .. ' cut: ' .. text:getText())
    end
    for _, id in ipairs({ 'combatTab', 'additionalTab', 'runeTab' }) do
        local tab = cyclopediaWidget(id)
        fits(tab, id)
        -- the name is centered and moved 9px to the right, after the icon
        local icon = tab:getChildById('icon')
        local start = tab:getX() + (tab:getWidth() - tab:getTextSize().width) / 2 + 9
        assert(start >= icon:getX() + icon:getWidth(), id .. ' runs under its icon')
    end
    modules.game_cyclopedia.controllerCyclopedia.ui:hide()
end)

case('shrunk_inventory', function()
    local inventory = modules.game_inventory
    local ui = inventory.inventoryController.ui
    modules.client_background.hide()
    ui.offPanel.blessings:show()
    g_game.getExpertPvpMode = function() return true end
    inventory.inventoryController:__onGameStart()
    ui.onPanel:hide()
    ui.offPanel:show()
    ui.offPanel.expert.onClick(ui.offPanel.expert)
end, function()
    local off = modules.game_inventory.inventoryController.ui.offPanel
    local r = off:getRect()
    g_logger.info(string.format('LUATEST RECT shrunk %d %d %d %d', r.x, r.y, r.width, r.height))
    for _, id in ipairs({ 'whiteDoveBox', 'whiteHandBox', 'yellowHandBox', 'redFistBox' }) do
        assert(off[id]:isVisible(), id .. ' hidden')
        inside(off[id], off, id)
        assert(off[id]:getY() + off[id]:getHeight() <= off.stop:getY(), id .. ' over Stop')
    end
end)

-- the Store is asked for the right page; nothing is sent
local storePage
local function watchStore()
    storePage = nil
    modules.game_store.openCategoryLink = function(category) storePage = 'category ' .. category end
    modules.game_store.openOfferLink = function(offer) storePage = 'offer ' .. offer end
end

case('blessings', function()
    watchStore()
    local blesses = {}
    for i, flag in ipairs({ 2, 4, 8, 16, 32, 64, 128, 256 }) do
        blesses[i] = { blessBitwise = flag, playerBlessCount = i % 2, store = 0 }
    end
    g_game.requestBless = function() end
    modules.game_blessing.show()
    modules.game_blessing.onUpdateBlessDialog({ blesses = blesses, premium = 1, promotion = 30, pvpMinXpLoss = 5, pvpMaxXpLoss = 8,
        pveExpLoss = 8, equipPvpLoss = 70, equipPveLoss = 7, skull = 0, aol = 0, logs = {} })
end, function()
    local window = modules.game_blessing.getWindow()
    window.record.entries:getChildren()[2].store.onClick()
    assert(storePage == 'offer ' .. StoreOfferLink.WisdomOfSolitude, 'store page: ' .. tostring(storePage))
    modules.game_blessing.hide()
end)

for _, premium in ipairs({ false, true }) do
    case('imbuing_' .. (premium and 'premium' or 'free'), function()
        watchStore()
        g_game.getLocalPlayer().isPremium = function() return premium end
        local imbuements = {}
        for tier, group in ipairs({ 'Basic', 'Intricate', 'Powerful' }) do
            imbuements[tier] = { id = tier, name = group .. ' Strike', group = group, imageId = 1, description = 'x',
                cost = 7500, duration = 72000, sources = {}, successRate = 100, protectionCost = 0, premiumOnly = tier > 1 }
        end
        signalcall(g_game.onImbuementItem, 3364, 0, 2, {}, imbuements, {})
    end, function()
        local tier = rootWidget:recursiveGetChildById('tier3')
        fits(tier:getChildById('label'), 'tier')
        assert(tier:isChecked() == not premium, 'blue look')
        tier.onClick()
        assert((storePage == 'category ' .. StoreCategoryLink.PremiumTime) == not premium, 'store page: ' .. tostring(storePage))
        g_game.getLocalPlayer().isPremium = function() return true end
        modules.game_imbuing.hide()
    end)
end

case('death', function()
    modules.game_playerdeath.openWindow(0, 60, true)
end, function()
    modules.game_playerdeath.deathController.ui:destroy()
end)

case('highscore', function()
    local vocations = { { 0xFFFFFFFF, '(all)' }, { 1, 'Knights' }, { 2, 'Paladins' } }
    local categories = { { 0, 'Experience Points' }, { 1, 'Fist Fighting' }, { 4, 'Axe Fighting' } }
    modules.game_highscore.onProcessHighscores({ 'Canary' }, 'Canary', {}, 0, vocations, categories, 1, 1,
        { { 1, 'Fenrir Vox', '', 8, 'Canary', 250, true, 123456 } }, os.time() - 300, 0xFFFFFFFF, 4, false)
    modules.game_highscore.highscoreController.ui:show()
    modules.game_highscore.highscoreController.ui:raise()
end, function()
    local ui = modules.game_highscore.highscoreController.ui
    assert(ui.filters.categoryBox:getText() == tr('Axe Fighting'), 'category: ' .. ui.filters.categoryBox:getText())
    assert(ui.filters.categoryBox:getCurrentOption().data == 4, 'category id')
    fits(ui.last_update, 'last update')
    ui:hide()
end)

case('imbuement_countdown', function()
    modules.game_imbuementtracker.onUpdateImbuementTracker({ { slot = 1, totalSlots = 2, item = Item.create(3364), slots = {
        [1] = { id = 0, iconId = 1, name = 'Basic Void', duration = 50, state = true },
        [2] = { id = 1, iconId = 1, name = 'Basic Strike', duration = 50, state = false } } } })
    modules.game_imbuementtracker.imbuementTracker:show()
end, function()
    local cells = modules.game_imbuementtracker.imbuementTracker.contentsPanel:getFirstChild().imbuementSlots
    local running, paused = cells:getChildById('slot0').remainingTime:getText(), cells:getChildById('slot1').remainingTime:getText()
    assert(running == '49s' or running == '48s', 'running: ' .. running)
    assert(paused == '50s', 'paused: ' .. paused)
    modules.game_imbuementtracker.imbuementTracker:hide()
end)

case('unjustified', function()
    local window = modules.game_unjustifiedpoints.unjustifiedPointsWindow
    modules.game_interface.getRightPanel():addChild(window)
    window:open()
end, function()
    local title = modules.game_unjustifiedpoints.unjustifiedPointsWindow:getChildById('miniwindowTitle')
    g_logger.info('LUATEST SIZE title ' .. title:getText())
    assert(title:getText() ~= 'Unjustified Points', 'title in English')
end)

for _, tab in ipairs({ 'friends', 'badges', 'assemble', 'config' }) do
    case('social_' .. tab, function()
        local social = modules.game_social
        social.requestTeamList = function() end
        social.sendFriendAction = function() end
        g_game.isOnline = function() return true end
        social.show()
        social.selectTab(tab)
    end, function()
        modules.game_social.hide()
    end)
end

for _, page in ipairs({ 'items', 'charms', 'bestiary' }) do
    case('cyclopedia_' .. page, function()
        modules.game_cyclopedia.show(page)
        modules.game_cyclopedia.SelectWindow(page, false)
    end, function()
        modules.game_cyclopedia.controllerCyclopedia.ui:hide()
    end)
end

case('client_help', function()
    modules.client_options.show()
    modules.client_options.startClientHelp()
end, function()
    assert(modules.game_lenshelp.isLensHelpActive(), 'lens off')
    modules.game_lenshelp.stopLensHelp()
end)

local function finish(locale)
    modules.client_locales.setLocale(locale)
    g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
    scheduleEvent(function() g_app.exit() end, 300)
end

function init()
    scheduleEvent(function()
        local before = modules.client_locales.getCurrentLocale().name
        local player = setmetatable({
            getId = function() return 1 end,
            getName = function() return 'Fenrir Vox' end,
            getVocation = function() return 11 end,
            isPremium = function() return true end,
            getVocationNameByClientId = function() return 'Elite Knight' end,
            getOutfit = function() return { type = 128, head = 78, body = 69, legs = 58, feet = 76, addons = 0 } end,
            getPosition = function() return { x = 32369, y = 32241, z = 7 } end,
            getInventoryItem = function() return nil end
        }, { __index = function() return function() return 0 end end })
        g_game.getLocalPlayer = function() return player end
        g_game.setClientVersion(1540)
        g_game.setProtocolVersion(1540)
        g_minimap.saveOtmm = function() end
        ProtocolGame.registerOpcode = function() end
        ProtocolGame.unregisterOpcode = function() end
        pcall(function() modules.client_entergame.EnterGame.hide() end)
        modules.game_interface.getRootPanel():show()
        modules.game_cyclopedia.controllerCyclopedia:onGameStart()
        modules.client_locales.setLocale('pt')
        local index = 0
        local function nextStep()
            index = index + 1
            local step = steps[index]
            if not step then
                return finish(before)
            end
            local ok, err = pcall(step.open)
            if not ok then
                report(step.name, false, err)
                return scheduleEvent(nextStep, 100)
            end
            scheduleEvent(function() g_app.doScreenshot('textcuts_' .. step.name .. '.png') end, 600)
            scheduleEvent(function()
                report(step.name, pcall(step.check))
                nextStep()
            end, 1100)
        end
        nextStep()
    end, 2500)
end

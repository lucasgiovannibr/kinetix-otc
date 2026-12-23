-- Prey, Task Board and Quest Log as the official 15.40: explanations and questions of the Prey window, the notice for who
-- has not reached the main continent (0x9F), tooltips and purchase question of the Task Board, order, tooltips and
-- selection of the Quest Log. Simulated session, no server.
--   powershell -File tools\run_lua_tests.ps1 -Suite preytarefas
-- The captures wtest_preytarefas_*.png are checked by eye.

local passed, failed = 0, 0
local function report(name, ok, detail)
    if ok then passed = passed + 1; g_logger.info('LUATEST PASS ' .. name)
    else failed = failed + 1; g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(detail or '')) end
end
local function test(name, fn) report(name, pcall(fn)) end
local function eq(a, b, label)
    if a ~= b then error((label or 'value') .. ': expected ' .. tostring(b) .. ', got ' .. tostring(a), 2) end
end
local function has(text, part, label)
    if not tostring(text):find(part, 1, true) then
        error((label or 'text') .. ': "' .. part .. '" not in "' .. tostring(text) .. '"', 2)
    end
end

local RECORD = 'records/zz_preytarefas.txt'
local prey, board, quest = modules.game_prey, modules.game_taskboard, modules.game_questlog
local C = board.TaskBoardController
local protocol, language
local gold, wildcards, balances = 100000, 20, {}
local sent = {}
local saved = {}
local steps = {}
local function step(fn) steps[#steps + 1] = fn end
local function shot(name) step(function() g_app.doScreenshot('wtest_preytarefas_' .. name .. '.png') end) end

local function b8(v) return string.char(v % 256) end
local function b16(v) return b8(v) .. b8(math.floor(v / 256)) end
local function b32(v) return b16(v % 65536) .. b16(math.floor(v / 65536)) end
local function playerData(vocation, reachedMain)
    protocol:parseTestBuffer(b8(0x9F) .. b8(1) .. b32(os.time() + 864000) .. b8(vocation) .. b8(reachedMain and 1 or 0) ..
        b16(0) .. b8(0))
end

local function boxes()
    local list = {}
    for _, w in ipairs(g_ui.getRootWidget():getChildren()) do
        if w:getClassName() == 'UIMessageBox' and w:isVisible() then list[#list + 1] = w end
    end
    return list
end
local function box()
    local list = boxes()
    eq(#list, 1, 'message boxes')
    return list[1]
end
local function buttons(b)
    local texts = {}
    for _, w in ipairs(b:getChildById('holder'):getChildren()) do texts[#texts + 1] = w:getText() end
    return table.concat(texts, ',')
end
local function press(b, text)
    for _, w in ipairs(b:recursiveGetChildren()) do
        if w:getText() == text and w.onClick then signalcall(w.onClick, w); return end
    end
    error('no button ' .. text)
end

local function slot(n) return prey.preyWindow:getChildById('slot' .. (n + 1)) end
local function part(n, id) return slot(n):recursiveGetChildById(id) end
local function help(widget)
    local out = {}
    for _, line in ipairs(widget.helpLines()) do out[#out + 1] = type(line) == 'table' and line.text or line end
    return table.concat(out, '|')
end
local RANDOM = 'The bonus for your prey will be selected randomly from one of the following: damage boost, damage reduction, ' ..
    'bonus XP, improved loot.'

step(function()
    g_minimap.saveOtmm = function() end -- the explored minimap of the user stays as it is
    language = modules.client_locales.getCurrentLocale().name
    modules.client_locales.changeLocale('en')
    g_game.setClientVersion(g_game.getFixedClientVersion())
    if EnterGame and EnterGame.hide then EnterGame.hide() end
    local file = assert(io.open(RECORD, 'w'))
    file:write('< 100 000F\n< 200000 1D\n')
    file:close()
    g_game.playRecord('zz_preytarefas.txt')
end)
step(function() end)
step(function()
    protocol = g_game.getProtocolGame()
    assert(protocol, 'no protocol')
    os.remove(RECORD)
    saved.money, saved.balance = LocalPlayer.getTotalMoney, LocalPlayer.getResourceBalance
    LocalPlayer.getTotalMoney = function() return gold end
    LocalPlayer.getResourceBalance = function(_, kind)
        return kind == ResourceTypes.PREY_WILDCARDS and wildcards or balances[kind] or 0
    end
    for _, name in ipairs({ 'preyAction', 'preyRequest', 'bountyTaskAction', 'weeklyTaskAction', 'taskHuntingShopRequest',
        'taskHuntingShopPurchase', 'requestQuestLine', 'requestQuestLog' }) do
        saved[name] = g_game[name]
        g_game[name] = function(...) sent[#sent + 1] = { name, ... } end
    end
end)

-- who has not reached the main continent
step(function()
    playerData(0, false)
    test('main continent: the Prey window does not open and says why', function()
        prey.show()
        eq(prey.preyWindow:isVisible(), false, 'window')
        local b = box()
        eq(b.title:getText(), 'Prey not available'); eq(buttons(b), 'Ok')
        eq(b.content:getText(), 'Characters who have not reached the main continent cannot select a prey.')
        press(b, 'Ok'); eq(#boxes(), 0, 'closed'); eq(prey.preyWindow:isVisible(), false, 'still closed')
    end)
    test('main continent: the Task Board does not open and says why', function()
        C:show()
        eq(C:isShown(), false, 'window')
        local b = box()
        eq(b.title:getText(), 'Task Board not available'); eq(buttons(b), 'Ok')
        eq(b.content:getText(), 'Characters who have not reached the main continent cannot use the Task Board.')
        press(b, 'Ok'); eq(#boxes(), 0, 'closed')
    end)
    playerData(1, true)
    test('Prey without data from the server: only the status line', function()
        local text
        local status = modules.game_textmessage.displayStatusMessage
        modules.game_textmessage.displayStatusMessage = function(t) text = t end
        prey.show()
        modules.game_textmessage.displayStatusMessage = status
        eq(text, 'Server could not load all required data. Please try again!')
        eq(prey.preyWindow:isVisible(), false, 'window')
    end)
end)

step(function()
    signalcall(g_game.onPreyRerollPrice, 5000, 1, 5)
    signalcall(g_game.onPreyActive, 0, 'rotworm', { type = 26 }, 2, 30, 7, 3660, 7200, 5, 2)
    signalcall(g_game.onPreyInactive, 1, 0)
    local names, outfits = {}, {}
    for i = 1, 9 do names[i], outfits[i] = 'rat', { type = 21 } end
    signalcall(g_game.onPreySelection, 2, names, outfits, 30)
    prey.show()
end)
step(function()
    test('active: name and text of the bonus', function()
        has(help(part(0, 'creatureBox')), 'Type: Bonus XP|Killing your prey creature rewards +30% extra XP.')
        local _, reduction = prey.describeBonus(1, 12); eq(reduction, 'You take 12% less damage from your prey creature.')
        local _, loot = prey.describeBonus(3, 20)
        eq(loot, 'Your prey creature has a +20% chance to drop additional loot.')
    end)
    test('List Reroll: inactive, active and without gold', function()
        has(help(part(1, 'listReroll')), 'Click here for a new list with 9 creatures'); has(help(part(1, 'listReroll')), RANDOM)
        has(help(part(0, 'listReroll')), 'If you like to select another prey creature, click here to get a new list')
        has(help(part(0, 'listReroll')), 'Your current bonus +30% Bonus XP will not be affected.')
        gold = 100
        has(help(part(0, 'listReroll')), 'You do not have enough gold to buy a List Reroll.')
        gold = 100000
    end)
    test('bar of the free reroll: its own explanation and text', function()
        local bar = part(1, 'listReroll'):getChildById('timer')
        eq(help(bar), 'Your next List Reroll is free of charge.|You get a Free List Reroll every 20 hours for each slot.')
        eq(bar:getChildById('text'):getText(), 'Free')
        bar = part(0, 'listReroll'):getChildById('timer')
        has(help(bar), 'You will get your next Free List Reroll in 02:00.'); eq(bar:getChildById('text'):getText(), '02:00')
        bar = part(2, 'listReroll'):getChildById('timer')
        has(help(bar), 'in less than one minute.'); eq(bar:getChildById('text'):getText(), '< 1 min')
    end)
    test('choose a creature: inactive, active and without wildcards', function()
        has(help(part(1, 'pickSpecific')), 'Click here to choose your new prey creature from all available prey creatures.')
        has(help(part(0, 'pickSpecific')), 'click here to choose from all available creatures.')
        wildcards = 2
        has(help(part(0, 'pickSpecific')), 'Go to the Store to get more Prey Wildcards.|You do not have enough Prey Wildcards')
        wildcards = 20
    end)
    test('Bonus Reroll: inactive, active and without wildcards', function()
        has(help(part(1, 'bonusReroll')), 'You cannot use any Bonus Rerolls because no prey creature')
        has(help(part(0, 'bonusReroll')), RANDOM)
        wildcards = 0
        has(help(part(0, 'bonusReroll')), 'Go to the Store to get more Prey Wildcards.|Click here to get a bonus')
        eq(help(part(0, 'bonusReroll')):find('damage boost', 1, true), nil, 'short text')
        wildcards = 20
    end)
    test('confirm: nothing chosen, chosen, chosen with the bonus kept', function()
        has(help(part(2, 'confirm')), 'You still need to select a prey creature.')
        sent = {}
        signalcall(part(2, 'confirm').onClick, part(2, 'confirm')); eq(#sent, 0, 'no click')
        local first = part(2, 'grid'):getChildren()[1]
        first.onClick()
        has(help(part(2, 'confirm')), 'Click on this button to confirm Rat as your prey creature')
        has(help(part(2, 'confirm')), RANDOM)
        signalcall(g_game.onPreySelectionChangeMonster, 2, { 'rat' }, { { type = 21 } }, 0, 25, 5, 30)
        part(2, 'grid'):getChildren()[1].onClick()
        has(help(part(2, 'confirm')), 'You will benefit from the following bonus: +25% Damage Boost.')
        has(help(part(2, 'grid'):getChildren()[1]), 'You will benefit from the following bonus: +25% Damage Boost.')
    end)
    test('Kill Tracker: state of the automatic extension', function()
        local data = { name = 'Rotworm', timeLeft = 3660, bonusGrade = 7, bonusType = 2, bonusValue = 30, option = 2 }
        has(prey.describeActivePrey(data), 'Type: Bonus XP\nLock Prey: enabled\nKilling'); data.option = 1
        has(prey.describeActivePrey(data), 'Automatic Bonus Reroll: enabled'); data.option = 0
        has(prey.describeActivePrey(data), 'Automatic Extend Prey: disabled')
    end)
    signalcall(part(1, 'bonusReroll').onHoverChange, part(1, 'bonusReroll'), true)
end)
shot('prey')
step(function()
    local function ask(id, n) signalcall(part(n, id).onClick, part(n, id)); return box() end
    test('question: the last wildcards', function()
        wildcards = 5
        signalcall(g_game.onResourcesBalanceChange, 5, 20, ResourceTypes.PREY_WILDCARDS)
        local b = ask('pickSpecific', 0)
        eq(b.content:getText(), 'Are you sure you want to use the last 5 of your Prey Wildcards?\n\nGo to the Store to ' ..
            'purchase more Prey Wildcards!')
        press(b, 'No'); eq(prey.preyWindow:isVisible(), true, 'window back')
    end)
    test('notice: the wildcards ended after the button was drawn', function()
        wildcards = 1
        local b = ask('pickSpecific', 0)
        eq(b.title:getText(), 'Confirmation of Using Prey Wildcards'); eq(buttons(b), 'Cancel')
        has(b.content:getText(), 'There are not enough Prey Wildcards left.')
        press(b, 'Cancel'); eq(prey.preyWindow:isVisible(), true, 'window back')
        wildcards = 20
    end)
    test('notice: the gold ended after the button was drawn', function()
        gold = 10
        local b = ask('listReroll', 0)
        eq(b.content:getText(), 'You only have 10 gold left. To buy a List Reroll, you need 5,000 gold.')
        eq(buttons(b), 'Cancel'); press(b, 'Cancel')
        gold = 100000
    end)
    test('the click on the bar is a click on the button', function()
        sent = {}
        local bar = part(1, 'listReroll'):getChildById('timer')
        signalcall(bar.onClick, bar)
        local b = box()
        has(b.content:getText(), 'Free List Reroll'); press(b, 'Yes')
        eq(sent[1][1], 'preyAction'); eq(sent[1][2], 1, 'slot'); eq(sent[1][3], 0, 'action')
    end)
    prey.hide()
end)

-- Task Board
local function monster(index, extra)
    local m = { raceId = 21, taskIndex = index, currentKills = 0, totalKills = 50, rewardXp = 1000, rewardPoints = 5,
        rewardReroll = 1, rarity = 0, isActive = 0, canClaim = 0, isEscalated = 0, isBestiaryCompleted = 0, isElite = 0,
        elitePoints = 0, dust = 0 }
    for k, v in pairs(extra or {}) do m[k] = v end
    return m
end
step(function()
    balances[ResourceTypes.BOUNTY_POINTS] = 10
    balances[ResourceTypes.TASK_HUNTING] = 150
    C:show()
    C:onBountyServerData({ rerollPoints = 0, claimDaily = 0, difficulty = 1, eliteEnabled = 0, rerollLimit = 10 },
        { monster(0, { isActive = 1, currentKills = 3 }) }, { { currentValue = 250, nextValue = 0, upgradeCost = 0 },
        { currentValue = 250, nextValue = 300, upgradeCost = 50 } })
end)
step(function()
    local panel = C:getPanel('bounty')
    test('bounty: a running task keeps Claim Reward off and says why', function()
        local action = panel.cards:getChildren()[1].action
        eq(action:getText(), 'Claim Reward'); eq(action:isEnabled(), false)
        eq(action:getTooltip(), 'Finish the task to claim the reward.')
    end)
    test('bounty: no rerolls left', function()
        eq(panel.setup.reroll:isEnabled(), false); eq(panel.setup.reroll:getTooltip(), 'You have no rerolls left.')
    end)
    test('talisman: highest level and missing points', function()
        eq(panel.talisman.entries[1].upgrade:getText(), 'Max')
        has(panel.talisman.entries[1].upgrade:getTooltip(), 'cannot be upgraded any further')
        eq(panel.talisman.entries[2].upgrade:getTooltip(), 'You do not have enough Bounty Points.')
    end)
end)
shot('bounty')
step(function()
    C:onPreferredServerData({ { slot = 1, locked = 0 }, { slot = 2, locked = 1 }, { slot = 3, locked = 1 } }, {})
    C:showPreferred()
    test('weekly: one text when both tasks give the same XP', function()
        local text = C:getPanel('weekly').experience
        C.weeklyDifficultyPending = false
        C.weeklyHdr = { maxExperience = 5000, maxDeliveryExperience = 5000 }
        C:renderWeeklySummary(); eq(text:getText(), 'Each task rewards you with 5,000 XP.')
        C.weeklyHdr.maxDeliveryExperience = 2000
        C:renderWeeklySummary(); has(text:getText(), 'Each kill task will reward you with 5,000 XP')
    end)
end)
step(function()
    test('preferred: why a slot cannot be unlocked', function()
        local found = {}
        for _, w in ipairs(C.ui:recursiveGetChildren()) do
            if w:getId() == 'unlock' and w.cost then found[#found + 1] = w:getTooltip() end
        end
        eq(found[1], 'You do not have enough Bounty Points.'); eq(found[2], 'You must unlock the previous slots first.')
    end)
    C:hidePreferred()
    C:selectTab(C.TAB_SHOP)
    local function offer(id, status, price, kind, title)
        return { id = tostring(id), offerType = tostring(kind or 0), title = title or 'Crystal Coin', description = 'x',
            price = tostring(price), bought = status == 4 and '1' or '0', lookType = '0', lookAddons = '0', itemId = '3043',
            maxPurchases = '0', currentPurchases = '0', nextCost = tostring(price), status = tostring(status) }
    end
    C:onShopData({ offer(0, 0, 100, 0, 'Demon Trophy of the Very Old and Long Forgotten Hunters'), offer(1, 1, 100),
        offer(2, 2, 900), offer(3, 3, 100), offer(4, 4, 100), offer(5, 0, 5, 5) })
    C.eliteData.points = 50
    C:updateShopBalance()
end)
step(function()
    local cards = C:getPanel('shop').list:getChildren()
    test('shop: reasons of the server', function()
        eq(cards[1].buy:isEnabled(), true); eq(cards[2].buy:getTooltip(), 'Not available.')
        eq(cards[3].buy:getTooltip(), "You don't have enough Hunting Task Points.")
        eq(cards[4].buy:getTooltip(), 'Requires the base outfit.')
        eq(cards[5].buy:getTooltip(), 'You have already purchased this offer.')
    end)
    test('shop: the purchase question', function()
        signalcall(cards[1].buy.onClick, cards[1].buy)
        local b = box()
        eq(b:getChildById('title'):getText(), 'Confirm'); eq(b:getWidth(), 380, 'width')
        has(b:getChildById('content'):getText(), 'Would you like to buy "Demon Trophy')
        eq(b.preview.item:getItemId(), 3043, 'preview')
        eq(b.buttons.buy:getText(), 'Buy'); eq(b.buttons.cancel:getText(), 'Cancel')
        local content = b:getChildById('content')
        assert(content:getTextSize().width <= 348, 'text wider than the box: ' .. content:getTextSize().width)
        eq(#content:getChildren(), 1, 'one currency icon')
    end)
end)
shot('compra')
step(function()
    test('shop: Buy sends the offer, Cancel sends nothing', function()
        sent = {}
        press(box(), 'Cancel'); eq(#sent, 0, 'cancel'); eq(#boxes(), 0)
        C:buyItem(0); press(box(), 'Buy')
        eq(sent[1][1], 'taskHuntingShopPurchase'); eq(sent[1][2], 0)
        C.pendingPurchase = nil
    end)
    modules.client_locales.changeLocale('pt')
    C:buyItem('elite:promotion')
end)
shot('compra_pt')
step(function()
    C:closeConfirmation()
    modules.client_locales.changeLocale('en')
    C:hide()
end)

-- Quest Log
local K = quest.questLogController
local function rows()
    local out = {}
    for _, w in ipairs(K.ui.panelQuestLog.areaPanelQuestList.questList:getChildren()) do
        if w:isVisible() then out[#out + 1] = w end
    end
    return out
end
local function names()
    local out = {}
    for _, w in ipairs(rows()) do out[#out + 1] = w:getText() end
    return table.concat(out, ',')
end
local flags
step(function()
    quest.show()
    test('quest log: nothing chosen yet', function()
        eq(K.ui.panelQuestLineSelected:getText(), 'No quest line selected')
    end)
    sent = {}
    signalcall(g_game.onQuestLog, { { 990001, 'Beta', false }, { 990002, 'Alpha', true }, { 990003, 'Gamma', false } })
end)
step(function()
    local filter = K.ui:recursiveGetChildById('comboBoxFilter')
    test('quest log: names of the four orders', function()
        local out = {}
        for _, option in ipairs(filter.options) do out[#out + 1] = option.text end
        eq(table.concat(out, ','), 'Sort by Name (A-Z),Sort by Name (Z-A),Completed on Top,Completed on Bottom')
        filter:setCurrentOptionByData('Sort by Name (Z-A)')
    end)
    K.ui:recursiveGetChildById('checkboxShowComplete'):setChecked(true)
end)
step(function()
    test('quest log: Z-A, and the first line of the list was chosen by itself', function()
        eq(names(), 'Gamma,Beta,Alpha')
        assert(#sent > 0, 'no request'); eq(sent[1][1], 'requestQuestLine')
        assert(K.ui.panelQuestLineSelected:getText() ~= 'No quest line selected', 'title')
    end)
    test('quest log: tooltips and click of the pin', function()
        local beta = rows()[2]
        eq(beta.iconPin:getTooltip(), 'Pin this quest line to always show it at the top of the list.')
        signalcall(beta.iconPin.onClick, beta.iconPin)
        eq(names(), 'Beta,Gamma,Alpha'); eq(beta:isChecked(), true, 'chosen')
        eq(K.ui.panelQuestLineSelected:getText(), 'Beta')
        eq(beta.iconPin:getTooltip(), 'Remove pin from this quest line.')
    end)
end)
shot('quests')
step(function()
    test('quest log: unpin keeps the pin of the chosen line in view', function()
        local beta = rows()[1]
        signalcall(beta.iconPin.onClick, beta.iconPin)
        eq(names(), 'Gamma,Beta,Alpha'); eq(beta.iconPin:isVisible(), true)
    end)
    test('quest log: hiding the chosen line chooses the first one', function()
        local beta = rows()[2]
        eq(beta.iconShow:getTooltip(), 'Hide this quest line from this list.')
        signalcall(beta.iconShow.onClick, beta.iconShow)
        eq(beta.iconShow:getTooltip(), 'Always show this quest line in this list.')
        eq(names(), 'Gamma,Alpha'); eq(K.ui.panelQuestLineSelected:getText(), 'Gamma')
        signalcall(beta.iconShow.onClick, beta.iconShow) -- back as it was
    end)
    test('quest log: an empty list has no title', function()
        local search = K.ui:recursiveGetChildById('textEditSearchQuest')
        search:setText('zzzz'); eq(names(), '')
        eq(K.ui.panelQuestLineSelected:getText(), 'No quest line selected')
        search:clearText(); assert(#rows() > 0, 'list back')
    end)
    quest.hideWindow()
end)

step(function()
    LocalPlayer.getTotalMoney, LocalPlayer.getResourceBalance = saved.money, saved.balance
    modules.client_locales.changeLocale(language)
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
            scheduleEvent(nextStep, 350)
        end
    end
    scheduleEvent(nextStep, 3000)
end

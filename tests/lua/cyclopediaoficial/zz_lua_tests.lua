-- Cyclopedia offline tests: texts, tooltips and disabled states of the official client in the Bestiary (charms of the
-- creature, track box, loot), Bosstiary (track box), Charms, Items (limit of the Loot List), houses (numbers of the
-- refused bids), character (Store summary) and Magical Archive.
--   powershell -File tools\run_lua_tests.ps1 -Suite cyclopediaoficial
-- Each result goes to the log as "LUATEST PASS|FAIL <name>". Nothing here talks to a server.

local passed, failed = 0, 0
local shots = {} -- pages photographed after the tests: { name, function that shows it }
local handlers = {} -- opcode readers the screens register

local DIALOG, SELECTED = '#c0c0c0', '#f4f4f4'
local POSITIVE, NEGATIVE, MODIFIER_NEGATIVE = '#44ad25', '#d33c3c', '#ff9854'
local CAPTION, ONLINE = '#909090', '#60f860'
local OPCODE_CHARACTER_INFO = 0xDA
local registerOpcode, unregisterOpcode = ProtocolGame.registerOpcode, ProtocolGame.unregisterOpcode

local function report(name, ok, detail)
    if ok then
        passed = passed + 1
        g_logger.info('LUATEST PASS ' .. name)
    else
        failed = failed + 1
        g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(detail or ''))
    end
end

local function eq(actual, expected, label)
    if actual ~= expected then
        error((label or 'value') .. ': expected ' .. tostring(expected) .. ', got ' .. tostring(actual), 2)
    end
end

local function test(name, fn)
    local ok, err = pcall(fn)
    report(name, ok, err)
end

local function color(widget)
    return colortostring(widget:getColor()):sub(1, 7)
end

-- message with the values a handler reads, in order
local function fakeMsg(values)
    local position = 0
    local function read()
        position = position + 1
        assert(values[position] ~= nil, 'end of the packet')
        return values[position]
    end
    return {
        peekU8 = function() return values[position + 1] end,
        getU8 = read, getU16 = read, getU32 = read, getString = read
    }
end

-- the Controller runs its start in a later event, so the tests only begin after it
local function start()
    ProtocolGame.registerOpcode = function(opcode, handler) handlers[opcode] = handler end
    ProtocolGame.unregisterOpcode = function() end
    modules.game_cyclopedia.controllerCyclopedia:onGameStart()
end

local function run()
    g_game.setClientVersion(1540)
    g_game.setProtocolVersion(1540)
    g_minimap.saveOtmm = function() end
    modules.game_interface.getRootPanel():show()

    local cyclopedia = modules.game_cyclopedia
    local C, controller = cyclopedia.Cyclopedia, cyclopedia.controllerCyclopedia
    local money, race = 250000, 35
    local player = setmetatable({
        getId = function() return 1 end,
        getName = function() return 'Fenrir Vox' end,
        getVocation = function() return 11 end,
        isPremium = function() return true end,
        getVocationNameByClientId = function() return 'Elite Knight' end,
        getLevel = function() return 412 end,
        getTotalMoney = function() return money end,
        getResourceBalance = function() return money end,
        getOutfit = function() return { type = 128, head = 78, body = 69, legs = 58, feet = 76, addons = 0 } end,
        getPosition = function() return { x = 32369, y = 32241, z = 7 } end,
        getInventoryItem = function() return nil end
    }, { __index = function() return function() return 0 end end })
    g_game.getLocalPlayer = function() return player end
    C.Items.saveJson = function() end
    C.Items.loadJson = function() end
    C.Items.isInDropTracker = function() return false end

    local function find(id) return controller.ui:recursiveGetChildById(id) end
    local function menu(id)
        local button = find('Groups'):recursiveGetChildById(id)
        button.onClick(button)
    end
    local function character(values)
        handlers[OPCODE_CHARACTER_INFO](nil, fakeMsg(values))
    end
    local function cell(list, row, column)
        return list.data:getChildByIndex(row):getChildByIndex(column)
    end

    local sent = {}
    g_game.BuyCharmRune = function(...) sent[#sent + 1] = table.concat({ ... }, ',') end
    g_game.requestBestiaryOverview = function() end
    g_game.requestBestiarySearch = function() end
    g_game.sendStatusTrackerBestiary = function() end
    local CREATURE = 35

    local function charmData(assigned)
        local list = {}
        for id = 0, 24 do
            list[#list + 1] = { id = id, name = '', description = '', tier = id % 3, asignedStatus = assigned[id] ~= nil,
                raceId = assigned[id] or 0, removeRuneCost = assigned[id] and 500000 or 0 }
        end
        return { points = 800, resetAllCharmsCost = 1500000, finishedMonsters = { CREATURE }, charms = list,
            availableCharmSlots = 3 }
    end
    local function info() return find('CreatureInfo') end
    local function creature(level, loot)
        C.loadBestiarySelectedCreature({
            id = CREATURE, currentLevel = level, difficulty = 3, ocorrence = 1, killCounter = 1200, thirdDifficulty = 25,
            secondUnlock = 250, lastProgressKillCount = 1000, attackMode = 0, combat = {}, loot = loot or {}
        })
        find('CategoryList'):setVisible(false)
        info():setVisible(true)
    end
    local function click(widget) signalcall(widget.onClick, widget) end
    -- the box that asks for a confirmation: runs the button and returns its text
    local function answer(index)
        local box
        for _, child in ipairs(rootWidget:getChildren()) do
            if child:getChildById('holder') and child:isVisible() then box = child end
        end
        assert(box, 'confirmation box')
        local text = {}
        local function collect(widget)
            if widget:getText() ~= '' then text[#text + 1] = widget:getText() end
            for _, child in ipairs(widget:getChildren()) do collect(child) end
        end
        collect(box)
        click(box:getChildById('holder'):getChildByIndex(index))
        return table.concat(text, '|')
    end

    test('bestiary: slot of the charm, options by stage', function()
        cyclopedia.show('bestiary')
        C.loadCharms(charmData({}))
        creature(4)
        local combo, button = info().CharmCombo, info().AssignCharm
        eq(combo:isEnabled(), false, 'no slot chosen'); eq(button:isEnabled(), false)
        click(info().CharmMajor)
        eq(combo:isEnabled(), true, 'major'); eq(button:isEnabled(), true)
        eq(button:getText(), tr('Assign Charm')); eq(info().ClearPrice:isVisible(), false)
        click(info().CharmMajor)
        eq(combo:isEnabled(), false, 'second click leaves the slot')
        creature(3)
        click(info().CharmMajor)
        eq(combo:getCurrentOption().text, tr('Bestiary Stage 3 needed')); eq(button:isEnabled(), false)
        click(info().CharmMinor)
        eq(button:isEnabled(), true, 'minor with stage 3')
    end)

    test('bestiary: assign and clear ask before the packet', function()
        creature(4)
        click(info().CharmMajor)
        local id = info().CharmCombo:getCurrentOption().data
        click(info().AssignCharm)
        answer(1)
        eq(sent[#sent], '1,' .. id .. ',' .. CREATURE)
        -- the answer of the server: the charm is now of this creature
        money = 5000000
        C.loadCharms(charmData({ [id] = CREATURE }))
        eq(info().AssignCharm:getText(), tr('Clear Charm')); eq(info().AssignCharm:isEnabled(), true)
        eq(info().CharmCombo:isEnabled(), false); eq(info().ClearPrice:isVisible(), true)
        eq(info().ClearPrice:getText(), '500,000')
        click(info().AssignCharm)
        answer(1)
        eq(sent[#sent], '2,' .. id .. ',0')
        money = 100
        C.loadCharms(charmData({ [id] = CREATURE }))
        eq(info().AssignCharm:isEnabled(), false, 'no gold')
        eq(info():recursiveGetChildById('AssignCharmDisabledReason'):getTooltip(),
            tr('You do not have enough gold to clear this Charm.'))
        money = 250000
    end)

    test('bestiary: track box, hints of the loot and of the attack', function()
        creature(4, {
            { itemId = 3031, name = 'gold coin', diffculty = 0, specialEvent = 0 },
            { itemId = 3043, name = 'crystal coin', diffculty = 1, specialEvent = 1 },
            { itemId = 0, name = '', diffculty = 2, specialEvent = 0 },
            { itemId = 0, name = '', diffculty = 4, specialEvent = 1 }
        })
        local check = find('TrackCheck')
        eq(check:getTooltip(), tr('Check this box to track this creature in the Bestiary Tracker.'))
        C.setBestiaryTrackCheck(check, true)
        eq(check:getTooltip(), tr('Uncheck this box to stop the tracking of this creature.'))
        eq(check:getParent().TrackLimit:isVisible(), false)
        local hints = {}
        local function collect(widget)
            if widget:getTooltip() and widget:isVisible() then hints[widget:getTooltip()] = true end
            for _, child in ipairs(widget:getChildren()) do collect(child) end
        end
        collect(info())
        for _, text in ipairs({ 'Drop Chance: More than 25%%', 'Drop Chance: Less than 0.5%%',
            'You have not yet unlocked information about the loot.',
            'You have not yet unlocked information about the special event loot.' }) do
            assert(hints[tr(text)], text)
        end
        eq(info().AttackUnknown:isVisible(), false)
        creature(1)
        eq(info().AttackUnknown:isVisible(), true); eq(info().AttackUnknown:getTooltip(), tr('Attack Range: Unknown'))
        creature(4)
    end)

    local function bosses(tracked)
        local list = {}
        for i, id in ipairs({ 1060, 1112, 1181, 1187 }) do
            list[i] = { raceId = id, kills = i < 4 and i * 3 or 0, category = i % 3, isTrackerActived = i == tracked and 1 or 0 }
        end
        C.LoadBosstiaryCreatures(list)
    end
    local function card(raceId)
        for _, child in ipairs(find('BossList'):getChildren()) do
            if child.bossData.raceId == raceId then return child end
        end
    end

    test('bosstiary: track box of the cards', function()
        cyclopedia.SelectWindow('bosstiary', false)
        bosses(1)
        eq(card(1060).Track:isChecked(), true, 'tracked'); eq(card(1112).Track:isChecked(), false)
        eq(card(1187).Track:isVisible(), false, 'never killed')
        card(1112).Track:setChecked(true)
        eq(card(1112).Track:getTooltip(), tr('Uncheck this box to stop the tracking of this boss.'))
        eq(#C.storedBosstiaryTrackerData, 2, 'tracked bosses')
        C.setBosstiaryTrackerStatus(1112, false, false)
        eq(card(1112).Track:isChecked(), false, 'follows the menu')
        local stored = C.storedBosstiaryTrackerData
        for i = #stored + 1, 50 do stored[i] = { 5000 + i, 0, 1, 2, 3, 0 } end
        C.LoadBosstiaryCreature(1)
        eq(card(1112).Track:isEnabled(), false, 'limit of 50'); eq(card(1060).Track:isEnabled(), true)
        bosses(1)
        eq(card(1112).Track:isEnabled(), true)
    end)

    test('charms: reasons of the disabled buttons', function()
        cyclopedia.SelectWindow('charms', false)
        eq(controller.ui:recursiveGetChildById('UpgradeButtonDisabledReason'):getTooltip(), tr('You must select a Charm first.'))
        money = 100
        C.loadCharms(charmData({ [1] = CREATURE }))
        local hints = {}
        local function collect(widget)
            if (widget:getId() or ''):find('DisabledReason', 1, true) and widget:isVisible() then
                hints[widget:getTooltip() or ''] = true
            end
            for _, child in ipairs(widget:getChildren()) do collect(child) end
        end
        collect(controller.ui)
        assert(hints[tr("You don't have enough gold to reset all Charms.")], 'reset')
        local help = controller.ui:recursiveGetChildById('InfoIcon')
        assert(help:getTooltip():find(tr('You can assign %s more Charms to creatures.', 3), 1, true) == 1, 'remaining')
        local none = charmData({})
        none.availableCharmSlots = 0
        C.loadCharms(none)
        assert(help:getTooltip():find(tr('You cannot assign more Charms to creatures.'), 1, true) == 1, 'no more')
        money = 250000
    end)

    test('items: the Loot List takes 500 items', function()
        cyclopedia.SelectWindow('items', false)
        local loot = modules.game_quickloot.QuickLoot
        local filter = loot.data.filter
        local before = loot.data.loots[filter]
        local category = find('CategoryFrame').List:getChildByIndex(1)
        C.onCategoryChange(category)
        category:onClick()
        local item = find('ItemListBase').List:getChildByIndex(1)
        loot.data.loots[filter] = {}
        for i = 1, 499 do loot.data.loots[filter][i] = 60000 + i end
        item:onClick(item)
        eq(find('DetailsBase').List:getFirstChild().value:getText(), tr('Loading, please wait...'))
        eq(find('quickLootCheck'):isEnabled(), true, '499'); eq(find('lootListLimit'):isVisible(), false)
        loot.data.loots[filter][500] = 60500
        item:onClick(item)
        eq(find('quickLootCheck'):isEnabled(), false, '500'); eq(find('lootListLimit'):isVisible(), true)
        loot.data.loots[filter] = before
    end)

    test('houses: numbers of the refused bids', function()
        cyclopedia.SelectWindow('houses', false)
        local text
        local env = getfenv(C.houseActionResult)
        local original = env.displayInfoBox
        rawset(env, 'displayInfoBox', function(_, message) text = message end)
        C.houseLimits = { excludedUntil = 1797000000, ownedWorld = 1, ownedHouses = 2, ownedGuildhalls = 0, maxWorld = 1,
            maxHouses = 3, maxGuildhalls = 1 }
        local title = tr('Bid failed.') .. '\n'
        C.houseActionResult(1, 13, false, 1)
        eq(text, title .. tr('The characters of your account already own %s on this world. You may only own %s on each world at the same time.',
            '1 ' .. tr('house'), '1 ' .. tr('house')))
        C.houseActionResult(1, 12, false, 1)
        eq(text, title .. tr('The characters of your account already own %s. You may only own %s at the same time.',
            '2 ' .. tr('houses'), '3 ' .. tr('houses')))
        C.houseActionResult(1, 4, false, 1)
        eq(text:find('%s', 1, true), nil, 'date filled')
        rawset(env, 'displayInfoBox', original)
    end)

    test('character: Store summary with jobs, outfits and house items', function()
        cyclopedia.SelectWindow('character', false)
        menu('store')
        character({ 8, 0, 3600, 0, 1, 'Twist of Fate', 2, 1, 5, 1, 0, 1, 2, 4, 0, 1, 2, 3, 1, 'Dragon Hireling', 1,
            3, 3031, 'Gold Lamp', 2, 3043, 'Blue Table', 1, 3035, 'Chair', 4 })
        local found = {}
        local function collect(widget)
            found[widget:getText()] = true
            for _, child in ipairs(widget:getChildren()) do collect(child) end
        end
        collect(controller.ui)
        local function has(text)
            for shown in pairs(found) do
                if shown:find(text, 1, true) then return end
            end
            error('missing ' .. text)
        end
        for _, job in ipairs({ 'Banker', 'Trader', 'Cook', 'Steward' }) do has(tr(job)) end
        has('1x Dragon Hireling'); has('Gold Lamp\n(2x)'); has('Chair\n(4x)'); has(tr('Purchased House Items'))
    end)

    test('magical archive: hint without a spell', function()
        cyclopedia.SelectWindow('magicalArchives', false)
        local panel = find('information')
        eq(panel:getChildById('hint'):isVisible(), false, 'first spell chosen')
        local list = find('spellList')
        eq(list:getChildCount() > 5, true)
    end)

    test('server dialog: the podium of the Bosstiary has its own caption', function()
        local dialogs = modules.game_resultdialog
        dialogs.clearAll()
        signalcall(g_game.onServerError, 60, 'You have received a podium.')
        shots.podium = function()
            local box = dialogs.getBox()
            eq(box and box.title:getText(), tr('Free Podium of Vigour'), 'caption')
            dialogs.clearAll()
        end
    end)
    scheduleEvent(function() if shots.podium then test('server dialog: caption shown', shots.podium) end end, 100)

    shots[1] = { 'bestiary', function()
        cyclopedia.SelectWindow('bestiary', false)
        money = 5000000
        C.loadCharms(charmData({ [1] = CREATURE }))
        creature(4, {
            { itemId = 3031, name = 'gold coin', diffculty = 0, specialEvent = 0 },
            { itemId = 3043, name = 'crystal coin', diffculty = 1, specialEvent = 1 },
            { itemId = 0, name = '', diffculty = 2, specialEvent = 0 } })
        click(info().CharmMajor)
        if info().AssignCharm:getText() ~= tr('Clear Charm') then click(info().CharmMinor) end
    end }
    shots[2] = { 'bestiary1', function() creature(1) end }
    shots[3] = { 'bosstiary', function() cyclopedia.SelectWindow('bosstiary', false); bosses(1) end }
    shots[4] = { 'store', function()
        cyclopedia.SelectWindow('character', false)
        menu('store')
        character({ 8, 0, 3600, 0, 1, 'Twist of Fate', 2, 1, 5, 1, 0, 1, 2, 4, 0, 1, 2, 3, 1, 'Dragon Hireling', 1,
            3, 3031, 'Gold Lamp', 2, 3043, 'Blue Table', 1, 3035, 'Chair', 4 })
        local list = find('Store') and find('Store').list
        addEvent(function() list:setVirtualOffset({ x = 0, y = 260 }) end)
    end }
    shots[5] = { 'items', function()
        cyclopedia.SelectWindow('items', false)
        local loot = modules.game_quickloot.QuickLoot
        loot.data.loots[loot.data.filter] = {}
        for i = 1, 500 do loot.data.loots[loot.data.filter][i] = 60000 + i end
        local category = find('CategoryFrame').List:getChildByIndex(1)
        C.onCategoryChange(category)
        category:onClick()
        local item = find('ItemListBase').List:getChildByIndex(1)
        item:onClick(item)
    end }

    controller.ui:hide()
    shots.ui = controller.ui
end

local function guarded(fn)
    local ok, err = pcall(fn)
    if not ok then
        failed = failed + 1
        g_logger.info('LUATEST FAIL setup ' .. tostring(err))
    end
end

function init()
    scheduleEvent(function()
        guarded(start)
        scheduleEvent(function()
            guarded(run)
            g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
            shots.ui:show()
            for index, shot in ipairs(shots) do
                scheduleEvent(function()
                    shots.ui:show()
                    shots.ui:raise()
                    shot[2]()
                end, index * 600)
                scheduleEvent(function() g_app.doScreenshot('wtest_cycloficial_' .. shot[1] .. '.png') end, index * 600 + 300)
            end
            scheduleEvent(function() g_app.exit() end, (#shots + 1) * 600 + 1200)
        end, 600)
    end, 2500)
end

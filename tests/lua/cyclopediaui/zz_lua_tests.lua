-- Cyclopedia screens offline tests: states and colours of the texts, rows, prices and cells of the nine tabs, as in
-- the official QML (ItemInfoDialog, MonsterBonusEffectsDialog, HousesInfoDialog, CharacterInfoDialog, BossSlotsDialog...),
-- and the shared pieces they use: TibiaTextSearchField, TibiaListRow, TibiaCurrencyView and UICaptionFrame:setElidedText.
-- The packets of the Offence, Defence and Misc views are in the "cyclopedia" suite.
--   powershell -File tools\run_lua_tests.ps1 -Suite cyclopediaui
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

    test('search field: the official button clears the text and warns the screen', function()
        local field = g_ui.createWidget('TibiaTextSearchField', rootWidget)
        local last
        field.onTextChange = function(_, text) last = text end
        field:setText('demon')
        eq(last, 'demon')
        field.clearButton:onClick()
        eq(field:getText(), '')
        eq(last, '')
        eq(field.clearButton:getWidth(), 18)
        field:setEnabled(false)
        eq(field.clearButton:isEnabled(), false, 'disabled with the field')
        field:destroy()
    end)

    test('list row: alternate colours and the chosen one', function()
        local list = g_ui.createWidget('UIWidget', rootWidget)
        list:setLayout(UIVerticalLayout.create(list))
        local rows = {}
        for i = 1, 3 do rows[i] = g_ui.createWidget('TibiaListRow', list) end
        local function background(row) return colortostring(row:getBackgroundColor()):sub(1, 7) end
        eq(background(rows[1]), '#484848')
        eq(background(rows[2]), '#414141')
        eq(background(rows[3]), '#484848')
        rows[2]:setChecked(true)
        eq(background(rows[2]), '#585858')
        eq(color(rows[2]), SELECTED)
        rows[2]:setChecked(false)
        eq(background(rows[2]), '#414141')
        eq(color(rows[2]), DIALOG)
        list:destroy()
    end)

    test('caption frame: long names end in an ellipsis', function()
        local frame = g_ui.createWidget('TibiaFrame2PixelUpFilledWithCaption', rootWidget)
        frame:setWidth(88)
        eq(frame:setElidedText('Brokul'), false)
        eq(frame:getChildById('title'):getText(), 'Brokul')
        frame:setElidedText('The Mutated Pumpkin of Doom')
        eq(frame:getChildById('title'):getText():sub(-3), '...')
        eq(frame:getChildById('title'):getTextSize().width <= 82, true, 'fits')
        frame:destroy()
    end)

    test('currency view: text left of the icon even inside a hidden window', function()
        local box = g_ui.createWidget('UIWidget', rootWidget)
        box:hide()
        local view = g_ui.createWidget('TibiaCurrencyView', box)
        view:setRightAligned(true)
        view:setIconId('GoldCoin')
        view:setText('0')
        eq(view:getTextOffset().x < -10, true, 'offset ' .. view:getTextOffset().x)
        box:destroy()
    end)

    test('items: chosen category and item, tracked name, prices', function()
        cyclopedia.show('items')
        local categories = find('CategoryFrame').List
        local category = categories:getChildByIndex(1)
        C.onCategoryChange(category)
        category:onClick()
        eq(category:isChecked(), true, 'category')
        eq(categories:getChildByIndex(2):isChecked(), false)
        local items = find('ItemListBase').List
        local first, second = items:getChildByIndex(1), items:getChildByIndex(2)
        first:onClick(first)
        eq(first:isChecked(), true, 'item')
        second:onClick(second)
        eq(first:isChecked(), false, 'previous item')
        C.Items.updateItemVisualFeedback(tonumber(first:getId()), true)
        eq(color(first.Name), MODIFIER_NEGATIVE, 'tracked')
        C.Items.updateItemVisualFeedback(tonumber(first:getId()), false)
        eq(color(first.Name) ~= MODIFIER_NEGATIVE, true, 'not tracked')
        eq(find('MarketGoldPriceBase'):getTextOffset().x < -10, true, 'market price beside the coin')
    end)

    test('charms: price in red without balance', function()
        cyclopedia.show('charms')
        local list = {}
        for id = 0, 24 do
            list[#list + 1] = {
                id = id, name = '', description = '', tier = id % 3, asignedStatus = id == 0,
                raceId = id == 0 and race or 0, removeRuneCost = id == 0 and 500000 or 0
            }
        end
        local data = { points = 800, resetAllCharmsCost = 1500000, finishedMonsters = { race }, charms = list,
            availableCharmSlots = 3 }
        C.loadCharms(data)
        local red = 0
        local function count(widget)
            if widget.getIconId and widget:isOn() and color(widget) == NEGATIVE then red = red + 1 end
            for _, child in ipairs(widget:getChildren()) do count(child) end
        end
        count(controller.ui)
        eq(red > 0, true, 'reset price')
        money, red = 5000000, 0
        C.loadCharms(data)
        count(controller.ui)
        eq(red, 0, 'enough gold')
        money = 250000
    end)

    test('houses: bank balance of the footer and status of the auctioned ones', function()
        cyclopedia.show('houses')
        local ids = {}
        for id in pairs(cyclopedia.CyclopediaHouseData.get(1540).houses) do ids[#ids + 1] = id end
        C.loadHouseList({
            { id = ids[1], state = 0, bidder = '', bidError = 0 },
            { id = ids[2], state = 2, owner = 'Fenrir Vox', paidUntil = os.time() + 864000, isOwner = true }
        })
        eq(find('AuctionList'):getChildCount(), 2)
        local greens = 0
        local function count(widget)
            if widget:getText() == tr('auctioned') and color(widget) == '#00f000' then greens = greens + 1 end
            for _, child in ipairs(widget:getChildren()) do count(child) end
        end
        count(find('AuctionList'))
        eq(greens, 1)
        C.loadHouseList({})
        eq(find('AuctionList'):getChildCount(), 0)
    end)

    cyclopedia.SelectWindow('character', false)
    menu('general')

    test('character stats: modifiers against the base value', function()
        local function load(speed, sword)
            C.loadCharacterGeneralStats({
                level = 412, levelPercent = 34, baseExpGain = 100, XpBoostPercent = 50, staminaMinutes = 2450,
                lowLevelExpBonus = 0, staminaExpBonus = 150, XpBoostBonusRemainingTime = 1800,
                maxHealth = 6320, mana = 2000, soul = 200, speed = speed, baseSpeed = 520, regenerationCondition = 600,
                offlineTrainingTime = 300, magicLevel = 13, baseMagicLevel = 13, magicLevelPercent = 4500
            }, { { 10, 10, 5 }, { 120, 120, 60 }, { sword, 118, 70 }, { 10, 10, 0 }, { 14, 14, 40 }, { 112, 110, 30 }, { 10, 12, 3 } }, {}, { 0, 600, 4 })
        end
        local speed, sword = find('speed'), find('skill4')
        load(620, 125)
        eq(color(speed.Value), POSITIVE)
        eq(color(sword.Value), POSITIVE)
        eq(sword.tooltip, '118 +7')
        -- (100 + 50 + 4) x 1.5, the same account and tooltip of the Skills window
        eq(find('xprate').Value:getText(), '231%')
        assert(find('xprate').tooltip:find('Daily Reward', 1, true), 'boosts in the tooltip')
        load(400, 110)
        eq(color(speed.Value), MODIFIER_NEGATIVE)
        eq(color(sword.Value), MODIFIER_NEGATIVE)
        eq(sword.tooltip, '118 -8')
        load(520, 118)
        eq(color(speed.Value), DIALOG)
        eq(color(sword.Value), DIALOG)
        eq(sword.tooltip == nil or sword.tooltip == '', true, 'no tooltip')
    end)

    test('character stats: premium and online accounts', function()
        local status, online = find('accountStatus').Value, find('accountOnline').Value
        C.loadCharacterBadges(1, 1, 1, '', {})
        eq(status:getText(), tr('premium'))
        eq(color(status), POSITIVE)
        eq(color(online), ONLINE)
        C.loadCharacterBadges(1, 0, 0, '', {})
        eq(status:getText(), tr('free'))
        eq(color(status), DIALOG)
        eq(online:getText(), tr('offline'))
        eq(color(online), DIALOG, 'offline is not red')
    end)

    test('character defence: only a negative reduction is orange', function()
        menu('defence')
        C.onCyclopediaCharacterDefenceStats({ defense = 1, armor = 1, resistances = {
            { element = 0, value = 0.12 }, { element = 1, value = -0.05 }, { element = 4, value = 0 } } })
        local rows = find('Columns').Right.list
        eq(color(rows:getChildByIndex(2).Value), POSITIVE)
        eq(color(rows:getChildByIndex(3).Value), MODIFIER_NEGATIVE)
        eq(color(rows:getChildByIndex(4).Value), POSITIVE)
    end)

    -- texts of a column, one string per row: "value|name" of a source, "name=value" of a block
    local function texts(side)
        local out = {}
        for _, row in ipairs(find('Columns')[side].list:getChildren()) do
            if row:getStyleName() == 'CharSubRow' then
                out[#out + 1] = row.Value:getText() .. '|' .. row.Name:getText()
            elseif row:getStyleName() == 'CharStatRow' then
                out[#out + 1] = row.Name:getText() .. '=' .. row.Value:getText()
            end
        end
        return out
    end

    local function has(list, text)
        for index, entry in ipairs(list) do
            if entry == text then
                return index
            end
        end
        error('missing "' .. text .. '" in: ' .. table.concat(list, ' ; '), 2)
    end

    local function hasNot(list, part)
        for _, entry in ipairs(list) do
            assert(not entry:find(part, 1, true), 'not expected: ' .. entry)
        end
    end

    -- the texts below are the official ones; the photos show the language of the user
    local function testInEnglish(name, fn)
        test(name, function()
            local locales = modules.client_locales
            local before = locales.getCurrentLocale().name
            locales.setLocale('en')
            local ok, err = pcall(fn)
            locales.setLocale(before)
            assert(ok, err)
        end)
    end

    testInEnglish('character offence: sources in the official order, only when there are two or more', function()
        local function load()
            menu('offence')
            C.onCyclopediaCharacterOffenceStats({
                flatDamage = 90, flatDamageBase = 90, flatDamageWheel = 0,
                weaponAttack = 321, weaponElement = 0, weaponFlatModifier = 90, weaponDamage = 52, weaponSkillType = 8,
                weaponSkillLevel = 120, weaponSkillModifier = 59, weaponElementDamage = 0.1, weaponElementType = 1,
                lifeLeechTotal = 0.25, lifeLeechEquipament = 0, lifeLeechImbuement = 0.25, lifeLeechWheel = 0, lifeLeechEventBonus = 0,
                manaLeechTotal = 0.1, manaLeechEquipament = 0.02, manaLeechImbuement = 0.08, manaLeechWheel = 0, manaLeechEventBonus = 0,
                onslaught = 0.11, onslaughtBase = 0.05, onslaughtBonus = 0.02, onslaughtEventBonus = 0, onslaughtReward = 0.04,
                critChanceTotal = 0.2, critChanceFlat = 0.05, critChanceEquipament = 0.03, critChanceImbuement = 0.1, critChanceWheel = 0.02,
                critDamageTotal = 0.6, critDamageFlat = 0.1, critDamageEquipament = 0, critDamageImbuement = 0.5,
                damageElements = { { element = 1, value = 0.03 } }, offensiveRuneDamage = 0, autoAttackDamage = 0.02,
                damagePowerfulFoes = 0.05, damageSpecificTargets = { { name = 'Dragons', value = 0.02 } },
                weaponAccuracy = { { range = 1, chance = 0.7 }, { range = 2, chance = 0.9 }, { range = 3, chance = 0.9 } },
                perfectShotDamage = { 0, 0, 0, 65, 0, 0, 0 }, lifeGainHit = 11, manaGainKill = 14,
                extraDamageSkills = { { skillId = 8, valueA = 0.1, valueB = 12 } }, damageHighHp = 0.07, damageLowHp = 0,
                elementalPierce = { { element = 3, value = 0.04 } }
            })
        end
        load()
        shots[#shots + 1] = { 'offence', load }
        local left, right = texts('Left'), texts('Right')
        has(left, 'Flat Damage and Healing=90')
        hasNot(left, 'from Character Level')
        local first = has(left, 'Attack Value=321')
        eq(left[first + 1], '90|from Flat Bonus')
        eq(left[first + 2], '52|from Equipment')
        eq(left[first + 3], '120|from Sword Fighting')
        eq(left[first + 4], '59|from Offensive Tactics')
        has(left, 'Life Leech=+25%')
        eq(left[has(left, 'Life Leech=+25%') + 1], 'Life Gain on Hit=+11', 'one source is not listed')
        first = has(left, 'Mana Leech=+10%')
        eq(left[first + 1], '+2%|from Equipment')
        eq(left[first + 2], '+8%|from Imbuement')
        first = has(left, 'Onslaught=+11%')
        eq(left[first + 2], '+2%|from Amplification')
        eq(left[first + 3], '+4%|from Ann. Calendar')
        has(left, '+5%|against powerful foes')
        has(left, '+2%|against Dragons')
        has(left, 'Auto-Attack Extra Damage=+12')
        has(left, '+12|from Sword Fighting')
        first = has(right, 'Chance=+20%')
        eq(right[first + 1], '+5%|from Flat Bonus')
        eq(right[first + 4], '+2%|from Wheel of Destiny')
        has(right, '+3%|for Fire Spells and Runes')
        has(right, '+2%|for Auto-Attack')
        has(right, '70%|from Range 1')
        has(right, '90%|from Range 2 - 3')
        has(right, '+65|from Range 4')
        has(right, 'Damage against targets\nabove 95% hit points=+7%')
        hasNot(right, 'below 30%')
        has(right, '+4%|from Energy')
        for _, row in ipairs(find('Columns').Left.list:getChildren()) do
            if row:getStyleName() == 'CharSubRow' and row.Name:getText() == 'from Offensive Tactics' then
                eq(row.tooltip, 'This bonus is permanently active.')
            end
        end
    end)

    testInEnglish('character defence: the mitigation multipliers and the ones that change nothing', function()
        local function load()
            menu('defence')
            C.onCyclopediaCharacterDefenceStats({ defense = 38, defenseEquipment = 30, defenseSkillType = 6, shieldingSkill = 110,
                defenseWheel = 0, armor = 45, mantra = 7, mitigation = 0.0486, mitigationEquipment = 1, mitigationDefence = 0.003,
                mitigationSkill = 0.0456, mitigationWheel = 1.05, dodgeTotal = 0.03, dodgeBase = 0.03,
                magicShieldCapacity = 300, magicShieldCapacityFlat = 200, magicShieldCapacityPercent = 0.5 })
        end
        load()
        shots[#shots + 1] = { 'defence', load }
        local left = texts('Left')
        has(left, 'Mantra Value=7')
        local first = has(left, 'Mitigation=+4.86%')
        eq(left[first + 1], '+0.3%|from Defence')
        eq(left[first + 2], '+4.56%|from Shielding')
        eq(left[first + 3], '* 105%|from Wheel of Destiny')
        eq(left[first + 4], 'Magic Shield Capacity=+300')
        has(left, '+50%|from Percentage Bonus')
        eq(left[#left], 'Dodge=+3%')
    end)

    testInEnglish('character misc: augments with their value and slots of the concoctions', function()
        local function load()
            menu('misc')
            C.onCyclopediaCharacterMiscStats({ momentumTotal = 0.22, momentumBase = 0.05, momentumBonus = 0.01, momentumWheel = 0.03,
                momentumReward = 0.13, dodgeTotal = 0, damageReflectionTotal = 0.1, damageReflectionBase = 0.1, haveBlesses = 5,
                totalBlesses = 7, concoctions = { { id = 36723, duration = 600 } }, activeFoods = {},
                weaponProficiencyAugments = {}, wheelAugments = {},
                equippedAugments = { { spellId = 105, type = 6, value = -4 }, { spellId = 105, type = 2, value = 0.08 },
                    { spellId = 105, type = 8, value = 1 } } })
        end
        load()
        shots[#shots + 1] = { 'misc', load }
        local left = texts('Left')
        has(left, '+13%|from Ann. Calendar')
        eq(left[has(left, 'Amplification=+10%') + 1], 'Blessings=5/7')
        local first = has(left, 'Equipment Spell Augments=')
        eq(left[first + 2], '+8%|Base Damage')
        eq(left[first + 3], '-4s|Cooldown')
        eq(left[first + 4], '|Affected area enlarged')
        local rows = find('Columns').Right.list
        eq(rows:getChildByIndex(1).Name:getText(), 'Active Concoctions:')
        eq(rows:getChildByIndex(2):getChildByIndex(1).Time:getText(), '10m')
    end)

    test('character kills: status colours, kept when the row is chosen', function()
        menu('battle')
        menu('kills')
        character({ 4, 0, 1, 2, 4, 1780000000, 'Killed A', 0, 1780500000, 'Killed B', 1, 1781000000, 'Killed C', 2,
            1781000000, 'Assisted to kill D', 4 })
        local history = find('History').Table
        eq(history.data:getChildCount(), 4)
        eq(cell(history, 1, 3):getText(), tr('Justified'))
        eq(color(cell(history, 1, 3)), POSITIVE)
        eq(color(cell(history, 2, 3)), NEGATIVE)
        eq(color(cell(history, 3, 3)), MODIFIER_NEGATIVE)
        eq(cell(history, 4, 3):getText(), '4')
        history:selectRow(history.data:getChildByIndex(2))
        eq(color(cell(history, 2, 3)), NEGATIVE, 'chosen')
        eq(find('History').Next:isEnabled(), true)
        eq(find('History').Previous:isEnabled(), false)
    end)

    test('character deaths: two columns and no rows of the kills', function()
        menu('deaths')
        character({ 3, 0, 1, 1, 1, 1780000000, 'Died at Level 410 by a demon' })
        local history = find('History').Table
        eq(history.data:getChildCount(), 1)
        eq(history.data:getChildByIndex(1):getChildCount(), 2)
        eq(cell(history, 1, 2):getText(), 'Died at Level 410 by a demon')
    end)

    test('character achievements: counts, secret mark and colours', function()
        menu('achievements')
        character({ 5, 0, 120, 1, 2, 2, 1780000000, 0, 60000, 1780000000, 1, 'A Secret One', 'Found.', 3 })
        local view = find('Achievements')
        eq(view.Secret.label:getText():match('^1/') ~= nil, true, 'secret count')
        eq(view.Regular.label:getText():match('^1/') ~= nil, true, 'regular count')
        local header = view.List.list:getChildByIndex(1).Header
        eq(header:getChildByIndex(1):getText(), 'A Secret One')
        eq(color(header:getChildByIndex(1)), CAPTION)
        eq(header:getChildByIndex(2):getText(), tr('Secret'))
        eq(color(header:getChildByIndex(2)), '#f75f5f')
    end)

    test('character tab in Portuguese: fixed texts translated, sort known by its data', function()
        local locales = modules.client_locales
        local before = locales.getCurrentLocale().name
        locales.setLocale('pt')
        local ok, err = pcall(function()
            menu('general')
            menu('defence')
            C.onCyclopediaCharacterDefenceStats({ defense = 1, armor = 1, resistances = { { element = 1, value = 0.1 } } })
            eq(find('Columns').Right.list:getChildByIndex(2).Name:getText(), 'Fogo')
            menu('achievements')
            character({ 5, 0, 120, 1, 2, 2, 1780000000, 0, 3, 1790000000, 0 })
            local view = find('Achievements')
            view.Sort:setCurrentOptionByData('By Unlock Date')
            eq(view.List.list:getChildByIndex(1).Date:getText(), os.date('%Y-%m-%d', 1790000000), 'newest first')
            view.Sort:setCurrentOptionByData('Alphabetically')
            C.loadCharacterInspection({ playerDescriptions = { { key = 'Level', value = '8' },
                { key = 'Active Prey 2', value = 'Demon' }, { key = 'Something new', value = 'x' } } })
            local rows = find('Inspect').Details.list
            eq(rows:getChildByIndex(1).Title:getText(), tr('Level') .. ':')
            eq(rows:getChildByIndex(2).Title:getText(), 'Presa ativa 2:')
            eq(rows:getChildByIndex(3).Title:getText(), 'Something new:', 'unknown label as it came')
        end)
        locales.setLocale(before)
        assert(ok, err)
    end)

    test('character items: table with the slot beside the name', function()
        menu('items')
        C.loadCharacterItems({ inventory = { { itemId = 3388, amount = 1, tier = 2 }, { itemId = 3264, amount = 2 } },
            stash = { { itemId = 3264, amount = 40 } }, inbox = { { itemId = 3264, amount = 3 } } })
        local list = find('Items').List
        eq(list.data:getChildCount(), 2)
        eq(list.data:getChildByIndex(1):getHeight(), 36)
        eq(cell(list, 1, 1).Item:getItemId(), 3388)
        local places = tr('Inventory: %s, Stash: %s, Depot: %s, Inbox: %s, Store Inbox: %s', 2, 40, 0, 3, 0)
        eq(cell(list, 2, 2):getTooltip(), places, 'places')
        local grid = find('Items').GridBase.grid
        assert(grid:getChildByIndex(2):getTooltip():find('\n\n' .. places, 1, true), 'places in the grid')
        find('Items').Filters.Search:setText('sword')
        eq(list.data:getChildCount(), 1, 'search')
        find('Items').Filters.Search.clearButton:onClick()
        eq(list.data:getChildCount(), 2, 'cleared')
    end)

    test('character titles: current in orange, marks, choice kept by the filters', function()
        menu('titles')
        character({ 11, 0, 2, 3, 1, 'Gold Hoarder', 'a', 1, 1, 2, 'Drome Champion', 'b', 0, 1, 3, 'Trolltrasher', 'c', 1, 0 })
        local titles = find('Titles')
        local list = titles.AvailableBox.List
        eq(titles.CurrentBox.Current:getText(), 'Drome Champion')
        eq(color(titles.CurrentBox.Current), SELECTED)
        eq(list:getSelectedRow().titleId, 1, 'first row')
        eq(color(cell(list, 1, 1)), SELECTED)
        eq(color(cell(list, 2, 1)), MODIFIER_NEGATIVE)
        eq(color(cell(list, 3, 1)), DIALOG)
        eq(cell(list, 2, 2).mark:isOn(), false, 'temporary')
        eq(cell(list, 2, 3).mark:isOn(), true, 'unlocked')
        list:selectRow(list.data:getChildByIndex(3))
        eq(cell(list, 1, 3).help:isExplicitlyVisible(), false)
        eq(cell(list, 3, 3).help:isExplicitlyVisible(), true)
        titles.AvailableBox.permanent.onClick()
        eq(list.data:getChildCount(), 2, 'permanent')
        eq(list:getSelectedRow().titleId, 3, 'choice kept')
        character({ 11, 0, 0, 1, 1, 'Gold Hoarder', 'a', 1, 1 })
        eq(titles.CurrentBox.Current:getText(), tr('(No character title selected)'))
        eq(color(titles.CurrentBox.Current), CAPTION)
    end)

    test('character titles: pencil only for an unlocked title; set and remove go out as 0x81', function()
        local social, sent = modules.game_social, {}
        local original = social.sendFriendAction
        social.sendFriendAction = function(action, id) sent[#sent + 1] = action .. ':' .. id end
        local function choose(text)
            local popup = rootWidget:getChildByIndex(rootWidget:getChildCount())
            for _, option in ipairs(popup:getChildren()) do
                if option:getText() == tr(text) then option.onClick(option) return true end
            end
            return false
        end
        local titles = find('Titles')
        local list = titles.AvailableBox.List
        titles.AvailableBox.all.onClick()
        character({ 11, 0, 2, 3, 1, 'Gold Hoarder', 'a', 1, 1, 2, 'Drome Champion', 'b', 0, 1, 3, 'Trolltrasher', 'c', 1, 0 })
        local clear = titles.CurrentBox.clear
        eq(clear:isExplicitlyVisible(), true, 'clear with a title')
        list:selectRow(list.data:getChildByIndex(3))
        eq(cell(list, 3, 1).edit:isExplicitlyVisible(), false, 'locked title')
        list:selectRow(list.data:getChildByIndex(1))
        eq(cell(list, 1, 1).edit:isExplicitlyVisible(), true, 'unlocked title')
        eq(cell(list, 3, 1).edit:isExplicitlyVisible(), false)
        cell(list, 1, 1).edit.onClick()
        local set = choose('Set as character title')
        list:selectRow(list.data:getChildByIndex(2))
        eq(cell(list, 1, 1).edit:isExplicitlyVisible(), false, 'only the chosen row')
        cell(list, 2, 1).edit.onClick()
        local removed = choose('Remove current character title')
        clear.onClick()
        social.sendFriendAction = original
        eq(set, true, 'option to set')
        eq(removed, true, 'option to remove')
        eq(table.concat(sent, ' '), '14:1 14:0 14:0')
        character({ 11, 0, 0, 1, 1, 'Gold Hoarder', 'a', 1, 1 })
        eq(clear:isExplicitlyVisible(), false, 'no title, nothing to clear')
    end)

    test('character titles: the answer to a new title is the base block and then the list, in one message', function()
        local function u16(value) return string.char(value % 256, math.floor(value / 256)) end
        local function text(value) return u16(#value) .. value end
        local function title(id, name, unlocked) return string.char(id) .. text(name) .. text('d') .. string.char(1, unlocked) end
        local function base(extra)
            return string.char(0xDA, 0, 0) .. text('Fenrir Vox') .. text('Elite Knight') .. u16(412) ..
                u16(128) .. string.char(78, 69, 58, 76, 0) .. extra .. string.char(1) .. text('Beaststrider (Grade 1)')
        end
        local function list(current)
            return string.char(0xDA, 11, 0, current, 2) .. title(1, 'Gold Hoarder', 1) .. title(4, 'Beaststrider (Grade 1)', 1)
        end
        local shown = {}
        local feature = g_game.getFeature(GameWingsAurasEffectsShader)
        g_game.enableFeature(GameWingsAurasEffectsShader)
        registerOpcode(OPCODE_CHARACTER_INFO, handlers[OPCODE_CHARACTER_INFO])
        local protocol = ProtocolGame.create()
        local label = find('Titles').CurrentBox.Current
        -- wing, aura, effect and shader do not belong to this block: with them the list is lost
        for _, extra in ipairs({ string.rep('\0', 8), '' }) do
            character({ 11, 0, 0, 1, 1, 'Gold Hoarder', 'a', 1, 1 })
            protocol:parseTestBuffer(base(extra) .. list(4))
            shown[#shown + 1] = label:getText()
        end
        unregisterOpcode(OPCODE_CHARACTER_INFO)
        if not feature then g_game.disableFeature(GameWingsAurasEffectsShader) end
        eq(shown[1], tr('(No character title selected)'), 'with the extra fields')
        eq(shown[2], 'Beaststrider (Grade 1)', 'official block')
    end)

    test('boss slots: removal price in red without gold, button off', function()
        local function load()
            cyclopedia.SelectWindow('bossSlot', false)
            C.loadBossSlots({
                boostedBossId = race, currentBonus = 25, nextBonus = 26, playerPoints = 320, totalPointsNextBonus = 350,
                todaySlotData = { lootBonus = 50, killBonus = 3, bossRace = 2, killCount = 2 }, bossIdSlotTwo = 1500,
                bossesUnlockedData = {}, isSlotOneUnlocked = true, bossIdSlotOne = race,
                slotOneData = { bossRace = 1, killCount = 12, lootBonus = 25, removePrice = 300000 },
                isSlotTwoUnlocked = false
            })
            local price
            local function search(widget)
                if widget.getIconId and widget:getText() == '300,000' then price = widget end
                for _, child in ipairs(widget:getChildren()) do search(child) end
            end
            search(controller.ui)
            return price
        end
        eq(color(load()), NEGATIVE)
        money = 5000000
        eq(color(load()), DIALOG)
    end)

    test('magical archive: chosen spell', function()
        cyclopedia.SelectWindow('magicalArchives', false)
        local list = find('spellList')
        eq(list:getChildCount() > 5, true)
    end)

    test('map: house icons by the two lists of 0xC6 (yours, auctioned, others)', function()
        local function le(value, bytes)
            local out = ''
            for _ = 1, bytes do
                out, value = out .. string.char(value % 256), math.floor(value / 256)
            end
            return out
        end
        -- ProtocolGame::sendHousesInfo: u32, 6 x u8, u8 n x u32 (own), u16 n x u32 (auctioned)
        local function housesInfo(own, auctioned)
            local out = string.char(0xC6) .. le(own[1] or 0, 4) .. string.char(0, #own, 0, 3, 3, 1, #own)
            for _, id in ipairs(own) do out = out .. le(id, 4) end
            out = out .. le(#auctioned, 2)
            for _, id in ipairs(auctioned) do out = out .. le(id, 4) end
            return out
        end
        local houses = {}
        for _, house in ipairs(cyclopedia.CyclopediaMapData.get(1540).houses) do
            local distance = math.abs(house.pos.x - 32369) + math.abs(house.pos.y - 32241)
            if house.pos.z == 7 and distance < 130 then houses[#houses + 1] = { distance, house } end
        end
        table.sort(houses, function(a, b) return a[1] < b[1] end)
        assert(#houses >= 4, 'houses of Thais')
        local ids = {}
        for i = 1, 4 do ids[i] = houses[i][2].id end
        assert(ids[1] and ids[1] > 0, 'house id')

        local protocol = ProtocolGame.create()
        protocol:parseTestBuffer(housesInfo({ ids[1], ids[2] }, { ids[3], ids[1] })) -- at login, with the tab closed
        cyclopedia.SelectWindow('map', false)
        C.focusMap({ x = 32369, y = 32241, z = 7 })
        find('MarkList'):getChildById('house'):setChecked(true)
        local function icon(i)
            for _, widget in ipairs(find('minimap'):getChildren()) do
                if widget.pos and widget:getTooltip() and widget:getTooltip():find(houses[i][2].name, 1, true) then
                    return widget:getImageClip().x .. ' ' .. widget:getTooltip():match('\n(.*)$')
                end
            end
            error('no icon for ' .. houses[i][2].name)
        end
        local yours, auctioned = tr('You own this house.'), tr('This house is currently auctioned.')
        local others = tr('This house is currently rented or unrentable.')
        eq(icon(1), '0 ' .. yours, 'first house')
        eq(icon(2), '0 ' .. yours, 'second house')
        eq(icon(3), '16 ' .. auctioned, 'auctioned')
        eq(icon(4), '32 ' .. others, 'rented')
        -- someone bought the third and the first was left: the open map changes at once
        protocol:parseTestBuffer(housesInfo({}, { ids[1] }))
        eq(icon(1), '16 ' .. auctioned, 'left')
        eq(icon(3), '32 ' .. others, 'bought')

        -- the reader of the engine takes the same bytes: the packet after it is still read
        unregisterOpcode(0xC6)
        protocol:parseTestBuffer(housesInfo({ ids[1], ids[2] }, { ids[3] }) .. string.char(0xDD, 8) .. le(35, 2) .. '\1')
        C.registerMapPackets()
        registerOpcode(0xC6, C.onHousesInfoPacket)
        eq(C.getMapExploration().bestiary[35], true, 'packet after the one of the houses')
        protocol:parseTestBuffer(housesInfo({ ids[1] }, { ids[3] }))
    end)

    test('map: the packets and the game events are dropped with the module', function()
        local C = cyclopedia.Cyclopedia
        -- the real functions: the suite replaces them to collect the handlers
        local fakeRegister, fakeUnregister = ProtocolGame.registerOpcode, ProtocolGame.unregisterOpcode
        ProtocolGame.registerOpcode, ProtocolGame.unregisterOpcode = registerOpcode, unregisterOpcode
        local function taken(opcode)
            local ok = pcall(registerOpcode, opcode, function() end)
            if ok then unregisterOpcode(opcode) end
            return not ok
        end
        local function listening(event)
            local slots = g_game[event]
            if type(slots) ~= 'table' then return slots == C.resetMapExploration end
            for _, slot in ipairs(slots) do
                if slot == C.resetMapExploration then return true end
            end
            return false
        end
        C.registerMapPackets()
        local before = taken(0xDD) and taken(0xC6) and listening('onGameStart')
        C.terminateMap()
        local map, houses, event = taken(0xDD), taken(0xC6), listening('onGameStart')
        C.registerMapPackets()
        ProtocolGame.registerOpcode, ProtocolGame.unregisterOpcode = fakeRegister, fakeUnregister
        eq(before, true, 'before')
        eq(map, false, '0xDD after'); eq(houses, false, '0xC6 after'); eq(event, false, 'event after')
    end)

    controller.ui:hide()
    shots.ui = controller.ui
    shots.open = function() menu('general') end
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
            modules.game_cyclopedia.SelectWindow('character', false)
            shots.open()
            for index, shot in ipairs(shots) do
                scheduleEvent(function()
                    shots.ui:show()
                    shots.ui:raise()
                    shot[2]()
                end, index * 600)
                scheduleEvent(function() g_app.doScreenshot('wtest_cyclopediaui_' .. shot[1] .. '.png') end, index * 600 + 300)
            end
            scheduleEvent(function() g_app.exit() end, (#shots + 1) * 600 + 1200)
        end, 600)
    end, 2500)
end

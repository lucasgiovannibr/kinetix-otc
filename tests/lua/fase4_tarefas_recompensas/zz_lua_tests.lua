-- Phase 4 (audit 2026-12-17), group "tarefas_recompensas":
--   10-8  Task Board shop: "Bonus Promotion Point (Elite Tasks)" drawn as TaskboardShopOffer.qml
--         elitePromotionPointComponent (l.139-155): rcc images/taskboard/icon_tasksystem_promotionpoint.png at
--         mapWindowPixelPerField (32x32) with rcc images/taskboard/icon-difficulty.png (28x30) at its top right; the
--         regular Promotion Point (promotionPointComponent) also 32x32; the print crop icon-promotionpoint-elite is gone.
--   15-4/15-18 (tasks lot): old Label and loose hex colours replaced by TibiaText and the tokens of TibiaStyle.qml
--         (textColors, tableView colours) in Task Board, Kill Tracker, Prey, Imbuing, Anniversary Calendar, Reward Wall
--         and Quest Log; the Lua sets states (on/checked), never colours.
-- No server: styles are created from the module .otui files, the Task Board is fed with the tables the C++ parser
-- hands to Lua, the Quest Log with 0xF0 bytes through ProtocolGame:parseTestBuffer and the Anniversary Calendar with a
-- fake 0x5A message (same reader as tests/lua/anniversary).
--   powershell -File tools\run_lua_tests.ps1 -Suite fase4_tarefas_recompensas
-- Each result goes to the log as "LUATEST PASS|FAIL <name>".

local passed, failed = 0, 0
local function report(name, ok, detail)
    if ok then passed = passed + 1; g_logger.info('LUATEST PASS ' .. name)
    else failed = failed + 1; g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(detail or '')) end
end
local function test(name, fn) report(name, pcall(fn)) end
local function eq(a, b, label)
    if a ~= b then error((label or 'value') .. ': expected ' .. tostring(b) .. ', got ' .. tostring(a), 2) end
end

local function hex(color) return colortostring(color):sub(1, 7):lower() end
local function alpha(color) return color.a end

local function b8(v) return string.char(v % 256) end
local function b16(v) return b8(v) .. b8(math.floor(v / 256)) end
local function bstr(s) return b16(#s) .. s end

local steps = {}
local function step(fn) steps[#steps + 1] = fn end

-- official values (TibiaStyle.qml)
local DIALOG, DEFAULT, CAPTION, DISABLED = '#c0c0c0', '#f4f4f4', '#909090', '#707070'
local NEGATIVE = '#d33c3c' -- red2: textColors Negative and CurrencyLowBalance
local ITEM_BG, ALTERNATE_BG, SELECTION_BG = '#484848', '#414141', '#585858' -- tableView colours
local FONT = 'Verdana Bold-11px' -- defaultTextFont

local created = {}
local function make(style, parent)
    local widget = g_ui.createWidget(style, parent or g_ui.getRootWidget())
    assert(widget, 'style ' .. style .. ' not found')
    created[#created + 1] = widget
    return widget
end

local function source(path)
    local ok, text = pcall(g_resources.readFileContents, path)
    assert(ok and text, 'cannot read ' .. path)
    return text
end

step(function()
    if EnterGame and EnterGame.hide then EnterGame.hide() end
    modules.client_locales.setLocale('en')
    for _, name in ipairs({ 'game_taskboard', 'game_prey', 'game_imbuing', 'game_anniversary', 'game_rewardwall',
        'game_questlog' }) do
        pcall(g_modules.ensureModuleLoaded, name)
    end
    for _, path in ipairs({ '/modules/game_taskboard/template/taskboard.otui',
        '/modules/game_taskboard/template/soulseals.otui', '/modules/game_taskboard/trackers/styles/kill_tracker.otui',
        '/modules/game_prey/prey.otui', '/modules/game_imbuing/new_design/t_imbui.otui',
        '/modules/game_anniversary/anniversary.otui', '/modules/game_rewardwall/game_rewardwall.otui',
        '/modules/game_questlog/styles/game_questlog.otui' }) do
        pcall(g_ui.importStyle, path)
    end
end)

-- 10-8 ----------------------------------------------------------------------------------------------------------------
local IMAGES = '/game_taskboard/assets/images/'

step(function()
    test('10-8 the print crop icon-promotionpoint-elite is gone', function()
        eq(g_resources.fileExists('/modules/game_taskboard/assets/images/icon-promotionpoint-elite.png'), false,
            'crop file')
    end)
    test('10-8 icon_tasksystem_promotionpoint is the rcc image (64x64, 1912 bytes)', function()
        local image = make('UIWidget')
        image:setImageSource(IMAGES .. 'icon_tasksystem_promotionpoint')
        eq(image:getImageTextureWidth(), 64, 'width')
        eq(image:getImageTextureHeight(), 64, 'height')
        eq(#source('/modules/game_taskboard/assets/images/icon_tasksystem_promotionpoint.png'), 1912, 'file size')
    end)
    test('10-8 TaskBoardPreview carries the elite mark: icon-difficulty 28x30, hidden by default', function()
        local preview = make('TaskBoardPreview')
        local mark = preview.image.eliteMark
        assert(mark, 'eliteMark child')
        eq(mark:getWidth(), 28, 'width')
        eq(mark:getHeight(), 30, 'height')
        assert(mark:getImageSource():find('icon-difficulty', 1, true), 'image ' .. mark:getImageSource())
        eq(mark:getImageTextureWidth(), 28, 'rcc image width')
        eq(mark:getImageTextureHeight(), 30, 'rcc image height')
        eq(mark:isExplicitlyVisible(), false, 'hidden')
        eq(mark:isPhantom(), true, 'phantom')
    end)
end)

-- Task Board driven by the controller (shop and weekly), as tests/lua/taskboard
local C
local saved = {}
local balances = { [86] = 500, [87] = 20, [90] = 300 }

local function shopOffer(id, offerType, extra)
    local offer = { id = tostring(id), offerType = tostring(offerType), title = '', description = '', price = '100',
        bought = '0', lookType = '0', lookAddons = '0', itemId = '0', maxPurchases = '0', currentPurchases = '0',
        nextCost = '100', status = '0' }
    for k, v in pairs(extra or {}) do offer[k] = v end
    return offer
end

step(function()
    local mod = modules.game_taskboard
    assert(mod and mod.TaskBoardController, 'game_taskboard not loaded')
    C = mod.TaskBoardController
    for _, name in ipairs({ 'getLocalPlayer', 'bountyTaskAction', 'weeklyTaskAction', 'taskHuntingShopRequest',
        'taskHuntingShopPurchase', 'bountyPreferredAction', 'bountyTalismanUpgrade', 'setBountyState' }) do
        saved[name] = g_game[name]
    end
    local player = {
        getLevel = function() return 200 end,
        getName = function() return 'Tester' end,
        getVocation = function() return 1 end,
        getResourceBalance = function(_, resource) return balances[resource] or 0 end,
        getOutfit = function() return { head = 0, body = 0, legs = 0, feet = 0 } end,
        getInventoryCount = function() return 0 end
    }
    g_game.getLocalPlayer = function() return player end
    for _, name in ipairs({ 'bountyTaskAction', 'weeklyTaskAction', 'taskHuntingShopRequest', 'taskHuntingShopPurchase',
        'bountyPreferredAction', 'bountyTalismanUpgrade', 'setBountyState' }) do
        g_game[name] = function() end
    end
    C.eliteData = nil
    C:show()
    C:selectTab(C.TAB_SHOP)
    -- item, regular Promotion Point (4), elite Promotion Point (5), talisman (6), reroll limit (7)
    C:onShopData({ shopOffer(0, 0, { title = 'Crystal Coin', itemId = '3043' }),
        shopOffer(1, 4, { currentPurchases = '12', nextCost = '200' }), shopOffer(2, 5), shopOffer(3, 6),
        shopOffer(4, 7) })
end)

step(function()
    local cards = C:getPanel('shop').list:getChildren()
    test('10-8 shop: five cards (2 regular, 3 elite)', function()
        eq(#cards, 5, 'cards')
    end)
    test('10-8 regular Promotion Point: 32x32 (promotionPointComponent), no elite mark', function()
        local image = cards[2].preview.image
        eq(image:isExplicitlyVisible(), true, 'visible')
        eq(image:getWidth(), 32, 'width')
        eq(image:getHeight(), 32, 'height')
        assert(image:getImageSource():find('icon_tasksystem_promotionpoint', 1, true), image:getImageSource())
        eq(image.eliteMark:isExplicitlyVisible(), false, 'mark')
    end)
    test('10-8 elite Promotion Point: the same 32x32 icon with icon-difficulty at its top right', function()
        local image = cards[3].preview.image
        eq(image:getWidth(), 32, 'width')
        eq(image:getHeight(), 32, 'height')
        assert(image:getImageSource():find('icon_tasksystem_promotionpoint', 1, true), image:getImageSource())
        local mark = image.eliteMark
        eq(mark:isVisible(), true, 'mark visible')
        eq(mark:getX() + mark:getWidth(), image:getX() + image:getWidth(), 'right edges')
        eq(mark:getY(), image:getY(), 'top edges')
        -- the icon is centred in the 64x64 field (TibiaFrame1PixelDown of mapWindowPixelPerField * 2)
        local preview = cards[3].preview
        eq(image:getX() - preview:getX(), math.floor((preview:getWidth() - 32) / 2), 'centred x')
    end)
    test('10-8 the other elite offers do not show the mark', function()
        eq(cards[4].preview.image.eliteMark:isExplicitlyVisible(), false, 'talisman')
        eq(cards[5].preview.image.eliteMark:isExplicitlyVisible(), false, 'reroll limit')
        eq(cards[1].preview.image.eliteMark:isExplicitlyVisible(), false, 'item')
    end)
    test('10-8 const: the elite offer uses the rcc image, 32 px and the mark', function()
        local offer = modules.game_taskboard.SHOP_ELITE_OFFERS and modules.game_taskboard.SHOP_ELITE_OFFERS[1] or
            SHOP_ELITE_OFFERS[1]
        eq(offer.name, 'promotion', 'first offer')
        eq(offer.image, IMAGES .. 'icon_tasksystem_promotionpoint', 'image')
        eq(offer.size, 32, 'size')
        eq(offer.eliteMark, true, 'mark')
    end)

    C:selectTab(C.TAB_WEEKLY)
    C:onWeeklyServerData({
        difficulty = 2, currentPlayerLevel = 200, remainingDays = 4, totalTaskSlots = 6, maxExperience = 1000,
        maxDeliveryExperience = 500, completedKillTasks = 0, completedDeliveryTasks = 0, pointsEarned = 50,
        soulsealsEarned = 1, extraSlot = 0, unlockedDifficulty = 3, weeklyProgressFinished = 0,
        resetTimestamp = os.time() + 3 * 86400
    }, { { raceId = 101, current = 3, total = 50, state = 0 } }, {
        { slotIndex = 0, itemId = 3031, current = 100, total = 100, claimed = 0, state = 1 },
        { slotIndex = 1, itemId = 3031, current = 5, total = 100, claimed = 0, state = 0 }
    })
end)

step(function()
    local panel = C:getPanel('weekly')
    test('15-18 weekly: the count is Negative red, green (on) only when the items can be delivered', function()
        local kill
        for _, child in ipairs(panel.kills:getChildren()) do
            if child.current and child.title then kill = child; break end
        end
        assert(kill, 'kill card')
        eq(kill.current:isOn(), false, 'kill card state')
        eq(hex(kill.current:getColor()), NEGATIVE, 'kill card colour')
        local ready, missing
        for _, child in ipairs(panel.deliveries:getChildren()) do
            if child.deliver then
                if child.deliver:isEnabled() then ready = child else missing = child end
            end
        end
        assert(ready and missing, 'delivery cards')
        eq(ready.current:isOn(), true, 'ready state')
        eq(hex(ready.current:getColor()), '#3cd33c', 'ready colour (measured on the official prints)')
        eq(missing.current:isOn(), false, 'missing state')
        eq(hex(missing.current:getColor()), NEGATIVE, 'missing colour')
    end)
    test('15-18 weekly: remaining days keep the old white1', function()
        eq(hex(panel.rewards.remaining:getColor()), '#dfdfdf', 'remaining')
    end)
    pcall(function() C:hide() end)
    for name, fn in pairs(saved) do g_game[name] = fn end
end)

-- 15-4/15-18 Task Board styles ----------------------------------------------------------------------------------------
step(function()
    test('15-18 Preferred List row: item, alternate (on) and selection (checked) colours of the table', function()
        local row = make('TaskBoardMonsterRow')
        eq(hex(row:getBackgroundColor()), ITEM_BG, 'odd row')
        eq(row:getFont(), FONT, 'font')
        eq(hex(row:getColor()), DIALOG, 'text')
        row:setOn(true)
        eq(hex(row:getBackgroundColor()), ALTERNATE_BG, 'even row')
        row:setChecked(true)
        eq(hex(row:getBackgroundColor()), SELECTION_BG, 'chosen even row')
        row:setOn(false)
        eq(hex(row:getBackgroundColor()), SELECTION_BG, 'chosen odd row')
        row:setChecked(false)
        eq(hex(row:getBackgroundColor()), ITEM_BG, 'back to odd')
    end)
    test('15-18 Soulseals row: alternate first, item (on), selection (checked); grey3 lines', function()
        local row = make('TaskBoardSoulsealRow')
        eq(hex(row:getBackgroundColor()), ALTERNATE_BG, 'odd row')
        row:setOn(true)
        eq(hex(row:getBackgroundColor()), ITEM_BG, 'even row')
        row:setChecked(true)
        eq(hex(row:getBackgroundColor()), SELECTION_BG, 'chosen')
        local line
        for _, child in ipairs(row:getChildren()) do
            if child:getWidth() == 1 then line = child end
        end
        assert(line, 'column line')
        eq(hex(line:getBackgroundColor()), DISABLED, 'grey3')
    end)
    test('15-18 Task Board button: smallFont in Dialog (button-text), grey3 when disabled', function()
        local button = make('TaskBoardButton')
        eq(button:getFont(), 'cipsoftFont', 'font')
        eq(hex(button:getColor()), '#ffffff', 'cipsoftFont colour for Dialog')
        button:setEnabled(false)
        eq(hex(button:getColor()), DISABLED, 'disabled')
    end)
    test('15-18 price and texts in Dialog colour', function()
        local price = make('TaskBoardPrice')
        eq(hex(price.value:getColor()), DIALOG, 'price value')
        eq(price.value:getFont(), FONT, 'price font')
        eq(hex(make('TaskBoardTopLeft'):getColor()), DIALOG, 'top-left text')
    end)
    test('15-4 Kill Tracker: section title is TibiaText Dialog (KillTrackerWidget.qml:45)', function()
        local section = make('KillTrackerSection')
        eq(section.title:getFont(), FONT, 'font')
        eq(hex(section.title:getColor()), DIALOG, 'colour')
        section.title:setEnabled(false)
        eq(hex(section.title:getColor()), DISABLED, 'disabled')
    end)
end)

-- 15-4/15-18 Prey -----------------------------------------------------------------------------------------------------
step(function()
    test('15-18 Prey price: Dialog, low balance (on) in red2, old price grey3 with its strike line', function()
        local price = make('PreyPrice')
        local value, old = price.content.value, price.content.old
        eq(hex(value:getColor()), DIALOG, 'value')
        value:setOn(true)
        eq(hex(value:getColor()), NEGATIVE, 'low balance')
        eq(hex(old:getColor()), DISABLED, 'old price')
        eq(old:getFont(), FONT, 'old price font')
        eq(hex(old.strike:getBackgroundColor()), DISABLED, 'strike line')
    end)
    test('15-18 Prey field is DarkField (dark texture, sunken 1px frame)', function()
        local field = make('PreyField')
        assert(field:getImageSource():find('backdrop-dark-grey', 1, true), field:getImageSource())
        eq(hex(field:getBorderTopColor()), '#161616', 'top edge')
        eq(hex(field:getBorderRightColor()), '#747474', 'right edge')
        -- the inheritance itself (the old PreyField had the same values written by hand)
        assert(source('/modules/game_prey/prey.otui'):find('PreyField < DarkField', 1, true), 'PreyField < DarkField')
        local taskboard = source('/modules/game_taskboard/template/taskboard.otui')
        assert(not taskboard:find('#161616', 1, true) and not taskboard:find('#747474', 1, true),
            'Task Board bevel through the frame-sunken tokens')
    end)
    test('15-18 Prey description lines: Dialog, Negative warning, measured blue link', function()
        eq(hex(make('PreyDescription'):getColor()), DIALOG, 'normal')
        eq(hex(make('PreyDescriptionWarning'):getColor()), NEGATIVE, 'warning')
        eq(hex(make('PreyDescriptionLink'):getColor()), '#1b7fd0', 'link')
    end)
    test('15-18 Prey race list row: Dialog, chosen (on) Default on the table selection', function()
        local row = make('PreyRaceLabel')
        eq(row:getFont(), FONT, 'font')
        eq(hex(row:getColor()), DIALOG, 'text')
        eq(alpha(row:getBackgroundColor()), 0, 'no background')
        row:setOn(true)
        eq(hex(row:getColor()), DEFAULT, 'chosen text')
        eq(hex(row:getBackgroundColor()), SELECTION_BG, 'chosen background')
    end)
    test('15-18 Prey creature box: white border when chosen', function()
        local box = make('PreyCreatureBox')
        box:setOn(true)
        eq(hex(box:getBorderTopColor()), '#ffffff', 'border')
    end)
end)

-- 15-4/15-18 Imbuing --------------------------------------------------------------------------------------------------
step(function()
    test('15-18 Imbuing cost and count: Dialog, CurrencyLowBalance red2 when on', function()
        for _, style in ipairs({ 'ImbuingCost', 'ImbuingValue' }) do
            local box = make(style)
            eq(hex(box.value:getColor()), DIALOG, style .. ' value')
            box.value:setOn(true)
            eq(hex(box.value:getColor()), NEGATIVE, style .. ' low balance')
            box.value:setOn(false)
            eq(hex(box.value:getColor()), DIALOG, style .. ' back')
        end
    end)
    test('15-18 Imbuing title Caption, blocked panel edge grey2, chosen imbuement white border', function()
        eq(hex(make('ImbuingTitle'):getColor()), CAPTION, 'title')
        eq(hex(make('ImbuingBlockedPanel'):getBorderTopColor()), '#727272', 'grey2 edge')
        local choice = make('ImbuementChoice')
        choice:setOn(true)
        eq(hex(choice:getBorderTopColor()), '#ffffff', 'chosen border')
    end)
end)

-- 15-4/15-18 Anniversary Calendar -------------------------------------------------------------------------------------
local function anniversaryPacket()
    local p = {}
    local function u8(v) p[#p + 1] = { 'u8', v } end
    local function s32(v) p[#p + 1] = { 's32', v } end
    local function u32(v) p[#p + 1] = { 'u32', v } end
    local function str(v) p[#p + 1] = { 'str', v } end
    u8(0); u8(1); u8(50); u8(3) -- help icon, XP percent, limit of Prey Wildcards, days
    u8(1); s32(5); u8(string.byte('x')); str('Cosmetic Reward Tokens'); u8(1); u8(0); u8(0); u8(0); u8(0) -- claimed
    u8(1); s32(1000); u8(string.byte('%')); str('Weapon Proficiency XP for 2h'); u8(3)
    u8(2); u8(0); u8(1); u8(1); u32(3600) -- available, 1 h left
    u8(1); s32(1000); u8(string.byte('x')); str('Hunting Task Points'); u8(4)
    u8(3); u8(0); u8(0); u8(1); u32(7200) -- locked, unlocks in 2 h
    return p
end

local function fakeMessage(items)
    local pos = 0
    local msg = {}
    local function take()
        pos = pos + 1
        assert(items[pos], 'read past the end of the packet')
        return items[pos][2]
    end
    msg.getU8 = take
    msg.getU32 = take
    msg.getString = take
    return msg
end

step(function()
    test('15-4 Anniversary styles: card texts are TibiaText, timer Default and green when on', function()
        local card = make('AnniversaryCard')
        for _, id in ipairs({ 'amount', 'text', 'stateText' }) do
            eq(card[id]:getFont(), FONT, id .. ' font')
            eq(hex(card[id]:getColor()), DIALOG, id .. ' colour')
        end
        eq(hex(card.timer:getColor()), DEFAULT, 'timer')
        card.timer:setOn(true)
        eq(hex(card.timer:getColor()), '#4cd44c', 'timer while it can be claimed')
        eq(card.outline:getBorderTopWidth(), 0, 'no border')
        card.outline:setOn(true)
        eq(card.outline:getBorderTopWidth(), 1, 'available border')
        eq(hex(card.outline:getBorderTopColor()), '#fefe00', 'available colour')
        card.outline:setOn(false)
        card.outline:setChecked(true)
        eq(hex(card.outline:getBorderTopColor()), '#008000', 'claimed colour')
        eq(card.hoverOutline:isExplicitlyVisible(), false, 'hover border hidden')
        eq(hex(card.hoverOutline:getBorderTopColor()), '#ffffff', 'hover colour')
    end)

    local handler
    local register = ProtocolGame.registerOpcode
    ProtocolGame.registerOpcode = function(opcode, callback)
        if opcode == 0x5A then handler = callback end
        return register(opcode, callback)
    end
    pcall(function() g_modules.getModule('game_anniversary'):reload() end)
    ProtocolGame.registerOpcode = register
    test('15-18 Anniversary: the 0x5A packet draws the states with on/checked (no colour in Lua)', function()
        assert(handler, '0x5A handler')
        handler(nil, fakeMessage(anniversaryPacket()))
        local ui = modules.game_anniversary.anniversaryController.ui
        local cards = ui.content.area.list:getChildren()
        eq(#cards, 3, 'cards')
        eq(cards[1].outline:isChecked(), true, 'claimed')
        eq(hex(cards[1].outline:getBorderTopColor()), '#008000', 'claimed border')
        eq(cards[2].outline:isOn(), true, 'available')
        eq(hex(cards[2].outline:getBorderTopColor()), '#fefe00', 'available border')
        eq(hex(cards[2].timer:getColor()), '#4cd44c', 'available timer')
        eq(hex(cards[3].timer:getColor()), DEFAULT, 'locked timer')
        eq(cards[3].outline:getBorderTopWidth(), 0, 'locked without border')
        cards[3].onHoverChange(cards[3], true)
        eq(cards[3].hoverOutline:isExplicitlyVisible(), true, 'hover border')
        cards[3].onHoverChange(cards[3], false)
        eq(cards[3].hoverOutline:isExplicitlyVisible(), false, 'hover border gone')
    end)
    test('15-4 Anniversary: the numbers under the bar are TibiaText (no old Label)', function()
        local ui = modules.game_anniversary.anniversaryController.ui
        local numbers, ticks = 0, 0
        for _, widget in ipairs(ui.content.ticks or {}) do
            if widget:getText() ~= '' then
                numbers = numbers + 1
                eq(widget:getFont(), FONT, 'number font')
                eq(hex(widget:getColor()), DIALOG, 'number colour')
            else
                ticks = ticks + 1
            end
        end
        eq(numbers, 7, 'numbers 0 to 30 by 5')
        eq(ticks, 10, 'two columns for each inner mark')
        eq(hex(ui.content.intro:getColor()), DIALOG, 'intro')
        eq(hex(ui.content.progressLabel:getColor()), DIALOG, 'Progress:')
    end)
    pcall(function() modules.game_anniversary.anniversaryController:close() end)
end)

-- 15-18 Reward Wall ---------------------------------------------------------------------------------------------------
step(function()
    test('15-18 Reward Wall amount keeps the literal of RewardWallDialog.qml:114 (#35210d)', function()
        local content = make('RewardDayContent')
        eq(hex(content.amount:getColor()), '#35210d', 'amount')
        content.amount:setEnabled(false)
        eq(hex(content.amount:getColor()), '#35210d', 'amount disabled')
    end)
end)

-- 15-18 Quest Log -----------------------------------------------------------------------------------------------------
local function questLogPacket(quests)
    local out = b8(0xF0) .. b16(#quests)
    for _, quest in ipairs(quests) do
        out = out .. b16(quest[1]) .. bstr(quest[2]) .. b8(quest[3] and 1 or 0)
    end
    return out
end

step(function()
    test('15-18 Quest Log row style: item, alternate (on), selection with Default text (checked)', function()
        local row = make('QuestLogLabel')
        eq(row:getFont(), FONT, 'font')
        eq(hex(row:getColor()), DIALOG, 'text')
        eq(hex(row:getBackgroundColor()), ITEM_BG, 'odd row')
        row:setOn(true)
        eq(hex(row:getBackgroundColor()), ALTERNATE_BG, 'even row')
        row:setChecked(true)
        eq(hex(row:getBackgroundColor()), SELECTION_BG, 'chosen')
        eq(hex(row:getColor()), DEFAULT, 'chosen text')
        row.iconPin:setOn(true)
        assert(row.iconPin:getImageSource():find('button-grey-down', 1, true), 'pinned: sunken button')
        eq(hex(row.iconPin:getImageColor()), '#ffffff', 'pinned: no colour of its own')
        row.iconPin:setOn(false)
        assert(row.iconPin:getImageSource():find('button-grey-up', 1, true), 'not pinned: raised button')
        eq(hex(make('QuestLogPanel'):getColor()), CAPTION, 'panel caption')
    end)

    local questlog = modules.game_questlog
    test('15-18 Quest Log: rows alternate by state after a 0xF0, and the click checks the row', function()
        assert(questlog and questlog.questLogController.ui, 'game_questlog not loaded')
        local controller = questlog.questLogController
        local list = controller.ui.panelQuestLog.areaPanelQuestList.questList
        local protocol = ProtocolGame.create()
        protocol.onOpcode = function() return false end
        controller:onFilterQuestLog({ text = 'Sort by Name (A-Z)' })
        protocol:parseTestBuffer(questLogPacket({ { 1, 'Alpha Quest', false }, { 2, 'Beta Quest', true },
            { 3, 'Gamma Quest', false } }))
        local rows = list:getChildren()
        eq(#rows, 3, 'rows')
        eq(rows[1]:isOn(), false, 'first row')
        eq(hex(rows[1]:getBackgroundColor()), ITEM_BG, 'first colour')
        eq(rows[2]:isOn(), true, 'second row')
        eq(hex(rows[2]:getBackgroundColor()), ALTERNATE_BG, 'second colour')
        eq(rows[3]:isOn(), false, 'third row')
        rows[2]:onClick()
        eq(rows[2]:isChecked(), true, 'chosen')
        eq(hex(rows[2]:getBackgroundColor()), SELECTION_BG, 'chosen colour')
        rows[3]:onClick()
        eq(rows[2]:isChecked(), false, 'previous row released')
        eq(hex(rows[2]:getBackgroundColor()), ALTERNATE_BG, 'previous row back to its colour')
    end)
    test('15-18 Quest Log: pinning checks the pin (sunken) and the description area is the text field colour', function()
        local controller = questlog.questLogController
        local list = controller.ui.panelQuestLog.areaPanelQuestList.questList
        local alpha = list:getChildById('1')
        alpha.iconPin:onClick()
        eq(alpha.iconPin:isOn(), true, 'pin on')
        assert(alpha.iconPin:getImageSource():find('button-grey-down', 1, true), 'pin sunken')
        alpha.iconPin:onClick()
        eq(alpha.iconPin:isOn(), false, 'pin off')
        local info = controller.ui.panelQuestLineSelected.panelQuestInfo.questList
        eq(hex(info:getBackgroundColor()), '#363636', 'textfield-background')
        eq(hex(list:getBackgroundColor()), '#404040', 'tableview-background')
    end)
    pcall(function() questlog.questLogController:close() end)
end)

-- source scan: the migrated files carry no old Label nor colours set in Lua -------------------------------------------
step(function()
    test('15-4 no old Label left in the migrated screens', function()
        for _, path in ipairs({ '/modules/game_taskboard/trackers/styles/kill_tracker.otui',
            '/modules/game_prey/prey.otui', '/modules/game_anniversary/anniversary.otui',
            '/modules/game_anniversary/anniversary.lua' }) do
            local text = source(path)
            assert(not text:find('\n%s*Label%s*\n'), path .. ': Label widget')
            assert(not text:find("createWidget%('Label'"), path .. ': createWidget Label')
        end
    end)
    test('15-18 no hex colour in the Lua of the migrated screens', function()
        for _, path in ipairs({ '/modules/game_taskboard/controller/modal_preferred.lua',
            '/modules/game_taskboard/controller/modal_soulseal.lua', '/modules/game_taskboard/controller/tab_weekly.lua',
            '/modules/game_taskboard/controller/tab_shop.lua', '/modules/game_prey/prey.lua',
            '/modules/game_imbuing/new_design/main.lua', '/modules/game_anniversary/anniversary.lua',
            '/modules/game_questlog/game_questlog.lua' }) do
            local text = source(path)
            local found = text:match("['\"]#%x%x%x%x%x%x%x?%x?['\"]")
            assert(not found, path .. ': ' .. tostring(found))
        end
    end)
end)

step(function()
    for _, widget in ipairs(created) do
        if not widget:isDestroyed() then widget:destroy() end
    end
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
            scheduleEvent(nextStep, 400)
        end
    end
    scheduleEvent(nextStep, 3000)
end

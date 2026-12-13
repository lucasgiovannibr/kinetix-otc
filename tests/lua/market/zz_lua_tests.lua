-- Market offline tests: states and colours of the category list, the item list and the Details page, as in the
-- official QML (MarketCategorySelection, MarketOffersView, MarketDetailsView).
--   powershell -File tools\run_lua_tests.ps1 -Suite market
-- Each result goes to the log as "LUATEST PASS|FAIL <name>". Nothing here talks to a server.

local passed, failed = 0, 0

local DIALOG, SELECTED, DISABLED = '#c0c0c0', '#f4f4f4', '#707070'
local LIST_BACKGROUND, ROW_SELECTED = '#404040', '#585858'
local SWORD, SWORDS_CATEGORY = 3264, 104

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

local function background(widget)
    return colortostring(widget:getBackgroundColor())
end

local function run()
    g_game.setClientVersion(1540)
    g_game.setProtocolVersion(1540)

    local market = modules.game_market
    local sent = {}
    market.sendMarketAction = function(...) table.insert(sent, { ... }) end
    market.sendMarketLeave = function() end
    market.getTotalMoney = function() return 5000 end
    -- without a player the filters refuse every item
    market.checkSortMarketOptions = function() return true end

    local panel = market.marketWindow.contentPanel
    local category, list = panel.category, panel.itemList

    local function open()
        market.onMarketEnter({ { SWORD, 0, 4 } }, 0, 0, 0)
    end

    local function choose(categoryId)
        for _, row in ipairs(category.rows) do
            if row.categoryId == categoryId then
                row:focus()
                return row
            end
        end
    end

    local function findRow(itemId)
        for _, row in ipairs(list:getChildren()) do
            if row.item:getItemId() == itemId then
                return row
            end
        end
    end

    open()

    test('category: official order, nothing chosen on opening', function()
        eq(category.rows[1]:getChildByIndex(1):getText(), 'Armors')
        eq(category.rows[2]:getChildByIndex(1):getText(), 'Amulets')
        eq(category.rows[#category.rows]:getChildByIndex(1):getText(), 'Weapons: All')
        eq(category:getSelectedRow(), nil)
        eq(list:getChildCount(), 0)
    end)

    test('category: the chosen row is marked and fills the item list', function()
        local row = choose(SWORDS_CATEGORY)
        eq(background(row):sub(1, 7), ROW_SELECTED)
        eq(color(row:getChildByIndex(1)), SELECTED)
        eq(list:getChildCount() > 0, true)
        eq(panel.oneButton:isEnabled(), true)
        local armors = choose(1)
        eq(color(row:getChildByIndex(1)), DIALOG)
        eq(color(armors:getChildByIndex(1)), SELECTED)
        eq(panel.oneButton:isEnabled(), false)
    end)

    test('items: none in the Locker is at 50% with the disabled colour, the others are not', function()
        panel.searchText:setText('sword')
        local without
        for _, row in ipairs(list:getChildren()) do
            if row.item:getItemId() ~= SWORD then
                without = row
                break
            end
        end
        eq(color(without.name), DISABLED)
        eq(without.item:getOpacity(), 0.5)
        eq(without.itemBackground:getOpacity(), 0.5)
        panel.searchText:setText('')
        market.onShowRedirect(Item.create(SWORD))
        local row = findRow(SWORD)
        eq(color(row.name), DIALOG)
        eq(row.item:getOpacity(), 1)
        eq(row.itemBackground:getOpacity(), 1)
    end)

    test('items: only the chosen row is marked and the list keeps its background', function()
        choose(SWORDS_CATEGORY)
        local first, second = list:getChildByIndex(1), list:getChildByIndex(2)
        eq(background(list):sub(1, 7), LIST_BACKGROUND)
        list:focusChild(first)
        eq(background(first):sub(1, 7), ROW_SELECTED)
        list:focusChild(second)
        eq(first:isOn(), false)
        eq(second:isOn(), true)
        eq(background(second):sub(1, 7), ROW_SELECTED)
        eq(background(list):sub(1, 7), LIST_BACKGROUND, 'list')
        eq(sent[#sent][2], second.item:getItemId())
    end)

    test('items: the mark follows the item when the list scrolls', function()
        local id = list:getChildByIndex(2).item:getItemId()
        local scroll = market.marketWindow:recursiveGetChildById('itemListScroll')
        scroll:setValue(2)
        eq(list:getChildByIndex(1).item:getItemId(), id)
        eq(list:getChildByIndex(1):isOn(), true)
        eq(list:getChildByIndex(2):isOn(), false)
        scroll:setValue(20)
        for _, row in ipairs(list:getChildren()) do
            eq(row:isOn(), false)
        end
        scroll:setValue(1)
        eq(list:getChildByIndex(2):isOn(), true)
    end)

    test('search: takes the mark from the category', function()
        panel.searchText:setText('sword')
        eq(category:getSelectedRow(), nil)
        eq(list:getChildCount() > 0, true)
        choose(1)
        eq(panel.searchText:getText(), '')
        eq(category:getSelectedRow().categoryId, 1)
    end)

    test('details: fields in the order of the packet with the official captions', function()
        market.onMarketDetail(SWORD, { [1] = '10', [10] = 'knights', [15] = '35.00 oz', [26] = 'x', [2] = '' }, {}, {}, 0)
        eq(panel.detailsMarket.detailsList:getText(),
            'Armor: 10\nVocations: knights\nWeight: 35.00 oz\nImbuement Effect: x')
        eq(color(panel.detailsMarket.detailsList), DIALOG)
        eq(panel.detailsMarket.detailsList:isEditable(), false)
    end)

    test('details: statistics, with and without transactions', function()
        market.onMarketDetail(SWORD, {}, { { 0, 0, 10, 12000, 1500, 800 } }, { { 0, 0, 0, 0, 0, 0 } }, 0)
        eq(panel.detailsMarket.statisticsList:getText(), table.concat({
            'Buy Offers:', '  Number of Transactions: 10', '  Highest Price: 1,500 gold', '  Average Price: 1,200 gold',
            '  Lowest Price: 800 gold', 'Sell Offers:', '  Number of Transactions: 0', '  Highest Price: 0 gold',
            '  Average Price: 0 gold', '  Lowest Price: 0 gold' }, '\n'))
    end)

    test('opening again: no category of the last time', function()
        choose(SWORDS_CATEGORY)
        market.hide()
        open()
        eq(category:getSelectedRow(), nil)
        panel.lockerOnly:setChecked(true)
        panel.lockerOnly:setChecked(false)
        eq(list:getChildCount(), 0)
    end)

    market.hide()
end

function init()
    scheduleEvent(function()
        local ok, err = pcall(run)
        if not ok then
            failed = failed + 1
            g_logger.info('LUATEST FAIL setup ' .. tostring(err))
        end
        g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
        scheduleEvent(function() g_app.exit() end, 300)
    end, 2500)
end

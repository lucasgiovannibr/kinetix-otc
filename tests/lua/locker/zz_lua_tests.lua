-- Locker search offline tests: 0x94 and 0x99 go through the C++ reader into the Search Locker window.
--   powershell -File tools\run_lua_tests.ps1 -Suite locker
-- Each result goes to the log as "LUATEST PASS|FAIL <name>". Nothing here talks to a real server.

local passed, failed = 0, 0

local function test(name, fn)
    local ok, detail = pcall(fn)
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

local function b8(v) return string.char(v % 256) end
local function b16(v) return b8(v) .. b8(math.floor(v / 256)) end
local function b32(v) return b16(v % 65536) .. b16(math.floor(v / 65536)) end
local function bstr(s) return b16(#s) .. s end

local BACKPACK = 2854
local GOLD = 3031
local DEPOT_CHEST = 3502

-- 0x6E of a container inside the locker, with the depot search bool
local function openLocker(id, search)
    return b8(0x6E) .. b8(id) .. b16(DEPOT_CHEST) .. b8(0) .. bstr('Locker') .. b8(8) .. b8(0) .. b8(search) ..
        b8(1) .. b8(0) .. b16(0) .. b16(0) .. b8(0) .. b8(0) .. b8(0) .. b8(1) .. b8(1)
end

-- 0x99: id, depot (total, items), inbox (total, items), stash (list of id and amount)
local function detail(id, depot, inbox, stash)
    local out = b8(0x99) .. b16(id)
    for _, items in ipairs({ depot, inbox }) do
        out = out .. b32(#items) .. b8(#items) .. table.concat(items)
    end
    out = out .. b8(stash and #stash or 0)
    for _, entry in ipairs(stash or {}) do
        out = out .. b16(entry[1]) .. b32(entry[2])
    end
    return out
end

local function receive(bytes)
    ProtocolGame.create():parseTestBuffer(bytes)
end

local function searchWindow()
    for _, child in ipairs(rootWidget:recursiveGetChildren()) do
        if child:getStyleName() == 'DepotSearchWindow' then
            return child
        end
    end
end

-- picks the item in the list and shows its result
local function showItem(window, name)
    window:recursiveGetChildById('lockerOnly'):setChecked(true)
    window:recursiveGetChildById('searchEdit'):setText(name)
end

local function run(finish)
    g_game.setClientVersion(g_game.getFixedClientVersion())
    g_game.setProtocolVersion(1540)
    g_modules.ensureModuleLoaded('game_interface')
    g_modules.ensureModuleLoaded('game_containers')
    g_modules.ensureModuleLoaded('game_depotsearch')
    modules.game_interface.show()

    local opened = {}
    local handlers = { onOpen = function(container) opened[container:getId()] = container end }
    connect(Container, handlers)

    receive(openLocker(1, 1) .. openLocker(2, 0))
    test('search button: follows the bool of the 0x6E', function()
        local buttons = {}
        for id = 1, 2 do
            buttons[id] = opened[id].window:getChildById('searchButton'):isExplicitlyVisible()
        end
        assert(buttons[1], 'bool 1: button missing')
        assert(not buttons[2], 'bool 0: button shown')
    end)

    receive(b8(0x94) .. b16(2) .. b16(BACKPACK) .. b16(1) .. b16(GOLD) .. b16(1))
    local window = searchWindow()
    test('0x94 opens the search', function() assert(window, 'window') end)

    local function id(name) return window:recursiveGetChildById(name) end
    local edit = id('searchEdit')

    test('height: opens with 369, from 302 to 411', function()
        eq(window:getHeight(), 369, 'height')
        eq(window:getMinimumHeight(), 302, 'minimum')
        eq(window:getMaximumHeight(), 411, 'maximum')
    end)

    test('tooltips and texts of the official client', function()
        for name, text in pairs({
            levelButton = 'Restrict list to objects that match your level',
            vocationButton = 'Restrict list to objects that match your vocation',
            oneHandButton = 'Restrict list to one-handed weapons',
            twoHandButton = 'Restrict list to two-handed weapons',
            refreshButton = 'Refresh your search result.',
            showButton = 'Show search result.',
            backButton = 'Show higher container',
            clearButton = 'Clear all text from the search field.'
        }) do
            eq(id(name):getTooltip(), tr(text), name)
        end
        eq(id('depotTab'):getTooltip(), tr('Show items stored in your %s', tr('depot')), 'depotTab')
    end)

    local function categoryLabel(text)
        for _, label in ipairs(id('categoryList'):getChildren()) do
            if label:getText() == tr(text) then return label end
        end
        error('no category ' .. text)
    end

    test('category and text take the place of each other', function()
        edit:setText('gold')
        categoryLabel('Boots').onClick(categoryLabel('Boots'))
        eq(edit:getText(), '', 'text after the category')
        eq(categoryLabel('Boots'):isChecked(), true, 'category')
        edit:setText('gold')
        eq(categoryLabel('Boots'):isChecked(), false, 'category after the text')
        eq(edit:getText(), 'gold', 'text')
    end)

    test('1H and 2H: weapon categories or a text, not All nor Ammunition', function()
        for key, expected in pairs({ ['All'] = false, ['Boots'] = false, ['Ammunition'] = false,
            ['Axes'] = true, ['Weapons: All'] = true }) do
            local text = tr(key)
            local found
            for _, label in ipairs(id('categoryList'):getChildren()) do
                if label:getText():lower():find(text:lower(), 1, true) == 1 and #label:getText() - #text < 4 then
                    found = label
                    break
                end
            end
            assert(found, 'no category ' .. text)
            found.onClick(found)
            eq(id('oneHandButton'):isEnabled(), expected, text)
        end
    end)

    test('search field: 29 characters', function()
        eq(edit:getMaxLength(), 29, 'limit')
    end)

    local requested = 0
    local openOriginal = g_game.openDepotSearch
    local requestOriginal = g_game.requestDepotSearchItem
    g_game.openDepotSearch = function() requested = requested + 1 end
    local requestedId
    g_game.requestDepotSearchItem = function(itemId) requestedId = itemId end

    test('refresh keeps the filters', function()
        id('levelButton'):onClick()
        edit:setText('sword')
        id('refreshButton').onClick()
        eq(requested, 1, 'requests')
        eq(id('levelButton'):isOn(), true, 'level')
        eq(edit:getText(), 'sword', 'text')
        id('levelButton'):onClick()
    end)

    test('keys: Down, Up, Enter, Tab', function()
        local function rowOn()
            for _, row in ipairs(id('itemsPanel'):getChildren()) do
                if row:isVisible() and row:isOn() then return row.entry.id end
            end
        end
        edit:setText('sword')
        eq(edit.onKeyPress(edit, KeyEnter), true, 'enter')
        eq(requestedId, nil, 'enter without an item')
        edit.onKeyPress(edit, KeyDown)
        local first = rowOn()
        assert(first, 'Down selects the first')
        edit.onKeyPress(edit, KeyDown)
        assert(rowOn() and rowOn() ~= first, 'Down goes on')
        edit.onKeyPress(edit, KeyUp)
        eq(rowOn(), first, 'Up')
        edit.onKeyPress(edit, KeyUp)
        eq(rowOn(), first, 'Up stops at the first')
        for _ = 1, 12 do edit.onKeyPress(edit, KeyDown) end
        assert(rowOn(), 'the list follows the selection')
        eq(edit.onKeyPress(edit, KeyTab), true, 'tab')
        local last = rowOn()
        edit.onKeyPress(edit, KeyEnter)
        eq(requestedId, last, 'enter asks for the item')
    end)
    g_game.openDepotSearch = openOriginal
    g_game.requestDepotSearchItem = requestOriginal

    local function nameOf(id)
        local thingType = g_things.getThingType(id, ThingCategoryItem)
        local market = thingType:getMarketData()
        return (market and market.name ~= '' and market.name or thingType:getName()):lower()
    end

    -- there is no player offline: the bool itself is only seen in game, here a stand-in answers for it
    test('menu: Show in Market follows the market bool and opens the market on the item', function()
        g_modules.ensureModuleLoaded('game_market')
        local available
        local player = setmetatable({ isMarketAvailable = function() return available end },
            { __index = function() return function() return false end end })
        local getLocalPlayer, browse, online = g_game.getLocalPlayer, g_game.browseMarket, g_game.isOnline
        local sentBrowse
        g_game.getLocalPlayer = function() return player end
        g_game.isOnline = function() return true end
        g_game.browseMarket = function(...) sentBrowse = { ... } end
        local function menuOption()
            local item
            for _, candidate in ipairs(g_things.findThingTypeByAttr(ThingAttrMarket, ThingCategoryItem)) do
                if candidate:isPickupable() and not candidate:isNotMoveable() then
                    item = Item.create(candidate:getId())
                    break
                end
            end
            item:setPosition({ x = 0xFFFF, y = 64, z = 0 })
            modules.game_interface.createThingMenu({ x = 100, y = 100 }, item, item, nil)
            local found
            for _, child in ipairs(rootWidget:getChildren()) do
                if child:getClassName() == 'UIPopupMenu' then
                    for _, option in ipairs(child:recursiveGetChildren()) do
                        if option:getText() == tr('Show in Market') then found = option end
                    end
                end
            end
            return found, item, function()
                for _, child in ipairs(rootWidget:getChildren()) do
                    if child:getClassName() == 'UIPopupMenu' then child:destroy() end
                end
            end
        end
        local ok, err = pcall(function()
            available = false
            local option, _, close = menuOption()
            assert(not option, 'shown without the market')
            close()
            available = true
            local item
            option, item, close = menuOption()
            assert(option, 'missing with the market')
            close()
            modules.game_market.onRedirect(item)
            assert(sentBrowse, 'nothing sent')
            eq(sentBrowse[1], 3, 'request'); eq(sentBrowse[2], item:getId(), 'id'); eq(sentBrowse[3], 0, 'tier')
            receive(b8(0xF6) .. b8(0) .. b16(0))
            local market = modules.game_market.marketWindow
            assert(market and market:isVisible(), 'market not opened')
            local row = market:recursiveGetChildById('itemList'):getFirstChild()
            assert(row, 'item not in the list')
            eq(row.item:getItem():getId(), item:getId(), 'item shown')
            modules.game_market.hide()
        end)
        g_game.getLocalPlayer, g_game.browseMarket, g_game.isOnline = getLocalPlayer, browse, online
        if not ok then error(err, 0) end
    end)

    test('0x2A: two bytes read, the packet behind is whole', function()
        receive(b8(0x2A) .. b8(1) .. b8(1) .. b8(0x94) .. b16(1) .. b16(GOLD) .. b16(7))
        edit:setText(nameOf(GOLD))
        edit.onKeyPress(edit, KeyDown)
        eq(id('selectedItem'):getChildById('count'):getText(), '7', '0x94 after the 0x2A')
        receive(b8(0x94) .. b16(2) .. b16(BACKPACK) .. b16(1) .. b16(GOLD) .. b16(1))
    end)

    local original = g_game.retrieveDepotSearchItem
    local originalRequest = g_game.requestDepotSearchItem
    local sent
    g_game.retrieveDepotSearchItem = function(...) sent = { ... } end
    g_game.requestDepotSearchItem = function() end
    local button = window:recursiveGetChildById('detailRetrieve')

    local function select(id, name, bytes, check)
        showItem(window, name)
        scheduleEvent(function()
            for _, child in ipairs(window:recursiveGetChildById('itemsPanel'):getChildren()) do
                if child.entry and child.entry.id == id then
                    child:onDoubleClick()
                    break
                end
            end
            receive(bytes)
            scheduleEvent(check, 200)
        end, 400)
    end


    local function showGold()
        local gold = b16(GOLD) .. b8(1)
        -- two stash entries and one more packet behind: a short read would lose it
        local bytes = detail(GOLD, { gold, gold, gold, gold, gold }, {}, { { GOLD, 70000 }, { GOLD, 5 } }) ..
            b8(0x94) .. b16(1) .. b16(GOLD) .. b16(65535)
        select(GOLD, nameOf(GOLD), bytes, function()
            test('other items: Retrieve is enabled, without tooltip, and asks for the depot', function()
                assert(window:recursiveGetChildById('detailPanel'):isVisible(), 'result not shown')
                eq(button:isEnabled(), true, 'enabled')
                assert((button:getTooltip() or '') == '', 'tooltip left')
                button.onClick()
                assert(sent, 'nothing sent')
                eq(sent[1], GOLD, 'id'); eq(sent[2], 0, 'tier'); eq(sent[3], true, 'depot')
            end)
            test('0x99 with two stash entries: counts, tooltips and the packet behind', function()
                eq(id('depotCount'):getText(), '5', 'depot'); eq(id('stashCount'):getText(), '2', 'stash')
                eq(id('inboxTab'):isEnabled(), false, 'inbox')
                eq(id('depotCount'):getTooltip(), tr('This item exists either %s times or there are %s stacks of ' ..
                    'it in your %s.', '5', '5', tr('depot')), 'tooltip')
                eq(id('selectedItem'):getChildById('count'):getText(), '65535', '0x94 after the 0x99')
            end)
            test('result slots are 37 px apart', function()
                local slots = id('detailItems'):getChildren()
                eq(slots[2]:getX() - slots[1]:getX(), 37, 'x'); eq(slots[5]:getY() - slots[1]:getY(), 37, 'y')
            end)
            g_app.doScreenshot('wtest_locker_item.png')
            g_game.retrieveDepotSearchItem = original
            g_game.requestDepotSearchItem = originalRequest
            disconnect(Container, handlers)
            scheduleEvent(finish, 300)
        end)
    end

    select(BACKPACK, nameOf(BACKPACK), detail(BACKPACK, { b16(BACKPACK) .. b8(0) }, {}), function()
        test('container: Retrieve is disabled with the official reason', function()
            assert(window:recursiveGetChildById('detailPanel'):isVisible(), 'result not shown')
            eq(button:isEnabled(), false, 'enabled')
            eq(button:getTooltip(), tr('Containers cannot be retrieved'), 'tooltip')
        end)
        g_app.doScreenshot('wtest_locker_container.png')
        scheduleEvent(function()
            window:recursiveGetChildById('backButton').onClick()
            id('lockerOnly'):setChecked(false)
            edit:setText('sword')
            edit.onKeyPress(edit, KeyDown)
            edit.onKeyPress(edit, KeyDown)
            scheduleEvent(function()
                g_app.doScreenshot('wtest_locker_search.png')
                scheduleEvent(function() window:setHeight(302) end, 200)
                scheduleEvent(function() g_app.doScreenshot('wtest_locker_minimum.png') end, 500)
                scheduleEvent(function()
                    window:setHeight(369)
                    showGold()
                end, 800)
            end, 300)
        end, 300)
    end)
end

local function summary()
    g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
    scheduleEvent(function() g_app.exit() end, 300)
end

function init()
    scheduleEvent(function()
        local ok, err = pcall(run, summary)
        if not ok then
            failed = failed + 1
            g_logger.info('LUATEST FAIL setup ' .. tostring(err))
            summary()
        end
    end, 3000)
end

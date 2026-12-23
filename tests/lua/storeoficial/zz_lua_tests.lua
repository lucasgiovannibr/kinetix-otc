-- Texts of the Store that follow the official client, offline: sale in the description, blocked quantities, cut search,
-- captions of 0xE0 and 0xFE, "Processing request" and "Gifting not possible". Fake player and products.
--   powershell -File tools\run_lua_tests.ps1 -Suite storeoficial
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
local function b32(v) return b16(v % 65536) .. b16(math.floor(v / 65536)) end
local function b64(v) return b32(v % 4294967296) .. b32(math.floor(v / 4294967296)) end
local function bstr(s) return b16(#s) .. s end

local function run(finish)
    local store = modules.game_store
    assert(store, 'module not loaded')
    modules.client_locales.setLocale('en')

    local balances = { [ResourceTypes.COIN_NORMAL] = 2000, [ResourceTypes.COIN_TRANSFERRABLE] = 500,
                       [ResourceTypes.COSMETIC_TOKENS] = 5000 }
    local player = { getResourceBalance = function(_, resource) return balances[resource] or 0 end }
    local real, calls = {}, {}
    for _, name in ipairs({ 'getLocalPlayer', 'isOnline', 'requestStoreOffers', 'sendRequestStoreSearch', 'buyStoreOffer' }) do
        real[name] = g_game[name]
        g_game[name] = function(...) calls[#calls + 1] = { name, ... } end
    end
    g_game.getLocalPlayer = function() return player end
    g_game.isOnline = function() return true end

    local root, ui = g_ui.getRootWidget(), store.controllerShop.ui
    local now = os.time()
    local function offer(id, price, extra)
        local data = { id = id, price = price, basePrice = price, count = 1, state = 0, validUntil = 0, coinType = 0,
                       disabled = false }
        for key, value in pairs(extra or {}) do data[key] = value end
        return data
    end
    local function show(product, extra)
        product.itemId = product.itemId or 3288
        local page = { categoryName = 'Test', offers = { product }, menuFilter = {}, disableReasons = {} }
        for key, value in pairs(extra or {}) do page[key] = value end
        store.onParseStoreCreateProducts(page)
        ui.panelItem.listProduct:focusChild(ui.panelItem.listProduct:getFirstChild())
    end
    local function description()
        local lines = {}
        for _, line in ipairs(ui.panelItem.descriptionPanel.descriptionScrollArea:getChildren()) do
            lines[#lines + 1] = line.text:getText()
        end
        return lines
    end
    local function box(title)
        for _, child in ipairs(root:getChildren()) do
            if child.title and child.content and child.title:getText() == title then return child end
        end
    end
    local function expectBox(title, text)
        local found = box(title)
        assert(found, 'no box ' .. title)
        eq(found.content:getText(), text)
        found:destroy()
    end
    local function tooltipOf(index)
        return ui.panelItem.StackOffers:getChildren()[index or 1].tooltipOverlay
    end

    local steps = {}
    local function step(name, fn, shot) steps[#steps + 1] = { name = name, fn = fn, shot = shot } end

    step('sale: the description opens with the end and both prices', function()
        ui:show(); ui:raise()
        local ends = now + 3 * 86400 + 600
        show({ name = 'Sun Sword', description = 'x', subOffers = {
            offer(1, 800, { state = 2, basePrice = 1000, validUntil = ends }), offer(2, 50, { count = 5 }) } })
        store.onParseStoreOfferDescriptions(1, 'A sword.')
        local lines = description()
        eq(lines[1], 'Sale for Sun Sword 1 ends: ' .. os.date('%Y-%m-%d, %H:%M:%S', ends) .. ' (3 days left)')
        eq(lines[2], 'Sale price: 800 Tibia Coins (-20%, original price: 1,000 Tibia Coins)')
        eq(lines[3], ''); eq(lines[4], 'A sword.'); eq(#lines, 4)
    end, 'so_1_sale')

    step('sale: every form of the time left', function()
        for _, case in ipairs({ { 86400 + 60, '1 day left' }, { 5 * 3600 + 60, '5 hours left' }, { 3600 + 60, '1 hour left' },
            { 1800, 'less than one hour left' } }) do
            show({ name = 'Axe', subOffers = { offer(3, 1, { state = 2, basePrice = 2, validUntil = os.time() + case[1] }) } })
            assert(description()[1]:find('(' .. case[2] .. ')', 1, true), description()[1])
            eq(description()[2], 'Sale price: 1 Tibia Coin (-50%, original price: 2 Tibia Coins)')
        end
    end)

    step('no sale, no text', function()
        show({ name = 'Axe', subOffers = { offer(4, 10, { state = 1 }) } })
        eq(#description(), 0)
    end)

    local reasons = { disableReasons = { 'You are too young.', 'You own it.', 'Not today.' } }
    step('every quantity blocked: red note and all the reasons', function()
        show({ name = 'Cape', subOffers = { offer(5, 99999, { disabled = true, reasonIdDisable = 2, disabledReasons = { 0, 2 } }) } }, reasons)
        store.onParseStoreOfferDescriptions(5, 'A cape.')
        local lines = description()
        eq(lines[1], 'The product is currently not available for this character. See the Buy button tooltip for details.')
        eq(lines[2], ''); eq(lines[3], 'A cape.')
        eq(ui.panelItem.listProduct:getFirstChild().cover:isVisible(), true, 'card covered')
        assert(tooltipOf(1), 'no tooltip')
    end, 'so_2_blocked')

    step('one quantity blocked: the other note', function()
        show({ name = 'Potion', subOffers = { offer(6, 10), offer(7, 20, { count = 5, disabled = true, disabledReasons = { 1 } }) } }, reasons)
        eq(description()[1], 'Not all quantities are currently available for this character. See the Buy button tooltip for details.')
        eq(tooltipOf(1), nil); assert(tooltipOf(2), 'no tooltip')
        eq(ui.panelItem.listProduct:getFirstChild().cover:isVisible(), false, 'card not covered')
    end, 'so_3_parts')

    step('product to configure: the note names the other button', function()
        show({ name = 'Hireling', configurable = true, subOffers = { offer(8, 10, { disabled = true, disabledReasons = { 1 } }) } }, reasons)
        eq(description()[1], 'The product is currently not available for this character. See the Configure button tooltip for details.')
    end)

    step('missing coins: tooltip only, no red note', function()
        show({ name = 'Castle', subOffers = { offer(9, 99999) } })
        eq(#description(), 0); assert(tooltipOf(1), 'no tooltip')
    end)

    step('configure: "Processing request"', function()
        show({ name = 'Hireling', configurable = true, subOffers = { offer(10, 10) } })
        local button = ui.panelItem.StackOffers:getFirstChild().btnBuy
        button.onClick(button)
        eq(calls[#calls][1], 'buyStoreOffer')
        expectBox('Processing request', 'Your request is being processed. Please wait.')
    end)

    step('search cut by the server', function()
        ui.menuPanel.SearchEdit:setText('potion'); store.search()
        show({ name = 'Potion', subOffers = { offer(11, 10) } }, { categoryName = 'Search', tooManyResults = false })
        eq(box('Information'), nil)
        show({ name = 'Potion', subOffers = { offer(11, 10) } }, { categoryName = 'Search', tooManyResults = true })
    end, 'so_4_search')

    step('search: the message', function()
        expectBox('Information', "Your search for 'potion' hit many results and not all are shown.\nYou might consider to repeat your search with a more precise search string.")
    end)

    step('0xE0 as bytes: one caption per type; a refused purchase asks the page again', function()
        for kind, title in pairs({ [0] = 'Purchase failed', [1] = 'Purchase failed', [2] = 'Failed to retrieve Coins History',
            [3] = 'Failure!', [4] = 'Information' }) do
            local before = #calls
            ProtocolGame.create():parseTestBuffer(b8(0xE0) .. b8(kind) .. bstr('Because.'))
            expectBox(title, 'Because.')
            eq(#calls - before, kind <= 1 and 1 or 0, 'requests of type ' .. kind)
        end
        eq(calls[#calls][1], 'sendRequestStoreSearch')
    end)

    step('0xFE type 1 (transfer) is a plain message', function()
        ProtocolGame.create():parseTestBuffer(b8(0xFE) .. b8(1) .. bstr('Sent.'))
        eq(root:getChildById('storePurchaseSuccessWindow'), nil)
        expectBox('Success!', 'Sent.')
    end)

    step('0xFC as bytes: a quantity with two reasons keeps both', function()
        local got
        local function grab(data) got = data end
        connect(g_game, { onParseStoreCreateProducts = grab })
        local ok, err = pcall(function()
            ProtocolGame.create():parseTestBuffer(b8(0xFC) .. bstr('Test') .. b32(0) .. b8(0) .. b8(0) .. bstr('') ..
                b16(2) .. bstr('First.') .. bstr('Second.') .. b16(1) .. bstr('Cape') .. b8(1) .. b32(12) .. b16(1) .. b32(5) ..
                b8(0) .. b8(1) .. b8(2) .. b16(0) .. b16(1) .. b8(0) .. b8(0) .. b8(3) .. b16(3288) ..
                b8(0) .. bstr('') .. b16(0) .. b32(0) .. b8(0) .. b16(0))
        end)
        disconnect(g_game, { onParseStoreCreateProducts = grab })
        assert(ok, err)
        local reasonsRead = got.offers[1].subOffers[1].disabledReasons
        eq(#reasonsRead, 2); eq(reasonsRead[1], 0); eq(reasonsRead[2], 1)
    end)

    step('gift: less than one packet of transferable coins', function()
        balances[ResourceTypes.COIN_TRANSFERRABLE] = 24
        store.transferPoints()
        eq(root:getChildById('storeWindow'), nil, 'gift window')
    end, 'so_5_gift')

    step('gift: the message, and the window with a packet', function()
        expectBox('Gifting not possible', "You don't have enough coins to gift.")
        balances[ResourceTypes.COIN_TRANSFERRABLE] = 25
        store.transferPoints()
        local window = root:getChildById('storeWindow')
        assert(window, 'gift window missing'); window:destroy()
    end)

    step('Portuguese', function()
        modules.client_locales.setLocale('pt')
        show({ name = 'Sun Sword', subOffers = { offer(1, 800, { state = 2, basePrice = 1000, validUntil = now + 5 * 86400,
            disabled = true, disabledReasons = { 1 } }), offer(2, 5) } }, reasons)
        assert(description()[1]:find('^Nem todas'), description()[1])
    end, 'so_6_pt')

    step('back to English', function() modules.client_locales.setLocale('en') end)

    step('restore', function()
        for name, fn in pairs(real) do g_game[name] = fn end
        signalcall(g_game.onGameEnd)
    end)

    local index = 0
    local function nextStep()
        index = index + 1
        local current = steps[index]
        if not current then
            finish()
            return
        end
        test(current.name, current.fn)
        if current.shot then
            scheduleEvent(function()
                g_app.doScreenshot(current.shot .. '.png')
                scheduleEvent(nextStep, 500)
            end, 800)
        else
            scheduleEvent(nextStep, 100)
        end
    end
    nextStep()
end

function init()
    scheduleEvent(function()
        local ok, err = pcall(run, function()
            g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
            scheduleEvent(function() g_app.exit() end, 300)
        end)
        if not ok then
            failed = failed + 1
            g_logger.info('LUATEST FAIL setup ' .. tostring(err))
            g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
            scheduleEvent(function() g_app.exit() end, 300)
        end
    end, 3000)
end

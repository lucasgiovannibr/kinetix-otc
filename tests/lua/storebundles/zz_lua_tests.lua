-- Bundles and states (New, Sale, Time, unavailable) of the Store, offline, with the bytes the Canary sends.
--   powershell -File tools\run_lua_tests.ps1 -Suite storebundles
-- Each result goes to the log as "LUATEST PASS|FAIL <name>". Nothing here talks to a game server.

local passed, failed = 0, 0

local function test(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        g_logger.info('LUATEST PASS ' .. name)
    else
        failed = failed + 1
        g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(err))
    end
end

local function eq(actual, expected, label)
    if actual ~= expected then
        error((label or 'value') .. ': expected ' .. tostring(expected) .. ', got ' .. tostring(actual), 2)
    end
end

local function receive(name)
    local bytes = STORE_PACKETS[name]:gsub('%x%x', function(h) return string.char(tonumber(h, 16)) end)
    ProtocolGame.create():parseTestBuffer(bytes)
end

local steps = {}
local function step(wait, fn) steps[#steps + 1] = { wait, fn } end

local function nextStep(index)
    local current = steps[index]
    if not current then
        g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
        scheduleEvent(function() g_app.exit() end, 300)
        return
    end
    local ok, err = pcall(current[2])
    if not ok then
        failed = failed + 1
        g_logger.info('LUATEST FAIL step ' .. index .. ' ' .. tostring(err))
    end
    scheduleEvent(function() nextStep(index + 1) end, current[1])
end

local function run()
    modules.client_locales.setLocale('en')
    local store = modules.game_store
    local ui = store.controllerShop.ui
    g_game.getLocalPlayer = function()
        return {
            isPremium = function() return true end,
            getName = function() return 'Tester' end,
            getLevel = function() return 500 end,
            getVocation = function() return 1 end,
            getResourceBalance = function() return 5000 end,
            getOutfit = function() return { type = 128, head = 10, body = 20, legs = 30, feet = 40 } end,
        }
    end
    g_game.isOnline = function() return true end
    for _, name in ipairs({ 'sendRequestStoreOfferById', 'sendRequestStoreHome', 'requestStoreOffers',
                            'sendRequestStoreSearch', 'buyStoreOffer' }) do
        g_game[name] = function() end
    end

    local list = ui.panelItem.listProduct
    local function find(from, name)
        for _, row in ipairs(from:getChildren()) do
            if row.product.name == name then return row end
        end
        error('product missing: ' .. name)
    end
    local function flagOf(row)
        return row.flag:isExplicitlyVisible() and row.flag:getImageSource():match('store%-flag%-(%a+)') or nil
    end
    local function choose(name)
        local row = find(list, name)
        list:focusChild(row)
        list:ensureChildVisible(row)
    end
    local function bundleNames()
        local names = {}
        for _, child in ipairs(ui.panelItem.descriptionPanel.descriptionScrollArea:getChildren()) do
            if child:getId() == 'bundleEntry' then names[#names + 1] = child:getChildById('name'):getText() end
        end
        return table.concat(names, ', ')
    end
    -- how many products the picture draws, all of them inside its box
    local function picturesOf(box)
        local grid = box:getChildById('bundlePicture')
        if not grid then return 0 end
        local area = box:getRect()
        for _, picture in ipairs(grid:getChildren()) do
            local rect = picture:getRect()
            local drawn = picture:getFirstChild()
            if drawn:getClassName() == 'UICreature' then
                local visible = drawn:getCreature():getExactSize(0, 0, 0, 0, 0) * drawn:getWidth() / 64
                assert(visible <= math.max(rect.width, 32) + 1, 'creature larger than its place: ' .. visible)
            end
            assert(rect.width > 0 and rect.x >= area.x and rect.y >= area.y
                and rect.x + rect.width <= area.x + area.width and rect.y + rect.height <= area.y + area.height, 'outside the box')
        end
        return grid:getChildCount()
    end
    local function shot(name)
        step(400, function() g_app.doScreenshot('wtest_bundles_' .. name .. '.png') end)
    end

    step(500, function()
        store.onStoreInit('http://127.0.0.1:8000/images/store/', 25)
        ui:show()
        ui:raise()
        receive('menu')
        receive('bundles')
    end)
    step(300, function()
        test('the flags of the four states', function()
            eq(flagOf(find(list, 'Frost Bundle')), 'new')
            eq(flagOf(find(list, 'Archer Bundle')), 'sale')
            eq(flagOf(find(list, 'Hunting Supplies Bundle')), 'expires')
            eq(flagOf(find(list, 'Winter Bundle')), nil)
        end)
        test('the products of a bundle are drawn together', function()
            eq(picturesOf(find(list, 'Frost Bundle').image), 3)
            eq(picturesOf(find(list, 'Winter Bundle').image), 4)
            eq(picturesOf(find(list, 'Potion Bundle').image), 2)
        end)
        choose('Frost Bundle')
    end)
    step(1200, function()
        test('the creatures fit after the sprites load', function()
            for _, name in ipairs({ 'Frost Bundle', 'Archer Bundle', 'Winter Bundle' }) do
                local box = find(list, name).image
                picturesOf(box)
                local outfit = box:getChildById('bundlePicture'):getFirstChild():getFirstChild()
                assert(outfit:getCreature():getExactSize(0, 0, 0, 0, 0) > 32, 'sprites not loaded')
                assert(outfit:getWidth() > 32, name .. ': outfit still reduced to half')
            end
        end)
        test('products of the bundle', function()
            eq(bundleNames(), 'Full Frost Tracer Outfit, Frostbringer, Ice Chandelier')
        end)
    end)
    shot('new')
    step(1200, function() choose('Archer Bundle') end)
    step(100, function()
        test('sale: price, old price and discount', function()
            local price = ui.panelItem.StackOffers:getFirstChild():getChildById('lblPrice')
            eq(price:getText(), '1,200')
            eq((price:getTooltip() or ''):sub(1, 4), '-20%')
        end)
    end)
    shot('sale')
    step(1200, function() choose('Winter Bundle') end)
    step(100, function()
        test('four products in the large picture', function() eq(picturesOf(ui.panelItem.image), 4) end)
    end)
    shot('four')
    step(600, function()
        ui.panelItem.StackOffers:getFirstChild():getChildById('btnBuy'):onClick()
        test('four products in the purchase confirmation', function()
            for _, child in ipairs(rootWidget:getChildren()) do
                if child:getChildById('dontShowAgain') then return eq(picturesOf(child.image), 4) end
            end
            error('no confirmation window')
        end)
    end)
    shot('confirm')
    step(300, function()
        for _, child in ipairs(rootWidget:getChildren()) do
            if child:getChildById('dontShowAgain') then child:destroy() end
        end
    end)
    step(1200, function() choose('Potion Bundle') end)
    shot('two')
    step(1200, function() choose('Hunting Supplies Bundle') end)
    step(100, function()
        test('supplies with amounts', function()
            eq(bundleNames(), '100x Great Health Potion, 100x Great Mana Potion, 5x Prey Wildcard')
        end)
    end)
    shot('timed')
    step(300, function()
        test('the menu of groups filters the page', function()
            ui.panelItem.comboBoxContainer.showAll:setCurrentOption('Supplies')
            eq(list:getChildCount(), 2)
            ui.panelItem.comboBoxContainer.showAll:setCurrentOption('Show All')
            eq(list:getChildCount(), 5)
        end)
    end)
    -- the sale ends with the page open: the server refuses the purchase and sends the page again
    step(300, function()
        choose('Archer Bundle')
        receive('saleended')
    end)
    step(300, function()
        test('end of the sale: warning, new price and the same product', function()
            eq(store.GameStore.hasStoreDialog(), true, 'warning')
            eq(list:getFocusedChild().product.name, 'Archer Bundle')
            eq(flagOf(find(list, 'Archer Bundle')), nil)
            eq(ui.panelItem.StackOffers:getFirstChild():getChildById('lblPrice'):getText(), '1,500')
        end)
    end)
    shot('saleended')
    step(300, function()
        for _, child in ipairs(rootWidget:getChildren()) do
            if child.ok and child.content then child:ok() end
        end
        test('the Store comes back after the warning', function() eq(ui:isVisible(), true) end)
    end)
    step(500, function() receive('potions') end)
    step(1200, function()
        choose('Great Mana Potion')
        test('each amount has its own state', function()
            local amounts = find(list, 'Great Mana Potion').offers
            eq(picturesOf(find(list, 'Great Mana Potion').image), 0, 'single product')
            eq(amounts[1].state, 1)
            eq(amounts[2].state, 2)
        end)
    end)
    shot('potions')
    for _, page in ipairs({ { 'mounts', 'Blazing Unicorn' }, { 'outfits', 'Full Dragon Knight Outfit' }, { 'decorations', 'Podium of Renown' } }) do
        if STORE_PACKETS[page[1]] then
            step(800, function() receive(page[1]) end)
            step(1200, function() choose(page[2]) end)
            shot(page[1])
        end
    end
    step(1500, function() receive('home') end)
    step(100, function()
        test('Home with bundles and states', function()
            local home = ui.HomePanel.HomeRecentlyAdded.HomeProductos
            eq(flagOf(find(home, 'Frost Bundle')), 'new')
            eq(flagOf(find(home, 'Archer Bundle')), 'sale')
            eq(flagOf(find(home, 'Full Dragon Knight Outfit')), 'expires')
        end)
    end)
    shot('home')
    nextStep(1)
end

function init()
    scheduleEvent(function()
        local ok, err = pcall(run)
        if not ok then
            g_logger.info('LUATEST FAIL setup ' .. tostring(err))
            g_logger.warning('LUATEST SUMMARY passed=0 failed=1')
            g_app.exit()
        end
    end, 3000)
end

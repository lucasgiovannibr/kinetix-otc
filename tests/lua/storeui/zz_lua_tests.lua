-- History, dialogs and states of the Store on the design system components, offline: fake player and packets.
--   powershell -File tools\run_lua_tests.ps1 -Suite storeui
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

local function colorOf(widget)
    return colortostring(widget:getColor()):lower():sub(1, 7)
end

local function run(finish)
    local store = modules.game_store
    assert(store, 'module not loaded')
    local root, ui = g_ui.getRootWidget(), store.controllerShop.ui
    local balances = { [ResourceTypes.COIN_NORMAL] = 2000, [ResourceTypes.COIN_TRANSFERRABLE] = 500,
                       [ResourceTypes.COSMETIC_TOKENS] = 5000 }
    local player = { getResourceBalance = function(_, resource) return balances[resource] or 0 end,
                     getOutfit = function() return { type = 128, head = 1, body = 2, legs = 3, feet = 4 } end }
    local real, calls = {}, {}
    local function fake(name, fn)
        real[name] = g_game[name]
        g_game[name] = fn or function(...) calls[#calls + 1] = { name, ... } end
    end
    fake('getLocalPlayer', function() return player end)
    fake('isOnline', function() return true end)
    for _, name in ipairs({ 'requestTransactionHistory', 'sendRequestStoreHome', 'requestStoreOffers',
                            'sendRequestStoreSearch', 'buyStoreOffer', 'transferCoins' }) do
        fake(name)
    end
    local function lastCall()
        return calls[#calls] or {}
    end

    local panel = ui.transferHistory
    local historyTable = panel.historyTable
    -- time, mode (1 gift, 2 refund), amount, coin, description, id, details
    local long = 'Purchased something with a really long name that does not fit the column at all'
    local history = {
        { 1700000000, 0, 1500, 1, 'Golden Armor', 71, 1 },
        { 1700000000, 0, -250, 0, long, 72, 0 },
        { 1700000000, 0, 0, 0, 'Free thing', 73, 0 },
        { 1700000000, 1, 30, 0, 'From a friend', 74, 0 },
        { 1700000000, 2, 30, 0, 'Given back', 75, 0 },
        { 1700000000, 0, -10, 3, 'Token thing', 76, 0 },
    }
    local function cell(row, column) return historyTable.rows[row]:getChildByIndex(column) end
    local function product(name, extra)
        local data = { name = name, itemId = 3288, subOffers = { { id = 1, price = 100, basePrice = 100, count = 1,
            state = 0, validUntil = 0, coinType = 1, disabled = false } } }
        for key, value in pairs(extra or {}) do data[key] = value end
        return data
    end
    local function show(name, extra)
        store.onParseStoreCreateProducts({ categoryName = 'Potions', offers = { product(name, extra) }, menuFilter = {} })
        ui.panelItem.listProduct:focusChild(ui.panelItem.listProduct:getFirstChild())
    end
    local function buy()
        local button = ui.panelItem.StackOffers:getFirstChild():getChildById('btnBuy')
        button.onClick(button)
    end
    -- "Buy" of the confirmation window
    local function confirm()
        local window = root:getChildById('storeConfirmWindow')
        assert(window, 'no confirmation window')
        window:getChildById('buy').onClick()
    end

    local steps = {}
    local function step(name, fn, shot, wait) steps[#steps + 1] = { name = name, fn = fn, shot = shot, wait = wait } end

    step('menu: texts of the official button', function()
        ui:show()
        ui:raise()
        store.onParseStoreGetCategories({ { name = 'Consumables', icons = { 'x.png' }, state = 0 },
            { name = 'Potions', parent = 'Consumables', icons = { 'x.png' }, state = 0 } })
        local home = ui.menuPanel.listCategory:getChildByIndex(1)
        eq(colorOf(home.Button), '#f4f4f4', 'chosen')
        eq(colorOf(ui.menuPanel.listCategory:getChildByIndex(2).Button), '#c0c0c0', 'not chosen')
    end)

    step('search only from 3 letters on', function()
        local field, button = ui.menuPanel.SearchEdit, ui.menuPanel.SearchButton
        field:setText('ab')
        eq(button:isEnabled(), false); eq(button.dither:isExplicitlyVisible(), true)
        local before = #calls
        store.search()
        eq(#calls, before, 'nothing asked'); eq(field:getText(), 'ab')
        field:setText('abc')
        eq(button:isEnabled(), true); eq(button.dither:isExplicitlyVisible(), false)
        store.search()
        eq(lastCall()[1], 'sendRequestStoreSearch'); eq(lastCall()[2], 'abc'); eq(field:getText(), '')
    end)

    step('token box follows the balance', function()
        store.initTokenBox()
        eq(ui.lblTokens:isExplicitlyVisible(), true); eq(ui.lblTokens:getText(), '5,000')
        eq(ui.lblTokens:getIconId(), 'CosmeticToken')
        balances[ResourceTypes.COSMETIC_TOKENS] = 7001
        store.onTokenBalanceChange(7001, 5000, ResourceTypes.COSMETIC_TOKENS)
        eq(ui.lblTokens:getText(), '7,001')
    end)

    step('history: amounts as in the 15.40 client', function()
        store.onParseStoreGetHistory(1, 3, history)
        eq(#historyTable.rows, #history); eq(historyTable.rows[1]:getHeight(), 15)
        local green, red, blue = '#44ad25', '#d33c3c', '#1872c3'
        local expected = {
            { '+1,500', green, '/images/icons/icon-tibiacointransferable' }, { '-250', red, '/images/icons/icon-tibiacoin' },
            { tr('Free'), green, '' }, { tr('Gift'), blue, '' }, { tr('Refund'), blue, '' },
            { '-10', red, '/images/icons/icon-cosmetic-token' },
        }
        for index, want in ipairs(expected) do
            local balance = cell(index, 2)
            eq(balance:getText(), want[1], 'text ' .. index); eq(colorOf(balance), want[2], 'colour ' .. index)
            eq(balance.coin:getImageSource(), want[3], 'coin ' .. index)
        end
    end, 'su_1_history')

    step('history: chosen row keeps the colour of the amount', function()
        eq(historyTable:getSelectedRow(), historyTable.rows[1], 'first row chosen')
        eq(colorOf(cell(1, 1)), '#f4f4f4'); eq(colorOf(cell(1, 2)), '#44ad25'); eq(colorOf(cell(1, 3)), '#f4f4f4')
        historyTable:selectRow(historyTable.rows[2])
        eq(colorOf(cell(1, 3)), '#c0c0c0'); eq(colorOf(cell(2, 3)), '#f4f4f4'); eq(colorOf(cell(2, 2)), '#d33c3c')
    end)

    step('history: long description, details and columns', function()
        local description = cell(2, 3)
        assert(description:getText():find('%.%.%.$'), 'not cut')
        assert(description:getTextSize().width <= description:getWidth() - 7, 'leaves the column')
        eq(cell(1, 4).button:isExplicitlyVisible(), true); eq(cell(2, 4).button:isExplicitlyVisible(), false)
        eq(cell(1, 1):getWidth(), 150); eq(cell(1, 2):getWidth(), 90); eq(cell(1, 4):getWidth(), 50)
        local right = cell(1, 4):getX() + 50
        eq(right, historyTable:getX() + historyTable:getWidth() - 1, 'the columns fill the table')
    end)

    step('history: pages', function()
        eq(panel.lblPage:getText(), tr('Page %d/%d', 2, 3))
        eq(panel.btnPrevPage:isExplicitlyVisible(), true); eq(panel.btnNextPage:isExplicitlyVisible(), true)
        store.requestTransactionHistory(1)
        eq(lastCall()[1], 'requestTransactionHistory'); eq(lastCall()[2], 2); eq(lastCall()[3], 26)
        store.requestTransactionHistory(-1)
        eq(lastCall()[2], 0)
        store.onParseStoreGetHistory(2, 3, {})
        eq(#historyTable.rows, 0); eq(panel.btnNextPage:isExplicitlyVisible(), false)
        local before = #calls
        store.requestTransactionHistory(1)
        eq(#calls, before, 'no page after the last')
        local full = {}
        for i = 1, 26 do full[i] = history[1] end
        store.onParseStoreGetHistory(0, 1, full)
        eq(historyTable.data.ownScrollBarWidget:isExplicitlyVisible(), false, 'a page fits without a bar')
    end)

    step('description: italic, light and unavailable texts', function()
        store.onParseStoreOfferDescriptions(1, '<i>Italic</i><br>Plain')
        show('Sun Sword')
        local lines = ui.panelItem.descriptionPanel.descriptionScrollArea:getChildren()
        eq(lines[1].text:getFont(), 'store-description-italic'); eq(colorOf(lines[2].text), '#f4f4f4')
        show('Too Dear', { subOffers = { { id = 1, price = 90000, basePrice = 90000, count = 1, state = 0, validUntil = 0,
            coinType = 1, disabled = false } } })
        eq(colorOf(ui.panelItem.descriptionPanel.descriptionScrollArea:getChildByIndex(1).text), '#d33c3c')
    end, 'su_2_unavailable')

    step('hireling: the buttons of the sex', function()
        show('Hireling Apprentice', { itemId = false, maleOutfitId = 1108, femaleOutfitId = 1107, configurable = true })
        local male, female = ui.panelItem.image:getChildById('male'), ui.panelItem.image:getChildById('female')
        eq(male:getImageSource(), '/game_store/images/button-gendermale-down')
        eq(female:getImageSource(), '/game_store/images/button-genderfemale-up')
        female.onClick(female)
        eq(male:getImageSource(), '/game_store/images/button-gendermale-up')
        eq(female:getImageSource(), '/game_store/images/button-genderfemale-down')
    end)

    step('customise hireling', function()
        buy()
        eq(lastCall()[1], 'buyStoreOffer'); eq(lastCall()[4], 0, 'asks the server first')
        signalcall(g_game.onRequestPurchaseData, 1, false, 3, {})
        local window = root:getChildById('customiseHirelingWindow')
        eq(window.buyButton:isEnabled(), false); eq(window.buyButton:getImageSource(), '/images/ui/buttons/button-grey-up')
        window.hirelingName:setText('Ana Maria')
        eq(window.buyButton:getImageSource(), '/images/ui/buttons/button-blue-up')
        signalcall(window.onEnter, window)
        confirm()
        eq(lastCall()[1], 'buyStoreOffer'); eq(lastCall()[4], 3, 'hireling'); eq(lastCall()[5], 'Ana Maria'); eq(lastCall()[6], 2, 'female')
    end)

    step('new name of the character', function()
        show('Character Name Change')
        buy()
        signalcall(g_game.onRequestPurchaseData, 1, false, 1, {})
        local window = root:getChildById('changeNameWindow')
        eq(window:getText(), tr('Enter New Character Name'))
        local before = #calls
        signalcall(window.onEnter, window)
        eq(#calls, before, 'an empty name buys nothing')
        window.newName:setText('Uther')
        window.okButton.onClick(window.okButton)
        eq(root:getChildById('changeNameWindow'), nil, 'closed')
        confirm()
        eq(lastCall()[1], 'buyStoreOffer'); eq(lastCall()[4], 1, 'name'); eq(lastCall()[5], 'Uther')
    end)

    step('gift: amount and recipient', function()
        store.transferPoints()
        local window = root:getChildById('storeWindow')
        eq(window.giftable:getText(), '500'); eq(window.amount:getText(), '25'); eq(window.buttonOk:isEnabled(), false)
        window.transferPointsText:setText('Uther'); window.amountBar:setValue(200)
        eq(window.amount:getText(), '200'); eq(window.buttonOk:isEnabled(), true)
        window.buttonOk.onClick(window.buttonOk)
        eq(lastCall()[1], 'transferCoins'); eq(lastCall()[2], 'Uther'); eq(lastCall()[3], 200)
    end)

    local chestFrames, success = {}, nil
    step('purchase: dragon and chest', function()
        store.onParseStoreGetPurchaseStatus('You have bought it.')
        success = root:getChildById('storePurchaseSuccessWindow')
        eq(success.message:getText(), 'You have bought it.'); eq(ui:isExplicitlyVisible(), false)
        eq(success.dragon:isPlaying(), true); eq(success.confirm.chest:isPlaying(), true)
        eq(success.dragon:getY() + 70, success:getY() + 2, '2 px over the frame')
    end, 'su_3_success')

    step('purchase: Enter opens the chest once', function()
        signalcall(success.onEnter, success)
        eq(success.confirm.chest:getImageSource(), '/game_store/images/purchase_animation')
        eq(success.confirm.chest:getFrame(), 0)
        signalcall(success.onEnter, success)
    end, nil, 2500)

    step('purchase: closes by itself and asks the page again', function()
        eq(root:getChildById('storePurchaseSuccessWindow'), nil, 'closed'); eq(ui:isExplicitlyVisible(), true)
        eq(lastCall()[1], 'requestStoreOffers'); eq(lastCall()[2], 'Potions')
        store.onParseStoreGetPurchaseStatus('Again.')
        local window = root:getChildById('storePurchaseSuccessWindow')
        signalcall(window.onEscape, window)
        eq(root:getChildById('storePurchaseSuccessWindow'), nil, 'Esc closes'); eq(ui:isExplicitlyVisible(), true)
    end)

    step('try on: search and colours', function()
        local window = store.createTryHirelingWindow('Banker', 1, { head = 1, body = 2, legs = 3, feet = 4 })
        eq(window.filterPanel:getText(), tr('Filter Outfits')); eq(window.outfitLabel:isChecked(), true)
        window.search:setText('drag')
        local shown = 0
        for _, child in ipairs(window.list:getChildren()) do
            shown = shown + (child:isExplicitlyVisible() and 1 or 0)
        end
        eq(shown, 1)
        window.search.clearButton.onClick(window.search.clearButton)
        eq(window.search:getText(), '')
        eq(window.head:isOn(), true); window.body.onClick(window.body)
        eq(window.head:isOn(), false); eq(window.body:isOn(), true)
        window:destroy()
    end)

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
            scheduleEvent(nextStep, current.wait or 100)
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

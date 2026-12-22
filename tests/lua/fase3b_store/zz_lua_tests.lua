-- Phase 3 part 2 (audit 2026-12-17), group "store": items 07-6, 07-7, 07-8, 06-12, 07-9, 07-10, 07-14 and the Main
-- Character Change of 01-14 (modules/game_store/purchasedata.lua).
--   powershell -File tools\run_lua_tests.ps1 -Suite fase3b_store
-- The packets read here are the bytes the new Canary writes:
--   0xCB  data/libs/gamestore/senders.lua:618 (sendTransactionDetails)
--   0xE1  data/libs/gamestore/senders.lua:560 (sendRequestPurchaseData); read by the C++ of group par_protocolo
--   0xDB  data/libs/gamestore/senders.lua:658 (sendHirelingNameChange)
-- and the packets sent are checked against what the Canary reads:
--   0xC9  data/libs/gamestore/parsers.lua:99 (parseGetTransactionDetails): u32
--   0xE8  data/libs/gamestore/parsers.lua:48 (parseGetOfferDescription): u32
--   0xE9  data/libs/gamestore/parsers.lua (parseStoreEvent): u8 event, u32 / string16 / u8 / u32
-- The choice of a dialog of 0xE1 goes in g_game.buyStoreOffer (0xFC): here the call is kept in "bought".
--   0xEC  data/libs/gamestore/parsers.lua:86 (parseSetHirelingName): string16, u32, u32
-- Each result goes to the log as "LUATEST PASS|FAIL|SKIP <name>". Nothing here talks to a real server.

local passed, failed, skipped = 0, 0, 0

local function report(name, ok, detail)
    if ok then
        passed = passed + 1
        g_logger.info('LUATEST PASS ' .. name)
    else
        failed = failed + 1
        g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(detail or ''))
    end
end

-- a step that cannot run yet returns SKIPPED (counted once, not as a pass)
local SKIPPED = {}
local function skip(name, why)
    skipped = skipped + 1
    g_logger.info('LUATEST SKIP ' .. name .. ' ' .. why)
    return SKIPPED
end

local function eq(actual, expected, label)
    if actual ~= expected then
        error((label or 'value') .. ': expected ' .. tostring(expected) .. ', got ' .. tostring(actual), 2)
    end
end

-- little-endian writers, as NetworkMessage of the Canary
local function b8(v) return string.char(v % 256) end
local function b16(v) return b8(v) .. b8(math.floor(v / 256)) end
local function b32(v)
    if v < 0 then v = v + 4294967296 end
    return b16(v % 65536) .. b16(math.floor(v / 65536))
end
local function b64(v)
    -- two's complement for negative values (add64 of the Canary)
    if v < 0 then
        local magnitude = -v
        local low = magnitude % 4294967296
        local high = math.floor(magnitude / 4294967296)
        low = (4294967296 - low) % 4294967296
        high = 4294967295 - high + (low == 0 and 1 or 0)
        return b32(low) .. b32(high % 4294967296)
    end
    return b32(v % 4294967296) .. b32(math.floor(v / 4294967296))
end
local function bstr(s) return b16(#s) .. s end

-- readers of what the client sent (OutputMessage:getBuffer starts at the opcode)
local function reader(buffer)
    local pos = 1
    local r = {}
    function r.u8() local v = buffer:byte(pos); pos = pos + 1; return v end
    function r.u16() local v = buffer:byte(pos) + buffer:byte(pos + 1) * 256; pos = pos + 2; return v end
    function r.u32() local v = r.u16(); return v + r.u16() * 65536 end
    function r.str() local n = r.u16(); local s = buffer:sub(pos, pos + n - 1); pos = pos + n; return s end
    function r.done() return pos > #buffer end
    return r
end

local bought = nil -- arguments of the last g_game.buyStoreOffer
local steps = {}
local function test(name, fn)
    steps[#steps + 1] = { name = name, fn = fn }
end

local store, PD
local sent = {}

local function parse(bytes)
    local protocol = ProtocolGame.create()
    protocol:parseTestBuffer(bytes)
end

local function lastSent()
    return sent[#sent]
end

local function child(window, id)
    local widget = window:recursiveGetChildById(id)
    assert(widget, 'no widget ' .. id)
    return widget
end

local function find(id)
    return rootWidget:recursiveGetChildById(id)
end

---------------------------------------------------------------------- 07-7 / 07-8 / 06-12: Transaction Details

local TRANSACTION = 3000000001 -- a u32 above 2^31: read and sent as unsigned

-- form 0 as senders.lua:618 writes it: u32 id, u8 0, u32 time, string16, string16, s32, u64, s64
local function form0(id, coins, piecePrice, gold)
    return b8(0xCB) .. b32(id) .. b8(0) .. b32(1765000000) .. bstr('Transferred via the Market') .. bstr('Fase Tres') ..
        b32(coins) .. b64(piecePrice) .. b64(gold)
end

local function gridRows(window)
    local rows = {}
    for _, row in ipairs(child(window, 'grid'):getChildren()) do
        rows[#rows + 1] = { label = row.label:getText(), value = row.value:getText(), coin = row.coin:isVisible() }
    end
    return rows
end

local function detailsTests()
    test('07-7: Details sends 0xC9 with the u32 of the row and opens the window waiting', function()
        sent = {}
        local window = PD.showTransactionDetails(TRANSACTION)
        local r = reader(lastSent())
        eq(r.u8(), 0xC9, 'opcode')
        eq(r.u32(), TRANSACTION, 'transaction id')
        eq(r.done(), true, 'nothing after the u32')
        eq(window:getText(), tr('Transaction Details'), 'caption (transaction_details_dialog_caption)')
        eq(child(window, 'waiting'):isVisible(), true, 'waiting state')
        eq(child(window, 'waitingHeadline').text:getText(), tr('Loading Data'), 'data_loading_wait')
        eq(child(window, 'grid'):isVisible(), false, 'no rows yet')
    end)

    test('07-8: 0xCB of another transaction is read and ignored', function()
        local window = PD.showTransactionDetails(TRANSACTION)
        parse(form0(TRANSACTION + 1, -25, 1000, 25000))
        eq(child(window, 'waiting'):isVisible(), true, 'still waiting')
    end)

    test('07-8: 0xCB form 0 (coins sold): the six rows of the official single transaction', function()
        local window = PD.showTransactionDetails(TRANSACTION)
        parse(form0(TRANSACTION, -25, 1000, 25000))
        eq(child(window, 'waiting'):isVisible(), false, 'waiting hidden')
        local rows = gridRows(window)
        eq(#rows, 6, 'rows')
        eq(rows[1].label, tr('Date:'))
        eq(rows[2].label, tr('Description:'))
        eq(rows[2].value, 'Transferred via the Market')
        eq(rows[3].label, tr('Character:'))
        eq(rows[3].value, 'Fase Tres')
        eq(rows[4].label, tr('Sold Tibia Coins:'), 'gold > 0: sold')
        eq(rows[4].value, '25')
        eq(rows[4].coin, true, 'coin icon')
        eq(rows[5].label, tr('Piece Price:'))
        eq(rows[5].value, '1,000')
        eq(rows[6].label, tr('Received Gold:'), 'gold > 0: received')
        eq(rows[6].value, '25,000')
        eq(child(window, 'historyRow'):isVisible(), false, 'no history in form 0')
    end)

    test('07-8: 0xCB form 0 (coins bought): "Purchased Tibia Coins" and "Spent Gold"', function()
        local window = PD.showTransactionDetails(TRANSACTION)
        parse(form0(TRANSACTION, 25, 1000, -25000))
        local rows = gridRows(window)
        eq(rows[4].label, tr('Purchased Tibia Coins:'))
        eq(rows[6].label, tr('Spent Gold:'))
        eq(rows[6].value, '25,000')
    end)

    test('07-8: 0xCB form 1 (offer sold in parts): rows, History and the table', function()
        local window = PD.showTransactionDetails(TRANSACTION)
        -- form 1 as senders.lua:618 writes it (the Canary does not send it yet: no part data in the database)
        local bytes = b8(0xCB) .. b32(TRANSACTION) .. b8(1) .. bstr('Fase Tres') .. b32(100) .. b32(60) .. b32(40) ..
            b64(5000) .. b64(300000) .. b16(2) ..
            b32(1765000000) .. bstr('Sold 60 coins') .. b8(1) .. b64(-60) ..
            b32(1765000100) .. bstr('Received gold') .. b8(0) .. b64(300000)
        parse(bytes)
        local rows = gridRows(window)
        eq(rows[1].label, tr('Character:'))
        eq(rows[2].label, tr('Total Offer:'))
        eq(rows[2].value, '100')
        eq(rows[3].label, tr('Piece Price:'))
        eq(rows[3].value, '5,000')
        eq(rows[4].label, tr('Received Gold:'))
        eq(rows[4].value, '300,000')
        eq(rows[5].label, tr('Sold Tibia Coins:'))
        eq(rows[5].value, '60')
        eq(rows[6].label, tr('Tibia Coins Still in Market:'))
        eq(rows[6].value, '40')
        eq(child(window, 'historyHeadline'):isVisible(), true, 'History headline')
        eq(child(window, 'historyHeadline').text:getText(), tr('History'))
        local historyTable = child(window, 'historyTable')
        eq(#historyTable.rows, 2, 'parts')
        eq(historyTable.rows[1]:getChildByIndex(3):getText(), '-60', 'negative s64 balance')
        eq(historyTable.rows[2]:getChildByIndex(3):getText(), '+300,000', 'gold balance')
    end)

    test('07-8: s64 and u64 of 0xCB keep their value (negative balance, large gold)', function()
        local big = 4000000000 * 1000 -- above 2^32
        local window = PD.showTransactionDetails(TRANSACTION)
        parse(form0(TRANSACTION, -1, big, -big))
        local rows = gridRows(window)
        eq(rows[5].value, store.GameStore.formatNumber(big), 'u64 piece price')
        eq(rows[6].label, tr('Spent Gold:'), 'negative s64')
        eq(rows[6].value, store.GameStore.formatNumber(big), 's64 magnitude')
    end)

    test('07-8: a Store error while loading closes the waiting window', function()
        local window = PD.showTransactionDetails(TRANSACTION)
        PD.onStoreError()
        eq(window:isDestroyed(), true, 'closed')
    end)

    test('07-7: Close closes the window', function()
        local window = PD.showTransactionDetails(TRANSACTION)
        child(window, 'closeButton'):onClick()
        eq(window:isDestroyed(), true, 'closed')
    end)
end

---------------------------------------------------------------------- 07-6 / 07-14: 0xE1 type 2 (World Transfer)

local OFFER = 65004

local function worldData(hindrances, worlds, express)
    -- the table the C++ reader pushes (protocolgameparse.cpp, push_luavalue of RequestPurchaseData)
    return { express = express or false, worlds = worlds or {}, hindrances = hindrances }
end

-- red skull, black skull, guild leader, house owner, Tibia Coin offers: true = the character has it
local ALL_MET = { false, false, false, false, false }

local function worldTransferTests()
    test('07-14: type 2 opens the World Transfer on page 1 with the 5 conditions', function()
        local window = PD.onRequestPurchaseData(OFFER, false, 2, worldData(ALL_MET))
        eq(window:getText(), tr('Set Up a Character World Transfer - Step %d of %d', 1, 2), 'caption')
        local conditions = child(window, 'conditions'):getChildren()
        eq(#conditions, 5, 'conditions')
        eq(conditions[1].text:getText(), tr('Your character has no red skull.'))
        eq(conditions[3].text:getText(), tr('Your character is no guild leader.'))
        eq(conditions[5].text:getText(), tr('You do not have any Tibia Coin auctions in the Market.'))
        eq(child(window, 'transferState'):getText(),
            tr('You fulfil all conditions for a Character World Transfer. Please select the game world to which you like to transfer.'))
        eq(child(window, 'worldRow'):isVisible(), true, 'world row while the transfer is possible')
        -- no world (the Canary of this server has one world only): Next stays off
        eq(child(window, 'nextButton'):isEnabled(), false, 'Next without a world')
        eq(child(window, 'backButton'):isVisible(), false, 'no Back on page 1')
        eq(child(window, 'notes'):isVisible(), false, 'notes only on page 2')
    end)

    test('07-14: a condition not met says so and hides the world row', function()
        local window = PD.onRequestPurchaseData(OFFER, false, 2, worldData({ false, false, false, true, false },
            { { name = 'Antica', premiumOnly = false, locked = false, pvpType = 0 } }))
        local conditions = child(window, 'conditions'):getChildren()
        eq(conditions[4].text:getText(), tr('You need to move out of your house.'))
        eq(child(window, 'transferState'):getText(),
            tr('You cannot move this character to another game world. Make sure to fulfil all conditions listed above.'))
        eq(child(window, 'worldRow'):isVisible(), false, 'world row hidden')
        eq(child(window, 'nextButton'):isEnabled(), false, 'Next off')
    end)

    test('07-14: express caption, world names and the locked explanation', function()
        local window = PD.onRequestPurchaseData(OFFER, false, 2, worldData(ALL_MET, {
            { name = 'Antica', premiumOnly = true, locked = true, pvpType = 0 },
            { name = 'Secura', premiumOnly = false, locked = false, pvpType = 1 },
        }, true))
        eq(window:getText(), tr('Set Up an Express Character World Transfer - Step %d of %d', 1, 2), 'express caption')
        local box = child(window, 'worldBox')
        eq(box:getText(), 'Antica (' .. tr('Open PvP') .. ', ' .. tr('Premium only, locked') .. ')', 'first world')
        eq(child(window, 'lockedExplanation'):getOpacity(), 1, 'locked explanation shown')
        box:setCurrentOption('Secura (' .. tr('Optional PvP') .. ')')
        eq(child(window, 'lockedExplanation'):getOpacity(), 0, 'not locked')
    end)

    test('07-14 / 07-10: page 2, the checkbox unlocks Buy Now, which sends 0xFC type 2 + the world', function()
        local window = PD.onRequestPurchaseData(OFFER, true, 2, worldData(ALL_MET, {
            { name = 'Secura', premiumOnly = false, locked = false, pvpType = 1 } }))
        eq(child(window, 'nextButton'):isEnabled(), true, 'Next with a world')
        child(window, 'nextButton'):onClick()
        eq(window:getText(), tr('Set Up a Character World Transfer - Step %d of %d', 2, 2), 'page 2 caption')
        eq(child(window, 'conditions'):isVisible(), false, 'conditions hidden')
        eq(#child(window, 'notes'):getChildren(), 6, 'six notes')
        eq(child(window, 'notes'):getChildren()[6].text:isOn(), true, 'departure note in MessageWarning')
        local buy = child(window, 'buyButton')
        eq(buy:getText(), tr('Buy Now'))
        eq(buy:isEnabled(), false, 'Buy Now off before the checkbox')
        child(window, 'finalCheck'):setChecked(true)
        eq(buy:isEnabled(), true, 'Buy Now on')
        sent = {}
        bought = nil
        buy:onClick()
        eq(#sent, 0, 'no 0xE9')
        eq(bought[1], OFFER, 'offer'); eq(bought[2], true, 'cosmetic tokens'); eq(bought[3], 2, 'type')
        eq(bought[4], 'Secura', 'world name')
        eq(window:isDestroyed(), true, 'closed')
    end)

    test('07-14 / 07-10: Back returns to page 1; Cancel sends nothing', function()
        local window = PD.onRequestPurchaseData(OFFER, false, 2, worldData(ALL_MET, {
            { name = 'Secura', premiumOnly = false, locked = false, pvpType = 1 } }))
        child(window, 'nextButton'):onClick()
        child(window, 'backButton'):onClick()
        eq(child(window, 'conditions'):isVisible(), true, 'page 1 again')
        sent = {}
        bought = nil
        child(window, 'cancelButton'):onClick()
        eq(#sent, 0, 'nothing sent'); eq(bought, nil, 'nothing bought')
    end)

    test('07-6: 0xE1 type 2 bytes of the Canary reach the dialog (C++ reader)', function()
        -- senders.lua:560: u32 offer, bool 0, u8 2, bool express, u8 n x {string16, bool, bool, u8}, 5 bools
        local bytes = b8(0xE1) .. b32(OFFER) .. b8(0) .. b8(2) .. b8(0) .. b8(1) ..
            bstr('Secura') .. b8(1) .. b8(0) .. b8(1) .. b8(1) .. b8(0) .. b8(0) .. b8(0) .. b8(0)
        local got
        local function capture(offerId, flag, purchaseType, data) got = { offerId, purchaseType, data } end
        connect(g_game, { onRequestPurchaseData = capture })
        parse(bytes)
        disconnect(g_game, { onRequestPurchaseData = capture })
        if not got then
            return skip('07-6: C++ reader', 'g_game.onRequestPurchaseData not emitted (C++ of par_protocolo not built yet)')
        end
        eq(got[1], OFFER, 'offer')
        eq(got[2], 2, 'type')
        eq(#got[3].worlds, 1, 'worlds')
        eq(got[3].worlds[1].name, 'Secura')
        eq(got[3].worlds[1].premiumOnly, true)
        eq(got[3].worlds[1].pvpType, 1)
        eq(got[3].hindrances[1], true, 'red skull')
        eq(child(find('worldTransferWindow'), 'conditions'):getChildren()[1].text:getText(),
            tr("You need to wait until your character's red skull is gone."), 'dialog of the event')
    end)
end

---------------------------------------------------------------------- 01-14 / 07-6: 0xE1 type 4 (Main Character Change)

local MCC_OFFER = 65005

local function mainCharacterTests()
    test('01-14: type 4 opens "Select your new main character" with the table and Buy Now off', function()
        local window = PD.onRequestPurchaseData(MCC_OFFER, false, 4, { characters = {
            { name = 'Alpha', world = 'Canary', vocation = 'Knight', level = 120 },
            { name = 'Beta', world = 'Canary', vocation = 'Druid', level = 8 } } })
        eq(window:getText(), tr('Select your new main character'), 'caption')
        local tableView = child(window, 'characterTable')
        eq(tableView:isVisible(), true, 'table')
        eq(child(window, 'emptyText'):isVisible(), false, 'no empty text')
        local buy = child(window, 'buyButton')
        eq(buy:isEnabled(), false, 'nothing chosen at first')
        local rows = tableView.rows
        eq(#rows, 2, 'rows')
        tableView:selectRow(rows[2])
        eq(buy:isEnabled(), true, 'Buy Now after choosing')
        bought = nil
        buy:onClick()
        eq(bought[1], MCC_OFFER, 'offer'); eq(bought[2], false, 'coins'); eq(bought[3], 4, 'type')
        eq(bought[4], 'Beta', 'character')
        eq(window:isDestroyed(), true, 'closed')
    end)

    test('01-14: no character: only the official text, no Buy Now', function()
        local window = PD.onRequestPurchaseData(MCC_OFFER, false, 4, { characters = {} })
        eq(child(window, 'characterTable'):isVisible(), false, 'no table')
        eq(child(window, 'emptyText'):getText(),
            tr("You don't have a character which you could choose as new main character."))
        eq(child(window, 'emptyText'):isVisible(), true)
        eq(child(window, 'buyButton'):isVisible(), false, 'no Buy Now')
        sent = {}
        child(window, 'cancelButton'):onClick()
        eq(#sent, 0, 'nothing sent')
    end)
end

---------------------------------------------------------------------- 07-6 / 07-10: type 6 and types 1/3

local function otherTypeTests()
    test('07-6: type 6 shows the text; Ok sends 0xFC type 6, Cancel sends nothing', function()
        local window = PD.onRequestPurchaseData(77, false, 6, { text = 'Confirm this purchase?' })
        assert(window and not window:isDestroyed(), 'no dialog')
        bought = nil
        signalcall(window.onEnter, window)
        eq(bought[1], 77, 'offer'); eq(bought[3], 6, 'type')

        window = PD.onRequestPurchaseData(78, false, 6, { text = 'Confirm this purchase?' })
        sent, bought = {}, nil
        signalcall(window.onEscape, window)
        eq(#sent, 0, 'nothing sent'); eq(bought, nil, 'nothing bought')
    end)

    test('07-6: type 1 asks the name of the character and type 3 the name and the sex of the hireling', function()
        local window = PD.onRequestPurchaseData(65002, false, 1, {})
        eq(window:getId(), 'changeNameWindow', 'type 1')
        window.newName:setText('Uther')
        bought = nil
        signalcall(window.onEnter, window)
        eq(bought[1], 65002, 'offer'); eq(bought[3], 1, 'type'); eq(bought[4], 'Uther', 'name')

        window = PD.onRequestPurchaseData(25440, false, 3, {})
        eq(window:getId(), 'customiseHirelingWindow', 'type 3')
        window.hirelingName:setText('Ana Maria')
        window.hirelingSex:setCurrentOptionByData(2)
        signalcall(window.onEnter, window)
        eq(bought[1], 25440, 'offer'); eq(bought[3], 3, 'type'); eq(bought[4], 'Ana Maria', 'name'); eq(bought[5], 2, 'sex')
    end)

    test('07-10: 0xE9 reports the offers seen, the order and the time open', function()
        sent = {}
        PD.watchOffers({ 11, 12 })
        eq(#sent, 0, 'only after 2 seconds or a purchase')
        PD.reportViewedOffers()
        PD.reportViewedOffers()
        eq(#sent, 2, 'once per offer')
        local r = reader(sent[1])
        eq(r.u8(), 0xE9, 'opcode'); eq(r.u8(), 0, 'viewed'); eq(r.u32(), 11, 'offer'); eq(r.done(), true)
        PD.sendStoreEvent(PD.Events.SORT_ORDER, 2)
        r = reader(lastSent())
        r.u8()
        eq(r.u8(), 2, 'order'); eq(r.u8(), 2, 'alphabetically'); eq(r.done(), true)
        PD.onStoreOpened()
        PD.onStoreClosed()
        r = reader(lastSent())
        r.u8()
        eq(r.u8(), 3, 'time open'); eq(r.u32() < 60, true, 'seconds'); eq(r.done(), true)
    end)
end

---------------------------------------------------------------------- 07-9: hireling name (0xDB / 0xEC)

local function hirelingTests()
    test('07-9: 0xDB opens "Hireling Name Change"; Ok sends 0xEC with the name and both u32', function()
        -- senders.lua:658: u32 offer, u32 hireling
        parse(b8(0xDB) .. b32(25438) .. b32(4000000000))
        local window = find('changeNameWindow')
        assert(window, 'no dialog')
        eq(window:getText(), tr('Hireling Name Change'), 'request_hireling_name_change_caption')
        eq(window:getChildById('description'):getText(), tr('Please enter the new name for your hireling:'))
        local ok = window:getChildById('okButton')
        eq(ok:isEnabled(), false, 'Ok off without a name')
        window:getChildById('newName'):setText('  Rufus  ')
        eq(ok:isEnabled(), true, 'Ok on')
        sent = {}
        ok:onClick()
        local r = reader(lastSent())
        eq(r.u8(), 0xEC, 'opcode')
        eq(r.str(), 'Rufus', 'name (trimmed)')
        eq(r.u32(), 25438, 'first u32')
        eq(r.u32(), 4000000000, 'second u32')
        eq(r.done(), true, 'end')
        eq(window:isDestroyed(), true, 'closed')
    end)
end

---------------------------------------------------------------------- 07-10: 0xE8

local function descriptionTests()
    test('07-10: an offer without description sends 0xE8 once', function()
        sent = {}
        eq(PD.requestOfferDescription(4242) ~= false, true, 'sent')
        local r = reader(lastSent())
        eq(r.u8(), 0xE8)
        eq(r.u32(), 4242)
        eq(r.done(), true)
        local count = #sent
        PD.requestOfferDescription(4242)
        eq(#sent, count, 'not asked again')
    end)
end

---------------------------------------------------------------------- run

local realGetProtocolGame, realIsOnline, realGetCharacterName, realBuy

local function setup()
    g_game.setClientVersion(g_game.getFixedClientVersion())
    g_game.setProtocolVersion(1540)
    modules.client_locales.setLocale('en')
    store = modules.game_store
    assert(store and store.PurchaseData, 'game_store / purchasedata not loaded')
    PD = store.PurchaseData
    realGetProtocolGame, realIsOnline, realGetCharacterName = g_game.getProtocolGame, g_game.isOnline, g_game.getCharacterName
    g_game.getProtocolGame = function()
        return { send = function(_, out) sent[#sent + 1] = out:getBuffer() end }
    end
    g_game.isOnline = function() return true end
    realBuy = g_game.buyStoreOffer
    g_game.buyStoreOffer = function(...) bought = { ... } end
    g_game.getCharacterName = function() return 'Fase Tres' end

    detailsTests()
    worldTransferTests()
    mainCharacterTests()
    otherTypeTests()
    hirelingTests()
    descriptionTests()
end

local function finish()
    pcall(function() PD.closeAll() end)
    pcall(function() store.controllerShop.ui:hide() end)
    if realGetProtocolGame then
        g_game.getProtocolGame, g_game.isOnline, g_game.getCharacterName = realGetProtocolGame, realIsOnline,
            realGetCharacterName
        g_game.buyStoreOffer = realBuy
    end
    g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d skipped=%d', passed, failed, skipped))
    scheduleEvent(function() g_app.exit() end, 300)
end

local function runStep(index)
    local step = steps[index]
    if not step then
        return finish()
    end
    local ok, err = pcall(step.fn)
    if not (ok and err == SKIPPED) then
        report(step.name, ok, err)
    end
    pcall(function() PD.closeAll() end)
    scheduleEvent(function() runStep(index + 1) end, 10)
end

function init()
    scheduleEvent(function()
        local ok, err = pcall(setup)
        if not ok then
            failed = failed + 1
            g_logger.info('LUATEST FAIL setup ' .. tostring(err))
            return finish()
        end
        runStep(1)
    end, 3000)
end

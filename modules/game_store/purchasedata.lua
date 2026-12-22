-- Store packets and dialogs of 15.40 that game_store.lua does not cover:
--   0xC9 GETTRANSACTIONDETAILS (sent) and 0xCB TRANSACTIONDETAILS (read): the "Details" of a history row
--     (MarketCoinTransactionDetails.qml, both forms);
--   0xE1 REQUESTPURCHASEDATA (C++ reader, event g_game.onRequestPurchaseData): type 2 opens the Character World
--     Transfer (CharacterWorldTransferDialog.qml), type 4 the Main Character Change (MainCharacterChangeDialog.qml),
--     type 6 a text to confirm ("Attention"), types 1 and 3 the name of the character and the hireling;
--     their answer is a second 0xFC (g_game.buyStoreOffer) with the type and the choice;
--   0xE9 STOREEVENT (sent): the offers seen, the order chosen and how long the Store was open;
--   0xDB HIRELING_NAMECHANGE (read) and 0xEC SETHIRELINGNAME (sent): the new name of a hireling;
--   0xE8 GETOFFERDESCRIPTION (sent): the description of an offer that came without one.
-- The server side is in the Canary: data/libs/gamestore/parsers.lua and senders.lua.

PurchaseData = {}

local OPCODE_GET_TRANSACTION_DETAILS = 0xC9 -- client -> server
local OPCODE_TRANSACTION_DETAILS = 0xCB -- server -> client
local OPCODE_HIRELING_NAME_CHANGE = 0xDB -- server -> client
local OPCODE_GET_OFFER_DESCRIPTION = 0xE8 -- client -> server
local OPCODE_STORE_EVENT = 0xE9 -- client -> server
local OPCODE_SET_HIRELING_NAME = 0xEC -- client -> server

-- 0xE1 types (15.40 client.exe 14066f4e0, 14058ab60); 1 and 3 carry no data
PurchaseData.Types = {
    NAME_CHANGE = 1,
    WORLD_TRANSFER = 2,
    HIRELING = 3,
    MAIN_CHARACTER_CHANGE = 4,
    TEXT = 6,
}

-- 0xE9: how the Store is used, for the statistics of the server; nothing comes back. 15.40 (client.exe 140686700,
-- 140588fa0, 1405891e0, 1405892d0, 1404df120, 1404da4d0): u8 event, then the value
PurchaseData.Events = {
    OFFER_VIEWED = 0, -- u32 offer: the product stayed chosen for 2 seconds, or was bought before that
    TEXT = 1, -- string16: no use of it in the client.exe
    SORT_ORDER = 2, -- u8: 1 most popular, 2 alphabetically, 3 newest
    OPEN_TIME = 3, -- u32: seconds the Store was open, when it closes
}

-- 0xFC types that answer the dialogs of 0xE1
local BUY_WORLD_TRANSFER, BUY_MAIN_CHARACTER, BUY_CONFIRMED = 2, 4, 6

-- 0xCB currency of a part of the history (client.exe 141e761b8): 0 TIBIA_COINS, 1 GOLD
PurchaseData.CURRENCY_TIBIA_COINS = 0

-- texts of the conditions of the Character World Transfer (client.en.qm), {met, not met}, in the order of the 5
-- hindrances of 0xE1 type 2 (client.exe 1403771c0)
PurchaseData.WORLD_TRANSFER_CONDITIONS = {
    { 'Your character has no red skull.', "You need to wait until your character's red skull is gone." },
    { 'Your character has no black skull.', "You need to wait until your character's black skull is gone." },
    { 'Your character is no guild leader.', 'You need to resign from your post as a guild leader.' },
    { 'Your character does not own a house.', 'You need to move out of your house.' },
    { 'You do not have any Tibia Coin auctions in the Market.', 'You need to cancel all Tibia Coin auctions in the Market.' },
}

-- notes of page 2 (CharacterWorldTransferDialog.qml), client.en.qm
local WORLD_TRANSFER_NOTES = {
    'If you are a member of a guild, you will be removed from the guild once your character has been transferred. Make sure to pick up all your items from the guild hall or they will remain with the guild.',
    'In case you are married, you will be divorced as soon as your character has been transferred.',
    'A pending bid on a house or a pending house transfer will be cancelled.',
    'All of your open Market offers will be cancelled. The items will be sent to your Inbox.',
    'Make sure to select a game world located near your own home. Otherwise you might experience connection problems.',
    'If you are ready for the transfer, sail to Travora and ask NPC Sharon to teleport you to the transfer platform. If you log out there, the Character World Transfer will be initiated at the next server save.',
}
-- the last note is orange in the official text (<font color='#FF9854'>)
local WORLD_TRANSFER_WARNING_NOTE = 6

-- names of the PvP types (world_pvp_*), enum of client.exe 141e74f70
local PVP_TYPE_NAMES = { [0] = 'Open PvP', 'Optional PvP', 'Hardcore PvP', 'Retro Open PvP', 'Retro Hardcore PvP' }

local transactionWindow = nil
local transactionRequested = nil -- id asked by 0xC9, waiting for 0xCB
local worldTransferWindow = nil
local mainCharacterWindow = nil
local textPurchaseWindow = nil
local hirelingNameWindow = nil
local askedDescriptions = {} -- offers already asked by 0xE8 in this session

-- -------------------------------------------------------------------------------------------- packets

local function send(opcode, write)
    local protocol = g_game.getProtocolGame()
    if not protocol or not g_game.isOnline() then
        return false
    end
    local msg = OutputMessage.create()
    msg:addU8(opcode)
    write(msg)
    protocol:send(msg)
    return true
end

-- 0xC9, 15.40 (client.exe 140684d70): u32 transaction (the id of the row in 0xFD)
function PurchaseData.sendGetTransactionDetails(transactionId)
    return send(OPCODE_GET_TRANSACTION_DETAILS, function(msg)
        msg:addU32(transactionId)
    end)
end

-- 0xE8, 15.40 (client.exe 140684d70): u32 offer
function PurchaseData.sendGetOfferDescription(offerId)
    return send(OPCODE_GET_OFFER_DESCRIPTION, function(msg)
        msg:addU32(offerId)
    end)
end

-- 0xE9, 15.40 (client.exe 140686700): u8 event, then u32 (0 and 3), string16 (1) or u8 (2)
function PurchaseData.sendStoreEvent(event, value)
    return send(OPCODE_STORE_EVENT, function(msg)
        msg:addU8(event)
        if event == PurchaseData.Events.TEXT then
            msg:addString(value or '')
        elseif event == PurchaseData.Events.SORT_ORDER then
            msg:addU8(value or 0)
        else
            msg:addU32(value or 0)
        end
    end)
end

-- 0xEC, 15.40 (client.exe 140685820): string16 name, u32, u32 (the two u32 received in 0xDB)
function PurchaseData.sendSetHirelingName(name, first, second)
    return send(OPCODE_SET_HIRELING_NAME, function(msg)
        msg:addString(name)
        msg:addU32(first)
        msg:addU32(second)
    end)
end

local TWO_32 = 4294967296

local function readS32(msg)
    local value = msg:getU32()
    if value >= 2147483648 then
        value = value - TWO_32
    end
    return value
end

-- 64-bit values as two u32 (low first): exact up to 2^53, as Lua numbers are
local function readU64(msg)
    local low = msg:getU32()
    local high = msg:getU32()
    return high * TWO_32 + low
end

local function readS64(msg)
    local low = msg:getU32()
    local high = msg:getU32()
    if high >= 2147483648 then
        high = high - TWO_32
    end
    return high * TWO_32 + low
end

-- 0xCB, 15.40 (client.exe 140664030): u32 transaction, u8 form.
--   form 0: u32 date, string16 description, string16 character, s32 coins, u64 piece price, s64 gold
--   form 1: string16 character, u32 total, u32 sold, u32 still in the Market, u64 piece price, u64 received gold,
--           u16 n x {u32 date, string16 description, u8 currency, s64 balance}
-- The fields are the properties of the dialog (14058b8b0): a sale has negative coins and positive gold.
function PurchaseData.parseTransactionDetails(msg)
    local details = { transactionId = msg:getU32(), form = msg:getU8() }
    if details.form == 0 then
        details.date = msg:getU32()
        details.description = msg:getString()
        details.character = msg:getString()
        details.coins = readS32(msg)
        details.piecePrice = readU64(msg)
        details.gold = readS64(msg)
    elseif details.form == 1 then
        details.character = msg:getString()
        details.totalCoins = msg:getU32()
        details.soldCoins = msg:getU32()
        details.coinsInMarket = msg:getU32()
        details.piecePrice = readU64(msg)
        details.receivedGold = readU64(msg)
        details.parts = {}
        for i = 1, msg:getU16() do
            details.parts[i] = {
                date = msg:getU32(),
                description = msg:getString(),
                currency = msg:getU8(),
                balance = readS64(msg),
            }
        end
    end
    return details
end

-- 0xDB, 15.40 (client.exe 1406630f0): u32, u32. The client only keeps them and sends them back in 0xEC; the meaning
-- (here the offer and the hireling) is of the server.
function PurchaseData.parseHirelingNameChange(msg)
    return msg:getU32(), msg:getU32()
end

-- -------------------------------------------------------------------------------------------- helpers

local function closeWindow(window)
    if window and not window:isDestroyed() then
        window:destroy()
    end
end

-- label in TibiaText "Dialog" and value in "White", read from the design system styles (no hex here)
local function whiteText(widget, label, value)
    local white = g_ui.getStyle('TibiaTextWhite').color
    widget:parseColoredText(label .. '[color=' .. white .. ']' .. value .. '[/color]', g_ui.getStyle('TibiaText').color)
end

-- a row of an icon (or bullet) and a wrapped text grows with the lines of its text
local function followTextHeight(row)
    row.text.onGeometryChange = function(text)
        row:setHeight(math.max(13, text:getHeight()))
    end
    row:setHeight(math.max(13, row.text:getHeight()))
end

local function formatNumber(value)
    return GameStore.formatNumber(value)
end

-- -------------------------------------------------------------------------------------------- Transaction Details

local function getGrid()
    return transactionWindow and transactionWindow:recursiveGetChildById('grid')
end

-- the 6 rows of the GridLayout: labels in the first column, values 10 px after the widest label
local function fillGrid(rows)
    local grid = getGrid()
    grid:destroyChildren()
    -- width of the content of the dialog (the grid may still be hidden, without a width of its own)
    local available = transactionWindow:getWidth() - transactionWindow:getPaddingLeft() - transactionWindow:getPaddingRight()
    local widest = 0
    local widgets = {}
    for i, row in ipairs(rows) do
        local widget = g_ui.createWidget('StoreDetailsRow', grid)
        widget:addAnchor(AnchorTop, 'parent', AnchorTop)
        widget:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        widget:setWidth(available)
        widget:setMarginTop((i - 1) * 19) -- rows of 14, rowSpacing 5
        widget.label:setText(tr(row.label))
        widest = math.max(widest, widget.label:getWidth())
        widget.value:setText(row.value)
        if row.icon then
            widget.coin:setImageSource(row.icon)
            widget.coin:setVisible(true)
        end
        widgets[i] = widget
    end
    -- the grid is centred (Layout.alignment AlignHCenter): first column, columnSpacing 10, widest value + icon
    local widestValue = 0
    for _, widget in ipairs(widgets) do
        widget.value:setMarginLeft(widest + 10)
        local valueWidth = widget.value:getWidth()
        if widget.coin:isVisible() then
            valueWidth = valueWidth + 5 + widget.coin:getWidth()
        end
        widestValue = math.max(widestValue, valueWidth)
    end
    -- the stack of the dialog sets the grid across the whole width; the rows move to the centre instead
    local width = widest + 10 + widestValue
    local offset = math.max(0, math.floor((available - width) / 2))
    for _, widget in ipairs(widgets) do
        widget:setMarginLeft(offset)
        widget:setWidth(available - offset)
    end
    return widgets
end

local COIN_ICON = '/images/icons/icon-tibiacointransferable'
local GOLD_ICON = '/images/icons/icon-goldcoin'

-- TibiaBalanceTextWithIcon.qml shows Math.abs(value); the label already says if it was sold or bought
local function amount(value)
    return formatNumber(math.abs(value or 0))
end

function PurchaseData.fillTransactionDetails(details)
    if not transactionWindow or transactionWindow:isDestroyed() then
        return false
    end
    local window = transactionWindow
    local waiting = window:recursiveGetChildById('waiting')
    local grid = getGrid()
    local headline = window:recursiveGetChildById('historyHeadline')
    local historyRow = window:recursiveGetChildById('historyRow')
    waiting:setVisible(false)
    grid:setVisible(true)

    if details.form == 0 then
        local gold = details.gold or 0
        fillGrid({
            { label = 'Date:', value = GameStore.convertTimestamp(details.date) },
            { label = 'Description:', value = trServer(details.description) },
            { label = 'Character:', value = details.character },
            { label = gold < 0 and 'Purchased Tibia Coins:' or 'Sold Tibia Coins:', value = amount(details.coins), icon = COIN_ICON },
            { label = 'Piece Price:', value = amount(details.piecePrice), icon = GOLD_ICON },
            { label = gold > 0 and 'Received Gold:' or 'Spent Gold:', value = amount(gold), icon = GOLD_ICON },
        })
        headline:setVisible(false)
        historyRow:setVisible(false)
        return true
    end

    fillGrid({
        { label = 'Character:', value = details.character },
        { label = 'Total Offer:', value = amount(details.totalCoins), icon = COIN_ICON },
        { label = 'Piece Price:', value = amount(details.piecePrice), icon = GOLD_ICON },
        { label = 'Received Gold:', value = amount(details.receivedGold), icon = GOLD_ICON },
        { label = 'Sold Tibia Coins:', value = amount(details.soldCoins), icon = COIN_ICON },
        { label = 'Tibia Coins Still in Market:', value = amount(details.coinsInMarket), icon = COIN_ICON },
    })
    headline.text:setText(tr('History'))
    headline:setVisible(true)
    historyRow:setVisible(true)

    local historyTable = historyRow.historyTable
    historyTable:clearData()
    historyTable:setColumns({
        { text = tr('Date'), width = 150 },
        { text = tr('Description') },
        { text = tr('Balance'), width = 90, align = AlignRight },
    })
    for _, part in ipairs(details.parts or {}) do
        -- same balance cells as the Store history: colour by sign, "+" before a gain, coin or gold after it
        local balance = part.balance or 0
        local row = historyTable:addRow({
            GameStore.convertTimestamp(part.date),
            trServer(part.description),
            { text = (balance > 0 and '+' or '') .. formatNumber(balance),
              style = balance < 0 and 'StoreHistoryBalanceNegative' or 'StoreHistoryBalancePositive' },
        })
        local balanceCell = row:getChildByIndex(3)
        balanceCell.coin:setImageSource(part.currency == PurchaseData.CURRENCY_TIBIA_COINS and COIN_ICON or GOLD_ICON)
        balanceCell:setTextOffset({ x = -22, y = 0 })
    end
    return true
end

-- "Details" of a history row: the window opens waiting (data_loading_wait) and 0xC9 asks for the data
function PurchaseData.showTransactionDetails(transactionId)
    closeWindow(transactionWindow)
    local window = g_ui.displayUI('style/transactiondetails')
    transactionWindow = window
    transactionRequested = transactionId
    local waitingHeadline = window:recursiveGetChildById('waitingHeadline')
    waitingHeadline.text:setText(tr('Loading Data'))

    local function close()
        transactionRequested = nil
        closeWindow(window)
    end
    window:recursiveGetChildById('closeButton').onClick = close
    window.onEscape = close
    window.onEnter = function() end -- onReturnPressedFunction does nothing in the official dialog
    GameStore.openOverStore(window)
    PurchaseData.sendGetTransactionDetails(transactionId)
    return window
end

-- 0xE0 while the details are loading: the server has none for that row (the error message is shown by game_store)
function PurchaseData.onStoreError()
    if transactionRequested ~= nil then
        transactionRequested = nil
        closeWindow(transactionWindow)
        transactionWindow = nil
    end
end

local function onTransactionDetails(protocol, msg)
    local details = PurchaseData.parseTransactionDetails(msg)
    if transactionRequested ~= nil and transactionRequested == details.transactionId then
        transactionRequested = nil
        PurchaseData.fillTransactionDetails(details)
    end
    return true
end

-- -------------------------------------------------------------------------------------------- World Transfer

local function worldLabel(world)
    local pvp = tr(PVP_TYPE_NAMES[world.pvpType or 0] or PVP_TYPE_NAMES[0])
    local extra
    if world.premiumOnly and world.locked then
        extra = tr('Premium only, locked')
    elseif world.premiumOnly then
        extra = tr('Premium only')
    elseif world.locked then
        extra = tr('locked')
    end
    if extra then
        return string.format('%s (%s, %s)', world.name, pvp, extra) -- characterworldtransfer_world_name_detail
    end
    return string.format('%s (%s)', world.name, pvp) -- characterworldtransfer_world_name
end

-- no hindrance: the character may move to another world
function PurchaseData.canTransfer(data)
    local hindrances = data.hindrances or {}
    for i = 1, #PurchaseData.WORLD_TRANSFER_CONDITIONS do
        if hindrances[i] then
            return false
        end
    end
    return true
end

function PurchaseData.openWorldTransfer(offerId, data, cosmeticTokens)
    closeWindow(worldTransferWindow)
    local window = g_ui.displayUI('style/worldtransfer')
    worldTransferWindow = window
    local get = function(id) return window:recursiveGetChildById(id) end
    local worlds = data.worlds or {}
    local canTransfer = PurchaseData.canTransfer(data)
    local page = 1

    whiteText(get('characterName'), tr('Character: '), g_game.getCharacterName() ~= '' and g_game.getCharacterName() or tr('(unknown)'))

    local conditions = get('conditions')
    for i, texts in ipairs(PurchaseData.WORLD_TRANSFER_CONDITIONS) do
        local met = not (data.hindrances or {})[i]
        local row = g_ui.createWidget('StoreWorldTransferCondition', conditions)
        row.icon:setImageSource(met and '/images/icons/icon-yes' or '/images/icons/icon-no')
        row.text:setText(tr(met and texts[1] or texts[2]))
        followTextHeight(row)
    end

    get('transferState'):setText(canTransfer and
        tr('You fulfil all conditions for a Character World Transfer. Please select the game world to which you like to transfer.') or
        tr('You cannot move this character to another game world. Make sure to fulfil all conditions listed above.'))

    local worldBox = get('worldBox')
    local lockedExplanation = get('lockedExplanation')
    worldBox.onOptionChange = function(_, _, world)
        lockedExplanation:setOpacity(world and world.locked and 1 or 0)
    end
    for _, world in ipairs(worlds) do
        worldBox:addOption(worldLabel(world), world)
    end
    worldBox:setEnabled(canTransfer)

    local notes = get('notes')
    for i, text in ipairs(WORLD_TRANSFER_NOTES) do
        local row = g_ui.createWidget('StoreWorldTransferNote', notes)
        row.text:setText(tr(text))
        row.text:setOn(i == WORLD_TRANSFER_WARNING_NOTE)
        followTextHeight(row)
    end

    local finalCheck = get('finalCheck')
    local nextButton, buyButton, backButton = get('nextButton'), get('buyButton'), get('backButton')

    local function selectedWorld()
        local option = worldBox:getCurrentOption()
        return option and option.data
    end

    local function refresh()
        local caption = data.express and tr('Set Up an Express Character World Transfer - Step %d of %d', page, 2) or
            tr('Set Up a Character World Transfer - Step %d of %d', page, 2)
        window:setText(caption)
        local first = page == 1
        for _, id in ipairs({ 'restriction', 'conditions', 'transferState' }) do
            get(id):setVisible(first)
        end
        get('worldRow'):setVisible(first and canTransfer)
        lockedExplanation:setVisible(first and canTransfer)
        for _, id in ipairs({ 'targetWorld', 'confirmation', 'notes', 'finalCheck' }) do
            get(id):setVisible(not first)
        end
        local world = selectedWorld()
        whiteText(get('targetWorld'), tr('Target world: '), world and worldLabel(world) or tr('(unknown)'))
        nextButton:setVisible(first)
        nextButton:setEnabled(canTransfer and #worlds > 0)
        buyButton:setVisible(not first)
        buyButton:setEnabled(finalCheck:isChecked())
        backButton:setVisible(not first)
    end

    local function close()
        closeWindow(window)
    end
    local function buy()
        local world = selectedWorld()
        if not world or not finalCheck:isChecked() then
            return
        end
        closeWindow(window)
        GameStore.confirmConfigured(offerId, cosmeticTokens, BUY_WORLD_TRANSFER, world.name)
    end
    local function returnPressed()
        if page == 1 then
            if nextButton:isEnabled() then
                page = 2
                refresh()
            end
        elseif buyButton:isEnabled() then
            buy()
        end
    end

    finalCheck.onCheckChange = refresh
    nextButton.onClick = returnPressed
    buyButton.onClick = buy
    backButton.onClick = function()
        page = 1
        refresh()
    end
    get('cancelButton').onClick = close
    window.onEnter = returnPressed
    window.onEscape = close

    refresh()
    GameStore.openOverStore(window)
    return window
end

-- -------------------------------------------------------------------------------------------- Main Character Change

function PurchaseData.openMainCharacterChange(offerId, data, cosmeticTokens)
    closeWindow(mainCharacterWindow)
    local window = g_ui.displayUI('style/mainchar')
    mainCharacterWindow = window
    local get = function(id) return window:recursiveGetChildById(id) end
    local characters = data.characters or {}
    local characterTable = get('characterTable')
    local buyButton = get('buyButton')
    local selected = nil

    characterTable:setColumns({
        { text = tr('Character') },
        { text = tr('World'), width = 150 },
        { text = tr('Vocation'), width = 115 },
        { text = tr('Level'), width = 45 },
    })
    for _, character in ipairs(characters) do
        local row = characterTable:addRow({ character.name, character.world, character.vocation, tostring(character.level) })
        row.characterName = character.name
    end
    -- nothing is chosen when the list arrives (selectedForFirstTime)
    characterTable.onSelectionChange = function(_, row)
        selected = row and row.characterName or nil
        buyButton:setEnabled(selected ~= nil)
    end

    local hasRows = #characters > 0
    characterTable:setVisible(hasRows)
    get('emptyText'):setVisible(not hasRows)
    buyButton:setVisible(hasRows)
    buyButton:setEnabled(false)

    local function close()
        closeWindow(window)
    end
    local function buy()
        if not selected then
            return
        end
        closeWindow(window)
        GameStore.confirmConfigured(offerId, cosmeticTokens, BUY_MAIN_CHARACTER, selected)
    end
    buyButton.onClick = buy
    get('cancelButton').onClick = close
    window.onEnter = buy
    window.onEscape = close

    GameStore.openOverStore(window)
    return window
end

-- -------------------------------------------------------------------------------------------- type 6

-- a message box: store_extra_confirmation_caption, Ok and Cancel (client.exe 1404ddb40)
function PurchaseData.openTextPurchase(offerId, data, cosmeticTokens)
    closeWindow(textPurchaseWindow)
    local window
    local function close()
        closeWindow(window)
    end
    local function buy()
        closeWindow(window)
        GameStore.buyOffer(offerId, cosmeticTokens, BUY_CONFIRMED)
    end
    -- the first button sits on the right: Cancel, then Ok to its left
    window = displayGeneralBox(tr('Attention'), data.text or '', {
        { text = tr('Cancel'), callback = close },
        { text = tr('Ok'), callback = buy },
    }, buy, close)
    textPurchaseWindow = window
    GameStore.openOverStore(window)
    return window
end

-- -------------------------------------------------------------------------------------------- 0xE1

-- g_game.onRequestPurchaseData(offerId, cosmeticTokens, type, data) from the C++ reader of 0xE1: the answer to a
-- purchase of type 0 that still needs a name, a world, a character or a confirmation. What the dialog gives goes in a
-- second 0xFC, with the same "buy with Cosmetic Tokens".
function PurchaseData.onRequestPurchaseData(offerId, cosmeticTokens, purchaseType, data)
    data = data or {}
    local open
    if purchaseType == PurchaseData.Types.NAME_CHANGE then
        open = GameStore.openCharacterName
    elseif purchaseType == PurchaseData.Types.WORLD_TRANSFER then
        open = PurchaseData.openWorldTransfer
    elseif purchaseType == PurchaseData.Types.HIRELING then
        open = GameStore.openHirelingConfiguration
    elseif purchaseType == PurchaseData.Types.MAIN_CHARACTER_CHANGE then
        open = PurchaseData.openMainCharacterChange
    elseif purchaseType == PurchaseData.Types.TEXT then
        open = PurchaseData.openTextPurchase
    else
        return
    end
    GameStore.closeProcessing()
    return open(offerId, data, cosmeticTokens)
end

-- -------------------------------------------------------------------------------------------- 0xE9

local VIEW_TIME = 2000 -- milliseconds
local viewEvent = nil
local viewedOffers = nil -- the offers of the product on screen while they were not reported yet
local openedAt = nil

-- the product on screen is reported once, before it is bought or after 2 seconds
function PurchaseData.reportViewedOffers()
    removeEvent(viewEvent)
    viewEvent = nil
    local offers = viewedOffers
    viewedOffers = nil
    for _, offerId in ipairs(offers or {}) do
        PurchaseData.sendStoreEvent(PurchaseData.Events.OFFER_VIEWED, offerId)
    end
end

-- offerIds: every offer (quantity) of the product chosen in the list
function PurchaseData.watchOffers(offerIds)
    removeEvent(viewEvent)
    viewedOffers = offerIds
    viewEvent = scheduleEvent(PurchaseData.reportViewedOffers, VIEW_TIME)
end

local function forgetOffers()
    removeEvent(viewEvent)
    viewEvent, viewedOffers = nil, nil
end

function PurchaseData.onStoreOpened()
    openedAt = openedAt or g_clock.millis()
end

function PurchaseData.onStoreClosed()
    forgetOffers()
    if openedAt then
        local seconds = math.floor((g_clock.millis() - openedAt) / 1000)
        openedAt = nil
        PurchaseData.sendStoreEvent(PurchaseData.Events.OPEN_TIME, math.max(0, seconds))
    end
end

-- -------------------------------------------------------------------------------------------- hireling name

-- 0xDB: "Hireling Name Change" (request_hireling_name_change_caption / _text); Ok sends 0xEC with the two u32
function PurchaseData.openHirelingNameChange(first, second)
    closeWindow(hirelingNameWindow)
    GameStore.closeProcessing()
    local window = g_ui.displayUI('style/changename')
    hirelingNameWindow = window
    window:setText(tr('Hireling Name Change'))
    window:getChildById('description'):setText(tr('Please enter the new name for your hireling:'))
    local newName = window:getChildById('newName')
    local okButton = window:getChildById('okButton')

    local function ready()
        return newName:getText():trim() ~= ''
    end
    okButton:setEnabled(false)
    newName.onTextChange = function()
        okButton:setEnabled(ready())
    end

    local function close()
        closeWindow(window)
    end
    local function confirm()
        if not ready() then
            return
        end
        PurchaseData.sendSetHirelingName(newName:getText():trim(), first, second)
        close()
    end
    okButton.onClick = confirm
    window:getChildById('cancelButton').onClick = close
    window.onEnter = confirm
    window.onEscape = close
    GameStore.openOverStore(window)
    newName:focus()
    return window
end

local function onHirelingNameChange(protocol, msg)
    local first, second = PurchaseData.parseHirelingNameChange(msg)
    PurchaseData.openHirelingNameChange(first, second)
    return true
end

-- -------------------------------------------------------------------------------------------- 0xE8

-- once per offer and session: an offer without a description asks for it (0xE8); the answer comes in 0xEA
function PurchaseData.requestOfferDescription(offerId)
    if not offerId or askedDescriptions[offerId] then
        return false
    end
    askedDescriptions[offerId] = true
    return PurchaseData.sendGetOfferDescription(offerId)
end

-- -------------------------------------------------------------------------------------------- life cycle

function PurchaseData.closeAll()
    transactionRequested = nil
    for _, window in ipairs({ transactionWindow, worldTransferWindow, mainCharacterWindow, textPurchaseWindow,
        hirelingNameWindow }) do
        closeWindow(window)
    end
    transactionWindow, worldTransferWindow, mainCharacterWindow, textPurchaseWindow, hirelingNameWindow =
        nil, nil, nil, nil, nil
    askedDescriptions = {}
end

function PurchaseData.init()
    ProtocolGame.registerOpcode(OPCODE_TRANSACTION_DETAILS, onTransactionDetails)
    ProtocolGame.registerOpcode(OPCODE_HIRELING_NAME_CHANGE, onHirelingNameChange)
end

function PurchaseData.terminate()
    ProtocolGame.unregisterOpcode(OPCODE_TRANSACTION_DETAILS)
    ProtocolGame.unregisterOpcode(OPCODE_HIRELING_NAME_CHANGE)
    PurchaseData.closeAll()
end

tradeWindow = nil

function init()
    g_ui.importStyle('tradewindow')

    connect(g_game, {
        onOwnTrade = onGameOwnTrade,
        onCounterTrade = onGameCounterTrade,
        onCloseTrade = onGameCloseTrade,
        onGameEnd = onGameCloseTrade
    })
end

function terminate()
    disconnect(g_game, {
        onOwnTrade = onGameOwnTrade,
        onCounterTrade = onGameCounterTrade,
        onCloseTrade = onGameCloseTrade,
        onGameEnd = onGameCloseTrade
    })

    if tradeWindow then
        tradeWindow:destroy()
    end
end

local function child(id)
    return tradeWindow:recursiveGetChildById(id)
end

-- names that do not fit end in "...", the whole name stays in the tooltip
local function setShortName(label, name)
    label:setText(name)
    local length = #name
    while length > 1 and label:getTextSize().width > label:getWidth() do
        length = length - 1
        label:setText(name:sub(1, length):trim() .. '...')
    end
    if length < #name then
        label:setTooltip(name)
        label:setPhantom(false)
    end
end

function createTrade()
    tradeWindow = g_ui.createWidget('TradeWindow', modules.game_interface.getRightPanel())
    tradeWindow.onClose = function()
        g_game.rejectTrade()
        tradeWindow:hide()
    end
    tradeWindow:setup()

    -- the offers have their own scrollbar
    tradeWindow:getChildById('miniwindowScrollBar'):setWidth(0)
    tradeWindow:getChildById('miniwindowScrollBar'):setVisible(false)

    -- only minimize and close, as in the official client
    for _, id in ipairs({ 'toggleFilterButton', 'contextMenuButton', 'newWindowButton', 'lockButton' }) do
        local button = tradeWindow:getChildById(id)
        if button then
            button:setVisible(false)
        end
    end

    -- playertrade.qml l.172-186: after Accept the button goes away and the status text asks to wait for the partner
    child('acceptButton').onClick = function(button)
        g_game.acceptTrade()
        button:setVisible(false)
        local waiting = child('waiting')
        waiting:setText(tr('Please wait for\nyour partner to accept.'))
        waiting:setVisible(true)
    end
    child('rejectButton').onClick = function()
        g_game.rejectTrade()
    end
end

function fillTrade(name, items, counter)
    if not tradeWindow then
        createTrade()
    end

    local offer = child(counter and 'counterOffer' or 'ownOffer')
    setShortName(child(counter and 'counterName' or 'ownName'), name)

    offer:destroyChildren()
    for index, item in ipairs(items) do
        local itemWidget = g_ui.createWidget('Item', offer)
        itemWidget:setItem(item)
        ItemsDatabase.setTier(itemWidget, item)
        itemWidget:setVirtual(true)
        itemWidget:setMargin(0)
        itemWidget.onClick = function()
            g_game.inspectTrade(counter, index - 1)
        end
    end
    offer:setHeight(math.max(1, math.ceil(#items / 2)) * 35 - 1)

    -- the counteroffer is here: it can be accepted or rejected (playertrade.qml l.176, l.201-202)
    if counter then
        child('waiting'):setVisible(false)
        child('acceptButton'):setVisible(true)
        child('acceptButton'):enable()
        child('rejectButton'):setText(tr('Reject'))
        child('rejectButton'):setTooltip(tr('Reject offer'))
    end
end

function onGameOwnTrade(name, items)
    fillTrade(name, items, false)
end

function onGameCounterTrade(name, items)
    fillTrade(name, items, true)
end

function onGameCloseTrade()
    if tradeWindow then
        tradeWindow:destroy()
        tradeWindow = nil
    end
end

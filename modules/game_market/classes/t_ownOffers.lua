-- My Offers tab: the player's open offers in two TibiaTableView (setupOfferTables); Cancel Offer cancels the
-- chosen one
MarketOwnOffers = {
    mySellOffers = {},
    myBuyOffers = {}
}

MarketOwnOffers.__index = MarketOwnOffers

local function removeOffer(list, updateOffer)
    for i, data in pairs(list) do
        if data.counter == updateOffer.counter and data.timestamp == updateOffer.timestamp then
            table.remove(list, i)
            return true
        end
    end
    return false
end

function MarketOwnOffers.onParseMyOffers(buyOffers, sellOffers)
    local window = marketWindow.MarketHistory.currentOffers
    window.buyCancelOffer:setVisible(true)
    window.sellCancelOffer:setVisible(true)

    -- one offer coming alone is a cancelled or finished one: it leaves the list
    local updatedBuy = #buyOffers == 1 and removeOffer(MarketOwnOffers.myBuyOffers, buyOffers[1])
    local updatedSell = #sellOffers == 1 and removeOffer(MarketOwnOffers.mySellOffers, sellOffers[1])

    if not updatedBuy and #buyOffers > 0 then
        MarketOwnOffers.myBuyOffers = buyOffers
    end

    if not updatedSell and #sellOffers > 0 then
        MarketOwnOffers.mySellOffers = sellOffers
    end

    fillOffersTable(window.sellOffersList, MarketOwnOffers.mySellOffers, convertLongGold, marketOfferItemName)
    fillOffersTable(window.buyOffersList, MarketOwnOffers.myBuyOffers, convertLongGold, marketOfferItemName)
    if not window.sellOffersList:getSelectedRow() then
        window.sellOffersList:selectFirstRow()
    end
    if not window.buyOffersList:getSelectedRow() then
        window.buyOffersList:selectFirstRow()
    end
    window.sellCancelOffer:setEnabled(window.sellOffersList:getSelectedRow() ~= nil)
    window.buyCancelOffer:setEnabled(window.buyOffersList:getSelectedRow() ~= nil)

    window.sellOffersLabel:setText("Sell Offers (" .. #MarketOwnOffers.mySellOffers .. "):")
    window.buyOffersLabel:setText("Buy Offers (" .. #MarketOwnOffers.myBuyOffers .. "):")
end

function MarketOwnOffers.cancelMarketOffer(selling)
    local window = marketWindow.MarketHistory.currentOffers
    local list = selling and window.sellOffersList or window.buyOffersList
    local row = list:getSelectedRow() or list:selectFirstRow()
    if not row then
        return true
    end

    local targetList = selling and MarketOwnOffers.mySellOffers or MarketOwnOffers.myBuyOffers
    local targetOffer = targetList[row.offerId]
    if not targetOffer then
        return true
    end

    sendMarketCancelOffer(targetOffer.timestamp, targetOffer.counter)
end

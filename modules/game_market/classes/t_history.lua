-- History tab: the player's ended offers in two TibiaTableView (Ended At and Status columns; setupOfferTables)
MarketHistory = {}
MarketHistory.__index = MarketHistory

function MarketHistory.onParseMarketHistory(buyOffers, sellOffers)
    local window = marketWindow.MarketHistory.offerHistory

    fillOffersTable(window.sellOffersList, sellOffers, convertLongGold, marketOfferItemName, function(data)
        return MarketSellStatus[data.state]
    end)
    fillOffersTable(window.buyOffersList, buyOffers, convertLongGold, marketOfferItemName, function(data)
        return MarketBuyStatus[data.state]
    end)
    window.sellOffersList:selectFirstRow()
    window.buyOffersList:selectFirstRow()

    window.sellOffersLabel:setText("Sell Offers (" .. #sellOffers .. "):")
    window.buyOffersLabel:setText("Buy Offers (" .. #buyOffers .. "):")
end

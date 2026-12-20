function sendMarketAction(action, itemId, tier)
    if action == 3 and itemId then
        g_game.browseMarket(3, itemId, tier or 0)
    elseif action == 2 then
        g_game.browseMarket(2, 0, 0)
    elseif action == 1 then
        g_game.browseMarket(1, 0, 0)
    end
end

function sendMarketLeave()
    g_game.leaveMarket()
end

function sendMarketAcceptOffer(timestamp, counter, amount)
    g_game.acceptMarketOffer(timestamp, counter, amount)
end

function sendMarketCreateOffer(offerType, itemId, tier, amount, price, anonymous)
    g_game.createMarketOffer(offerType, itemId, tier or 0, amount, price, anonymous and 1 or 0)
end

function sendMarketCancelOffer(timestamp, counter)
    g_game.cancelMarketOffer(timestamp, counter)
end

function getTransferableTibiaCoins()
    local player = g_game.getLocalPlayer()
    if not player then
        return 0
    end
    return player:getResourceBalance(ResourceTypes.COIN_TRANSFERRABLE) or 0
end

function getTotalMoney()
    local player = g_game.getLocalPlayer()
    if not player then
        return 0
    end
    
    if player.getTotalMoney then
        return player:getTotalMoney()
    end
    
    local bankBalance = player:getResourceBalance(0) or 0
    local goldEquipped = player:getResourceBalance(1) or 0
    
    return bankBalance + goldEquipped
end

function matchText(text, search)
    if not text or not search then
        return false
    end
    
    return text:lower():find(search:lower(), 1, true) ~= nil
end

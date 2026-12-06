controllerNpcTrader = Controller:new()
controllerNpcTrader.widthConsole = controllerNpcTrader.DEFAULT_CONSOLE_WIDTH
controllerNpcTrader.creatureName = ""
controllerNpcTrader.outfit = nil
controllerNpcTrader.buttons = {}
controllerNpcTrader.isTradeOpen = false
controllerNpcTrader.npcTalkConnected = false

function controllerNpcTrader:onInit()

end

function controllerNpcTrader:onGameStart()

    self:registerEvents(g_game, {
        onNpcChatWindow = function(data)
            onNpcChatWindow(data)
        end,
        onOpenNpcTrade = function(...)
            self:startEquippedImbuementsTracking()
            self:onOpenNpcTrade(...)
        end,
        onPlayerGoods = function(money, items)
            self:onPlayerGoods(money, items)
        end,
        onUpdateImbuementTracker = function(items)
            self:onUpdateEquippedImbuements(items)
        end,
        onNpcChatWindowClose = function()
            self:stopEquippedImbuementsTracking()
            self:onCloseNpcTrade()
        end,
        onCloseNpcTrade = function()
            self:stopEquippedImbuementsTracking()
            self:onCloseNpcTrade()
        end
    })
end

function controllerNpcTrader:connectNpcTalkEvent()
    if self.npcTalkConnected then
        return
    end

    connect(g_game, {
        onTalk = onNpcTalk
    })
    self.npcTalkConnected = true
end

function controllerNpcTrader:disconnectNpcTalkEvent()
    if not self.npcTalkConnected then
        return
    end

    disconnect(g_game, {
        onTalk = onNpcTalk
    })
    self.npcTalkConnected = false
end

function controllerNpcTrader:onTerminate()
    self:onCloseNpcTrade()
end

function controllerNpcTrader:onGameEnd()
    self:onCloseNpcTrade()
end

function controllerNpcTrader:onCloseNpcTrade()
    self:disconnectNpcTalkEvent()
    if controllerNpcTrader.ui and controllerNpcTrader.ui:isVisible() then
        controllerNpcTrader:unloadHtml()
    end
    controllerNpcTrader.isTradeOpen = false
    if controllerNpcTrader.sellAllWithDelayEvent then
        removeEvent(controllerNpcTrader.sellAllWithDelayEvent)
        controllerNpcTrader.sellAllWithDelayEvent = nil
    end
    -- Clean up state
    controllerNpcTrader.buyItems = {}
    controllerNpcTrader.sellItems = {}
    controllerNpcTrader.playerItems = {}
    controllerNpcTrader.playerMoney = nil
    controllerNpcTrader.selectedItem = nil
    controllerNpcTrader.tradeItems = {}
    controllerNpcTrader.currentList = {}
    controllerNpcTrader.allTradeItems = {}
end

function sellAll(...) -- Vbot Call
    controllerNpcTrader:sellAll(...)
end

function isTrading(...) -- Vbot Call

    return controllerNpcTrader.isTradeOpen == true
end

function getSellItems(...) -- Vbot Call

    return controllerNpcTrader.sellItems or {}
end

function getBuyItems(...) -- Vbot Call

    return controllerNpcTrader.buyItems or {}
end

function getSellQuantity(item) -- Vbot Call

    if type(item) == 'number' then
        item = Item.create(item)
    end

    return controllerNpcTrader:getSellQuantity(item)
end

function canTradeItem(item) -- Vbot Call

    if type(item) == 'number' then
        item = Item.create(item)
    end

    local tradeEntry = item
    if item and not item.ptr then
        for _, entry in ipairs(controllerNpcTrader.sellItems or {}) do
            if entry.ptr:getId() == item:getId() and entry.ptr:getSubType() == item:getSubType() then
                tradeEntry = entry
                break
            end
        end

        if tradeEntry == item then
            for _, entry in ipairs(controllerNpcTrader.buyItems or {}) do
                if entry.ptr:getId() == item:getId() and entry.ptr:getSubType() == item:getSubType() then
                    tradeEntry = entry
                    break
                end
            end
        end
    end

    if not tradeEntry or not tradeEntry.ptr then
        return false
    end

    return controllerNpcTrader:canTradeItem(tradeEntry)
end

function closeNpcTrade(...) -- Vbot Call

    return g_game.closeNpcTrade()
end

controllerNpcTrader = Controller:new()
controllerNpcTrader.widthConsole = controllerNpcTrader.DEFAULT_CONSOLE_WIDTH
controllerNpcTrader.creatureName = ""
controllerNpcTrader.outfit = nil
controllerNpcTrader.buttons = {}
controllerNpcTrader.isTradeOpen = false
controllerNpcTrader.tradeHasFocus = false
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
        -- 0xF5: a currency that is an item follows the inventory
        updateInventoryItems = function()
            if self.isTradeOpen and not self:isGoldCurrency() then
                self:refreshPlayerGoods()
            end
        end,
        onUpdateImbuementTracker = function(items)
            self:onUpdateEquippedImbuements(items)
        end,
        -- 0x1C with the close flag: the conversation is over
        onNpcChatWindowClose = function()
            self:closeNpcDialog()
        end,
        -- 0x7C only ends the trade; the dialog stays open (official onRequestCloseNPCTrade
        -- just hides the trade addon)
        onCloseNpcTrade = function()
            self:closeTradePanel()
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
    self:closeNpcDialog()
end

function controllerNpcTrader:onGameEnd()
    self:closeNpcDialog()
end

-- Closes the whole window locally (the server already ended the conversation, or the
-- close button has told it). The trade goes with it.
function controllerNpcTrader:closeNpcDialog()
    local wasOpen = controllerNpcTrader.ui and controllerNpcTrader.ui:isVisible()
    self:disconnectNpcTalkEvent()
    self:resetTradeState()
    if wasOpen then
        -- "bye" (or X) closes the window under the mouse: unloading it does not send a hover
        -- leave, so the tooltip of the clicked button would stay on the screen
        if controllerNpcTrader.ui:containsPoint(g_window.getMousePosition()) then
            g_tooltip.hide()
        end
        self:saveDialogSettings()
        controllerNpcTrader:unloadHtml()
    end
    controllerNpcTrader.talkPartnerIds = {}
    controllerNpcTrader.isMultiNpcTalk = false
    controllerNpcTrader.activeNpcName = nil
    self:restoreChatMode()
end

-- Kept for vBot and old callers: closing "the NPC trade" closes the window.
function controllerNpcTrader:onCloseNpcTrade()
    self:closeNpcDialog()
end

-- Hides only the trade side and narrows the window back to the dialog.
function controllerNpcTrader:closeTradePanel()
    if not controllerNpcTrader.isTradeOpen then
        return
    end
    self:resetTradeState()
    self:updateDialogGeometry()
    self:updateFlagWidth()
end

function controllerNpcTrader:resetTradeState()
    if controllerNpcTrader.isTradeOpen then
        self:stopEquippedImbuementsTracking()
    end
    controllerNpcTrader.isTradeOpen = false
    controllerNpcTrader.tradeHasFocus = false
    controllerNpcTrader:removeOkButtonTutorialMarker()
    if controllerNpcTrader.largeTradeBox then
        controllerNpcTrader.largeTradeBox:destroy()
        controllerNpcTrader.largeTradeBox = nil
    end
    controllerNpcTrader.okButtonLocked = false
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

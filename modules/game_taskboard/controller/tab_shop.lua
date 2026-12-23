-- Shop tab logic — methods added to TaskBoardController

--  Server data handler

local ELITE_OFFER_NAMES = { [5] = 'promotion', [6] = 'talisman', [7] = 'rerollLimit' }

function TaskBoardController:onShopData(items)
    local parsed = {}
    self.eliteOfferIds = {}
    for _, raw in ipairs(items or {}) do
        local eliteName = ELITE_OFFER_NAMES[tonumber(raw.offerType)] or nil
        if eliteName then
            -- 15.40: the offers paid with Elite Bounty Points come in the shop packet; they are drawn by eliteShopItems
            local data = self:officialEliteData()
            local offer = data.offers[eliteName]
            offer.price = tonumber(raw.price) or 0
            offer.soldOut = tonumber(raw.bought) == 1
            if eliteName == 'promotion' then
                offer.bought = tonumber(raw.currentPurchases) or 0
            end
            self.eliteOfferIds[eliteName] = tonumber(raw.id)
        else
            table.insert(parsed, self:parseShopItem(raw))
        end
    end
    self.shopItems = parsed
    self:renderShop()
    self:checkPurchase()
end

function TaskBoardController:showPurchaseError(message)
    self:closeConfirmation()
    local function close()
        self:closeConfirmation()
    end
    self.confirmBox = displayGeneralBox(tr('Purchase Failed'), message, { { text = tr('Ok'), callback = close } },
        close, close)
end

--  Drawing

local function drawPreview(self, preview, item)
    if item.previewType == 'creature' then
        self:setPreviewOutfit(preview, item.outfit)
    elseif item.previewType == 'item' then
        local thingType = g_things.getThingType(item.itemId, ThingCategoryItem)
        local big = thingType and (thingType:getWidth() > 1 or thingType:getHeight() > 1)
        preview.item:setSize(big and { width = 62, height = 62 } or { width = 32, height = 32 })
        preview.item:setItemId(item.itemId)
        preview.item:setVisible(true)
    elseif item.previewType == 'icon' then
        local size = item.imageSize or 62
        preview.image:setSize({ width = size, height = size })
        preview.image:setImageSource(item.imageSource)
        preview.image:setVisible(true)
    end
    -- TaskboardShopOffer.qml elitePromotionPointComponent: icon-difficulty marks the elite offer
    preview.image.eliteMark:setVisible(item.eliteMark == true)
end

-- Why an offer cannot be bought, or nil when it can
local function getBlockReason(item, balance)
    if item.bought then
        return tr('You have already purchased this offer.')
    end
    if item.status == SHOP_STATUS_REQUIRES_OUTFIT then
        return tr('Requires the base outfit.')
    end
    if item.status == SHOP_STATUS_NOT_AVAILABLE then
        return tr('Not available.')
    end
    -- The balance may have changed since the list was sent
    if balance < item.price then
        return item.elite and tr('Not enough Elite Bounty Points.') or tr("You don't have enough Hunting Task Points.")
    end
    return nil
end

local function updateBuyButton(card, item, balance)
    local reason = getBlockReason(item, balance)
    card.buy:setText(item.bought and tr('Bought') or tr('Buy'))
    card.buy:setEnabled(reason == nil)
    card.buy:setTooltip(reason or '')
end

function TaskBoardController:eliteShopItems()
    local items = {}
    local data = self.eliteData
    if not data or #self.shopItems == 0 then
        return items
    end
    for _, offer in ipairs(SHOP_ELITE_OFFERS) do
        local state = data.offers[offer.name]
        -- 15.40: an offer the server did not list cannot be bought, so it is not drawn
        if not (self.eliteOfferIds and self.eliteOfferIds[offer.name]) then
            goto continue
        end
        local description = offer.name == 'promotion' and tr(offer.description, state.bought) or tr(offer.description)
        items[#items + 1] = {
            id = 'elite:' .. offer.name,
            elite = offer.name,
            title = tr(offer.title),
            description = description,
            price = state.price,
            bought = state.soldOut,
            status = SHOP_STATUS_AVAILABLE,
            previewType = 'icon',
            imageSource = offer.image,
            imageSize = offer.size,
            eliteMark = offer.eliteMark,
            backdrop = SHOP_BACKDROP_IMAGES[SHOP_OFFER_TYPE_BONUS_PROMOTION]
        }
        ::continue::
    end
    return items
end

function TaskBoardController:allShopItems()
    local list = {}
    for _, item in ipairs(self.shopItems) do
        list[#list + 1] = item
    end
    for _, item in ipairs(self:eliteShopItems()) do
        list[#list + 1] = item
    end
    return list
end

function TaskBoardController:shopBalance(item)
    if item.elite then
        return self.eliteData and self.eliteData.points or 0
    end
    return self:getBalance(ResourceTypes.TASK_HUNTING)
end

function TaskBoardController:renderShop()
    local panel = self:getPanel('shop')
    if not panel then
        return
    end

    local list = panel.list
    list:destroyChildren()

    for _, item in ipairs(self:allShopItems()) do
        local card = g_ui.createWidget('TaskBoardShopCard', list)
        card.itemId = item.id
        card.title:setText(item.title)
        card.description:setText(item.description)
        card.price.value:setText(comma_value(item.price))
        if item.elite then
            card.price.icon:setSize({ width = 12, height = 12 })
            card.price.icon:setImageSource('/game_taskboard/assets/images/icon-currency-elite-bountypoints')
        end
        card.category:setImageSource(item.backdrop)
        drawPreview(self, card.preview, item)
        updateBuyButton(card, item, self:shopBalance(item))
        card.buy.onClick = function()
            self:buyItem(item.id)
        end
    end
    addCurrencyTooltips(list)
end

-- The elite offers changed: redraw in place, keeping the scroll position
function TaskBoardController:updateShopOffers()
    local panel = self:getPanel('shop')
    if not panel or #self.shopItems == 0 then
        return
    end
    local cards = panel.list:getChildren()
    local items = self:allShopItems()
    if #cards ~= #items then
        self:renderShop()
        return
    end
    for index, item in ipairs(items) do
        local card = cards[index]
        card.description:setText(item.description)
        card.price.value:setText(comma_value(item.price))
        updateBuyButton(card, item, self:shopBalance(item))
    end
end

-- Only the buttons depend on the balance: keeps the scroll position
function TaskBoardController:updateShopBalance()
    local panel = self:getPanel('shop')
    if not panel then
        return
    end

    local byId = {}
    for _, item in ipairs(self:allShopItems()) do
        byId[item.id] = item
    end
    for _, card in ipairs(panel.list:getChildren()) do
        local item = byId[card.itemId]
        if item then
            updateBuyButton(card, item, self:shopBalance(item))
        end
    end
end

--  Actions

function TaskBoardController:buyItem(itemId)
    local item = nil
    for _, it in ipairs(self:allShopItems()) do
        if it.id == itemId then
            item = it
            break
        end
    end
    if not item then
        return
    end

    self:confirmPurchase(item, function()
        if item.elite then
            self:sendEliteRequest('buy|' .. item.elite)
            return
        end
        self.pendingPurchase = { balance = self:getBalance(ResourceTypes.TASK_HUNTING) }
        g_game.taskHuntingShopPurchase(item.id)
    end)
end

-- HuntingTaskRewardPurchaseConfirmationDialog.qml: the preview of the offer (80px high), the question with the icon of
-- the currency, a line and the two buttons in the middle
function TaskBoardController:confirmPurchase(item, onBuy)
    self:closeConfirmation()
    local function cancel()
        self:closeConfirmation()
    end
    local function buy()
        self:closeConfirmation()
        onBuy()
    end

    local box = g_ui.createWidget('TaskBoardPurchaseBox', g_ui.getRootWidget())
    self.confirmBox = box
    box:getChildById('title'):setText(tr('Confirm'))
    drawPreview(self, box.preview, item)

    local content = box:getChildById('content')
    local icon = item.elite and 'icon-currency-elite-bountypoints' or 'task-tokens'
    UIMessageBox.setImageText(content, tr('Would you like to buy "%s" for %s?', item.title,
        comma_value(item.price) .. "<img src='/game_taskboard/assets/images/" .. icon .. "'>"), box:getWidth() - 32)

    box.buttons.buy:setText(tr('Buy'))
    box.buttons.cancel:setText(tr('Cancel'))
    local width = 5
    for _, button in ipairs({ box.buttons.buy, box.buttons.cancel }) do
        button:setWidth(math.max(43, button:getTextSize().width + 12))
        button.onClick = button == box.buttons.buy and buy or cancel
        width = width + button:getWidth()
    end
    box.buttons:setWidth(width)
    -- title bar and margin (32), the 80px of the preview and the space before the text
    content:setMarginTop(122)
    box:setHeight(content:getMarginTop() + content:getHeight() + 63)
    connect(box, { onEnter = buy, onEscape = cancel })
    box:raise()
    box:focus()
end

-- The server refuses without any message: it only sends the list again, followed by the
-- balances. A purchase that went through always spends points, so a lower balance settles it;
-- the list without a lower balance some time later means a refusal.
local PURCHASE_ANSWER_WAIT = 1500

function TaskBoardController:checkPurchase()
    local purchase = self.pendingPurchase
    if not purchase or purchase.listed then
        return
    end
    purchase.listed = true

    self:scheduleEvent(function()
        if self.pendingPurchase ~= purchase then
            return
        end
        self.pendingPurchase = nil
        if self:getBalance(ResourceTypes.TASK_HUNTING) >= purchase.balance and purchase.balance > 0 then
            self:showPurchaseError(tr(
                'The server refused the purchase. Check that your Store Inbox has free space.'))
        end
    end, PURCHASE_ANSWER_WAIT, 'checkTaskShopPurchase')
end

-- a balance that went down answers the purchase
function TaskBoardController:onPurchaseBalance()
    local purchase = self.pendingPurchase
    if purchase and self:getBalance(ResourceTypes.TASK_HUNTING) < purchase.balance then
        self.pendingPurchase = nil
    end
end

--  Item parser

-- Outfits are previewed with the colours of the character
local function previewOutfit(lookType, addons)
    local player = g_game.getLocalPlayer()
    local own = player and player.getOutfit and player:getOutfit() or {}
    return {
        type = lookType,
        head = own.head or 0,
        body = own.body or 0,
        legs = own.legs or 0,
        feet = own.feet or 0,
        addons = addons or 0
    }
end

function TaskBoardController:parseShopItem(raw)
    local offerType = tonumber(raw.offerType) or SHOP_OFFER_TYPE_ITEM
    local data = {
        id = tonumber(raw.id) or 0,
        title = raw.title or "",
        description = trServer(raw.description or ""),
        price = tonumber(raw.price) or 0,
        bought = (tonumber(raw.bought) or 0) == 1,
        status = tonumber(raw.status) or SHOP_STATUS_AVAILABLE,
        offerType = offerType,
        backdrop = SHOP_BACKDROP_IMAGES[offerType] or SHOP_BACKDROP_IMAGES[SHOP_OFFER_TYPE_ITEM],
        previewType = nil
    }

    if offerType == SHOP_OFFER_TYPE_OUTFIT or offerType == SHOP_OFFER_TYPE_MOUNT then
        local lookType = tonumber(raw.lookType) or 0
        if lookType > 0 then
            -- A mount is shown on its own, without a rider
            if offerType == SHOP_OFFER_TYPE_MOUNT then
                data.outfit = { type = lookType }
            else
                data.outfit = previewOutfit(lookType, tonumber(raw.lookAddons))
            end
            data.previewType = 'creature'
        else
            g_logger.warning(string.format("[TaskBoard][Shop] Offer without lookType (id=%s, title=%s)",
                tostring(data.id), tostring(data.title)))
        end
    elseif offerType == SHOP_OFFER_TYPE_ITEM or offerType == SHOP_OFFER_TYPE_ITEM_DOUBLE then
        data.itemId = tonumber(raw.itemId) or 0
        data.previewType = data.itemId > 0 and 'item' or nil
    elseif offerType == SHOP_OFFER_TYPE_BONUS_PROMOTION then
        local defaults = SHOP_BONUS_DEFAULTS[SHOP_OFFER_TYPE_BONUS_PROMOTION] or {}
        data.title = defaults.title and tr(defaults.title) or data.title
        data.imageSource = defaults.image or ""
        data.imageSize = defaults.size
        data.price = tonumber(raw.nextCost) or 0
        -- sold out the packet stops at the last offer, so the count would read 49
        local purchases = data.bought and PROMOTION_POINT_LIMIT or tonumber(raw.currentPurchases) or 0
        data.description = tr(defaults.description or "%d", purchases)
        data.previewType = 'icon'
    end

    return data
end

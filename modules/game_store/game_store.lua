-- Auxiliar miniWindows
local acceptWindow = nil
local changeNameWindow = nil
local transferPointsWindow = nil
local processingWindow = nil
local messageBox = nil


local oldProtocol = false
local a0xF2 = true

local offerDescriptions = {}
local reasonCategory = {}
local bannersHome = {}

local currentIndex = 1

-- /*=============================================
-- =            To-do                  =
-- =============================================*/
-- - Fix filter functionality
-- - Correct HTML string syntax
-- - cache
-- - try on outfit
-- - improve homePanel/hystoryPanel

GameStore = {}
-- == Enums ==--
GameStore.website = {
    WEBSITE_GETCOINS = "https://github.com/mehah/otclient",
    --IMAGES_URL =  "http://localhost/images/store/" --./game_store --https://docs.opentibiabr.com/opentibiabr/downloads/website-applications/applications#store-for-client-13-1
}

GameStore.CoinType = {
    Coin = 0,
    Transferable = 1
}

GameStore.ClientOfferTypes = {
	CLIENT_STORE_OFFER_OTHER = 0,
	CLIENT_STORE_OFFER_NAMECHANGE = 1,
	CLIENT_STORE_OFFER_WORLD_TRANSFER = 2,
	CLIENT_STORE_OFFER_HIRELING = 3, --idk
	CLIENT_STORE_OFFER_CHARACTER = 4,--idk
	CLIENT_STORE_OFFER_TOURNAMENT = 5,--idk
	CLIENT_STORE_OFFER_CONFIRM = 6,--idk
}

GameStore.States = {
    STATE_NONE = 0,
    STATE_NEW = 1,
    STATE_SALE = 2,
    STATE_TIMED = 3
}

GameStore.SendingPackets = {
    S_CoinBalance = 0xDF, -- 223
    S_StoreError = 0xE0, -- 224
    S_RequestPurchaseData = 0xE1, -- 225
    S_CoinBalanceUpdating = 0xF2, -- 242
    S_OpenStore = 0xFB, -- 251
    S_StoreOffers = 0xFC, -- 252
    S_OpenTransactionHistory = 0xFD, -- 253
    S_CompletePurchase = 0xFE -- 254
}

GameStore.RecivedPackets = {
    C_StoreEvent = 0xE9, -- 233
    C_TransferCoins = 0xEF, -- 239
    C_ParseHirelingName = 0xEC, -- 236
    C_OpenStore = 0xFA, -- 250
    C_RequestStoreOffers = 0xFB, -- 251
    C_BuyStoreOffer = 0xFC, -- 252
    C_OpenTransactionHistory = 0xFD, -- 253
    C_RequestTransactionHistory = 0xFE -- 254
}

-- /*=============================================
-- =            Local Function auxiliaries      =
-- =============================================*/

local function showPanel(panel)
    if panel == "HomePanel" then
        controllerShop.ui.HomePanel:setVisible(true)
        controllerShop.ui.panelItem:setVisible(false)
        controllerShop.ui.transferHistory:setVisible(false)
    elseif panel == "transferHistory" then
        controllerShop.ui.HomePanel:setVisible(false)
        controllerShop.ui.panelItem:setVisible(false)
        controllerShop.ui.transferHistory:setVisible(true)
    elseif panel == "panelItem" then
        controllerShop.ui.HomePanel:setVisible(false)
        controllerShop.ui.panelItem:setVisible(true)
        controllerShop.ui.transferHistory:setVisible(false)
    end
end

local function destroyWindow(windows)
    if type(windows) == "table" then
        for _, window in ipairs(windows) do
            if window and not window:isDestroyed() then
                window:destroy()
                window = nil
            end
        end
    else
        if windows and not windows:isDestroyed() then
            windows:destroy()
            windows = nil
        end
    end
end

local function getPageLabelHistory()
    local text = controllerShop.ui.transferHistory.lblPage:getText()
    local currentPage, pageCount = text:match("Page (%d+)/(%d+)")
    return tonumber(currentPage), tonumber(pageCount)
end

-- the pictures of the products, categories and banners all come from the address that the server
-- sends at login (coinImagesURL in its config.lua)
local function setImagenHttp(widget, url, isIcon)
    local function apply(path)
        if isIcon then
            widget:setIcon(path)
        else
            widget:setIcon("")
            widget:setImageSource(path)
        end
    end
    -- the "loading" and "error" figures keep their own size in the middle, they are not stretched
    local function placeholder(path)
        if isIcon then
            widget:setIcon(path)
        else
            widget:setImageSource("")
            widget:setIconAlign(AlignCenter)
            widget:setIcon(path)
        end
    end

    local errorImage = "/game_store/images/dynamic-image-error" .. (isIcon and "_13x13" or "")
    local base = GameStore.website.IMAGES_URL
    if not base or not base:find("^http") then
        widget.imageAddress = nil
        return placeholder(errorImage)
    end

    local address = base:gsub("/+$", "") .. "/" .. (url:gsub("^/+", ""))
    -- a widget can be given another picture before the first one arrives (banners)
    widget.imageAddress = address
    if not isIcon then
        placeholder("/game_store/images/dynamic-image-loading")
    end
    HTTP.downloadImage(address, function(downloaded, err)
        if widget:isDestroyed() or widget.imageAddress ~= address then
            return
        end
        if err then
            g_logger.warning("HTTP error: " .. err .. " - " .. address)
            return placeholder(errorImage)
        end
        apply(downloaded)
    end)
end

local STORE_ICON_PATH = "/game_store/images/store-icons-inline"
local STORE_ICON_TAGS = {
    ["{info}"]                    = {clip = "0 0 13 13",   text = ""},
    ["{character}"]               = {clip = "13 0 13 13",  text = "only usable by purchasing character"},
    ["{charactericon}"]           = {clip = "13 0 13 13",  text = ""},
    ["{usablebyall}"]             = {clip = "26 0 13 13",  text = "can be used by all characters that have access to the house"},
    ["{usablebyallicon}"]         = {clip = "26 0 13 13",  text = ""},
    ["{box}"]                     = {clip = "39 0 13 13",  text = "comes in a box which can only be unwrapped by purchasing character"},
    ["{boxicon}"]                 = {clip = "39 0 13 13",  text = ""},
    ["{storeinbox}"]              = {clip = "52 0 13 13",  text = "will be sent to your Store inbox and can only be stored there and in depot box"},
    ["{storeinboxicon}"]          = {clip = "52 0 13 13",  text = ""},
    ["{house}"]                   = {clip = "65 0 13 13",  text = "can only be unwrapped in a house owned by the purchasing character"},
    ["{houseicon}"]               = {clip = "65 0 13 13",  text = ""},
    ["{once}"]                    = {clip = "78 0 13 13",  text = "can only be purchased once"},
    ["{onceicon}"]                = {clip = "78 0 13 13",  text = ""},
    ["{backtoinbox}"]             = {clip = "91 0 13 13",  text = "will be wrapped back and sent to inbox if the purchasing character is no longer the house owner"},
    ["{backtoinboxicon}"]         = {clip = "91 0 13 13",  text = ""},
    ["{vocationlevelcheck}"]      = {clip = "104 0 13 13", text = "only buyable if fitting vocation and level of purchasing character"},
    ["{vocationlevelcheckicon}"]  = {clip = "104 0 13 13", text = ""},
    ["{speedboost}"]              = {clip = "117 0 13 13", text = "provides character with a speed boost"},
    ["{speedboosticon}"]          = {clip = "117 0 13 13", text = ""},
    ["{activated}"]               = {clip = "130 0 13 13", text = "activated at purchase"},
    ["{activatedicon}"]           = {clip = "130 0 13 13", text = ""},
    ["{battlesign}"]              = {clip = "143 0 13 13", text = "cannot be purchased by characters with protection zone block or battle sign"},
    ["{battlesignicon}"]          = {clip = "143 0 13 13", text = ""},
    ["{capacity}"]                = {clip = "156 0 13 13", text = "cannot be purchased if capacity is exceeded"},
    ["{capacityicon}"]            = {clip = "156 0 13 13", text = ""},
    ["{use}"]                     = {clip = "169 0 13 13", text = "can be used"},
    ["{useicon}"]                 = {clip = "169 0 13 13", text = ""},
    ["{transferableprice}"]       = {clip = "182 0 13 13", text = "can be purchased with transferable Tibia Coins"},
    ["{transferablepriceicon}"]   = {clip = "182 0 13 13", text = ""},
    ["{star}"]                    = {localImg = "/game_store/images/icon-star-gold", text = ""},
}

local function matchIconTag(line)
    if line:byte(1) ~= 123 then return nil end -- fast bail if not '{'
    local s, e, cap = line:find("^{limit|(%d+)}")
    if s then
        return {clip = "78 0 13 13", text = "maximum amount that can be owned by character: %s"}, e, cap
    end
    local close = line:find("}", 1, true)
    if close then
        local info = STORE_ICON_TAGS[line:sub(1, close)]
        if info then return info, close, nil end
    end
end

local ICON_INDENT = "     " -- room for the 13px icon at the start of the first line

local function addDescriptionLine(container, lineText, style)
    local widget = g_ui.createWidget('DescriptionLine', container)
    local textWidget = widget:getChildById('text')
    local iconWidget = widget:getChildById('icon')

    local info, tagEnd, cap = nil, nil, nil
    local top = 0 -- lines with an icon take 1px more
    if lineText:byte(1) == 123 then
        info, tagEnd, cap = matchIconTag(lineText)
    end
    if info then
        iconWidget:setVisible(true)
        iconWidget:setMarginTop(1)
        textWidget:setMarginTop(1)
        textWidget:setWidth(261)
        top = 1
        if info.localImg then
            iconWidget:setImageSource(info.localImg)
        else
            iconWidget:setImageSource(STORE_ICON_PATH)
            iconWidget:setImageClip(info.clip)
        end
        local tagText = (cap and info.text:format(cap)) or info.text
        local rest = lineText:sub(tagEnd + 1):match("^%s*(.-)%s*$")
        lineText = ICON_INDENT .. (tagText ~= "" and (tagText .. " " .. rest) or rest)
    end

    if style.italic then
        textWidget:setFont('store-description-italic')
        textWidget:setWidth(261)
    end
    if style.color then
        textWidget:setColor(style.color)
    end
    textWidget:setText(lineText)

    -- the font draws lines 13px apart; the last one still takes its 15px
    local size = textWidget:getTextSize()
    local height = lineText == "" and 13 or math.max(13, size.height - 2)
    textWidget:setHeight(height + 2)
    widget:setHeight(height + top)

    if style.underline and lineText ~= "" then
        local underline = widget:getChildById('underline')
        underline:setWidth(size.width)
        underline:setVisible(true)
    end
end

local function addDescriptionText(container, text, color)
    local italic = false
    text = text:gsub("<br%s*/?>", "\n"):gsub("&nbsp;", " "):gsub("&#8226;", "\149")
    for line in (text .. "\n"):gmatch("([^\n]*)\n") do
        line = line:gsub("\r", "")
        local style = { color = color }
        if line:find("<i>", 1, true) then
            italic = true
        end
        style.italic = italic
        style.underline = line:find("<u>", 1, true) ~= nil
        if line:find("</i>", 1, true) then
            italic = false
        end
        line = line:gsub("<[^>]+>", ""):match("^%s*(.-)%s*$")
        addDescriptionLine(container, line, style)
    end
end

local function renderDescription(panel, text, errorText)
    local descPanel = panel:getChildById('descriptionPanel')
    local container = descPanel and descPanel:getChildById('descriptionScrollArea')
    if not container or container:isDestroyed() then return end
    container:destroyChildren()

    if errorText then
        addDescriptionText(container, errorText, "#d33c3c")
    end

    if text and text ~= "" then
        addDescriptionText(container, text, nil)
    end
end

local function formatNumberWithCommas(value)
    local sign = value < 0 and "-" or ""
    value = math.abs(value)
    local formattedValue = string.format("%d", value)
    formattedValue = formattedValue:reverse():gsub("(%d%d%d)", "%1,")
    formattedValue = formattedValue:reverse():gsub("^,", "")
    return sign .. formattedValue
end

local function getCoinsBalance()
    local function extractNumber(text)
        if type(text) ~= "string" then 
            return 0 
        end
        local numberStr = text:match("%d[%d,]*")
        if not numberStr then 
            return 0 
        end
        local cleanNumber = numberStr:gsub("[^%d]", "")
        return tonumber(cleanNumber) or 0
    end

    -- get coins: normal (non transferableCoins) | transfer(transferableCoins))
    local lblNormal = controllerShop.ui.lblCoins.lblTibiaCoins
    local lblTransfer = controllerShop.ui.lblCoins.lblTibiaTransfer

    local normalCoins = lblNormal and extractNumber(lblNormal:getText()) or 0
    local transferableCoins = lblTransfer and extractNumber(lblTransfer:getText()) or 0

    return normalCoins, transferableCoins
end

local function fixServerNoSend0xF2()
    if a0xF2 then
        local player = g_game.getLocalPlayer()
        local coin, transfer = getCoinsBalance()
        local coinBalance = g_game.getLocalPlayer():getResourceBalance(ResourceTypes.COIN_NORMAL)
        local transferBalance = player:getResourceBalance(ResourceTypes.COIN_TRANSFERRABLE)
        if not coin or not transfer or coin ~= coinBalance or transfer ~= transferBalance then
            controllerShop.ui.lblCoins.lblTibiaCoins:setText(formatNumberWithCommas(coinBalance))
    
            if transfer ~= transferBalance then
                controllerShop.ui.lblCoins.lblTibiaTransfer:setText(
                    string.format("(Including: %s", formatNumberWithCommas(transferBalance))
                )
            end
            local packet2 = GameStore.SendingPackets.S_CoinBalanceUpdating
            g_logger.warning(string.format("[game_store BUG] Check 0x%X (%d) on server  onParseStoreGetCoin", packet2, packet2))
        end 
    end
end

local function convert_timestamp(timestamp)
    local fecha_hora = os.date("%Y-%m-%d, %H:%M:%S", timestamp)
    return fecha_hora
end

local function getProductData(product)
    local outfit = product.outfit or {}
    local colors = {
        head = product.outfitHead or outfit.lookHead,
        body = product.outfitBody or outfit.lookBody,
        legs = product.outfitLegs or outfit.lookLegs,
        feet = product.outfitFeet or outfit.lookFeet,
    }
    if product.itemId or product.itemType then
        return { VALOR = "item", ID = product.itemId or product.itemType }
    elseif product.icon then
        return { VALOR = "icon", ID = product.icon }
    elseif product.outfitId or product.mountId or product.mountClientId or product.sexId then
        return { VALOR = "outfit", ID = product.outfitId or product.mountId or product.mountClientId or product.sexId,
                 colors = colors }
    elseif product.maleOutfitId then
        return { VALOR = "outfit", ID = product.maleOutfitId, colors = colors }
    end
end

local function createProductImage(imageParent, data)
    local widget
    if data.VALOR == "item" then
        widget = g_ui.createWidget('UIItem', imageParent)
        widget:setVirtual(true)
        widget:setItemId(data.ID)
        widget:setCenterContent(true) -- real size, not stretched over the box
    elseif data.VALOR == "icon" then
        widget = g_ui.createWidget('UIWidget', imageParent)
        widget:setImageSmooth(false)
        setImagenHttp(widget, "64/" .. data.ID, false)
    else
        widget = g_ui.createWidget('UICreature', imageParent)
        widget:setCenter(true)
        local outfit = { type = data.ID }
        for part, color in pairs(data.colors or {}) do
            outfit[part] = color
        end
        widget:setOutfit(outfit)
        widget:getCreature():setStaticWalking(1000)
    end
    widget:setPhantom(true)
    widget:fill('parent')
end

local function isTransferableCoin(offer)
    return offer.coinType == GameStore.CoinType.Transferable
end

local function canAfford(offer)
    local normalCoins, transferableCoins = getCoinsBalance()
    local balance = isTransferableCoin(offer) and transferableCoins or (normalCoins + transferableCoins)
    return balance >= offer.price
end

local function setPrice(widget, offer, centered)
    widget:setText(formatNumberWithCommas(offer.price))
    widget:setIcon(isTransferableCoin(offer) and "/game_store/images/icon-tibiacointransferable" or
        "/game_store/images/icon-tibiacoin")
    widget:setColor(canAfford(offer) and "#c0c0c0" or "#d33c3c")
    if centered then
        widget:setIconOffset({ x = math.floor(widget:getTextSize().width / 2), y = 0 })
    end
end

-- product of a list: picture, name and one price per amount
local function createProductRow(list, product, offers)
    local row = g_ui.createWidget('StoreProductRow', list)
    row.product, row.type = product, product.type
    row:getChildById('lblName'):setText(product.name)

    local stack = row:getChildById('StackOffers')
    stack:setHeight(#offers * 23 - 3)
    for _, offer in ipairs(offers) do
        local line = g_ui.createWidget('StoreRowPrice', stack)
        line:setId(tostring(offer.id))
        setPrice(line:getChildById('price'), offer)
        if #offers > 1 or (offer.count and offer.count > 1) then
            line:getChildById('count'):setText((offer.count and offer.count > 0 and offer.count or 1) .. "x")
        end
        if offer.disabled then
            row:setOpacity(0.5)
        end
    end

    local state = offers[1] and offers[1].state
    if state == GameStore.States.STATE_NEW or state == GameStore.States.STATE_SALE then
        local flag = row:getChildById('flag')
        -- the green "new" triangle is drawn for the left corner, the red "sale" one for the right corner
        if state == GameStore.States.STATE_NEW then
            flag:breakAnchors()
            flag:addAnchor(AnchorTop, 'image', AnchorTop)
            flag:addAnchor(AnchorLeft, 'image', AnchorLeft)
            flag:setMarginLeft(1)
        end
        flag:setImageSource(state == GameStore.States.STATE_NEW and "/game_store/images/button-store-new" or
            "/game_store/images/button-store-sale")
        flag:setVisible(true)
    end

    local data = getProductData(product)
    if data then
        createProductImage(row:getChildById('image'), data)
    end
    return row
end

-- /*=============================================
-- =    behavior categories and subcategories    =
-- =============================================*/

local function forEachMenuButton(callback)
    local list = controllerShop.ui.menuPanel.listCategory
    for _, widget in ipairs(list:getChildren()) do
        if widget.Button then
            callback(widget.Button)
            for subId in ipairs(widget.subCategories or {}) do
                local subWidget = widget:getChildById(subId)
                if subWidget and subWidget.Button then
                    callback(subWidget.Button)
                end
            end
        end
    end
end

local function disableAllButtons()
    local panel = controllerShop.ui.panelItem
    panel:getChildById('StackOffers'):destroyChildren()
    panel:getChildById('image'):destroyChildren()
    forEachMenuButton(function(button) button:setEnabled(false) end)
    offerDescriptions = {}
end

local function enableAllButtons()
    forEachMenuButton(function(button) button:setEnabled(true) end)
end

local function setSelected(button, selected)
    button:setChecked(selected)
end

local function setOpened(widget, opened)
    local count = #(widget.subCategories or {})
    for subId = 1, count do
        local subWidget = widget:getChildById(subId)
        subWidget:setVisible(opened)
        subWidget.Marker:setVisible(false)
        setSelected(subWidget.Button, false)
    end
    widget:setHeight(opened and (22 + count * 20) or 22)
    widget.Button.Arrow:setVisible(count > 0 and not opened)
end

local SEARCH_ID = "SearchResults"

local function resetMenu()
    for _, widget in ipairs(controllerShop.ui.menuPanel.listCategory:getChildren()) do
        -- the entry of the search results only exists while they are shown
        if widget:getId() == SEARCH_ID then
            widget:destroy()
        elseif widget.Button then
            setSelected(widget.Button, false)
            setOpened(widget, false)
        end
    end
end

local function selectSubCategory(widget, subWidget)
    for subId in ipairs(widget.subCategories) do
        local other = widget:getChildById(subId)
        other.Marker:setVisible(other == subWidget)
        setSelected(other.Button, other == subWidget)
    end
end

-- a category with subcategories opens and marks the first one; the others stay pressed
local function selectCategory(widget)
    resetMenu()
    if widget.subCategories then
        setOpened(widget, true)
        selectSubCategory(widget, widget:getChildById(1))
    else
        setSelected(widget.Button, true)
    end
    controllerShop.ui.openedCategory = widget
end

-- "Search Results": last entry of the menu, pressed while the results are on screen
local function showSearchEntry()
    resetMenu()
    local widget = g_ui.createWidget("StoreCategory", controllerShop.ui.menuPanel.listCategory)
    widget:setId(SEARCH_ID)
    widget.open = SEARCH_ID
    widget.Button:setIcon("/game_store/images/icon-store-search-result")
    widget.Button:setText("Search Results")
    setSelected(widget.Button, true)
    controllerShop.ui.openedCategory = widget
end

-- marks the category or subcategory whose products are on screen: they can also be reached from
-- outside the menu (an item of Home, a link of the server)
local function showInMenu(name)
    local list = controllerShop.ui.menuPanel.listCategory
    for _, widget in ipairs(list:getChildren()) do
        if widget:getId() == name then
            -- a group already open keeps its marked subcategory
            if controllerShop.ui.openedCategory ~= widget then
                selectCategory(widget)
            end
            return
        end
        for subId in ipairs(widget.subCategories or {}) do
            local subWidget = widget:getChildById(subId)
            if subWidget and subWidget.open == name then
                selectCategory(widget)
                selectSubCategory(widget, subWidget)
                return
            end
        end
    end
end

local function createSubWidget(parent, subId, subButton)
    local subWidget = g_ui.createWidget("StoreSubCategory", parent)
    subWidget:setId(subId)
    setImagenHttp(subWidget.Button, subButton.icon, true)
    subWidget.Button:setText(subButton.text)
    subWidget.open = subButton.open

    subWidget:addAnchor(AnchorLeft, "parent", AnchorLeft)
    if subId == 1 then
        subWidget:addAnchor(AnchorTop, "Button", AnchorBottom)
    else
        subWidget:addAnchor(AnchorTop, "prev", AnchorBottom)
    end

    function subWidget.Button.onClick()
        disableAllButtons()
        selectCategory(parent)
        selectSubCategory(parent, subWidget)
        if subWidget.open == "Home" then
            g_game.sendRequestStoreHome()
        else
            g_game.requestStoreOffers(subButton.text, "", 0, 1)
        end
    end

    return subWidget
end

-- /*=============================================
-- =            Controller                   =
-- =============================================*/
controllerShop = Controller:new()
g_ui.importStyle("style/ui.otui")
controllerShop:setUI('game_store')
function controllerShop:onInit()
    controllerShop.ui:hide()

    local combos = controllerShop.ui.panelItem.comboBoxContainer
    for _, name in ipairs({ 'Most Popular First', 'Alphabetically', 'Newest First' }) do
        combos.MostPopularFirst:addOption(name)
    end
    combos.MostPopularFirst.onOptionChange = function()
        renderProductList()
    end

    controllerShop.ui.transferPoints.onClick = transferPoints
    controllerShop.ui.menuPanel.SearchEdit.onKeyPress = onSearchKeyPress
    controllerShop.ui.panelItem.listProduct.onChildFocusChange = chooseOffert
    controllerShop.ui.HomePanel.HomeRecentlyAdded.HomeProductos.onChildFocusChange = chooseHome
    -- /*=============================================
    -- =            Parse                         =
    -- =============================================*/

    controllerShop:registerEvents(g_game, {
        onParseStoreGetCoin = onParseStoreGetCoin,
        onParseStoreGetCategories = onParseStoreGetCategories,
        onParseStoreCreateHome = onParseStoreCreateHome,
        onParseStoreCreateProducts = onParseStoreCreateProducts,
        onParseStoreGetHistory = onParseStoreGetHistory,
        onParseStoreGetPurchaseStatus = onParseStoreGetPurchaseStatus,
        onParseStoreOfferDescriptions = onParseStoreOfferDescriptions,
        onParseStoreError = onParseStoreError,
        onStoreInit = onStoreInit
    })
end

function controllerShop:onGameStart()
    oldProtocol = g_game.getClientVersion() < 1310
end

function controllerShop:onGameEnd()
    if controllerShop.ui:isVisible() then
        controllerShop.ui:hide()
    end

    destroyWindow({transferPointsWindow, changeNameWindow, acceptWindow, processingWindow,messageBox})
end

function controllerShop:onTerminate()
    destroyWindow({transferPointsWindow, changeNameWindow, acceptWindow, processingWindow,messageBox})
end

-- /*=============================================
-- =            Parse                           =
-- =============================================*/

function onStoreInit(url, coinsPacketSize)
    if url and url ~= "" then
        GameStore.website.IMAGES_URL = url
    end
end

function onParseStoreGetCoin(getTibiaCoins, getTransferableCoins)
    a0xF2 = false
    controllerShop.ui.lblCoins.lblTibiaCoins:setText(formatNumberWithCommas(getTibiaCoins))
    controllerShop.ui.lblCoins.lblTibiaTransfer:setText(string.format("(Including: %s",
        formatNumberWithCommas(getTransferableCoins)))
end

function onParseStoreOfferDescriptions(offerId, description)
    offerDescriptions[offerId] = {
        id = offerId,
        description = description
    }
end

function onParseStoreGetPurchaseStatus(purchaseStatus)
    destroyWindow({processingWindow, messageBox})
    controllerShop.ui:hide()
    messageBox = g_ui.createWidget('confirmarSHOP', g_ui.getRootWidget())
    messageBox.Box:setText(purchaseStatus)
    messageBox.buttonAnimation.animation:setImageClip("0 0 108 108")
    messageBox.buttonAnimation.onClick = function(widget)
        messageBox.buttonAnimation:disable()
        local phase = 0
        local animationEvent = periodicalEvent(function()
            if messageBox and messageBox.buttonAnimation and messageBox.buttonAnimation.animation then
                messageBox.buttonAnimation.animation:setImageClip((phase % 13 * 108) .. " 0 108 108")
                phase = phase + 1
                if phase >= 12 then
                    phase = 11
                end
            end
        end, function()
            return messageBox and messageBox.buttonAnimation and messageBox.buttonAnimation.animation
        end, 120, 120)
        controllerShop:scheduleEvent(function()
            destroyWindow({messageBox})
            controllerShop.ui:show()
            if animationEvent then
                removeEvent(animationEvent)
                animationEvent = nil
            end
            fixServerNoSend0xF2()
            g_game.sendRequestStorePremiumBoost() -- fix: request and refresh store to prevent XP Boost purchase bug
        end, 2000)
    end
end

local currentProducts = {}

local function sortedProducts()
    local products = {}
    for index, product in ipairs(currentProducts) do
        products[#products + 1] = { product = product, index = index }
    end
    local option = controllerShop.ui.panelItem.comboBoxContainer.MostPopularFirst:getCurrentOption()
    local order = option and option.text or 'Most Popular First'
    if order == 'Alphabetically' then
        table.sort(products, function(a, b)
            return a.product.name:lower() < b.product.name:lower()
        end)
    elseif order == 'Newest First' then
        table.sort(products, function(a, b)
            local x, y = a.product.stateNewUntil or 0, b.product.stateNewUntil or 0
            if x ~= y then
                return x > y
            end
            return a.index < b.index
        end)
    end
    return products
end

function renderProductList()
    local listProduct = controllerShop.ui.panelItem.listProduct
    listProduct:destroyChildren()
    fixServerNoSend0xF2()
    if #currentProducts == 0 then
        local panel = controllerShop.ui.panelItem
        panel:getChildById('lblName'):setText("")
        renderDescription(panel, "")
    end
    for _, entry in ipairs(sortedProducts()) do
        local product = entry.product
        createProductRow(listProduct, product, product.subOffers or { product })
    end
end

function onParseStoreCreateProducts(storeProducts)
    if not storeProducts then
        return
    end
    local comboBox = controllerShop.ui.panelItem.comboBoxContainer.showAll
    comboBox:clearOptions()
    comboBox:addOption("Show All")
    local filters = storeProducts.menuFilter or {}
    for _, filter in ipairs(filters) do
        comboBox:addOption(filter)
    end
    comboBox:setEnabled(#filters > 0)

    if storeProducts.categoryName == "Search" then
        showSearchEntry()
    else
        showInMenu(storeProducts.categoryName)
    end

    reasonCategory = storeProducts.disableReasons
    currentProducts = storeProducts.offers
    showPanel("panelItem")
    renderProductList()

    local listProduct = controllerShop.ui.panelItem.listProduct
    controllerShop:scheduleEvent(function()
        local redirectId = storeProducts.redirectId
        if redirectId and type(redirectId) == "number" and redirectId ~= 0 then -- home behavior
            for _, child in ipairs(listProduct:getChildren()) do
                for _, subOffer in ipairs(child.product.subOffers or { child.product }) do
                    if subOffer.id == redirectId then
                        listProduct:focusChild(child)
                        listProduct:ensureChildVisible(child)
                        return
                    end
                end
            end
        else
            local firstChild = listProduct:getFirstChild()
            if firstChild and firstChild:isEnabled() then
                listProduct:focusChild(firstChild)
                listProduct:ensureChildVisible(firstChild)
            end
        end
    end, 300, 'onParseStoreOfferDescriptionsSafeDelay')

    enableAllButtons()
    fixServerNoSend0xF2()
end

function onParseStoreCreateHome(offer)
    local homeProductos = controllerShop.ui.HomePanel.HomeRecentlyAdded.HomeProductos
    homeProductos:destroyChildren()
    fixServerNoSend0xF2()
    for _, product in ipairs(offer.offers) do
        createProductRow(homeProductos, product, { { id = product.id, price = product.price, coinType = product.coinType,
                                                    disabled = product.disabled } })
    end

    bannersHome = table.copy(offer.banners or {})
    currentIndex = #bannersHome > 0 and math.random(1, #bannersHome) or 1
    local banner = bannersHome[currentIndex]
    local bannerImage = controllerShop.ui.HomePanel.bannerFrame.HomeImagen
    if banner then
        setImagenHttp(bannerImage, banner.image, false)
    else
        bannerImage.imageAddress = nil
        bannerImage:setIcon("")
        bannerImage:setImageSource("")
    end

    enableAllButtons()
    showPanel("HomePanel")
    fixServerNoSend0xF2()
end

function onParseStoreGetHistory(currentPage, pageCount, historyData)
    local transferHistory = controllerShop.ui.transferHistory.historyPanel
    transferHistory:destroyChildren()
    local headerRow = g_ui.createWidget("StoreHistoryRow", transferHistory)
    headerRow:setBackgroundColor("#363636")
    headerRow.date:setText("Date")
    headerRow.Balance:setText("Balance")
    headerRow.Description:setText("Description")
    controllerShop.ui.transferHistory.lblPage:setText(string.format("Page %d/%d", currentPage + 1, pageCount))
    for i, data in ipairs(historyData) do
        local row = g_ui.createWidget("StoreHistoryRow", transferHistory)
        row.date:setText(convert_timestamp(data[1]))
        local balance = data[3]
        row.Balance:setText(formatNumberWithCommas(balance))
        row.Balance:setColor(balance < 0 and "#d33c3c" or "#3cd33c")
        row.Description:setText(data[5])
        row.Balance:setIcon(data[4] == GameStore.CoinType.Transferable and
                            "/game_store/images/icon-tibiacointransferable" or
                            "/game_store/images/icon-tibiacoin")
        row:setBackgroundColor(i % 2 == 0 and "#484848" or "#414141")
    end
    showPanel("transferHistory")
end

function onParseStoreGetCategories(buttons)
    local listCategory = controllerShop.ui.menuPanel.listCategory
    if listCategory:getChildCount() > 0 then
        return
    end

    local categories = {}
    if not oldProtocol then
        categories = {
            ["Home"] = {
                ["subCategories"] = {},
                ["name"] = "Home",
                ["icons"] = {
                    [1] = "icon-store-home.png"
                },
                ["state"] = 0
            }
        }
    end

    local subcategories = {}

    for _, button in ipairs(buttons) do
        if not button.parent then
            categories[button.name] = button
            categories[button.name].subCategories = {}
        else
            table.insert(subcategories, button)
        end
    end

    for _, subcat in ipairs(subcategories) do
        if categories[subcat.parent] then
            table.insert(categories[subcat.parent].subCategories, subcat)
        end
    end

    local orderedCategoryNames = {"Home", "Premium Time", "Consumables", "Bundles", "Cosmetics", "Houses", "Boosts",
                                "Extras", "Tournament"}

    local priority = {}
    for index, name in ipairs(orderedCategoryNames) do
        priority[name] = index
    end

    local categoryArray = {}
    for name, data in pairs(categories) do
        table.insert(categoryArray, data)
    end

    -- Ordenar el array
    table.sort(categoryArray, function(a, b)
        local prioA = priority[a.name] or math.huge
        local prioB = priority[b.name] or math.huge
        return prioA < prioB
    end)

    for _, category in ipairs(categoryArray) do
        local widget = g_ui.createWidget("StoreCategory", listCategory)
        widget:setId(category.name)
        if category.icons[1] == "icon-store-home.png" then
            widget.Button:setIcon("/game_store/images/icon-store-home")
        else
            setImagenHttp(widget.Button, "13/" .. category.icons[1], true)
        end

        widget.Button:setText(category.name)
        widget.open = category.name

        if #category.subCategories > 0 then
            widget.subCategories = category.subCategories
            widget.Button.Arrow:setVisible(true)
            for subId, subButton in ipairs(category.subCategories) do
                createSubWidget(widget, subId, {
                    text = subButton.name,
                    icon = "13/" .. subButton.icons[1],
                    open = subButton.name
                })
            end
        end

        widget.Button.onClick = function()
            disableAllButtons()
            selectCategory(widget)
            if category.name == "Home" then
                g_game.sendRequestStoreHome()
            else
                g_game.requestStoreOffers(category.name, "", 0, 1)
            end
        end
    end

    local firstCategory = listCategory:getChildByIndex(1)
    if controllerShop.ui.openedCategory == nil and firstCategory then
        firstCategory.Button:onClick()
    end
end

function onParseStoreError(errorMessage)
    destroyWindow(processingWindow)
    displayErrorBox(controllerShop.ui:getText(), errorMessage)
end

-- /*=============================================
-- =            buttons                          =
-- =============================================*/

function hide()
    if not controllerShop.ui then
        return
    end
    controllerShop.ui:hide()
end

function toggle()
    if not controllerShop.ui then
        return
    end

    if controllerShop.ui:isVisible() then
        return hide()
    end
    show()
end

function show()
    if not controllerShop.ui then
        return
    end

    controllerShop.ui:show()
    controllerShop.ui:raise()
    controllerShop.ui:focus()

    g_game.openStore()
    controllerShop:scheduleEvent(function()
        if controllerShop.ui.menuPanel.listCategory:getChildCount() == 0 then
            g_game.sendRequestStoreHome() -- fix 13.10
            local packet1 = GameStore.RecivedPackets.C_OpenStore
            g_logger.warning(string.format("[game_store BUG] Check 0x%X (%d) L827", packet1, packet1))
        end
    end, 1000, function() return 'serverNoSendPackets0xF20xFA' end)
end



function getUI()
    return controllerShop.ui
end

function getCoinsWebsite()
    if GameStore.website.WEBSITE_GETCOINS ~= "" then
        g_platform.openUrl(GameStore.website.WEBSITE_GETCOINS)
    else
        sendMessageBox("Error", "No data for store URL.")
    end
end
-- /*=============================================
-- =            History                         =
-- =============================================*/

function toggleTransferHistory()
    if controllerShop.ui.transferHistory:isVisible() then
        if controllerShop.ui.openedCategory and controllerShop.ui.openedCategory:getId() == "Home" then
            showPanel("HomePanel")
        else
            showPanel("panelItem")
        end
    else
        g_game.requestTransactionHistory()
    end
end

function requestTransactionHistory(widget)
    local currentPage, pageCount = getPageLabelHistory()
    local newPage = currentPage + (widget:getId() == "btnNextPage" and 1 or -1)
    
    if newPage > 0 and newPage <= pageCount then
        g_game.requestTransactionHistory(newPage - 1)
    end
end

-- option of client_options (Options > Gameplay); the key used before it existed is moved to it once
local CONFIRM_OPTION = "confirmStorePurchases"
local OLD_SKIP_KEY = "store_skip_purchase_confirmation"

local function confirmPurchases()
    local options = modules.client_options
    if g_settings.getBoolean(OLD_SKIP_KEY) then
        g_settings.remove(OLD_SKIP_KEY)
        if options then
            options.setOption(CONFIRM_OPTION, false)
        end
        return false
    end
    if not options then
        return true
    end
    return options.getOption(CONFIRM_OPTION) ~= false
end

-- "Confirmation of Purchase": picture, name and price; "Yes" calls accept
local function showPurchaseConfirmation(product, offer, data, accept)
    local window = g_ui.displayUI('style/confirmpurchase')
    local count = (offer.count and offer.count > 1) and (offer.count .. "x ") or ""
    window.details.product:setText(count .. product.name)
    window.details.price:setText("Price: " .. formatNumberWithCommas(offer.price) ..
        (isTransferableCoin(offer) and " Transferable Coins" or " Coins"))
    if data then
        createProductImage(window.image, data)
    end

    local checkbox = window:recursiveGetChildById('dontShowAgain')
    local function confirm()
        -- only remembered with a "Yes", so that a refused purchase never buys by itself later
        if checkbox:isChecked() then
            if modules.client_options then
                modules.client_options.setOption(CONFIRM_OPTION, false)
            end
        end
        accept()
    end
    local function cancel()
        destroyWindow(window)
    end

    window.yes.onClick = confirm
    window.no.onClick = cancel
    window.onEnter = confirm
    window.onEscape = cancel
    window:raise()
    window:focus()
    return window
end

-- /*=============================================
-- =            focusedChild                     =
-- =============================================*/

function chooseOffert(self, focusedChild)
    if not focusedChild then
        return
    end

    local product = focusedChild.product
    local panel = controllerShop.ui.panelItem
    panel:getChildById('lblName'):setText(product.name)
    local description = product.description or ""
    local subOffers = product.subOffers or {}
    if not table.empty(subOffers) then
        local descriptionInfo = offerDescriptions[subOffers[1].id] or { id = 0xFFFF, description = "" }
        description = descriptionInfo.description
    end

    renderDescription(panel, description)

    local data = getProductData(product)
    local imagePanel = panel:getChildById('image')
    imagePanel:destroyChildren()
    if data then
        createProductImage(imagePanel, data)
    end
    fixServerNoSend0xF2()

    local offerStackPanel = panel:getChildById('StackOffers')
    offerStackPanel:destroyChildren()

    local offers = not table.empty(subOffers) and subOffers or { product }
    for _, offer in ipairs(offers) do
        local offerPanel = g_ui.createWidget('StoreOfferPanel', offerStackPanel)

        local priceLabel = offerPanel:getChildById('lblPrice')
        setPrice(priceLabel, offer, true)

        local itemCount = (offer.count and offer.count > 0) and offer.count or 1
        if itemCount > 1 then
            offerPanel:getChildById('btnBuy'):setText("Buy " .. itemCount .. "x")
        end

        if product.configurable then
            offerPanel:getChildById('btnBuy'):setText("Configurable")
        end

        local isTransferable = isTransferableCoin(offer)
        offerPanel:getChildById('btnBuy'):setEnabled(canAfford(offer))

        if offer.disabled then
            local btnBuy = offerPanel:getChildById('btnBuy')
            btnBuy:disable()
            btnBuy:setOpacity(0.8)
            renderDescription(panel, description,
                "The product is currently not available for this character. See the buy button tooltip for details.")
            if offer.reasonIdDisable then
                local tooltipOverlay = g_ui.createWidget('UIWidget', offerPanel)
                tooltipOverlay:setId('tooltipOverlay')
                tooltipOverlay:setFocusable(false)
                local reasonText = oldProtocol and offer.reasonIdDisable or reasonCategory[offer.reasonIdDisable + 1]
                tooltipOverlay:parseColoreDisplayToolTip(string.format(
                    "[color=#ff0000]The product is not available for this character:\n\n- %s[/color]",
                    reasonText
                ))
                tooltipOverlay:setOpacity(0)
                tooltipOverlay:addAnchor(AnchorLeft, btnBuy:getId(), AnchorLeft)
                tooltipOverlay:addAnchor(AnchorRight, btnBuy:getId(), AnchorRight)
                tooltipOverlay:addAnchor(AnchorTop, btnBuy:getId(), AnchorTop)
                tooltipOverlay:addAnchor(AnchorBottom, btnBuy:getId(), AnchorBottom)
            end
        end

        -- 👇 Confirmação corrigida
        offerPanel:getChildById('btnBuy').onClick = function(widget)
            if acceptWindow then
                destroyWindow(acceptWindow)
            end

            if product.configurable or product.name == "Character Name Change" then
                return displayChangeName(offer, product)
            end

            if product.name == "Hireling Apprentice" then
                return displayErrorBox(controllerShop.ui:getText(), "not yet, UI missing")
            end

            local function acceptFunc()
                fixServerNoSend0xF2()
                local latestNormal, latestTransferable = getCoinsBalance()
                local latestCurrentBalance = isTransferable and latestTransferable or (latestNormal + latestTransferable)

                if latestCurrentBalance >= offer.price then
                    g_game.buyStoreOffer(offer.id, GameStore.ClientOfferTypes.CLIENT_STORE_OFFER_OTHER)
                    local closeWindow = function() destroyWindow(processingWindow) end
                    controllerShop.ui:hide()
                    processingWindow = displayGeneralBox(
                        'Processing purchase.', 
                        'Your purchase is being processed',
                        {
                          { text = tr('ok'),  callback = closeWindow },
                          anchor = 50
                        }, 
                        closeWindow, 
                        closeWindow
                    )
                else
                    displayErrorBox(controllerShop.ui:getText(), tr("You don't have enough coins"))
                end
                destroyWindow(acceptWindow)
            end

            if not confirmPurchases() then
                return acceptFunc()
            end
            acceptWindow = showPurchaseConfirmation(product, offer, data, acceptFunc)
        end
    end
end


-- /*=============================================
-- =            Home                             =
-- =============================================*/

function chooseHome(self, focusedChild)
    if not focusedChild then
        return
    end
    local product = focusedChild.product
    local panel = controllerShop.ui.HomePanel.HomeRecentlyAdded.HomeProductos
    g_game.sendRequestStoreOfferById(product.id)
end

function changeImagenHome(direction)
    if #bannersHome == 0 then
        return
    end
    if direction == "nextImagen" then
        currentIndex = currentIndex % #bannersHome + 1
    elseif direction == "prevImagen" then
        currentIndex = (currentIndex - 2) % #bannersHome + 1
    end
    setImagenHttp(controllerShop.ui.HomePanel.bannerFrame.HomeImagen, bannersHome[currentIndex].image, false)
end

-- /*=============================================
-- =            Behavior  Change Name            =
-- =============================================*/

function displayChangeName(offer, product)
    controllerShop.ui:hide()
    destroyWindow(changeNameWindow)
    changeNameWindow = g_ui.displayUI('style/changename')
    changeNameWindow:show()
    local newName = changeNameWindow:getChildById('transferPointsText')
    newName:setText('')
    local function closeWindow()
        newName:setText('')
        changeNameWindow:setVisible(false)
    end
    changeNameWindow.closeButton.onClick = closeWindow
    changeNameWindow.buttonOk.onClick = function()
        local offerType = GameStore.ClientOfferTypes.CLIENT_STORE_OFFER_NAMECHANGE
        if product and (product.name == "Hireling Apprentice" or string.find(string.lower(product.name), "hireling")) then
            offerType = GameStore.ClientOfferTypes.CLIENT_STORE_OFFER_HIRELING
        end
        g_game.buyStoreOffer(offer.id, offerType, newName:getText())
        closeWindow()
    end
    changeNameWindow.onEscape = function()
        destroyWindow(changeNameWindow)
    end
end

-- /*=============================================
-- =            Button TransferPoints            =
-- =============================================*/

function transferPoints()
    destroyWindow(transferPointsWindow)
    transferPointsWindow = g_ui.displayUI('style/transferpoints')
    transferPointsWindow:show()
    transferPointsWindow:raise()
    transferPointsWindow:focus()

    local playerBalance = g_game.getLocalPlayer():getResourceBalance(ResourceTypes.COIN_TRANSFERRABLE)
    fixServerNoSend0xF2()

    local normalCoins, transferableCoins = getCoinsBalance()

    if playerBalance == 0 then
        playerBalance = transferableCoins -- temp fix canary 1340
    end

    transferPointsWindow.giftable:setText(formatNumberWithCommas(playerBalance))

    local initialValue, minimumValue = 0, 0
    if playerBalance >= 25 then
        initialValue = 25
        minimumValue = 25
    end

    transferPointsWindow.amountBar:setStep(25)
    transferPointsWindow.amountBar:setMinimum(minimumValue)
    local maxStep = math.floor(playerBalance / 25) * 25 -- coins multiple 25
    transferPointsWindow.amountBar:setMaximum(maxStep)
    transferPointsWindow.amountBar:setValue(initialValue)
    transferPointsWindow.amount:setText(formatNumberWithCommas(initialValue))

    local sliderButton = transferPointsWindow.amountBar:getChildById('sliderButton')
    if sliderButton then
        sliderButton:setEnabled(true)
        sliderButton:setVisible(true)
    end

    transferPointsWindow.onEscape = function()
        destroyWindow(transferPointsWindow)
    end

    -- "Gift" only works with a recipient and an amount
    local recipient = transferPointsWindow.transferPointsText
    local function updateGiftButton()
        transferPointsWindow.buttonOk:setEnabled(recipient:getText():trim():len() >= 3 and initialValue > 0)
    end
    recipient.onTextChange = updateGiftButton
    updateGiftButton()
    recipient:focus()

    local lastDisplayedValue = initialValue
    transferPointsWindow.amountBar.onValueChange = function(scrollbar, value)
        -- Round to the nearest multiple of 25
        local val = math.floor((value + 12) / 25) * 25
        
        -- Only update the display if the value has changed
        if val ~= lastDisplayedValue then
            lastDisplayedValue = val
            transferPointsWindow.amount:setText(formatNumberWithCommas(val))
        end
    end

    transferPointsWindow.closeButton.onClick = function()
        destroyWindow(transferPointsWindow)
    end

    transferPointsWindow.buttonOk.onClick = function()
        local receipient = transferPointsWindow.transferPointsText:getText():trim()
        local amount = transferPointsWindow.amountBar:getValue()

        if receipient:len() < 3 then
            return
        end
        if amount < 1 or playerBalance < amount then
            return
        end

        g_game.transferCoins(receipient, amount)
        destroyWindow(transferPointsWindow)
    end
end




-- /*=============================================
-- =            Search Button            =
-- =============================================*/

function search()
    local field = controllerShop.ui.menuPanel.SearchEdit
    local text = field:getText()
    if text == "" then
        return
    end
    g_game.sendRequestStoreSearch(text, 0, 1)
    field:setText("")
end

function onSearchTextChange(widget)
    local button = controllerShop.ui.menuPanel.SearchButton
    local empty = widget:getText() == ""
    button:setEnabled(not empty)
    button.dither:setVisible(empty)
end

-- connected in onInit: the callbacks written in the OTUI only receive "self"
function onSearchKeyPress(widget, keyCode)
    if keyCode == KeyEnter then
        search()
        return true
    end
    return false
end

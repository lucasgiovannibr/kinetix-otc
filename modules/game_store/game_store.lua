-- Auxiliar miniWindows
local acceptWindow = nil
local changeNameWindow = nil
local transferPointsWindow = nil
local processingWindow = nil
local messageBox = nil


local coinPacketSize = 25 -- coins are gifted in multiples of it; the server sends it at login
local openingShortcut = false -- the Store is being opened on the page of a shortcut
-- where the Store button opens the Store (official 0xA8); nil opens the Home. Opening the Store uses it up, as
-- in client.exe 1404d7e20
local storeDeepLink = nil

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
	CLIENT_STORE_OFFER_HIRELING = 3,
	CLIENT_STORE_OFFER_MAIN_CHARACTER = 4,
	CLIENT_STORE_OFFER_CONFIRMED = 6, -- after the text of 0xE1 type 6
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

-- A dialog of the Store never lies on top of it: the Store is hidden while any dialog is open and comes
-- back when the last one is destroyed.
local storeDialogs = {}
local restoreStore = false

local function openOverStore(window)
    if next(storeDialogs) == nil then
        restoreStore = controllerShop.ui:isVisible()
    end
    storeDialogs[window] = true
    controllerShop.ui:hide()
    connect(window, {
        onDestroy = function()
            storeDialogs[window] = nil
            if next(storeDialogs) == nil and restoreStore and g_game.isOnline() then
                controllerShop.ui:show()
                controllerShop.ui:raise()
                controllerShop.ui:focus()
            end
        end
    })
    window:raise()
    window:focus()
    return window
end

-- types of 0xE0 and the caption of each one (client.exe 15.40); 0xFE has 0 purchase and 1 transfer
local STORE_ERROR_PURCHASE_FAILED, STORE_ERROR_PURCHASE_ERROR = 0, 1
local STORE_ERROR_CAPTIONS = {
    [STORE_ERROR_PURCHASE_FAILED] = 'Purchase failed',
    [STORE_ERROR_PURCHASE_ERROR] = 'Purchase failed',
    [2] = 'Failed to retrieve Coins History',
    [3] = 'Failure!',
    [4] = 'Information',
}
local STORE_SUCCESS_TRANSFER = 1

-- message of the Store: bold text, as wide as the text needs
local function showStoreMessage(title, message)
    local box = displayErrorBox(title, message)
    local content = box.content
    content:setStyle('StoreMessageText')
    content:setTextAutoResize(false)
    content:setTextWrap(false)
    content:resizeToText()
    local width = math.max(246, math.min(600, content:getTextSize().width + 36))
    box:setWidth(width)
    content:setWidth(width - 32)
    content:setTextWrap(true)
    content:setText(message) -- wraps again, now with the final width
    content:resizeToText()
    content:setWidth(width - 32)
    content:setMarginTop(28) -- the text sits 4px higher than in the other message boxes
    box:setHeight(content:getHeight() + 84)
    return openOverStore(box)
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
        placeholder("/images/ui/dynamic-image-loading")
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

-- banners of the Home: they change by themselves, after the seconds sent by the server, and open the
-- offer they announce when the server tells which one it is
local bannerEvent = nil
local bannerSeconds = 0

local function showBanner(index)
    local widget = controllerShop.ui.HomePanel.bannerFrame.HomeImagen
    local banner = bannersHome[index]
    currentIndex = banner and index or 1
    if banner then
        setImagenHttp(widget, banner.image, false)
    else
        widget.imageAddress = nil
        widget:setIcon("")
        widget:setImageSource("")
    end
end

local function stopBannerRotation()
    if bannerEvent then
        removeEvent(bannerEvent)
        bannerEvent = nil
    end
end

-- also called after a click on an arrow: the new picture stays the whole time
local function restartBannerRotation()
    stopBannerRotation()
    if #bannersHome < 2 or bannerSeconds <= 0 then
        return
    end
    bannerEvent = cycleEvent(function()
        if controllerShop.ui:isVisible() and controllerShop.ui.HomePanel:isVisible() then
            showBanner(currentIndex % #bannersHome + 1)
        end
    end, bannerSeconds * 1000)
end

-- a banner of 0xFC Home names the page it opens as 0xA8 does (client.exe reads both with the structure 140657960)
local function openBanner()
    local banner = bannersHome[currentIndex]
    if not banner then
        return
    end
    local kind = banner.bannerType
    local request = getLinkRequest({
        actionType = kind, value = kind == 4 and banner.offerId or banner.value or 0, text = banner.text1 or '',
        subText = banner.text2 or '', sortOrder = banner.sortOrder or 0,
        source = banner.source or StoreSource.FeaturedOffer
    })
    if request then
        request()
    end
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
    ["{star}"]                    = {localImg = "/images/icons/icon-star-gold", text = ""},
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
        local tagText = (cap and tr(info.text, cap)) or (info.text ~= '' and tr(info.text) or '')
        local rest = trServer(lineText:sub(tagEnd + 1):match("^%s*(.-)%s*$"))
        lineText = ICON_INDENT .. (tagText ~= "" and (tagText .. " " .. rest) or rest)
    else
        lineText = trServer(lineText)
    end

    if style.italic then
        textWidget:setStyle('StoreTextItalic')
        textWidget:setWidth(261)
    end
    if style.unavailable then
        textWidget:setStyle('StoreTextUnavailable')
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

local function addDescriptionText(container, text, unavailable)
    local italic = false
    text = text:gsub("<br%s*/?>", "\n"):gsub("&nbsp;", " "):gsub("&#8226;", "\149")
    for line in (text .. "\n"):gmatch("([^\n]*)\n") do
        line = line:gsub("\r", "")
        local style = { unavailable = unavailable }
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

-- products of a bundle (0xFC: u16 n x {string16 name, Visual}, 15.40 client.exe): the C++ reader hands them over in
-- product.bundle as { name, type, icon | id | sex, maleOutfitId, femaleOutfitId, head, body, legs, feet }
-- Visual type: 0 icon, 1 mount, 2 outfit, 3 item, 4 hireling (Otc::GameStoreInfoType_t)
local function getBundleEntries(product)
    local entries = product and product.bundle
    if type(entries) ~= "table" then
        return {}
    end
    return entries
end

-- the Visual of a bundle entry with the field names of a product, for getProductData
local function getBundleVisual(entry)
    local kind = entry.type
    if kind == 0 then
        return { icon = entry.icon }
    elseif kind == 1 then
        return { mountId = entry.id }
    elseif kind == 2 then
        return { outfitId = entry.id, outfitHead = entry.head, outfitBody = entry.body, outfitLegs = entry.legs,
                 outfitFeet = entry.feet }
    elseif kind == 3 then
        return { itemId = entry.id }
    elseif kind == 4 then
        return { sex = entry.sex, maleOutfitId = entry.maleOutfitId, femaleOutfitId = entry.femaleOutfitId,
                 outfitHead = entry.head, outfitBody = entry.body, outfitLegs = entry.legs, outfitFeet = entry.feet }
    end
    return {}
end

-- forward declarations: these are defined further down, with the pictures of the products
local getProductData, createProductImage

-- StoreOfferPage.qml: below the description, "store_offer_bundle_contents" and one row per product, the 64x64
-- picture and the name on its right; nothing when the offer is not a bundle
local BUNDLE_PICTURE_SIZE = 64
local BUNDLE_ROW_SPACING = 4

local function addBundleContents(container, product)
    local entries = getBundleEntries(product)
    if #entries == 0 then
        return
    end
    -- StoreOfferPage.qml: qsTrId("store_offer_bundle_contents") = "This package contains:" (client.en.qm 15.40)
    local caption = g_ui.createWidget('DescriptionLine', container)
    caption:setMarginTop(BUNDLE_ROW_SPACING)
    local captionText = caption:getChildById('text')
    captionText:setText(tr('This package contains:'))
    captionText:setHeight(15)
    caption:setHeight(13)

    for _, entry in ipairs(entries) do
        local row = g_ui.createWidget('UIWidget', container)
        row:setId('bundleEntry')
        row:setHeight(BUNDLE_PICTURE_SIZE)
        row:setMarginTop(BUNDLE_ROW_SPACING)
        row:setPhantom(true)

        local picture = g_ui.createWidget('UIWidget', row)
        picture:setId('picture')
        picture:setSize({ width = BUNDLE_PICTURE_SIZE, height = BUNDLE_PICTURE_SIZE })
        picture:addAnchor(AnchorTop, 'parent', AnchorTop)
        picture:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        picture:setPhantom(true)
        local data = getProductData(getBundleVisual(entry))
        if data then
            createProductImage(picture, data)
        end

        local name = g_ui.createWidget('UILabel', row)
        name:setId('name')
        name:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
        name:addAnchor(AnchorLeft, 'picture', AnchorRight)
        name:addAnchor(AnchorRight, 'parent', AnchorRight)
        name:setMarginLeft(BUNDLE_ROW_SPACING)
        name:setHeight(15)
        name:setTextAlign(AlignLeft)
        -- same font and colour as the description ("Default" TibiaText)
        name:setFont(captionText:getFont())
        name:setColor(captionText:getColor())
        name:setText(trServer(entry.name or ''))
    end
end

local function renderDescription(panel, text, errorText, product)
    local descPanel = panel:getChildById('descriptionPanel')
    local container = descPanel and descPanel:getChildById('descriptionScrollArea')
    if not container or container:isDestroyed() then return end
    container:destroyChildren()

    if errorText then
        addDescriptionText(container, errorText .. (text and text ~= "" and "\n" or ""), true) -- and an empty line
    end

    if text and text ~= "" then
        addDescriptionText(container, text, false)
    end

    addBundleContents(container, product)
end

local function formatNumberWithCommas(value)
    local sign = value < 0 and "-" or ""
    value = math.abs(value)
    local formattedValue = string.format("%d", value)
    formattedValue = formattedValue:reverse():gsub("(%d%d%d)", "%1,")
    formattedValue = formattedValue:reverse():gsub("^,", "")
    return sign .. formattedValue
end

-- total and transferable coins, from the balance the server sends (0xDF), as the footer shows them
local function getCoinsBalance()
    local player = g_game.getLocalPlayer()
    if not player then
        return 0, 0
    end
    return player:getResourceBalance(ResourceTypes.COIN_NORMAL), player:getResourceBalance(ResourceTypes.COIN_TRANSFERRABLE)
end

-- the footer (TibiaCoinBalanceLongView) follows 0xDF by itself; refresh it when a screen asks for the balance
local function fixServerNoSend0xF2()
    if controllerShop.ui and controllerShop.ui.lblCoins then
        controllerShop.ui.lblCoins:refreshBalance()
    end
end

local function convert_timestamp(timestamp)
    local fecha_hora = os.date("%Y-%m-%d, %H:%M:%S", timestamp)
    return fecha_hora
end

-- Beds arrive from the server as a picture name only. They are drawn from the two items instead (the
-- pillow one and, a tile to the south, the blanket one), so the website does not need these pictures.
-- Ids as in the server catalog (gamestore/catalog/beds.lua); a bed missing here uses the picture.
local STORE_BEDS = {
    ["Flower_Bed.png"] = { 39788, 39789 },
    ["Grandiose_Bed.png"] = { 35936, 35937 },
    ["Homely_Bed.png"] = { 34320, 34321 },
    ["Knightly_Bed.png"] = { 39437, 39438 },
    ["Kraken_Bed.png"] = { 37201, 37202 },
    ["Log_Bed.png"] = { 37031, 37032 },
    ["Magnificent_Bed.png"] = { 35859, 35860 },
    ["Opulent_Kline.png"] = { 42359, 42360 },
    ["Ornate_Bed.png"] = { 35871, 35872 },
    ["Seafarer_Bed.png"] = { 42287, 42288 },
    ["Sleeping_Mat.png"] = { 37793, 37794 },
    ["Vengothic_Bed.png"] = { 35883, 35884 },
    ["Verdant_Bed.png"] = { 26096, 26097 },
    ["Wrought-Iron_Bed.png"] = { 35206, 35207 },
}

-- Same for the hireling skills, dresses and changes: drawn as the hireling wearing the dress. Male
-- outfits of HIRELING_OUTFITS_TABLE (server, libs/systems/hireling.lua), in the player's colors.
local STORE_HIRELINGS = {
    ["Hireling_Male.png"] = 1108,
    ["Hireling_Banker.png"] = 1110,
    ["Hireling_Trader.png"] = 1112,
    ["Hireling_Cook.png"] = 1114,
    ["Hireling_Steward.png"] = 1116,
    ["Hireling_Servant.png"] = 1118,
    ["Hireling_Bonelord.png"] = 1124,
    ["Hireling_Dragon.png"] = 1126,
    ["Hireling_Hydra.png"] = 1130,
    ["Hireling_Ferumbras.png"] = 1132,
}

local function getPlayerColors()
    local player = g_game.getLocalPlayer()
    local outfit = player and player:getOutfit() or {}
    return { head = outfit.head, body = outfit.body, legs = outfit.legs, feet = outfit.feet }
end

-- sex of a hireling, as in the offers and in the purchase (HIRELING_SEX on the server)
local SEX_MALE, SEX_FEMALE = 1, 2

-- male and female outfits of a product that shows a hireling, or nil
local function getHirelingOutfits(product)
    if product.maleOutfitId then
        return product.maleOutfitId, product.femaleOutfitId
    end
    local male = product.icon and STORE_HIRELINGS[product.icon]
    if male then
        return male, male - 1 -- the female outfit of a hireling is the id just before the male one
    end
end

-- name of the dress, for the products of "Hireling Dresses"
local function getDressName(product)
    local name = (product.name or ""):match("^(.+) Dress$")
    return name and getHirelingOutfits(product) and name or nil
end

-- "mount" or "outfit" for the products that the character can try on
local function getTryOnKind(product)
    if product.mountId then
        return "mount"
    elseif product.outfitId then
        return "outfit"
    end
end

getProductData = function(product)
    local entries = getBundleEntries(product)
    if #entries > 1 then
        local pictures = {}
        for _, entry in ipairs(entries) do
            pictures[#pictures + 1] = getProductData(getBundleVisual(entry))
        end
        if #pictures > 1 then
            return { VALOR = "bundle", pictures = pictures }
        end
    end

    local colors = { head = product.outfitHead, body = product.outfitBody, legs = product.outfitLegs, feet = product.outfitFeet }
    if product.itemId then
        return { VALOR = "item", ID = product.itemId }
    elseif product.icon then
        local bed = STORE_BEDS[product.icon]
        if bed then
            return { VALOR = "item", ID = bed[1], southID = bed[2] }
        end
        local hireling = STORE_HIRELINGS[product.icon]
        if hireling then
            local _, female = getHirelingOutfits(product)
            return { VALOR = "outfit", ID = product.chosenSex == SEX_FEMALE and female or hireling,
                     colors = getPlayerColors() }
        end
        return { VALOR = "icon", ID = product.icon }
    elseif product.outfitId or product.mountId then
        return { VALOR = "outfit", ID = product.outfitId or product.mountId, colors = colors }
    elseif product.maleOutfitId then
        local female = (product.chosenSex or product.sex) == SEX_FEMALE
        return { VALOR = "outfit", ID = female and product.femaleOutfitId or product.maleOutfitId, colors = colors }
    end
end

-- The official client shows one ready-made picture per bundle; here the products themselves are drawn together, in
-- two columns: two of them side by side, a third one centred below, four as 2x2. The others are only in the list
-- "This package contains:".
local BUNDLE_MAX_PICTURES = 4

-- a creature is drawn inside an area of 64x64, most of it empty for an outfit: in a smaller box only what does not fit
-- is reduced, so the character is not half the size of the other products
local CREATURE_AREA = 64
local SPRITE_SIZE = 32

local function fitCreature(widget, cell, tries)
    if cell >= CREATURE_AREA or widget:isDestroyed() or widget:getClassName() ~= 'UICreature' then
        return
    end
    local visible = widget:getCreature():getExactSize(0, 0, 0, 0, 0)
    if visible <= SPRITE_SIZE then
        -- the sprites are still loading (the engine answers its minimum, 32): the whole area stays inside the box
        -- until the size is known
        tries = tries or 0
        if tries < 40 then
            scheduleEvent(function() fitCreature(widget, cell, tries + 1) end, 50)
        end
        return
    end
    local size = math.max(cell, math.min(CREATURE_AREA, math.floor(CREATURE_AREA * cell / visible)))
    widget:breakAnchors()
    widget:setSize({ width = size, height = size })
    widget:addAnchor(AnchorHorizontalCenter, 'parent', AnchorHorizontalCenter)
    widget:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
end

local function createBundleImage(imageParent, pictures)
    local grid = g_ui.createWidget('UIWidget', imageParent)
    grid:setId('bundlePicture')
    grid:fill('parent')
    local area = imageParent:getPaddingRect()
    local cell = math.floor(math.min(area.width, area.height) / 2)
    local count = math.min(#pictures, BUNDLE_MAX_PICTURES)
    local rows = math.ceil(count / 2)
    local left = math.floor((area.width - cell * 2) / 2)
    local top = math.floor((area.height - cell * rows) / 2)
    for i = 1, count do
        local column = (i - 1) % 2
        local alone = i == count and column == 0
        local picture = g_ui.createWidget('UIWidget', grid)
        picture:setSize({ width = cell, height = cell })
        picture:addAnchor(AnchorTop, 'parent', AnchorTop)
        picture:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        picture:setMarginTop(top + math.floor((i - 1) / 2) * cell)
        picture:setMarginLeft(left + (alone and math.floor(cell / 2) or column * cell))
        picture:setPhantom(true)
        fitCreature(createProductImage(picture, pictures[i]), cell)
    end
    return grid
end

createProductImage = function(imageParent, data)
    local widget
    if data.VALOR == "bundle" then
        widget = createBundleImage(imageParent, data.pictures)
    elseif data.VALOR == "item" then
        widget = g_ui.createWidget('UIItem', imageParent)
        widget:setVirtual(true)
        widget:setItemId(data.ID)
        widget:setCenterContent(true) -- real size, not stretched over the box
        if data.southID then
            widget:setSouthPartnerId(data.southID)
        end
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
    widget.isPicture = true
    widget:setPhantom(true)
    widget:fill('parent')
    return widget
end

-- The server sends the charges of these products in the same field as the amount of the others:
-- exercise weapons, kegs, casks and gold converters. Their number is not how many items are bought.
local function isChargeProduct(product)
    local name = product.name or ""
    return name:find("Exercise ") ~= nil or name:find("Keg$") ~= nil or name:find("Cask$") ~= nil
        or name:find("Gold Converter$") ~= nil
end

-- the two buttons over the picture of a hireling choose which one is shown and bought
local function createGenderButtons(imagePanel, product)
    local buttons = {}
    local function update()
        for sex, button in pairs(buttons) do
            local selected = (product.chosenSex or product.sex or SEX_MALE) == sex
            button:setChecked(selected)
        end
    end
    for _, sex in ipairs({ SEX_MALE, SEX_FEMALE }) do
        local button = g_ui.createWidget('StoreGenderButton', imagePanel)
        button:setId(sex == SEX_FEMALE and 'female' or 'male')
        button:setSource('/game_store/images/button-gender' .. button:getId())
        button:addAnchor(sex == SEX_FEMALE and AnchorRight or AnchorLeft, 'parent',
            sex == SEX_FEMALE and AnchorRight or AnchorLeft)
        button:setMarginLeft(5)
        button:setMarginRight(5)
        button.onClick = function()
            product.chosenSex = sex
            for _, child in ipairs(imagePanel:getChildren()) do
                if child.isPicture then
                    child:destroy()
                end
            end
            createProductImage(imagePanel, getProductData(product))
            button:raise()
            for _, other in pairs(buttons) do
                other:raise()
            end
            update()
        end
        buttons[sex] = button
    end
    update()
end

-- true when the number of the offer is charges: nothing shows it, the description already tells it
local function isChargeOffer(product, offer)
    return offer.count ~= nil and offer.count > 1 and isChargeProduct(product)
end

local function isTransferableCoin(offer)
    return offer.coinType == GameStore.CoinType.Transferable
end

-- Same rules as the server (canPayForOffer): an offer of coin type "Transferable" can be paid with both
-- kinds of coins, one of type "Coin" only with the non-transferable ones. The first number of the footer
-- is the total. Casks are the exception of the official game: only transferable coins buy them.
local function canAfford(offer, product)
    local total, transferable = getCoinsBalance()
    local balance
    if product and (product.name or ""):find("Cask$") then
        balance = transferable
    elseif isTransferableCoin(offer) then
        balance = total
    else
        balance = total - transferable
    end
    return balance >= offer.price
end

-- Cosmetic Tokens (Canary fork): the server sends the ids of the offers of a page that accept them
-- (extended opcode, before the page itself) and a buy of this product type pays with them
local COSMETIC_TOKEN_OPCODE = 226
-- coin type of these purchases in the History: STORE_CURRENCY_COSMETIC_TOKENS = 3 in the official client.exe enum
-- (TIBIA_COINS 0, TRUSTED_TIBIA_COINS 1, TOURNAMENT_COINS 2); that the official History lists token rows is still unconfirmed
local COSMETIC_TOKEN_COIN_TYPE = 3
local COSMETIC_TOKEN_ICON = "/images/icons/icon-cosmetic-token"
local tokenOffers = {}

local function getTokenBalance()
    local player = g_game.getLocalPlayer()
    return player and player:getResourceBalance(ResourceTypes.COSMETIC_TOKENS) or 0
end

local function setTokenPrice(widget, offer)
    widget:setText(formatNumberWithCommas(offer.price))
    widget:setIconId(offer.price > 0 and "CosmeticToken" or nil)
    widget:setTooLowBalance(getTokenBalance() < offer.price)
end

-- Discount of an offer as "-20%, 3 d left" (saleStringShort of the 15.40 client, FUN_14058fa50/FUN_14058f6d0); nil when
-- it is not on sale: state SALE, a price below the one before and an end date.
local function isOnSale(offer)
    return offer.state == GameStore.States.STATE_SALE and (offer.validUntil or 0) ~= 0 and
        offer.price < (offer.basePrice or 0)
end

local function getSalePercent(offer)
    return math.floor((1 - offer.price / offer.basePrice) * 100 + 0.5)
end

local function getSaleShort(offer)
    if not isOnSale(offer) then
        return nil
    end
    local percent = getSalePercent(offer)
    local left = offer.validUntil - os.time()
    if left <= 0 then
        return string.format("-%d%%", percent)
    end
    local time = tr("<1 h left")
    if left >= 86400 then
        time = tr("%d d left", math.floor(left / 86400))
    elseif left >= 3600 then
        time = tr("%d h left", math.floor(left / 3600))
    end
    return string.format("-%d%%, %s", percent, time)
end

-- time left of a sale written in full, empty when it is over
local function getSaleTimeLeft(offer)
    local left = offer.validUntil - os.time()
    if left <= 0 then
        return ""
    end
    local days, hours = math.floor(left / 86400), math.floor(left / 3600)
    if days > 0 then
        return days == 1 and tr("%d day left", days) or tr("%d days left", days)
    elseif hours > 0 then
        return hours == 1 and tr("%d hour left", hours) or tr("%d hours left", hours)
    end
    return tr("less than one hour left")
end

local function getCoinAmountText(amount)
    if amount == 0 then
        return tr("Free")
    end
    return amount == 1 and tr("%s Tibia Coin", 1) or tr("%s Tibia Coins", formatNumberWithCommas(amount))
end

-- the official client opens the description with every quantity on sale: when it ends and both prices
-- ASSUMED(15.40): the wording of the amounts; the official language file has no text for them
local function getSaleDescription(product, offers)
    local text = ""
    for _, offer in ipairs(offers) do
        if isOnSale(offer) then
            text = text .. tr("Sale for %s %d ends: %s (%s)", trServer(product.name), offer.count or 1,
                os.date("%Y-%m-%d, %H:%M:%S", offer.validUntil), getSaleTimeLeft(offer)) .. "\n" ..
                tr("Sale price: %s (-%d%%, original price: %s)", getCoinAmountText(offer.price), getSalePercent(offer),
                    getCoinAmountText(offer.basePrice)) .. "\n\n"
        end
    end
    return text
end

-- StoreHighlightState/StoreHighlightImage: text, style (colour) and corner flag of each state
local HIGHLIGHTS = {
    [GameStore.States.STATE_NEW] = { text = "New", style = "StoreColorNew", flag = "store-flag-new" },
    [GameStore.States.STATE_SALE] = { text = "Sale", style = "StoreColorSale", flag = "store-flag-sale" },
    [GameStore.States.STATE_TIMED] = { text = "Time", style = "StoreColorTimed", flag = "store-flag-expires" },
}

-- TibiaCurrencyView of StoreOfferDisplay.qml and StoreOfferPage.qml: in a sale the old price struck out before the new
-- one and the discount in the tooltip; only the lists call a price of 0 "Free"
local function setPrice(widget, offer, inList, product)
    local sale = getSaleShort(offer)
    widget:setText(inList and offer.price == 0 and tr("Free") or formatNumberWithCommas(offer.price))
    widget:setIconId(offer.price > 0 and (isTransferableCoin(offer) and "TibiaCoinTransferable" or "TibiaCoin") or nil)
    widget:setBasePrice(sale and formatNumberWithCommas(offer.basePrice) or nil)
    widget:setTooltip(sale or "")
    widget:setTooLowBalance(not canAfford(offer, product))
end

-- product of a list: picture, name and one price per amount
local function createProductRow(list, product, offers)
    local row = g_ui.createWidget('StoreProductRow', list)
    row.product, row.type, row.offers = product, product.type, offers
    row:getChildById('lblName'):setText(trServer(product.name))

    local stack = row:getChildById('StackOffers')
    stack:setHeight(#offers * 22 - 2)
    local available = false
    local highlighted -- the first amount with a state gives the flag and the colour of the name
    for _, offer in ipairs(offers) do
        local highlight = HIGHLIGHTS[offer.state]
        highlighted = highlighted or highlight and offer
        local line = g_ui.createWidget('StoreRowPrice', stack)
        line:setId(tostring(offer.id))
        setPrice(line:getChildById('price'), offer, true, product)
        if not isChargeOffer(product, offer) and (#offers > 1 or (offer.count and offer.count > 1)) then
            line:getChildById('count'):setText((offer.count and offer.count > 0 and offer.count or 1) .. "x")
            if highlight then
                line:getChildById('count'):setStyle(highlight.style)
            end
        end
        available = available or not offer.disabled
    end
    -- StoreOfferDisplay.qml: only a product with every quantity blocked is dimmed, under a black cover
    if not available then
        for _, id in ipairs({ 'image', 'flag', 'lblName', 'StackOffers' }) do
            row:getChildById(id):setOpacity(0.5)
        end
        row:getChildById('cover'):setVisible(true)
    end

    if highlighted then
        local highlight = HIGHLIGHTS[highlighted.state]
        row:getChildById('lblName'):setStyle(highlight.style)
        local flag = row:getChildById('flag')
        flag:setImageSource('/game_store/images/' .. highlight.flag)
        flag:setTooltip(getSaleShort(highlighted) or "")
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
    panel:getChildById('btnTryOn'):setVisible(false)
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
    widget.Button:setText(tr("Search Results"))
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
    if subButton.icon then
        setImagenHttp(subWidget.Button, subButton.icon, true)
    end
    subWidget.Button:setText(tr(subButton.text))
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
            g_game.sendRequestStoreHome(0, StoreSource.Store)
        else
            g_game.requestStoreOffers(subButton.text, "", 0, StoreSource.Store)
        end
    end

    return subWidget
end

-- helpers of game_store.lua used by purchasedata.lua (Transaction Details 0xC9/0xCB, the dialogs of 0xE1, the
-- hireling name of 0xDB/0xEC and 0xE8/0xE9): the dialogs are laid over the Store the same way as the others here
GameStore.openOverStore = openOverStore
GameStore.destroyWindow = destroyWindow
GameStore.showStoreMessage = showStoreMessage
GameStore.formatNumber = formatNumberWithCommas
GameStore.convertTimestamp = convert_timestamp
GameStore.hasStoreDialog = function()
    return next(storeDialogs) ~= nil
end
-- the "Processing purchase" box is closed when the server answers a purchase with a dialog (0xE1, 0xDB)
GameStore.closeProcessing = function()
    destroyWindow(processingWindow)
    processingWindow = nil
end

local customiseHirelingWindow = nil

-- "Customise Hireling": a new hireling needs a name and a sex before it is bought
local function displayCustomiseHireling(offerId, product, cosmeticTokens)
    destroyWindow(customiseHirelingWindow)
    local window = g_ui.displayUI('style/customisehireling')
    customiseHirelingWindow = window

    local name = window:getChildById('hirelingName')
    local sex = window:getChildById('hirelingSex')
    local buy = window:getChildById('buyButton')
    sex:addOption('Male', SEX_MALE)
    sex:addOption('Female', SEX_FEMALE)
    -- starts with the sex chosen over the picture of the product
    sex:setCurrentOptionByData(product and (product.chosenSex or product.sex) or SEX_MALE)

    local function ready()
        return name:getText():trim():len() >= 3
    end
    name.onTextChange = function()
        buy:setEnabled(ready())
    end

    local function close()
        window:destroy()
    end
    local function confirm()
        if not ready() then
            return
        end
        local hirelingName, chosenSex = name:getText():trim(), sex:getCurrentOption().data
        close()
        if product then
            product.chosenSex = chosenSex -- the picture of the confirmation
        end
        GameStore.confirmConfigured(offerId, cosmeticTokens, GameStore.ClientOfferTypes.CLIENT_STORE_OFFER_HIRELING,
            hirelingName, chosenSex)
    end
    buy.onClick = confirm
    window.onEnter = confirm
    window:getChildById('cancelButton').onClick = close
    window.onEscape = close

    openOverStore(window)
    name:focus()
    return window
end

-- 0xE1 type 3
GameStore.openHirelingConfiguration = function(offerId, _, cosmeticTokens)
    local product = GameStore.findOffer(offerId)
    return displayCustomiseHireling(offerId, product, cosmeticTokens)
end

-- /*=============================================
-- =            Controller                   =
-- =============================================*/
controllerShop = Controller:new()
g_ui.importStyle("style/ui.otui")

-- 0xE9 event 2 (client.exe 1404d8270, 14006d788)
local SORT_ORDER_IDS = { ['Most Popular First'] = 1, ['Alphabetically'] = 2, ['Newest First'] = 3 }

-- how long the Store was open (0xE9 event 3). A dialog over the Store hides nothing, a purchase that succeeded does
local function onStoreVisibilityChange(_, visible)
    if visible then
        PurchaseData.onStoreOpened()
    else
        PurchaseData.onStoreClosed()
    end
end
controllerShop:setUI('game_store')
function controllerShop:onInit()
    controllerShop.ui:hide()
    PurchaseData.init()

    local combos = controllerShop.ui.panelItem.comboBoxContainer
    for _, name in ipairs({ 'Most Popular First', 'Alphabetically', 'Newest First' }) do
        combos.MostPopularFirst:addOption(tr(name), name)
    end
    combos.MostPopularFirst.onOptionChange = function(combo)
        local option = combo:getCurrentOption()
        if controllerShop.ui:isVisible() then
            PurchaseData.sendStoreEvent(PurchaseData.Events.SORT_ORDER, SORT_ORDER_IDS[option and option.data] or 1)
        end
        renderProductList()
    end
    connect(controllerShop.ui, { onVisibilityChange = onStoreVisibilityChange })
    -- "Show All" menu: the groups of the page (15.40); picking one lists only the products of that group
    combos.showAll.onOptionChange = function()
        renderProductList()
    end

    controllerShop.ui.transferPoints.onClick = transferPoints
    controllerShop.ui.HomePanel.bannerFrame.HomeImagen.onClick = openBanner
    controllerShop.ui.menuPanel.SearchEdit.onKeyPress = onSearchKeyPress
    controllerShop.ui.panelItem.listProduct.onChildFocusChange = chooseOffert
    controllerShop.ui.HomePanel.HomeRecentlyAdded.HomeProductos.onChildFocusChange = chooseHome
    -- /*=============================================
    -- =            Parse                         =
    -- =============================================*/

    ProtocolGame.registerExtendedOpcode(COSMETIC_TOKEN_OPCODE, onTokenOffers)

    controllerShop:registerEvents(g_game, {
        onResourcesBalanceChange = onTokenBalanceChange,
        onParseStoreGetCoin = onParseStoreGetCoin,
        onParseStoreGetCategories = onParseStoreGetCategories,
        onParseStoreCreateHome = onParseStoreCreateHome,
        onParseStoreCreateProducts = onParseStoreCreateProducts,
        onParseStoreGetHistory = onParseStoreGetHistory,
        onParseStoreGetPurchaseStatus = onParseStoreGetPurchaseStatus,
        onParseStoreOfferDescriptions = onParseStoreOfferDescriptions,
        onParseStoreError = onParseStoreError,
        onStoreInit = onStoreInit,
        onStoreDeepLink = onStoreDeepLink,
        -- the handler returns the window (tests); a value that is not nil would stop the other handlers of the
        -- signal (LuaInterface::signalCall), so the event gets a wrapper without return
        onRequestPurchaseData = function(...)
            PurchaseData.onRequestPurchaseData(...)
        end
    })
end

local shownBalance = nil -- last balance received

function controllerShop:onGameStart()
    shownBalance = nil
    initTokenBox()
end

function controllerShop:onGameEnd()
    restoreStore = false
    storeDeepLink = nil
    resetTokens()
    stopBannerRotation()
    destroyWindow(customiseHirelingWindow)
    PurchaseData.closeAll()
    destroyWindow({transferPointsWindow, changeNameWindow, acceptWindow, processingWindow,messageBox})

    if controllerShop.ui:isVisible() then
        controllerShop.ui:hide()
    end
end

function controllerShop:onTerminate()
    restoreStore = false
    stopBannerRotation()
    destroyWindow(customiseHirelingWindow)
    ProtocolGame.unregisterExtendedOpcode(COSMETIC_TOKEN_OPCODE)
    PurchaseData.terminate()
    destroyWindow({transferPointsWindow, changeNameWindow, acceptWindow, processingWindow,messageBox})
end

-- /*=============================================
-- =            Parse                           =
-- =============================================*/

function onStoreInit(url, coinsPacketSize)
    if url and url ~= "" then
        GameStore.website.IMAGES_URL = url
    end
    if coinsPacketSize and coinsPacketSize > 0 then
        coinPacketSize = coinsPacketSize
    end
end

-- prices turn red or grey, and the Buy buttons follow, when the balance changes with the Store open
local function refreshAffordability()
    for _, list in ipairs({ controllerShop.ui.panelItem.listProduct,
                            controllerShop.ui.HomePanel.HomeRecentlyAdded.HomeProductos }) do
        for _, row in ipairs(list:getChildren()) do
            local stack = row:getChildById('StackOffers')
            for _, offer in ipairs(row.offers or {}) do
                local line = stack and stack:getChildById(tostring(offer.id))
                if line then
                    setPrice(line:getChildById('price'), offer, true, row.product)
                end
            end
        end
    end

    local focused = controllerShop.ui.panelItem:isVisible() and
        controllerShop.ui.panelItem.listProduct:getFocusedChild()
    if focused then
        chooseOffert(controllerShop.ui.panelItem.listProduct, focused)
    end
end

local shownTokens = nil

local function updateTokenBalance()
    local balance = getTokenBalance()
    controllerShop.ui.lblTokens:refreshBalance() -- it also follows the balances of the server by itself
    if shownTokens ~= balance then
        shownTokens = balance
        refreshAffordability()
    end
end

local function showTokenBox(visible)
    controllerShop.ui.lblTokens:setVisible(visible)
    controllerShop.ui.tokenSeparator:setVisible(visible)
end

-- ids of the offers of the next page that accept Cosmetic Tokens ("1,2,3")
function onTokenOffers(protocol, opcode, buffer)
    tokenOffers = {}
    for id in buffer:gmatch("%d+") do
        tokenOffers[tonumber(id)] = true
    end
    showTokenBox(true)
    updateTokenBalance()
end

function onTokenBalanceChange(value, oldBalance, resourceType)
    if resourceType == ResourceTypes.COSMETIC_TOKENS and controllerShop.ui.lblTokens:isExplicitlyVisible() then
        updateTokenBalance()
    end
    -- prices follow the coins of 0xDF, which can arrive after the 0xF2 notice
    if (resourceType == ResourceTypes.COIN_NORMAL or resourceType == ResourceTypes.COIN_TRANSFERRABLE) and
        controllerShop.ui and controllerShop.ui:isVisible() then
        local coins, transferable = getCoinsBalance()
        local balance = coins .. "/" .. transferable
        if shownBalance ~= balance then
            shownBalance = balance
            refreshAffordability()
        end
    end
end

function resetTokens()
    tokenOffers = {}
    shownTokens = nil
    showTokenBox(false)
end

-- the balance is always next to the History button, as in the official Store
function initTokenBox()
    if controllerShop.ui then
        showTokenBox(true)
        updateTokenBalance()
    end
end

function onParseStoreGetCoin(getTibiaCoins, getTransferableCoins)
    -- the footer (TibiaCoinBalanceLongView) shows the coins and their tooltips by itself

    local coins, transferable = getCoinsBalance()
    local balance = coins .. "/" .. transferable
    if shownBalance ~= balance then
        shownBalance = balance
        refreshAffordability()
    end
end

function onParseStoreOfferDescriptions(offerId, description)
    offerDescriptions[offerId] = {
        id = offerId,
        description = description
    }
    -- an answer to 0xE8 for the product on screen: show it now
    local focused = controllerShop.ui and controllerShop.ui.panelItem.listProduct:getFocusedChild()
    local subOffers = focused and focused.product and focused.product.subOffers
    if subOffers and subOffers[1] and subOffers[1].id == offerId and description ~= "" then
        chooseOffert(nil, focused)
    end
end

-- page on screen, asked again after a purchase: the player goes back to where the product was bought
local currentPage = { kind = "home" }
local lastSearchText = ""
local reselectProduct = nil -- name of the product to focus when that page arrives

-- the Store writes "The Wisdom of Solitude" where the blessings window has "Wisdom of Solitude"
local function sameProductName(a, b)
    return a:lower():gsub('^the ', '') == b:lower():gsub('^the ', '')
end

-- asking the page again also refreshes its buttons (an XP Boost cannot be bought twice in a row)
local function reloadCurrentPage()
    if currentPage.kind == "category" then
        g_game.requestStoreOffers(currentPage.name, "", 0, StoreSource.Store)
    elseif currentPage.kind == "search" then
        g_game.sendRequestStoreSearch(currentPage.text, 0, StoreSource.Store)
    else
        g_game.sendRequestStoreHome(0, StoreSource.Store)
    end
end

-- steps of the chest (StorePurchaseSuccessDialog.qml): it rattles while it waits, then opens
local CHEST_IDLE = { { 0, 150 }, { 1, 150 }, { 2, 150 }, { 3, 150 }, { 4, 150 }, { 5, 150 } }
local CHEST_OPENING = { { 0, 150 }, { 1, 150 }, { 2, 150 }, { 3, 150 }, { 4, 150 }, { 5, 150 }, { 6, 100 }, { 7, 100 },
                        { 8, 100 }, { 9, 100 }, { 10, 100 }, { 11, 100 }, { 12, 0 } }

-- "Purchase completed successfully": closed by the chest (a click or Enter) or by Esc, back to the page of the product
local function showPurchaseSuccess(message)
    local window = g_ui.displayUI('style/purchasesuccess')
    messageBox = window
    window.message:setText(message)
    local chest = window.confirm.chest
    local function playSound(id)
        return function()
            if g_sounds then
                g_sounds.playUiSoundById(id)
            end
        end
    end
    chest:play(CHEST_IDLE, { loop = true, onStart = playSound(ClientSounds.StoreAnimationRattling) })

    local function finish()
        destroyWindow({messageBox})
        controllerShop.ui:show()
        fixServerNoSend0xF2()
        reloadCurrentPage()
    end
    local opening = false
    local function open()
        if opening then
            return
        end
        opening = true
        chest:setImageSource('/game_store/images/purchase_animation')
        chest:play(CHEST_OPENING, { onStart = playSound(ClientSounds.StoreAnimationBuy), onEnd = finish })
    end
    window.confirm.onClick = open
    window.onEnter = open
    window.onEscape = finish
    window:raise()
    window:focus()
end

function onParseStoreGetPurchaseStatus(purchaseStatus, successType)
    if successType == STORE_SUCCESS_TRANSFER then
        destroyWindow(processingWindow)
        return showStoreMessage(tr('Success!'), trServer(purchaseStatus))
    end
    local focused = controllerShop.ui.panelItem.listProduct:getFocusedChild()
    reselectProduct = currentPage.kind ~= "home" and focused and focused.product.name or nil
    destroyWindow({processingWindow, messageBox})
    controllerShop.ui:hide()
    showPurchaseSuccess(purchaseStatus)
end

local currentProducts = {}

-- the page is asked again after a refused purchase too, and the same product stays selected
local function refreshAfterError()
    if not controllerShop.ui:isVisible() then
        return
    end
    local focused = controllerShop.ui.panelItem.listProduct:getFocusedChild()
    reselectProduct = currentPage.kind ~= "home" and focused and focused.product.name or nil
    reloadCurrentPage()
end

-- the product and the offer (quantity) of an id among the products on screen
GameStore.findOffer = function(offerId)
    for _, product in ipairs(currentProducts) do
        for _, offer in ipairs(not table.empty(product.subOffers or {}) and product.subOffers or { product }) do
            if offer.id == offerId then
                return product, offer
            end
        end
    end
end

local function sortedProducts()
    local products = {}
    local group = controllerShop.ui.panelItem.comboBoxContainer.showAll:getCurrentOption()
    group = group and (group.data or group.text)
    for index, product in ipairs(currentProducts) do
        if group == nil or group == 'Show All' or product.collectionName == group then
            products[#products + 1] = { product = product, index = index }
        end
    end
    local option = controllerShop.ui.panelItem.comboBoxContainer.MostPopularFirst:getCurrentOption()
    local order = option and option.data or 'Most Popular First'
    if order == 'Alphabetically' then
        table.sort(products, function(a, b)
            return a.product.name:lower() < b.product.name:lower()
        end)
    elseif order == 'Most Popular First' then
        -- the server sends how often each product was bought; equal scores keep the order of the catalog
        table.sort(products, function(a, b)
            local x, y = a.product.popularityScore or 0, b.product.popularityScore or 0
            if x ~= y then
                return x > y
            end
            return a.index < b.index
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

-- 15.40: each sub-offer says whether it accepts Cosmetic Tokens (no extended opcode)
local function readTokenFlags(storeProducts)
    tokenOffers = {}
    for _, product in ipairs(storeProducts.offers or {}) do
        for _, sub in ipairs(product.subOffers or {}) do
            if sub.acceptsTokens then
                tokenOffers[sub.id] = true
            end
        end
    end
    showTokenBox(true)
    updateTokenBalance()
end

function onParseStoreCreateProducts(storeProducts)
    readTokenFlags(storeProducts)
    if not storeProducts then
        return
    end
    openingShortcut = false
    local comboBox = controllerShop.ui.panelItem.comboBoxContainer.showAll
    comboBox:clearOptions()
    comboBox:addOption(tr("Show All"), "Show All")
    local filters = storeProducts.menuFilter or {}
    for _, filter in ipairs(filters) do
        comboBox:addOption(filter)
    end
    comboBox:setEnabled(#filters > 0)
    -- the page says the group and the order it was asked with (0xFB, 0xA8 and banners); 0 keeps the order chosen here
    if storeProducts.filter and table.contains(filters, storeProducts.filter) then
        comboBox:setCurrentOption(storeProducts.filter, true)
    end
    for name, id in pairs(SORT_ORDER_IDS) do
        if id == storeProducts.sortOrder then
            controllerShop.ui.panelItem.comboBoxContainer.MostPopularFirst:setCurrentOptionByData(name, true)
        end
    end

    if storeProducts.categoryName == "Search" then
        currentPage = { kind = "search", text = lastSearchText }
        showSearchEntry()
        if storeProducts.tooManyResults and #(storeProducts.offers or {}) > 0 then
            showStoreMessage(tr('Information'), tr("Your search for '%s' hit many results and not all are shown.\nYou might consider to repeat your search with a more precise search string.", lastSearchText))
        end
    else
        currentPage = { kind = "category", name = storeProducts.categoryName }
        showInMenu(storeProducts.categoryName)
    end

    reasonCategory = storeProducts.disableReasons
    currentProducts = storeProducts.offers
    showPanel("panelItem")
    renderProductList()

    local listProduct = controllerShop.ui.panelItem.listProduct
    controllerShop:scheduleEvent(function()
        local redirectId = storeProducts.redirectId
        local boughtName = reselectProduct
        reselectProduct = nil
        if boughtName then
            for _, child in ipairs(listProduct:getChildren()) do
                if sameProductName(child.product.name, boughtName) then
                    listProduct:focusChild(child)
                    listProduct:ensureChildVisible(child)
                    return
                end
            end
        end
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
    currentPage = { kind = "home" }
    local homeProductos = controllerShop.ui.HomePanel.HomeRecentlyAdded.HomeProductos
    homeProductos:destroyChildren()
    fixServerNoSend0xF2()
    for _, product in ipairs(offer.offers) do
        createProductRow(homeProductos, product, product.subOffers)
    end

    bannersHome = table.copy(offer.banners or {})
    bannerSeconds = tonumber(offer.bannerDelay) or 0
    showBanner(#bannersHome > 0 and math.random(1, #bannersHome) or 1)
    restartBannerRotation()

    enableAllButtons()
    showPanel("HomePanel")
    fixServerNoSend0xF2()
end

-- rows of one history page: as many as the table shows (the server pages by this number)
local HISTORY_PAGE_SIZE = 26

-- from the right of the Balance cell to the amount: the coin (12) between two margins (5)
local HISTORY_COIN_ROOM = 22

local historyPage, historyPageCount = 1, 1 -- page on screen, counted from 1

-- mode of a transaction (0xFD)
local HISTORY_GIFT, HISTORY_REFUND = 1, 2

-- text and cell style of the Balance column, as in the 15.40 client (FUN_1401cf100): gifts and refunds are told by name,
-- 0 is "Free"; only a price has a coin
local function getHistoryBalance(mode, balance)
    if mode == HISTORY_GIFT or mode == HISTORY_REFUND then
        return tr(mode == HISTORY_GIFT and "Gift" or "Refund"), "StoreHistoryBalanceGift", false
    end
    local style = balance < 0 and "StoreHistoryBalanceNegative" or "StoreHistoryBalancePositive"
    if balance == 0 then
        return tr("Free"), style, false
    end
    return (balance > 0 and "+" or "") .. formatNumberWithCommas(balance), style, true
end

local function getHistoryCoin(coinType)
    if coinType == COSMETIC_TOKEN_COIN_TYPE then
        return COSMETIC_TOKEN_ICON
    end
    return coinType == GameStore.CoinType.Transferable and "/images/icons/icon-tibiacointransferable" or
        "/images/icons/icon-tibiacoin"
end

function onParseStoreGetHistory(currentPage, pageCount, historyData)
    local panel = controllerShop.ui.transferHistory
    local historyTable = panel.historyTable
    historyTable:clearData()
    historyTable:setColumns({
        { text = tr("Date"), width = 150 },
        { text = tr("Balance"), width = 90, align = AlignRight },
        { text = tr("Description") },
        { width = 50 },
    })

    historyPage, historyPageCount = currentPage + 1, pageCount
    panel.lblPage:setText(tr("Page %d/%d", historyPage, pageCount))
    panel.btnPrevPage:setVisible(historyPage > 1)
    panel.btnNextPage:setVisible(historyPage < pageCount)

    for _, data in ipairs(historyData) do
        local time, mode, balance, coinType, description, transactionId, hasDetails = unpack(data, 1, 7)
        description = trServer(description)
        local text, style, hasCoin = getHistoryBalance(mode, balance)
        local row = historyTable:addRow({
            convert_timestamp(time),
            { text = text, style = style },
            description,
            { text = "", style = "StoreHistoryDetailsCell" },
        })
        local balanceCell, descriptionCell = row:getChildByIndex(2), row:getChildByIndex(3)
        if hasCoin then
            balanceCell.coin:setImageSource(getHistoryCoin(coinType))
            balanceCell:setTextOffset({ x = -HISTORY_COIN_ROOM, y = 0 })
        end
        descriptionCell:setElidedText(description, descriptionCell:getWidth() - 7)
        if hasDetails and hasDetails ~= 0 then
            local button = row:getChildByIndex(4).button
            button:setVisible(true)
            button.onClick = function()
                PurchaseData.showTransactionDetails(transactionId)
            end
        end
    end
    historyTable:selectFirstRow()
    showPanel("transferHistory")
end

function onParseStoreGetCategories(buttons)
    local listCategory = controllerShop.ui.menuPanel.listCategory
    if listCategory:getChildCount() > 0 then
        return
    end

    local categories = {}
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
        elseif category.icons[1] then
            setImagenHttp(widget.Button, "13/" .. category.icons[1], true)
        end

        widget.Button:setText(tr(category.name))
        widget.open = category.name

        if #category.subCategories > 0 then
            widget.subCategories = category.subCategories
            widget.Button.Arrow:setVisible(true)
            for subId, subButton in ipairs(category.subCategories) do
                createSubWidget(widget, subId, {
                    text = subButton.name,
                    icon = subButton.icons[1] and "13/" .. subButton.icons[1] or nil, -- 0xFB may list no icon
                    open = subButton.name
                })
            end
        end

        widget.Button.onClick = function()
            disableAllButtons()
            selectCategory(widget)
            if category.name == "Home" then
                g_game.sendRequestStoreHome(0, StoreSource.Store)
            else
                g_game.requestStoreOffers(category.name, "", 0, StoreSource.Store)
            end
        end
    end

    local firstCategory = listCategory:getChildByIndex(1)
    if controllerShop.ui.openedCategory == nil and firstCategory and not openingShortcut then
        firstCategory.Button:onClick()
    end
end

function onParseStoreError(errorMessage, errorType)
    destroyWindow(processingWindow)
    PurchaseData.onStoreError() -- a "Details" still waiting for 0xCB gets the error instead
    local searched = errorMessage:match('^No results found for "(.*)"%.$')
    if searched then
        return showStoreMessage(tr('Information'), tr("There are no search results for '%s'.", searched))
    end
    if errorType == STORE_ERROR_PURCHASE_FAILED or errorType == STORE_ERROR_PURCHASE_ERROR then
        refreshAfterError() -- before the message, which hides the Store
    end
    local caption = STORE_ERROR_CAPTIONS[errorType]
    showStoreMessage(caption and tr(caption) or controllerShop.ui:getText(), trServer(errorMessage))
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

    local dialog = next(storeDialogs)
    if dialog then
        dialog:raise()
        dialog:focus()
        return
    end

    if UIDialogStack.bringToFront(controllerShop.ui) then
        return
    end
    if controllerShop.ui:isVisible() then
        return hide()
    end
    local request = getDeepLinkRequest()
    if request then
        return openShortcut(request)
    end
    show()
end

-- official 0xA8: the same targets as the 0xFB request (Store_Type_Actions_t), then sort order and source (StoreSource)
local DEEPLINK_HOME, DEEPLINK_CATEGORY_LINK, DEEPLINK_CATEGORY, DEEPLINK_OFFER_LINK, DEEPLINK_OFFER, DEEPLINK_SEARCH =
    0, 1, 2, 3, 4, 5

function onStoreDeepLink(actionType, value, text, subText, sortOrder, source)
    storeDeepLink = {
        actionType = actionType, value = value, text = text, subText = subText,
        sortOrder = sortOrder, source = source
    }
end

-- the request that opens the page of the last 0xA8, or nil when the Store button opens the Home
function getDeepLinkRequest()
    return storeDeepLink and getLinkRequest(storeDeepLink) or nil
end

-- the 0xFB request of a target (0xA8 or a banner), or nil for the Home
function getLinkRequest(link)
    local kind = link.actionType
    if kind == DEEPLINK_CATEGORY_LINK then
        return function() g_game.requestStoreCategoryLink(link.value, link.sortOrder, link.source) end
    elseif kind == DEEPLINK_CATEGORY and link.text ~= '' then
        return function() g_game.requestStoreOffers(link.text, link.subText, link.sortOrder, link.source) end
    elseif kind == DEEPLINK_OFFER_LINK then
        return function() g_game.requestStoreOfferLink(link.value, link.sortOrder, link.source) end
    elseif kind == DEEPLINK_OFFER and link.value > 0 then
        return function() g_game.sendRequestStoreOfferById(link.value, link.sortOrder, link.source) end
    elseif kind == DEEPLINK_SEARCH and link.text ~= '' then
        return function() g_game.sendRequestStoreSearch(link.text, link.sortOrder, link.source) end
    end
    return nil -- DEEPLINK_HOME and unknown types: the Home, as without a deeplink
end

-- a shortcut of another window (Prey, Blessings, Reward Wall, Task Board): opens the Store on the page
-- asked by "request", instead of the Home that a first opening clicks by itself
function openShortcut(request)
    if not controllerShop.ui or next(storeDialogs) then
        return
    end
    openingShortcut = true
    reselectProduct = nil
    show()
    request()
end

-- the fixed targets of the other windows (StoreCategoryLink and StoreOfferLink), as the official TGameActionOpenStore
function openCategoryLink(category)
    openShortcut(function() g_game.requestStoreCategoryLink(category, 0, StoreSource.OtherWindow) end)
end

function openOfferLink(offer)
    openShortcut(function() g_game.requestStoreOfferLink(offer, 0, StoreSource.OtherWindow) end)
end

-- opens a category; with a product name, that product comes chosen when the page arrives
function openCategory(category, productName)
    openShortcut(function()
        reselectProduct = productName
        g_game.requestStoreOffers(category, "", 0, StoreSource.OtherWindow)
    end)
end

function show()
    if not controllerShop.ui then
        return
    end

    -- 15.40 (client.exe 1404d7e20): opening the Store ends the highlight of its button and uses up the target of the 0xA8
    storeDeepLink = nil
    if modules.game_mainpanel then
        modules.game_mainpanel.endStoreButtonHighlight()
    end

    controllerShop.ui:show()
    controllerShop.ui:raise()
    controllerShop.ui:focus()

    g_game.openStore()
    controllerShop:scheduleEvent(function()
        if controllerShop.ui.menuPanel.listCategory:getChildCount() == 0 then
            g_game.sendRequestStoreHome(0, StoreSource.Store) -- fix 13.10
            local packet1 = GameStore.RecivedPackets.C_OpenStore
            g_logger.warning(string.format("[game_store BUG] Check 0x%X (%d) L827", packet1, packet1))
        end
    end, 1000, function() return 'serverNoSendPackets0xF20xFA' end)
end



function getUI()
    return controllerShop.ui
end

-- opens the Store at one offer (official onClickedOpenStoreOffer of the outfit window). The server may send the offer
-- id 0 (the Canary does): then the Store searches for the name, which is our fallback, not the official behaviour.
function openOffer(offerId, name)
    if not controllerShop.ui then
        return
    end
    show()
    if offerId and offerId > 0 then
        g_game.sendRequestStoreOfferById(offerId, 0, StoreSource.OtherWindow)
    elseif name and name ~= '' then
        g_game.sendRequestStoreSearch(name, 0, StoreSource.OtherWindow)
    end
end

function getCoinsWebsite()
    local url = Services and Services.getCoinsUrl
    if url and url ~= "" then
        g_platform.openUrl(url)
    else
        showStoreMessage(controllerShop.ui:getText(), "No data for store URL.")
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
        g_game.requestTransactionHistory(0, HISTORY_PAGE_SIZE)
    end
end

-- step: 1 is the next page, -1 the previous one
function requestTransactionHistory(step)
    local newPage = historyPage + step
    if newPage > 0 and newPage <= historyPageCount then
        g_game.requestTransactionHistory(newPage - 1, HISTORY_PAGE_SIZE)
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

-- StorePurchaseConfirmationDialog.qml; "Buy" (or Enter) calls accept. amounts: how many quantities the product has;
-- alwaysAsk: without the "Do not show this dialog again!" (after a dialog of 0xE1)
local function showPurchaseConfirmation(product, offer, data, accept, useTokens, amounts, alwaysAsk)
    local window = g_ui.displayUI('style/confirmpurchase')
    local count = offer.count and offer.count > 0 and offer.count or 1
    local name = trServer(product.name)
    if not isChargeOffer(product, offer) and (count > 1 or amounts > 1) then
        name = count .. "x " .. name
    end

    local question = window:getChildById('question')
    local function updateHeight()
        -- 29 (title) + 16 (bottom) + the fixed blocks and their margins of 10 (8 under the question)
        window:setHeight(question:getHeight() + 29 + 8 + 80 + 10 + 22 + 10 + 2 + 10 + 20 + 16)
    end
    question.onGeometryChange = updateHeight
    question:setText(tr('Do you want to buy the product "%s"?', name))
    updateHeight()

    local lines = window.details.lines
    lines:getChildById('product'):setText(name)
    local highlight = HIGHLIGHTS[offer.state]
    if highlight then
        local state = g_ui.createWidget('TibiaText', lines)
        state:setId('state')
        state:setHeight(15)
        state:setStyle(highlight.style)
        state:setText(tr(highlight.text))
        lines:moveChildToIndex(state, 1)
        local flag = window:getChildById('flag')
        flag:setImageSource('/game_store/images/' .. highlight.flag)
        flag:setVisible(true)
    end

    local price = lines:getChildById('price')
    price:getChildById('value'):setText(formatNumberWithCommas(offer.price))
    local coin = price:getChildById('coin')
    if offer.price == 0 then
        coin:hide()
    elseif useTokens then
        coin:setImageSource(COSMETIC_TOKEN_ICON)
        coin:setTooltip(tr("Cosmetic Tokens"))
    elseif isTransferableCoin(offer) then
        coin:setImageSource("/images/icons/icon-tibiacointransferable")
        coin:setTooltip(tr("Transferable Tibia Coins"))
    else
        coin:setImageSource("/images/icons/icon-tibiacoin")
        coin:setTooltip(tr("Tibia Coins"))
    end

    local sale = getSaleShort(offer)
    if sale then
        local base, saleText = price:getChildById('basePrice'), price:getChildById('sale')
        base:setText(formatNumberWithCommas(offer.basePrice))
        base:setVisible(true)
        saleText:setText("(" .. sale .. ")")
        saleText:setVisible(true)
        price:setTooltip(sale)
        window:getChildById('flag'):setTooltip(sale)
    end
    if data then
        createProductImage(window.image, data)
    end

    local checkbox = window:getChildById('dontShowAgain')
    checkbox:setVisible(not alwaysAsk)
    local function confirm()
        -- only remembered with "Buy", so that a refused purchase never buys by itself later
        if not alwaysAsk and checkbox:isChecked() and modules.client_options then
            modules.client_options.setOption(CONFIRM_OPTION, false)
        end
        accept()
    end
    local function cancel()
        destroyWindow(window)
    end

    window:getChildById('buy').onClick = confirm
    window:getChildById('cancel').onClick = cancel
    window.onEnter = confirm
    window.onEscape = cancel
    return openOverStore(window)
end

-- 0xFC and the "Processing purchase" box, closed by the answer of the server
-- configuring: the server answers with a dialog to fill in, and the box has its own texts
GameStore.buyOffer = function(offerId, cosmeticTokens, buyType, name, sex, configuring)
    PurchaseData.reportViewedOffers()
    fixServerNoSend0xF2()
    g_game.buyStoreOffer(offerId, cosmeticTokens == true, buyType, name or '', sex or 0)
    destroyWindow(processingWindow)
    local function closeWindow()
        destroyWindow(processingWindow)
    end
    local title = configuring and tr('Processing request') or tr('Processing purchase')
    local text = configuring and tr('Your request is being processed. Please wait.') or tr('Your purchase is being processed.')
    processingWindow = displayGeneralBox(title, text, {
        { text = tr('Ok'), callback = closeWindow },
        anchor = 50
    }, closeWindow, closeWindow)
    openOverStore(processingWindow)
end

-- the choice of a dialog of 0xE1 is confirmed like any purchase, but this confirmation is never skipped
GameStore.confirmConfigured = function(offerId, cosmeticTokens, buyType, name, sex)
    local function accept()
        destroyWindow(acceptWindow)
        GameStore.buyOffer(offerId, cosmeticTokens, buyType, name, sex)
    end
    local product, offer = GameStore.findOffer(offerId)
    if not product then
        return accept()
    end
    destroyWindow(acceptWindow)
    acceptWindow = showPurchaseConfirmation(product, offer, getProductData(product), accept, cosmeticTokens,
        #(product.subOffers or {}), true)
    return acceptWindow
end

-- /*=============================================
-- =            focusedChild                     =
-- =============================================*/

-- widest line of the tooltip of a Buy button, in pixels
local TOOLTIP_WIDTH = 450

-- breaks a text in lines that fit the tooltip, measured with its font
local function wrapTooltipText(text)
    -- a hidden TibiaText (design system) only to measure the lines
    local measure = g_ui.createWidget('TibiaText', g_ui.getRootWidget())
    measure:hide()
    measure:setFont('Verdana Bold-11px-new')
    local lines, line = {}, ""
    for word in text:gmatch("%S+") do
        local candidate = line == "" and word or (line .. " " .. word)
        measure:setText(candidate)
        if line ~= "" and measure:getTextSize().width > TOOLTIP_WIDTH then
            lines[#lines + 1] = line
            line = word
        else
            line = candidate
        end
    end
    lines[#lines + 1] = line
    measure:destroy()
    return table.concat(lines, "\n")
end

-- why the offer cannot be bought: the reasons of the server (one per line) or, without them, the missing balance
local function getUnavailableReasons(offer, product, useTokens)
    local reasons = {}
    if offer.disabled then
        for _, id in ipairs(offer.disabledReasons or { offer.reasonIdDisable }) do
            local text = reasonCategory[id + 1]
            for reason in tostring(text or ""):gmatch("[^\n]+") do
                reasons[#reasons + 1] = trServer(reason)
            end
        end
        return reasons
    end
    if useTokens then
        if getTokenBalance() < offer.price then
            reasons[#reasons + 1] = tr("You do not have enough Cosmetic Tokens.")
        end
    elseif not canAfford(offer, product) then
        reasons[#reasons + 1] = (product.name or ""):find("Cask$") and
            tr("You do not have enough Transferable Tibia Coins.") or tr("You do not have enough Tibia Coins.")
    end
    return reasons
end

-- red list over a disabled Buy button, which does not show tooltips by itself
local function setUnavailableTooltip(offerPanel, button, reasons)
    local lines = { tr("The product is not available for this character:") }
    for _, reason in ipairs(reasons) do
        lines[#lines + 1] = wrapTooltipText("\149 " .. reason) -- the bullet of the client fonts (cp1252)
    end
    local overlay = g_ui.createWidget('UIWidget', offerPanel)
    overlay:setId('tooltipOverlay')
    overlay:setFocusable(false)
    -- TibiaText "Negative" (TibiaStyle.qml textColors), read from the design system style
    local negative = g_ui.getStyle('TibiaTextNegative')
    overlay:parseColoreDisplayToolTip("[color=" .. negative.color .. "]" .. table.concat(lines, "\n") .. "[/color]")
    overlay:setOpacity(0)
    for _, edge in ipairs({ AnchorLeft, AnchorRight, AnchorTop, AnchorBottom }) do
        overlay:addAnchor(edge, button:getId(), edge)
    end
end

-- the buttons of a product can be taller than the picture: Try On and the description go down with them
local function layoutBuyArea(panel)
    local stack = panel:getChildById('StackOffers')
    local height = 0
    for index, child in ipairs(stack:getChildren()) do
        height = height + child:getHeight() + (index > 1 and 5 or 0)
    end
    stack:setHeight(math.max(135, height))

    local tryOn = panel:getChildById('btnTryOn')
    local tryOnTop = 61 + math.max(110, height + 12)
    tryOn:setMarginTop(tryOnTop)

    local bottom = tryOn:isExplicitlyVisible() and tryOnTop + 20 + 10 or 61 + height + 13
    local top = math.max(201, bottom)
    local description = panel:getChildById('descriptionPanel')
    description:setMarginTop(top)
    description:setHeight(443 - top)
end

function chooseOffert(self, focusedChild)
    if not focusedChild then
        return
    end

    local product = focusedChild.product
    local panel = controllerShop.ui.panelItem
    panel:getChildById('lblName'):setText(trServer(product.name))
    local description = product.description or ""
    local subOffers = product.subOffers or {}
    if not table.empty(subOffers) then
        local descriptionInfo = offerDescriptions[subOffers[1].id] or { id = 0xFFFF, description = "" }
        description = descriptionInfo.description
    end

    local offerIds = {}
    for _, offer in ipairs(not table.empty(subOffers) and subOffers or { product }) do
        offerIds[#offerIds + 1] = offer.id
    end
    PurchaseData.watchOffers(offerIds)

    -- no description yet: ask the server for it (0xE8), as the 15.40 client does for an offer without one
    if (description == nil or description == "") and subOffers[1] then
        PurchaseData.requestOfferDescription(subOffers[1].id)
    end

    local offers = not table.empty(subOffers) and subOffers or { product }
    description = getSaleDescription(product, offers) .. (description or "")
    renderDescription(panel, description, nil, product)

    local data = getProductData(product)
    local imagePanel = panel:getChildById('image')
    imagePanel:destroyChildren()
    if data then
        createProductImage(imagePanel, data)
        if product.maleOutfitId or getDressName(product) then
            createGenderButtons(imagePanel, product)
        end
    end

    local tryOn = panel:getChildById('btnTryOn')
    local dressName = getDressName(product)
    local kind = getTryOnKind(product)
    tryOn:setVisible(dressName ~= nil or kind ~= nil)
    tryOn.onClick = function()
        if dressName then
            return openOverStore(createTryHirelingWindow(dressName, product.chosenSex or SEX_MALE, getPlayerColors()))
        end

        -- the list of the window: the products of the same kind that are on screen
        local items, selected = {}, nil
        for _, other in ipairs(currentProducts) do
            if getTryOnKind(other) == kind then
                local name = other.name:gsub("^Full ", ""):gsub(" Outfit$", "")
                items[#items + 1] = { name = name, id = other.mountId or other.outfitId }
                selected = other == product and name or selected
            end
        end
        local player = g_game.getLocalPlayer()
        openOverStore(createTryOnWindow(kind, items, selected, player and player:getOutfit() or { type = 128 }))
    end
    fixServerNoSend0xF2()

    local offerStackPanel = panel:getChildById('StackOffers')
    offerStackPanel:destroyChildren()


    local function addOfferPanel(offer, useTokens)
        local offerPanel = g_ui.createWidget('StoreOfferPanel', offerStackPanel)
        local btnBuy = offerPanel:getChildById('btnBuy')
        local priceLabel = offerPanel:getChildById('lblPrice')
        if useTokens then
            offerPanel:setId('tokenOffer')
            setTokenPrice(priceLabel, offer)
        else
            setPrice(priceLabel, offer, false, product)
        end

        -- changing the sex of a hireling has nothing to configure here: the server asks which one after the purchase
        local configure = product.configurable and product.name ~= "Hireling Sex Change"
        -- these are asked first (type 0) and the server answers with the dialog to fill in (0xE1)
        local asksServer = configure or product.name == "Character Name Change"
        local itemCount = (offer.count and offer.count > 0) and offer.count or 1
        if configure then
            btnBuy:setText(tr("Configure"))
        elseif not isChargeOffer(product, offer) and (itemCount > 1 or #offers > 1) then
            btnBuy:setText(tr("Buy %dx", itemCount))
        else
            btnBuy:setText(tr("Buy"))
        end

        local function affordable()
            if useTokens then
                return getTokenBalance() >= offer.price
            end
            return canAfford(offer, product)
        end

        local reasons = getUnavailableReasons(offer, product, useTokens)
        if offer.disabled or #reasons > 0 then
            btnBuy:disable()
            if #reasons > 0 then
                setUnavailableTooltip(offerPanel, btnBuy, reasons)
            end
        else
            btnBuy:setEnabled(true)
        end

        btnBuy.onClick = function(widget)
            if acceptWindow then
                destroyWindow(acceptWindow)
            end

            local function acceptFunc()
                destroyWindow(acceptWindow)
                if affordable() then
                    GameStore.buyOffer(offer.id, useTokens, GameStore.ClientOfferTypes.CLIENT_STORE_OFFER_OTHER, nil, nil,
                        asksServer)
                else
                    showStoreMessage(controllerShop.ui:getText(), useTokens and
                        tr("You do not have enough Cosmetic Tokens.") or tr("You don't have enough coins"))
                end
            end

            if asksServer or not confirmPurchases() then
                return acceptFunc()
            end
            acceptWindow = showPurchaseConfirmation(product, offer, data, acceptFunc, useTokens, #offers)
        end
    end

    for _, offer in ipairs(offers) do
        addOfferPanel(offer, false)
    end

    local separated = false
    for _, offer in ipairs(offers) do
        if tokenOffers[offer.id] then
            if not separated then
                g_ui.createWidget('StoreOrSeparator', offerStackPanel)
                separated = true
            end
            addOfferPanel(offer, true)
        end
    end

    -- the red note is only for what the server blocks; missing coins stay in the tooltip of the button
    local blocked = 0
    for _, offer in ipairs(offers) do
        blocked = blocked + (offer.disabled and 1 or 0)
    end
    if blocked > 0 then
        local button = tr(product.configurable and product.name ~= "Hireling Sex Change" and "Configure" or "Buy")
        renderDescription(panel, description, blocked == #offers and
            tr("The product is currently not available for this character. See the %s button tooltip for details.", button) or
            tr("Not all quantities are currently available for this character. See the %s button tooltip for details.", button),
            product)
    end

    layoutBuyArea(panel)
end


-- /*=============================================
-- =            Home                             =
-- =============================================*/

function chooseHome(self, focusedChild)
    if not focusedChild then
        return
    end
    local offer = focusedChild.offers and focusedChild.offers[1]
    if offer then
        g_game.sendRequestStoreOfferById(offer.id, 0, StoreSource.Store)
    end
end

function changeImagenHome(direction)
    if #bannersHome == 0 then
        return
    end
    if direction == "nextImagen" then
        showBanner(currentIndex % #bannersHome + 1)
    elseif direction == "prevImagen" then
        showBanner((currentIndex - 2) % #bannersHome + 1)
    end
    restartBannerRotation()
end

-- /*=============================================
-- =            Behavior  Change Name            =
-- =============================================*/

-- 0xE1 type 1
GameStore.openCharacterName = function(offerId, _, cosmeticTokens)
    destroyWindow(changeNameWindow)
    changeNameWindow = g_ui.displayUI('style/changename')
    local window = changeNameWindow
    openOverStore(window)
    local newName = window:getChildById('newName')
    local function closeWindow()
        destroyWindow(window)
    end
    local function confirm()
        local name = newName:getText():trim()
        if name == "" then
            return
        end
        closeWindow()
        GameStore.confirmConfigured(offerId, cosmeticTokens, GameStore.ClientOfferTypes.CLIENT_STORE_OFFER_NAMECHANGE, name)
    end
    window.cancelButton.onClick = closeWindow
    window.okButton.onClick = confirm
    window.onEnter = confirm
    window.onEscape = closeWindow
    newName:focus()
    return window
end

-- /*=============================================
-- =            Button TransferPoints            =
-- =============================================*/

function transferPoints()
    destroyWindow(transferPointsWindow)
    local _, giftable = getCoinsBalance()
    if giftable < coinPacketSize then
        return showStoreMessage(tr('Gifting not possible'), tr("You don't have enough coins to gift."))
    end
    transferPointsWindow = g_ui.displayUI('style/transferpoints')
    transferPointsWindow:show()
    openOverStore(transferPointsWindow)

    local playerBalance = g_game.getLocalPlayer():getResourceBalance(ResourceTypes.COIN_TRANSFERRABLE)
    fixServerNoSend0xF2()

    local normalCoins, transferableCoins = getCoinsBalance()

    if playerBalance == 0 then
        playerBalance = transferableCoins -- temp fix canary 1340
    end

    transferPointsWindow.giftable:setText(formatNumberWithCommas(playerBalance))

    local packet = coinPacketSize
    local initialValue, minimumValue = 0, 0
    if playerBalance >= packet then
        initialValue = packet
        minimumValue = packet
    end

    transferPointsWindow.amountBar:setStep(packet)
    transferPointsWindow.amountBar:setMinimum(minimumValue)
    local maxStep = math.floor(playerBalance / packet) * packet -- multiple of the packet
    transferPointsWindow.amountBar:setMaximum(maxStep)
    transferPointsWindow.amountBar:setValue(initialValue)
    transferPointsWindow.amount:setText(formatNumberWithCommas(initialValue))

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

    local function toPacket(value)
        -- nearest multiple of the packet, never above what can be gifted
        return math.min(maxStep, math.floor((value + math.floor(packet / 2)) / packet) * packet)
    end

    local lastDisplayedValue = initialValue
    transferPointsWindow.amountBar.onValueChange = function(scrollbar, value)
        local val = toPacket(value)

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
        local amount = toPacket(transferPointsWindow.amountBar:getValue()) -- the amount on screen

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

-- the official button only works from 3 letters on
local SEARCH_MIN_LENGTH = 3

function search()
    local field = controllerShop.ui.menuPanel.SearchEdit
    local text = field:getText()
    if #text < SEARCH_MIN_LENGTH then
        return
    end
    lastSearchText = text
    g_game.sendRequestStoreSearch(text, 0, StoreSource.Store)
    field:setText("")
end

function onSearchTextChange(widget)
    local button = controllerShop.ui.menuPanel.SearchButton
    local ready = #widget:getText() >= SEARCH_MIN_LENGTH
    button:setEnabled(ready)
    button.dither:setVisible(not ready)
end

-- connected in onInit: the callbacks written in the OTUI only receive "self"
function onSearchKeyPress(widget, keyCode)
    if keyCode == KeyEnter then
        search()
        return true
    end
    return false
end

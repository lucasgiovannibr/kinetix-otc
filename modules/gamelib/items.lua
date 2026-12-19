-- to-do
-- change to ItemsDatabase.setTier(UIitem) to UIitem:setTier()
ItemsDatabase = {}

ItemsDatabase.rarityColors = {
    ["yellow"] = TextColors.yellow,
    ["purple"] = TextColors.lootPurple,
    ["blue"] = TextColors.lootBlue,
    ["green"] = TextColors.green,
    ["grey"] = TextColors.grey,
}

-- Market prices sent by the server (0xCD, item id -> price). They can arrive during the login,
-- before the game starts, so the event is connected here and cleared only when the game ends.
ItemsDatabase.marketPrices = {}

local function onItemsPrice(prices)
    ItemsDatabase.marketPrices = prices or {}
end

local function onGameEndClearPrices()
    ItemsDatabase.marketPrices = {}
end

connect(g_game, { onItemsPrice = onItemsPrice, onGameEnd = onGameEndClearPrices })

-- Colourised Loot Value: the color follows the item's loot value
-- (no frame when 0, grey 1-999, green 1k, blue 10k, purple 100k, yellow 1kk)
local function getColorForValue(value)
    if value >= 1000000 then
        return "yellow"
    elseif value >= 100000 then
        return "purple"
    elseif value >= 10000 then
        return "blue"
    elseif value >= 1000 then
        return "green"
    elseif value >= 1 then
        return "grey"
    else
        return "white"
    end
end

local function clipfunction(value)
    if value >= 1000000 then
        return "128 0 32 32"
    elseif value >= 100000 then
        return "96 0 32 32"
    elseif value >= 10000 then
        return "64 0 32 32"
    elseif value >= 1000 then
        return "32 0 32 32"
    elseif value >= 1 then
        return "0 0 32 32"
    end
    return ""
end

-- highest price an NPC pays for the item (what the Cyclopedia calls "NPC Buy Value")
local function getNpcBuyValue(thingType)
    local best = 0
    if thingType and thingType.getNpcSaleData then
        local ok, list = pcall(function() return thingType:getNpcSaleData() end)
        if ok and list then
            for _, npc in ipairs(list) do
                if npc.buyPrice and npc.buyPrice > best then
                    best = npc.buyPrice
                end
            end
        end
    end
    return best
end

-- Market price sent by the server for the item (0 when unknown)
function ItemsDatabase.getMarketPrice(itemId)
    local price = ItemsDatabase.marketPrices[tonumber(itemId)]
    return price and price > 0 and price or 0
end

-- Loot value of an item, with the player's choices from Cyclopedia > Items:
-- own value > chosen source (Market or NPC) > NPC. With the Market chosen and no Market price the value is 0
-- (no frame); fallbackToNpc = true (gold sums) uses the NPC value instead.
function ItemsDatabase.getLootValue(itemId, fallbackToNpc)
    itemId = tonumber(itemId)
    if not itemId or itemId <= 0 then
        return 0
    end

    local custom, isMarket
    -- the Cyclopedia module is sandboxed: its globals live in modules.game_cyclopedia
    local cyclopedia = modules.game_cyclopedia and modules.game_cyclopedia.Cyclopedia
    local cyclopediaItems = cyclopedia and cyclopedia.Items
    if cyclopediaItems and cyclopediaItems.getLootValueChoice then
        custom, isMarket = cyclopediaItems.getLootValueChoice(itemId)
    end
    if custom then
        return tonumber(custom) or 0
    end

    if isMarket then
        local market = ItemsDatabase.getMarketPrice(itemId)
        if market > 0 or not fallbackToNpc then
            -- Market chosen without a Market price: no value (no frame)
            return market
        end
    end

    return getNpcBuyValue(g_things.getThingType(itemId, ThingCategoryItem))
end

function ItemsDatabase.getClipAndImagePath(item)
    if not item then
        return nil, nil, nil
    end

    local frameOption = modules.client_options.getOption('framesRarity')
    if frameOption == "none" then
        return nil, nil, nil
    end
    local imagePath = '/images/ui/item'
    local clip = nil

    -- item: id, Item/ThingType, or a table with only getMeanPrice (a ready value, see Cyclopedia > Items)
    local price
    if type(item) == "number" then
        if not g_things.getThingType(item, ThingCategoryItem) then
            return nil, nil, nil
        end
        price = ItemsDatabase.getLootValue(item)
    elseif item.getId then
        price = ItemsDatabase.getLootValue(item:getId())
    elseif item.getMeanPrice then
        price = item:getMeanPrice() or 0
    else
        return nil, nil, nil
    end

    do
        local itemRarity = getColorForValue(price)
        if itemRarity then
            clip = clipfunction(price)
            if clip ~= "" then
                if frameOption == "frames" then
                    imagePath = "/images/ui/rarity_frames"
                elseif frameOption == "corners" then
                    imagePath = "/images/ui/containerslot-coloredges"
                end
            else
                clip = nil
            end
        end
    end

    local clipObject = nil
    if clip then
        local x, y, w, h = clip:match("(%d+) (%d+) (%d+) (%d+)")
        clipObject = { x = tonumber(x), y = tonumber(y), width = tonumber(w), height = tonumber(h) }
    end

    return clip, imagePath, clipObject
end

function ItemsDatabase.setRarityItem(widget, item, style)
    if not widget then
        return
    end

    local clip, imagePath = ItemsDatabase.getClipAndImagePath(item)

    if not imagePath then
        -- no frame applies (empty slot or frames disabled): clear a frame left by a previous item,
        -- but only if this widget is currently showing one, to avoid clobbering custom backgrounds
        local currentSource = widget:getImageSource():gsub("%-34$", "")
        if currentSource == "/images/ui/rarity_frames" or currentSource == "/images/ui/containerslot-coloredges" then
            widget:setImageClip(nil)
            widget:setImageSource('/images/ui/item')
        end
        return
    end

    -- 34px slots include their own border: use the 34px sheet instead of stretching the 32px one
    if clip and widget:getWidth() >= 34 and imagePath ~= '/images/ui/item' then
        local x = tonumber(clip:match("^(%d+)"))
        clip = (x / 32 * 34) .. " 0 34 34"
        imagePath = imagePath .. "-34"
    end

    widget:setImageClip(clip)
    widget:setImageSource(imagePath)
    if style then
        widget:setStyle(style)
    end
end

function ItemsDatabase.getColorForRarity(rarity)
    return ItemsDatabase.rarityColors[rarity] or TextColors.white
end

-- Colourise Loot Value (Options > Interface): with None the loot messages have no colour per item
function ItemsDatabase.isLootColoured()
    local option = modules.client_options.getOption('framesRarity')
    return option == 'frames' or option == 'corners'
end

-- "{id|name}" of the server -> "{name, colour}" of setColoredText, or only the name with Colourise Loot Value at None
function ItemsDatabase.setColorLootMessage(text)
    if not ItemsDatabase.isLootColoured() then
        return (text:gsub('{%d+|(.-)}', '%1'))
    end
    local function coloringLootName(match)
        local id, itemName = match:match("(%d+)|(.+)")
        if not id or not itemName then
            -- If pattern doesn't match itemId|itemName format, return the original match with braces
            return "{" .. match .. "}"
        end

        local itemId = tonumber(id)
        if not itemId then
            return itemName or match
        end

        local thingType = g_things.getThingType(itemId, ThingCategoryItem)
        if not thingType then
            return itemName
        end

        local itemInfo = ItemsDatabase.getLootValue(itemId)
        if itemInfo then
            local color = ItemsDatabase.getColorForRarity(getColorForValue(itemInfo))
            return "{" .. itemName .. ", " .. color .. "}"
        else
            return itemName
        end
    end
    return (text:gsub("{(.-)}", coloringLootName))
end

function ItemsDatabase.getTierClip(tier)
    local xOffset = (math.min(math.max(tier, 1), 10) - 1) * 9
    return {
        x = xOffset,
        y = 0,
        width = 10,
        height = 9
    }
end

function ItemsDatabase.setTier(widget, item, isSmall)
    if not widget or not widget.tier then
        return
    end
    if isSmall == nil then
        isSmall = true
    end
    local tier = type(item) == "number" and item or (item and item:getTier()) or 0
    if tier <= 0 then
        widget.tier:setVisible(false)
        return
    end
    local config
    if isSmall then
        local normalizedTier = math.min(math.max(tier, 1), 10)
        config = {
            xOffset = (normalizedTier - 1) * 9,
            width = 10,
            height = 9,
            size = "10 9",
            source = '/images/inventory/tiers-strip'
        }
    else
        local normalizedTier = math.min(math.max(tier, 1), 18)
        local xOffset = (normalizedTier - 1) * 18 + 1
        config = {
            xOffset = xOffset,
            width = 18,
            height = 16,
            size = "18 16",
            source = '/images/inventory/tiers-strip-big'
        }
    end

    widget.tier:setImageClip({
        x = config.xOffset,
        y = 0,
        width = config.width,
        height = config.height
    })
    widget.tier:setSize(config.size)
    widget.tier:setImageSource(config.source)
    widget.tier:setImageSize(config.size)
    widget.tier:setVisible(true)
end



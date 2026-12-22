Helpers = {}

-- Replaces table contents in-place to preserve the reference for reactive UI bindings.
-- Recursively preserves sub-table references (e.g. transfer.currentList.donors)
-- when both target and source have a table at the same key.
function Helpers.replaceTableContents(target, source)
    local sourceKeys = {}
    for k in pairs(source) do sourceKeys[k] = true end

    for k in pairs(target) do
        if not sourceKeys[k] then target[k] = nil end
    end

    for k, v in pairs(source) do
        if type(v) == 'table' and type(target[k]) == 'table' then
            Helpers.replaceTableContents(target[k], v)
        else
            target[k] = Helpers.cloneValue(v)
        end
    end
end

function Helpers.cloneValue(value)
    if type(value) == 'table' then
        if table and type(table.recursivecopy) == 'function' then
            return table.recursivecopy(value)
        end

        local copy = {}
        for key, child in pairs(value) do
            copy[key] = Helpers.cloneValue(child)
        end
        return copy
    end

    return value
end

function Helpers.normalizeTierPriceEntries(entries)
    local prices = {}
    if type(entries) ~= 'table' then
        return prices
    end

    for _, entry in ipairs(entries) do
        if type(entry) == 'table' then
            local tierId = tonumber(entry.tier) or tonumber(entry.tierId) or tonumber(entry.id)
            local price = tonumber(entry.price) or tonumber(entry.cost) or tonumber(entry.value)
            if tierId then
                prices[tierId + 1] = price or 0
            end
        end
    end

    return prices
end

function Helpers.normalizeClassPriceEntries(entries)
    local pricesByClass = {}
    if type(entries) ~= 'table' then
        return pricesByClass
    end

    for _, classInfo in ipairs(entries) do
        if type(classInfo) == 'table' then
            local classId = tonumber(classInfo.classId)
                or tonumber(classInfo.id)
                or tonumber(classInfo.classification)
            if classId then
                pricesByClass[classId] = Helpers.normalizeTierPriceEntries(classInfo.tiers)
            end
        end
    end

    return pricesByClass
end

function Helpers.formatHistoryDate(timestamp)
    if not timestamp then
        return tr('Unknown')
    end
    
    -- If already a formatted string (contains "-" or ":"), return it as-is
    if type(timestamp) == 'string' then
        if string.find(timestamp, '-') or string.find(timestamp, ':') then
            return timestamp
        end
        -- Try to convert string to number (in case it's a numeric string)
        timestamp = tonumber(timestamp)
        if not timestamp then
            return tr('Unknown')
        end
    end
    
    -- If it's a number (unix timestamp), format it
    if type(timestamp) == 'number' then
        if timestamp == 0 then
            return tr('Unknown')
        end
        -- Protect os.date call with pcall in case of invalid timestamp
        local success, result = pcall(os.date, '%Y-%m-%d, %H:%M:%S', timestamp)
        if success then
            return result
        else
            return tr('Unknown')
        end
    end
    
    return tr('Unknown')
end

Helpers.rightArrow = "/images/icons/icon-arrow-rightlarge"
Helpers.filledRightArrow = "/modules/game_forge/images/arrows/icon-arrow-rightlarge-filled.png"

Helpers.baseResult = {
    leftItemId = -1,
    leftTier = 0,
    leftClip = nil,
    rightItemId = -1,
    rightTier = 0,
    rightClip = nil,
    label = "",
    labelResult = "",
    bonusItem = -1,
    bonus = 0,
    bonusTier = 0,
    bonusItemClip = nil,
    bonusLabel = "",
    bonusAction = nil,
    arrows = {
        { arrow = Helpers.rightArrow, },
        { arrow = Helpers.filledRightArrow, },
        { arrow = Helpers.rightArrow, }
    },
    buttonLabel = "Close"
}

local DUST_ITEM = 37160
local EXALTED_CORE_ITEM = 37110
local GOLD_ITEM = 3031

-- place of the currency icon inside a sentence, and the icon of each bonus that has one
local ICON = "\1"
local BONUS_ICONS = {
    [1] = "dust",
    [2] = "core",
    [3] = "gold"
}

function Helpers.bonusIcon(bonus)
    return BONUS_ICONS[bonus]
end

-- the text before and after the icon; only the text when there is no icon in it
function Helpers.splitAtIcon(text)
    local at = text:find(ICON, 1, true)
    if not at then
        return text
    end
    return text:sub(1, at - 1), text:sub(at + 1)
end

-- Bonus of a fusion result, as the server rolls it (Canary forgeBonus and Player::forgeFuseItems):
-- 1 dust kept, 2 exalted cores kept, 3 gold kept, 4 second item kept one tier lower,
-- 5 second item kept with its tier, 6 second item kept one tier higher, 7 fused item gained two tiers,
-- 8 the fusion failed but the exalted core kept the tier of the second item, 9 dust refilled up to its limit.
-- result.leftItemId/leftTier are the fused item and its tier before the fusion.
-- Returns the item to show, its tier and the text, or nil when there is nothing to show.
function Helpers.describeFusionBonus(result, bonus, lastAction)
    if bonus <= 0 or tonumber(result.actionType) == 1 or result.convergence == true then
        return nil
    end

    local itemId = result.leftItemId
    local tier = tonumber(result.leftTier) or 0

    -- Texts of the official client (exaltation_result_bonus_*); ICON is the picture of the resource in the sentence
    if bonus == 1 then
        return DUST_ITEM, 0, tr("Neat! The used %d%s were not consumed.", tonumber(lastAction.dust) or 0, ICON)
    elseif bonus == 2 then
        -- the cores are only kept when some were used
        local cores = tonumber(result.coreCount) or 0
        if cores <= 0 then
            return nil
        end
        if cores == 1 then
            return EXALTED_CORE_ITEM, 0, tr("Great! The used %s was not consumed.", ICON)
        end
        return EXALTED_CORE_ITEM, 0, tr("Fantastic! The used %d%s were not consumed.", cores, ICON)
    elseif bonus == 3 then
        return GOLD_ITEM, 0, tr("Awesome! The used %s%s were not consumed.",
            comma_value(tonumber(lastAction.price) or 0), ICON)
    elseif bonus == 4 then
        return itemId, math.max(tier - 1, 0), tr("What luck! Your item only lost one tier instead of being consumed.")
    elseif bonus == 5 then
        return itemId, tier, tr("Lucky you! You kept the second item and its tier.")
    elseif bonus == 6 then
        return itemId, tier + 1, tr("Terrific! Both of your items gained an additional tier.")
    elseif bonus == 7 then
        -- the server only sends this bonus when the second tier fits the maximum tier of the item
        return itemId, tier + 2, tr(
            "Unbelievable! You must be blessed by the Tibian gods! Your fused item gained two instead of one tier!")
    elseif bonus == 8 then
        if tier == 0 then
            return itemId, tier, tr("Stroke of luck! The second item was not consumed.")
        end
        return itemId, tier, tr("Fortune favoured you! The second item did not lose a tier.")
    elseif bonus == 9 then
        return DUST_ITEM, 0, tr("Very convenient! Your dust supply has been completely refilled.")
    end

    return nil
end

-- splits a text in lines of at most maxChars, keeping the line breaks it already has
-- (the HTML spans of the result window do not wrap)
function Helpers.wrapLines(text, maxChars)
    local lines = {}
    for paragraph in (tostring(text or "") .. "\n"):gmatch("(.-)\n") do
        local line = ""
        for word in paragraph:gmatch("%S+") do
            if line ~= "" and #line + 1 + #word > maxChars then
                lines[#lines + 1] = { text = line }
                line = word
            else
                line = line == "" and word or (line .. " " .. word)
            end
        end
        if line ~= "" then
            lines[#lines + 1] = { text = line }
        end
    end
    return lines
end

-- tier badge shown on the items drawn at 64x64 (images/inventory/tiers-strip-big: 18x16 per tier)
function Helpers.getBigTierClip(tier)
    local index = math.min(math.max(tonumber(tier) or 1, 1), 10) - 1
    return { x = index * 18, y = 0, width = 18, height = 16 }
end

Helpers.green = "#44ad25"
-- outcome colours of the result window: TibiaStyle.green1 and red2 (ExaltationResultDialog.qml)
Helpers.resultGreen = "#44ad25"
Helpers.red = "#d33c3c"
Helpers.grey = "#c0c0c0"

-- name of an item for the texts, with a neutral fallback when the assets have none
local function itemName(itemId)
    local item = itemId and itemId > 0 and Item.create(itemId, 1)
    if item then
        local name = item.getName and item:getName() or ""
        if name == "" and item.getMarketData then
            local market = item:getMarketData()
            name = market and market.name or ""
        end
        if name ~= "" then
            return name:sub(1, 1):upper() .. name:sub(2)
        end
    end
    return tr("The item")
end

-- Hover texts of the official client (client.en.qm, ids exaltation_forge_*), in the order the official pages pick
-- them (ExaltationForgeFusionPage.qml, ...TransferPage.qml, ...ConversionPage.qml). Every text goes through tr().
local function hoverText(data, currentType)
    local fusion, transfer, conversion = data.fusion, data.transfer, data.conversion

    if currentType == "convert-dust" then
        return tr(
            "Convert your dust into slivers. Slivers are used to create exalted cores which are useful for fusions and transfers.")
    end

    if currentType == "convert-dust-cost" then
        local necessaryDusts = conversion.necessaryDustToSliver or 0
        if (data.currentDust or 0) < necessaryDusts then
            return tr("You do not have enough dust to generate a sliver.")
        end
        return tr("Click here to convert %d dust into %d slivers.", necessaryDusts, conversion.dustToSliver or 0)
    end

    if currentType == "convert-sliver" then
        return tr("Convert slivers into exalted cores. Exalted cores are useful for fusions and transfers.")
    end

    if currentType == "convert-sliver-cost" then
        local necessarySliver = conversion.sliverToCore or 0
        if (data.currentSlivers or 0) < necessarySliver then
            return tr("You do not have enough slivers to generate an exalted core.")
        end
        return tr("Click here to convert %d slivers into one exalted core.", necessarySliver)
    end

    if currentType == "increase-dust-limit" then
        return tr("Use dust to increase permanently the amount of the dust you can gather (currently %d).",
            conversion.dustMax or 0)
    end

    if currentType == "increase-dust-limit-cost" then
        local dustMax = conversion.dustMax or 0
        if dustMax >= (conversion.dustCap or 0) then
            return tr("Maximum Reached")
        end
        if (data.currentDust or 0) < conversion.dustMaxIncreaseCost then
            return tr("You do not have enough dust to raise the limit.")
        end
        return tr("Click here to spend %d dust to increase your limit from %d to %d.",
            conversion.dustMaxIncreaseCost, dustMax, dustMax + FORGE_DUST_LIMIT_STEP)
    end

    if currentType == "transfer-convergence" then
        return tr("A Convergence transfer does not reduce the tier of the consumed item.")
    end

    if currentType == "transfer-cost-donor-item" then
        if #transfer.currentList.donors == 0 then
            return tr(
                "You do not carry an item whose tier can be transferred. Note that imbued items cannot be used for a transfer.")
        end
        return tr(
            "Select an item whose tier you want to transfer. Warning! This item will be consumed during the transfer.")
    end

    if currentType == "transfer-cost-receiver-item" then
        if transfer.selected.id == -1 then
            return tr("First select an item whose tier you want to transfer.")
        end
        if #(ForgeController:gridItems('receivers')) == 0 then
            return tr(
                "You do not carry an item to which you can transfer a tier. Note that imbued items cannot be used for a transfer.")
        end
        return tr("Select the item to which you want to transfer the tier.")
    end

    -- nothing chosen yet in the transfer: the same two texts under the donor preview and the exalted core cost
    local function noDonorText()
        if #transfer.currentList.donors == 0 then
            return tr(
                "You do not carry an item whose tier can be transferred. Note that imbued items cannot be used for a transfer.")
        end
        return tr("Please select an item above to continue.")
    end

    if currentType == "transfer-cost-donor-preview" then
        if transfer.selected.id == -1 then
            return noDonorText()
        end
        return tr("%s with tier %d will be consumed during the transfer.", itemName(transfer.selected.id),
            transfer.selected.tier or 0)
    end

    if currentType == "transfer-cost-dust" then
        local necessaryDusts = transfer.isConvergence and transfer.convergenceDust or transfer.dust or 0
        if (data.currentDust or 0) < necessaryDusts then
            return tr("A transfer requires %d dust. Unfortunately you do not have the needed amount.", necessaryDusts)
        end
        return tr("A transfer requires %d dust.", necessaryDusts)
    end

    if currentType == "transfer-cost-exalted-core" then
        if transfer.selected.id == -1 then
            return noDonorText()
        end
        local necessaryCores = transfer.necessaryExaltedCores or 0
        local missing = (data.currentExaltedCores or 0) < necessaryCores
        if necessaryCores > 1 then
            if missing then
                return tr("A transfer requires %d exalted cores. Unfortunately, you do not have that many.",
                    necessaryCores)
            end
            return tr("A transfer requires %d exalted cores.", necessaryCores)
        end
        if missing then
            return tr("A transfer requires an exalted core. Unfortunately you do not have one.")
        end
        return tr("A transfer requires one exalted core.")
    end

    if currentType == "transfer-forge-action" then
        if transfer.selected.id == -1 or transfer.selectedTarget.id == -1 then
            return tr(
                "Please select both the item whose tier you wish to transfer and the item you want to transfer the tier to.")
        end
        if not transfer.canTransfer then
            return tr("You do not have all the ingredients you need.")
        end
        return tr("Click here to carry out the transfer. This will consume all required ingredients.")
    end

    local noFusibleItems = #fusion.currentList == 0

    if currentType == "fusion-convergence" then
        return tr(
            "A Convergence fusion has a 100%% success rate. Unlike a regular fusion, there is no chance of a bonus effect.")
    end

    if currentType == "fusion-select-item" then
        if noFusibleItems then
            return tr("You do not carry any fusible items. Note that you cannot fuse any imbued items.")
        end
        return tr("Select an item you want to fuse.")
    end

    if currentType == "fusion-preview-item" then
        if fusion.selected.id == -1 then
            if noFusibleItems then
                return tr("You do not carry any fusible items. Note that you cannot fuse any imbued items.")
            end
            return tr("Please select an item above to continue.")
        end
        local warning = (fusion.selected.tier or 0) == 0 and tr("The item will be consumed even if the fusion fails.") or
            tr("The item will lose a tier even if the fusion fails.")
        return tr("For the fusion a second item of the same type and tier is needed, which will be consumed. Be warned!") ..
            " " .. warning
    end

    if currentType == "fusion-cost-dust" then
        local necessaryDust = fusion.isConvergence and fusion.convergenceDust or fusion.dust or 0
        if (data.currentDust or 0) < necessaryDust then
            return tr("A fusion requires %d dust. Unfortunately you do not own the needed amount.", necessaryDust)
        end
        return tr("A fusion requires %d dust. Be warned! The dust will be consumed even if the fusion fails.",
            necessaryDust)
    end

    if currentType == "fusion-improve-chance" then
        local base = fusion.chanceBase
        local improved = base + fusion.chanceImproved
        if fusion.chanceImprovedChecked then
            return tr(
                "Click here if you do not want to use the exalted core. This will reduce your chance from %d%% to %d%%.",
                improved, base)
        end
        return tr(
            "Improve your chances! Click here to raise your chance for a successful fusion from %d%% to %d%% at the cost of one exalted core.",
            base, improved)
    end

    if currentType == "fusion-reduce-loss" then
        if fusion.reduceTierLossChecked then
            return tr(
                "Click here if you do not want to use the exalted core. Note that you will lose the chance to keep the tier on the second item in case the fusion fails.")
        end
        return tr(
            "Reduce your losses! Click here to pay one exalted core and with that get a %d%% chance of keeping the tier of the second item in case the fusion fails.",
            fusion.reduceTierLoss)
    end

    if currentType == "fusion-forge-action" then
        if fusion.selected.id == -1 or (fusion.isConvergence and fusion.selectedTarget.id == -1) then
            return tr("Please select all required ingredients.")
        end
        if not fusion.canFusion then
            return tr("You do not have all the ingredients you need.")
        end
        return tr("Click here to start a fusion attempt. This will consume or alter the required ingredients.")
    end
end

-- exaltation_forge_readonly_mode_*: instead of the text of the forge button, after the one of the other areas
local function readOnlyText(text, currentType)
    if currentType == "fusion-forge-action" or currentType == "transfer-forge-action" then
        return tr("Visit the Exaltation Forge to perform this action.")
    end
    local action = currentType:match("^(%a+)%-")
    if action ~= "fusion" and action ~= "transfer" then
        return text
    end
    return text .. "\n" .. tr("Visit the Exaltation Forge to carry out a %s.", tr(action))
end

function Helpers.handleDescription(data, currentType)
    local text = hoverText(data, currentType)
    if text and data.readOnly then
        text = readOnlyText(text, currentType)
    end
    if text then
        data.description = text
    end
end

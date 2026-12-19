-- Gem vessels of the Wheel of Destiny: eight vessels opened by the Gem Vessel perks, and the
-- Revelation Mastery perks. A gem has no domain: it fits any vessel of its quality.
GemVessels = {}

-- vessel quality in unlock order (0 lesser, 1 regular, 2 greater), as shown by the Gem Atelier
GemVessels.QUALITY = { 0, 1, 2, 0, 2, 1, 2, 2 }
-- slices of the Gem Vessel perks and of the Revelation Mastery perks (value: domain)
GemVessels.SLICES = { 5, 7, 10, 15, 22, 27, 30, 32 }
GemVessels.MASTERY_SLICES = { [9] = 1, [17] = 2, [20] = 3, [28] = 4 }
GemVessels.MASTERY_POINTS = 125

GemVessels.VESSEL_TEXT = '+1 Gem Vessel\nEach node grants +1 Damage / Healing\nand unlocks a vessel in the Gem Atelier.'
GemVessels.MASTERY_TEXT = 'Gain additional promotion points\ntowards unlocking the related\nRevelation perk'

local function sliceFilled(slice)
    local points = WheelOfDestiny.pointInvested[slice]
    return points ~= nil and points >= WheelBonus[slice - 1].maxPoints
end

-- vessels open in a fixed order, one for each filled Gem Vessel perk
function GemVessels.unlockedVessels()
    local count = 0
    for _, slice in ipairs(GemVessels.SLICES) do
        if sliceFilled(slice) then
            count = count + 1
        end
    end
    return count
end

function GemVessels.vesselOfGem(gemID)
    for index, id in ipairs(WheelOfDestiny.equipedGems or {}) do
        if id == gemID then
            return index
        end
    end
    return nil
end

-- gems that are placed in an unlocked vessel
function GemVessels.activeGems()
    local gems = {}
    local unlocked = GemVessels.unlockedVessels()
    for index = 1, unlocked do
        local id = WheelOfDestiny.equipedGems and WheelOfDestiny.equipedGems[index] or -1
        local data = id >= 0 and GemAtelier.getGemDataById(id)
        if data then
            table.insert(gems, data)
        end
    end
    return gems
end

function GemVessels.rebuildBonuses()
    WheelOfDestiny.equipedGemBonuses = {}
    for _, gem in ipairs(GemVessels.activeGems()) do
        local mods = { { gem.lesserBonus, false } }
        if gem.gemType >= 1 then
            table.insert(mods, { gem.regularBonus, false })
        end
        if gem.gemType >= 2 then
            table.insert(mods, { gem.supremeBonus, true })
        end
        for _, mod in ipairs(mods) do
            table.insert(WheelOfDestiny.equipedGemBonuses, { bonusID = mod[1], supreme = mod[2], gemID = gem.gemID })
        end
    end
end

-- domains whose Revelation Mastery perk is filled
function GemVessels.filledMasteries()
    local domains = {}
    for slice, domain in pairs(GemVessels.MASTERY_SLICES) do
        if sliceFilled(slice) then
            table.insert(domains, domain)
        end
    end
    table.sort(domains)
    return domains
end

-- Revelation Mastery perks and Revelation Mastery gem mods
function GemVessels.addRevelationPoints(extraPoints)
    for slice, domain in pairs(GemVessels.MASTERY_SLICES) do
        if sliceFilled(slice) then
            extraPoints[domain] = (extraPoints[domain] or 0) + GemVessels.MASTERY_POINTS
        end
    end
    for _, gem in ipairs(GemVessels.activeGems()) do
        if gem.gemType >= 2 and gem.supremeBonus > 0 then
            local vocationId = translateVocation(WheelOfDestiny.vocationId)
            local list = gem.supremeBonus > 5 and VocationSupremeMods[vocationId] or FlatSupremeMods
            local bonus = list and list[gem.supremeBonus]
            if bonus and bonus.domain then
                local value = getBonusValueUpgrade(gem.supremeBonus, gem.gemID, true, true)
                extraPoints[bonus.domain + 1] = (extraPoints[bonus.domain + 1] or 0) + value
            end
        end
    end
end

-- wheel window of the server: `vessels` has the gem of each vessel, -1 for an empty one.
-- The last three come from the 0x5F of 15.40 (client.exe), in this order after supremeUpgraded
-- (parseOpenWheelWindow): the points of each used promotion scroll as {itemId, points} pairs (u8 after each scroll
-- id), the Shrines of Insight / Path of Insight quest bool (Monk) and the points bought in the Hunting Task Shop
-- (u16). The two are independent: the bool alone gives the "Path of Insight" line and the u16 alone (when > 0) the
-- Hunting Task Shop line (SkillWheelPage.qml promotionPointsText). The local Canary sends only the Hunting Task
-- Shop purchases in the u16 (player_wheel.cpp getHuntingTaskShopPoints).
function GemVessels.onDestinyWheel(playerId, canView, changeState, vocationId, points, scrollPoints, pointInvested,
                                   usedPromotionScrolls, vessels, atelierGems, basicUpgraded, supremeUpgraded,
                                   scrollItemPoints, monkQuest, huntingTaskPoints)
    WheelOfDestiny.bonusScrollItemPoints = type(scrollItemPoints) == 'table' and scrollItemPoints or {}
    WheelOfDestiny.huntingTaskPoints = tonumber(huntingTaskPoints) or 0
    local insight = (monkQuest == true or (tonumber(monkQuest) or 0) ~= 0) and 1 or 0
    WheelOfDestiny.onDestinyWheel(playerId, canView, changeState, vocationId, points, scrollPoints, pointInvested,
        usedPromotionScrolls, vessels, atelierGems, basicUpgraded, supremeUpgraded, insight)
end

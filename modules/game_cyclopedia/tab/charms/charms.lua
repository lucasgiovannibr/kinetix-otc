local UI = nil
local TypeCharmRadioGroup = nil
Cyclopedia.Charms = {}
local charmCategory_t = {
    CHARM_ALL = 0,
    CHARM_MAJOR = 1,
    CHARM_MINOR = 2
};

local charm_t = {
    CHARM_UNDEFINED = 0,
    CHARM_OFFENSIVE = 1,
    CHARM_DEFENSIVE = 2,
    CHARM_PASSIVE = 3
};
local charmRune_t = {
    CHARM_WOUND = 0,
    CHARM_ENFLAME = 1,
    CHARM_POISON = 2,
    CHARM_FREEZE = 3,
    CHARM_ZAP = 4,
    CHARM_CURSE = 5,
    CHARM_CRIPPLE = 6,
    CHARM_PARRY = 7,
    CHARM_DODGE = 8,
    CHARM_ADRENALINE = 9,
    CHARM_NUMB = 10,
    CHARM_CLEANSE = 11,
    CHARM_BLESS = 12,
    CHARM_SCAVENGE = 13,
    CHARM_GUT = 14,
    CHARM_LOW = 15,
    CHARM_DIVINE = 16,
    CHARM_VAMP = 17,
    CHARM_VOID = 18,
    CHARM_SAVAGE = 19,
    CHARM_FATAL = 20,
    CHARM_VOIDINVERSION = 21,
    CHARM_CARNAGE = 22,
    CHARM_OVERPOWER = 23,
    CHARM_OVERFLUX = 24
}

local charms = {
    [charmRune_t.CHARM_WOUND] = {
        name = "Wound",
        description = "Triggers on a creature with a chance to deal 5% of its initial HP as physical damage.",
        category = charmCategory_t.CHARM_MAJOR,
        type = charm_t.CHARM_OFFENSIVE,
        percent = 5,
        chance = {5, 10, 11},
        points = {240, 360, 1200}
    },
    [charmRune_t.CHARM_ENFLAME] = {
        name = "Enflame",
        description = "Triggers on a creature with a chance to deal 5% of its initial HP as fire damage.",
        category = charmCategory_t.CHARM_MAJOR,
        type = charm_t.CHARM_OFFENSIVE,
        percent = 5,
        chance = {5, 10, 11},
        points = {400, 600, 2000}
    },
    [charmRune_t.CHARM_POISON] = {
        name = "Poison",
        description = "Triggers on a creature with a chance to deal 5% of its initial HP as earth damage.",
        category = charmCategory_t.CHARM_MAJOR,
        type = charm_t.CHARM_OFFENSIVE,
        percent = 5,
        chance = {5, 10, 11},
        points = {240, 360, 1200}
    },
    [charmRune_t.CHARM_FREEZE] = {
        name = "Freeze",
        description = "Triggers on a creature with a chance to deal 5% of its initial HP as ice damage.",
        category = charmCategory_t.CHARM_MAJOR,
        type = charm_t.CHARM_OFFENSIVE,
        percent = 5,
        chance = {5, 10, 11},
        points = {320, 480, 1600}
    },
    [charmRune_t.CHARM_ZAP] = {
        name = "Zap",
        description = "Triggers on a creature with a chance to deal 5% of its initial HP as energy damage.",
        category = charmCategory_t.CHARM_MAJOR,
        type = charm_t.CHARM_OFFENSIVE,
        percent = 5,
        chance = {5, 10, 11},
        points = {320, 480, 1600}
    },
    [charmRune_t.CHARM_CURSE] = {
        name = "Curse",
        description = "Triggers on a creature with a chance to deal 5% of its initial HP as death damage.",
        category = charmCategory_t.CHARM_MAJOR,
        type = charm_t.CHARM_OFFENSIVE,
        percent = 5,
        chance = {5, 10, 11},
        points = {360, 540, 1800}
    },
    [charmRune_t.CHARM_CRIPPLE] = {
        name = "Cripple",
        description = "Cripples the creature and paralyzes it for 10 seconds.",
        category = charmCategory_t.CHARM_MINOR,
        type = charm_t.CHARM_OFFENSIVE,
        chance = {6, 9, 12},
        messageCancel = "You crippled a monster. (cripple charm)",
        points = {100, 150, 225}
    },
    [charmRune_t.CHARM_PARRY] = {
        name = "Parry",
        description = "Reflects incoming damage back to the aggressor.",
        category = charmCategory_t.CHARM_MAJOR,
        type = charm_t.CHARM_DEFENSIVE,
        chance = {5, 10, 11},
        messageCancel = "You parried an attack. (parry charm)",
        points = {400, 600, 2000}
    },
    [charmRune_t.CHARM_DODGE] = {
        name = "Dodge",
        description = "Dodges an attack with a chance, avoiding all damage.",
        category = charmCategory_t.CHARM_MAJOR,
        type = charm_t.CHARM_DEFENSIVE,
        chance = {5, 10, 11},
        messageCancel = "You dodged an attack. (dodge charm)",
        points = {240, 360, 1200}
    },
    [charmRune_t.CHARM_ADRENALINE] = {
        name = "Adrenaline Burst",
        description = "Boosts movement speed for 10 seconds after being hit.",
        category = charmCategory_t.CHARM_MINOR,
        type = charm_t.CHARM_DEFENSIVE,
        chance = {6, 9, 12},
        messageCancel = "Your movements where bursted. (adrenaline burst charm)",
        points = {100, 150, 225}
    },
    [charmRune_t.CHARM_NUMB] = {
        name = "Numb",
        description = "Numbs the creature and paralyzes it for 10 seconds.",
        category = charmCategory_t.CHARM_MINOR,
        type = charm_t.CHARM_DEFENSIVE,
        chance = {6, 9, 12},
        messageCancel = "You numbed a monster. (numb charm)",
        points = {100, 150, 225}
    },
    [charmRune_t.CHARM_CLEANSE] = {
        name = "Cleanse",
        description = "Removes a negative status effect and grants temporary immunity.",
        category = charmCategory_t.CHARM_MINOR,
        type = charm_t.CHARM_DEFENSIVE,
        chance = {6, 9, 12},
        messageCancel = "You purified an attack. (cleanse charm)",
        points = {100, 150, 225}
    },
    [charmRune_t.CHARM_BLESS] = {
        name = "Bless",
        description = "Reduces skill and XP loss by 10% when killed by the chosen creature.",
        category = charmCategory_t.CHARM_MINOR,
        type = charm_t.CHARM_PASSIVE,
        percent = 10,
        chance = {6, 9, 12},
        points = {100, 150, 225}
    },
    [charmRune_t.CHARM_SCAVENGE] = {
        name = "Scavenge",
        description = "Enhances chances to successfully skin or dust a creature.",
        category = charmCategory_t.CHARM_MINOR,
        type = charm_t.CHARM_PASSIVE,
        chance = {60, 90, 120},
        points = {100, 150, 225}
    },
    [charmRune_t.CHARM_GUT] = {
        name = "Gut",
        description = "Increases creature product yields by 20%.",
        category = charmCategory_t.CHARM_MINOR,
        type = charm_t.CHARM_PASSIVE,
        chance = {6, 9, 12},
        points = {100, 150, 225}
    },
    [charmRune_t.CHARM_LOW] = {
        name = "Low Blow",
        description = "Adds 8% critical hit chance to attacks with critical hit weapons.",
        category = charmCategory_t.CHARM_MAJOR,
        type = charm_t.CHARM_PASSIVE,
        chance = {4, 8, 9},
        points = {800, 1200, 4000}
    },
    [charmRune_t.CHARM_DIVINE] = {
        name = "Divine Wrath",
        description = "Triggers on a creature and deals 5% of its initial HP as holy damage.",
        category = charmCategory_t.CHARM_MAJOR,
        type = charm_t.CHARM_OFFENSIVE,
        percent = 5,
        chance = {5, 10, 11},
        points = {600, 900, 3000}
    },
    [charmRune_t.CHARM_VAMP] = {
        name = "Vampiric Embrace",
        description = "Adds 4% life leech to attacks if using life-leeching equipment.",
        category = charmCategory_t.CHARM_MINOR,
        type = charm_t.CHARM_PASSIVE,
        chance = {1.6, 2.4, 3.2},
        points = {100, 150, 225}
    },
    [charmRune_t.CHARM_VOID] = {
        name = "Void's Call",
        description = "Adds 2% mana leech to attacks if using mana-leeching equipment.",
        category = charmCategory_t.CHARM_MINOR,
        type = charm_t.CHARM_PASSIVE,
        chance = {0.8, 1.2, 1.6},
        points = {100, 150, 225}
    },
    [charmRune_t.CHARM_SAVAGE] = {
        name = "Savage Blow",
        description = "Adds extra critical damage to attacks with critical hit weapons.",
        category = charmCategory_t.CHARM_MAJOR,
        type = charm_t.CHARM_PASSIVE,
        chance = {20, 40, 44},
        points = {800, 1200, 4000}
    },
    [charmRune_t.CHARM_FATAL] = {
        name = "Fatal Hold",
        description = "Prevents creatures from fleeing due to low health for 30 seconds.",
        category = charmCategory_t.CHARM_MINOR,
        type = charm_t.CHARM_PASSIVE,
        chance = {30, 45, 60},
        messageCancel = "Your enemy is not able to flee now for 30 seconds. (fatal hold charm)",
        points = {100, 150, 225}
    },
    [charmRune_t.CHARM_VOIDINVERSION] = {
        name = "Void Inversion",
        description = "Chance to gain mana instead of losing it when taking Mana Drain damage.",
        category = charmCategory_t.CHARM_MINOR,
        type = charm_t.CHARM_PASSIVE,
        chance = {20, 30, 40},
        points = {100, 150, 225}
    },
    [charmRune_t.CHARM_CARNAGE] = {
        name = "Carnage",
        description = "Killing a monster deals physical damage to others nearby.",
        category = charmCategory_t.CHARM_MAJOR,
        type = charm_t.CHARM_OFFENSIVE,
        percent = 15,
        chance = {10, 20, 22},
        points = {600, 900, 3000}
    },
    [charmRune_t.CHARM_OVERPOWER] = {
        name = "Overpower",
        description = "Deals physical damage based on your maximum health.",
        category = charmCategory_t.CHARM_MAJOR,
        type = charm_t.CHARM_OFFENSIVE,
        percent = 5,
        chance = {5, 10, 11},
        points = {600, 900, 3000}
    },
    [charmRune_t.CHARM_OVERFLUX] = {
        name = "Overflux",
        description = "Deals physical damage based on your maximum mana.",
        category = charmCategory_t.CHARM_MAJOR,
        type = charm_t.CHARM_OFFENSIVE,
        percent = 2.5,
        chance = {5, 10, 11},
        points = {600, 900, 3000}
    }
}

-- the 1410+ protocol sends neither names nor descriptions; %s is the value of the tier
local tierDescriptions = {
    [charmRune_t.CHARM_WOUND] = "Triggers on a creature with a %s%% chance to deal 5%% of its initial HP as physical damage.",
    [charmRune_t.CHARM_ENFLAME] = "Triggers on a creature with a %s%% chance to deal 5%% of its initial HP as fire damage.",
    [charmRune_t.CHARM_POISON] = "Triggers on a creature with a %s%% chance to deal 5%% of its initial HP as earth damage.",
    [charmRune_t.CHARM_FREEZE] = "Triggers on a creature with a %s%% chance to deal 5%% of its initial HP as ice damage.",
    [charmRune_t.CHARM_ZAP] = "Triggers on a creature with a %s%% chance to deal 5%% of its initial HP as energy damage.",
    [charmRune_t.CHARM_CURSE] = "Triggers on a creature with a %s%% chance to deal 5%% of its initial HP as death damage.",
    [charmRune_t.CHARM_DIVINE] = "Triggers on a creature with a %s%% chance to deal 5%% of its initial HP as holy damage.",
    [charmRune_t.CHARM_CRIPPLE] = "Each time you hit, you have a %s%% chance to paralyse the creature for 10 seconds.",
    [charmRune_t.CHARM_PARRY] = "Grants a %s%% chance to reflect incoming damage to the aggressor.",
    [charmRune_t.CHARM_DODGE] = "Grants a %s%% chance to dodge an attack.",
    [charmRune_t.CHARM_ADRENALINE] = "Each time you're hit, you have a %s%% chance to trigger a burst of adrenaline, boosting your speed by 150%% for 10 seconds.",
    [charmRune_t.CHARM_NUMB] = "Each time you're hit, you have a %s%% chance to paralyse the creature for 10 seconds.",
    [charmRune_t.CHARM_CLEANSE] = "Each time you're hit, you have a %s%% chance to remove a negative status effect and become immune to it for a while.",
    [charmRune_t.CHARM_BLESS] = "Reduces skill and experience loss by %s%% when killed by the chosen creature.",
    [charmRune_t.CHARM_SCAVENGE] = "Enhances your chances to successfully skin or dust the creature by %s%%.",
    [charmRune_t.CHARM_GUT] = "Gutting the creature yields %s%% more creature products.",
    [charmRune_t.CHARM_LOW] = "Adds %s%% critical hit chance to attacks with critical hit weapons.",
    [charmRune_t.CHARM_VAMP] = "Adds %s%% life leech to attacks if wearing life-leeching equipment.",
    [charmRune_t.CHARM_VOID] = "Adds %s%% mana leech to attacks if wearing mana-leeching equipment.",
    [charmRune_t.CHARM_SAVAGE] = "Adds %s%% critical extra damage to attacks with critical hit weapons.",
    [charmRune_t.CHARM_FATAL] = "Each time you hit, you have a %s%% chance to prevent the creature from fleeing for 30 seconds.",
    [charmRune_t.CHARM_VOIDINVERSION] = "Grants a %s%% chance to gain mana instead of losing it when taking mana drain damage.",
    [charmRune_t.CHARM_CARNAGE] = "Killing the creature has a %s%% chance to deal physical damage to nearby monsters.",
    [charmRune_t.CHARM_OVERPOWER] = "Triggers on a creature with a %s%% chance to deal physical damage based on your maximum health.",
    [charmRune_t.CHARM_OVERFLUX] = "Triggers on a creature with a %s%% chance to deal physical damage based on your maximum mana."
}

-- a locked charm shows what the first tier gives
local function charmDescription(id, tier)
    local info = charms[id]
    local value = info.chance and info.chance[math.max(1, tier)]
    if tierDescriptions[id] and value then
        return tr(tierDescriptions[id], value)
    end
    return info.description
end

-- ==========================================================================================
-- 1410+ screen (charms1410.otui)
-- ==========================================================================================
local modern = {
    selected = nil,    -- charm id
    creature = nil,    -- race id picked in the list
    slots = 0          -- charms that can still be assigned
}

local function selectedCategory()
    local widget = TypeCharmRadioGroup and TypeCharmRadioGroup:getSelectedWidget()
    return widget and widget:getId() == "MinorCharms" and charmCategory_t.CHARM_MINOR or charmCategory_t.CHARM_MAJOR
end

local function raceName(raceId)
    local name = g_things.getRaceData(raceId).name
    if name == "" then
        return string.format("unnamed_%d", raceId)
    end
    return name:capitalizeWords()
end

local function showCreature(box, raceId)
    box.Sprite:setVisible(raceId ~= nil)
    if raceId then
        box.Sprite:setOutfit(g_things.getRaceData(raceId).outfit)
        box.Sprite:getCreature():setStaticWalking(1000)
    end
end

local function showCharmIcon(box, id, tier)
    box.Image:setImageClip({ x = id * 32, y = 0, width = 32, height = 32 })
    box.Slot:setVisible(tier == 0)
    box.Mask:setVisible(tier == 0)
    box.Grade:setVisible(tier > 0)
    if tier > 0 then
        box.Grade:setImageSource("/game_cyclopedia/images/charms/border/backdrop_charmgrade" .. math.min(tier, 3))
    end
end

-- box: TibiaCurrencyView
local function showPrice(box, amount, affordable)
    box:setText(comma_value(amount))
    box:setTooLowBalance(not affordable)
end

-- why the button is disabled (client.exe texts monster_bonus_effects_tooltip_*); nil enables it
local function selectButtonReason(assigned, tier)
    if assigned then
        return tr("This Charm is already assigned to a creature.")
    elseif tier == 0 then
        return tr("This Charm must be unlocked first.")
    elseif modern.slots == 0 then
        return tr("There are no Charms left to assign.")
    elseif not modern.creature then
        return tr("You must select a creature first.")
    end
    return nil
end

local function selectCreatureEntry(info, entry)
    for _, child in ipairs(info.CreaturesBase.CreatureList:getChildren()) do
        child:setChecked(child == entry)
    end
    modern.creature = entry.raceId
    showCreature(info.CreatureBox, entry.raceId)
    info.SelectButton:setDisabledReason(nil)
end

local function fillCreatureList(info, raceIds, enabled)
    local list = info.CreaturesBase.CreatureList
    list:destroyChildren()
    for _, raceId in ipairs(raceIds) do
        local entry = g_ui.createWidget("CharmCreatureEntry", list)
        entry:setText(raceName(raceId))
        entry.raceId = raceId
        entry:setEnabled(enabled)
        if enabled then
            entry.onClick = function()
                selectCreatureEntry(info, entry)
            end
        end
    end
end

-- bestiary stage (4 = completed) of the creatures offered, asked to the server by loadCharms
Cyclopedia.Charms.progress = {}

-- creatures offered for this charm: one charm of each type per creature, and a major charm only when the 0xD8 does not
-- keep the creature for the minor ones (a bestiary entry not completed)
local function eligibleCreatures(entry)
    local taken = {}
    local data = Cyclopedia.Charms.Data
    for _, charm in pairs(data and data.charms or {}) do
        local info = charms[charm.id]
        if info and info.category == entry.category and charm.asignedStatus and (charm.raceId or 0) > 0 then
            taken[charm.raceId] = true
        end
    end
    local major = entry.category == charmCategory_t.CHARM_MAJOR
    local blocked = {}
    for _, finished in ipairs(data and data.finishedMonsterEntries or {}) do
        local usedByMinor = finished.hasCharm and finished.charmCategory == charmCategory_t.CHARM_MINOR
        local usedByMajor = finished.hasCharm and not usedByMinor
        blocked[finished.raceId] = major and (finished.onlyMinor or usedByMajor) or not major and usedByMinor
    end
    local list = {}
    for _, raceId in ipairs(Cyclopedia.Charms.Monsters or {}) do
        local stage = Cyclopedia.Charms.progress[raceId]
        if not taken[raceId] and not blocked[raceId] and (not major or stage == nil or stage >= 4) then
            table.insert(list, raceId)
        end
    end
    return list
end

local function selectModernCharm(card)
    local data = card.data
    local info = UI.InformationBase
    local player = g_game.getLocalPlayer()
    local entry = charms[data.id]
    local tier = data.tier or 0
    local assigned = data.asignedStatus and data.raceId and data.raceId > 0

    modern.selected = data.id
    modern.creature = nil
    UI.InformationBase.data = data
    for _, child in ipairs(card:getParent():getChildren()) do
        child.Selection:setVisible(child == card)
    end

    info:setText(entry.name)
    info.Description:setText(charmDescription(data.id, tier))
    showCharmIcon(info.ItemBase, data.id, tier)

    -- unlock / upgrade
    local major = entry.category == charmCategory_t.CHARM_MAJOR
    local cost = entry.points[tier + 1]
    local balance = player:getResourceBalance(major and ResourceTypes.CHARM or ResourceTypes.MINOR_CHARM)
    if not cost then
        info.UpgradeButton:setText(tr("Fully Unlocked"))
    elseif tier == 0 then
        info.UpgradeButton:setText(tr("Unlock"))
    else
        info.UpgradeButton:setText(tr("Upgrade to %s%%", entry.chance[tier + 1]))
    end
    local upgradeReason
    if not cost then
        upgradeReason = tr("This Charm is already fully unlocked.")
    elseif cost > balance then
        upgradeReason = tr(major and "You do not have enough Charm Points." or
            "You do not have enough Minor Charm Echoes.")
    end
    info.UpgradeButton:setDisabledReason(upgradeReason)
    info.PointsPrice:setIconId(major and "MonsterBonusPoints" or "MinorCharmEchoes")
    showPrice(info.PointsPrice, cost or 0, not cost or cost <= balance)

    -- removal
    local removeCost = assigned and data.removeRuneCost or 0
    local canRemove = removeCost <= player:getTotalMoney()
    local clearReason
    if not canRemove then
        clearReason = tr("You do not have enough gold.")
    elseif not assigned then
        clearReason = tr("This Charm is not assigned to any creature.")
    end
    info.ClearButton:setDisabledReason(clearReason)
    showPrice(info.GoldPrice, removeCost, canRemove)

    -- creature
    -- 255 means no limit (Charm Expansion)
    local canAssign = tier > 0 and not assigned and modern.slots > 0
    info.SearchEdit:setText("")
    info.SearchEdit:setEnabled(canAssign)
    info.SelectButton:setDisabledReason(selectButtonReason(assigned, tier))
    showCreature(info.CreatureBox, assigned and data.raceId or nil)
    if assigned then
        fillCreatureList(info, { data.raceId }, false)
    else
        fillCreatureList(info, canAssign and eligibleCreatures(entry) or {}, true)
    end
end

local function createModernCard(data)
    local list = UI.mainPanelCharmsType.panelCharmList.CharmList
    local card = g_ui.createWidget("CharmCard", list)
    local tier = data.tier or 0

    card:setId(tostring(data.id))
    card.data = data
    card.category = data.category
    card.Frame:setText(charms[data.id].name)
    showCharmIcon(card.ItemBase, data.id, tier)
    local assigned = data.asignedStatus and data.raceId and data.raceId > 0
    showCreature(card.CreatureBox, assigned and data.raceId or nil)
    card.onClick = function()
        selectModernCharm(card)
    end
end

-- shows the cards of the chosen type; keeps `wanted` selected when it belongs to it
local function showCharmCategory(wanted)
    local list = UI.mainPanelCharmsType.panelCharmList.CharmList
    local category = selectedCategory()
    local first, chosen
    for _, card in ipairs(list:getChildren()) do
        local visible = card.category == category
        card:setVisible(visible)
        if visible then
            first = first or card
            if card.data.id == wanted then
                chosen = card
            end
        end
    end
    list:getLayout():update()
    if chosen or first then
        selectModernCharm(chosen or first)
    end
end

-- MonsterBonusEffectsDialog.qml storeAndResetPanel and client.exe 1404360f0: 255 means no limit (Charm Expansion) and hides
-- the text, the help and the Store button; without it the button offers Premium Time first, then the Charm Expansion
local UNLIMITED_SLOTS = 255

local function updateCharmStore(panel, player)
    local limited = modern.slots ~= UNLIMITED_SLOTS
    for _, id in ipairs({ 'AssignLabel', 'InfoIcon', 'StoreButton' }) do
        panel[id]:setVisible(limited)
    end
    panel.resetAllButton:setMarginTop(limited and 64 or 36)
    panel.ResetPrice:setMarginTop(limited and 89 or 61)
    if not limited then
        return
    end
    if modern.slots > 0 then
        panel.AssignLabel:setText(tr("You can assign\n%d more Charms", modern.slots))
    else
        panel.AssignLabel:setColoredText(tr("You can assign\n%s more Charms", "[color=#D33C3C]0[/color]"))
    end
    -- two lines, client.exe 1404361b0
    local remaining = modern.slots > 0 and tr('You can assign %s more Charms to creatures.', modern.slots) or
        tr('You cannot assign more Charms to creatures.')
    panel.InfoIcon:setTooltip(remaining .. '\n' .. (player:isPremium() and
        tr('Buy a "Charm Expansion" to assign your unlocked Charms to creatures nearly unlimitedly and to get a 25%% discount whenever you are removing a Charm.') or
        tr('Buy Premium Time to assign more Charms to creatures.')))
end

function Cyclopedia.openCharmStore()
    local player = g_game.getLocalPlayer()
    if player and player:isPremium() then
        modules.game_store.openOfferLink(StoreOfferLink.CharmExpansion)
    else
        modules.game_store.openCategoryLink(StoreCategoryLink.PremiumTime)
    end
end

local function loadModernCharms(charmsData, formattedData)
    local player = g_game.getLocalPlayer()
    -- CharmsBase and CharmsBase1410 are TibiaCurrentBalanceView ("points / maximum"): they refresh by themselves
    controllerCyclopedia.ui.CharmsBase:refreshBalance()
    controllerCyclopedia.ui.CharmsBase1410:refreshBalance()

    modern.slots = charmsData.availableCharmSlots or 0
    local panel = UI.anotherPanel
    updateCharmStore(panel, player)
    local canReset = charmsData.resetAllCharmsCost <= player:getTotalMoney()
    showPrice(panel.ResetPrice, charmsData.resetAllCharmsCost, canReset)
    local unlocked = 0
    for _, data in ipairs(formattedData) do
        if (data.tier or 0) > 0 then
            unlocked = unlocked + 1
        end
    end
    local resetReason
    if unlocked == 0 then
        resetReason = tr("You haven't unlocked any Charms yet.")
    elseif not canReset then
        resetReason = tr("You don't have enough gold to reset all Charms.")
    end
    panel.resetAllButton:setDisabledReason(resetReason)

    table.sort(formattedData, function(a, b)
        local tierA, tierB = a.tier or 0, b.tier or 0
        if tierA ~= tierB then
            return tierA > tierB
        end
        return charms[a.id].name:lower() < charms[b.id].name:lower()
    end)

    local list = UI.mainPanelCharmsType.panelCharmList.CharmList
    list:destroyChildren()
    for _, data in ipairs(formattedData) do
        local success, err = pcall(createModernCard, data)
        if not success then
            g_logger.error(string.format("Error creating charm %s: %s", tostring(data.id), err))
        end
    end

    local wanted = Cyclopedia.Charms.redirect or modern.selected
    Cyclopedia.Charms.redirect = nil
    if wanted and charms[wanted] then
        local button = charms[wanted].category == charmCategory_t.CHARM_MINOR and "MinorCharms" or "MajorCharms"
        local widget = UI.mainPanelCharmsType.typeCharmPanel[button]
        if TypeCharmRadioGroup:getSelectedWidget() ~= widget then
            -- selecting the type redraws the list through onTypeCharmRadioGroup
            modern.selected = wanted
            TypeCharmRadioGroup:selectWidget(widget)
        end
    end
    showCharmCategory(wanted)
end

-- called by the Bestiary with every overview: true when it was the answer asked by loadCharms
function Cyclopedia.Charms.onBestiaryProgress(creatures)
    if not Cyclopedia.Charms.waitingProgress then
        return false
    end
    Cyclopedia.Charms.waitingProgress = false
    for _, creature in ipairs(creatures or {}) do
        Cyclopedia.Charms.progress[creature.id] = creature.currentLevel
    end
    -- the list of the selected charm is rebuilt with the stages
    local selected = modern.selected and charms[modern.selected]
    if UI and not UI:isDestroyed() and UI.mainPanelCharmsType and selected and
        selected.category == charmCategory_t.CHARM_MAJOR then
        local card = UI.mainPanelCharmsType.panelCharmList.CharmList:getChildById(tostring(modern.selected))
        if card and card:isVisible() then
            selectModernCharm(card)
        end
    end
    return true
end

function Cyclopedia.filterCharmCreatures(text)
    if not UI or UI:isDestroyed() then
        return
    end
    text = text:lower()
    for _, entry in ipairs(UI.InformationBase.CreaturesBase.CreatureList:getChildren()) do
        entry:setVisible(entry:getText():lower():find(text, 1, true) ~= nil)
    end
end

local function confirmCharmAction(title, message, action)
    local window
    local function close()
        if window then
            window:destroy()
            window = nil
        end
    end
    local function yes()
        close()
        action()
    end
    window = displayGeneralBox(title, message, {
        { text = tr("Yes"), callback = yes },
        { text = tr("No"), callback = close },
        anchor = AnchorHorizontalCenter
    }, yes, close)
end

function Cyclopedia.upgradeCharm()
    local data = UI.InformationBase.data
    local entry = data and charms[data.id]
    local cost = entry and entry.points[(data.tier or 0) + 1]
    if not cost then
        return
    end
    local locked = (data.tier or 0) == 0
    confirmCharmAction(tr(locked and "Confirm Unlocking of Charm" or "Confirm Upgrading of Charm"),
        tr(locked and "Do you want to unlock the Charm %s? This will cost you %s %s?" or
            "Do you want to upgrade the Charm %s? This will cost you %s %s?", entry.name, comma_value(cost),
            tr(entry.category == charmCategory_t.CHARM_MAJOR and "Charm Points" or "Minor Charm Echoes")), function()
            Cyclopedia.Charms.redirect = data.id
            g_game.BuyCharmRune(0, data.id, 0)
        end)
end

-- also used by the details of the Bestiary
function Cyclopedia.askAssignCharm(charmId, raceId, onConfirm)
    confirmCharmAction(tr("Confirm Selected Charm"),
        tr("Do you want to use the Charm %s for this creature?", charms[charmId].name), function()
            if onConfirm then
                onConfirm()
            end
            g_game.BuyCharmRune(1, charmId, raceId)
        end)
end

function Cyclopedia.askClearCharm(charmId, cost)
    confirmCharmAction(tr("Confirm Charm Removal"),
        tr("Do you want to remove the Charm %s from this creature? This will cost you %s gold pieces.",
            charms[charmId].name, comma_value(cost)), function()
            g_game.BuyCharmRune(2, charmId, 0)
        end)
end

function Cyclopedia.assignCharm()
    local data = UI.InformationBase.data
    local raceId = modern.creature
    if not data or not raceId then
        return
    end
    Cyclopedia.askAssignCharm(data.id, raceId, function()
        Cyclopedia.Charms.redirect = data.id
    end)
end

function showCharms()
    UI = g_ui.loadUI("charms1410", contentContainer)
    UI:show()
    Cyclopedia.Charms.waitingProgress = false
    g_game.requestBestiary()
    controllerCyclopedia.ui.CharmsBase:setVisible(true)
    controllerCyclopedia.ui.GoldBase:setVisible(true)
    controllerCyclopedia.ui.BestiaryTrackerButton:setVisible(false)
    controllerCyclopedia.ui.CharmsBase1410:setVisible(true)
    modern.selected = nil
    UI.InformationBase.UpgradeButton:setDisabledReason(tr("You must select a Charm first."))
    local types = UI.mainPanelCharmsType.typeCharmPanel
    TypeCharmRadioGroup = UIRadioGroup.create()
    TypeCharmRadioGroup:addWidget(types.MajorCharms)
    TypeCharmRadioGroup:addWidget(types.MinorCharms)
    TypeCharmRadioGroup:selectWidget(types.MajorCharms)
    connect(TypeCharmRadioGroup, {
        onSelectionChange = onTypeCharmRadioGroup
    })
end

-- the Bestiary refreshes this tab when a stage changes
function Cyclopedia.Charms.isOpen()
    return UI ~= nil and not UI:isDestroyed() and (UI.mainPanelCharmsType ~= nil or UI.CharmList ~= nil)
end

function onTerminateCharm()
    if TypeCharmRadioGroup then
        disconnect(TypeCharmRadioGroup, {
            onSelectionChange = onTypeCharmRadioGroup
        })
        TypeCharmRadioGroup:destroy()
        TypeCharmRadioGroup = nil
    end
end

function onTypeCharmRadioGroup(radioGroup, selectedWidget)
    showCharmCategory(modern.selected)
end

-- charms assigned to a creature, keyed by the slot of the Bestiary detail screen
function Cyclopedia.getAssignedCharms(raceId)
    local assigned = {}
    local data = Cyclopedia.Charms.Data
    for _, charm in pairs(data and data.charms or {}) do
        local info = charms[charm.id]
        if info and charm.asignedStatus and charm.raceId == raceId then
            local slot = info.category == charmCategory_t.CHARM_MINOR and "CharmMinor" or "CharmMajor"
            local tier = charm.tier or 0
            local description = charm.description
            if not description or description == "" then
                description = charmDescription(charm.id, tier)
            end
            assigned[slot] = { id = charm.id, tier = tier, name = info.name, cost = charm.removeRuneCost or 0,
                tooltip = info.name .. ": " .. description }
        end
    end
    return assigned
end

-- unlocked charms without a creature, for a slot of the Bestiary detail screen
function Cyclopedia.getFreeCharms(slot)
    local category = slot == "CharmMinor" and charmCategory_t.CHARM_MINOR or charmCategory_t.CHARM_MAJOR
    local free = {}
    local data = Cyclopedia.Charms.Data
    for _, charm in pairs(data and data.charms or {}) do
        local info = charms[charm.id]
        if info and info.category == category and (charm.tier or 0) > 0 and (charm.raceId or 0) == 0 then
            table.insert(free, { id = charm.id, name = info.name })
        end
    end
    table.sort(free, function(a, b) return a.id < b.id end)
    return free
end

-- 0xD8 of 15.40 (client.exe) ends with u16 n {u16 raceId, bool, bool, [u8]}. The Lua keeps a plain list of
-- race ids; an entry handed over as a table ({raceId = ...} or {raceId, ...}) is reduced to its race id.
function Cyclopedia.getFinishedRaceIds(charmsData)
    local list = {}
    for _, entry in ipairs(type(charmsData) == "table" and charmsData.finishedMonsters or {}) do
        local raceId = entry
        if type(entry) == "table" then
            raceId = entry.raceId or entry[1]
        end
        raceId = tonumber(raceId)
        if raceId and raceId > 0 then
            table.insert(list, raceId)
        end
    end
    return list
end

function Cyclopedia.loadCharms(charmsData)
    -- kept even when the Charms tab is closed: the Bestiary shows the assigned charms
    Cyclopedia.Charms.Data = charmsData
    Cyclopedia.refreshBestiaryCharms()
    if not UI or UI:isDestroyed() then
        return
    end
    if not UI.mainPanelCharmsType then
        return
    end

    UI.CharmsPoints = charmsData.points
    UI.resetAllCharmsCost = charmsData.resetAllCharmsCost

    local finishedRaceIds = Cyclopedia.getFinishedRaceIds(charmsData)
    local raceIdNamePairs = {}
    for _, raceId in ipairs(finishedRaceIds) do
        local raceData = g_things.getRaceData(raceId)
        local raceName = raceData.name ~= "" and raceData.name or string.format("unnamed_%d", raceId)
        table.insert(raceIdNamePairs, {
            raceId = raceId,
            name = raceName
        })
    end
    table.sort(raceIdNamePairs, function(a, b)
        return a.name:lower() < b.name:lower()
    end)
    Cyclopedia.Charms.Monsters = {}
    for _, pair in ipairs(raceIdNamePairs) do
        table.insert(Cyclopedia.Charms.Monsters, pair.raceId)
    end

    local formattedData = {}
    for _, charmData in pairs(charmsData.charms) do
        local charm = charmData.id and charms[charmData.id]
        if charm then
            charmData.name = charmData.name ~= "" and charmData.name or charm.name
            charmData.description = charmData.description ~= "" and charmData.description or
                                        charmDescription(charmData.id, charmData.tier or 0)
            charmData.internalId = charmData.id
            charmData.typePriority = charm.type
            charmData.category = charm.category
            table.insert(formattedData, charmData)
        end
    end

    loadModernCharms(charmsData, formattedData)
    -- the charm list does not say which creatures are completed: the bestiary search does
    if #finishedRaceIds > 0 then
        Cyclopedia.Charms.waitingProgress = true
        g_game.requestBestiaryOverview("", true, finishedRaceIds)
    end
end

function Cyclopedia.clearCharm()
    local data = UI.InformationBase.data
    if data and charms[data.id] then
        Cyclopedia.askClearCharm(data.id, data.removeRuneCost or 0)
    end
end

-- 0xE4 of 15.40 (client.exe): action 3 carries neither charm nor race, only the action byte goes out
function Cyclopedia.sendResetAllCharms()
    g_game.BuyCharmRune(3, 0, 0)
end

function Cyclopedia.resetAllCharms()
    if not UI or not UI.resetAllCharmsCost then
        return
    end

    local title = tr("Confirm Reset of Charms")
    local text = tr("Do you want to reset all Charms? This will cost you %s gold?",
        comma_value(UI.resetAllCharmsCost))

    local yesCallback = function()
        Cyclopedia.sendResetAllCharms()
        if UI.displayGeneralBox then
            UI.displayGeneralBox:destroy()
            UI.displayGeneralBox = nil
        end
    end

    local noCallback = function()
        if UI.displayGeneralBox then
            UI.displayGeneralBox:destroy()
            UI.displayGeneralBox = nil
        end
    end

    if UI.displayGeneralBox then
        UI.displayGeneralBox:destroy()
    end

    UI.displayGeneralBox = displayGeneralBox(title, text, {
        {
            text = 'Yes',
            callback = yesCallback
        },
        {
            text = 'No',
            callback = noCallback
        }
    }, yesCallback, noCallback)
end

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
        return string.format(tierDescriptions[id], value)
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

local COLOR_TEXT = "#c0c0c0"
local COLOR_MISSING = "#d33c3c"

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

local function showPrice(box, amount, icon, affordable)
    local isGold = icon == "/game_cyclopedia/images/icon_gold"
    local size = isGold and 9 or 12
    box.Icon:setImageSource(icon)
    box.Icon:setSize({ width = size, height = size })
    box.Value:setText(comma_value(amount))
    box.Value:setColor(affordable and COLOR_TEXT or COLOR_MISSING)
    -- keeps "value + icon" centred
    box.Value:setMarginRight(size + 1)
end

local function setSearchEnabled(info, enabled)
    info.SearchEdit:setEnabled(enabled)
    info.SearchClear:setEnabled(enabled)
    info.SearchClear.Icon:setVisible(enabled)
end

local function selectCreatureEntry(info, entry)
    for _, child in ipairs(info.CreaturesBase.CreatureList:getChildren()) do
        child:setBackgroundColor(child == entry and "#585858" or child.zebra)
    end
    modern.creature = entry.raceId
    showCreature(info.CreatureBox, entry.raceId)
    info.SelectButton:setEnabled(true)
end

local function fillCreatureList(info, raceIds, enabled)
    local list = info.CreaturesBase.CreatureList
    list:destroyChildren()
    for index, raceId in ipairs(raceIds) do
        local entry = g_ui.createWidget("CharmCreatureEntry", list)
        entry:setText(raceName(raceId))
        entry.raceId = raceId
        entry.zebra = index % 2 == 1 and "#484848" or "#404040"
        entry:setBackgroundColor(entry.zebra)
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

-- creatures the server accepts for this charm (Canary: IOBestiary::sendBuyCharmRune): one charm of
-- each type per creature, and a major charm only on a completed bestiary entry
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
    local list = {}
    for _, raceId in ipairs(Cyclopedia.Charms.Monsters or {}) do
        local stage = Cyclopedia.Charms.progress[raceId]
        if not taken[raceId] and (not major or stage == nil or stage >= 4) then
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
    local pointsIcon = major and "/game_cyclopedia/images/charms/charm-points" or
                           "/game_cyclopedia/images/minor-charm-echoes"
    local balance = player:getResourceBalance(major and ResourceTypes.CHARM or ResourceTypes.MINOR_CHARM)
    if not cost then
        info.UpgradeButton:setText("Fully Unlocked")
    elseif tier == 0 then
        info.UpgradeButton:setText("Unlock")
    else
        info.UpgradeButton:setText(string.format("Upgrade to %s%%", entry.chance[tier + 1]))
    end
    info.UpgradeButton:setEnabled(cost ~= nil and cost <= balance)
    showPrice(info.PointsPrice, cost or 0, pointsIcon, not cost or cost <= balance)

    -- removal
    local removeCost = assigned and data.removeRuneCost or 0
    local canRemove = removeCost <= player:getTotalMoney()
    info.ClearButton:setEnabled(assigned and canRemove)
    showPrice(info.GoldPrice, removeCost, "/game_cyclopedia/images/icon_gold", canRemove)

    -- creature
    -- 255 means no limit (Charm Expansion)
    local canAssign = tier > 0 and not assigned and modern.slots > 0
    info.SearchEdit:setText("")
    setSearchEnabled(info, canAssign)
    info.SelectButton:setEnabled(false)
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

local function loadModernCharms(charmsData, formattedData)
    local player = g_game.getLocalPlayer()
    local formatBalance = function(resourceType, maxResourceType)
        return string.format("%d / %d", player:getResourceBalance(resourceType),
            player:getResourceBalance(maxResourceType))
    end
    controllerCyclopedia.ui.CharmsBase.Value:setText(formatBalance(ResourceTypes.CHARM, ResourceTypes.MAX_CHARM))
    controllerCyclopedia.ui.CharmsBase1410.Value:setText(formatBalance(ResourceTypes.MINOR_CHARM,
        ResourceTypes.MAX_MINOR_CHARM))

    modern.slots = charmsData.availableCharmSlots or 0
    local panel = UI.anotherPanel
    panel.AssignLabel:setText(string.format("You can assign\n%d more Charms", modern.slots))
    local canReset = charmsData.resetAllCharmsCost <= player:getTotalMoney()
    showPrice(panel.ResetPrice, charmsData.resetAllCharmsCost, "/game_cyclopedia/images/icon_gold", canReset)
    panel.resetAllButton:setEnabled(canReset)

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
    confirmCharmAction(tr("Confirm Unlocking of Charm"),
        string.format("Do you want to %s the Charm %s? This will cost you %s %s.", locked and "unlock" or "upgrade",
            entry.name, comma_value(cost),
            entry.category == charmCategory_t.CHARM_MAJOR and "Charm Points" or "Minor Charm Echoes"), function()
            Cyclopedia.Charms.redirect = data.id
            g_game.BuyCharmRune(0, data.id, 0)
        end)
end

function Cyclopedia.assignCharm()
    local data = UI.InformationBase.data
    local raceId = modern.creature
    if not data or not raceId then
        return
    end
    confirmCharmAction(tr("Confirm Selected Charm"),
        string.format("Do you want to use the Charm %s for this creature?", charms[data.id].name), function()
            Cyclopedia.Charms.redirect = data.id
            g_game.BuyCharmRune(1, data.id, raceId)
        end)
end

local isModernUI = false
function showCharms()
    isModernUI = g_game.getClientVersion() >= 1410
    UI = g_ui.loadUI(isModernUI and "charms1410" or "charms", contentContainer)
    UI:show()
    Cyclopedia.Charms.waitingProgress = false
    g_game.requestBestiary()
    controllerCyclopedia.ui.CharmsBase:setVisible(true)
    controllerCyclopedia.ui.GoldBase:setVisible(true)
    controllerCyclopedia.ui.BestiaryTrackerButton:setVisible(false)
    if isModernUI then
        controllerCyclopedia.ui.CharmsBase1410:setVisible(true)
        modern.selected = nil
        local types = UI.mainPanelCharmsType.typeCharmPanel
        TypeCharmRadioGroup = UIRadioGroup.create()
        TypeCharmRadioGroup:addWidget(types.MajorCharms)
        TypeCharmRadioGroup:addWidget(types.MinorCharms)
        TypeCharmRadioGroup:selectWidget(types.MajorCharms)
        connect(TypeCharmRadioGroup, {
            onSelectionChange = onTypeCharmRadioGroup
        })
    end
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

function Cyclopedia.CreateCharmItem(data)
    local widget = g_ui.createWidget("CharmItem", UI.CharmList)
    local value = widget.PriceBase.Value

    widget:setId(data.id)
    widget.charmBase.image:setImageSource("/game_cyclopedia/images/charms/monster-bonus-effects")
    widget.charmBase.image:setImageClip((data.id * 32) .. ' 0 32 32')
    widget:setText(data.name)
    widget.data = data

    if data.asignedStatus then
        if data.raceId then
            local raceData = g_things.getRaceData(data.raceId)
            widget.InfoBase.Sprite:setOutfit(raceData.outfit)
            widget.InfoBase.Sprite:getCreature():setStaticWalking(1000)
        else
            g_logger.error("Cyclopedia.CreateCharmItem - no race id provided")
        end
    end

    local isUnlocked = data.tier > 0 or data.unlocked
    widget.PriceBase.Charm:setVisible(not isUnlocked)
    widget.PriceBase.Gold:setVisible(isUnlocked)
    widget.charmBase.lockedMask:setVisible(not isUnlocked)
    widget.icon = isUnlocked and 1 or 0

    if isUnlocked then
        widget.PriceBase.Value:setText(data.asignedStatus and comma_value(data.removeRuneCost) or 0)
    else
        widget.PriceBase.Value:setText(comma_value(data.unlockPrice))
    end

    local player = g_game.getLocalPlayer()
    if widget.icon == 1 and player:getTotalMoney() then
        local canAfford = data.removeRuneCost <= player:getTotalMoney()
        value:setColor(canAfford and "#C0C0C0" or "#D33C3C")
    elseif widget.icon == 0 then
        local canAfford = data.unlockPrice <= UI.CharmsPoints
        value:setColor(canAfford and "#C0C0C0" or "#D33C3C")
    end

    widget.category = charms[data.id].category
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
            assigned[slot] = { id = charm.id, tier = tier, name = info.name, tooltip = info.name .. ": " .. description }
        end
    end
    return assigned
end

function Cyclopedia.loadCharms(charmsData)
    -- kept even when the Charms tab is closed: the Bestiary shows the assigned charms
    Cyclopedia.Charms.Data = charmsData
    if not UI or UI:isDestroyed() then
        return
    end
    if isModernUI and not UI.mainPanelCharmsType then
        return
    end
    if not isModernUI and not UI.CharmList then
        return
    end

    UI.CharmsPoints = charmsData.points
    UI.resetAllCharmsCost = charmsData.resetAllCharmsCost

    local raceIdNamePairs = {}
    for _, raceId in ipairs(charmsData.finishedMonsters) do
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

    if isModernUI then
        loadModernCharms(charmsData, formattedData)
        -- the charm list does not say which creatures are completed: the bestiary search does
        if #charmsData.finishedMonsters > 0 then
            Cyclopedia.Charms.waitingProgress = true
            g_game.requestBestiaryOverview("", true, charmsData.finishedMonsters)
        end
        return
    end

    controllerCyclopedia.ui.CharmsBase.Value:setText(Cyclopedia.formatGold(charmsData.points))
    table.sort(formattedData, function(a, b)
        if a.unlocked ~= b.unlocked then
            return a.unlocked and not b.unlocked
        end
        return a.name:lower() < b.name:lower()
    end)

    UI.CharmList:destroyChildren()
    for _, value in ipairs(formattedData) do
        local success, err = pcall(Cyclopedia.CreateCharmItem, value)
        if not success then
            g_logger.error(string.format("Error creating charm item for charm ID %s: %s", tostring(value.id), err))
        end
    end

    local firstCharm = Cyclopedia.Charms.redirect and UI.CharmList:getChildById(Cyclopedia.Charms.redirect) or
                           UI.CharmList:getChildByIndex(1)
    if firstCharm then
        Cyclopedia.selectCharm(firstCharm, firstCharm:isChecked())
        Cyclopedia.Charms.redirect = nil
    end
end

local function formatCreatureName(text)
    local capitalizedText = text:capitalizeWords()
    return #capitalizedText > 19 and capitalizedText:sub(1, 16) .. "..." or capitalizedText
end

local function updateUIColors(widget)
    local player = g_game.getLocalPlayer()
    local priceValue = UI.InformationBase.PriceBase.Value
    local button = UI.InformationBase.UnlockButton
    if widget.icon == 1 and player:getTotalMoney() then
        local canAfford = widget.data.removeRuneCost <= player:getTotalMoney()
        priceValue:setColor(canAfford and "#C0C0C0" or "#D33C3C")
        button:setEnabled(canAfford)
        priceValue:setText((widget.data.unlocked and not widget.data.asignedStatus) and 0 or
                               comma_value(widget.data.removeRuneCost))
    elseif widget.icon == 0 then
        local canAfford = widget.data.unlockPrice <= UI.CharmsPoints
        priceValue:setColor(canAfford and "#C0C0C0" or "#D33C3C")
        button:setEnabled(canAfford)
        priceValue:setText(widget.data.unlockPrice)
    end
end

local function setCreatureControlsEnabled(enabled)
    local base = UI.InformationBase
    base.SearchEdit:setEnabled(enabled)
    if base.SearchLabel then
        base.SearchLabel:setEnabled(enabled)
    end
    base.CreaturesLabel:setEnabled(enabled)
end

local function setupCreatureList(widget)
    if not (widget.data.unlocked and not widget.data.asignedStatus) then
        return
    end
    local base = UI.InformationBase
    base.UnlockButton:setText("Select")

    local color = "#484848"
    for index, raceId in ipairs(Cyclopedia.Charms.Monsters) do
        local creatureWidget = g_ui.createWidget("CharmCreatureName", base.CreaturesBase.CreatureList)
        creatureWidget:setId(index)
        creatureWidget:setText(formatCreatureName(g_things.getRaceData(raceId).name))
        creatureWidget.raceId = raceId
        creatureWidget:setBackgroundColor(color)
        creatureWidget.color = color
        color = color == "#484848" and "#414141" or "#484848"
    end

    base.UnlockButton:setEnabled(false)
    setCreatureControlsEnabled(true)
end

function Cyclopedia.selectCharm(widget, isChecked)
    local base = UI.InformationBase
    base.CreaturesBase.CreatureList:destroyChildren()

    local parent = widget:getParent()
    base.data = widget.data
    for i = 1, parent:getChildCount() do
        local internalWidget = parent:getChildByIndex(i)
        if internalWidget:isChecked() and widget:getId() ~= internalWidget:getId() then
            internalWidget:setChecked(false)
        end
    end
    if not isChecked then
        widget:setChecked(true)
    end

    base.TextBase:setText(widget.data.description)
    base.ItemBase.image:setImageSource(widget.charmBase.image:getImageSource())
    base.ItemBase.image:setImageClip(widget.charmBase.image:getImageClip())

    if widget.data.asignedStatus then
        local sprite = base.InfoBase.sprite
        sprite:setVisible(true)
        sprite:setOutfit(g_things.getRaceData(widget.data.raceId).outfit)
        sprite:getCreature():setStaticWalking(1000)
        sprite:setOpacity(1)
    else
        base.InfoBase.sprite:setVisible(false)
    end

    base.PriceBase.Gold:setVisible(widget.icon == 1)
    base.PriceBase.Charm:setVisible(widget.icon == 0)

    updateUIColors(widget)
    setupCreatureList(widget)

    if widget.data.asignedStatus then
        base.UnlockButton:setText("Remove")
        local creatureWidget = g_ui.createWidget("CharmCreatureName", base.CreaturesBase.CreatureList)
        creatureWidget:setText(formatCreatureName(g_things.getRaceData(widget.data.raceId).name))
        creatureWidget:setEnabled(false)
        creatureWidget:setColor("#707070")
        setCreatureControlsEnabled(false)
    end

    if not widget.data.unlocked then
        base.UnlockButton:setText("Unlock")
        setCreatureControlsEnabled(false)
    end
end

function Cyclopedia.selectCreatureCharm(widget, isChecked)
    local base = UI.InformationBase
    local parent = widget:getParent()

    for i = 1, parent:getChildCount() do
        local internalWidget = parent:getChildByIndex(i)
        if internalWidget:isChecked() and widget:getId() ~= internalWidget:getId() then
            internalWidget:setChecked(false)
            internalWidget:setBackgroundColor(internalWidget.color)
        end
    end
    if not isChecked then
        widget:setChecked(true)
    end

    base.InfoBase.sprite:setVisible(true)
    base.InfoBase.sprite:setOutfit(g_things.getRaceData(widget.raceId).outfit)
    base.InfoBase.sprite:getCreature():setStaticWalking(1000)
    base.InfoBase.sprite:setOpacity(0.5)
    base.UnlockButton:setEnabled(true)

    Cyclopedia.Charms.SelectedCreature = widget.raceId
end

function Cyclopedia.searchCharmMonster(text)
    local list = UI.InformationBase.CreaturesBase.CreatureList
    list:destroyChildren()

    local function format(string)
        local capitalizedText = string:capitalizeWords()

        if #capitalizedText > 19 then
            return capitalizedText:sub(1, 16) .. "..."
        else
            return capitalizedText
        end
    end

    local function getColor(currentColor)
        return currentColor == "#484848" and "#414141" or "#484848"
    end

    local searchedMonsters = {}

    if text ~= "" then
        for _, raceId in ipairs(Cyclopedia.Charms.Monsters) do
            local name = g_things.getRaceData(raceId).name
            if string.find(name:lower(), text:lower()) then
                table.insert(searchedMonsters, raceId)
            end
        end
    else
        searchedMonsters = Cyclopedia.Charms.Monsters
    end

    local color = "#484848"

    for _, raceId in ipairs(searchedMonsters) do
        local internalWidget = g_ui.createWidget("CharmCreatureName", list)
        internalWidget:setId(raceId)
        internalWidget:setText(format(g_things.getRaceData(raceId).name))
        internalWidget.raceId = raceId
        internalWidget:setBackgroundColor(color)
        internalWidget.color = color
        color = getColor(color)
    end
end

function Cyclopedia.actionCharmButton(widget)
    local confirmWindow
    local type = widget:getText()
    local data = widget:getParent().data

    if type == "Unlock" then
        local function yesCallback()
            g_game.BuyCharmRune(data.id)
            if confirmWindow then
                confirmWindow:destroy()
                confirmWindow = nil
                -- Cyclopedia.Toggle(true, false, 3)
            end

            Cyclopedia.Charms.redirect = data.id
        end

        local function noCallback()
            if confirmWindow then
                confirmWindow:destroy()
                confirmWindow = nil
            end
        end

        if not confirmWindow then
            confirmWindow = displayGeneralBox(tr("Confirm Unlocking of Charm"), tr(
                "Do you want to unlock the Charm %s? This will cost you %d Charm Points?", data.name, data.unlockPrice),
                {
                    {
                        text = tr("Yes"),
                        callback = yesCallback
                    },
                    {
                        text = tr("No"),
                        callback = noCallback
                    },
                    anchor = AnchorHorizontalCenter
                }, yesCallback, noCallback)
        end
    end
    if type == "Select" or type == "Select Creature" then
        local function yesCallback()
            g_game.BuyCharmRune(data.id, 1, Cyclopedia.Charms.SelectedCreature)
            if confirmWindow then
                confirmWindow:destroy()
                confirmWindow = nil
            end
            Cyclopedia.Charms.redirect = data.id
        end

        local function noCallback()
            if confirmWindow then
                confirmWindow:destroy()
                confirmWindow = nil
            end
        end

        if not confirmWindow then
            confirmWindow = displayGeneralBox(tr("Confirm Selected Charm"),
                tr("Do you want to use the Charm %s for this creature?", data.name), {
                    {
                        text = tr("Yes"),
                        callback = yesCallback
                    },
                    {
                        text = tr("No"),
                        callback = noCallback
                    },
                    anchor = AnchorHorizontalCenter
                }, yesCallback, noCallback)
        end
    end

    if type == "Remove" then
        local function yesCallback()
            g_game.BuyCharmRune(data.id, 2)
            if confirmWindow then
                confirmWindow:destroy()
                confirmWindow = nil
            end

            Cyclopedia.Charms.redirect = data.id
        end

        local function noCallback()
            if confirmWindow then
                confirmWindow:destroy()
                confirmWindow = nil
            end
        end

        if not confirmWindow then
            confirmWindow = displayGeneralBox(tr("Confirm Charm Removal"),
                tr("Do you want to remove the Charm %s from this creature? This will cost you %s gold pieces.",
                    data.name, comma_value(data.removeRuneCost)), {
                    {
                        text = tr("Yes"),
                        callback = yesCallback
                    },
                    {
                        text = tr("No"),
                        callback = noCallback
                    },
                    anchor = AnchorHorizontalCenter
                }, yesCallback, noCallback)
        end
    end
end

function Cyclopedia.clearCharm()
    local confirmWindow
    local data = UI.InformationBase.data
    if not data then
        return
    end

    local charm = charms[data.id]
    if not charm then
        return
    end

    local function yesCallback()
        g_game.BuyCharmRune(2, data.id, 0)
        if confirmWindow then
            confirmWindow:destroy()
            confirmWindow = nil
        end
    end

    local function noCallback()
        if confirmWindow then
            confirmWindow:destroy()
            confirmWindow = nil
        end
    end

    if not confirmWindow then
        confirmWindow = displayGeneralBox("Confirm Charm Removal",
            string.format("Do you want to remove the Charm %s from this creature? This will cost you %s gold pieces.",
                charm.name, comma_value(data.removeRuneCost)), {
                {
                    text = "Yes",
                    callback = yesCallback
                },
                {
                    text = "No",
                    callback = noCallback
                },
                anchor = AnchorHorizontalCenter
            }, yesCallback, noCallback)
    end
end

function Cyclopedia.resetAllCharms()
    if not UI or not UI.resetAllCharmsCost then
        return
    end

    local title = "Confirm Reset of Charms"
    local text = string.format("Do you want to reset all Charms? This will cost you %s gold?",
        comma_value(UI.resetAllCharmsCost))

    local yesCallback = function()
        g_game.BuyCharmRune(3, -58, 0)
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

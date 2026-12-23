local UI = nil

local STAGES = {
    CREATURES = 2,
    SEARCH = 4,
    CATEGORY = 1,
    CREATURE = 3
}

local storedRaceIDs = {}
Cyclopedia.storedTrackerData = Cyclopedia.storedTrackerData or {}
Cyclopedia.storedBosstiaryTrackerData = Cyclopedia.storedBosstiaryTrackerData or {}
local animusMasteryPoints = 0

local function copyTrackerEntry(entry)
    return {unpack(entry)}
end

-- official limit of tracked Bestiary creatures: TMonsterDialogController canTrackMoreMonsters is "count < 0x32"
-- (client 15.40, metacall 140178ce0); MonstersDialog.qml keeps the box enabled while checked and shows
-- monsters_maximum_tracked_monster in orange when it is disabled
Cyclopedia.BESTIARY_TRACK_LIMIT = 50

local function updateTrackTooltip(widget)
    widget:setTooltip(tr(widget:isChecked() and 'Uncheck this box to stop the tracking of this creature.' or
        'Check this box to track this creature in the Bestiary Tracker.'))
end

local function setBestiaryTrackCheck(widget, checked)
    local originalCallback = widget.onCheckChange
    widget.onCheckChange = nil
    widget:setChecked(checked)
    widget.onCheckChange = originalCallback
    widget.bestiaryTrackerState = checked
    local canTrackMore = #(Cyclopedia.storedTrackerData or {}) < Cyclopedia.BESTIARY_TRACK_LIMIT
    widget:setEnabled(checked or canTrackMore)
    updateTrackTooltip(widget)
    -- a disabled box shows no tooltip: the reason is in the help icon next to it
    widget:getParent().TrackLimit:setVisible(not checked and not canTrackMore)
end
Cyclopedia.setBestiaryTrackCheck = setBestiaryTrackCheck

local function addStoredRaceId(raceId)
    if not table.find(storedRaceIDs, raceId) then
        table.insert(storedRaceIDs, raceId)
    end
end

local function removeStoredRaceId(raceId)
    for index, storedRaceId in ipairs(storedRaceIDs) do
        if storedRaceId == raceId then
            table.remove(storedRaceIDs, index)
            return
        end
    end
end

function Cyclopedia.setBestiaryTrackerStatus(raceId, checked, trackerEntry, sendToServer)
    raceId = tonumber(raceId)
    if not raceId then
        return
    end

    Cyclopedia.storedTrackerData = Cyclopedia.storedTrackerData or {}

    local trackerData = {}
    for _, entry in ipairs(Cyclopedia.storedTrackerData) do
        if entry[1] ~= raceId then
            table.insert(trackerData, copyTrackerEntry(entry))
        end
    end

    if checked then
        addStoredRaceId(raceId)
        if trackerEntry then
            table.insert(trackerData, copyTrackerEntry(trackerEntry))
        end
    else
        removeStoredRaceId(raceId)
    end

    Cyclopedia.storedTrackerData = trackerData

    if trackerMiniWindow and Cyclopedia.onParseCyclopediaTracker then
        Cyclopedia.onParseCyclopediaTracker(0, trackerData)
    elseif trackerMiniWindow and trackerMiniWindow.contentsPanel and #trackerData == 0 then
        trackerMiniWindow.contentsPanel:destroyChildren()
    end

    if UI and UI.ListBase and UI.ListBase.CreatureInfo and UI.ListBase.CreatureInfo.LeftBase then
        local trackCheck = UI.ListBase.CreatureInfo.LeftBase.TrackCheck
        if trackCheck and tonumber(trackCheck.raceId) == raceId then
            setBestiaryTrackCheck(trackCheck, checked)
        end
    end

    if sendToServer ~= false then
        g_game.sendStatusTrackerBestiary(raceId, checked)
    end
end

function Cyclopedia.onBestiaryTrackCheckChange(widget)
    local raceId = tonumber(widget.raceId)
    if not raceId then
        return
    end

    local checked = widget:isChecked()
    updateTrackTooltip(widget)
    if widget.bestiaryTrackerState == checked then
        return
    end

    widget.bestiaryTrackerState = checked
    Cyclopedia.setBestiaryTrackerStatus(raceId, checked, widget.trackerData, true)
end

-- the server sends the Animus Mastery bonus as (multiplier - 1) * 1000: 20 is 2%
local function animusTooltip(bonus, points)
    return tr("The Animus Mastery for this creature is unlocked.\nIt yields 2%% bonus experience points, " ..
        "plus an additional 0.1%% for every 10 Animus Masteries unlocked, up to a maximum of 4%%.\n" ..
        "You currently benefit from %s%% bonus experience points due to having unlocked %d Animus Masteries.",
        tostring(bonus / 10), points)
end

-- Charm Points of the first Echo Warden defeated, by difficulty, 0 (harmless) to 5 (challenging): the client knows them,
-- the server does not send them (client.exe 14017ab30)
local LEADER_CHARM_POINTS = { [0] = 1, 2, 5, 10, 15, 30 }

-- the difficulty is only known with progress in the Bestiary
local function updateLeaderKilled(widget, leaderKilled, level, difficulty)
    widget:setVisible(leaderKilled == true)
    local points = leaderKilled and (level or 0) > 0 and LEADER_CHARM_POINTS[difficulty]
    if not points then
        widget:removeTooltip()
    elseif points == 1 then
        widget:setTooltip(tr("You received %d Charm Point for defeating an Echo Warden of this creature type for the first time.",
            points))
    else
        widget:setTooltip(tr("You received %d Charm Points for defeating an Echo Warden of this creature type for the first time.",
            points))
    end
end

function Cyclopedia.loadBestiaryOverview(name, creatures, masteryPoints)
    animusMasteryPoints = masteryPoints or animusMasteryPoints
    if Cyclopedia.Charms.onBestiaryProgress and Cyclopedia.Charms.onBestiaryProgress(creatures) then
        -- answer to the progress the Charms tab asked for
        return
    end
    if not UI or UI:isDestroyed() then
        return
    end

    -- a search always comes back without a name, even when nothing was found
    if name == "Result" or name == "" then
        if #creatures == 0 then
            Cyclopedia.pendingBestiaryDetailBackStage = nil
            Cyclopedia.loadBestiarySearchCreatures(creatures)
        elseif #creatures == 1 then
            if Cyclopedia.pendingBestiaryDetailBackStage == STAGES.SEARCH then
                Cyclopedia.loadBestiarySearchCreatures(creatures)
            end

            Cyclopedia.openBestiaryCreatureDetail(creatures[1].id,
                Cyclopedia.pendingBestiaryDetailBackStage or Cyclopedia.Bestiary.Stage)
            Cyclopedia.pendingBestiaryDetailBackStage = nil
        else
            Cyclopedia.loadBestiarySearchCreatures(creatures)
        end
    else
        Cyclopedia.loadBestiaryCreatures(creatures)
    end
end

-- 0xD9: the server tells a bestiary entry changed (first kill or a new stage). The engine reads it
-- and drops it, so it is read here and the open screen asks its data again
local OPCODE_BESTIARY_ENTRY_CHANGED = 217
local changedRaces = {}
local refreshEvent = nil

local function bestiaryOpen()
    return UI and not UI:isDestroyed() and controllerCyclopedia.ui and controllerCyclopedia.ui:isVisible()
end

local function refreshChangedEntries()
    refreshEvent = nil
    local races = changedRaces
    changedRaces = {}
    if not g_game.isOnline() then
        return
    end

    -- the Charms tab: the creatures it offers depend on the stages
    if Cyclopedia.Charms.isOpen and Cyclopedia.Charms.isOpen() and controllerCyclopedia.ui:isVisible() then
        g_game.requestBestiary()
        return
    end
    if not bestiaryOpen() then
        return
    end

    local stage = Cyclopedia.Bestiary.Stage
    if stage == STAGES.CREATURE then
        local shown = Cyclopedia.Bestiary.ShownRaceId
        if shown and races[shown] then
            g_game.requestBestiarySearch(shown)
        end
    elseif stage == STAGES.CREATURES then
        if Cyclopedia.Bestiary.CurrentCategory then
            g_game.requestBestiaryOverview(Cyclopedia.Bestiary.CurrentCategory, false, {})
        end
    elseif stage == STAGES.SEARCH then
        local ids = {}
        for _, page in ipairs(Cyclopedia.Bestiary.Search or {}) do
            for _, creature in ipairs(page) do
                ids[#ids + 1] = creature.id
            end
        end
        -- a search answered with one creature opens it, so only lists are asked again
        if #ids > 1 then
            g_game.requestBestiaryOverview("Result", true, ids)
        end
    else
        -- the "Known" count of the categories
        g_game.requestBestiary()
    end
end

function Cyclopedia.onBestiaryEntryChanged(raceId)
    changedRaces[raceId] = true
    -- a finished entry gives charm points and Canary sends no balance with it
    if Cyclopedia.scheduleBalanceRefresh then
        Cyclopedia.scheduleBalanceRefresh()
    end
    -- several kills of a party come together: one request
    if not refreshEvent then
        refreshEvent = scheduleEvent(refreshChangedEntries, 300)
    end
end

function Cyclopedia.registerBestiaryPackets()
    ProtocolGame.unregisterOpcode(OPCODE_BESTIARY_ENTRY_CHANGED)
    ProtocolGame.registerOpcode(OPCODE_BESTIARY_ENTRY_CHANGED, function(protocol, msg)
        Cyclopedia.onBestiaryEntryChanged(msg:getU16())
        return true
    end)
end

function Cyclopedia.unregisterBestiaryPackets()
    ProtocolGame.unregisterOpcode(OPCODE_BESTIARY_ENTRY_CHANGED)
    removeEvent(refreshEvent)
    refreshEvent = nil
    changedRaces = {}
end

function showBestiary()
    UI = g_ui.loadUI("bestiary", contentContainer)
    UI:show()

    UI.ListBase.CategoryList:setVisible(true)
    UI.ListBase.CreatureList:setVisible(false)
    UI.ListBase.CreatureInfo:setVisible(false)

    Cyclopedia.Bestiary.Stage = STAGES.CATEGORY
    controllerCyclopedia.ui.CharmsBase:setVisible(true)
    controllerCyclopedia.ui.GoldBase:setVisible(true)
    controllerCyclopedia.ui.BestiaryTrackerButton:setVisible(true)
    controllerCyclopedia.ui.CharmsBase1410:setVisible(true)
    Cyclopedia.onResourcesBalanceChange()
    
    Cyclopedia.initializeTrackerData()
    Cyclopedia.ensureStoredRaceIDsPopulated()

    -- Bind Enter key to search when SearchEdit is focused
    g_keyboard.bindKeyDown('Enter', function()
        if UI and UI:isVisible() and UI.SearchEdit:getText() ~= "" then
            Cyclopedia.BestiarySearch()
        end
    end, UI.SearchEdit)

    Cyclopedia.Bestiary.Page = 1
    Cyclopedia.Charms.waitingProgress = false
    g_game.requestBestiary()
end

Cyclopedia.Bestiary = {}
Cyclopedia.Bestiary.Stage = STAGES.CATEGORY
Cyclopedia.Bestiary.DetailBackStage = STAGES.CATEGORY

-- the three segments (TibiaProgressBar) of the kill progress, like the official CreatureUnlockProgress: each one
-- fills between two goals, golden, and every segment turns green once the last goal is reached
function Cyclopedia.SetBestiaryProgress(firstBar, secondBar, thirdBar, killCount, firstGoal, secondGoal, thirdGoal)
    local color = (thirdGoal > 0 and killCount >= thirdGoal) and "green" or "orange"
    local function setSegment(bar, value, goal)
        bar:setFillSource("/images/bars/progressbar-" .. color .. "-" .. (bar:getHeight() > 14 and "large" or "small"))
        bar:setValue(goal > 0 and math.max(0, math.min(value, goal)) or 0, 0, math.max(goal, 1))
    end

    setSegment(firstBar, killCount, firstGoal)
    setSegment(secondBar, killCount - firstGoal, secondGoal - firstGoal)
    setSegment(thirdBar, killCount - secondGoal, thirdGoal - secondGoal)
end

function Cyclopedia.SetBestiaryStars(value)
    UI.ListBase.CreatureInfo.StarFill:setWidth(value * 11)
end

function Cyclopedia.SetBestiaryDiamonds(value)
    UI.ListBase.CreatureInfo.DiamondFill:setWidth(value * 11)
end

-- chance of each group of the loot (monsters_object_rarity_*)
local RARITIES = {
    [0] = { "Common", "Drop Chance: More than 25%%" },
    { "Uncommon", "Drop Chance: Between 5%% and 25%%" },
    { "Semi-Rare", "Drop Chance: Between 1%% and 5%%" },
    { "Rare", "Drop Chance: Between 0.5%% and 1%%" },
    { "Very Rare", "Drop Chance: Less than 0.5%%" }
}

function Cyclopedia.CreateCreatureItems(data)
    UI.ListBase.CreatureInfo.ItemsBase.Itemlist:destroyChildren()
    local itemsPerRow = 15
    local itemSlotSpacing = 36
    for index = 0, 4 do
        if data[index] then
        local widget = g_ui.createWidget("BestiaryItemGroup", UI.ListBase.CreatureInfo.ItemsBase.Itemlist)
        widget:setId(index)
        local rowCount = math.max(1, math.ceil(#data[index] / itemsPerRow))
        local slotCount = rowCount * itemsPerRow
        widget:setHeight(45 + ((rowCount - 1) * itemSlotSpacing))
        widget.Title:breakAnchors()
        widget.Title:addAnchor(AnchorLeft, "parent", AnchorLeft)
        widget.Title:addAnchor(AnchorTop, "parent", AnchorTop)
        widget.Title:setMarginLeft(5)
        widget.Title:setMarginTop(16)

        widget.Title:setText(tr(RARITIES[index][1]) .. ":")
        widget.Title:setPhantom(false)
        widget.Title:setTooltip(tr(RARITIES[index][2]))

        local itemRows = {}
        local itemWidgets = {}
        for rowIndex = 1, rowCount do
            local row = g_ui.createWidget("UIWidget", widget.Items)
            row:setId("row" .. rowIndex)
            row:setHeight(34)
            row:addAnchor(AnchorLeft, "parent", AnchorLeft)
            row:addAnchor(AnchorRight, "parent", AnchorRight)

            if rowIndex == 1 then
                row:addAnchor(AnchorTop, "parent", AnchorTop)
                row:setMarginTop(5)
            else
                row:addAnchor(AnchorTop, "row" .. (rowIndex - 1), AnchorBottom)
                row:setMarginTop(2)
            end

            itemRows[rowIndex] = row
        end

        for i = 1, slotCount do
            local rowIndex = math.ceil(i / itemsPerRow)
            local item = g_ui.createWidget("BestiaryItem", itemRows[rowIndex])
            item:setId(i)
            itemWidgets[i] = item
        end

        for itemIndex, itemData in ipairs(data[index]) do
            local thing = g_things.getThingType(itemData.id, ThingCategoryItem)
            local itemWidget = itemWidgets[itemIndex]
            itemWidget:setItemId(itemData.id)
            itemWidget.id = itemData.id
            itemWidget.classification = thing:getClassification()

            if itemData.id == 0 then
                itemWidget.undefinedItem:setVisible(true)
                itemWidget.undefinedItem:setTooltip(tr(itemData.specialEvent and
                    "You have not yet unlocked information about the special event loot." or
                    "You have not yet unlocked information about the loot."))
            end
            itemWidget.SpecialEvent:setVisible(itemData.specialEvent)

            if itemData.id > 0 then
                if itemData.stackable then
                    itemWidget.Stackable:setText("1+")
                else
                    itemWidget.Stackable:setText("1")
                end
            end

            if itemData.id > 0 then
                local _, _, clip = ItemsDatabase.getClipAndImagePath(itemWidget:getItem())
                itemWidget:setImageSource("/game_cyclopedia/images/bestiary/loot-frames")
                itemWidget:setImageBorder(0)
                itemWidget:setImageClip({ x = clip and clip.x / 32 * 34 or 0, y = 0, width = 34, height = 34 })

                local name = itemData.name
                if not name or name == "" then
                    name = thing:getName()
                    if name == "" then
                        name = thing:getMarketData().name or ""
                    end
                end
                if name ~= "" then
                    local article = name:lower():match("^[aeiou]") and "an " or "a "
                    name = article .. name
                    itemWidget:setTooltip(itemData.specialEvent and tr("%s (special event loot)", name) or name)
                end
            end

            itemWidget.onMouseRelease = onAddLootClick
        end
        end
    end
end

-- loot of the 0xD7 grouped by difficulty; stage 0 brings no loot block (0xD7 of 15.40, client.exe)
function Cyclopedia.groupBestiaryLoot(data)
    local lootData = {}
    for _, value in ipairs(type(data) == "table" and data.loot or {}) do
        local difficulty = value.diffculty or value.difficulty or 0
        local loot = {
            name = value.name,
            id = value.itemId,
            type = value.type,
            difficulty = difficulty,
            specialEvent = (value.specialEvent or 0) ~= 0, -- only drops during an event
            stackable = value.amount == 1
        }

        if not lootData[difficulty] then
            lootData[difficulty] = {}
        end

        table.insert(lootData[difficulty], loot)
    end
    return lootData
end

-- charms of the shown creature --------------------------------------------------------------------------
-- MonstersDialog.qml and client.exe 14043fd10: a click picks the slot; an empty one offers the free charms of its type
-- (a major one only with the entry completed) and a used one offers the removal
local charmView = { raceId = nil, level = 0, slot = nil }
local CHARM_SLOTS = { CharmMajor = "Major Charm Slot", CharmMinor = "Minor Charm Slot" }

local function updateCharmButton()
    local info = UI.ListBase.CreatureInfo
    local charm = charmView.slot and Cyclopedia.getAssignedCharms(charmView.raceId)[charmView.slot]
    local option = info.CharmCombo:getCurrentOption()
    local button = info.AssignCharm
    info.ClearPrice:setVisible(charm ~= nil)
    button:setMarginTop(charm and 135 or 148)
    button:setText(tr(charm and "Clear Charm" or "Assign Charm"))
    if charm then
        local player = g_game.getLocalPlayer()
        local affordable = player ~= nil and charm.cost <= player:getTotalMoney()
        info.ClearPrice:setText(comma_value(charm.cost))
        info.ClearPrice:setTooLowBalance(not affordable)
        button:setDisabledReason(not affordable and tr("You do not have enough gold to clear this Charm.") or nil)
        button.onClick = function()
            Cyclopedia.askClearCharm(charm.id, charm.cost)
        end
        return
    end
    button:setDisabledReason(nil)
    button:setEnabled(option ~= nil and option.data ~= nil)
    button.onClick = function()
        local chosen = info.CharmCombo:getCurrentOption()
        if chosen and chosen.data then
            Cyclopedia.askAssignCharm(chosen.data, charmView.raceId)
        end
    end
end

local function fillCharmCombo()
    local combo = UI.ListBase.CreatureInfo.CharmCombo
    combo.onOptionChange = nil
    combo:clearOptions()
    combo:setEnabled(false)
    if charmView.slot and charmView.level >= 3 then
        local charm = Cyclopedia.getAssignedCharms(charmView.raceId)[charmView.slot]
        local major = charmView.slot == "CharmMajor"
        local free = (major and charmView.level < 4) and {} or Cyclopedia.getFreeCharms(charmView.slot)
        if charm then
            combo:addOption(charm.name, charm.id)
        elseif #free > 0 then
            for _, entry in ipairs(free) do
                combo:addOption(entry.name, entry.id)
            end
        elseif major then
            combo:addOption(tr(charmView.level >= 4 and "No Major Charms usable" or "Bestiary Stage 3 needed"))
        else
            combo:addOption(tr("No Minor Charms usable"))
        end
        combo:setEnabled(charm == nil)
    end
    combo.onOptionChange = updateCharmButton
    updateCharmButton()
end

local renderCharmSlots
renderCharmSlots = function()
    local info = UI.ListBase.CreatureInfo
    local assigned = Cyclopedia.getAssignedCharms(charmView.raceId)
    for id, slotName in pairs(CHARM_SLOTS) do
        local charm = assigned[id]
        local slot = info[id]
        slot:setOn(charmView.slot == id)
        slot.Icon:setVisible(charm ~= nil)
        slot.Grade:setVisible(charm ~= nil and charm.tier > 0)
        if charm then
            slot.Icon:setImageClip({ x = charm.id * 32, y = 0, width = 32, height = 32 })
            if charm.tier > 0 then
                slot.Grade:setImageSource("/game_cyclopedia/images/charms/border/backdrop_charmgrade" ..
                    math.min(charm.tier, 3))
            end
        end
        slot:setTooltip(charm and charm.tooltip or tr(slotName))
        slot.onClick = function()
            charmView.slot = charmView.slot ~= id and id or nil
            renderCharmSlots()
        end
        slot.onMouseRelease = function(_, _, button)
            if charm and button == MouseRightButton then
                Cyclopedia.Charms.redirect = charm.id
                SelectWindow("charms", false)
                return true
            end
            return false
        end
    end
    fillCharmCombo()
end

-- a new list of charms arrived (0xD8), such as the answer to an assignment made here
function Cyclopedia.refreshBestiaryCharms()
    if UI and not UI:isDestroyed() and UI.ListBase and UI.ListBase.CreatureInfo and charmView.raceId then
        renderCharmSlots()
    end
end

function Cyclopedia.loadBestiarySelectedCreature(data)
    local occurence = {
        [0] = 1,
        2,
        3,
        4
    }

    local raceData = g_things.getRaceData(data.id)
    local formattedName = raceData.name:capitalizeWords()

    UI.ListBase.CreatureInfo:setText(formattedName)
    -- 0xD7 of 15.40 (client.exe): stars, occurrence and loot only come with a stage != 0
    local known = (data.currentLevel or 0) ~= 0
    Cyclopedia.SetBestiaryDiamonds(known and occurence[data.ocorrence] or 0)
    Cyclopedia.SetBestiaryStars(known and data.difficulty or 0)
    UI.ListBase.CreatureInfo.LeftBase.Sprite:setOutfit(raceData.outfit)
    UI.ListBase.CreatureInfo.LeftBase.Sprite:getCreature():setStaticWalking(1000)

    Cyclopedia.SetBestiaryProgress(UI.ListBase.CreatureInfo.ProgressBorder1, UI.ListBase.CreatureInfo.ProgressBorder2,
        UI.ListBase.CreatureInfo.ProgressBorder3, data.killCounter, data.thirdDifficulty, data.secondUnlock,
        data.lastProgressKillCount)

    UI.ListBase.CreatureInfo.ProgressValue:setText(comma_value(data.killCounter))

    local fullText = ""
    if data.killCounter >= data.lastProgressKillCount then
        fullText = tr(" (fully unlocked)")
    end

    UI.ListBase.CreatureInfo.ProgressBorder1:setTooltip(string.format("%s / %s%s", comma_value(data.killCounter),
        comma_value(data.thirdDifficulty), fullText))
    UI.ListBase.CreatureInfo.ProgressBorder2:setTooltip(string.format("%s / %s%s", comma_value(data.killCounter),
        comma_value(data.secondUnlock), fullText))
    UI.ListBase.CreatureInfo.ProgressBorder3:setTooltip(string.format("%s / %s%s", comma_value(data.killCounter),
        comma_value(data.lastProgressKillCount), fullText))
    UI.ListBase.CreatureInfo.LeftBase.TrackCheck.raceId = data.id
    Cyclopedia.Bestiary.ShownRaceId = data.id
    UI.ListBase.CreatureInfo.LeftBase.TrackCheck.trackerData = {
        data.id,
        data.killCounter,
        data.thirdDifficulty,
        data.secondUnlock,
        data.lastProgressKillCount,
        1
    }

    -- TODO investigate when it can be track-- idk when
    --[[     if data.currentLevel == 1 then
        UI.ListBase.CreatureInfo.LeftBase.TrackCheck:enable()
    else
        UI.ListBase.CreatureInfo.LeftBase.TrackCheck:disable()
    end ]]

    charmView.raceId, charmView.level, charmView.slot = data.id, data.currentLevel or 0, nil
    renderCharmSlots()

    Cyclopedia.ensureStoredRaceIDsPopulated()

    if table.find(storedRaceIDs, data.id) then
        setBestiaryTrackCheck(UI.ListBase.CreatureInfo.LeftBase.TrackCheck, true)
    else
        setBestiaryTrackCheck(UI.ListBase.CreatureInfo.LeftBase.TrackCheck, false)
    end

    if data.currentLevel > 1 then
        UI.ListBase.CreatureInfo.Value1:setText(comma_value(data.maxHealth))
        UI.ListBase.CreatureInfo.Value2:setText(comma_value(data.experience))
        UI.ListBase.CreatureInfo.Value3:setText(data.speed)
        UI.ListBase.CreatureInfo.Value4:setText(data.armor)
        UI.ListBase.CreatureInfo.Value5:setText(string.format("%.2f%%", data.mitigation or 0))
        UI.ListBase.CreatureInfo.BonusValue:setText(data.charmValue)
    else
        UI.ListBase.CreatureInfo.Value1:setText("?")
        UI.ListBase.CreatureInfo.Value2:setText("?")
        UI.ListBase.CreatureInfo.Value3:setText("?")
        UI.ListBase.CreatureInfo.Value4:setText("?")
        UI.ListBase.CreatureInfo.Value5:setText("?")
        UI.ListBase.CreatureInfo.BonusValue:setText("?")
    end

    -- attack type icons: 0 melee, 1 ranged (both followed by the magic orb), 2 does not attack
    local icons = "/images/game/bestiary/icons/monster-icon-"
    local attackIcons = { [0] = "melee", [1] = "ranged", [2] = "noattack" }
    local attack = data.currentLevel > 1 and attackIcons[data.attackMode] or nil
    UI.ListBase.CreatureInfo.SubTextLabel:setVisible(attack ~= nil)
    UI.ListBase.CreatureInfo.SpellIcon:setVisible(attack ~= nil and attack ~= "noattack")
    UI.ListBase.CreatureInfo.AttackUnknown:setVisible((data.currentLevel or 0) <= 1)
    if attack then
        UI.ListBase.CreatureInfo.SubTextLabel:setImageSource(icons .. attack)
    end

    local difficulties = { [0] = "Harmless", "Trivial", "Easy", "Medium", "Hard", "Challenging" }
    local occurrences = { "Common", "Uncommon", "Rare", "Very Rare" }
    local attackTooltips = {
        melee = "Creature attacks in melee range",
        ranged = "Creature attacks from a distance",
        noattack = "Creature does not attack"
    }
    local function setInfoTooltip(text, ...)
        for _, id in ipairs({ ... }) do
            local widget = UI.ListBase.CreatureInfo[id]
            widget:setPhantom(false)
            widget:setTooltip(text)
        end
    end
    setInfoTooltip(tr("Difficulty: %s", known and difficulties[data.difficulty] and tr(difficulties[data.difficulty]) or "?"), "StarBase", "StarFill")
    local occurrence = known and occurrences[occurence[data.ocorrence]]
    setInfoTooltip(tr("Occurrence: %s", occurrence and tr(occurrence) or "?"), "DiamondBase",
        "DiamondFill")
    setInfoTooltip(attackTooltips[attack] and tr(attackTooltips[attack]) or "", "SubTextLabel")
    setInfoTooltip(tr("Creature casts spells or uses skills"), "SpellIcon")
    setInfoTooltip(tr("Attack Range: Unknown"), "AttackUnknown")
    setInfoTooltip(tr("Charm Points (if fully unlocked)"), "BonusIcon", "BonusValue")
    for i, text in ipairs({ "Hit Points", "Experience", "Speed", "Armor", "Mitigation" }) do
        setInfoTooltip(tr(text), "Icon" .. i, "Value" .. i)
    end

    local resists = {"PhysicalProgress", "FireProgress", "EarthProgress", "EnergyProgress", "IceProgress",
                     "HolyProgress", "DeathProgress", "HealingProgress"}

    if not table.empty(data.combat) then
        for i = 1, 8 do
            -- s16 in 15.40 (client.exe): a negative value is "gets healed", not "weak"
            local combat = Cyclopedia.calculateCombatValues(data.combat[i] or 100)
            UI.ListBase.CreatureInfo[resists[i]].Fill:setMarginRight(combat.margin)
            UI.ListBase.CreatureInfo[resists[i]].Fill:setBackgroundColor(combat.color)
            UI.ListBase.CreatureInfo[resists[i]]:setTooltip(tr("Sensitive to %s: %s",
                tr((resists[i]:gsub("Progress", ""):lower())), combat.tooltip))
        end
    else
        for i = 1, 8 do
            UI.ListBase.CreatureInfo[resists[i]].Fill:setMarginRight(65)
            UI.ListBase.CreatureInfo[resists[i]]:removeTooltip()
        end
    end

    Cyclopedia.CreateCreatureItems(Cyclopedia.groupBestiaryLoot(data))
    UI.ListBase.CreatureInfo.LocationField.Textlist.Text:setText(Cyclopedia.formatBestiaryLocations(data))

    -- the bonus tells the mastery is unlocked (a single mastery is a valid count)
    if (data.AnimusMasteryBonus or 0) > 0 then
        UI.ListBase.CreatureInfo.AnimusMastery:setTooltip(animusTooltip(data.AnimusMasteryBonus,
            data.AnimusMasteryPoints or 0))
        UI.ListBase.CreatureInfo.AnimusMastery:setVisible(true)
    else
        UI.ListBase.CreatureInfo.AnimusMastery:removeTooltip()
        UI.ListBase.CreatureInfo.AnimusMastery:setVisible(false)
    end
    updateLeaderKilled(UI.ListBase.CreatureInfo.LeaderKilled, data.leaderKilled, data.currentLevel, data.difficulty)
end

function Cyclopedia.ShowBestiaryCreature()
    Cyclopedia.Bestiary.Stage = STAGES.CREATURE
    Cyclopedia.onStageChange()
end

function Cyclopedia.openBestiaryCreatureDetail(raceId, backStage)
    raceId = tonumber(raceId)
    if not raceId then
        return false
    end

    Cyclopedia.Bestiary.DetailBackStage = backStage or Cyclopedia.Bestiary.Stage or STAGES.CATEGORY
    g_game.requestBestiarySearch(raceId)
    Cyclopedia.ShowBestiaryCreature()
    return true
end

function Cyclopedia.ShowBestiaryCreatures(Category)
    Cyclopedia.Bestiary.CurrentCategory = Category
    UI.ListBase.CreatureList:destroyChildren()
    UI.ListBase.CategoryList:setVisible(false)
    UI.ListBase.CreatureInfo:setVisible(false)
    UI.ListBase.CreatureList:setVisible(true)
    g_game.requestBestiaryOverview(Category, false, {})
end

function Cyclopedia.CreateBestiaryCategoryItem(Data)
    local widget = g_ui.createWidget("BestiaryCategory", UI.ListBase.CategoryList)
    local name = tr(Data.name)
    widget:setText(#name > 15 and name:sub(1, 14) .. "..." or name)
    widget.ClassIcon:setImageSource("/game_cyclopedia/images/bestiary/creatures/" .. Data.name:lower():gsub(" ", "_"))
    widget.Category = Data.name
    widget.TotalValue:setText(tr("Total: %d", Data.amount))
    widget.KnownValue:setText(tr("Known: %d", Data.know))

    function widget.ClassBase:onClick()
        UI.BackPageButton:setEnabled(true)
        Cyclopedia.ShowBestiaryCreatures(self:getParent().Category)
        Cyclopedia.Bestiary.Stage = STAGES.CREATURES
        Cyclopedia.onStageChange()
    end
end

function Cyclopedia.loadBestiarySearchCreatures(data)
    UI.ListBase.CategoryList:setVisible(false)
    UI.ListBase.CreatureInfo:setVisible(false)
    UI.ListBase.CreatureList:setVisible(true)
    UI.BackPageButton:setEnabled(true)

    Cyclopedia.Bestiary.Stage = STAGES.SEARCH
    Cyclopedia.onStageChange()
    Cyclopedia.Bestiary.Search = {}
    Cyclopedia.Bestiary.Page = Cyclopedia.Bestiary.Page or 1

    local maxCategoriesPerPage = 15
    Cyclopedia.Bestiary.TotalSearchPages = math.ceil(#data / maxCategoriesPerPage)

    if Cyclopedia.Bestiary.TotalSearchPages < 1 then
        Cyclopedia.Bestiary.TotalSearchPages = 1
    end

    if Cyclopedia.Bestiary.Page > Cyclopedia.Bestiary.TotalSearchPages then
        Cyclopedia.Bestiary.Page = Cyclopedia.Bestiary.TotalSearchPages
    end

    UI.PageValue:setText(string.format("%d / %d", Cyclopedia.Bestiary.Page, Cyclopedia.Bestiary.TotalSearchPages))

    local page = 1
    Cyclopedia.Bestiary.Search[page] = {}

    for i = 1, #data do
        if (i - 1) % maxCategoriesPerPage == 0 and i > 1 then
            page = page + 1
            Cyclopedia.Bestiary.Search[page] = {}
        end
        local creature = {
            id = data[i].id,
            currentLevel = data[i].currentLevel,
            AnimusMasteryBonus = data[i].creatureAnimusMasteryBonus or 0,
            leaderKilled = data[i].leaderKilled,
            difficulty = data[i].difficulty,
        }

        table.insert(Cyclopedia.Bestiary.Search[page], creature)
    end

    Cyclopedia.Bestiary.Stage = STAGES.SEARCH
    Cyclopedia.loadBestiaryCreature(Cyclopedia.Bestiary.Page, true)
    Cyclopedia.verifyBestiaryButtons()
end

function Cyclopedia.loadBestiaryCreatures(data)
    Cyclopedia.Bestiary.Creatures = {}
    Cyclopedia.Bestiary.Page = Cyclopedia.Bestiary.Page or 1

    local maxCategoriesPerPage = 15
    Cyclopedia.Bestiary.TotalCreaturesPages = math.ceil(#data / maxCategoriesPerPage)

    if Cyclopedia.Bestiary.TotalCreaturesPages < 1 then
        Cyclopedia.Bestiary.TotalCreaturesPages = 1
    end

    if Cyclopedia.Bestiary.Page > Cyclopedia.Bestiary.TotalCreaturesPages then
        Cyclopedia.Bestiary.Page = Cyclopedia.Bestiary.TotalCreaturesPages
    end

    UI.PageValue:setText(string.format("%d / %d", Cyclopedia.Bestiary.Page, Cyclopedia.Bestiary.TotalCreaturesPages))

    local page = 1
    Cyclopedia.Bestiary.Creatures[page] = {}

    for i = 1, #data do
        if (i - 1) % maxCategoriesPerPage == 0 and i > 1 then
            page = page + 1
            Cyclopedia.Bestiary.Creatures[page] = {}
        end

        local creature = {
            id = data[i].id,
            currentLevel = data[i].currentLevel,
            AnimusMasteryBonus = data[i].creatureAnimusMasteryBonus or 0,
            leaderKilled = data[i].leaderKilled,
            difficulty = data[i].difficulty,

        }

        table.insert(Cyclopedia.Bestiary.Creatures[page], creature)
    end

    Cyclopedia.loadBestiaryCreature(Cyclopedia.Bestiary.Page, false)
    Cyclopedia.verifyBestiaryButtons()
end

-- note: this one needs refactor
-- expected result:
-- when a string is entered
-- the list should generate client-side
-- the list of search results that match the search string
-- looks identical to category view
function Cyclopedia.BestiarySearch()
    local text = UI.SearchEdit:getText()
    local raceList = g_things.getRacesByName(text)
    local list = {}
    for _, race in pairs(raceList) do
        list[#list + 1] = race.raceId
    end

    g_game.requestBestiaryOverview("Result", true, list)
    UI.SearchEdit:setText("")
end

function Cyclopedia.BestiarySearchText(text)
    if text ~= "" then
        UI.SearchButton:enable(true)
    else
        UI.SearchButton:disable(false)
    end
end

function Cyclopedia.CreateBestiaryCreaturesItem(data)
    local raceData = g_things.getRaceData(data.id)

    local widget = g_ui.createWidget("BestiaryCreature", UI.ListBase.CreatureList)
    widget:setId(data.id)

    local formattedName = raceData.name:capitalizeWords()

    -- cut by width, as the card only has room for about 119px of title
    widget:setElidedText(formattedName, 119)
    widget.Sprite:setOutfit(raceData.outfit)
    widget.Sprite:getCreature():setStaticWalking(1000)

    if (data.AnimusMasteryBonus or 0) > 0 then
        widget.AnimusMastery:setTooltip(animusTooltip(data.AnimusMasteryBonus, animusMasteryPoints))
        widget.AnimusMastery:setVisible(true)
    else
        widget.AnimusMastery:removeTooltip()
        widget.AnimusMastery:setVisible(false)
    end
    updateLeaderKilled(widget.LeaderKilled, data.leaderKilled, data.currentLevel, data.difficulty)

    if data.currentLevel >= 4 then
        widget.Finalized:setVisible(true)
        widget.Finalized:setTooltip(tr("You have unlocked all information about this creature."))
        widget.KillsLabel:setVisible(false)
        widget.Sprite:getCreature():setShader("")
    else
        widget.Finalized:setVisible(false)
        widget.KillsLabel:setVisible(true)
        if data.currentLevel < 1 then
            widget.KillsLabel:setText("?")
            widget.Sprite:getCreature():setShader("Outfit - cyclopedia-black")
            widget:setText("Unknown")
            widget.AnimusMastery:setVisible(false)
        else
            widget.KillsLabel:setText(string.format("%d / 3", data.currentLevel - 1))
            widget.Sprite:getCreature():setShader("")
        end
    end

    function widget.ClassBase:onClick()
        if data.currentLevel < 1 then
            return
        end

        UI.BackPageButton:setEnabled(true)
        Cyclopedia.openBestiaryCreatureDetail(widget:getId(), Cyclopedia.Bestiary.Stage)
    end
end

function Cyclopedia.loadBestiaryCreature(page, search)
    local state = "Creatures"
    if search then
        state = "Search"
    end

    if not Cyclopedia.Bestiary[state][page] then
        return
    end

    UI.ListBase.CreatureList:destroyChildren()

    for _, data in ipairs(Cyclopedia.Bestiary[state][page]) do
        Cyclopedia.CreateBestiaryCreaturesItem(data)
    end
end

function Cyclopedia.loadBestiaryCategories(raceList)
    -- the server sends every race it knows: one without any monster comes with no name. The list is
    -- shown in alphabetical order, as in the reference
    local data = {}
    for _, race in ipairs(raceList) do
        if race.bestClass and race.bestClass ~= "" and race.count > 0 then
            data[#data + 1] = race
        end
    end
    table.sort(data, function(a, b)
        return a.bestClass:lower() < b.bestClass:lower()
    end)

    Cyclopedia.Bestiary.Categories = {}
    Cyclopedia.Bestiary.Page = 1

    local maxCategoriesPerPage = 15
    Cyclopedia.Bestiary.TotalCategoriesPages = math.ceil(#data / maxCategoriesPerPage)

    -- the races also come when another tab (Charms) asks for the bestiary
    if UI == nil or UI:isDestroyed() or UI.PageValue == nil then
        return
    end

    UI.PageValue:setText(string.format("%d / %d", Cyclopedia.Bestiary.Page, Cyclopedia.Bestiary.TotalCategoriesPages))

    local page = 1
    Cyclopedia.Bestiary.Categories[page] = {}

    for i = 1, #data do
        if (i - 1) % maxCategoriesPerPage == 0 and i > 1 then
            page = page + 1
            Cyclopedia.Bestiary.Categories[page] = {}
        end

        local category = {
            name = data[i].bestClass,
            amount = data[i].count,
            know = data[i].unlockedCount,
            AnimusMasteryBonus = data[i].AnimusMasteryBonus,
        }

        table.insert(Cyclopedia.Bestiary.Categories[page], category)
    end

    Cyclopedia.loadBestiaryCategory(Cyclopedia.Bestiary.Page)
    Cyclopedia.verifyBestiaryButtons()
end

function Cyclopedia.loadBestiaryCategory(page)
    if not Cyclopedia.Bestiary.Categories[page] then
        return
    end

    UI.ListBase.CategoryList:destroyChildren()

    for _, data in ipairs(Cyclopedia.Bestiary.Categories[page]) do
        Cyclopedia.CreateBestiaryCategoryItem(data)
    end
end

function Cyclopedia.onStageChange()
    Cyclopedia.Bestiary.Page = 1

    if Cyclopedia.Bestiary.Stage == STAGES.CATEGORY then
        UI.BackPageButton:setEnabled(false)
        UI.ListBase.CategoryList:setVisible(true)
        UI.ListBase.CreatureList:setVisible(false)
        UI.ListBase.CreatureInfo:setVisible(false)
    end

    if Cyclopedia.Bestiary.Stage == STAGES.CREATURES then
        UI.BackPageButton:setEnabled(true)
        UI.ListBase.CategoryList:setVisible(false)
        UI.ListBase.CreatureList:setVisible(true)
        UI.ListBase.CreatureInfo:setVisible(false)

        function UI.BackPageButton.onClick()
            Cyclopedia.Bestiary.Stage = STAGES.CATEGORY
            Cyclopedia.onStageChange()
        end
    end

    if Cyclopedia.Bestiary.Stage == STAGES.SEARCH then
        UI.BackPageButton:setEnabled(true)
        UI.ListBase.CategoryList:setVisible(false)
        UI.ListBase.CreatureList:setVisible(true)
        UI.ListBase.CreatureInfo:setVisible(false)

        function UI.BackPageButton.onClick()
            Cyclopedia.Bestiary.Stage = STAGES.CATEGORY
            Cyclopedia.onStageChange()
        end
    end

    if Cyclopedia.Bestiary.Stage == STAGES.CREATURE then
        UI.BackPageButton:setEnabled(true)
        UI.ListBase.CategoryList:setVisible(false)
        UI.ListBase.CreatureList:setVisible(false)
        UI.ListBase.CreatureInfo:setVisible(true)

        function UI.BackPageButton.onClick()
            Cyclopedia.Bestiary.Stage = Cyclopedia.Bestiary.DetailBackStage or STAGES.CREATURES
            Cyclopedia.onStageChange()
        end
    end

    Cyclopedia.verifyBestiaryButtons()
end

function Cyclopedia.changeBestiaryPage(prev, next)
    if next then
        Cyclopedia.Bestiary.Page = Cyclopedia.Bestiary.Page + 1
    end

    if prev then
        Cyclopedia.Bestiary.Page = Cyclopedia.Bestiary.Page - 1
    end

    local stage = Cyclopedia.Bestiary.Stage
    if stage == STAGES.CATEGORY then
        Cyclopedia.loadBestiaryCategory(Cyclopedia.Bestiary.Page)
    elseif stage == STAGES.CREATURES then
        Cyclopedia.loadBestiaryCreature(Cyclopedia.Bestiary.Page, false)
    elseif stage == STAGES.SEARCH then
        Cyclopedia.loadBestiaryCreature(Cyclopedia.Bestiary.Page, true)
    end

    Cyclopedia.verifyBestiaryButtons()
end

function Cyclopedia.verifyBestiaryButtons()
    local function updateButtonState(button, condition)
        if condition then
            button:enable()
        else
            button:disable()
        end
    end

    local function updatePageValue(currentPage, totalPages)
        UI.PageValue:setText(string.format("%d / %d", currentPage, totalPages))
    end

    updateButtonState(UI.SearchButton, UI.SearchEdit:getText() ~= "")

    local stage = Cyclopedia.Bestiary.Stage
    local totalSearchPages = Cyclopedia.Bestiary.TotalSearchPages
    local page = Cyclopedia.Bestiary.Page
    if stage == STAGES.SEARCH and totalSearchPages then
        local totalPages = totalSearchPages
        updateButtonState(UI.PrevPageButton, page > 1)
        updateButtonState(UI.NextPageButton, page < totalPages)
        updatePageValue(page, totalPages)
        return
    end

    if stage == STAGES.CREATURE then
        UI.PrevPageButton:disable()
        UI.NextPageButton:disable()
        updatePageValue(1, 1)
        return
    end

    local totalCategoriesPages = Cyclopedia.Bestiary.TotalCategoriesPages
    local totalCreaturesPages = Cyclopedia.Bestiary.TotalCreaturesPages
    if stage == STAGES.CATEGORY and totalCategoriesPages or stage == STAGES.CREATURES and totalCreaturesPages then
        local totalPages = stage == STAGES.CATEGORY and totalCategoriesPages or totalCreaturesPages
        updateButtonState(UI.PrevPageButton, page > 1)
        updateButtonState(UI.NextPageButton, page < totalPages)
        updatePageValue(page, totalPages)
    end
end

--[[
===================================================
=                     Tracker                     =
===================================================
]]

function Cyclopedia.refreshBestiaryTracker()
    local char = g_game.getCharacterName()
    if not char or #char == 0 then
        return
    end

    Cyclopedia.initializeTrackerData()

    if trackerMiniWindow and trackerMiniWindow.contentsPanel then
        Cyclopedia.onParseCyclopediaTracker(0, Cyclopedia.storedTrackerData)
    end
    g_game.requestBestiary()
end

function Cyclopedia.refreshBosstiaryTracker()
    local char = g_game.getCharacterName()
    if not char or #char == 0 then
        return
    end

    Cyclopedia.initializeTrackerData()

    if trackerMiniWindowBosstiary and trackerMiniWindowBosstiary.contentsPanel then
        trackerMiniWindowBosstiary.contentsPanel:destroyChildren()
    end

    -- Bosstiary tracker state comes from BosstiaryInfo, not the bestiary request.
    Cyclopedia.BosstiaryTrackerPending = true
    g_game.requestBosstiaryInfo()
end

function Cyclopedia.openTrackedCreature(trackerType, raceId)
    raceId = tonumber(raceId)
    if not raceId then
        return false
    end

    if trackerType == 1 then
        Cyclopedia.pendingBosstiaryRaceId = raceId
        if not Cyclopedia.openTab or not Cyclopedia.openTab("bosstiary") then
            return false
        end

        if Cyclopedia.focusBosstiaryRace then
            Cyclopedia.focusBosstiaryRace(raceId)
        end
        return true
    end

    if not Cyclopedia.openTab or not Cyclopedia.openTab("bestiary") then
        return false
    end

    Cyclopedia.pendingBestiaryDetailBackStage = STAGES.SEARCH
    g_game.requestBestiaryOverview("Result", true, {raceId})
    return true
end

function Cyclopedia.scheduleBosstiaryTrackerRetry(delay)
    if Cyclopedia.BosstiaryTrackerRetryScheduled then
        return
    end

    Cyclopedia.BosstiaryTrackerRetryScheduled = true
    scheduleEvent(function()
        Cyclopedia.BosstiaryTrackerRetryScheduled = false

        if trackerMiniWindowBosstiary and trackerMiniWindowBosstiary:isVisible() and Cyclopedia.BosstiaryTrackerPending then
            Cyclopedia.refreshBosstiaryTracker()
        end
    end, delay or 1000)
end

function Cyclopedia.toggleBestiaryTracker()
    if not trackerMiniWindow then
        return
    end

    if trackerButton:isOn() then
        trackerMiniWindow:close()
        trackerButton:setOn(false)
    else
        if not trackerMiniWindow:getParent() then
            local panel = modules.game_interface.findContentPanelAvailable(trackerMiniWindow,
            trackerMiniWindow:getMinimumHeight())
            if not panel then
                return
            end
            panel:addChild(trackerMiniWindow)
        end

        trackerMiniWindow:open()
    end
end

function Cyclopedia.toggleBosstiaryTracker()
    if not trackerMiniWindowBosstiary then
        return
    end

    if trackerButtonBosstiary:isOn() then
        trackerMiniWindowBosstiary:close()
        trackerButtonBosstiary:setOn(false)
    else
        if not trackerMiniWindowBosstiary:getParent() then
            local panel = modules.game_interface.findContentPanelAvailable(trackerMiniWindowBosstiary,
            trackerMiniWindowBosstiary:getMinimumHeight())
            if not panel then
                return
            end
            panel:addChild(trackerMiniWindowBosstiary)
        end

        trackerMiniWindowBosstiary:open()
    end
end

function Cyclopedia.onTrackerClose(temp)
end

-- the size of the creature, the hand cursor and the clicks of a tracker entry are in TibiaCreatureTrackerRow
-- (modules/corelib/ui/uicreaturetrackerrow.lua)

-- Bosstiary Tracker: the cooldown icon of a boss that is in the last 0xBD (official creatureHasCooldown,
-- cooldownIsExpired, cooldownEndText). ASSUMED(15.40): the official end text was not found; the time left is shown,
-- as in the Boss Cooldowns
function Cyclopedia.setTrackerBossCooldown(widget, raceId)
    local bossCooldown = modules.game_analyser and modules.game_analyser.BossCooldown
    local ending = -1
    if bossCooldown then
        local _
        _, ending = bossCooldown:hasCooldown(raceId)
    end
    if not ending or ending < 0 then
        widget:setCooldown(nil)
        return
    end
    local remaining = ending - os.time()
    if remaining <= 0 then
        widget:setCooldown(tr('No Cooldown'), true)
    else
        widget:setCooldown(UIBossCooldownRow.formatRemaining(remaining), false)
    end
end

function Cyclopedia.onParseCyclopediaTracker(trackerType, data)
    if not data then
        return
    end

    local isBoss = trackerType == 1
    local window = isBoss and trackerMiniWindowBosstiary or trackerMiniWindow

    if isBoss and Cyclopedia.mergeBosstiaryTrackerOverrides and not Cyclopedia.BosstiaryTrackerLocalRender then
        data = Cyclopedia.mergeBosstiaryTrackerOverrides(data)
    end

    if isBoss then
        Cyclopedia.BosstiaryTrackerPending = false
        Cyclopedia.storedBosstiaryTrackerData = data
    else
        Cyclopedia.storedTrackerData = data
        -- Keep checkbox state available even when the miniwindow is still closed.
        storedRaceIDs = {}
        for _, entry in ipairs(data) do
            addStoredRaceId(entry[1])
        end
    end

    if #data == 0 then
        if window and window.contentsPanel then
            window.contentsPanel:destroyChildren()
        end
        return
    end

    if not window or not window.contentsPanel then
        return
    end

    window.contentsPanel:destroyChildren()

    local trackerTypeStr = isBoss and "bosstiary" or "bestiary"
    data = Cyclopedia.sortTrackerData(data, trackerTypeStr)

    for _, entry in ipairs(data) do
        local raceId, kills, uno, dos, maxKills = unpack(entry)
        
        local raceData = g_things.getRaceData(raceId)
        local name = raceData.name

        -- TibiaCreatureTrackerRow (data/styles/components/trackercreaturerow.otui)
        local widget = g_ui.createWidget("TibiaCreatureTrackerRow", window.contentsPanel)
        widget:setId(raceId)
        widget.trackerType = trackerType
        widget:setCreature(raceId, name:capitalizeWords(), raceData.outfit)
        widget:setKills(kills, uno, dos, maxKills)
        if isBoss then
            Cyclopedia.setTrackerBossCooldown(widget, raceId)
        end
        widget.onLeftClick = function(row)
            return Cyclopedia.openTrackedCreature(row.trackerType, row:getId())
        end
        widget.onRightClick = function(row, mousePos)
            return onTrackerClick(row, mousePos, MouseRightButton)
        end
    end
end

local BESTIATYTRACKER_FILTERS = {
    ["sortByName"] = false,
    ["ShortByPercentage"] = false,
    ["sortByKills"] = true,
    ["sortByAscending"] = true,
    ["sortByDescending"] = false
}

local BOSSTIARYTRACKER_FILTERS = {
    ["sortByName"] = false,
    ["ShortByPercentage"] = false,
    ["sortByKills"] = true,
    ["sortByAscending"] = true,
    ["sortByDescending"] = false
}

function Cyclopedia.loadTrackerFilters(trackerType)
    local char = g_game.getCharacterName()
    if not char or #char == 0 then
        local defaultFilters = trackerType == "bosstiary" and BOSSTIARYTRACKER_FILTERS or BESTIATYTRACKER_FILTERS
        return defaultFilters
    end
    
    local filterKey = trackerType == "bosstiary" and "bosstiaryTracker" or "bestiaryTracker"
    local charFilterKey = string.format("%s_%s", filterKey, char)
    local defaultFilters = trackerType == "bosstiary" and BOSSTIARYTRACKER_FILTERS or BESTIATYTRACKER_FILTERS
    
    local settings = g_settings.getNode(charFilterKey)
    if not settings or not settings['filters'] then
        -- Save default filters for first time use
        g_settings.mergeNode(charFilterKey, {
            ['filters'] = defaultFilters,
            ['character'] = char
        })
        return defaultFilters
    end
    return settings['filters']
end

function Cyclopedia.saveTrackerFilters(trackerType)
    local char = g_game.getCharacterName()
    if not char or #char == 0 then
        return
    end
    
    local filterKey = trackerType == "bosstiary" and "bosstiaryTracker" or "bestiaryTracker"
    local charFilterKey = string.format("%s_%s", filterKey, char)
    
    g_settings.mergeNode(charFilterKey, {
        ['filters'] = Cyclopedia.loadTrackerFilters(trackerType),
        ['character'] = char
    })
end

function Cyclopedia.initializeTrackerData()
    Cyclopedia.storedTrackerData = Cyclopedia.storedTrackerData or {}
    Cyclopedia.storedBosstiaryTrackerData = Cyclopedia.storedBosstiaryTrackerData or {}
end

function Cyclopedia.ensureStoredRaceIDsPopulated()
    Cyclopedia.initializeTrackerData()

    storedRaceIDs = {}
    for _, entry in ipairs(Cyclopedia.storedTrackerData) do
        addStoredRaceId(entry[1])
    end
end

function Cyclopedia.clearTrackerDataForCharacterChange()
    Cyclopedia.storedTrackerData = {}
    Cyclopedia.storedBosstiaryTrackerData = {}
    Cyclopedia.BosstiaryTrackerPending = false
    Cyclopedia.BosstiaryTrackerRetryScheduled = false
    storedRaceIDs = {}

    if trackerMiniWindow and trackerMiniWindow.contentsPanel then
        trackerMiniWindow.contentsPanel:destroyChildren()
    end
    if trackerMiniWindowBosstiary and trackerMiniWindowBosstiary.contentsPanel then
        trackerMiniWindowBosstiary.contentsPanel:destroyChildren()
    end
end

function Cyclopedia.getTrackerFilter(trackerType, filter)
    return Cyclopedia.loadTrackerFilters(trackerType)[filter] or false
end

function Cyclopedia.setTrackerFilter(trackerType, filter, value)
    local char = g_game.getCharacterName()
    if not char or #char == 0 then
        return
    end
    
    local filterKey = trackerType == "bosstiary" and "bosstiaryTracker" or "bestiaryTracker"
    local charFilterKey = string.format("%s_%s", filterKey, char)
    local filters = Cyclopedia.loadTrackerFilters(trackerType)
    
    -- Handle mutual exclusion for sorting methods
    if filter == "sortByName" or filter == "ShortByPercentage" or filter == "sortByKills" then
        filters["sortByName"] = false
        filters["ShortByPercentage"] = false
        filters["sortByKills"] = false
        filters[filter] = true
    -- Handle mutual exclusion for sorting direction
    elseif filter == "sortByAscending" or filter == "sortByDescending" then
        filters["sortByAscending"] = false
        filters["sortByDescending"] = false
        filters[filter] = true
    else
        filters[filter] = value
    end
    
    g_settings.mergeNode(charFilterKey, {
        ['filters'] = filters,
        ['character'] = char
    })
    
    -- Refresh the tracker display
    Cyclopedia.refreshTracker(trackerType)
end

function Cyclopedia.refreshTracker(trackerType)
    if trackerType == "bosstiary" then
        if trackerMiniWindowBosstiary and Cyclopedia.storedBosstiaryTrackerData and not Cyclopedia.BosstiaryTrackerPending then
            Cyclopedia.onParseCyclopediaTracker(1, Cyclopedia.storedBosstiaryTrackerData)
        end
    else
        if trackerMiniWindow and Cyclopedia.storedTrackerData then
            Cyclopedia.onParseCyclopediaTracker(0, Cyclopedia.storedTrackerData)
        end
    end
end

function Cyclopedia.sortTrackerData(data, trackerType)
    local filters = Cyclopedia.loadTrackerFilters(trackerType)
    local isDescending = filters.sortByDescending
    
    -- Create a copy of the data to avoid modifying the original
    local sortedData = {}
    for i, v in ipairs(data) do
        sortedData[i] = v
    end
    
    if filters.sortByName then
        table.sort(sortedData, function(a, b)
            local nameA = g_things.getRaceData(a[1]).name:lower()
            local nameB = g_things.getRaceData(b[1]).name:lower()
            if isDescending then
                return nameA > nameB
            else
                return nameA < nameB
            end
        end)
    elseif filters.ShortByPercentage then
        table.sort(sortedData, function(a, b)
            local raceIdA, killsA, _, _, maxKillsA = unpack(a)
            local raceIdB, killsB, _, _, maxKillsB = unpack(b)
            local percentA = maxKillsA > 0 and (killsA / maxKillsA * 100) or 0
            local percentB = maxKillsB > 0 and (killsB / maxKillsB * 100) or 0
            if isDescending then
                return percentA > percentB
            else
                return percentA < percentB
            end
        end)
    elseif filters.sortByKills then
        table.sort(sortedData, function(a, b)
            local remainingA = a[5] - a[2] -- maxKills - kills
            local remainingB = b[5] - b[2] -- maxKills - kills
            if isDescending then
                return remainingA > remainingB
            else
                return remainingA < remainingB
            end
        end)
    end
    
    return sortedData
end

-- Shared function to create tracker context menu
function Cyclopedia.createTrackerContextMenu(trackerType, mousePos)
    local menu = g_ui.createWidget('bestiaryTrackerMenu')
    menu:setGameMenu(true)
    local shortCreature = UIRadioGroup.create()
    local shortAlphabets = UIRadioGroup.create()

    for i, choice in ipairs(menu:getChildren()) do
        if i >= 1 and i <= 3 then
            shortCreature:addWidget(choice)
        elseif i == 5 or i == 6 then
            shortAlphabets:addWidget(choice)
        end
    end

    -- Set default selections
    local filters = Cyclopedia.loadTrackerFilters(trackerType)
    
    -- Set sorting method (default: sortByKills)
    if filters.sortByName then
        menu:getChildById('sortByName'):setChecked(true)
    elseif filters.ShortByPercentage then
        menu:getChildById('ShortByPercentage'):setChecked(true)
    elseif filters.sortByKills then
        menu:getChildById('sortByKills'):setChecked(true)
    else
        menu:getChildById('sortByKills'):setChecked(true)
    end
    
    -- Set sorting direction (default: ascending)
    if filters.sortByDescending then
        menu:getChildById('sortByDescending'):setChecked(true)
    else
        menu:getChildById('sortByAscending'):setChecked(true)
    end

    -- Add click handlers for menu options
    menu:getChildById('sortByName').onClick = function() Cyclopedia.setTrackerFilter(trackerType, 'sortByName', true); menu:destroy() end
    menu:getChildById('ShortByPercentage').onClick = function() Cyclopedia.setTrackerFilter(trackerType, 'ShortByPercentage', true); menu:destroy() end
    menu:getChildById('sortByKills').onClick = function() Cyclopedia.setTrackerFilter(trackerType, 'sortByKills', true); menu:destroy() end
    menu:getChildById('sortByAscending').onClick = function() Cyclopedia.setTrackerFilter(trackerType, 'sortByAscending', true); menu:destroy() end
    menu:getChildById('sortByDescending').onClick = function() Cyclopedia.setTrackerFilter(trackerType, 'sortByDescending', true); menu:destroy() end

    menu:display(mousePos)
    return true
end

-- Legacy functions for backwards compatibility
function Cyclopedia.loadBestiaryTrackerFilters()
    return Cyclopedia.loadTrackerFilters("bestiary")
end

function Cyclopedia.saveBestiaryTrackerFilters()
    return Cyclopedia.saveTrackerFilters("bestiary")
end

function Cyclopedia.getBestiaryTrackerFilter(filter)
    return Cyclopedia.getTrackerFilter("bestiary", filter)
end

function Cyclopedia.setBestiaryTrackerFilter(filter, value)
    return Cyclopedia.setTrackerFilter("bestiary", filter, value)
end

-- trackerMiniWindow.contentsPanel:moveChildToIndex(battleButton, index)
-- TODO Add sort by name, kills, percentage, ascending, descending
function test(index)
    trackerMiniWindow.contentsPanel:moveChildToIndex(trackerMiniWindow.contentsPanel:getLastChild(), index)
end

function onTrackerClick(widget, mousePosition, mouseButton)
    if mouseButton == MouseLeftButton then
        return Cyclopedia.openTrackedCreature(widget.trackerType, widget:getId())
    end

    if mouseButton ~= MouseRightButton then
        return false
    end

    local taskId = tonumber(widget:getId())
    local menu = g_ui.createWidget("PopupMenu")

    menu:setGameMenu(true)
    -- bestiary_tracker_stop_tracking
    menu:addOption(tr('Stop tracking "%s"', widget:getDisplayName()), function()
        if widget.trackerType == 1 and Cyclopedia.setBosstiaryTrackerStatus then
            Cyclopedia.setBosstiaryTrackerStatus(taskId, false, true)
        elseif Cyclopedia.setBestiaryTrackerStatus then
            Cyclopedia.setBestiaryTrackerStatus(taskId, false, nil, true)
        else
            g_game.sendStatusTrackerBestiary(taskId, false)
        end
    end)
    menu:display(mousePosition)

    return true
end

function onAddLootClick(widget, mousePosition, mouseButton)
    local itemId = widget:getItemId()
    local quickLoot = modules.game_quickloot and modules.game_quickloot.QuickLoot
    if not quickLoot or not itemId or itemId == 0 then
        return false
    end
    local lootFilterValue = quickLoot.data.filter
    local menu = g_ui.createWidget("PopupMenu")

    menu:setGameMenu(true)

    if not quickLoot.lootExists(itemId, lootFilterValue) then
        menu:addOption("Add to Loot List",
        function()
            quickLoot.addLootList(itemId, lootFilterValue)
        end)
    else
        menu:addOption("Remove from Loot List", 
        function() 
            quickLoot.removeLootList(itemId, lootFilterValue)
        end)
    end

    menu:display(mousePosition)

    return true
end

local UI = nil

function showBossSlot()
    UI = g_ui.loadUI("boss_slots", contentContainer)
    -- leaving the tab destroys it: drop the pending refresh
    UI.onDestroy = function()
        Cyclopedia.cancelBossSlotsRefresh()
    end
    UI:show()
    g_game.requestBossSlootInfo()
    controllerCyclopedia.ui.CharmsBase:setVisible(false)
    controllerCyclopedia.ui.GoldBase:setVisible(true)
    controllerCyclopedia.ui.BestiaryTrackerButton:setVisible(false)
    controllerCyclopedia.ui.CharmsBase1410:hide()
    Cyclopedia.BossSlots.UnlockBosses = {}
end

-- cell-size of the list of SlotBossSlots
local BOSS_CARD_WIDTH = 88

local CATEGORY = {
    BANE = 0,
    NEMESIS = 2,
    ARCHFOE = 1
}

local SLOT_STATE = {
    EMPTY = 1,
    LOCKED = 0,
    ACTIVE = 2
}

local ICONS = {
    [CATEGORY.BANE] = "/game_cyclopedia/images/boss/icon_bane",
    [CATEGORY.ARCHFOE] = "/game_cyclopedia/images/boss/icon_archfoe",
    [CATEGORY.NEMESIS] = "/game_cyclopedia/images/boss/icon_nemesis"
}

local SLOTS = {
    [1] = "LeftBase",
    [2] = "RightBase"
}

Cyclopedia.BossSlots = {}

function Cyclopedia.loadBossSlots(data)
    if not UI or not UI.Sprite then
        return
    end

    Cyclopedia.BossSlots.UnlockBosses = {}

    local raceData = g_things.getRaceData(data.boostedBossId)
    UI.Sprite:setOutfit(raceData.outfit)

    UI.Sprite:getCreature():setStaticWalking(1000)
    UI.TopBase.InfoLabel:setText(string.format("Equipment Loot Bonus: %d%% Next: %d%%", data.currentBonus,
        data.nextBonus))

    -- the boosted slot data only comes when that slot is unlocked (0x62 of 15.40, client.exe)
    local today = data.todaySlotData
    if today then
        UI.MainLabel:setText(string.format("%s\n%s", tr("Equipment loot bonus: %d%%", today.lootBonus),
            tr("Kill bonus: %dx", today.killBonus)))
    else
        UI.MainLabel:setText("")
    end

    Cyclopedia.setBosstiarySlotsProgress(data.playerPoints, data.totalPointsNextBonus)

    local unlockedBosses = data.bossIdSlotTwo

    -- the name is shortened only when the title does not fit between the two slots
    local name = raceData.name
    UI.MidTitle:setText("Boosted Boss: " .. name)
    while #name > 3 and UI.MidTitle:getTextSize().width > 220 do
        name = name:sub(1, -2)
        UI.MidTitle:setText("Boosted Boss: " .. name:trim() .. "...")
    end
    if today then
        Cyclopedia.setBossProgress(UI.BoostedProgress, today.bossRace, today.killCount)
        UI.TypeIcon:setImageSource(ICONS[today.bossRace])
        UI.TypeIcon:setTooltip(Cyclopedia.bossCategoryTooltip(today.bossRace))
    end
    UI.BoostedProgress:setVisible(today ~= nil)
    UI.TypeIcon:setVisible(today ~= nil)
    -- UI.TypeIcon:setTooltipAlign(AlignTopLeft)

    for i, unlockData in ipairs(data.bossesUnlockedData) do
        if not unlockData then
            break
        end

        local uRaceData = g_things.getRaceData(unlockData.bossId)
        local data_t = {
            visible = true,
            bossId = unlockData.bossId,
            category = unlockData.bossRace,
            name = uRaceData.name
        }

        table.insert(Cyclopedia.BossSlots.UnlockBosses, data_t)
    end

    table.sort(Cyclopedia.BossSlots.UnlockBosses, function(a, b)
        return a.name < b.name
    end)

    -- both slots are always drawn: a locked one says how to unlock it
    Cyclopedia.BossSlotChangeSlot(data, unlockedBosses)
end

function Cyclopedia.BossSlotChangeSlot(data, unlockedBosses)
    local slots = {{
        isUnlocked = data.isSlotOneUnlocked,
        slotNumber = 1,
        slotData = data.slotOneData,
        bossId = data.bossIdSlotOne
    }, {
        isUnlocked = data.isSlotTwoUnlocked,
        slotNumber = 2,
        slotData = data.slotTwoData,
        bossId = data.bossIdSlotTwo
    }}

    for _, slotInfo in ipairs(slots) do
        local widget = UI[SLOTS[slotInfo.slotNumber]]
        if not slotInfo.isUnlocked then
            -- 0x62 of 15.40 (client.exe): a locked slot sends, in place of the boss id, the boss points it needs
            Cyclopedia.setEmptySlot(widget, slotInfo.slotNumber, slotInfo.bossId)
        elseif slotInfo.slotData then
            Cyclopedia.setActiveSlot(widget, slotInfo.slotNumber, slotInfo.slotData, data, slotInfo.bossId)
        else
            -- an unlocked slot always offers the list, even when no boss can be chosen yet
            Cyclopedia.setLockedSlot(widget, slotInfo.slotNumber, unlockedBosses)
        end
    end
end

-- a centered text that wraps inside the slot instead of growing past its frame
local function setWrappedText(label, text, width)
    label:setTextAutoResize(false)
    label:setTextWrap(true)
    label:setWidth(width)
    label:setTextVerticalAutoResize(true)
    label:setText(text)
end

local function setSingleLineText(label, text)
    label:setTextWrap(false)
    label:setTextAutoResize(true)
    label:setText(text)
end

-- BossSlotNotActive.qml: "Unlocks at %1 Boss Points" when the packet gives the points, otherwise the text of
-- the first slot (a boss at the Prowess level unlocks it)
function Cyclopedia.setEmptySlot(widget, slot, unlockBossPoints)
    widget.LockLabel:setVisible(true)
    widget.SelectBoss:setVisible(false)
    widget.ActivedBoss:setVisible(false)
    widget:setText(tr("Slot %d: Locked", slot))
    unlockBossPoints = tonumber(unlockBossPoints) or 0
    local text = unlockBossPoints > 0 and tr("Unlocks at %d Boss Points", unlockBossPoints) or
        tr("Unlocks if you reach the Prowess level for any boss")
    setWrappedText(widget.LockLabel, text, 200)
end

function Cyclopedia.setLockedSlot(widget, slot, unlockedBosses)
    widget.LockLabel:setVisible(false)
    widget.SelectBoss:setVisible(true)
    widget.ActivedBoss:setVisible(false)
    widget:setText(string.format("Slot %d: Select Boss", slot))
    widget.SelectBoss.ListBase.List:destroyChildren()

    for _, internalData in ipairs(Cyclopedia.BossSlots.UnlockBosses) do
        local raceData = g_things.getRaceData(internalData.bossId)
        local internalWidget = g_ui.createWidget("SelectBossBossSlots", widget.SelectBoss.ListBase.List)
        internalWidget:setId(internalData.bossId)
        internalWidget.Sprite:setOutfit(raceData.outfit)
        internalWidget:setElidedText(raceData.name, BOSS_CARD_WIDTH - 6)
        internalWidget.Sprite:getCreature():setStaticWalking(1000)
        internalWidget.TypeIcon:setImageSource(ICONS[internalData.category])

        local tooltip = Cyclopedia.bossCategoryTooltip(internalData.category)

        internalWidget.TypeIcon:setTooltip(tooltip)
    end

    widget.SelectBoss.SelectButton:setEnabled(false)
    widget.SelectBoss.selected = nil
    widget.SelectBoss.SelectButton.onClick = function()
        local chosen = widget.SelectBoss.selected
        if not chosen or chosen:isDestroyed() then
            return
        end
        g_game.requestBossSlotAction(slot, tonumber(chosen:getId()))
        Cyclopedia.refreshBossSlots()
    end
end

local function updateRemovePrice(slotWidget)
    local active = slotWidget.ActivedBoss
    local player = g_game.getLocalPlayer()
    if not player or not active.removePrice then
        return
    end
    local affordable = player:getTotalMoney() >= active.removePrice
    active.Value:setTooLowBalance(not affordable)
    active.RemoveButton:setEnabled(affordable)
end

function Cyclopedia.updateBossSlotPrices()
    if not UI or UI:isDestroyed() or not UI.LeftBase then
        return
    end
    for _, side in ipairs(SLOTS) do
        updateRemovePrice(UI[side])
    end
end

function Cyclopedia.cancelBossSlotsRefresh()
    removeEvent(Cyclopedia.bossSlotsRefreshEvent)
    Cyclopedia.bossSlotsRefreshEvent = nil
end

-- the server does not send the slots again after a choice or a removal; one pending 0xAF at a time
function Cyclopedia.refreshBossSlots()
    Cyclopedia.cancelBossSlotsRefresh()
    Cyclopedia.bossSlotsRefreshEvent = scheduleEvent(function()
        Cyclopedia.bossSlotsRefreshEvent = nil
        if UI and not UI:isDestroyed() then
            Cyclopedia.BossSlots.UnlockBosses = {}
            g_game.requestBossSlootInfo()
        end
    end, 500)
end

function Cyclopedia.setActiveSlot(widget, slot, slotData, data, bossId)
    local raceData = g_things.getRaceData(bossId)
    widget.LockLabel:setVisible(false)
    widget.SelectBoss:setVisible(false)
    widget.ActivedBoss:setVisible(true)
    widget:setText(string.format("Slot %d: %s", slot, raceData.name))
    widget.ActivedBoss.TypeIcon:setImageSource(ICONS[slotData.bossRace])

    Cyclopedia.setBossProgress(widget.ActivedBoss.Progress, slotData.bossRace, slotData.killCount)

    local tooltip = Cyclopedia.bossCategoryTooltip(slotData.bossRace)

    widget.ActivedBoss.TypeIcon:setTooltip(tooltip)
    widget.ActivedBoss.Sprite:setOutfit(raceData.outfit)
    widget.ActivedBoss.Sprite:getCreature():setStaticWalking(1000)
    -- ConfiguredBossSlot.qml: a boss that is boosted today is set to inactive in its slot
    if (tonumber(slotData.inactive) or 0) ~= 0 then
        setWrappedText(widget.ActivedBoss.EquipmentLabel,
            tr("The boss in this slot has been set to inactive because it is boosted today. You can remove this boss from this slot for free."),
            200)
    else
        setSingleLineText(widget.ActivedBoss.EquipmentLabel, tr("Equipment loot bonus: %d%%", slotData.lootBonus))
    end
    widget.ActivedBoss.Value:setText(comma_value(slotData.removePrice))

    widget.ActivedBoss.removePrice = slotData.removePrice
    updateRemovePrice(widget)

    widget.ActivedBoss.RemoveButton.onClick = function()
        g_game.requestBossSlotAction(slot, 0)
        Cyclopedia.refreshBossSlots()
    end

    widget.ActivedBoss.RemoveButton:setTooltip(string.format(
        "It will cost you %s gold to remove the currently selected boss from this slot.",
        comma_value(slotData.removePrice)))
end

function Cyclopedia.setBosstiarySlotsProgress(value, maxValue)
    -- TibiaProgressBar: an empty maximum leaves the bar empty
    local bar = UI.TopBase.PointsBar
    bar:setValue(maxValue > 0 and math.min(value, maxValue) or 0, 0, math.max(maxValue, 1))
    bar.label:setText(string.format("%d/%d", value, maxValue))
end

function Cyclopedia.bossSlotSelectBoss(widget)
    local button = widget:getParent():getParent():getParent().SelectButton

    for i = 1, widget:getParent():getChildCount() do
        local child = widget:getParent():getChildByIndex(i)
        child:setChecked(false)
        child.Selection:setVisible(false)
    end

    widget:setChecked(true)
    widget.Selection:setVisible(true)
    -- each slot keeps its own choice
    widget:getParent():getParent():getParent().selected = widget
    button:setEnabled(true)
end

function Cyclopedia.readjustSelectBoss(selectBoss, text)
    local icons = {
        [CATEGORY.BANE] = "/game_cyclopedia/images/boss/icon_bane",
        [CATEGORY.ARCHFOE] = "/game_cyclopedia/images/boss/icon_archfoe",
        [CATEGORY.NEMESIS] = "/game_cyclopedia/images/boss/icon_nemesis"
    }

    if not selectBoss then
        return
    end

    text = text or ""
    selectBoss.ListBase.List:destroyChildren()

    for _, internalData in ipairs(Cyclopedia.BossSlots.UnlockBosses) do
        if text == "" or string.find(internalData.name:lower(), text:lower(), 1, true) ~= nil then
            local raceData = g_things.getRaceData(internalData.bossId)
            local internalWidget = g_ui.createWidget("SelectBossBossSlots", selectBoss.ListBase.List)
            internalWidget:setId(internalData.bossId)
            internalWidget.Sprite:setOutfit(raceData.outfit)
            internalWidget:setElidedText(raceData.name, BOSS_CARD_WIDTH - 6)
            internalWidget.Sprite:getCreature():setStaticWalking(1000)
            internalWidget.TypeIcon:setImageSource(icons[internalData.category])

            local tooltip = Cyclopedia.bossCategoryTooltip(internalData.category)

            internalWidget.TypeIcon:setTooltip(tooltip)
        end
    end

    selectBoss.SelectButton:setEnabled(false)
    selectBoss.selected = nil
end

function Cyclopedia.SelectBossSearchText(text, widget)
    Cyclopedia.readjustSelectBoss(widget:getParent(), text)
end

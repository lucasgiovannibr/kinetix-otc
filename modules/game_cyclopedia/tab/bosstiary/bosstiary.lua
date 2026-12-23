local UI = nil
function showBosstiary()
    UI = g_ui.loadUI("bosstiary", contentContainer)
    UI:show()
    Cyclopedia.Bosstiary.Page = 1
    g_game.requestBosstiaryInfo()
    UI.FilterBase.BaneIcon:setTooltip(Cyclopedia.bossCategoryTooltip(0))
    UI.FilterBase.ArchfoeIcon:setTooltip(Cyclopedia.bossCategoryTooltip(1))
    UI.FilterBase.NemesisIcon:setTooltip(Cyclopedia.bossCategoryTooltip(2))
    UI.StarBase.Info1:setTooltip(tr("Once you have reached the Prowess level, you can assign the boss\nto a boss slot."))
    -- UI.StarBase.Info1:setTooltipAlign(AlignTopLeft)
    UI.StarBase.Info2:setTooltip(
        tr("Once you have reached the Expertise Level, you can display the\nboss on a Podium of Vigour."))
    -- UI.StarBase.Info2:setTooltipAlign(AlignTopLeft)
    UI.StarBase.Info3:setTooltip(
        tr("Once you have reached the Mastery Level, you will receive an\nadditional 25%% loot bonus when the boss is assigned to a boss slot."))
    -- UI.StarBase.Info3:setTooltipAlign(AlignTopLeft)
    controllerCyclopedia.ui.CharmsBase:setVisible(false)
    controllerCyclopedia.ui.GoldBase:setVisible(false)
    controllerCyclopedia.ui.BestiaryTrackerButton:setVisible(false)
    controllerCyclopedia.ui.CharmsBase1410:setVisible(false)
end

Cyclopedia.Bosstiary = {}

local CATEGORY = {
    BANE = 0,
    NEMESIS = 2,
    ARCHFOE = 1
}
local CONFIG = {
    [0] = {
        EXPERTISE = 100,
        PROWESS = 25,
        MASTERY = 300
    },
    {
        EXPERTISE = 20,
        PROWESS = 5,
        MASTERY = 60
    },
    {
        EXPERTISE = 3,
        PROWESS = 1,
        MASTERY = 5
    }
}

-- boss points given by each level (Canary: IOBosstiary::levelInfos)
local CATEGORY_TOOLTIPS = {
    [CATEGORY.BANE] = "Bane\n\nFor unlocking a level, you will receive the following boss points:\nProwess: 5\nExpertise: 15\nMastery: 30",
    [CATEGORY.ARCHFOE] = "Archfoe\n\nFor unlocking a level, you will receive the following boss points:\nProwess: 10\nExpertise: 30\nMastery: 60",
    [CATEGORY.NEMESIS] = "Nemesis\n\nFor unlocking a level, you will receive the following boss points:\nProwess: 10\nExpertise: 30\nMastery: 60"
}

-- also used by the Boss Slots tab
function Cyclopedia.bossCategoryTooltip(category)
    return CATEGORY_TOOLTIPS[category] and tr(CATEGORY_TOOLTIPS[category]) or ""
end

local BOSSTIARY_TRACKER_OVERRIDE_TTL = 5000

local function getBosstiaryTrackerOverrides()
    Cyclopedia.BosstiaryTrackerOverrides = Cyclopedia.BosstiaryTrackerOverrides or {}
    return Cyclopedia.BosstiaryTrackerOverrides
end

local function getBosstiaryTrackerOverride(raceId)
    local overrides = getBosstiaryTrackerOverrides()
    local override = overrides[raceId]

    if override and override.expiresAt <= g_clock.millis() then
        overrides[raceId] = nil
        return nil
    end

    return override
end

local function setBosstiaryTrackerOverride(raceId, checked)
    local overrides = getBosstiaryTrackerOverrides()
    overrides[raceId] = {
        checked = checked,
        expiresAt = g_clock.millis() + BOSSTIARY_TRACKER_OVERRIDE_TTL
    }

    scheduleEvent(function()
        local override = overrides[raceId]
        if override and override.expiresAt <= g_clock.millis() then
            overrides[raceId] = nil
        end
    end, BOSSTIARY_TRACKER_OVERRIDE_TTL + 250)
end

local function getEffectiveBosstiaryTrackerState(raceId, serverState, confirmServerState)
    local trackerState = serverState == 1 and 1 or 0
    local override = getBosstiaryTrackerOverride(raceId)

    if not override then
        return trackerState
    end

    local desiredState = override.checked and 1 or 0
    if confirmServerState and trackerState == desiredState then
        getBosstiaryTrackerOverrides()[raceId] = nil
        return trackerState
    end

    return desiredState
end

-- Track box of the cards: 50 bosses at most (client.exe 1401488c0, canTrackMoreBosses); a tracked one can always be removed
local BOSS_TRACK_LIMIT = 50

local function updateTrackBoxes()
    if not UI or UI:isDestroyed() or not UI.ListBase or not UI.ListBase.BossList then
        return
    end
    local canTrackMore = #(Cyclopedia.storedBosstiaryTrackerData or {}) < BOSS_TRACK_LIMIT
    for _, card in ipairs(UI.ListBase.BossList:getChildren()) do
        local data = card.bossData
        if data then
            local tracked = data.isTrackerActived == 1
            local callback = card.Track.onCheckChange
            card.Track.onCheckChange = nil
            card.Track:setChecked(tracked)
            card.Track.onCheckChange = callback
            card.Track:setEnabled(tracked or canTrackMore)
            card.Track:setTooltip(tr(tracked and "Uncheck this box to stop the tracking of this boss." or
                "Check this box to track this boss in the Bosstiary Tracker."))
        end
    end
end

local function showTrackBox(card, data)
    card.bossData = data
    if data.kills < 1 then
        return
    end
    card.Track:setVisible(true)
    -- the label and the box are centred together
    card.KillsLabel:setMarginRight(math.floor((card.Track:getWidth() + card.Track:getMarginLeft()) / 2))
    card.Track.onCheckChange = function(_, checked)
        Cyclopedia.setBosstiaryTrackerStatus(data.raceId, checked, true)
    end
end

local function updateBosstiaryTrackerState(raceId, checked)
    if not Cyclopedia.Bosstiary then
        return
    end

    local trackerState = checked and 1 or 0

    for _, creatures in ipairs(Cyclopedia.Bosstiary.Creatures or {}) do
        for _, creature in ipairs(creatures) do
            if creature.raceId == raceId then
                creature.isTrackerActived = trackerState
            end
        end
    end

    for _, creature in ipairs(Cyclopedia.Bosstiary.NotVisibleCreatures or {}) do
        if creature.raceId == raceId then
            creature.isTrackerActived = trackerState
        end
    end
end

local function addBosstiaryTrackerEntry(trackerData, data, confirmServerState)
    local config = CONFIG[data.category]
    local trackerState = getEffectiveBosstiaryTrackerState(data.raceId, data.isTrackerActived, confirmServerState)

    if not config or trackerState ~= 1 or data.kills < 1 then
        return
    end

    table.insert(trackerData, {
        data.raceId,
        data.kills,
        config.PROWESS,
        config.EXPERTISE,
        config.MASTERY,
        1
    })
end

local function findBosstiaryTrackerEntry(raceId)
    for _, creatures in ipairs(Cyclopedia.Bosstiary.Creatures or {}) do
        for _, creature in ipairs(creatures) do
            if creature.raceId == raceId then
                local trackerData = {}
                addBosstiaryTrackerEntry(trackerData, creature, false)
                return trackerData[1]
            end
        end
    end

    for _, creature in ipairs(Cyclopedia.Bosstiary.NotVisibleCreatures or {}) do
        if creature.raceId == raceId then
            local trackerData = {}
            addBosstiaryTrackerEntry(trackerData, creature, false)
            return trackerData[1]
        end
    end

    for _, entry in ipairs(Cyclopedia.storedBosstiaryTrackerData or {}) do
        if entry[1] == raceId then
            local copy = {unpack(entry)}
            copy[6] = 1
            return copy
        end
    end
end

function Cyclopedia.mergeBosstiaryTrackerOverrides(data)
    local overrides = getBosstiaryTrackerOverrides()
    local mergedData = {}
    local seenRaceIds = {}
    local sourceData = data or {}

    if #sourceData == 0 and next(overrides) and Cyclopedia.storedBosstiaryTrackerData and
        #Cyclopedia.storedBosstiaryTrackerData > 0 then
        sourceData = Cyclopedia.storedBosstiaryTrackerData
    end

    for _, entry in ipairs(sourceData) do
        local raceId = entry[1]
        local trackerState = getEffectiveBosstiaryTrackerState(raceId, 1, true)

        seenRaceIds[raceId] = true

        if trackerState == 1 then
            local copy = {unpack(entry)}
            copy[6] = 1
            table.insert(mergedData, copy)
        end
    end

    for raceId, override in pairs(overrides) do
        if not seenRaceIds[raceId] and not getBosstiaryTrackerOverride(raceId) then
            override = nil
        end

        if override and override.checked and not seenRaceIds[raceId] then
            local entry = findBosstiaryTrackerEntry(raceId)
            if entry then
                table.insert(mergedData, entry)
            end
        end
    end

    return mergedData
end

local function copyBosstiaryTrackerEntry(entry)
    return {unpack(entry)}
end

local function setBosstiaryTrackerData(trackerData)
    Cyclopedia.BosstiaryTrackerPending = false
    Cyclopedia.storedBosstiaryTrackerData = trackerData

    if trackerMiniWindowBosstiary and Cyclopedia.onParseCyclopediaTracker then
        local previousLocalRender = Cyclopedia.BosstiaryTrackerLocalRender
        Cyclopedia.BosstiaryTrackerLocalRender = true
        Cyclopedia.onParseCyclopediaTracker(1, trackerData)
        Cyclopedia.BosstiaryTrackerLocalRender = previousLocalRender
    elseif trackerMiniWindowBosstiary and trackerMiniWindowBosstiary.contentsPanel then
        trackerMiniWindowBosstiary.contentsPanel:destroyChildren()
    end
end

local function rebuildBosstiaryTrackerDataFromCreatures()
    local trackerData = {}

    for _, creatures in ipairs(Cyclopedia.Bosstiary.Creatures or {}) do
        for _, creature in ipairs(creatures) do
            addBosstiaryTrackerEntry(trackerData, creature, false)
        end
    end

    for _, creature in ipairs(Cyclopedia.Bosstiary.NotVisibleCreatures or {}) do
        addBosstiaryTrackerEntry(trackerData, creature, false)
    end

    setBosstiaryTrackerData(trackerData)
end

function Cyclopedia.syncBosstiaryTrackerFromBosstiaryInfo(data)
    local trackerData = {}

    for _, dataEntry in ipairs(data or {}) do
        addBosstiaryTrackerEntry(trackerData, dataEntry, true)
    end

    setBosstiaryTrackerData(trackerData)
end

function Cyclopedia.setBosstiaryTrackerStatus(raceId, checked, sendToServer)
    raceId = tonumber(raceId)
    if not raceId then
        return
    end

    setBosstiaryTrackerOverride(raceId, checked)
    updateBosstiaryTrackerState(raceId, checked)

    local trackerData = {}
    for _, entry in ipairs(Cyclopedia.storedBosstiaryTrackerData or {}) do
        if entry[1] ~= raceId then
            table.insert(trackerData, copyBosstiaryTrackerEntry(entry))
        end
    end

    if checked then
        local entry = findBosstiaryTrackerEntry(raceId)
        if entry then
            table.insert(trackerData, entry)
        end
    end

    setBosstiaryTrackerData(trackerData)
    updateTrackBoxes()

    if sendToServer ~= false then
        g_game.sendStatusTrackerBestiary(raceId, checked)
    end
end

-- stars of the three levels, lit once the level is reached
function Cyclopedia.setBossStars(widget, category, kills)
    local goals = CONFIG[category]
    local function image(reached, color, count)
        return string.format("/game_cyclopedia/images/boss/stars_%s_%d", reached and color or "dark", count)
    end
    widget.bronzeStar:setImageSource(image(kills >= goals.PROWESS, "bronze", 1))
    widget.silverStar:setImageSource(image(kills >= goals.EXPERTISE, "silver", 2))
    widget.goldStar:setImageSource(image(kills >= goals.MASTERY, "gold", 3))
end

-- the bars (golden, green once the mastery is reached), value and stars of the cards and boss slots
function Cyclopedia.setBossProgress(widget, category, kills)
    local goals = CONFIG[category]
    Cyclopedia.SetBestiaryProgress(widget.ProgressBorder1, widget.ProgressBorder2, widget.ProgressBorder3, kills,
        goals.PROWESS, goals.EXPERTISE, goals.MASTERY)
    widget.ProgressValue:setText(kills)

    local full = kills >= goals.MASTERY and tr("(fully unlocked)") or ""
    widget.ProgressBorder1:setTooltip(string.format(" %d / %d %s", kills, goals.PROWESS, full))
    widget.ProgressBorder2:setTooltip(string.format(" %d / %d %s", kills, goals.EXPERTISE, full))
    widget.ProgressBorder3:setTooltip(string.format(" %d / %d %s", kills, goals.MASTERY, full))
    Cyclopedia.setBossStars(widget, category, kills)
end

local function openBossMenu(data, mousePos)
    local menu = g_ui.createWidget("PopupMenu")
    menu:setGameMenu(true)
    local tracked = data.isTrackerActived == 1
    menu:addOption(tracked and tr("Stop tracking") or tr("Track kills"), function()
        Cyclopedia.setBosstiaryTrackerStatus(data.raceId, not tracked, true)
    end)
    menu:display(mousePos)
end

function Cyclopedia.CreateBosstiaryCreature(data)
    if not data.visible then
        return
    end

    local widget = g_ui.createWidget("BosstiaryItem", UI.ListBase.BossList)
    widget:setId(data.raceId)
    local raceData = g_things.getRaceData(data.raceId)
    local icons = {
        [CATEGORY.BANE] = "/game_cyclopedia/images/boss/icon_bane",
        [CATEGORY.ARCHFOE] = "/game_cyclopedia/images/boss/icon_archfoe",
        [CATEGORY.NEMESIS] = "/game_cyclopedia/images/boss/icon_nemesis"
    }

    local function format(string)
        if #string > 19 then
            return string:sub(1, 16) .. "..."
        else
            return string
        end
    end

    widget.TypeIcon:setImageSource(icons[data.category])
    widget.TypeIcon:setTooltip(Cyclopedia.bossCategoryTooltip(data.category))
    Cyclopedia.setBossProgress(widget, data.category, data.kills)
    showTrackBox(widget, data)

    widget.Sprite:setOutfit(raceData.outfit)
    widget.Sprite:getCreature():setStaticWalking(1000)
    if data.unlocked then
        widget.Sprite:getCreature():setShader("")
        widget:setText(format(data.name))
        widget.onMouseRelease = function(_, mousePos, mouseButton)
            if mouseButton == MouseRightButton then
                openBossMenu(data, mousePos)
                return true
            end
        end
    else
        widget.Sprite:getCreature():setShader("Outfit - cyclopedia-black")
    end
end

function Cyclopedia.LoadBosstiaryCreatures(data)
    Cyclopedia.syncBosstiaryTrackerFromBosstiaryInfo(data)

    if not UI or UI:isDestroyed() or not UI.PageValue then
        return
    end
    local maxCategoriesPerPage = 8

    Cyclopedia.Bosstiary.Creatures = {}
    Cyclopedia.Bosstiary.NotVisibleCreatures = {}
    Cyclopedia.Bosstiary.Page = Cyclopedia.Bosstiary.Page or 1
    Cyclopedia.Bosstiary.TotalPages = math.ceil(#data / maxCategoriesPerPage)

    if Cyclopedia.Bosstiary.TotalPages < 1 then
        Cyclopedia.Bosstiary.TotalPages = 1
    end

    if Cyclopedia.Bosstiary.Page > Cyclopedia.Bosstiary.TotalPages then
        Cyclopedia.Bosstiary.Page = Cyclopedia.Bosstiary.TotalPages
    end

    UI.PageValue:setText(string.format("%d / %d", Cyclopedia.Bosstiary.Page, Cyclopedia.Bosstiary.TotalPages))

    local page = 1

    Cyclopedia.Bosstiary.Creatures[page] = {}

    local validCreatures = {}

    for i, dataEntry in ipairs(data) do
        local raceData = g_things.getRaceData(dataEntry.raceId)
        local creature = {
            visible = true,
            raceId = dataEntry.raceId,
            name = raceData and raceData.name or "?",
            kills = dataEntry.kills,
            category = dataEntry.category,
            isTrackerActived = getEffectiveBosstiaryTrackerState(dataEntry.raceId, dataEntry.isTrackerActived, true),
            unlocked = dataEntry.kills > 0 and true or false
        }

        table.insert(validCreatures, creature)
    end

    table.sort(validCreatures, function(a, b)
        if a.name == "?" and b.name ~= "?" then
            return false
        elseif a.name ~= "?" and b.name == "?" then
            return true
        elseif a.unlocked and not b.unlocked then
            return true
        elseif not a.unlocked and b.unlocked then
            return false
        else
            return a.name < b.name
        end
    end)

    for i = 1, #validCreatures do
        local creature = validCreatures[i]

        if creature.visible then
            table.insert(Cyclopedia.Bosstiary.Creatures[page], creature)
        else
            table.insert(Cyclopedia.Bosstiary.NotVisibleCreatures[page], creature)
        end

        if i % maxCategoriesPerPage == 0 and i < #validCreatures then
            page = page + 1
            Cyclopedia.Bosstiary.Creatures[page] = {}
        end
    end

    -- the checkboxes and the search stay as they were
    Cyclopedia.applyBosstiaryFilters()

    if Cyclopedia.pendingBosstiaryRaceId and Cyclopedia.focusBosstiaryRace and
        Cyclopedia.focusBosstiaryRace(Cyclopedia.pendingBosstiaryRaceId) then
        Cyclopedia.pendingBosstiaryRaceId = nil
    end
end

function Cyclopedia.LoadBosstiaryCreature(page)
    if not Cyclopedia.Bosstiary.Creatures[page] then
        return
    end

    UI.ListBase.BossList:destroyChildren()

    for _, data in ipairs(Cyclopedia.Bosstiary.Creatures[page]) do
        Cyclopedia.CreateBosstiaryCreature(data)
    end
    updateTrackBoxes()
end

function Cyclopedia.focusBosstiaryRace(raceId)
    raceId = tonumber(raceId)
    if not raceId or not Cyclopedia.Bosstiary or not Cyclopedia.Bosstiary.Creatures then
        return false
    end

    for page, creatures in ipairs(Cyclopedia.Bosstiary.Creatures) do
        for _, creature in ipairs(creatures) do
            if creature.raceId == raceId then
                Cyclopedia.Bosstiary.Page = page
                Cyclopedia.LoadBosstiaryCreature(page)
                Cyclopedia.verifyBosstiaryButtons()
                return true
            end
        end
    end

    return false
end

function Cyclopedia.verifyBosstiaryButtons()
    if not UI or not UI.PageValue then
        return
    end
    local page = Cyclopedia.Bosstiary.Page
    local totalPages = Cyclopedia.Bosstiary.TotalPages

    local function updateButtonState(button, condition)
        if condition then
            button:enable()
        else
            button:disable()
        end
    end

    local function updatePageValue(currentPage, maxPages)
        UI.PageValue:setText(string.format("%d / %d", currentPage, maxPages))
    end

    updateButtonState(UI.PrevPageButton, page > 1)
    updateButtonState(UI.NextPageButton, page < totalPages)
    updatePageValue(page, totalPages)
end

function Cyclopedia.changeBosstiaryPage(prev, next)
    if next then
        Cyclopedia.Bosstiary.Page = Cyclopedia.Bosstiary.Page + 1
    end

    if prev then
        Cyclopedia.Bosstiary.Page = Cyclopedia.Bosstiary.Page - 1
    end

    Cyclopedia.LoadBosstiaryCreature(Cyclopedia.Bosstiary.Page)
    Cyclopedia.verifyBosstiaryButtons()
end

local CATEGORY_CHECKS = {
    [CATEGORY.BANE] = "BaneCheck",
    [CATEGORY.ARCHFOE] = "ArchfoeCheck",
    [CATEGORY.NEMESIS] = "NemesisCheck"
}
local LEVEL_CHECKS = { "NoKillsCheck", "FewKillsCheck", "ProwessCheck", "ExpertiseCheck", "MasteryCheck" }

-- 1 no kills, 2 below Prowess, 3 Prowess, 4 Expertise, 5 Mastery
local function bossLevel(creature)
    local goals = CONFIG[creature.category]
    local kills = creature.kills or 0
    if kills < 1 or not goals then
        return 1
    elseif kills < goals.PROWESS then
        return 2
    elseif kills < goals.EXPERTISE then
        return 3
    elseif kills < goals.MASTERY then
        return 4
    end
    return 5
end

local function isFilterChecked(id)
    local widget = UI:recursiveGetChildById(id)
    return not widget or widget:isChecked()
end

local function allBosstiaryCreatures()
    local allCreatures = {}
    for _, creatures in ipairs(Cyclopedia.Bosstiary.Creatures or {}) do
        for _, creature in ipairs(creatures) do
            table.insert(allCreatures, creature)
        end
    end
    for _, creature in ipairs(Cyclopedia.Bosstiary.NotVisibleCreatures or {}) do
        table.insert(allCreatures, creature)
    end
    return allCreatures
end

-- a boss is shown only when its type, its level and the search all allow it
function Cyclopedia.applyBosstiaryFilters()
    if not UI or UI:isDestroyed() or not UI.PageValue then
        return
    end
    local text = UI.SearchEdit:getText():lower()
    for _, creature in ipairs(allBosstiaryCreatures()) do
        local categoryCheck = CATEGORY_CHECKS[creature.category]
        local visible = (not categoryCheck or isFilterChecked(categoryCheck)) and
                            isFilterChecked(LEVEL_CHECKS[bossLevel(creature)])
        if visible and text ~= "" then
            -- the name of a boss never killed is unknown
            visible = creature.unlocked and creature.name:lower():find(text, 1, true) ~= nil
        end
        creature.visible = visible
    end
    Cyclopedia.ReadjustPages()
end

function Cyclopedia.BosstiarySearchText()
    Cyclopedia.applyBosstiaryFilters()
end

function Cyclopedia.changeBosstiaryFilter(widget, isCheck)
    widget:setChecked(not isCheck)
    Cyclopedia.applyBosstiaryFilters()
end

function Cyclopedia.ReadjustPages()
    local maxCategoriesPerPage = 8
    local allCreatures = {}

    for _, creatures in ipairs(Cyclopedia.Bosstiary.Creatures) do
        for _, creature in ipairs(creatures) do
            table.insert(allCreatures, creature)
        end
    end

    for _, creature in ipairs(Cyclopedia.Bosstiary.NotVisibleCreatures) do
        table.insert(allCreatures, creature)
    end

    table.sort(allCreatures, function(a, b)
        if a.name == "?" and b.name ~= "?" then
            return false
        elseif a.name ~= "?" and b.name == "?" then
            return true
        elseif a.unlocked and not b.unlocked then
            return true
        elseif not a.unlocked and b.unlocked then
            return false
        else
            return a.name < b.name
        end
    end)

    Cyclopedia.Bosstiary.Creatures = {}
    Cyclopedia.Bosstiary.NotVisibleCreatures = {}

    local page = 1

    Cyclopedia.Bosstiary.Creatures[page] = {}

    for i, creature in ipairs(allCreatures) do
        if creature.visible then
            table.insert(Cyclopedia.Bosstiary.Creatures[page], creature)

            if #Cyclopedia.Bosstiary.Creatures[page] == maxCategoriesPerPage then
                page = page + 1
                Cyclopedia.Bosstiary.Creatures[page] = {}
            end
        else
            table.insert(Cyclopedia.Bosstiary.NotVisibleCreatures, creature)
        end
    end

    local totalVisible = 0

    for _, pageCreatures in ipairs(Cyclopedia.Bosstiary.Creatures) do
        totalVisible = totalVisible + #pageCreatures
    end

    Cyclopedia.Bosstiary.TotalPages = math.max(1, math.ceil(totalVisible / maxCategoriesPerPage))

    if Cyclopedia.Bosstiary.Page > Cyclopedia.Bosstiary.TotalPages then
        Cyclopedia.Bosstiary.Page = 1
    end

    if not UI or not UI.PageValue then
        return
    end
    UI.PageValue:setText(string.format("%d / %d", Cyclopedia.Bosstiary.Page, Cyclopedia.Bosstiary.TotalPages))
    Cyclopedia.LoadBosstiaryCreature(Cyclopedia.Bosstiary.Page)
    Cyclopedia.verifyBosstiaryButtons()
end

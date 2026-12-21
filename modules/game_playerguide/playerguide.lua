-- Player Guide widget, 15.40 (PlayerGuideWidget.qml, TPlayerGuideWidgetController in client.exe).
-- What this module does:
--   * button "Open/Close Player Guide widget" on the button bar (ButtonBarPanel.qml playerGuideButtonsComponent)
--   * level up: for 15 s (single-shot QTimer of 15000 ms in the controller) the level-up picture with the new level,
--     the spells of the vocation that the new level makes available ("Newly available spells:", already learnt: 0x2E
--     UNLOCKEDSPELLS) and the ones still to learn ("New learnable spells:"), from SpellInfo
--   * level milestones (9, 10 and 20): after the level-up view, a button that opens the picture dialog (milestones.lua)
--   * unlocked entries ("Recently unlocked:", "Other unlocks:"): the Player Guide entries of the news (Compendium) whose
--     unlock level the character has reached, three at most; the first is the recent one, a click opens the entry

playerGuideWindow = nil
playerGuideButton = nil

local LEVEL_UP_MS = 15000
-- ASSUMED(15.40): the server sends 0x2E after a level up; the lists wait this long for it before splitting the spells
local SPLIT_DELAY_MS = 500

local levelUpEvent = nil
local splitEvent = nil
local recentEntry = nil
local view = "entries"

local function contents()
    return playerGuideWindow and playerGuideWindow:getChildById("contentsPanel")
end

local function child(id)
    local panel = contents()
    return panel and panel:recursiveGetChildById(id)
end

-- spells of the vocation with a level in (fromLevel, toLevel]
function getNewSpells(vocation, fromLevel, toLevel)
    local result = {}
    local list = SpellInfo and SpellInfo["Default"] or {}
    for _, info in pairs(list) do
        local level = tonumber(info.level) or 0
        if level > fromLevel and level <= toLevel then
            local vocations = info.vocations or {}
            if #vocations == 0 or table.contains(vocations, vocation) then
                result[#result + 1] = info
            end
        end
    end
    table.sort(result, function(a, b)
        if a.level ~= b.level then
            return a.level < b.level
        end
        return a.name < b.name
    end)
    return result
end

-- "Newly available" (learnt, 0x2E) and "New learnable" (not learnt yet). Without a 0x2E list all count as available.
function splitSpells(spells)
    local auto, manual = {}, {}
    for _, info in ipairs(spells) do
        local unlocked = Spells and Spells.isUnlocked and Spells.isUnlocked(info)
        if unlocked == false then
            manual[#manual + 1] = info
        else
            auto[#auto + 1] = info
        end
    end
    return auto, manual
end

local function fillSpellList(list, spells)
    list:destroyChildren()
    for _, info in ipairs(spells) do
        local row = g_ui.createWidget("PlayerGuideSpellRow", list)
        local icon = row:getChildById("icon")
        icon:setImageSource(SpelllistSettings["Default"].iconFile)
        icon:setImageClip(Spells.getImageClip(info.clientId, "Default"))
        row:getChildById("name"):setText(info.name)
    end
end

local function setVisible(ids, visible)
    for _, id in ipairs(ids) do
        local widget = child(id)
        if widget then
            widget:setVisible(visible)
        end
    end
end

local LEVEL_IDS = { "levelUpImage", "autoSeparator", "autoTitle", "autoList", "manualTitle", "manualList" }
local MILESTONE_IDS = { "milestoneView" }
local ENTRY_IDS = { "recentTitle", "recentButton", "previousSeparator", "previousTitle", "previousList" }

-- the milestone view takes the whole height of the widget
local function fitMilestoneView()
    local panel = contents()
    if panel and view == "milestone" then
        child("milestoneView"):setHeight(panel:getHeight() - panel:getPaddingTop() - panel:getPaddingBottom())
    end
end

local function showMilestone(level)
    view = "milestone"
    setVisible(LEVEL_IDS, false)
    setVisible(ENTRY_IDS, false)
    setVisible(MILESTONE_IDS, true)
    fitMilestoneView()
    local button = child("milestoneButton")
    button:setText(tr(Milestones[level].name))
    button.onClick = function()
        showMilestoneDialog(level)
        confirmMilestone(level)
        refreshView()
    end
end

local function showEntries()
    view = "entries"
    setVisible(LEVEL_IDS, false)
    setVisible(MILESTONE_IDS, false)
    local player = g_game.getLocalPlayer()
    local compendium = modules.game_compendium
    local entries = player and compendium and compendium.getUnlockedGuides and
        compendium.getUnlockedGuides(player:getLevel()) or {}
    recentEntry = table.remove(entries, 1)
    local hasRecent = recentEntry ~= nil
    local hasPrevious = #entries > 0
    setVisible({ "recentTitle", "recentButton" }, hasRecent)
    setVisible({ "previousSeparator", "previousTitle", "previousList" }, hasPrevious)
    if hasRecent then
        child("recentButton"):setText(recentEntry.header)
    end
    local list = child("previousList")
    if list then
        list:destroyChildren()
        for _, entry in ipairs(entries) do
            local button = g_ui.createWidget("TibiaButton", list)
            button:setText(entry.header)
            button:setTextAlign(AlignLeftCenter)
            button:setTextOffset({ x = 5, y = 1 })
            button:setMarginLeft(5)
            button:setMarginRight(5)
            button.onClick = function()
                showUnlockedEntry(entry)
            end
        end
    end
end

-- the level-up view runs its 15 s, then a pending milestone, then the unlocked entries
function refreshView()
    if not playerGuideWindow or levelUpEvent then
        return
    end
    local player = g_game.getLocalPlayer()
    local level = getPendingMilestone(player and player:getLevel() or 0)
    if level then
        showMilestone(level)
    else
        showEntries()
    end
end

function showLevelUp(level, spells)
    if not playerGuideWindow then
        return
    end
    view = "levelup"
    setVisible(ENTRY_IDS, false)
    setVisible(MILESTONE_IDS, false)
    local auto, manual = splitSpells(spells or {})
    local image = child("levelUpImage")
    image:setVisible(true)
    -- without spells the picture is centred in the widget
    image:setMarginTop(#auto > 0 and 15 or math.max(15, math.floor((contents():getHeight() - 75) / 2)))
    child("levelUpLevel"):setText(tostring(level))
    setVisible({ "autoSeparator", "autoTitle", "autoList" }, #auto > 0)
    setVisible({ "manualTitle", "manualList" }, #manual > 0)
    fillSpellList(child("autoList"), auto)
    fillSpellList(child("manualList"), manual)

    if levelUpEvent then
        removeEvent(levelUpEvent)
    end
    levelUpEvent = scheduleEvent(function()
        levelUpEvent = nil
        refreshView()
    end, LEVEL_UP_MS)
end

function getView()
    return view
end

-- the choice of the player to keep the widget open or closed, nil while there is none
local function savedWindow()
    local settings = g_settings.getNode("CharMiniWindows")
    local char = g_game.getCharacterName()
    return settings and settings[char] and settings[char][playerGuideWindow:getId()]
end

-- the official widget starts open, ours closed: a milestone opens it unless the player already opened or closed it
local function openForMilestone()
    if playerGuideWindow and not savedWindow() and playerGuideButton and not playerGuideButton:isOn() then
        toggle()
    end
end

function onLevelChange(localPlayer, level, levelPercent, oldLevel)
    if not localPlayer or not localPlayer:isLocalPlayer() then
        return
    end
    -- ASSUMED(15.40): the level received at the login counts too, as any change of the level
    if registerMilestone(level) then
        openForMilestone()
    end
    if level ~= oldLevel then
        refreshView()
    end
    oldLevel = tonumber(oldLevel) or 0
    -- the first value after the login is not a level up
    if oldLevel <= 0 or level <= oldLevel then
        return
    end
    local vocation = translateVocation(localPlayer:getVocation())
    local spells = getNewSpells(vocation, oldLevel, level)
    if splitEvent then
        removeEvent(splitEvent)
    end
    splitEvent = scheduleEvent(function()
        splitEvent = nil
        showLevelUp(level, spells)
    end, SPLIT_DELAY_MS)
end

function showUnlockedEntry(entry)
    local compendium = modules.game_compendium
    if compendium and compendium.showEntry then
        compendium.showEntry(entry.newsEntryID)
    end
end

function showLatestUnlockedEntry()
    if recentEntry then
        showUnlockedEntry(recentEntry)
    end
end

-- --------------------------------------------------------------------- window and button

function onMiniWindowOpen()
    if playerGuideButton then
        playerGuideButton:setOn(true)
        playerGuideButton:setTooltip(tr("Close Player Guide widget"))
    end
end

function onMiniWindowClose()
    if playerGuideButton then
        playerGuideButton:setOn(false)
        playerGuideButton:setTooltip(tr("Open Player Guide widget"))
    end
end

function toggle()
    if not playerGuideWindow then
        return
    end
    if playerGuideButton and playerGuideButton:isOn() then
        playerGuideWindow:close()
    else
        if not playerGuideWindow:getParent() then
            local panel = modules.game_interface.findContentPanelAvailable(playerGuideWindow,
                playerGuideWindow:getMinimumHeight())
            if not panel then
                return
            end
            panel:addChild(playerGuideWindow)
        end
        playerGuideWindow:open()
    end
end

-- TibiaButton with imageSource icon-playerguidewidget-button (14x13) on the button bar
local function createButton()
    if playerGuideButton or not modules.game_mainpanel or not modules.game_mainpanel.addToggleButton then
        return
    end
    playerGuideButton = modules.game_mainpanel.addToggleButton("playerGuideButton", tr("Open Player Guide widget"),
        "/images/options/button_empty", toggle)
    local icon = g_ui.createWidget("UIWidget", playerGuideButton)
    icon:setId("playerGuideIcon")
    icon:setImageSource("/game_playerguide/images/icon-playerguidewidget-button")
    icon:setSize({ width = 14, height = 13 })
    icon:addAnchor(AnchorHorizontalCenter, "parent", AnchorHorizontalCenter)
    icon:addAnchor(AnchorVerticalCenter, "parent", AnchorVerticalCenter)
    icon:setPhantom(true)
    playerGuideButton:setOn(false)
end

function online()
    createButton()
    local saved = savedWindow()
    playerGuideWindow:setupOnStart()
    -- closed until the player opens it the first time
    if not saved then
        playerGuideWindow:close(true)
    end
    if playerGuideWindow:isVisible() and playerGuideButton then
        onMiniWindowOpen()
    end
    refreshView()
end

function offline()
    if levelUpEvent then
        removeEvent(levelUpEvent)
        levelUpEvent = nil
    end
    if splitEvent then
        removeEvent(splitEvent)
        splitEvent = nil
    end
    view = "entries"
    closeMilestoneDialog()
end

function init()
    installPlayerGuideTranslations()
    playerGuideWindow = g_ui.loadUI("playerguide")
    playerGuideWindow:setContentMinimumHeight(200)
    playerGuideWindow:setup()
    contents().onGeometryChange = function(_, oldRect, newRect)
        if oldRect.height ~= newRect.height then
            addEvent(fitMilestoneView)
        end
    end

    connect(g_game, { onGameStart = online, onGameEnd = offline })
    connect(LocalPlayer, { onLevelChange = onLevelChange })
    if g_game.isOnline() then
        online()
    end
end

function terminate()
    disconnect(g_game, { onGameStart = online, onGameEnd = offline })
    disconnect(LocalPlayer, { onLevelChange = onLevelChange })
    offline()
    if playerGuideButton then
        playerGuideButton:destroy()
        playerGuideButton = nil
    end
    if playerGuideWindow then
        playerGuideWindow:destroy()
        playerGuideWindow = nil
    end
end

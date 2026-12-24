questLogController = Controller:new()

-- @ todo
-- test tracker onUpdateQuestTracker
-- test 14.10
-- questLogController:bindKeyPress('Down' // 'up') focusNextChild // focusPreviousChild
-- PopMenu Miniwindows "Remove completed quests // Automatically track new quests // Automatically untrack completed quests"

-- @  windows
local trackerMiniWindow = nil
local questLogButton = nil
local buttonQuestLogTrackerButton = nil

-- @widgets
local UICheckBox = {
    showComplete = nil,
    showShidden = nil,
    showInQuestTracker = nil
}

local UIlabel = {
    numberQuestComplete = nil,
    numberQuestHidden = nil
}

local UITextList = {
    questLogList = nil,
    questLogLine = nil,
    questLogInfo = nil
}

local UITextEdit = {
    search = nil
}

-- variable
local settings = {}
local namePlayer = ""
local currentQuestId = nil  -- Track the currently selected quest ID
local missionToQuestMap = {} -- Map missionId to questId for navigation
local isNavigating = false   -- Flag to prevent checkbox events during navigation
local isUpdatingCheckbox = false  -- Flag to prevent recursive checkbox events
local isReceivingQuestTracker = false -- Prevent stale local cache from being sent while applying server tracker data
local questTrackerSettingsLoaded = false
-- Limite de missoes rastreadas: o 0xD0 do servidor manda as vagas restantes; limite = vagas + rastreadas
-- (5 free / 20 premium). nil enquanto o servidor nao mandou: nao bloqueia.
local trackLimit = nil
local saveTimer = nil
local questLogCache = {
    items = {},
    completed = 0,
    hidden = 0,
    visible = 0
}

-- const
-- row colours live in styles/game_questlog.otui (QuestLogLabel): even rows are "on", the chosen row "checked"
local file = "/settings/questtracking.json"
local settingsDirectory = "/settings/"

--[[=================================================
=               Local Functions                     =
=================================================== ]] --

local function isIdInTracker(key, id)
    if not settings[key] then
        return false
    end
    return table.findbyfield(settings[key], 1, tonumber(id)) ~= nil
end

-- Missao selecionada: a focada pelo mouse ou a marcada (a primeira e marcada por codigo ao abrir a quest).
local function getSelectedMission()
    local list = UITextList.questLogLine
    if not list then
        return nil
    end
    local focused = list:getFocusedChild()
    if focused then
        return focused
    end
    for _, child in ipairs(list:getChildren()) do
        if child:isChecked() then
            return child
        end
    end
    return nil
end

local function canTrackMoreMissions()
    if not trackLimit then
        return true
    end
    local tracked = settings[namePlayer] and #settings[namePlayer] or 0
    return tracked < trackLimit
end

-- Como o QML (QuestlogDialog): o checkbox fica ativo se ha vaga ou se a missao ja esta rastreada; desativado,
-- aparece o "i" com iteminfo_maximum_number_of_tracked_items.
local function refreshTrackLimitState()
    local checkbox = UICheckBox.showInQuestTracker
    if not checkbox then
        return
    end
    local hasSelection = getSelectedMission() ~= nil
    local enabled = hasSelection and (checkbox:isChecked() or canTrackMoreMissions())
    checkbox:setEnabled(enabled)
    local help = checkbox:getParent() and checkbox:getParent():getChildById('trackLimitHelp')
    if help then
        help:setVisible(not enabled and UITextList.questLogLine ~= nil and UITextList.questLogLine:hasChildren())
    end
end

local function addUniqueIdQuest(key, questId, missionId, missionName, missionDescription, questName)
    if not settings[key] then
        settings[key] = {}
    end

    if not isIdInTracker(key, missionId) then
        table.insert(settings[key],
            {tonumber(missionId), missionName, missionDescription or missionName, tonumber(questId), questName})
    end
end

local function removeNumber(key, id)
    if settings[key] then
        table.remove_if(settings[key], function(_, v)
            return v[1] == tonumber(id)
        end)
    end
end

local function load()
    if g_resources.fileExists(file) then
        local status, result = pcall(function()
            return json.decode(g_resources.readFileContents(file))
        end)
        if not status then
            return g_logger.error(
                "Error while reading profiles file. To fix this problem you can delete storage.json. Details: " ..
                    result)
        end
        return result or {}
    end
end

local function ensureQuestTrackerState()

    if not namePlayer or namePlayer == "" then
        local characterName = g_game.getCharacterName()
        if not characterName or characterName == "" then
            return false
        end

        namePlayer = characterName:lower()
    end

    if not questTrackerSettingsLoaded then
        settings = load() or {}
        questTrackerSettingsLoaded = true

        g_logger.debug(string.format(
            "[QuestTracker] loaded local cache player=%s missions=%d autoTrack=%s autoUntrack=%s",
            namePlayer,
            settings[namePlayer] and #settings[namePlayer] or 0,
            settings.autoTrackNewQuests == true and "true" or "false",
            settings.autoUntrackCompleted == true and "true" or "false"
        ))
    end

    if settings.autoTrackNewQuests == nil then
        settings.autoTrackNewQuests = false
    end
    if settings.autoUntrackCompleted == nil then
        settings.autoUntrackCompleted = false
    end
    if not settings[namePlayer] then
        settings[namePlayer] = {}
    end

    return true
end

local function save()
    if not namePlayer or namePlayer == "" then
        g_logger.debug("[QuestTracker] skipped local cache save without player name")
        return false
    end

    local status, result = pcall(function()
        return json.encode(settings, 2)
    end)
    if not status then
        g_logger.error("Error while saving quest tracker settings. Data won't be saved. Details: " .. result)
        return false
    end
    if result:len() > 100 * 1024 * 1024 then
        g_logger.error("Something went wrong, quest tracker settings file is above 100MB, won't be saved")
        return false
    end

    if not g_resources.directoryExists(settingsDirectory) then
        g_resources.makeDir(settingsDirectory)
    end
    
    local writeStatus, writeResult = pcall(function()
        return g_resources.writeFileContents(file, result)
    end)
    
    if not writeStatus then
        g_logger.error("Could not save quest tracker settings: " .. tostring(writeResult))
        return false
    end

    if not writeResult then
        g_logger.error("Could not save quest tracker settings: writeFileContents returned false")
        return false
    end

    g_logger.debug(string.format(
        "[QuestTracker] saved local cache player=%s missions=%d autoTrack=%s autoUntrack=%s",
        namePlayer or "",
        namePlayer and settings[namePlayer] and #settings[namePlayer] or 0,
        settings.autoTrackNewQuests == true and "true" or "false",
        settings.autoUntrackCompleted == true and "true" or "false"
    ))

    return true
end

local function deferredSave()
    if saveTimer then
        saveTimer:cancel()
    end

    saveTimer = scheduleEvent(function()
        saveTimer = nil
        save()
    end, 500)
end

-- Hidden and pinned quest lines, by quest id, kept per character in questtracking.json (settings.questLogFlags).
-- ASSUMED(15.40): the official client keeps them across 0xF0 refreshes and sessions
-- (QuestlogDialog.qml: model.isHidden / model.isPinned, controller.setHidden / setPinned).
local function getQuestFlags()
    if not ensureQuestTrackerState() then
        return nil
    end
    if type(settings.questLogFlags) ~= "table" then
        settings.questLogFlags = {}
    end
    local flags = settings.questLogFlags[namePlayer]
    if type(flags) ~= "table" then
        flags = {}
        settings.questLogFlags[namePlayer] = flags
    end
    if type(flags.hidden) ~= "table" then
        flags.hidden = {}
    end
    if type(flags.pinned) ~= "table" then
        flags.pinned = {}
    end
    return flags
end

function hasQuestFlag(kind, questId)
    local flags = getQuestFlags()
    return flags ~= nil and table.find(flags[kind], tonumber(questId)) ~= nil
end

local function setQuestFlag(kind, questId, value)
    local flags = getQuestFlags()
    local id = tonumber(questId)
    if not flags or not id then
        return
    end
    while table.find(flags[kind], id) do
        table.removevalue(flags[kind], id)
    end
    if value then
        table.insert(flags[kind], id)
    end
    deferredSave()
end

local sortFunctions = {
    ["Sort by Name (A-Z)"] = function(a, b)
        return a:getText() < b:getText()
    end,
    ["Sort by Name (Z-A)"] = function(a, b)
        return a:getText() > b:getText()
    end,
    ["Completed on Top"] = function(a, b)
        local aCompleted = a.isComplete or false
        local bCompleted = b.isComplete or false

        if aCompleted and not bCompleted then
            return true
        elseif not aCompleted and bCompleted then
            return false
        else
            return a:getText() < b:getText()
        end
    end,
    ["Completed on Bottom"] = function(a, b)
        local aCompleted = a.isComplete or false
        local bCompleted = b.isComplete or false

        if aCompleted and not bCompleted then
            return false
        elseif not aCompleted and bCompleted then
            return true
        else
            return a:getText() < b:getText()
        end
    end
}

-- QUEST_TRACKER_ADD / QUEST_TRACKER_REMOVE of the official client: the player changed what is tracked
local trackedCount = 0
local function playTrackerSound(count)
    if g_sounds and count ~= trackedCount then
        g_sounds.playUiSoundById(count > trackedCount and ClientSounds.QuestTrackerAdd or ClientSounds.QuestTrackerRemove)
    end
    trackedCount = count
end

local function sendQuestTracker(listToMap)
    if not ensureQuestTrackerState() then
        g_logger.debug("[QuestTracker] skipped 0xD0 send before local cache was loaded")
        return
    end

    local missionIds = {}
    local added = {}

    for _, entry in ipairs(listToMap or {}) do
        local missionId = tonumber(entry[1])
        if missionId and not added[missionId] then
            missionIds[#missionIds + 1] = missionId
            added[missionId] = true

            if #missionIds >= 255 then
                break
            end
        end
    end

    g_logger.debug(string.format(
        "[QuestTracker] sending 0xD0 payload count=%d autoTrack=%s autoUntrack=%s",
        #missionIds,
        settings.autoTrackNewQuests == true and "true" or "false",
        settings.autoUntrackCompleted == true and "true" or "false"
    ))

    g_game.sendRequestTrackerQuestLog(
        missionIds,
        settings.autoTrackNewQuests == true,
        settings.autoUntrackCompleted == true
    )
    playTrackerSound(#missionIds)
end

local function isCompletedMissionText(text)
    return text ~= nil and string.find(string.lower(text), "%(completed%)") ~= nil
end

-- quest lines pinned in the tracker: shown at the top. ASSUMED(15.40): kept for the session only (the official
-- model has isPinned; where it is saved was not found)
local pinnedQuestLines = {}

-- pinned quest lines first, the rest in the order they were tracked
local function sortTrackerRows()
    if not trackerMiniWindow then
        return
    end
    local list = trackerMiniWindow.contentsPanel.list
    local pinned, others = {}, {}
    for _, row in ipairs(list:getChildren()) do
        table.insert(row:isPinned() and pinned or others, row)
    end
    local index = 1
    for _, group in ipairs({ pinned, others }) do
        for _, row in ipairs(group) do
            list:moveChildToIndex(row, index)
            index = index + 1
        end
    end
    for _, row in ipairs(list:getChildren()) do
        row:refreshSeparator()
    end
end

local onQuestTrackerRowPress
local showTrackedInQuestLog

-- one tracked mission: a TibiaQuestTrackerRow (data/styles/components/questtrackerrow.otui)
local function createTrackerRow(missionId)
    local row = g_ui.createWidget('TibiaQuestTrackerRow', trackerMiniWindow.contentsPanel.list)
    row:setId(tostring(missionId))
    row.onMousePress = function(widget, mousePos, mouseButton)
        return onQuestTrackerRowPress(widget, mousePos, mouseButton)
    end
    row.onDoubleClick = function(widget)
        showTrackedInQuestLog(widget)
        return true
    end
    row.onPinnedChanged = function(widget, pinned)
        local questId = tonumber(widget.questId) or 0
        pinnedQuestLines[questId] = pinned or nil
        for _, other in ipairs(trackerMiniWindow.contentsPanel.list:getChildren()) do
            if (tonumber(other.questId) or 0) == questId then
                other:setPinned(pinned)
            end
        end
        sortTrackerRows()
    end
    return row
end

-- quest name, mission name (check mark when completed) and description of one mission
local function fillTrackerLabel(label, questName, missionName, description)
    label:setQuest(questName or '')
    local completed = isCompletedMissionText(missionName)
    local name = tostring(missionName or ''):gsub('%s*%([Cc]ompleted%)', '')
    label:setMission(name, completed)
    label:setDescription(description or missionName or '')
    label:setPinned(pinnedQuestLines[tonumber(label.questId) or 0] == true)
end

local function rebuildTrackerFromSettings()
    if not trackerMiniWindow or not settings[namePlayer] then
        return
    end
    
    trackerMiniWindow.contentsPanel.list:destroyChildren()
    
    for i, entry in ipairs(settings[namePlayer]) do
        local missionId, missionName, missionDescription, questId, questName = unpack(entry)
        
        if not questId or questId == 0 then
            questId = missionToQuestMap[tonumber(missionId)] or 0
        end
        
        local trackerLabel = createTrackerRow(missionId)
        trackerLabel.questId = questId
        trackerLabel.missionId = missionId
        fillTrackerLabel(trackerLabel, questName, missionName, missionDescription)
    end
end

local function findQuestIdForMission(missionId)
    -- Try to find the questId by looking through all quest items and their missions
    if not UITextList.questLogList then
        return nil
    end
    
    for i = 1, UITextList.questLogList:getChildCount() do
        local questItem = UITextList.questLogList:getChildByIndex(i)
        local questId = questItem:getId()
        
        -- We'd need to request each quest line to check, but that would be too expensive
        -- For now, return nil and rely on server data
    end
    
    return nil
end

local function debugTrackerLabels()
    if not trackerMiniWindow or not trackerMiniWindow.contentsPanel or not trackerMiniWindow.contentsPanel.list then
        return
    end
    
    local childCount = trackerMiniWindow.contentsPanel.list:getChildCount()
    
    for i = 1, childCount do
        local child = trackerMiniWindow.contentsPanel.list:getChildByIndex(i)
        local questId = child.questId
        local missionId = child.missionId
        local widgetId = child:getId()
        local description = child.description:getText()
    end
end

local function destroyWindows(windows)
    if type(windows) == "table" then
        for _, window in pairs(windows) do
            if window and not window:isDestroyed() then
                window:destroy()
            end
        end
    else
        if windows and not windows:isDestroyed() then
            windows:destroy()
        end
    end
    return nil
end

local function resetItemCategorySelection(list)
    for _, child in pairs(list:getChildren()) do
        child:setChecked(false)
        if child.iconShow then
            child.iconShow:setVisible(child.isHiddenQuestLog)
        end
        if child.iconPin then
            child.iconPin:setVisible(child.isPinned)
        end
    end
end

local function createQuestItem(parent, id, text, alternate, icon)
    local item = g_ui.createWidget("QuestLogLabel", parent)
    item:setId(id)
    item:setText(text)
    item:setOn(alternate)
    item:setPhantom(false)
    item:setFocusable(true)
    item.isPinned = false
    item.isComplete = false
    if icon then
        item:setIcon(icon)
    end
    if parent == UITextList.questLogList then
        table.insert(questLogCache.items, item)
        if icon ~= "" then
            item.isComplete = true
            questLogCache.completed = questLogCache.completed + 1
        end
    end
    return item
end

local function updateQuestCounter()
    UIlabel.numberQuestComplete:setText(questLogCache.completed)
    UIlabel.numberQuestHidden:setText(questLogCache.hidden)
end

local function recolorVisibleItems()
    local visibleIndex = 0

    for _, item in pairs(questLogCache.items) do
        if item:isVisible() then
            visibleIndex = visibleIndex + 1
            item:setOn(visibleIndex % 2 == 0)
        end
    end
end

local function sortQuestList(questList, sortOrder)
    questLogController.currentSortOrder = sortOrder
    local pinnedItems = {}
    local regularItems = {}
    for _, child in pairs(questLogCache.items) do
        if child.isPinned then
            table.insert(pinnedItems, child)
        else
            table.insert(regularItems, child)
        end
    end
    local sortFunc = sortFunctions[sortOrder]
    if sortFunc then
        table.sort(regularItems, sortFunc)
    end
    questLogCache.items = {}
    local index = 1
    for _, item in ipairs(pinnedItems) do
        questList:moveChildToIndex(item, index)
        table.insert(questLogCache.items, item)
        index = index + 1
    end
    for _, item in ipairs(regularItems) do
        questList:moveChildToIndex(item, index)
        table.insert(questLogCache.items, item)
        index = index + 1
    end
    recolorVisibleItems()
    updateQuestCounter()
end


local function refreshQuestIconTooltips(item)
    item.iconShow:setTooltip(item.isHiddenQuestLog and tr('Always show this quest line in this list.') or
        tr('Hide this quest line from this list.'))
    item.iconPin:setTooltip(item.isPinned and tr('Remove pin from this quest line.') or
        tr('Pin this quest line to always show it at the top of the list.'))
end

local selectedQuestId

local function clearQuestSelection()
    selectedQuestId = nil
    UITextList.questLogLine:destroyChildren()
    UITextList.questLogInfo:setText('')
    questLogController.ui.panelQuestLineSelected:setText(tr('No quest line selected'))
    refreshTrackLimitState()
end

-- the chosen quest line stays chosen when the list changes; once it is no longer listed, the first one takes its place
local function ensureQuestSelection()
    if not questLogController.ui:isVisible() then
        return
    end
    local target
    for _, item in ipairs(questLogCache.items) do
        if item:isVisible() then
            if item:getId() == selectedQuestId then
                target = item
                break
            end
            target = target or item
        end
    end
    if not target then
        clearQuestSelection()
    elseif not target:isChecked() then
        target:onClick()
    end
end

local function setupQuestItemClickHandler(item, isQuestList)
    function item:onClick()
        local list = isQuestList and UITextList.questLogList or UITextList.questLogLine
        resetItemCategorySelection(list)
        self:setChecked(true)
        if isQuestList then
            selectedQuestId = self:getId()
            g_game.requestQuestLine(self:getId())
            self.iconShow:setVisible(true)
            self.iconPin:setVisible(true)
            questLogController.ui.panelQuestLineSelected:setText(self:getText())
        else
            UITextList.questLogInfo:setText(self.description)
            -- Update the tracker checkbox state for the selected mission (but not during navigation)
            if not isNavigating then
                local playerName = namePlayer or g_game.getCharacterName():lower()
                local missionId = tonumber(self:getId())
                
                -- Simple check: is this specific mission ID in our tracked list?
                local isThisMissionTracked = false
                if settings[playerName] and settings[playerName] then
                    for _, entry in ipairs(settings[playerName]) do
                        if entry[1] == missionId then
                            isThisMissionTracked = true
                            break
                        end
                    end
                end
                
                -- Set checkbox state WITHOUT triggering events
                isUpdatingCheckbox = true
                UICheckBox.showInQuestTracker:setChecked(isThisMissionTracked)
                isUpdatingCheckbox = false
                refreshTrackLimitState()
            else
                -- Skipping checkbox update during navigation
            end
        end
    end

    if isQuestList then
        function item.iconPin:onClick(mousePos)
            local parent = self:getParent()
            if not parent:isChecked() then
                parent:onClick()
            end
            parent.isPinned = not parent.isPinned
            refreshQuestIconTooltips(parent)
            setQuestFlag("pinned", parent:getId(), parent.isPinned)
            if parent.isPinned then
                self:setOn(true)
                local list = UITextList.questLogList
                list:removeChild(parent)
                list:insertChild(1, parent)

                table.removevalue(questLogCache.items, parent)
                table.insert(questLogCache.items, 1, parent)
                recolorVisibleItems()
            else
                self:setOn(false)
                sortQuestList(UITextList.questLogList, questLogController.currentSortOrder or "Sort by Name (A-Z)")
            end
            return true
        end

        function item.iconShow:onClick(mousePos, mouseButton)
            local parent = self:getParent()
            if not parent:isChecked() then
                parent:onClick()
            end
            parent.isHiddenQuestLog = not parent.isHiddenQuestLog
            refreshQuestIconTooltips(parent)
            setQuestFlag("hidden", parent:getId(), parent.isHiddenQuestLog)
            questLogCache.hidden = questLogCache.hidden + (parent.isHiddenQuestLog and 1 or -1)
            self:setIcon(parent.isHiddenQuestLog and '/game_questlog/images/icon-show-small-off' or
                '/game_questlog/images/icon-show-small-on')
            -- the filters (search, show completed, show hidden) decide what stays visible
            filterQuestList()
            if parent.iconShow then
                parent.iconShow:setVisible(parent.isHiddenQuestLog or parent:isChecked())
            end
            if parent.iconPin then
                parent.iconPin:setVisible(parent.isPinned or parent:isChecked())
            end
            updateQuestCounter()
            return true
        end
    end
end

--[[=================================================
=                        Windows                     =
=================================================== ]] --
local function hide()
    if not questLogController.ui then
        return
    end
    questLogController.ui:hide()
    if questLogButton then
        questLogButton:setOn(false)
    end
end

function show()
    if not questLogController.ui then
        return
    end
    g_game.requestQuestLog()
    questLogController.ui:show()
    questLogController.ui:raise()
    questLogController.ui:focus()
    if questLogButton then
        questLogButton:setOn(true)
    end
end

local function toggle()
    if not questLogController.ui then
        return
    end
    if UIDialogStack.bringToFront(questLogController.ui) then
        return
    end
    if questLogController.ui:isVisible() then
        return hide()
    end
    show()
end

local function toggleTracker()
    if trackerMiniWindow:isVisible() then
        trackerMiniWindow:close()
    else
        if not trackerMiniWindow:getParent() then
            local panel = modules.game_interface
                              .findContentPanelAvailable(trackerMiniWindow, trackerMiniWindow:getMinimumHeight())
            if not panel then
                return
            end
            panel:addChild(trackerMiniWindow)
        end
        trackerMiniWindow:open()
    end
end
--[[=================================================
=                        miniWindows                     =
=================================================== ]] --
function onOpenTracker()
    if buttonQuestLogTrackerButton then
        buttonQuestLogTrackerButton:setOn(true)
    end
end

function onCloseTracker()
    if buttonQuestLogTrackerButton then
        buttonQuestLogTrackerButton:setOn(false)
    end
end

local function ensureQuestTrackerButton()
    if buttonQuestLogTrackerButton then
        return
    end

    buttonQuestLogTrackerButton = modules.game_mainpanel.addToggleButton("QuestLogTracker",
        tr("Open QuestLog Tracker"), "/images/options/button_questlog_tracker", function()
            questLogController:toggleMiniWindowsTracker()
        end, false, 1001)
end

local function createQuestTracker()
    if trackerMiniWindow then
        return
    end
    trackerMiniWindow = g_ui.createWidget('QuestLogTracker')
    
    -- Set up the miniwindow title and icon
    trackerMiniWindow:setTranslatedCaption('Quest Tracker', 'Quests')
    
    local iconWidget = trackerMiniWindow:getChildById('miniwindowIcon')
    if iconWidget then
        iconWidget:setImageSource('/images/topbuttons/icon-questtracker-widget')
    end
    
    -- header (questtrackerwidget.qml): "Add Quest", menu, minimize, close (header-buttons in game_questlog.otui)
    local contextMenuButton = trackerMiniWindow:getChildById('contextMenuButton')
    local additionalButton = trackerMiniWindow:getChildById('additionalButton')
    contextMenuButton:setTooltip(tr('Click here to configure the Quest Tracker.'))
    additionalButton:setTooltip(tr('Add Quest'))

    -- Set up contextMenuButton click handler (moved from menuButton)
    if contextMenuButton then
        contextMenuButton.onClick = function(widget, mousePos)
            local menu = g_ui.createWidget('PopupMenu')
            menu:setGameMenu(true)
            menu:addOption(tr('Remove all quests'), function()
                if settings[namePlayer] then
                    -- Store the mission IDs that are being removed for checkbox updates
                    local removedMissionIds = {}
                    for _, entry in ipairs(settings[namePlayer]) do
                        local missionId = entry[1]
                        table.insert(removedMissionIds, missionId)
                    end
                    
                    -- Clear the settings and mapping
                    table.clear(settings[namePlayer])
                    table.clear(missionToQuestMap)  -- Clear the mapping as well
                    save()
                    sendQuestTracker(settings[namePlayer])
                    
                    -- Clear the tracker display
                    trackerMiniWindow.contentsPanel.list:destroyChildren()
                    
                    -- Update the checkbox in Quest Log window if it's open and a mission is selected
                    if questLogController.ui and questLogController.ui:isVisible() then
                        if UITextList.questLogLine and UITextList.questLogLine:hasChildren() then
                            -- Update checkbox for any currently selected mission
                            if UITextList.questLogLine:getFocusedChild() then
                                local currentMissionId = tonumber(UITextList.questLogLine:getFocusedChild():getId())
                                isUpdatingCheckbox = true
                                UICheckBox.showInQuestTracker:setChecked(false)
                                isUpdatingCheckbox = false
                            end
                            
                            -- Force refresh of checkbox state for all visible missions
                            -- This ensures that when user navigates to other missions, they show correct state
                        end
                    end
                    
                    -- Update layouts
                    trackerMiniWindow.contentsPanel.list:getLayout():enableUpdates()
                    trackerMiniWindow.contentsPanel.list:getLayout():update()
                end
            end)
            menu:addOption(tr('Remove completed quests'), function()
                if not settings[namePlayer] then
                    return
                end

                local removedMissionIds = {}

                for i = #settings[namePlayer], 1, -1 do
                    local missionId, missionName, missionDescription = unpack(settings[namePlayer][i])
                    local trackerLabel = trackerMiniWindow.contentsPanel.list:getChildById(tostring(missionId))
                    local trackerText = trackerLabel and trackerLabel.description and trackerLabel.description:getText() or nil

                    if isCompletedMissionText(missionName) or isCompletedMissionText(missionDescription) or isCompletedMissionText(trackerText) then
                        removedMissionIds[#removedMissionIds + 1] = missionId
                        table.remove(settings[namePlayer], i)
                        missionToQuestMap[tonumber(missionId)] = nil

                        if trackerLabel then
                            trackerLabel:destroy()
                        end
                    end
                end

                if #removedMissionIds == 0 then
                    return
                end

                if questLogController.ui and questLogController.ui:isVisible() and UITextList.questLogLine and UITextList.questLogLine:hasChildren() then
                    local focusedChild = UITextList.questLogLine:getFocusedChild()
                    if focusedChild then
                        local currentMissionId = tonumber(focusedChild:getId())
                        for _, removedId in ipairs(removedMissionIds) do
                            if currentMissionId == removedId then
                                isUpdatingCheckbox = true
                                UICheckBox.showInQuestTracker:setChecked(false)
                                isUpdatingCheckbox = false
                                break
                            end
                        end
                    end
                end

                trackerMiniWindow.contentsPanel.list:getLayout():enableUpdates()
                trackerMiniWindow.contentsPanel.list:getLayout():update()

                save()
                sendQuestTracker(settings[namePlayer])
            end)
            menu:addSeparator()
            menu:addCheckBox(tr('Automatically track new quests'), settings.autoTrackNewQuests or false, function(widget, checked)
                settings.autoTrackNewQuests = checked
                save()
                sendQuestTracker(settings[namePlayer] or {})
            end)
            menu:addCheckBox(tr('Automatically untrack completed quests'), settings.autoUntrackCompleted or false, function(widget, checked)
                settings.autoUntrackCompleted = checked
                save()
                sendQuestTracker(settings[namePlayer] or {})
            end)

            menu:display(mousePos)
            return true
        end
    end
    
    -- "Add Quest" opens the Quest Log
    additionalButton.onClick = function()
        show()
        return true
    end
    
    trackerMiniWindow:setContentMinimumHeight(80)
    trackerMiniWindow:setup()
    
    -- Rebuild tracker from saved settings when first created
    if not isReceivingQuestTracker and settings[namePlayer] and #settings[namePlayer] > 0 then
        rebuildTrackerFromSettings()
    end
    trackerMiniWindow:close(true)
end

local function showQuestTracker()
    ensureQuestTrackerButton()
    createQuestTracker()
    toggleTracker()
end

--[[=================================================
=                      onParse                      =
=================================================== ]] --
local function onQuestLog(questList)
    UITextList.questLogList:destroyChildren()

    questLogCache = {
        items = {},
        completed = 0,
        hidden = 0,
        visible = #questList
    }

    local alternate = false
    for _, data in pairs(questList) do
        local id, questName, questCompleted = unpack(data)
        local icon = questCompleted and "/images/icons/icon-yes" or ""
        local itemCat = createQuestItem(UITextList.questLogList, id, questName, alternate, icon)
        setupQuestItemClickHandler(itemCat, true)
        -- a new 0xF0 keeps what the player hid or pinned
        itemCat.isHiddenQuestLog = hasQuestFlag("hidden", id)
        itemCat.isPinned = hasQuestFlag("pinned", id)
        if itemCat.isHiddenQuestLog then
            questLogCache.hidden = questLogCache.hidden + 1
            itemCat.iconShow:setIcon('/game_questlog/images/icon-show-small-off')
            itemCat.iconShow:setVisible(true)
        end
        if itemCat.isPinned then
            itemCat.iconPin:setOn(true)
            itemCat.iconPin:setVisible(true)
        end
        refreshQuestIconTooltips(itemCat)
        alternate = not alternate
    end
    -- keep the order and the filters the player chose
    sortQuestList(UITextList.questLogList, questLogController.currentSortOrder or "Sort by Name (A-Z)")
    filterQuestList()
    updateQuestCounter()
end

local function onQuestLine(questId, questMissions)
    currentQuestId = questId  -- Store the current quest ID
    UITextList.questLogLine:destroyChildren()
    
    -- Always start with checkbox unchecked when loading a new quest line
    isUpdatingCheckbox = true
    UICheckBox.showInQuestTracker:setChecked(false)
    isUpdatingCheckbox = false
    
    local alternate = false
    for _, data in pairs(questMissions) do
        local missionName, missionDescription, missionId = unpack(data)
        local itemCat = createQuestItem(UITextList.questLogLine, missionId, missionName, alternate)
        itemCat.description = missionDescription
        setupQuestItemClickHandler(itemCat, false)
        alternate = not alternate
    end
    
    -- Auto-select the first mission but prevent checkbox updates during this automatic selection
    if UITextList.questLogLine:hasChildren() then
        local firstChild = UITextList.questLogLine:getChildByIndex(1)
        if firstChild then
            -- Set navigation flag to prevent checkbox updates during automatic selection
            isNavigating = true
            firstChild:onClick()  -- This will show the mission description but won't update checkbox
            -- Reset navigation flag after a brief delay
            scheduleEvent(function()
                isNavigating = false
                refreshTrackLimitState()
            end, 100)
        end
    end
end

local function onQuestTracker(remainingQuests, missions)
    if not ensureQuestTrackerState() then
        return
    end

    trackLimit = (tonumber(remainingQuests) or 0) + (missions and #missions or 0)
    trackedCount = missions and #missions or 0

    if not trackerMiniWindow then
        isReceivingQuestTracker = true
        showQuestTracker()
        isReceivingQuestTracker = false
    end

    trackerMiniWindow.contentsPanel.list:destroyChildren()
    table.clear(settings[namePlayer])
    table.clear(missionToQuestMap)

    if not missions then
        save()
        return
    end

    for _, mission in ipairs(missions) do
        local questId, missionId, questName, missionName, missionDesc = unpack(mission)
        questId = tonumber(questId) or 0
        missionId = tonumber(missionId)

        if missionId then
            missionToQuestMap[missionId] = questId
            settings[namePlayer][#settings[namePlayer] + 1] =
                {missionId, missionName, missionDesc or missionName, questId, questName}

            local trackerLabel = createTrackerRow(missionId)
            trackerLabel.questId = questId
            trackerLabel.missionId = missionId
            fillTrackerLabel(trackerLabel, questName, missionName, missionDesc)
        end
    end

    deferredSave()
    refreshTrackLimitState()
end

local function onUpdateQuestTracker(questId, missionId, questName, missionName, missionDesc)
    if not ensureQuestTrackerState() then
        return
    end

    if not trackerMiniWindow then
        isReceivingQuestTracker = true
        showQuestTracker()
        isReceivingQuestTracker = false
    end

    questId = tonumber(questId) or 0
    missionId = tonumber(missionId)
    if not missionId then
        return
    end

    missionToQuestMap[missionId] = questId

    local trackerLabel = trackerMiniWindow.contentsPanel.list:getChildById(tostring(missionId))
    if not trackerLabel then
        trackerLabel = createTrackerRow(missionId)
    end

    trackerLabel.questId = questId
    trackerLabel.missionId = missionId
    fillTrackerLabel(trackerLabel, questName, missionName, missionDesc)
    -- questtrackerwidget.qml: a mission updated less than 5 s ago is white
    trackerLabel:highlight()

    local updated = false
    for i, entry in ipairs(settings[namePlayer]) do
        if entry[1] == missionId then
            settings[namePlayer][i] = {missionId, missionName, missionDesc or missionName, questId, questName}
            updated = true
            break
        end
    end

    if not updated then
        settings[namePlayer][#settings[namePlayer] + 1] =
            {missionId, missionName, missionDesc or missionName, questId, questName}
    end

    deferredSave()
end

--[[=================================================
=               onCall otui / html                  =
=================================================== ]] --
function filterQuestList(searchText)
    local showComplete = UICheckBox.showComplete:isChecked()
    local showHidden = UICheckBox.showShidden:isChecked()
    -- the checkboxes filter too, so keep whatever is typed in the search box
    local searchPattern = string.lower(searchText or UITextEdit.search:getText())
    questLogCache.visible = 0
    for _, child in pairs(questLogCache.items) do
        local isCompleted = child.isComplete
        local isHidden = child.isHiddenQuestLog
        local text = child:getText()
        local visible = true
        if text then
            visible = string.find(string.lower(text), searchPattern, 1, true) ~= nil
        end
        if not showComplete and isCompleted then
            visible = false
        end
        -- official: ticked, the hidden lines are listed together with the others
        if isHidden and not showHidden then
            visible = false
        end
        child:setVisible(visible)
        if visible then
            questLogCache.visible = questLogCache.visible + 1
        end
        if child.iconShow then
            child.iconShow:setVisible(child.isHiddenQuestLog or child:isChecked())
        end
    end
    recolorVisibleItems()
    ensureQuestSelection()
end

function questLogController:onCheckChangeQuestTracker(event)
    -- Ignore checkbox changes during navigation or when we're just updating the display
    if isNavigating then
        return
    end
    
    if isUpdatingCheckbox then
        return
    end

    if not ensureQuestTrackerState() then
        return
    end
    
    -- Make sure tracker window exists
    if not trackerMiniWindow then
        showQuestTracker()
        if not trackerMiniWindow then
            return
        end
    end
    
    -- Make sure we have a selected mission
    local focusedChild = getSelectedMission()
    if not focusedChild then
        return
    end
    local missionId = tonumber(focusedChild:getId())
    local missionName = focusedChild:getText()
    local missionDescription = focusedChild.description or missionName
    
    -- Make sure we have a valid currentQuestId
    if not currentQuestId or currentQuestId == 0 then
        if UITextList.questLogList and UITextList.questLogList:getFocusedChild() then
            currentQuestId = tonumber(UITextList.questLogList:getFocusedChild():getId())
        end
        
        if not currentQuestId or currentQuestId == 0 then
            return
        end
    end
    
    if event.checked and not isIdInTracker(namePlayer, missionId) and not canTrackMoreMissions() then
        isUpdatingCheckbox = true
        UICheckBox.showInQuestTracker:setChecked(false)
        isUpdatingCheckbox = false
        refreshTrackLimitState()
        return
    end

    if event.checked then
        -- User wants to TRACK this mission
        
        -- Update the mission to quest mapping
        missionToQuestMap[missionId] = currentQuestId
        
        -- Ensure tracker window is visible
        if not trackerMiniWindow:isVisible() then
            showQuestTracker()
        end
        
        -- Add to our settings
        local questItem = UITextList.questLogList:getChildById(tostring(currentQuestId))
        local questName = questItem and questItem:getText() or nil
        addUniqueIdQuest(namePlayer, currentQuestId, missionId, missionName, missionDescription, questName)
        
        -- Add to tracker display (if not already there)
        local existingLabel = trackerMiniWindow.contentsPanel.list:getChildById(tostring(missionId))
        if not existingLabel then
            local trackerLabel = createTrackerRow(missionId)
            trackerLabel.questId = currentQuestId
            trackerLabel.missionId = missionId
            fillTrackerLabel(trackerLabel, questName, missionName, missionDescription)
        else
            -- Update existing label
            existingLabel.questId = currentQuestId
            existingLabel.missionId = missionId
            fillTrackerLabel(existingLabel, questName, missionName, missionDescription)
        end
        
    else
        -- User wants to UNTRACK this mission
        
        -- Remove from our settings
        removeNumber(namePlayer, missionId)
        
        -- Remove from tracker display
        local trackerLabel = trackerMiniWindow.contentsPanel.list:getChildById(tostring(missionId))
        if trackerLabel then
            trackerLabel:destroy()
        end
        
        -- Remove from mapping
        missionToQuestMap[missionId] = nil
    end
    
    -- Send updated tracker state to server and save
    save()
    if settings[namePlayer] then
        sendQuestTracker(settings[namePlayer])
    end
end

function questLogController:onFilterQuestLog(event)
    if sortFunctions[event.text] then
        sortQuestList(UITextList.questLogList, event.text)
    end
end

function questLogController:close()
    hide()
end

function questLogController:toggleMiniWindowsTracker()
    if not trackerMiniWindow then
        showQuestTracker()
        return
    end
    if trackerMiniWindow:isVisible() then
        return trackerMiniWindow:close()
    end
    showQuestTracker()
end

function questLogController:filterQuestListShowComplete()
    filterQuestList()
end

function questLogController:filterQuestListShowHidden()
    filterQuestList()
end

function onSearchTextChange(text)
    if text and text:len() > 0 then
        filterQuestList(text)
    else
        filterQuestList()
    end
end

-- right click on a tracked mission: the official menu (quest_tracker_remove_tracked, quest_tracker_show_in_questlog)
onQuestTrackerRowPress = function(row, mousePos, mouseButton)
    if mouseButton ~= MouseRightButton then
        return false
    end
    local menu = g_ui.createWidget('PopupMenu')
    menu:setGameMenu(true)
    menu:addOption(tr('Remove'), function()
        local missionId = row:getId()
        removeNumber(namePlayer, missionId)
        save()
        if settings[namePlayer] then
            sendQuestTracker(settings[namePlayer])
        end
        row:destroy()
        
        -- Also remove from the mapping
        if missionToQuestMap[tonumber(missionId)] then
            missionToQuestMap[tonumber(missionId)] = nil
        end
        
        -- Update the checkbox in the quest log if that mission is currently selected
        if UITextList.questLogLine:hasChildren() and UITextList.questLogLine:getFocusedChild() then
            local currentId = UITextList.questLogLine:getFocusedChild():getId()
            if tostring(currentId) == tostring(missionId) then
                isUpdatingCheckbox = true
                UICheckBox.showInQuestTracker:setChecked(false)
                isUpdatingCheckbox = false
            end
        end
    end)
    menu:addOption(tr('Show in Quest Log'), function()
        showTrackedInQuestLog(row)
    end)
    menu:display(mousePos)
    return true
end

-- double click (or the menu): opens the Quest Log on the quest line and the mission of the row
showTrackedInQuestLog = function(trackerLabel)
    do
        local questId = trackerLabel.questId
        local missionId = trackerLabel.missionId
        
        -- Try to get questId from mapping if not available on the label
        if (not questId or questId == 0) and missionId then
            questId = missionToQuestMap[tonumber(missionId)]
            if questId then
                -- Update the label for future use
                trackerLabel.questId = questId
            end
        end
        
        local labelIndex = trackerLabel:getParent():getChildIndex(trackerLabel)
        
        -- Always open the Quest Log window
        show()
        
        if questId and questId ~= 0 and missionId then
            -- We have both quest ID and mission ID - do full navigation
            -- Create a function to check if quest list is populated and navigate
            local function attemptNavigation(attempts)
                attempts = attempts or 0
                if attempts > 20 then  -- Max 2 seconds of attempts
                    return
                end
                
                scheduleEvent(function()
                    if UITextList.questLogList and UITextList.questLogList:getChildCount() > 0 then
                        -- Quest list is populated, try to find our quest
                        
                        local questItem = UITextList.questLogList:getChildById(tostring(questId))
                        if questItem then
                            -- Found the quest, click it to load missions
                            questItem:onClick()
                            
                            -- Now wait for the mission list to be populated
                            local function attemptMissionSelection(missionAttempts)
                                missionAttempts = missionAttempts or 0
                                if missionAttempts > 10 then  -- Max 1 second for mission selection
                                    return
                                end
                                
                                scheduleEvent(function()
                                    if UITextList.questLogLine and UITextList.questLogLine:getChildCount() > 0 then
                                        
                                        local missionItem = UITextList.questLogLine:getChildById(tostring(missionId))
                                        if missionItem then
                                            -- Clear the navigation flag temporarily to allow checkbox update
                                            isNavigating = false
                                            missionItem:onClick()  -- Select the specific mission and update checkbox
                                            
                                            -- Since this mission is from the tracker, ensure checkbox is checked
                                            scheduleEvent(function()
                                                isUpdatingCheckbox = true
                                                UICheckBox.showInQuestTracker:setChecked(true)
                                                isUpdatingCheckbox = false
                                            end, 50)
                                        else
                                            -- Mission not found yet, try again
                                            attemptMissionSelection(missionAttempts + 1)
                                        end
                                    else
                                        -- Mission list not populated yet, try again
                                        attemptMissionSelection(missionAttempts + 1)
                                    end
                                end, 100)
                            end
                            
                            -- Start attempting mission selection
                            attemptMissionSelection()
                        else
                            attemptNavigation(attempts + 1)
                        end
                    else
                        -- Quest list not populated yet, try again
                        attemptNavigation(attempts + 1)
                    end
                end, 100)
            end
            
            -- Start attempting navigation
            attemptNavigation()
        else
            -- Fallback: just open the Quest Log (maybe for old tracked quests without quest ID)
        end
        return true
    end
    return false
end

--[[=================================================
=               Controller                     =
=================================================== ]] --
-- connects the widgets of styles/questlog_window.otui
local function setupWindow()
    local ui = questLogController.ui
    local filter = ui:recursiveGetChildById('comboBoxFilter')
    for _, option in ipairs({ 'Sort by Name (A-Z)', 'Sort by Name (Z-A)', 'Completed on Top', 'Completed on Bottom' }) do
        filter:addOption(tr(option), option)
    end
    filter.onOptionChange = function(_, _, option)
        questLogController:onFilterQuestLog({ text = option })
    end

    local search = ui:recursiveGetChildById('textEditSearchQuest')
    search.onTextChange = function(_, text)
        onSearchTextChange(text)
    end
    search:getChildById('searchClear').onClick = function()
        search:clearText()
    end

    ui:recursiveGetChildById('checkboxShowComplete').onCheckChange = function()
        filterQuestList()
    end
    ui:recursiveGetChildById('checkboxShowHidden').onCheckChange = function()
        filterQuestList()
    end
    ui:recursiveGetChildById('checkboxShowInQuestTracker').onCheckChange = function(_, checked)
        questLogController:onCheckChangeQuestTracker({ checked = checked })
        refreshTrackLimitState()
    end
    ui:recursiveGetChildById('trackerButton').onClick = function()
        questLogController:toggleMiniWindowsTracker()
    end
    ui:recursiveGetChildById('closeButton').onClick = function()
        hide()
    end
end

function hideWindow()
    hide()
end

function questLogController:onInit()
    g_ui.importStyle("styles/game_questlog.otui")
    questLogController.ui = g_ui.loadUI('styles/questlog_window', g_ui.getRootWidget())
    setupWindow()
    questLogController.ui:centerIn('parent')
    hide()

    UITextList.questLogList = questLogController.ui.panelQuestLog.areaPanelQuestList.questList
    UITextList.questLogLine = questLogController.ui.panelQuestLineSelected.ScrollAreaQuestList.questList
    UITextList.questLogInfo = questLogController.ui.panelQuestLineSelected.panelQuestInfo.questList

    UITextEdit.search = questLogController.ui.panelQuestLog.textEditSearchQuest
    UIlabel.numberQuestComplete = questLogController.ui:recursiveGetChildById("lblCompleteNumber")
    UIlabel.numberQuestHidden = questLogController.ui:recursiveGetChildById("lblHiddenNumber")
    UICheckBox.showComplete = questLogController.ui:recursiveGetChildById("checkboxShowComplete")
    UICheckBox.showShidden = questLogController.ui:recursiveGetChildById("checkboxShowHidden")
    UICheckBox.showInQuestTracker = questLogController.ui.panelQuestLineSelected.checkboxShowInQuestTracker

    questLogController:registerEvents(g_game, {
        onQuestLog = onQuestLog,
        onQuestLine = onQuestLine,
        onQuestTracker = onQuestTracker,
        onUpdateQuestTracker = onUpdateQuestTracker
    })

    questLogButton = modules.game_mainpanel.addToggleButton('questLogButton', tr('Quest Log'),
        '/images/options/button_questlog', function()
            toggle()
        end, false, 1000)
    Keybind.new("Dialogs", "Open Questlog", "Ctrl+U", "")
    Keybind.bind("Dialogs", "Open Questlog", {{
        type = KEY_DOWN,
        callback = function()
            show()
        end
    }})
end

function questLogController:onTerminate()
    questLogButton, trackerMiniWindow, buttonQuestLogTrackerButton = destroyWindows(
        {questLogButton, trackerMiniWindow, buttonQuestLogTrackerButton})
    Keybind.delete("Dialogs", "Open Questlog")
end

function questLogController:onGameStart()
    if not ensureQuestTrackerState() then
        return
    end

    ensureQuestTrackerButton()

    createQuestTracker()
    trackerMiniWindow:setupOnStart()
    -- no lock button (as the official): a lock saved before would hold the window for good
    trackerMiniWindow:unlock(true)
    buttonQuestLogTrackerButton:setOn(trackerMiniWindow:isExplicitlyVisible())
    rebuildTrackerFromSettings()

    -- Send local tracker cache on login, matching the official client behavior.
    -- The server reconciles this payload during the initial sync window.
    sendQuestTracker(settings[namePlayer])
end

function questLogController:onGameEnd()
    save()
    hide()
    UITextList.questLogList:destroyChildren()
    questLogCache.items = {}
    clearQuestSelection()
    if trackerMiniWindow then
        trackerMiniWindow:setParent(nil, true)
    end
    -- Clear the mission to quest mapping
    missionToQuestMap = {}
    questTrackerSettingsLoaded = false
    trackLimit = nil
    namePlayer = ""
end

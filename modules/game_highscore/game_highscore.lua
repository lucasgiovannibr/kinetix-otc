local highscoreButton = nil
local currentPage = 0
local countPages = 0

local vocationArray = {}
local Category = {}

-- names of the world types (client.en.qm 15.40). ASSUMED(15.40): the ids follow this order.
-- HighscorePage.qml worldTypeModel (name, checked, worldType): the five checkboxes are always shown.
-- ASSUMED(15.40): the u8 list of the 0xB1 (after the selected world) brings the checked types; the Canary sends it
-- empty, and then the choice stays the one made on the client.
local WORLD_TYPE_NAMES = {
    [0] = "Open PvP",
    [1] = "Optional PvP",
    [2] = "Hardcore PvP",
    [3] = "Retro Open PvP",
    [4] = "Retro Hardcore PvP"
}
local selectedWorldTypes = {}

local serverSide = {
    action = 0,
    category = 0,
    vocation = 0xFFFFFFFF,
    world = "",
    worldType = 0, -- ASSUMED(15.40): u8 +0x1c of the request 0xB1 is a bit mask of the checked world types (1 << id)
    battlEye = 1,
    page = 1,
    totalInPages = 20
}

-- a value of a design system style (data/styles), so that no hex lives here
local function styleValue(style, key)
    local node = g_ui.getStyle(style)
    return node and node[key]
end

-- "Last Update: 57 minutes ago"
local function getLastUpdateText(t1, t2)
    local seconds = math.max(0, os.difftime(t2, t1))
    local amount, unit = seconds, "second"
    if seconds >= 3600 then
        amount, unit = seconds / 3600, "hour"
    elseif seconds >= 60 then
        amount, unit = seconds / 60, "minute"
    end
    amount = math.floor(amount)
    return tr("Last Update: %d " .. unit .. (amount == 1 and "" or "s") .. " ago", amount)
end

local function getCategory(arg)
    if type(arg) == "string" then
        for i, cat in ipairs(Category) do
            if cat[2] == arg then
                return cat[1]
            end
        end
    end
    return 0
end

local function getVocation(arg)
    if type(arg) == "number" then
        return vocationNamesByClientId[arg] or "All Vocations"
    elseif type(arg) == "string" then
        -- First, search in vocationArray which comes from server
        for _, voc in ipairs(vocationArray) do
            if voc[2] == arg then
                return voc[1]
            end
        end
        -- If not found in vocationArray, search in vocationNamesByClientId
        for id, name in pairs(vocationNamesByClientId) do
            if name == arg then
                return id
            end
        end
    end
    return "All Vocations"
end

-- Task Board totals (Canary categories 15 and 16): the official client calls the column "Score"
-- by id, so a renamed category keeps its column title
-- 12: Drome Score (id do Canary; no tibia.com é a categoria 14, coluna "Score", conferido em 2026-12-08)
local SCORE_CATEGORIES = { [12] = true, [15] = true, [16] = true, [18] = true } -- 18: Phosphorus Record (15.30, Boss Difficulty System)
-- skills (fist to magic level): the score column is "Skill Level" (highscores_score_column_title_level).
-- ASSUMED(15.40): by category id. The C++ reader hands two unnamed values after showLoyaltyColumn (s8 and u8, 14th and
-- 15th arguments of onProcessHighscores); the u8 may be the valueType of the QML (Points, Skill or Score, the Canary
-- sends 1), but its ids are not confirmed, so the title comes from this table
local SKILL_CATEGORIES = { [1] = true, [2] = true, [3] = true, [4] = true, [5] = true, [6] = true, [7] = true, [8] = true }

function getScoreTitle(categoryId)
    if SCORE_CATEGORIES[categoryId] then
        return tr('Score')
    elseif SKILL_CATEGORIES[categoryId] then
        return tr('Skill Level')
    end
    return tr('Points')
end

-- HighscorePage.qml: with the Loyalty Title column the character column narrows and the score column takes
-- what is left. Positions in row coordinates; the header is 1 px to the right and the separators 17.
local COLUMNS = {
    hidden = { name = 224, voc = 268, world = 386, level = 472, loyalty = 443, points = 515, pointsWidth = 147 },
    shown = { name = 152, voc = 196, world = 314, level = 400, loyalty = 443, points = 586, pointsWidth = 76 }
}
local showLoyaltyTitle = false

-- the bool "show the loyalty column" near the end of the 0xB1 comes as showLoyaltyColumn (13th argument); this is
-- only the fallback for a call without it: the column is shown when the page brings at least one title
function hasLoyaltyTitles(list)
    for _, entry in ipairs(list or {}) do
        if type(entry[3]) == "string" and entry[3] ~= "" then
            return true
        end
    end
    return false
end

local function getColumns()
    return showLoyaltyTitle and COLUMNS.shown or COLUMNS.hidden
end

local function applyHeaderColumns()
    local ui = highscoreController.ui
    local c = getColumns()
    local function set(id, marginLeft, width)
        local widget = ui:recursiveGetChildById(id)
        if widget then
            if marginLeft then
                widget:setMarginLeft(marginLeft)
            end
            if width then
                widget:setWidth(width)
            end
        end
        return widget
    end
    set('headerName', nil, c.name)
    set('headerVoc', c.voc + 1)
    set('headerWorld', c.world + 1)
    set('headerLevel', c.level + 1)
    set('headerLoyalty', c.loyalty + 1):setVisible(showLoyaltyTitle)
    set('scoreHeader', c.points + 1, c.pointsWidth)
    -- TibiaVerticalSeparator (2 px): one pixel to the left, so its bright line stays on the column of the old 1 px line
    set('sepName', c.voc + 17)
    set('sepVoc', c.world + 17)
    set('sepWorld', c.level + 17)
    set('sepLevel', (showLoyaltyTitle and c.loyalty or c.points) + 16)
    set('sepLoyalty', c.points + 16):setVisible(showLoyaltyTitle)
end

local function applyRowColumns(row)
    local c = getColumns()
    row.name:setWidth(c.name)
    row.voc:setMarginLeft(c.voc)
    row.world:setMarginLeft(c.world)
    row.level:setMarginLeft(c.level)
    row.loyalty:setMarginLeft(c.loyalty)
    row.loyalty:setVisible(showLoyaltyTitle)
    row.points:setMarginLeft(c.points)
    row.points:setWidth(c.pointsWidth)
end

-- world type checkboxes from the list of the packet (each one toggles by itself, as in the QML GridView)
-- the bit mask of the checked types for the request (ASSUMED(15.40), see serverSide.worldType)
function getWorldTypeMask()
    local mask = 0
    for id = 0, #WORLD_TYPE_NAMES do
        if selectedWorldTypes[id] then
            mask = mask + 2 ^ id
        end
    end
    return mask
end

local function fillWorldTypes(panel, worldTypes)
    panel:destroyChildren()
    -- the types of the packet mark the checkboxes; an empty list keeps the choice made on the client
    if type(worldTypes) == "table" and #worldTypes > 0 then
        selectedWorldTypes = {}
        for _, worldType in ipairs(worldTypes) do
            local id = type(worldType) == "table" and worldType[1] or worldType
            selectedWorldTypes[tonumber(id) or -1] = true
        end
    end
    serverSide.worldType = getWorldTypeMask()
    for id = 0, #WORLD_TYPE_NAMES do
        local label = g_ui.createWidget("WorldType", panel)
        label.worldType = id
        label.text:setText(tr(WORLD_TYPE_NAMES[id]))
        label.enabled:setChecked(selectedWorldTypes[id] == true)
        label.enabled.onCheckChange = function(_, checked)
            selectedWorldTypes[id] = checked or nil
            serverSide.worldType = getWorldTypeMask()
        end
        label.onClick = function()
            label.enabled:setChecked(not label.enabled:isChecked())
        end
    end
end

highscoreController = Controller:new()
highscoreController:setUI('game_highscore')

function highscoreController:onInit()
    highscoreController.ui:hide()
    highscoreController:registerEvents(g_game, {
        onProcessHighscores = onProcessHighscores,
        onProcessHighscoresNoData = onProcessHighscoresNoData
    })
end

function highscoreController:onTerminate()
    if highscoreButton then
        highscoreButton:destroy()
        highscoreButton = nil
    end

end

-- vocation ids: the "all vocations" entry is 0xFFFFFFFF (s32 -1 in the 0xB1 of 15.40, client.exe)
local ALL_VOCATIONS = 0xFFFFFFFF
local function normalizeVocationId(id)
    id = tonumber(id)
    if id == nil or id == -1 then
        return ALL_VOCATIONS
    end
    return id
end

-- fills a combo box from {id, name} pairs and selects the id the server sent (dontSignal: nothing is requested)
local function fillCombo(box, entries, selectedId, firstLabel, firstId)
    local previous = box:getCurrentOption()
    box:clearOptions()
    if firstLabel then
        box:addOption(firstLabel, firstId)
    end
    for _, entry in ipairs(entries or {}) do
        box:addOption(entry[2], entry[1])
    end
    box.isFilled = true
    if selectedId ~= nil then
        box:setCurrentOptionByData(selectedId, true)
    elseif previous then
        box:setCurrentOption(previous.text, true)
    end
end

-- the 0xB1 of 15.40 (client.exe), in the order the reader hands it to Lua:
--   worlds (list of names), selectedWorld, worldTypes (list of u8 ids), selectedBattlEye (s8),
--   vocations ({s32 id, name}), categories ({u8 id, name}), page, totalPages, entries, lastUpdate (u32),
--   selectedVocation (s32), selectedCategory (u8), showLoyaltyColumn (bool).
-- An older reader gave the server name in place of the world list, the count of world types and nothing after
-- lastUpdate: those values are still accepted.
function onProcessHighscores(worlds, selectedWorld, worldTypes, selectedBattlEye, vocations, categories, page,
    totalInPages, highscores, entriesTs, selectedVocation, selectedCategory, showLoyaltyColumn)
    vocations = type(vocations) == "table" and vocations or {}
    categories = type(categories) == "table" and categories or {}
    highscores = type(highscores) == "table" and highscores or {}

    -- the "all vocations" entry may come in the list (id -1 / 0xFFFFFFFF) or not at all
    local vocationList, allLabel = {}, nil
    for _, entry in ipairs(vocations) do
        local id = normalizeVocationId(entry[1])
        if id == ALL_VOCATIONS then
            allLabel = entry[2]
        else
            table.insert(vocationList, { id, entry[2] })
        end
    end
    vocationArray = table.copy(vocationList)
    Category = table.copy(categories)
    currentPage = page or 1
    countPages = totalInPages or 1
    local ui = highscoreController.ui
    local uiFilters = ui.filters

    -- world list: a table from the packet; a single name (older reader) becomes a list of one
    local worldList = {}
    if type(worlds) == "table" then
        for _, name in ipairs(worlds) do
            table.insert(worldList, name)
        end
    elseif type(worlds) == "string" and worlds ~= "" then
        table.insert(worldList, worlds)
    end
    if type(selectedWorld) == "string" and selectedWorld ~= "" and not table.find(worldList, selectedWorld) then
        table.insert(worldList, selectedWorld)
    end
    local worldEntries = {}
    for _, name in ipairs(worldList) do
        table.insert(worldEntries, { name, name })
    end
    fillCombo(uiFilters.gameWorldBox, worldEntries, type(selectedWorld) == "string" and selectedWorld ~= "" and
        selectedWorld or nil)
    if type(selectedWorld) == "string" then
        serverSide.world = selectedWorld
    end

    -- world types: the five checkboxes, marked by the list of the packet (HighscorePage.qml toggleSelectedWorldType)
    fillWorldTypes(uiFilters.PanelWorld, worldTypes)
    uiFilters.PanelWorld.isFilled = true

    local vocationId = selectedVocation ~= nil and normalizeVocationId(selectedVocation) or nil
    fillCombo(uiFilters.vocationBox, vocationList, vocationId, tr(allLabel or "All Vocations"), ALL_VOCATIONS)
    -- the names come from the server in English; the requests go by id
    local categoryEntries = {}
    for _, entry in ipairs(categories or {}) do
        table.insert(categoryEntries, { entry[1], tr(entry[2]) })
    end
    fillCombo(uiFilters.categoryBox, categoryEntries, tonumber(selectedCategory))

    -- ASSUMED(15.40): the s8 after the world types is the selected BattlEye type (indexOfSelectedBattlEyeType);
    -- the 0xB1 carries no BattlEye list and the id of each name is unknown, so only the default option is shown
    if not uiFilters.BattlEyeBox.isFilled then
        uiFilters.BattlEyeBox:addOption(tr("All Game Worlds"))
        uiFilters.BattlEyeBox.isFilled = true
    end

    local isFirstPage = currentPage <= 1
    local isLastPage = currentPage >= countPages

    ui.next:setEnabled(not isLastPage)
    ui.nextLast:setEnabled(not isLastPage)
    ui.prev:setEnabled(not isFirstPage)
    ui.prevLast:setEnabled(not isFirstPage)
    ui.ownRankButton:setEnabled(true)
    ui.page:setText(currentPage .. " / " .. countPages)

    local header = ui:recursiveGetChildById('scoreHeader')
    local option = uiFilters.categoryBox:getCurrentOption()
    if header and option then
        header:setText(getScoreTitle(option.data or getCategory(option.text)))
    end

    -- the bool near the end of the 0xB1 shows the Loyalty Title column; an older reader did not hand it over
    if type(showLoyaltyColumn) == "boolean" then
        showLoyaltyTitle = showLoyaltyColumn
    elseif type(showLoyaltyColumn) == "number" then
        showLoyaltyTitle = showLoyaltyColumn ~= 0
    else
        showLoyaltyTitle = hasLoyaltyTitles(highscores)
    end
    applyHeaderColumns()

    ui.last_update:setText(getLastUpdateText(entriesTs or os.time(), os.time()))

    -- data available (status 0): the table, even when empty (HighscorePage.qml: noDataComponent only without data)
    ui.noData:setVisible(false)
    createHighscores(highscores)
end

-- 0xB1 of 15.40 (client.exe) with status != 0: nothing else comes; HighscorePage.qml shows noDataComponent
-- ("No highscores available.") and the page buttons stay off
function onProcessHighscoresNoData()
    local ui = highscoreController.ui
    if not ui then
        return
    end
    for _, btn in ipairs({"next", "nextLast", "prev", "prevLast"}) do
        ui[btn]:setEnabled(false)
    end
    ui.ownRankButton:setEnabled(true)
    ui.page:setText("")
    ui.last_update:setText("")
    createHighscores({})
    ui.noData:setVisible(true)
end

function highscoreController:onGameStart()

    highscoreButton = modules.client_topmenu.addRightGameToggleButton('highscore', tr('Highscores'),
        '/images/options/highscores', toggle, false)
    highscoreButton:setOn(false)
end

function highscoreController:onGameEnd()
    if highscoreController.ui:isVisible() then
        highscoreController.ui:hide()
    end
end

function hide()
    if not highscoreController.ui then
        return
    end
    highscoreController.ui:hide()
    if highscoreButton then
        highscoreButton:setOn(false)
    end
end

function show()
    if not highscoreController.ui or not highscoreButton then
        return
    end

    highscoreController.ui:show()
    highscoreController.ui:raise()
    highscoreController.ui:focus()
    if highscoreButton then
        highscoreButton:setOn(true)
    end
    requestInfo()
end

function toggle()
    if not highscoreController.ui then
        return
    end
    if UIDialogStack.bringToFront(highscoreController.ui) then
        return
    end

    if highscoreController.ui:isVisible() then
        return hide()
    end

    show()
end

-- cuts with "..." what does not fit in the column and keeps the whole text in the tooltip
local function setCell(label, text)
    text = tostring(text)
    Spells.fitText(label, text, label:getWidth())
    if label:getText() ~= text then
        label:setPhantom(false)
        label:setTooltip(text)
    end
end

function createHighscores(list)
    local data = highscoreController.ui.data
    data:getLayout():disableUpdates()
    data:destroyChildren()

    -- entry: rank, name, loyalty title, vocation, world, level, isPlayer, points (0xB1 of 15.40, client.exe)
    for index, entry in ipairs(list) do
        local row = g_ui.createWidget("HighScoreData", data)
        -- alternating rows of TibiaTableView (tableViewItemColor / tableViewAlternateColor)
        row:setBackgroundColor(styleValue('TibiaTableRow', index % 2 == 1 and 'odd-background-color' or
            'even-background-color'))
        applyRowColumns(row)
        setCell(row.rank, entry[1])
        setCell(row.name, entry[2])
        setCell(row.voc, entry[4] == 0 and tr("None") or tr(getVocation(entry[4])))
        setCell(row.world, entry[5])
        setCell(row.level, entry[6])
        if showLoyaltyTitle then
            setCell(row.loyalty, entry[3] or "")
        end
        setCell(row.points, comma_value(entry[8]))
        -- the own character comes marked by the server (bool), not by the name
        row.isOwnCharacter = entry[7] == true or (tonumber(entry[7]) or 0) ~= 0
        if row.isOwnCharacter then
            for _, widget in pairs({"rank", "name", "voc", "world", "level", "loyalty", "points"}) do
                row[widget]:setColor(styleValue('HighscoreOwnText', 'color'))
            end
        end
    end

    data:getLayout():enableUpdates()
    data:getLayout():update()
end

local function changePage(newPage)
    disableButtons()
    highscoreRequest(newPage, 0)
end

function nextPage() changePage(currentPage + 1) end
function nextEndPage() changePage(countPages) end
function prevPage() changePage(currentPage - 1) end
function prevEndPage() changePage(1) end

function disableButtons()
    for _, btn in ipairs({"next", "nextLast", "prev", "prevLast", "ownRankButton"}) do
        highscoreController.ui[btn]:setEnabled(false)
    end
end

function submit()
    disableButtons()
    highscoreRequest(1, 0)
end

function showOwnRank()
    disableButtons()
    highscoreRequest(1, 1)
end

function highscoreRequest(currentPage, typex)
    local filters = highscoreController.ui.filters
    -- the boxes keep the ids of the packet as option data; the name lookup is the fallback
    local vocation = filters.vocationBox:getCurrentOption()
    local id = vocation and vocation.data
    if id == nil then
        id = vocation and getVocation(vocation.text) or ALL_VOCATIONS
        id = (id == "All Vocations" and ALL_VOCATIONS or id)
    end

    local category = filters.categoryBox:getCurrentOption()
    local categoryId = category and (category.data or getCategory(category.text)) or 0

    local world = filters.gameWorldBox:getCurrentOption()
    local worldName = world and world.text or serverSide.world

    g_game.requestHighscore(typex, categoryId, id, worldName, serverSide.worldType, serverSide.battlEye,
        currentPage, serverSide.totalInPages)
end

function requestInfo()
    g_game.requestHighscore(serverSide.action, serverSide.category, serverSide.vocation, serverSide.world,
        serverSide.worldType, serverSide.battlEye, serverSide.page, serverSide.totalInPages)
end

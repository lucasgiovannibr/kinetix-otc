local highscoreButton = nil
local worldTypeRadioGroup = nil
local currentPage = 0
local countPages = 0

local vocationArray = {}
local Category = {}

local tempFixworldType = {
    {0, "Open PvP"},
    {1, "Optional PvP"},
    {2, "Hardcore PvP"},
    {3, "Retro Open PvP"},
    {4, "Retro Hardcore PvP"}
}

local serverSide = {
    action = 0,
    category = 0,
    vocation = 0xFFFFFFFF,
    world = "",
    worldType = 1,
    battlEye = 1,
    page = 1,
    totalInPages = 20
}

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
    return string.format("Last Update: %d %s%s ago", amount, unit, amount == 1 and "" or "s")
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

highscoreController = Controller:new()
highscoreController:setUI('game_highscore')

function highscoreController:onInit()
    highscoreController.ui:hide()
    highscoreController:registerEvents(g_game, {
        onProcessHighscores = onProcessHighscores
    })
end

function highscoreController:onTerminate()
    if highscoreButton then
        highscoreButton:destroy()
        highscoreButton = nil
    end

    if worldTypeRadioGroup then
        worldTypeRadioGroup:destroy()
        worldTypeRadioGroup = nil
    end
end

function onProcessHighscores(serverName, world, worldType, battlEye, vocations, categories, page, totalInPages,
    highscores, entriesTs)
    vocationArray = table.copy(vocations)
    Category = table.copy(categories)
    currentPage = page
    countPages = totalInPages
    local ui = highscoreController.ui
    local uiFilters = ui.filters

    if not uiFilters.PanelWorld.isFilled then
        worldTypeRadioGroup = UIRadioGroup.create()
        for _, temp in ipairs(tempFixworldType) do
            local label = g_ui.createWidget("WorldType", uiFilters.PanelWorld)
            label.text:setText(temp[2])
            worldTypeRadioGroup:addWidget(label.enabled)
            label.onClick = function()
                worldTypeRadioGroup:selectWidget(label.enabled)
            end
        end
        uiFilters.PanelWorld.isFilled = true
    end

    local filterData = {
        {box = uiFilters.vocationBox, data = vocations, label = "All Vocations"},
        {box = uiFilters.categoryBox, data = categories, label = nil},
    }

    for _, filter in ipairs(filterData) do
        if not filter.box.isFilled then
            if filter.label then
                filter.box:addOption(filter.label)
            end
            for _, item in ipairs(filter.data) do
                filter.box:addOption(item[2])
            end
            filter.box.isFilled = true
        end
    end

    if not uiFilters.BattlEyeBox.isFilled then
        -- the server only sends a number for the one option it has
        uiFilters.BattlEyeBox:addOption(tr("All Game Worlds"))
        uiFilters.BattlEyeBox.isFilled = true
    end

    if not uiFilters.gameWorldBox.isFilled then
        uiFilters.gameWorldBox:addOption(world ~= "" and world or serverName)
        uiFilters.gameWorldBox.isFilled = true
    end

    local isFirstPage = currentPage == 1
    local isLastPage = currentPage == countPages

    ui.next:setEnabled(not isLastPage)
    ui.nextLast:setEnabled(not isLastPage)
    ui.prev:setEnabled(not isFirstPage)
    ui.prevLast:setEnabled(not isFirstPage)
    ui.ownRankButton:setEnabled(true)
    ui.page:setText(page .. " / " .. totalInPages)

    local header = ui:recursiveGetChildById('scoreHeader')
    local option = uiFilters.categoryBox:getCurrentOption()
    if header and option then
        header:setText(SCORE_CATEGORIES[getCategory(option.text)] and tr('Score') or tr('Points'))
    end

    ui.last_update:setText(getLastUpdateText(entriesTs, os.time()))

    createHighscores(highscores)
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

    local playerName = g_game.getLocalPlayer():getName()

    for index, entry in ipairs(list) do
        local row = g_ui.createWidget("HighScoreData", data)
        row:setBackgroundColor(index % 2 == 1 and "#484848" or "#414141")
        setCell(row.rank, entry[1])
        setCell(row.name, entry[2])
        setCell(row.voc, entry[4] == 0 and "None" or getVocation(entry[4]))
        setCell(row.world, entry[5])
        setCell(row.level, entry[6])
        setCell(row.points, comma_value(entry[8]))
        if playerName:lower() == entry[2]:lower() then
            for _, widget in pairs({"rank", "name", "voc", "world", "level", "points"}) do
                row[widget]:setColor("#60f860")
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
    local id = getVocation(highscoreController.ui.filters.vocationBox:getCurrentOption().text)
    id = (id == "All Vocations" and 0xFFFFFFFF or id)

    local categoryId = getCategory(highscoreController.ui.filters.categoryBox:getCurrentOption().text)

    g_game.requestHighscore(typex, categoryId, id, serverSide.world, serverSide.worldType, serverSide.battlEye,
        currentPage, serverSide.totalInPages)
end

function requestInfo()
    g_game.requestHighscore(serverSide.action, serverSide.category, serverSide.vocation, serverSide.world,
        serverSide.worldType, serverSide.battlEye, serverSide.page, serverSide.totalInPages)
end

-- Weekly tasks tab logic — methods added to TaskBoardController
local CARD_X, CARD_Y = 10, 27
local CARD_STEP_X, CARD_STEP_Y = 149, 104
local CARDS_PER_ROW = 3
local MAX_ROWS = 3
local TITLE_WIDTH = 137


local HELP_SOULSEALS = 'You receive %d Soulseal for each completed task. Soulseals can be\nused in the Soulpit. Click the obelisk there, then your character to\nopen a menu where you can select a creature you want to\nchallenge on your own.'

-- Sum shown by the official client, in columns measured on its tooltip: operator,
-- number of tasks, points per task (also the column of the results) and origin
local function pointsTable(kills, deliveries, multiplier, total, killPoints)
    local function row(operator, count, value, text, height)
        local cells = {
            { text = operator, left = 5 },
            { text = value, right = 52 },
            { text = text, left = 67 }
        }
        if count then
            table.insert(cells, { text = count, right = 23 })
            table.insert(cells, { text = '*', left = 27 })
        end
        return { cells = cells, height = height or 15 }
    end
    return {
        { cells = { { text = tr('Hunting Task Points:'), left = 4 } }, height = 28 },
        row('', tostring(kills), tostring(killPoints), tr('(from Kill Tasks)')),
        row('+', tostring(deliveries), tostring(WEEKLY_DELIVERY_POINTS), tr('(from Delivery Tasks)')),
        { separator = true, height = 15 },
        row('*', nil, tostring(multiplier), tr('(from completing Tasks)')),
        row('=', nil, comma_value(total), tr('Hunting Task Points'), 13)
    }
end

local function titleCase(text)
    return (text:gsub("(%a)([%w']*)", function(first, rest)
        return first:upper() .. rest
    end))
end

local function getItemServerName(itemId)
    local thingType = g_things.getThingType(itemId, ThingCategoryItem)
    local name = thingType and thingType:getName() or ''
    if name == '' then
        return tr('Unknown Item')
    end
    return name
end

-- Card title cut with "..." when it does not fit. The official client measures a space one
-- pixel wider than the bitmap font does: counting it gives the same cuts as its screenshots.
local function setFittedTitle(widget, text)
    local function fits(value)
        widget:setText(value)
        local _, spaces = value:gsub(' ', '')
        return widget:getTextSize().width + spaces <= TITLE_WIDTH
    end
    local length = #text
    if fits(text) then
        return
    end
    while length > 1 do
        length = length - 1
        if fits(text:sub(1, length) .. '...') then
            return
        end
    end
end

local function countFinishedEntries(entries)
    local total = 0
    for _, entry in ipairs(entries or {}) do
        if entry.finished then
            total = total + 1
        end
    end
    return total
end

local function getRewardMultiplier(completed)
    local multiplier = 1
    for index, threshold in ipairs(WEEKLY_THRESHOLDS) do
        if completed >= threshold then
            multiplier = WEEKLY_MULTIPLIERS[index] or multiplier
        end
    end
    return multiplier
end

--  Static parts of the panel

function TaskBoardController:setupWeeklyPanel()
    local panel = self:getPanel('weekly')
    panel.kills.title:setText(tr('Kill Tasks'))
    panel.deliveries.title:setText(tr('Delivery Tasks'))
    panel.progress.title:setText(tr('Weekly Progress'))
    panel.rewards.title:setText(tr('Weekly Rewards'))
    panel.dialog.title:setText(tr('Weekly Progress'))

    panel.rewards.soulseals.icon:setSize({ width = 9, height = 9 })
    panel.rewards.soulseals.icon:setImageSource('/game_taskboard/assets/images/icon-currency-soulseals')
    panel.rewards.soulsealsHelp:setTooltip(tr(HELP_SOULSEALS, WEEKLY_SOULSEAL_POINTS_PER_TASK))

    for _, difficulty in ipairs(WEEKLY_DIFFICULTIES) do
        local button = panel.dialog['difficulty' .. difficulty.id]
        button:setText(tr(difficulty.name))
        button.onClick = function()
            self:selectDifficulty(difficulty.id)
        end
    end
end

--  Drawing

local function createCard(style, box, index)
    local card = g_ui.createWidget(style, box)
    local column = (index - 1) % CARDS_PER_ROW
    local row = math.floor((index - 1) / CARDS_PER_ROW)
    card:addAnchor(AnchorTop, 'parent', AnchorTop)
    card:addAnchor(AnchorLeft, 'parent', AnchorLeft)
    card:setMarginLeft(CARD_X + column * CARD_STEP_X)
    card:setMarginTop(CARD_Y + row * CARD_STEP_Y)
    return card
end

local function clearBox(box)
    for _, child in ipairs(box:getChildren()) do
        if child:getId() ~= 'title' then
            child:destroy()
        end
    end
end

-- The Store offer takes the first row that has no task
local function addUnlockButton(self, box, taskCount)
    local row = math.ceil(taskCount / CARDS_PER_ROW)
    if row >= MAX_ROWS then
        return
    end

    local button = g_ui.createWidget('TaskBoardUnlock', box)
    button:addAnchor(AnchorTop, 'parent', AnchorTop)
    button:addAnchor(AnchorLeft, 'parent', AnchorLeft)
    button:setMarginLeft(CARD_X)
    button:setMarginTop(CARD_Y + row * CARD_STEP_Y)

    local label = tr('Unlock permanently')
    if label ~= 'Unlock permanently' then
        button.picture:setVisible(false)
        button.translated:setText(label)
        button.translated:setVisible(true)
    end
    button.onClick = function()
        self:openTaskStore()
    end
end

-- ready: every item can be delivered (the count turns green; colours in taskboard.otui TaskBoardKillCard)
local function setProgress(card, current, total, done, ready)
    card.current:setText(current)
    card.total:setText(total)
    card.current:setOn(ready == true)
    card.current:setVisible(not done)
    card.of:setVisible(not done)
    card.total:setVisible(not done)
    card.done:setVisible(done)
end

function TaskBoardController:renderKillTasks()
    local panel = self:getPanel('weekly')
    local box = panel.kills
    clearBox(box)

    local count = self.weeklyDifficultyPending and 0 or math.min(#self.weeklyMonsters, CARDS_PER_ROW * MAX_ROWS)
    for index = 1, count do
        local task = self.weeklyMonsters[index]
        local card = createCard('TaskBoardKillCard', box, index)
        setFittedTitle(card.title, task.name)
        card:setTooltip(task.name)

        if task.anyCreature then
            card.preview.image:setImageSource('/game_taskboard/assets/images/icon-arbitrarymonster64x64')
            card.preview.image:setVisible(true)
        else
            self:setPreviewOutfit(card.preview, task.outfit)
        end

        card.bestiaryCompleted:setVisible(task.isBestiaryCompleted and not task.anyCreature)

        setProgress(card, task.current, task.total, task.finished, false)
    end

    if self.weeklyHdr.extraSlot ~= true then
        addUnlockButton(self, box, count)
    end
end

function TaskBoardController:renderDeliveryTasks()
    local panel = self:getPanel('weekly')
    local box = panel.deliveries
    clearBox(box)

    local count = self.weeklyDifficultyPending and 0 or math.min(#self.weeklyItems, CARDS_PER_ROW * MAX_ROWS)
    for index = 1, count do
        local item = self.weeklyItems[index]
        local card = createCard('TaskBoardDeliveryCard', box, index)
        setFittedTitle(card.title, item.itemName)
        card:setTooltip(item.itemName)

        card.preview.item:setItemId(item.itemId)
        card.preview.item:setVisible(item.itemId > 0)

        -- Numbers sit higher than on kill cards, to leave room for the button
        card.current:setMarginTop(27)
        card.of:setMarginTop(42)
        card.total:setMarginTop(57)
        setProgress(card, item.current, item.total, item.delivered, item.canDeliver)

        card.deliver:setVisible(not item.delivered)
        card.deliver:setEnabled(item.canDeliver)
        card.deliver.onClick = function()
            self:deliverItem(item)
        end
        card.onMouseRelease = function(_, mousePos, mouseButton)
            if mouseButton == MouseRightButton and item.itemId > 0 then
                self:showDeliveryItemMenu(item.itemId, item.itemName, mousePos)
                return true
            end
        end
    end

    if self.weeklyHdr.extraSlot ~= true then
        addUnlockButton(self, box, count)
    end
end

function TaskBoardController:renderWeeklySummary()
    local panel = self:getPanel('weekly')
    local header = self.weeklyHdr
    local completedKills = tonumber(header.completedKillTasks) or countFinishedEntries(self.weeklyMonsters)
    local completedDeliveries = tonumber(header.completedDeliveryTasks) or 0
    local completed = completedKills + completedDeliveries
    local points = tonumber(header.pointsEarned) or 0
    local soulseals = tonumber(header.soulsealsEarned) or 0
    local experience = self.weeklyDifficultyPending and 0 or tonumber(header.maxExperience) or 0

    local deliveryExperience = tonumber(header.maxDeliveryExperience) or 0

    if experience > 0 and experience == deliveryExperience then
        panel.experience:setText(tr('Each task rewards you with %s XP.', comma_value(experience)))
    elseif experience > 0 then
        panel.experience:setText(tr(
            'Each kill task will reward you with %s XP and each delivery task will reward you with %s XP.',
            comma_value(experience), comma_value(deliveryExperience)))
    else
        panel.experience:setText('')
    end

    local bar = panel.progress.bar -- TibiaProgressBar
    bar:setValue(math.min(completed, WEEKLY_MAX_TASKS), 0, WEEKLY_MAX_TASKS)
    bar:setTooltip(tr('Kill Tasks: %d\nDelivery Tasks: %d\nTotal: %d', completedKills, completedDeliveries, completed))

    panel.rewards.points.value:setText(comma_value(points))
    panel.rewards.soulseals.value:setText(comma_value(soulseals))

    -- The server sends the total with the multiplier already applied
    panel.rewards.pointsHelp:setSpecialToolTip(pointsTable(completedKills, completedDeliveries,
        getRewardMultiplier(completed), points, WEEKLY_KILL_POINTS[header.difficulty] or WEEKLY_KILL_POINTS[1]))

    panel.rewards.remaining:setText(self:getWeeklyRemainingText())

    local dialog = panel.dialog
    local slots = tonumber(header.totalTaskSlots) or WEEKLY_DEFAULT_TASK_SLOTS
    local hasSummary = completed > 0
    dialog.killSummary:setText(hasSummary and tr('You have completed %d / %d kill tasks.', completedKills, slots) or '')
    dialog.deliverySummary:setText(hasSummary and
        tr('You have completed %d / %d delivery tasks.', completedDeliveries, slots) or '')
    dialog.earnedSummary:setText(hasSummary and
        tr('Total earned: %s Hunting Task Points and %s Soulseals', comma_value(points), comma_value(soulseals)) or '')
end

-- Days while more than one is left, then hours (rounded up) on the last day
function TaskBoardController:getWeeklyRemainingText()
    if self.weeklyDifficultyPending then
        return tr('%d hour(s) remaining', 0)
    end
    local header = self.weeklyHdr
    local reset = tonumber(header.resetTimestamp) or 0
    if reset == 0 then
        -- executable older than the reset time in the packet: only whole days are known
        local days = tonumber(header.remainingDays) or 0
        return days > 0 and tr('%d day(s) remaining', days) or tr('%d hour(s) remaining', 0)
    end
    local seconds = math.max(0, reset - os.time())
    if seconds > 86400 then
        return tr('%d day(s) remaining', math.ceil(seconds / 86400))
    end
    return tr('%d hour(s) remaining', math.ceil(seconds / 3600))
end

function TaskBoardController:renderDifficultyDialog()
    local panel = self:getPanel('weekly')
    local pending = self.weeklyDifficultyPending
    panel.overlay:setVisible(pending)
    panel.dialog:setVisible(pending)
    if not pending then
        return
    end

    for _, difficulty in ipairs(self.weeklyDifficulties) do
        local button = panel.dialog['difficulty' .. difficulty.id]
        button:setEnabled(difficulty.canSelect)
        button:setTooltip(difficulty.tooltip or '')
    end
    panel.overlay:raise()
    panel.dialog:raise()
end

function TaskBoardController:renderWeekly()
    if not self:getPanel('weekly') then
        return
    end
    self:renderKillTasks()
    self:renderDeliveryTasks()
    self:renderWeeklySummary()
    self:renderDifficultyDialog()
    addCurrencyTooltips(self.ui)
end

--  Server data handler

function TaskBoardController:onWeeklyServerData(header, monsters, items)
    if type(header) ~= 'table' then
        return
    end
    monsters = type(monsters) == 'table' and monsters or {}
    items = type(items) == 'table' and items or {}

    -- Update tracker regardless of UI state
    if Tracker and Tracker.Weekly then
        Tracker.Weekly.loadFromServerData(monsters, (tonumber(header.weeklyProgressFinished) or 0) == 1)
    end

    local playerLevel = tonumber(header.currentPlayerLevel) or
                            (g_game.getLocalPlayer() and g_game.getLocalPlayer():getLevel() or 0)
    local data = {
        difficulty = tonumber(header.difficulty) or 0,
        remainingDays = tonumber(header.remainingDays) or 0,
        resetTimestamp = tonumber(header.resetTimestamp) or 0,
        totalTaskSlots = tonumber(header.totalTaskSlots) or WEEKLY_DEFAULT_TASK_SLOTS,
        maxExperience = tonumber(header.maxExperience) or 0,
        maxDeliveryExperience = tonumber(header.maxDeliveryExperience) or 0,
        completedKillTasks = tonumber(header.completedKillTasks) or 0,
        completedDeliveryTasks = tonumber(header.completedDeliveryTasks) or 0,
        pointsEarned = tonumber(header.pointsEarned) or 0,
        soulsealsEarned = tonumber(header.soulsealsEarned) or 0,
        extraSlot = (tonumber(header.extraSlot) or 0) == 1,
        weeklyProgressFinished = (tonumber(header.weeklyProgressFinished) or 0) == 1
    }

    local monsterList = {}
    for _, m in ipairs(monsters) do
        m = type(m) == 'table' and m or {}
        local raceId = tonumber(m.raceId) or 0
        local raceData = raceId > 0 and g_things.getRaceData(raceId) or nil
        local name = tr('Any Creature')
        if raceId > 0 then
            name = titleCase(raceData and raceData.name or 'Unknown')
        end
        table.insert(monsterList, {
            raceId = raceId,
            name = name,
            outfit = raceData and raceData.outfit or nil,
            current = tonumber(m.current) or 0,
            total = tonumber(m.total) or 0,
            finished = (tonumber(m.state) or 0) == 1,
            isBestiaryCompleted = tonumber(m.isBestiaryCompleted) == 1,
            anyCreature = raceId == 0
        })
    end
    self.weeklyMonsters = monsterList

    local itemList = {}
    for i, it in ipairs(items) do
        it = type(it) == 'table' and it or {}
        local itemId = tonumber(it.itemId) or 0
        local delivered = (tonumber(it.claimed) or 0) == 1
        table.insert(itemList, {
            itemId = itemId,
            itemName = titleCase(itemId > 0 and getItemServerName(itemId) or tr('Unknown Item')),
            current = tonumber(it.current) or 0,
            total = tonumber(it.total) or 0,
            delivered = delivered,
            slotIndex = tonumber(it.slotIndex) or (i - 1),
            canDeliver = (tonumber(it.state) or 0) == 1 and not delivered
        })
    end
    self.weeklyItems = itemList
    self.deliveryCounts = self:getDeliveryCounts()

    -- The server sends the highest difficulty allowed for the character
    local unlocked = tonumber(header.unlockedDifficulty)
    local difficulties = {}
    for _, d in ipairs(WEEKLY_DIFFICULTIES) do
        local canSelect = unlocked and d.id <= unlocked or (not unlocked and playerLevel >= d.minLevel)
        table.insert(difficulties, {
            id = d.id,
            canSelect = canSelect,
            tooltip = not canSelect and tr('The minimum level to start this difficulty is %d', d.minLevel) or nil
        })
    end
    self.weeklyDifficulties = difficulties

    self.weeklyHdr = data

    -- the first board of the session only sets the starting count
    local finished = data.completedKillTasks + data.completedDeliveryTasks
    if self.weeklyFinishedCount and finished > self.weeklyFinishedCount and not self:isShown() then
        self.weeklyTaskFinished = true
        self:updateButtonHighlight()
    end
    self.weeklyFinishedCount = finished
    self.weeklyDifficultyPending = data.difficulty == 0 or data.weeklyProgressFinished
    self:renderWeekly()
end

--  Actions

function TaskBoardController:selectDifficulty(difficultyId)
    local id = tonumber(difficultyId) or 0
    if id <= 0 then
        return
    end
    g_game.weeklyTaskAction(WEEKLY_ACTION_SELECT_DIFFICULTY, id)
    self.weeklyDifficultyPending = false
    if self:getPanel('weekly') then
        self:renderDifficultyDialog()
    end
end

function TaskBoardController:deliverItem(item)
    -- the server takes the whole amount of the task at once
    self:confirm(tr('Confirm'), tr('Do you really want to deliver %dx %s?', item.total, item.itemName), function()
        g_game.weeklyTaskAction(WEEKLY_ACTION_DELIVER_ITEM, item.slotIndex)
    end, tr('Ok'), tr('Cancel'), true)
end

-- The server counts what the character owns only when it sends the board, so ask
-- for it again when the amount of a delivery item changes with the tab on screen.
function TaskBoardController:getDeliveryCounts()
    local player = g_game.getLocalPlayer()
    if not player or not player.getInventoryCount then
        return nil
    end
    local counts = {}
    for _, item in ipairs(self.weeklyItems) do
        if not item.delivered and item.itemId > 0 then
            counts[#counts + 1] = item.itemId .. ':' .. player:getInventoryCount(item.itemId, 0)
        end
    end
    return table.concat(counts, ',')
end

function TaskBoardController:onInventoryItemsChange()
    if not self.ui or self.activeTab ~= self.TAB_WEEKLY or self.weeklyDifficultyPending then
        return
    end
    local counts = self:getDeliveryCounts()
    if counts == nil or counts == self.deliveryCounts then
        return
    end
    self.deliveryCounts = counts
    -- one request for a burst of changes (looting, moving a stack)
    self:scheduleEvent(function()
        if self.ui and self.activeTab == self.TAB_WEEKLY then
            g_game.weeklyTaskAction(WEEKLY_ACTION_REFRESH_DATA, 0)
        end
    end, 250, 'refreshWeeklyDeliveries')
end

--  Delivery item right-click context menu

function TaskBoardController:showDeliveryItemMenu(itemId, itemName, mousePos)
    local menu = g_ui.createWidget('PopupMenu')
    menu:addOption(tr('Cyclopedia'), function()
        local cyc = modules.game_cyclopedia
        if not cyc then
            return
        end
        if controllerCyclopedia and controllerCyclopedia.ui and controllerCyclopedia.ui:isVisible() then
            cyc.SelectWindow('items', false)
        else
            cyc.show('items')
        end
        TaskBoardController:scheduleEvent(function()
            if cyc.Cyclopedia and cyc.Cyclopedia.ItemSearch then
                cyc.Cyclopedia.ItemSearch(itemName, false)
            end
        end, 100, "showDeliveryItemCyclopedia")
    end)
    menu:addOption(tr('Show in Market'), function()
        local market = modules.game_market
        if not market or not market.onRedirect then
            return
        end
        local thingType = g_things.getThingType(itemId, ThingCategoryItem)
        if not thingType then
            return
        end
        -- 0xF5 type 3; the Market opens with the item when the server answers (0xF6), never locally
        market.onRedirect(thingType)
    end)
    menu:display(mousePos)
end

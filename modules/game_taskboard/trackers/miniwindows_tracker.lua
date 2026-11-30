-- Kill Tracker mini window: prey creatures, bounty task and weekly kill tasks.
-- The state is kept here and the rows are rebuilt from it, so packets that arrive
-- before the window exists are not lost.

Tracker = Tracker or {}
Tracker.Prey = {}
Tracker.Bounty = {}
Tracker.Weekly = {}

local killTracker = nil
local trackerButton = nil

local PREY_IMAGES = '/images/game/prey/official/'
local TASK_IMAGES = '/game_taskboard/assets/images/'
local PREY_DURATION = 2 * 60 * 60
-- wildcard costs of the extensions; the server sends them with the prey reroll price
local autoRerollCost = 1
local lockPreyCost = 5

-- same values as modules/game_prey/prey.lua
local PREY_BONUS_DAMAGE_BOOST = 0
local PREY_BONUS_DAMAGE_REDUCTION = 1
local PREY_BONUS_XP_BONUS = 2
local PREY_BONUS_IMPROVED_LOOT = 3
local PREY_OPTION_TOGGLE_AUTOREROLL = 1
local PREY_OPTION_TOGGLE_LOCK_PREY = 2

-- row geometry, measured from the reference
local ROW_HEIGHT = 19
local ROW_SPACING = 3
local ROWS_TOP = 22
local SECTION_GAP = 14
local LAST_SECTION_GAP = 9
local WINDOW_CHROME = 20 -- header and borders around the contents panel

local FILL_PROGRESS = '#c28400'
local FILL_COMPLETED = '#00aa00'

-- creature sprites are scaled to fit the same box as the placeholder icon
local CREATURE_BOX = 18
local CREATURE_CENTER = { x = 14, y = 9 } -- centre of that box inside the row
local NAME_MAX_WIDTH = 106

local PREY_BONUS_IMAGES = {
    [PREY_BONUS_DAMAGE_BOOST] = 'prey-bonus-damage-boost-small',
    [PREY_BONUS_DAMAGE_REDUCTION] = 'prey-bonus-damage-reduction-small',
    [PREY_BONUS_XP_BONUS] = 'prey-bonus-improved-xp-small',
    [PREY_BONUS_IMPROVED_LOOT] = 'prey-bonus-improved-loot-small'
}

local preySlots = {}
local bountyTask = nil
local weeklyTasks = {}

local function raceInfo(raceId)
    local race = raceId > 0 and g_things.getRaceData(raceId) or nil
    local name = race and race.name or ''
    return name ~= '' and name:capitalizeWords() or tr('Unknown'), race and race.outfit or nil
end

local function openPreyDialog()
    if modules.game_prey then
        modules.game_prey.show()
    end
end

local function openTaskBoard(tab)
    TaskBoardController:show()
    TaskBoardController:selectTab(tab)
end

-- ---------------------------------------------------------------- rows

local ICONS = {
    prey = { x = 27, y = 2, width = 15, height = 15 },
    bounty = { x = 30, y = 5, width = 9, height = 9, image = TASK_IMAGES .. 'icon-currency-bountypoints' },
    weekly = { x = 29, y = 4, width = 11, height = 11, image = TASK_IMAGES .. 'task-tokens' }
}

local function createRow(section, index, kind)
    local row = g_ui.createWidget('KillTrackerRow', section.rows)
    row:setId(kind .. index)
    row:addAnchor(AnchorTop, 'parent', AnchorTop)
    row:addAnchor(AnchorLeft, 'parent', AnchorLeft)
    row:addAnchor(AnchorRight, 'parent', AnchorRight)
    row:setMarginTop((index - 1) * (ROW_HEIGHT + ROW_SPACING))

    local icon = ICONS[kind]
    row.kind:setSize({ width = icon.width, height = icon.height })
    row.kind:setMarginLeft(icon.x)
    row.kind:setMarginTop(icon.y)
    if icon.image then
        row.kind:setImageSource(icon.image)
    end
    if kind == 'weekly' then
        row.placeholder:setImageSource(TASK_IMAGES .. 'icon-arbitrarymonster')
        row.placeholder:setSize({ width = 18, height = 14 })
        row.placeholder:setMarginTop(2)
    end
    return row
end

-- UICreature draws a 64x64 canvas into the widget, so the widget is enlarged until the
-- visible part of the sprite fills the box
local function fitCreature(row)
    local creature = row.creature:getCreature()
    local size = creature and creature:getExactSize() or 0
    local canvas = math.floor(64 * CREATURE_BOX / (size > 0 and size or 32) + 0.5)
    row.creature:setSize({ width = canvas, height = canvas })
    row.creature:setMarginLeft(CREATURE_CENTER.x - math.floor(canvas / 2))
    row.creature:setMarginTop(CREATURE_CENTER.y - math.floor(canvas / 2))
end

-- the size is only right after the sprite is loaded, which happens in the background
local function refitCreature(row)
    fitCreature(row)
    for _, delay in ipairs({ 100, 500, 2000 }) do
        scheduleEvent(function()
            if not row:isDestroyed() then
                fitCreature(row)
            end
        end, delay)
    end
end

local function setCreature(row, outfit)
    local visible = outfit ~= nil and (outfit.type or 0) > 0 or outfit ~= nil and (outfit.auxType or 0) > 0
    if visible then
        row.creature:setOutfit(outfit)
        row.creature:setCenter(true)
        refitCreature(row)
    end
    row.creature:setVisible(visible)
    row.placeholder:setVisible(not visible)
end

local function setProgress(row, ratio, color)
    local width = math.floor(93 * math.max(0, math.min(1, ratio)))
    if ratio > 0 then
        width = math.max(1, width)
    end
    row.bar.fill:setBackgroundColor(color or FILL_PROGRESS)
    row.bar.fill:setWidth(width)
    row.bar.fill:setVisible(width > 0)
end

-- long names are cut by their width, ending with "..."
local function setName(row, name)
    row.name:setText(name)
    local length = #name
    while length > 1 and row.name:getTextSize().width > NAME_MAX_WIDTH do
        length = length - 1
        row.name:setText(name:sub(1, length) .. '...')
    end
end

-- ---------------------------------------------------------------- sections

local function preyOptionImage(option)
    local player = g_game.getLocalPlayer()
    local wildcards = player and player:getResourceBalance(ResourceTypes.PREY_WILDCARDS) or 0
    if option == PREY_OPTION_TOGGLE_AUTOREROLL then
        local failing = wildcards < autoRerollCost and '-failing' or ''
        return PREY_IMAGES .. 'prey-auto-reroll-enabled' .. failing
    elseif option == PREY_OPTION_TOGGLE_LOCK_PREY then
        local failing = wildcards < lockPreyCost and '-failing' or ''
        return PREY_IMAGES .. 'prey-lock-prey-enabled' .. failing
    end
    return PREY_IMAGES .. 'prey-auto-extend-disabled'
end

local function preyTooltip(data)
    if data.state ~= 'active' then
        return tr('Inactive prey.\n\nUse the prey dialog to activate it. You can open the prey dialog by ' ..
            'clicking in this window.')
    end
    local minutes = math.floor(data.timeLeft / 60)
    return tr('Creature: %s\nDuration: %02d:%02d\n\nClick in this window to open the prey dialog.', data.name,
        math.floor(minutes / 60), minutes % 60)
end

local function fillPreyRow(row, data)
    local active = data.state == 'active'
    setCreature(row, active and data.outfit or nil)
    setName(row, active and data.name or tr('Inactive'))
    row.kind:setImageSource(PREY_IMAGES .. (PREY_BONUS_IMAGES[data.bonusType] or 'prey-bonus-none-small'))
    setProgress(row, active and data.timeLeft / PREY_DURATION or 0)
    row.option:setImageSource(preyOptionImage(data.option))
    row.option:setVisible(true)
    row:setTooltip(preyTooltip(data))
    row.onClick = openPreyDialog
end

local function preyEntries()
    local entries = {}
    for slot = 0, 2 do
        local data = preySlots[slot]
        if data and data.state ~= 'locked' then
            entries[#entries + 1] = data
        end
    end
    if #entries == 0 then
        entries[1] = { state = 'inactive' }
    end
    return entries
end

local function fillBountyRow(row, task)
    row.onClick = function()
        openTaskBoard(TaskBoardController.TAB_BOUNTY)
    end
    if not task then
        setCreature(row, nil)
        setName(row, tr('Inactive'))
        setProgress(row, 0)
        row:setTooltip(tr('Inactive Task.\n\nClick in this window to open the Task Board dialog. ' ..
            'Select a monster to start a new task.'))
        return
    end
    setCreature(row, task.outfit)
    setName(row, task.name)
    setProgress(row, task.completed and 1 or task.current / math.max(1, task.total),
        task.completed and FILL_COMPLETED or FILL_PROGRESS)
    local text = task.completed and tr('Click in this window to open the Task Board dialog. Claim your reward.') or
        tr('Click in this window to open the Task Board dialog.')
    row:setTooltip(tr('Bounty Task: %s\nProgress: %d/%d kills\n\n%s', task.name, task.current, task.total, text))
end

local function fillWeeklyRow(row, task)
    row.onClick = function()
        openTaskBoard(TaskBoardController.TAB_WEEKLY)
    end
    if not task then
        setCreature(row, nil)
        setName(row, tr('Expired'))
        setProgress(row, 0)
        row:setTooltip(tr('Expired Task.\n\nClick in this window to open the Task Board dialog. ' ..
            'Claim your reward to start a new task.'))
        return
    end
    setCreature(row, task.outfit)
    setName(row, task.name)
    setProgress(row, task.completed and 1 or task.current / math.max(1, task.total),
        task.completed and FILL_COMPLETED or FILL_PROGRESS)
    row:setTooltip(tr('Weekly Task: %s\nProgress: %d/%d kills', task.name, task.current, task.total) ..
        (task.completed and ('\n' .. tr('Completed!')) or '') .. '\n\n' ..
        tr('Click in this window to open the Task Board dialog.'))
end

local function updateWindowHeight()
    local contents = killTracker.contentsPanel
    local total = 0
    for _, section in ipairs(contents:getChildren()) do
        total = total + section:getHeight()
    end

    local maximum = total + WINDOW_CHROME
    local border = killTracker:getChildById('bottomResizeBorder')
    local expanded = killTracker:getHeight() >= border:getMaximum()
    border:setMinimum(ROWS_TOP + ROW_HEIGHT + WINDOW_CHROME)
    border:setMaximum(maximum)
    if not killTracker:isOn() and (expanded or killTracker:getHeight() > maximum) then
        killTracker:setHeight(maximum)
    end
end

local function renderSection(id, title, entries, fill)
    local section = killTracker.contentsPanel[id]
    section.title:setText(title)
    section.rows:destroyChildren()
    local count = math.max(1, #entries)
    for index = 1, count do
        fill(createRow(section, index, id), entries[index])
    end
    local gap = id == 'weekly' and LAST_SECTION_GAP or SECTION_GAP
    section:setHeight(ROWS_TOP + count * ROW_HEIGHT + (count - 1) * ROW_SPACING + gap)
end

local function renderPrey()
    if killTracker then
        renderSection('prey', tr('Prey Creatures'), preyEntries(), fillPreyRow)
        updateWindowHeight()
    end
end

local function renderBounty()
    if killTracker then
        renderSection('bounty', tr('Bounty Task'), { bountyTask }, fillBountyRow)
        updateWindowHeight()
    end
end

local function renderWeekly()
    if killTracker then
        renderSection('weekly', tr('Weekly Tasks'), weeklyTasks, fillWeeklyRow)
        updateWindowHeight()
    end
end

local function renderAll()
    renderPrey()
    renderBounty()
    renderWeekly()
end

-- ---------------------------------------------------------------- prey

-- changes the rows in place: rebuilding them on every tick would drop the hover and the tooltip
local function updatePreyRows(update)
    if not killTracker then
        return
    end
    local rows = killTracker.contentsPanel.prey.rows
    for index, data in ipairs(preyEntries()) do
        local row = rows:getChildById('prey' .. index)
        if row then
            update(row, data)
        end
    end
end

local function setPreySlot(slot, data)
    preySlots[slot] = data
    renderPrey()
end

local preyEvents = {
    onPreyLocked = function(slot)
        setPreySlot(slot, { state = 'locked' })
    end,
    onPreyInactive = function(slot)
        setPreySlot(slot, { state = 'inactive' })
    end,
    onPreyActive = function(slot, name, outfit, bonusType, bonusValue, bonusGrade, timeLeft, nextFreeReroll, wildcards,
                            option)
        setPreySlot(slot, {
            state = 'active',
            name = name:capitalizeWords(),
            outfit = outfit,
            bonusType = bonusType,
            timeLeft = timeLeft,
            option = option
        })
    end,
    onPreySelection = function(slot)
        setPreySlot(slot, { state = 'inactive' })
    end,
    -- the slot keeps its bonus while a new creature has to be chosen
    onPreySelectionChangeMonster = function(slot, names, outfits, bonusType)
        setPreySlot(slot, { state = 'inactive', bonusType = bonusType })
    end,
    onPreyListSelection = function(slot)
        setPreySlot(slot, { state = 'inactive' })
    end,
    onPreyTimeLeft = function(slot, timeLeft)
        local data = preySlots[slot]
        if data and data.state == 'active' then
            data.timeLeft = timeLeft
            updatePreyRows(function(row, entry)
                if entry == data then
                    setProgress(row, data.timeLeft / PREY_DURATION)
                    row:setTooltip(preyTooltip(data))
                end
            end)
        end
    end,
    onResourcesBalanceChange = function(balance, oldBalance, resourceType)
        if resourceType == ResourceTypes.PREY_WILDCARDS then
            updatePreyRows(function(row, data)
                row.option:setImageSource(preyOptionImage(data.option))
            end)
        end
    end,
    onPreyRerollPrice = function(price, bonusCost, pickCost)
        -- old protocols send zero
        autoRerollCost = (bonusCost or 0) > 0 and bonusCost or 1
        lockPreyCost = (pickCost or 0) > 0 and pickCost or 5
        updatePreyRows(function(row, data)
            row.option:setImageSource(preyOptionImage(data.option))
        end)
    end
}

function Tracker.Prey.connect()
    connect(g_game, preyEvents)
end

function Tracker.Prey.disconnect()
    disconnect(g_game, preyEvents)
end

-- ---------------------------------------------------------------- bounty

function Tracker.Bounty.setInactive()
    bountyTask = nil
    renderBounty()
end

function Tracker.Bounty.onKillUpdate(raceId, currentKills, totalKills, isCompleted)
    local name, outfit = raceInfo(raceId)
    bountyTask = {
        name = name,
        outfit = outfit,
        current = currentKills,
        total = totalKills,
        completed = isCompleted == 1
    }
    renderBounty()
end

-- ---------------------------------------------------------------- weekly

function Tracker.Weekly.clearAll()
    weeklyTasks = {}
    renderWeekly()
end

function Tracker.Weekly.loadFromServerData(monsters, expired)
    weeklyTasks = {}
    for _, monster in ipairs(not expired and monsters or {}) do
        if #weeklyTasks >= MAX_WEEKLY_TRACKER_SLOTS then
            break
        end
        local raceId = tonumber(monster.raceId) or 0
        local name, outfit = tr('Any Creature'), nil
        if raceId > 0 then
            name, outfit = raceInfo(raceId)
        end
        table.insert(weeklyTasks, {
            raceId = raceId,
            name = name,
            outfit = outfit,
            current = tonumber(monster.current) or 0,
            total = tonumber(monster.total) or 0,
            completed = (tonumber(monster.state) or 0) == 1
        })
    end
    renderWeekly()
end

function Tracker.Weekly.onKillUpdate(raceId, currentKills, totalKills, isCompleted)
    for _, task in ipairs(weeklyTasks) do
        if task.raceId == raceId then
            task.current = currentKills
            task.total = totalKills
            task.completed = isCompleted == 1
            renderWeekly()
            return
        end
    end
end

-- ---------------------------------------------------------------- window

function Tracker.reset()
    preySlots = {}
    autoRerollCost = 1
    lockPreyCost = 5
    bountyTask = nil
    weeklyTasks = {}
    renderAll()
end

function TaskBoardController:initTracker()
    if killTracker then
        self:checkTracker()
        return
    end

    g_ui.importStyle('/modules/game_taskboard/trackers/styles/kill_tracker.otui')
    killTracker = g_ui.createWidget('TaskBoardKillTracker')
    killTracker:setup()

    for _, id in ipairs({ 'contextMenuButton', 'newWindowButton', 'toggleFilterButton', 'lockButton' }) do
        local button = killTracker:recursiveGetChildById(id)
        if button then
            button:setVisible(false)
        end
    end

    -- one pixel inwards, so the frame stays visible around the buttons and the scrollbar
    killTracker:getChildById('closeButton'):setMarginRight(4)
    local scrollBar = killTracker:getChildById('miniwindowScrollBar')
    scrollBar:setMarginTop(17)
    scrollBar:setMarginRight(4)
    scrollBar:setMarginBottom(4)

    killTracker:close(true)
    renderAll()

    killTracker.onOpen = function()
        if trackerButton then
            trackerButton:setOn(true)
        end
    end
    killTracker.onClose = function()
        if trackerButton then
            trackerButton:setOn(false)
        end
    end

    Keybind.new("Windows", "Show/Hide kill tracker", "", "")
    Keybind.bind("Windows", "Show/Hide kill tracker", { {
        type = KEY_DOWN,
        callback = function()
            self:toggleTracker()
        end
    } })

    self:checkTracker()
end

function TaskBoardController:terminateTracker()
    Tracker.Prey.disconnect()
    Keybind.delete("Windows", "Show/Hide kill tracker")
    if trackerButton then
        trackerButton:destroy()
        trackerButton = nil
    end
    if killTracker then
        killTracker:destroy()
        killTracker = nil
    end
end

function TaskBoardController:checkTracker()
    if not g_game.getFeature(GamePrey) then
        return
    end
    if not trackerButton then
        trackerButton = modules.game_mainpanel.addToggleButton('taskboardTrackerButton', tr('Kill Tracker'),
            '/images/options/button_prey', function()
                self:toggleTracker()
            end, false, 9)
    end
end

function TaskBoardController:toggleTracker()
    if not killTracker then
        return
    end
    if killTracker:isVisible() then
        killTracker:close()
        return
    end
    if not killTracker:getParent() then
        local panel = modules.game_interface.findContentPanelAvailable(killTracker, killTracker:getMinimumHeight())
        if not panel then
            return
        end
        killTracker:setParent(panel)
    end
    killTracker:open()
    updateWindowHeight()
end

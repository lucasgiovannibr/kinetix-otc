-- Preferred List - methods added to TaskBoardController
-- Drawn over the Task Board window. The list keeps only the visible rows as widgets.
local ROW_HEIGHT = 36
local LIST_HEIGHT = 371
local SLOT_X = 10
local MAIN_SLOT_Y = 39
local EXTRA_SLOT_Y = 114
local EXTRA_SLOT_STEP = 79
local IMAGES = '/game_taskboard/assets/images/'

local HELP_PREFERRED = 'Will be rolled 5 times more often.'
local HELP_UNWANTED = 'Will never be rolled.'

local cachedRaceIds = {}
local cachedSlots = {}
-- set of the creatures the server accepts; nil when it did not tell (then the Bestiary stars decide)
local acceptedRaceIds = nil

-- Drawing a creature for the first time reads its sprites on the spot, which stalls the
-- scrolling. New ones are therefore filled in a few at a time, once the list rests.
local drawnRaces = {}
local LOAD_DELAY = 80 -- ms without scrolling before new creatures are drawn
local LOAD_INTERVAL = 16
local LOAD_BATCH = 2
local MEASURE_DELAY = 100 -- ms for a new row to be on screen, with its sprites loaded
-- whether the art of an outfit fits the 32px box, known once it was measured
local smallArt = {}

local function titleCase(text)
    return (text:gsub("(%a)([%w']*)", function(first, rest)
        return first:upper() .. rest
    end))
end

-- Bounty tasks are rolled from creatures of 2 to 5 Bestiary stars (easy to challenging), the
-- client category of the race (Canary settings: minimumStars/maximumStars of each difficulty)
local MIN_BOUNTY_CATEGORY = 2
local MAX_BOUNTY_CATEGORY = 5
local SEARCH_DELAY = 100

-- name, outfit and whether it can be rolled, read once per race
local raceCache = {}

local function getRaceInfo(raceId)
    local info = raceCache[raceId]
    if not info then
        local data = raceId > 0 and g_things.getRaceData(raceId) or nil
        local name = titleCase(data and data.name ~= '' and data.name or 'Unknown')
        local category = data and tonumber(data.category) or 0
        info = {
            name = name,
            lower = name:lower(),
            outfit = data and data.outfit or nil,
            rollable = data ~= nil and data.hasCategory == true and category >= MIN_BOUNTY_CATEGORY and
                category <= MAX_BOUNTY_CATEGORY
        }
        raceCache[raceId] = info
    end
    return info
end

local function getRace(raceId)
    local info = getRaceInfo(raceId)
    return info.name, info.outfit
end

-- Art that fits the 32px box is drawn at its own size, anything larger is shrunk into it.
-- The creature is rendered into a 64px buffer, of which creature-size is the drawn side.
local function fitCreature(widget, small)
    local side = small and 64 or 32
    widget:setCreatureSize(side)
    widget:setSize({ width = side, height = side })
    widget:setMarginLeft(4 + math.floor((32 - side) / 2))
    widget:setMarginTop(2 + math.floor((32 - side) / 2))
end

-- Only for a creature already on screen: before its sprites are loaded getExactSize answers 32.
-- It also remembers that first answer, which setting another outfit drops.
local function measureArt(widget, outfit)
    local creature = widget:getCreature()
    local other = table.copy(outfit)
    other.head = outfit.head == 1 and 0 or 1
    creature:setOutfit(other)
    creature:setOutfit(outfit)
    return creature:getExactSize() <= 32
end

local function getBox(self)
    return self.ui and self.ui.preferred
end

--  Open / close

function TaskBoardController:isPreferredOpen()
    local box = getBox(self)
    return box ~= nil and box:isVisible()
end

function TaskBoardController:showPreferred()
    local box = getBox(self)
    if not box or box:isVisible() then
        return
    end

    self.searchText = ''
    self.selectedRaceId = 0
    box.list.search:setText('', true)
    self.ui.preferredOverlay:setVisible(true)
    box:setVisible(true)
    self.ui.preferredOverlay:raise()
    box:raise()

    self:rebuildAvailableMonsters()
    self:rebuildPreferredSlots()
    g_game.bountyPreferredAction(BOUNTY_PREF_ACTION_REQUEST, 0, 0)
end

function TaskBoardController:hidePreferred()
    local box = getBox(self)
    if not box then
        return
    end
    self.ui.preferredOverlay:setVisible(false)
    box:setVisible(false)
    self.selectedRaceId = 0
    self:cancelPreferredEvents()
end

-- the creature batches use the plain scheduler (see scheduleCreatureLoad)
function TaskBoardController:cancelPreferredEvents()
    removeEvent(self.creatureLoadEvent)
    removeEvent(self.creatureMeasureEvent)
    self.creatureLoadEvent = nil
    self.creatureMeasureEvent = nil
end

function TaskBoardController:setupPreferred()
    local box = self.ui.preferred
    local list = box.list

    -- the list is filtered once typing pauses
    list.search.onTextChange = function(_, text)
        self.searchText = text
        self:scheduleEvent(function()
            self:rebuildAvailableMonsters()
        end, SEARCH_DELAY, 'preferredSearch')
    end
    list.clear.onClick = function()
        list.search:setText('')
    end

    list.area.scrollBar.onValueChange = function()
        self:renderMonsterRows()
    end
    list.area.rows.onMouseWheel = function(_, _, direction)
        local scrollBar = list.area.scrollBar
        local step = direction == MouseWheelUp and -ROW_HEIGHT or ROW_HEIGHT
        scrollBar:setValue(scrollBar:getValue() + step)
        return true
    end

    box.slots.preferredHelp:setMarginLeft(box.slots.preferredLabel:getMarginLeft() +
        box.slots.preferredLabel:getTextSize().width + 6)
    box.slots.unwantedHelp:setMarginLeft(box.slots.unwantedLabel:getMarginLeft() +
        box.slots.unwantedLabel:getTextSize().width + 6)
    box.slots.preferredHelp:setTooltip(tr(HELP_PREFERRED))
    box.slots.unwantedHelp:setTooltip(tr(HELP_UNWANTED))
    box.close.onClick = function()
        self:hidePreferred()
    end
end

--  Server data

function TaskBoardController:onPreferredServerData(slots, removeCost, availableRaceIds)
    cachedSlots = slots or {}
    cachedRaceIds = availableRaceIds or {}
    if self:isPreferredOpen() then
        self:rebuildAvailableMonsters()
        self:rebuildPreferredSlots()
    end
end

function TaskBoardController:setAcceptedPreferredRaces(raceIds)
    acceptedRaceIds = raceIds
    if self:isPreferredOpen() then
        self:rebuildAvailableMonsters()
    end
end

function TaskBoardController:resetPreferredData()
    acceptedRaceIds = nil
    cachedSlots = {}
    cachedRaceIds = {}
    self.allAvailableMonsters = {}
    self.searchText = ''
    self.selectedRaceId = 0
end

--  Creature list

function TaskBoardController:rebuildAvailableMonsters()
    if not getBox(self) then
        return
    end

    local used = {}
    for _, slot in ipairs(cachedSlots) do
        used[tonumber(slot.preferred) or 0] = true
        used[tonumber(slot.unwanted) or 0] = true
    end

    local function isRollable(raceId)
        if acceptedRaceIds then
            return acceptedRaceIds[raceId] == true
        end
        return getRaceInfo(raceId).rollable
    end

    -- Only creatures the board can roll; assets without Bestiary data list them all
    local anyRollable = acceptedRaceIds ~= nil
    for _, raceId in ipairs(cachedRaceIds) do
        if isRollable(raceId) then
            anyRollable = true
            break
        end
    end

    local filter = (self.searchText or ''):lower()
    local monsters = {}
    for _, raceId in ipairs(cachedRaceIds) do
        local info = getRaceInfo(raceId)
        if not used[raceId] and (isRollable(raceId) or not anyRollable) then
            if filter == '' or info.lower:find(filter, 1, true) then
                table.insert(monsters, { raceId = raceId, name = info.name, outfit = info.outfit })
            end
        end
    end
    table.sort(monsters, function(a, b)
        return a.name < b.name
    end)
    self.allAvailableMonsters = monsters

    -- A creature that left the list can no longer be assigned
    local stillListed = false
    for _, monster in ipairs(monsters) do
        stillListed = stillListed or monster.raceId == self.selectedRaceId
    end
    if not stillListed then
        self.selectedRaceId = 0
    end

    local scrollBar = getBox(self).list.area.scrollBar
    scrollBar:setMinimum(0)
    scrollBar:setMaximum(math.max(0, #monsters * ROW_HEIGHT - LIST_HEIGHT))
    self:renderMonsterRows()
end

function TaskBoardController:renderMonsterRows()
    local box = getBox(self)
    if not box then
        return
    end

    local rows = box.list.area.rows
    local needed = math.ceil(LIST_HEIGHT / ROW_HEIGHT) + 1
    while rows:getChildCount() < needed do
        local row = g_ui.createWidget('TaskBoardMonsterRow', rows)
        row:addAnchor(AnchorTop, 'parent', AnchorTop)
        row:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        row.onClick = function(widget)
            self:selectMonster(widget.raceId)
        end
    end

    local offset = box.list.area.scrollBar:getValue()
    local first = math.floor(offset / ROW_HEIGHT)
    for index, row in ipairs(rows:getChildren()) do
        local position = first + index
        local monster = self.allAvailableMonsters[position]
        row:setVisible(monster ~= nil)
        if monster then
            row:setMarginTop((position - 1) * ROW_HEIGHT - offset)
            if row.raceId ~= monster.raceId then
                row.raceId = monster.raceId
                row.name:setText(monster.name)
                row.pendingOutfit = monster.outfit
                row.unmeasured = nil
                row.creature:setVisible(false)
                row.loading:setVisible(monster.outfit ~= nil)
                -- already drawn once: its sprites are at hand
                if drawnRaces[monster.raceId] then
                    self:drawRowCreature(row)
                end
            end
            local selected = monster.raceId == self.selectedRaceId
            -- colours in taskboard.otui (TaskBoardMonsterRow): even rows on, the chosen one checked
            row:setOn(position % 2 == 0)
            row:setChecked(selected)
        end
    end
    -- scheduling again drops the previous wait, so nothing loads while scrolling goes on
    self:scheduleCreatureLoad(LOAD_DELAY)
    self:scheduleCreatureMeasure()
end

function TaskBoardController:drawRowCreature(row)
    local outfit = row.pendingOutfit
    if not outfit then
        return
    end
    row.pendingOutfit = nil
    -- The list stays still; only the chosen creatures walk
    row.creature:setOutfit(outfit)
    -- some creatures animate even standing (wisps, wyverns), which this turns off
    row.creature:getCreature():setAnimate(false)
    -- shrunk until measured, so it never covers the rows around it
    local small = smallArt[outfit.type]
    fitCreature(row.creature, small == true)
    row.creature:setVisible(true)
    row.loading:setVisible(false)
    drawnRaces[row.raceId] = true
    if small == nil and (outfit.type or 0) > 0 then
        row.unmeasured = outfit
        self:scheduleCreatureMeasure()
    end
end

function TaskBoardController:scheduleCreatureMeasure()
    removeEvent(self.creatureMeasureEvent)
    self.creatureMeasureEvent = scheduleEvent(function()
        self.creatureMeasureEvent = nil
        self:measureCreatures()
    end, MEASURE_DELAY)
end

function TaskBoardController:measureCreatures()
    local box = getBox(self)
    if not box or not box:isVisible() then
        return
    end
    local rows = box.list.area.rows
    local bottom = rows:getY() + rows:getHeight()
    for _, row in ipairs(rows:getChildren()) do
        -- a row below the list was never painted, it is measured once scrolled into view
        local outfit = row.unmeasured
        if outfit and row:isExplicitlyVisible() and row:getY() < bottom then
            row.unmeasured = nil
            smallArt[outfit.type] = measureArt(row.creature, outfit)
            fitCreature(row.creature, smallArt[outfit.type])
        end
    end
end

-- Not Controller:scheduleEvent: it cancels a named event that is scheduled again from
-- inside itself, which the batches need
function TaskBoardController:scheduleCreatureLoad(delay)
    removeEvent(self.creatureLoadEvent)
    self.creatureLoadEvent = scheduleEvent(function()
        self.creatureLoadEvent = nil
        self:loadPendingCreatures()
    end, delay)
end

function TaskBoardController:loadPendingCreatures()
    local box = getBox(self)
    if not box or not box:isVisible() then
        return
    end
    local loaded = 0
    for _, row in ipairs(box.list.area.rows:getChildren()) do
        if row:isExplicitlyVisible() and row.pendingOutfit then
            if loaded == LOAD_BATCH then
                self:scheduleCreatureLoad(LOAD_INTERVAL)
                return
            end
            self:drawRowCreature(row)
            loaded = loaded + 1
        end
    end
end

function TaskBoardController:selectMonster(raceId)
    self.selectedRaceId = tonumber(raceId) or 0
    self:renderMonsterRows()
    self:refreshPreferredButtons()
end

--  Slots

-- Prices sent by the server with the Elite state; the fixed ones match the Canary defaults
function TaskBoardController:getPreferredClearCost()
    local data = self.eliteData
    return data and data.preferredClearCost or PREFERRED_CLEAR_COST
end

-- each slot costs one base more than the previous one; the first is free
function TaskBoardController:getPreferredUnlockCost(slotNum)
    local data = self.eliteData
    local base = data and data.preferredUnlockBaseCost
    if base then
        return math.max(0, slotNum - 1) * base
    end
    return PREFERRED_UNLOCK_COST[slotNum] or 0
end

local function getSlotData(slotNum)
    for index, slot in ipairs(cachedSlots) do
        if (tonumber(slot.slot) or index) == slotNum then
            return slot
        end
    end
    return nil
end

local function isUnlocked(slotNum)
    local data = getSlotData(slotNum)
    return slotNum == 1 or (data ~= nil and tonumber(data.locked) ~= 1)
end

local function drawChoice(self, widgets, slotNum, raceId, isPreferred)
    local preview, button, price = widgets.preview, widgets.button, widgets.price
    local assigned = raceId > 0

    preview.creature:setVisible(false)
    preview:setTooltip('')
    if assigned then
        local name, outfit = getRace(raceId)
        preview:setTooltip(name)
        if outfit then
            self:animateCreature(preview.creature, outfit)
            preview.creature:setVisible(true)
        end
    end

    price:setVisible(assigned)
    price.value:setText(self:getPreferredClearCost())
    button:setMarginTop(assigned and 5 or 20)
    -- read by refreshPreferredButtons
    button.choiceAssigned = assigned
    if assigned then
        button:setText(tr('Clear'))
        button.onClick = function()
            self:clearPreference(slotNum, isPreferred)
        end
    else
        button:setText(tr('Assign'))
        button.onClick = function()
            self:assignPreference(slotNum, isPreferred)
        end
    end
end

-- Only the buttons depend on the selection and on the balance: the slots and their walking
-- creatures stay as they are
function TaskBoardController:refreshPreferredButtons()
    local box = getBox(self)
    if not box then
        return
    end
    local balance = self:getBalance(ResourceTypes.BOUNTY_POINTS)
    local selected = (self.selectedRaceId or 0) > 0
    -- getChildById: "unlock" is also a UIWidget method, which widget.unlock returns on an open slot
    for _, widget in ipairs(box.slots.area:getChildren()) do
        for _, id in ipairs({ 'preferredButton', 'unwantedButton' }) do
            local button = widget:getChildById(id)
            if button then
                button:setEnabled(button.choiceAssigned and balance >= self:getPreferredClearCost() or
                    (not button.choiceAssigned and selected))
            end
        end
        local unlock = widget:getChildById('unlock')
        if unlock then
            -- the server always unlocks the next slot in order
            local affordable = balance >= (unlock.cost or 0)
            unlock:setEnabled(unlock.isNextSlot == true and affordable)
            unlock:setTooltip(not unlock.isNextSlot and tr('You must unlock the previous slots first.') or
                not affordable and tr('You do not have enough Bounty Points.') or '')
        end
    end
end

function TaskBoardController:rebuildPreferredSlots()
    local box = getBox(self)
    if not box then
        return
    end

    local area = box.slots.area
    area:destroyChildren()
    local firstLocked = nil

    for slotNum = 1, PREFERRED_SLOTS do
        local unlocked = isUnlocked(slotNum)
        local widget = g_ui.createWidget(unlocked and 'TaskBoardPreferredSlot' or 'TaskBoardLockedSlot', area)
        widget:addAnchor(AnchorTop, 'parent', AnchorTop)
        widget:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        widget:setMarginLeft(SLOT_X)
        widget:setMarginTop(slotNum == 1 and MAIN_SLOT_Y or EXTRA_SLOT_Y + (slotNum - 2) * EXTRA_SLOT_STEP)

        if unlocked then
            local data = getSlotData(slotNum) or {}
            for _, price in ipairs({ widget.preferredPrice, widget.unwantedPrice }) do
                price.icon:setSize({ width = 9, height = 9 })
                price.icon:setImageSource(IMAGES .. 'icon-currency-bountypoints')
            end
            drawChoice(self, {
                preview = widget.preferred,
                button = widget.preferredButton,
                price = widget.preferredPrice
            }, slotNum, tonumber(data.preferred) or 0, true)
            drawChoice(self, {
                preview = widget.unwanted,
                button = widget.unwantedButton,
                price = widget.unwantedPrice
            }, slotNum, tonumber(data.unwanted) or 0, false)
        else
            firstLocked = firstLocked or slotNum
            local cost = self:getPreferredUnlockCost(slotNum)
            widget.price.icon:setSize({ width = 9, height = 9 })
            widget.price.icon:setImageSource(IMAGES .. 'icon-currency-bountypoints')
            widget.price.value:setText(cost)
            widget.unlock.cost = cost
            widget.unlock.isNextSlot = slotNum == firstLocked
            widget.unlock.onClick = function()
                self:buyPreferredSlot(slotNum, cost)
            end
        end
    end
    self:refreshPreferredButtons()
    addCurrencyTooltips(self.ui)
end

--  Actions
-- The server counts the slots from 0. The screen changes when it answers.

function TaskBoardController:assignPreference(slotNum, isPreferred)
    local raceId = self.selectedRaceId or 0
    if raceId == 0 then
        return
    end
    local action = isPreferred and BOUNTY_PREF_ACTION_SET_PREFERRED or BOUNTY_PREF_ACTION_SET_UNWANTED
    self.selectedRaceId = 0
    g_game.bountyPreferredAction(action, slotNum - 1, raceId)
    -- the slot itself changes when the server answers
    self:renderMonsterRows()
    self:refreshPreferredButtons()
end

function TaskBoardController:clearPreference(slotNum, isPreferred)
    local action = isPreferred and BOUNTY_PREF_ACTION_REMOVE_PREFERRED or BOUNTY_PREF_ACTION_REMOVE_UNWANTED
    local title = isPreferred and tr('Clear Preferred') or tr('Clear Unwanted')
    local message = isPreferred and tr('Remove preferred monster? This costs %d Bounty Points.', self:getPreferredClearCost()) or
                        tr('Remove unwanted monster? This costs %d Bounty Points.', self:getPreferredClearCost())
    self:confirm(title, message, function()
        g_game.bountyPreferredAction(action, slotNum - 1, 0)
    end)
end

function TaskBoardController:buyPreferredSlot(slotNum, price)
    self:confirm(tr('Unlock Slot'), tr('Unlock this preferred slot for %d Bounty Points?', price), function()
        g_game.bountyPreferredAction(BOUNTY_PREF_ACTION_BUY_SLOT, slotNum - 1, 0)
    end)
end

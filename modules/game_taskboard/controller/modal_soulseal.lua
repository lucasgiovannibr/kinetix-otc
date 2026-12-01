-- Soulseals window (Soulpit creature selection) - methods added to TaskBoardController
-- Opens when the server sends the Soulpit data. The list keeps only the visible rows as widgets.
local ROW_HEIGHT = 36
local LIST_HEIGHT = 186
local ROW_COLORS = { '#414141', '#484848' }
local ROW_SELECTED = '#585858'
local CATEGORIES = { 'All', 'Harmless', 'Trivial', 'Easy', 'Medium', 'Hard', 'Challenging' }

-- Creatures whose soul core item has another name (same list as the server)
local SOUL_CORE_VARIATIONS = {
    'horse', 'brown horse', 'grey horse', 'nomad', 'nomad blue', 'nomad female',
    'purple butterfly', 'butterfly', 'blue butterfly', 'red butterfly'
}

local entries = {}
local filtered = {}
local soulCoreNames = nil

-- Monster names that have a "<name> soul core" item; read once from the item list
local function getSoulCoreNames()
    if soulCoreNames then
        return soulCoreNames
    end
    local names, found = {}, false
    for _, thingType in ipairs(g_things.getThingTypes(ThingCategoryItem) or {}) do
        local name = (thingType:getName() or ''):lower():match('^(.-) soul core')
        if name then
            names[name] = true
            found = true
        end
    end
    -- Assets without soul cores: nothing to filter by
    if not found then
        return nil
    end
    for _, name in ipairs(SOUL_CORE_VARIATIONS) do
        names[name] = true
    end
    soulCoreNames = names
    return names
end

local function titleCase(text)
    return (text:gsub("(%a)([%w']*)", function(first, rest)
        return first:upper() .. rest
    end))
end

-- Small sprites are drawn at their own size and large ones shrunk into the row
local function fitCreature(widget)
    local creature = widget:getCreature()
    local small = creature ~= nil and creature:getExactSize() <= 32
    local side = small and 64 or 40
    widget:setCreatureSize(side)
    widget:setSize({ width = side, height = side })
    widget:setMarginLeft(3 + math.floor((32 - side) / 2))
    widget:setMarginTop(2 + math.floor((32 - side) / 2))
end

local function normalizeEntry(raw)
    local raceId = tonumber(raw.raceId) or 0
    local race = raceId > 0 and g_things.getRaceData(raceId) or nil
    local name = raw.name or (race and race.name) or tostring(raceId)
    name = titleCase(tostring(name))
    return {
        raceId = raceId,
        name = name,
        searchName = name:lower(),
        outfit = raw.outfit or (race and race.outfit) or nil,
        category = tonumber(raw.category) or 0,
        points = tonumber(raw.soulsealPoints) or 0,
        done = (tonumber(raw.done) or 0) == 1 or raw.done == true
    }
end

local function getSelected(self)
    for _, entry in ipairs(filtered) do
        if entry.raceId == self.soulsealRaceId then
            return entry
        end
    end
    return nil
end

--  Window

function TaskBoardController:createSoulsealWindow()
    local window = g_ui.createWidget('TaskBoardSoulsealWindow', g_ui.getRootWidget())
    local content = window.content

    for index, name in ipairs(CATEGORIES) do
        content.category:addOption(tr(name), index)
    end
    content.category.onOptionChange = function(_, _, data)
        self.soulsealCategory = data
        self:filterSoulseals()
    end
    content.search.onTextChange = function(_, text)
        self.soulsealSearch = text
        self:filterSoulseals()
    end
    content.clear.onClick = function()
        content.search:setText('')
    end

    content.list.scrollBar.onValueChange = function()
        self:renderSoulsealRows()
    end
    content.list.rows.onMouseWheel = function(_, _, direction)
        local scrollBar = content.list.scrollBar
        local step = direction == MouseWheelUp and -ROW_HEIGHT or ROW_HEIGHT
        scrollBar:setValue(scrollBar:getValue() + step)
        return true
    end

    content.cost.icon:setSize({ width = 9, height = 9 })
    content.cost.icon:setImageSource('/game_taskboard/assets/images/icon-currency-soulseals')
    window.balance.icon:setSize({ width = 9, height = 9 })
    window.balance.icon:setImageSource('/game_taskboard/assets/images/icon-currency-soulseals')

    content.fight.onClick = function()
        self:fightSoulseal()
    end
    window.close.onClick = function()
        self:hideSoulseal()
    end
    window.onEscape = function()
        self:hideSoulseal()
    end
    addCurrencyTooltips(window)
    return window
end

function TaskBoardController:showSoulseal()
    if not self.soulsealWindow then
        self.soulsealWindow = self:createSoulsealWindow()
    end
    self.soulsealWindow:show()
    self.soulsealWindow:raise()
    self.soulsealWindow:focus()
    self:filterSoulseals()
end

function TaskBoardController:closeSoulsealConfirmation()
    if self.soulsealConfirm then
        self.soulsealConfirm:destroy()
        self.soulsealConfirm = nil
    end
end

function TaskBoardController:hideSoulseal()
    self:closeSoulsealConfirmation()
    if self.soulsealWindow then
        self.soulsealWindow:destroy()
        self.soulsealWindow = nil
    end
    self:resetSoulsealState(false)
end

function TaskBoardController:resetSoulsealState(clearEntries)
    self.soulsealSearch = ''
    self.soulsealCategory = 1
    self.soulsealRaceId = 0
    filtered = {}
    if clearEntries then
        entries = {}
        -- another character may use another client version
        soulCoreNames = nil
    end
end

--  Server data

function TaskBoardController:onSoulsealsData(data)
    entries = {}
    local cores = getSoulCoreNames()
    for _, raw in ipairs(data or {}) do
        local entry = normalizeEntry(raw)
        if not cores or cores[entry.searchName] then
            table.insert(entries, entry)
        end
    end
    -- A new list from the Soulpit starts with no filter
    self:hideSoulseal()
    self:showSoulseal()
end

--  Drawing

function TaskBoardController:filterSoulseals()
    local window = self.soulsealWindow
    if not window then
        return
    end

    local search = (self.soulsealSearch or ''):lower()
    local category = self.soulsealCategory or 1
    filtered = {}
    for _, entry in ipairs(entries) do
        if (search == '' or entry.searchName:find(search, 1, true)) and (category == 1 or entry.category == category - 1) then
            table.insert(filtered, entry)
        end
    end
    -- Creatures already mastered go to the end
    table.sort(filtered, function(a, b)
        if a.done ~= b.done then
            return not a.done
        end
        if a.name ~= b.name then
            return a.name < b.name
        end
        return a.raceId < b.raceId
    end)

    if not getSelected(self) then
        self.soulsealRaceId = 0
    end

    local list = window.content.list
    list.empty:setVisible(#filtered == 0)
    list.empty:setText(#entries == 0 and tr('No Soulseal creatures available.') or tr('No creature matches the filters.'))
    list.scrollBar:setMinimum(0)
    list.scrollBar:setMaximum(math.max(0, #filtered * ROW_HEIGHT - LIST_HEIGHT))
    list.scrollBar:setValue(0)
    self:renderSoulsealRows()
    self:renderSoulsealSelection()
end

function TaskBoardController:renderSoulsealRows()
    local window = self.soulsealWindow
    if not window then
        return
    end

    local list = window.content.list
    local rows = list.rows
    while rows:getChildCount() < math.ceil(LIST_HEIGHT / ROW_HEIGHT) + 1 do
        local row = g_ui.createWidget('TaskBoardSoulsealRow', rows)
        row:addAnchor(AnchorTop, 'parent', AnchorTop)
        row:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        row.onClick = function(widget)
            self.soulsealRaceId = widget.raceId
            self:renderSoulsealRows()
            self:renderSoulsealSelection()
        end
        addCurrencyTooltips(row)
        -- the currency icon is hoverable, so it passes its click on to the row
        for _, child in ipairs(row:getChildren()) do
            if child:getTooltip() == 'Soulseals' then
                child.onClick = function()
                    signalcall(row.onClick, row)
                end
            end
        end
    end

    local offset = list.scrollBar:getValue()
    local first = math.floor(offset / ROW_HEIGHT)
    for index, row in ipairs(rows:getChildren()) do
        local position = first + index
        local entry = filtered[position]
        row:setVisible(entry ~= nil)
        if entry then
            row.raceId = entry.raceId
            row:setMarginTop((position - 1) * ROW_HEIGHT - offset)
            row.name:setText(entry.name)
            row.cost:setText(entry.points)
            row.done:setVisible(entry.done)
            row.creature:setVisible(entry.outfit ~= nil)
            if entry.outfit then
                row.creature:setOutfit(entry.outfit)
                fitCreature(row.creature)
            end
            local selected = entry.raceId == self.soulsealRaceId
            row:setBackgroundColor(selected and ROW_SELECTED or ROW_COLORS[(position - 1) % 2 + 1])
        end
    end
end

function TaskBoardController:renderSoulsealSelection()
    local window = self.soulsealWindow
    if not window then
        return
    end

    local content = window.content
    local balance = self:getBalance(ResourceTypes.SOULSEALS)
    window.balance.value:setText(comma_value(balance))

    local entry = getSelected(self)
    content.preview.creature:setVisible(entry ~= nil and entry.outfit ~= nil)
    if entry and entry.outfit then
        self:animateCreature(content.preview.creature, entry.outfit)
    end
    content.name:setText(entry and entry.name or '')
    content.cost.value:setText(entry and entry.points or 0)
    content.fight:setEnabled(entry ~= nil and not entry.done and balance >= entry.points)

    local hint = tr('Select a creature from the list.')
    if entry then
        if entry.done then
            hint = tr('Animus Mastery already unlocked for this creature.')
        elseif balance >= entry.points then
            hint = tr('Battle the chosen creature in the Soul Pit.')
        else
            hint = tr('You do not have enough Soulseals to fight this creature.')
        end
    end
    content.help:setTooltip(hint)
end

function TaskBoardController:refreshSoulsealAffordability()
    self:renderSoulsealSelection()
end

--  Actions

function TaskBoardController:fightSoulseal()
    local entry = getSelected(self)
    if not entry or entry.done or self:getBalance(ResourceTypes.SOULSEALS) < entry.points then
        return
    end

    self:closeSoulsealConfirmation()
    local box = g_ui.createWidget('TaskBoardSoulsealConfirm', g_ui.getRootWidget())
    self.soulsealConfirm = box
    addCurrencyTooltips(box)
    box.question:setText(tr('Are you sure you want to fight "%s" for %d', entry.name, entry.points))
    -- Wide enough for the text, the icon and the question mark
    box:setWidth(math.max(200, box.question:getTextSize().width + 52))
    box:getChildById('mark'):setText('?')

    local function yes()
        g_game.soulsealFightAction(entry.raceId)
        self:hideSoulseal()
    end
    local function no()
        self:closeSoulsealConfirmation()
    end
    box.ok.onClick = yes
    box.cancel.onClick = no
    box.onEnter = yes
    box.onEscape = no
    box:raise()
    box:focus()
end

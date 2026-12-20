-- "Join Team": filters and the list of published teams (y = window y - 70)

local ui = {}
local teams = {}
local hasList = false
local filters
local selectedLeader

-- TeamJoinPage.qml jitterTimeModel: "and up to" 0min, 15min, 30min, 1h, 2h, 3h, 6h, 12h "later"
JitterTimes = {
    { '0min', 0 }, { '15min', 15 }, { '30min', 30 }, { '1h', 60 }, { '2h', 120 }, { '3h', 180 }, { '6h', 360 },
    { '12h', 720 },
}

local function defaultFilters()
    local player = g_game.getLocalPlayer()
    local vocations = {}
    if player then
        vocations[baseVocation(player:getVocation())] = true
    end
    return {
        level = player and player:getLevel() or 0,
        vocations = vocations,
        types = { true, true, true, true },
        immediately = false,
        hour = nil,
        minute = nil,
        upTo = 0,
        minSize = 0,
        maxSize = 0,
        search = '',
    }
end

-- next time the clock shows hour:minute
function timestampFor(hour, minute)
    local now = os.time()
    local date = os.date('*t', now)
    date.hour, date.min, date.sec = hour, minute, 0
    local time = os.time(date)
    if time < now then
        time = time + 24 * 3600
    end
    return time
end

function formatStartTime(time)
    if time == 0 or time <= os.time() then
        return tr('Immediately') -- teamfinder_start_time_immediately
    end
    return os.date('%a %H:%M', time)
end

function formatLevels(minLevel, maxLevel)
    if minLevel == 0 and maxLevel == 0 then
        return tr('Any') -- any
    end
    if maxLevel == 0 then
        return minLevel .. '+'
    end
    return minLevel .. '-' .. maxLevel
end

local function formatVocations(mask)
    local names = {}
    for _, vocation in ipairs(Vocations) do
        if hasVocation(mask, vocation.id) then
            table.insert(names, vocation.name)
        end
    end
    if #names == 0 or #names == #Vocations then
        return tr('All Vocations')
    end
    return table.concat(names, ', ')
end

local function matches(team)
    local f = filters
    if f.level > 0 then
        if team.minLevel > 0 and f.level < team.minLevel then
            return false
        end
        if team.maxLevel > 0 and f.level > team.maxLevel then
            return false
        end
    end

    if team.vocations ~= 0 and next(f.vocations) then
        local found = false
        for id in pairs(f.vocations) do
            found = found or hasVocation(team.vocations, id)
        end
        if not found then
            return false
        end
    end

    if not f.types[team.type] then
        return false
    end
    if f.minSize > 0 and team.slots < f.minSize then
        return false
    end
    if f.maxSize > 0 and team.slots > f.maxSize then
        return false
    end

    if f.immediately then
        if team.startTime > os.time() then
            return false
        end
    elseif f.hour and f.minute then
        local from = timestampFor(f.hour, f.minute)
        if team.startTime < from or team.startTime > from + f.upTo * 60 then
            return false
        end
    end

    if f.search ~= '' then
        local _, name = activityName(team.type, team.activityId)
        local text = (name .. '\n' .. team.leader):lower()
        if not text:find(f.search:lower(), 1, true) then
            return false
        end
    end
    return true
end

local function applyFilters(keepPosition)
    if not ui.list then
        return
    end
    local premium = isPremium()
    local list = {}
    if premium then
        for _, team in ipairs(teams) do
            if matches(team) then
                table.insert(list, team)
            end
        end
    end
    ui.list:setItems(list, keepPosition)

    -- TeamJoinPage.qml: with no team on the list, teamfinder_no_teams (premium) or the no-premium icon and
    -- teamfinder_no_teams_no_premium (ui.noPremium / ui.noPremiumText)
    if premium and #list == 0 then
        ui.empty:setText(tr('Currently no one is assembling a team. Assemble your own team!'))
    else
        ui.empty:setText('')
    end
end

-- the team of the local player (he is its leader): no join/leave button (TeamJoinPage.qml !model.isLeader)
local function isOwnTeam(team)
    local player = g_game.getLocalPlayer()
    return player ~= nil and player:getName() == team.leader
end

-- TeamJoinPage.qml status column: the edit button shows on the chosen row, not on the own team and not after a
-- rejection; it calls controller.onJoinLeaveTeamClicked(teamId, status): join when not in the team, else leave.
-- ASSUMED(15.40): the C++ acts at once (no menu); its texts are temfinder_join "Join Team" / temfinder_leave
-- "Leave Team" (client.en.qm), used here as the tooltip of the button.
function canJoinOrLeave(team, isSelected)
    return isSelected == true and not isOwnTeam(team) and team.status ~= MemberStatus.Rejected
end

function joinLeaveText(status)
    return status == MemberStatus.None and tr('Join Team') or tr('Leave Team')
end

function onJoinLeaveTeamClicked(team)
    if team.status == MemberStatus.None then
        sendJoinTeam(team.leaderId)
    else
        sendLeaveTeam(team.leaderId)
    end
end

-- TibiaTeamFinderStatus.qml: icon-pending / icon-invite / icon-yes / icon-no with teamfinder_state_* tooltips
local StatusIcons = {
    [MemberStatus.Pending] = { 'icon-pending', 8, 13, 'Pending' },
    [MemberStatus.Invited] = { 'icon-invite', 11, 13, 'Invited' },
    [MemberStatus.Accepted] = { '/images/icons/icon-yes', 12, 9, 'Accepted' },
    [MemberStatus.Rejected] = { '/images/icons/icon-no', 12, 9, 'Rejected' },
}

function getStatusTooltip(status)
    local icon = StatusIcons[status]
    return icon and tr(icon[4]) or nil
end

function getStatusIcon(status)
    return StatusIcons[status]
end

function setStatusIcon(widget, status)
    local icon = StatusIcons[status]
    widget:setVisible(icon ~= nil)
    if not icon then
        return
    end
    widget:setImageSource(socialImage(icon[1]))
    widget:setSize({ width = icon[2], height = icon[3] })
    widget:setPhantom(false)
    widget:setTooltip(tr(icon[4]))
end

-- lines between the columns of a filled row
function createRowLines(row, positions)
    for _, x in ipairs(positions) do
        create('SocialColumnLine', row, x - 1, 0, 2, 16)
    end
end

local function createRow(row)
    row.kind = label(row, 3, 1, '', nil, 'SocialKindText')
    row.activity = label(row, 40, 1, '', 168)
    row.level = label(row, 213, 1, '', 76, 'SocialCenterText')
    row.size = label(row, 293, 1, '', 61, 'SocialCenterText')
    row.vocations = label(row, 359, 1, '', 94)
    row.start = label(row, 458, 1, '', 86, 'SocialCenterText')
    row.leader = label(row, 549, 1, '', 94)
    row.status = create('SocialIcon', row, 662, 3, 12, 9)
    row.edit = create('SocialButton', row, 684, 0, 20, 16)
    row.edit:setIcon('/images/icons/icon-edit')
    createRowLines(row, { 210, 290, 355, 455, 545, 645 })
end

local function renderRow(row, team)
    if not row.activity then
        createRow(row)
    end
    local prefix, name = activityName(team.type, team.activityId)
    row.kind:setText(prefix .. ':')
    local x = 3 + row.kind:getTextSize().width + 5
    row.activity:setMarginLeft(x)
    row.activity:setWidth(208 - x)
    fitLabel(row.activity, name)
    row.level:setText(formatLevels(team.minLevel, team.maxLevel))
    row.size:setText(team.slots > 0 and (team.usedSlots .. '/' .. team.slots) or tostring(team.usedSlots))
    fitLabel(row.vocations, formatVocations(team.vocations))
    row.start:setText(formatStartTime(team.startTime))
    fitLabel(row.leader, team.leader)
    setStatusIcon(row.status, team.status)

    local isSelected = selectedLeader == team.leaderId
    row:setChecked(isSelected)
    for _, cell in ipairs({ row.kind, row.activity, row.level, row.size, row.vocations, row.start, row.leader }) do
        cell:setOn(isSelected)
    end
    row.onClick = function()
        selectedLeader = team.leaderId
        ui.list:render()
    end
    row.edit:setVisible(canJoinOrLeave(team, isSelected))
    row.edit:setTooltip(joinLeaveText(team.status))
    row.edit.onClick = function()
        onJoinLeaveTeamClicked(team)
    end
end

local function numberEdit(parent, x, y, onChange)
    local edit = create('SocialEdit', parent, x, y, 50, 16)
    edit:setValidCharacters('0123456789')
    edit:setMaxLength(5)
    edit.onTextChange = function(_, text)
        onChange(tonumber(text) or 0)
    end
    return edit
end

local function createTimeCombo(parent, x, y, limit, step)
    local combo = create('ComboBox', parent, x, y, 50, 20)
    combo:addOption('--')
    for value = 0, limit, step do
        combo:addOption(string.format('%02d', value), value)
    end
    return combo
end

-- "hh : mm Not selected" with the info icon, used by both team tabs
function createStartTime(parent, x, y, onChange)
    local control = {}
    control.hour = createTimeCombo(parent, x, y, 23, 1)
    label(parent, x + 53, y + 4, ':')
    control.minute = createTimeCombo(parent, x + 59, y, 55, 5)
    control.info = label(parent, x + 113, y + 4, tr('Not selected'))

    function control.get()
        local hour = control.hour:getCurrentOption()
        local minute = control.minute:getCurrentOption()
        if hour and minute and hour.data and minute.data then
            return hour.data, minute.data
        end
    end

    local function changed()
        local hour, minute = control.get()
        if hour then
            local time = timestampFor(hour, minute)
            control.info:setText(os.date('%a %Y-%m-%d', time))
        else
            control.info:setText(tr('Not selected'))
        end
        onChange(hour, minute)
    end

    control.hour.onOptionChange = changed
    control.minute.onOptionChange = changed

    function control.setEnabled(enabled)
        control.hour:setEnabled(enabled)
        control.minute:setEnabled(enabled)
        -- TibiaText: textColors.Disabled while the time cannot be chosen
        control.info:setEnabled(enabled)
    end

    function control.reset()
        control.hour:setCurrentIndex(1)
        control.minute:setCurrentIndex(1)
    end

    return control
end

local function createFilters(panel)
    local box = create('SocialBox', panel, 15, 0, 720, 133)
    box:setText(tr('Filter Teams'))

    label(box, 7, 23, tr('Level:'), 90, 'SocialRightText')
    ui.level = numberEdit(box, 101, 21, function(value)
        filters.level = value
        applyFilters()
    end)

    label(box, 7, 41, tr('Vocations:'), 90, 'SocialRightText')
    ui.vocations = {}
    for i, vocation in ipairs(Vocations) do
        local column, line = (i - 1) % 2, math.floor((i - 1) / 2)
        if i == 5 then
            column, line = 0, 2
        end
        local check = create('SocialCheck', box, 101 + column * 80, 42 + line * 15, 75)
        check:setText(vocation.name)
        check.onCheckChange = function(_, checked)
            filters.vocations[vocation.id] = checked or nil
            applyFilters()
        end
        ui.vocations[vocation.id] = check
    end

    label(box, 1, 97, tr('Activity Type:'), 96, 'SocialRightText')
    ui.types = {}
    local positions = { { 101, 98 }, { 181, 98 }, { 101, 113 }, { 181, 113 } }
    for i, kind in ipairs({ ActivityType.Boss, ActivityType.Hunt, ActivityType.Quest, ActivityType.Other }) do
        local check = create('SocialCheck', box, positions[i][1], positions[i][2], 70)
        check:setText(tr(ActivityNames[kind]))
        check.onCheckChange = function(_, checked)
            filters.types[kind] = checked
            applyFilters()
        end
        ui.types[kind] = check
    end

    label(box, 260, 23, tr('Team Size:'), nil)
    ui.minSize = numberEdit(box, 343, 21, function(value)
        filters.minSize = value
        applyFilters()
    end)
    label(box, 396, 23, '-')
    ui.maxSize = numberEdit(box, 403, 21, function(value)
        filters.maxSize = value
        applyFilters()
    end)

    label(box, 260, 39, tr('Start Time:'))
    ui.immediately = create('SocialRadio', box, 343, 40, 110)
    ui.immediately:setText(tr('Immediately'))
    ui.atTime = create('SocialRadio', box, 343, 58, 12)
    ui.group = UIRadioGroup.create()
    ui.group:addWidget(ui.immediately)
    ui.group:addWidget(ui.atTime)

    ui.time = createStartTime(box, 364, 54, function(hour, minute)
        filters.hour, filters.minute = hour, minute
        applyFilters()
    end)
    local info = create('SocialInfo', box, 592, 59)
    info:setTooltip(tr('Start times are shown in your local time.'))

    label(box, 364, 80, tr('and up to'))
    ui.upTo = create('ComboBox', box, 426, 76, 70, 20)
    for _, entry in ipairs(JitterTimes) do
        ui.upTo:addOption(tr(entry[1]), entry[2])
    end
    ui.upTo.onOptionChange = function(_, _, minutes)
        filters.upTo = minutes
        applyFilters()
    end
    label(box, 499, 80, tr('later'))

    ui.group.onSelectionChange = function(_, widget)
        filters.immediately = widget == ui.immediately
        ui.time.setEnabled(not filters.immediately)
        ui.upTo:setEnabled(not filters.immediately)
        applyFilters()
    end

    label(box, 266, 109, tr('Search:'))
    ui.search = create('SocialSearchEdit', box, 343, 106, 370, 20)
    ui.search.onTextChange = function(_, text)
        filters.search = text
        applyFilters()
    end
end

local function resetFilters()
    filters = defaultFilters()
    local f = filters
    local vocations = table.copy(f.vocations)
    ui.level:setText(tostring(f.level))
    for id, check in pairs(ui.vocations) do
        check:setChecked(vocations[id] == true)
    end
    for _, check in pairs(ui.types) do
        check:setChecked(true)
    end
    ui.minSize:setText('')
    ui.maxSize:setText('')
    ui.group:selectWidget(ui.atTime)
    ui.time.reset()
    ui.upTo:setCurrentIndex(1)
    ui.search:setText('')
end

Tabs.join = {
    create = function(panel)
        createFilters(panel)

        -- TeamJoinPage.qml columns: teamfinder_activity, level, teamfinder_size, teamfinder_vocations,
        -- teamfinder_start_time, teamfinder_leader, status
        local columns = {
            { x = 0, width = 211, title = tr('Activity') },
            { x = 211, width = 80, title = tr('Level') },
            { x = 291, width = 65, title = tr('Size') },
            { x = 356, width = 100, title = tr('Vocations') },
            { x = 456, width = 90, title = tr('Start Time') },
            { x = 546, width = 100, title = tr('Leader') },
            { x = 646, width = 61, title = tr('Status') },
        }
        ui.frame, ui.list, ui.empty = createTable(panel, 15, 144, 720, 215, columns,
            { rowStyle = 'SocialRow', rowHeight = 16, render = renderRow })

        ui.noPremium = create('SocialIcon', ui.frame, 150, 100, 20, 19)
        ui.noPremium:setImageSource('/images/icons/icon-nopremium')
        ui.noPremiumText = label(ui.frame, 175, 103, tr('Get Premium Time in order to see, join and assemble teams.'))

        ui.premiumBox = create('SocialRaised', panel, 15, 369, 720, 50)
        label(ui.premiumBox, 0, 18, tr('Become Premium to join a team or to assemble your own.'), 580, 'SocialCenterText')
        local premium = create('SocialPremiumButton', ui.premiumBox, 585, 6)
        premium.onClick = openPremiumStore

        resetFilters()
    end,

    show = function()
        local premium = isPremium()
        ui.premiumBox:setVisible(not premium)
        ui.noPremium:setVisible(not premium)
        ui.noPremiumText:setVisible(not premium)
        if premium then
            requestTeamList()
        end
        applyFilters(true)
    end,

    reset = function()
        ui = {}
        teams = {}
        hasList = false
        selectedLeader = nil
    end,
}

function onTeamList(list)
    -- the official 0x2D carries nothing after the exceeded byte: no new list, so the one on screen stays
    if list.exceeded then
        if modules.game_textmessage then
            modules.game_textmessage.displayFailureMessage(tr('You are sending requests too fast.'))
        end
        return
    end
    teams = list.teams
    hasList = true
    applyFilters(true)
end

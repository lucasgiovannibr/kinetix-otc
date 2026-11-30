-- "Assemble Team": own team settings (left) and its members (right)

local ui = {}
local ownTeam
local selected
local formFilled = false
local search = ''
local types = { true, true, true, true }

local function number(edit)
    return tonumber(edit:getText()) or 0
end

local function numberEdit(parent, x, y)
    local edit = create('SocialEdit', parent, x, y, 50, 16)
    edit:setValidCharacters('0123456789')
    edit:setMaxLength(5)
    return edit
end

local function filterActivities(keepPosition)
    local list = {}
    local text = search:lower()
    for _, entry in ipairs(getActivities().all) do
        if types[entry.type] and (text == '' or entry.name:lower():find(text, 1, true)) then
            table.insert(list, entry)
        end
    end
    ui.activities:setItems(list, keepPosition)
end

local function renderActivity(row, entry)
    row.kind:setText(ActivityNames[entry.type] .. ':')
    row.name:setText(entry.name)
    local isSelected = selected and selected.type == entry.type and selected.id == entry.id
    if isSelected then
        row:setBackgroundColor('#585858')
    end
    row.name:setColor(isSelected and '#f4f4f4' or '#c0c0c0')
    row.onClick = function()
        selected = entry
        ui.activities:render()
        ui.start:setEnabled(true)
    end
end

local function canStart()
    return selected ~= nil
end

local function collectTeam()
    local mask = 0
    for id, check in pairs(ui.vocations) do
        if check:isChecked() then
            mask = mask + 2 ^ id
        end
    end

    local startTime = 0
    if ui.atTime:isChecked() then
        local hour, minute = ui.time.get()
        if hour then
            startTime = timestampFor(hour, minute)
        end
    end

    local slots = number(ui.size)
    local freeSlots = number(ui.free)
    if ui.free:getText() == '' then
        freeSlots = math.max(0, slots - 1)
    end

    return {
        minLevel = math.min(number(ui.minLevel), 65535),
        maxLevel = math.min(number(ui.maxLevel), 65535),
        vocations = mask,
        slots = math.min(slots, 65535),
        freeSlots = math.min(freeSlots, slots, 65535),
        includeParty = ui.party:isEnabled() and ui.party:isChecked(),
        startTime = startTime,
        type = selected.type,
        activityId = selected.id,
    }
end

local function validate(team)
    if team.maxLevel > 0 and team.minLevel > team.maxLevel then
        return tr('The minimum level is higher than the maximum level.')
    end
    if ui.free:getText() ~= '' and number(ui.free) > number(ui.size) then
        return tr('There cannot be more free slots than the team size.')
    end
end

local function publish()
    if not canStart() then
        return
    end
    local team = collectTeam()
    local problem = validate(team)
    if problem then
        displayInfoBox(tr('Assemble Team'), problem)
        return
    end
    sendPublishTeam(team)
end

local function unlist()
    sendUnlistTeam()
    -- the server does not answer an unlist
    onOwnTeam(nil)
end

local MemberTooltips = {
    [MemberStatus.Pending] = 'Asks to join the team.',
    [MemberStatus.Invited] = 'Invited to the team.',
    [MemberStatus.Accepted] = 'Member of the team.',
    [MemberStatus.Rejected] = 'Rejected.',
}

local function setStatus(member, status)
    sendMemberStatus(member.id, status)
end

local function openMemberMenu(member)
    local menu = g_ui.createWidget('PopupMenu')
    menu:setGameMenu(true)
    if member.id then
        if member.status ~= MemberStatus.Accepted then
            menu:addOption(tr('Accept'), function()
                setStatus(member, MemberStatus.Accepted)
            end)
            if member.status ~= MemberStatus.Invited then
                menu:addOption(tr('Invite'), function()
                    setStatus(member, MemberStatus.Invited)
                end)
            end
        end
        if member.status ~= MemberStatus.Rejected then
            menu:addOption(tr('Reject'), function()
                setStatus(member, MemberStatus.Rejected)
            end)
        end
        menu:addSeparator()
    end
    menu:addOption(tr('Message to %s', member.name), function()
        g_game.openPrivateChannel(member.name)
    end)
    menu:addOption(tr('Copy Name'), function()
        g_window.setClipboardText(member.name)
    end)
    menu:display()
end

local function renderMember(row, member)
    if not row.name then
        row.name = label(row, 3, 1, '', 134)
        row.level = label(row, 143, 1, '', 44)
        row.vocation = label(row, 193, 1, '', 74)
        row.status = create('SocialIcon', row, 280, 2, 12, 9)
        row.edit = create('SocialButton', row, 305, 0, 20, 16)
        row.edit:setIcon('/images/icons/icon-edit')
        createRowLines(row, { 139, 189, 269 })
    end
    fitLabel(row.name, member.name)
    row.level:setText(tostring(member.level))
    row.vocation:setText(vocationName(member.vocation))
    setStatusIcon(row.status, member.status, MemberTooltips)
    row.edit:setVisible(not member.leader)
    row.edit.onClick = function()
        openMemberMenu(member)
    end
end

local function updateTeam()
    local members = ownTeam and ownTeam.members or {}
    local vocations, statuses = {}, {}
    for _, member in ipairs(members) do
        statuses[member.status] = (statuses[member.status] or 0) + 1
        if member.status == MemberStatus.Accepted then
            local id = baseVocation(member.vocation)
            vocations[id] = (vocations[id] or 0) + 1
        end
    end

    for id, widget in pairs(ui.composition) do
        widget:setText(string.format('%d x %s', vocations[id] or 0, vocationById(id).name))
    end
    for status, widget in pairs(ui.statuses) do
        widget:setText(tostring(statuses[status] or 0))
    end

    ui.members:setItems(members, true)
    ui.empty:setText(#members == 0 and tr('No team members yet.\nStart to assemble a team!') or '')
end

local function updateButtons()
    local premium = isPremium()
    ui.premiumText:setVisible(not premium)
    ui.premium:setVisible(not premium)
    ui.start:setVisible(premium)
    ui.start:setEnabled(canStart())
    ui.start:setText(ownTeam and tr('Update Team') or tr('Start Assembling Team'))
    ui.start:setWidth(ownTeam and 100 or 150)
    ui.start:setMarginLeft(ownTeam and 180 or 199)
    ui.unlist:setVisible(premium and ownTeam ~= nil)

    local player = g_game.getLocalPlayer()
    ui.party:setEnabled(player ~= nil and player:isPartyMember())
end

-- the form shows what is published
local function fillForm(team)
    local function set(edit, value)
        edit:setText(value > 0 and tostring(value) or '')
    end
    set(ui.minLevel, team.minLevel)
    set(ui.maxLevel, team.maxLevel)
    set(ui.size, team.slots)
    ui.free:setText(tostring(team.freeSlots))
    for id, check in pairs(ui.vocations) do
        check:setChecked(hasVocation(team.vocations, id))
    end
    selected = getActivities().byKey[team.type .. ':' .. team.activityId]
        or { type = team.type, id = team.activityId, name = '' }
    ui.activities:render()
end

-- as the official client: who is in the leader's ignore list is rejected.
-- The list only exists in the client, so the server cannot do it.
local function rejectIgnored(team)
    local console = modules.game_console
    if not console or not console.isUsingIgnoreList() then
        return
    end
    for _, member in ipairs(team.members) do
        if not member.leader and member.id and member.status == MemberStatus.Pending and console.isIgnored(member.name) then
            member.status = MemberStatus.Rejected
            sendMemberStatus(member.id, MemberStatus.Rejected)
        end
    end
end

-- also called when the window was never opened: the server warns the leader
function onOwnTeam(team)
    ownTeam = team
    if team then
        rejectIgnored(team)
    else
        formFilled = false
    end
    if not ui.members then
        return
    end
    if team and not formFilled then
        fillForm(team)
        formFilled = true
    end
    updateTeam()
    updateButtons()
end

local function createSettings(panel)
    local box = create('SocialBox', panel, 15, 0, 356, 420)
    box:setText(tr('Team Settings'))

    label(box, 1, 23, tr('Level Range:'), 94, 'SocialRightText')
    ui.minLevel = numberEdit(box, 101, 21)
    label(box, 154, 23, '-')
    ui.maxLevel = numberEdit(box, 161, 21)
    local shared = create('SocialButton', box, 216, 21, 16, 16)
    shared:setIcon('/images/game/shields/shield_yellow_shared')
    shared:setTooltip(tr('Set the level range that shares experience with your level.'))
    shared.onClick = function()
        local player = g_game.getLocalPlayer()
        if player then
            ui.minLevel:setText(tostring(math.ceil(player:getLevel() * 2 / 3)))
            ui.maxLevel:setText(tostring(math.floor(player:getLevel() * 3 / 2)))
        end
    end

    label(box, 1, 41, tr('Vocations:'), 94, 'SocialRightText')
    ui.vocations = {}
    for i, vocation in ipairs(Vocations) do
        local column, line = (i - 1) % 2, math.floor((i - 1) / 2)
        if i == 5 then
            column, line = 0, 2
        end
        local check = create('SocialCheck', box, 101 + column * 80, 42 + line * 15, 75)
        check:setText(vocation.name)
        ui.vocations[vocation.id] = check
    end

    label(box, 1, 97, tr('Team Size:'), 94, 'SocialRightText')
    ui.size = numberEdit(box, 101, 95)
    label(box, 1, 118, tr('Free Slots:'), 94, 'SocialRightText')
    ui.free = numberEdit(box, 101, 116)

    create('HorizontalSeparator', box, 7, 138, 343, 2)

    label(box, 1, 145, tr('Start Time:'), 94, 'SocialRightText')
    ui.immediately = create('SocialRadio', box, 101, 146, 110)
    ui.immediately:setText(tr('Immediately'))
    ui.atTime = create('SocialRadio', box, 101, 164, 12)
    ui.group = UIRadioGroup.create()
    ui.group:addWidget(ui.immediately)
    ui.group:addWidget(ui.atTime)
    ui.time = createStartTime(box, 122, 159, function() end)
    local info = create('SocialInfo', box, 339, 163)
    info:setTooltip(tr('Start times are shown in your local time.'))
    ui.group.onSelectionChange = function(_, widget)
        ui.time.setEnabled(widget == ui.atTime)
    end
    ui.group:selectWidget(ui.immediately)

    label(box, 1, 185, tr('Activity Type:'), 94, 'SocialRightText')
    local positions = { { 101, 186 }, { 181, 186 }, { 101, 201 }, { 181, 201 } }
    for i, kind in ipairs({ ActivityType.Boss, ActivityType.Hunt, ActivityType.Quest, ActivityType.Other }) do
        local check = create('SocialCheck', box, positions[i][1], positions[i][2], 70)
        check:setText(ActivityNames[kind])
        check:setChecked(true)
        types[kind] = true
        check.onCheckChange = function(_, checked)
            types[kind] = checked
            filterActivities()
        end
    end

    label(box, 1, 222, tr('Search:'), 94, 'SocialRightText')
    ui.search = create('SocialSearchEdit', box, 101, 218, 248, 20)
    ui.search.onTextChange = function(_, text)
        search = text
        filterActivities()
    end
    local clear = create('SocialClearButton', box, 332, 220)
    clear.onClick = function()
        ui.search:setText('')
    end

    local frame = create('SocialTable', box, 6, 242, 343, 111)
    ui.activities = VirtualList.new(frame, {
        x = 1,
        y = 1,
        width = 341,
        height = 109,
        rowStyle = 'SocialActivityRow',
        rowHeight = 16,
        render = renderActivity,
    })

    ui.party = create('SocialCheck', box, 6, 357, 300)
    ui.party:setText(tr('Accept current party members to team'))

    ui.premiumText = label(box, 6, 383, tr('Become Premium to join a team\nor to assemble your own.'), 212,
        'SocialCenterText')
    ui.premiumText:setHeight(28)
    ui.premium = create('SocialPremiumButton', box, 222, 375)
    ui.premium.onClick = openPremiumStore

    ui.start = create('SocialButton', box, 199, 385, 150, 20)
    ui.start.onClick = publish
    ui.unlist = create('SocialButton', box, 286, 385, 63, 20)
    ui.unlist:setText(tr('Unlist'))
    ui.unlist.onClick = unlist
end

local function createTeamPanel(panel)
    local box = create('SocialBox', panel, 378, 0, 356, 420)
    box:setText(tr('Team'))

    label(box, 1, 21, tr('Composition:'), 109, 'SocialRightText')
    ui.composition = {}
    local positions = { [4] = { 131, 21 }, [1] = { 225, 21 }, [2] = { 131, 39 }, [3] = { 225, 39 }, [5] = { 131, 57 } }
    for id, position in pairs(positions) do
        ui.composition[id] = label(box, position[1], position[2], '', 90)
    end

    label(box, 1, 75, tr('Team Status:'), 109, 'SocialRightText')
    ui.statuses = {}
    local statusRow = {
        { MemberStatus.Accepted, '/images/icons/icon-yes', 12, 9, 140 },
        { MemberStatus.Invited, 'icon-invite', 11, 13, 172 },
        { MemberStatus.Pending, 'icon-pending', 8, 13, 203 },
        { MemberStatus.Rejected, '/images/icons/icon-no', 12, 9, 231 },
    }
    local x = 131
    for _, entry in ipairs(statusRow) do
        ui.statuses[entry[1]] = label(box, x, 75, '0')
        local icon = create('SocialIcon', box, x + 10, entry[4] == 9 and 77 or 75, entry[3], entry[4])
        icon:setImageSource(socialImage(entry[2]))
        icon:setPhantom(false)
        icon:setTooltip(tr(MemberTooltips[entry[1]]))
        x = x + 32
    end

    local columns = {
        { x = 0, width = 140, title = 'Name' },
        { x = 140, width = 50, title = 'Level' },
        { x = 190, width = 80, title = 'Vocation' },
        { x = 270, width = 61, title = 'Status' },
    }
    local _
    _, ui.members, ui.empty = createTable(box, 6, 93, 343, 319, columns,
        { rowStyle = 'SocialRow', rowHeight = 16, render = renderMember })
end

Tabs.assemble = {
    create = function(panel)
        createSettings(panel)
        createTeamPanel(panel)
        filterActivities()
    end,

    show = function()
        if isPremium() then
            requestOwnTeam()
        end
        updateTeam()
        updateButtons()
    end,

    reset = function()
        ui = {}
        ownTeam = nil
        selected = nil
        formFilled = false
        search = ''
        types = { true, true, true, true }
    end,
}

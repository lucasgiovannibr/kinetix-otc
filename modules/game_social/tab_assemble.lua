-- "Assemble Team": own team settings (left) and its members (right)

local ui = {}
local ownTeam
local selected
local formFilled = false
local search = ''
local types = { true, true, true, true }

-- order of the "Team Status:" groups (TeamAssemblePage.qml): accepted, invited, pending, rejected
StatusOrder = { MemberStatus.Accepted, MemberStatus.Invited, MemberStatus.Pending, MemberStatus.Rejected }

-- teamfinder_assembleteam_info (client.en.qm 15.40); the bullet U+2022 is char 149 of the font code page (cp1252)
ASSEMBLE_INFO = 'Teams will be automatically unlisted:\n\149 when the team leader is offline\n' ..
    '\149 30 minutes after start time (not for Immediately)\n\nThe teams size will be automatically ' ..
    'adjusted if the number of currently accepted team members plus the number of free spots exceeds the entered ' ..
    'team size.'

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
    row.kind:setText(tr(ActivityNames[entry.type]) .. ':')
    row.name:setText(entry.name)
    local isSelected = selected and selected.type == entry.type and selected.id == entry.id or false
    row:setChecked(isSelected)
    row.name:setOn(isSelected)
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

local function acceptedCount()
    local count = 0
    for _, member in ipairs(ownTeam and ownTeam.members or {}) do
        if member.status == MemberStatus.Accepted then
            count = count + 1
        end
    end
    return count
end

-- official errors (client.en.qm teamfinder_*_error, each one a bullet line); team: collectTeam() plus
-- timeMissing (the time option is chosen with no time), accepted (accepted members) and freeTyped (Free Slots typed)
-- ASSUMED(15.40): the C++ checks are not in the QML; the conditions follow the texts
local BULLET = '\149 '
function validateTeam(team)
    local errors = {}
    if team.maxLevel > 0 and team.minLevel > team.maxLevel then
        table.insert(errors, BULLET .. tr('Miniumm level must not be higher than maximum level'))
    end
    local accepted = team.accepted or 0
    if team.slots > 0 and team.slots < accepted then
        table.insert(errors, BULLET .. tr('Team size must equal at least the number of accepted team members'))
    end
    -- an empty Free Slots field is filled by the client (team size - 1), so only a typed value is checked
    if team.slots > 0 and team.freeTyped ~= false and team.freeSlots + accepted > team.slots then
        table.insert(errors, BULLET ..
            tr('Combined number of free slots and accepted members must be lower than number of entered team size'))
    end
    if team.timeMissing then
        table.insert(errors, BULLET .. tr('No start time selected'))
    end
    return errors
end

local function publish()
    if not canStart() then
        return
    end
    local team = collectTeam()
    team.accepted = acceptedCount()
    team.timeMissing = ui.atTime:isChecked() and ui.time.get() == nil
    team.freeTyped = ui.free:getText() ~= ''
    if team.freeTyped then
        team.freeSlots = number(ui.free)
    end
    local errors = validateTeam(team)
    if #errors > 0 then
        displayInfoBox(tr('Assemble Team'), table.concat(errors, '\n'))
        return
    end
    team.accepted, team.timeMissing, team.freeTyped = nil, nil, nil
    team.freeSlots = math.min(team.freeSlots, team.slots, 65535)
    sendPublishTeam(team)
end

local function unlist()
    sendUnlistTeam()
    -- the server does not answer an unlist
    onOwnTeam(nil)
end

local function setStatus(member, status)
    sendMemberStatus(member.id, status)
end

-- TeamAssemblePage.qml: the edit button calls controller.onEditMemberStatusClicked(characterId, status), built in
-- C++. ASSUMED(15.40): a menu with the official texts accept "Accept", temfinder_invite "Invite" and
-- temfinder_reject "Reject" (client.en.qm), without the entry of the current status
function memberStatusOptions(member)
    local options = {}
    if not member.id then
        return options
    end
    if member.status ~= MemberStatus.Accepted then
        table.insert(options, { tr('Accept'), MemberStatus.Accepted })
        if member.status ~= MemberStatus.Invited then
            table.insert(options, { tr('Invite'), MemberStatus.Invited })
        end
    end
    if member.status ~= MemberStatus.Rejected then
        table.insert(options, { tr('Reject'), MemberStatus.Rejected })
    end
    return options
end

local function openMemberMenu(member)
    local options = memberStatusOptions(member)
    if #options == 0 then
        return
    end
    local menu = g_ui.createWidget('PopupMenu')
    menu:setGameMenu(true)
    for _, option in ipairs(options) do
        menu:addOption(option[1], function()
            setStatus(member, option[2])
        end)
    end
    menu:display()
end

local selectedMember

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
    setStatusIcon(row.status, member.status)
    -- TeamAssemblePage.qml: the edit button only on the chosen row and never on the leader
    local isSelected = selectedMember ~= nil and selectedMember == member.id
    row:setChecked(isSelected)
    for _, cell in ipairs({ row.name, row.level, row.vocation }) do
        cell:setOn(isSelected)
    end
    row.edit:setVisible(isSelected and not member.leader)
    row.onClick = function()
        selectedMember = member.id
        ui.members:render()
    end
    row.edit.onClick = function()
        openMemberMenu(member)
    end
end

-- TeamAssemblePage.qml externalMembers: teamSize - freeSlots - accepted when a team size is set, else 0
function externalMembers(teamSize, freeSlots, accepted)
    teamSize = tonumber(teamSize) or 0
    if teamSize == 0 then
        return 0
    end
    return math.max(0, teamSize - (tonumber(freeSlots) or 0) - (accepted or 0))
end

-- "Team Status:" first group: accepted [+ external] [/ team size] (TeamAssemblePage.qml)
function acceptedStatusText(accepted, external, teamSize)
    local text = tostring(accepted)
    if external > 0 then
        text = text .. '+' .. external
    end
    if (tonumber(teamSize) or 0) > 0 then
        text = text .. '/' .. teamSize
    end
    return text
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
        widget:setText(string.format('%d x %s', vocations[id] or 0, tr(vocationById(id).name)))
    end
    -- the "x Any" line: places taken by players from outside the Team Finder
    local teamSize = ownTeam and ownTeam.slots or 0
    local external = externalMembers(teamSize, ownTeam and ownTeam.freeSlots or 0, statuses[MemberStatus.Accepted] or 0)
    ui.compositionAny:setVisible(external > 0)
    ui.compositionAny:setText(string.format('%d x %s', external, tr('Any')))

    -- counts and icons side by side, marginNarrow between a count and its icon, marginUnrelated between groups
    local x = 131
    for _, status in ipairs(StatusOrder) do
        local widget = ui.statuses[status]
        local count = statuses[status] or 0
        widget:setText(status == MemberStatus.Accepted and acceptedStatusText(count, external, teamSize) or
            tostring(count))
        widget:setMarginLeft(x)
        x = x + widget:getTextSize().width + 2
        local icon = ui.statusIcons[status]
        icon:setMarginLeft(x)
        x = x + icon:getWidth() + 10
    end

    ui.members:setItems(members, true)
    -- teamfinder_no_team
    ui.empty:setText(#members == 0 and tr('No team members yet.\nStart to assemble a team!') or '')
end

-- TeamAssemblePage.qml: once the team is listed (assemblyStarted) the activity choice, the search, the activity
-- table and the party check give place to "Activity: <name>", the buttons Update Team Settings and Unlist Team
-- (buttonWidthWidest, one per row) and the Info box (teamfinder_assembleteam_info) below the settings
local SETTINGS_HEIGHT = 420
local BUTTON_WIDTH = 128 -- $button-width-widest
local BUTTON_X = 349 - BUTTON_WIDTH

local function layoutAssembly(started)
    for _, widget in ipairs(ui.choiceWidgets) do
        widget:setVisible(not started)
    end
    ui.activityLabel:setVisible(started)
    ui.activityName:setVisible(started)
    if started then
        ui.activityName:setText(selected and selected.name or '')
    end

    local infoHeight = 0
    if started then
        infoHeight = math.max(ui.infoText:getTextSize().height, 13) + 22 + 7
    end
    ui.infoBox:setVisible(started)
    ui.infoBox:setHeight(infoHeight)
    ui.infoBox:setMarginTop(SETTINGS_HEIGHT - infoHeight)
    ui.settingsBox:setHeight(started and (SETTINGS_HEIGHT - infoHeight - 5) or SETTINGS_HEIGHT)

    -- buttons: right after the activity when started, at the bottom of the box before
    local nameBottom = 185 + math.max(13, ui.activityName:getTextSize().height)
    ui.start:setMarginTop(started and (nameBottom + 5) or 385)
    ui.unlist:setMarginTop(nameBottom + 30)
end

local function updateButtons()
    local premium = isPremium()
    local started = ownTeam ~= nil
    ui.premiumText:setVisible(not premium)
    ui.premium:setVisible(not premium)
    ui.start:setVisible(premium)
    ui.start:setEnabled(canStart())
    -- teamfinder_upate_team_settings / teamfinder_start_team
    ui.start:setText(started and tr('Update Team Settings') or tr('Start Assembling Team'))
    ui.unlist:setVisible(started)

    local player = g_game.getLocalPlayer()
    -- teamfinder_include_party: enabled only in a party
    ui.party:setEnabled(player ~= nil and player:isPartyMember())
    layoutAssembly(started)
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

-- TeamAssemblePage.qml (15.40): max = floor(leader * 6 / 5), min = floor(max * 2 / 3)
function sharedXpLevelRange(leaderLevel)
    leaderLevel = tonumber(leaderLevel)
    if not leaderLevel or leaderLevel <= 0 then
        return nil
    end
    local maxLevel = math.floor(leaderLevel * 6 / 5)
    return math.floor(maxLevel * 2 / 3), maxLevel
end

-- controller.getLeaderlevel(): the level of the team leader; without a team, the own level
function getTeamLeaderLevel()
    for _, member in ipairs(ownTeam and ownTeam.members or {}) do
        if member.leader and tonumber(member.level) then
            return tonumber(member.level)
        end
    end
    local player = g_game.getLocalPlayer()
    return player and player:getLevel() or 0
end

local function createSettings(panel)
    local box = create('SocialBox', panel, 15, 0, 356, SETTINGS_HEIGHT)
    box:setText(tr('Team Settings'))
    ui.settingsBox = box
    ui.choiceWidgets = {}

    label(box, 1, 23, tr('Level Range:'), 94, 'SocialRightText')
    ui.minLevel = numberEdit(box, 101, 21)
    label(box, 154, 23, '-')
    ui.maxLevel = numberEdit(box, 161, 21)
    local shared = create('SocialButton', box, 216, 21, 16, 16)
    -- TeamAssemblePage.qml: image://creaturestateflags-party/5 (party flag 5 = ShieldBlueSharedExp)
    shared:setIcon('/images/game/shields/shield_blue_shared')
    shared:setTooltip(tr('Set level range to allow sharing XP. Your level is right in the middle of this range.'))
    shared.onClick = function()
        local minLevel, maxLevel = sharedXpLevelRange(getTeamLeaderLevel())
        if minLevel then
            ui.minLevel:setText(tostring(minLevel))
            ui.maxLevel:setText(tostring(maxLevel))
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

    table.insert(ui.choiceWidgets, label(box, 1, 185, tr('Activity Type:'), 94, 'SocialRightText'))
    local positions = { { 101, 186 }, { 181, 186 }, { 101, 201 }, { 181, 201 } }
    for i, kind in ipairs({ ActivityType.Boss, ActivityType.Hunt, ActivityType.Quest, ActivityType.Other }) do
        local check = create('SocialCheck', box, positions[i][1], positions[i][2], 70)
        table.insert(ui.choiceWidgets, check)
        check:setText(tr(ActivityNames[kind]))
        check:setChecked(true)
        types[kind] = true
        check.onCheckChange = function(_, checked)
            types[kind] = checked
            filterActivities()
        end
    end

    table.insert(ui.choiceWidgets, label(box, 1, 222, tr('Search:'), 94, 'SocialRightText'))
    ui.search = create('SocialSearchEdit', box, 101, 218, 248, 20)
    table.insert(ui.choiceWidgets, ui.search)
    ui.search.onTextChange = function(_, text)
        search = text
        filterActivities()
    end

    local frame = create('SocialTable', box, 6, 242, 343, 111)
    table.insert(ui.choiceWidgets, frame)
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
    table.insert(ui.choiceWidgets, ui.party)

    -- "Activity:" and the name of the listed activity (TibiaText with wrap)
    ui.activityLabel = label(box, 1, 185, tr('Activity:'), 94, 'SocialRightText')
    ui.activityName = label(box, 101, 185, '', 248)
    ui.activityName:setTextWrap(true)
    ui.activityName:setTextAutoResize(true)

    -- teamfinder_premium_required, wrapped and centred
    ui.premiumText = label(box, 6, 383, tr('Become Premium to join a team or to assemble your own.'), 212,
        'SocialCenterText')
    ui.premiumText:setTextWrap(true)
    ui.premiumText:setHeight(28)
    ui.premium = create('SocialPremiumButton', box, 222, 375)
    ui.premium.onClick = openPremiumStore

    ui.start = create('SocialButton', box, BUTTON_X, 385, BUTTON_WIDTH, 20)
    ui.start.onClick = publish
    -- teamfinder_unlist_team
    ui.unlist = create('SocialButton', box, BUTTON_X, 385, BUTTON_WIDTH, 20)
    ui.unlist:setText(tr('Unlist Team'))
    ui.unlist.onClick = unlist

    -- Info box (TibiaFrame2PixelUpFilledWithCaption "Info") under the settings, shown once the team is listed
    ui.infoBox = create('SocialBox', panel, 15, SETTINGS_HEIGHT, 356, 0)
    ui.infoBox:setText(tr('Info'))
    ui.infoText = label(ui.infoBox, 7, 22, tr(ASSEMBLE_INFO), 342)
    ui.infoText:setTextWrap(true)
    ui.infoText:setTextAutoResize(true)
    ui.infoBox:setVisible(false)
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
    -- "<n> x Any" (TeamAssemblePage.qml qsTrId("any")), only with external members
    ui.compositionAny = label(box, 225, 57, '', 90)
    ui.compositionAny:setVisible(false)

    label(box, 1, 75, tr('Team Status:'), 109, 'SocialRightText')
    ui.statuses = {}
    ui.statusIcons = {}
    local x = 131
    for _, status in ipairs(StatusOrder) do
        local entry = getStatusIcon(status)
        local widget = label(box, x, 75, '0')
        widget:setTextAutoResize(true)
        ui.statuses[status] = widget
        local icon = create('SocialIcon', box, x + 10, entry[3] == 9 and 77 or 75, entry[2], entry[3])
        icon:setImageSource(socialImage(entry[1]))
        icon:setPhantom(false)
        -- TibiaTeamFinderStatus.qml tooltips (teamfinder_state_*)
        icon:setTooltip(getStatusTooltip(status))
        ui.statusIcons[status] = icon
        x = x + 32
    end

    -- TeamAssemblePage.qml columns: name, level, vocation, status
    local columns = {
        { x = 0, width = 140, title = tr('Name') },
        { x = 140, width = 50, title = tr('Level') },
        { x = 190, width = 80, title = tr('Vocation') },
        { x = 270, width = 61, title = tr('Status') },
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
        selectedMember = nil
        formFilled = false
        search = ''
        types = { true, true, true, true }
    end,
}

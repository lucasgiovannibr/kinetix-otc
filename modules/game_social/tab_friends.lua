-- "Friend List", "Invitations" and "Search".
-- The server has no friend system yet: the lists stay empty until something
-- calls setFriends / setInvitations (the names below are the module's own).

local friends = {}
local invitations = { received = {}, sent = {}, blacklist = {} }
local friendGroups = { 'Close Friends', 'Friends', 'Contacts' }
local friendFilter = 1
local inviteFilter = 1
local friendUi = {}
local inviteUi = {}
local searchUi = {}

local function openCharacterMenu(entry)
    local menu = g_ui.createWidget('PopupMenu')
    menu:setGameMenu(true)
    menu:addOption(tr('Message to %s', entry.name), function()
        g_game.openPrivateChannel(entry.name)
    end)
    menu:addOption(tr('Add to VIP list'), function()
        g_game.addVip(entry.name)
    end)
    menu:addOption(tr('Copy Name'), function()
        g_window.setClipboardText(entry.name)
    end)
    menu:display()
end

local function bindMenu(row, entry)
    row.onMouseRelease = function(widget, mousePos, button)
        if button == MouseRightButton and widget:containsPoint(mousePos) then
            openCharacterMenu(entry)
            return true
        end
    end
end

local function createColumns(row, columns)
    row.cells = {}
    for i, column in ipairs(columns) do
        row.cells[i] = label(row, column.x + 3, 1, '', column.width - 6)
    end
end

local function filterPanel(panel)
    return create('SocialRaised', panel, 15, 0, 720, 36)
end

-- friend list ---------------------------------------------------------------

local FriendColumns = {
    { x = 0, width = 317, title = 'Main Character' },
    { x = 317, width = 50, title = 'Level' },
    { x = 367, width = 100, title = 'Vocation' },
    { x = 467, width = 99, title = 'World' },
    { x = 566, width = 141, title = 'Friend Group' },
}

local function updateFriends()
    if not friendUi.list then
        return
    end
    local list = {}
    for _, friend in ipairs(friends) do
        if friendFilter == 1 or friend.group == friendFilter - 1 then
            table.insert(list, friend)
        end
    end
    friendUi.list:setItems(list, true)
end

local function renderFriend(row, friend)
    if not row.cells then
        createColumns(row, FriendColumns)
    end
    local values = { friend.name, friend.level, friend.vocation, friend.world, friendGroups[friend.group] }
    for i, cell in ipairs(row.cells) do
        fitLabel(cell, tostring(values[i] or ''))
    end
    bindMenu(row, friend)
end

function setFriends(list)
    friends = list or {}
    updateFriends()
end

Tabs.friends = {
    create = function(panel)
        radioRow(filterPanel(panel), 11, { 'Show all', 'Close Friends', 'Friends', 'Contacts' }, function(index)
            friendFilter = index
            updateFriends()
        end)
        local _
        _, friendUi.list = createTable(panel, 15, 41, 720, 379, FriendColumns,
            { rowStyle = 'SocialRow', rowHeight = 16, render = renderFriend })
        friendFilter = 1
    end,
    show = updateFriends,
    reset = function()
        friendUi = {}
        friends = {}
    end,
}

-- invitations ---------------------------------------------------------------

local InviteColumns = {
    { x = 0, width = 289, title = 'Main Character' },
    { x = 289, width = 260, title = 'Invited By' },
    { x = 549, width = 158, title = 'Date' },
}

local InviteKinds = {
    { key = 'received', title = 'Received Invitations' },
    { key = 'sent', title = 'Sent Invitations' },
    { key = 'blacklist', title = 'Blacklist' },
}

local function updateInvitations()
    if not inviteUi.list then
        return
    end
    for i, kind in ipairs(InviteKinds) do
        inviteUi.radios[i]:setText(string.format('%s (%d)', tr(kind.title), #invitations[kind.key]))
    end
    inviteUi.layout()
    inviteUi.list:setItems(invitations[InviteKinds[inviteFilter].key], true)
end

local function renderInvitation(row, entry)
    if not row.cells then
        createColumns(row, InviteColumns)
    end
    local values = { entry.name, entry.invitedBy, entry.date and os.date('%Y-%m-%d', entry.date) }
    for i, cell in ipairs(row.cells) do
        fitLabel(cell, tostring(values[i] or ''))
    end
    bindMenu(row, entry)
end

function setInvitations(received, sent, blacklist)
    invitations = { received = received or {}, sent = sent or {}, blacklist = blacklist or {} }
    updateInvitations()
end

Tabs.invites = {
    create = function(panel)
        local titles = {}
        for i, kind in ipairs(InviteKinds) do
            titles[i] = kind.title .. ' (0)'
        end
        inviteUi.radios, inviteUi.layout = radioRow(filterPanel(panel), 11, titles, function(index)
            inviteFilter = index
            updateInvitations()
        end)
        local _
        _, inviteUi.list = createTable(panel, 15, 41, 720, 379, InviteColumns,
            { rowStyle = 'SocialRow', rowHeight = 16, render = renderInvitation })
        inviteFilter = 1
    end,
    show = updateInvitations,
    reset = function()
        inviteUi = {}
        invitations = { received = {}, sent = {}, blacklist = {} }
    end,
}

-- search ---------------------------------------------------------------------

local function doSearch()
    local name = searchUi.field:getText():trim()
    if name == '' then
        return
    end
    searchUi.result:setText(tr('This game server does not provide account information.'))
end

Tabs.search = {
    create = function(panel)
        local box = create('SocialRaised', panel, 15, 0, 720, 41)
        label(box, 190, 15, tr('Search Character:'), 128, 'SocialRightText')
        searchUi.field = create('SocialSearchEdit', box, 324, 10, 179, 22)
        searchUi.field:setMaxLength(30)
        searchUi.button = create('SocialButton', box, 503, 10, 21, 22)
        searchUi.button:setIcon('/game_social/images/icon-search')
        searchUi.button:setEnabled(false)
        searchUi.button:setIconColor('#ffffff40')
        searchUi.button.onClick = doSearch

        searchUi.result = create('SocialEmpty', create('SocialSunken', panel, 15, 47, 720, 374), 1, 1, 718, 372)

        local function prompt()
            searchUi.result:setText(tr("Type in a character name to learn more about this character's account."))
        end
        searchUi.field.onTextChange = function(_, text)
            local filled = text:trim() ~= ''
            searchUi.button:setEnabled(filled)
            searchUi.button:setIconColor(filled and '#ffffff' or '#ffffff40')
            prompt()
        end
        searchUi.field.onKeyPress = function(_, keyCode)
            if keyCode == KeyEnter or keyCode == KeyReturn then
                doSearch()
                return true
            end
            return false
        end
        prompt()
    end,
    reset = function()
        searchUi = {}
    end,
}

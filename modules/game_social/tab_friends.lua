-- "Friend List", "Invitations" and "Search" of the Social window, filled by the friend system:
-- 0x74 FRIENDSYSTEMDATA (server) and 0x81 FRIENDSYSTEMACTION (client), see protocol.lua.
-- Texts are the official ones of client.en.qm (FriendsFriendListPage.qml, FriendsInvitesPage.qml,
-- FriendsAccountSearchPage.qml).

local friends = {}
local invitations = { received = {}, sent = {}, blacklist = {} }
local search = nil -- last account search result (FriendAccountSearchResults)
local searchState = 'prompt' -- prompt, loading, noresults, result
local searchedName = nil -- name of the last search, asked again after an action on its result
local friendFilter = 1
local inviteFilter = 1
local friendUi = {}
local inviteUi = {}
local searchUi = {}

-- FRIENDSYSTEM_GROUP_* -> caption (friends_friendgroup_*)
local GroupNames = {
    [FriendGroup.CloseFriend] = 'Close Friends',
    [FriendGroup.Friend] = 'Friends',
    [FriendGroup.Contact] = 'Contacts',
    [FriendGroup.NoFriend] = 'Others',
}

function friendGroupName(group)
    return tr(GroupNames[group] or '')
end

local function formatDate(timestamp)
    if not timestamp or timestamp == 0 then
        return ''
    end
    return os.date('%Y-%m-%d', timestamp)
end

local function createColumns(row, columns, y)
    row.cells = {}
    for i, column in ipairs(columns) do
        row.cells[i] = label(row, column.x + 3, y or 1, '', column.width - 6)
    end
end

local function filterPanel(panel)
    return create('SocialRaised', panel, 15, 0, 720, 36)
end

local function setCreatureOutfit(widget, outfit)
    if not outfit or (outfit.type or 0) == 0 then
        widget:setVisible(false)
        return
    end
    widget:setVisible(true)
    widget:setOutfit({
        type = outfit.type,
        head = outfit.head,
        body = outfit.body,
        legs = outfit.legs,
        feet = outfit.feet,
        addons = outfit.addons,
    })
end

local function showMenu(options)
    local menu = g_ui.createWidget('PopupMenu')
    menu:setGameMenu(true)
    for _, option in ipairs(options) do
        menu:addOption(option[1], option[2])
    end
    menu:display()
end

local function bindMenu(row, entry, buildOptions)
    row.onMouseRelease = function(widget, mousePos, button)
        if (button == MouseRightButton or button == MouseLeftButton) and widget:containsPoint(mousePos) then
            showMenu(buildOptions(entry))
            return true
        end
    end
end

-- friend list ---------------------------------------------------------------

local FriendColumns = {
    { x = 0, width = 317, title = 'Main Character' },
    { x = 317, width = 50, title = 'Level' },
    { x = 367, width = 100, title = 'Vocation' },
    { x = 467, width = 99, title = 'World' },
    { x = 566, width = 141, title = 'Friend Group' },
}

-- radio order of FriendsFriendListPage.qml: Show all, Close Friends, Friends, Contacts
local FilterGroups = { nil, FriendGroup.CloseFriend, FriendGroup.Friend, FriendGroup.Contact }

function filterFriends(list, filter)
    local group = FilterGroups[filter]
    local result = {}
    for _, friend in ipairs(list) do
        if not group or friend.group == group then
            table.insert(result, friend)
        end
    end
    return result
end

local function updateFriends()
    if not friendUi.list then
        return
    end
    friendUi.list:setItems(filterFriends(friends, friendFilter), true)
end

local function confirmUnfriend(friend)
    local box
    local function close()
        if box then
            box:destroy()
            box = nil
        end
    end
    box = displayGeneralBox(tr('Unfriend?'), tr("Are you sure you want to unfriend '%s'", friend.name), {
        { text = tr('Yes'), callback = function()
            close()
            sendFriendAction(FriendAction.RemoveFriend, friend.accountId)
        end },
        { text = tr('No'), callback = close },
    }, nil, close)
end

local ChangeGroupTexts = {
    { FriendGroup.CloseFriend, 'Change friend group to Close Friends' },
    { FriendGroup.Friend, 'Change friend group to Friends' },
    { FriendGroup.Contact, 'Change friend group to Contacts' },
}

function friendMenuOptions(friend)
    local options = {}
    for _, entry in ipairs(ChangeGroupTexts) do
        if entry[1] ~= friend.group then
            table.insert(options, { tr(entry[2]), function()
                sendFriendAction(FriendAction.ChangeFriendGroup, friend.accountId, entry[1])
            end })
        end
    end
    table.insert(options, { tr('Unfriend'), function()
        confirmUnfriend(friend)
    end })
    return options
end

local function renderFriend(row, friend)
    if not row.cells then
        row.outfit = create('UICreature', row, 3, 1, 64, 64)
        row.outfit:setPhantom(true)
        row.name = label(row, 72, 18, '', 215)
        row.title = label(row, 72, 34, '', 215, 'SocialTitleText')
        row.details = create('SocialDetailsButton', row, 290, 23)
        createColumns(row, FriendColumns, 26)
        row.cells[1]:setVisible(false)
    end
    setCreatureOutfit(row.outfit, friend.outfit)
    fitLabel(row.name, friend.name or '')
    fitLabel(row.title, friend.title or '')
    row.title:setVisible((friend.title or '') ~= '')
    local values = { '', friend.level, friend.vocation, friend.world, friendGroupName(friend.group) }
    for i = 2, #row.cells do
        fitLabel(row.cells[i], tostring(values[i] or ''))
    end
    row.cells[2]:setTextAlign(AlignRight)
    row.details.onClick = function()
        searchCharacter(friend.name)
    end
    -- left click shows the account in Search (showAccountDetails of the QML), right click the group menu
    row.onMouseRelease = function(widget, mousePos, button)
        if not widget:containsPoint(mousePos) then
            return false
        end
        if button == MouseRightButton then
            showMenu(friendMenuOptions(friend))
            return true
        elseif button == MouseLeftButton then
            searchCharacter(friend.name)
            return true
        end
    end
end

function setFriends(list)
    friends = list or {}
    updateFriends()
end

function getFriends()
    return friends
end

Tabs.friends = {
    create = function(panel)
        radioRow(filterPanel(panel), 11, { tr('Show all'), tr('Close Friends'), tr('Friends'), tr('Contacts') },
            function(index)
                friendFilter = index
                updateFriends()
            end)
        local _
        _, friendUi.list = createTable(panel, 15, 41, 720, 379, FriendColumns,
            { rowStyle = 'SocialRow', rowHeight = 66, render = renderFriend })
        friendFilter = 1
    end,
    show = function()
        updateFriends()
        sendFriendAction(FriendAction.LoadFriendList)
    end,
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

local BlacklistColumns = {
    { x = 0, width = 549, title = 'Main Character' },
    { x = 549, width = 158, title = 'Blacklisted Since' },
}

-- captions of FriendsInvitesPage.qml (friends_received_invites_header, ...)
-- the .qm uses %1; tr() runs string.format, so the placeholder is %s here
local InviteKinds = {
    { key = 'received', title = 'Received Invitations (%s)' },
    { key = 'sent', title = 'Sent Invitations (%s)' },
    { key = 'blacklist', title = 'Blacklist (%s)' },
}

function inviteMenuOptions(kind, entry)
    local options = {}
    if kind == 'received' then
        table.insert(options, { tr('Accept Invitation (Close Friend)'), function()
            sendFriendAction(FriendAction.AcceptInvite, entry.accountId, FriendGroup.CloseFriend)
        end })
        table.insert(options, { tr('Accept Invitation (Friend)'), function()
            sendFriendAction(FriendAction.AcceptInvite, entry.accountId, FriendGroup.Friend)
        end })
        table.insert(options, { tr('Accept Invitation (Contact)'), function()
            sendFriendAction(FriendAction.AcceptInvite, entry.accountId, FriendGroup.Contact)
        end })
        table.insert(options, { tr('Decline Invitation'), function()
            sendFriendAction(FriendAction.DeclineInvite, entry.accountId)
        end })
        table.insert(options, { tr('Add to Blacklist'), function()
            sendFriendAction(FriendAction.AddToBlacklist, entry.accountId)
        end })
    elseif kind == 'sent' then
        table.insert(options, { tr('Cancel Invitation'), function()
            sendFriendAction(FriendAction.CancelInvite, entry.accountId)
        end })
    else
        table.insert(options, { tr('Remove from Blacklist'), function()
            sendFriendAction(FriendAction.RemoveFromBlacklist, entry.accountId)
        end })
    end
    return options
end

local function updateInvitations()
    if not inviteUi.list then
        return
    end
    for i, kind in ipairs(InviteKinds) do
        inviteUi.radios[i]:setText(tr(kind.title, tostring(#invitations[kind.key])))
    end
    inviteUi.layout()
    local isBlacklist = InviteKinds[inviteFilter].key == 'blacklist'
    inviteUi.inviteFrame:setVisible(not isBlacklist)
    inviteUi.blacklistFrame:setVisible(isBlacklist)
    if isBlacklist then
        inviteUi.blacklist:setItems(invitations.blacklist, true)
    else
        inviteUi.list:setItems(invitations[InviteKinds[inviteFilter].key], true)
    end
end

local function renderInvitation(row, entry)
    if not row.cells then
        createColumns(row, InviteColumns)
    end
    local values = { entry.name, entry.inviterName, formatDate(entry.date) }
    for i, cell in ipairs(row.cells) do
        fitLabel(cell, tostring(values[i] or ''))
    end
    local kind = InviteKinds[inviteFilter].key
    bindMenu(row, entry, function(item)
        return inviteMenuOptions(kind, item)
    end)
end

local function renderBlacklisted(row, entry)
    if not row.cells then
        createColumns(row, BlacklistColumns)
    end
    fitLabel(row.cells[1], entry.name or '')
    fitLabel(row.cells[2], formatDate(entry.date))
    bindMenu(row, entry, function(item)
        return inviteMenuOptions('blacklist', item)
    end)
end

function setInvitations(received, sent)
    invitations.received = received or {}
    invitations.sent = sent or {}
    updateInvitations()
end

function setBlacklist(list)
    invitations.blacklist = list or {}
    updateInvitations()
end

function getInvitations()
    return invitations
end

Tabs.invites = {
    create = function(panel)
        local titles = {}
        for i, kind in ipairs(InviteKinds) do
            titles[i] = tr(kind.title, '0')
        end
        inviteUi.radios, inviteUi.layout = radioRow(filterPanel(panel), 11, titles, function(index)
            inviteFilter = index
            updateInvitations()
        end)
        inviteUi.inviteFrame, inviteUi.list = createTable(panel, 15, 41, 720, 379, InviteColumns,
            { rowStyle = 'SocialRow', rowHeight = 16, render = renderInvitation })
        inviteUi.blacklistFrame, inviteUi.blacklist = createTable(panel, 15, 41, 720, 379, BlacklistColumns,
            { rowStyle = 'SocialRow', rowHeight = 16, render = renderBlacklisted })
        inviteUi.blacklistFrame:setVisible(false)
        inviteFilter = 1
    end,
    show = function()
        updateInvitations()
        sendFriendAction(FriendAction.LoadInviteList)
        sendFriendAction(FriendAction.LoadBlacklist)
    end,
    reset = function()
        inviteUi = {}
        invitations = { received = {}, sent = {}, blacklist = {} }
    end,
}

-- search ---------------------------------------------------------------------

local CharacterColumns = {
    { x = 0, width = 456, title = 'Characters' },
    { x = 456, width = 50, title = 'Level' },
    { x = 506, width = 100, title = 'Vocation' },
    { x = 606, width = 100, title = 'World' },
}

-- "Invite as friend" needs an account with a main character (friends_account_search_button_friendinvite_tooltip)
function hasMainCharacter(result)
    for _, character in ipairs(result and result.characters or {}) do
        if character.isMain then
            return true
        end
    end
    return false
end

-- the page of the character takes the place of the search (showCharacterInfo of FriendsAccountSearchPage.qml)
function closeCharacterDetails()
    if not searchUi.character or not searchUi.character:isVisible() then
        return
    end
    modules.game_cyclopedia.Cyclopedia.closeCharacterInfo()
    searchUi.character:setVisible(false)
    searchUi.page:setVisible(true)
    setBackButton(nil)
end

function openCharacterDetails(character)
    searchUi.page:setVisible(false)
    searchUi.character:setVisible(true)
    setBackButton(closeCharacterDetails)
    modules.game_cyclopedia.Cyclopedia.openCharacterInfo(character.id, character.name, searchUi.character)
end

local function renderCharacter(row, character)
    if not row.cells then
        row.outfit = create('UICreature', row, 10, 1, 64, 64)
        row.name = label(row, 79, 18, '', 230, 'SocialVipNameText')
        row.title = label(row, 79, 34, '', 250, 'SocialTitleText')
        row.details = create('SocialDetailsButton', row, 429, 23)
        row.main = create('SocialIcon', row, 313, 21, 9, 8)
        row.main:setImageSource('/images/game/entergame/maincharacter')
        row.main:setPhantom(false)
        row.main:setTooltip(tr("This character is the account's main character."))
        createColumns(row, CharacterColumns, 26)
        row.cells[1]:setVisible(false)
    end
    setCreatureOutfit(row.outfit, character.outfit)
    fitLabel(row.name, character.name or '')
    -- VipOnline style for online characters (FriendsAccountSearchPage.qml)
    row.name:setOn(character.isOnline == true)
    fitLabel(row.title, character.title or '')
    -- the outfit, the name, the title and the button open the character
    for _, widget in ipairs({ row.outfit, row.name, row.title, row.details }) do
        widget:setPhantom(false)
        widget.onClick = function()
            openCharacterDetails(character)
        end
    end
    row.main:setVisible(character.isMain == true)
    row.main:setMarginLeft(79 + row.name:getTextSize().width + 5)
    local values = { '', character.level, character.vocation, character.world }
    for i = 2, #row.cells do
        fitLabel(row.cells[i], tostring(values[i] or ''))
    end
    row.cells[2]:setTextAlign(AlignRight)
end

local function updateSearch()
    if not searchUi.result then
        return
    end
    local showResult = searchState == 'result' and search ~= nil
    searchUi.details:setVisible(showResult)
    searchUi.result:getParent():setVisible(not showResult)
    if searchState == 'noresults' then
        searchUi.result:setText(tr('No result.'))
    elseif searchState == 'prompt' then
        searchUi.result:setText(tr("Type in a character name to learn more about this character's account."))
    else
        searchUi.result:setText('')
    end
    if not showResult then
        return
    end

    local info = search.showAccountInfo
    searchUi.accountBox:setVisible(info)
    if info then
        -- the last login only shows while nobody of the account is online
        searchUi.lastLoginRow:setVisible(not search.isOnline)
        searchUi.online:setText(search.isOnline and tr('online') or tr('offline'))
        -- FriendsAccountSearchPage.qml: textColors VipOnline / VipOffline
        searchUi.online:setOn(search.isOnline == true)
        searchUi.lastLogin:setText(search.lastGameLogin and search.lastGameLogin > 0
            and os.date('%Y-%m-%d %H:%M', search.lastGameLogin) or '')
        searchUi.premium:setText(search.isPremium and tr('Premium') or tr('free'))
        fitLabel(searchUi.loyalty, search.loyaltyTitle or '')
        searchUi.loyalty:setVisible((search.loyaltyTitle or '') ~= '')
        searchUi.badges:destroyChildren()
        for _, badge in ipairs(search.badges) do
            local icon = g_ui.createWidget('SocialBadge', searchUi.badges)
            icon:setImageClip({ x = (badge.id - 1) * 64, y = 0, width = 64, height = 64 })
            icon:setTooltip(badge.name)
        end
        -- centred while the badges fit, else a scroll bar
        local width = #search.badges * 66 - 2
        local fits = width <= 460
        searchUi.badges:setWidth(math.max(1, math.min(width, 460)))
        searchUi.badges:setMarginLeft(250 + math.floor((460 - searchUi.badges:getWidth()) / 2))
        searchUi.badges:setMarginTop(fits and 13 or 5)
        searchUi.badgesBar:setVisible(not fits)
    end

    local canInvite = not search.isFriendOrInvited and not search.isOnBlacklist and hasMainCharacter(search)
    searchUi.inviteButton:setEnabled(canInvite)
    searchUi.inviteButton:setTooltip(tr('Only accounts with a main character can be invited as friends.'))
    -- FriendsAccountSearchPage.qml: both buttons have the same condition
    searchUi.blacklistButton:setEnabled(canInvite)
    for i, entry in ipairs(searchUi.tables) do
        local chosen = i == (info and 1 or 2)
        entry.frame:setVisible(chosen)
        entry.list:setItems(chosen and search.characters or {}, false)
    end
end

-- FriendsAccountSearchPage.qml: the search needs at least 2 characters (nameFilterText.text.length >= 2)
function isSearchableName(text)
    return text:trim():len() >= 2
end

-- disabled: the button under the TibiaDisabledOverlay (FriendsAccountSearchPage.qml l.588-599)
function setSearchButtonEnabled(enabled)
    searchUi.button:setEnabled(enabled)
    searchUi.button.disabledOverlay:setVisible(not enabled)
end

local function doSearch()
    local name = searchUi.field:getText():trim()
    if not isSearchableName(name) then
        return
    end
    search = nil
    searchState = 'loading'
    searchedName = name
    updateSearch()
    sendFriendAction(FriendAction.SearchAccount, name)
end

-- the server answers an invite or a blacklist only with the lists: ask the search again so the result (and its
-- buttons) follows the new state
local function refreshSearch()
    if searchedName then
        sendFriendAction(FriendAction.SearchAccount, searchedName)
    end
end

-- opens the Search tab with the account of a character (showAccountDetails of the QML)
function searchCharacter(name)
    selectTab('search')
    if searchUi.field then
        searchUi.field:setText(name)
        doSearch()
    end
end

function setSearchResult(result)
    search = result
    searchState = result and 'result' or 'noresults'
    updateSearch()
end

function getSearchState()
    return searchState, search
end

Tabs.search = {
    create = function(window)
        searchUi.character = create('UIWidget', window, 41, 2, 668, 418)
        searchUi.character:setVisible(false)
        local panel = create('UIWidget', window, 0, 0, 750, 421)
        searchUi.page = panel
        local box = create('SocialRaised', panel, 15, 0, 720, 41)
        -- right aligned against the field; a longer translation grows to the left
        label(box, 15, 15, tr('Search Character:'), 303, 'SocialRightText')
        searchUi.field = create('SocialNameEdit', box, 324, 10, 179, 22)
        searchUi.field:setMaxLength(30)
        searchUi.button = create('SocialSearchButton', box, 503, 10, 21, 22)
        searchUi.button:setIcon('/images/icons/icon-search')
        setSearchButtonEnabled(false)
        searchUi.button.onClick = doSearch

        local sunken = create('SocialSunken', panel, 15, 47, 720, 374)
        searchUi.result = create('SocialEmpty', sunken, 1, 1, 718, 372)

        -- account block, buttons and the character table (FriendsAccountSearchPage.qml)
        local details = create('UIWidget', panel, 15, 47, 720, 374)
        searchUi.details = details
        local account = create('SocialRaised', details, 0, 0, 720, 91)
        searchUi.accountBox = account
        label(account, 10, 10, tr('Online Status:'), 110)
        searchUi.online = label(account, 122, 10, '', 85, 'SocialOnlineStatusText')
        searchUi.lastLoginRow = create('UIWidget', account, 0, 29, 245, 14)
        searchUi.lastLoginRow:setPhantom(true)
        label(searchUi.lastLoginRow, 10, 0, tr('Last Game Login:'), 110)
        searchUi.lastLogin = label(searchUi.lastLoginRow, 122, 0, '', 122)
        label(account, 10, 48, tr('Account Status:'), 110)
        searchUi.premium = label(account, 122, 48, '', 85)
        searchUi.loyalty = label(account, 10, 67, '', 235)
        searchUi.badges = create('SocialBadges', account, 250, 13, 460, 66)
        searchUi.badgesBar = create('TibiaHorizontalScrollBar', account, 250, 73, 460)
        searchUi.badges:setHorizontalScrollBar(searchUi.badgesBar)

        -- below the account box, or in its place when the account is not shown
        searchUi.tables = {}
        for _, top in ipairs({ 96, 0 }) do
            local frame, list = createTable(details, 0, top, 720, 349 - top, CharacterColumns,
                { rowStyle = 'SocialRow', rowHeight = 66, render = renderCharacter })
            table.insert(searchUi.tables, { frame = frame, list = list })
        end
        searchUi.inviteButton = create('SocialButton', details, 255, 354, 100, 20)
        searchUi.inviteButton:setText(tr('Invite as friend'))
        searchUi.inviteButton.onClick = function()
            if search then
                searchUi.inviteButton:setEnabled(false)
                sendFriendAction(FriendAction.SendInvite, search.accountId)
                refreshSearch()
            end
        end
        searchUi.blacklistButton = create('SocialButton', details, 365, 354, 100, 20)
        searchUi.blacklistButton:setText(tr('Add to Blacklist'))
        searchUi.blacklistButton.onClick = function()
            if search then
                searchUi.blacklistButton:setEnabled(false)
                sendFriendAction(FriendAction.AddToBlacklist, search.accountId)
                refreshSearch()
            end
        end

        searchUi.field.onTextChange = function(_, text)
            setSearchButtonEnabled(isSearchableName(text))
        end
        searchUi.field.onKeyPress = function(_, keyCode)
            if keyCode == KeyEnter or keyCode == KeyReturn then
                doSearch()
                return true
            end
            return false
        end
        searchState = 'prompt'
        updateSearch()
    end,
    show = updateSearch,
    reset = function()
        searchUi = {}
        search = nil
        searchState = 'prompt'
    end,
}

-- data of the server ----------------------------------------------------------

local function showFriendError(data)
    if data.error == FriendError.AccountSearchNoResults then
        setSearchResult(nil)
        return
    end
    if searchState == 'loading' then
        searchState = 'prompt'
    end
    -- the buttons turned off by an action come back with the current state of the result
    updateSearch()
    local text
    if data.error == FriendError.NoMainCharacter then
        text = tr('You need to set a main character to use this feature.')
    else
        text = data.message or ''
    end
    if text ~= '' then
        displayInfoBox(tr('Social'), text)
    end
end

function onFriendSystemData(kind, data)
    if kind == FriendDataType.Error then
        showFriendError(data)
    elseif kind == FriendDataType.FriendList then
        setFriends(data.friends)
    elseif kind == FriendDataType.InviteList then
        setInvitations(data.received, data.sent)
    elseif kind == FriendDataType.Blacklist then
        setBlacklist(data.blacklist)
    elseif kind == FriendDataType.AccountSearch then
        setSearchResult(data)
    elseif kind == FriendDataType.BadgeList then
        Tabs.badges.setBadges(data.badges)
    elseif kind == FriendDataType.Settings then
        Tabs.config.setSettings(data.settings)
    elseif kind == FriendDataType.InviteNotice then
        -- a new invitation arrived: reload the list when it is on screen
        if isTabShown('invites') then
            sendFriendAction(FriendAction.LoadInviteList)
        end
    elseif kind == FriendDataType.FriendshipNotice then
        if isTabShown('friends') then
            sendFriendAction(FriendAction.LoadFriendList)
        end
        if isTabShown('invites') then
            sendFriendAction(FriendAction.LoadInviteList)
        end
    end
end

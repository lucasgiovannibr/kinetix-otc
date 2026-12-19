-- Phase 3 part 2 offline tests, group "amigos" (05-1): friend system of the Social dialog.
--   powershell -File tools\run_lua_tests.ps1 -Suite fase3b_amigos
-- Each result goes to the log as "LUATEST PASS|FAIL <name>".
-- The 0x74 bytes below are built exactly as the new Canary writes them
-- (D:\OT SERVER\meu-server\canary\canary-main\data\libs\systems\friends.lua, function and line given in each case),
-- and the 0x81 bytes are checked against the order FriendSystem.parseAction (friends.lua:760) reads them.

local passed, failed = 0, 0

local function report(name, ok, detail)
    if ok then
        passed = passed + 1
        g_logger.info('LUATEST PASS ' .. name)
    else
        failed = failed + 1
        g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(detail or ''))
    end
end

local function eq(actual, expected, label)
    if actual ~= expected then
        error((label or 'value') .. ': expected ' .. tostring(expected) .. ', got ' .. tostring(actual), 2)
    end
end

local function test(name, fn)
    local ok, err = pcall(fn)
    report(name, ok, err)
end

-- little-endian writer, as NetworkMessage of the Canary (strings: u16 length + bytes)
local function Writer()
    local parts = {}
    local w = {}
    function w.u8(v) parts[#parts + 1] = string.char(v % 256) return w end
    function w.u16(v) return w.u8(v % 256).u8(math.floor(v / 256) % 256) end
    function w.u32(v) return w.u16(v % 65536).u16(math.floor(v / 65536) % 65536) end
    function w.str(s) w.u16(#s) parts[#parts + 1] = s return w end
    function w.bytes() return table.concat(parts) end
    -- OutputMessage interface used by writeFriendAction
    function w:addU8(v) w.u8(v) end
    function w:addU16(v) w.u16(v) end
    function w:addU32(v) w.u32(v) end
    function w:addString(s) w.str(s) end
    return w
end

-- InputMessage-like reader over a byte string
local function Reader(bytes)
    local pos = 1
    local r = {}
    local function byte()
        local b = bytes:byte(pos)
        if not b then error('read past the end at ' .. pos, 3) end
        pos = pos + 1
        return b
    end
    function r:getU8() return byte() end
    function r:getU16() local a = byte() return a + byte() * 256 end
    function r:getU32() local a = r:getU16() return a + r:getU16() * 65536 end
    function r:getString()
        local n = r:getU16()
        local s = bytes:sub(pos, pos + n - 1)
        pos = pos + n
        return s
    end
    function r.left() return #bytes - pos + 1 end
    return r
end

-- addOutfit (friends.lua:213): u16 looktype; colors + addons, or u16 lookTypeEx when looktype is 0
local function outfit(w, lookType, head, body, legs, feet, addons)
    w.u16(lookType)
    if lookType ~= 0 then
        w.u8(head).u8(body).u8(legs).u8(feet).u8(addons)
    else
        w.u16(0)
    end
end

local function readAll(bytes)
    local social = modules.game_social
    local reader = Reader(bytes)
    local kind, data = social.readFriendSystemData(reader)
    eq(reader.left(), 0, 'bytes left after the packet')
    return kind, data
end

local function run()
    local social = modules.game_social
    assert(social and social.readFriendSystemData, 'game_social not loaded')
    local Type, Action, Group = social.FriendDataType, social.FriendAction, social.FriendGroup

    test('05-1 enums: numbers of the client.exe protobuf enums', function()
        eq(Type.Error, 0) eq(Type.InviteNotice, 1) eq(Type.FriendList, 2) eq(Type.InviteList, 3)
        eq(Type.Blacklist, 4) eq(Type.AccountSearch, 5) eq(Type.BadgeList, 6) eq(Type.FriendshipNotice, 7)
        eq(Type.Settings, 8)
        eq(Action.SearchAccount, 11) eq(Action.SetCharacterTitle, 14) eq(Action.ChangeSetting, 16)
        eq(Group.NoFriend, 0) eq(Group.Contact, 1) eq(Group.Friend, 2) eq(Group.CloseFriend, 3)
    end)

    -- sendFriendList (friends.lua:398) + addFriendCharacter (friends.lua:385)
    test('05-1 0x74 type 2: friend list as FriendSystem.sendFriendList writes it', function()
        local w = Writer().u8(Type.FriendList).u16(2)
        w.u32(10).u32(501).str('Knight One').str('').str('Elite Knight').str('Kinetix').u16(250)
        outfit(w, 131, 1, 2, 3, 4, 3)
        w.u8(Group.CloseFriend).u32(1700000000)
        w.u32(11).u32(777).str('Druid Two').str('').str('Druid').str('Kinetix').u16(8)
        outfit(w, 0)
        w.u8(Group.Contact).u32(1700000100)
        local kind, data = readAll(w.bytes())
        eq(kind, Type.FriendList, 'type')
        eq(#data.friends, 2, 'count')
        local first = data.friends[1]
        eq(first.accountId, 10) eq(first.characterId, 501) eq(first.name, 'Knight One')
        eq(first.vocation, 'Elite Knight') eq(first.world, 'Kinetix') eq(first.level, 250)
        eq(first.outfit.type, 131) eq(first.outfit.head, 1) eq(first.outfit.feet, 4) eq(first.outfit.addons, 3)
        eq(first.group, Group.CloseFriend) eq(first.since, 1700000000)
        eq(data.friends[2].outfit.type, 0, 'item visual') eq(data.friends[2].group, Group.Contact)
    end)

    -- sendInviteList (friends.lua:433)
    test('05-1 0x74 type 3: invitations split by the bool (1 received, 0 sent)', function()
        local w = Writer().u8(Type.InviteList).u16(3)
        w.u8(1).u32(20).str('Main A').str('').str('Alt of A').u32(1700000200)
        w.u8(0).u32(21).str('Main B').str('').str('My Char').u32(1700000300)
        w.u8(1).u32(22).str('Main C').str('').str('Main C').u32(1700000400)
        local kind, data = readAll(w.bytes())
        eq(kind, Type.InviteList)
        eq(#data.received, 2, 'received') eq(#data.sent, 1, 'sent')
        eq(data.received[1].inviterName, 'Alt of A') eq(data.received[1].name, 'Main A')
        eq(data.sent[1].accountId, 21) eq(data.sent[1].date, 1700000300)
    end)

    -- sendBlacklist (friends.lua:476)
    test('05-1 0x74 type 4: blacklist', function()
        local w = Writer().u8(Type.Blacklist).u16(1).u32(30).str('Bad Guy').u32(1700000500)
        local kind, data = readAll(w.bytes())
        eq(kind, Type.Blacklist) eq(#data.blacklist, 1)
        eq(data.blacklist[1].accountId, 30) eq(data.blacklist[1].name, 'Bad Guy') eq(data.blacklist[1].date, 1700000500)
    end)

    -- sendAccountSearch (friends.lua:539)
    test('05-1 0x74 type 5: account search with account block, badges and characters', function()
        local w = Writer().u8(Type.AccountSearch).u32(40)
        w.u8(1).u8(0).u8(1) -- friend or invited, on blacklist, showAccountInfo
        w.u8(1).u32(1700000600).u8(1).str('Warden of Tibia') -- online, last login, premium, loyalty title
        w.u8(2).u32(1).str('Fledgeling Hero').u32(6).str('Tibia Loyalist (Grade 1)')
        w.u8(2)
        w.u32(601).str('Searched Char').u8(1).str('').str('Master Sorcerer').str('Kinetix').u16(300).u8(1)
        outfit(w, 130, 10, 20, 30, 40, 1)
        w.u32(602).str('Second Char').u8(0).str('').str('None').str('Kinetix').u16(1).u8(0)
        outfit(w, 0)
        local kind, data = readAll(w.bytes())
        eq(kind, Type.AccountSearch)
        eq(data.accountId, 40) eq(data.isFriendOrInvited, true) eq(data.isOnBlacklist, false)
        eq(data.showAccountInfo, true) eq(data.isOnline, true) eq(data.lastGameLogin, 1700000600)
        eq(data.isPremium, true) eq(data.loyaltyTitle, 'Warden of Tibia')
        eq(#data.badges, 2) eq(data.badges[2].id, 6)
        eq(#data.characters, 2) eq(data.characters[1].isMain, true) eq(data.characters[1].isOnline, true)
        eq(data.characters[1].level, 300) eq(data.characters[1].outfit.type, 130)
        eq(data.characters[2].isMain, false)
        assert(social.hasMainCharacter(data), 'has main character')
    end)

    test('05-1 0x74 type 5: without "Show Account Info" the block is not read', function()
        local w = Writer().u8(Type.AccountSearch).u32(41).u8(0).u8(1).u8(0).u8(1)
        w.u32(700).str('Only Main').u8(1).str('').str('Paladin').str('Kinetix').u16(50).u8(0)
        outfit(w, 129, 0, 0, 0, 0, 0)
        local _, data = readAll(w.bytes())
        eq(data.showAccountInfo, false) eq(data.isOnBlacklist, true)
        eq(#data.badges, 0) eq(#data.characters, 1) eq(data.characters[1].name, 'Only Main')
    end)

    -- sendBadgeList (friends.lua:507)
    test('05-1 0x74 type 6: badge list', function()
        local w = Writer().u8(Type.BadgeList).u8(2)
        w.u32(1).str('Fledgeling Hero').str('The account is older than 1 year.').u8(1).u8(0)
        w.u32(2).str('Veteran Hero').str('The account is older than 5 years.').u8(0).u8(0)
        local kind, data = readAll(w.bytes())
        eq(kind, Type.BadgeList) eq(#data.badges, 2)
        eq(data.badges[1].unlocked, true) eq(data.badges[1].visible, false)
        eq(data.badges[2].description, 'The account is older than 5 years.')
    end)

    -- sendSettings (friends.lua:524)
    test('05-1 0x74 type 8: settings of the four groups', function()
        local w = Writer().u8(Type.Settings).u8(4)
        w.u8(3).u8(1).u8(1).u8(1)
        w.u8(2).u8(1).u8(1).u8(0)
        w.u8(1).u8(1).u8(0).u8(1)
        w.u8(0).u8(0).u8(0).u8(0)
        local kind, data = readAll(w.bytes())
        eq(kind, Type.Settings) eq(#data.settings, 4)
        eq(data.settings[2].group, Group.Friend) eq(data.settings[2].allowInspect, false)
        eq(data.settings[3].showAccountInfo, false)
    end)

    -- sendError (friends.lua:367) and sendNotice (friends.lua:377)
    test('05-1 0x74 type 0: the string follows only FRIENDSYSTEM_ERROR_OTHER', function()
        local _, other = readAll(Writer().u8(Type.Error).u8(1).str('You have already invited this account.').bytes())
        eq(other.error, 1) eq(other.message, 'You have already invited this account.')
        local _, none = readAll(Writer().u8(Type.Error).u8(2).bytes())
        eq(none.error, 2) eq(none.message, nil)
        local _, noMain = readAll(Writer().u8(Type.Error).u8(0).bytes())
        eq(noMain.error, 0)
    end)

    test('05-1 0x74 types 1 and 7: notices carry only the type', function()
        eq((readAll(Writer().u8(Type.InviteNotice).bytes())), Type.InviteNotice)
        eq((readAll(Writer().u8(Type.FriendshipNotice).bytes())), Type.FriendshipNotice)
    end)

    -- 0x81: bytes in the order FriendSystem.parseAction (friends.lua:760) reads them
    test('05-1 0x81: each action writes the official layout (client.exe 140685d20)', function()
        local function written(...)
            local w = Writer()
            social.writeFriendAction(w, ...)
            return w.bytes()
        end
        eq(written(Action.LoadFriendList), Writer().u8(0).bytes(), 'load friend list')
        eq(written(Action.LoadInviteList), Writer().u8(1).bytes(), 'load invites')
        eq(written(Action.LoadBlacklist), Writer().u8(2).bytes(), 'load blacklist')
        eq(written(Action.SendInvite, 99), Writer().u8(3).u32(99).bytes(), 'send invite')
        eq(written(Action.AcceptInvite, 99, Group.Contact), Writer().u8(4).u32(99).u8(1).bytes(), 'accept')
        eq(written(Action.DeclineInvite, 99), Writer().u8(5).u32(99).bytes(), 'decline')
        eq(written(Action.CancelInvite, 99), Writer().u8(6).u32(99).bytes(), 'cancel')
        eq(written(Action.AddToBlacklist, 99), Writer().u8(7).u32(99).bytes(), 'blacklist')
        eq(written(Action.RemoveFromBlacklist, 99), Writer().u8(8).u32(99).bytes(), 'unblacklist')
        eq(written(Action.RemoveFriend, 99), Writer().u8(9).u32(99).bytes(), 'unfriend')
        eq(written(Action.ChangeFriendGroup, 99, Group.CloseFriend), Writer().u8(10).u32(99).u8(3).bytes(), 'group')
        eq(written(Action.SearchAccount, 'Some Name'), Writer().u8(11).str('Some Name').bytes(), 'search')
        eq(written(Action.LoadBadges), Writer().u8(12).bytes(), 'load badges')
        eq(written(Action.ChangeBadgeVisibility, 7, true), Writer().u8(13).u32(7).u8(1).bytes(), 'badge visible')
        eq(written(Action.SetCharacterTitle, 5), Writer().u8(14).u8(5).bytes(), 'title')
        eq(written(Action.LoadSettings), Writer().u8(15).bytes(), 'load settings')
        eq(written(Action.ChangeSetting, Group.Friend, true, false, true), Writer().u8(16).u8(2).u8(1).u8(0).u8(1).bytes(),
            'setting')
    end)

    -- screen rules --------------------------------------------------------------------------------------------
    test('05-1 friend list: radio filters Show all / Close Friends / Friends / Contacts', function()
        local list = { { group = 3 }, { group = 2 }, { group = 1 }, { group = 2 } }
        eq(#social.filterFriends(list, 1), 4, 'all')
        eq(#social.filterFriends(list, 2), 1, 'close friends')
        eq(#social.filterFriends(list, 3), 2, 'friends')
        eq(#social.filterFriends(list, 4), 1, 'contacts')
    end)

    test('05-1 friend list menu: official texts, without the current group, and Unfriend', function()
        local options = social.friendMenuOptions({ accountId = 1, name = 'X', group = Group.Friend })
        eq(#options, 3, 'options')
        eq(options[1][1], tr('Change friend group to Close Friends'))
        eq(options[2][1], tr('Change friend group to Contacts'))
        eq(options[3][1], tr('Unfriend'))
    end)

    test('05-1 invitation menus: received, sent and blacklist', function()
        local received = social.inviteMenuOptions('received', { accountId = 1 })
        eq(#received, 5, 'received options')
        eq(received[1][1], tr('Accept Invitation (Close Friend)'))
        eq(received[4][1], tr('Decline Invitation'))
        eq(received[5][1], tr('Add to Blacklist'))
        eq(social.inviteMenuOptions('sent', { accountId = 1 })[1][1], tr('Cancel Invitation'))
        eq(social.inviteMenuOptions('blacklist', { accountId = 1 })[1][1], tr('Remove from Blacklist'))
    end)

    test('05-1 menu actions send the matching 0x81 (stub of sendFriendAction)', function()
        local sent = {}
        local real = social.sendFriendAction
        social.sendFriendAction = function(...) sent[#sent + 1] = { ... } end
        local ok, err = pcall(function()
            social.inviteMenuOptions('received', { accountId = 55 })[3][2]()
            social.inviteMenuOptions('sent', { accountId = 56 })[1][2]()
            social.friendMenuOptions({ accountId = 57, name = 'Y', group = Group.Contact })[1][2]()
        end)
        social.sendFriendAction = real
        assert(ok, err)
        eq(sent[1][1], Action.AcceptInvite) eq(sent[1][2], 55) eq(sent[1][3], Group.Contact)
        eq(sent[2][1], Action.CancelInvite) eq(sent[2][2], 56)
        eq(sent[3][1], Action.ChangeFriendGroup) eq(sent[3][2], 57) eq(sent[3][3], Group.CloseFriend)
    end)

    test('05-1 badges: filters All / Locked / Unlocked / Displayed / Hidden', function()
        local locked = { unlocked = false, visible = false }
        local shown = { unlocked = true, visible = true }
        local hidden = { unlocked = true, visible = false }
        eq(social.acceptsBadge(locked, 1), true)
        eq(social.acceptsBadge(locked, 2), true) eq(social.acceptsBadge(shown, 2), false)
        eq(social.acceptsBadge(hidden, 3), true)
        eq(social.acceptsBadge(shown, 4), true) eq(social.acceptsBadge(hidden, 4), false)
        eq(social.acceptsBadge(hidden, 5), true) eq(social.acceptsBadge(shown, 5), false)
    end)

    test('05-1 config: what Others may see is forced on every friend group', function()
        social.Tabs.config.setSettings({
            { group = 0, showCharacterInfo = true, showAccountInfo = false, allowInspect = false },
            { group = 1, showCharacterInfo = false, showAccountInfo = false, allowInspect = true },
        })
        eq(social.isSettingForced(Group.Contact, 'showCharacterInfo'), true, 'forced')
        eq(social.isSettingForced(Group.Contact, 'showAccountInfo'), false, 'free')
        eq(social.isSettingForced(Group.NoFriend, 'showCharacterInfo'), false, 'others itself')
        eq(social.Tabs.config.getSetting(Group.Contact).allowInspect, true, 'stored')
        social.Tabs.config.reset()
    end)

    test('05-1 dispatch: 0x74 data reaches the tabs (friend list, search, no results)', function()
        social.onFriendSystemData(Type.FriendList, { friends = { { accountId = 1, name = 'A', group = 2 } } })
        eq(#social.getFriends(), 1, 'friends stored')
        social.onFriendSystemData(Type.AccountSearch, { accountId = 9, characters = {}, badges = {} })
        local state, result = social.getSearchState()
        eq(state, 'result') eq(result.accountId, 9)
        social.onFriendSystemData(Type.Error, { error = 2 })
        eq((social.getSearchState()), 'noresults')
        social.onFriendSystemData(Type.Blacklist, { blacklist = { { accountId = 3, name = 'B', date = 0 } } })
        eq(#social.getInvitations().blacklist, 1, 'blacklist stored')
        social.Tabs.friends.reset() social.Tabs.invites.reset() social.Tabs.search.reset()
    end)
end

local function finish()
    g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d skipped=0', passed, failed))
    scheduleEvent(function() g_app.exit() end, 300)
end

function init()
    scheduleEvent(function()
        local ok, err = pcall(run)
        if not ok then
            failed = failed + 1
            g_logger.info('LUATEST FAIL setup ' .. tostring(err))
        end
        finish()
    end, 3000)
end

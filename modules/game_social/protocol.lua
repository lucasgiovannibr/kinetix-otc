-- team finder packets (0x2C = own team, 0x2D = list of teams)

local OpcodeLeader = 0x2C
local OpcodeMember = 0x2D

local function send(opcode, write)
    local protocol = g_game.getProtocolGame()
    if not protocol or not g_game.isOnline() then
        return
    end
    local msg = OutputMessage.create()
    msg:addU8(opcode)
    write(msg)
    protocol:send(msg)
end

function requestTeamList()
    send(OpcodeMember, function(msg)
        msg:addU8(0)
    end)
end

function sendJoinTeam(leaderId)
    send(OpcodeMember, function(msg)
        msg:addU8(1)
        msg:addU32(leaderId)
    end)
end

function sendLeaveTeam(leaderId)
    send(OpcodeMember, function(msg)
        msg:addU8(2)
        msg:addU32(leaderId)
    end)
end

function requestOwnTeam()
    send(OpcodeLeader, function(msg)
        msg:addU8(0)
    end)
end

function sendUnlistTeam()
    send(OpcodeLeader, function(msg)
        msg:addU8(1)
    end)
end

function sendMemberStatus(memberId, status)
    send(OpcodeLeader, function(msg)
        msg:addU8(2)
        msg:addU32(memberId)
        msg:addU8(status)
    end)
end

local function addActivity(msg, team)
    msg:addU8(team.type)
    if team.type == ActivityType.Hunt then
        msg:addU16(team.huntType or 0)
        msg:addU16(team.activityId)
    elseif team.type == ActivityType.Boss or team.type == ActivityType.Quest then
        msg:addU16(team.activityId)
    end
end

local function readActivity(msg, team)
    team.type = msg:getU8()
    team.activityId = 0
    if team.type == ActivityType.Hunt then
        team.huntType = msg:getU16()
        team.activityId = msg:getU16()
    elseif team.type == ActivityType.Boss or team.type == ActivityType.Quest then
        team.activityId = msg:getU16()
    end
end

function sendPublishTeam(team)
    send(OpcodeLeader, function(msg)
        msg:addU8(3)
        msg:addU16(team.minLevel)
        msg:addU16(team.maxLevel)
        msg:addU8(team.vocations)
        msg:addU16(team.slots)
        msg:addU16(team.freeSlots)
        msg:addU8(team.includeParty and 1 or 0)
        msg:addU32(team.startTime)
        addActivity(msg, team)
    end)
end

local function parseTeamList(protocol, msg)
    -- 15.40 (client.exe): u8 exceeded; the u16 count and list follow only when it is 0
    local exceeded = msg:getU8() ~= 0
    if exceeded then
        onTeamList({ exceeded = true, teams = {} })
        return
    end
    local list = { exceeded = false, teams = {} }
    local count = msg:getU16()
    for _ = 1, count do
        local team = {}
        team.leaderId = msg:getU32()
        team.leader = msg:getString()
        team.minLevel = msg:getU16()
        team.maxLevel = msg:getU16()
        team.vocations = msg:getU8()
        team.slots = msg:getU16()
        team.usedSlots = msg:getU16()
        team.startTime = msg:getU32()
        readActivity(msg, team)
        team.status = msg:getU8()
        table.insert(list.teams, team)
    end
    onTeamList(list)
end

local function readMember(msg)
    local member = { id = msg:getU32() }
    member.name = msg:getString()
    member.level = msg:getU16()
    member.vocation = msg:getU8()
    member.status = msg:getU8()
    return member
end

local function parseOwnTeam(protocol, msg)
    -- 15.40 (client.exe 1406740e0): u8 reset; when 0: the team, u16 n and n x {u32, string16, u16, u8, u8}
    if msg:getU8() ~= 0 then
        onOwnTeam(nil)
        return
    end

    local team = {}
    team.minLevel = msg:getU16()
    team.maxLevel = msg:getU16()
    team.vocations = msg:getU8()
    team.slots = msg:getU16()
    team.freeSlots = msg:getU16()
    team.startTime = msg:getU32()
    readActivity(msg, team)

    -- ASSUMED(15.40): the leader is the first entry of the list (the Canary sends him so)
    team.members = {}
    local count = msg:getU16()
    for i = 1, count do
        local member = readMember(msg)
        member.leader = i == 1 or nil
        table.insert(team.members, member)
    end
    onOwnTeam(team)
end

local registered = false

function registerTeamFinderProtocol()
    if registered then
        return
    end
    ProtocolGame.registerOpcode(OpcodeLeader, parseOwnTeam)
    ProtocolGame.registerOpcode(OpcodeMember, parseTeamList)
    registered = true
end

function unregisterTeamFinderProtocol()
    if not registered then
        return
    end
    ProtocolGame.unregisterOpcode(OpcodeLeader)
    ProtocolGame.unregisterOpcode(OpcodeMember)
    registered = false
end

-- friend system ---------------------------------------------------------------
-- 0x74 FRIENDSYSTEMDATA (server, client.exe 140670500) and 0x81 FRIENDSYSTEMACTION (client, client.exe 140685d20).
-- Type, action, error and group numbers are the protobuf enums of client.exe 15.40 (FRIENDSYSTEM_*).

local OpcodeFriendData = 0x74
local OpcodeFriendAction = 0x81

FriendDataType = {
    Error = 0,
    InviteNotice = 1,
    FriendList = 2,
    InviteList = 3,
    Blacklist = 4,
    AccountSearch = 5,
    BadgeList = 6,
    FriendshipNotice = 7,
    Settings = 8,
}

FriendAction = {
    LoadFriendList = 0,
    LoadInviteList = 1,
    LoadBlacklist = 2,
    SendInvite = 3,
    AcceptInvite = 4,
    DeclineInvite = 5,
    CancelInvite = 6,
    AddToBlacklist = 7,
    RemoveFromBlacklist = 8,
    RemoveFriend = 9,
    ChangeFriendGroup = 10,
    SearchAccount = 11,
    LoadBadges = 12,
    ChangeBadgeVisibility = 13,
    SetCharacterTitle = 14,
    LoadSettings = 15,
    ChangeSetting = 16,
}

FriendError = { NoMainCharacter = 0, Other = 1, AccountSearchNoResults = 2 }

FriendGroup = { NoFriend = 0, Contact = 1, Friend = 2, CloseFriend = 3 }

-- 15.40 (client.exe 1406577c0, called with 1): u16 looktype; colors and addons when not 0
local function readFriendOutfit(msg)
    local outfit = { type = msg:getU16(), head = 0, body = 0, legs = 0, feet = 0, addons = 0 }
    if outfit.type ~= 0 then
        outfit.head = msg:getU8()
        outfit.body = msg:getU8()
        outfit.legs = msg:getU8()
        outfit.feet = msg:getU8()
        -- ASSUMED(15.40): p2 (addons) of the visual is 1, as in AddOutfit; the .txt leaves it unknown
        outfit.addons = msg:getU8()
    else
        -- ASSUMED(15.40): the item branch of the visual is read (p3 = 1), as in the Canary AddOutfit
        outfit.auxType = msg:getU16()
    end
    return outfit
end

local function readBool(msg)
    return msg:getU8() ~= 0
end

local readers = {}

-- 15.40 (client.exe): u8 error; a string16 only for FRIENDSYSTEM_ERROR_OTHER
readers[FriendDataType.Error] = function(msg)
    local data = { error = msg:getU8() }
    if data.error == FriendError.Other then
        data.message = msg:getString()
    end
    return data
end

-- 15.40 (client.exe): u16 n x FriendListEntry
readers[FriendDataType.FriendList] = function(msg)
    local list = {}
    for _ = 1, msg:getU16() do
        local entry = {}
        entry.accountId = msg:getU32()
        entry.characterId = msg:getU32()
        entry.name = msg:getString()
        entry.title = msg:getString()
        entry.vocation = msg:getString()
        entry.world = msg:getString()
        entry.level = msg:getU16()
        entry.outfit = readFriendOutfit(msg)
        entry.group = msg:getU8()
        -- ASSUMED(15.40): u32 +0x20 of FriendListEntry, unnamed in the QML; the Canary sends when the friendship began
        entry.since = msg:getU32()
        table.insert(list, entry)
    end
    return { friends = list }
end

-- 15.40 (client.exe): u16 n x FriendInviteListEntry
readers[FriendDataType.InviteList] = function(msg)
    local received, sent = {}, {}
    for _ = 1, msg:getU16() do
        local entry = {}
        -- ASSUMED(15.40): the bool (+0x2c) splits receivedInvites/sentInvites; 1 = received (the Canary sends so)
        entry.received = readBool(msg)
        entry.accountId = msg:getU32()
        entry.name = msg:getString()
        entry.title = msg:getString()
        entry.inviterName = msg:getString()
        entry.date = msg:getU32()
        table.insert(entry.received and received or sent, entry)
    end
    return { received = received, sent = sent }
end

-- 15.40 (client.exe): u16 n x {u32 account, string16 main character, u32 date}
readers[FriendDataType.Blacklist] = function(msg)
    local list = {}
    for _ = 1, msg:getU16() do
        local entry = {}
        entry.accountId = msg:getU32()
        entry.name = msg:getString()
        entry.date = msg:getU32()
        table.insert(list, entry)
    end
    return { blacklist = list }
end

-- 15.40 (client.exe): FriendAccountSearchResults; names of the bools from FriendsAccountSearchPage.qml
readers[FriendDataType.AccountSearch] = function(msg)
    local data = { badges = {}, characters = {} }
    data.accountId = msg:getU32()
    -- ASSUMED(15.40): +0x43 isFriendOrInvited, +0x44 isOnBlacklist, +0x40 showAccountInfo (gate of the block below)
    data.isFriendOrInvited = readBool(msg)
    data.isOnBlacklist = readBool(msg)
    data.showAccountInfo = readBool(msg)
    if data.showAccountInfo then
        -- ASSUMED(15.40): +0x41 isOnline, +0x4c lastGameLogin (unix time), +0x42 isPremium
        data.isOnline = readBool(msg)
        data.lastGameLogin = msg:getU32()
        data.isPremium = readBool(msg)
        data.loyaltyTitle = msg:getString()
        for _ = 1, msg:getU8() do
            local badge = { id = msg:getU32() }
            badge.name = msg:getString()
            table.insert(data.badges, badge)
        end
    end
    for _ = 1, msg:getU8() do
        local character = {}
        character.id = msg:getU32()
        character.name = msg:getString()
        character.isMain = readBool(msg)
        character.title = msg:getString()
        character.vocation = msg:getString()
        character.world = msg:getString()
        character.level = msg:getU16()
        character.isOnline = readBool(msg)
        character.outfit = readFriendOutfit(msg)
        table.insert(data.characters, character)
    end
    return data
end

-- 15.40 (client.exe): u8 n x FriendBadgeEntry
readers[FriendDataType.BadgeList] = function(msg)
    local list = {}
    for _ = 1, msg:getU8() do
        local badge = { id = msg:getU32() }
        badge.name = msg:getString()
        badge.description = msg:getString()
        badge.unlocked = readBool(msg)
        badge.visible = readBool(msg)
        table.insert(list, badge)
    end
    return { badges = list }
end

-- 15.40 (client.exe): u8 n x FriendSettingsEntry {u8 group, bool character info, bool account info, bool inspect}
readers[FriendDataType.Settings] = function(msg)
    local list = {}
    for _ = 1, msg:getU8() do
        local entry = { group = msg:getU8() }
        entry.showCharacterInfo = readBool(msg)
        entry.showAccountInfo = readBool(msg)
        entry.allowInspect = readBool(msg)
        table.insert(list, entry)
    end
    return { settings = list }
end

-- reads one 0x74 after its opcode; types 1 and 7 (notices) carry nothing more
function readFriendSystemData(msg)
    local kind = msg:getU8()
    local reader = readers[kind]
    return kind, reader and reader(msg) or {}
end

-- writes one 0x81 after its opcode (15.40, client.exe 140685d20)
function writeFriendAction(msg, action, first, second, third, fourth)
    msg:addU8(action)
    if action == FriendAction.SendInvite or action == FriendAction.DeclineInvite
        or action == FriendAction.CancelInvite or action == FriendAction.AddToBlacklist
        or action == FriendAction.RemoveFromBlacklist or action == FriendAction.RemoveFriend then
        msg:addU32(first)
    elseif action == FriendAction.AcceptInvite or action == FriendAction.ChangeFriendGroup then
        msg:addU32(first)
        msg:addU8(second)
    elseif action == FriendAction.SearchAccount then
        msg:addString(first)
    elseif action == FriendAction.ChangeBadgeVisibility then
        msg:addU32(first)
        msg:addU8(second and 1 or 0)
    elseif action == FriendAction.SetCharacterTitle then
        msg:addU8(first)
    elseif action == FriendAction.ChangeSetting then
        msg:addU8(first)
        msg:addU8(second and 1 or 0)
        msg:addU8(third and 1 or 0)
        msg:addU8(fourth and 1 or 0)
    end
end

function sendFriendAction(action, first, second, third, fourth)
    send(OpcodeFriendAction, function(msg)
        writeFriendAction(msg, action, first, second, third, fourth)
    end)
end

local function parseFriendSystemData(protocol, msg)
    local kind, data = readFriendSystemData(msg)
    onFriendSystemData(kind, data)
end

local friendRegistered = false

function registerFriendProtocol()
    if friendRegistered then
        return
    end
    ProtocolGame.registerOpcode(OpcodeFriendData, parseFriendSystemData)
    friendRegistered = true
end

function unregisterFriendProtocol()
    if not friendRegistered then
        return
    end
    ProtocolGame.unregisterOpcode(OpcodeFriendData)
    friendRegistered = false
end

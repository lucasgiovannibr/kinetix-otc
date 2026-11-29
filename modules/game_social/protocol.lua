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
    local list = { exceeded = msg:getU8() == 1, teams = {} }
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

local function readMemberTail(msg, member)
    member.level = msg:getU16()
    member.vocation = msg:getU8()
    member.status = msg:getU8()
    return member
end

-- Canary writes the member count over the first byte of the first member
-- (sendLeaderTeamFinder has no skipBytes). Both layouts are read here; in the
-- broken one the first member's id is lost and one byte is left over.
local function readMembers(msg, members)
    local count = msg:getU8()
    if count == 0 then
        return
    end

    local head = {}
    for i = 1, 5 do
        head[i] = msg:getU8()
    end
    -- byte 6 is the high byte of the name length (0) in the correct layout,
    -- byte 5 is that byte in the broken one
    local broken = head[5] == 0
    local first = {}
    local length
    if broken then
        length = head[4]
    else
        first.id = head[1] + head[2] * 256 + head[3] * 65536 + head[4] * 16777216
        length = head[5] + msg:getU8() * 256
    end
    local chars = {}
    for i = 1, length do
        chars[i] = string.char(msg:getU8())
    end
    first.name = table.concat(chars)
    table.insert(members, readMemberTail(msg, first))

    for _ = 2, count do
        local member = { id = msg:getU32() }
        member.name = msg:getString()
        table.insert(members, readMemberTail(msg, member))
    end

    if broken then
        msg:getU8()
    end
end

local function parseOwnTeam(protocol, msg)
    if msg:getU8() == 1 then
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
    msg:getU16() -- members listed, leader included

    local leader = { id = msg:getU32(), leader = true }
    leader.name = msg:getString()
    readMemberTail(msg, leader)
    team.members = { leader }
    readMembers(msg, team.members)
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

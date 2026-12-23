-- static data of the Social window: vocations, activities and account badges

ActivityType = { Boss = 1, Hunt = 2, Quest = 3, Other = 4 }
ActivityNames = { 'Boss', 'Hunt', 'Quest', 'Other' }

-- status of a character in a team (values used by the server)
MemberStatus = { None = 0, Pending = 1, Invited = 2, Accepted = 3, Rejected = 4 }

-- in the order of the window (two columns); id is the client vocation without promotion.
-- ASSUMED(15.40): the team's vocation mask uses 2^id (u8 +0x28 of 0x2C; TeamAssemblePage.qml only has one
-- bool per vocation and the C++ packing was not found in the decompiled client; the server stores and echoes it).
Vocations = {
    { id = 4, name = 'Druid' },
    { id = 1, name = 'Knight' },
    { id = 2, name = 'Paladin' },
    { id = 3, name = 'Sorcerer' },
    { id = 5, name = 'Monk' },
}

function baseVocation(clientId)
    clientId = tonumber(clientId) or 0
    if clientId > 10 then
        return clientId - 10
    end
    return clientId
end

function vocationById(clientId)
    local id = baseVocation(clientId)
    for _, vocation in ipairs(Vocations) do
        if vocation.id == id then
            return vocation
        end
    end
end

function vocationName(clientId)
    local vocation = vocationById(clientId)
    return vocation and vocation.name or 'None'
end

function hasVocation(mask, id)
    return math.floor(mask / 2 ^ id) % 2 == 1
end

-- game texts are Latin-1; the asset files are UTF-8
local function toLatin1(text)
    return (text:gsub('([\194-\244])([\128-\191]+)', function(lead, tail)
        local byte = lead:byte()
        if (byte == 194 or byte == 195) and #tail == 1 then
            return string.char((byte - 192) * 64 + tail:byte() - 128)
        end
        if lead == '\226' and tail:byte(1) == 128 then
            return "'"
        end
        return '?'
    end))
end

-- minimal protobuf reader: calls fn(field, value) for numbers and strings
local function readFields(buffer, fn)
    local pos, size = 1, #buffer
    local function varint()
        local result, factor = 0, 1
        while pos <= size do
            local byte = buffer:byte(pos)
            pos = pos + 1
            result = result + (byte % 128) * factor
            if byte < 128 then
                break
            end
            factor = factor * 128
        end
        return result
    end

    while pos <= size do
        local key = varint()
        local field, wire = math.floor(key / 8), key % 8
        if wire == 0 then
            fn(field, varint())
        elseif wire == 2 then
            local length = varint()
            fn(field, buffer:sub(pos, pos + length - 1))
            pos = pos + length
        elseif wire == 5 then
            pos = pos + 4
        elseif wire == 1 then
            pos = pos + 8
        else
            return
        end
    end
end

local function readEntry(buffer)
    local id, name
    readFields(buffer, function(field, value)
        if field == 1 and type(value) == 'number' then
            id = value
        elseif field == 2 and type(value) == 'string' then
            name = value
        end
    end)
    return id, name
end

-- map areas: 1 = region, 2 = hunting area inside a region
local function areaType(buffer)
    local kind
    readFields(buffer, function(field, value)
        if field == 3 and type(value) == 'number' then
            kind = value
        end
    end)
    return kind
end

local function readAssetFile(version, prefix)
    local folder = string.format('/data/things/%d', version)
    for _, file in ipairs(g_resources.listDirectoryFiles(folder)) do
        if file:starts(prefix) and file:ends('.dat') then
            return g_resources.readFileContents(folder .. '/' .. file)
        end
    end
end

-- single-version client: the lists are read once
local activities

-- bosses and quests come from staticdata, hunting areas from the map data
local function loadActivities()
    -- the version only names the asset folder (data/things/<version>)
    local version = g_game.getClientVersion()
    local lists = { [ActivityType.Boss] = {}, [ActivityType.Hunt] = {}, [ActivityType.Quest] = {}, [ActivityType.Other] = {} }
    local seen = {}

    local function add(kind, id, name)
        if not id or not name or name == '' then
            return
        end
        name = toLatin1(name)
        local key = kind .. ':' .. name:lower()
        if not seen[key] then
            seen[key] = true
            table.insert(lists[kind], { type = kind, id = id, name = name })
        end
    end

    local ok, err = pcall(function()
        local staticData = readAssetFile(version, 'staticdata-')
        if staticData then
            readFields(staticData, function(field, value)
                -- 15.40 staticdata: 5 bosses, 6 quests (4 is the houses)
                if field == 5 then
                    add(ActivityType.Boss, readEntry(value))
                elseif field == 6 then
                    add(ActivityType.Quest, readEntry(value))
                end
            end)
        end

        local mapData = readAssetFile(version, 'map-')
        if mapData then
            readFields(mapData, function(field, value)
                if field == 1 and areaType(value) == 2 then
                    add(ActivityType.Hunt, readEntry(value))
                end
            end)
        end
    end)
    if not ok then
        g_logger.warning('[game_social] could not read the activity lists: ' .. tostring(err))
    end

    local all, byKey = {}, {}
    for kind = 1, #ActivityNames do
        table.sort(lists[kind], function(a, b)
            return a.name:lower() < b.name:lower()
        end)
        table.insert(lists[kind], 1, { type = kind, id = 0, name = tr('-- unspecified --') })
        for _, entry in ipairs(lists[kind]) do
            table.insert(all, entry)
            byKey[kind .. ':' .. entry.id] = entry
        end
    end
    return { all = all, byKey = byKey }
end

function getActivities()
    if not activities then
        activities = loadActivities()
    end
    return activities
end

function activityName(kind, id)
    local entry = getActivities().byKey[kind .. ':' .. id]
    local prefix = tr(ActivityNames[kind] or 'Other')
    return prefix, entry and entry.name or ('#' .. id)
end

local function badge(id, name, description)
    return { id = id, name = name, description = description }
end

local function ageBadge(id, name, years)
    return badge(id, name, years == 1 and tr('The account is older than 1 year.') or
        tr('The account is older than %d years.', years))
end

local function graded(first, name, text, amounts)
    local list = {}
    for grade, amount in ipairs(amounts) do
        table.insert(list, badge(first + grade - 1, tr('%s (Grade %d)', name, grade), tr(text, amount)))
    end
    return list
end

-- built while the screen loads, so already in the language of the client; the names of the badges stay in English
-- ids are the server's and the position in friend-badge-icons.png
AccountBadges = {
    ageBadge(5, 'Exalted Hero', 20),
    ageBadge(4, 'Ancient Hero', 15),
    ageBadge(3, 'Senior Hero', 10),
    ageBadge(2, 'Veteran Hero', 5),
    ageBadge(1, 'Fledgeling Hero', 1),
}
table.insertall(AccountBadges, graded(6, 'Tibia Loyalist', 'The account has over %d loyalty points.', { 100, 1000, 5000 }))
table.insertall(AccountBadges, graded(9, 'Global Player', 'All character levels add up to %d or more.', { 500, 1000, 2000 }))
table.insertall(AccountBadges, graded(12, 'Master Class', 'All vocations have reached level %d.', { 100, 250, 500 }))
table.insertall(AccountBadges, {
    badge(15, 'Freshman of the Tournament', tr('Participated in 1 Tournament.')),
    badge(16, 'Regular of the Tournament', tr('Participated in 5 Tournaments.')),
    badge(17, 'Hero of the Tournament', tr('Participated in 10 Tournaments.')),
    badge(18, 'Tournament Competitor', tr('Earned at least 1000 Tournament points.')),
    badge(19, 'Tournament Challenger', tr('Earned at least 2500 Tournament points.')),
    badge(20, 'Tournament Master', tr('Earned at least 5000 Tournament points.')),
    badge(21, 'Tournament Champion', tr('Earned at least 10000 Tournament points.')),
})
trTable(AccountBadges)

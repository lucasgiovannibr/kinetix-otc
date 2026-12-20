-- Names and positions shown on the Cyclopedia map, read from the client assets:
-- map-*.dat (areas, subareas, NPCs) and staticdata-*.dat (houses). Both are protobuf files and
-- only the few fields used here are decoded.
CyclopediaMapData = {}

local cache = {}

local function readVarint(data, i)
    local value, scale = 0, 1
    while true do
        local byte = data:byte(i)
        i = i + 1
        value = value + (byte % 128) * scale
        if byte < 128 then
            return value, i
        end
        scale = scale * 128
    end
end

-- calls fn(field, value) for every field of a message between positions i and last
local function eachField(data, i, last, fn)
    while i <= last do
        local key
        key, i = readVarint(data, i)
        local field, wire = math.floor(key / 8), key % 8
        if wire == 0 then
            local value
            value, i = readVarint(data, i)
            fn(field, value)
        elseif wire == 2 then
            local size
            size, i = readVarint(data, i)
            fn(field, nil, i, i + size - 1)
            i = i + size
        elseif wire == 5 then
            i = i + 4
        elseif wire == 1 then
            i = i + 8
        else
            error("unexpected protobuf wire type " .. wire)
        end
    end
end

local function readPosition(data, first, last)
    local pos = { x = 0, y = 0, z = 0 }
    eachField(data, first, last, function(field, value)
        pos[field == 1 and "x" or field == 2 and "y" or "z"] = value
    end)
    return pos
end

local function readAsset(version, prefix)
    local dir = string.format("/data/things/%d/", version)
    for _, name in ipairs(g_resources.listDirectoryFiles(dir)) do
        if name:sub(1, #prefix) == prefix and name:sub(-4) == ".dat" then
            return g_resources.readFileContents(dir .. name)
        end
    end
end

local function parseMap(data, result)
    eachField(data, 1, #data, function(field, _, first, last)
        if field == 1 then
            local area = { children = {} }
            eachField(data, first, last, function(key, value, a, b)
                if key == 1 then
                    area.id = value
                elseif key == 2 then
                    area.name = data:sub(a, b)
                elseif key == 3 then
                    area.type = value
                elseif key == 4 then
                    table.insert(area.children, value)
                elseif key == 5 then
                    area.pos = readPosition(data, a, b)
                end
            end)
            if area.id and area.name then
                result.areas[area.id] = area
            end
        elseif field == 2 then
            local npc = {}
            eachField(data, first, last, function(key, value, a, b)
                if key == 1 then
                    npc.name = data:sub(a, b)
                elseif key == 2 then
                    npc.pos = readPosition(data, a, b)
                elseif key == 3 then
                    npc.area = value
                end
            end)
            if npc.pos then
                table.insert(result.npcs, npc)
            end
        elseif field == 3 then
            local image = {}
            eachField(data, first, last, function(key, value, a, b)
                if key == 1 then
                    image.kind = value
                elseif key == 2 then
                    image.pos = readPosition(data, a, b)
                elseif key == 3 then
                    image.file = data:sub(a, b)
                elseif key == 4 then
                    image.width = value
                elseif key == 5 then
                    image.height = value
                elseif key == 6 then
                    image.area = value
                end
            end)
            if image.kind == 0 and image.pos then
                table.insert(result.images, image)
            end
        end
    end)
end

local function parseHouses(data, result)
    eachField(data, 1, #data, function(field, _, first, last)
        if field ~= 4 then -- houses are field 4 of the 15.40 staticdata (see housedata.lua)
            return
        end
        local house = {}
        eachField(data, first, last, function(key, value, a, b)
            if key == 1 then
                house.id = value
            elseif key == 2 then
                house.name = data:sub(a, b)
            elseif key == 6 then
                house.pos = readPosition(data, a, b)
            end
        end)
        if house.pos then
            table.insert(result.houses, house)
        end
    end)
end

-- shared with the Houses tab
CyclopediaProto = { eachField = eachField, readPosition = readPosition, readAsset = readAsset }

function CyclopediaMapData.get(version)
    if cache[version] then
        return cache[version]
    end

    local result = { areas = {}, npcs = {}, houses = {}, images = {} }
    for prefix, parser in pairs({ ["map-"] = parseMap, ["staticdata-"] = parseHouses }) do
        local data = readAsset(version, prefix)
        if data then
            local ok, err = pcall(parser, data, result)
            if not ok then
                g_logger.error(string.format("Cyclopedia map: could not read %s data: %s", prefix, err))
            end
        end
    end
    -- most subareas have no label position: their label goes in the middle of their picture
    for _, image in ipairs(result.images) do
        local area = result.areas[image.area]
        if area and not area.pos then
            area.pos = {
                x = image.pos.x + math.floor(image.width / 2),
                y = image.pos.y + math.floor(image.height / 2),
                z = image.pos.z
            }
        end
        if area then
            area.image = image
        end
    end
    for _, area in pairs(result.areas) do
        if area.type == 1 then
            for _, child in ipairs(area.children) do
                if result.areas[child] then
                    result.areas[child].parent = area
                end
            end
        end
    end
    -- areas without a label position are not explorable; the reference still names Dawnport
    for _, area in pairs(result.areas) do
        if area.type == 1 and not area.pos and area.name == "Dawnport" then
            local x, y, count = 0, 0, 0
            for _, child in ipairs(area.children) do
                local pos = result.areas[child] and result.areas[child].pos
                if pos then
                    x, y, count = x + pos.x, y + pos.y, count + 1
                end
            end
            if count > 0 then
                area.pos = { x = math.floor(x / count), y = math.floor(y / count), z = 7 }
                area.locked = true
            end
        end
    end
    result.version = version
    cache[version] = result
    return result
end

-- subarea whose shape contains the position (the smallest picture wins when they overlap)
function CyclopediaMapData.subareaAt(data, pos)
    local best, bestSize
    for _, image in ipairs(data.images) do
        local area = data.areas[image.area]
        local size = image.width * image.height
        if area and (not bestSize or size < bestSize) and CyclopediaSubareaMask.contains(data.version, image, pos) then
            best, bestSize = area, size
        end
    end
    return best
end

-- Subarea and area of a position. Where no shape covers it (other floors), the closest label
-- among the pictures around it is used.
function CyclopediaMapData.locate(data, pos)
    local best = CyclopediaMapData.subareaAt(data, pos)
    if not best then
        local bestDistance
        for _, image in ipairs(data.images) do
            local area = data.areas[image.area]
            if area and area.pos and image.pos.z == pos.z and pos.x >= image.pos.x and
                pos.x < image.pos.x + image.width and pos.y >= image.pos.y and pos.y < image.pos.y + image.height then
                local dx, dy = area.pos.x - pos.x, area.pos.y - pos.y
                local distance = dx * dx + dy * dy
                if not bestDistance or distance < bestDistance then
                    best, bestDistance = area, distance
                end
            end
        end
    end
    if not best then
        return nil, nil
    end
    return best, best.parent
end

-- Fixed house data from the client assets: staticdata-*.dat (name, rent, size, town...) and
-- staticmapdata-*.dat (floor plan with the items of every tile, used by the preview).
CyclopediaHouseData = {}

local cache = {}

-- staticdata of 15.40: 1 monsters, 2 creature classes (new), 3 achievements, 4 houses, 5 bosses, 6 quests
local function parseHouses(data)
    local houses = {}
    CyclopediaProto.eachField(data, 1, #data, function(field, _, first, last)
        if field ~= 4 then
            return
        end
        local house = { name = "", description = "", rent = 0, beds = 0, sqm = 0, town = "" }
        CyclopediaProto.eachField(data, first, last, function(key, value, a, b)
            if key == 1 then
                house.id = value
            elseif key == 2 then
                house.name = data:sub(a, b)
            elseif key == 3 then
                house.description = data:sub(a, b)
            elseif key == 4 then
                house.rent = value
            elseif key == 5 then
                house.beds = value
            elseif key == 6 then
                house.pos = CyclopediaProto.readPosition(data, a, b)
            elseif key == 7 then
                house.sqm = value
            elseif key == 8 then
                house.guildhall = value ~= 0
            elseif key == 9 then
                house.town = data:sub(a, b)
            elseif key == 10 then
                house.shop = value ~= 0
            end
        end)
        if house.id then
            houses[house.id] = house
        end
    end)
    return houses
end

-- byte ranges of the floor plan of each house; the plans are only decoded when shown
local function indexPlans(data)
    local plans = {}
    CyclopediaProto.eachField(data, 1, #data, function(field, _, first, last)
        if field ~= 1 then
            return
        end
        local id, range
        CyclopediaProto.eachField(data, first, last, function(key, value, a, b)
            if key == 1 then
                id = value
            elseif key == 2 then
                range = { a, b }
            end
        end)
        if id and range then
            plans[id] = range
        end
    end)
    return plans
end

function CyclopediaHouseData.get(version)
    if cache[version] then
        return cache[version]
    end
    local result = { houses = {}, towns = {}, plans = {} }
    local ok, err = pcall(function()
        local data = CyclopediaProto.readAsset(version, "staticdata-")
        if data then
            result.houses = parseHouses(data)
        end
        result.mapData = CyclopediaProto.readAsset(version, "staticmapdata-")
        if result.mapData then
            result.plans = indexPlans(result.mapData)
        end
    end)
    if not ok then
        g_logger.error("Cyclopedia houses: could not read the house data: " .. err)
    end

    local seen = {}
    for _, house in pairs(result.houses) do
        if house.town ~= "" and not seen[house.town] then
            seen[house.town] = true
            table.insert(result.towns, house.town)
        end
    end
    table.sort(result.towns)
    cache[version] = result
    return result
end

-- floor plan: origin (top floor), size and the tiles that have items. Tiles are stored floor by
-- floor, column by column; each one says how many empty tiles follow it.
function CyclopediaHouseData.plan(data, houseId)
    local range = data.plans[houseId]
    if not range then
        return nil
    end
    local text = data.mapData
    local plan = { tiles = {} }
    local index = 0

    local function readTile(first, last)
        local items, skip = {}, 0
        CyclopediaProto.eachField(text, first, last, function(key, value, a, b)
            if key == 1 then
                CyclopediaProto.eachField(text, a, b, function(k, v)
                    if k == 1 then
                        table.insert(items, v)
                    end
                end)
            elseif key == 2 then
                skip = value
            end
        end)
        if #items > 0 then
            local size = plan.size
            local plane = size.x * size.y
            table.insert(plan.tiles, {
                x = plan.pos.x + math.floor((index % plane) / size.y),
                y = plan.pos.y + (index % plane) % size.y,
                z = plan.pos.z + math.floor(index / plane),
                items = items
            })
        end
        index = index + 1 + skip
    end

    CyclopediaProto.eachField(text, range[1], range[2], function(key, _, a, b)
        if key == 1 then
            plan.pos = CyclopediaProto.readPosition(text, a, b)
        elseif key == 2 then
            plan.size = CyclopediaProto.readPosition(text, a, b)
        elseif key == 3 then
            CyclopediaProto.eachField(text, a, b, function(_, _, c, d)
                CyclopediaProto.eachField(text, c, d, function(k, _, e, f)
                    if k == 3 then
                        readTile(e, f)
                    end
                end)
            end)
        end
    end)
    return plan
end

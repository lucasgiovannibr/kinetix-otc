-- Official 15.40 map marks file: minimap/minimapmarkers.bin, raw protobuf
--   MinimapMarkerFileContent { repeated Marker markers = 1 }
--   Marker { Position position = 1 { x = 1, y = 2, z = 3 }; type = 2; description = 3; unknown_4 = 4 (always 0) }
-- Every number is a varint, the description is a length-delimited string.
MinimapMarkers = {}

MinimapMarkers.PATH = '/minimap/minimapmarkers.bin'

local function varint(n)
    local bytes = {}
    n = math.floor(n)
    while n >= 0x80 do
        bytes[#bytes + 1] = string.char(n % 0x80 + 0x80)
        n = math.floor(n / 0x80)
    end
    bytes[#bytes + 1] = string.char(n)
    return table.concat(bytes)
end

local function field(number, wire, payload)
    return varint(number * 8 + wire) .. payload
end

local function bytesField(number, data)
    return field(number, 2, varint(#data) .. data)
end

local function readVarint(data, i)
    local value, scale = 0, 1
    while true do
        local byte = data:byte(i)
        if not byte then return nil end
        i = i + 1
        value = value + (byte % 0x80) * scale
        if byte < 0x80 then return value, i end
        scale = scale * 0x80
    end
end

-- calls fn(number, wire, value) for each field; value is a number (varint) or a string (length-delimited)
local function eachField(data, fn)
    local i = 1
    while i <= #data do
        local key
        key, i = readVarint(data, i)
        if not key then return false end
        local number, wire = math.floor(key / 8), key % 8
        local value
        if wire == 0 then
            value, i = readVarint(data, i)
            if not value then return false end
        elseif wire == 2 then
            local length
            length, i = readVarint(data, i)
            if not length or i + length - 1 > #data then return false end
            value = data:sub(i, i + length - 1)
            i = i + length
        elseif wire == 5 then
            value = data:sub(i, i + 3); i = i + 4
        elseif wire == 1 then
            value = data:sub(i, i + 7); i = i + 8
        else
            return false
        end
        fn(number, wire, value)
    end
    return true
end

-- marks: list of { position = {x, y, z}, icon = number, description = string }
function MinimapMarkers.encode(marks)
    local out = {}
    for _, mark in ipairs(marks) do
        local pos = mark.position
        local position = field(1, 0, varint(pos.x)) .. field(2, 0, varint(pos.y)) .. field(3, 0, varint(pos.z))
        local marker = bytesField(1, position) .. field(2, 0, varint(mark.icon or 0)) ..
            bytesField(3, mark.description or '') .. field(4, 0, varint(0))
        out[#out + 1] = bytesField(1, marker)
    end
    return table.concat(out)
end

-- returns the list of marks, or nil when the file is not valid
function MinimapMarkers.decode(data)
    local marks = {}
    local ok = eachField(data, function(number, wire, marker)
        if number ~= 1 or wire ~= 2 then return end
        local mark = { position = { x = 0, y = 0, z = 0 }, icon = 0, description = '' }
        eachField(marker, function(n, w, value)
            if n == 1 and w == 2 then
                eachField(value, function(pn, pw, pv)
                    if pw == 0 then
                        if pn == 1 then mark.position.x = pv
                        elseif pn == 2 then mark.position.y = pv
                        elseif pn == 3 then mark.position.z = pv end
                    end
                end)
            elseif n == 2 and w == 0 then
                mark.icon = value
            elseif n == 3 and w == 2 then
                mark.description = value
            end
        end)
        marks[#marks + 1] = mark
    end)
    if not ok then return nil end
    return marks
end

function MinimapMarkers.write(marks, path)
    path = path or MinimapMarkers.PATH
    g_resources.makeDir('/minimap')
    return g_resources.writeFileContents(path, MinimapMarkers.encode(marks))
end

function MinimapMarkers.read(path)
    path = path or MinimapMarkers.PATH
    if not g_resources.fileExists(path) then return nil end
    return MinimapMarkers.decode(g_resources.readFileContents(path))
end

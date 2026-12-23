-- Export codes of the Wheel of Destiny, as the 15.40 client reads and writes them (client.exe 140e8ad90, 140e8b4d0,
-- 140e8a440 and 140e8ba30).
--   "K1" + base64 of a raw deflate stream of exactly 60 bytes: the points of the 36 slices (u8, in the order of the
--        0x5F packet) and, for each of the 8 vessels, the two basic mods and the supreme mod of its gem (u8, 255 none).
--        The letter is the vocation (K, P, S, D, M); a gem goes by its mods, not by its number in the Gem Atelier.
--   "K0" the same stream, from an older version: the client takes the points only.
--   "EK" (RP, MS, ED, EM) + base64 of the 36 points without compression, 50 characters: the first version.
-- The base64 has "-" and "_" (the code also goes in the address of the planner) and no padding.
WheelPresetCodes = {}

local SLICES, VESSELS = 36, 8
local PAYLOAD_SIZE = SLICES + VESSELS * 3
local NO_MOD = 255
local MAX_BASIC_MOD, MAX_SUPREME_MOD = 0x30, 0x71
local LETTERS = { 'K', 'P', 'S', 'D', 'M' }
local OLD_PREFIXES = { EK = 1, RP = 2, MS = 3, ED = 4, EM = 5 }

-- ---------------------------------------------------------------- deflate (RFC 1951)

local LENGTH_BASE = { 3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131,
    163, 195, 227, 258 }
local LENGTH_EXTRA = { 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0 }
local DISTANCE_BASE = { 1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537,
    2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577 }
local DISTANCE_EXTRA = { 0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13,
    13 }
local CODE_LENGTH_ORDER = { 16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15 }

-- canonical Huffman table: number of codes of each length and the symbols in code order
local function huffman(lengths, first, last)
    local count, symbols = {}, {}
    for length = 0, 15 do count[length] = 0 end
    for i = first, last do
        count[lengths[i] or 0] = count[lengths[i] or 0] + 1
    end
    for length = 1, 15 do
        for i = first, last do
            if lengths[i] == length then
                symbols[#symbols + 1] = i - first
            end
        end
    end
    return { count = count, symbols = symbols }
end

local function fixedTables()
    local lengths = {}
    for i = 0, 287 do
        lengths[i] = i < 144 and 8 or i < 256 and 9 or i < 280 and 7 or 8
    end
    local distances = {}
    for i = 0, 29 do distances[i] = 5 end
    return huffman(lengths, 0, 287), huffman(distances, 0, 29)
end

-- raw inflate limited to maxSize bytes; a bad stream raises an error (inflate below catches it)
local function inflateBytes(data, maxSize)
    local position, bit = 1, 0
    local function bits(count)
        local value = 0
        for i = 0, count - 1 do
            local byte = assert(data:byte(position), 'end of the stream')
            value = value + math.floor(byte / 2 ^ bit) % 2 * 2 ^ i
            bit = bit + 1
            if bit == 8 then
                position, bit = position + 1, 0
            end
        end
        return value
    end
    local function symbol(tree)
        local code, first, index = 0, 0, 0
        for length = 1, 15 do
            code = code + bits(1)
            local count = tree.count[length]
            if code - count < first then
                return assert(tree.symbols[index + code - first + 1], 'bad code')
            end
            index = index + count
            first = (first + count) * 2
            code = code * 2
        end
        error('bad code')
    end

    local out = {}
    local function put(byte)
        assert(#out < maxSize, 'too long')
        out[#out + 1] = byte
    end

    local final
    repeat
        final = bits(1) == 1
        local kind = bits(2)
        if kind == 0 then
            if bit > 0 then
                position, bit = position + 1, 0
            end
            local size, check = bits(16), bits(16)
            assert(size + check == 65535, 'bad block')
            for _ = 1, size do put(bits(8)) end
        elseif kind == 3 then
            error('bad block')
        else
            local literals, distances
            if kind == 1 then
                literals, distances = fixedTables()
            else
                local literalCount, distanceCount, codeCount = bits(5) + 257, bits(5) + 1, bits(4) + 4
                local lengths = {}
                for i = 1, codeCount do lengths[CODE_LENGTH_ORDER[i]] = bits(3) end
                local tree = huffman(lengths, 0, 18)
                lengths = {}
                local index = 0
                while index < literalCount + distanceCount do
                    local value = symbol(tree)
                    if value < 16 then
                        lengths[index] = value
                        index = index + 1
                    else
                        local previous = value == 16 and assert(lengths[index - 1], 'bad lengths') or 0
                        local times = value == 16 and 3 + bits(2) or value == 17 and 3 + bits(3) or 11 + bits(7)
                        for _ = 1, times do
                            lengths[index] = previous
                            index = index + 1
                        end
                    end
                end
                literals = huffman(lengths, 0, literalCount - 1)
                distances = huffman(lengths, literalCount, literalCount + distanceCount - 1)
            end
            while true do
                local value = symbol(literals)
                if value < 256 then
                    put(value)
                elseif value == 256 then
                    break
                else
                    local length = assert(LENGTH_BASE[value - 256], 'bad length') + bits(LENGTH_EXTRA[value - 256])
                    local code = symbol(distances) + 1
                    local distance = assert(DISTANCE_BASE[code], 'bad distance') + bits(DISTANCE_EXTRA[code])
                    assert(distance <= #out, 'bad distance')
                    for _ = 1, length do put(out[#out - distance + 1]) end
                end
            end
        end
    until final
    return out
end

-- the bytes of the stream, or nil
local function inflate(data, maxSize)
    local ok, result = pcall(inflateBytes, data, maxSize)
    return ok and result or nil
end

-- one block with the fixed codes and the longest earlier match, enough for 60 bytes
local function deflate(bytes)
    local out, current, filled = {}, 0, 0
    local function bits(value, count)
        for i = 0, count - 1 do
            current = current + math.floor(value / 2 ^ i) % 2 * 2 ^ filled
            filled = filled + 1
            if filled == 8 then
                out[#out + 1] = string.char(current)
                current, filled = 0, 0
            end
        end
    end
    -- Huffman codes go from the highest bit
    local function code(value, count)
        for i = count - 1, 0, -1 do
            bits(math.floor(value / 2 ^ i) % 2, 1)
        end
    end
    local function literal(value)
        if value < 144 then code(0x30 + value, 8)
        elseif value < 256 then code(0x190 + value - 144, 9)
        elseif value < 280 then code(value - 256, 7)
        else code(0xC0 + value - 280, 8) end
    end
    local function slot(bases, value)
        local index = 1
        while bases[index + 1] and bases[index + 1] <= value do index = index + 1 end
        return index
    end

    bits(1, 1)
    bits(1, 2)
    local index = 1
    while index <= #bytes do
        local bestLength, bestDistance = 0, 0
        for distance = 1, index - 1 do
            local length = 0
            while bytes[index + length] and bytes[index + length] == bytes[index + length - distance] do
                length = length + 1
            end
            if length > bestLength then
                bestLength, bestDistance = length, distance
            end
        end
        if bestLength >= 3 then
            local length = slot(LENGTH_BASE, bestLength)
            literal(256 + length)
            bits(bestLength - LENGTH_BASE[length], LENGTH_EXTRA[length])
            local distance = slot(DISTANCE_BASE, bestDistance)
            code(distance - 1, 5)
            bits(bestDistance - DISTANCE_BASE[distance], DISTANCE_EXTRA[distance])
            index = index + bestLength
        else
            literal(bytes[index])
            index = index + 1
        end
    end
    literal(256)
    if filled > 0 then
        out[#out + 1] = string.char(current)
    end
    return table.concat(out)
end

-- ---------------------------------------------------------------- base64

local function decode64(text)
    text = text:gsub('-', '+'):gsub('_', '/'):gsub('[%.=]+$', '')
    if text == '' or text:find('[^%w%+/]') or #text % 4 == 1 then
        return nil
    end
    return base64.decode(text .. string.rep('=', -#text % 4))
end

local function encode64(data)
    return (base64.encode(data):gsub('%+', '-'):gsub('/', '_'):gsub('=+$', ''))
end

-- ---------------------------------------------------------------- codes

local function readPoints(bytes)
    local points = {}
    for i = 1, SLICES do points[i] = bytes[i] end
    return points
end

-- mods of a vessel as FUN_140e8a440 takes them: nil when the vessel is empty or the numbers are not of a gem
local function readMods(bytes, vessel)
    local offset = SLICES + (vessel - 1) * 3
    local first, second, supreme = bytes[offset + 1], bytes[offset + 2], bytes[offset + 3]
    if first > MAX_BASIC_MOD or (second ~= NO_MOD and second > MAX_BASIC_MOD) or
        (supreme ~= NO_MOD and (supreme > MAX_SUPREME_MOD or second == NO_MOD)) then
        return nil
    end
    return { first, second ~= NO_MOD and second or nil, supreme ~= NO_MOD and supreme or nil }
end

-- Codes written by this client before the official format: "K0" + base64 of u16 total points, the 36 points in the
-- order below and the numbers of the gems. They are still in the presets of the players.
local LOCAL_ORDER = { 15, 14, 9, 13, 8, 3, 7, 2, 1, 16, 17, 10, 18, 11, 4, 12, 5, 6, 22, 23, 28, 24, 29, 34, 30, 35, 36,
    21, 20, 27, 19, 26, 33, 32, 25, 31 }

local function readLocalCode(data)
    if #data ~= 2 + SLICES + VESSELS then
        return nil
    end
    local points, gems = {}, {}
    for i, slice in ipairs(LOCAL_ORDER) do
        points[slice] = data:byte(2 + i)
    end
    for i = 1, VESSELS do
        local gem = data:byte(2 + SLICES + i)
        gems[i] = gem == NO_MOD and -1 or gem
    end
    return { points = points, gems = gems }
end

-- code: an export code or the address of the planner with one. Returns nil when it is not a wheel, else
--   vocation (1 to 5), points[36], old (made by an older version), mods[vessel] = { basic, basic, supreme } and, only for
--   the codes of this client from before the official format, gems[vessel] = number in the Gem Atelier.
function WheelPresetCodes.decode(code)
    code = tostring(code or ''):match('^%s*(.-)%s*$')
    code = code:match('[%?&]code=([^&#]*)') or code
    code = code:gsub('%%(%x%x)', function(hex) return string.char(tonumber(hex, 16)) end)

    local vocation = OLD_PREFIXES[code:sub(1, 2)]
    if vocation then
        local data = #code == 50 and decode64(code:sub(3))
        if not data then
            return nil
        end
        return { vocation = vocation, points = readPoints({ data:byte(1, SLICES) }), mods = {}, old = true }
    end

    vocation = table.find(LETTERS, code:sub(1, 1))
    local version = code:sub(2, 2)
    local data = vocation and (version == '0' or version == '1') and decode64(code:sub(3))
    if not data then
        return nil
    end
    local bytes = inflate(data, PAYLOAD_SIZE)
    if not bytes or #bytes ~= PAYLOAD_SIZE then
        local result = version == '0' and readLocalCode(data)
        if not result then
            return nil
        end
        result.vocation, result.mods = vocation, {}
        return result
    end
    local result = { vocation = vocation, points = readPoints(bytes), mods = {}, old = version == '0' }
    if version == '1' then
        for vessel = 1, VESSELS do
            result.mods[vessel] = readMods(bytes, vessel)
        end
    end
    return result
end

function WheelPresetCodes.encode(vocation, points, mods)
    local letter = LETTERS[vocation]
    if not letter then
        return ''
    end
    local bytes = {}
    for i = 1, SLICES do bytes[i] = points and points[i] or 0 end
    for vessel = 1, VESSELS do
        local gem = mods and mods[vessel] or {}
        for i = 1, 3 do bytes[#bytes + 1] = gem[i] or NO_MOD end
    end
    return letter .. '1' .. encode64(deflate(bytes))
end

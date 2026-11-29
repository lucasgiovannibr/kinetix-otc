-- Shapes of the Cyclopedia subareas. Each subarea-*.bmp.lzma asset is a picture with one pixel
-- per tile: opaque inside the subarea, transparent outside. The engine does not expose these files,
-- so they are unpacked here (LZMA1) and turned into a PNG to be drawn over the minimap.
CyclopediaSubareaMask = {}

local floor, byte, char = math.floor, string.byte, string.char
local cache = {}

local function newProbs(count)
    local probs = {}
    for i = 0, count - 1 do
        probs[i] = 1024
    end
    return probs
end

-- decodes a "LZMA alone" stream that starts at `start` and ends with the end marker
local function lzmaDecode(data, start)
    local properties = byte(data, start)
    local lc = properties % 9
    local rest = floor(properties / 9)
    local lp, pb = rest % 5, floor(rest / 5)
    local input = start + 13 -- properties, dictionary size (4) and uncompressed size (8)

    local range, code = 4294967295, 0
    for _ = 1, 5 do
        code = (code * 256 + (byte(data, input) or 0)) % 4294967296
        input = input + 1
    end

    local function normalize()
        if range < 16777216 then
            range = range * 256
            code = code * 256 + (byte(data, input) or 0)
            input = input + 1
        end
    end

    local function decodeBit(probs, index)
        local p = probs[index]
        local bound = floor(range / 2048) * p
        local result
        if code < bound then
            range = bound
            probs[index] = p + floor((2048 - p) / 32)
            result = 0
        else
            range = range - bound
            code = code - bound
            probs[index] = p - floor(p / 32)
            result = 1
        end
        normalize()
        return result
    end

    local function directBits(count)
        local result = 0
        for _ = 1, count do
            range = floor(range / 2)
            local b = 0
            if code >= range then
                code = code - range
                b = 1
            end
            normalize()
            result = result * 2 + b
        end
        return result
    end

    local function bitTree(probs, count)
        local m = 1
        for _ = 1, count do
            m = m * 2 + decodeBit(probs, m)
        end
        return m - 2 ^ count
    end

    local function reverseBitTree(probs, offset, count)
        local m, symbol, weight = 1, 0, 1
        for _ = 1, count do
            local b = decodeBit(probs, offset + m)
            m = m * 2 + b
            symbol = symbol + b * weight
            weight = weight * 2
        end
        return symbol
    end

    local function lengthDecoder()
        local choice = newProbs(2)
        local low, mid = {}, {}
        for i = 0, 15 do
            low[i], mid[i] = newProbs(8), newProbs(8)
        end
        local high = newProbs(256)
        return function(posState)
            if decodeBit(choice, 0) == 0 then
                return bitTree(low[posState], 3)
            end
            if decodeBit(choice, 1) == 0 then
                return 8 + bitTree(mid[posState], 3)
            end
            return 16 + bitTree(high, 8)
        end
    end

    local isMatch, isRep0Long = newProbs(192), newProbs(192)
    local isRep, isRepG0, isRepG1, isRepG2 = newProbs(12), newProbs(12), newProbs(12), newProbs(12)
    local posSlots = {}
    for i = 0, 3 do
        posSlots[i] = newProbs(64)
    end
    local posDecoders, align = newProbs(115), newProbs(16)
    local matchLength, repLength = lengthDecoder(), lengthDecoder()
    local literals = {}

    local out, size = {}, 0
    local state, rep0, rep1, rep2, rep3 = 0, 0, 0, 0, 0
    local posMask, litMask = 2 ^ pb, 2 ^ lp

    while size < 4 * 1024 * 1024 do
        local posState = size % posMask
        if decodeBit(isMatch, state * 16 + posState) == 0 then
            local previous = size > 0 and out[size] or 0
            local litState = (size % litMask) * 2 ^ lc + floor(previous / 2 ^ (8 - lc))
            local probs = literals[litState]
            if not probs then
                probs = newProbs(768)
                literals[litState] = probs
            end
            local symbol = 1
            if state >= 7 then
                local matchByte = out[size - rep0]
                while symbol < 256 do
                    local matchBit = floor(matchByte / 128) % 2
                    matchByte = (matchByte * 2) % 256
                    local b = decodeBit(probs, (1 + matchBit) * 256 + symbol)
                    symbol = symbol * 2 + b
                    if matchBit ~= b then
                        break
                    end
                end
            end
            while symbol < 256 do
                symbol = symbol * 2 + decodeBit(probs, symbol)
            end
            size = size + 1
            out[size] = symbol - 256
            state = state < 4 and 0 or (state < 10 and state - 3 or state - 6)
        else
            local length
            if decodeBit(isRep, state) == 1 then
                if decodeBit(isRepG0, state) == 0 then
                    if decodeBit(isRep0Long, state * 16 + posState) == 0 then
                        state = state < 7 and 9 or 11
                        size = size + 1
                        out[size] = out[size - rep0 - 1]
                        length = 0
                    end
                else
                    local distance
                    if decodeBit(isRepG1, state) == 0 then
                        distance = rep1
                    else
                        if decodeBit(isRepG2, state) == 0 then
                            distance = rep2
                        else
                            distance = rep3
                            rep3 = rep2
                        end
                        rep2 = rep1
                    end
                    rep1 = rep0
                    rep0 = distance
                end
                if not length then
                    length = repLength(posState) + 2
                    state = state < 7 and 8 or 11
                end
            else
                rep3, rep2, rep1 = rep2, rep1, rep0
                local symbol = matchLength(posState)
                state = state < 7 and 7 or 10
                local slot = bitTree(posSlots[math.min(symbol, 3)], 6)
                if slot < 4 then
                    rep0 = slot
                else
                    local count = floor(slot / 2) - 1
                    rep0 = (2 + slot % 2) * 2 ^ count
                    if slot < 14 then
                        rep0 = rep0 + reverseBitTree(posDecoders, rep0 - slot, count)
                    else
                        rep0 = rep0 + directBits(count - 4) * 16
                        rep0 = rep0 + reverseBitTree(align, 0, 4)
                    end
                end
                if rep0 >= 4294967295 then
                    break -- end marker
                end
                length = symbol + 2
            end
            if rep0 >= size then
                error("corrupted LZMA stream")
            end
            for _ = 1, length do
                size = size + 1
                out[size] = out[size - rep0 - 1]
            end
        end
    end

    return out, size
end

local function readLE32(bytes, offset) -- offset is 0-based
    return bytes[offset + 1] + bytes[offset + 2] * 256 + bytes[offset + 3] * 65536 + bytes[offset + 4] * 16777216
end

-- mask of an image entry of map-*.dat: one byte per tile, top row first
function CyclopediaSubareaMask.load(version, image)
    local key = version .. "/" .. image.file
    if cache[key] ~= nil then
        return cache[key] or nil
    end

    local ok, result = pcall(function()
        local data = g_resources.readFileContents(string.format("/data/things/%d/%s", version, image.file))
        -- 32 bytes of CipSoft header, then the LZMA stream
        local bmp = lzmaDecode(data, 33)
        local pixels = readLE32(bmp, 10)
        local width, height = readLE32(bmp, 18), readLE32(bmp, 22)
        assert(width == image.width and height == image.height, "unexpected picture size")

        local rows = {}
        for y = 0, height - 1 do
            local base = pixels + (height - 1 - y) * width * 4 -- BMP rows go bottom up
            local row = {}
            for x = 0, width - 1 do
                row[x + 1] = bmp[base + x * 4 + 4] > 0 and "\1" or "\0"
            end
            rows[y + 1] = table.concat(row)
        end
        return { rows = rows, width = width, height = height }
    end)

    if not ok then
        g_logger.error(string.format("Cyclopedia map: could not read %s: %s", image.file, result))
        cache[key] = false
        return nil
    end
    cache[key] = result
    return result
end

function CyclopediaSubareaMask.contains(version, image, pos)
    local x, y = pos.x - image.pos.x, pos.y - image.pos.y
    if pos.z ~= image.pos.z or x < 0 or y < 0 or x >= image.width or y >= image.height then
        return false
    end
    local mask = CyclopediaSubareaMask.load(version, image)
    return mask ~= nil and byte(mask.rows[y + 1], x + 1) == 1
end

-- PNG writing -------------------------------------------------------------------------------------
local crcTable
local function crc32(text)
    if not crcTable then
        crcTable = {}
        for i = 0, 255 do
            local c = i
            for _ = 1, 8 do
                if bit.band(c, 1) == 1 then
                    c = bit.bxor(0xedb88320, bit.rshift(c, 1))
                else
                    c = bit.rshift(c, 1)
                end
            end
            crcTable[i] = c
        end
    end
    local crc = -1
    for i = 1, #text do
        crc = bit.bxor(bit.rshift(crc, 8), crcTable[bit.band(bit.bxor(crc, byte(text, i)), 255)])
    end
    return bit.bnot(crc)
end

local function be32(value)
    return char(bit.band(bit.rshift(value, 24), 255), bit.band(bit.rshift(value, 16), 255),
        bit.band(bit.rshift(value, 8), 255), bit.band(value, 255))
end

local function chunk(name, data)
    return be32(#data) .. name .. data .. be32(crc32(name .. data))
end

-- zlib stream made of stored (uncompressed) blocks
local function zlibStore(data)
    local parts = { "\120\1" }
    local position = 1
    repeat
        local block = data:sub(position, position + 65534)
        position = position + #block
        local length = #block
        local final = position > #data and "\1" or "\0"
        parts[#parts + 1] = final .. char(length % 256, floor(length / 256), 255 - length % 256,
            255 - floor(length / 256)) .. block
    until position > #data

    local a, b = 1, 0
    for i = 1, #data do
        a = (a + byte(data, i)) % 65521
        b = (b + a) % 65521
    end
    parts[#parts + 1] = char(floor(b / 256), b % 256, floor(a / 256), a % 256)
    return table.concat(parts)
end

-- writes the white-on-transparent picture of a subarea in the write folder and returns its path
function CyclopediaSubareaMask.picture(version, image)
    local path = "/cyclopedia_" .. image.file:gsub("%.bmp%.lzma$", ".png")
    if g_resources.fileExists(path) then
        return path
    end
    local mask = CyclopediaSubareaMask.load(version, image)
    if not mask then
        return nil
    end

    local lines = {}
    for y = 1, mask.height do
        lines[y] = "\0" .. mask.rows[y] -- filter type of the line, then palette indexes
    end
    local header = be32(mask.width) .. be32(mask.height) .. char(8, 3, 0, 0, 0)
    local png = "\137PNG\13\10\26\10" .. chunk("IHDR", header) .. chunk("PLTE", "\0\0\0\255\255\255") ..
                    chunk("tRNS", "\0\255") .. chunk("IDAT", zlibStore(table.concat(lines))) .. chunk("IEND", "")
    g_resources.writeFileContents(path, png)
    return path
end

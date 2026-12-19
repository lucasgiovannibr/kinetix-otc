-- World map of the "Welcome to Tibia" hint (13). TutorialHintDialog.qml (15.40): the map is the client's "fullmap"
-- asset (catalog-content.json type "fullmap", backdrop_map-<hash>.jpg) opened as a local file; a pin overlay_pin
-- (anchor 64,16) marks youAreHereCoordianteWithinImage; drag pans, the wheel zooms by 1.15 per notch between 0.25x
-- and 1x (no zoom in), the pan is clamped to the picture and a picture smaller than the pane is centred.

local MIN_SCALE = 0.25
local MAX_SCALE = 1.0
local ZOOM_STEP = 1.15
local PIN_ANCHOR_X = 64
local PIN_ANCHOR_Y = 16

-- ASSUMED(15.40): the official client computes youAreHereCoordianteWithinImage in C++ (not found in client.exe).
-- The fullmap is a drawn map, not one pixel per square: this linear fit was measured on the 15.40 picture
-- (2784x2592) from the towns Thais, Carlin, Venore and Ab'Dendriel.
TutorialController.MAP_FIT = { originX = 32369, originY = 32241, mapX = 748, mapY = 1500, scaleX = 0.97, scaleY = 0.96 }

local fullMapCache = nil -- { width, height, base64 }
local mapState = nil

local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local B64_CHARS = {}
for i = 1, 64 do
    B64_CHARS[i - 1] = B64:sub(i, i)
end

-- UIWidget:setImageSource(data, true) takes base64; the engine has no encoder bound to Lua
function TutorialController.base64Encode(data)
    local out = {}
    local byte = string.byte
    local floor = math.floor
    local len = #data
    local full = len - len % 3
    local n = 0
    for i = 1, full, 3 do
        local a, b, c = byte(data, i, i + 2)
        local v = a * 65536 + b * 256 + c
        n = n + 1
        out[n] = B64_CHARS[floor(v / 262144)] .. B64_CHARS[floor(v / 4096) % 64] .. B64_CHARS[floor(v / 64) % 64] ..
            B64_CHARS[v % 64]
    end
    local rest = len - full
    if rest == 1 then
        local v = byte(data, len) * 65536
        out[n + 1] = B64_CHARS[floor(v / 262144)] .. B64_CHARS[floor(v / 4096) % 64] .. "=="
    elseif rest == 2 then
        local a, b = byte(data, len - 1, len)
        local v = a * 65536 + b * 256
        out[n + 1] = B64_CHARS[floor(v / 262144)] .. B64_CHARS[floor(v / 4096) % 64] .. B64_CHARS[floor(v / 64) % 64] .. "="
    end
    return table.concat(out)
end

-- width and height of a baseline JPEG (SOF0/SOF2 marker)
function TutorialController.jpegSize(data)
    local pos = 3
    local len = #data
    while pos + 8 < len do
        if data:byte(pos) ~= 0xFF then
            return nil
        end
        local marker = data:byte(pos + 1)
        local size = data:byte(pos + 2) * 256 + data:byte(pos + 3)
        if marker >= 0xC0 and marker <= 0xC3 then
            local h = data:byte(pos + 5) * 256 + data:byte(pos + 6)
            local w = data:byte(pos + 7) * 256 + data:byte(pos + 8)
            return w, h
        end
        pos = pos + 2 + size
    end
    return nil
end

-- the fullmap file installed with the assets (data/things/<version>/backdrop_map-<hash>.jpg)
function TutorialController.findFullMapFile()
    local version = g_game.getClientVersion()
    for _, dir in ipairs({ "/things/" .. version, "/data/things/" .. version }) do
        local ok, files = pcall(g_resources.listDirectoryFiles, dir)
        if ok and files then
            for _, name in ipairs(files) do
                if name:find("^backdrop_map%-") and name:find("%.jpg$") then
                    return dir .. "/" .. name
                end
            end
        end
    end
    return nil
end

local function loadFullMap()
    if fullMapCache then
        return fullMapCache
    end
    local path = TutorialController.findFullMapFile()
    if not path then
        g_logger.warning("[game_tutorial] fullmap (backdrop_map) not found in the assets")
        return nil
    end
    local ok, data = pcall(g_resources.readFileContents, path)
    if not ok or not data or #data == 0 then
        return nil
    end
    local width, height = TutorialController.jpegSize(data)
    if not width then
        return nil
    end
    fullMapCache = { width = width, height = height, base64 = TutorialController.base64Encode(data) }
    return fullMapCache
end

function TutorialController.worldToMapImage(pos)
    local fit = TutorialController.MAP_FIT
    return {
        x = fit.mapX + (pos.x - fit.originX) * fit.scaleX,
        y = fit.mapY + (pos.y - fit.originY) * fit.scaleY
    }
end

local function clampScale(scale)
    return math.max(MIN_SCALE, math.min(MAX_SCALE, scale))
end

-- viewport.scaleAndMoveImage of the QML: clamp the scale, centre a smaller picture, keep a larger one inside
function TutorialController.scaleAndMove(state, scale, panX, panY)
    state.scale = clampScale(scale)
    local w = state.imageWidth * state.scale
    local h = state.imageHeight * state.scale
    if w <= state.viewWidth then
        state.panX = (state.viewWidth - w) / 2
    else
        state.panX = math.min(0, math.max(state.viewWidth - w, panX))
    end
    if h <= state.viewHeight then
        state.panY = (state.viewHeight - h) / 2
    else
        state.panY = math.min(0, math.max(state.viewHeight - h, panY))
    end
end

local function applyMapState(state)
    if not state.mapImage or state.mapImage:isDestroyed() then
        return
    end
    state.mapImage:setMarginLeft(math.floor(state.panX))
    state.mapImage:setMarginTop(math.floor(state.panY))
    state.mapImage:setSize({ width = math.floor(state.imageWidth * state.scale + 0.5),
        height = math.floor(state.imageHeight * state.scale + 0.5) })
    if state.pin then
        state.pin:setMarginLeft(math.floor(state.panX + state.hereX * state.scale - PIN_ANCHOR_X))
        state.pin:setMarginTop(math.floor(state.panY + state.hereY * state.scale - PIN_ANCHOR_Y))
    end
end

-- wheel zoom keeps the point under the cursor in place
function TutorialController.zoomAt(state, mx, my, steps)
    local oldScale = state.scale
    local newScale = clampScale(oldScale * ZOOM_STEP ^ steps)
    if newScale == oldScale then
        return false
    end
    local wx = (mx - state.panX) / oldScale
    local wy = (my - state.panY) / oldScale
    TutorialController.scaleAndMove(state, newScale, mx - wx * newScale, my - wy * newScale)
    return true
end

function TutorialController:setupWorldMap(window)
    local viewport = window:recursiveGetChildById("mapViewport")
    if not viewport then
        return
    end
    local map = loadFullMap()
    if not map then
        viewport:hide()
        return
    end
    local player = g_game.getLocalPlayer()
    local here = player and TutorialController.worldToMapImage(player:getPosition()) or { x = map.width / 2, y = map.height / 2 }
    local state = {
        viewport = viewport,
        mapImage = viewport:getChildById("mapImage"),
        pin = viewport:getChildById("youAreHerePin"),
        imageWidth = map.width,
        imageHeight = map.height,
        viewWidth = viewport:getWidth(),
        viewHeight = viewport:getHeight(),
        hereX = here.x,
        hereY = here.y,
        scale = 1,
        panX = 0,
        panY = 0
    }
    mapState = state
    state.mapImage:setImageSource(map.base64, true)
    state.pin:show()
    -- initial focus: the pin in the middle at 1x
    TutorialController.scaleAndMove(state, 1, state.viewWidth / 2 - state.hereX, state.viewHeight / 2 - state.hereY)
    applyMapState(state)

    viewport.onMouseWheel = function(widget, mousePos, direction)
        local steps = direction == MouseWheelUp and 1 or -1
        if TutorialController.zoomAt(state, mousePos.x - widget:getX(), mousePos.y - widget:getY(), steps) then
            applyMapState(state)
        end
        return true
    end
    viewport.onMousePress = function(widget, mousePos, button)
        if button ~= MouseLeftButton then
            return false
        end
        state.dragFrom = { x = mousePos.x, y = mousePos.y }
        return true
    end
    viewport.onMouseRelease = function()
        state.dragFrom = nil
        return true
    end
    viewport.onMouseMove = function(widget, mousePos)
        if not state.dragFrom or not widget:isPressed() then
            return false
        end
        TutorialController.scaleAndMove(state, state.scale, state.panX + mousePos.x - state.dragFrom.x,
            state.panY + mousePos.y - state.dragFrom.y)
        state.dragFrom = { x = mousePos.x, y = mousePos.y }
        applyMapState(state)
        return true
    end
end

function TutorialController:getWorldMapState()
    return mapState
end

function TutorialController:releaseWorldMap()
    mapState = nil
end

-- Animated preview of a spell in the Magical Archive: floor, caster, target, missile and the effect on
-- every tile it hits. The data comes from previewdata.lua (generated from the server's spell scripts).

local TILE = 32
local FLOOR = "/game_cyclopedia/images/magicalArchives/preview-floor"
-- the victim of the spell is the training dummy item, drawn like the creatures, up and left of its tile
local TARGET_ITEM = 5787
local TARGET_SHIFT = 8
-- UICreature draws the creature this far up and left of the tile it should stand on
local CREATURE_SHIFT = 16
-- how far from the caster a targeted spell or a rune lands: the range of the spell, never more than
-- this (also used when the spell list has no range)
local MAX_RANGE = 7
-- chain spells jump between targets: where they stand and the tiles the chain goes through
local CHAIN_TARGETS = { { x = 5, y = 0 }, { x = 7, y = -1 }, { x = 8, y = 1 } }
local CHAIN_PATH = { { x = 1, y = 0 }, { x = 2, y = 0 }, { x = 3, y = 0 }, { x = 4, y = 0 }, { x = 5, y = 0 },
    { x = 6, y = -1 }, { x = 7, y = -1 }, { x = 7, y = 0 }, { x = 8, y = 1 } }
local CYCLE = 1600
local FLIGHT = 360
local EFFECT_TIME = 900

-- the caster is always the same citizen, whatever the outfit of the character
local CASTER_OUTFIT = { type = 128, head = 115, body = 113, legs = 39, feet = 115 }

SpellPreviewArea = {}
local run = 0

local function previewData(name, info)
    if Spells.isRuneName(name) then
        local data = SpellPreviewData[name:lower():gsub("%s+", "")]
        if data then
            return data, true
        end
    end
    return SpellPreviewData[(info.words or ""):lower()], false
end

-- tiles hit by the area, relative to its origin; areas cast away from the caster (waves, walls) are
-- drawn facing north on the server and shown here facing east
local function areaOffsets(area, rotate)
    local originRow, originColumn
    for row, line in ipairs(area) do
        local column = line:find("[23]")
        if column then
            originRow, originColumn = row, column
            break
        end
    end
    if not originRow then
        originRow, originColumn = math.ceil(#area / 2), math.ceil(#area[1] / 2)
    end

    local offsets = {}
    for row, line in ipairs(area) do
        for column = 1, #line do
            local value = line:sub(column, column)
            if value == "1" or value == "3" then
                local dx, dy = column - originColumn, row - originRow
                if rotate then
                    dx, dy = -dy, dx
                end
                offsets[#offsets + 1] = { x = dx, y = dy }
            end
        end
    end
    return offsets
end

-- where everything stands, with the caster at 0,0; only spells cast on a creature show a target
local function layout(data, isRune, range)
    local scene = { targets = {}, hits = {}, effect = data.effect, item = data.item, anchor = { x = 0, y = 0 } }
    if data.chain then
        scene.targets, scene.hits = CHAIN_TARGETS, CHAIN_PATH
        return scene
    end

    local anchor = scene.anchor
    if data.direction then
        anchor = { x = 1, y = 0 }
    elseif data.target or (isRune and not data.self) then
        local distance = (range or 0) > 0 and math.min(range, MAX_RANGE) or MAX_RANGE
        anchor = { x = distance, y = 0 }
        if data.target then
            scene.targets[1] = anchor
        end
        -- spells of melee range have nothing flying
        if data.missile and distance > 1 then
            scene.missile = data.missile
        end
    end
    scene.anchor = anchor

    if data.area then
        for _, offset in ipairs(areaOffsets(data.area, anchor.x > 0)) do
            scene.hits[#scene.hits + 1] = { x = anchor.x + offset.x, y = anchor.y + offset.y }
        end
    else
        scene.hits[1] = anchor
    end
    return scene
end

-- the tiles in use, with one free tile around them
local function bounds(scene)
    local box = { left = 0, right = 0, top = 0, bottom = 0 }
    for _, list in ipairs({ scene.hits, scene.targets }) do
        for _, point in ipairs(list) do
            box.left, box.right = math.min(box.left, point.x), math.max(box.right, point.x)
            box.top, box.bottom = math.min(box.top, point.y), math.max(box.bottom, point.y)
        end
    end
    box.left, box.right, box.top, box.bottom = box.left - 1, box.right + 1, box.top - 1, box.bottom + 1
    box.columns, box.rows = box.right - box.left + 1, box.bottom - box.top + 1
    return box
end

-- a child positioned by its distance to the top left corner of the parent
local function place(parent, class, x, y, width, height)
    local widget = g_ui.createWidget(class, parent)
    widget:addAnchor(AnchorTop, "parent", AnchorTop)
    widget:addAnchor(AnchorLeft, "parent", AnchorLeft)
    widget:setMarginTop(y)
    widget:setMarginLeft(x)
    widget:setSize({ width = width, height = height })
    widget:setPhantom(true)
    return widget
end

-- an effect, missile or item widget: it covers the whole sprite, which may be larger than a tile
local function placeSprite(parent, widget, size)
    parent:addChild(widget)
    widget:addAnchor(AnchorTop, "parent", AnchorTop)
    widget:addAnchor(AnchorLeft, "parent", AnchorLeft)
    widget:setSize({ width = size, height = size })
    widget:setPhantom(true)
    return widget
end

local function spriteSize(id, category)
    local thing = g_things.getThingType(id, category)
    return TILE * (thing and math.max(1, thing:getWidth(), thing:getHeight()) or 1)
end

function SpellPreviewArea.show(frame, name, info)
    run = run + 1
    local current = run
    frame:destroyChildren()

    -- spells with nothing to see (finding creatures, levitate...) have no preview
    local data, isRune = previewData(name, info)
    if not data then
        return
    end
    local scene = layout(data, isRune, info.range)

    -- tiles keep their size: what does not fit in the frame is cut off
    local canvas = place(frame, "UIWidget", 1, 1, frame:getWidth() - 2, frame:getHeight() - 2)
    canvas:setClipping(true)
    local box = bounds(scene)
    local originX = math.floor((canvas:getWidth() - box.columns * TILE) / 2)
    local originY = math.floor((canvas:getHeight() - box.rows * TILE) / 2)
    local function position(point)
        return originX + (point.x - box.left) * TILE, originY + (point.y - box.top) * TILE
    end

    for row = box.top, box.bottom do
        for column = box.left, box.right do
            local x, y = position({ x = column, y = row })
            place(canvas, "UIWidget", x, y, TILE, TILE):setImageSource(FLOOR)
        end
    end

    -- the creature is drawn in a canvas of two tiles
    local casterX, casterY = position({ x = 0, y = 0 })
    local caster = place(canvas, "UICreature", casterX - TILE + CREATURE_SHIFT, casterY - TILE + CREATURE_SHIFT,
        2 * TILE, 2 * TILE)
    caster:setOutfit(CASTER_OUTFIT)
    caster:getCreature():setDirection(Directions.East)
    caster:setDirection(Directions.East)

    for _, point in ipairs(scene.targets) do
        local x, y = position(point)
        local dummy = place(canvas, "UIItem", x - TARGET_SHIFT, y - TARGET_SHIFT, TILE, TILE)
        dummy:setVirtual(true)
        dummy:setItemId(TARGET_ITEM)
    end

    -- fields and walls stay on the ground
    local fields = {}
    if scene.item then
        for _, point in ipairs(scene.hits) do
            local x, y = position(point)
            local field = place(canvas, "UIItem", x, y, TILE, TILE)
            field:setVirtual(true)
            field:setItemId(scene.item)
            fields[#fields + 1] = { widget = field, x = x, y = y }
        end
    end

    -- UIItem stretches the visible part of the sprite over the widget, so the widget must have that size:
    -- a tile for the fields, two for magic wall and wild growth. It is only known once the sprite is loaded.
    local function sizeFields()
        for _, field in ipairs(fields) do
            local item = field.widget:getItem()
            local size = math.max(TILE, item and item:getExactSize() or TILE)
            field.widget:setSize({ width = size, height = size })
            field.widget:setMarginLeft(field.x + TILE - size)
            field.widget:setMarginTop(field.y + TILE - size)
        end
    end

    -- effects and missiles grow up and left of their tile
    local effects = {}
    if scene.effect then
        local size = spriteSize(scene.effect, ThingCategoryEffect)
        for _, point in ipairs(scene.hits) do
            local x, y = position(point)
            local widget = placeSprite(canvas, UIEffect.create(), size)
            widget:setMarginLeft(x + TILE - size)
            widget:setMarginTop(y + TILE - size)
            effects[#effects + 1] = { widget = widget, point = point }
        end
    end

    local missile, missileOverflow = nil, 0
    if scene.missile then
        local size = spriteSize(scene.missile, ThingCategoryMissile)
        missileOverflow = size - TILE
        missile = placeSprite(canvas, UIMissile.create(), size)
        missile:setVisible(false)
    end

    local function alive()
        return current == run and not frame:isDestroyed()
    end

    -- the first drawing loads the sprites of the fields
    scheduleEvent(function()
        if current == run and not frame:isDestroyed() then
            sizeFields()
        end
    end, 50)

    local function hit()
        if not alive() then
            return
        end
        -- some effects change with the position, so that neighbour tiles match
        local center = g_map.getCentralPosition() or { x = 1000, y = 1000, z = 7 }
        for _, effect in ipairs(effects) do
            -- a new effect starts its animation from the first frame
            local widget, point = effect.widget, effect.point
            widget:clearEffect()
            widget:setEffectId(scene.effect)
            if widget:getEffect() then
                widget:getEffect():setPosition({ x = center.x + point.x, y = center.y + point.y, z = center.z })
            end
            widget:setVisible(true)
        end
        scheduleEvent(function()
            if alive() then
                for _, effect in ipairs(effects) do
                    effect.widget:setVisible(false)
                end
            end
        end, EFFECT_TIME)
    end

    local function fly(step, steps)
        if not alive() then
            return
        end
        if step > steps then
            missile:setVisible(false)
            return
        end
        local fromX, fromY = position({ x = 0, y = 0 })
        local toX, toY = position(scene.anchor)
        missile:setMarginLeft(math.floor(fromX + (toX - fromX) * step / steps) - missileOverflow)
        missile:setMarginTop(math.floor(fromY + (toY - fromY) * step / steps) - missileOverflow)
        scheduleEvent(function()
            fly(step + 1, steps)
        end, math.floor(FLIGHT / steps))
    end

    local function cast()
        if not alive() then
            return
        end
        if frame:isVisible() then
            sizeFields()
            -- the effect plays while the missile is still on its way
            hit()
            if missile then
                missile:setMissileId(scene.missile)
                missile:setDirection(Directions.East)
                missile:setVisible(true)
                fly(0, 12)
            end
        end
        scheduleEvent(cast, CYCLE)
    end
    cast()
end

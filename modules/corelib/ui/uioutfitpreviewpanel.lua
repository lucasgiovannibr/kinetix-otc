-- @docclass
-- TibiaOutfitPreviewPanel (data/styles/components/outfitpreview.otui): the character on the floor, as the official
-- OutfitPreviewPanel.
--   panel:setPreview(outfit, familiar)   outfit table (nil hides the character) and the look type of the familiar (0 or nil: none)
--   panel:setFloorVisible(bool), panel:setMoving(bool)
--   panel:setLookDirection(Directions.X), panel:getLookDirection(), panel:rotate(steps)
--   panel.creature:getCreature()         to add effects after setPreview
--   panel.onFiguresPlaced(panel)         called after each placement of the figures (setPreview, size change)

UIOutfitPreviewPanel = extends(UIWidget, 'UIOutfitPreviewPanel')

local TILE = 32
local FLOOR_ID = 429 -- floorTileID
local FLOOR_COLUMNS, FLOOR_ROWS = 4, 2 -- the object repeats every 4x2 tiles
local TIME_PER_TILE = 600 -- movementSpeed
local WALK_INTERVAL = 20

function UIOutfitPreviewPanel:onStyleApply(styleName, styleNode)
    signalcall(UIWidget.onStyleApply, self, styleName, styleNode)
    for name, value in pairs(styleNode) do
        if name == 'preview-scale' then
            self.previewScale = tonumber(value)
        end
    end
end

function UIOutfitPreviewPanel:onSetup()
    self.previewScale = self.previewScale or 1
    self.direction = self.direction or Directions.South
    self.walked = { x = 0, y = 0 }
    -- addons, other directions, wings and auras pass the box of the figure, which is measured on its back without addons
    if self.creature.setEffectMargin then
        self.creature:setEffectMargin(2)
        self.familiar:setEffectMargin(1)
    end
    self:placeFigures()
end

function UIOutfitPreviewPanel:onGeometryChange(oldRect, newRect)
    if self.walked and (oldRect.width ~= newRect.width or oldRect.height ~= newRect.height) then
        self:placeFigures()
        if self.floorSize then
            self:createFloor()
        end
    end
end

function UIOutfitPreviewPanel:onDestroy()
    self:stopWalk()
end

-- the box of a figure is 2x2 tiles and its feet are on the last one; the middle of the panel falls just before it
function UIOutfitPreviewPanel:placeFigures()
    local scale = self.previewScale
    local size = { width = 2 * TILE * scale, height = 2 * TILE * scale }
    local left = math.floor(self:getWidth() / 2 - 27.5 * scale)
    local top = math.floor(self:getHeight() / 2 - 26.5 * scale)
    local shift = self.familiarShown and -TILE * scale or 0
    for widget, x in pairs({ [self.creature] = left + shift, [self.familiar] = left + shift + 2 * TILE * scale }) do
        widget:setSize(size)
        widget:setMarginLeft(x)
        widget:setMarginTop(top)
    end
    -- whoever adds something placed by the figures (the podium socket of the outfit window) moves it here
    if self.onFiguresPlaced then
        self:onFiguresPlaced()
    end
end

function UIOutfitPreviewPanel:setPreview(outfit, familiar)
    self.familiarShown = (familiar or 0) > 0
    self:placeFigures()
    self.creature:setVisible(outfit ~= nil)
    self.familiar:setVisible(self.familiarShown)
    if outfit then
        self.creature:setOutfit(outfit)
    end
    if self.familiarShown then
        self.familiar:setOutfit({ type = familiar })
    end
    self:updateFigures()
end

function UIOutfitPreviewPanel:updateFigures()
    for _, widget in ipairs({ self.creature, self.familiar }) do
        local creature = widget:getCreature()
        if creature then
            widget:setDirection(self.direction)
            creature:setStaticWalking(self.moving and TIME_PER_TILE or 0)
        end
    end
end

--------------------------------------------------------------------------- floor

-- enough tiles to cover the panel wherever the walk stops inside one repetition of the floor
function UIOutfitPreviewPanel:createFloor()
    local tile = TILE * self.previewScale
    self.floorSize = { width = self:getWidth(), height = self:getHeight() }
    self.floor:destroyChildren()
    local columns = FLOOR_COLUMNS + math.ceil(self:getWidth() / tile) + 1
    local rows = FLOOR_ROWS + math.ceil(self:getHeight() / tile) + 1
    self.floor:setSize({ width = columns * tile, height = rows * tile })
    for x = 0, columns - 1 do
        for y = 0, rows - 1 do
            local widget = g_ui.createWidget('UIItem', self.floor)
            widget:setPhantom(true)
            widget:setSize({ width = tile, height = tile })
            widget:addAnchor(AnchorTop, 'parent', AnchorTop)
            widget:addAnchor(AnchorLeft, 'parent', AnchorLeft)
            widget:setMarginLeft(x * tile)
            widget:setMarginTop(y * tile)
            -- the drawing of a floor depends on where it lies; tile 1 of the grid is the first of the repetition
            local item = Item.create(FLOOR_ID)
            item:setPosition({ x = x + FLOOR_COLUMNS - 1, y = y + FLOOR_ROWS - 1, z = 0 })
            widget:setItem(item)
        end
    end
    self:placeFloor()
end

-- the official camera starts 16 px before the first tile; walking moves the floor, never the character
function UIOutfitPreviewPanel:placeFloor()
    local scale = self.previewScale
    local function margin(walked, count)
        return (TILE / 2 - TILE - (walked % (count * TILE))) * scale
    end
    self.floor:setMarginLeft(margin(self.walked.x, FLOOR_COLUMNS))
    self.floor:setMarginTop(margin(self.walked.y, FLOOR_ROWS))
end

function UIOutfitPreviewPanel:setFloorVisible(visible)
    if visible and not self.floorSize then
        self:createFloor()
    end
    self.floor:setVisible(visible)
end

--------------------------------------------------------------------------- walk

function UIOutfitPreviewPanel:stopWalk()
    if self.walkEvent then
        removeEvent(self.walkEvent)
        self.walkEvent = nil
    end
end

function UIOutfitPreviewPanel:walk(elapsed)
    self.pixels = self.pixels + elapsed / TIME_PER_TILE * TILE
    local whole = math.floor(self.pixels)
    if whole == 0 then
        return
    end
    self.pixels = self.pixels - whole
    local walked = self.walked
    if self.direction == Directions.North then
        walked.y = walked.y - whole
    elseif self.direction == Directions.South then
        walked.y = walked.y + whole
    elseif self.direction == Directions.East then
        walked.x = walked.x + whole
    elseif self.direction == Directions.West then
        walked.x = walked.x - whole
    end
    self:placeFloor()
end

function UIOutfitPreviewPanel:setMoving(moving)
    self:stopWalk()
    self.moving = moving
    self.walked = { x = 0, y = 0 }
    self.pixels = 0
    self:placeFloor()
    self:updateFigures()
    if moving then
        local last = g_clock.millis()
        self.walkEvent = cycleEvent(function()
            local now = g_clock.millis()
            self:walk(now - last)
            last = now
        end, WALK_INTERVAL)
    end
end

--------------------------------------------------------------------------- direction

function UIOutfitPreviewPanel:getLookDirection()
    return self.direction
end

function UIOutfitPreviewPanel:setLookDirection(direction)
    self.direction = direction
    self:updateFigures()
end

function UIOutfitPreviewPanel:rotate(steps)
    self:setLookDirection((self.direction + steps) % 4)
end

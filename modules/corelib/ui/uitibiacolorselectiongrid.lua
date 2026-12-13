-- TibiaColorSelectionGrid (official QML): a grid of colours where one is always chosen. Pressing or dragging the mouse
-- chooses the colour under it. Style in data/styles/components/colorselectiongrid.otui.
--
--   grid:setColors({ 'white', '#FF0000FF', ... })   strings or colour tables; the first one gets chosen
--   grid:setSelectedColorIndex(index)               from 0, kept inside the list
--   grid:getSelectedColorIndex()
--   grid.onSelectedColorIndexChange(grid, index)    only when the index really changes
-- @docclass
UITibiaColorSelectionGrid = extends(UIWidget, 'UITibiaColorSelectionGrid')

local COLUMNS, BUTTON_SIZE = 19, 13

function UITibiaColorSelectionGrid.create()
    local grid = UITibiaColorSelectionGrid.internalCreate()
    grid.selectedColorIndex = 0
    grid.buttons = {}
    return grid
end

function UITibiaColorSelectionGrid:setColors(colors)
    self:destroyChildren()
    self.buttons = {}
    for i, color in ipairs(colors) do
        local button = g_ui.createWidget('TibiaColorButton', self)
        button.swatch:setBackgroundColor(color)
        self.buttons[i] = button
    end
    self:setSize({
        width = math.min(#colors, COLUMNS) * BUTTON_SIZE,
        height = math.ceil(#colors / COLUMNS) * BUTTON_SIZE
    })
    self.selectedColorIndex = 0
    if self.buttons[1] then
        self.buttons[1]:setOn(true)
    end
end

function UITibiaColorSelectionGrid:getSelectedColorIndex()
    return self.selectedColorIndex
end

function UITibiaColorSelectionGrid:setSelectedColorIndex(index)
    index = math.max(math.min(index or 0, #self.buttons - 1), 0)
    if index == self.selectedColorIndex or #self.buttons == 0 then
        return
    end
    self.buttons[self.selectedColorIndex + 1]:setOn(false)
    self.buttons[index + 1]:setOn(true)
    self.selectedColorIndex = index
    signalcall(self.onSelectedColorIndexChange, self, index)
end

function UITibiaColorSelectionGrid:selectColorAt(mousePos)
    local x = math.max(0, math.min(mousePos.x - self:getX(), self:getWidth() - 1))
    local y = math.max(0, math.min(mousePos.y - self:getY(), self:getHeight() - 1))
    local index = math.floor(y / BUTTON_SIZE) * COLUMNS + math.floor(x / BUTTON_SIZE)
    if self.buttons[index + 1] then -- the last line may be incomplete
        self:setSelectedColorIndex(index)
    end
end

function UITibiaColorSelectionGrid:onMousePress(mousePos, button)
    if button ~= MouseLeftButton then
        return false
    end
    self:selectColorAt(mousePos)
    return true
end

function UITibiaColorSelectionGrid:onMouseMove(mousePos)
    if not self:isPressed() then
        return false
    end
    self:selectColorAt(mousePos)
    return true
end

-- @docclass
-- TibiaTooltipTemplate (data/styles/components/tooltiptemplate.otui): the fixed balloon a window shows under a field.
UITooltipTemplate = extends(UIWidget, 'UITooltipTemplate')

local BORDER_MARGIN = 4 -- tooltipBorderMargin

-- places any balloon (child of the window) at a point of the screen; it keeps the place when the window moves
function UITooltipTemplate.moveTo(balloon, x, y)
    local area = balloon:getParent():getPaddingRect()
    balloon:setMarginLeft(x - area.x)
    balloon:setMarginTop(y - area.y)
end

-- maxWidth: official clientWidth (the width of the window by default)
function UITooltipTemplate:showUnder(field, text, maxWidth)
    if not text or text == '' then
        self:hide()
        return
    end
    maxWidth = maxWidth or self:getParent():getWidth()
    if text ~= self.balloonText or maxWidth ~= self.balloonMaxWidth then
        self.balloonText, self.balloonMaxWidth = text, maxWidth
        self:setWidth(maxWidth)
        self:setText(text)
        local size = self:getTextSize()
        self:setSize({ width = math.min(maxWidth, size.width + 2 * BORDER_MARGIN), height = size.height + 2 * BORDER_MARGIN })
    end
    UITooltipTemplate.moveTo(self, field:getX(), field:getY() + field:getHeight())
    self:show()
    self:raise()
end

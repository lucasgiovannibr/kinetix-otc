-- @docclass
g_tooltip = {}

-- the look of the reference: light grey box with a black border, 13px lines of bold text
local FONT = 'Verdana Bold-11px-new'
local BACKGROUND = '#c0c0c0ff'
local TEXT_COLOR = '#3f3f3fff'
local BORDER_COLOR = '#000000ff'
-- space around the text, border included
local PADDING = 4

-- private variables
local toolTipLabel
local SpecialToolTipLabel
local currentHoveredWidget

-- private functions
-- resizeToText would also count the text offset, leaving the right side wider
local function resizeToolTip()
    local size = toolTipLabel:getTextSize()
    toolTipLabel:resize(size.width + 2 * PADDING, size.height + 2 * PADDING)
end

local function moveToolTip(first)
    if not first and (not toolTipLabel:isVisible() or toolTipLabel:getOpacity() < 0.1) then
        return
    end

    local pos = g_window.getMousePosition()
    local windowSize = g_window.getSize()
    local labelSize = toolTipLabel:getSize()

    pos.x = pos.x + 1
    pos.y = pos.y + 1

    if windowSize.width - (pos.x + labelSize.width) < 10 then
        pos.x = pos.x - labelSize.width - 3
    else
        pos.x = pos.x + 10
    end

    if windowSize.height - (pos.y + labelSize.height) < 10 then
        pos.y = pos.y - labelSize.height - 3
    else
        pos.y = pos.y + 10
    end

    toolTipLabel:setPosition(pos)
end
local function moveSpecialToolTip(first)
    if not first and (not SpecialToolTipLabel:isVisible() or SpecialToolTipLabel:getOpacity() < 0.1) then
        return
    end

    local pos = g_window.getMousePosition()
    local windowSize = g_window.getSize()
    local labelSize = SpecialToolTipLabel:getSize()

    pos.x = pos.x + 1
    pos.y = pos.y + 1

    if windowSize.width - (pos.x + labelSize.width) < 10 then
        pos.x = pos.x - labelSize.width - 3
    else
        pos.x = pos.x + 10
    end

    if windowSize.height - (pos.y + labelSize.height) < 10 then
        pos.y = pos.y - labelSize.height - 3
    else
        pos.y = pos.y + 10
    end

    SpecialToolTipLabel:setPosition(pos)
end

local function onWidgetDestroy(widget)
    if widget == currentHoveredWidget then
        if widget.tooltip or widget.parseColoreDisplay then
            g_tooltip.hide()
        end
        if widget.specialtooltip then
            g_tooltip.hideSpecial()
        end
        currentHoveredWidget = nil
    end
end

local function onWidgetHoverChange(widget, hovered)
    if hovered then
        if widget.tooltip and not g_mouse.isPressed() then
            g_tooltip.display(widget.tooltip)
            currentHoveredWidget = widget
        elseif widget.specialtooltip and not g_mouse.isPressed() then
            g_tooltip.displaySpecial(widget.specialtooltip)
            currentHoveredWidget = widget
        elseif widget.parseColoreDisplay and not g_mouse.isPressed() then
            g_tooltip.parseColoreDisplay(widget.parseColoreDisplay)
            currentHoveredWidget = widget
        end
    else
        if widget == currentHoveredWidget then
            if widget.tooltip or widget.parseColoreDisplay then
                g_tooltip.hide()
            end
            if widget.specialtooltip then
                g_tooltip.hideSpecial()
            end
            currentHoveredWidget = nil
        end
    end
end

local function onWidgetStyleApply(widget, styleName, styleNode)
    if styleNode.tooltip then
        widget.tooltip = styleNode.tooltip
    end
    if styleNode.specialtooltip then
        widget.specialtooltip = {{header = '', info = styleNode.specialtooltip}}
    end

    local tooltipWidget = widget:getChildById('toolTipWidget')
    if widget:getId() == 'toolTipWidget' then
        tooltipWidget = widget
        widget = widget:getParent()
    end
    if tooltipWidget then
        if widget.tooltip then
            tooltipWidget.tooltip = widget.tooltip
            widget.tooltip = nil
        end
        if widget.specialtooltip then
            tooltipWidget.specialtooltip = widget.specialtooltip
            widget.specialtooltip = nil
        end
        if widget.parseColoreDisplay then
            tooltipWidget.parseColoreDisplay = widget.parseColoreDisplay
            widget.parseColoreDisplay = nil
        end
        if tooltipWidget.tooltip or tooltipWidget.specialtooltip or widget.parseColoreDisplay then
            tooltipWidget:setOpacity(1)
        else
            tooltipWidget:setOpacity(0.4)
        end
    end
end

-- public functions
function g_tooltip.init()
    connect(UIWidget, {
        onStyleApply = onWidgetStyleApply,
        onHoverChange = onWidgetHoverChange,
        onDestroy = onWidgetDestroy
    })

    addEvent(function()
        toolTipLabel = g_ui.createWidget('UILabel', rootWidget)
        toolTipLabel:setId('toolTip')
        toolTipLabel:setBackgroundColor(BACKGROUND)
        toolTipLabel:setFont(FONT)
        toolTipLabel:setTextAlign(AlignLeft)
        toolTipLabel:setColor(TEXT_COLOR)
        toolTipLabel:setBorderColor(BORDER_COLOR)
        toolTipLabel:setBorderWidth(1)
        -- where the text of the reference sits inside the box
        toolTipLabel:setTextOffset({ x = PADDING - 1, y = 4 })
        toolTipLabel:hide()
        toolTipLabel:setPhantom(true)
    end)

    addEvent(function()
        SpecialToolTipLabel = g_ui.createWidget('UIWidget', rootWidget)
        SpecialToolTipLabel:setBackgroundColor(BACKGROUND)
        SpecialToolTipLabel:setBorderColor(BORDER_COLOR)
        SpecialToolTipLabel:setBorderWidth(1)
        SpecialToolTipLabel:hide()
        SpecialToolTipLabel:setPhantom(true)
    end)
end

function g_tooltip.terminate()
    disconnect(UIWidget, {
        onStyleApply = onWidgetStyleApply,
        onHoverChange = onWidgetHoverChange,
        onDestroy = onWidgetDestroy
    })

    currentHoveredWidget = nil
    toolTipLabel:destroy()
    toolTipLabel = nil

    g_tooltip = nil
end

function g_tooltip.display(text)
    if not text then
        return
    end
    
    -- Convert to string if not already
    if type(text) ~= "string" then
        text = tostring(text)
    end
    
    if text:len() == 0 then
        return
    end
    
    if not toolTipLabel then
        return
    end

    toolTipLabel:setText(text)
    resizeToolTip()
    toolTipLabel:show()
    toolTipLabel:raise()
    toolTipLabel:enable()
    g_effects.fadeIn(toolTipLabel, 100)
    moveToolTip(true)

    connect(rootWidget, {
        onMouseMove = moveToolTip
    })
end

function g_tooltip.parseColoreDisplay(text)
    if text == nil or text:len() == 0 then
        return
    end
    if not toolTipLabel then
        return
    end

    toolTipLabel:parseColoredText(text)
    resizeToolTip()
    toolTipLabel:show()
    toolTipLabel:raise()
    toolTipLabel:enable()
    g_effects.fadeIn(toolTipLabel, 100)
    moveToolTip(true)

    connect(rootWidget, {
        onMouseMove = moveToolTip
    })
end

function g_tooltip.displaySpecial(special)
    if not SpecialToolTipLabel then
        return
    end

    -- same box as the plain tooltip, with each header underlined
    -- entries: { header, info }, a table row { cells = { { text, left | right } }, height },
    -- a row of the label column { label, info } (labels aligned to the right, 5px from the value)
    -- or a dividing line { separator = true, height }
    local separators = {}
    local width = 0
    local height = 0
    SpecialToolTipLabel:destroyChildren()

    local function place(widget, left, top, size)
        widget:addAnchor(AnchorTop, 'parent', AnchorTop)
        widget:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        widget:setMarginLeft(left)
        widget:setMarginTop(top)
        widget:resize(size.width, size.height)
    end

    local function addText(text)
        local label = g_ui.createWidget('UILabel', SpecialToolTipLabel)
        label:setFont(FONT)
        label:setColor(TEXT_COLOR)
        label:setTextAlign(AlignTopLeft)
        label:setText(text)
        local size = label:getTextSize()
        if size.width > 445 then
            label:setWidth(445)
            label:setTextWrap(true)
            size = label:getTextSize()
        end
        place(label, PADDING - 1, PADDING + height, size)
        width = math.max(width, size.width)
        height = height + size.height
        return size
    end

    local function addRow(data)
        local rowHeight = data.height or 13
        for _, cell in ipairs(data.cells) do
            local label = g_ui.createWidget('UILabel', SpecialToolTipLabel)
            label:setFont(FONT)
            label:setColor(TEXT_COLOR)
            label:setTextAlign(AlignTopLeft)
            label:setText(cell.text)
            local size = label:getTextSize()
            -- positions are counted from the left edge of the box
            local left = cell.right and cell.right - size.width or cell.left
            place(label, left, PADDING + height, size)
            width = math.max(width, left + size.width - PADDING)
        end
        height = height + rowHeight
    end

    local labels, labelColumn = {}, 0
    for index, data in ipairs(special) do
        if data.label then
            local label = g_ui.createWidget('UILabel', SpecialToolTipLabel)
            label:setFont(FONT)
            label:setColor(TEXT_COLOR)
            label:setText(data.label .. ':')
            labels[index] = label
            labelColumn = math.max(labelColumn, label:getTextSize().width)
        end
    end

    local function addLabelRow(label, info)
        local labelSize = label:getTextSize()
        place(label, PADDING - 1 + labelColumn - labelSize.width, PADDING + height, labelSize)
        local value = g_ui.createWidget('UILabel', SpecialToolTipLabel)
        value:setFont(FONT)
        value:setColor(TEXT_COLOR)
        value:setTextAlign(AlignTopLeft)
        value:setText(info)
        local left = labelColumn + 5
        local size = value:getTextSize()
        if left + size.width > 445 then
            value:setWidth(445 - left)
            value:setTextWrap(true)
            size = value:getTextSize()
        end
        place(value, PADDING - 1 + left, PADDING + height, size)
        width = math.max(width, left + size.width)
        height = height + math.max(labelSize.height, size.height)
    end

    for index, data in ipairs(special) do
        if data.label then
            addLabelRow(labels[index], data.info)
        elseif data.cells then
            addRow(data)
        elseif data.separator then
            local line = g_ui.createWidget('UIWidget', SpecialToolTipLabel)
            line:setBackgroundColor(TEXT_COLOR)
            separators[#separators + 1] = { widget = line, top = PADDING + height + math.floor((data.height or 13) / 2) }
            height = height + (data.height or 13)
        else
            if string.len(data.header) > 0 then
                local size = addText(data.header)
                local line = g_ui.createWidget('UIWidget', SpecialToolTipLabel)
                line:setBackgroundColor(TEXT_COLOR)
                place(line, PADDING, PADDING + height - 2, { width = size.width, height = 1 })
            end
            addText(data.info)
        end
    end

    for _, separator in ipairs(separators) do
        place(separator.widget, PADDING, separator.top, { width = width, height = 1 })
    end

    width = width + 2 * PADDING
    height = height + 2 * PADDING

    SpecialToolTipLabel:resize(width, height)
    SpecialToolTipLabel:show()
    SpecialToolTipLabel:raise()
    SpecialToolTipLabel:enable()
    g_effects.fadeIn(SpecialToolTipLabel, 100)
    moveSpecialToolTip(true)

    connect(rootWidget, {
        onMouseMove = moveSpecialToolTip
    })
end

function g_tooltip.hide()
    g_effects.fadeOut(toolTipLabel, 100)

    disconnect(rootWidget, {
        onMouseMove = moveToolTip
    })
end

function g_tooltip.hideSpecial()
    g_effects.fadeOut(SpecialToolTipLabel, 100)
    disconnect(rootWidget, {
        onMouseMove = moveSpecialToolTip
    })
end

-- @docclass UIWidget @{

-- UIWidget extensions
function UIWidget:setTooltip(text)
    local tooltipWidget = self:getChildById('toolTipWidget')
    if tooltipWidget then
        tooltipWidget.tooltip = text
    else
        self.tooltip = text
    end
end

function UIWidget:parseColoreDisplayToolTip(text)
    local tooltipWidget = self:getChildById('toolTipWidget')
    if tooltipWidget then
        tooltipWidget.parseColoreDisplay = text
    else
        self.parseColoreDisplay = text
    end
end

function UIWidget:setSpecialToolTip(special)
    if type(special) == "string" then
        special = {{header = '', info = special}}
    end
    self.specialtooltip = special
end

function UIWidget:removeTooltip()
    self.tooltip = nil
    self.specialtooltip = nil
    self.parseColoreDisplay = nil
end

function UIWidget:getTooltip()
    return self.tooltip
end

function UIWidget:getSpecialTooltip()
    return self.specialtooltip
end

-- @}

g_tooltip.init()
connect(g_app, {
    onTerminate = g_tooltip.terminate
})

-- @docclass
g_tooltip = {}

-- Official Tooltip.qml (15.40): the box waits delayInMs (TibiaStyle.tooltipDelay 500) with the mouse still, opens
-- above the mouse point (y - height) moved to fit the window, hides when the mouse moves (hideOnPositionChange) or a
-- button is pressed (onMouseButtonPressed) and comes back after a new delay. Look and sizes come from the
-- TibiaTooltip style (data/styles/components/tooltiptemplate.otui), which reads the $tooltip-* tokens.

-- fallbacks for when the style is not loaded yet (TibiaStyle.qml l.189-194, 411)
local DEFAULT_DELAY = 500
local DEFAULT_MARGIN = 4
local DEFAULT_RESTRICTED_WIDTH = 450
-- how often the watcher looks at the mouse while a tooltip is pending or shown
local WATCH_INTERVAL = 25

-- private variables
local toolTipLabel
local SpecialToolTipLabel
local currentHoveredWidget
local watchEvent
local lastMousePos
local timerStart -- g_clock.millis() when the delay started; nil when the timer is stopped
local shownWidget -- the widget whose tooltip is on screen (nil for a direct g_tooltip.display)

local function ensureLabels()
    if toolTipLabel and not toolTipLabel:isDestroyed() then
        return toolTipLabel
    end
    if not rootWidget then
        return nil
    end
    if g_ui.getStyle('TibiaTooltip') then
        toolTipLabel = g_ui.createWidget('TibiaTooltip', rootWidget)
        SpecialToolTipLabel = g_ui.createWidget('TibiaTooltipBox', rootWidget)
    else
        toolTipLabel = g_ui.createWidget('UILabel', rootWidget)
        toolTipLabel:setBackgroundColor('#C0C0C0')
        toolTipLabel:setColor('#3F3F3F')
        toolTipLabel:setBorderColor('#000000')
        toolTipLabel:setBorderWidth(1)
        toolTipLabel:setTextAlign(AlignLeft)
        toolTipLabel:setTextOffset({ x = DEFAULT_MARGIN - 1, y = DEFAULT_MARGIN })
        SpecialToolTipLabel = g_ui.createWidget('UIWidget', rootWidget)
        SpecialToolTipLabel:setBackgroundColor('#C0C0C0')
        SpecialToolTipLabel:setBorderColor('#000000')
        SpecialToolTipLabel:setBorderWidth(1)
    end
    toolTipLabel:setId('toolTip')
    toolTipLabel:setPhantom(true)
    toolTipLabel:setFocusable(false)
    toolTipLabel:hide()
    SpecialToolTipLabel:setId('specialToolTip')
    SpecialToolTipLabel:setPhantom(true)
    SpecialToolTipLabel:setFocusable(false)
    SpecialToolTipLabel:hide()
    return toolTipLabel
end

-- data keys of the TibiaTooltip style (a & field does not take a token, so they are plain keys read here)
local styleValues
local function styleValue(key, default)
    if not styleValues then
        -- not cached while the styles are not loaded yet
        styleValues = g_ui.getStyle('TibiaTooltip')
    end
    local value = styleValues and tonumber(styleValues[key])
    return value or default
end

-- tooltipDelay (ms) from the style; a widget may ask for its own (TibiaGuiHelp: guiHelpDelay 0)
function g_tooltip.getDelay(widget)
    if widget and widget.tooltipDelay then
        return tonumber(widget.tooltipDelay) or DEFAULT_DELAY
    end
    return styleValue('delay', DEFAULT_DELAY)
end

function g_tooltip.getBorderMargin()
    return styleValue('text-margin', DEFAULT_MARGIN)
end

function g_tooltip.getRestrictedWidth()
    return styleValue('restricted-width', DEFAULT_RESTRICTED_WIDTH)
end

-- widest text line inside the box: tooltipRestrictedWidth - 2 * tooltipBorderMargin (Tooltip.qml recalculateContent)
local function maxTextWidth()
    return g_tooltip.getRestrictedWidth() - 2 * g_tooltip.getBorderMargin()
end

-- resizeToText would also count the text offset, leaving the right side wider
local function resizeToolTip()
    local margin = g_tooltip.getBorderMargin()
    toolTipLabel:setTextWrap(false)
    local size = toolTipLabel:getTextSize()
    local limit = maxTextWidth()
    if size.width > limit then
        toolTipLabel:setWidth(limit + toolTipLabel:getTextOffset().x)
        toolTipLabel:setTextWrap(true)
        size = toolTipLabel:getTextSize()
    end
    toolTipLabel:resize(size.width + 2 * margin, size.height + 2 * margin)
end

-- Tooltip.qml calculateDelegatePositionCallback: the mouse point with y - height, then
-- recalculatePointToFitDelegateIntoWindow
function g_tooltip.calculatePosition(mousePos, size, windowSize)
    local pos = { x = mousePos.x, y = mousePos.y - size.height }
    pos.x = math.max(0, math.min(pos.x, windowSize.width - size.width))
    pos.y = math.max(0, math.min(pos.y, windowSize.height - size.height))
    return pos
end

local function placeAtMouse(widget)
    widget:setPosition(g_tooltip.calculatePosition(g_window.getMousePosition(), widget:getSize(), g_window.getSize()))
end

local function hasTooltip(widget)
    if widget.tooltip or widget.specialtooltip or widget.parseColoreDisplay then
        return true
    end
    -- TibiaText.qml: a cut text shows the whole text as its tooltip
    return widget.isTextElided ~= nil and widget:isTextElided()
end

local function hideBoxes()
    if toolTipLabel and not toolTipLabel:isDestroyed() then
        toolTipLabel:hide()
    end
    if SpecialToolTipLabel and not SpecialToolTipLabel:isDestroyed() then
        SpecialToolTipLabel:hide()
    end
    shownWidget = nil
end

local function isShown()
    return (toolTipLabel and not toolTipLabel:isDestroyed() and toolTipLabel:isVisible()) or
        (SpecialToolTipLabel and not SpecialToolTipLabel:isDestroyed() and SpecialToolTipLabel:isVisible()) or false
end

local function showFor(widget)
    if widget.tooltip then
        g_tooltip.display(widget.tooltip)
    elseif widget.specialtooltip then
        g_tooltip.displaySpecial(widget.specialtooltip)
    elseif widget.parseColoreDisplay then
        g_tooltip.parseColoreDisplay(widget.parseColoreDisplay)
    elseif widget.isTextElided and widget:isTextElided() then
        g_tooltip.display(widget:getText())
    end
    shownWidget = widget
end

local function stopWatch()
    if watchEvent then
        removeEvent(watchEvent)
        watchEvent = nil
    end
    timerStart = nil
end

-- one step of the official timers; `now` and `mousePos` may be given by tests
function g_tooltip.tick(now, mousePos, pressed)
    local widget = currentHoveredWidget
    if not widget or widget:isDestroyed() then
        stopWatch()
        hideBoxes()
        currentHoveredWidget = nil
        return
    end
    now = now or g_clock.millis()
    mousePos = mousePos or g_window.getMousePosition()
    if pressed == nil then
        pressed = g_mouse.isPressed(MouseLeftButton) or g_mouse.isPressed(MouseRightButton) or
            g_mouse.isPressed(MouseMidButton)
    end
    local delay = g_tooltip.getDelay(widget)

    -- onMouseButtonPressed: hide and stop the timer until the mouse moves again
    if pressed then
        if shownWidget == widget then
            hideBoxes()
        end
        timerStart = nil
        lastMousePos = mousePos
        return
    end

    -- onContainsCheck: a new position hides the box (hideOnPositionChange, only with a delay) and restarts the timer
    if not lastMousePos or lastMousePos.x ~= mousePos.x or lastMousePos.y ~= mousePos.y then
        lastMousePos = mousePos
        if shownWidget == widget then
            if delay > 0 then
                hideBoxes()
                timerStart = now
            end
        else
            timerStart = now
        end
    end

    if shownWidget ~= widget and timerStart and now - timerStart >= delay then
        timerStart = nil
        showFor(widget)
    end
end

local function startWatch(widget)
    currentHoveredWidget = widget
    lastMousePos = g_window.getMousePosition()
    timerStart = g_clock.millis()
    if g_tooltip.getDelay(widget) == 0 then
        timerStart = nil
        showFor(widget)
    end
    if not watchEvent then
        watchEvent = cycleEvent(function() g_tooltip.tick() end, WATCH_INTERVAL)
    end
end

local function onWidgetDestroy(widget)
    if widget == currentHoveredWidget then
        stopWatch()
        hideBoxes()
        currentHoveredWidget = nil
    end
end

local function onWidgetHoverChange(widget, hovered)
    if hovered then
        if hasTooltip(widget) then
            if currentHoveredWidget and currentHoveredWidget ~= widget then
                hideBoxes()
            end
            startWatch(widget)
        end
    elseif widget == currentHoveredWidget then
        -- onHoverLeave
        stopWatch()
        hideBoxes()
        currentHoveredWidget = nil
    end
end
g_tooltip.onHoverChange = onWidgetHoverChange

local function onWidgetStyleApply(widget, styleName, styleNode)
    if styleNode.tooltip then
        widget.tooltip = styleNode.tooltip
    end
    if styleNode.specialtooltip then
        widget.specialtooltip = {{header = '', info = styleNode.specialtooltip}}
    end
    if styleNode['tooltip-delay'] ~= nil then
        widget.tooltipDelay = tonumber(styleNode['tooltip-delay'])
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
end

function g_tooltip.terminate()
    disconnect(UIWidget, {
        onStyleApply = onWidgetStyleApply,
        onHoverChange = onWidgetHoverChange,
        onDestroy = onWidgetDestroy
    })

    stopWatch()
    currentHoveredWidget = nil
    if toolTipLabel then
        toolTipLabel:destroy()
        toolTipLabel = nil
    end
    if SpecialToolTipLabel then
        SpecialToolTipLabel:destroy()
        SpecialToolTipLabel = nil
    end

    g_tooltip = nil
end

function g_tooltip.isShown()
    return isShown()
end

function g_tooltip.getLabel()
    return ensureLabels()
end

function g_tooltip.getSpecialLabel()
    ensureLabels()
    return SpecialToolTipLabel
end

function g_tooltip.display(text)
    if not text then
        return
    end

    if type(text) ~= "string" then
        text = tostring(text)
    end

    if text:len() == 0 or not ensureLabels() then
        return
    end

    SpecialToolTipLabel:hide()
    toolTipLabel:setText(text)
    resizeToolTip()
    toolTipLabel:show()
    toolTipLabel:raise()
    placeAtMouse(toolTipLabel)
end

function g_tooltip.parseColoreDisplay(text)
    if text == nil or text:len() == 0 or not ensureLabels() then
        return
    end

    SpecialToolTipLabel:hide()
    toolTipLabel:parseColoredText(text)
    resizeToolTip()
    toolTipLabel:show()
    toolTipLabel:raise()
    placeAtMouse(toolTipLabel)
end

function g_tooltip.displaySpecial(special)
    if not ensureLabels() then
        return
    end
    toolTipLabel:hide()

    -- font, colour and margins of the plain tooltip (TibiaTooltip style)
    local FONT = toolTipLabel:getFont()
    local TEXT_COLOR = toolTipLabel:getColor()
    local PADDING = g_tooltip.getBorderMargin()
    local MAX_TEXT = maxTextWidth()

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
        if size.width > MAX_TEXT then
            label:setWidth(MAX_TEXT)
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
        if left + size.width > MAX_TEXT then
            value:setWidth(MAX_TEXT - left)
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
    placeAtMouse(SpecialToolTipLabel)
end

function g_tooltip.hide()
    if toolTipLabel and not toolTipLabel:isDestroyed() then
        toolTipLabel:hide()
    end
    if shownWidget and not (SpecialToolTipLabel and SpecialToolTipLabel:isVisible()) then
        shownWidget = nil
    end
end

function g_tooltip.hideSpecial()
    if SpecialToolTipLabel and not SpecialToolTipLabel:isDestroyed() then
        SpecialToolTipLabel:hide()
    end
    if shownWidget and not (toolTipLabel and toolTipLabel:isVisible()) then
        shownWidget = nil
    end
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

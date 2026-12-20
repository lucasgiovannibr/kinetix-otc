-- small helpers: absolute placement, tables and a list that only creates the visible rows

function place(widget, x, y, width, height)
    widget:addAnchor(AnchorTop, 'parent', AnchorTop)
    widget:addAnchor(AnchorLeft, 'parent', AnchorLeft)
    widget:setMarginLeft(x)
    widget:setMarginTop(y)
    if width then
        widget:setWidth(width)
    end
    if height then
        widget:setHeight(height)
    end
    return widget
end

function create(style, parent, x, y, width, height)
    return place(g_ui.createWidget(style, parent), x, y, width, height)
end

function label(parent, x, y, text, width, style)
    local widget = create(style or 'SocialText', parent, x, y, width)
    if not width then
        widget:setTextAutoResize(true)
    end
    widget:setText(text)
    return widget
end

-- cuts with "..." what does not fit and keeps the whole text in the tooltip
function fitLabel(widget, text)
    widget:setText(text)
    if widget:getTextSize().width <= widget:getWidth() then
        widget:removeTooltip()
        widget:setPhantom(true)
        return
    end
    local length = #text
    while length > 0 and widget:getTextSize().width > widget:getWidth() do
        length = length - 1
        widget:setText(text:sub(1, length) .. '...')
    end
    widget:setPhantom(false)
    widget:setTooltip(text)
end

-- virtual list: rows = how many widgets exist, items can be any number
VirtualList = {}
VirtualList.__index = VirtualList

function VirtualList.new(parent, options)
    local self = setmetatable({ items = {}, rows = {}, offset = 0, options = options }, VirtualList)
    local barWidth = 12

    self.view = create('SocialClip', parent, options.x, options.y, options.width - barWidth, options.height)
    self.bar = create('VerticalQtScrollBar', parent, options.x + options.width - barWidth, options.y, barWidth,
        options.height)
    self.bar:setMargin(0)
    self.bar:setMarginLeft(options.x + options.width - barWidth)
    self.bar:setMarginTop(options.y)
    self.bar:setStep(1)
    self.bar:setIncrementStep(1)
    self.bar.pixelsScroll = false
    self.bar:setMinimum(0)
    self.bar:setMaximum(0)
    self.bar.onValueChange = function(_, value)
        self.offset = value
        self:render()
    end

    for i = 1, math.ceil(options.height / options.rowHeight) do
        local row = create(options.rowStyle, self.view, 0, (i - 1) * options.rowHeight, options.width - barWidth,
            options.rowHeight)
        self.rows[i] = row
    end

    self.view.onMouseWheel = function(_, _, wheel)
        self.bar:setValue(self.bar:getValue() + (wheel == MouseWheelUp and -1 or 1))
        return true
    end
    return self
end

function VirtualList:setItems(items, keepPosition)
    self.items = items
    local visible = math.floor(self.options.height / self.options.rowHeight)
    local maximum = math.max(0, #items - visible)
    self.offset = keepPosition and math.min(self.offset, maximum) or 0
    self.bar:setVisibleItems(visible)
    self.bar.virtualChilds = #items
    self.bar:setMaximum(maximum)
    self.bar:setValue(self.offset)
    self:render()
end

function VirtualList:render()
    for i, row in ipairs(self.rows) do
        local index = self.offset + i
        local item = self.items[index]
        row:setVisible(item ~= nil)
        if item then
            -- alternating colours of the table (SocialRow in styles.otui): the even items are "on"
            row:setOn(index % 2 == 0)
            row:setChecked(false)
            self.options.render(row, item, index)
        end
    end
end

-- sunken table with a header line; columns = { { x, width, title } }
function createTable(parent, x, y, width, height, columns, listOptions)
    local frame = create('SocialTable', parent, x, y, width, height)
    create('SocialHeader', frame, 1, 1, width - 2, 15)
    create('SocialHeaderLine', frame, 1, 16, width - 2, 1)
    for index, column in ipairs(columns) do
        label(frame, column.x + 3, 2, tr(column.title), column.width - 4)
        if index > 1 then
            create('SocialColumnLine', frame, column.x - 1, 1, 2, listOptions.fullColumns and height - 2 or 15)
        end
    end

    listOptions.x = 1
    listOptions.y = 17
    listOptions.width = width - 2
    listOptions.height = height - 18
    local list = VirtualList.new(frame, listOptions)

    -- column lines stay above the rows
    if listOptions.fullColumns then
        for index, column in ipairs(columns) do
            if index > 1 then
                create('SocialColumnLine', frame, column.x - 1, 17, 2, height - 18)
            end
        end
    end

    -- text shown over an empty table
    local empty = create('SocialEmpty', frame, 1, 17, width - 14, height - 18)
    return frame, list, empty
end

function radioRow(parent, y, entries, onSelect)
    local group = UIRadioGroup.create()
    local widgets, total, gap = {}, 0, 22
    for i, entry in ipairs(entries) do
        local widget = g_ui.createWidget('SocialRadio', parent)
        widget:setText(entry)
        widget:setWidth(widget:getTextSize().width + 18)
        widget.index = i
        widgets[i] = widget
        total = total + widget:getWidth() + (i > 1 and gap or 0)
    end

    local function layout()
        local width = 0
        for i, widget in ipairs(widgets) do
            widget:setWidth(widget:getTextSize().width + 18)
            width = width + widget:getWidth() + (i > 1 and gap or 0)
        end
        local x = math.floor((parent:getWidth() - width) / 2)
        for _, widget in ipairs(widgets) do
            place(widget, x, y)
            x = x + widget:getWidth() + gap
        end
    end

    for _, widget in ipairs(widgets) do
        group:addWidget(widget)
    end
    layout()
    group:selectWidget(widgets[1], true)
    group.onSelectionChange = function(_, widget)
        onSelect(widget.index)
    end

    return widgets, layout, group
end

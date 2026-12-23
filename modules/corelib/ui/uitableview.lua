-- TibiaTableView (data/styles/components/tableview.otui): the official table on top of UITable. The header row
-- and the data area (a TibiaScrollView, with its own bar) are children of the table; columns come from
-- setColumns, rows from addRow (UITable). One row is chosen at a time; its cells get the "checked" state for the
-- selected text colour.
UITableView = extends(UITable, 'UITableView')

function UITableView.create()
    local view = UITableView.internalCreate()
    -- UITable.create() fields
    view.headerRow = nil
    view.headerColumns = {}
    view.dataSpace = nil
    view.rows = {}
    view.columns = {}
    view.columnWidth = {}
    view.defaultColumnWidth = 80
    view.sortColumn = -1
    view.sortType = TABLE_SORTING_ASC
    view.autoSort = false
    view.headerVisible = true
    view.alternatingRowColors = true
    return view
end

function UITableView:onStyleApply(styleName, styleNode)
    signalcall(UIWidget.onStyleApply, self, styleName, styleNode)
    for name, value in pairs(styleNode) do
        if name == 'row-style' then
            self.rowBaseStyle = value
        elseif name == 'column-style' then
            self.columBaseStyle = value
        elseif name == 'header-column-style' then
            self.headerColumnBaseStyle = value
        elseif name == 'header-visible' then
            self:setHeaderVisible(value)
        elseif name == 'alternating-row-colors' then
            self.alternatingRowColors = value
        elseif name == 'row-height' then
            self.rowHeight = tonumber(value)
        elseif name == 'scroll-bar-as-needed' then
            self.scrollBarAsNeeded = value
        end
    end
end

function UITableView:onSetup()
    self.dataSpace = self:getChildById('data')
    self.headerRow = self:getChildById('header')
    self:setHeaderVisible(self.headerVisible)
end

function UITableView:setHeaderVisible(visible)
    self.headerVisible = visible
    local header = self:getChildById('header')
    local data = self:getChildById('data')
    if not header or not data then
        return
    end
    header:setVisible(visible)
    data:removeAnchor(AnchorTop)
    if visible then
        data:addAnchor(AnchorTop, 'header', AnchorBottom)
    else
        data:addAnchor(AnchorTop, 'parent', AnchorTop)
    end
end

-- columns: { { text = 'Date', width = 120, sortable = true, align = AlignRight, shortText = 'Dt.' }, ... }; shortText
-- is used when text does not fit the column; a column without width
-- takes what is left (the official last column usually fills the table)
function UITableView:setColumns(columns)
    local header = self:getChildById('header')
    header:destroyChildren()
    self.headerColumns = {}
    self.columnWidth = {}
    self.columnSpec = columns
    local fixed = 0
    for _, c in ipairs(columns) do
        fixed = fixed + (c.width or 0)
    end
    for colId, c in ipairs(columns) do
        local col = g_ui.createWidget(self.headerColumnBaseStyle or 'TibiaTableHeaderCell', header)
        col.colId = colId
        col.table = self
        col:setText(c.text or '')
        col.fullText = c.text or ''
        col.shortText = c.shortText
        UITableView.applyAlign(col, c.align)
        col:setEnabled(c.sortable == true)
        local last = colId == #columns
        col.columnSeparator:setVisible(not last and (c.text or '') ~= '')
        table.insert(self.headerColumns, col)
        table.insert(self.columnWidth, c.width or false)
    end
    self:updateColumnWidths()
end

-- official delegate: text marginNarrow (2) from the left, marginRelated (5) from the right
function UITableView.applyAlign(widget, align)
    if not align then
        return
    end
    widget:setTextAlign(align)
    if align == AlignRight then
        widget:setTextOffset({ x = -5, y = 0 })
    end
end

-- the width of each column; a column without width takes the room left in the rows (the bar is outside it)
function UITableView:getColumnWidth(colId)
    local width = self.columnWidth[colId]
    if width then
        return width
    end
    local data = self:getChildById('data')
    local room = data:getPaddingRect().width
    for i, w in ipairs(self.columnWidth) do
        if i ~= colId then
            room = room - (w or 0)
        end
    end
    return math.max(room, 0)
end

function UITableView:onLanguageChange(translate)
    if not self.headerColumns or #self.headerColumns == 0 then
        return
    end
    for _, col in ipairs(self.headerColumns) do
        col.fullText = translate(col.fullText) or col.fullText
        col.shortText = translate(col.shortText) or col.shortText
        col:setText(col.fullText)
    end
    self:updateColumnWidths()
end

function UITableView:updateColumnWidths()
    for colId, col in ipairs(self.headerColumns) do
        local width = self:getColumnWidth(colId)
        col:setWidth(width)
        -- a title that does not fit (a long translation) gives way to its short form
        if col.shortText then
            col:setText(col.fullText)
            if col:getTextSize().width > width - 7 then
                col:setText(col.shortText)
            end
        end
    end
    for _, row in ipairs(self.rows) do
        for colId, cell in ipairs(row:getChildren()) do
            if not (self.columnSpec and self.columnSpec[colId] and self.columnSpec[colId].width) then
                cell:setWidth(self:getColumnWidth(colId))
            end
        end
    end
end

-- verticalScrollBarPolicy ScrollBarAsNeeded: the bar, and the room it takes, only while the rows do not fit
function UITableView:updateScrollBar()
    local data = self:getChildById('data')
    local bar = data and data.ownScrollBarWidget
    if not self.scrollBarAsNeeded or not bar then
        return
    end
    local height = 0
    for _, row in ipairs(self.rows) do
        height = height + row:getHeight()
    end
    local hidden = height <= data:getHeight()
    if hidden == (data.ownScrollBarHidden == true) then
        return
    end
    data.ownScrollBarHidden = hidden
    data:setPaddingRight(data:getPaddingRight() + (hidden and -bar:getWidth() or bar:getWidth()))
    bar:setVisible(not hidden and data:isExplicitlyVisible())
    self:updateColumnWidths()
end

function UITableView:onGeometryChange()
    self:updateScrollBar()
    if self.headerColumns and #self.headerColumns > 0 then
        self:updateColumnWidths()
    end
end

-- data: { 'text', ... } or { { text = ..., style = ..., align = ... }, ... }
function UITableView:addRow(data, height)
    local cells = {}
    for colId, c in ipairs(data) do
        if type(c) ~= 'table' then
            c = { text = tostring(c) }
        end
        c.width = c.width or self:getColumnWidth(colId)
        cells[colId] = c
    end
    local row = UITable.addRow(self, cells, height or self.rowHeight)
    if not row then
        return nil
    end
    local count = #self.headerColumns
    for colId, cell in ipairs(row:getChildren()) do
        local spec = cells[colId]
        local column = self.columnSpec and self.columnSpec[colId]
        UITableView.applyAlign(cell, spec.align or (column and column.align))
        if spec.tooltip then
            cell:setTooltip(spec.tooltip)
        end
        if cell.columnSeparator then
            local column = self.headerColumns[colId]
            cell.columnSeparator:setVisible(self.headerVisible and count > 1 and colId < count
                and column ~= nil and column:getText() ~= '')
        end
    end
    row.onClick = function(widget)
        self:selectRow(widget)
    end
    self:updateScrollBar()
    return row
end

function UITableView:updateRows()
    UITable.updateRows(self)
end

function UITableView:clearData()
    UITable.clearData(self)
    self:updateScrollBar()
end

function UITableView:getSelectedRow()
    return self.selectedRow
end

-- the chosen row and its cells are "checked" (background and text colour of the official delegate)
function UITableView:selectRow(row)
    UITable.selectRow(self, row)
end

function UITableView:setSorting(colId, sortType)
    if not self.headerColumns[colId] then
        return
    end
    if sortType then
        self.sortType = sortType
    elseif self.sortColumn == colId then
        self.sortType = self.sortType == TABLE_SORTING_ASC and TABLE_SORTING_DESC or TABLE_SORTING_ASC
    else
        self.sortType = TABLE_SORTING_ASC
    end
    self.sortColumn = colId
    for id, col in ipairs(self.headerColumns) do
        local arrow = col.sortIndicator
        arrow:setVisible(id == colId)
        -- official: the arrow points down in descending order, up (turned 180) in ascending order
        arrow:setRotation(self.sortType == TABLE_SORTING_DESC and 0 or 180)
        arrow:setMarginTop(self.sortType == TABLE_SORTING_DESC and -1 or 0)
    end
    signalcall(self.onSortChange, self, colId, self.sortType)
end

function UITableView:scrollToTop()
    local data = self:getChildById('data')
    if data and data.verticalScrollBar then
        data.verticalScrollBar:setValue(0)
    end
end

-- a dimmed row draws its text in #808080 (TibiaTableCell "$on !checked"); the chosen row stays light
function UITableView:setRowDimmed(row, dimmed)
    for _, cell in ipairs(row:getChildren()) do
        cell:setOn(dimmed)
    end
end

-- Up/Down move the chosen row (rows hidden by a filter are skipped); the data area keeps it in view
function UITableView:moveSelection(step)
    local rows = self.rows
    local index = 0
    for i, row in ipairs(rows) do
        if row == self.selectedRow then
            index = i
            break
        end
    end
    local i = index + step
    while rows[i] do
        if rows[i]:isExplicitlyVisible() then
            rows[i]:focus()
            return true
        end
        i = i + step
    end
    return false
end

function UITableView:selectFirstRow()
    for _, row in ipairs(self.rows) do
        if row:isExplicitlyVisible() then -- isVisible() is false while the table is hidden
            self:selectRow(row)
            return row
        end
    end
    self:selectRow(nil)
    return nil
end

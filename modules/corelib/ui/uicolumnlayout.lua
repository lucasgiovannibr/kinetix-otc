-- @docclass
-- TibiaColumnLayout (data/styles/components/columnlayout.otui): a vertical stack whose height gives the height of
-- its parent (window or framed panel), as a QML ColumnLayout does. The stack itself is resized by the engine
-- (verticalBox with fit-children).
UIColumnLayout = extends(UIWidget, 'UIColumnLayout')

function UIColumnLayout.create()
    local widget = UIColumnLayout.internalCreate()
    widget.fitParentEnabled = false
    widget.fitParentExtra = 0
    return widget
end

function UIColumnLayout:onStyleApply(styleName, node)
    signalcall(UIWidget.onStyleApply, self, styleName, node)
    for name, value in pairs(node) do
        if name == 'fit-parent' then
            self.fitParentEnabled = value
        elseif name == 'fit-parent-extra' then
            self.fitParentExtra = tonumber(value) or 0
        end
    end
end

function UIColumnLayout:fitParent()
    local parent = self:getParent()
    if not self.fitParentEnabled or not parent then
        return
    end
    local height = self:getHeight() + parent:getPaddingTop() + parent:getPaddingBottom() + self.fitParentExtra
    if height ~= parent:getHeight() then
        parent:setHeight(height)
    end
end

function UIColumnLayout:onGeometryChange()
    self:fitParent()
end

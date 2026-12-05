-- @docclass
UIMiniWindowContainer = extends(UIWidget, 'UIMiniWindowContainer')

function UIMiniWindowContainer.create()
    local container = UIMiniWindowContainer.internalCreate()
    container.scheduledWidgets = {}
    container:setFocusable(false)
    container:setPhantom(true)
    return container
end

-- Makes the visible windows fit the height of the panel. "noRemoveChild" is the window that was just opened,
-- dropped or resized (default: the last one). Order: shrink that window down to its minimum, then shrink the
-- other resizable windows (from the bottom up), and only then close windows. Nothing is closed with
-- "shrinkOnly" (panel got smaller) or while noRemoveChild is still opening (its module may still set its
-- height; UIMiniWindow:open checks again right after and may move it to a panel with room).
function UIMiniWindowContainer:fitAll(noRemoveChild, shrinkOnly)
    if not self:isVisible() or self.ignoreFillAll or self.fitting then
        return
    end

    local children = self:getChildren()
    if not noRemoveChild then
        if #children == 0 then
            return
        end
        noRemoveChild = children[#children]
    end

    local sumHeight = 0
    for i = 1, #children do
        if children[i]:isVisible() then
            sumHeight = sumHeight + children[i]:getHeight()
        end
    end

    local selfHeight = self:getHeight() - (self:getPaddingTop() + self:getPaddingBottom())
    local excess = sumHeight - selfHeight
    if excess <= 0 then
        return
    end

    -- setHeight calls back here (onHeightChange -> fitOnParent)
    self.fitting = true

    local function shrink(child)
        if not child:isVisible() or not child.isResizeable or child:isOn() or not child:isResizeable() then
            return
        end
        local height = child:getHeight()
        local newHeight = math.max(child:getMinimumHeight(), height - excess)
        if newHeight < height then
            child:setHeight(newHeight)
            excess = excess - (height - newHeight)
        end
    end

    shrink(noRemoveChild)
    for i = #children, 1, -1 do
        if excess <= 0 then
            break
        end
        if children[i] ~= noRemoveChild then
            shrink(children[i])
        end
    end

    self.fitting = nil

    if excess <= 0 or shrinkOnly or noRemoveChild.opening then
        return
    end

    local removeChildren = {}

    -- try to remove no-save widget
    for i = #children, 1, -1 do
        if excess <= 0 then
            break
        end

        local child = children[i]
        if child ~= noRemoveChild and child:isVisible() and not child.save then
            excess = excess - child:getHeight()
            table.insert(removeChildren, child)
        end
    end

    -- try to remove save widget
    for i = #children, 1, -1 do
        if excess <= 0 then
            break
        end

        local child = children[i]
        if child ~= noRemoveChild and child:isVisible() and not table.find(removeChildren, child) then
            excess = excess - child:getHeight()
            table.insert(removeChildren, child)
        end
    end

    -- close widgets
    for i = 1, #removeChildren do
        removeChildren[i]:close()
    end
end

-- The panel got smaller (client window resized, main panel grew): shrink the windows, never close them.
function UIMiniWindowContainer:onGeometryChange(oldRect, newRect)
    if newRect.height >= oldRect.height or newRect.height < 100 or self.fitScheduled or not g_game.isOnline() then
        return
    end
    self.fitScheduled = true
    addEvent(function()
        self.fitScheduled = nil
        if not self:isDestroyed() then
            self:fitAll(nil, true)
        end
    end)
end

function UIMiniWindowContainer:fits(child, minContentHeight, maxContentHeight)
    if self.ignoreFillAll then
        return 0
    end

    local containerPanel = child:getChildById('contentsPanel')
    local indispensableHeight = containerPanel:getMarginTop() + containerPanel:getMarginBottom() +
        containerPanel:getPaddingTop() + containerPanel:getPaddingBottom()

    local totalHeight = 0
    local children = self:getChildren()
    for i = 1, #children do
        if children[i]:isVisible() then
            totalHeight = totalHeight + children[i]:getHeight()
        end
    end

    local available = self:getHeight() - (self:getPaddingTop() + self:getPaddingBottom()) - totalHeight

    if maxContentHeight > 0 and available >= (maxContentHeight + indispensableHeight) then
        return maxContentHeight + indispensableHeight
    elseif available >= (minContentHeight + indispensableHeight) then
        return available
    else
        return -1
    end
end

function UIMiniWindowContainer:onDrop(widget, mousePos)
    if (self.onlyPhantomDrop and not (widget.moveOnlyToMain)) or (widget.moveOnlyToMain and not (self.onlyPhantomDrop)) then
        return true
    end

    if widget.UIMiniWindowContainer then
        local oldParent = widget:getParent()
        if oldParent == self then
            return true
        end

        if oldParent then
            oldParent:removeChild(widget)
        end

        if widget.movedWidget then
            local index = self:getChildIndex(widget.movedWidget)
            self:insertChild(index + widget.movedIndex, widget)
        else
            self:addChild(widget)
        end

        if widget:getId() == "botWindow" and
            (widget:getParent():getId() == "gameLeftPanel" or widget:getParent():getId() == "gameLeftExtraPanel" or
                widget:getParent():getId() == "gameRightExtraPanel") then
            widget:getParent():setWidth(190)
        end
        self:fitAll(widget)
        return true
    end
end

function UIMiniWindowContainer:swapInsert(widget, index)
    local oldParent = widget:getParent()
    local oldIndex = self:getChildIndex(widget)

    if oldParent == self and oldIndex ~= index then
        local oldWidget = self:getChildByIndex(index)
        if oldWidget then
            self:removeChild(oldWidget)
            self:insertChild(oldIndex, oldWidget)
        end
        self:removeChild(widget)
        self:insertChild(index, widget)
    end
end

function UIMiniWindowContainer:scheduleInsert(widget, index)
    if index - 1 > self:getChildCount() then
        if self.scheduledWidgets[index] then
            pdebug('replacing scheduled widget id ' .. widget:getId())
        end
        self.scheduledWidgets[index] = widget
    else
        local oldParent = widget:getParent()
        if oldParent ~= self then
            if oldParent then
                oldParent:removeChild(widget)
            end
            self:insertChild(index, widget)
        end

        while true do
            local placed = false
            for nIndex, nWidget in pairs(self.scheduledWidgets) do
                if nIndex - 1 <= self:getChildCount() then
                    local nOldParent = nWidget:getParent()
                    if nOldParent ~= self then
                        if nOldParent then
                            nOldParent:removeChild(nWidget)
                        end
                        self:insertChild(nIndex, nWidget)
                    end
                    self.scheduledWidgets[nIndex] = nil
                    placed = true
                    break
                end
            end
            if not placed then
                break
            end
        end
    end
end

function UIMiniWindowContainer:order()
    local children = self:getChildren()
    for i = 1, #children do
        if not children[i].miniLoaded then
            return
        end
    end

    for i = 1, #children do
        if children[i].miniIndex then
            self:swapInsert(children[i], children[i].miniIndex)
        end
    end
end

function UIMiniWindowContainer:saveChildren()
    local children = self:getChildren()
    local ignoreIndex = 0
    for i = 1, #children do
        if children[i].save then
            children[i]:saveParentIndex(self:getId(), i - ignoreIndex)
        else
            ignoreIndex = ignoreIndex + 1
        end
    end
end

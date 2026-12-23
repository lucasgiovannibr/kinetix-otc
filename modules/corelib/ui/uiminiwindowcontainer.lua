-- @docclass
UIMiniWindowContainer = extends(UIWidget, 'UIMiniWindowContainer')

function UIMiniWindowContainer.create()
    local container = UIMiniWindowContainer.internalCreate()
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

    -- the windows restored at the login fitted when they were saved: never close one before all are in place
    if excess <= 0 or shrinkOnly or noRemoveChild.opening or UIMiniWindow.isRestoring() then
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

-- Puts a window being restored in its saved order. The windows are restored one by one, in the order of their modules,
-- and some of the saved ones may never come (a backpack that is closed now): the window goes before the first one with a
-- higher saved index, never waiting for the missing ones. Windows not restored yet count as the last ones.
function UIMiniWindowContainer:insertRestored(widget, index)
    local oldParent = widget:getParent()
    if oldParent then
        oldParent:removeChild(widget)
    end
    widget.miniIndex = index
    local position = self:getChildCount() + 1
    for i, child in ipairs(self:getChildren()) do
        local restored = child.isRestored and child:isRestored() and child.miniIndex
        if not restored or restored > index then
            position = i
            break
        end
    end
    self:insertChild(position, widget)
end

-- automatic: see UIMiniWindow:setSettings
function UIMiniWindowContainer:saveChildren(automatic)
    if not UIMiniWindow.isSessionActive() or (automatic and UIMiniWindow.isRestoring()) then
        return
    end
    local index = 0
    for _, child in ipairs(self:getChildren()) do
        if child.save and child:isRestored() then
            index = index + 1
            child:saveParentIndex(self:getId(), index, automatic)
        end
    end
end

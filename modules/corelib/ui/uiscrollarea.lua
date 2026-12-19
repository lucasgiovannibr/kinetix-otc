-- @docclass
UIScrollArea = extends(UIWidget, 'UIScrollArea')

-- public functions
function UIScrollArea.create()
    local scrollarea = UIScrollArea.internalCreate()
    scrollarea:setClipping(true)
    scrollarea.inverted = false
    scrollarea.alwaysScrollMaximum = false
    return scrollarea
end

function UIScrollArea:onStyleApply(styleName, styleNode)
    -- the class field hides the handlers connected to UIWidget (g_tooltip reads "tooltip" there)
    signalcall(UIWidget.onStyleApply, self, styleName, styleNode)
    local own = OwnScrollBar.readStyle(self, styleNode)
    for name, value in pairs(styleNode) do
        if name == 'vertical-scrollbar' and not own then
            addEvent(function()
                local parent = self:getParent()
                if parent then
                    self:setVerticalScrollBar(parent:getChildById(value))
                end
            end)
        elseif name == 'horizontal-scrollbar' then
            addEvent(function()
                local parent = self:getParent()
                if parent then
                    self:setHorizontalScrollBar(self:getParent():getChildById(value))
                end
            end)
        elseif name == 'inverted-scroll' then
            self:setInverted(value)
        elseif name == 'always-scroll-maximum' then
            self:setAlwaysScrollMaximum(value)
        end
    end
    OwnScrollBar.create(self)
end

function UIScrollArea:onVisibilityChange(visible)
    OwnScrollBar.onVisibilityChange(self, visible)
end

function UIScrollArea:onDestroy()
    OwnScrollBar.onDestroy(self)
end

-- TibiaScrollView (data/styles/components/scrollview.otui): with "scroll-bar: true" an area (UIScrollArea or a
-- multiline UITextEdit) makes its own vertical TibiaScrollBar, as the official TibiaScrollView: always shown, on
-- the inner right edge (inside the border), and the content keeps clear of it (padding-right + scrollBarWidth).
-- The bar is a sibling (a child would scroll with the content), created right after the area, so "prev" anchors
-- of the next widgets keep their meaning. It is made at the end of the first style apply (the area was just added
-- to its parent and is its last child); onSetup is not used because screens override it. Keys:
--   vertical-scrollbar: <id>      id of the bar (default <id>ScrollBar); Lua code finds it by that id
--   scroll-bar-step: N            its step
--   scroll-bar-margin: t r b      moves it off the area's edges (default: the border widths)
--   scroll-bar-style: <style>     another bar style (the bot's 8 px bar etc.)
--   scroll-bar-anchor: parent     anchored to the parent's edges instead (with scroll-bar-margin) and no padding:
--                                 the mini window frame, where the bar runs from the title bar down and the
--                                 modules move it by its margins
--   scroll-bar-as-needed: true    the bar, and its room, only while the content does not fit (ScrollBar.AsNeeded)
--   scroll-bar-hidden: true       made hidden and left so (the wheel still scrolls), no padding
OwnScrollBar = {}

local function parseMargin(value)
    local t, r, b = tostring(value):match('^%s*(%-?%d+)%s+(%-?%d+)%s+(%-?%d+)%s*$')
    if t then
        return { tonumber(t), tonumber(r), tonumber(b) }
    end
    local m = tonumber(value) or 0
    return { m, m, m }
end

-- returns true when the widget makes its own bar ("vertical-scrollbar" is then only the bar's id)
function OwnScrollBar.readStyle(self, styleNode)
    if styleNode['scroll-bar'] ~= nil then
        self.ownScrollBar = styleNode['scroll-bar']
    end
    if not self.ownScrollBar then
        return false
    end
    if styleNode['vertical-scrollbar'] ~= nil then
        self.ownScrollBarId = styleNode['vertical-scrollbar']
    end
    if styleNode['scroll-bar-style'] ~= nil then
        self.ownScrollBarStyle = styleNode['scroll-bar-style']
    end
    if styleNode['scroll-bar-step'] ~= nil then
        self.ownScrollBarStep = tonumber(styleNode['scroll-bar-step'])
    end
    if styleNode['scroll-bar-margin'] ~= nil then
        self.ownScrollBarMargin = parseMargin(styleNode['scroll-bar-margin'])
    end
    if styleNode['scroll-bar-anchor'] ~= nil then
        self.ownScrollBarAnchor = styleNode['scroll-bar-anchor']
    end
    if styleNode['scroll-bar-hidden'] ~= nil then
        self.ownScrollBarHidden = styleNode['scroll-bar-hidden']
    end
    if styleNode['scroll-bar-as-needed'] ~= nil then
        self.ownScrollBarAsNeeded = styleNode['scroll-bar-as-needed']
        if not self.ownScrollBarWidget then
            self.ownScrollBarHidden = self.ownScrollBarAsNeeded
        end
    end
    return true
end

function OwnScrollBar.create(self)
    if not self.ownScrollBar or self.ownScrollBarWidget or self.verticalScrollBar then
        return
    end
    local parent = self:getParent()
    if not parent then
        return
    end
    local bar = g_ui.createWidget(self.ownScrollBarStyle or 'TibiaVerticalScrollBar', parent)
    bar:setId(self.ownScrollBarId or (self:getId() .. 'ScrollBar'))
    parent:moveChildToIndex(bar, parent:getChildIndex(self) + 1)
    local toParent = self.ownScrollBarAnchor == 'parent'
    local id = toParent and 'parent' or self:getId()
    bar:addAnchor(AnchorTop, id, AnchorTop)
    bar:addAnchor(AnchorBottom, id, AnchorBottom)
    bar:addAnchor(AnchorRight, id, AnchorRight)
    local m = self.ownScrollBarMargin
    if not m then
        m = toParent and { 0, 0, 0 } or { self:getBorderTopWidth(), self:getBorderRightWidth(), self:getBorderBottomWidth() }
    end
    bar:setMarginTop(m[1])
    bar:setMarginRight(m[2])
    bar:setMarginBottom(m[3])
    if self.ownScrollBarStep then
        bar:setStep(self.ownScrollBarStep)
    end
    if not toParent and not self.ownScrollBarHidden then
        self:setPaddingRight(self:getPaddingRight() + bar:getWidth())
    end
    self.ownScrollBarWidget = bar
    bar:setVisible(not self.ownScrollBarHidden and self:isExplicitlyVisible())
    self:setVerticalScrollBar(bar)
end

-- as needed: shown when the content is higher than the area, hidden again when it fits beside the bar
function OwnScrollBar.updateNeeded(self, scrollHeight)
    local bar = self.ownScrollBarWidget
    if not self.ownScrollBarAsNeeded or not bar or bar:isDestroyed() then
        return
    end
    local hidden = scrollHeight <= 0
    if hidden == (self.ownScrollBarHidden == true) then
        return
    end
    self.ownScrollBarHidden = hidden
    self:setPaddingRight(self:getPaddingRight() + (hidden and -bar:getWidth() or bar:getWidth()))
    bar:setVisible(not hidden and self:isExplicitlyVisible())
end

function OwnScrollBar.onVisibilityChange(self, visible)
    local bar = self.ownScrollBarWidget
    if bar and not bar:isDestroyed() and not self.ownScrollBarHidden then
        bar:setVisible(visible)
    end
end

function OwnScrollBar.onDestroy(self)
    -- later: when the parent is being destroyed it is walking its children, and taking one out under it crashes;
    -- then the bar goes with the parent and is already destroyed here
    local bar = self.ownScrollBarWidget
    self.ownScrollBarWidget = nil
    if bar then
        addEvent(function()
            if not bar:isDestroyed() then
                bar:destroy()
            end
        end)
    end
end

function UIScrollArea:updateScrollBars()
    local scrollWidth = math.max(self:getChildrenRect().width - self:getPaddingRect().width, 0)
    local scrollHeight = math.max(self:getChildrenRect().height - self:getPaddingRect().height, 0)

    local scrollbar = self.verticalScrollBar
    if scrollbar then
        if self.inverted then
            scrollbar:setMinimum(-scrollHeight)
            scrollbar:setMaximum(0)
        else
            scrollbar:setMinimum(0)
            scrollbar:setMaximum(scrollHeight)
        end
    end

    local scrollbar = self.horizontalScrollBar
    if scrollbar then
        if self.inverted then
            scrollbar:setMinimum(-scrollWidth)
            scrollbar:setMaximum(0)
        else
            scrollbar:setMinimum(0)
            scrollbar:setMaximum(scrollWidth)
        end
    end

    if self.lastScrollWidth ~= scrollWidth then
        self:onScrollWidthChange()
    end
    if self.lastScrollHeight ~= scrollHeight then
        self:onScrollHeightChange()
    end

    self.lastScrollWidth = scrollWidth
    self.lastScrollHeight = scrollHeight
    OwnScrollBar.updateNeeded(self, scrollHeight)
end

-- TibiaScrollBar.qml l.12-16: stepSize = 20 / contentHeight, a step of 20 px for the arrows and the wheel. A bar
-- moving a scroll area counts pixels; when the screen did not give its own step, it takes $scrollbar-step.
local DEFAULT_PIXEL_STEP = 20

function UIScrollArea.getPixelStep()
    local style = g_ui.getStyle('TibiaScrollBarStep')
    local step = style and tonumber(style['&step'] or style.step)
    return step or DEFAULT_PIXEL_STEP
end

function UIScrollArea.usePixelStep(scrollbar)
    if not scrollbar or scrollbar.stepDefined then
        return
    end
    local step = UIScrollArea.getPixelStep()
    scrollbar.step = step
    if not scrollbar.incrementDefined then
        scrollbar.incrementValue = step
    end
end

function UIScrollArea:setVerticalScrollBar(scrollbar)
    self.verticalScrollBar = scrollbar
    UIScrollArea.usePixelStep(scrollbar)
    connect(self.verticalScrollBar, 'onValueChange', function(scrollbar, value)
        local virtualOffset = self:getVirtualOffset()
        virtualOffset.y = value
        self:setVirtualOffset(virtualOffset)
        signalcall(self.onScrollChange, self, virtualOffset)
    end)
    self:updateScrollBars()
end

function UIScrollArea:setHorizontalScrollBar(scrollbar)
    self.horizontalScrollBar = scrollbar
    UIScrollArea.usePixelStep(scrollbar)
    connect(self.horizontalScrollBar, 'onValueChange', function(scrollbar, value)
        local virtualOffset = self:getVirtualOffset()
        virtualOffset.x = value
        self:setVirtualOffset(virtualOffset)
        signalcall(self.onScrollChange, self, virtualOffset)
    end)
    self:updateScrollBars()
end

function UIScrollArea:setInverted(inverted)
    self.inverted = inverted
    self:updateScrollBars()
end

function UIScrollArea:setInvertedScroll(inverted)
    self:setInverted(inverted)
end

function UIScrollArea:setAlwaysScrollMaximum(value)
    self.alwaysScrollMaximum = value
end

function UIScrollArea:onLayoutUpdate()
    self:updateScrollBars()
end

function UIScrollArea:onMouseWheel(mousePos, mouseWheel)
    if self.verticalScrollBar then
        if not self.verticalScrollBar:isOn() then
            return false
        end
        if mouseWheel == MouseWheelUp then
            local minimum = self.verticalScrollBar:getMinimum()
            if self.verticalScrollBar:getValue() <= minimum then
                return false
            end
            self.verticalScrollBar:decrement()
        else
            local maximum = self.verticalScrollBar:getMaximum()
            if self.verticalScrollBar:getValue() >= maximum then
                return false
            end
            self.verticalScrollBar:increment()
        end
    elseif self.horizontalScrollBar then
        if not self.horizontalScrollBar:isOn() then
            return false
        end
        if mouseWheel == MouseWheelUp then
            local maximum = self.horizontalScrollBar:getMaximum()
            if self.horizontalScrollBar:getValue() >= maximum then
                return false
            end
            self.horizontalScrollBar:increment()
        else
            local minimum = self.horizontalScrollBar:getMinimum()
            if self.horizontalScrollBar:getValue() <= minimum then
                return false
            end
            self.horizontalScrollBar:decrement()
        end
    end
    return true
end

function UIScrollArea:ensureChildVisible(child)
    if child then
        local paddingRect = self:getPaddingRect()
        if self.verticalScrollBar then
            local deltaY = paddingRect.y - child:getY()
            if deltaY > 0 then
                self.verticalScrollBar:decrement(deltaY)
            end

            deltaY = (child:getY() + child:getHeight()) - (paddingRect.y + paddingRect.height)
            if deltaY > 0 then
                self.verticalScrollBar:increment(deltaY)
            end
        elseif self.horizontalScrollBar then
            local deltaX = paddingRect.x - child:getX()
            if deltaX > 0 then
                self.horizontalScrollBar:decrement(deltaX)
            end

            deltaX = (child:getX() + child:getWidth()) - (paddingRect.x + paddingRect.width)
            if deltaX > 0 then
                self.horizontalScrollBar:increment(deltaX)
            end
        end
    end
end

function UIScrollArea:onChildFocusChange(focusedChild, oldFocused, reason)
    if focusedChild and (reason == MouseFocusReason or reason == KeyboardFocusReason) then
        self:ensureChildVisible(focusedChild)
    end
end

function UIScrollArea:onScrollWidthChange()
    if self.alwaysScrollMaximum and self.horizontalScrollBar then
        self.horizontalScrollBar:setValue(self.horizontalScrollBar:getMaximum())
    end
end

function UIScrollArea:onScrollHeightChange()
    if self.alwaysScrollMaximum and self.verticalScrollBar then
        self.verticalScrollBar:setValue(self.verticalScrollBar:getMaximum())
    end
end

if not UIDialogStack then
    dofile 'uidialogstack'
end

-- @docclass
UIWindow = extends(UIWidget, 'UIWindow')

function UIWindow.create()
    local window = UIWindow.internalCreate()
    window:setTextAlign(AlignTopCenter)
    window:setDraggable(true)
    window:setAutoFocusPolicy(AutoFocusFirst)
    window.hotkeyBlock = false
    return window
end

function UIWindow:onKeyPress(keyCode, keyboardModifiers, autoRepeatTicks)
    if autoRepeatTicks > 0 then
        return false
    end
    if keyboardModifiers == KeyboardNoModifier then
        if keyCode == KeyEnter then
            signalcall(self.onEnter, self)
        elseif keyCode == KeyEscape then
            if TargetSelection.isActive() then
                return true
            end
            signalcall(self.onEscape, self)
        end
    end
end

function UIWindow:onFocusChange(focused)
    if focused then
        self:raise()
    end
end

-- TibiaDialog.qml l.266-285: the dialog moves only by its caption strip (mouseAreaDrag, height
-- dialogHeaderLineHeight 17). Windows whose style sets "&dragByHeader: true" (TibiaDialog and the NewWindow family in
-- data/styles) follow it; mini windows and the other legacy windows still move from any free spot.
local DEFAULT_HEADER_HEIGHT = 17
-- TibiaStyle.qml l.241-254: dialogMaxWidth/Height = clientMinWidth/Height - 2 * marginUnrelated
local DEFAULT_MAX_WIDTH = 1000
local DEFAULT_MAX_HEIGHT = 630

local function dialogLimits()
    local style = g_ui.getStyle('TibiaDialogLimits')
    return {
        header = style and tonumber(style['header-height']) or DEFAULT_HEADER_HEIGHT,
        width = style and tonumber(style['dialog-max-width']) or DEFAULT_MAX_WIDTH,
        height = style and tonumber(style['dialog-max-height']) or DEFAULT_MAX_HEIGHT
    }
end
UIWindow.getDialogLimits = dialogLimits

-- true when a press at mousePos may start moving the window
function UIWindow:canDragFrom(mousePos)
    if not self.dragByHeader then
        return true
    end
    return mousePos.y - self:getY() < dialogLimits().header
end

function UIWindow:onDragEnter(mousePos)
    -- the engine retries the drag on every move while the button is held: judge the point where it was pressed
    local pressedAt = self:isPressed() and self:getLastClickPosition() or mousePos
    if not self:canDragFrom(pressedAt) then
        return false
    end
    self:breakAnchors()
    self.movingReference = {
        x = mousePos.x - self:getX(),
        y = mousePos.y - self:getY()
    }
    return true
end

function UIWindow:onDragLeave(droppedWidget, mousePos)
    -- TODO: auto detect and reconnect anchors
end

function UIWindow:onDragMove(mousePos, mouseMoved)
    local pos = {
        x = mousePos.x - self.movingReference.x,
        y = mousePos.y - self.movingReference.y
    }
    self:setPosition(pos)
    self:bindRectToParent()
end

-- clipWidthToLimits / clipHeightToLimits of TibiaDialog.qml, only for windows whose style sets
-- "&limitToDialogMax: true" (off in TibiaDialog for now: the Market is 1000 x 645)
function UIWindow:onGeometryChange(newRect, oldRect)
    if not self.limitToDialogMax then
        return
    end
    local limits = dialogLimits()
    if newRect.width > limits.width then
        self:setWidth(limits.width)
    end
    if newRect.height > limits.height then
        self:setHeight(limits.height)
    end
end

function UIWindow:onDestroy()
    if self.hotkeyBlock then
        self.hotkeyBlock.release()
        self.hotkeyBlock = false
    end
end

-- only one dialog on the screen at a time
UIDialogStack.install(UIWindow)

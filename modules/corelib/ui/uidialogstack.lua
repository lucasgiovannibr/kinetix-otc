-- Stack of the open dialogs: only the one opened last is on the screen. Opening a dialog covers the others and closing
-- it brings back the one opened before it, like the official client (TDialogStackController: every dialog that is not
-- the last of the stack is made invisible, with no exception among its dialogs).
--
-- A style joins with "&dialogStack: true" (TibiaDialog, the message boxes); a window that must stay beside the others
-- (developer tools) leaves with "&dialogStack: false".
--
-- A covered window stays open for its module: isVisible() is still true, onVisibilityChange does not fire and the
-- packets keep updating it. It is only not drawn and takes no mouse or keyboard.
--
-- The state is kept in fields of the widget, not in tables keyed by it: the engine hands a new userdata on every read,
-- so a widget never matches as a table key.
--   dialogOrder           position in the stack, grows with each opening
--   dialogCoveredOpacity  opacity to give back, only while covered
UIDialogStack = {}

local dialogs = {} -- list of the windows that joined
local sequence = 0
local currentTop
local syncEvent
local syncing = false

-- a dialog drawn inside another one belongs to it
local function isInsideDialog(widget)
    local parent = widget:getParent()
    while parent do
        if parent.dialogOrder then
            return true
        end
        parent = parent:getParent()
    end
    return false
end

local function cover(widget)
    if not widget.dialogCoveredOpacity then
        local opacity = widget:getOpacity()
        UIWidget.setOpacity(widget, 0)
        widget.dialogCoveredOpacity = opacity
        widget:ungrabMouse()
        widget:ungrabKeyboard()
    end
    -- again on every sync: unlock() of another window enables all its siblings
    UIWidget.setEnabled(widget, false)
end

local function uncover(widget)
    local opacity = widget.dialogCoveredOpacity
    if opacity then
        widget.dialogCoveredOpacity = nil
        UIWidget.setEnabled(widget, true)
        UIWidget.setOpacity(widget, opacity)
    end
end

local function sync()
    syncEvent = nil
    local alive, open = {}, {}
    local top
    for _, widget in ipairs(dialogs) do
        if not widget:isDestroyed() then
            alive[#alive + 1] = widget
            if widget:isVisible() and not isInsideDialog(widget) then
                open[#open + 1] = widget
                if not top or widget.dialogOrder > top.dialogOrder then
                    top = widget
                end
            else
                uncover(widget)
            end
        end
    end
    dialogs = alive

    syncing = true
    for _, widget in ipairs(open) do
        if widget ~= top then
            cover(widget)
        end
    end
    if top then
        local wasCovered = top.dialogCoveredOpacity ~= nil
        uncover(top)
        -- a dialog alone on the screen keeps the focus its module gave (or did not give) it
        if wasCovered or (#open > 1 and top ~= currentTop) then
            top:raise()
            if top:isFocusable() then
                top:focus()
            end
        end
    end
    currentTop = top
    syncing = false
end

-- once per round of events: a module may open one window and close another in any order
local function schedule()
    if not syncEvent then
        syncEvent = addEvent(sync)
    end
end

local function open(widget)
    if not widget.dialogStack then
        return
    end
    if not widget.dialogOrder then
        dialogs[#dialogs + 1] = widget
    end
    sequence = sequence + 1
    widget.dialogOrder = sequence
    schedule()
end

-- true while another dialog hides this one
function UIDialogStack.isCovered(widget)
    return widget.dialogCoveredOpacity ~= nil
end

-- For the button or shortcut that opens and closes a window: a covered window comes to the front instead of being
-- closed out of sight. Returns true when it did. A page whose root is only the holder of its window counts too.
function UIDialogStack.bringToFront(widget)
    if not widget or widget:isDestroyed() or not widget:isVisible() then
        return false
    end
    if widget.dialogCoveredOpacity then
        open(widget)
        return true
    end
    if not widget.dialogStack then
        for _, child in ipairs(widget:getChildren()) do
            if child.dialogCoveredOpacity then
                open(child)
                return true
            end
        end
    end
    return false
end

-- the dialog on the screen, nil without any
function UIDialogStack.getTop()
    return currentTop and not currentTop:isDestroyed() and currentTop or nil
end

-- Adds the stack to a window class; call it after the methods of the class are defined.
function UIDialogStack.install(class)
    local create = class.create
    function class.create(...)
        local widget = create(...)
        -- the style (dialogStack, visible) is applied after the creation, and many modules hide the window right away
        addEvent(function()
            if not widget:isDestroyed() and not widget.dialogOrder and widget:isVisible() then
                open(widget)
            end
        end)
        return widget
    end

    function class:onVisibilityChange(visible)
        if visible then
            open(self)
        elseif self.dialogOrder then
            schedule()
        end
    end

    local onDestroy = class.onDestroy
    function class:onDestroy()
        onDestroy(self)
        if self.dialogOrder then
            schedule()
        end
    end

    -- some modules replace onDestroy of their window
    function class:destroy()
        if self.dialogOrder then
            schedule()
        end
        UIWidget.destroy(self)
    end

    -- a module that shows, raises or focuses a covered window wants it on the screen
    for _, name in ipairs({ 'show', 'raise', 'focus', 'setVisible' }) do
        class[name] = function(self, arg)
            if self.dialogCoveredOpacity and not syncing and arg ~= false then
                open(self)
            end
            if name == 'setVisible' then
                return UIWidget.setVisible(self, arg)
            end
            return UIWidget[name](self)
        end
    end

    -- enables every sibling, the covered windows included
    function class:unlock()
        UIWidget.unlock(self)
        schedule()
    end

    function class:setOpacity(opacity)
        if self.dialogCoveredOpacity then
            self.dialogCoveredOpacity = opacity
        else
            UIWidget.setOpacity(self, opacity)
        end
    end
end

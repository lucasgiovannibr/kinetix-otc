-- @docclass
UIButton = extends(UIWidget, 'UIButton')

function UIButton.create()
    local button = UIButton.internalCreate()
    button:setFocusable(false)
    button:setClickSound(2774)
    button.cursorPushed = false
    return button
end

function UIButton:onMouseRelease(pos, button)
    return self:isPressed()
end

function UIButton:onDestroy()
    -- Clean up cursor if it was pushed
    if self.cursorPushed then
        if modules.client_options and modules.client_options.getOption('nativeCursor') then
            g_window.restoreMouseCursor()
        else
            g_mouse.popCursor('pointerbutton')
        end
        self.cursorPushed = false
    end
end

function UIButton:onHoverChange(hovered)
    if not modules.client_options then
        UIWidget.onHoverChange(self, hovered)
        return
    end
    
    local nativeCursor = modules.client_options.getOption('nativeCursor')
    local animatedCursor = modules.client_options.getOption('showAnimatedCursor')
    
    -- Animated cursor mode - show pointer button on hover
    if animatedCursor and not nativeCursor then
        if hovered then
            -- Only push if we haven't already
            if not self.cursorPushed then
                g_mouse.pushCursor('pointerbutton')
                self.cursorPushed = true
            end
        else
            -- Only pop if we pushed
            if self.cursorPushed then
                g_mouse.popCursor('pointerbutton')
                self.cursorPushed = false
            end
        end
    elseif nativeCursor then
        -- Native cursor mode - use hand pointer
        if hovered then
            if not self.cursorPushed then
                g_window.setSystemCursor('hand')
                self.cursorPushed = true
            end
        else
            if self.cursorPushed then
                g_window.restoreMouseCursor()
                self.cursorPushed = false
            end
        end
    end
    -- When both are disabled, use default Tibia cursors (no animation)
    -- The cursor is already set to default, so we don't need to change it
    UIWidget.onHoverChange(self, hovered)
end

-- Tooltip of a disabled button. The engine gives no hover to disabled widgets, so the official screens put a Tooltip over
-- the button (enabled: !button.enabled); here it is a sibling area. A text disables the button and shows it; nil (or '')
-- enables the button again. The button must be placed by anchors (a layout would place the area too).
function UIButton:setDisabledReason(reason)
    local blocked = reason ~= nil and reason ~= ''
    self:setEnabled(not blocked)
    local area = self.disabledReasonArea
    if not area then
        if not blocked then
            return
        end
        area = g_ui.createWidget('UIWidget', self:getParent())
        area:setId(self:getId() .. 'DisabledReason')
        area:setFocusable(false)
        area:fill(self:getId())
        self.disabledReasonArea = area
    end
    area:setTooltip(reason or '')
    area:setVisible(blocked)
end

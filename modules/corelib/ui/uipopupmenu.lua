-- @docclass
UIPopupMenu = extends(UIWidget, 'UIPopupMenu')

local currentMenu

-- ContextMenuTemplate.qml / TibiaStyle.qml l.183-187: entrySpacingVertical 3 between the 16 px entries,
-- entryPartMargin 2 on both ends of an entry, minAfterEntrySpace 40 between the text and the shortcut
UIPopupMenu.ENTRY_SPACING = 3
UIPopupMenu.ENTRY_PART_MARGIN = 2
UIPopupMenu.MIN_AFTER_ENTRY_SPACE = 40

function UIPopupMenu.create()
    local menu = UIPopupMenu.internalCreate()
    local layout = UIVerticalLayout.create(menu)
    layout:setFitChildren(true)
    menu:setLayout(layout)
    menu.isGameMenu = false
    return menu
end

-- "entry-spacing" in the style (PopupMenu: $context-menu-entry-spacing-vertical) sets the room between the rows; the
-- combo box list has none. The class field hides the handlers connected to UIWidget (g_tooltip), so call them.
function UIPopupMenu:onStyleApply(styleName, styleNode)
    signalcall(UIWidget.onStyleApply, self, styleName, styleNode)
    if styleNode['entry-spacing'] ~= nil then
        local layout = self:getLayout()
        if layout then
            layout:setSpacing(tonumber(styleNode['entry-spacing']) or 0)
        end
    end
end

function UIPopupMenu:display(pos)
    -- don't display if not options was added
    if self:getChildCount() == 0 then
        self:destroy()
        return
    end

    if g_ui.isMouseGrabbed() then
        self:destroy()
        return
    end

    if currentMenu then
        currentMenu:destroy()
    end

    if pos == nil then
        pos = g_window.getMousePosition()
    end

    rootWidget:addChild(self)
    self:fitEntries()
    self:setPosition(self:getOpenPosition(pos))
    self:grabMouse()
    self:focus()
    -- self:grabKeyboard()
    currentMenu = self
end

-- entries declared in the .otui (not added by addOption/addCheckBox) do not widen the menu: measure them before it
-- opens, or the menu keeps the width of its style and the text passes the frame
function UIPopupMenu:fitEntries()
    local width = self:getWidth()
    local padding = self:getPaddingLeft() + self:getPaddingRight()
    for _, child in ipairs(self:getChildren()) do
        local text = child.getText and child:getText() or ''
        if text ~= '' then
            -- text, its offset and the official minAfterEntrySpace (40) and entryPartMargin (2) of the context menu
            local entry = child:getTextSize().width + child:getTextOffset().x + child:getMarginLeft() +
                child:getMarginRight() + UIPopupMenu.MIN_AFTER_ENTRY_SPACE + UIPopupMenu.ENTRY_PART_MARGIN
            local shortcut = child:getChildren()[1]
            if shortcut and shortcut.getText and shortcut:getText() ~= '' then
                entry = entry + shortcut:getTextSize().width
            end
            width = math.max(width, entry + padding)
        end
    end
    self:setWidth(width)
    -- the height is needed now to choose above or below the mouse
    local layout = self:getLayout()
    if layout then
        layout:update()
    end
end

-- the menu opens at the mouse, to its right and below it; without room on the right of the screen it opens to the
-- left of the mouse, without room below it opens upwards (and it never leaves the screen)
function UIPopupMenu:getOpenPosition(pos)
    local parent = self:getParent()
    local width, height = self:getWidth(), self:getHeight()
    local xmax = parent:getX() + parent:getWidth()
    local ymax = parent:getY() + parent:getHeight()
    local x, y = pos.x, pos.y
    if x + width > xmax then
        x = x - width
    end
    if y + height > ymax then
        y = y - height
    end
    x = math.max(parent:getX(), math.min(x, xmax - width))
    y = math.max(parent:getY(), math.min(y, ymax - height))
    return { x = x, y = y }
end

function UIPopupMenu:onGeometryChange(newRect, oldRect)
    local parent = self:getParent()
    if not parent then
        return
    end
    local ymax = parent:getY() + parent:getHeight()
    local xmax = parent:getX() + parent:getWidth()
    if ymax < newRect.y + newRect.height then
        local newy = ymax - newRect.height
        if newy > 0 and ymax > newy + newRect.height then
            self:setY(newy)
        end
    end
    if xmax < newRect.x + newRect.width then
        local newx = xmax - newRect.width
        if newx > 0 and xmax > newx + newRect.width then
            self:setX(newx)
        end
    end
    self:bindRectToParent()
end

-- shortcutStyle: another style for the text at the right end, as the blue "(Store)"
function UIPopupMenu:addOption(optionName, optionCallback, shortcut, disabled, shortcutStyle)
    local optionWidget = g_ui.createWidget(self:getStyleName() .. 'Button', self)
    optionWidget.onClick = function(widget)
        self:destroy()
        optionCallback(self:getPosition())
    end
    optionWidget:setText(optionName)
    local shortcutWidth = 0
    if shortcut then
        local shortcutLabel = g_ui.createWidget(shortcutStyle or self:getStyleName() .. 'ShortcutLabel', optionWidget)
        shortcutLabel:setText(shortcut)
        shortcutWidth = shortcutLabel:getTextSize().width
    end
    optionWidget:setEnabled(not disabled)
    -- ContextMenuTemplate.qml l.13-14, 64-102: the widest entry plus the frame (borderWidth 3 + 1 on each side),
    -- no fixed minimum
    self:setWidth(math.max(self:getWidth(), self:getEntryWidth(optionWidget, shortcutWidth)))
end

-- width of a row: entryPartMargin + [check box] + text (the text offset holds the left part) + minAfterEntrySpace +
-- shortcut + entryPartMargin, plus the padding of the frame
function UIPopupMenu:getEntryWidth(entry, shortcutWidth)
    return entry:getTextOffset().x + entry:getTextSize().width + entry:getMarginLeft() + entry:getMarginRight() +
        UIPopupMenu.MIN_AFTER_ENTRY_SPACE + (shortcutWidth or 0) + UIPopupMenu.ENTRY_PART_MARGIN +
        self:getPaddingLeft() + self:getPaddingRight()
end

function UIPopupMenu:addSeparator()
    -- the separator keeps entrySpacingVertical below it (ContextMenuTemplate.qml l.36-40)
    local style = g_ui.getStyle('TibiaContextMenuSeparator') and 'TibiaContextMenuSeparator' or 'HorizontalSeparator'
    return g_ui.createWidget(style, self)
end

function UIPopupMenu:addText(text)
    local optionWidget = g_ui.createWidget("PopupScrollMenuShortcutLabel", self)
    optionWidget:setText(text)
    local width = optionWidget:getTextSize().width + optionWidget:getMarginLeft() + optionWidget:getMarginRight() + 15
    self:setWidth(math.max(self:getWidth(), width))
end

-- shortcut: text at the right end of the entry, optionally in its own style
function UIPopupMenu:addCheckBox(text, checked, callback, shortcut, shortcutStyle)
    local checkBox = g_ui.createWidget(self:getStyleName() .. 'CheckBox', self)
    checkBox:setText(text)
    checkBox:setChecked(checked or false)
    checkBox.onClick = function()
        checkBox:setChecked(not checkBox:isChecked())
        self:destroy()
        callback(checkBox, checkBox:isChecked())
    end
    local shortcutWidth = 0
    if shortcut then
        local shortcutLabel = g_ui.createWidget(shortcutStyle or self:getStyleName() .. 'ShortcutLabel', checkBox)
        shortcutLabel:setText(shortcut)
        shortcutWidth = shortcutLabel:getTextSize().width
    end
    self:setWidth(math.max(self:getWidth(), self:getEntryWidth(checkBox, shortcutWidth)))
    return checkBox
end

function UIPopupMenu:setGameMenu(state)
    self.isGameMenu = state
end

function UIPopupMenu:onDestroy()
    if currentMenu == self then
        currentMenu = nil
    end
    self:ungrabMouse()
end

function UIPopupMenu:onMousePress(mousePos, mouseButton)
    -- clicks outside menu area destroys the menu
    if not self:containsPoint(mousePos) then
        self:destroy()
    end
    return true
end

function UIPopupMenu:onKeyPress(keyCode, keyboardModifiers)
    if keyCode == KeyEscape then
        self:destroy()
        return true
    end
    return false
end

-- close all menus when the window is resized
local function onRootGeometryUpdate()
    if currentMenu then
        currentMenu:destroy()
    end
end

local function onGameEnd()
    if currentMenu and currentMenu.isGameMenu then
        currentMenu:destroy()
    end
end

connect(rootWidget, {
    onGeometryChange = onRootGeometryUpdate
})
connect(g_game, {
    onGameEnd = onGameEnd
})

-- @docclass
UIMiniWindow = extends(UIWindow, 'UIMiniWindow')

function UIMiniWindow.create()
    local miniwindow = UIMiniWindow.internalCreate()
    miniwindow.UIMiniWindowContainer = true
    return miniwindow
end

-- TibiaSidebarWidget (data/styles/components/sidebarwidget.otui): the screen gives the header's title and icon by
-- style keys, as the official `caption` and `picSource`:
--   caption: <text>  (or !caption: tr('...'))     caption-icon: <image>     caption-icon-size: w h
--   caption-margin-right: N   room kept for the window's own header buttons (default 50; with header-buttons the
--                             room the declared buttons take)
--   header-buttons: <ids>     the window's own header buttons, left to right, or none (see layoutHeaderButtons)
-- The keys are read before the header children exist; each child applies them in its onSetup.
function UIMiniWindow:onStyleApply(styleName, styleNode)
    if styleNode['caption'] ~= nil then
        self.captionText = styleNode['caption']
    end
    -- the window's own text (not drawn) names it when there is no caption
    if styleNode['text'] ~= nil and styleNode['caption'] == nil and not self.captionText then
        self.captionText = styleNode['text']
    end
    if styleNode['caption-icon'] ~= nil then
        self.captionIcon = styleNode['caption-icon']
    end
    if styleNode['caption-icon-size'] ~= nil then
        self.captionIconSize = styleNode['caption-icon-size']
    end
    if styleNode['caption-margin-right'] ~= nil then
        self.captionMarginRight = tonumber(styleNode['caption-margin-right'])
        self.captionMarginRightExplicit = true
    end
    if styleNode['header-buttons'] ~= nil then
        local value = styleNode['header-buttons']
        local ids = {}
        if type(value) == 'table' then
            for _, id in ipairs(value) do
                table.insert(ids, tostring(id))
            end
        else
            -- "none": no button of its own
            for id in tostring(value):gmatch('[%w_]+') do
                if id ~= 'none' then
                    table.insert(ids, id)
                end
            end
        end
        -- the style comes again on every state change: only a new list shows the buttons again
        local key = table.concat(ids, ' ')
        if key ~= self.headerButtonsKey then
            self.headerButtonsKey = key
            self.headerButtons = ids
            self.headerButtonsShown = nil
        end
    end
    UIMiniWindow.applyCaption(self)
    UIMiniWindow.layoutHeaderButtons(self)
end

-- TibiaSidebarWidget.qml head line: [icon][caption] 4 [custom buttons, spacing 0] 4 [up][min/max][close], the
-- close button 3 px from the right border. The window declares its own buttons, left to right, with the style key
-- `header-buttons` (or setHeaderButtons); the frame buttons not declared are hidden, the declared ones are shown
-- once and laid out each time (a hidden one leaves no gap: setHeaderButtonVisible). The lock (an OTClient extra)
-- is a group of its own, 4 px apart. A window without the key keeps the old anchors (analysers, bot).
local HEADER_FRAME_BUTTONS = { 'additionalButton', 'contextMenuButton', 'toggleFilterButton', 'newWindowButton',
    'lockButton' }
local HEADER_OWN_GROUP = { lockButton = true }
local HEADER_BUTTON_SIZE = 12
local HEADER_SPACING = 4

function UIMiniWindow.layoutHeaderButtons(self)
    if not self or not self.headerButtons or not self.getChildById then
        return
    end
    local close = self:getChildById('closeButton')
    local minimize = self:getChildById('minimizeButton')
    if not close or not minimize then
        return
    end
    -- the frame's children are created after the window's style: wait for the last header button
    for _, id in ipairs(self.headerButtons) do
        if not self:getChildById(id) then
            return
        end
    end

    if not self.headerButtonsShown then
        local declared = {}
        for _, id in ipairs(self.headerButtons) do
            declared[id] = true
        end
        for _, id in ipairs(HEADER_FRAME_BUTTONS) do
            local button = self:getChildById(id)
            if button then
                button:setVisible(declared[id] == true)
            end
        end
        for _, id in ipairs(self.headerButtons) do
            self:getChildById(id):setVisible(true)
        end
        self.headerButtonsShown = true
    end

    -- right offset of the fixed group: close margin, close, minimize (touching: the right edge is inclusive, so
    -- margin 1 touches and margin 5 leaves the 4 px of the official spacing)
    local used = close:getMarginRight() + HEADER_BUTTON_SIZE * 2
    local anchor = minimize:getId()
    local group = 'fixed'
    for i = #self.headerButtons, 1, -1 do
        local id = self.headerButtons[i]
        local button = self:getChildById(id)
        if button:isExplicitlyVisible() then
            local buttonGroup = HEADER_OWN_GROUP[id] and id or 'custom'
            local gap = buttonGroup ~= group and HEADER_SPACING or 0
            button:breakAnchors()
            button:addAnchor(AnchorTop, anchor, AnchorTop)
            button:addAnchor(AnchorRight, anchor, AnchorLeft)
            button:setMarginTop(0)
            button:setMarginRight(gap + 1)
            used = used + gap + HEADER_BUTTON_SIZE
            anchor = id
            group = buttonGroup
        end
    end

    if not self.captionMarginRightExplicit then
        self.captionMarginRight = used + HEADER_SPACING
        UIMiniWindow.applyCaption(self)
    end
end

function UIMiniWindow:setHeaderButtons(ids)
    self.headerButtonsKey = table.concat(ids, ' ')
    self.headerButtons = ids
    self.headerButtonsShown = nil
    UIMiniWindow.layoutHeaderButtons(self)
end

-- shows or hides one of the declared header buttons and closes the gap (Battle: no secondary list in the party view)
function UIMiniWindow:setHeaderButtonVisible(id, visible)
    local button = self:getChildById(id)
    if button then
        button:setVisible(visible)
        UIMiniWindow.layoutHeaderButtons(self)
    end
end

-- the official `color` of a TibiaSidebarButton: 'verydarkgrey' (the component's) or 'blue' (Battle without Premium)
function UIMiniWindow.setHeaderButtonColor(button, color)
    local up = '/images/ui/buttons/button-' .. color .. '-up'
    local down = '/images/ui/buttons/button-' .. color .. '-down'
    button:mergeStyle({
        ['image-source'] = up,
        ['$pressed'] = { ['image-source'] = down },
        ['$checked'] = { ['image-source'] = down },
        ['$on'] = { ['image-source'] = down }
    })
end

-- elide of the official caption, by the real width; a translation too long gives way to its short form
function UIMiniWindow.fitCaption(self, title)
    local width = title:getWidth()
    if width <= 0 then
        title:setText(self.captionText)
    elseif title:setElidedText(self.captionText, width) and self.captionShort then
        title:setElidedText(self.captionShort, width)
    end
end

-- short (optional): the text shown when the first one does not fit
function UIMiniWindow:setCaption(text, short)
    self.captionText = text
    self.captionShort = short
    UIMiniWindow.applyCaption(self)
end

-- caption by its English text, e.g. setTranslatedCaption('Bestiary Tracker', 'Bestiary'). The short one is used only
-- when the client is translated: in English the official text ends in "..."
function UIMiniWindow:setTranslatedCaption(key, shortKey)
    local text = tr(key)
    UIMiniWindow.setCaption(self, text, text ~= key and shortKey and tr(shortKey) or nil)
    self.captionKeys = { key = key, shortKey = shortKey, text = text }
end

function UIMiniWindow:onLanguageChange(translate)
    local keys = self.captionKeys
    if keys and keys.text == self.captionText then
        UIMiniWindow.setTranslatedCaption(self, keys.key, keys.shortKey)
    else
        self.captionText = translate(self.captionText) or self.captionText
        self.captionShort = translate(self.captionShort) or self.captionShort
        UIMiniWindow.applyCaption(self)
    end
end

function UIMiniWindow.applyCaption(self)
    if not self or not self.getChildById then
        return
    end
    local title = self:getChildById('miniwindowTitle')
    if title and self.captionMarginRight then
        title:setMarginRight(self.captionMarginRight)
    end
    if title and self.captionText then
        UIMiniWindow.fitCaption(self, title)
        -- the width comes with the layout, after the buttons of the window are placed
        title.onGeometryChange = function() UIMiniWindow.fitCaption(self, title) end
    end
    local icon = self:getChildById('miniwindowIcon')
    if icon and self.captionIcon then
        icon:setImageSource(self.captionIcon)
        if self.captionIconSize then
            local w, h = tostring(self.captionIconSize):match('(%d+)%s+(%d+)')
            if w then
                icon:setSize({ width = tonumber(w), height = tonumber(h) })
            end
        end
    end
end

-- TibiaSidebarWidget.qml: a window that appears in a sidebar flashes a white 2 px frame,
-- 350 ms shown and 350 ms hidden, once (three times when asked to draw attention)
function UIMiniWindow:highlightFlash(loops)
    loops = loops or 1
    if self.flashEvent then
        removeEvent(self.flashEvent)
        self.flashEvent = nil
    end
    local frame = self:getChildById('highlightFrame')
    if not frame then
        frame = g_ui.createWidget('UIWidget', self)
        frame:setId('highlightFrame')
        frame:fill('parent')
        frame:setPhantom(true)
        frame:setFocusable(false)
        frame:setBorderWidth(2)
        frame:setBorderColor('#ffffff')
    end
    local step = 0
    local function tick()
        self.flashEvent = nil
        if self:isDestroyed() or frame:isDestroyed() then
            return
        end
        if step >= loops * 2 then
            frame:setVisible(false)
            return
        end
        frame:setVisible(step % 2 == 0)
        frame:raise()
        step = step + 1
        self.flashEvent = scheduleEvent(tick, 350)
    end
    tick()
end

function UIMiniWindow:open(dontSave)
    -- opened by the user (not restored at login): pick a side panel with room before showing
    if not dontSave and not self:isExplicitlyVisible() and modules.game_interface and
        modules.game_interface.placeMiniWindow then
        modules.game_interface.placeMiniWindow(self)
        -- the module usually sets the height right after open(): check again with the final height
        self.opening = true
        addEvent(function()
            self.opening = nil
            if not self:isDestroyed() and self:isExplicitlyVisible() then
                modules.game_interface.placeMiniWindow(self)
                self:fitOnParent()
            end
        end)
    end
    local appearing = not self:isExplicitlyVisible()
    self:setVisible(true)
    if not dontSave then
        self:setSettings({
            closed = false
        })
        self:saveParent()
        if appearing then
            self:highlightFlash()
            if g_sounds then
                g_sounds.playUiSoundById(ClientSounds.OpenDialogOrWidget)
            end
        end
    end
    signalcall(self.onOpen, self)
end

function UIMiniWindow:close(dontSave)
    if not self:isExplicitlyVisible() then
        return
    end
    self:setVisible(false)

    if not dontSave then
        self:setSettings({
            closed = true
        })
    end

    signalcall(self.onClose, self)
end

function UIMiniWindow:minimize(dontSave)
    self:setOn(true)
    self:getChildById('contentsPanel'):hide()
    self:getChildById('bottomResizeBorder'):hide()
    self:getChildById('minimizeButton'):setOn(true)
    self.maximizedHeight = self:getHeight()
    self:setHeight(self.minimizedHeight)

    -- Hide miniborder when minimizing
    local miniborder = self:recursiveGetChildById('miniborder')
    if miniborder then
        miniborder:setVisible(false)
    end

    if not dontSave then
        self:setSettings({
            minimized = true
        })
    end

    signalcall(self.onMinimize, self)
end

function UIMiniWindow:maximize(dontSave)
    self:setOn(false)
    self:getChildById('contentsPanel'):show()
    self:getChildById('bottomResizeBorder'):show()
    self:getChildById('minimizeButton'):setOn(false)
    -- TibiaSidebarWidget.qml: maximizing gives back the height the window had when it was minimized
    -- (maximizedHeight), not the last one saved for this window id
    self:setHeight(self.maximizedHeight or self:getSettings('height') or self:getHeight())

    -- Show miniborder when maximizing
    local miniborder = self:recursiveGetChildById('miniborder')
    if miniborder then
        miniborder:setVisible(true)
    end

    if not dontSave then
        self:setSettings({
            minimized = false
        })
    end

    local parent = self:getParent()
    if parent and parent:getClassName() == 'UIMiniWindowContainer' then
        parent:fitAll(self)
    end

    signalcall(self.onMaximize, self)
end

function UIMiniWindow:setup()
    self:getChildById('closeButton').onClick = function()
        self:close()
    end

    self:getChildById('minimizeButton').onClick = function()
        if self:isOn() then
            self:maximize()
        else
            self:minimize()
        end
    end

    local lockButton = self:getChildById('lockButton')
    if lockButton then
        lockButton.onClick = function()
            if lockButton:isOn() then
                self:unlock()
            else
                self:lock()
            end
        end
    end

    self:getChildById('miniwindowTopBar').onDoubleClick = function()
        if self:isOn() then
            self:maximize()
        else
            self:minimize()
        end
    end
end

-- Saved layout. Each character has its own, as the sidebars.json of the official client: the panel and the order of
-- every window, its height, minimized or not, open or not (CharMiniWindows of the settings).
-- A session goes from startSession (game start, or modules loaded again in game) to stopSession (before the game end or
-- the unload of the modules, which close and empty the windows). A window only saves after it was restored in the
-- current session; while the session is being restored, only what the player does is saved: the changes made by the
-- layout (a window shrunk because the others are not in place yet) would spoil the saved state.
local RESTORE_TIME = 3000
local session = 0
local sessionActive = false
local restoringEvent = nil

function UIMiniWindow.startSession()
    removeEvent(restoringEvent)
    session = session + 1
    sessionActive = true
    restoringEvent = scheduleEvent(function()
        restoringEvent = nil
        -- all in place: what does not fit (a smaller client window than when it was saved) shrinks now
        modules.game_interface.fitMiniWindows()
    end, RESTORE_TIME)
end

function UIMiniWindow.stopSession()
    removeEvent(restoringEvent)
    restoringEvent = nil
    sessionActive = false
end

function UIMiniWindow.isSessionActive()
    return sessionActive
end

function UIMiniWindow.isRestoring()
    return restoringEvent ~= nil
end

-- the window is in its place: from now on its changes are saved. For a window without setupOnStart (containers)
function UIMiniWindow:startSaving()
    self.restoredSession = session
end

function UIMiniWindow:isRestored()
    return self.restoredSession == session
end

-- saved state of a window of the character in game, nil when there is none
function UIMiniWindow.getSavedState(id)
    local char = g_game.getCharacterName()
    if not char or #char == 0 then
        return nil
    end
    local settings = g_settings.getNode('CharMiniWindows')
    return settings and settings[char] and settings[char][id] or nil
end

-- puts the window in the panel and position it was saved in; false when it has none or the panel is hidden
function UIMiniWindow:restorePlace(saved)
    local parent = saved.parentId and rootWidget:recursiveGetChildById(saved.parentId)
    if not parent or not parent:isVisible() then
        return false
    end
    if parent:getClassName() == 'UIMiniWindowContainer' then
        if not saved.index or not parent:isOn() then
            return false
        end
        parent:insertRestored(self, saved.index)
        return true
    elseif saved.position then
        self:setParent(parent, true)
        self:setPosition(topoint(saved.position))
        return true
    end
    return false
end

function UIMiniWindow:setupOnStart()
    local char = g_game.getCharacterName()
    if not char or #char == 0 then
        return
    end

    -- nothing is saved until the window is in place
    self.restoredSession = nil

    -- the state a window starts with, for a character that has nothing saved: without it the window would keep the
    -- state of the character that played before
    local first = not self.defaultState
    if first then
        local parent = self:getParent()
        self.defaultState = {
            visible = self:isExplicitlyVisible(),
            height = self:getHeight(),
            panel = parent and parent:getClassName() == 'UIMiniWindowContainer' and parent or nil
        }
    end

    local saved = UIMiniWindow.getSavedState(self:getId()) or {}
    if not self:restorePlace(saved) then
        self.miniIndex = nil
        local parent = self:getParent()
        local panel = self.defaultState.panel
        if not panel or panel:isDestroyed() or not panel:isOn() then
            panel = modules.game_interface.getRightPanel()
        end
        if not parent or parent:getClassName() == 'UIMiniWindowContainer' then
            if parent then
                parent:removeChild(self)
            end
            panel:addChild(self)
        end
    end

    if self:isOn() then
        self:maximize(true)
    end
    if self:isResizeable() then
        local height = saved.height or (not first and self.defaultState.height)
        if height then
            self:setHeight(height)
        end
    end
    if saved.minimized then
        -- the height set above is the one given back when the window is maximized
        self:minimize(true)
    end

    local lockButton = self:getChildById('lockButton')
    if lockButton and lockButton:isExplicitlyVisible() and saved.locked then
        self:lock(true)
    elseif lockButton and lockButton:isOn() then
        self:unlock(true)
    end

    local closed = saved.closed
    if closed == nil then
        closed = not self.defaultState.visible
    end
    if closed then
        self:close(true)
    else
        self:open(true)
    end

    self:startSaving()
    self:fitOnParent()

    if self:getId() == "botWindow" then
        local parent = self:getParent()
        local parentId = parent:getId()

        if parentId == "gameLeftPanel" or
            parentId == "gameLeftExtraPanel" or
            parentId == "gameRightExtraPanel" then
            if parent:isVisible() then
                parent:setWidth(190)
            end
        end
    end
end

function UIMiniWindow:onVisibilityChange(visible)
    UIWindow.onVisibilityChange(self, visible)
    self:fitOnParent()
end

function UIMiniWindow:onDragEnter(mousePos)
    local parent = self:getParent()
    if not parent then
        return false
    end

    if parent:getClassName() == 'UIMiniWindowContainer' then
        self.oldParentDrag = parent
        self.oldParentDragIndex = parent:getChildIndex(self)
        local containerParent = parent:getParent()
        parent:removeChild(self)
        containerParent:addChild(self)
        parent:saveChildren(true)
    end

    local oldPos = self:getPosition()
    self.movingReference = {
        x = mousePos.x - oldPos.x,
        y = mousePos.y - oldPos.y
    }
    self:setPosition(oldPos)
    self.free = true
    return true
end

function UIMiniWindow:onDragLeave(droppedWidget, mousePos)
    if self.movedWidget then
        self.setMovedChildMargin(self.movedOldMargin or 0)
        self.movedWidget = nil
        self.setMovedChildMargin = nil
        self.movedOldMargin = nil
        self.movedIndex = nil
    end

    self:saveParent(self:getParent())

    -- Note: It seems to prevent the minimap, inventory, and health widgets from moving off the interface panel.
    if self.moveOnlyToMain or droppedWidget and droppedWidget.onlyPhantomDrop then
        if not (droppedWidget) or (self.moveOnlyToMain and not (droppedWidget.onlyPhantomDrop)) or
            (not (self.moveOnlyToMain) and droppedWidget.onlyPhantomDrop) then
            local virtualParent = self:getParent()
            virtualParent:removeChild(self)
            self.oldParentDrag:insertChild(self.oldParentDragIndex, self)
            self.movedWidget = nil
        end
    end
    return true
end

function UIMiniWindow:onDragMove(mousePos, mouseMoved)
    local oldMousePosY = mousePos.y - mouseMoved.y
    local children = rootWidget:recursiveGetChildrenByMarginPos(mousePos)
    local overAnyWidget = false
    for i = 1, #children do
        local child = children[i]
        if child:getParent():getClassName() == 'UIMiniWindowContainer' then
            overAnyWidget = true

            local childCenterY = child:getY() + child:getHeight() / 2
            if child == self.movedWidget and mousePos.y < childCenterY and oldMousePosY < childCenterY then
                break
            end

            if self.movedWidget then
                self.setMovedChildMargin(self.movedOldMargin or 0)
                self.setMovedChildMargin = nil
            end

            if mousePos.y < childCenterY then
                self.movedOldMargin = child:getMarginTop()
                self.setMovedChildMargin = function(v)
                    child:setMarginTop(v)
                end
                self.movedIndex = 0
            else
                self.movedOldMargin = child:getMarginBottom()
                self.setMovedChildMargin = function(v)
                    child:setMarginBottom(v)
                end
                self.movedIndex = 1
            end

            self.movedWidget = child
            self.setMovedChildMargin(self:getHeight())
            break
        end
    end

    if not overAnyWidget and self.movedWidget then
        self.setMovedChildMargin(self.movedOldMargin or 0)
        self.movedWidget = nil
    end

    return UIWindow.onDragMove(self, mousePos, mouseMoved)
end

function UIMiniWindow:onMousePress()
    local parent = self:getParent()
    if not parent then
        return false
    end
    if parent:getClassName() ~= 'UIMiniWindowContainer' then
        self:raise()
        return true
    end
end

function UIMiniWindow:onFocusChange(focused)
    if not focused then
        return
    end
    local parent = self:getParent()
    if parent and parent:getClassName() ~= 'UIMiniWindowContainer' then
        self:raise()
    end
end

function UIMiniWindow:onHeightChange(height)
    if not self:isOn() then
        self:setSettings({
            height = height
        }, true)
    end
    self:fitOnParent()
end

function UIMiniWindow:getSettings(name)
    if not self.save then
        return nil
    end
    local saved = UIMiniWindow.getSavedState(self:getId())
    return saved and saved[name]
end

-- calls "change" with the saved state of this window and writes the settings
local function updateSavedState(self, change)
    local char = g_game.getCharacterName()
    if not char or #char == 0 then
        return
    end
    local settings = g_settings.getNode('CharMiniWindows') or {}
    settings[char] = settings[char] or {}
    local id = self:getId()
    settings[char][id] = settings[char][id] or {}
    change(settings[char], id)
    g_settings.setNode('CharMiniWindows', settings)
end

-- automatic: the change comes from the layout, not from the player
function UIMiniWindow:setSettings(data, automatic)
    if not self.save or not sessionActive or not self:isRestored() or (automatic and UIMiniWindow.isRestoring()) then
        return
    end
    updateSavedState(self, function(windows, id)
        for key, value in pairs(data) do
            windows[id][key] = value
        end
    end)
end

function UIMiniWindow:eraseSettings(data)
    if not self.save then
        return
    end
    updateSavedState(self, function(windows, id)
        for key, _ in pairs(data) do
            windows[id][key] = nil
        end
    end)
end

-- forgets the whole saved state of the window (a secondary battle list that was closed)
function UIMiniWindow:forgetSettings()
    updateSavedState(self, function(windows, id) windows[id] = nil end)
end

-- automatic: see setSettings
function UIMiniWindow:saveParent(parent, automatic)
    local parent = self:getParent()
    if parent then
        if parent:getClassName() == 'UIMiniWindowContainer' then
            parent:saveChildren(automatic)
        else
            self:saveParentPosition(parent:getId(), self:getPosition(), automatic)
        end
    end
end

function UIMiniWindow:saveParentPosition(parentId, position, automatic)
    self:setSettings({ parentId = parentId, position = pointtostring(position) }, automatic)
end

function UIMiniWindow:saveParentIndex(parentId, index, automatic)
    self:setSettings({ parentId = parentId, index = index }, automatic)
    self.miniIndex = index
end

function UIMiniWindow:disableResize()
    self:getChildById('bottomResizeBorder'):disable()
end

function UIMiniWindow:enableResize()
    self:getChildById('bottomResizeBorder'):enable()
end

function UIMiniWindow:fitOnParent()
    local parent = self:getParent()
    if self:isVisible() and parent and parent:getClassName() == 'UIMiniWindowContainer' then
        parent:fitAll(self)
    end
end

function UIMiniWindow:setParent(parent, dontsave)
    UIWidget.setParent(self, parent)
    if not dontsave then
        self:saveParent(parent, true)
    end
    self:fitOnParent()
end

function UIMiniWindow:setHeight(height)
    UIWidget.setHeight(self, height)
    signalcall(self.onHeightChange, self, height)
end

function UIMiniWindow:setContentHeight(height)
    local contentsPanel = self:getChildById('contentsPanel')
    local minHeight = contentsPanel:getMarginTop() + contentsPanel:getMarginBottom() + contentsPanel:getPaddingTop() +
        contentsPanel:getPaddingBottom()

    -- a minimized window keeps its header: the new size waits for the maximize (applyInitialContentHeight
    -- of TibiaSidebarWidget.qml)
    if self:isOn() then
        self.maximizedHeight = minHeight + height
        return
    end

    local resizeBorder = self:getChildById('bottomResizeBorder')
    resizeBorder:setParentSize(minHeight + height)
end

function UIMiniWindow:setContentMinimumHeight(height)
    local contentsPanel = self:getChildById('contentsPanel')
    local minHeight = contentsPanel:getMarginTop() + contentsPanel:getMarginBottom() + contentsPanel:getPaddingTop() +
        contentsPanel:getPaddingBottom()

    local resizeBorder = self:getChildById('bottomResizeBorder')
    resizeBorder:setMinimum(minHeight + height)
end

function UIMiniWindow:setContentMaximumHeight(height)
    local contentsPanel = self:getChildById('contentsPanel')
    local minHeight = contentsPanel:getMarginTop() + contentsPanel:getMarginBottom() + contentsPanel:getPaddingTop() +
        contentsPanel:getPaddingBottom()

    local resizeBorder = self:getChildById('bottomResizeBorder')
    resizeBorder:setMaximum(minHeight + height)
end

function UIMiniWindow:getMinimumHeight()
    local resizeBorder = self:getChildById('bottomResizeBorder')
    return resizeBorder:getMinimum()
end

function UIMiniWindow:getMaximumHeight()
    local resizeBorder = self:getChildById('bottomResizeBorder')
    return resizeBorder:getMaximum()
end

function UIMiniWindow:modifyMaximumHeight(height)
    local resizeBorder = self:getChildById('bottomResizeBorder')
    local newHeight = resizeBorder:getMaximum() + height
    local curHeight = self:getHeight()
    resizeBorder:setMaximum(newHeight)
    if newHeight < curHeight or newHeight - height == curHeight then
        self:setHeight(newHeight)
    end
end

function UIMiniWindow:isResizeable()
    local resizeBorder = self:getChildById('bottomResizeBorder')
    if not resizeBorder then
        return false
    end
    return resizeBorder:isExplicitlyVisible() and resizeBorder:isEnabled()
end

function UIMiniWindow:lock(dontSave)
    local lockButton = self:getChildById('lockButton')
    if lockButton then
        lockButton:setOn(true)
    end
    self:setDraggable(false)
    self:setBorderWidth(1)
    self:setBorderColor('#d33c3c')
    if not dontSave then
        self:setSettings({
            locked = true
        })
    end

    signalcall(self.onLockChange, self)
end

function UIMiniWindow:unlock(dontSave)
    local lockButton = self:getChildById('lockButton')
    if lockButton then
        lockButton:setOn(false)
    end
    self:setDraggable(true)
    self:setBorderWidth(0)
    if not dontSave then
        self:setSettings({
            locked = false
        })
    end
    signalcall(self.onLockChange, self)
end

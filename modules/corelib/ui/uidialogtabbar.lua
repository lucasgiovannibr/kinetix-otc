-- @docclass
-- TibiaDialogTabBar (data/styles/components/tabbar.otui): tab row at the top of a dialog, as the official
-- TibiaDialogTabBar of the 15.40 client. The tabs are checkable TibiaButton glued side by side inside a 1 px frame.
--   normal: the tabs share the inner width, the last one takes what is left over;
--   compact-style: square tabs with the icon only, the active one wider with its caption (active-tab-width, or the
--   rest of the bar with fill-with-current-tab); the free space shows background-dark.
-- Tabs come from the style (children TibiaDialogTab with tab-id, text, icon, @onSelect) or from bar:addTab.
-- A click asks for the tab: tab.onSelect(tab) and bar.onTabChange(bar, tabId) run, then the tab becomes active.
-- bar:setActiveTab(id) only shows it (the screen calls it when it changes page by itself).
UIDialogTabBar = extends(UIWidget, 'UIDialogTabBar')

-- official TibiaButton: icon at 1 + marginRelated (5) from the left edge, 1 px right and down while checked; the text is
-- centred inside leftPadding = textXOffset (+ pressedPadding 2 while checked)
local ICON_MARGIN = 6
local PRESSED_PADDING = 2
-- space kept between the icon and a caption that had to be moved away from it
local ICON_TEXT_GAP = 2

function UIDialogTabBar.create()
    local bar = UIDialogTabBar.internalCreate()
    bar:setFocusable(false)
    bar.tabs = {}
    bar.compactStyle = false
    bar.fillWithCurrentTab = false
    bar.activeTabWidth = 150
    bar.imageXOffset = 0
    -- official TibiaDialogTabBar.qml: buttonTextXOffset 15, buttonImageXOffset 0
    bar.textXOffset = 15
    return bar
end

function UIDialogTabBar:onStyleApply(styleName, node)
    for name, value in pairs(node) do
        if name == 'compact-style' then
            self.compactStyle = toboolean(value)
        elseif name == 'fill-with-current-tab' then
            self.fillWithCurrentTab = toboolean(value)
        elseif name == 'active-tab-width' then
            self.activeTabWidth = tonumber(value)
        elseif name == 'button-image-x-offset' then
            self.imageXOffset = tonumber(value)
        elseif name == 'button-text-x-offset' then
            self.textXOffset = tonumber(value)
        end
    end
    self:layoutTabs()
end

-- the style's TibiaDialogTab children exist only now
function UIDialogTabBar:onSetup()
    for _, child in ipairs(self:getChildren()) do
        if child.isDialogTab and not table.find(self.tabs, child) then
            self:registerTab(child)
        end
    end
    self:layoutTabs()
end

function UIDialogTabBar:registerTab(tab)
    tab.tabBar = self
    tab.tabId = tab.tabId or tab:getId()
    table.insert(self.tabs, tab)
    if tab:isChecked() then
        self.activeTabId = tab.tabId
    end
end

function UIDialogTabBar:addTab(tabId, caption, icon, options)
    options = options or {}
    local tab = g_ui.createWidget('TibiaDialogTab', self)
    tab:setId(tabId)
    tab.tabId = tabId
    tab:setCaption(caption)
    tab:setIcon(icon)
    if options.tooltip then
        tab:setTooltip(options.tooltip)
    end
    tab.onSelect = options.onSelect
    self:registerTab(tab)
    if options.disabled then
        self:setTabEnabled(tabId, false, options.disabledTooltip)
    end
    self:layoutTabs()
    return tab
end

function UIDialogTabBar:getTab(tabId)
    for _, tab in ipairs(self.tabs) do
        if tab.tabId == tabId then
            return tab
        end
    end
end

function UIDialogTabBar:getTabs()
    return self.tabs
end

function UIDialogTabBar:getActiveTab()
    return self.activeTabId
end

function UIDialogTabBar:setActiveTab(tabId)
    self.activeTabId = tabId
    for _, tab in ipairs(self.tabs) do
        tab:setChecked(tab.tabId == tabId)
    end
    self:layoutTabs()
end

-- a click (or the screen) asks for a tab: the screen is told, then the tab shows as active
function UIDialogTabBar:selectTab(tabId)
    local tab = self:getTab(tabId)
    if not tab or not tab.tabEnabled then
        return
    end
    if tabId ~= self.activeTabId then
        self:setActiveTab(tabId)
        if tab.onSelect then
            tab.onSelect(tab)
        end
        signalcall(self.onTabChange, self, tabId)
    end
end

-- official Shift+Tab / Tab of the bar
function UIDialogTabBar:selectNextTab(step)
    local count = #self.tabs
    if count == 0 then
        return
    end
    local index = 0
    for i, tab in ipairs(self.tabs) do
        if tab.tabId == self.activeTabId then
            index = i
        end
    end
    for _ = 1, count do
        index = (index + (step or 1) - 1) % count + 1
        if self.tabs[index].tabEnabled then
            self:selectTab(self.tabs[index].tabId)
            return
        end
    end
end

-- disabled tab: dither over it and its own tooltip, as the official disabledTooltip
function UIDialogTabBar:setTabEnabled(tabId, enabled, disabledTooltip)
    local tab = self:getTab(tabId)
    if not tab then
        return
    end
    tab.tabEnabled = enabled
    tab:setEnabled(enabled)
    local overlay = tab:getChildById('disabledOverlay')
    if overlay then
        overlay:setVisible(not enabled)
    end
    if not enabled and disabledTooltip then
        tab.enabledTooltip = tab.enabledTooltip or tab:getTooltip()
        tab:setTooltip(disabledTooltip)
    elseif enabled and tab.enabledTooltip then
        tab:setTooltip(tab.enabledTooltip)
        tab.enabledTooltip = nil
    end
end

-- official topRightIcon / topRightTooltip: a notice in the corner of the tab, without an icon it goes away
function UIDialogTabBar:setTabNotice(tabId, icon, tooltip)
    local tab = self:getTab(tabId)
    local notice = tab and tab:getChildById('notice')
    if not notice then
        return
    end
    notice:setVisible(icon ~= nil)
    if icon then
        notice:setImageSource(icon)
        notice:setTooltip(tooltip or '')
        -- it covers a corner of the tab: a click there still opens the tab
        notice.onClick = function() tab:onClick() end
    end
end

function UIDialogTabBar:layoutTabs()
    local tabs = self.tabs
    if not tabs or #tabs == 0 then
        return
    end
    local inner = self:getWidth() - self:getPaddingLeft() - self:getPaddingRight()
    local height = self:getHeight() - self:getPaddingTop() - self:getPaddingBottom()
    local count = #tabs
    -- official itemWidth / lastItemWidth: equal parts, the remainder to the last tab
    local itemWidth = math.floor(inner / count)
    local used = 0
    local previous
    for i, tab in ipairs(tabs) do
        local width
        if self.compactStyle then
            if tab.tabId == self.activeTabId then
                width = self.fillWithCurrentTab and (inner - (count - 1) * height) or self.activeTabWidth
            else
                width = height
            end
        else
            width = i == count and (inner - (count - 1) * itemWidth) or itemWidth
        end
        tab:breakAnchors()
        tab:addAnchor(AnchorTop, 'parent', AnchorTop)
        tab:addAnchor(AnchorBottom, 'parent', AnchorBottom)
        if previous then
            tab:addAnchor(AnchorLeft, previous:getId(), AnchorRight)
        else
            tab:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        end
        -- the engine hooks the inclusive right pixel of the previous tab (Rect::right), so margin 0 would draw this
        -- tab 1 px over it: every tab would lose its right edge and the row would end short of the filler
        tab:setMarginLeft(previous and 1 or 0)
        tab:setWidth(math.max(0, width))
        tab:updateLook()
        used = used + width
        previous = tab
    end
    local filler = self:getChildById('filler')
    if filler then
        filler:setVisible(self.compactStyle and used < inner)
        filler:setWidth(math.max(0, inner - used))
        filler:raise()
        for _, tab in ipairs(tabs) do
            tab:raise()
        end
    end
end

function UIDialogTabBar:onGeometryChange()
    self:layoutTabs()
end

-- the tab
UIDialogTab = extends(UIButton, 'UIDialogTab')

function UIDialogTab.create()
    local tab = UIDialogTab.internalCreate()
    tab:setFocusable(false)
    tab.isDialogTab = true
    tab.tabEnabled = true
    tab.caption = ''
    return tab
end

function UIDialogTab:onStyleApply(styleName, node)
    for name, value in pairs(node) do
        if name == 'tab-id' then
            self.tabId = value
        elseif name == 'text' then
            -- the caption shows only when the bar allows it (compact style: the active tab)
            self.caption = value
        elseif name == 'tab-icon' then
            -- not 'icon': that key also turns on the engine's own centred icon
            self.iconSource = value
        elseif name == 'text-offset' then
            self:applyTextShift()
        end
    end
end

function UIDialogTab:onSetup()
    if self.iconSource then
        self:setIcon(self.iconSource)
    end
    self:updateLook()
end

function UIDialogTab:setCaption(caption)
    self.caption = caption or ''
    self:updateLook()
end

function UIDialogTab:getCaption()
    return self.caption
end

function UIDialogTab:setIcon(source)
    self.iconSource = source
    local icon = self:getChildById('icon')
    if icon then
        icon:setImageSource(source or '')
        icon:setVisible(source ~= nil and source ~= '')
    end
    self:updateLook()
end

function UIDialogTab:updateLook()
    local bar = self.tabBar
    if not bar then
        return
    end
    local checked = self:isChecked()
    local showText = not bar.compactStyle or checked
    UIWidget.setText(self, showText and self.caption or '')
    -- official TibiaButton: leftPadding = textXOffset + pressedPadding, and the caption is centred in what is left.
    -- The engine draws the text over the whole widget, whatever the padding, so the same place is reached with half
    -- of that padding as horizontal text offset.
    local padding = bar.textXOffset + (checked and PRESSED_PADDING or 0)
    local shift = math.floor(padding / 2)
    local icon = self:getChildById('icon')
    local hasIcon = icon and icon:isVisible()
    -- a caption longer than the official English one (a translation) would run under the icon: it then starts right
    -- after the icon. A caption that fits stays where the official client draws it.
    if hasIcon and showText and self.caption ~= '' and not bar.compactStyle then
        local iconRight = ICON_MARGIN + bar.imageXOffset + (checked and 1 or 0) + icon:getWidth() + ICON_TEXT_GAP
        local centred = math.floor((self:getWidth() - self:getTextSize().width) / 2)
        if centred + shift < iconRight then
            shift = iconRight - centred
        end
    end
    self.textShift = math.max(0, shift)
    self:applyTextShift()
    if hasIcon then
        local left
        if bar.compactStyle and not checked then
            -- official tabButtonCompact: a plain TibiaButton, icon centred
            left = math.floor((self:getWidth() - icon:getWidth()) / 2)
        else
            left = ICON_MARGIN + bar.imageXOffset + (checked and 1 or 0)
        end
        icon:setMarginLeft(left)
        icon:setMarginTop(checked and 1 or 0)
    end
end

-- the states of the style set "text-offset: 0 <y>": the horizontal part is put back after each of them
function UIDialogTab:applyTextShift()
    local offset = self:getTextOffset()
    local shift = self.textShift or 0
    if offset.x ~= shift then
        self:setTextOffset({ x = shift, y = offset.y })
    end
end

function UIDialogTab:setText(text)
    self:setCaption(text)
end

function UIDialogTab:getText()
    return self.caption
end

function UIDialogTab:onClick()
    if self.tabBar then
        self.tabBar:selectTab(self.tabId)
    end
end

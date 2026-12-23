-- @docclass
UIComboBox = extends(UIWidget, 'UIComboBox')

function UIComboBox.create()
    local combobox = UIComboBox.internalCreate()
    combobox:setFocusable(false)
    combobox.options = {}
    combobox.currentIndex = -1
    combobox.mouseScroll = true
    combobox.menuScroll = false
    combobox.menuHeight = 100
    combobox.menuScrollStep = 0
    -- TibiaComboBox.qml l.11-16: popupMaxHeight 400 (style "popup-max-height": $combobox-popup-max-height)
    combobox.popupMaxHeight = 400
    return combobox
end

function UIComboBox:clear()
    return self:clearOptions()
end

function UIComboBox:clearOptions()
    self.options = {}
    self.currentIndex = -1
    self:clearText()
end

function UIComboBox:isOption(text)
    if not self.options then
        return false
    end
    for i, v in ipairs(self.options) do
        if v.text == text then
            return true
        end
    end
    return false
end

function UIComboBox:setOption(text, dontSignal)
    self:setCurrentOption(text, dontSignal)
end

function UIComboBox:setCurrentOption(text, dontSignal)
    if not self.options then
        return
    end
    for i, v in ipairs(self.options) do
        if v.text == text and self.currentIndex ~= i then
            self.currentIndex = i
            self:setText(text)
            if not dontSignal then
                signalcall(self.onOptionChange, self, text, v.data)
            end
            return
        end
    end
end

function UIComboBox:setCurrentOptionByData(data, dontSignal)
    if not self.options then
        return
    end
    for i, v in ipairs(self.options) do
        if v.data == data and self.currentIndex ~= i then
            self.currentIndex = i
            self:setText(v.text)
            if not dontSignal then
                signalcall(self.onOptionChange, self, v.text, v.data)
            end
            return
        end
    end
end

function UIComboBox:setCurrentIndex(index)
    if index >= 1 and index <= #self.options then
        local v = self.options[index]
        self.currentIndex = index
        self:setText(v.text)
        signalcall(self.onOptionChange, self, v.text, v.data)
    end
end

function UIComboBox:getCurrentOption()
    if table.haskey(self.options, self.currentIndex) then
        return self.options[self.currentIndex]
    end
end

function UIComboBox:addOption(text, data)
    table.insert(self.options, {
        text = text,
        data = data,
        key = trKey and trKey(text)
    })
    local index = #self.options
    if index == 1 then
        self:setCurrentOption(text)
    end
    return index
end

-- TibiaComboBox.qml isItemEnabled / itemTooltipText: an option can be shown disabled (grey, cannot be picked) and
-- carry its own tooltip in the list. index is the one addOption returned.
function UIComboBox:setOptionEnabled(index, enabled)
    local option = self.options[index]
    if option then
        option.disabled = not enabled
    end
end

function UIComboBox:isOptionEnabled(index)
    local option = self.options[index]
    return option ~= nil and not option.disabled
end

function UIComboBox:setOptionTooltip(index, text)
    local option = self.options[index]
    if option then
        option.tooltip = text
    end
end

function UIComboBox:getOptionTooltip(index)
    local option = self.options[index]
    return option and option.tooltip
end

function UIComboBox:setPopupMaxHeight(height)
    self.popupMaxHeight = height
end

function UIComboBox:getPopupMaxHeight()
    return self.popupMaxHeight
end

function UIComboBox:onLanguageChange(translate)
    for _, option in ipairs(self.options or {}) do
        option.text = option.key and tr(option.key) or translate(option.text) or option.text
        option.tooltip = translate(option.tooltip) or option.tooltip
    end
end

function UIComboBox:addOptionFromHtml(text, value)
    return self:addOption(text, value)
end

function UIComboBox:removeOption(text)
    for i, v in ipairs(self.options) do
        if v.text == text then
            table.remove(self.options, i)
            if self.currentIndex == i then
                self:setCurrentIndex(1)
            elseif self.currentIndex > i then
                self.currentIndex = self.currentIndex - 1
            end
            return
        end
    end
end

-- Estilo da lista: <estilo>PopupMenu, ou o do TibiaComboBox quando o estilo derivado nao tem o seu
-- (data/styles/components/combobox.otui).
local function popupStyle(self, suffix)
    local name = self:getStyleName() .. suffix
    if g_ui.getStyle(name) then
        return name
    end
    return 'TibiaComboBox' .. suffix
end

-- height of the list without a scroll bar: the items plus the padding of the list style
function UIComboBox:getPopupContentHeight()
    local itemStyle = g_ui.getStyle(popupStyle(self, 'PopupMenu') .. 'Button')
    local itemHeight = itemStyle and tonumber(itemStyle.height) or 17
    local listStyle = g_ui.getStyle(popupStyle(self, 'PopupMenu'))
    local padding = listStyle and tonumber(listStyle.padding) or 0
    return #self.options * itemHeight + 2 * padding
end

function UIComboBox:onMousePress(mousePos, mouseButton)
    local menu
    local maxHeight = tonumber(self.popupMaxHeight) or 0
    local tooTall = maxHeight > 0 and self:getPopupContentHeight() > maxHeight
    if self.menuScroll or tooTall then
        menu = g_ui.createWidget(popupStyle(self, 'PopupScrollMenu'))
        -- the screen's own menu-height wins when it asks for a scrolling list (capped by the maximum)
        if self.menuScroll then
            menu:setHeight(maxHeight > 0 and math.min(self.menuHeight, maxHeight) or self.menuHeight)
        else
            menu:setHeight(maxHeight)
        end
        if self.menuScrollStep > 0 then
            menu:setScrollbarStep(self.menuScrollStep)
        end
    else
        menu = g_ui.createWidget(popupStyle(self, 'PopupMenu'))
    end
    menu:setId(self:getId() .. 'PopupMenu')
    local list = menu.scrollArea or menu
    for i, v in ipairs(self.options) do
        menu:addOption(v.text, function()
            self:setCurrentOption(v.text)
        end)
        local entry = list:getLastChild()
        if entry then
            if v.disabled then
                entry:setEnabled(false)
            end
            if v.tooltip then
                entry:setTooltip(v.tooltip)
            end
        end
    end
    menu:setWidth(self:getWidth())
    menu:display({
        x = self:getX(),
        y = self:getY() + self:getHeight()
    })
    connect(menu, {
        onDestroy = function()
            self:setOn(false)
        end
    })
    self:setOn(true)
    return true
end

function UIComboBox:onMouseWheel(mousePos, direction)
    if not self.mouseScroll then
        return false
    end
    -- the wheel skips disabled options
    local step = direction == MouseWheelUp and -1 or 1
    local index = self.currentIndex + step
    while index >= 1 and index <= #self.options do
        if not self.options[index].disabled then
            self:setCurrentIndex(index)
            break
        end
        index = index + step
    end
    return true
end

function UIComboBox:onStyleApply(styleName, styleNode)
    -- the class field hides the handlers connected to UIWidget (g_tooltip reads "tooltip" there)
    signalcall(UIWidget.onStyleApply, self, styleName, styleNode)
    if styleNode.options then
        for k, option in pairs(styleNode.options) do
            self:addOption(option)
        end
    end

    if styleNode.data then
        for k, data in pairs(styleNode.data) do
            local option = self.options[k]
            if option then
                option.data = data
            end
        end
    end

    for name, value in pairs(styleNode) do
        if name == 'mouse-scroll' then
            self.mouseScroll = value
        elseif name == 'menu-scroll' then
            self.menuScroll = value
        elseif name == 'menu-height' then
            self.menuHeight = value
        elseif name == 'menu-scroll-step' then
            self.menuScrollStep = value
        elseif name == 'popup-max-height' then
            self.popupMaxHeight = tonumber(value)
        end
    end
end

function UIComboBox:setMouseScroll(scroll)
    self.mouseScroll = scroll
end

function UIComboBox:canMouseScroll()
    return self.mouseScroll
end

function UIComboBox:getCurrentIndex()
    return self.currentIndex
end

function UIComboBox:updateCurrentOption(newText)
    self.options[self.currentIndex].text = newText
    self:setText(newText)
end

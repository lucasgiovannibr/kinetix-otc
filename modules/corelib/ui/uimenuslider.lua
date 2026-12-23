-- @docclass
-- TibiaMenuSlider (data/styles/components/menuslider.otui): option line with a slider, as the official
-- TibiaMenuSlider. The widget is the text; the children are valueBar (TibiaSlider) and guiHelp.

UIMenuSlider = extends(UIWidget, 'UIMenuSlider')

local function toBool(value)
    return value == true or value == 'true'
end

function UIMenuSlider:onStyleApply(styleName, node)
    -- the class field hides the handlers connected to UIWidget (g_tooltip reads "tooltip" there)
    signalcall(UIWidget.onStyleApply, self, styleName, node)
    for name, value in pairs(node) do
        if name == 'slider-width' then
            self.sliderWidth = tonumber(value)
        elseif name == 'slider-margin-right' then
            self.sliderMarginRight = tonumber(value)
        elseif name == 'label' then
            self.label = value
        elseif name == 'unit-symbol' then
            self.unitSymbol = value
        elseif name == 'off-at-minimum' then
            self.offAtMinimum = toBool(value)
        elseif name == 'with-frame' then
            self.withFrame = toBool(value)
        elseif name == 'gui-help' then
            self.guiHelpText = value
        end
    end
end

-- the style is read before the children exist. A screen may set its own @onSetup (it replaces this one): the
-- slider still works, because its width comes from UIScrollBar:onSetup and its event from onSliderValueChange
function UIMenuSlider:onSetup()
    if self.withFrame then
        -- official withFrame: TibiaFrame1PixelDown of optionLineFrameHeight, contents marginRelated inside
        self:setImageSource('/images/ui/1pixel-down-frame')
        self:setImageBorder(1)
        self:setHeight(22)
    end
    self:setGuiHelp(self.guiHelpText)
    self:updateLabel()
end

-- called by the valueBar child (its @onValueChange in the style)
function UIMenuSlider:onSliderValueChange(value)
    self:updateLabel()
    signalcall(self.onValueChange, self, value)
end

function UIMenuSlider:getSlider()
    return self:getChildById('valueBar')
end

function UIMenuSlider:getValue()
    return self:getSlider():getValue()
end

function UIMenuSlider:setValue(value)
    self:getSlider():setValue(value)
end

function UIMenuSlider:setRange(minimum, maximum)
    local bar = self:getSlider()
    bar:setMinimum(minimum)
    bar:setMaximum(maximum)
end

function UIMenuSlider:setGuiHelp(text)
    self.guiHelpText = text
    local help = self:getChildById('guiHelp')
    if help then
        help:setTooltip(text or '')
        help:setVisible(text ~= nil and text ~= '')
    end
end

function UIMenuSlider:onLanguageChange(translate)
    self:setGuiHelp(translate(self.guiHelpText) or self.guiHelpText)
    if self.label then
        self.label = translate(self.label) or self.label
        self:updateLabel()
    end
end

-- official text: "<label> <value> <unitSymbol>", followed by the "(off)" marker at the minimum when offAtMinimum is set;
-- only with a label (screens that write the text themselves keep setText)
function UIMenuSlider:updateLabel()
    if not self.label then
        return
    end
    local bar = self:getSlider()
    local value = bar:getValue()
    local shown = tostring(value)
    if self.unitSymbol then
        shown = shown .. ' ' .. self.unitSymbol
    end
    if self.offAtMinimum and value == bar:getMinimum() then
        shown = shown .. ' ' .. tr('(off)')
    end
    self:setText(self.label .. ' ' .. shown)
end

-- @docclass
-- TibiaFrame1PixelDownWithGuiHelp and TibiaMenuOptionCheckBox (data/styles/components/frame.otui and
-- menuoptioncheckbox.otui): the "gui-help" style key fills the TibiaGuiHelp child and shows it, as the official
-- guiHelpText (the icon is visible only with text).

local function setGuiHelp(widget, text)
    widget.guiHelpText = text
    local help = widget:getChildById('guiHelp')
    if help then
        help:setTooltip(text or '')
        help:setVisible(text ~= nil and text ~= '')
    end
end

local function readGuiHelp(widget, node)
    for name, value in pairs(node) do
        if name == 'gui-help' then
            setGuiHelp(widget, value)
        end
    end
end

UIGuiHelpFrame = extends(UIWidget, 'UIGuiHelpFrame')

function UIGuiHelpFrame:setGuiHelp(text)
    setGuiHelp(self, text)
end

function UIGuiHelpFrame:onStyleApply(styleName, node)
    -- the class field hides the handlers connected to UIWidget (g_tooltip reads "tooltip" there)
    signalcall(UIWidget.onStyleApply, self, styleName, node)
    readGuiHelp(self, node)
end

function UIGuiHelpFrame:onLanguageChange(translate)
    setGuiHelp(self, translate(self.guiHelpText) or self.guiHelpText)
end

-- the style is read before the children exist
function UIGuiHelpFrame:onSetup()
    setGuiHelp(self, self.guiHelpText)
end

UIMenuOptionCheckBox = extends(UICheckBox, 'UIMenuOptionCheckBox')

function UIMenuOptionCheckBox:setGuiHelp(text)
    setGuiHelp(self, text)
end

function UIMenuOptionCheckBox:onStyleApply(styleName, node)
    signalcall(UIWidget.onStyleApply, self, styleName, node)
    readGuiHelp(self, node)
end

function UIMenuOptionCheckBox:onLanguageChange(translate)
    setGuiHelp(self, translate(self.guiHelpText) or self.guiHelpText)
end

function UIMenuOptionCheckBox:onSetup()
    setGuiHelp(self, self.guiHelpText)
end

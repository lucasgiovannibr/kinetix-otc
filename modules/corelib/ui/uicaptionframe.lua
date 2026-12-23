-- TibiaFrame2PixelUpFilledWithCaption e TibiaPanel2PixelUpFilledWithCaption (data/styles/components/frame.otui):
-- o titulo e o filho "title" (a faixa do cabecalho e desenhada por cima do texto do proprio widget). Para a
-- tela nao precisar saber disso, o texto da moldura vai para o titulo:
--   `text:`, `!text: tr(...)` ou `caption:` no estilo, e box:setText(...) / box:getText() no Lua.
UICaptionFrame = extends(UIWidget, 'UICaptionFrame')

function UICaptionFrame.create()
    return UICaptionFrame.internalCreate()
end

function UICaptionFrame:onStyleApply(styleName, styleNode)
    local text = styleNode['caption']
    if text == nil then
        text = styleNode['text']
    end
    if text ~= nil then
        self.captionText = text
        -- the frame's own text would be hidden under the header
        UIWidget.setText(self, '')
    end
    UICaptionFrame.applyCaption(self)
end

-- called by the title child once it exists (the frame's style is read before its children are made)
function UICaptionFrame.applyCaption(self)
    if not self or not self.getChildById then
        return
    end
    local title = self:getChildById('title')
    if not title then
        return
    end
    if self.captionText then
        title:setText(self.captionText)
    end
    -- the `parent` anchors use the area inside the padding: the header stays on the frame's edge
    title:setMarginTop(-self:getPaddingTop())
    title:setMarginLeft(-self:getPaddingLeft())
    title:setMarginRight(-self:getPaddingRight())
end

function UICaptionFrame:setText(text)
    self.captionText = text
    local title = self:getChildById('title')
    if title then
        title:setText(text)
    end
end

-- official elide ElideRight of the caption; maxWidth by default is the frame without the 3 px of each side
function UICaptionFrame:setElidedText(text, maxWidth)
    local title = self:getChildById('title')
    if not title then
        self:setText(text)
        return false
    end
    local cut = title:setElidedText(text, maxWidth or self:getWidth() - 6)
    self.captionText = title:getText()
    return cut
end

function UICaptionFrame:onLanguageChange(translate)
    local text = translate(self.captionText)
    if text then
        self.captionText = text
        UICaptionFrame.applyCaption(self)
    end
end

function UICaptionFrame:getText()
    local title = self:getChildById('title')
    if title then
        return title:getText()
    end
    return self.captionText or ''
end

-- an HTML page gives the frame its padding and size after it was set up: the header goes back to the edge then
function UICaptionFrame:onGeometryChange()
    UICaptionFrame.applyCaption(self)
end

-- @docclass
-- TibiaLinkText (data/styles/components/text.otui): a paragraph with the links of the official texts
-- (<a href='address'>label</a>). The label is drawn in the link colour and underlined (engine [text-event]), and a
-- click opens the address in the browser, as the official onLinkActivated -> Qt.openUrlExternally.
UILinkText = extends(UIWidget, 'UILinkText')

local LINK = "<a[^>]-href=['\"]([^'\"]+)['\"][^>]*>(.-)</a>"

local function linkColor()
    local style = g_ui.getStyle('TibiaLinkTextLink')
    return style and style.color
end

function UILinkText:setLinkedText(text)
    local urls, parts, pos = {}, {}, 1
    local color = linkColor()
    while true do
        local first, last, url, label = text:find(LINK, pos)
        if not first then
            break
        end
        parts[#parts + 1] = text:sub(pos, first - 1)
        parts[#parts + 1] = string.format('{[text-event]%s[/text-event], %s}', label, color)
        urls[label] = url
        pos = last + 1
    end
    parts[#parts + 1] = text:sub(pos)
    self.linkUrls = urls
    self:setColoredText(table.concat(parts))
    self:setEventListener(EVENT_TEXT_CLICK)
end

-- the address of a label of the text (nil when it is not a link)
function UILinkText:getLinkUrl(label)
    return self.linkUrls and self.linkUrls[label]
end

function UILinkText:onTextClick(label)
    local url = self:getLinkUrl(label)
    if url then
        self.linkClicked = true
        g_platform.openUrl(url)
    end
end

-- true once after a click that opened a link: a row that toggles its box on a click of the text skips that click
function UILinkText:consumeLinkClick()
    local clicked = self.linkClicked == true
    self.linkClicked = nil
    return clicked
end

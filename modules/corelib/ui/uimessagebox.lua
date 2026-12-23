if not UIMiniWindow then
    dofile 'uiminiwindow'
end

-- @docclass
UIMessageBox = extends(UIMiniWindow, 'UIMessageBox')

-- messagebox cannot be created from otui files
function UIMessageBox.create(title, okCallback, cancelCallback)
    local calendar = UIMessageBox.internalCreate()
    return calendar
end

-- Inline images of the official texts (<img src='...'>, e.g. weapon_proficiency_confirm_modify): each becomes a gap of
-- spaces in the text and an image drawn over it. Lines are the ones of the text (\n); a line broken by the width is not
-- followed, so keep such texts short.
local INLINE_IMAGE = "<img src='([^']+)'%s*/?>"
local SENTINEL = '\1'

local function measureText(font, text)
    local probe = g_ui.createWidget('UIWidget', rootWidget)
    probe:hide()
    probe:setFont(font)
    probe:setText(text)
    local width = text == '' and 0 or probe:getTextSize().width
    probe:destroy()
    return width
end

local function extractInlineImages(message)
    local images = {}
    message = message:gsub(INLINE_IMAGE, function(source)
        images[#images + 1] = source
        return SENTINEL
    end)
    return message, images
end

local function addInlineImages(content, marked, images)
    if #images == 0 then
        return marked
    end
    local font = content:getFont()
    local spaceWidth = math.max(1, measureText(font, ' '))
    local widgets, gaps = {}, {}
    for i, source in ipairs(images) do
        local image = g_ui.createWidget('UIWidget', content)
        image:setPhantom(true)
        image:setImageAutoResize(true)
        image:setImageSource(source)
        widgets[i] = image
        gaps[i] = string.rep(' ', math.ceil((image:getWidth() + 2) / spaceWidth))
    end
    local index = 0
    local text = marked:gsub(SENTINEL, function()
        index = index + 1
        return gaps[index]
    end)
    content.inlineImages = { marked = marked, gaps = gaps, widgets = widgets, font = font, spaceWidth = spaceWidth }
    return text
end

-- places the images over their gaps; called once the content has its final size
local function placeInlineImages(content)
    local info = content.inlineImages
    if not info then
        return
    end
    local lines = {}
    for line in (info.marked .. '\n'):gmatch('(.-)\n') do
        lines[#lines + 1] = line
    end
    local lineHeight = content:getTextSize().height / math.max(1, #lines)
    local index = 0
    for lineIndex, line in ipairs(lines) do
        local prefix, pos = '', 1
        while true do
            local at = line:find(SENTINEL, pos, true)
            if not at then
                break
            end
            index = index + 1
            prefix = prefix .. line:sub(pos, at - 1)
            local image, gap = info.widgets[index], info.gaps[index]
            image:addAnchor(AnchorLeft, 'parent', AnchorLeft)
            image:addAnchor(AnchorTop, 'parent', AnchorTop)
            image:setMarginLeft(measureText(info.font, prefix) + math.floor((#gap * info.spaceWidth - image:getWidth()) / 2))
            image:setMarginTop(math.floor((lineIndex - 1) * lineHeight + (lineHeight - image:getHeight()) / 2))
            prefix = prefix .. gap
            pos = at + 1
        end
    end
end

-- text with inline images in a label "width" wide: the lines are broken here, so the images follow them
function UIMessageBox.setImageText(label, message, width)
    label:setTextWrap(false)
    local marked, images = extractInlineImages(message)
    addInlineImages(label, marked, images)
    local info = label.inlineImages
    local font, index = label:getFont(), 0
    local lines, shown = { '' }, { '' }
    for word in marked:gmatch('%S+') do
        local drawn = word:gsub(SENTINEL, function()
            index = index + 1
            return info.gaps[index]
        end)
        local last = #lines
        local first = lines[last] == ''
        if not first and measureText(font, shown[last] .. ' ' .. drawn) > width then
            last, first = last + 1, true
            lines[last], shown[last] = '', ''
        end
        lines[last] = lines[last] .. (first and '' or ' ') .. word
        shown[last] = shown[last] .. (first and '' or ' ') .. drawn
    end
    if info then
        info.marked = table.concat(lines, '\n')
    end
    label:setText(table.concat(shown, '\n'))
    label:setWidth(width)
    label:resizeToText()
    placeInlineImages(label)
end

-- buttons: { text, callback } from left to right, as in the official client (TibiaMessageDialog.qml): the action first,
-- Cancel or No last
function UIMessageBox.display(title, message, buttons, onEnterCallback, onEscapeCallback)
    local rootWidth = rootWidget and rootWidget:getWidth() or 956
    local rootHeight = rootWidget and rootWidget:getHeight() or 656
    -- TibiaMessageDialog.qml: at least implicitWidth (300), at most 0.75 of clientMinWidth (1020)
    local staticSizes = {
        width = {
            max = math.min(765, math.max(300, rootWidth - 40)),
            min = 300
        },
        height = {
            min = 56,
            max = math.min(616, math.max(120, rootHeight - 40))
        }
    }
    local horizontalPadding = 32
    local maxContentWidth = staticSizes.width.max - horizontalPadding
    local currentSizes = {
        width = 0,
        height = 0
    }

    local messageBox = g_ui.createWidget('MessageBoxWindow', rootWidget)
    messageBox.title = messageBox:getChildById('title')
    messageBox.title:setText(title)

    messageBox.content = messageBox:getChildById('content')
    messageBox.content:setTextWrap(true)
    messageBox.content:setWidth(maxContentWidth)
    local marked, images = extractInlineImages(message)
    messageBox.content:setText(addInlineImages(messageBox.content, marked, images))
    messageBox.content:resizeToText()
    currentSizes.width = currentSizes.width + math.min(maxContentWidth, math.max(messageBox.content:getWidth(), messageBox.content:getTextSize().width)) + horizontalPadding
    currentSizes.height = currentSizes.height + messageBox.content:getHeight() + 20

    messageBox.holder = messageBox:getChildById('holder')

    currentSizes.height = currentSizes.height + 22
    for i = 1, #buttons do
        local button = messageBox:addButton(buttons[i].text, buttons[i].callback)
        button:addAnchor(AnchorTop, 'parent', AnchorTop)
        if i == #buttons then
            button:addAnchor(AnchorRight, 'parent', AnchorRight)
            currentSizes.height = currentSizes.height + button:getHeight() + 22
        else
            button:addAnchor(AnchorRight, 'next', AnchorLeft)
            button:setMarginRight(10)
        end
    end

    local finalWidth = math.min(staticSizes.width.max, math.max(staticSizes.width.min, currentSizes.width))
    messageBox:setWidth(finalWidth)
    messageBox.content:setWidth(finalWidth - horizontalPadding)
    messageBox.content:resizeToText()
    placeInlineImages(messageBox.content)

    currentSizes.height = messageBox.content:getHeight() + 20 + 22
    if #buttons > 0 then
        currentSizes.height = currentSizes.height + 42
    end
    messageBox:setHeight(math.min(staticSizes.height.max, math.max(staticSizes.height.min, currentSizes.height)))

    if onEnterCallback then
        connect(messageBox, {
            onEnter = onEnterCallback
        })
    end
    if onEscapeCallback then
        connect(messageBox, {
            onEscape = onEscapeCallback
        })
    end

    return messageBox
end

function alert(msg)
    displayInfoBox("Alert", msg)
end

function displayInfoBox(title, message)
    local messageBox
    local defaultCallback = function()
        messageBox:ok()
    end
    messageBox = UIMessageBox.display(title, message, { {
        text = tr('Ok'),
        callback = defaultCallback
    } }, defaultCallback, defaultCallback)
    return messageBox
end

function displayErrorBox(title, message)
    local messageBox
    local defaultCallback = function()
        messageBox:ok()
    end
    messageBox = UIMessageBox.display(title, message, { {
        text = tr('Ok'),
        callback = defaultCallback
    } }, defaultCallback, defaultCallback)
    return messageBox
end

function displayCancelBox(title, message)
    local messageBox
    local defaultCallback = function()
        messageBox:cancel()
    end
    messageBox = UIMessageBox.display(title, message, { {
        text = tr('Cancel'),
        callback = defaultCallback
    } }, defaultCallback, defaultCallback)
    return messageBox
end

function displayGeneralBox(title, message, buttons, onEnterCallback, onEscapeCallback)
    return UIMessageBox.display(title, message, buttons, onEnterCallback, onEscapeCallback)
end

function displayGeneralSHOPBox(title, message, description, buttons, onEnterCallback, onEscapeCallback)
    return UIMessageBox.displaySHOP(title, message, description, buttons, onEnterCallback, onEscapeCallback)
end

function UIMessageBox:addButton(text, callback)
    local holder = self:getChildById('holder')
    local button = g_ui.createWidget('QtButton', holder)
    button:setWidth(math.max(48, 10 + (string.len(text) * 8)))
    button:setHeight(20)
    button:setText(text)
    connect(button, {
        onClick = callback
    })
    return button
end

function UIMessageBox:ok()
    signalcall(self.onOk, self)
    self.onOk = nil
    self:destroy()
end

function UIMessageBox:cancel()
    signalcall(self.onCancel, self)
    self.onCancel = nil
    self:destroy()
end

function UIMessageBox.displaySHOP(title, message, description, buttons, onEnterCallback, onEscapeCallback)
    local staticSizes = {
        width = {
            max = 390,
            min = 390
        },
        height = {
            min = 200,
            max = 200
        }
    }
    local currentSizes = {
        width = 0,
        height = 0
    }

    local messageBox = g_ui.createWidget('MessageBoxShopWindow', rootWidget)
    messageBox.title = messageBox:getChildById('title')
    messageBox.title:setText(title)
    messageBox.title:setTextAutoResize(true)

    messageBox.content = messageBox:getChildById('content')
    messageBox.content:setText(message)
    messageBox.content:setTextAutoResize(true)
    messageBox.content:setTextWrap(true)
    messageBox.content:setTextAlign(AlignCenter)

    messageBox.additionalLabel:setText(description)
    messageBox.additionalLabel:setTextWrap(true)
    messageBox.additionalLabel:setTextAlign(AlignCenter)

    local contentWidth = messageBox.content:getTextSize().width + messageBox.content:getPaddingLeft() +
    messageBox.content:getPaddingRight()
    local contentHeight = messageBox.content:getHeight() + messageBox.content:getPaddingTop() +
    messageBox.content:getPaddingBottom()

    currentSizes.width = contentWidth + 32
    currentSizes.height = contentHeight + 20

    messageBox.holder = messageBox:getChildById('holder')

    currentSizes.height = currentSizes.height + 22
    for i = 1, #buttons do
        local button = messageBox:addButton(buttons[i].text, buttons[i].callback)
        button:addAnchor(AnchorTop, 'parent', AnchorTop)
        if i == 1 then
            button:addAnchor(AnchorRight, 'parent', AnchorRight)
            currentSizes.height = currentSizes.height + button:getHeight() + 22
            -- botao principal azul do design system (data/styles/components/button.otui)
            local width = button:getWidth()
            button:setStyle('TibiaButtonBlue')
            button:resize(width, 20)
        else
            button:addAnchor(AnchorRight, 'prev', AnchorLeft)

            button:setMarginRight(10)
        end
    end

    messageBox:setWidth(currentSizes.width)
    messageBox:setHeight(math.min(staticSizes.height.max, math.max(staticSizes.height.min, currentSizes.height)))

    if onEnterCallback then
        connect(messageBox, {
            onEnter = onEnterCallback
        })
    end
    if onEscapeCallback then
        connect(messageBox, {
            onEscape = onEscapeCallback
        })
    end

    return messageBox
end

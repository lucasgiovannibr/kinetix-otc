-- Phase 4 offline tests, audit 2026-12-17, group "componentes_base" (items 15-1, 15-2, 15-5, 15-6, NOVO-1, 15-7,
-- 15-8, 15-16, 15-17, 15-18 base). Official sources:
--   qml/Tooltip.qml l.12-18 (delayInMs 500, hideOnPositionChange), l.21-29 (y - height, fit in window), l.42 (press hides)
--   TibiaStyle.qml l.189-194 (tooltip #c0c0c0, Dark text, borderMargin 4, restrictedWidth 450), l.411 (tooltipDelay 500)
--   qml/TibiaDialog.qml l.266-285 (drag strip dialogHeaderLineHeight 17); TibiaStyle.qml l.241-254 (1000 x 630)
--   qml/TibiaTextBase.qml l.14 (elide ElideRight); qml/TibiaText.qml l.23 (tooltip when truncated)
--   qml/ContextMenuTemplate.qml l.13-44 (16 px rows, entrySpacingVertical 3, no fixed minimum width)
--   qml/TibiaScrollBar.qml l.12-16 (20 px step); qml/TibiaComboBox.qml l.11-16 (popupMaxHeight 400, disabled items)
--   powershell -File tools\run_lua_tests.ps1 -Suite fase4_componentes_base
-- Each result goes to the log as "LUATEST PASS|FAIL <name>". Nothing here talks to a server. The elide cases need the
-- otclient.exe built with the new src/framework/ui/uiwidgettext.cpp.

local passed, failed = 0, 0

local function report(name, ok, detail)
    if ok then
        passed = passed + 1
        g_logger.info('LUATEST PASS ' .. name)
    else
        failed = failed + 1
        g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(detail or ''))
    end
end

local function test(name, fn)
    report(name, pcall(fn))
end

local function eq(actual, expected, label)
    if actual ~= expected then
        error((label or 'value') .. ': expected ' .. tostring(expected) .. ', got ' .. tostring(actual), 2)
    end
end

local function truthy(value, label)
    if not value then
        error((label or 'value') .. ' should be true', 2)
    end
end

local function has(text, part, label)
    if not tostring(text):find(part, 1, true) then
        error((label or 'text') .. ': "' .. part .. '" not in the text', 2)
    end
end

local function hasNot(text, part, label)
    if tostring(text):find(part, 1, true) then
        error((label or 'text') .. ': "' .. part .. '" should not be in the text', 2)
    end
end

local function rgb(color)
    return colortostring(color):lower():sub(1, 7)
end

local created = {}
local function make(style, parent)
    local widget = g_ui.createWidget(style, parent or rootWidget)
    created[#created + 1] = widget
    return widget
end

local function cleanup()
    for _, widget in ipairs(created) do
        if not widget:isDestroyed() then
            widget:destroy()
        end
    end
    created = {}
end

local function run()
    -- 15-1 tooltip --------------------------------------------------------------------------------------------
    test('15-1: TibiaTooltip style carries the official tokens', function()
        local style = g_ui.getStyle('TibiaTooltip')
        truthy(style, 'TibiaTooltip style')
        eq(tonumber(style.delay), 500, 'delay')
        eq(tonumber(style['text-margin']), 4, 'border margin')
        eq(tonumber(style['restricted-width']), 450, 'restricted width')
        eq(g_tooltip.getDelay(), 500, 'g_tooltip.getDelay')
        eq(g_tooltip.getBorderMargin(), 4, 'g_tooltip.getBorderMargin')
        eq(g_tooltip.getRestrictedWidth(), 450, 'g_tooltip.getRestrictedWidth')
    end)

    test('15-1: the tooltip text keeps 4 px above and below (Tooltip.qml textColumn is centred)', function()
        g_tooltip.display('Espaco vazio')
        local label = g_tooltip.getLabel()
        eq(label:getTextAlign(), AlignTopLeft, 'align')
        eq(label:getTextOffset().y, 4, 'top margin')
        eq(label:getHeight() - label:getTextSize().height, 8, 'top + bottom margin')
        g_tooltip.hide()
    end)

    test('15-1: tooltip box colours come from the style ($tooltip-background, $tooltip-text)', function()
        local label = g_tooltip.getLabel()
        truthy(label, 'label')
        eq(label:getStyleName(), 'TibiaTooltip', 'style')
        eq(rgb(label:getBackgroundColor()), '#c0c0c0', 'background')
        eq(rgb(label:getColor()), '#3f3f3f', 'text')
        truthy(label:isPhantom(), 'phantom')
        eq(g_tooltip.getSpecialLabel():getStyleName(), 'TibiaTooltipBox', 'special box style')
    end)

    test('15-1: TibiaGuiHelp opens with no delay (guiHelpDelay 0)', function()
        local help = make('TibiaGuiHelp')
        eq(help.tooltipDelay, 0, 'tooltipDelay')
        eq(g_tooltip.getDelay(help), 0, 'getDelay')
    end)

    test('15-1: position is the mouse point minus the height, kept inside the window', function()
        local window = { width = 800, height = 600 }
        local pos = g_tooltip.calculatePosition({ x = 100, y = 200 }, { width = 50, height = 20 }, window)
        eq(pos.x, 100, 'x')
        eq(pos.y, 180, 'y = mouse - height')
        pos = g_tooltip.calculatePosition({ x = 790, y = 10 }, { width = 50, height = 20 }, window)
        eq(pos.x, 750, 'x pulled in')
        eq(pos.y, 0, 'y pulled in')
    end)

    test('15-1: waits 500 ms still, hides on move and on press, comes back after a new delay', function()
        local widget = make('UIWidget')
        widget:setSize({ width = 40, height = 20 })
        widget:setTooltip('Official tooltip')
        local mouse = g_window.getMousePosition()
        g_tooltip.onHoverChange(widget, true)
        -- read after the hover: the timer started at or before t0
        local t0 = g_clock.millis()
        eq(g_tooltip.isShown(), false, 'shown at once')
        g_tooltip.tick(t0 + 450, mouse, false)
        eq(g_tooltip.isShown(), false, 'shown before 500 ms')
        g_tooltip.tick(t0 + 500, mouse, false)
        eq(g_tooltip.isShown(), true, 'shown after 500 ms')
        eq(g_tooltip.getLabel():getText(), 'Official tooltip', 'text')
        -- hideOnPositionChange
        local moved = { x = mouse.x + 3, y = mouse.y + 1 }
        g_tooltip.tick(t0 + 600, moved, false)
        eq(g_tooltip.isShown(), false, 'hidden after a move')
        g_tooltip.tick(t0 + 1099, moved, false)
        eq(g_tooltip.isShown(), false, 'back too early')
        g_tooltip.tick(t0 + 1100, moved, false)
        eq(g_tooltip.isShown(), true, 'back after a new delay')
        -- onMouseButtonPressed
        g_tooltip.tick(t0 + 1200, moved, true)
        eq(g_tooltip.isShown(), false, 'hidden by a press')
        g_tooltip.tick(t0 + 2000, moved, false)
        eq(g_tooltip.isShown(), false, 'press keeps it hidden until the mouse moves')
        g_tooltip.onHoverChange(widget, false)
        eq(g_tooltip.isShown(), false, 'hidden on hover leave')
    end)

    test('15-1: no delay widget stays open when the mouse moves inside it', function()
        local help = make('TibiaGuiHelp')
        help:setTooltip('Help text')
        local mouse = g_window.getMousePosition()
        g_tooltip.onHoverChange(help, true)
        eq(g_tooltip.isShown(), true, 'opened at once')
        g_tooltip.tick(g_clock.millis(), { x = mouse.x + 2, y = mouse.y }, false)
        eq(g_tooltip.isShown(), true, 'still open after a move')
        g_tooltip.onHoverChange(help, false)
        eq(g_tooltip.isShown(), false, 'hidden on leave')
    end)

    test('15-1: long text wraps at tooltipRestrictedWidth', function()
        g_tooltip.display(string.rep('Tibia tooltip text ', 40))
        local label = g_tooltip.getLabel()
        truthy(label:getWidth() <= 450, 'width ' .. label:getWidth() .. ' <= 450')
        truthy(label:isTextWrap(), 'wrapped')
        truthy(label:getHeight() > 30, 'more than one line')
        g_tooltip.hide()
        eq(g_tooltip.isShown(), false, 'hidden')
        g_tooltip.display('short')
        eq(label:isTextWrap(), false, 'short text not wrapped')
        g_tooltip.hide()
    end)

    test('15-1: the special tooltip keeps the width limit', function()
        g_tooltip.displaySpecial({ { header = 'Header', info = string.rep('word ', 150) } })
        local box = g_tooltip.getSpecialLabel()
        truthy(box:isVisible(), 'visible')
        truthy(box:getWidth() <= 450, 'width ' .. box:getWidth() .. ' <= 450')
        g_tooltip.hideSpecial()
        eq(box:isVisible(), false, 'hidden')
    end)

    -- 15-2 dialog drag strip -------------------------------------------------------------------------------
    test('15-2: TibiaDialog moves only by the 17 px caption strip', function()
        local dialog = make('TibiaMainDialog')
        dialog:setSize({ width = 300, height = 200 })
        eq(dialog.dragByHeader, true, 'dragByHeader')
        local x, y = dialog:getX() + 50, dialog:getY()
        eq(dialog:canDragFrom({ x = x, y = y + 5 }), true, 'inside the strip')
        eq(dialog:canDragFrom({ x = x, y = y + 16 }), true, 'last line of the strip')
        eq(dialog:canDragFrom({ x = x, y = y + 17 }), false, 'below the strip')
        eq(dialog:onDragEnter({ x = x, y = y + 60 }), false, 'drag from the body refused')
    end)

    test('15-2: the legacy names follow the same rule; WindowHigh and mini windows do not', function()
        eq(make('MainWindow').dragByHeader, true, 'MainWindow')
        eq(make('NewMainWindow').dragByHeader, true, 'NewMainWindow')
        local high = make('WindowHigh')
        eq(high.dragByHeader, false, 'WindowHigh')
        eq(high:canDragFrom({ x = high:getX() + 5, y = high:getY() + 80 }), true, 'WindowHigh from the body')
    end)

    test('15-2: dialog limits come from the tokens (17, 1000 x 630)', function()
        local limits = UIWindow.getDialogLimits()
        eq(limits.header, 17, 'header')
        eq(limits.width, 1000, 'max width')
        eq(limits.height, 630, 'max height')
    end)

    -- 15-5 elide ------------------------------------------------------------------------------------------------
    test('15-5: text-elide cuts by pixel width and keeps the whole text size', function()
        truthy(UIWidget.setTextElide, 'setTextElide binding (rebuild otclient.exe)')
        local label = make('TibiaTextElide')
        label:setSize({ width = 60, height = 15 })
        label:setText('A text far wider than sixty pixels')
        eq(label:isTextElide(), true, 'elide on')
        eq(label:isTextElided(), true, 'elided')
        local drawn = label:getDrawText()
        eq(drawn:sub(-3), '...', 'ends with ...')
        truthy(#drawn < #label:getText(), 'drawn text is shorter')
        truthy(label:getTextSize().width > 60, 'getTextSize measures the whole text')
        label:setWidth(600)
        label:setTextElide(false)
        label:setTextElide(true)
        eq(label:isTextElided(), false, 'not elided when it fits')
        eq(label:getDrawText(), label:getText(), 'whole text drawn')
    end)

    test('15-5: elide is on in TibiaButton and table cells, off in the base TibiaText and with wrap', function()
        eq(g_ui.getStyle('TibiaButton')['text-elide'], true, 'TibiaButton')
        eq(g_ui.getStyle('TibiaTableCell')['text-elide'], true, 'TibiaTableCell')
        eq(g_ui.getStyle('TibiaText')['text-elide'], nil, 'TibiaText base')
        local wrap = make('TibiaTextWrap')
        wrap:setTextElide(true)
        wrap:setSize({ width = 40, height = 60 })
        wrap:setText('Wrapped text is never elided')
        eq(wrap:isTextElided(), false, 'wrap wins')
    end)

    test('15-5: a cut text without its own tooltip shows the whole text', function()
        local button = make('TibiaButton')
        button:setSize({ width = 30, height = 20 })
        button:setText('Withdraw everything')
        eq(button:isTextElided(), true, 'button elided')
        local mouse = g_window.getMousePosition()
        g_tooltip.onHoverChange(button, true)
        local t0 = g_clock.millis()
        g_tooltip.tick(t0 + 500, mouse, false)
        eq(g_tooltip.isShown(), true, 'shown')
        eq(g_tooltip.getLabel():getText(), 'Withdraw everything', 'whole text')
        g_tooltip.onHoverChange(button, false)
    end)

    -- 15-6 / NOVO-1 context menu -------------------------------------------------------------------------------
    test('table cell keeps the column separator and the dimmed state; the warning cell stays red', function()
        local cell = make('TibiaTableCell')
        truthy(cell:getChildById('columnSeparator'), 'column separator')
        cell:setOn(true)
        eq(rgb(cell:getColor()), '#808080', 'dimmed')
        cell:setChecked(true)
        eq(rgb(cell:getColor()), '#f4f4f4', 'chosen')
        local warn = make('TibiaTableCellWarning')
        truthy(warn:getChildById('columnSeparator'), 'warning column separator')
        eq(rgb(warn:getColor()), '#f75f5f', 'warning')
        warn:setChecked(true)
        eq(rgb(warn:getColor()), '#f75f5f', 'warning chosen')
    end)

    test('15-6: context menu rows are 16 px with 3 px between them', function()
        local menu = make('PopupMenu')
        menu:addOption('Look', function() end)
        menu:addOption('Use', function() end)
        local first, second = menu:getChildByIndex(1), menu:getChildByIndex(2)
        eq(first:getHeight(), 16, 'entry height')
        menu:getLayout():update()
        eq(second:getY() - first:getY(), 19, 'step 16 + 3')
        eq(menu:getPaddingLeft(), 4, 'frame contentStartMargin')
        eq(make('GameMenuButton'):getHeight(), 16, 'GameMenuButton')
        eq(make('StatusBarMenuButton'):getHeight(), 16, 'StatusBarMenuButton')
        eq(make('StatusBarMenuCheckBox'):getHeight(), 16, 'StatusBarMenuCheckBox')
        eq(make('TibiaContextMenuCheckEntry'):getImageOffset().y, 2, 'check box centred in 16')
    end)

    test('15-6: shortcut in the outlined font and context menu colour; separator keeps 3 px below', function()
        local menu = make('GameMenu')
        menu:addOption('Copy Name', function() end, 'Ctrl+C')
        local shortcut = menu:getChildByIndex(1):getChildByIndex(1)
        eq(shortcut:getStyleName(), 'GameMenuShortcutLabel', 'style')
        eq(shortcut:getFont(), 'Verdana Bold-11px-outline', 'font')
        eq(rgb(shortcut:getColor()), '#f7f7f7', 'colour')
        local separator = menu:addSeparator()
        eq(separator:getMarginBottom(), 3, 'separator bottom margin')
    end)

    test('NOVO-1: no fixed 190 px minimum; width = widest entry + margins', function()
        local menu = make('PopupMenu')
        menu:addOption('Use', function() end)
        local entry = menu:getChildByIndex(1)
        local expected = entry:getTextOffset().x + entry:getTextSize().width + 40 + 2 + 8
        eq(menu:getWidth(), math.max(80, expected), 'width')
        truthy(menu:getWidth() < 190, 'narrower than the old minimum')
        local before = menu:getWidth()
        menu:addOption('A much longer entry of the context menu', function() end, 'Shift+F12')
        truthy(menu:getWidth() > before, 'grows with the widest entry')
    end)

    test('15-6: combo box list keeps no spacing between items', function()
        local menu = make('TibiaComboBoxPopupMenu')
        menu:addOption('One', function() end)
        menu:addOption('Two', function() end)
        menu:getLayout():update()
        local first, second = menu:getChildByIndex(1), menu:getChildByIndex(2)
        eq(second:getY() - first:getY(), first:getHeight(), 'items glued')
    end)

    -- 15-7 scroll step ---------------------------------------------------------------------------------------------
    test('15-7: a bar moving a scroll area takes the 20 px step when the screen gave none', function()
        eq(tonumber(g_ui.getStyle('TibiaScrollBarStep').step), 20, 'token')
        local area = make('UIScrollArea')
        local bar = make('TibiaVerticalScrollBar')
        area:setVerticalScrollBar(bar)
        eq(bar.step, 20, 'wheel step')
        eq(bar.incrementValue, 20, 'arrow step')
        local own = make('TibiaVerticalScrollBar')
        own:setStep(14)
        local area2 = make('UIScrollArea')
        area2:setVerticalScrollBar(own)
        eq(own.step, 14, 'step of the screen kept')
        local slider = make('TibiaVerticalScrollBar')
        eq(slider.step, 1, 'bar without area unchanged')
    end)

    -- 15-8 combo box ------------------------------------------------------------------------------------------------
    test('15-8: disabled option and option tooltip in the list', function()
        local combo = make('TibiaComboBox')
        combo:setId('fase4Combo')
        combo:addOption('First')
        local second = combo:addOption('Second')
        local third = combo:addOption('Third')
        combo:setOptionEnabled(second, false)
        combo:setOptionTooltip(third, 'Third tip')
        eq(combo:isOptionEnabled(second), false, 'isOptionEnabled')
        eq(combo:getOptionTooltip(third), 'Third tip', 'getOptionTooltip')
        eq(combo:getPopupMaxHeight(), 400, 'popupMaxHeight')
        combo:onMousePress(combo:getPosition(), MouseLeftButton)
        local menu = rootWidget:recursiveGetChildById('fase4ComboPopupMenu')
        truthy(menu, 'list opened')
        created[#created + 1] = menu
        eq(menu:getChildByIndex(2):isEnabled(), false, 'second disabled')
        eq(menu:getChildByIndex(3):getTooltip(), 'Third tip', 'third tooltip')
        eq(menu:getChildByIndex(1):isEnabled(), true, 'first enabled')
        menu:destroy()
        -- the wheel skips the disabled option
        combo:setCurrentIndex(1)
        combo:onMouseWheel(combo:getPosition(), MouseWheelDown)
        eq(combo:getCurrentIndex(), third, 'wheel skipped the disabled option')
    end)

    test('15-8: a list taller than 400 px opens with a scroll bar', function()
        local combo = make('TibiaComboBox')
        combo:setId('fase4ComboLong')
        for i = 1, 40 do
            combo:addOption('Option ' .. i)
        end
        truthy(combo:getPopupContentHeight() > 400, 'content taller than 400')
        combo:onMousePress(combo:getPosition(), MouseLeftButton)
        local menu = rootWidget:recursiveGetChildById('fase4ComboLongPopupMenu')
        truthy(menu, 'list opened')
        created[#created + 1] = menu
        truthy(menu.scrollArea, 'scroll menu')
        eq(menu:getHeight(), 400, 'height')
        menu:destroy()
    end)

    -- 15-16 html.css ------------------------------------------------------------------------------------------------
    test('15-16: html.css follows the design system', function()
        local css = g_resources.readFileContents('/styles/html.css')
        has(css, 'color: $text-dialog;', 'text colour')
        -- '--icon-color: white' and '--image-color: white' are tints, not the text colour
        -- only uiitem/uiminimap keep white (their colour is a tint of the drawn item or map)
        local text = css:gsub('uiitem,%s*uiminimap%s*{[^}]*}', '')
        hasNot(text, '\n  color: white;', 'white text')
        has(css, 'uiitem,\nuiminimap {\n  color: white;', 'item tint')
        hasNot(css, 'padding: 8 10', 'pressed padding')
        hasNot(css, 'padding: 5 10 5 10', 'fixed button padding')
        hasNot(css, '#3c9cff', 'blue link')
        hasNot(css, 'opacity: 0.5', 'faded disabled field')
        has(css, 'height: 16;', 'textFieldHeight')
        has(css, '--image-source: /images/ui/checkboxcircle;', 'radio image')
        -- TibiaClickableLink: Verdana Bold 11 like the text (the underlined variant of that font is still missing)
        has(css, 'a {\n  color: $text-dialog;\n  font: $font-default;', 'link font')
    end)

    -- TibiaDialogTabBar.qml + TibiaButton.qml: imageAnchor "left" puts the icon at 1 + marginRelated (5) +
    -- buttonImageXOffset, 1 px more while checked; a compact tab that is not chosen centres it. The Cyclopedia of the
    -- official client (offset 5) has it 12 px from the edge of the chosen tab.
    test('dialog tab bar: the icon starts where the official client puts it', function()
        local function newBar(compact, offset)
            local bar = make('TibiaDialogTabBar')
            bar:setSize({ width = 468, height = 36 })
            bar.compactStyle = compact
            bar.imageXOffset = offset
            for _, id in ipairs({ 'one', 'two' }) do
                bar:addTab(id, id, '/game_cyclopedia/images/tabs/icon-cyclopedia-bosstiary')
            end
            bar:setActiveTab('two')
            return bar
        end
        local function iconX(bar, id)
            return bar:getTab(id):getChildById('icon'):getMarginLeft()
        end
        local normal = newBar(false, 0)
        eq(iconX(normal, 'one'), 6, 'normal'); eq(iconX(normal, 'two'), 7, 'normal, chosen')
        local compact = newBar(true, 5)
        eq(iconX(compact, 'one'), 1, 'compact, centred'); eq(iconX(compact, 'two'), 12, 'compact, chosen')
        for path, offset in pairs({
            ['/modules/game_cyclopedia/game_cyclopedia.otui'] = 5,
            ['/modules/game_taskboard/template/taskboard.otui'] = 5,
            ['/modules/game_outfitmemorial/outfitmemorial.otui'] = 20,
        }) do
            has(g_resources.readFileContents(path), 'button-image-x-offset: ' .. offset .. '\n', path)
        end
    end)

    -- 15-17 / 15-18 base styles -------------------------------------------------------------------------------------
    test('15-17: DarkField reads the tokens', function()
        local style = g_ui.getStyle('DarkField')
        eq(tostring(style['border-color-top']):lower(), '#161616', 'top edge ($frame-sunken-dark)')
        eq(tostring(style['border-color-right']):lower(), '#747474', 'right edge ($frame-sunken-light)')
        local field = make('DarkField')
        eq(rgb(field:getColor()), '#c0c0c0', 'text')
        eq(field:getFont(), 'Verdana Bold-11px', 'font')
        -- the source names the tokens, not the hex (the values were the same before the migration)
        local boxes = g_resources.readFileContents('/styles/15-boxes.otui')
        local block = boxes:match('DarkField < UIWidget\n(.-)\n\n')
        assert(block, 'DarkField block')
        for _, hex in ipairs({ '#161616', '#747474', '#c0c0c0' }) do
            hasNot(block:lower(), hex, 'DarkField ' .. hex)
        end
    end)

    test('15-18: ActionAssignWindow texts are TibiaText with the same look and ids', function()
        local window = make('ActionAssignWindow')
        eq(window:getId(), 'assignWindow', 'id')
        eq(window.chatMode:getStyleName(), 'TibiaText', 'chatMode style')
        eq(rgb(window.chatMode:getColor()), '#c0c0c0', 'chatMode colour')
        eq(window.chatMode:getFont(), 'Verdana Bold-11px', 'chatMode font')
        eq(rgb(window.desc:getColor()), '#c0c0c0', 'desc colour')
        eq(rgb(window.warning:getColor()), '#f75f5f', 'warning colour')
        eq(rgb(window.display:getColor()), '#c0c0c0', 'display colour')
        -- the texts take font and colour from TibiaText: the window does not repeat them
        local windows = g_resources.readFileContents('/styles/10-windows.otui')
        -- a sentinel line: since Phase 5 (15-9) ActionAssignWindow is the last block of the file
        local block = (windows .. '\nEOF'):match('ActionAssignWindow < MainWindow\n(.-)\n%S')
        assert(block, 'ActionAssignWindow block')
        local function childBlock(id) return block:match('id: ' .. id .. '\n(.-)\n  %S') or '' end
        for _, id in ipairs({ 'chatMode', 'desc', 'warning' }) do
            hasNot(childBlock(id), 'font:', id .. ' font')
            hasNot(childBlock(id), 'color:', id .. ' colour')
        end
        hasNot(block:lower(), '#c0c0c0', 'loose dialog colour')
    end)

    test('15-18: message box and progress bar styles have no loose hex for the tokens', function()
        local box = g_resources.readFileContents('/styles/30-messageboxes.otui')
        hasNot(box, '#c0c0c0', 'dialog text')
        hasNot(box, '#909090', 'caption')
        local bars = g_resources.readFileContents('/styles/10-progressbars.otui')
        has(bars, 'color: $text-white', 'ProgressRect text')
    end)
end

function init()
    scheduleEvent(function()
        local ok, err = pcall(run)
        if not ok then
            failed = failed + 1
            g_logger.info('LUATEST FAIL setup ' .. tostring(err))
        end
        pcall(cleanup)
        g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
        scheduleEvent(function() g_app.exit() end, 300)
    end, 2500)
end

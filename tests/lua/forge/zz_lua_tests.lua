-- Exaltation Forge offline tests: sizes of the window as in ExaltationForgeDialog.qml (tab bar, page, separator,
-- button row inside the frame), the tabs (no overlap, caption clear of the icon), the official hover texts and their
-- translation.
--   powershell -File tools\run_lua_tests.ps1 -Suite forge
-- Each result goes to the log as "LUATEST PASS|FAIL <name>". Nothing here talks to a server: the player and the
-- packets are fake. Screenshots "wtest_forge_*.png" go to the configuration folder of the client.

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

local function eq(actual, expected, label)
    if actual ~= expected then
        error((label or 'value') .. ': expected ' .. tostring(expected) .. ', got ' .. tostring(actual), 2)
    end
end

local function test(name, fn)
    local ok, err = pcall(fn)
    report(name, ok, err)
end

local real = {}
local balances = { [70] = 250, [71] = 120, [72] = 3 }
local player = {
    getResourceBalance = function(_, kind) return balances[kind] or 0 end,
    getTotalMoney = function() return 14430008 end,
    getName = function() return 'Tester' end,
    getLevel = function() return 500 end,
    getVocation = function() return 1 end,
    getId = function() return 1 end
}

local function forge()
    return modules.game_forge.ForgeController
end

local function window()
    return forge().ui:querySelector('.forge-window')
end

-- an item whose sprite is 64x64 (two tiles wide), as many weapons are: it must fit the same boxes as a small one
local bigItem
function bigItemId()
    if bigItem then
        return bigItem
    end
    bigItem = 3370
    for id = 3000, 45000 do
        local ok, thing = pcall(function() return g_things.getThingType(id, ThingCategoryItem) end)
        if ok and thing and thing:getWidth() == 2 and thing:getHeight() == 2 and thing:isPickupable() then
            bigItem = id
            break
        end
    end
    g_logger.info('WTEST big item ' .. bigItem)
    return bigItem
end

local function open(locale)
    local F = forge()
    if F.ui and not F.ui:isDestroyed() then
        F:hide()
    end
    modules.client_locales.setLocale(locale)
    modules.game_forge.forgeData({
        classPrices = { { classId = 4, tiers = { { tier = 0, price = 5000000 }, { tier = 1, price = 8000000 } } } },
        convergenceFusionPrices = { { tier = 0, price = 55000000 } },
        convergenceTransferPrices = { { tier = 0, price = 65000000 } },
        fusionGrades = { { tier = 1, exaltedCores = 1 }, { tier = 2, exaltedCores = 2 } },
        hasConvergence = true, dustLimitLevel = 0
    })
    modules.game_forge.onOpenForge({
        fusionItems = { { id = bigItemId(), tier = 1, count = 2 }, { id = 3381, tier = 0, count = 3 } },
        convergenceFusion = {}, transfers = {}, convergenceTransfers = {}, dustLimitLevel = 0
    })
end

local function forgeButton()
    for _, button in ipairs(forge().ui:querySelectorAll('.transfer-button')) do
        if button:isVisible() then
            return button
        end
    end
end

-- official ExaltationForgeFusionPage.qml: a row of 100 x 32 centred in the 128 x 66 button, a place of 32 on each end
-- and the arrows centred; the disabled overlay 1 px inside the button (its frame stays visible)
local function checkForgeButton(prefix, selected)
    local button = forgeButton()
    assert(button, 'no forge button')
    eq(button:getWidth(), 128, 'button width'); eq(button:getHeight(), 66, 'button height')
    local row = button:querySelector('.forge-button-row')
    assert(row and row:isVisible(), 'no row')
    eq(row:getX() - button:getX(), 14, prefix .. ' row left'); eq(row:getY() - button:getY(), 17, prefix .. ' row top')
    local slots = {}
    for _, slot in ipairs(row:getChildren()) do
        if slot:isVisible() and slot:getWidth() == 32 then table.insert(slots, slot) end
    end
    eq(#slots, 2, prefix .. ' places')
    eq(slots[1]:getX() - row:getX(), 0, prefix .. ' left place'); eq(slots[2]:getX() - row:getX(), 68, prefix .. ' right place')
    for _, slot in ipairs(slots) do eq(slot:getY(), row:getY(), prefix .. ' place top') end
    local arrows = row:querySelector('.forge-button-arrows')
    eq(arrows:getX() - row:getX(), 42, prefix .. ' arrows left'); eq(arrows:getY() - row:getY(), 12, prefix .. ' arrows top')
    local kind = selected and '.forge-button-item' or '.forge-button-question'
    local count = 0
    for _, w in ipairs(row:querySelectorAll(kind)) do
        if w:isVisible() then
            count = count + 1
            assert(w:getY() >= row:getY() and w:getY() + w:getHeight() <= row:getY() + 32, prefix .. ' ' .. kind .. ' out of its place')
        end
    end
    assert(count >= 1, prefix .. ' no ' .. kind)
    local overlay = button:querySelector('.forge-dither-button')
    if overlay and overlay:isVisible() then
        eq(overlay:getX() - button:getX(), 1, prefix .. ' overlay left'); eq(overlay:getY() - button:getY(), 1, prefix .. ' overlay top')
        eq(overlay:getWidth(), 126, prefix .. ' overlay width'); eq(overlay:getHeight(), 64, prefix .. ' overlay height')
    end
end

local function shot(name)
    g_app.doScreenshot('wtest_forge_' .. name .. '.png')
end

local function rect(widget)
    local r = widget:getRect()
    return r.x, r.y, r.width, r.height
end

local function checkLayout(locale)
    local F = forge()
    local win = window()
    local bar = F.ui:recursiveGetChildById('forgeTabs')
    local tabs = bar:getTabs()
    local _, winY, _, winHeight = rect(win)
    local barX, barY, barWidth, barHeight = rect(bar)

    g_logger.info(('WTEST %s bar padding=%d,%d'):format(locale, bar:getPaddingLeft(), bar:getPaddingTop()))
    for i, tab in ipairs(tabs) do
        local icon = tab:getChildById('icon')
        g_logger.info(('WTEST %s tab %d x=%d w=%d h=%d padL=%d textW=%d off=%d,%d icon x=%d w=%d checked=%s'):format(
            locale, i, tab:getX(), tab:getWidth(), tab:getHeight(), tab:getPaddingLeft(), tab:getTextSize().width,
            tab:getTextOffset().x, tab:getTextOffset().y, icon:getX(), icon:getWidth(), tostring(tab:isChecked())))
    end
    test(locale .. ': tab bar is 468 x 36 and starts 29 px below the top of the window', function()
        eq(barWidth, 468, 'width'); eq(barHeight, 36, 'height'); eq(barY - winY, 29, 'top')
    end)
    test(locale .. ': tabs do not overlap and fill the bar', function()
        -- the tabs start inside the 1 px frame of the bar
        local x = barX + 1
        for i, tab in ipairs(tabs) do
            local tabX, _, tabWidth = rect(tab)
            eq(tabX, x, 'left of tab ' .. i)
            x = x + tabWidth
        end
        eq(x, barX + barWidth - 1, 'end of the last tab')
        local _, tabY, _, tabHeight = rect(tabs[1])
        eq(tabY, barY + 1, 'top of the tabs'); eq(tabHeight, 34, 'height of the tabs')
    end)
    test(locale .. ': caption of every tab is clear of its icon and inside the tab', function()
        for i, tab in ipairs(tabs) do
            local icon = tab:getChildById('icon')
            local iconX, _, iconWidth = rect(icon)
            local tabX, _, tabWidth = rect(tab)
            local textWidth = tab:getTextSize().width
            -- the engine centres the text in the whole tab and then moves it by the text offset
            local textLeft = tabX + math.floor((tabWidth - textWidth) / 2) + tab:getTextOffset().x
            assert(textLeft >= iconX + iconWidth, ('tab %d (%s): text at %d, icon ends at %d'):format(i,
                tab:getCaption(), textLeft, iconX + iconWidth))
            assert(textLeft + textWidth <= tabX + tabWidth, ('tab %d (%s): text ends outside'):format(i,
                tab:getCaption()))
        end
    end)
    test(locale .. ': the help icons of the default text are the TibiaGuiHelp component, 12 x 12', function()
        local icons = F.ui:recursiveGetChildrenByStyleName('TibiaGuiHelp')
        assert(#icons >= 4, 'icons: ' .. #icons)
        for _, icon in ipairs(icons) do
            if icon:isVisible() then
                eq(icon:getWidth(), 12, 'width'); eq(icon:getHeight(), 12, 'height')
                assert(icon:getTooltip() ~= nil and icon:getTooltip() ~= '', 'no tooltip')
            end
        end
    end)
    test(locale .. ': button row ends inside the frame of the window', function()
        local close = F.ui:querySelector('.close-btn')
        local footer = F.ui:querySelector('.footer')
        local _, closeY, closeWidth, closeHeight = rect(close)
        local _, footerY, _, footerHeight = rect(footer)
        eq(closeHeight, 20, 'close height'); eq(closeWidth, 43, 'close width'); eq(footerHeight, 20, 'footer height')
        local bottom = winY + winHeight
        g_logger.info(('WTEST %s window y=%d h=%d bar y=%d footer y=%d close y=%d padding bottom=%d'):format(locale,
            winY, winHeight, barY, footerY, closeY, win:getPaddingBottom()))
        assert(footerY + footerHeight <= bottom - win:getPaddingBottom(),
            ('footer ends at %d, content area ends at %d'):format(footerY + footerHeight, bottom - win:getPaddingBottom()))
    end)
    test(locale .. ': separator has 5 px above and 10 px below', function()
        local separator = F.ui:querySelector('.separator')
        local content = F.ui:querySelector('.content')
        local footer = F.ui:querySelector('.footer')
        local _, sepY, _, sepHeight = rect(separator)
        local _, contentY, _, contentHeight = rect(content)
        local _, footerY = rect(footer)
        eq(sepY - (contentY + contentHeight), 5, 'above'); eq(footerY - (sepY + sepHeight), 10, 'below')
    end)
end

local steps = {
    function()
        open('pt')
    end,
    function()
        checkLayout('pt')
        local F = forge()
        test('pt: captions are translated', function()
            local bar = F.ui:recursiveGetChildById('forgeTabs')
            eq(bar:getTab('fusion'):getCaption(), tr('Fusion'))
            eq(bar:getTab('conversion'):getCaption(), tr('Conversion'))
            assert(tr('Fusion') ~= 'Fusion' and tr('Conversion') ~= 'Conversion', 'captions in English')
            eq(F.fusion.title, tr('Further Items Needed For Fusion'))
            assert(F.fusion.title ~= 'Further Items Needed For Fusion', 'title in English')
        end)
        test('pt: hover texts are translated and follow the official cases', function()
            F:handleDescription('fusion-forge-action')
            eq(F.description, 'Selecione todos os ingredientes exigidos.')
            F:handleDescription('fusion-select-item')
            eq(F.description, tr('Select an item you want to fuse.'))
            assert(F.description:find('^Selecione o item que'), F.description)
            F:handleDescription('fusion-convergence')
            assert(F.description:find('100%% de taxa'), F.description)
            F.description = ''
        end)
        test('colours come from the tokens: chance in red, Improve button text white, disabled grey', function()
            local chance = forge().ui:querySelectorAll('.fusion-text-chance')[1]
            local c = chance:getColor(); eq(c.r, 211, 'red r'); eq(c.g, 60, 'red g'); eq(c.b, 60, 'red b')
            for _, button in ipairs(forge().ui:querySelectorAll('.fusion-buttons-improve')) do
                local color = button:getColor()
                eq(color.r, button:isEnabled() and 255 or 149, 'button text')
                eq(button:getFont(), 'cipsoftFont', 'button font')
            end
        end)
        test("fusion: panels keep 22 px above and 5 px below their content, 5 px between the blocks", function()
            local ui = forge().ui
            local function visible(style)
                local out = {}
                for _, w in ipairs(ui:recursiveGetChildrenByStyleName(style)) do
                    if w:isVisible() and w:getHeight() > 0 then table.insert(out, w) end
                end
                table.sort(out, function(a, b) return a:getY() < b:getY() end)
                return out
            end
            local panels = visible('TibiaFrame2PixelUpFilledWithCaption')
            eq(#panels, 2, 'panels')
            local upper, lower = panels[1], panels[2]
            eq(upper:getHeight(), 109, 'upper height'); eq(lower:getHeight(), 115, 'lower height')
            eq(lower:getY() - (upper:getY() + upper:getHeight()), 5, 'gap between the panels')
            local desc = visible('TibiaFrame2PixelUpFilled')[1]
            eq(desc:getY() - (lower:getY() + lower:getHeight()), 5, 'gap to the description')
            local function inside(panel, list, what)
                for _, w in ipairs(list) do
                    if w:getY() >= panel:getY() and w:getY() < panel:getY() + panel:getHeight() then
                        assert(w:getY() - panel:getY() >= 22, what .. ' above the content top: ' .. (w:getY() - panel:getY()))
                        assert(panel:getY() + panel:getHeight() - (w:getY() + w:getHeight()) >= 5,
                            what .. ' over the bottom margin: ' .. (panel:getY() + panel:getHeight() - (w:getY() + w:getHeight())))
                    end
                end
            end
            -- official marginNarrow (2) between the item frame or the forge button and the value box under it
            local function under(list, values, what)
                for _, top in ipairs(list) do
                    for _, value in ipairs(values) do
                        if value:getX() == top:getX() and value:getY() > top:getY() and top:getY() > upper:getY() + upper:getHeight() then
                            eq(value:getY() - (top:getY() + top:getHeight()), 2, what)
                        end
                    end
                end
            end
            under(visible('TibiaFrame1PixelDownBackdrop'), visible('ForgeDustValue'), 'frame to dust cost')
            under(visible('TibiaFrame1PixelDownBackdrop'), visible('ForgeValue'), 'frame to count')
            under(visible('TibiaButton'), visible('ForgePrice'), 'button to price')
            for _, panel in ipairs(panels) do
                inside(panel, visible('TibiaItemSelectionGrid'), 'grid')
                inside(panel, visible('TibiaFrame1PixelDownBackdrop'), 'item frame')
                inside(panel, visible('TibiaButton'), 'button')
                inside(panel, visible('ForgePrice'), 'price'); inside(panel, visible('ForgeDustValue'), 'dust cost')
                inside(panel, visible('ForgeValue'), 'count'); inside(panel, visible('ForgeCoreValue'), 'core cost')
            end
        end)
        test('fusion: forge button without an item, "?" arrows "?" centred, overlay inside the frame', function()
            checkForgeButton('empty', false)
        end)
        -- the description box shows the default lines (with the help icons) only while nothing is hovered
        forge().description = ''
        shot('pt_fusion')
    end,
    function()
        shot('pt_fusion_help')
        test('fusion: help icons marginRelated (5) after their text, centred on it', function()
            local rows = 0
            for _, row in ipairs(forge().ui:querySelectorAll('.default-text')) do
                if row:isVisible() then
                    local text, help = row:getChildren()[1], row:getChildren()[2]
                    g_logger.info(('WTEST help row text x=%d w=%d help x=%d y=%d row y=%d'):format(text:getX(), text:getWidth(), help:getX(), help:getY(), row:getY()))
                    eq(help:getX() - (text:getX() + text:getWidth()), 5, 'gap')
                    local centre = (help:getY() + help:getHeight() / 2) - (text:getY() + text:getHeight() / 2)
                    assert(math.abs(centre) <= 1, 'icon not centred on the text: ' .. centre)
                    rows = rows + 1
                end
            end
            assert(rows >= 4, 'help rows: ' .. rows)
        end)
    end,
    function()
        local F = forge()
        F.fusion.handleSelect(F.fusion.currentList[1])
        F:handleDescription('fusion-preview-item')
        test('fusion: the second item of a tier 1 fusion loses a tier', function()
            eq(F.description, tr(
                'For the fusion a second item of the same type and tier is needed, which will be consumed. Be warned!') ..
                ' ' .. tr('The item will lose a tier even if the fusion fails.'))
        end)
        shot('pt_fusion_selected')
    end,
    function()
        test('fusion: forge button with the item, the arrows and the result centred, overlay inside the frame', function()
            checkForgeButton('selected', true)
        end)
    end,
    function()
        -- everything needed is there: the forge button is enabled
        local F = forge()
        F:updateResourceBalances()
        F.rawPrice = 8000000
        F.formattedPrice = '8,000,000'
        F.fusion.canFusion = true
    end,
    function()
        local F = forge()
        g_logger.info(('WTEST cores=%s gold=%s dust=%s'):format(tostring(F.currentExaltedCores),
            tostring(F.rawCurrentGold), tostring(F.currentDust)))
        test('fusion: forge button ready, no overlay, items in place', function()
            checkForgeButton('ready', true)
            local overlay = forgeButton():querySelector('.forge-dither-button')
            assert(not overlay or not overlay:isVisible(), 'overlay over a button that can be used')
        end)
        shot('pt_fusion_ready')
    end,
    function()
        forge().fusion.exaltedCoreImprovements('improve-chance')
    end,
    function()
        -- the server sends the forge and the balances again while an item is chosen (after a conversion, say)
        local F = forge()
        modules.game_forge.onOpenForge(F.rawOpenForgeData)
        F:updateResourceBalances()
        F.fusion.exaltedCoreImprovements('reduce-loss')
    end,
    function()
        test('fusion: the checked option button is drawn down, 108 px wide, cost box 2 px after it', function()
            local F = forge()
            for _, button in ipairs(F.ui:querySelectorAll('.fusion-buttons-improve')) do
                local cost = button:getParent():getChildren()[2]
                eq(button:getWidth(), 108, 'width')
                eq(button:getHeight(), 20, 'height')
                eq(cost:getX() - (button:getX() + button:getWidth()), 2, 'gap')
                eq(button:getImageSource(), button:isChecked() and '/images/ui/buttons/button-grey-down' or
                    '/images/ui/buttons/button-grey-up', 'image')
            end
            eq(F.fusion.reduceTierLossChecked, true, 'reduce checked')
            -- official onCheckedChanged: the hover text follows the state
            eq(F.description, tr(
                'Click here if you do not want to use the exalted core. Note that you will lose the chance to keep the tier on the second item in case the fusion fails.'))
        end)
        test('values: TibiaCurrencyView, text and icon side by side after the value changed', function()
            local ui = forge().ui
            for _, name in ipairs({ 'ForgePrice', 'ForgeCoreCost', 'ForgeDustValue', 'ForgeValue' }) do
                local list = ui:recursiveGetChildrenByStyleName(name)
                assert(#list > 0, 'no ' .. name)
                for _, view in ipairs(list) do
                    eq(view:getClassName(), 'UICurrencyView', name .. ' class')
                    local icon = view:getChildById('icon')
                    local textWidth = view:getTextSize().width
                    if view:getIconId() and textWidth > 0 then
                        -- the last digit ends 1 px before the icon
                        local textEnd = view:getTextOffset().x + textWidth
                        local iconStart = view:getWidth() - icon:getMarginRight() - icon:getWidth()
                        eq(iconStart - textEnd, 1, name .. ' "' .. view:getText() .. '" gap to the icon')
                    end
                end
            end
            local price = ui:recursiveGetChildrenByStyleName('ForgePrice')[1]
            eq(price:getText(), '8,000,000')
            eq(price:isOn(), false, 'price in red')
        end)
        shot('pt_fusion_hover')
        forge().fusion.exaltedCoreImprovements('reduce-loss')
    end,
    function()
        shot('pt_fusion_improved')
        forge():toggleConversionMenu()
    end,
    function()
        -- back to the fusion page with the item still chosen: the page is built again
        forge():toggleFusionMenu()
    end,
    function()
        shot('pt_fusion_back')
        forge().fusion.exaltedCoreImprovements('improve-chance')
        forge().fusion.canFusion = false
    end,
    function()
        local F = forge()
        -- through the checkbox, as the player does: its onchange is what calls toggleConvergence
        F.ui:querySelector('#fusion_convergence'):setChecked(true)
        F.description = ''
        test('convergence: the block takes the convergence title', function()
            eq(F.fusion.isConvergence, true, 'convergence')
            eq(F.fusion.title, tr('Further Items Needed For Convergence Fusion'))
        end)
    end,
    function()
        local F = forge()
        shot('pt_fusion_convergence')
    end,
    function()
        local F = forge()
        test('convergence: the title on screen is the convergence one', function()
            local found = false
            for _, panel in ipairs(F.ui:recursiveGetChildrenByStyleName('TibiaFrame2PixelUpFilledWithCaption')) do
                found = found or panel:getText() == tr('Further Items Needed For Convergence Fusion')
            end
            assert(found, 'title not on screen')
        end)
        F.ui:querySelector('#fusion_convergence'):setChecked(false)
        F:toggleTransferMenu()
        test('transfer: without donors the grid says so', function()
            F:handleDescription('transfer-cost-donor-item')
            eq(F.description, tr(
                'You do not carry an item whose tier can be transferred. Note that imbued items cannot be used for a transfer.'))
            F:handleDescription('transfer-cost-receiver-item')
            eq(F.description, tr('First select an item whose tier you want to transfer.'))
            F.description = ''
        end)
        test("transfer: panels keep 22 px above and 5 px below their content, 5 px between the blocks", function()
            local ui = forge().ui
            local function visible(style)
                local out = {}
                for _, w in ipairs(ui:recursiveGetChildrenByStyleName(style)) do
                    if w:isVisible() and w:getHeight() > 0 then table.insert(out, w) end
                end
                table.sort(out, function(a, b) return a:getY() < b:getY() end)
                return out
            end
            local panels = visible('TibiaFrame2PixelUpFilledWithCaption')
            eq(#panels, 2, 'panels')
            local upper, lower = panels[1], panels[2]
            eq(upper:getHeight(), 109, 'upper height'); eq(lower:getHeight(), 115, 'lower height')
            eq(lower:getY() - (upper:getY() + upper:getHeight()), 5, 'gap between the panels')
            local desc = visible('TibiaFrame2PixelUpFilled')[1]
            eq(desc:getY() - (lower:getY() + lower:getHeight()), 5, 'gap to the description')
            local function inside(panel, list, what)
                for _, w in ipairs(list) do
                    if w:getY() >= panel:getY() and w:getY() < panel:getY() + panel:getHeight() then
                        assert(w:getY() - panel:getY() >= 22, what .. ' above the content top: ' .. (w:getY() - panel:getY()))
                        assert(panel:getY() + panel:getHeight() - (w:getY() + w:getHeight()) >= 5,
                            what .. ' over the bottom margin: ' .. (panel:getY() + panel:getHeight() - (w:getY() + w:getHeight())))
                    end
                end
            end
            -- official marginNarrow (2) between the item frame or the forge button and the value box under it
            local function under(list, values, what)
                for _, top in ipairs(list) do
                    for _, value in ipairs(values) do
                        if value:getX() == top:getX() and value:getY() > top:getY() and top:getY() > upper:getY() + upper:getHeight() then
                            eq(value:getY() - (top:getY() + top:getHeight()), 2, what)
                        end
                    end
                end
            end
            under(visible('TibiaFrame1PixelDownBackdrop'), visible('ForgeDustValue'), 'frame to dust cost')
            under(visible('TibiaFrame1PixelDownBackdrop'), visible('ForgeValue'), 'frame to count')
            under(visible('TibiaButton'), visible('ForgePrice'), 'button to price')
            for _, panel in ipairs(panels) do
                inside(panel, visible('TibiaItemSelectionGrid'), 'grid')
                inside(panel, visible('TibiaFrame1PixelDownBackdrop'), 'item frame')
                inside(panel, visible('TibiaButton'), 'button')
                inside(panel, visible('ForgePrice'), 'price'); inside(panel, visible('ForgeDustValue'), 'dust cost')
                inside(panel, visible('ForgeValue'), 'count'); inside(panel, visible('ForgeCoreValue'), 'core cost')
            end
        end)
    end,
    function()
        -- the screenshot of a step shows the frame drawn before it: the transfer page is shot here, not where it opens
        shot('pt_transfer')
        forge():toggleConversionMenu()
    end,
    function()
        -- the labels change after the page is on screen (new values from the server)
        local F = forge()
        F.conversion.dustToSilverLabel = tr('Generate %d', 5)
        F.conversion.sliverToCoreLabel = tr('Generate %d', 2)
    end,
    function()
        local F = forge()
        F.conversion.dustToSilverLabel = tr('Generate %d', 3)
        F.conversion.sliverToCoreLabel = tr('Generate %d', 1)
    end,
    function()
        test('conversion: the three panels are the caption component, 255 high, and hold their content', function()
            local panels = forge().ui:recursiveGetChildrenByStyleName('TibiaFrame2PixelUpFilledWithCaption')
            local seen = 0
            for _, panel in ipairs(panels) do
                if panel:isVisible() and panel:getWidth() < 200 then
                    seen = seen + 1
                    eq(panel:getHeight(), 255, 'height of "' .. panel:getText() .. '"')
                    local title = panel:getChildById('title')
                    eq(title:getY(), panel:getY(), 'caption at the top edge'); eq(title:getWidth(), panel:getWidth(), 'caption width')
                    for _, view in ipairs(panel:recursiveGetChildrenByStyleName('ForgeDustInText')) do
                        assert(view:getY() + view:getHeight() <= panel:getY() + panel:getHeight() - 2, 'value over the bottom frame')
                    end
                end
            end
            eq(seen, 3, 'panels')
        end)
        test('engine: in an HTML page the size of a new text is known right after setText', function()
            -- a value with room for nine digits (the dust values are as wide as their text)
            local view = forge().ui:recursiveGetChildrenByStyleName('ForgeSliverInline')[1]
            local before = view:getText()
            UIWidget.setText(view, '1')
            local narrow = view:getTextSize().width
            UIWidget.setText(view, '123456789')
            local wide = view:getTextSize().width
            UIWidget.setText(view, before)
            assert(wide > narrow * 5, ('stale size: "1" = %d, "123456789" = %d'):format(narrow, wide))
            eq(view:getTextSize().width > 0, true, 'size back')
        end)
        test('conversion: "Raise limit from X to Y" values do not run under their icons', function()
            for _, view in ipairs(forge().ui:recursiveGetChildrenByStyleName('ForgeDustInText')) do
                local icon = view:getChildById('icon')
                local textEnd = view:getTextOffset().x + view:getTextSize().width
                eq(view:getWidth() - icon:getMarginRight() - icon:getWidth() - textEnd, 1, '"' .. view:getText() .. '"')
            end
        end)
        test('conversion: Increase Dust Limit piles where the QML puts them, inside the button', function()
            local button = forge().ui:querySelector('.conversion-column-item-increase-button')
            local piles = {}
            for _, child in ipairs(button:getChildren()) do
                if child:getClassName() == 'UIItem' then table.insert(piles, child) end
            end
            eq(#piles, 2, 'piles')
            -- 64 x 64 centred in 128 x 66, moved by (-25, +5) and (+25, -5)
            eq(piles[1]:getX() - button:getX(), 7, 'first left'); eq(piles[1]:getY() - button:getY(), 6, 'first top')
            eq(piles[2]:getX() - button:getX(), 57, 'second left'); eq(piles[2]:getY() - button:getY(), -4, 'second top')
        end)
        test('conversion: "X [dust] to Y [dust]" centred in the panel, "to" in the middle of the two values', function()
            local line = forge().ui:querySelector('.dust-limit-values')
            local from, to = line:getChildren()[1], line:getChildren()[3]
            local word = line:querySelector('.dust-limit-to')
            for _, view in ipairs({ from, to }) do
                local icon = view:getChildById('icon')
                eq(view:getWidth(), view:getTextSize().width + icon:getWidth() + 1, 'value width "' .. view:getText() .. '"')
            end
            eq(word:getX() - (from:getX() + from:getWidth()), 4, 'gap before "to"')
            eq(to:getX() - (word:getX() + word:getWidth()), 4, 'gap after "to"')
            local left, right = from:getX() - line:getX(), line:getX() + line:getWidth() - (to:getX() + to:getWidth())
            assert(math.abs(left - right) <= 1, ('line not centred: %d left, %d right'):format(left, right))
        end)
        shot('pt_conversion')
    end,
    function()
        local F = forge()
        g_game.sendForgeBrowseHistoryRequest = function() end
        F:toggleHistoryMenu()
        local list = {}
        for i = 1, 9 do
            list[i] = { createdAt = 1765500000 - i * 4000, actionType = i % 5,
                description = i % 5 == 2 and 'Spent 39 dust to increase the dust limit to 410.' or 'Successful<br>x' }
        end
        modules.game_forge.onBrowseForgeHistory(1, 20, 9, list)
        test('history: page label is the official "Page 2/20"', function()
            eq(F:historyPageLabel(), tr('Page %d/%d', 2, 20))
        end)
    end,
    function()
        test('history: the page row is 20 px high, below the table, inside the page', function()
            local F = forge()
            local footer = F.ui:querySelector('.history-footer')
            local container = F.ui:recursiveGetChildById('forgeHistory')
            eq(container:getStyleName(), 'TibiaTableView', 'component')
            eq(#container.rows, 9, 'rows')
            eq(container.rows[1]:getHeight(), 30, 'row height')
            eq(container.headerColumns[1]:getWidth(), 149, 'date column')
            eq(container.headerColumns[2]:getWidth(), 95, 'action column')
            eq(container.headerColumns[1]:getText(), tr('Date'))
            eq(container.rows[1]:getChildByIndex(2):getText(), tr('Transfer'))
            eq(container:getHeight(), 288, 'table height')
            eq(container:getWidth(), 468, 'table width')
            -- the frame is the padding of the table: header and rows start 1 px inside it
            eq(container:getPaddingLeft(), 1, 'frame left'); eq(container:getPaddingTop(), 1, 'frame top')
            eq(container.headerRow:getX() - container:getX(), 1, 'header inside the frame (x)')
            eq(container.headerRow:getY() - container:getY(), 1, 'header inside the frame (y)')
            eq(container.rows[1]:getX() - container:getX(), 1, 'rows inside the frame')
            local separator = F.ui:querySelector('.separator')
            local previous = F.ui:querySelector('.history-footer-previous')
            eq(footer:getHeight(), 20, 'row height')
            eq(previous:getHeight(), 20, 'button height')
            eq(previous:getWidth(), 86, 'button width')
            eq(footer:getY() - (container:getY() + container:getHeight()), 5, 'space above')
            assert(footer:getY() + footer:getHeight() <= separator:getY(), 'row over the separator')
        end)
        shot('pt_history')
    end,
    function()
        local F = forge()
        test('result: a failed fusion reads "Your fusion attempt failed."', function()
            modules.game_forge.forgeResultData({ actionType = 0, convergence = false, success = false, leftItemId = 3370,
                leftTier = 1, rightItemId = 3370, rightTier = 2, bonus = 0 })
            F.result.tick = 1000
            F:resultSystemEvent()
            eq(F.result.label .. ' ' .. F.result.labelResult .. '.', tr('Your fusion attempt') .. ' ' .. tr('failed') .. '.')
            assert(F.result.labelResult == 'falhou', F.result.labelResult)
            eq(F.result.title, tr('Fusion Result'))
        end)
    end,
    function()
        test('result: the dragon sits on the top of the frame (2 px over it), centred', function()
            local dragon = forge().ui:querySelector('.result-dragon')
            local win = forge().ui:querySelector('.result-window')
            assert(dragon and dragon:isVisible(), 'no dragon')
            eq(dragon:getY() + dragon:getHeight() - win:getY(), 2, 'dragon bottom over the frame')
            eq(dragon:getX() + dragon:getWidth() / 2, win:getX() + win:getWidth() / 2, 'dragon centre')
        end)
        test('result: Close lines up with the end of the separator and stays inside the frame', function()
            local win = forge().ui:querySelector('.result-window')
            local sep = forge().ui:querySelector('.result-separator')
            local button = win:querySelector('.close-btn') -- the hidden main window has one too
            eq(button:getX() + button:getWidth(), sep:getX() + sep:getWidth(), 'right edge')
            assert(button:getY() > sep:getY() + sep:getHeight(), 'button over the separator')
            assert(win:getY() + win:getHeight() - (button:getY() + button:getHeight()) >= 10, 'button on the bottom frame')
        end)
        shot('pt_result')
    end,
    function()
        local F = forge()
        F.lastAction = { dust = 100, price = 8000000, leftItemId = 3370, leftTier = 1 }
        modules.game_forge.forgeResultData({ actionType = 0, convergence = false, success = true, leftItemId = 3370,
            leftTier = 1, rightItemId = 3370, rightTier = 2, bonus = 1, coreCount = 1 })
        F.result.tick = 1000
        F:resultSystemEvent()
        F.showResult, F.showBonus = false, true
    end,
    function()
        test('bonus: the icon of the dust is in the middle of the sentence', function()
            local line = forge().ui:querySelector('.result-bonus-sentence')
            assert(line, 'sentence')
            local before, icon, after
            for _, child in ipairs(line:getChildren()) do
                if child:getImageSource() ~= '' then icon = child elseif not before then before = child else after = child end
            end
            assert(icon, 'no icon')
            eq(icon:getWidth(), 9, 'icon');
            assert(icon:getX() >= before:getX() + before:getWidth(), 'icon after the number')
            assert(after:getX() >= icon:getX() + icon:getWidth(), 'text after the icon')
        end)
        shot('pt_bonus')
    end,
    function()
        local F = forge()
        F.lastAction = { dust = 100, price = 8000000, leftItemId = 3370, leftTier = 1 }
        modules.game_forge.forgeResultData({ actionType = 0, convergence = false, success = true, leftItemId = 3370,
            leftTier = 1, rightItemId = 3370, rightTier = 2, bonus = 9, coreCount = 1 })
        F.result.tick = 1000
        F:resultSystemEvent()
        F.showResult, F.showBonus = false, true
    end,
    function()
        test('bonus 9: the dust with the text of the refilled supply, without an icon in the sentence', function()
            local result = forge().result
            eq(result.bonusItem, 37160, 'item')
            eq(result.bonusTier, 0, 'tier')
            eq(result.bonusIcon, nil, 'icon')
            eq(result.bonusLabel, tr('Very convenient! Your dust supply has been completely refilled.'), 'text')
            assert(result.bonusLabel:find('reabastecido', 1, true), result.bonusLabel)
            assert(#result.bonusLines > 0, 'lines')
        end)
        shot('pt_bonus_dust')
    end,
    function()
        forge():closeResult()
        open('pt')
        test('opened by the button: no fusion, and the texts send the player to the forge', function()
            local F = forge()
            local request, sent = g_game.forgeRequest, 0
            g_game.forgeRequest = function() sent = sent + 1 end
            F.readOnly = true
            F:handleDescription('fusion-forge-action')
            eq(F.description, tr('Visit the Exaltation Forge to perform this action.'))
            F:handleDescription('fusion-cost-dust')
            assert(F.description:find('fazer uma fus', 1, true), F.description)
            F:handleDescription('transfer-cost-dust')
            assert(F.description:find('fazer uma transfer', 1, true), F.description)
            F:forgeAction(false)
            F:forgeAction(true)
            g_game.forgeRequest = request
            eq(sent, 0, 'requests')
        end)
    end,
    function()
        shot('pt_readonly')
    end,
    function()
        test('using the Exaltation Forge leaves the read-only state', function()
            local F = forge()
            F:__onGameStart()
            local data = F.rawOpenForgeData
            F.readOnly = true
            F.callbacks.onOpenForge(data)
            local whileOpen = F.readOnly
            F:hide()
            F.callbacks.onOpenForge(data)
            local readOnly = F.readOnly
            F.readOnly = false
            eq(whileOpen, true, 'a window already open keeps its state')
            eq(readOnly, false)
        end)
        test('0xED: the balances asked by the button of the Forge and by the Prey dialog', function()
            local protocol = ProtocolGame.create()
            protocol:setTestCapture(true)
            protocol:sendOpenPortableForge()
            eq(protocol:takeTestSent(), '\237\0\237\1\237\70\237\71\237\72', 'forge')
            protocol:sendPreyRequest()
            eq(protocol:takeTestSent(), '\237\0\237\1\237\10\237\50', 'prey')
        end)
        test('dust limit: levels, costs and the end', function()
            local conversion = forge().conversion
            for level, expected in pairs({ [0] = { 100, 25 }, [1] = { 120, 26 }, [225] = { 4600, 250 } }) do
                modules.game_forge.setDustLimitLevel(level)
                eq(conversion.dustMax, expected[1], 'limit'); eq(conversion.dustMaxIncreaseCost, expected[2], 'cost')
            end
            conversion.handleButtons()
            eq(conversion.dustMaxFrom, nil, 'maximum reached')
        end)
        open('en')
    end,
    function()
        checkLayout('en')
        local F = forge()
        test('en: official texts', function()
            F:handleDescription('convert-sliver-cost')
            eq(F.description, 'Click here to convert 50 slivers into one exalted core.')
            F:handleDescription('transfer-convergence')
            eq(F.description, 'A Convergence transfer does not reduce the tier of the consumed item.')
            eq(F:help('classification'):sub(1, 23), '- Items of classificati')
            F.description = ''
        end)
        shot('en_fusion')
    end
}

local function finish()
    g_logger.info(('LUATEST SUMMARY passed=%d failed=%d'):format(passed, failed))
    local F = forge()
    if F.ui and not F.ui:isDestroyed() then
        F:hide()
    end
    g_game.getLocalPlayer = real.getLocalPlayer
    g_game.sendForgeBrowseHistoryRequest = real.sendForgeBrowseHistoryRequest
    g_game.openPortableForgeRequest = real.openPortableForgeRequest
    if real.locale then
        modules.client_locales.setLocale(real.locale)
    end
    g_app.exit()
end

function init()
    local index = 0
    local function nextStep()
        index = index + 1
        local step = steps[index]
        if not step then
            scheduleEvent(finish, 600)
            return
        end
        local ok, err = pcall(step)
        if not ok then
            report('step ' .. index, false, err)
        end
        scheduleEvent(nextStep, 900)
    end
    scheduleEvent(function()
        g_game.setClientVersion(g_game.getFixedClientVersion())
        g_game.setProtocolVersion(1540)
        real.getLocalPlayer = g_game.getLocalPlayer
        real.sendForgeBrowseHistoryRequest = g_game.sendForgeBrowseHistoryRequest
        real.openPortableForgeRequest = g_game.openPortableForgeRequest
        real.locale = modules.client_locales.getCurrentLocale() and modules.client_locales.getCurrentLocale().name
        g_game.getLocalPlayer = function() return player end
        g_game.openPortableForgeRequest = function() end
        nextStep()
    end, 2500)
end

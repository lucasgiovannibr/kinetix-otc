-- Colour grid offline tests: TibiaColorSelectionGrid (data/styles/components/colorselectiongrid.otui,
-- modules/corelib/ui/uitibiacolorselectiongrid.lua) and the two windows that use it: outfit and "Try Hireling Dress".
--   powershell -File tools\run_lua_tests.ps1 -Suite colorgrid
-- Each result goes to the log as "LUATEST PASS|FAIL <name>". Nothing here talks to a server.

local passed, failed = 0, 0
local root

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

local UPSIDE_DOWN = '2pixel-up-frame-borderimage-upside-down'

local function image(button)
    return button:getImageSource():match('[^/]+$')
end

local function at(grid, column, line)
    return { x = grid:getX() + column * 13 + 6, y = grid:getY() + line * 13 + 6 }
end

local function allColors()
    local colors = {}
    for i = 0, 132 do
        colors[i + 1] = getOutfitColor(i)
    end
    return colors
end

local function run()
    root = g_ui.createWidget('UIWidget', rootWidget)
    root:setSize({ width = 400, height = 400 })
    local grid = g_ui.createWidget('TibiaColorSelectionGrid', root)
    grid:setColors(allColors())
    local changes = {}
    grid.onSelectedColorIndexChange = function(_, index) changes[#changes + 1] = index end

    test('official size: 19 colours of 13 px per line', function()
        eq(grid:getChildCount(), 133)
        eq(grid:getWidth(), 247); eq(grid:getHeight(), 91)
    end)

    test('the chosen colour is pressed and has a white square', function()
        local first, other = grid.buttons[1], grid.buttons[79]
        eq(grid:getSelectedColorIndex(), 0)
        eq(image(first), UPSIDE_DOWN); eq(first:getBorderTopWidth(), 1)
        grid:setSelectedColorIndex(78)
        eq(image(other), UPSIDE_DOWN); eq(other:getBorderTopWidth(), 1)
        eq(image(first), '2pixel-up-frame-borderimage'); eq(first:getBorderTopWidth(), 0)
    end)

    test('index outside the list is limited, same index does not warn', function()
        grid:setSelectedColorIndex(500); eq(grid:getSelectedColorIndex(), 132)
        grid:setSelectedColorIndex(-3); eq(grid:getSelectedColorIndex(), 0)
        changes = {}
        grid:setSelectedColorIndex(0)
        eq(#changes, 0)
    end)

    test('press and drag', function()
        changes = {}
        eq(grid:onMousePress(at(grid, 2, 0), MouseRightButton), false); eq(#changes, 0, 'right button')
        eq(grid:onMouseMove(at(grid, 4, 0)), false); eq(#changes, 0, 'mouse only passing')
        grid:onMousePress(at(grid, 2, 1), MouseLeftButton)
        eq(changes[1], 21)
        grid.isPressed = function() return true end
        grid:onMouseMove(at(grid, 3, 1)); grid:onMouseMove(at(grid, 3, 1))
        eq(changes[2], 22); eq(#changes, 2, 'only one warning per colour')
        grid:onMouseMove({ x = grid:getX() + 900, y = grid:getY() - 50 })
        eq(grid:getSelectedColorIndex(), 18, 'out of the grid: the nearest one')
        grid:onMouseMove({ x = grid:getX() - 900, y = grid:getY() + 900 })
        eq(grid:getSelectedColorIndex(), 114)
        grid.isPressed = nil
    end)

    test('incomplete last line', function()
        local small = g_ui.createWidget('TibiaColorSelectionGrid', root)
        small:setColors({ 'red', 'green', 'blue' })
        eq(small:getWidth(), 39); eq(small:getHeight(), 13)
        small:setColors({ unpack(allColors(), 1, 20) })
        eq(small:getWidth(), 247); eq(small:getHeight(), 26)
        small:selectColorAt(at(small, 5, 1)); eq(small:getSelectedColorIndex(), 0, 'empty place')
        small:selectColorAt(at(small, 0, 1)); eq(small:getSelectedColorIndex(), 19)
    end)

    test('hireling window: each part keeps its colour', function()
        local w = modules.game_store.createTryHirelingWindow('Servant', 1, { head = 5, body = 114, legs = 3, feet = 4 })
        local palette = w:getChildById('colors')
        eq(palette:getSelectedColorIndex(), 5)
        w:getChildById('body'):onClick(); eq(palette:getSelectedColorIndex(), 114)
        palette:setSelectedColorIndex(40)
        w:getChildById('head'):onClick(); eq(palette:getSelectedColorIndex(), 5)
        w:getChildById('body'):onClick(); eq(palette:getSelectedColorIndex(), 40)
        eq(palette:isEnabled(), true)
        for _, cell in ipairs(w:getChildById('list'):getChildren()) do
            if cell.dress.name == 'Dragon' then cell:onClick() end
        end
        eq(palette:isEnabled(), false, 'a dress without colours')
        w:destroy()
    end)

    test('outfit window: new colour repaints the list and keeps the search', function()
        local outfits = modules.game_outfit
        local getPlayer, save = g_game.getLocalPlayer, outfits.saveSettings
        outfits.saveSettings = function() end -- the file of the user is not touched
        g_game.getLocalPlayer = function()
            return { isMounted = function() return false end }
        end
        local ok, err = pcall(function()
            local worn = { type = 128, head = 78, body = 69, legs = 58, feet = 76, addons = 0, mount = 0, familiar = 0 }
            outfits.create({ getOutfit = function() return worn end },
                { { 128, 'Citizen', 0 }, { 129, 'Hunter', 0 }, { 130, 'Mage', 0 } }, nil, {}, {}, {}, {}, {}, {})
            local w = rootWidget:getChildById('outfitWindow')
            local palette, list = w:recursiveGetChildById('colors'), w:recursiveGetChildById('list')
            eq(palette:getSelectedColorIndex(), 78)
            w:recursiveGetChildById('search'):setText('hunt')
            local hunter = list:getChildByIndex(2)
            palette:setSelectedColorIndex(94)
            eq(w:recursiveGetChildById('search'):getText(), 'hunt')
            eq(list:getChildByIndex(2) == hunter, true, 'same cell')
            eq(list:getChildByIndex(1):isVisible(), false)
            eq(hunter.outfit:getCreature():getOutfit().head, 94)
            eq(w:recursiveGetChildById('view').creature:getCreature():getOutfit().head, 94, 'preview')
            w:recursiveGetChildById('feet'):onClick(); eq(palette:getSelectedColorIndex(), 76)
            outfits.destroy()
        end)
        g_game.getLocalPlayer, outfits.saveSettings = getPlayer, save
        if not ok then error(err, 0) end
    end)

    root:destroy()
end

function init()
    scheduleEvent(function()
        local ok, err = pcall(run)
        if not ok then
            failed = failed + 1
            g_logger.info('LUATEST FAIL setup ' .. tostring(err))
        end
        g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
        scheduleEvent(function() g_app.exit() end, 300)
    end, 3000)
end

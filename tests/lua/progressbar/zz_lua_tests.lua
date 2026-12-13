-- Progress bar offline tests: TibiaProgressBar and TibiaProgressBarOrangeToGreen (data/styles/components/progressbar.otui,
-- modules/corelib/ui/uiprogressbar.lua), and the Wheel of Destiny and Imbuing bars that use them.
--   powershell -File tools\run_lua_tests.ps1 -Suite progressbar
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

local ORANGE, GREEN = 'progressbar-orange-large', 'progressbar-green-large'

local function colour(bar)
    return bar.fill:getImageSource():match('[^/]+$')
end

local function newBar(style, width)
    local bar = g_ui.createWidget(style, root)
    if width then
        bar:setWidth(width)
    end
    return bar
end

local function run()
    root = g_ui.createWidget('UIWidget', rootWidget)
    root:setSize({ width = 400, height = 400 })

    test('orange to green: official size', function()
        local bar = newBar('TibiaProgressBarOrangeToGreen')
        eq(bar:getWidth(), 150); eq(bar:getHeight(), 14)
        eq(colortostring(bar.label:getColor()):lower():sub(1, 7), '#c0c0c0')
    end)

    test('orange to green: green only when complete, and back', function()
        local bar = newBar('TibiaProgressBarOrangeToGreen', 102)
        bar:setValue(1, 0, 50); eq(colour(bar), ORANGE, '1'); eq(bar.fill:getWidth(), 2)
        bar:setValue(49, 0, 50); eq(colour(bar), ORANGE, '49'); eq(bar.fill:getWidth(), 98)
        bar:setValue(50, 0, 50); eq(colour(bar), GREEN, '50'); eq(bar.fill:getWidth(), 100)
        bar:setValue(50, 0, 200); eq(colour(bar), ORANGE, 'next level'); eq(bar.fill:getWidth(), 25)
    end)

    test('orange to green: empty bar has no fill', function()
        local bar = newBar('TibiaProgressBarOrangeToGreen', 102)
        bar:setValue(0, 0, 50); eq(bar.fill:isExplicitlyVisible(), false)
    end)

    test('the other bars keep their colour when complete', function()
        local bar = newBar('TibiaProgressBar', 102)
        bar:setPercent(100); eq(colour(bar), ORANGE)
        bar:setFillSource('/images/bars/progressbar-red-large'); eq(colour(bar), 'progressbar-red-large')
        bar:setPercent(50); eq(colour(bar), 'progressbar-red-large')
    end)

    test('Wheel: both panels turn green at the full slice', function()
        local wheel = modules.game_wheel
        local window = wheel.wheelWindow:recursiveGetChildById('dedicationPb') and wheel.wheelWindow
        for id, set in pairs({ dedicationPb = wheel.WheelOfDestiny.setSliceProgress,
            dedicationPB2 = wheel.WheelOfDestiny.setHoverProgress }) do
            local bar = window:recursiveGetChildById(id)
            set(30, 50); eq(colour(bar), ORANGE, id); eq(bar.label:getText(), '30 / 50')
            set(50, 50); eq(colour(bar), GREEN, id); eq(bar.label:getText(), '50 / 50')
            set(0, 50); eq(bar.fill:isExplicitlyVisible(), false, id)
        end
    end)

    test('the fill is rounded, as the official print (3.9 px shows 4)', function()
        local bar = newBar('TibiaProgressBarSmall', 756)
        bar:setValue(10341, 0, 2000000); eq(bar.fill:getWidth(), 4)
        bar:setValue(0, 0, 2000000); eq(bar.fill:isVisible(), false)
    end)

    test('segmented: steps, filler and fill', function()
        local bar = newBar('TibiaProgressBarSegmented', 756)
        bar:setModel({ 1750, 25000, 100000 }, 7)
        eq(bar:getHeight(), 20); eq(bar:getChildCount(), 4, 'three steps and the empty one')
        bar:setTotalProgress(10341)
        local widths = {}
        for i, segment in ipairs(bar.segments) do
            widths[i] = segment.fill:isVisible() and segment.fill:getWidth() or 0
            eq(segment:getWidth(), 108); eq(segment:getMarginLeft(), (i - 1) * 108)
        end
        eq(table.concat(widths, ','), '106,39,0')
        eq(bar.filler:getMarginLeft(), 324); eq(bar.filler:getWidth(), 432); eq(bar.filler.fill:isVisible(), false)
        local info = bar:getSegmentInfo(2)
        eq(info.min, 1750); eq(info.max, 25000); eq(info.remaining, 14659); eq(info.unlocked, false)
        eq(bar:getSegmentInfo(1).unlocked, true)
    end)

    test('segmented: other colour only when everything is complete', function()
        local bar = newBar('TibiaProgressBarSegmented', 300)
        bar:setModel({ 10, 20 })
        eq(bar:hasFiller(), false)
        bar:setTotalProgress(19); eq(colour(bar.segments[1]), ORANGE)
        bar:setTotalProgress(20); eq(colour(bar.segments[1]), GREEN); eq(colour(bar.segments[2]), GREEN)
    end)

    test('segmented: the last step takes the pixels that are left', function()
        local bar = newBar('TibiaProgressBarSegmented', 100)
        bar:setModel({ 1, 2, 3 })
        local x, width = bar:getSegmentGeometry(3)
        eq(x, 66); eq(width, 34); eq(bar.segments[3]:getWidth(), 34)
    end)

    test('Imbuing: the time bar is orange even when untouched', function()
        local imbuement = { id = 1, name = 'Basic Strike', description = '', group = 'Basic', imageId = 1,
            duration = 72000, sources = {}, cost = 0 }
        for _, remaining in ipairs({ 72000, 36000 }) do
            signalcall(g_game.onImbuementItem, 3288, 0, 2, { [0] = { imbuement, remaining, 15000 } }, {}, {})
            local bar = rootWidget:recursiveGetChildById('clearPanel'):getChildById('timeBar')
            eq(colour(bar), ORANGE, remaining); eq(bar.value, remaining)
        end
        g_app.doScreenshot('progressbar_imbuing.png')
    end)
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

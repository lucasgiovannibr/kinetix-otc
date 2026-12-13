-- HTML/CSS engine offline tests: a minimal page (zz_lua_tests_page.html) isolates how the layout places vertical
-- margins, absolute boxes and the own children of a component, against what a browser does.
--   powershell -File tools\run_lua_tests.ps1 -Suite htmlmotor
-- Each result goes to the log as "LUATEST PASS|FAIL <name>". The page is copied by the runner to
-- modules/zz_lua_tests and removed after the run. Screenshot "wtest_htmlmotor.png" goes to the configuration folder.

local passed, failed = 0, 0
local htmlId, page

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

local function w(id)
    local widget = page:querySelector('#' .. id)
    assert(widget, 'no #' .. id)
    return widget
end

-- distance from the bottom of one box to the top of the next one
local function gap(upper, lower)
    return w(lower):getY() - (w(upper):getY() + w(upper):getHeight())
end

local function dump()
    for _, id in ipairs({ 'a1', 'a2', 'b1', 'b2', 'c1', 'c2', 'd1', 'd2', 'e1', 'e2', 'f0', 'f1', 'f2', 'g1', 'g2',
        'p5', 'p5in', 'abs5', 'q5', 'q5in', 'abs5b', 'r5', 'r5a', 'r5abs', 'r5b', 't5', 't5abs', 'u5', 'u5abs', 'v5', 'v5abs', 'c6', 'c6in' }) do
        local widget = page:querySelector('#' .. id)
        if widget then
            local r = widget:getRect()
            g_logger.info(('WTEST %s x=%d y=%d w=%d h=%d ml=%d mt=%d'):format(id, r.x, r.y, r.width, r.height, widget:getMarginLeft(), widget:getMarginTop()))
        end
    end
    local title = w('c6'):getChildById('title')
    if title then
        g_logger.info(('WTEST c6 title y=%d h=%d'):format(title:getY() - w('c6'):getY(), title:getHeight()))
    end
end

local steps = {
    function()
        g_ui.importStyle('/mods/zz_lua_tests/zz_lua_tests_styles.otui')
        htmlId = g_html.load('zz_lua_tests', 'zz_lua_tests_page.html', g_ui.getRootWidget())
        page = g_html.getRootWidget(htmlId)
        assert(page, 'page not loaded')
    end,
    function()
        dump()
        -- item 4
        test('margin: margin-bottom pushes the next block', function() eq(gap('a1', 'a2'), 5) end)
        test('margin: margin-top moves the block down', function() eq(gap('b1', 'b2'), 5) end)
        test('margin: two touching vertical margins collapse to the larger', function() eq(gap('c1', 'c2'), 5) end)
        test('margin: margin-bottom of a component pushes the next one', function() eq(gap('d1', 'd2'), 2) end)
        test('margin: margin-top of a component after a component', function() eq(gap('e1', 'e2'), 2) end)
        test('margin: margin-top inside a box of a flex row', function() eq(gap('f1', 'f2'), 2) end)
        test('margin: margin-top of a block after an inline-block', function() eq(gap('g1', 'g2'), 4) end)
        -- item 5
        test('absolute: placed from the padding edge of the nearest positioned ancestor', function()
            eq(w('abs5'):getX() - w('p5'):getX(), 5, 'left'); eq(w('abs5'):getY() - w('p5'):getY(), 5, 'top')
        end)
        test('absolute: a positioned parent is the reference, not the one above', function()
            eq(w('abs5b'):getX() - w('q5in'):getX(), 5, 'left'); eq(w('abs5b'):getY() - w('q5in'):getY(), 5, 'top')
        end)
        test('absolute: takes no room in the flow', function()
            eq(gap('r5a', 'r5b'), 0, 'gap')
            eq(w('r5abs'):getY(), w('r5'):getY(), 'top')
        end)
        local function at(child, parent, x, y)
            eq(w(child):getX() - w(parent):getX(), x, child .. ' left'); eq(w(child):getY() - w(parent):getY(), y, child .. ' top')
        end
        test('absolute: a component placed absolutely', function() at('t5abs', 't5', 2, 2) end)
        test('absolute: inside a component with its own padding', function() at('u5abs', 'u5', 2, 2) end)
        test('absolute: a component inside a component (forge button overlay)', function() at('v5abs', 'v5', 1, 1) end)
        -- item 6
        test("component: its own anchored child stays out of the page flow", function()
            eq(w('c6in'):getY(), w('c6'):getY(), 'content top')
            local title = w('c6'):getChildById('title')
            assert(title, 'no title child')
            eq(title:getY(), w('c6'):getY(), 'title top'); eq(title:getHeight(), 22, 'title height')
        end)
        g_app.doScreenshot('wtest_htmlmotor.png')
        -- a text change makes the layout measure the absolute boxes again (UIWidget::updateSize)
        for _, id in ipairs({ 't5abs', 'u5abs', 'v5abs', 'abs5' }) do w(id):setText('x') end
    end,
    function()
        dump()
        local function at(child, parent, x, y)
            eq(w(child):getX() - w(parent):getX(), x, child .. ' left'); eq(w(child):getY() - w(parent):getY(), y, child .. ' top')
        end
        test('absolute: left/top are not counted twice after the layout measures the box again', function()
            at('t5abs', 't5', 2, 2); at('u5abs', 'u5', 2, 2); at('v5abs', 'v5', 1, 1); at('abs5', 'p5', 5, 5)
        end)
    end
}

local function finish()
    g_logger.info(('LUATEST SUMMARY passed=%d failed=%d'):format(passed, failed))
    if htmlId then
        g_html.destroy(htmlId)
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
    scheduleEvent(nextStep, 2500)
end

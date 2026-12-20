-- Dialog stack offline tests: only the dialog opened last is on the screen, closing it brings back the previous one.
--   powershell -File tools\run_lua_tests.ps1 -Suite dialogstack
-- Screenshots go to the client config folder as wtest_stack_*.png.

local passed, failed = 0, 0
local function test(name, fn)
    local ok, err = pcall(fn)
    if ok then passed = passed + 1; g_logger.info('LUATEST PASS ' .. name)
    else failed = failed + 1; g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(err)) end
end
local function eq(a, b, label)
    if a ~= b then error((label or 'value') .. ': expected ' .. tostring(b) .. ', got ' .. tostring(a), 2) end
end

local steps = {}
local function step(fn) steps[#steps + 1] = fn end
local s = {}

local function dialog(style, w, h)
    local window = g_ui.createWidget(style or 'TibiaMainDialog', rootWidget)
    if not style or style == 'TibiaMainDialog' then
        window:setText('Dialog ' .. w)
        window:setSize({ width = w, height = h })
    end
    return window
end
local function shown(window) return window:isVisible() and window:getOpacity() > 0 and window:isEnabled() end
local function covered(window)
    return window:isVisible() and UIDialogStack.isCovered(window) and window:getOpacity() == 0 and not window:isEnabled()
end
-- dialogs drawn right now, anywhere in the tree
local function drawn()
    local list = {}
    for _, w in ipairs(rootWidget:getChildren()) do
        if w.dialogStack and shown(w) then list[#list + 1] = w:getId() end
    end
    return list
end

step(function()
    s.alreadyOpen = #drawn()
    s.a = dialog('TibiaMainDialog', 600, 400)
    s.a.changes = 0
    connect(s.a, { onVisibilityChange = function(w) w.changes = w.changes + 1 end })
    s.button = g_ui.createWidget('TibiaButton', s.a)
    s.button:setText('A')
    s.button:resize(60, 20)
    s.button:setPosition({ x = s.a:getX() + 20, y = s.a:getY() + 60 })
end)

step(function()
    test('one dialog stays as it was', function() eq(shown(s.a), true, 'A shown'); eq(UIDialogStack.getTop(), s.a, 'top') end)
    s.b = dialog('TibiaMainDialog', 300, 200)
end)

step(function()
    test('the second covers the first', function()
        eq(shown(s.b), true, 'B shown'); eq(covered(s.a), true, 'A covered')
        eq(#drawn(), 1, 'dialogs drawn (' .. table.concat(drawn(), ', ') .. ')')
        eq(s.b:isFocused(), true, 'B focused')
    end)
    test('the module of the covered window sees it open', function()
        eq(s.a:isVisible(), true, 'isVisible'); eq(s.a.changes, 0, 'onVisibilityChange calls')
    end)
    test('a covered window takes no click', function()
        s.button:breakAnchors()
        s.button:setPosition({ x = s.a:getX() + 20, y = s.a:getY() + 60 })
        local pos = { x = s.a:getX() + 25, y = s.a:getY() + 65 }
        assert(not s.b:containsPoint(pos), 'point under B')
        local hit = rootWidget:recursiveGetChildByPos(pos, false)
        assert(not hit or not hit:isEnabled(), 'enabled widget under the mouse: ' .. (hit and hit:getId() .. ' ' .. hit:getClassName() or ''))
    end)
    g_app.doScreenshot('wtest_stack_two.png')
    s.box = displayInfoBox('Title', 'Message over both')
end)

step(function()
    test('message box covers both', function()
        eq(shown(s.box), true, 'box'); eq(covered(s.a), true, 'A'); eq(covered(s.b), true, 'B'); eq(#drawn(), 1, 'drawn')
    end)
    g_app.doScreenshot('wtest_stack_box.png')
    s.b:hide() -- closed by its module while covered
    s.box:ok()
end)

step(function()
    test('closed while covered does not come back, the one before does', function()
        eq(s.b:isVisible(), false, 'B'); eq(UIDialogStack.isCovered(s.b), false, 'B state'); eq(shown(s.a), true, 'A')
        eq(s.a:isFocused(), true, 'A focused')
    end)
    s.b:show()
end)

step(function()
    test('shown again', function() eq(shown(s.b), true, 'B'); eq(covered(s.a), true, 'A') end)
    s.a:setOpacity(0.5) -- kept for later
    test('opacity set while covered waits', function() eq(s.a:getOpacity(), 0) end)
    s.a:raise()
end)

step(function()
    test('raise of a covered window swaps them', function()
        eq(covered(s.b), true, 'B'); eq(UIDialogStack.getTop(), s.a, 'top')
        assert(math.abs(s.a:getOpacity() - 0.5) < 0.01, 'opacity ' .. s.a:getOpacity())
    end)
    s.a:lock()
    s.a:unlock() -- enables every sibling
end)

step(function()
    s.c = dialog('TibiaMainDialog', 200, 150)
    s.c:lock()
    s.c:hide()
    s.c:unlock()
end)

step(function()
    test('lock and unlock of another window', function()
        eq(covered(s.b), true, 'B still covered'); eq(s.a:isEnabled(), true, 'A enabled')
    end)
    -- a module that replaces onDestroy
    s.c:show()
    s.c.onDestroy = function() end
end)

step(function()
    test('third on top', function() eq(shown(s.c), true, 'C'); eq(covered(s.a), true, 'A') end)
    s.c:destroy()
end)

step(function()
    test('destroyed with its own onDestroy', function() assert(s.a:getOpacity() > 0, 'A did not come back') end)
    s.tool = dialog('TibiaMainDialog', 150, 150)
    s.tool.dialogStack = false
    s.mini = g_ui.createWidget('MiniWindow', rootWidget)
end)

step(function()
    test('window out of the stack and mini window cover nothing', function()
        eq(shown(s.tool), true, 'tool'); eq(UIDialogStack.getTop(), s.a, 'top'); assert(s.a:getOpacity() > 0, 'A covered')
    end)
    s.tool:destroy(); s.mini:destroy(); s.a:destroy(); s.b:destroy()
end)

-- real windows, all opened at once
local function openReal(name, fn)
    step(function()
        s.previous = UIDialogStack.getTop()
        local ok, err = pcall(fn)
        if not ok then g_logger.info('WTEST ' .. name .. ' did not open offline: ' .. tostring(err)) end
    end)
    step(function()
        local list = drawn()
        g_logger.info('WTEST ' .. name .. ' drawn: ' .. table.concat(list, ', '))
        test(name .. ': one dialog on the screen', function() eq(#list, 1, 'drawn'); assert(UIDialogStack.getTop() ~= s.previous, 'did not open') end)
        g_app.doScreenshot('wtest_stack_' .. name .. '.png')
    end)
end
openReal('options', function() modules.client_options.show() end)
openReal('compendium', function() modules.game_compendium.show() end)
openReal('about', function() modules.client_options.showAboutDialog() end)
openReal('serverlist', function() modules.client_serverlist.ServerList.show() end)
openReal('confirm', function() s.confirm = displayGeneralBox('Confirm', 'Are you sure?', { { text = 'Yes', callback = function() end } }) end)

step(function()
    s.before = UIDialogStack.getTop()
    s.confirm:destroy()
end)
step(function()
    test('closing the confirmation gives the last real window back', function()
        eq(#drawn(), 1, 'drawn'); assert(UIDialogStack.getTop() and UIDialogStack.getTop() ~= s.before, 'no window came back')
    end)
    g_app.doScreenshot('wtest_stack_back.png')
end)

-- the button of a window that another one covers
step(function() modules.client_options.toggle() end)
step(function()
    test('toggle brings a covered window to the front', function()
        eq(UIDialogStack.getTop():getId(), 'optionsWindow', 'top'); eq(#drawn(), 1, 'drawn')
    end)
    modules.client_options.toggle()
end)
step(function()
    test('toggle again closes it', function()
        eq(#drawn(), 1, 'drawn'); assert(UIDialogStack.getTop():getId() ~= 'optionsWindow', 'still open')
    end)
end)

step(function()
    g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
    g_app.exit()
end)

function init()
    local i = 0
    local function nextStep()
        i = i + 1
        if steps[i] then
            local ok, err = pcall(steps[i])
            if not ok then test('step ' .. i, function() error(err, 0) end) end
            scheduleEvent(nextStep, 600)
        end
    end
    scheduleEvent(nextStep, 3000)
end

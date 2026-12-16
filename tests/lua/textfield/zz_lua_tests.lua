-- Text field offline tests: the text of a one line field stays in the middle of the frame and no letter is cut
-- (data/styles/components/textfield.otui, UITextEdit). Screenshots wtest_textfield*.png, no server.
--   powershell -File tools\run_lua_tests.ps1 -Suite textfield

local passed, failed = 0, 0
local function test(name, fn)
    local ok, detail = pcall(fn)
    if ok then passed = passed + 1; g_logger.info('LUATEST PASS ' .. name)
    else failed = failed + 1; g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(detail)) end
end
local function eq(a, b, label)
    if a ~= b then error((label or 'value') .. ': expected ' .. tostring(b) .. ', got ' .. tostring(a), 2) end
end

local TEXT = 'Texto grande gjpqy Q|() \193\199'
local steps, box, focused, online = {}, nil, nil, nil
local function step(fn) steps[#steps + 1] = fn end

local function field(style, x, y, height, text, setup)
    local widget = g_ui.createWidget(style, box)
    widget:breakAnchors()
    widget:setSize({ width = 200, height = height })
    widget:setPosition({ x = x, y = y })
    widget:setText(text)
    if setup then setup(widget) end
    return widget
end

step(function()
    g_game.setClientVersion(g_game.getFixedClientVersion())
    if EnterGame and EnterGame.hide then EnterGame.hide() end
    box = g_ui.createWidget('UIWidget', rootWidget)
    box:setSize({ width = 480, height = 260 })
    box:setPosition({ x = 0, y = 0 })
    box:setBackgroundColor('#484848')
    box:raise()
    for i, height in ipairs({ 16, 18, 20, 22 }) do
        local y = 10 + (i - 1) * 30
        field('TibiaTextField', 10, y, height, TEXT)
        field('TibiaTextField', 230, y, height, '', function(w) w:mergeStyle({ ['placeholder'] = 'Type gjpqy here' }) end)
    end
    field('TibiaTextField', 10, 130, 16, TEXT)
    field('TibiaTextField', 230, 130, 16, TEXT, function(w) w:setTextAlign(AlignRightCenter) end)
    field('MultilineTextEdit', 10, 160, 16, TEXT)
    field('MultilineTextEdit', 230, 160, 48, TEXT .. '\n' .. TEXT)
    field('TibiaTextSearchField', 10, 220, 20, TEXT)
    focused = field('TibiaTextField', 230, 220, 16, TEXT)
    box:focus(); focused:focus()
    test('one line field: only the frame is taken from the text area', function()
        local w = box:getFirstChild()
        eq(w:getPaddingTop(), 1, 'top'); eq(w:getPaddingBottom(), 1, 'bottom')
    end)
end)
-- caret and selection stay inside the frame (the caret blinks, 333 ms on and off: one of the two has it)
step(function()
    focused:setCursorPos(5)
    scheduleEvent(function() g_app.doScreenshot('wtest_textfield.png') end, 50)
    scheduleEvent(function() g_app.doScreenshot('wtest_textfield_caret.png') end, 383)
end)
step(function()
    focused:setSelection(0, 12)
    scheduleEvent(function() g_app.doScreenshot('wtest_textfield_selection.png') end, 100)
end)
step(function()
    box:destroy()
    modules.game_interface.show()
    online = g_game.isOnline
    g_game.isOnline = function() return true end
    for _, child in ipairs(rootWidget:getChildren()) do
        if child ~= modules.game_interface.getRootPanel() then child:hide() end
    end
    local edit = modules.game_console.consoleTextEdit
    edit:setText('Texto de teste, grande teste, linha texto jpqy Q')
    test('console field', function() eq(edit:getHeight(), 16, 'height') end)
end)
step(function() g_app.doScreenshot('wtest_textfield_chat.png') end)
step(function()
    g_game.isOnline = online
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
            scheduleEvent(nextStep, 500)
        end
    end
    scheduleEvent(nextStep, 3000)
end

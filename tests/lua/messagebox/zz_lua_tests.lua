-- Order of the buttons of the message boxes: as in the official client the action comes first and Cancel or No last.
--   powershell -File tools\run_lua_tests.ps1 -Suite messagebox
-- Each result goes to the log as "LUATEST PASS|FAIL <name>". Nothing here talks to a server.

local passed, failed = 0, 0

local function test(name, fn)
    local ok, err = pcall(fn)
    if ok then passed = passed + 1 else failed = failed + 1 end
    g_logger.info('LUATEST ' .. (ok and 'PASS ' or 'FAIL ') .. name .. (ok and '' or ' ' .. tostring(err)))
end

local function eq(actual, expected, label)
    if actual ~= expected then
        error((label or 'value') .. ': expected ' .. tostring(expected) .. ', got ' .. tostring(actual), 2)
    end
end

local function sources(dir, found)
    for _, name in ipairs(g_resources.listDirectoryFiles(dir, false, false)) do
        local path = dir .. '/' .. name
        if name:find('%.lua$') then
            found[#found + 1] = path
        elseif g_resources.directoryExists(path) then
            sources(path, found)
        end
    end
    return found
end

local steps = {}
local boxes = {}
local pressed = {}

steps[1] = function()
    for count = 1, 3 do
        local buttons = {}
        for i = 1, count do
            buttons[i] = { text = 'B' .. i, callback = function() pressed[#pressed + 1] = i end }
        end
        boxes[count] = displayGeneralBox('Order', 'Text of the box', buttons)
    end
end

steps[2] = function()
    test('the buttons go from left to right in the order given, the last at the right border', function()
        for count, box in ipairs(boxes) do
            local list = box.holder:getChildren()
            eq(#list, count, 'buttons')
            for i, button in ipairs(list) do
                eq(button:getText(), 'B' .. i)
                if i > 1 then
                    eq(button:getX() - (list[i - 1]:getX() + list[i - 1]:getWidth()), 9, 'gap ' .. count .. '/' .. i)
                end
            end
            local last = list[count]
            eq(last:getX() + last:getWidth(), box.holder:getX() + box.holder:getWidth() - box.holder:getPaddingRight(), 'right border')
            assert(list[1]:getX() >= box:getX(), 'inside the box')
            signalcall(last.onClick, last)
            eq(pressed[#pressed], count, 'callback')
        end
        g_app.doScreenshot('wtest_messagebox.png')
    end)

    test('no screen gives Cancel or No before the action', function()
        local wrong, seen = {}, 0
        for _, path in ipairs(sources('/modules', {})) do
            local text = g_resources.readFileContents(path)
            for call in text:gmatch('displayGeneralBox(%b())') do
                local list = {}
                for label in call:gmatch('text%s*=%s*(.-)%s*,%s*callback') do list[#list + 1] = label end
                if #list > 1 then
                    seen = seen + 1
                    for i = 1, #list - 1 do
                        if list[i]:find('[\'"]Cancel[\'"]') or (list[i]:find('[\'"]No[\'"]') and i == 1) then
                            wrong[#wrong + 1] = path
                        end
                    end
                end
            end
        end
        assert(seen >= 25, 'only ' .. seen .. ' boxes read')
        eq(table.concat(wrong, ' '), '', 'reversed')
    end)
end

local index = 0
local function nextStep()
    index = index + 1
    local step = steps[index]
    if not step then
        for _, box in ipairs(boxes) do box:destroy() end
        g_logger.info(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
        scheduleEvent(function() g_app.exit() end, 500)
        return
    end
    local ok, err = pcall(step)
    if not ok then
        failed = failed + 1
        g_logger.info('LUATEST FAIL step ' .. index .. ' ' .. tostring(err))
    end
    scheduleEvent(nextStep, 500)
end

function init()
    scheduleEvent(nextStep, 2500)
end

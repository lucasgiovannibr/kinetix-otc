-- Start Your Journey and Create a new Character against the REAL local site (Services.createAccount in init.lua).
-- Only read requests: it opens the windows and checks email/password/name, but creates nothing.
-- Needs the site running (php artisan serve on 127.0.0.1:8000).
--   powershell -File tools\run_lua_tests.ps1 -Suite accountservice

local passed, failed = 0, 0
local function report(name, ok, detail)
    if ok then passed = passed + 1; g_logger.info('LUATEST PASS ' .. name)
    else failed = failed + 1; g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(detail or '')) end
end
local function test(name, fn) report(name, pcall(fn)) end
local function eq(a, b, label)
    if a ~= b then error((label or 'value') .. ': expected ' .. tostring(b) .. ', got ' .. tostring(a), 2) end
end

local steps = {}
local function step(fn) steps[#steps + 1] = fn end
local saved = {}

step(function()
    saved.locale = modules.client_locales.getCurrentLocale and modules.client_locales.getCurrentLocale().name
    modules.client_locales.setLocale('en')
    test('create new account button visible', function()
        local button = rootWidget:recursiveGetChildById('btnCreateNewAccount')
        assert(button and button:isVisible(), 'hidden')
    end)
    createWidgetAccount()
end)

step(function() end) -- wait for the site

step(function()
    local w = getCreateAccountWindow()
    test('start your journey opens with the site worlds', function()
        assert(w and w:isVisible(), 'not opened (site down?)')
        local label = w:recursiveGetChildById('worldLabel'):getText()
        assert(label ~= '' and label ~= '-', 'world label: ' .. label)
        g_logger.info('WTEST recommended world: ' .. label)
    end)
    if not w then return end
    w:recursiveGetChildById('emailEdit'):setText('nao-existe-' .. os.time() .. '@example.com')
    w:recursiveGetChildById('passwordEdit'):setText('Abcdefgh12')
    w:recursiveGetChildById('repeatPasswordEdit'):setText('Abcdefgh12')
    w:recursiveGetChildById('nameEdit'):setText('Rook Sample')
end)

step(function() end)

step(function()
    local w = getCreateAccountWindow()
    if not w then return end
    test('site checks email, password and name', function()
        assert(w:recursiveGetChildById('emailCheck'):isOn(), 'email refused')
        assert(w:recursiveGetChildById('passwordCheck'):isOn(), 'password refused')
        assert(not w:recursiveGetChildById('nameCheck'):isOn(), 'taken name accepted')
        focusField(w:recursiveGetChildById('nameEdit'))
        local tip = w:recursiveGetChildById('fieldTooltip'):getText()
        g_logger.info('WTEST taken name message: ' .. tip)
        assert(tip ~= '', 'no message')
    end)
    g_app.doScreenshot('wtest_live_ca.png')
    onClickSuggestName()
end)

step(function() end)

step(function()
    local w = getCreateAccountWindow()
    if not w then return end
    test('suggested name accepted', function()
        local name = w:recursiveGetChildById('nameEdit'):getText()
        g_logger.info('WTEST suggested: ' .. name)
        assert(name ~= '' and name ~= 'Rook Sample', 'no suggestion')
    end)
    destroyCreateAccount()
end)

step(function()
    if saved.locale then modules.client_locales.setLocale(saved.locale) end
    g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
    g_app.exit()
end)

function init()
    local i = 0
    local function nextStep()
        i = i + 1
        if steps[i] then
            local ok, err = pcall(steps[i])
            if not ok then report('step ' .. i, false, err) end
            scheduleEvent(nextStep, 1500)
        end
    end
    scheduleEvent(nextStep, 3000)
end

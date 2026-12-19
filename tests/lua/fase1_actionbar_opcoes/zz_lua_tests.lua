-- Phase 1, group G6 (audit 2026-12-17): action bar cooldowns (12-1, 12-4, 12-20), Options Help "Clear Cache" (13-11),
-- Misc Reset (13-12) and the SpinBox text fix (15-3). No server: the 0x5E/0x9F events are called with the values the
-- C++ parser hands to Lua, and g_settings.clear / g_app.restart are replaced while the Clear Cache box is tested.
--   powershell -File tools\run_lua_tests.ps1 -Suite fase1_actionbar_opcoes
-- Each result goes to the log as "LUATEST PASS|FAIL <name>".

local passed, failed = 0, 0
local function report(name, ok, detail)
    if ok then passed = passed + 1; g_logger.info('LUATEST PASS ' .. name)
    else failed = failed + 1; g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(detail or '')) end
end
local function test(name, fn) report(name, pcall(fn)) end
local function eq(a, b, label)
    if a ~= b then error((label or 'value') .. ': expected ' .. tostring(b) .. ', got ' .. tostring(a), 2) end
end
local function near(a, b, tolerance, label)
    if math.abs(a - b) > tolerance then
        error((label or 'value') .. ': expected ' .. tostring(b) .. ' +-' .. tolerance .. ', got ' .. tostring(a), 2)
    end
end

local steps = {}
local function step(fn) steps[#steps + 1] = fn end

local bar = modules.game_actionbar
local options = modules.client_options
local saved = {}
local TOUCHED = { 'graphicalCooldown', 'cooldownSecond', 'confirmStorePurchases', 'askBeforeStowContainerContent',
    'askBeforeSortContainerRecursive', 'askBeforeMoveContainerContentToManagedContainersRecursive',
    'stayLoggedInByDefault' }

-- a passive action button with only what updateActionPassive touches; the cooldown is a real UIProgressRect
local grayShown
local cooldown
local fakeButton

step(function()
    for _, key in ipairs(TOUCHED) do saved[key] = options.getOption(key) end
    if EnterGame and EnterGame.hide then EnterGame.hide() end
    options.setOption('graphicalCooldown', true)
    options.setOption('cooldownSecond', true)
    cooldown = UIProgressRect.create()
    rootWidget:addChild(cooldown)
    cooldown:setSize({ width = 34, height = 34 })
    cooldown:hide()
    fakeButton = {
        cache = { isPassive = true, passiveId = 1 },
        item = { text = { gray = { setVisible = function(_, visible) grayShown = visible end } } },
        cooldown = cooldown
    }
end)

-- 12-1: 0x5E type 0 (u32 current, u32 max, bool canDecay) and the ability id
step(function()
    test('12-1 0x5E: all four values are kept', function()
        bar.onPassiveData(30, 120, false, 1)
        local data = bar.passiveData
        eq(data.cooldown, 30, 'current'); eq(data.max, 120, 'max')
        eq(data.canDecay, false, 'canDecay'); eq(data.abilityId, 1, 'ability id')
        bar.onPassiveData(30, 120, 1, 1)
        eq(bar.passiveData.canDecay, true, 'canDecay as number 1')
        bar.onPassiveData(30, 120, 0, 1)
        eq(bar.passiveData.canDecay, false, 'canDecay as number 0')
    end)
    test('12-1 0x5E: canDecay false freezes the button at current/max', function()
        bar.onPassiveData(30, 120, false, 1)
        bar.updateActionPassive(fakeButton)
        near(cooldown:getPercent(), 75, 0.5, 'percent (1 - 30/120)')
        eq(cooldown:getText(), '30s', 'remaining time')
        eq(fakeButton.cache.removeCooldownEvent, nil, 'no end scheduled')
        eq(grayShown, false, 'gray hidden with max > 0')
    end)
end)
step(function()
    test('12-1 0x5E: a paused passive does not move', function()
        near(cooldown:getPercent(), 75, 0.5, 'percent after 400 ms')
        eq(cooldown:getText(), '30s', 'text after 400 ms')
    end)
    test('12-1 0x5E: canDecay true runs from current/max towards 0 in current seconds', function()
        bar.onPassiveData(30, 120, true, 1)
        bar.updateActionPassive(fakeButton)
        local percent = cooldown:getPercent()
        assert(percent >= 74.5 and percent < 77, 'start percent ' .. percent)
        near(cooldown:getDuration(), 30000, 50, 'duration')
        assert(fakeButton.cache.removeCooldownEvent, 'end scheduled')
    end)
end)
step(function()
    test('12-1 0x5E: the decaying passive moved on', function()
        assert(cooldown:getPercent() > 75, 'percent ' .. cooldown:getPercent())
    end)
    test('12-1 0x5E: max 0 clears the cooldown and grays the button', function()
        bar.onPassiveData(0, 0, false, 1)
        bar.updateActionPassive(fakeButton)
        eq(cooldown:getPercent(), 100, 'percent'); eq(cooldown:getText(), '', 'text')
        eq(grayShown, true, 'gray shown')
    end)
end)

-- 12-20: with both cooldown options off the state is kept, only the drawing is skipped
step(function()
    test('12-20 cooldown options off: spell cooldown is still cached', function()
        options.setOption('graphicalCooldown', false)
        options.setOption('cooldownSecond', false)
        bar.spellCooldownCache[1] = nil
        bar.onSpellCooldown(1, 5000)
        local cached = bar.spellCooldownCache[1]
        assert(cached, 'no cache entry')
        eq(cached.exhaustion, 5000, 'exhaustion')
    end)
    test('12-20 cooldown options off: passive state kept, button not drawn', function()
        cooldown:setPercent(100); cooldown:setText('')
        grayShown = nil
        bar.onPassiveData(30, 120, false, 1)
        bar.updateActionPassive(fakeButton)
        eq(bar.passiveData.cooldown, 30, 'state')
        eq(grayShown, false, 'gray still updated')
        eq(cooldown:getPercent(), 100, 'not drawn')
    end)
    options.setOption('graphicalCooldown', true)
    options.setOption('cooldownSecond', true)
    test('12-20 option back on: the passive is drawn from the kept state', function()
        bar.updateActionPassive(fakeButton)
        near(cooldown:getPercent(), 75, 0.5, 'percent')
    end)
end)

-- 12-4: 0x9F carries spell ids, not icon (client) ids; 0 = not learned
step(function()
    test('12-4 0x9F: spell list is matched by spell id', function()
        local spell = Spells.getSpellByIcon(1)
        assert(spell, 'no spell with id 1')
        bar.onSpellsChange(nil, { 1, 0 })
        local entry = bar.spellListData['1']
        assert(entry, 'spell id 1 missing')
        eq(entry.id, 1, 'id')
        local count = 0
        for _ in pairs(bar.spellListData) do count = count + 1 end
        eq(count, 1, 'entries (0 skipped)')
        -- the old lookup by clientId found another spell whenever icon id ~= spell id
        local byClient = Spells.getSpellByClientId(1)
        if byClient and byClient.id ~= 1 then
            eq(bar.spellListData[tostring(byClient.id)], nil, 'not the icon-id spell')
        end
    end)
end)

-- 13-11: Clear Cache asks first
local realClear, realRestart
local clears, restarts = 0, 0
local function findBox(title)
    for _, child in ipairs(rootWidget:getChildren()) do
        if child.title and child.title:getText() == title then return child end
    end
end
local function press(box, text)
    for _, button in ipairs(box.holder:getChildren()) do
        if button:getText() == text then return signalcall(button.onClick, button) end
    end
    error('no button ' .. text)
end
local function helpClearButton()
    local panel = options.panels and options.panels.miscHelp
    assert(panel, 'help page not created')
    for _, child in ipairs(panel:recursiveGetChildren()) do
        if child.getText and child:getText() == tr('Clear Cache') and child.onClick then return child end
    end
    error('no Clear Cache button')
end
step(function()
    realClear, realRestart = g_settings.clear, g_app.restart
    g_settings.clear = function() clears = clears + 1 end
    g_app.restart = function() restarts = restarts + 1 end
    options.toggle()
end)
step(function()
    test('13-11 Clear Cache: the button only opens a Yes/No box', function()
        helpClearButton():onClick()
        local box = findBox(tr('Clear Cache'))
        assert(box, 'no confirmation box')
        eq(clears, 0, 'nothing cleared yet')
        press(box, tr('No'))
        eq(findBox(tr('Clear Cache')), nil, 'closed by No')
        eq(clears, 0, 'No keeps the settings')
        helpClearButton():onClick()
        press(findBox(tr('Clear Cache')), tr('Yes'))
        eq(clears, 1, 'Yes clears')
        eq(findBox(tr('Clear Cache')), nil, 'closed by Yes')
    end)
end)
for _ = 1, 3 do step(function() end) end
step(function()
    test('13-11 Clear Cache: Yes restarts the client', function()
        eq(restarts, 1, 'restart')
    end)
    g_settings.clear, g_app.restart = realClear, realRestart
end)

-- 13-12: Reset of the Misc page restores the five options of the page
step(function()
    test('13-12 Misc Reset: every option of the page goes back to default', function()
        local stay = saved.stayLoggedInByDefault
        options.setOption('confirmStorePurchases', false)
        options.setOption('askBeforeStowContainerContent', false)
        options.setOption('askBeforeSortContainerRecursive', false)
        options.setOption('askBeforeMoveContainerContentToManagedContainersRecursive', false)
        options.setOption('stayLoggedInByDefault', not stay)
        local reset
        for _, child in ipairs(options.panels.misc:recursiveGetChildren()) do
            if child:getStyleName() == 'OptionResetButton' then reset = child end
        end
        assert(reset and reset.onReset, 'no Reset')
        reset.onReset()
        eq(options.getOption('confirmStorePurchases'), true, 'confirmStorePurchases')
        eq(options.getOption('askBeforeStowContainerContent'), true, 'askBeforeStowContainerContent')
        eq(options.getOption('askBeforeSortContainerRecursive'), true, 'askBeforeSortContainerRecursive')
        eq(options.getOption('askBeforeMoveContainerContentToManagedContainersRecursive'), true,
            'askBeforeMoveContainerContentToManagedContainersRecursive')
        eq(options.getOption('stayLoggedInByDefault'), stay, 'stayLoggedInByDefault')
    end)
    options.hide()
end)

-- 15-3: SpinBox text
local spin
step(function()
    spin = g_ui.createWidget('SpinBox', rootWidget)
end)
step(function()
    spin:setMinimum(0)
    spin:setMaximum(10)
    spin:setValue(5)
    spin:setText('5')
    test('15-3 SpinBox: invalid text goes back to the previous text', function()
        spin:setText('1,2')
        eq(spin:getText(), '5', 'text'); eq(spin:getValue(), 5, 'value')
    end)
    test('15-3 SpinBox: without focus out of range is clamped at once', function()
        spin:setText('50')
        eq(spin:getText(), '10', 'text'); eq(spin:getValue(), 10, 'value')
        spin:setText('5')
    end)
    spin:setFocusable(true)
    spin:focus()
    test('15-3 SpinBox: with focus a number above the maximum is refused (IntValidator Invalid)', function()
        assert(spin:isFocused(), 'spinbox not focused')
        spin:setText('5')
        spin:setText('50')
        eq(spin:getText(), '5', 'text back to the previous one'); eq(spin:getValue(), 5, 'value')
    end)
    test('15-3 SpinBox: with focus a number below the minimum waits for the typing to stop', function()
        spin:setMinimum(3)
        spin:setText('1')
        eq(spin:getText(), '1', 'text kept while typing')
        eq(spin:getValue(), 5, 'value unchanged yet')
    end)
end)
step(function()
    test('15-3 SpinBox: 250 ms later the text below the minimum is fixed', function()
        eq(spin:getText(), '3', 'text'); eq(spin:getValue(), 3, 'value')
    end)
    test('15-3 SpinBox: with focus empty stays empty and focus loss writes the minimum', function()
        spin:setText('')
        eq(spin:getText(), '', 'empty while focused'); eq(spin:getValue(), 3, 'value is the minimum')
        spin:setText('1')
        rootWidget:focus()
        spin:onFocusChange(false)
        eq(spin:getText(), '3', 'fixed on focus loss')
        eq(spin.correctionEvent, nil, 'pending correction cancelled')
        spin:setText('')
        spin:onFocusChange(false)
        eq(spin:getText(), '3', 'minimum on focus loss')
    end)
    spin:destroy()
end)

step(function()
    if cooldown then cooldown:destroy() end
    for _, key in ipairs(TOUCHED) do options.setOption(key, saved[key], true) end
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
            if not ok then report('step ' .. i, false, err) end
            scheduleEvent(nextStep, 400)
        end
    end
    scheduleEvent(nextStep, 3000)
end

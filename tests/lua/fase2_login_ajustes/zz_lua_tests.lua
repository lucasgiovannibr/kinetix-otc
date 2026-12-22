-- Phase 2, group G9 (login, bottom menu, Store button, Stash and Task Board) offline tests:
--   * 01-3  previewstate of the web login kept as a number; ", Preview" only in worldLabel (worldName is sent to the
--           game server on connect, so it stays clean);
--   * 01-11 "Remember Email and Password" keeps both; eye button in the password field; hidden text drawn with dots;
--   * 01-12 Welcome panel (Login / or / Create New Account, gamewindow.qml:464-530);
--   * 01-21 password limited to 29, one safeDecrypt (EnterGame.safeDecrypt), ServerList.load passes server.httpLogin;
--   * L-4   Escape clears the login mask (clearLoginMask);
--   * L-5   breathing highlight of the login calendar (newEventToday, TibiaBreathingHighlight timing);
--   * L-1   Store button highlight (golden frame + button-store-animation, 3 x 5 s + 30 s);
--   * 06-7  Stash and Task Board send 0xF5 type 3 (onRedirect) instead of opening the Market locally.
--   powershell -File tools\run_lua_tests.ps1 -Suite fase2_login_ajustes
-- Nothing is sent and the settings are not written: g_settings, g_configs and ServerList writers are replaced by
-- fakes while a test runs. Each result goes to the log as "LUATEST PASS|FAIL <name>".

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
    local ok, err = pcall(fn)
    report(name, ok, err)
end

local function eq(actual, expected, label)
    if actual ~= expected then
        error((label or 'value') .. ': expected ' .. tostring(expected) .. ', got ' .. tostring(actual), 2)
    end
end

local function near(actual, expected, label)
    if math.abs(actual - expected) > 0.001 then
        error((label or 'value') .. ': expected ' .. tostring(expected) .. ', got ' .. tostring(actual), 2)
    end
end

-- replaces fields of tables and gives back a function that puts the originals back
local function patch(list)
    local saved = {}
    for index, item in ipairs(list) do
        local target, key, value = item[1], item[2], item[3]
        saved[index] = { target, key, target[key] }
        target[key] = value
    end
    return function()
        for index = #saved, 1, -1 do
            local item = saved[index]
            item[1][item[2]] = item[3]
        end
    end
end

-- top-level widgets created while fn runs (message boxes) are destroyed afterwards
local function withoutNewBoxes(fn)
    -- by id: each getChildren() gives new userdata for the same widgets, so they cannot be table keys
    local before = {}
    for _, child in ipairs(rootWidget:getChildren()) do
        before[child:getId()] = true
    end
    local ok, err = pcall(fn)
    for _, child in ipairs(rootWidget:getChildren()) do
        if not before[child:getId()] and not child:isDestroyed() and child:getId() ~= 'welcomeDialog' then
            child:destroy()
        end
    end
    assert(ok, err)
end

-- runs fn with the writers of the settings replaced; calls.account / calls.password / calls.autologin keep the last
-- value given to ServerList
local function withFakeSettings(fn)
    local calls = {}
    local list = {
        { g_settings, 'set', function() end },
        { g_settings, 'remove', function() end },
        { g_settings, 'setNode', function() end },
        { g_configs, 'saveSettings', function() end },
    }
    if ServerList then
        table.insert(list, { ServerList, 'setServerAccount', function(_, account) calls.account = account end })
        table.insert(list, { ServerList, 'setServerPassword', function(_, password) calls.password = password end })
        table.insert(list, { ServerList, 'setServerAutologin', function(_, auto) calls.autologin = auto end })
        table.insert(list, { ServerList, 'save', function() end })
        table.insert(list, { ServerList, 'add', function() return true end })
    end
    if modules.client_options then
        table.insert(list, { modules.client_options, 'setOption', function() end })
    end
    local restore = patch(list)
    local ok, err = pcall(fn, calls)
    restore()
    assert(ok, err)
    return calls
end

local function window()
    local w = rootWidget:recursiveGetChildById('enterGame')
    assert(w, 'entergame window not found')
    return w
end

local function child(id)
    local widget = window():recursiveGetChildById(id)
    assert(widget, id .. ' not found')
    return widget
end

local EMAIL, PASSWORD = 'tester@example.com', 'not-a-real-password'
local SESSION = '{"sessionkey":"k","premiumuntil":0,"status":"active","ispremium":false}'
local CHARACTERS = '[{"name":"Tester","worldid":1,"level":8,"vocation":0,"ismaincharacter":true,"outfitid":128,' ..
    '"headcolor":0,"torsocolor":0,"legscolor":0,"detailcolor":0,"addonsflags":0}]'

local function worldsJson(previewField)
    return '[{"id":1,"name":"Testworld","externaladdressprotected":"127.0.0.1","externalportprotected":7172,' ..
        '"pvptype":0' .. (previewField or '') .. '}]'
end

-- EnterGame.loginSuccess with the given worlds and boxes; returns the characters given to CharacterList.create and
-- the ServerList calls
local function fakeLogin(worlds, remember, autoLogin)
    local captured
    local calls
    withoutNewBoxes(function()
        calls = withFakeSettings(function()
            local restore = patch({
                { CharacterList, 'create', function(characters) captured = characters end },
                { CharacterList, 'show', function() end },
                { CharacterList, 'hide', function() end },
            })
            local savedMotd = G.motdNumber
            G.motdNumber = nil
            local ok, err = pcall(function()
                child('rememberEmailBox'):setChecked(remember)
                child('autoLoginBox'):setChecked(autoLogin)
                child('accountNameTextEdit'):setText(EMAIL)
                child('accountPasswordTextEdit'):setText(PASSWORD)
                G.account, G.password, G.host, G.port = EMAIL, PASSWORD, 'f2-test-host', 7171
                G.requestId = 4242
                EnterGame.loginSuccess(4242, SESSION, worlds, CHARACTERS)
            end)
            G.motdNumber = savedMotd
            restore()
            assert(ok, err)
        end)
    end)
    assert(captured and captured[1], 'CharacterList.create was not called')
    return captured, calls
end

local function run(finish)
    local serverListModule = g_modules.getModule('client_serverlist')
    if serverListModule and not serverListModule:isLoaded() then
        serverListModule:load()
    end

    -- the login window as it was, put back at the end
    local saved = {
        email = child('accountNameTextEdit'):getText(),
        password = child('accountPasswordTextEdit'):getText(),
        remember = child('rememberEmailBox'):isChecked(),
        autoLogin = child('autoLoginBox'):isChecked(),
    }

    -- 01-3
    test('01-3 previewstate 2 is kept as a number and only the label gets ", Preview"', function()
        local characters = fakeLogin(worldsJson(',"previewstate":2'), true, false)
        eq(characters[1].previewState, 2, 'previewState')
        eq(characters[1].worldName, 'Testworld', 'worldName (sent on connect)')
        eq(characters[1].worldLabel, 'Testworld, Preview', 'worldLabel')
    end)

    test('01-3 previewstate 0 or missing: no suffix', function()
        local characters = fakeLogin(worldsJson(',"previewstate":0'), true, false)
        eq(characters[1].previewState, PreviewState.Default, 'previewState 0')
        eq(characters[1].worldLabel, 'Testworld', 'worldLabel 0')
        characters = fakeLogin(worldsJson(), true, false)
        eq(characters[1].previewState, PreviewState.Default, 'previewState missing')
        eq(characters[1].worldLabel, 'Testworld', 'worldLabel missing')
    end)

    -- 01-11
    test('01-11 the box keeps the e-mail and the password, without Auto login', function()
        local _, calls = fakeLogin(worldsJson(), true, false)
        eq(calls.account, EMAIL, 'account kept')
        eq(calls.password, PASSWORD, 'password kept')
        eq(calls.autologin, false, 'autologin')
        eq(child('accountNameTextEdit'):getText(), EMAIL, 'e-mail field')
        eq(child('accountPasswordTextEdit'):getText(), PASSWORD, 'password field')
    end)

    test('01-11 reloading the list after Create a new Character logs in with the password of the last login', function()
        fakeLogin(worldsJson(), false, false)
        eq(child('accountPasswordTextEdit'):getText(), '', 'password field cleared')
        local sentAccount, sentPassword
        local restore = patch({
            { EnterGame, 'tryHttpLogin', function() sentAccount, sentPassword = G.account, G.password end },
            { EnterGame, 'hide', function() end },
            { CharacterList, 'hide', function() end },
        })
        local ok, err = pcall(CreateCharacter.reloadCharacterList)
        restore()
        assert(ok, err)
        eq(sentAccount, EMAIL, 'account sent')
        eq(sentPassword, PASSWORD, 'password sent (not the empty field)')
    end)

    test('01-11 Auto login keeps the password (it cannot log in without it)', function()
        local _, calls = fakeLogin(worldsJson(), true, true)
        eq(calls.account, EMAIL, 'account kept')
        eq(calls.password, PASSWORD, 'password kept')
        eq(calls.autologin, true, 'autologin')
    end)

    test('01-11 Remember Email off keeps nothing', function()
        local _, calls = fakeLogin(worldsJson(), false, false)
        eq(calls.account, '', 'account kept')
        eq(calls.password, '', 'password kept')
        eq(child('accountNameTextEdit'):getText(), '', 'e-mail field')
        eq(child('accountPasswordTextEdit'):getText(), '', 'password field')
    end)

    test('unchecking the box erases what was stored', function()
        local calls = withFakeSettings(function()
            child('accountNameTextEdit'):setText(EMAIL)
            child('accountPasswordTextEdit'):setText(PASSWORD)
            child('rememberEmailBox'):setChecked(false)
            child('rememberEmailBox'):setChecked(true)
        end)
        eq(calls.account, EMAIL, 'account stored'); eq(calls.password, PASSWORD, 'password stored')
        calls = withFakeSettings(function() child('rememberEmailBox'):setChecked(false) end)
        eq(calls.account, '', 'account'); eq(calls.password, '', 'password')
    end)

    test('the box follows a stored account, and stays as it was for an account just created', function()
        withFakeSettings(function()
            EnterGame.setAccountName(g_crypt.encrypt(''))
            eq(child('rememberEmailBox'):isChecked(), false, 'erased account')
            EnterGame.setAccountName(g_crypt.encrypt(EMAIL), true)
            eq(child('rememberEmailBox'):isChecked(), false, 'account just created')
            EnterGame.setAccountName(g_crypt.encrypt(EMAIL))
            eq(child('rememberEmailBox'):isChecked(), true, 'stored account')
        end)
    end)

    test('password eye: hidden at first, shows, hides, tooltips and icon', function()
        local field = child('accountPasswordTextEdit')
        local eye = field:getChildById('revealButton')
        eq(eye:isChecked(), false, 'starts'); eq(field:isTextHidden(), true, 'hidden')
        eq(eye:getTooltip(), tr('Show Password'), 'tooltip')
        eye:onClick()
        eq(field:isTextHidden(), false, 'shown'); eq(eye:getTooltip(), tr('Hide Password'), 'tooltip shown')
        eye:onClick()
        eq(field:isTextHidden(), true, 'hidden again')
        local other = child('accountNameTextEdit'):getChildById('revealButton')
        eq(eye:getX(), other:getX(), 'same column as the e-mail eye')
        eq(eye:getX() + eye:getWidth(), field:getX() + field:getWidth() - 1, 'inside the frame')
    end)

    test('Login and Enter do nothing with an empty field', function()
        local count = 0
        local restore = patch({ { EnterGame, 'doLogin', function() count = count + 1 end } })
        local ok, err = pcall(withFakeSettings, function()
            child('rememberEmailBox'):setChecked(false)
            child('accountNameTextEdit'):setText(EMAIL)
            child('accountPasswordTextEdit'):setText('')
            child('loginButton'):onClick(); window().onEnter(window())
            eq(count, 0, 'empty password')
            child('accountPasswordTextEdit'):setText(PASSWORD)
            child('loginButton'):onClick()
            eq(count, 1, 'both filled')
        end)
        restore()
        assert(ok, err)
    end)

    test('the e-mail field takes no spaces', function()
        child('accountNameTextEdit'):setText('tes ter@exam ple.com')
        eq(child('accountNameTextEdit'):getText(), EMAIL, 'text')
    end)

    test('01-11 turning Auto login off keeps the password', function()
        local calls = withFakeSettings(function()
            child('rememberEmailBox'):setChecked(true)
            child('autoLoginBox'):setChecked(true)
            child('autoLoginBox'):setChecked(false)
        end)
        assert(calls.password ~= '', 'password erased')
        eq(calls.autologin, false, 'autologin')
    end)

    -- 01-21
    test('01-21 password field limited to 29 characters (passwordLength)', function()
        eq(child('accountPasswordTextEdit'):getMaxLength(), 29, 'max length')
    end)

    test('01-21 a single safeDecrypt, in EnterGame', function()
        eq(rawget(_G, 'safeDecrypt'), nil, 'global safeDecrypt')
        eq(EnterGame.safeDecrypt(''), '', 'empty')
        eq(EnterGame.safeDecrypt(nil), '', 'nil')
        eq(EnterGame.safeDecrypt(g_crypt.encrypt('abc@example.com')), 'abc@example.com', 'round trip')
    end)

    test('01-21 ServerList.load passes the httpLogin of each server', function()
        assert(ServerList and ServerList.getServers, 'client_serverlist not loaded')
        local servers = ServerList.getServers()
        servers['f2-http-host'] = { port = 8000, protocol = 1540, httpLogin = true }
        local args = {}
        local restore = patch({ { ServerList, 'add', function(host, port, protocol, httpLogin)
            args[host] = { httpLogin = httpLogin }
            return true
        end } })
        local ok, err = pcall(ServerList.load)
        restore()
        servers['f2-http-host'] = nil
        assert(ok, err)
        assert(args['f2-http-host'], 'server not loaded')
        eq(args['f2-http-host'].httpLogin, true, 'httpLogin')
    end)

    -- L-4
    test('L-4 Escape clears both fields when they are not remembered, and none when they are', function()
        local w = window()
        assert(type(w.onEscape) == 'function', 'no onEscape on the login window')
        withFakeSettings(function()
            child('rememberEmailBox'):setChecked(false)
            child('accountNameTextEdit'):setText(EMAIL)
            child('accountPasswordTextEdit'):setText(PASSWORD)
            w.onEscape(w)
            eq(child('accountNameTextEdit'):getText(), '', 'e-mail (not remembered)')
            eq(child('accountPasswordTextEdit'):getText(), '', 'password (not remembered)')

            child('accountNameTextEdit'):setText(EMAIL)
            child('rememberEmailBox'):setChecked(true)
            child('accountPasswordTextEdit'):setText(PASSWORD)
            w.onEscape(w)
            eq(child('accountNameTextEdit'):getText(), EMAIL, 'e-mail (remembered)')
            eq(child('accountPasswordTextEdit'):getText(), PASSWORD, 'password (remembered)')
        end)
    end)

    -- 01-12
    test('01-12 Welcome: shown only with the account service and no remembered e-mail', function()
        local services = table.copy(Services or {})
        services.createAccount = 'http://127.0.0.1/create'
        local restore = patch({ { _G, 'Services', services } })
        local ok, err = pcall(function()
            withFakeSettings(function()
                child('accountNameTextEdit'):setText('')
                eq(EnterGame.shouldShowWelcome(), true, 'empty e-mail')
                child('accountNameTextEdit'):setText(EMAIL)
                eq(EnterGame.shouldShowWelcome(), false, 'remembered e-mail')
            end)
            services.createAccount = ''
            child('accountNameTextEdit'):setText('')
            eq(EnterGame.shouldShowWelcome(), false, 'no account service')
        end)
        restore()
        assert(ok, err)
    end)

    test('01-12 Welcome: official texts and sizes; Login shows the login window', function()
        local restore = patch({
            { CharacterList, 'isVisible', function() return false end },
            { g_game, 'isOnline', function() return false end },
        })
        local ok, err = pcall(function()
            EnterGame.showWelcome()
            local dialog = rootWidget:recursiveGetChildById('welcomeDialog')
            assert(dialog, 'welcome dialog not created')
            eq(dialog:isVisible(), true, 'welcome visible')
            eq(window():isVisible(), false, 'login hidden behind the welcome')
            eq(dialog:getText(), tr('Welcome'), 'caption')
            eq(dialog:getWidth(), 260, 'width')
            local login = dialog:recursiveGetChildById('goToLoginButton')
            local create = dialog:recursiveGetChildById('goToCreateNewAccountButton')
            eq(login:getText(), tr('Login'), 'login text')
            eq(create:getText(), tr('Create New Account'), 'create text')
            eq(dialog:recursiveGetChildById('orText'):getText(), tr('or'), 'or text')
            eq(login:getHeight(), 36, 'login height')
            eq(create:getHeight(), 36, 'create height')
            EnterGame.goToLogin()
            eq(dialog:isVisible(), false, 'welcome after Login')
            eq(window():isVisible(), true, 'login after Login')
        end)
        restore()
        assert(ok, err)
    end)

    test('01-12 Welcome: Create New Account opens Start Your Journey', function()
        local opened = 0
        local restore = patch({
            { CharacterList, 'isVisible', function() return false end },
            { g_game, 'isOnline', function() return false end },
            { _G, 'createWidgetAccount', function() opened = opened + 1 end },
        })
        local ok, err = pcall(function()
            EnterGame.showWelcome()
            EnterGame.goToCreateNewAccount()
            eq(opened, 1, 'createWidgetAccount calls')
            eq(EnterGame.isWelcomeVisible(), false, 'welcome after Create')
            eq(child('btnCreateNewAccount'):isEnabled(), false, 'button disabled while the form opens')
        end)
        restore()
        ensableBtnCreateNewAccount()
        assert(ok, err)
    end)

    -- L-5
    local bottom = modules.client_bottommenu
    test('L-5 breathing timing: 2 s up and 2 s down (OutQuad), 10 times', function()
        assert(bottom and bottom.getBreathAlpha, 'client_bottommenu.getBreathAlpha missing')
        near(bottom.getBreathAlpha(0), 0, 'start')
        near(bottom.getBreathAlpha(1000), 0.75, 'half way up')
        near(bottom.getBreathAlpha(2000), 1, 'top')
        near(bottom.getBreathAlpha(3000), 0.25, 'half way down')
        near(bottom.getBreathAlpha(4000), 0, 'second loop')
        local alpha, finished = bottom.getBreathAlpha(39999)
        eq(finished, false, 'still running before 40 s')
        alpha, finished = bottom.getBreathAlpha(40000)
        near(alpha, 0, 'after 10 loops')
        eq(finished, true, 'over after 10 loops')
    end)

    test('L-5 newEventToday: an event that started at the last server save', function()
        assert(bottom and bottom.isNewEventToday, 'client_bottommenu.isNewEventToday missing')
        local now = os.time()
        local date = os.date('*t', now)
        local saved = now >= ServerTime.saveOf(date.year, date.month, date.day)
        local startDay = saved and now or now - 86400
        bottom.setEventsSchedulerCalender({
            { name = 'Old', description = '', startdate = now - 10 * 86400, enddate = now + 5 * 86400 },
        })
        eq(bottom.isNewEventToday(now), false, 'only an old event')
        bottom.setEventsSchedulerCalender({
            { name = 'Old', description = '', startdate = now - 10 * 86400, enddate = now + 5 * 86400 },
            { name = 'New', description = '', startdate = startDay, enddate = now + 5 * 86400 },
        })
        eq(bottom.isNewEventToday(now), true, 'an event of today')
        local highlight = rootWidget:recursiveGetChildById('breathingHighlight')
        assert(highlight, 'breathingHighlight widget missing')
        -- the bottom menu is the ancestor right under rootWidget; it breathes only while shown
        local top = highlight
        while top:getParent() and top:getParent() ~= rootWidget do
            top = top:getParent()
        end
        eq(bottom.isBreathing(), top:isVisible(), 'breathing follows the bottom menu')
        bottom.stopBreathing()
        eq(bottom.isBreathing(), false, 'stopped')
        bottom.setEventsSchedulerCalender({})
    end)

    -- L-1
    local mainpanel = modules.game_mainpanel
    test('L-1 Store highlight timing (ButtonHighlightAnimation.qml) and the official image', function()
        assert(mainpanel and mainpanel.getStoreHighlightPause, 'game_mainpanel.getStoreHighlightPause missing')
        eq(mainpanel.getStoreHighlightPause(1), 5020, 'after the 1st')
        eq(mainpanel.getStoreHighlightPause(2), 5020, 'after the 2nd')
        eq(mainpanel.getStoreHighlightPause(3), 35020, 'after the 3rd')
        local steps, total = mainpanel.STORE_HIGHLIGHT_STEPS, 0
        eq(#steps, 10, 'frames')
        for index, step in ipairs(steps) do
            eq(step[1], index - 1, 'frame ' .. index)
            total = total + step[2]
        end
        eq(total, 290, 'frames time')
        eq(g_resources.fileExists('/images/game/mainpanel/button-store-animation.png'), true, 'image')
    end)

    test('L-1 the "new" flag of the 0x19 turns the frame and the animation on; off turns them off', function()
        local ui = mainpanel and mainpanel.optionsController and mainpanel.optionsController.ui
        local button = ui and ui.onPanel and ui.onPanel.store and ui.onPanel.store:getChildById('Store shop')
        assert(button, 'Store button not found')
        mainpanel.onStoreButtonIndicators(false, true)
        eq(mainpanel.isStoreButtonHighlighted(), true, 'highlighted')
        local frame = button:getChildById('storeHighlightFrame')
        local animation = button:getChildById('storeHighlightAnimation')
        assert(frame and animation, 'highlight widgets missing')
        eq(frame:isExplicitlyVisible(), true, 'frame visible')
        eq(animation:isPlaying(), true, 'animation playing')
        eq(animation:getImageClip().width, 106, 'frame width')
        local flag = button:getChildById('flagNew')
        assert(flag and button:getChildIndex(flag) > button:getChildIndex(animation), 'the new flag is under the animation')
        mainpanel.onStoreButtonIndicators(false, false)
        mainpanel.onStoreButtonDeepLink(0)
        eq(mainpanel.isStoreButtonHighlighted(), true, 'kept until the Store opens')
        mainpanel.endStoreButtonHighlight()
        eq(mainpanel.isStoreButtonHighlighted(), false, 'not highlighted')
        mainpanel.onStoreButtonDeepLink(1)
        eq(mainpanel.isStoreButtonHighlighted(), true, 'a target of the 0xA8 starts it')
        mainpanel.onStoreButtonDeepLink(0)
        eq(mainpanel.isStoreButtonHighlighted(), false, 'the Home takes it away')
        mainpanel.onStoreButtonIndicators(true, false)
        eq(mainpanel.isStoreButtonHighlighted(), true, 'sale')
        mainpanel.endStoreButtonHighlight()
        eq(frame:isExplicitlyVisible(), false, 'frame hidden')
        eq(animation:isPlaying(), false, 'animation stopped')
    end)

    -- 06-7
    test('06-7 Stash and Task Board no longer open the Market locally', function()
        for _, path in ipairs({ '/modules/game_stash/game_stash.lua', '/modules/game_taskboard/controller/tab_weekly.lua' }) do
            local content = g_resources.readFileContents(path)
            assert(content and #content > 0, 'cannot read ' .. path)
            assert(not content:find('onMarketEnter({}', 1, true), path .. ' still calls onMarketEnter({}, ...)')
            assert(content:find('market.onRedirect(thingType)', 1, true), path .. ' does not call market.onRedirect')
        end
    end)

    test('06-7 onRedirect sends 0xF5 type 3 and does not show the Market', function()
        local market = modules.game_market
        assert(market and market.onRedirect, 'game_market.onRedirect missing')
        local sent = {}
        local restore = patch({ { g_game, 'browseMarket', function(...) sent[#sent + 1] = { ... } end } })
        local ok, err = pcall(market.onRedirect, { getId = function() return 3031 end })
        restore()
        assert(ok, err)
        eq(#sent, 1, 'packets')
        eq(sent[1][1], 3, 'browse type')
        eq(sent[1][2], 3031, 'item id')
        eq(sent[1][3], 0, 'tier')
        local marketWindow = market.marketWindow
        eq(marketWindow ~= nil and marketWindow:isVisible(), false, 'Market shown before the answer')
    end)

    -- put the login window back
    withFakeSettings(function()
        child('rememberEmailBox'):setChecked(saved.remember)
        child('autoLoginBox'):setChecked(saved.autoLogin)
        child('accountNameTextEdit'):setText(saved.email)
        child('accountPasswordTextEdit'):setText(saved.password)
    end)
    G.requestId = 0
    finish()
end

function init()
    scheduleEvent(function()
        local ok, err = pcall(run, function()
            g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
            scheduleEvent(function() g_app.exit() end, 300)
        end)
        if not ok then
            failed = failed + 1
            g_logger.info('LUATEST FAIL setup ' .. tostring(err))
            g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
            scheduleEvent(function() g_app.exit() end, 300)
        end
    end, 3000)
end

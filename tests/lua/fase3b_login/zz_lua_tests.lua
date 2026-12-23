-- Phase 3 part 2, group "login_web" (01-5, 01-6, 01-13, 01-14 Crash Report, 07-15, 10-9), offline:
--   powershell -File tools\run_lua_tests.ps1 -Suite fase3b_login
-- The answers below are the JSON the site writes (app\Http\Controllers\Api\
-- ClientLoginController.php): emailCodeError (line 255), deviceError (line 265), session with
-- charactertradepayments (lines 297-307, 344), returnernotification (line 336) and trusteddevicetoken (line 350),
-- worlds with restrictedstore (line 175; 'istournamentworld' is not in the client.exe 15.40 and is not read). LoginHttp.create is a fake: nothing is sent.
-- Not covered offline: the C++ (buildLoginBody, errorBody handed to EnterGame.loginFailed); checked by compiling
-- and logging in on the local site.
-- Each result goes to the log as "LUATEST PASS|FAIL <name>".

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
    report(name, pcall(fn))
end

local function eq(actual, expected, label)
    if actual ~= expected then
        error((label or 'value') .. ': expected ' .. tostring(expected) .. ', got ' .. tostring(actual), 2)
    end
end

local LOCAL_LOGIN = 'http://127.0.0.1:8000/api/login'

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

-- top-level widgets created while fn runs are destroyed afterwards
local function withoutNewBoxes(fn)
    local before = {}
    for _, child in ipairs(rootWidget:getChildren()) do
        before[child:getId()] = true
    end
    local ok, err = pcall(fn)
    for _, child in ipairs(rootWidget:getChildren()) do
        if not before[child:getId()] and not child:isDestroyed() then
            child:destroy()
        end
    end
    LoginDialogs.terminate()
    assert(ok, err)
end

local function window()
    local w = rootWidget:recursiveGetChildById('enterGame')
    assert(w, 'entergame window not found')
    return w
end

-- runs EnterGame.tryHttpLogin with a fake LoginHttp; returns the decoded fields (8th argument of httpLogin)
local function requestFields(extra)
    local fake = { args = nil }
    function fake:httpLogin(...)
        self.args = { ... }
    end
    local restore = patch({
        { LoginHttp, 'create', function() return fake end },
        { modules.game_things, 'isLoaded', function() return true end },
    })
    local ok, err = pcall(function()
        G.host, G.port = LOCAL_LOGIN, 7175
        G.account, G.password = 'tester@example.com', 'not-a-real-password'
        G.loginExtra = extra
        EnterGame.tryHttpLogin(g_game.getFixedClientVersion(), true)
    end)
    restore()
    assert(ok, err)
    assert(fake.args, 'LoginHttp:httpLogin was not called')
    eq(type(fake.args[8]), 'string', 'fields argument')
    return json.decode(fake.args[8]), fake
end

local function prepareWindow()
    local w = window()
    w:recursiveGetChildById('serverHostTextEdit'):setText(LOCAL_LOGIN)
    w:recursiveGetChildById('serverPortTextEdit'):setText('7175')
    w:recursiveGetChildById('httpLoginBox'):setChecked(true)
    w:recursiveGetChildById('accountNameTextEdit'):setText('tester@example.com')
    w:recursiveGetChildById('accountPasswordTextEdit'):setText('not-a-real-password')
end

-- answers a pending request with the error JSON of the site
local function failWith(body)
    requestFields(G.loginExtra)
    EnterGame.loginFailed(G.requestId, body.errorMessage or '', body.errorCode, json.encode(body))
end

local function run(finish)
    local savedTrusted = g_settings.getNode('trustedDevices')
    local savedSilenced = g_settings.getNumber('charactertradeDuePaymentsSilencedUntil', 0)
    prepareWindow()

    -- 01-5 ---------------------------------------------------------------------------------------------------------
    test('01-5 the request carries the official 15.40 keys and stayloggedin from the window', function()
        withoutNewBoxes(function()
            G.stayLogged = false
            local fields = requestFields()
            eq(fields.stayloggedin, false, 'stayloggedin')
            eq(fields.clienttype, 'Client', 'clienttype')
            eq(fields.clientversion, '15.40', 'clientversion')
            assert(type(fields.operatingsystem) == 'string' and fields.operatingsystem ~= '', 'operatingsystem')
            eq(fields.assetversion, tostring(g_game.getFixedClientVersion()), 'assetversion')
            eq(fields.authenticatorToken, nil, 'no OTClient authenticatorToken key')
            eq(fields.password, nil, 'password goes outside the fields (C++)')
            G.stayLogged = true
            eq(requestFields().stayloggedin, true, 'stayloggedin on')
            EnterGame.loginFailed(G.requestId, 'x', 3)
        end)
    end)

    test('01-5 one-shot keys (emailcode, Resend) go once and are kept for the answer', function()
        withoutNewBoxes(function()
            local fields = requestFields({ emailCode = '123456', emailCodeRequest = true, deviceVerificationCode = '9' })
            eq(fields.emailcode, '123456', 'emailcode')
            eq(fields.emailcoderequest, true, 'emailcoderequest')
            eq(fields.deviceverificationcode, '9', 'deviceverificationcode')
            eq(G.loginExtra, nil, 'G.loginExtra after the request')
            eq(G.lastLoginExtra.emailCode, '123456', 'kept for the answer')
            local again = requestFields()
            eq(again.emailcode, nil, 'emailcode on the next request')
            EnterGame.loginFailed(G.requestId, 'x', 3)
        end)
    end)

    test('01-13 the stored trusted device token goes in trusteddevicetoken, ciphered in the settings', function()
        withoutNewBoxes(function()
            EnterGame.setTrustedDeviceToken(LOCAL_LOGIN, 'Tester@Example.com', string.rep('ab', 32))
            local node = g_settings.getNode('trustedDevices') or {}
            for _, value in pairs(node) do
                assert(not tostring(value):find(string.rep('ab', 32), 1, true), 'token kept in the clear')
            end
            eq(requestFields().trusteddevicetoken, string.rep('ab', 32), 'trusteddevicetoken')
            EnterGame.setTrustedDeviceToken(LOCAL_LOGIN, 'tester@example.com', nil)
            eq(requestFields().trusteddevicetoken, nil, 'after removal')
            EnterGame.loginFailed(G.requestId, 'x', 3)
        end)
    end)

    -- 01-13 --------------------------------------------------------------------------------------------------------
    test('01-13 classifyError reads the answers of the site', function()
        -- emailCodeError (ClientLoginController.php:255)
        eq(LoginDialogs.classifyError(6, { errorCode = 6, haspendingcode = true, showresendbutton = true }), 'email')
        -- deviceError (ClientLoginController.php:265)
        eq(LoginDialogs.classifyError(6, { errorCode = 6, deviceverification = true, haspendingcode = true }), 'device')
        -- secondFactor, app method: errorCode 6 and errorMessage only
        eq(LoginDialogs.classifyError(6, { errorCode = 6, errorMessage = 'Two-factor token required for authentication.' }), 'authenticator')
        eq(LoginDialogs.classifyError(3, { errorCode = 3 }), nil, 'wrong password')
        -- codes of the official client, without the markers
        eq(LoginDialogs.classifyError(8, {}), 'email', 'code 8')
        eq(LoginDialogs.classifyError(11, {}), 'device', 'code 11')
        eq(LoginDialogs.classifyError(12, {}), 'loginConfirmation', 'code 12')
        eq(LoginDialogs.classifyError(7, {}), nil, 'code 7 is an old client')
        eq(LoginDialogs.classifyError(0, { primaryemail = 'a***@b.com', loginconfirmationtoken = 't' }), 'loginConfirmation')
    end)

    test('01-13 email code: official caption and text, Resend and Trusted Device', function()
        withoutNewBoxes(function()
            failWith({ errorCode = 6, errorMessage = 'Two-factor token required for authentication. A code was sent to your email.',
                haspendingcode = true, showresendbutton = true })
            local d = LoginDialogs.getCodeDialog()
            assert(d, 'code dialog not open')
            eq(d:getText(), tr('Two-Factor Email Code Authentication'), 'caption')
            eq(d:recursiveGetChildById('descriptionText'):getText(), tr('Please enter the most recent code you received by email:'), 'text')
            eq(d:recursiveGetChildById('resendButton'):isExplicitlyVisible(), true, 'Resend')
            eq(d:recursiveGetChildById('trustedDeviceRow'):isExplicitlyVisible(), true, 'Trusted Device')
            eq(d:recursiveGetChildById('additionalInfoText'):isExplicitlyVisible(), false, 'no info yet')
        end)
    end)

    test('01-13 Resend asks emailcoderequest and shows the official reply', function()
        withoutNewBoxes(function()
            failWith({ errorCode = 6, haspendingcode = true, showresendbutton = true })
            local sent
            local restore = patch({ { EnterGame, 'tryHttpLogin', function() sent = G.loginExtra end } })
            local ok, err = pcall(LoginDialogs.resendCode)
            restore()
            assert(ok, err)
            eq(sent and sent.emailCodeRequest, true, 'emailCodeRequest')
            G.loginExtra = sent
            failWith({ errorCode = 6, errorMessage = 'x', haspendingcode = true, showresendbutton = true,
                emailcoderequestsuccessful = false })
            local info = LoginDialogs.getCodeDialog():recursiveGetChildById('additionalInfoText')
            eq(info:isExplicitlyVisible(), true, 'info visible')
            eq(info:getText(), tr(LoginDialogs.TEXT.emailResendFail), 'reply text')
            local function reply(code, message)
                G.loginExtra = sent
                failWith({ errorCode = code, errorMessage = message, haspendingcode = true, showresendbutton = true,
                    emailcoderequestsuccessful = false })
                local d = LoginDialogs.getCodeDialog()
                return d:recursiveGetChildById('additionalInfoText'):getText(),
                    d:recursiveGetChildById('resendButton'):isExplicitlyVisible()
            end
            local text, resend = reply(6, "You have already requested an email code a few minutes ago! Please check your email account's spam/junk filter.")
            eq(text, tr(LoginDialogs.TEXT.emailResendRecently), 'recent, said by the message')
            text, resend = reply(10)
            eq(text, tr(LoginDialogs.TEXT.emailResendRecently), 'recent, code 10')
            eq(resend, true, 'Resend stays')
            text, resend = reply(9)
            eq(text, tr('You have requested too many email codes. Please wait at least 24 hours before you try again!'), 'code 9')
            eq(resend, false, 'Resend goes away')
        end)
    end)

    test('01-13 authenticator: digits only, no Resend; Ok sends the token', function()
        withoutNewBoxes(function()
            failWith({ errorCode = 6, errorMessage = 'Two-factor token required for authentication.' })
            local d = LoginDialogs.getCodeDialog()
            eq(d:getText(), tr('Two-Factor Authentication'), 'caption')
            eq(d:recursiveGetChildById('resendButton'):isExplicitlyVisible(), false, 'Resend')
            local field = d:recursiveGetChildById('codeField')
            field:setText('12a34')
            eq(field:getText(), '1234', 'digits only')
            d:recursiveGetChildById('trustedDeviceBox'):setChecked(true)
            local sent
            local restore = patch({ { EnterGame, 'tryHttpLogin', function() sent = G.loginExtra end } })
            local ok, err = pcall(LoginDialogs.submitCode)
            restore()
            assert(ok, err)
            eq(sent and sent.authenticatorToken, '1234', 'token')
            eq(G.trustedDeviceRequested, true, 'Trusted Device asked')
            EnterGame.clearSecondFactor()
        end)
    end)

    test('01-13 device verification: official caption, no Trusted Device', function()
        withoutNewBoxes(function()
            failWith({ errorCode = 6, errorMessage = 'A device verification code was sent to your email.',
                deviceverification = true, haspendingcode = true })
            local d = LoginDialogs.getCodeDialog()
            eq(d:getText(), tr('Device Verification Code Required'), 'caption')
            eq(d:recursiveGetChildById('trustedDeviceRow'):isExplicitlyVisible(), false, 'Trusted Device')
        end)
    end)

    test('01-13 Login Confirmation: methods, Ok only with a pending code', function()
        withoutNewBoxes(function()
            failWith({ errorCode = 6, primaryemail = 'te***@example.com', secondaryemail = '',
                loginconfirmationtoken = 'abc', haspendingcode = false })
            local d = LoginDialogs.getConfirmationDialog()
            assert(d, 'confirmation dialog not open')
            eq(d:getText(), tr('Login Confirmation'), 'caption')
            eq(d:recursiveGetChildById('primaryEmailRow'):getChildById('methodValue'):getText(), 'te***@example.com', 'primary')
            eq(d:recursiveGetChildById('secondaryEmailRow'):getChildById('methodValue'):getText(), tr('Confirmation method not set'), 'secondary')
            eq(d:recursiveGetChildById('secondaryEmailRow'):isEnabled(), false, 'secondary disabled')
            eq(d:recursiveGetChildById('codeField'):isEnabled(), false, 'field without pending code')
            eq(d:recursiveGetChildById('okButton'):isEnabled(), false, 'Ok')
            local sent
            local restore = patch({ { EnterGame, 'tryHttpLogin', function() sent = G.loginExtra end } })
            local ok, err = pcall(LoginDialogs.requestConfirmationCode, 'emailPrimary')
            restore()
            assert(ok, err)
            eq(sent.loginConfirmationMethod, 'emailPrimary', 'method')
            eq(sent.loginConfirmationToken, 'abc', 'token')
            eq(EnterGame.buildLoginFields(sent).loginconfirmationcoderequest, true, 'request key')
        end)
    end)

    test('01-13 Login Confirmation: answers of the service under the methods', function()
        withoutNewBoxes(function()
            local function info(body)
                body.errorCode, body.primaryemail, body.loginconfirmationtoken = 6, 'te*****@example.com', 'abc'
                failWith(body)
                return LoginDialogs.getConfirmationDialog():recursiveGetChildById('additionalInfoText'):getText()
            end
            eq(info({ errorMessage = LoginDialogs.TEXT.confirmationText, haspendingcode = false }), '', 'first answer')
            local many = 'You have requested too many login codes. Please wait at least 24 hours before trying again.'
            eq(info({ errorMessage = many, haspendingcode = false, loginconfirmationcoderequestsuccessful = false }), tr(many), 'too many')
            eq(info({ haspendingcode = false, loginconfirmationcoderequestsuccessful = false }),
                tr(LoginDialogs.TEXT.confirmationFail), 'failed without a reason')
            local old = 'This login code is no longer valid. Please request a new one.'
            eq(info({ errorMessage = old, haspendingcode = false }), tr(old), 'expired without a pending code')
            eq(info({ errorMessage = 'x', haspendingcode = true, loginconfirmationcoderequestsuccessful = true }),
                tr(LoginDialogs.TEXT.confirmationSent), 'sent')
        end)
    end)

    test('01-13 Login Confirmation: error codes of the official client', function()
        withoutNewBoxes(function()
            local function info(body, extra)
                G.loginExtra = extra
                failWith(body)
                return LoginDialogs.getConfirmationDialog():recursiveGetChildById('additionalInfoText'):getText()
            end
            local function first(token, extra)
                return info({ errorCode = 12, primaryemail = 'te***@example.com', loginconfirmationtoken = token, haspendingcode = true }, extra)
            end
            eq(first('abc'), '', 'first answer')
            eq(info({ errorCode = 13 }), tr('You have requested too many login codes. Please wait at least 24 hours before trying again.'), '13')
            local d = LoginDialogs.getConfirmationDialog()
            eq(d:recursiveGetChildById('primaryEmailRow'):getChildById('methodValue'):getText(), 'te***@example.com', 'method kept')
            eq(d:recursiveGetChildById('codeField'):isEnabled(), true, 'pending code kept')
            eq(info({ errorCode = 14 }), tr(LoginDialogs.TEXT.confirmationRecently), '14')
            eq(info({ errorCode = 17 }), tr('The SMS service is currently not available. Please try again later!'), '17')
            eq(first('abc', { loginConfirmationCode = '1' }), tr(LoginDialogs.TEXT.confirmationWrong), 'same token')
            eq(first('def', { loginConfirmationCode = '1' }), tr(LoginDialogs.TEXT.confirmationExpired), 'other token')
        end)
    end)

    -- 01-6, 01-13, 07-15, 10-9: success answer -------------------------------------------------------------------
    local function session(extra)
        local s = {
            sessionkey = 'k', lastlogintime = 0, ispremium = true, premiumuntil = os.time() + 10 * 86400,
            status = 'frozen', returnernotification = false, showrewardnews = false, isreturner = true,
            fpstracking = false, optiontracking = false, recoverysetupcomplete = true,
            loginemail = 'tester@example.com', charactertradepayments = {},
        }
        for k, v in pairs(extra or {}) do s[k] = v end
        return s
    end
    local worldsJson = json.encode({ { id = 1, name = 'Auroria', externaladdressprotected = '127.0.0.1',
        externalportprotected = 7172, location = 'BRA', pvptype = 0, previewstate = 0, anticheatprotection = false,
        restrictedstore = false } })
    local charactersJson = json.encode({ { worldid = 1, name = 'Sir Test', level = 120, vocation = 'Elite Knight',
        ismale = false, tutorial = true, ishidden = false, ismaincharacter = true, dailyrewardstate = 1, outfitid = 131,
        headcolor = 0, torsocolor = 0, legscolor = 0, detailcolor = 0, addonsflags = 0 } })

    local function succeed(sessionTable)
        requestFields(G.loginExtra)
        local captured = {}
        local restore = patch({
            { CharacterList, 'create', function(chars, account) captured.characters, captured.account = chars, account end },
            { CharacterList, 'show', function() end },
            { LoginDialogs, 'showAfterLogin', function(s) captured.session = s end },
        })
        local ok, err = pcall(EnterGame.loginSuccess, G.requestId, json.encode(sessionTable), worldsJson, charactersJson)
        restore()
        assert(ok, err)
        return captured
    end

    test('01-6 the new session, world and character keys are read', function()
        withoutNewBoxes(function()
            local captured = succeed(session())
            local c = captured.characters[1]
            eq(c.isMale, false, 'ismale')
            eq(c.tutorial, true, 'tutorial')
            eq(c.worldLocation, 'BRA', 'location')
            eq(c.restrictedStore, false, 'restrictedstore')
            eq(c.isTournamentWorld, nil, 'istournamentworld is not in the client.exe 15.40')
            eq(captured.account.status, AccountStatus.Frozen, 'status frozen')
            eq(captured.account.isReturner, true, 'isreturner')
            eq(captured.account.loginEmail, 'tester@example.com', 'loginemail')
            assert(captured.session, 'showAfterLogin not called')
        end)
    end)

    test('01-13 trusteddevicetoken is kept only with Trusted Device checked', function()
        withoutNewBoxes(function()
            EnterGame.setTrustedDeviceToken(LOCAL_LOGIN, 'tester@example.com', nil)
            G.host, G.account = LOCAL_LOGIN, 'tester@example.com'
            succeed(session({ trusteddevicetoken = string.rep('c', 64) }))
            eq(EnterGame.getTrustedDeviceToken(LOCAL_LOGIN, 'tester@example.com'), '', 'not checked')
            G.trustedDeviceRequested = true
            succeed(session({ trusteddevicetoken = string.rep('d', 64) }))
            eq(EnterGame.getTrustedDeviceToken(LOCAL_LOGIN, 'tester@example.com'), string.rep('d', 64), 'checked')
            eq(G.trustedDeviceRequested, nil, 'reset after the login')
            EnterGame.setTrustedDeviceToken(LOCAL_LOGIN, 'tester@example.com', nil)
        end)
    end)

    test('07-15 parseDuePayments reads {name, dueamount, duetimestamp}', function()
        local entries = LoginDialogs.parseDuePayments({ { name = 'Sold Knight', dueamount = 12500, duetimestamp = 1800000000 } })
        eq(#entries, 1, 'entries')
        eq(entries[1].characterName, 'Sold Knight', 'name')
        eq(entries[1].dueAmountString, '12,500', 'amount')
        eq(entries[1].dueDateString, os.date('%Y-%m-%d, %H:%M', 1800000000), 'date')
        eq(LoginDialogs.formatAmount(1234567), '1,234,567', 'thousands')
        eq(LoginDialogs.formatAmount(999), '999', 'small')
        eq(#LoginDialogs.parseDuePayments(nil), 0, 'nil')
    end)

    test('07-15 the dialog opens, and "Remind Me Later" checked silences the same payments', function()
        withoutNewBoxes(function()
            g_settings.remove('charactertradeDuePaymentsSilencedUntil')
            local list = { { name = 'Sold Knight', dueamount = 2500, duetimestamp = 1800000000 } }
            LoginDialogs.showAfterLogin(session({ charactertradepayments = list }))
            local d = LoginDialogs.getDuePaymentDialog()
            assert(d, 'due payment dialog not open')
            eq(d:getText(), tr('Character Auction Won'), 'caption')
            local line = d:recursiveGetChildById('entries'):getChildren()[1]
            eq(line:getChildById('characterName'):getText(), 'Sold Knight', 'name')
            eq(line:getChildById('dueAmount'):getText(), ': 2,500', 'amount')
            d:recursiveGetChildById('doNotRemindAgainBox'):setChecked(true)
            LoginDialogs.closeDuePayments()
            eq(LoginDialogs.shouldShowDuePayments(LoginDialogs.parseDuePayments(list)), false, 'silenced')
            local until_ = g_settings.getNumber('charactertradeDuePaymentsSilencedUntil', 0)
            assert(math.abs(until_ - os.time() - 86400) <= 2, 'one day')
            g_settings.set('charactertradeDuePaymentsSilencedUntil', os.time() - 1)
            eq(LoginDialogs.shouldShowDuePayments(LoginDialogs.parseDuePayments(list)), true, 'shows again after it')
        end)
    end)

    test('10-9 returnernotification opens Welcome back! before the due payments', function()
        withoutNewBoxes(function()
            g_settings.remove('charactertradeDuePaymentsSilencedUntil')
            LoginDialogs.showAfterLogin(session({ returnernotification = true,
                charactertradepayments = { { name = 'Sold Knight', dueamount = 1, duetimestamp = 1 } } }))
            local r = LoginDialogs.getReturnerDialog()
            assert(r, 'returner dialog not open')
            eq(r:getText(), tr('Welcome back!'), 'caption')
            eq(LoginDialogs.getDuePaymentDialog(), nil, 'due payments wait')
            LoginDialogs.closeReturner()
            assert(LoginDialogs.getDuePaymentDialog(), 'due payments after Continue')
            LoginDialogs.closeDuePayments()
        end)
    end)

    test('survey: "Ask later" only once, No closes it for good, Yes opens the page, a new id asks again', function()
        withoutNewBoxes(function()
            local savedId = g_settings.getNumber('surveyInvitationId', 0)
            local savedState = g_settings.getNumber('surveyInvitationState', 0)
            local realOpen, opened = g_platform.openUrl, nil
            g_platform.openUrl = function(url) opened = url end
            local ok, err = pcall(function()
                g_settings.set('surveyInvitationId', 0)
                local answer = session({ survey = { id = 71, invitationtext = 'We would like to know your opinion.',
                    invitationtoken = 'abc', endtimestamp = 1800000000 } })
                LoginDialogs.showAfterLogin(answer)
                local d = LoginDialogs.getSurveyDialog()
                assert(d, 'survey not open')
                eq(d:getText(), tr('Survey Invitation'), 'caption')
                eq(d:recursiveGetChildById('invitationText'):getText(), 'We would like to know your opinion.', 'text')
                assert(d:recursiveGetChildById('untilText'):getText():find('January 15, 2027', 1, true), 'date')
                eq(d:recursiveGetChildById('askLaterButton'):isVisible(), true, 'first time')
                LoginDialogs.closeSurvey('later')
                LoginDialogs.showAfterLogin(answer)
                d = LoginDialogs.getSurveyDialog()
                assert(d, 'asks again')
                eq(d:recursiveGetChildById('askLaterButton'):isVisible(), false, 'second time')
                LoginDialogs.closeSurvey('no')
                eq(opened, nil, 'No opens nothing')
                LoginDialogs.showAfterLogin(answer)
                eq(LoginDialogs.getSurveyDialog(), nil, 'refused')
                answer.survey.id = 72
                LoginDialogs.showAfterLogin(answer)
                assert(LoginDialogs.getSurveyDialog(), 'a new survey')
                LoginDialogs.closeSurvey('yes')
                assert(opened:find('72/lang-en?token=abc', 1, true), 'address')
            end)
            g_platform.openUrl = realOpen
            g_settings.set('surveyInvitationId', savedId)
            g_settings.set('surveyInvitationState', savedState)
            assert(ok, err)
        end)
    end)

    test('10-9 without returnernotification nothing opens', function()
        withoutNewBoxes(function()
            LoginDialogs.showAfterLogin(session())
            eq(LoginDialogs.getReturnerDialog(), nil, 'returner')
            eq(LoginDialogs.getDuePaymentDialog(), nil, 'due payments')
        end)
    end)

    test('07-15 htmlToColoredText turns the official font tag and <br/> into coloured text', function()
        local text = LoginDialogs.htmlToColoredText("a <font color='#FFFFFF'>b</font> c<br/><br/>d")
        eq(text, 'a {b, #FFFFFF} c\n\nd', 'converted')
        local returner = LoginDialogs.htmlToColoredText(LoginDialogs.TEXT.returnerText)
        assert(not returner:find('<', 1, true), 'tags left')
        assert(returner:find('King Tibianus', 1, true), 'text')
    end)

    -- 01-14 Crash Report ---------------------------------------------------------------------------------------------
    local crash = modules.client_crashreport
    test('01-14 crash report: the new part of the engine log, minimum data and saved report', function()
        assert(crash and crash.findNewReport, 'client_crashreport not loaded')
        local old = '== application crashed\napp name: OTClient\ncrash date: 2026-12-01\n  backtrace:\n    0: a\n'
        local new = '== application crashed\napp name: OTClient\napp version: 4.0\ncrash date: 2026-12-18 10:00:00\n' ..
            'exception: EXCEPTION_ACCESS_VIOLATION (0xC0000005)\nexception address: 0x00001234\n  backtrace:\n    0: b\n'
        eq(crash.findNewReport(old, #old), nil, 'nothing new')
        local part = crash.findNewReport(old .. new, #old)
        assert(part and part:find('2026-12-18', 1, true), 'new crash')
        assert(not part:find('2026-12-01', 1, true), 'old crash left out')
        local minimal = crash.minimalInformation(part)
        assert(minimal:find('exception: EXCEPTION_ACCESS_VIOLATION', 1, true), 'exception line')
        assert(not minimal:find('backtrace', 1, true), 'backtrace only in the full report')
        local full = crash.buildReport(minimal, 'fighting', 'Sir Test', part, true)
        assert(full:find('comment: fighting', 1, true) and full:find('0: b', 1, true), 'full report')
        local min = crash.buildReport(minimal, 'fighting', 'Sir Test', part, false)
        assert(not min:find('fighting', 1, true) and not min:find('0: b', 1, true), 'minimum report')
    end)

    test('01-14 crash report: folders with the name of the user are cut', function()
        local report = crash.withoutFolders('  backtrace:\n    0: D:\\Jogos\\Maria Silva\\OT (x)\\otclient.exe(draw+0x12) [0x00FF]\n' ..
            '    1: C:\\Windows\\System32\\ntdll.dll [0x01]\n    2: /home/maria/otclient(run+0x1) [0x02]\ncrash date: 2026-12-18 10:00:00')
        assert(not report:lower():find('maria', 1, true), report)
        assert(not report:find('System32', 1, true), report)
        assert(report:find('0: otclient.exe(draw+0x12) [0x00FF]', 1, true), report)
        assert(report:find('1: ntdll.dll [0x01]', 1, true), report)
        assert(report:find('2: otclient(run+0x1) [0x02]', 1, true), report)
        assert(report:find('crash date: 2026-12-18 10:00:00', 1, true), report)
    end)

    test('01-14 crash report: Send Full Report sends all, Cancel only the minimum, both keep the copy', function()
        withoutNewBoxes(function()
            local posts, files = {}, {}
            local restore = patch({
                { g_settings, 'getString', function() return 'Sir Test' end },
                { g_resources, 'writeFileContents', function(name, text) files[#files + 1] = { name, text } return true end },
                { HTTP, 'post', function(url, data, callback)
                    posts[#posts + 1] = { url = url, body = json.decode(data), callback = callback }
                end },
            })
            local ok, err = pcall(function()
                for _, full in ipairs({ true, false }) do
                    local d = crash.showDialog('== application crashed\napp name: OTClient\n  backtrace:\n    0: a.exe\n')
                    d:recursiveGetChildById('commentText'):setText('Abri a Cyclop\233dia')
                    d:recursiveGetChildById(full and 'sendButton' or 'cancelButton'):onClick()
                    assert(not crash.getDialog(), 'dialog closed')
                end
                local savedUrl = Services.crashReport
                Services.crashReport = nil
                crash.showDialog('== application crashed\n')
                crash.sendReport(true)
                Services.crashReport = savedUrl
            end)
            restore()
            assert(ok, err)
            eq(#posts, 2, 'requests (none without the service)')
            eq(#files, 3, 'copies')
            local full, minimum = posts[1].body, posts[2].body
            eq(posts[1].url, Services.crashReport, 'url')
            eq(full.FullReport, true, 'full')
            eq(full.Comment, 'Abri a Cyclop\195\169dia', 'comment in UTF-8')
            eq(full.Character, 'Sir Test', 'character')
            assert(full.Report:find('a.exe', 1, true), 'backtrace')
            eq(minimum.FullReport, false, 'minimum')
            assert(minimum.MinimalInformation:find('app name: OTClient', 1, true), 'minimum data')
            assert(minimum.Comment == nil and minimum.Character == nil and minimum.Report == nil, 'only the minimum')
            posts[1].callback(nil, 'no connection') -- a site that is down only leaves a warning in the log
        end)
    end)

    test('01-14 crash report dialog: official caption, character row only with a name', function()
        withoutNewBoxes(function()
            local restore = patch({ { g_settings, 'getString', function() return '' end } })
            local ok, d = pcall(crash.showDialog, '== application crashed\napp name: OTClient\n')
            restore()
            assert(ok, d)
            eq(d:getText(), tr('Error Report'), 'caption')
            eq(d:recursiveGetChildById('characterRow'):isExplicitlyVisible(), false, 'character row')
            assert(d:recursiveGetChildById('minimalInformation'):getText():find('app name: OTClient', 1, true), 'minimum data')
            d:destroy()
        end)
    end)

    g_settings.setNode('trustedDevices', savedTrusted or {})
    if savedSilenced ~= 0 then
        g_settings.set('charactertradeDuePaymentsSilencedUntil', savedSilenced)
    else
        g_settings.remove('charactertradeDuePaymentsSilencedUntil')
    end
    EnterGame.clearSecondFactor()
    G.loginHttp = nil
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

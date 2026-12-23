-- Dialogs opened by the web login answer (15.40, client.exe keys and QMLs):
--   * TwoFactorTextEnterDialog.qml: authenticator token, email code with Resend, Trusted Device;
--   * the same dialog with "Device Verification Code Required" (request_device_verification_code_*);
--   * LoginConfirmationCodeEnterDialog.qml (Login Confirmation by Primary Email, Secondary Email or SMS);
--   * ReturnerRewardNotificationDialog.qml (session.returnernotification);
--   * CharacterTradeDuePaymentDialog.qml (session.charactertradepayments);
--   * SurveyInvitatioDialog.qml (session.survey).
-- The request keys these dialogs fill go through EnterGame.buildLoginFields (entergame.lua).
LoginDialogs = {}

local codeDialog
local confirmationDialog
local returnerDialog
local duePaymentDialog
local codeContext       -- { kind = 'authenticator' | 'email' | 'device' }
local confirmationState -- { token, methods = { primaryEmail, secondaryEmail, sms }, chosen, hasPendingCode }
local surveyDialog
local afterDialogs = {} -- dialogs waiting for the one on screen (returner, due payments, survey)

local function destroyWidget(widget)
    if widget and not widget:isDestroyed() then
        widget:destroy()
    end
end

-- Official texts (client.en.qm, 15.40)
LoginDialogs.TEXT = {
    tokenCaption = 'Two-Factor Authentication',
    tokenText = 'Please enter a new, valid token:',
    emailCaption = 'Two-Factor Email Code Authentication',
    emailText = 'Please enter the most recent code you received by email:',
    deviceCaption = 'Device Verification Code Required',
    deviceText = "Suspicious activity has been detected on your account, and you're attempting to log in from an unknown device.\n\nPlease enter the device verification code sent to you by email:",
    emailResendSuccess = 'A new login code was sent to your email address.',
    emailResendRecently = "You have already requested an email code a few minutes ago! Please check your email account's spam/junk filter.\nIn case you did not receive our email, you can try again later.",
    emailResendTooMany = 'You have requested too many email codes. Please wait at least 24 hours before you try again!',
    emailResendFail = 'Resend failed! No new code has been sent. Please try again later!',
    confirmationText = 'Due to prolonged inactivity, please confirm your login by choosing a method below:',
    confirmationSent = 'A new login code has been sent to you.',
    confirmationFail = 'The login code could not be sent. Please try again later.',
    confirmationWrong = 'The login code you entered is incorrect. Please try again.',
    confirmationExpired = 'This login code is no longer valid. Please request a new one.',
    confirmationTooMany = 'You have requested too many login codes. Please wait at least 24 hours before trying again.',
    confirmationRecently = "You have already requested a login code a few minutes ago. Please check your SMS messages or your email account's spam/junk folder.\nIf you did not receive our message, please try again later.",
    confirmationSmsDisabled = 'The SMS service is currently not available. Please try again later!',
    methodMissing = 'Confirmation method not set',
    returnerText = [[<p>
What a great time to come back to Tibia, fellow adventurer. King Tibianus has a royal gift for you to celebrate your return:
</p><p>
Log in to get 7 days of free Premium Time on your account, a free XP boost, and a blessing set automatically assigned to the first character you log in with.
If you select a character that has already reached the main continent, it will spawn in the temple of Thais.
</p><p>
We will provide you with further tips and hints once you have logged in with your character, so let's continue your Tibian journey!
</p>]],
    duePaymentInfo = "Congratulations! You won an auction for a Tibia character! Unfortunately, you <font color='#FFFFFF'>do not have enough transferable Tibia Coins</font> on your account to pay for the auction.<br/><br/>To complete the trade, you need to have at least the amount of transferable Tibia Coins shown below.",
    surveyUntil = 'If you want to take the survey later, you can access it via your account page until %s.',
}

-- Which dialog an error answer of the login service asks for (nil: a plain error box).
-- 15.40 (client.exe) keys: haspendingcode, showresendbutton, primaryemail, secondaryemail, loginconfirmationtoken.
-- errorCode of the 15.40 client.exe (1402611c0, 14025f600, 14025f940):
--   login: 6 token, 8 code by email, 11 device verification, 12 login confirmation;
--   answer to Resend: 9 too many codes, 10 asked a few minutes ago;
--   answer to Send of the login confirmation: 13 too many codes, 14 asked a few minutes ago, 17 no SMS service.
-- A service may also answer 6 to all of them and tell them apart by the keys of the body.
-- ASSUMED(15.40): that way, "deviceverification" marks the device verification; the key is not in client.exe.
local ERROR_KIND = {
    [8] = 'email', [9] = 'email', [10] = 'email', [11] = 'device',
    [12] = 'loginConfirmation', [13] = 'loginConfirmation', [14] = 'loginConfirmation', [17] = 'loginConfirmation',
}
local EMAIL_REPLY = { [9] = 'emailResendTooMany', [10] = 'emailResendRecently' }
local CONFIRMATION_REPLY = {
    [13] = 'confirmationTooMany', [14] = 'confirmationRecently', [17] = 'confirmationSmsDisabled',
}

function LoginDialogs.classifyError(errorCode, body)
    body = type(body) == 'table' and body or {}
    if body.loginconfirmationtoken ~= nil or body.primaryemail ~= nil or body.loginconfirmationmethod ~= nil then
        return 'loginConfirmation'
    end
    errorCode = tonumber(errorCode)
    if errorCode ~= 6 then
        return ERROR_KIND[errorCode]
    end
    if body.deviceverification then
        return 'device'
    end
    if body.haspendingcode ~= nil or body.showresendbutton ~= nil or body.emailcoderequestsuccessful ~= nil then
        return 'email'
    end
    return 'authenticator'
end

-- "<font color='#X'>a</font>", "<br/>" and "<p>" of the official rich texts as the engine coloured text
function LoginDialogs.htmlToColoredText(text)
    text = tostring(text or '')
    text = text:gsub('\r', '')
    text = text:gsub('%s*<p>%s*', ''):gsub('%s*</p>%s*', '\n\n')
    text = text:gsub('<br%s*/?>', '\n')
    text = text:gsub("<font color=['\"]?(#%x+)['\"]?>(.-)</font>", function(color, inner)
        return '{' .. inner .. ', ' .. color .. '}'
    end)
    text = text:gsub('<[^>]+>', '')
    text = text:gsub('%s+$', ''):gsub('^%s+', '')
    return text
end

-- 15.40 (client.exe, FUN_140605810): session.charactertradepayments = [{name, dueamount, duetimestamp}]; gives the
-- lines of chartrade_duepayment_entry (formats of 140375e20: English thousands and yyyy-MM-dd, HH:mm).
function LoginDialogs.parseDuePayments(list)
    local entries = {}
    if type(list) ~= 'table' then
        return entries
    end
    for _, item in ipairs(list) do
        if type(item) == 'table' and item.name then
            local amount = math.floor(tonumber(item.dueamount) or 0)
            local due = math.floor(tonumber(item.duetimestamp) or 0)
            entries[#entries + 1] = {
                characterName = tostring(item.name),
                dueAmount = amount,
                dueTimestamp = due,
                dueAmountString = LoginDialogs.formatAmount(amount),
                dueDateString = due > 0 and os.date('%Y-%m-%d, %H:%M', due) or '-',
            }
        end
    end
    return entries
end

function LoginDialogs.formatAmount(value)
    local text = tostring(math.floor(tonumber(value) or 0))
    local sign, digits = text:match('^(-?)(%d+)$')
    if not digits then
        return text
    end
    return sign .. digits:reverse():gsub('(%d%d%d)', '%1,'):reverse():gsub('^,', '')
end

-- 15.40 (client.exe 140153330 and 14025a030): the "Remind Me Later" box silences the dialog for one day, whatever the
-- payments are; closing it without the box shows it again at the next login
local DUE_PAYMENTS_SILENCE = 24 * 60 * 60

function LoginDialogs.shouldShowDuePayments(entries)
    return #entries > 0 and g_settings.getNumber('charactertradeDuePaymentsSilencedUntil', 0) < os.time()
end

-- Code dialog ----------------------------------------------------------------------------------------------------------

local function destroyCodeDialog()
    if codeDialog then
        if not codeDialog:isDestroyed() then
            codeDialog:destroy()
        end
        codeDialog = nil
    end
end

-- kind: 'authenticator', 'email' or 'device'; info: { additionalInfo, showResend }
function LoginDialogs.showCode(kind, info)
    info = info or {}
    destroyCodeDialog()
    codeContext = { kind = kind }
    codeDialog = g_ui.createWidget('TwoFactorCodeDialog', rootWidget)
    local T = LoginDialogs.TEXT
    local caption = kind == 'email' and T.emailCaption or kind == 'device' and T.deviceCaption or T.tokenCaption
    local description = kind == 'email' and T.emailText or kind == 'device' and T.deviceText or T.tokenText
    codeDialog:setText(tr(caption))
    codeDialog:recursiveGetChildById('descriptionText'):setText(tr(description))

    local extra = codeDialog:recursiveGetChildById('additionalInfoText')
    local additional = info.additionalInfo or ''
    extra:setText(additional)
    extra:setVisible(kind ~= 'authenticator' and additional ~= '')

    -- Device Verification has no Trusted Device box in the official text; the authenticator and the email code have
    codeDialog:recursiveGetChildById('trustedDeviceRow'):setVisible(kind ~= 'device')
    codeDialog:recursiveGetChildById('trustedDeviceBox'):setChecked(G.trustedDeviceRequested == true)
    -- official visible: Email && controller.emailResendPossible (showresendbutton)
    codeDialog:recursiveGetChildById('resendButton'):setVisible(kind == 'email' and info.showResend ~= false)

    local field = codeDialog:recursiveGetChildById('codeField')
    if kind == 'authenticator' then
        -- official RegularExpressionValidator /[0-9]{0,9}/ only for the authenticator
        field:setMaxLength(9)
        field.onTextChange = function(widget, text)
            local digits = text:gsub('%D', '')
            if digits ~= text then
                widget:setText(digits)
            end
        end
    end
    codeDialog:raise()
    focusField(field)
    return codeDialog
end

function LoginDialogs.isCodeVisible()
    return codeDialog ~= nil
end

function LoginDialogs.getCodeDialog()
    return codeDialog
end

function LoginDialogs.submitCode()
    if not codeDialog or not codeContext then
        return
    end
    local code = codeDialog:recursiveGetChildById('codeField'):getText():trim()
    G.trustedDeviceRequested = codeContext.kind ~= 'device' and
        codeDialog:recursiveGetChildById('trustedDeviceBox'):isChecked() or false
    if code == '' then
        return
    end
    local kind = codeContext.kind
    destroyCodeDialog()
    EnterGame.retryLogin({
        authenticatorToken = kind == 'authenticator' and code or nil,
        emailCode = kind == 'email' and code or nil,
        deviceVerificationCode = kind == 'device' and code or nil,
    })
end

function LoginDialogs.resendCode()
    if not codeDialog or not codeContext or codeContext.kind ~= 'email' then
        return
    end
    G.trustedDeviceRequested = codeDialog:recursiveGetChildById('trustedDeviceBox'):isChecked()
    destroyCodeDialog()
    EnterGame.retryLogin({ emailCodeRequest = true })
end

-- closes the code dialog without going back to the login window
function LoginDialogs.closeCode()
    destroyCodeDialog()
    codeContext = nil
end

function LoginDialogs.cancelCode()
    destroyCodeDialog()
    codeContext = nil
    EnterGame.clearSecondFactor()
    EnterGame.show()
end

-- text under the field after a Resend (emailcoderequestsuccessful; official replies of request_two_factor_email_code_*)
function LoginDialogs.resendReply(body)
    local reply = EMAIL_REPLY[tonumber(body.errorCode)]
    if reply then
        return tr(LoginDialogs.TEXT[reply])
    end
    if body.emailcoderequestsuccessful == nil then
        return body.errorMessage or ''
    end
    if body.emailcoderequestsuccessful == true then
        return tr(LoginDialogs.TEXT.emailResendSuccess)
    end
    -- a service without the codes 9 and 10 says in the message that the last code is still recent
    if tostring(body.errorMessage or ''):find('^You have already requested') then
        return tr(LoginDialogs.TEXT.emailResendRecently)
    end
    return tr(LoginDialogs.TEXT.emailResendFail)
end

-- the button goes away with "too many codes", as in the official client
function LoginDialogs.canResend(body)
    return body.showresendbutton ~= false and tonumber(body.errorCode) ~= 9
end

-- Login Confirmation -----------------------------------------------------------------------------------------------------

local function destroyConfirmationDialog()
    if confirmationDialog then
        if not confirmationDialog:isDestroyed() then
            confirmationDialog:destroy()
        end
        confirmationDialog = nil
    end
end

-- text under the methods. codeSent: the answer is for a code the player typed; previousToken: the token it was typed for
local function confirmationReply(body, codeSent, previousToken)
    local T = LoginDialogs.TEXT
    local reply = CONFIRMATION_REPLY[tonumber(body.errorCode)]
    if reply then
        return tr(T[reply])
    end
    if body.loginconfirmationcoderequestsuccessful == true then
        return tr(T.confirmationSent)
    end
    -- the service says why it failed
    local message = tostring(body.errorMessage or '')
    for _, key in ipairs({ 'confirmationTooMany', 'confirmationRecently', 'confirmationSmsDisabled',
        'confirmationExpired', 'confirmationWrong' }) do
        if message == T[key] then
            return tr(message)
        end
    end
    if body.loginconfirmationcoderequestsuccessful == false then
        return tr(T.confirmationFail)
    end
    -- official rule (14025a8a0): the same token again is a wrong code, another token means the code expired
    if codeSent then
        local token = tostring(body.loginconfirmationtoken or '')
        return tr((token == '' or token == previousToken) and T.confirmationWrong or T.confirmationExpired)
    end
    return message ~= T.confirmationText and tr(message) or ''
end

-- body: error answer with primaryemail, secondaryemail, sms (ASSUMED(15.40): the "sms" answer key; client.exe only
-- shows "sms" beside emailPrimary/emailSecondary as a loginconfirmationmethod value), haspendingcode,
-- loginconfirmationtoken, loginconfirmationcoderequestsuccessful
function LoginDialogs.showLoginConfirmation(body, codeSent)
    body = body or {}
    destroyConfirmationDialog()
    local previous = confirmationState
    -- the answer to Send may bring the error code alone: the methods and the token stay
    if previous and CONFIRMATION_REPLY[tonumber(body.errorCode)] and body.primaryemail == nil then
        body = {
            errorCode = body.errorCode,
            loginconfirmationtoken = body.loginconfirmationtoken,
            primaryemail = previous.methods.primaryEmail,
            secondaryemail = previous.methods.secondaryEmail,
            sms = previous.methods.sms,
            haspendingcode = previous.hasPendingCode,
        }
    end
    confirmationState = {
        token = body.loginconfirmationtoken or (confirmationState and confirmationState.token) or '',
        methods = {
            primaryEmail = tostring(body.primaryemail or ''),
            secondaryEmail = tostring(body.secondaryemail or ''),
            sms = tostring(body.sms or ''),
        },
        hasPendingCode = body.haspendingcode == true,
        chosen = confirmationState and confirmationState.chosen,
    }
    confirmationDialog = g_ui.createWidget('LoginConfirmationDialog', rootWidget)
    local rows = {
        { 'primaryEmailRow', 'Primary Email', 'primaryEmail', 'emailPrimary' },
        { 'secondaryEmailRow', 'Secondary Email', 'secondaryEmail', 'emailSecondary' },
        { 'smsRow', 'SMS', 'sms', 'sms' },
    }
    for index, row in ipairs(rows) do
        local widget = confirmationDialog:recursiveGetChildById(row[1])
        local value = confirmationState.methods[row[3]]
        widget:getChildById('methodName'):setText(row[2])
        widget:getChildById('methodValue'):setText(value ~= '' and value or tr(LoginDialogs.TEXT.methodMissing))
        -- the official primary row is always enabled; the others only with an address
        widget:setEnabled(index == 1 or value ~= '')
        widget:getChildById('sendButton'):setEnabled(index == 1 or value ~= '')
        widget:getChildById('sendButton').onClick = function()
            LoginDialogs.requestConfirmationCode(row[4])
        end
    end

    confirmationDialog:recursiveGetChildById('additionalInfoText'):setText(
        confirmationReply(body, codeSent, previous and previous.token))
    confirmationDialog:recursiveGetChildById('codeField'):setEnabled(confirmationState.hasPendingCode)
    LoginDialogs.updateConfirmationOk()
    confirmationDialog:raise()
    focusField(confirmationDialog:recursiveGetChildById('primaryEmailRow'):getChildById('sendButton'))
    return confirmationDialog
end

function LoginDialogs.getConfirmationDialog()
    return confirmationDialog
end

function LoginDialogs.updateConfirmationOk()
    if not confirmationDialog then
        return
    end
    local field = confirmationDialog:recursiveGetChildById('codeField')
    confirmationDialog:recursiveGetChildById('okButton'):setEnabled(
        confirmationState ~= nil and confirmationState.hasPendingCode and field:getText() ~= '')
end

-- official onSendClicked with chosenMethod "emailPrimary", "emailSecondary" or "sms"
function LoginDialogs.requestConfirmationCode(method)
    if not confirmationState then
        return
    end
    confirmationState.chosen = method
    EnterGame.retryLogin({
        loginConfirmationToken = confirmationState.token,
        loginConfirmationCodeRequest = true,
        loginConfirmationMethod = method,
    })
end

function LoginDialogs.submitConfirmation()
    if not confirmationDialog or not confirmationState or not confirmationState.hasPendingCode then
        return
    end
    local code = confirmationDialog:recursiveGetChildById('codeField'):getText():trim()
    if code == '' then
        return
    end
    destroyConfirmationDialog()
    EnterGame.retryLogin({
        loginConfirmationToken = confirmationState.token,
        loginConfirmationCode = code,
        loginConfirmationMethod = confirmationState.chosen,
    })
end

function LoginDialogs.cancelConfirmation()
    destroyConfirmationDialog()
    confirmationState = nil
    EnterGame.clearSecondFactor()
    EnterGame.show()
end

-- Returner and due payments (after the character list) -------------------------------------------------------------------

local function showNextAfterDialog()
    local nextDialog = table.remove(afterDialogs, 1)
    if nextDialog then
        nextDialog()
    end
end

function LoginDialogs.showReturner()
    destroyWidget(returnerDialog)
    returnerDialog = g_ui.createWidget('ReturnerRewardDialog', rootWidget)
    returnerDialog:recursiveGetChildById('returnerText'):setColoredText(
        LoginDialogs.htmlToColoredText(tr(LoginDialogs.TEXT.returnerText)))
    returnerDialog:raise()
    returnerDialog:focus()
    return returnerDialog
end

function LoginDialogs.closeReturner()
    destroyWidget(returnerDialog)
    returnerDialog = nil
    showNextAfterDialog()
end

function LoginDialogs.getReturnerDialog()
    return returnerDialog
end

function LoginDialogs.showDuePayments(entries)
    destroyWidget(duePaymentDialog)
    duePaymentDialog = g_ui.createWidget('CharacterTradeDuePaymentDialog', rootWidget)
    duePaymentDialog:recursiveGetChildById('infoText'):setColoredText(
        LoginDialogs.htmlToColoredText(tr(LoginDialogs.TEXT.duePaymentInfo)))
    local list = duePaymentDialog:recursiveGetChildById('entries')
    for _, entry in ipairs(entries) do
        local line = g_ui.createWidget('DuePaymentEntry', list)
        line:getChildById('characterName'):setText(entry.characterName)
        line:getChildById('dueAmount'):setText(': ' .. entry.dueAmountString)
        line:getChildById('dueDate'):setText(tr(' due before %s', entry.dueDateString))
    end
    duePaymentDialog:raise()
    duePaymentDialog:focus()
    return duePaymentDialog
end

function LoginDialogs.getDuePaymentDialog()
    return duePaymentDialog
end

-- official onClosePressed(doNotRemindAgainCheckbox.checked)
function LoginDialogs.closeDuePayments()
    if not duePaymentDialog then
        return
    end
    local silence = duePaymentDialog:recursiveGetChildById('doNotRemindAgainBox'):isChecked()
    duePaymentDialog:destroy()
    duePaymentDialog = nil
    g_settings.set('charactertradeDuePaymentsSilencedUntil', silence and os.time() + DUE_PAYMENTS_SILENCE or 0)
    showNextAfterDialog()
end

-- 15.40 (client.exe 140605200): session.survey = {id, invitationtext, invitationtoken, endtimestamp}. The client keeps the
-- id and the answer of the last survey (14025a0e0): a new one offers "Ask later" once; after Yes or No it stays closed.
local SURVEY_NEW, SURVEY_ASK_LATER, SURVEY_ANSWERED = 0, 1, 2
local SURVEY_URL = 'https://limesurvey.cipsoft.com/index.php/survey/index/sid/'

function LoginDialogs.parseSurvey(data)
    if type(data) ~= 'table' then
        return nil
    end
    return {
        id = math.floor(tonumber(data.id) or 0),
        text = tostring(data.invitationtext or ''),
        token = tostring(data.invitationtoken or ''),
        endTimestamp = math.floor(tonumber(data.endtimestamp) or 0),
    }
end

local function getSurveyState(survey)
    if g_settings.getNumber('surveyInvitationId', 0) ~= survey.id then
        return SURVEY_NEW
    end
    return g_settings.getNumber('surveyInvitationState', SURVEY_NEW)
end

local function setSurveyState(survey, state)
    g_settings.set('surveyInvitationId', survey.id)
    g_settings.set('surveyInvitationState', state)
end

function LoginDialogs.shouldShowSurvey(survey)
    return survey ~= nil and getSurveyState(survey) ~= SURVEY_ANSWERED
end

function LoginDialogs.showSurvey(survey)
    destroyWidget(surveyDialog)
    surveyDialog = g_ui.createWidget('SurveyInvitationDialog', rootWidget)
    surveyDialog.survey = survey
    surveyDialog:recursiveGetChildById('invitationText'):setText(survey.text)
    -- "MMMM d, yyyy"
    local date = os.date('%B %d, %Y', survey.endTimestamp):gsub(' 0', ' ', 1)
    surveyDialog:recursiveGetChildById('untilText'):setText(tr(LoginDialogs.TEXT.surveyUntil, date))
    local askLater = surveyDialog:recursiveGetChildById('askLaterButton')
    if getSurveyState(survey) ~= SURVEY_NEW then
        askLater:setVisible(false)
        askLater:setWidth(0)
        surveyDialog:recursiveGetChildById('noButton'):setMarginRight(0)
    end
    setSurveyState(survey, SURVEY_ASK_LATER)
    surveyDialog:raise()
    surveyDialog:focus()
    return surveyDialog
end

function LoginDialogs.getSurveyDialog()
    return surveyDialog
end

-- answer: 'yes' opens the survey page, 'no' refuses it, 'later' keeps it for the next login
function LoginDialogs.closeSurvey(answer)
    if not surveyDialog then
        return
    end
    local survey = surveyDialog.survey
    surveyDialog:destroy()
    surveyDialog = nil
    setSurveyState(survey, answer == 'later' and SURVEY_ASK_LATER or SURVEY_ANSWERED)
    if answer == 'yes' then
        local base = Services and Services.survey or SURVEY_URL
        g_platform.openUrl(base .. survey.id .. '/lang-en?token=' .. survey.token)
    end
    showNextAfterDialog()
end

-- after the character list (order of 140254640): returner notification, due payments of the Character Auction, survey
function LoginDialogs.showAfterLogin(session)
    afterDialogs = {}
    if type(session) ~= 'table' then
        return
    end
    if session.returnernotification == true then
        afterDialogs[#afterDialogs + 1] = LoginDialogs.showReturner
    end
    local entries = LoginDialogs.parseDuePayments(session.charactertradepayments)
    if LoginDialogs.shouldShowDuePayments(entries) then
        afterDialogs[#afterDialogs + 1] = function() LoginDialogs.showDuePayments(entries) end
    end
    local survey = LoginDialogs.parseSurvey(session.survey)
    if LoginDialogs.shouldShowSurvey(survey) then
        afterDialogs[#afterDialogs + 1] = function() LoginDialogs.showSurvey(survey) end
    end
    showNextAfterDialog()
end

function LoginDialogs.terminate()
    destroyCodeDialog()
    destroyConfirmationDialog()
    for _, dialog in pairs({ returnerDialog or false, duePaymentDialog or false, surveyDialog or false }) do
        if dialog and not dialog:isDestroyed() then
            dialog:destroy()
        end
    end
    returnerDialog, duePaymentDialog, surveyDialog, codeContext, confirmationState = nil, nil, nil, nil, nil
    afterDialogs = {}
end

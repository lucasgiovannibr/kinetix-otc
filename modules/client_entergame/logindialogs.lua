-- Dialogs opened by the web login answer (15.40, client.exe keys and QMLs):
--   * TwoFactorTextEnterDialog.qml: authenticator token, email code with Resend, Trusted Device;
--   * the same dialog with "Device Verification Code Required" (request_device_verification_code_*);
--   * LoginConfirmationCodeEnterDialog.qml (Login Confirmation by Primary Email, Secondary Email or SMS);
--   * ReturnerRewardNotificationDialog.qml (session.returnernotification);
--   * CharacterTradeDuePaymentDialog.qml (session.charactertradepayments).
-- The request keys these dialogs fill go through EnterGame.buildLoginFields (entergame.lua).
LoginDialogs = {}

local codeDialog
local confirmationDialog
local returnerDialog
local duePaymentDialog
local codeContext       -- { kind = 'authenticator' | 'email' | 'device' }
local confirmationState -- { token, methods = { primaryEmail, secondaryEmail, sms }, chosen, hasPendingCode }
local afterDialogs = {} -- dialogs waiting for the one on screen (returner first, then the due payments)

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
    emailResendFail = 'Resend failed! No new code has been sent. Please try again later!',
    confirmationText = 'Due to prolonged inactivity, please confirm your login by choosing a method below:',
    confirmationSent = 'A new login code has been sent to you.',
    confirmationFail = 'The login code could not be sent. Please try again later.',
    confirmationWrong = 'The login code you entered is incorrect. Please try again.',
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
}

-- Which dialog an error answer of the login service asks for (nil: a plain error box).
-- 15.40 (client.exe) keys: haspendingcode, showresendbutton, primaryemail, secondaryemail, loginconfirmationtoken.
-- ASSUMED(15.40): errorCode 6 for the second factor and the "deviceverification" marker are not in client.exe.
function LoginDialogs.classifyError(errorCode, body)
    body = type(body) == 'table' and body or {}
    if body.loginconfirmationtoken ~= nil or body.primaryemail ~= nil or body.loginconfirmationmethod ~= nil then
        return 'loginConfirmation'
    end
    if tonumber(errorCode) ~= 6 then
        return nil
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
-- lines of chartrade_duepayment_entry. ASSUMED(15.40): the official date and number formats.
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
                dueDateString = due > 0 and os.date('%b %d %Y, %H:%M', due) or '-',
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

-- the payments the "Remind Me Later" box (key chartrade_duepayment_donotremindagain) silenced; a new auction or a new
-- due date shows the dialog again. ASSUMED(15.40): how long the official box silences the dialog.
function LoginDialogs.duePaymentsKey(entries)
    local parts = {}
    for _, entry in ipairs(entries) do
        parts[#parts + 1] = entry.characterName .. '@' .. entry.dueTimestamp
    end
    table.sort(parts)
    return table.concat(parts, ';')
end

function LoginDialogs.shouldShowDuePayments(entries)
    if #entries == 0 then
        return false
    end
    return g_settings.getString('charactertradeDuePaymentsSilenced') ~= LoginDialogs.duePaymentsKey(entries)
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
    if body.emailcoderequestsuccessful == nil then
        return body.errorMessage or ''
    end
    if body.emailcoderequestsuccessful == true then
        return tr(LoginDialogs.TEXT.emailResendSuccess)
    end
    return tr(LoginDialogs.TEXT.emailResendRecently)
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

-- body: error answer with primaryemail, secondaryemail, sms (ASSUMED(15.40): the "sms" answer key; client.exe only
-- shows "sms" beside emailPrimary/emailSecondary as a loginconfirmationmethod value), haspendingcode,
-- loginconfirmationtoken, loginconfirmationcoderequestsuccessful
function LoginDialogs.showLoginConfirmation(body)
    body = body or {}
    destroyConfirmationDialog()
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

    -- the service says why it failed (too many codes, asked a few minutes ago, code no longer valid...)
    local message = tostring(body.errorMessage or '')
    local info = ''
    if body.loginconfirmationcoderequestsuccessful == true then
        info = tr(LoginDialogs.TEXT.confirmationSent)
    elseif message ~= '' and message ~= LoginDialogs.TEXT.confirmationText then
        info = tr(message)
    elseif body.loginconfirmationcoderequestsuccessful == false then
        info = tr(LoginDialogs.TEXT.confirmationFail)
    end
    confirmationDialog:recursiveGetChildById('additionalInfoText'):setText(info)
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
    duePaymentDialog.entries = entries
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
    local entries = duePaymentDialog.entries or {}
    duePaymentDialog:destroy()
    duePaymentDialog = nil
    if silence then
        g_settings.set('charactertradeDuePaymentsSilenced', LoginDialogs.duePaymentsKey(entries))
    else
        g_settings.remove('charactertradeDuePaymentsSilenced')
    end
    showNextAfterDialog()
end

-- after the character list: returner notification, then the due payments of the Character Auction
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
    showNextAfterDialog()
end

function LoginDialogs.terminate()
    destroyCodeDialog()
    destroyConfirmationDialog()
    for _, dialog in pairs({ returnerDialog, duePaymentDialog }) do
        if not dialog:isDestroyed() then
            dialog:destroy()
        end
    end
    returnerDialog, duePaymentDialog, codeContext, confirmationState = nil, nil, nil, nil
    afterDialogs = {}
end

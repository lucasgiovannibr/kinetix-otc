-- Start Your Journey (official CreateAccountDialog, 15.40): create an account and its first character.
-- Two stages (official accountCreationStage): formPage (account + character) and worldPage (shared WorldSelectionPanel
-- of worldselection.otui). The third official stage, RecaptchaV2, is not supported.
-- Requests go to Services.createAccount with the official JSON bodies taken from client.exe
-- (docs/funcionalidades/login-e-conta/analise.md, section 2.3).

local window = nil
local worldPanel = nil
local sexModeGroup = nil
local Worlds = {}
local recommendedWorld = nil
local selectedWorld = ''
local processing = false

-- what the service (or the local rules) answered for each field: valid, and the reason when it is not
local state = {}
local pendingChecks = {}

local SERVICE_CLOSED = 'This Service is currently not available. Please try again later or use the website.'
local PASSWORD_STRENGTH = { [0] = 'very weak', 'very weak', 'weak', 'medium', 'strong' }

local function part(id)
    return window:recursiveGetChildById(id)
end

-- HTTP requests
local REQUEST_COOLDOWN = 500 -- official textAsyncValidationDealy (TibiaStyle.qml)

local function reportRequestWarning(requestType, msg)
    g_logger.warning(("[CreateAccount - %s] %s"):format(requestType, tostring(msg)))
end

local function handleHttpResponse(requestType, callback)
    return function(message, err)
        if err or type(message) ~= 'string' then
            reportRequestWarning(requestType, err or 'no response')
            return callback(nil, err or 'no response')
        end
        local json_part = message:match("{.*}")
        local status, response = pcall(json.decode, json_part or '')
        if not status or type(response) ~= "table" then
            reportRequestWarning(requestType, "invalid JSON response")
            return callback(nil, 'invalid response')
        end
        return callback(response)
    end
end

local function post(requestType, body, callback)
    HTTP.post(Services.createAccount, json.encode(body), handleHttpResponse(requestType, callback), false)
end

-- {"type":"getaccountcreationstatus"} (lower case key, as in client.exe)
-- -> RecommendedWorld, IsCaptchaDeactivated, Worlds[] (format in worldselection.lua)
local function getAccountCreationStatus(callback)
    post("getaccountcreationstatus", { type = "getaccountcreationstatus" }, callback)
end

-- -> GeneratedName
local function generateCharacterName(callback)
    post("GenerateCharacterName", { Type = "GenerateCharacterName" }, callback)
end

-- -> IsAvailable, CharacterName, errorCode, errorMessage
local function checkCharacterName(name, callback)
    post("CheckCharacterName", { Type = "CheckCharacterName", CharacterName = name }, callback)
end

-- -> IsValid, EMail, errorCode, errorMessage
local function checkEmail(email, callback)
    post("CheckEMail", { Type = "CheckEMail", EMail = email }, callback)
end

-- -> PasswordValid, PasswordStrength (0-4), PasswordStrengthColor, PasswordRequirements{...}
-- ASSUMED(15.40): key "Type" or "type" not confirmed in client.exe; the site accepts both.
local function checkPassword(password, callback)
    post("checkpassword", { Type = "checkpassword", Password1 = password }, callback)
end

local function getOperatingSystem()
    -- ASSUMED(15.40): values of OperatingSystem were not seen in client.exe
    local os = g_platform and g_platform.getOSName and g_platform.getOSName() or ''
    return os ~= '' and os or 'Windows'
end

-- -> Success, IsRecaptcha2Requested, errorCode, errorMessage
function buildCreateAccountRequest(info)
    return {
        Type = "CreateAccountAndCharacter",
        ReCaptcha2Token = "",
        ReCaptcha3Token = "",
        EMail = info.email,
        Password = info.password,
        CharacterName = info.characterName,
        CharacterSex = info.characterSex,
        SelectedWorld = info.selectedWorld,
        ClientType = "Client",
        PersonalizedAdsAccepted = info.personalizedAds == true,
        DistributionChannel = "Regular",
        OperatingSystem = getOperatingSystem()
    }
end

-- Form state ---------------------------------------------------------------------------------------------------------

local CHECK_ICONS = {
    email = 'emailCheck', password = 'passwordCheck', repeatPassword = 'repeatPasswordCheck',
    terms = 'termsCheck', name = 'nameCheck', world = 'worldCheck'
}

local function isFormValid()
    local account = state.email and state.password and state.repeatPassword and state.terms
    local character = state.name and state.world
    return (account and character) == true, account == true, character == true
end

-- icons, banner and Start Playing follow the state (official controller.accountDataValid, allDataValid...)
local function refresh()
    if not window then
        return
    end
    for key, id in pairs(CHECK_ICONS) do
        part(id):setOn(state[key] == true)
    end
    local all, account, character = isFormValid()
    part('accountData'):setOn(account)
    part('allData'):setOn(all)
    part('characterData'):setOn(character)
    part('startPlayingButton'):setEnabled(all and not processing)
end

local function getFieldMessage()
    local email, password, repeated, name = part('emailEdit'), part('passwordEdit'), part('repeatPasswordEdit'), part('nameEdit')
    if email:isActive() and #email:getText() > 0 and not state.email then
        return email, state.emailError
    elseif password:isActive() and state.capsLock then
        return password, tr('Capslock is active!')
    elseif repeated:isActive() then
        local messages = {}
        if state.capsLock then
            messages[#messages + 1] = tr('Capslock is active!')
        end
        if #repeated:getText() > 0 and not state.repeatPassword then
            messages[#messages + 1] = tr('The two passwords do not match!')
        end
        return repeated, table.concat(messages, '\n\n')
    elseif name:isActive() and #name:getText() > 0 and not state.name then
        return name, state.nameError, 200
    end
end

-- one balloon (official TooltipTemplate) under the focused field, and the password rules beside the window
local function refreshBalloons()
    if not window then
        return
    end
    local field, message, width = getFieldMessage()
    part('fieldTooltip'):showUnder(field or part('emailEdit'), message, width)

    local password = part('passwordEdit')
    part('passwordHints'):setVisible(password:isActive() and #password:getText() > 0)
end

local function setState(key, valid, message)
    state[key] = valid
    state[key .. 'Error'] = message
    refresh()
    refreshBalloons()
end

-- official textAsyncValidationDealy: the request leaves when the typing stops
local function scheduleCheck(key, field, request, onReply)
    if pendingChecks[key] then
        removeEvent(pendingChecks[key])
        pendingChecks[key] = nil
    end
    local text = field:getText()
    if #text == 0 then
        return
    end
    pendingChecks[key] = scheduleEvent(function()
        pendingChecks[key] = nil
        request(text, function(response)
            if window and response and field:getText() == text then
                onReply(response)
            end
        end)
    end, REQUEST_COOLDOWN)
end

local function updateCapsLock(text)
    if canReadCapsLock() then
        return -- read from the key (watchCapsLock)
    end
    local typed = isCapsLockTyped(text)
    if typed ~= nil or #text == 0 then
        state.capsLock = typed
    end
end

local function checkPasswordsMatch()
    local repeated = part('repeatPasswordEdit'):getText()
    setState('repeatPassword', #repeated > 0 and repeated == part('passwordEdit'):getText())
end

local function onPasswordReply(response)
    local rulesMet = true
    for rule, met in pairs(response.PasswordRequirements or {}) do
        local row = part(rule)
        if row then
            row:getChildById('icon'):setOn(met == true)
        end
        rulesMet = rulesMet and met == true
    end
    local strength = part('passwordStrength')
    strength:setText(tr(PASSWORD_STRENGTH[tonumber(response.PasswordStrength)] or ''))
    -- the colour comes from the service (official passwordStrengthColor)
    local color = tostring(response.PasswordStrengthColor or '')
    if color:match('^#%x%x%x%x%x%x$') then
        strength:setColor(color)
    end
    setState('password', rulesMet and response.PasswordValid ~= false)
end

local function connectFields()
    local email, password, repeated, name = part('emailEdit'), part('passwordEdit'), part('repeatPasswordEdit'), part('nameEdit')

    email.onTextChange = function()
        setState('email', false)
        scheduleCheck('email', email, checkEmail, function(response)
            local valid = response.IsValid == true or (response.IsValid == nil and not response.errorCode)
            setState('email', valid, not valid and (response.errorMessage or tr('You have not entered a valid email address.')) or nil)
        end)
    end

    password.onTextChange = function(_, text)
        updateCapsLock(text)
        if #text == 0 then
            part('passwordStrength'):setText('')
            for _, rule in ipairs({ 'PasswordLength', 'InvalidCharacters', 'HasLowerCase', 'HasUpperCase', 'HasNumber' }) do
                part(rule):getChildById('icon'):setOn(false)
            end
        end
        setState('password', false)
        checkPasswordsMatch()
        scheduleCheck('password', password, checkPassword, onPasswordReply)
    end

    repeated.onTextChange = function(_, text)
        updateCapsLock(text)
        checkPasswordsMatch()
    end

    name.onTextChange = function(_, text)
        local filtered = text:gsub('[^a-zA-Z ]', '')
        if filtered ~= text then
            name:setText(filtered)
            return
        end
        local valid, message = CreateCharacter.validateName(filtered)
        setState('name', false, not valid and message or nil)
        if valid then
            scheduleCheck('name', name, checkCharacterName, function(response)
                setState('name', response.IsAvailable == true, response.errorMessage)
            end)
        end
    end

    watchFocus(window, { email, password, repeated, name }, refreshBalloons)
    watchCapsLock(window, function(on)
        state.capsLock = on
        refreshBalloons()
    end)
    -- official KeyNavigation.tab (the boxes between the passwords and the name do not take the focus here)
    bindTabOrder({ email, password, repeated, name })

    -- both eyes share one state (official passwordVisible)
    local eyes = { password.revealButton, repeated.revealButton }
    password:setRevealTooltips(tr('Show Password'), tr('Hide Password'))
    repeated:setRevealTooltips(tr('Show Password'), tr('Hide Password'))
    for index, eye in ipairs(eyes) do
        connect(eye, { onCheckChange = function(_, checked) eyes[3 - index]:setChecked(checked) end })
    end

    part('termsCheckBox').onCheckChange = function(_, checked)
        setState('terms', checked == true)
    end
end

-- Buttons of the form ------------------------------------------------------------------------------------------------

function toggleCreateAccount(bool)
    if bool then
        EnterGame.show()
        destroyCreateAccount()
    else
        EnterGame.hide()
        createWidgetAccount()
    end
end

-- official cancel(): Escape on the world page goes back to the form
function onCreateAccountCancel()
    if part('worldPage'):isExplicitlyVisible() then
        onClickBackFromWorldSelect()
    else
        toggleCreateAccount(true)
    end
end

local function setProcessing(value)
    processing = value
    for _, id in ipairs({ 'emailEdit', 'passwordEdit', 'repeatPasswordEdit', 'nameEdit', 'termsCheckBox', 'adsCheckBox', 'male', 'female' }) do
        part(id):setEnabled(not value)
    end
    refresh()
end

function onClickStartPlaying()
    if processing or not isFormValid() then
        return
    end

    local info = {
        email = part('emailEdit'):getText(),
        password = part('passwordEdit'):getText(),
        characterName = part('nameEdit'):getText(),
        characterSex = sexModeGroup:getSelectedWidget() == part('female') and 'female' or 'male',
        selectedWorld = selectedWorld,
        personalizedAds = part('adsCheckBox'):isChecked()
    }

    setProcessing(true)
    post("CreateAccountAndCharacter", buildCreateAccountRequest(info), function(data, err)
        if not window then
            return
        end
        setProcessing(false)
        if err or not data then
            displayErrorBox(tr('Sorry'), tr(SERVICE_CLOSED))
            return
        end
        if data.Success then
            -- ASSUMED(15.40): after creating, the official client logs in with the typed email and password
            g_settings.set('last-used-character', info.characterName)
            g_settings.set('last-used-world', info.selectedWorld)
            destroyCreateAccount()
            EnterGame.show()
            EnterGame.setAccountName(g_crypt.encrypt(info.email))
            EnterGame.setPassword(g_crypt.encrypt(info.password))
            EnterGame.doLogin()
        elseif data.IsRecaptcha2Requested then
            -- reCAPTCHA v2 (official stage RecaptchaV2) is not supported by this client
            displayErrorBox(tr('Sorry'), tr(SERVICE_CLOSED))
        else
            displayErrorBox(tr('Sorry'), data.errorMessage or tr(SERVICE_CLOSED))
        end
    end)
end

function onClickSuggestName()
    if processing then
        return
    end
    generateCharacterName(function(data)
        if not window or not data or not data.GeneratedName or data.GeneratedName == '' then
            return
        end
        part('nameEdit'):setText(data.GeneratedName)
        part('nameEdit'):setCursorPos(-1)
    end)
end

-- Select a Game World to Play on (stage) -----------------------------------------------------------------------------

local function findWorldByName(name)
    for _, world in ipairs(Worlds) do
        if world.Name:lower() == tostring(name):lower() then
            return world
        end
    end
    return nil
end

local function setSelectedWorld(name)
    local world = findWorldByName(name or '')
    selectedWorld = world and world.Name or ''
    if world then
        local region = world.Region and world.Region ~= '' and (' (' .. world.Region .. ')') or ''
        part('worldLabel'):setText(world.Name .. region)
    else
        part('worldLabel'):setText('-')
    end
    setState('world', world ~= nil)
end

local function updateWorldOkButton()
    if window then
        part('okButton'):setEnabled(WorldSelection.getSelected(worldPanel) ~= nil)
    end
end

local function showWorldPage(visible)
    part('formPage'):setVisible(not visible)
    part('worldPage'):setVisible(visible)
    if visible then
        part('fieldTooltip'):hide()
        part('passwordHints'):hide()
    else
        refreshBalloons()
    end
end

function onClickChangeWorld()
    if processing then
        return
    end
    showWorldPage(true)
    -- opens on the world chosen so far (official mostRecentlySelectedWorld)
    WorldSelection.setup(worldPanel, {
        worlds = Worlds,
        recommended = recommendedWorld,
        selected = selectedWorld,
        onSelect = updateWorldOkButton
    })
    updateWorldOkButton()
end

function onClickBackFromWorldSelect()
    showWorldPage(false)
end

function onClickResetGameWorld()
    WorldSelection.reset(worldPanel)
end

function onClickOkChangeWorld()
    local world = WorldSelection.getSelected(worldPanel)
    if not world then
        return
    end
    showWorldPage(false)
    setSelectedWorld(world.Name)
end

-- Opening and closing ------------------------------------------------------------------------------------------------

local function onServiceClosed()
    ensableBtnCreateNewAccount()
    EnterGame.show()
    displayErrorBox(tr('Sorry'), tr(SERVICE_CLOSED))
end

-- the rows of the long texts follow their height, and a long first radio pushes the second one
local function fitTranslations()
    for _, name in ipairs({ 'terms', 'ads' }) do
        part(name .. 'Row'):setHeight(math.max(26, part(name .. 'Text'):getTextSize().height))
    end
    local male, female = part('male'), part('female')
    female:setMarginLeft(math.max(female:getMarginLeft(), male:getMarginLeft() + male:getWidth() + 12))
end

function createWidgetAccount()
    if window then
        window:show()
        window:raise()
        ensableBtnCreateNewAccount()
        return
    end
    if not Services or not Services.createAccount or Services.createAccount == '' then
        return onServiceClosed()
    end

    getAccountCreationStatus(function(data, err)
        if window then
            return
        end
        -- ASSUMED(15.40): a closed service answers with an error or without worlds
        if err or not data or data.errorCode or type(data.Worlds) ~= 'table' or #data.Worlds == 0 then
            reportRequestWarning("getaccountcreationstatus", err or (data and data.errorMessage) or 'no worlds')
            return onServiceClosed()
        end
        ensableBtnCreateNewAccount()

        g_ui.importStyle('accountform')
        g_ui.importStyle('worldselection')
        window = g_ui.displayUI('createAccount')
        worldPanel = part('worldSelection')
        state = {}

        sexModeGroup = UIRadioGroup.create()
        sexModeGroup:addWidget(part('male'))
        sexModeGroup:addWidget(part('female'))
        sexModeGroup:selectWidget(part('male'))

        -- the reCAPTCHA notice only makes sense when the service asks for one
        local captcha = data.IsCaptchaDeactivated == false
        part('recaptchaNotice'):setVisible(captcha)
        part('recaptchaSeparator'):setVisible(captcha)

        Worlds = data.Worlds
        recommendedWorld = data.RecommendedWorld
        if not findWorldByName(recommendedWorld or '') then
            recommendedWorld = Worlds[1].Name
        end
        setSelectedWorld(recommendedWorld)
        connectFields()
        addEvent(function()
            if window then
                fitTranslations()
            end
        end)
        focusField(part('emailEdit'))
    end)
end

function getCreateAccountWindow()
    return window
end

function destroyCreateAccount()
    if not window then
        return
    end
    for _, event in pairs(pendingChecks) do
        removeEvent(event)
    end
    pendingChecks = {}
    if sexModeGroup then
        sexModeGroup:destroy()
        sexModeGroup = nil
    end
    local old = window
    window, worldPanel = nil, nil
    if not old:isDestroyed() then
        old:destroy()
    end
    state = {}
    Worlds = {}
    recommendedWorld = nil
    selectedWorld = ''
    processing = false
end

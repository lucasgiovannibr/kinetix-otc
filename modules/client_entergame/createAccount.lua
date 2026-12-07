-- Start Your Journey (official CreateAccountDialog, 15.40): create an account and its first character.
-- Two stages (official accountCreationStage): FillForm (account + character) and SelectWorld (shared
-- WorldSelectionPanel of worldselection.otui). The third official stage, RecaptchaV2, is not supported.
-- Requests go to Services.createAccount with the official JSON bodies taken from client.exe
-- (docs/funcionalidades/login-e-conta/analise.md, section 2.3).

local MainWindowsCreateAccount = nil

local UIwidgetImagen = {
    AccountData = nil,
    AllData = nil,
    CharacterData = nil
}

local UITextEdit = {
    email = nil,
    password = nil,
    repeatPassword = nil,
    character = nil
}

local iconsCreateAccount = {
    Password = nil,
    Email = nil,
    RepeatPassword = nil,
    CheckBox = nil
}
local iconsCreateCharacter = {
    Sex = nil,
    RecommendedWorld = nil,
    CharacterName = nil
}

local UIlabel = {
    RecommendedWorld = nil
}

local globalInfo = {
    email = "",
    password = "",
    characterName = "",
    characterSex = "",
    selectedWorld = ""
}

local toolstips = {
    password = nil,
    allExceptPassword = nil
}

local Worlds = {}
local recommendedWorld = nil
local worldPanel = nil
local sexModeGroup = nil
local nameIsGenerated = false
local processing = false

local SERVICE_CLOSED = 'This Service is currently not available. Please try again later or use the website.'
local PASSWORD_BALLOON_HEIGHT = 100
local CAPS_LOCK_ROW_HEIGHT = 16

-- /*=============================================
-- =            http post // receive             =
-- =============================================*/
local lastRequestTime = {}
local REQUEST_COOLDOWN = 500 -- official textAsyncValidationDealy (ASSUMED(15.40): value not read from the exe)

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
        -- the official optional personalized ads box is not in this window
        PersonalizedAdsAccepted = false,
        DistributionChannel = "Regular",
        OperatingSystem = getOperatingSystem()
    }
end

-- /*=============================================
-- =            successfull Check               =
-- =============================================*/
local function checkAllRequirements()
    local function allWidgetsEnabled(widgets)
        for _, widget in pairs(widgets) do
            if not widget:isEnabled() then
                return false
            end
        end
        return true
    end
    local createAccountPassed = allWidgetsEnabled(iconsCreateAccount)
    local createYourCharacterPassed = allWidgetsEnabled(iconsCreateCharacter)
    UIwidgetImagen.AccountData:setEnabled(createAccountPassed)
    UIwidgetImagen.AllData:setEnabled(createAccountPassed and createYourCharacterPassed)
    UIwidgetImagen.CharacterData:setEnabled(createYourCharacterPassed)
    return createAccountPassed and createYourCharacterPassed
end

local function updateStartPlayingButton()
    if not MainWindowsCreateAccount then
        return
    end
    MainWindowsCreateAccount.createAccount.buttonStartPlaying:setEnabled(checkAllRequirements() and not processing)
end

local function setRequirementState(widget, enabled, widgetError, errorMessage)
    widget:setEnabled(enabled)
    updateStartPlayingButton()

    if widgetError then
        local errorWidget = toolstips.allExceptPassword:getChildById(widgetError:getId())
        errorWidget:setVisible(not enabled)
        if errorMessage then
            errorWidget:setText(errorMessage)
        else
            errorWidget:setVisible(false)
        end
    end
end

local function updatePasswordRequirements(response)
    if not response or not response.PasswordRequirements then
        return
    end

    local allRequirementsPassed = true
    for requirement, value in pairs(response.PasswordRequirements) do
        local reqPanel = toolstips.password and toolstips.password:getChildById(requirement)
        local icon = reqPanel and reqPanel:getChildById('icons')
        if icon then
            icon:setEnabled(value)
        end
        if not value then
            allRequirementsPassed = false
        end
    end
    setRequirementState(iconsCreateAccount.Password, allRequirementsPassed and response.PasswordValid ~= false)
end

local function handleTextChange(widget, requestType, validationFunc)
    local currentTime = g_clock.millis()
    local lastTime = lastRequestTime[widget:getId()] or 0
    local text = widget:getText()
    if #text == 0 then
        return
    end
    local processResponse = function(response, err)
        if not MainWindowsCreateAccount or widget:getText() ~= text then
            return
        end
        if err or not response then
            widget:setColor("#EC644B")
            return
        end

        local isValid
        if requestType == "email" then
            isValid = response.IsValid == true or (response.IsValid == nil and not response.errorCode)
        elseif requestType == "character" then
            isValid = response.IsAvailable == true
        else
            isValid = response.PasswordValid == true
        end

        widget:setColor(isValid and "#76EE00" or "#EC644B")

        if requestType == "password" then
            updatePasswordRequirements(response)
        elseif requestType == "character" then
            setRequirementState(iconsCreateCharacter.CharacterName, isValid, widget, response.errorMessage)
        elseif requestType == "email" then
            setRequirementState(iconsCreateAccount.Email, isValid, widget,
                response.errorMessage or (not isValid and tr('You have not entered a valid email address.')) or nil)
        end
    end
    if widget.pendingEvent then
        removeEvent(widget.pendingEvent)
        widget.pendingEvent = nil
    end
    if currentTime - lastTime < REQUEST_COOLDOWN then
        widget.pendingEvent = scheduleEvent(function()
            widget.pendingEvent = nil
            lastRequestTime[widget:getId()] = g_clock.millis()
            validationFunc(text, processResponse)
        end, REQUEST_COOLDOWN)
    else
        lastRequestTime[widget:getId()] = currentTime
        validationFunc(text, processResponse)
    end
end

-- Caps Lock: the client has no way to read the key state, so it is deduced from the last typed letter
-- (upper case without Shift, or lower case with Shift).
local function updateCapsLock(text)
    local balloon = toolstips.password
    if not balloon then
        return
    end
    local last = text:sub(-1)
    if not last:match('%a') then
        return
    end
    local shift = g_keyboard.isShiftPressed()
    local capsOn = (last:match('%u') ~= nil) ~= shift
    local warning = balloon:getChildById('capsLockWarning')
    warning:setVisible(capsOn)
    balloon:setHeight(PASSWORD_BALLOON_HEIGHT + (capsOn and CAPS_LOCK_ROW_HEIGHT or 0))
end

-- /*=============================================
-- =                onXXXXChangeEvent            =
-- =============================================*/

local function onFocusChange(focused, reason)
    if #focused:getText() == 0 then
        return
    end
    local focusedId = focused:getId()
    if focusedId == "textEditPassword" then
        toolstips.password:setVisible(reason)
        return
    end

    local tooltip = toolstips.allExceptPassword:getChildById(focusedId)
    if not tooltip then
        return
    end
    local shouldHide = false
    if focusedId == "textEditEmail" and iconsCreateAccount.Email:isEnabled() then
        shouldHide = true
    elseif focusedId == "textEditRepeatPassword" and iconsCreateAccount.RepeatPassword:isEnabled() then
        shouldHide = true
    elseif focusedId == "textEditCharacter" and iconsCreateCharacter.CharacterName:isEnabled() then
        shouldHide = true
    end
    tooltip:setVisible(not shouldHide and reason)
end

local function behavioronFocusChange()
    for _, field in pairs(UITextEdit) do
        field.onFocusChange = onFocusChange
    end
end

local function checkPasswordsMatch()
    local password = UITextEdit.password:getText()
    local repeatPassword = UITextEdit.repeatPassword:getText()
    if #repeatPassword == 0 then
        setRequirementState(iconsCreateAccount.RepeatPassword, false)
        toolstips.allExceptPassword:getChildById("textEditRepeatPassword"):setVisible(false)
        UITextEdit.repeatPassword:setColor("#FFFFFF")
        return
    end
    local matches = repeatPassword == password
    UITextEdit.repeatPassword:setColor(matches and "#76EE00" or "#EC644B")
    setRequirementState(iconsCreateAccount.RepeatPassword, matches, UITextEdit.repeatPassword,
        tr('The two passwords do not match!'))
end

local function behavioronTextChange()
    UITextEdit.email.onTextChange = function(widget, text)
        widget:setColor("#FFFFFF")
        setRequirementState(iconsCreateAccount.Email, false)
        handleTextChange(widget, "email", checkEmail)
        if #text == 0 then
            setRequirementState(iconsCreateAccount.Email, false, widget, false)
        end
    end

    UITextEdit.password.onTextChange = function(widget, text)
        widget:setColor("#FFFFFF")
        setRequirementState(iconsCreateAccount.Password, false)
        updateCapsLock(text)
        handleTextChange(widget, "password", checkPassword)

        if #text == 0 then
            for _, child in ipairs(toolstips.password:getChildren()) do
                local icon = child:getChildById('icons')
                if icon then
                    icon:disable()
                end
            end
        end
        toolstips.password:setVisible(#text ~= 0)
        checkPasswordsMatch()
    end

    UITextEdit.repeatPassword.onTextChange = function(widget, text)
        updateCapsLock(text)
        checkPasswordsMatch()
    end

    UITextEdit.character.onTextChange = function(widget, text)
        local filteredText = text:gsub("[^a-zA-Z ]", "")
        if filteredText ~= text then
            widget:setText(filteredText)
            return
        end
        nameIsGenerated = false
        widget:setColor("#FFFFFF")
        setRequirementState(iconsCreateCharacter.CharacterName, false)
        local valid, message = CreateCharacter.validateName(filteredText)
        if not valid then
            if #filteredText > 0 then
                widget:setColor("#EC644B")
            end
            setRequirementState(iconsCreateCharacter.CharacterName, false, widget, #filteredText > 0 and message or false)
            return
        end
        handleTextChange(widget, "character", checkCharacterName)
    end
end

local function behavioronCheckChange()
    MainWindowsCreateAccount.createAccount.createYourAccount.panelCheckBox.checkboxPrivacy.onCheckChange =
        function(a, b)
            setRequirementState(a:getParent():getChildById('icons'), b)
        end
end

-- /*=============================================
-- =            onClick - Create Your Account    =
-- =============================================*/

function toggleCreateAccount(bool)
    if bool then
        EnterGame.show()
        destroyCreateAccount()
    else
        EnterGame.hide()
        createWidgetAccount()
    end
end

local function setProcessing(value)
    processing = value
    for _, element in pairs(UITextEdit) do
        element:setEnabled(not value)
    end
    local button = MainWindowsCreateAccount.createAccount.buttonStartPlaying
    -- ASSUMED(15.40): the official 10-frame glow is not in graphics_resources.rcc; the idle image marks it
    button:setImageSource(value and '/images/ui/createaccount/button_startplaying_idle' or
                              '/images/ui/createaccount/button_startplaying')
    updateStartPlayingButton()
end

function onClickStartPlaying()
    if processing or not checkAllRequirements() then
        return
    end

    globalInfo.email = UITextEdit.email:getText()
    globalInfo.password = UITextEdit.password:getText()
    globalInfo.characterName = UITextEdit.character:getText()
    globalInfo.characterSex = sexModeGroup:getSelectedWidget() ==
                                  MainWindowsCreateAccount.createAccount.createYourCharacter.panelSex.Female and
                                  'female' or 'male'

    setProcessing(true)
    post("CreateAccountAndCharacter", buildCreateAccountRequest(globalInfo), function(data, err)
        if not MainWindowsCreateAccount then
            return
        end
        setProcessing(false)
        if err or not data then
            displayErrorBox(tr('Sorry'), tr(SERVICE_CLOSED))
            return
        end
        if data.Success then
            -- ASSUMED(15.40): after creating, the official client logs in with the typed email and password
            g_settings.set('last-used-character', globalInfo.characterName)
            g_settings.set('last-used-world', globalInfo.selectedWorld)
            local email, password = globalInfo.email, globalInfo.password
            destroyCreateAccount()
            EnterGame.show()
            EnterGame.setAccountName(g_crypt.encrypt(email))
            EnterGame.setPassword(g_crypt.encrypt(password))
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
    generateCharacterName(function(data)
        if not MainWindowsCreateAccount or not data or not data.GeneratedName or data.GeneratedName == '' then
            return
        end
        UITextEdit.character:setText(data.GeneratedName)
        UITextEdit.character:setCursorPos(-1)
        nameIsGenerated = true
    end)
end

-- /*=============================================
-- =    Select a Game World to Play on (stage)   =
-- =============================================*/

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
    globalInfo.selectedWorld = world and world.Name or ''
    if world then
        local region = world.Region and world.Region ~= '' and (' (' .. world.Region .. ')') or ''
        UIlabel.RecommendedWorld:setText(world.Name .. region)
    else
        UIlabel.RecommendedWorld:setText('-')
    end
    setRequirementState(iconsCreateCharacter.RecommendedWorld, world ~= nil)
end

local function updateWorldOkButton()
    if MainWindowsCreateAccount then
        local okButton = MainWindowsCreateAccount.mainPanelSelectAGameWorldToPlayOn.okButton
        okButton:setEnabled(WorldSelection.getSelected(worldPanel) ~= nil)
    end
end

function toggleMainPanels(bool)
    MainWindowsCreateAccount.createAccount:setVisible(not bool)
    MainWindowsCreateAccount.mainPanelSelectAGameWorldToPlayOn:setVisible(bool)
    if bool then
        -- opens on the world chosen so far (official mostRecentlySelectedWorld)
        WorldSelection.setup(worldPanel, {
            worlds = Worlds,
            recommended = recommendedWorld,
            selected = globalInfo.selectedWorld,
            onSelect = updateWorldOkButton
        })
        updateWorldOkButton()
        MainWindowsCreateAccount:setHeight(350)
    else
        MainWindowsCreateAccount:setHeight(390)
    end
end

function onClickBackFromWorldSelect()
    toggleMainPanels(false)
end

function onClickResetGameWorld()
    WorldSelection.reset(worldPanel)
end

function onClickOkChangeWorld()
    local world = WorldSelection.getSelected(worldPanel)
    if not world then
        return
    end
    toggleMainPanels(false)
    setSelectedWorld(world.Name)
end

-- /*=============================================
-- =                    onInit                   =
-- =============================================*/

local function onServiceClosed()
    ensableBtnCreateNewAccount()
    EnterGame.show()
    displayErrorBox(tr('Sorry'), tr(SERVICE_CLOSED))
end

function createWidgetAccount()
    if MainWindowsCreateAccount then
        MainWindowsCreateAccount:show()
        MainWindowsCreateAccount:raise()
        ensableBtnCreateNewAccount()
        return
    end
    if not Services or not Services.createAccount or Services.createAccount == '' then
        return onServiceClosed()
    end

    getAccountCreationStatus(function(data, err)
        if MainWindowsCreateAccount then
            return
        end
        -- ASSUMED(15.40): a closed service answers with an error or without worlds
        if err or not data or data.errorCode or type(data.Worlds) ~= 'table' or #data.Worlds == 0 then
            reportRequestWarning("getaccountcreationstatus", err or (data and data.errorMessage) or 'no worlds')
            return onServiceClosed()
        end
        ensableBtnCreateNewAccount()

        g_ui.importStyle('worldselection')
        MainWindowsCreateAccount = g_ui.displayUI('createAccount')
        local createAccount = MainWindowsCreateAccount.createAccount
        local yourAccount = createAccount.createYourAccount
        local yourCharacter = createAccount.createYourCharacter

        UIwidgetImagen.AccountData = MainWindowsCreateAccount.imagesBanner.accountdatainvalid
        UIwidgetImagen.AllData = MainWindowsCreateAccount.imagesBanner.banneralldatainvalid
        UIwidgetImagen.CharacterData = MainWindowsCreateAccount.imagesBanner.bannercharacterdatainvalid

        UIlabel.RecommendedWorld = yourCharacter.panelRecommendedWorld.worldLabel

        sexModeGroup = UIRadioGroup.create()
        sexModeGroup:addWidget(yourCharacter.panelSex.Male)
        sexModeGroup:addWidget(yourCharacter.panelSex.Female)
        sexModeGroup:selectWidget(yourCharacter.panelSex.Male)

        worldPanel = MainWindowsCreateAccount.mainPanelSelectAGameWorldToPlayOn.worldSelection

        iconsCreateAccount.Password = yourAccount.panelPassword.icons
        iconsCreateAccount.Email = yourAccount.panelEmail.icons
        iconsCreateAccount.RepeatPassword = yourAccount.panelRepeatPassword.icons
        iconsCreateAccount.CheckBox = yourAccount.panelCheckBox.icons
        iconsCreateCharacter.Sex = yourCharacter.panelSex.icons
        iconsCreateCharacter.RecommendedWorld = yourCharacter.panelRecommendedWorld.icons
        iconsCreateCharacter.CharacterName = yourCharacter.panelCharacterName.icons

        toolstips.allExceptPassword = createAccount.testToolstips
        toolstips.password = createAccount.passwordRequirements

        UITextEdit.email = createAccount.test.textEditEmail
        UITextEdit.password = createAccount.test.textEditPassword
        UITextEdit.repeatPassword = createAccount.test.textEditRepeatPassword
        UITextEdit.character = createAccount.test.textEditCharacter

        -- the reCAPTCHA notice only makes sense when the service asks for one
        createAccount.recaptchaNotice:setVisible(data.IsCaptchaDeactivated == false)

        Worlds = data.Worlds
        recommendedWorld = data.RecommendedWorld
        if not findWorldByName(recommendedWorld or '') then
            recommendedWorld = Worlds[1].Name
        end
        setSelectedWorld(recommendedWorld)

        behavioronTextChange()
        behavioronFocusChange()
        behavioronCheckChange()
        updateStartPlayingButton()
        UITextEdit.email:focus()

        -- a longer translation of "Character Name:" moves left instead of going under the text field
        addEvent(function()
            local label = yourCharacter.panelCharacterName.characterNameLabel
            local overlap = label:getX() + label:getWidth() + 6 - UITextEdit.character:getX()
            if overlap > 0 then
                label:setMarginLeft(math.max(0, label:getMarginLeft() - overlap))
            end
        end)
    end)
end

function getCreateAccountWindow()
    return MainWindowsCreateAccount
end

-- /*=============================================
-- =                    onTerminate              =
-- =============================================*/

function destroyCreateAccount()
    if not MainWindowsCreateAccount then
        return
    end
    for _, widget in pairs(UITextEdit) do
        if widget.pendingEvent then
            removeEvent(widget.pendingEvent)
            widget.pendingEvent = nil
        end
    end
    if sexModeGroup then
        sexModeGroup:destroy()
        sexModeGroup = nil
    end
    if not MainWindowsCreateAccount:isDestroyed() then
        MainWindowsCreateAccount:destroy()
    end
    MainWindowsCreateAccount = nil
    worldPanel = nil
    UIwidgetImagen, UITextEdit, iconsCreateAccount, iconsCreateCharacter, UIlabel, toolstips = {}, {}, {}, {}, {}, {}
    Worlds = {}
    recommendedWorld = nil
    processing = false
    nameIsGenerated = false
    lastRequestTime = {}
end

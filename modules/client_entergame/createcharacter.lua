-- Create a new Character (official CreateCharacterDialog, 15.40), opened from Select Character.
-- Requests go to the account creation service (Services.createAccount) with the official JSON bodies,
-- taken from client.exe:
--   {"type":"getaccountcreationstatus"}                       -> Worlds, RecommendedWorld
--   {"Type":"CheckCharacterName","CharacterName"}             -> IsAvailable, errorCode, errorMessage
--   {"Type":"GenerateCharacterName"}                          -> GeneratedName
--   {"Type":"createCharacter","SessionKey","CharacterName","CharacterSex","SelectedWorld","PlayTutorial",
--    "ClientType","NameIsGenerated","DistributionChannel"}
-- Without the service the worlds come from the login (playdata.worlds) and the name is checked only here.

CreateCharacter = {}

local window
local worldPanel
local sexGroup
local tutorialGroup
local nameCheckEvent
local requestId = 0
local nameValid = false
local nameIsGenerated = false
local processing = false
local nameError

local function part(id)
    return window:recursiveGetChildById(id)
end

-- official TooltipTemplate: the reason under the name field while it has the focus
local function updateNameTooltip()
    local field = part('nameEdit')
    local visible = nameError and nameError ~= '' and field:isActive() and #field:getText() > 0
    part('nameTooltip'):showUnder(field, visible and nameError or nil, 200)
end

local NAME_CHECK_DELAY = 500 -- official textAsyncValidationDealy (TibiaStyle.qml)
local MAX_NAME_LENGTH = 29

local function serviceUrl()
    return Services and Services.createAccount and Services.createAccount ~= '' and Services.createAccount or nil
end

local function post(body, callback)
    local url = serviceUrl()
    if not url then
        return false
    end
    HTTP.post(url, json.encode(body), function(message, err)
        if err or type(message) ~= 'string' then
            return callback(nil, err or 'no response')
        end
        local jsonPart = message:match('{.*}')
        local ok, response = pcall(json.decode, jsonPart or '')
        if not ok or type(response) ~= 'table' then
            return callback(nil, 'invalid response')
        end
        callback(response)
    end, false)
    return true
end

-- Rules of tibia.com (manual "Accounts"/"Starting"; dated rules, see the analysis): up to 29 letters, no numbers
-- or special characters, at most 3 words, every word starting with a capital letter.
function CreateCharacter.validateName(name)
    name = tostring(name or '')
    if name == '' then
        return false, tr('Please enter a name for your character.')
    end
    if #name < 2 or #name > MAX_NAME_LENGTH then
        return false, tr('A name must have at least 2 and at most 29 letters.')
    end
    if not name:match('^[A-Za-z ]+$') then
        return false, tr('A name may only contain letters and spaces.')
    end
    if name:find('  ', 1, true) or name:sub(1, 1) == ' ' or name:sub(-1) == ' ' then
        return false, tr('A name must not start or end with a space or contain two spaces in a row.')
    end
    local words = 0
    for word in name:gmatch('%S+') do
        words = words + 1
        if not word:sub(1, 1):match('%u') then
            return false, tr('The first letter of a name has to be a capital letter.')
        end
    end
    if words > 3 then
        return false, tr('A name must not consist of more than 3 words.')
    end
    return true
end

local function updateCreateButton()
    if not window then
        return
    end
    local enabled = nameValid and WorldSelection.getSelected(worldPanel) ~= nil and not processing
    part('createButton'):setEnabled(enabled)
end

local function setNameState(valid, message)
    nameValid = valid
    part('nameCheck'):setOn(valid)
    nameError = message
    updateNameTooltip()
    updateCreateButton()
end

function CreateCharacter.onNameChange(text)
    if not window or CreateCharacter.settingName then
        return
    end
    nameIsGenerated = false
    if nameCheckEvent then
        removeEvent(nameCheckEvent)
        nameCheckEvent = nil
    end

    local valid, message = CreateCharacter.validateName(text)
    if not valid or not serviceUrl() then
        setNameState(valid, message)
        return
    end

    setNameState(false)
    nameCheckEvent = scheduleEvent(function()
        nameCheckEvent = nil
        requestId = requestId + 1
        local id = requestId
        post({ Type = 'CheckCharacterName', CharacterName = text }, function(response, err)
            if not window or id ~= requestId then
                return
            end
            if not response then
                -- service down: keep the local check, the server checks again on creation
                setNameState(true)
                return
            end
            setNameState(response.IsAvailable == true, response.errorMessage)
        end)
    end, NAME_CHECK_DELAY)
end

local function setName(name, generated)
    CreateCharacter.settingName = true
    part('nameEdit'):setText(name)
    part('nameEdit'):setCursorPos(#name)
    CreateCharacter.settingName = false
    CreateCharacter.onNameChange(name)
    nameIsGenerated = generated
end

function CreateCharacter.suggestName()
    if not window then
        return
    end
    post({ Type = 'GenerateCharacterName' }, function(response)
        if window and response and response.GeneratedName and response.GeneratedName ~= '' then
            setName(response.GeneratedName, true)
        end
    end)
end

local function loadWorlds(callback)
    local loginWorlds = WorldSelection.fromLoginWorlds(G.characters)
    local fallbackRecommended = g_settings.get('last-used-world')
    if fallbackRecommended == '' and loginWorlds[1] then
        fallbackRecommended = loginWorlds[1].Name
    end

    local sent = post({ type = 'getaccountcreationstatus' }, function(response)
        if response and type(response.Worlds) == 'table' and #response.Worlds > 0 then
            callback(response.Worlds, response.RecommendedWorld)
        else
            callback(loginWorlds, fallbackRecommended)
        end
    end)
    if not sent then
        callback(loginWorlds, fallbackRecommended)
    end
end

function CreateCharacter.show()
    if window then
        window:show()
        window:raise()
        window:focus()
        return
    end

    g_ui.importStyle('accountform')
    g_ui.importStyle('worldselection')
    window = g_ui.displayUI('createcharacter')
    worldPanel = part('worldSelection')

    sexGroup = UIRadioGroup.create()
    sexGroup:addWidget(part('male'))
    sexGroup:addWidget(part('female'))
    sexGroup:selectWidget(part('male'))

    -- the tutorial is played inside the client from a recording: without it "No" is fixed (official
    -- canChangePlayTutorial = false)
    local tutorial = modules.game_tutorial and modules.game_tutorial.TutorialController
    local canPlay = tutorial ~= nil and tutorial.canPlaySession ~= nil and tutorial:canPlaySession()
    tutorialGroup = UIRadioGroup.create()
    tutorialGroup:addWidget(part('tutorialYes'))
    tutorialGroup:addWidget(part('tutorialNo'))
    -- ASSUMED(15.40): the default comes from the controller; "Yes" for the first character of the account
    local firstCharacter = #(G.characters or {}) == 0
    tutorialGroup:selectWidget(part(canPlay and firstCharacter and 'tutorialYes' or 'tutorialNo'))
    part('tutorialYes'):setEnabled(canPlay)
    part('tutorialNo'):setEnabled(canPlay)

    -- the second radio keeps the official position (235) and moves right when a translation is longer
    for _, pair in ipairs({ { 'male', 'female' }, { 'tutorialYes', 'tutorialNo' } }) do
        local first, second = part(pair[1]), part(pair[2])
        second:setMarginLeft(math.max(second:getMarginLeft(), first:getMarginLeft() + first:getWidth() + 12))
    end

    part('suggestNameButton'):setEnabled(serviceUrl() ~= nil)
    watchFocus(window, { part('nameEdit') }, function()
        if window then
            updateNameTooltip()
        end
    end)
    focusField(part('nameEdit'))

    processing = false
    nameValid = false
    nameIsGenerated = false
    setNameState(false)

    WorldSelection.setup(worldPanel, { worlds = {}, onSelect = updateCreateButton })
    loadWorlds(function(worlds, recommended)
        if not window then
            return
        end
        WorldSelection.setup(worldPanel, { worlds = worlds, recommended = recommended, onSelect = updateCreateButton })
        updateCreateButton()
    end)
end

function CreateCharacter.hide()
    if nameCheckEvent then
        removeEvent(nameCheckEvent)
        nameCheckEvent = nil
    end
    if sexGroup then
        sexGroup:destroy()
        sexGroup = nil
    end
    if tutorialGroup then
        tutorialGroup:destroy()
        tutorialGroup = nil
    end
    if window then
        window:destroy()
        window = nil
        worldPanel = nil
    end
    requestId = requestId + 1
    local list = CharacterList.getWindow and CharacterList.getWindow()
    if list and list:isVisible() then
        list:focus()
    end
end

function CreateCharacter.isVisible()
    return window ~= nil and window:isVisible()
end

function CreateCharacter.getWindow()
    return window
end

function CreateCharacter.buildRequest()
    local world = WorldSelection.getSelected(worldPanel)
    return {
        Type = 'createCharacter',
        SessionKey = G.sessionKey or '',
        CharacterName = part('nameEdit'):getText(),
        CharacterSex = sexGroup:getSelectedWidget() == part('female') and 'female' or 'male',
        SelectedWorld = world and world.Name or '',
        PlayTutorial = tutorialGroup:getSelectedWidget() == part('tutorialYes'),
        ClientType = 'Client',
        NameIsGenerated = nameIsGenerated,
        DistributionChannel = 'Regular',
    }
end

function CreateCharacter.submit()
    if not window or processing or not part('createButton'):isEnabled() then
        return
    end

    local request = CreateCharacter.buildRequest()
    if not serviceUrl() then
        displayErrorBox(tr('Sorry'), tr('This Service is currently not available. Please try again later or use the website.'))
        return
    end

    processing = true
    updateCreateButton()
    post(request, function(response, err)
        if not window then
            return
        end
        processing = false
        updateCreateButton()

        -- ASSUMED(15.40): success = no errorCode (the official reply was not seen); Success is honoured if sent.
        if not response or response.errorCode or response.Success == false then
            local message = response and response.errorMessage or
                tr('This Service is currently not available. Please try again later or use the website.')
            displayErrorBox(tr('Sorry'), message)
            return
        end

        -- select the new character when the list comes back
        g_settings.set('last-used-character', request.CharacterName)
        g_settings.set('last-used-world', request.SelectedWorld)
        CreateCharacter.hide()
        CreateCharacter.reloadCharacterList()
    end)
end

-- ASSUMED(15.40): the official client reloads the list after creating; here the login is sent again with the
-- data of the last login (EnterGame.reloadCharacterList; the password field may already be empty).
function CreateCharacter.reloadCharacterList()
    if EnterGame and EnterGame.reloadCharacterList then
        CharacterList.hide(false)
        EnterGame.reloadCharacterList()
    end
end

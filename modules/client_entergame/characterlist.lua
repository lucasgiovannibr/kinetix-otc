CharacterList = {}

-- private variables
local charactersWindow
local loadBox
local characterList
local errorBox
local waitingWindow
local updateWaitEvent
local resendWaitEvent
local loginEvent

-- the connection to the game server is tried again by itself while the login was not accepted yet (client.exe 15.40):
-- seconds before each new attempt, the last value for the ones after it
local RETRY_DELAYS = { 1, 1, 1, 2, 4, 5 }
local MAX_LOGIN_ATTEMPTS = 9
local loginAttempts = 0
local pendingLogin -- character of the login that waits for its answer

-- window of a server that stopped answering, and the seconds before it closes the connection
local NOT_RESPONDING_TIME = 60
local notRespondingWindow
local notRespondingEvent

-- functionality
local showHiddenCheckbox
local showOutfitsCheckbox
local premiumBenefitsPanel
local premiumButton
local suppressCheckCallbacks = false
local rebuilding = false
local setupTable

-- every checkbox of the window keeps its handler silent while the list fills it
local function setCheckedWithoutCallback(widget, checked)
    if not widget then return end
    suppressCheckCallbacks = true
    widget:setChecked(checked)
    suppressCheckCallbacks = false
end

local SORT_COLUMN = {
    Character = 1,
    Status = 2,
    Level = 3,
    Vocation = 4,
    World = 5
}

local SHOW_HIDDEN_SETTING = 'characterlist-show-hidden'
local SORT_COLUMN_SETTING = 'characterlist-sort-column'
local SORT_ASCENDING_SETTING = 'characterlist-sort-ascending'
local AUTO_RECONNECT_SETTING = 'autoReconnect'
local PINNED_CHARACTERS_SETTING = 'characterlist-pinned-characters'
--[[
    Controls whether the "Premium Benefits Include" panel is visible.

    true  -> panel is displayed
    false -> panel is hidden
]]
local SHOW_PREMIUM_WIDGETS = true

-- The benefits of client.exe 15.40: the key is also the 32px cell of premium-icons-32x32.png (there is no 13).
local PREMIUM_BENEFITS = {
    [0] = 'Access Premium areas',
    [1] = 'No level cap while training your skills offline',
    [2] = 'Cast all powerful spells',
    [3] = 'Tame mounts to travel faster',
    [4] = 'Wear Premium outfits',
    [5] = '50% XP boost for 3 hours every day',
    [6] = 'Lose 30% less on death with a promotion',
    [7] = 'Create Market offers',
    [8] = 'Own and decorate houses',
    [9] = 'Add up to 100 players to your VIP list',
    [10] = 'Store up to 15,000 items in your depot',
    [11] = 'Invite friends to private chats',
    [12] = 'Get stronger with a promotion',
    [14] = 'Fight in PvP and PvE arenas',
    [15] = 'Use two prey slots for free',
    [16] = 'Imbue items with stronger effects',
    [17] = 'Get better daily rewards',
    [18] = 'Use advanced analytics features',
    [19] = 'Solve exclusive quests for the best rewards',
    [20] = 'Benefit of priority login',
    [21] = 'Use mighty summons',
    [22] = 'Create and lead powerful guilds',
    [23] = 'Earn addons to spice up outfits',
    [24] = 'Be the first on new game worlds',
    [25] = 'Regenerate even faster with a promotion.',
    [26] = 'Get a skill bonus through loyalty',
    [27] = 'Track up to 50 items',
    [28] = 'Enhance your soul points with a promotion',
    [29] = 'Add groups to organise your VIP list',
    [30] = 'Track up to 20 quests',
    [31] = 'Customise quick looting to your liking',
    [32] = 'Use up to 6 charms at the same time',
    [33] = 'Organise characters and creatures nearby in secondary battle lists',
    [34] = 'Find teammates for your hunts and quests using the handy Team Finder',
    [35] = 'Use the Wheel of Destiny to greatly increase your power!'
}
-- the first of the three is one of these
local PREMIUM_MAIN_BENEFITS = { 0, 2, 4, 5, 1, 31 }
local PREMIUM_BENEFITS_SHOWN = 3

-- typing letters on the list selects the first character whose name starts with them (official behaviour)
local SEARCH_RESET_DELAY = 250 -- official searchDelay
local searchString = ''
local searchResetEvent

-- autoReconnect Button
local autoReconnectCheckbox
local autoReconnectEvent
local lastLogout = 0
local function removeAutoReconnectEvent() --prevent
    if autoReconnectEvent then
        removeEvent(autoReconnectEvent)
        autoReconnectEvent = nil
    end
end

local function resetUIReferences()
    characterList = nil
    showHiddenCheckbox = nil
    showOutfitsCheckbox = nil
    premiumBenefitsPanel = nil
    premiumButton = nil
    autoReconnectCheckbox = nil
end

local function toBoolean(value, default)
    if value == nil then return default == true end
    local t = type(value)
    if t == 'boolean' then return value end
    if t == 'number' then return value ~= 0 end
    if t == 'string' then
        local v = string.lower(value)
        if v == 'true' or v == '1' then return true end
        if v == 'false' or v == '0' or v == '' then return false end
    end
    return value and true or false
end

local function isPremiumAccount(account)
    if not account then
        return false
    end

    if account.subStatus == SubscriptionStatus.Premium then
        return true
    end

    local premDays = tonumber(account.premDays)
    return premDays ~= nil and premDays > 0
end

-- drawn each time the list opens: the first out of the main ones, the others out of all that are left
function CharacterList.drawPremiumBenefits()
    local drawn = { PREMIUM_MAIN_BENEFITS[math.random(#PREMIUM_MAIN_BENEFITS)] }
    local left = {}
    for id in pairs(PREMIUM_BENEFITS) do
        if id ~= drawn[1] then
            left[#left + 1] = id
        end
    end
    while #drawn < PREMIUM_BENEFITS_SHOWN do
        drawn[#drawn + 1] = table.remove(left, math.random(#left))
    end
    return drawn
end

local function setupPremiumBenefits()
    if not premiumBenefitsPanel then
        return
    end
    for index, id in ipairs(CharacterList.drawPremiumBenefits()) do
        local widget = premiumBenefitsPanel:getChildById('premiumBenefit' .. index)
        if widget then
            widget:getChildById('icon'):setImageClip(torect(string.format('%d 0 32 32', id * 32)))
            widget:getChildById('text'):setText(tr((PREMIUM_BENEFITS[id]:gsub('%%', '%%%%'))))
        end
    end
end

local function getAccountStatusText(account)
    if account.status == AccountStatus.Frozen then
        return tr('Account frozen')
    elseif account.status == AccountStatus.Suspended then
        return tr('Account suspended')
    end

    if account.subStatus ~= SubscriptionStatus.Premium then
        return tr('Free Account')
    end

    local premDays = tonumber(account.premDays) or 0
    if account.gratisPremium or premDays <= 0 or premDays >= 65535 then
        return tr('Gratis Premium Account')
    end
    local daysLeft = premDays == 1 and tr('%d day left', premDays) or tr('%d days left', premDays)
    return string.format('%s (%s)', tr('Premium Account'), daysLeft)
end

local function updatePremiumBenefitsVisibility(account)
    local showBenefits = SHOW_PREMIUM_WIDGETS and not isPremiumAccount(account)
    if premiumBenefitsPanel then
        premiumBenefitsPanel:setVisible(showBenefits)
        if showBenefits then
            premiumBenefitsPanel:setHeight(108)
            premiumBenefitsPanel:setMarginBottom(11)
        else
            premiumBenefitsPanel:setHeight(0)
            premiumBenefitsPanel:setMarginBottom(0)
        end
    end
    if premiumButton then
        premiumButton:setVisible(showBenefits)
    end
end

local function getShowHiddenCharacters()
    return g_settings.getBoolean(SHOW_HIDDEN_SETTING, true)
end

local function setShowHiddenCharacters(value)
    g_settings.set(SHOW_HIDDEN_SETTING, value)
end

local function getShowOutfits()
    return toBoolean(modules.client_options.getOption('showOutfitsOnList'), true)
end

local function setShowOutfits(value)
    value = toBoolean(value, true)
    modules.client_options.setOption('showOutfitsOnList', value)
end

local function getSortColumn()
    local sortColumn = g_settings.getNumber(SORT_COLUMN_SETTING, SORT_COLUMN.Character)
    if sortColumn < SORT_COLUMN.Character or sortColumn > SORT_COLUMN.World then
        sortColumn = SORT_COLUMN.Character
    end
    return sortColumn
end

local function getSortAscending()
    return g_settings.getBoolean(SORT_ASCENDING_SETTING, true)
end

local function getCharacterStatusValue(characterInfo)
    local main = characterInfo.main and 0 or 1
    local hidden = characterInfo.hidden and 0 or 1
    local dailyReward = tonumber(characterInfo.dailyreward) == 0 and 0 or 1
    return main * 100 + hidden * 10 + dailyReward
end

local function getPinnedCharacters()
    local rawPinnedCharacters = g_settings.getNode(PINNED_CHARACTERS_SETTING)
    if type(rawPinnedCharacters) ~= 'table' then
        return {}
    end

    local pinnedCharacters = {}

    -- Legacy compatibility: normalize array/string shapes into a pinKey->true map.
    for key, value in pairs(rawPinnedCharacters) do
        if type(key) == 'number' then
            if type(value) == 'string' and value ~= '' then
                pinnedCharacters[value] = true
            end
        elseif type(key) == 'string' then
            if value == true then
                pinnedCharacters[key] = true
            elseif type(value) == 'number' then
                if value ~= 0 then
                    pinnedCharacters[key] = true
                end
            elseif type(value) == 'string' then
                local normalizedValue = string.lower(value)
                if normalizedValue == 'true' or normalizedValue == '1' then
                    pinnedCharacters[key] = true
                end
            end
        end
    end

    return pinnedCharacters
end

local function setPinnedCharacters(characters)
    g_settings.setNode(PINNED_CHARACTERS_SETTING, characters)
end

local function getCharacterPinKey(characterName, worldName)
    local name = tostring(characterName or '')
    if name == '' then
        return nil
    end

    return string.format('%s|%s', name, tostring(worldName or ''))
end

local function isCharacterPinned(characterName, worldName, pinnedLookup)
    local pinKey = getCharacterPinKey(characterName, worldName)
    if not pinKey then
        return false
    end

    local pinnedCharacters = pinnedLookup or getPinnedCharacters()
    if pinnedCharacters[pinKey] == true then
        return true
    end

    -- Legacy compatibility: old entries were keyed only by character name.
    return pinnedCharacters[tostring(characterName)] == true
end

local function setCharacterPinned(characterName, worldName, isPinned)
    local pinKey = getCharacterPinKey(characterName, worldName)
    if not pinKey then
        return
    end

    local pinnedCharacters = getPinnedCharacters()
    pinnedCharacters[pinKey] = isPinned and true or nil
    pinnedCharacters[tostring(characterName)] = nil
    setPinnedCharacters(pinnedCharacters)
end

local function toLowerText(value)
    return string.lower(tostring(value or ''))
end

local function toNumberValue(value)
    if type(value) == 'number' then
        return value
    end

    local numericValue = tonumber(value)
    if numericValue then
        return numericValue
    end

    if type(value) == 'string' then
        numericValue = tonumber((value:gsub('[^%d%-%.]', '')))
        if numericValue then
            return numericValue
        end
    end

    return 0
end

local PVP_TYPE_LABELS = {
    [0] = 'Open PvP',
    [1] = 'Optional PvP',
    [2] = 'Hardcore PvP',
    [3] = 'Retro Open PvP',
    [4] = 'Retro Hardcore PvP',
}

local function getPvpTypeText(pvpType)
    if pvpType == nil then
        return nil
    end

    local label = PVP_TYPE_LABELS[tonumber(pvpType) or pvpType]
    if label then
        return tr(label)
    end

    if type(pvpType) == 'string' and pvpType ~= '' then
        return pvpType
    end

    return nil
end

local function getCharacterWorldLabel(characterInfo)
    local worldName = tostring(characterInfo.worldName or '')
    if worldName == '' then
        return worldName
    end

    local pvpTypeText = getPvpTypeText(characterInfo.pvptype)
    if not pvpTypeText or pvpTypeText == '' then
        return worldName
    end

    return string.format('%s\n(%s)', worldName, pvpTypeText)
end

-- official comparison (client.exe 15.40, TCharacterSelectionController): pinned characters first in every column and
-- in both orders, then the column in the chosen order, and a tie by name, always ascending
local function compareCharacters(a, b, sortColumn, sortAscending, pinnedLookup)
    local aPinned = isCharacterPinned(a.name, a.worldName, pinnedLookup)
    local bPinned = isCharacterPinned(b.name, b.worldName, pinnedLookup)
    if aPinned ~= bPinned then return aPinned end

    local aValue, bValue
    if sortColumn == SORT_COLUMN.Character then
        aValue, bValue = toLowerText(a.name), toLowerText(b.name)
    elseif sortColumn == SORT_COLUMN.Status then
        aValue, bValue = getCharacterStatusValue(a), getCharacterStatusValue(b)
    elseif sortColumn == SORT_COLUMN.Level then
        aValue, bValue = toNumberValue(a.level), toNumberValue(b.level)
    elseif sortColumn == SORT_COLUMN.Vocation then
        aValue, bValue = toLowerText(a.vocation), toLowerText(b.vocation)
    else
        aValue, bValue = toLowerText(a.worldName), toLowerText(b.worldName)
    end

    if aValue ~= bValue then
        if sortAscending then return aValue < bValue end
        return aValue > bValue
    end

    local aName, bName = toLowerText(a.name), toLowerText(b.name)
    if aName ~= bName then return aName < bName end
    return toLowerText(a.worldName) < toLowerText(b.worldName)
end

local function buildCharacters(pinnedLookup)
    local characters = {}
    if not G.characters then
        return characters
    end

    local showHidden = getShowHiddenCharacters()
    for _, characterInfo in ipairs(G.characters) do
        if showHidden or not characterInfo.hidden then
            table.insert(characters, characterInfo)
        end
    end

    local sortColumn = getSortColumn()
    local sortAscending = getSortAscending()
    table.sort(characters, function(a, b)
        return compareCharacters(a, b, sortColumn, sortAscending, pinnedLookup)
    end)

    return characters
end

-- private functions
local function tryLogin(charInfo, tries)
    tries = tries or 1

    if tries > 50 then
        return
    end

    if g_game.isOnline() then
        if tries == 1 then
            g_game.safeLogout()
			if loginEvent then
				removeEvent(loginEvent)
				loginEvent = nil
			end
        end
        loginEvent = scheduleEvent(function()
            tryLogin(charInfo, tries + 1)
        end, 100)
        return
    end

    CharacterList.hide()

    -- a new character that chose "Play Tutorial": the recorded lesson comes first and then the login; who leaves in the
    -- middle goes back to the list and starts it again the next time
    local tutorial = modules.game_tutorial and modules.game_tutorial.TutorialController
    if charInfo.tutorial and tutorial and tutorial.startSession and tutorial:startSession({
        female = charInfo.female,
        onEnd = function(completed)
            if completed then
                for _, info in ipairs(G.characters or {}) do
                    if info.name == charInfo.characterName and info.worldName == charInfo.worldName then
                        info.tutorial = false
                    end
                end
                CharacterList.rebuildCharactersList()
                charInfo.tutorial = false
                tryLogin(charInfo)
            end
        end
    }) then
        return
    end

    pendingLogin = charInfo
    g_game.loginWorld(G.account, G.password, charInfo.worldName, charInfo.worldHost, charInfo.worldPort,
                      charInfo.characterName, G.authenticatorToken, G.sessionKey)

    -- official connecting_caption / connecting_description (15.40)
    loadBox = displayCancelBox(tr('Connecting'), tr('Connecting to the game world. Please wait.'))
    connect(loadBox, {
        onCancel = function()
            loadBox = nil
            CharacterList.resetLoginAttempts()
            g_game.cancelLogin()
            CharacterList.show()
        end
    })

    -- save last used character
    g_settings.set('last-used-character', charInfo.characterName)
    g_settings.set('last-used-world', charInfo.worldName)
    removeAutoReconnectEvent()
end

-- official time text (client.exe FUN_1406221f0): whole seconds up to 60, then whole minutes, both rounded up
function CharacterList.getWaitTimeText(remainingMs)
    local seconds = math.ceil(remainingMs / 1000)
    if seconds == 1 then
        return tr('%d second', seconds)
    elseif seconds <= 60 then
        return tr('%d seconds', seconds)
    end
    return tr('%d minutes', math.ceil(seconds / 60))
end

-- the height follows the texts, as in WaitDialog.qml
local function fitWaitingWindow(window)
    local height = window:getPaddingTop() + window:getPaddingBottom()
    for _, id in ipairs({ 'infoLabel', 'progressBar', 'timeLabel', 'separator', 'buttonAbort' }) do
        local child = window:getChildById(id)
        if id == 'infoLabel' or id == 'timeLabel' then
            child:setHeight(child:getTextSize().height)
        end
        -- a sibling anchor starts on the last pixel of the one above
        height = height + child:getMarginTop() + child:getHeight() - (id == 'infoLabel' and 0 or 1)
    end
    window:setHeight(height)
end

local WAIT_TICK = 100

local function updateWait(timeStart, duration)
    updateWaitEvent = nil
    if not waitingWindow then
        return
    end

    local elapsed = math.min(g_clock.millis() - timeStart, duration)
    waitingWindow:getChildById('progressBar'):setValue(elapsed, 0, duration)

    -- official login_wait_delay "Trying to reconnect in %1." (15.40)
    waitingWindow:getChildById('timeLabel'):setText(tr('Trying to reconnect in %s.',
        CharacterList.getWaitTimeText(duration - elapsed)))
    fitWaitingWindow(waitingWindow)

    if elapsed < duration then
        updateWaitEvent = scheduleEvent(function()
            updateWait(timeStart, duration)
        end, WAIT_TICK)
    end
end

local function getLoginInfo(row)
    return {
        worldHost = row.worldHost,
        worldPort = row.worldPort,
        worldName = row.worldName,
        characterName = row.characterName,
        tutorial = row.tutorial,
        female = row.female
    }
end

local function resendWait()
    resendWaitEvent = nil
    if waitingWindow then
        waitingWindow:destroy()
        waitingWindow = nil

        if updateWaitEvent then
            updateWaitEvent:cancel()
            updateWaitEvent = nil
        end

        if loginAttempts > 0 and pendingLogin then
            tryLogin(pendingLogin)
        elseif charactersWindow then
            local selected = characterList:getSelectedRow()
            if selected then
                tryLogin(getLoginInfo(selected))
            end
        end
    end
end

local function onLoginWait(message, time)
    CharacterList.destroyLoadBox()

    waitingWindow = g_ui.displayUI('waitinglist')

    local label = waitingWindow:getChildById('infoLabel')
    label:setText(message)

    updateWait(g_clock.millis(), time * 1000)
    resendWaitEvent = scheduleEvent(resendWait, time * 1000)
end

function CharacterList.resetLoginAttempts()
    loginAttempts = 0
    pendingLogin = nil
end

-- true when the failed attempt is followed by another one; after the last the error is shown
local function retryLogin()
    if not pendingLogin then
        return false
    end
    loginAttempts = loginAttempts + 1
    if loginAttempts >= MAX_LOGIN_ATTEMPTS then
        CharacterList.resetLoginAttempts()
        return false
    end
    onLoginWait(tr('Failed to establish connection to the game server.\nFailed attempts so far: %d', loginAttempts),
        RETRY_DELAYS[math.min(loginAttempts, #RETRY_DELAYS)])
    return true
end

-- the server itself put the login on its waiting list: it was reached, so the failed attempts are over
local function onServerLoginWait(message, time)
    CharacterList.resetLoginAttempts()
    onLoginWait(message, time)
end

local function closeNotResponding()
    if notRespondingEvent then
        removeEvent(notRespondingEvent)
        notRespondingEvent = nil
    end
    if notRespondingWindow then
        notRespondingWindow:destroy()
        notRespondingWindow = nil
    end
end

local function closeConnection()
    closeNotResponding()
    g_game.forceLogout()
end

local function updateNotResponding(timeStart)
    notRespondingEvent = nil
    if not notRespondingWindow then
        return
    end
    local duration = NOT_RESPONDING_TIME * 1000
    local elapsed = math.min(g_clock.millis() - timeStart, duration)
    if elapsed >= duration then
        closeConnection()
        return
    end
    notRespondingWindow:getChildById('progressBar'):setValue(elapsed, 0, duration)
    notRespondingWindow:getChildById('timeLabel'):setText(tr('Waiting another %s before closing.',
        CharacterList.getWaitTimeText(duration - elapsed)))
    fitWaitingWindow(notRespondingWindow)
    notRespondingEvent = scheduleEvent(function()
        updateNotResponding(timeStart)
    end, WAIT_TICK)
end

-- the server stopped answering (or answers again): official wait window, "Abort" closes the connection at once.
-- ASSUMED(15.40): how long the server is silent before the window opens; here it is the engine's own limit (5 s)
function CharacterList.onConnectionFailing(failing)
    closeNotResponding()
    if not failing or not g_game.isOnline() then
        return
    end
    notRespondingWindow = g_ui.displayUI('waitinglist')
    notRespondingWindow:setId('notRespondingWindow')
    notRespondingWindow:setText(tr('Warning'))
    notRespondingWindow:getChildById('infoLabel'):setText(tr('Connection lost. Please wait.'))
    notRespondingWindow:getChildById('buttonAbort').onClick = closeConnection
    notRespondingWindow.onEscape = closeConnection
    updateNotResponding(g_clock.millis())
end

function onGameLoginError(message)
    CharacterList.resetLoginAttempts()
    CharacterList.destroyLoadBox()
    -- official caption of a login error (0x14, loginerror_caption, 15.40)
    errorBox = displayErrorBox(tr('Sorry'), trServerMessage(message))
    errorBox.onOk = function()
        errorBox = nil
        CharacterList.showAgain()
    end
end

function onGameSessionEnd(reason)
    CharacterList.destroyLoadBox()
    CharacterList.showAgain()
end

function onGameConnectionError(message, code)
    CharacterList.destroyLoadBox()
    -- a login that was never accepted is a connection that failed, not one that was lost
    local connecting = pendingLogin ~= nil or g_game.getProtocolGame() and g_game.getProtocolGame():isConnecting()
    if retryLogin() then
        return
    end
    errorBox = displayErrorBox(CharacterList.getConnectionErrorText(connecting, message, code))
    errorBox.onOk = function()
        errorBox = nil
        CharacterList.showAgain()
    end
end

-- Official captions and texts (connection_failed_* / connection_lost_*, 15.40). The official failure text then
-- points to www.tibia.com and its FAQ; those lines are left out because they do not apply to this server.
function CharacterList.getConnectionErrorText(connecting, message, code)
    local reason = message and message ~= '' and message or tr('(ERROR %d)', tonumber(code) or 0)
    reason = reason:gsub('%.+$', '')
    if connecting then
        return tr('Connection failed'),
            tr('Cannot connect to the game server.\n\nError: %s.\n\nThe game server is offline.', reason)
    end
    return tr('Connection lost'), tr('The connection to the game server was lost.\n\nError: %s.\n\nPlease try again later.', reason)
end

function onShowHiddenCharacters(widget, isChecked)
    if suppressCheckCallbacks then return end
    setShowHiddenCharacters(isChecked)
    CharacterList.rebuildCharactersList()
end

function onShowOutfits(widget, isChecked)
    if suppressCheckCallbacks then return end
    setShowOutfits(isChecked)
    CharacterList.updateCharactersAppearances(isChecked)
end

function onAutoReconnect(widget, isChecked)
    if suppressCheckCallbacks then return end
    g_settings.set(AUTO_RECONNECT_SETTING, isChecked)
end

-- the button does not toggle itself: the rebuilt list shows the new state (official useButtonShouldBeChecked)
function onPinCharacter(button)
    local row = button:getParent():getParent()
    setCharacterPinned(row.characterName, row.worldName, not row.pinned)
    CharacterList.rebuildCharactersList()
end

function onPremiumButtonClick(widget)
    if Services and Services.getCoinsUrl and Services.getCoinsUrl ~= '' then
        g_platform.openUrl(Services.getCoinsUrl)
        return
    end
    local info = debug.getinfo(1, "Slfn")
    local filename = info.short_src or "unknown_file"
    local line = info.currentline or 0
    local funcname = info.name or "unknown_function"
    displayInfoBox(
        tr('Information'),
        string.format(
            "[%s:%d - %s] Premium URL not configured. Please contact the server administrator.",
            filename,
            line,
            funcname
        )
    )
end

-- public functions
function CharacterList.init()
    connect(g_game, {
        onLoginError = onGameLoginError
    })
    connect(g_game, {
        onSessionEnd = onGameSessionEnd
    })
    connect(g_game, {
        onConnectionError = onGameConnectionError
    })
    connect(g_game, {
        onMapReady = CharacterList.destroyLoadBox
    })
    connect(g_game, {
        onLoginWait = onServerLoginWait
    })
    connect(g_game, {
        onGameEnd = CharacterList.onGameEnd
    })
    connect(g_game, {
        onLogout = onLogout,
        onGameStart = CharacterList.resetLoginAttempts,
        onConnectionFailing = CharacterList.onConnectionFailing
    })

    if G.characters then
        CharacterList.create(G.characters, G.characterAccount)
    end
end

function CharacterList.terminate()
    closeNotResponding()
    disconnect(g_game, {
        onLoginError = onGameLoginError
    })
    disconnect(g_game, {
        onSessionEnd = onGameSessionEnd
    })
    disconnect(g_game, {
        onConnectionError = onGameConnectionError
    })
    disconnect(g_game, {
        onMapReady = CharacterList.destroyLoadBox
    })
    disconnect(g_game, {
        onLoginWait = onServerLoginWait
    })
    disconnect(g_game, {
        onGameEnd = CharacterList.onGameEnd
    })
    disconnect(g_game, {
        onLogout = onLogout,
        onGameStart = CharacterList.resetLoginAttempts,
        onConnectionFailing = CharacterList.onConnectionFailing
    })

    if charactersWindow then
        resetUIReferences()
        charactersWindow:destroy()
        charactersWindow = nil
    end

    if loadBox then
        g_game.cancelLogin()
        loadBox:destroy()
        loadBox = nil
    end

    if waitingWindow then
        waitingWindow:destroy()
        waitingWindow = nil
    end

    if updateWaitEvent then
        removeEvent(updateWaitEvent)
        updateWaitEvent = nil
    end

    if resendWaitEvent then
        removeEvent(resendWaitEvent)
        resendWaitEvent = nil
    end

    if loginEvent then
        removeEvent(loginEvent)
        loginEvent = nil
    end

    removeAutoReconnectEvent()
    destroyCreateAccount()

    CharacterList = nil
end

function CharacterList.create(characters, account, otui)
    if not otui then
        otui = 'characterlist'
    end

    if charactersWindow then
        charactersWindow:destroy()
    end

    charactersWindow = g_ui.displayUI(otui)
    characterList = charactersWindow:getChildById('characters')
    autoReconnectCheckbox = charactersWindow:getChildById('autoReconnect')
    showHiddenCheckbox = charactersWindow:recursiveGetChildById('checkBoxHidden')
    showOutfitsCheckbox = charactersWindow:recursiveGetChildById('checkBoxOutfit')
    premiumBenefitsPanel = charactersWindow:getChildById('premiumBenefitsPanel')
    premiumButton = charactersWindow:getChildById('premiumButton')

    -- the boxes keep the official width (183/104) and grow when a translation is longer
    for _, box in ipairs({ showHiddenCheckbox, showOutfitsCheckbox, autoReconnectCheckbox }) do
        box:setWidth(math.max(box:getWidth(), box:getTextSize().width + 28))
    end
    setupTable()

    -- characters
    G.characters = characters
    G.characterAccount = account

    local accountStatusLabel = charactersWindow:getChildById('accountStatusLabel')
    local accountStatusIcon = charactersWindow:getChildById('accountStatusIcon')

    if showHiddenCheckbox then
        setCheckedWithoutCallback(showHiddenCheckbox, getShowHiddenCharacters())
    end

    if showOutfitsCheckbox then
        setCheckedWithoutCallback(showOutfitsCheckbox, getShowOutfits())
    end

    -- account
    accountStatusLabel:setText(getAccountStatusText(account))
    if accountStatusIcon then
        accountStatusIcon:setImageSource(account.subStatus == SubscriptionStatus.Premium and
            '/images/game/entergame/premium' or '/images/game/entergame/nopremium')
        accountStatusIcon:setWidth(account.subStatus == SubscriptionStatus.Premium and 22 or 20)
    end

    local premDays = tonumber(account.premDays) or 0
    accountStatusLabel:setOn(account.status == AccountStatus.Frozen or account.status == AccountStatus.Suspended or
        (account.subStatus == SubscriptionStatus.Premium and premDays > 0 and premDays <= 7))

    local recoveryWarning = charactersWindow:getChildById('recoveryWarning')
    if recoveryWarning then
        recoveryWarning:setVisible(account.recoverySetupComplete == false)
    end

    setupPremiumBenefits()
    updatePremiumBenefitsVisibility(account)

    charactersWindow.onKeyText = function(widget, keyText)
        return CharacterList.searchByText(keyText)
    end

    CharacterList.rebuildCharactersList()

    setCheckedWithoutCallback(autoReconnectCheckbox, g_settings.getBoolean(AUTO_RECONNECT_SETTING, false))
end

-- states of the daily reward (TibiaDailyRewardStatus.qml): 0 = collected, 1 = not collected, 2 = deactivated on this
-- game world (order of the TibiaEnums DailyRewardState keys in client.exe 15.40: Collected, NotCollected,
-- NotAvailable, _AfterLast; texts dailyreward_state_* of client.en.qm)
local DAILY_REWARD_STATES = {
    [0] = { image = 'icon-dailyrewarddone',
        text = 'Either you have already collected your daily reward or you have not reached the main continent yet.' },
    [1] = { image = 'icon-dailyrewardready', text = 'Your daily reward has not been collected, yet.' },
    [2] = { image = 'icon-dailyrewarddeactivated', text = 'Daily rewards are deactivated on this game world.' },
}

local function fillOutfitCell(cell, info)
    local hasOutfit = (tonumber(info.outfitid) or 0) > 0
    cell:getChildById('unknownOutfit'):setVisible(not hasOutfit)
    local display = cell:getChildById('creature')
    display:setVisible(hasOutfit)
    if not hasOutfit then
        return
    end
    local creature = Creature.create()
    creature:setOutfit({
        type = info.outfitid,
        head = info.headcolor or 0,
        body = info.torsocolor or 0,
        legs = info.legscolor or 0,
        feet = info.detailcolor or 0,
        addons = info.addonsflags or 0
    })
    creature:setDirection(South)
    display:setCreature(creature)
end

local function fillNameCell(cell, info, pinned)
    local main = cell:getChildById('mainCharacter')
    main:setVisible(info.main == true)
    main:setMarginLeft(2 + cell:getTextSize().width + 2)
    local pin = cell:getChildById('pin')
    pin:setOn(pinned)
    pin:setVisible(pinned)
    pin:setTooltip(pinned and tr('Remove pin from this character.') or
        tr('Pin this character to have it always shown at the top of the list.'))
end

local function fillStatusCell(cell, info)
    local state = DAILY_REWARD_STATES[tonumber(info.dailyreward) or 1] or DAILY_REWARD_STATES[1]
    local icon = cell:getChildById('dailyReward')
    icon:setImageSource('/images/game/entergame/' .. state.image)
    icon:setTooltip(tr(state.text))
    cell:getChildById('hiddenIcon'):setVisible(info.hidden == true)
end

local function addCharacterRow(info, showOutfits, pinned)
    local cells = {
        { text = tostring(info.name or ''), style = 'CharacterNameCell' },
        { text = '', style = 'CharacterStatusCell' },
        { text = tostring(info.level or ''), style = 'CharacterCell' },
        { text = tostring(info.vocation or ''), style = 'CharacterCell' },
        { text = getCharacterWorldLabel(info), style = 'CharacterCell' },
    }
    if showOutfits then
        table.insert(cells, 1, { text = '', style = 'CharacterOutfitCell' })
    end
    local row = characterList:addRow(cells, showOutfits and 66 or 29)
    local first = showOutfits and 1 or 0
    if showOutfits then
        fillOutfitCell(row:getChildByIndex(1), info)
    end
    row.nameCell = row:getChildByIndex(first + 1)
    fillNameCell(row.nameCell, info, pinned)
    fillStatusCell(row:getChildByIndex(first + 2), info)

    row.pinned = pinned
    -- these are used by login
    row.characterName = info.name
    row.worldName = info.worldName
    row.worldHost = info.worldIp
    row.worldPort = info.worldPort
    row.tutorial = info.tutorial
    row.female = info.isMale == false
    row.onDoubleClick = function()
        CharacterList.doLogin()
        return true
    end
    return row
end

local function chooseRow(row)
    row:focus()
    characterList:selectRow(row)
    characterList:getChildById('data'):ensureChildVisible(row)
end

setupTable = function()
    -- the order (pinned first) is made by buildCharacters, not by the cells
    characterList.sort = function() end
    characterList.onSelectionChange = function(_, row, oldRow)
        removeAutoReconnectEvent()
        for _, changed in ipairs({ row or false, oldRow or false }) do
            if changed and changed.nameCell then
                changed.nameCell:getChildById('pin'):setVisible(changed.pinned or changed == row)
            end
        end
    end
    characterList.onSortChange = function(_, column, sortType)
        if rebuilding then
            return
        end
        -- the outfit column sorts by name (official refreshSortingTimer)
        if getShowOutfits() then
            column = math.max(column - 1, SORT_COLUMN.Character)
        end
        local ascending = sortType == TABLE_SORTING_ASC
        if column == getSortColumn() then
            ascending = not getSortAscending()
        end
        g_settings.set(SORT_COLUMN_SETTING, column)
        g_settings.set(SORT_ASCENDING_SETTING, ascending)
        -- the click is still inside the header, which the rebuild replaces
        addEvent(CharacterList.rebuildCharactersList)
    end
end

function CharacterList.rebuildCharactersList()
    if not characterList then
        return
    end

    local showOutfits = getShowOutfits()
    local chosen = characterList:getSelectedRow()
    local chosenName = chosen and chosen.characterName or g_settings.get('last-used-character')
    local chosenWorld = chosen and chosen.worldName or g_settings.get('last-used-world')
    local pinnedLookup = getPinnedCharacters() or {}

    setCheckedWithoutCallback(showHiddenCheckbox, getShowHiddenCharacters())
    setCheckedWithoutCallback(showOutfitsCheckbox, showOutfits)

    rebuilding = true
    characterList:clearData()
    local columns = {
        { text = tr('Character'), sortable = true },
        { text = tr('Status'), width = 55, sortable = true },
        { text = tr('Level'), width = 50, sortable = true },
        { text = tr('Vocation'), width = 115, sortable = true },
        { text = tr('World'), width = 200, sortable = true },
    }
    if showOutfits then
        table.insert(columns, 1, { text = '', width = 66, sortable = true })
    end
    characterList:setColumns(columns)
    characterList:setSorting(getSortColumn() + (showOutfits and 1 or 0),
        getSortAscending() and TABLE_SORTING_ASC or TABLE_SORTING_DESC)

    local rowToChoose
    for index, info in ipairs(buildCharacters(pinnedLookup)) do
        local row = addCharacterRow(info, showOutfits, isCharacterPinned(info.name, info.worldName, pinnedLookup))
        if index == 1 or (row.characterName == chosenName and row.worldName == chosenWorld) then
            rowToChoose = row
        end
    end
    rebuilding = false

    if rowToChoose then
        chooseRow(rowToChoose)
        addEvent(function()
            if characterList and characterList:getSelectedRow() == rowToChoose then
                characterList:getChildById('data'):ensureChildVisible(rowToChoose)
            end
        end)
    end
end

function CharacterList.searchByText(keyText)
    if not characterList or not keyText or not keyText:match('^[%a ]$') then
        return false
    end
    if keyText == ' ' and searchString == '' then
        return false
    end

    searchString = searchString .. keyText:upper()
    if searchResetEvent then
        removeEvent(searchResetEvent)
    end
    searchResetEvent = scheduleEvent(function()
        searchString = ''
        searchResetEvent = nil
    end, SEARCH_RESET_DELAY)

    for _, row in ipairs(characterList.rows) do
        if tostring(row.characterName or ''):upper():sub(1, #searchString) == searchString then
            chooseRow(row)
            return true
        end
    end
    return true
end

function CharacterList.manageAccount()
    local url = Services and (Services.manageAccount or Services.websites)
    if url and url ~= '' then
        g_platform.openUrl(url)
        return
    end
    displayInfoBox(tr('Information'), tr('Account management URL not configured. Please contact the server administrator.'))
end

function CharacterList.openCreateCharacter()
    if CreateCharacter and CreateCharacter.show then
        CreateCharacter.show()
    end
end

function CharacterList.getWindow()
    return charactersWindow
end

function CharacterList.destroy()
    CharacterList.hide(true)

    if charactersWindow then
        resetUIReferences()
        charactersWindow:destroy()
        charactersWindow = nil
    end
end

function CharacterList.show()
    if loadBox or errorBox or not charactersWindow then
        return
    end
    charactersWindow:show()
    charactersWindow:raise()
    charactersWindow:focus()

    if showHiddenCheckbox then
        setCheckedWithoutCallback(showHiddenCheckbox, getShowHiddenCharacters())
    end
    if showOutfitsCheckbox then
        setCheckedWithoutCallback(showOutfitsCheckbox, getShowOutfits())
    end

    updatePremiumBenefitsVisibility(G.characterAccount)
    setCheckedWithoutCallback(autoReconnectCheckbox, g_settings.getBoolean(AUTO_RECONNECT_SETTING, false))
end

function CharacterList.hide(showLogin)
    removeAutoReconnectEvent()
    charactersWindow:hide()

    if showLogin and EnterGame and not g_game.isOnline() then
        EnterGame.show()
    end
end

function CharacterList.showAgain()
    if characterList and #characterList.rows > 0 then
        CharacterList.show()
        scheduleAutoReconnect()
    end
end

function CharacterList.isVisible()
    if charactersWindow and charactersWindow:isVisible() then
        return true
    end
    return false
end

function CharacterList.doLogin()
    removeAutoReconnectEvent()
    CharacterList.resetLoginAttempts()
    local selected = characterList and characterList:getSelectedRow()
    if selected then
        local charInfo = getLoginInfo(selected)
        charactersWindow:hide()
        if loginEvent then
            removeEvent(loginEvent)
            loginEvent = nil
        end
        tryLogin(charInfo)
    else
        displayErrorBox(tr('Error'), tr('You must select a character to login!'))
    end
end

function CharacterList.destroyLoadBox()
    if loadBox then
        loadBox:destroy()
        loadBox = nil
    end
    destroyCreateAccount()
end

-- the connection may end while the map is still loading behind the "Connecting" box
function CharacterList.onGameEnd()
    closeNotResponding()
    CharacterList.destroyLoadBox()
    CharacterList.showAgain()
end

function CharacterList.cancelWait()
    CharacterList.resetLoginAttempts()
    if waitingWindow then
        waitingWindow:destroy()
        waitingWindow = nil
    end

    if updateWaitEvent then
        removeEvent(updateWaitEvent)
        updateWaitEvent = nil
    end

    if resendWaitEvent then
        removeEvent(resendWaitEvent)
        resendWaitEvent = nil
    end

    CharacterList.destroyLoadBox()
    CharacterList.showAgain()
end

-- Show Outfits changed (here or in the options): the rows change height and the outfit column comes or goes
function CharacterList.updateCharactersAppearances()
    CharacterList.rebuildCharactersList()
end

function onLogout()
    lastLogout = g_clock.millis()
end

function scheduleAutoReconnect()
    if not g_settings.getBoolean(AUTO_RECONNECT_SETTING) or lastLogout + 2000 > g_clock.millis() then
        return
    end

    removeAutoReconnectEvent()
    autoReconnectEvent = scheduleEvent(executeAutoReconnect, 2500)
end

function executeAutoReconnect()
    if not g_settings.getBoolean(AUTO_RECONNECT_SETTING) then
        return
    end

    if errorBox then
        errorBox:destroy()
        errorBox = nil
    end
    CharacterList.doLogin()
end

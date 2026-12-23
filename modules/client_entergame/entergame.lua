EnterGame = {}

-- the only copy: client_serverlist depends on this module, so it is loaded first
function EnterGame.safeDecrypt(text)
    if not text or text == '' then
        return ''
    end
    local success, result = pcall(g_crypt.decrypt, text)
    return success and result or ''
end
local safeDecrypt = EnterGame.safeDecrypt

-- private variables
local loadBox
local enterGame
local motdWindow
local enterGameButton
local motdEnabled = true
local authErrorBox
local welcomeDialog
local hasAttemptedAuthenticator = false

-- gives the focus to a widget inside panels: every ancestor must be the focused child of its parent
function focusField(field)
    local widget = field
    while widget and widget ~= rootWidget do
        widget:focus()
        widget = widget:getParent()
    end
end

-- calls back whenever the field that receives the keyboard changes. A field alone in its row is always the focused child
-- of the row, so the event comes from the ancestors; use field:isActive(), not isFocused()
function watchFocus(window, fields, callback)
    local watched = {}
    for _, field in ipairs(fields) do
        local widget = field
        while widget and widget ~= rootWidget and not watched[widget] do
            watched[widget] = true
            connect(widget, { onFocusChange = callback })
            if widget == window then
                break
            end
            widget = widget:getParent()
        end
    end
end

-- official KeyNavigation.tab between fields of different panels (the engine only looks for siblings)
function bindTabOrder(fields)
    local function go(from, step)
        for i = 1, #fields do
            local target = fields[(from - 1 + i * step) % #fields + 1]
            if target:isExplicitlyEnabled() and target:isExplicitlyVisible() then
                focusField(target)
                return true
            end
        end
        return true
    end
    for index, field in ipairs(fields) do
        field.onKeyPress = function(_, keyCode, modifiers)
            if keyCode ~= KeyTab then
                return false
            end
            if modifiers == KeyboardNoModifier then
                return go(index, 1)
            elseif modifiers == KeyboardShiftModifier then
                return go(index, -1)
            end
            return false
        end
    end
end

-- Caps Lock: on Windows, Linux (X11) and macOS the key itself is read (g_platform.isCapsLockOn), as the official
-- controller.capsLock; on mobile and in the browser the engine cannot read it, so it is deduced from the last typed
-- letter (isCapsLockTyped).
local CAPS_LOCK_READABLE = { windows = true, linux = true, mac = true }
function canReadCapsLock()
    return CAPS_LOCK_READABLE[g_app.getOs()] == true and not g_platform.isMobile() and g_platform.isCapsLockOn ~= nil
end

-- calls callback(on) now and whenever the key changes, while the window exists (only where canReadCapsLock)
function watchCapsLock(window, callback)
    if not canReadCapsLock() then
        return
    end
    local last = g_platform.isCapsLockOn()
    callback(last)
    local event = cycleEvent(function()
        local on = g_platform.isCapsLockOn()
        if on ~= last then
            last = on
            callback(on)
        end
    end, 150)
    connect(window, { onDestroy = function() removeEvent(event) end })
end

-- upper case without Shift, or lower case with Shift; nil when the last character is not a letter
function isCapsLockTyped(text)
    local last = text:sub(-1)
    if not last:match('%a') then
        return nil
    end
    return (last:match('%u') ~= nil) ~= g_keyboard.isShiftPressed()
end

-- private functions
local function onError(protocol, message, errorCode)
    if loadBox then
        loadBox:destroy()
        loadBox = nil
    end

    if not errorCode and not enterGame:recursiveGetChildById('rememberEmailBox'):isChecked() then
        EnterGame.clearAccountFields()
    end

    -- official caption of a login error (loginerror_caption, 15.40)
    local errorBox = displayErrorBox(tr('Sorry'), message)
    connect(errorBox, {
        onOk = EnterGame.show
    })
end

local function onCharacterList(protocol, characters, account, otui)
    local httpLogin = enterGame:recursiveGetChildById('httpLoginBox'):isChecked()

    -- Try add server to the server list
    ServerList.add(G.host, G.port, g_game.getClientVersion(), httpLogin)

    -- Save 'Stay logged in' setting (also "Stay Logged In for Session" in Options > Misc.)
    local stayLogged = enterGame:recursiveGetChildById('stayLoggedBox'):isChecked()
    g_settings.set('staylogged', stayLogged)
    if modules.client_options then
        modules.client_options.setOption('stayLoggedInByDefault', stayLogged)
    end
    g_settings.set('httpLogin', httpLogin)

    -- the official box (gamewindow.qml, remember_email) keeps only the e-mail; here it keeps the password too
    g_settings.remove('password')
    if enterGame:recursiveGetChildById('rememberEmailBox'):isChecked() then
        local autoLogin = enterGame:recursiveGetChildById('autoLoginBox'):isChecked()
        g_settings.set('account', g_crypt.encrypt(G.account))

        ServerList.setServerAccount(G.host, G.account)
        ServerList.setServerPassword(G.host, G.password)
        ServerList.setServerAutologin(G.host, autoLogin)

        g_settings.set('autologin', autoLogin)
        ServerList.save()
    else
        -- reset server list account/password
        ServerList.setServerAccount(G.host, '')
        ServerList.setServerPassword(G.host, '')
        ServerList.setServerAutologin(G.host, false)
        g_settings.set('autologin', false)
        ServerList.save()

        EnterGame.clearAccountFields()
    end

    if loadBox then
        loadBox:destroy()
        loadBox = nil
    end

    -- ", Preview" goes to the label only: worldName is also the first line sent to the game server (Protocol::onConnect)
    for _, characterInfo in pairs(characters) do
        characterInfo.worldLabel = characterInfo.worldName
        if characterInfo.previewState and characterInfo.previewState ~= PreviewState.Default then
            characterInfo.worldLabel = characterInfo.worldName .. ', Preview'
        end
    end

    CharacterList.create(characters, account, otui)
    CharacterList.show()

    if motdEnabled then
        local lastMotdNumber = g_settings.getNumber('motd')
        if G.motdNumber and G.motdNumber ~= lastMotdNumber then
            g_settings.set('motd', G.motdNumber)
            motdWindow = displayInfoBox(tr('Message of the day'), G.motdMessage)
            connect(motdWindow, {
                onOk = function()
                    CharacterList.show()
                    motdWindow = nil
                end
            })
            CharacterList.hide()
        end
    end
end

local function loadServerListModule()
    local module = g_modules.getModule('client_serverlist')

    if module and not module:isLoaded() then
        module:load()
    end
end

-- warns when a server entry (init.lua or saved list) asks for another version; it is ignored
local function warnIgnoredProtocol(host, protocol)
    protocol = tonumber(protocol)
    if protocol and protocol ~= g_game.getFixedClientVersion() then
        g_logger.warning(string.format('Server "%s" asks for client version %d, but this client is fixed at %d.',
            tostring(host), protocol, g_game.getFixedClientVersion()))
    end
end

-- loads the assets of a version ahead of the login, so the bottom menu can draw the boosted creatures
local function preloadAssets(version)
    if not version or g_game.isOnline() then
        return
    end

    -- missing assets are left to the login, which offers the download
    local assets = modules.client_assets
    if assets and assets.isClientVersionInstalled and not assets.isClientVersionInstalled(version) then
        return
    end

    g_game.setClientVersion(version)
    g_game.setProtocolVersion(g_game.getClientProtocolVersion(version))
end

-- public functions
function EnterGame.init()
    enterGame = g_ui.displayUI('entergame')
    Keybind.new("Misc.", "Change Character", "Ctrl+G", "")
    Keybind.bind("Misc.", "Change Character", {
      {
        type = KEY_DOWN,
        callback = EnterGame.openWindow,
      }
    })

    local host = g_settings.get('host')
    local port = g_settings.get('port')
    local stayLogged = g_settings.getBoolean('staylogged', true)
    local autologin = g_settings.getBoolean('autologin')
    local httpLogin = g_settings.getBoolean('httpLogin')
    -- single-version client: no selector, the version is fixed in gamelib/game.lua
    local clientVersion = g_game.getFixedClientVersion()

    -- only fills the port field; the login is always the web one (see EnterGame.doLogin)
    if not port or port == 0 then
        port = 7171
    end

    local servers = g_settings.getNode("ServerList") or {}
    g_settings.remove('password')
    local serverData = servers[host] or {}
    if serverData and serverData.account then
        EnterGame.setAccountName(serverData.account)
        EnterGame.setPassword(serverData.password)
    else
        EnterGame.setAccountName('')
        EnterGame.setPassword('')
        enterGame:recursiveGetChildById('rememberEmailBox'):setChecked(false)
    end
    
    enterGame:recursiveGetChildById('autoLoginBox'):setChecked(serverData.autologin == true)
    enterGame:recursiveGetChildById('serverHostTextEdit'):setText(host)
    enterGame:recursiveGetChildById('serverPortTextEdit'):setText(port)
    enterGame:recursiveGetChildById('stayLoggedBox'):setChecked(stayLogged)
    enterGame:recursiveGetChildById('httpLoginBox'):setChecked(httpLogin)

    connect(enterGame:recursiveGetChildById('rememberEmailBox'), {
        onCheckChange = function(self, checked)
            local host = enterGame:recursiveGetChildById('serverHostTextEdit'):getText()
            local account = enterGame:recursiveGetChildById('accountNameTextEdit'):getText()
            local password = enterGame:recursiveGetChildById('accountPasswordTextEdit'):getText()

            if checked and #account > 0 then
                local autoLogin = enterGame:recursiveGetChildById('autoLoginBox'):isChecked() or false
                ServerList.setServerAccount(host, account)
                ServerList.setServerPassword(host, password)
                ServerList.setServerAutologin(host, autoLogin)
                g_settings.set('host', host)
            else
                ServerList.setServerAccount(host, '')
                ServerList.setServerPassword(host, '')
                ServerList.setServerAutologin(host, false)
            end

            ServerList.save()
            g_configs.saveSettings()
        end
    })

    -- "Auto login" off: the e-mail and the password stay while the box to remember them is checked
    connect(enterGame:recursiveGetChildById('autoLoginBox'), {
        onCheckChange = function(self, checked)
            if checked or not ServerList then
                return
            end
            local host = enterGame:recursiveGetChildById('serverHostTextEdit'):getText()
            ServerList.setServerAutologin(host, false)
            g_settings.set('autologin', false)
            ServerList.save()
        end
    })

    if Servers_init and next(Servers_init) ~= nil then
        local server = Servers_init[host]
        enterGame.disableToken = not (server and server.useAuthenticator)
        if table.size(Servers_init) == 1 then
            local hostInit, valuesInit = next(Servers_init)
            EnterGame.setUniqueServer(hostInit, valuesInit.port, valuesInit.protocol)
            EnterGame.setHttpLogin(valuesInit.httpLogin)
        elseif not host or host == "" then
            local hostInit, valuesInit = next(Servers_init)
            EnterGame.setDefaultServer(hostInit, valuesInit.port, valuesInit.protocol)
            EnterGame.setHttpLogin(valuesInit.httpLogin)
        end
    end

    -- with a single server, setUniqueServer has already done it
    if not Servers_init or table.size(Servers_init) ~= 1 then
        preloadAssets(clientVersion)
    end

    enterGame:hide()

    connect(g_game, {
        onMapReady = EnterGame.hidePanels
    })

    connect(g_game, {
        onGameEnd = EnterGame.showPanels
    })

    if g_app.isRunning() and not g_game.isOnline() then
        enterGame:show()
    end
end

-- "Stay Logged In for Session" changed in the Options
function EnterGame.setStayLogged(value)
    local box = enterGame and enterGame:recursiveGetChildById('stayLoggedBox')
    if box then
        box:setChecked(value)
    end
end

function EnterGame.hidePanels()
    if g_modules.getModule("client_bottommenu"):isLoaded()  then
        modules.client_bottommenu.hide()
    end
    modules.client_topmenu.hide()
end

function EnterGame.showPanels()
    if g_modules.getModule("client_bottommenu"):isLoaded()  then
        modules.client_bottommenu.show()
    end
    modules.client_topmenu.show()
end

function EnterGame.showServerList()
    loadServerListModule()

    if ServerList then
        ServerList.show()
    end
end

function EnterGame.firstShow()
    if EnterGame.shouldShowWelcome() then
        EnterGame.showWelcome()
    else
        EnterGame.show()
    end

    local host = g_settings.get('host')
    local servers = g_settings.getNode('ServerList') or {}
    local serverData = servers[host] or {}
    local account = safeDecrypt(serverData.account)
    local password = safeDecrypt(serverData.password)
    local autologin = serverData.autologin == true
    if #host > 0 and #password > 0 and #account > 0 and autologin then
        addEvent(function()
            if not g_settings.getBoolean('autologin') then
                return
            end
            EnterGame.doLogin()
        end)
    end

    if Services and Services.status then
        if g_modules.getModule("client_bottommenu"):isLoaded()  then
            EnterGame.postCacheInfo()
            EnterGame.postEventScheduler()
            EnterGame.postShowCreatureBoost()
        end
    end
end

function EnterGame.terminate()
    Keybind.delete("Misc.", "Change Character")

    disconnect(g_game, {
        onMapReady = EnterGame.hidePanels
    })
    disconnect(g_game, {
        onGameEnd = EnterGame.showPanels
    })

    if enterGame then
        enterGame:destroy()
        enterGame = nil
    end

    if welcomeDialog then
        welcomeDialog:destroy()
        welcomeDialog = nil
    end

    if motdWindow then
        motdWindow:destroy()
        motdWindow = nil
    end

    if loadBox then
        loadBox:destroy()
        loadBox = nil
    end

    G.loginHttp = nil
    LoginDialogs.terminate()

    EnterGame = nil
end

local function reportRequestWarning(requestType, msg, errorCode)
    g_logger.warning(("[Webscraping - %s] %s"):format(requestType, msg), errorCode)
end

function EnterGame.postCacheInfo()
    local requestType = 'cacheinfo'

    local onRecvInfo = function(message, err)

        if err then
            -- onError(nil, 'Bad Request. Game_entergame postCacheInfo1 ', 400)
            reportRequestWarning(requestType, "Bad Request. Game_entergame postCacheInfo1")
            return
        end

        local jsonString = message:match("{.*}")
        if not jsonString then
            reportRequestWarning(requestType, "Invalid JSON response format")
            return
        end

        local success, response = pcall(function() return json.decode(jsonString) end)
        if not success or not response then
            reportRequestWarning(requestType, "Failed to parse JSON response")
            return
        end

        if response.errorMessage then
            reportRequestWarning(requestType, response.errorMessage, response.errorCode)
            return
        end

        modules.client_topmenu.setPlayersOnline(response.playersonline)
        modules.client_topmenu.setTwitchStreams(response.twitchstreams)
        modules.client_topmenu.setTwitchViewers(response.twitchviewer)
        modules.client_topmenu.setYoutubeStreams(response.gamingyoutubestreams)
        modules.client_topmenu.setYoutubeViewers(response.gamingyoutubeviewer)
        -- not in the official answer: addresses of the server's own channels
        modules.client_topmenu.setDiscordStreams(response.discord_online)
        modules.client_topmenu.setLiveUrl('twitch', response.twitch_link)
        modules.client_topmenu.setLiveUrl('youtube', response.youtube_link)
        modules.client_topmenu.setLiveUrl('discord', response.discord_link)
    end

    HTTP.post(Services.status, json.encode({
        type = requestType
    }), onRecvInfo, false)
end

function EnterGame.postEventScheduler()
    local requestType = 'eventschedule'
    local onRecvInfo = function(message, err)
        if err then
            reportRequestWarning(requestType, "Bad Request.Game_entergame postEventScheduler1")
            return
        end

        local jsonString = message:match("{.*}")
        if not jsonString then
            reportRequestWarning(requestType, "Invalid JSON response format")
            return
        end

        local success, response = pcall(function() return json.decode(jsonString) end)
        if not success or not response then
            reportRequestWarning(requestType, "Failed to parse JSON response")
            return
        end

        if response.errorMessage then
            reportRequestWarning(requestType, response.errorMessage, response.errorCode)
            return
        end
        modules.client_bottommenu.setEventsSchedulerTimestamp(response.lastupdatetimestamp)
        modules.client_bottommenu.setEventsSchedulerCalender(response.eventlist)
    end

    HTTP.post(Services.status, json.encode({
        type = requestType
    }), onRecvInfo, false)
end

function EnterGame.postShowCreatureBoost()
    local requestType = 'boostedcreature'
    local onRecvInfo = function(message, err)
        if err then
            -- onError(nil, 'Bad Request. 1 Game_entergame postShowCreatureBoost', 400)
            reportRequestWarning(requestType, "Bad Request.Game_entergame postShowCreatureBoost1")
            return
        end

        local jsonString = message:match("{.*}")
        if not jsonString then
            reportRequestWarning(requestType, "Invalid JSON response format")
            return
        end

        local success, response = pcall(function() return json.decode(jsonString) end)
        if not success or not response then
            reportRequestWarning(requestType, "Failed to parse JSON response")
            return
        end

        if response.errorMessage then
            reportRequestWarning(requestType, response.errorMessage, response.errorCode)
            return
        end

        modules.client_bottommenu.setBoostedCreatureAndBoss(response)
    end

    HTTP.post(Services.status, json.encode({
        type = requestType
    }), onRecvInfo, false)
end

function EnterGame.show()
    if g_game.isOnline() or CharacterList.isVisible() then -- fix login quickly error (http post)
        return
    end

    if loadBox then
        return
    end

    if welcomeDialog then
        welcomeDialog:hide()
    end
    enterGame:show()
    enterGame:raise()
    enterGame:focus()
    EnterGame.focusLoginField()
    hasAttemptedAuthenticator = false
end

function EnterGame.hide()
    enterGame:hide()
end

-- Welcome panel (showCreateAccountOption of gamewindow.qml:464-530): Login or Create New Account.
-- ASSUMED(15.40): shown on the first screen when the account service is configured and no e-mail is remembered
function EnterGame.shouldShowWelcome()
    local service = Services and Services.createAccount
    if not service or service == '' then
        return false
    end
    return #enterGame:recursiveGetChildById('accountNameTextEdit'):getText() == 0
end

function EnterGame.showWelcome()
    if g_game.isOnline() or CharacterList.isVisible() or loadBox then
        return
    end
    if not welcomeDialog then
        welcomeDialog = g_ui.createWidget('LoginWelcomeDialog', rootWidget)
    end
    enterGame:hide()
    welcomeDialog:show()
    welcomeDialog:raise()
    welcomeDialog:focus()
end

function EnterGame.isWelcomeVisible()
    return welcomeDialog ~= nil and welcomeDialog:isVisible()
end

-- official controller.goToLogin
function EnterGame.goToLogin()
    EnterGame.show()
end

-- official controller.goToCreateNewAccount: the Start Your Journey window, as the "Create New Account" button
function EnterGame.goToCreateNewAccount()
    EnterGame.show()
    enterGame:recursiveGetChildById('btnCreateNewAccount'):disable()
    createWidgetAccount()
end

-- official clearLoginMask (gamewindow.qml:93-99), on Escape and on the buttons of the top bar. The official client always
-- clears the password; here the box remembers both fields, so both stay while it is checked
function EnterGame.clearLoginMask()
    if not enterGame:recursiveGetChildById('rememberEmailBox'):isChecked() then
        enterGame:recursiveGetChildById('accountNameTextEdit'):clearText()
        enterGame:recursiveGetChildById('accountPasswordTextEdit'):clearText()
    end
end

-- official loginClicked (gamewindow.qml:108-114): nothing happens while one of the two fields is empty
function EnterGame.loginPressed()
    if #enterGame:recursiveGetChildById('accountNameTextEdit'):getText() == 0 or
        #enterGame:recursiveGetChildById('accountPasswordTextEdit'):getText() == 0 then
        return
    end
    EnterGame.doLogin()
end

-- official setFocusToLoginTextField (gamewindow.qml:84-91)
function EnterGame.focusLoginField()
    local email = enterGame:recursiveGetChildById('accountNameTextEdit')
    focusField(#email:getText() == 0 and email or enterGame:recursiveGetChildById('accountPasswordTextEdit'))
end

function EnterGame.openWindow()
    if g_game.isOnline() then
        CharacterList.show()
    elseif not g_game.isLogging() and not CharacterList.isVisible() then
        EnterGame.show()
    end
end

-- keepRemember: leaves the box as the user put it (an account just created is not stored without being asked)
function EnterGame.setAccountName(account, keepRemember)
    local decrypted = safeDecrypt(account or '')
    enterGame:recursiveGetChildById('accountNameTextEdit'):setText(decrypted)
    enterGame:recursiveGetChildById('accountNameTextEdit'):setCursorPos(-1)
    if not keepRemember then
        enterGame:recursiveGetChildById('rememberEmailBox'):setChecked(#decrypted > 0)
    end
end

function EnterGame.setPassword(password)
    enterGame:recursiveGetChildById('accountPasswordTextEdit'):setText(safeDecrypt(password or ''))
end

function EnterGame.setHttpLogin(httpLogin)
    if type(httpLogin) == "boolean" then
        enterGame:recursiveGetChildById('httpLoginBox'):setChecked(httpLogin)
    else
        enterGame:recursiveGetChildById('httpLoginBox'):setChecked(#httpLogin > 0)
    end
end

function EnterGame.clearAccountFields()
    enterGame:recursiveGetChildById('accountNameTextEdit'):clearText()
    enterGame:recursiveGetChildById('accountPasswordTextEdit'):clearText()
    focusField(enterGame:recursiveGetChildById('accountNameTextEdit'))
    g_settings.remove('account')
    g_settings.remove('password')
end

function EnterGame.tryHttpLogin(clientVersion, httpLogin)
    g_game.setClientVersion(clientVersion)
    g_game.setProtocolVersion(g_game.getClientProtocolVersion(clientVersion))
    g_game.chooseRsa(G.host)
    if not modules.game_things.isLoaded() then
        if loadBox then
            loadBox:destroy()
            loadBox = nil
        end

        local errorBox = displayErrorBox(tr("Login Error"), string.format("Things are not loaded, please put assets in things/%d/<assets>.", clientVersion))
        connect(errorBox, {
            onOk = EnterGame.show
        })
        return
    end

    -- Show connecting message immediately
    loadBox = displayCancelBox(tr('Connecting'), tr('Your character list is being loaded. Please wait.'))
    connect(loadBox, {
        onCancel = function(msgbox)
            loadBox = nil
            G.requestId = 0
            EnterGame.show()
        end
    })

    local host, path = G.host, "/"
    local httpsScheme = G.host:find("^https://") ~= nil
    if G.host:find("https?://") then
        local url = G.host:gsub("https?://", "")
        host, path = url:match("([^/]+)(/.*)")
        if not host then
            host = url
            path = "/"
        elseif not path or path == "" then
            path = "/"
        end
        local hostPort = host:match(":(%d+)$")
        if hostPort then
            host = host:gsub(":%d+$", "")
            G.port = tonumber(hostPort)
        end
    end

    if not G.port then
        if G.host:find("https") then
            G.port = 443
        else
            G.port = 80
        end
    end

    -- the scheme of the address decides; without one, the HTTP box. The C++ no longer retries an HTTPS
    -- failure over plain HTTP (15.40 logs in over HTTPS only)
    if httpsScheme or G.port == 443 then
        httpLogin = false
    elseif G.host:find("^http://") then
        httpLogin = true
    end

    -- a new id per request: a late answer of an earlier (cancelled) request no longer matches
    G.lastRequestId = (G.lastRequestId or 0) + 1
    G.requestId = G.lastRequestId

    -- the one-shot keys of this request (codes of the dialogs, Resend) are kept for reading the answer
    G.lastLoginExtra = G.loginExtra or {}
    G.loginExtra = nil
    local fields = EnterGame.buildLoginFields(G.lastLoginExtra)

    -- kept until the answer: the request runs in another thread and must not lose its object
    G.loginHttp = LoginHttp.create()
    G.loginHttp:httpLogin(host, path, G.port, G.account, G.password, G.requestId, httpLogin == true,
        json.encode(fields))
end

-- ASSUMED(15.40): the values of clienttype, clientversion, operatingsystem and assetversion are not in client.exe
-- (only the keys); "Client" is the ClientType of the official account creation request.
local function getOperatingSystem()
    local os = g_platform and g_platform.getOSName and g_platform.getOSName() or ''
    return os ~= '' and os or 'Windows'
end

-- Keys of the 15.40 web login request (client.exe): stayloggedin, token, emailcode, emailcoderequest,
-- deviceverificationcode, trusteddevicetoken, clienttype, clientversion, operatingsystem, assetversion and the
-- loginconfirmation* keys. email, password and type are added by the C++ (LoginHttp::httpLogin).
-- extra: one-shot values of the dialogs (logindialogs.lua)
function EnterGame.buildLoginFields(extra)
    extra = extra or {}
    local version = g_game.getFixedClientVersion()
    local fields = {
        stayloggedin = G.stayLogged == true,
        clienttype = 'Client',
        clientversion = string.format('%d.%02d', math.floor(version / 100), version % 100),
        operatingsystem = getOperatingSystem(),
        assetversion = tostring(version),
    }
    local token = extra.authenticatorToken or G.authenticatorToken
    if token and token ~= '' then
        fields.token = token
    end
    if extra.emailCode and extra.emailCode ~= '' then
        fields.emailcode = extra.emailCode
    end
    if extra.emailCodeRequest then
        fields.emailcoderequest = true
    end
    if extra.deviceVerificationCode and extra.deviceVerificationCode ~= '' then
        fields.deviceverificationcode = extra.deviceVerificationCode
    end
    local trusted = EnterGame.getTrustedDeviceToken(G.host, G.account)
    if trusted ~= '' then
        fields.trusteddevicetoken = trusted
    end
    if extra.loginConfirmationToken and extra.loginConfirmationToken ~= '' then
        fields.loginconfirmationtoken = extra.loginConfirmationToken
    end
    if extra.loginConfirmationCodeRequest then
        fields.loginconfirmationcoderequest = true
    end
    if extra.loginConfirmationMethod then
        fields.loginconfirmationmethod = extra.loginConfirmationMethod
    end
    if extra.loginConfirmationCode and extra.loginConfirmationCode ~= '' then
        fields.loginconfirmationcode = extra.loginConfirmationCode
    end
    return fields
end

-- Trusted Device (request_two_factor_trusted_device, 15.40): only the token the service gave is kept, per server and
-- e-mail, ciphered like the remembered e-mail; never the password
local function trustedDeviceKey(host, account)
    return tostring(host or '') .. '|' .. tostring(account or ''):lower()
end

function EnterGame.getTrustedDeviceToken(host, account)
    if not account or account == '' then
        return ''
    end
    local node = g_settings.getNode('trustedDevices') or {}
    return safeDecrypt(node[trustedDeviceKey(host, account)])
end

function EnterGame.setTrustedDeviceToken(host, account, token)
    if not account or account == '' then
        return
    end
    local node = g_settings.getNode('trustedDevices') or {}
    node[trustedDeviceKey(host, account)] = token and token ~= '' and g_crypt.encrypt(token) or nil
    g_settings.setNode('trustedDevices', node)
end

-- a new request with the values of a login dialog (code, Resend, confirmation method); the e-mail and the password
-- are read from the login window again, as the official client resends the whole login
function EnterGame.retryLogin(extra)
    extra = extra or {}
    if extra.authenticatorToken then
        hasAttemptedAuthenticator = true
        G.authenticatorToken = extra.authenticatorToken
    end
    G.loginExtra = extra
    G.account = enterGame:recursiveGetChildById('accountNameTextEdit'):getText()
    G.password = enterGame:recursiveGetChildById('accountPasswordTextEdit'):getText()
    G.host = enterGame:recursiveGetChildById('serverHostTextEdit'):getText()
    G.port = tonumber(enterGame:recursiveGetChildById('serverPortTextEdit'):getText())
    EnterGame.tryHttpLogin(g_game.getFixedClientVersion(), enterGame:recursiveGetChildById('httpLoginBox'):isChecked())
end

-- the dialogs were cancelled: nothing of the second factor goes to the next login
function EnterGame.clearSecondFactor()
    hasAttemptedAuthenticator = false
    G.authenticatorToken = nil
    G.loginExtra = nil
    G.trustedDeviceRequested = nil
end

function printTable(t)
    for k, v in pairs(t) do
        if type(v) == "table" then
            print(string.format("%q: {", k))
            printTable(v)
            print("}")
        else
            print(string.format("%q:", k) .. tostring(v) .. ",")
        end
    end
end

function EnterGame.loginSuccess(requestId, jsonSession, jsonWorlds, jsonCharacters)
    if G.requestId ~= requestId then
        return
    end
    G.loginHttp = nil -- the request is over

    -- Update the existing loadBox message or create new one if it doesn't exist
    if loadBox then
        loadBox:destroy()
    end
    loadBox = displayCancelBox(tr('Connecting'), tr('Your character list is being loaded. Please wait.'))

    connect(loadBox, {
        onCancel = function(msgbox)
            loadBox = nil
            G.requestId = 0
            EnterGame.show()
        end
    })

    local worlds = {}
    for _, world in ipairs(json.decode(jsonWorlds)) do
        worlds[world.id] = {
            name = world.name,
            ip = world.externaladdressprotected,
            port = world.externalportprotected,
            -- PreviewState number (0 default, 1 inactive, 2 active) of the web login
            previewState = tonumber(world.previewstate) or PreviewState.Default,
            pvptype = world.pvptype,
            -- 15.40 (client.exe) world keys
            location = world.location,
            restrictedStore = world.restrictedstore == true,
            antiCheatProtection = world.anticheatprotection == true,
        }
    end

    local characters = {}
    for index, character in ipairs(json.decode(jsonCharacters)) do
        local world = worlds[character.worldid] or { name = '' }
        characters[index] = {
            name = character.name,
            level = character.level,
            main = character.ismaincharacter,
            dailyreward = character.dailyrewardstate,
            hidden = character.ishidden,
            vocation = character.vocation,
            outfitid = character.outfitid,
            headcolor = character.headcolor,
            torsocolor = character.torsocolor,
            legscolor = character.legscolor,
            detailcolor = character.detailcolor,
            addonsflags = character.addonsflags,
            worldName = world.name,
            worldIp = world.ip,
            worldPort = world.port,
            previewState = world.previewState,
            pvptype = world.pvptype,
            -- 15.40 (client.exe) character and world keys
            isMale = character.ismale ~= false,
            tutorial = character.tutorial == true,
            worldLocation = world.location,
            restrictedStore = world.restrictedStore,
        }
    end

    local session = json.decode(jsonSession)

    local premiumUntil = tonumber(session.premiumuntil) or 0

    -- session.status: "active", "frozen" or "suspended" (official login service)
    local sessionStatus = tostring(session.status or ''):lower()
    local isPremium = session.ispremium
    if isPremium == nil then
        isPremium = premiumUntil > os.time()
    end
    local account = {
        status = sessionStatus == 'frozen' and AccountStatus.Frozen or
            sessionStatus == 'suspended' and AccountStatus.Suspended or AccountStatus.Ok,
        premDays = math.floor((premiumUntil - os.time()) / 86400),
        subStatus = isPremium and SubscriptionStatus.Premium or SubscriptionStatus.Free,
        recoverySetupComplete = session.recoverysetupcomplete ~= false,
        sessionKey = session.sessionkey,
        -- 15.40 (client.exe) session keys
        isReturner = session.isreturner == true,
        showRewardNews = session.showrewardnews == true,
        loginEmail = session.loginemail,
    }

    -- set session key
    G.sessionKey = session.sessionkey

    -- Trusted Device: keep the token only when the box was checked (or after a device verification code)
    local extra = G.lastLoginExtra or {}
    if session.trusteddevicetoken and session.trusteddevicetoken ~= '' and
        (G.trustedDeviceRequested or extra.deviceVerificationCode) then
        EnterGame.setTrustedDeviceToken(G.host, G.account, session.trusteddevicetoken)
    end
    G.trustedDeviceRequested = nil
    G.lastLoginExtra = nil

    onCharacterList(nil, characters, account)
    LoginDialogs.showAfterLogin(session)
end

-- Official text when the login service does not answer (login_failed_error_message, 15.40); the technical
-- reason goes to the log. A message sent by the service (errorMessage) is shown as it is.
local LOGIN_FAILED_TEXT = 'Login failed. Tibia might currently be down for maintenance. Please try again later.'

function EnterGame.loginFailed(requestId, msg, result, errorBody)
    if G.requestId ~= requestId then
        return
    end
    G.loginHttp = nil -- the request is over

    -- second factor, device verification and login confirmation (15.40): the whole error answer comes as JSON
    local body = {}
    if type(errorBody) == 'string' and errorBody ~= '' then
        local ok, decoded = pcall(json.decode, errorBody)
        if ok and type(decoded) == 'table' then
            body = decoded
            body.errorCode = body.errorCode or result
        end
    end
    local kind = LoginDialogs.classifyError(result, body)
    if kind then
        local extra = G.lastLoginExtra or {}
        G.lastLoginExtra = nil
        if loadBox then
            loadBox:destroy()
            loadBox = nil
        end
        if kind == 'loginConfirmation' then
            LoginDialogs.showLoginConfirmation(body, extra.loginConfirmationCode ~= nil)
        elseif kind == 'email' then
            local info = ''
            if extra.emailCodeRequest then
                info = LoginDialogs.resendReply(body)
            elseif extra.emailCode then
                info = tostring(body.errorMessage or msg)
            end
            LoginDialogs.showCode('email', { additionalInfo = info, showResend = LoginDialogs.canResend(body) })
        elseif kind == 'device' then
            LoginDialogs.showCode('device', {
                additionalInfo = extra.deviceVerificationCode and tostring(body.errorMessage or msg) or ''
            })
        elseif hasAttemptedAuthenticator and extra.authenticatorToken then
            if authErrorBox then
                authErrorBox:destroy()
            end
            authErrorBox = displayErrorBox(tr('Authentication Failed'), tr('The token you entered is incorrect.'))
            connect(authErrorBox, {
                onOk = function()
                    authErrorBox = nil
                    LoginDialogs.showCode('authenticator')
                end
            })
        else
            LoginDialogs.showCode('authenticator')
        end
        return
    end
    G.lastLoginExtra = nil

    msg = tostring(msg or '')
    if result == -1 or msg == '' or msg:find('^HTTP %d') or msg:find('^Invalid response') then
        g_logger.warning('[EnterGame] login service failed: ' .. msg)
        msg = tr(LOGIN_FAILED_TEXT)
    end
    onError(nil, msg, result)
end

function EnterGame.doLogin()
    G.account = enterGame:recursiveGetChildById('accountNameTextEdit'):getText()
    G.password = enterGame:recursiveGetChildById('accountPasswordTextEdit'):getText()
    G.stayLogged = enterGame:recursiveGetChildById('stayLoggedBox'):isChecked()
    G.host = enterGame:recursiveGetChildById('serverHostTextEdit'):getText()
    G.port = tonumber(enterGame:recursiveGetChildById('serverPortTextEdit'):getText())
    local clientVersion = g_game.getFixedClientVersion()
    G.clientVersion = clientVersion
    local httpLogin = enterGame:recursiveGetChildById('httpLoginBox'):isChecked()

    if g_game.isOnline() then
        local errorBox = displayErrorBox(tr('Login Error'), tr('Cannot login while already in game.'))
        connect(errorBox, {
            onOk = EnterGame.show
        })
        return
    end

    g_settings.set('host', G.host)
    g_settings.set('port', G.port)

    if modules.client_assets and modules.client_assets.ensureClientVersion and
        (not modules.client_assets.isEnabled or modules.client_assets.isEnabled()) and
        not modules.client_assets.isClientVersionInstalled(clientVersion) then
        modules.client_assets.ensureClientVersion(clientVersion, function(success, message)
            if success then
                EnterGame.doLogin()
                return
            end

            local errorBox = displayErrorBox(tr('Login Error'), message or tr('Unable to download client assets.'))
            connect(errorBox, {
                onOk = EnterGame.show
            })
        end)
        return
    end

    EnterGame.hide()

    -- 15.40 has only the web login (no binary login on port 7171), whatever the port field holds
    EnterGame.tryHttpLogin(clientVersion, httpLogin)
end

-- the character list again with the data of the last login (after Create a new Character). The password field may
-- be empty by now (cleared when the box to remember it is off), so nothing is read from the login window
function EnterGame.reloadCharacterList()
    if g_game.isOnline() then
        return
    end
    if not G.account or G.account == '' or not G.password or G.password == '' or not G.host then
        EnterGame.doLogin()
        return
    end
    EnterGame.hide()
    EnterGame.tryHttpLogin(g_game.getFixedClientVersion(), enterGame:recursiveGetChildById('httpLoginBox'):isChecked())
end

function EnterGame.displayMotd()
    if not motdWindow then
        motdWindow = displayInfoBox(tr('Message of the day'), G.motdMessage)
        motdWindow.onOk = function()
            motdWindow = nil
        end
    end
end

function EnterGame.setDefaultServer(host, port, protocol)
    local hostTextEdit = enterGame:recursiveGetChildById('serverHostTextEdit')
    local portTextEdit = enterGame:recursiveGetChildById('serverPortTextEdit')
    local accountTextEdit = enterGame:recursiveGetChildById('accountNameTextEdit')
    local passwordTextEdit = enterGame:recursiveGetChildById('accountPasswordTextEdit')

    warnIgnoredProtocol(host, protocol)

    if hostTextEdit:getText() ~= host then
        hostTextEdit:setText(host)
        portTextEdit:setText(port)
        accountTextEdit:setText('')
        passwordTextEdit:setText('')
    end
end

-- one server in init.lua: the window of the official client, without the server fields. The height follows the content
function EnterGame.setUniqueServer(host, port, protocol, windowWidth)
    enterGame:recursiveGetChildById('serverHostTextEdit'):setText(host)
    enterGame:recursiveGetChildById('serverPortTextEdit'):setText(port)
    enterGame:recursiveGetChildById('stayLoggedBox'):setChecked(false)
    enterGame:recursiveGetChildById('serverOptions'):setVisible(false)

    warnIgnoredProtocol(host, protocol)

    if windowWidth then
        enterGame:setWidth(windowWidth)
    end
    local server = Servers_init[host]
    enterGame.disableToken = not (server and server.useAuthenticator)

    preloadAssets(g_game.getFixedClientVersion())
end

function EnterGame.setServerInfo(message)
    local label = enterGame:recursiveGetChildById('serverInfoLabel')
    label:setText(message)
    label:setVisible(message ~= nil and message ~= '')
end

-- The email and password fields have the same width and start after the longest label (with room for the red help)
local function alignFields(window)
    -- marginNarrow (2) of the two rows, and 1 px that the label of Qt has after the last letter
    local spacing = 3
    local email = window:recursiveGetChildById('emailLabel'):getWidth() + spacing + 12
    local password = window:recursiveGetChildById('passwordLabel'):getWidth()
    local left = math.max(email, password) + spacing
    window:recursiveGetChildById('accountNameTextEdit'):setMarginLeft(left)
    window:recursiveGetChildById('accountPasswordTextEdit'):setMarginLeft(left)
end

-- called by the window itself (entergame.otui)
function EnterGame.setupWindow(window)
    local email = window:recursiveGetChildById('accountNameTextEdit')
    local password = window:recursiveGetChildById('accountPasswordTextEdit')
    local capsLock = window:getChildById('capsLockTooltip')
    alignFields(window)
    email:setRevealTooltips(tr('Show e-mail address'), tr('Hide e-mail address'))
    password:setRevealTooltips(tr('Show Password'), tr('Hide Password'))
    -- official showEmailAsPlainText: the choice for the e-mail is kept; the password always starts hidden
    local reveal = email:getChildById('revealButton')
    reveal:setChecked(g_settings.getBoolean('showEmailAsPlainText'))
    connect(reveal, { onCheckChange = function(_, checked) g_settings.set('showEmailAsPlainText', checked) end })
    bindTabOrder({ email, password, window:recursiveGetChildById('serverHostTextEdit'),
        window:recursiveGetChildById('serverPortTextEdit') })

    -- official validEMailOrNothingEntered: the red help while the text has no @
    email.onTextChange = function(_, text)
        local clean = text:gsub('[ \t]', '') -- official allowSpaces: false
        if clean ~= text then
            local cursor = email:getCursorPos()
            email:setText(clean)
            email:setCursorPos(math.max(cursor - (#text - #clean), 0))
            return
        end
        window:recursiveGetChildById('emailHelp'):setVisible(#text > 0 and not text:find('@', 1, true))
    end

    local function updateCapsLock()
        -- official: Caps Lock on and the password field focused (deduced: only after a letter was typed)
        if password.capsLock and password:isActive() and (canReadCapsLock() or #password:getText() > 0) then
            capsLock:showUnder(password, tr('Capslock is active!'))
        else
            capsLock:hide()
        end
    end
    password.onTextChange = function(_, text, oldText)
        if canReadCapsLock() then
            return
        end
        local typed = isCapsLockTyped(text)
        if #text == 0 or #text > #(oldText or '') + 1 then
            password.capsLock = false -- cleared, pasted or filled by the client
        elseif typed ~= nil and #text > #(oldText or '') then
            password.capsLock = typed
        end
        updateCapsLock()
    end
    watchFocus(window, { email, password }, updateCapsLock)
    watchCapsLock(window, function(on)
        password.capsLock = on
        updateCapsLock()
    end)
end

function EnterGame.onRememberEmailChange(box)
    local checked = box:isChecked()
    box:getParent():getChildById('rememberEmailTip'):setVisible(checked)
    box:getParent():getParent():recursiveGetChildById('autoLoginBox'):setEnabled(checked)
end

function EnterGame.disableMotd()
    motdEnabled = false
end

-- TwoFactorTextEnterDialog.qml (authenticator), with Trusted Device (logindialogs.lua)
function EnterGame.showAuthenticatorInput()
    LoginDialogs.showCode('authenticator')
end

function EnterGame.doLoginWithToken()
    local servers = Servers_init or {}
    local serverData = servers[G.host]
    if not (serverData and serverData.useAuthenticator) then
        print('Authenticator token is disabled for this server.')
        return
    end
    
    EnterGame.showAuthenticatorInput()
end

function EnterGame.destroyToken()
    if LoginDialogs.isCodeVisible() then
        LoginDialogs.closeCode()
        EnterGame.clearSecondFactor()
    end
end

function ensableBtnCreateNewAccount()
    enterGame:recursiveGetChildById('btnCreateNewAccount'):enable()
end

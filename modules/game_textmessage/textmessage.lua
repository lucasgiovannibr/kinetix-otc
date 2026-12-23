-- Where each mode of the 0xB4 goes (client.exe 15.40, FUN_14026c630).
-- consoleOption: the option of the Console page that filters it;
-- without one, it is always in the console. channel: it goes to the chat channel of the packet.
MessageSettings = {
    none = {},
    consoleYellow = {
        color = TextColors.yellow,
        consoleTab = 'Local Chat'
    },
    consoleRed = {
        color = TextColors.red,
        consoleTab = 'Local Chat'
    },
    consoleOrange = {
        color = TextColors.orange,
        consoleTab = 'Local Chat'
    },
    consoleBlue = {
        color = TextColors.blue,
        consoleTab = 'Local Chat'
    },
    centerRed = {
        color = TextColors.red,
        consoleTab = 'Server Log',
        screenTarget = 'lowCenterLabel'
    },
    centerGreen = {
        color = TextColors.green,
        consoleTab = 'Server Log',
        screenTarget = 'highCenterLabel',
        consoleOption = 'showInfoMessagesInConsole'
    },
    centerWhite = {
        color = TextColors.white,
        consoleTab = 'Server Log',
        screenTarget = 'middleCenterLabel',
        consoleOption = 'showEventMessagesInConsole'
    },
    notice = {
        color = TextColors.white,
        consoleTab = 'Server Log',
        screenTarget = 'middleCenterLabel'
    },
    highNotice = {
        color = TextColors.white,
        consoleTab = 'Server Log',
        screenTarget = 'highCenterLabel'
    },
    serverLog = {
        color = TextColors.white,
        consoleTab = 'Server Log'
    },
    channelWhite = {
        color = TextColors.white,
        channel = true
    },
    channelGreen = {
        color = TextColors.green,
        channel = true
    },
    partyManagement = {
        color = TextColors.green,
        channel = true,
        screenTarget = 'middleCenterLabel'
    },
    bottomWhite = {
        color = TextColors.white,
        consoleTab = 'Server Log',
        screenTarget = 'statusLabel',
        consoleOption = 'showEventMessagesInConsole'
    },
    status = {
        color = TextColors.white,
        consoleTab = 'Server Log',
        screenTarget = 'statusLabel',
        consoleOption = 'showStatusMessagesInConsole'
    },
    statusOwn = {
        color = TextColors.white,
        consoleTab = 'Server Log',
        consoleOption = 'showStatusMessagesInConsole'
    },
    othersStatus = {
        color = TextColors.white,
        consoleTab = 'Server Log',
        consoleOption = 'showOthersStatusMessagesInConsole'
    },
    statusSmall = {
        color = TextColors.white,
        screenTarget = 'statusLabel'
    },
    private = {
        color = TextColors.lightblue,
        consoleTab = 'Local Chat',
        screenTarget = 'privateLabel'
    },
    privateRed = {
        color = TextColors.red,
        consoleTab = 'Local Chat',
        private = true
    },
    privatePlayerToPlayer = {
        color = TextColors.blue,
        consoleTab = 'Local Chat',
        private = true
    },
    privatePlayerToNpc = {
        color = TextColors.blue,
        consoleTab = 'Local Chat',
        private = true,
        npcChat = true
    },
    privateNpcToPlayer = {
        color = TextColors.lightblue,
        consoleTab = 'Local Chat',
        private = true,
        npcChat = true
    },
    channelYellow = {
        color = TextColors.yellow
    },
    channelRed = {
        color = TextColors.red
    },
    channelHighlight = {
        color = TextColors.channelHighlight
    },
    monsterSay = {
        color = TextColors.orange,
        hideInConsole = true
    },
    monsterYell = {
        color = TextColors.orange,
        hideInConsole = true
    },
    potion = {
        color = TextColors.orange,
        hideInConsole = true
    },
    loot = {
        color = TextColors.white,
        consoleTab = 'Loot',
        screenTarget = 'highCenterLabel',
        consoleOption = 'showInfoMessagesInConsole',
        colored = true
    },
    -- Colourise Loot Value at None: the whole line is green (FUN_14026df90)
    lootPlain = {
        color = TextColors.green
    },
    -- Drop Tracker: no option filters it (FUN_1402d71e0)
    valuableLoot = {
        color = TextColors.channelHighlight,
        consoleTab = 'Loot',
        screenTarget = 'statusLabel',
        colored = true
    }
}

MessageTypes = {
    [MessageModes.Say] = MessageSettings.consoleYellow,
    [MessageModes.Whisper] = MessageSettings.consoleYellow,
    [MessageModes.Yell] = MessageSettings.consoleYellow,
    [MessageModes.MonsterSay] = MessageSettings.monsterSay,
    [MessageModes.MonsterYell] = MessageSettings.monsterYell,
    [MessageModes.BarkLow] = MessageSettings.consoleOrange,
    [MessageModes.BarkLoud] = MessageSettings.consoleOrange,
    [MessageModes.BarkLogged] = MessageSettings.consoleOrange,
    -- white in the status line, never in the console
    [MessageModes.ScreenOnly] = MessageSettings.statusSmall,
    [MessageModes.Failure] = MessageSettings.statusSmall,
    [MessageModes.Login] = MessageSettings.bottomWhite,
    [MessageModes.Game] = MessageSettings.centerWhite,
    [MessageModes.Status] = MessageSettings.status,
    [MessageModes.Warning] = MessageSettings.centerRed,
    [MessageModes.Look] = MessageSettings.centerGreen,
    [MessageModes.Loot] = MessageSettings.loot,
    [MessageModes.Red] = MessageSettings.consoleRed,
    [MessageModes.Blue] = MessageSettings.consoleBlue,
    [MessageModes.PrivateFrom] = MessageSettings.private,
    [MessageModes.PrivateTo] = MessageSettings.privatePlayerToPlayer,
    [MessageModes.GamemasterPrivateFrom] = MessageSettings.privateRed,
    [MessageModes.NpcTo] = MessageSettings.privatePlayerToNpc,
    [MessageModes.NpcFrom] = MessageSettings.privateNpcToPlayer,
    [MessageModes.NpcFromStartBlock] = MessageSettings.privateNpcToPlayer,
    [MessageModes.Channel] = MessageSettings.channelYellow,
    [MessageModes.ChannelManagement] = MessageSettings.channelGreen,
    [MessageModes.GamemasterChannel] = MessageSettings.channelRed,
    [MessageModes.ChannelHighlight] = MessageSettings.channelHighlight,
    [MessageModes.Spell] = MessageSettings.consoleYellow,

    [MessageModes.GamemasterBroadcast] = MessageSettings.consoleRed,

    [MessageModes.DamageDealed] = MessageSettings.statusOwn,
    [MessageModes.DamageReceived] = MessageSettings.statusOwn,
    [MessageModes.Heal] = MessageSettings.statusOwn,
    [MessageModes.Exp] = MessageSettings.statusOwn,
    [MessageModes.Mana] = MessageSettings.statusOwn,

    [MessageModes.DamageOthers] = MessageSettings.othersStatus,
    [MessageModes.HealOthers] = MessageSettings.othersStatus,
    [MessageModes.ExpOthers] = MessageSettings.othersStatus,
    [MessageModes.Potion] = MessageSettings.potion,

    [MessageModes.TradeNpc] = MessageSettings.centerGreen,
    [MessageModes.Guild] = MessageSettings.channelWhite,
    [MessageModes.Party] = MessageSettings.channelWhite,
    [MessageModes.PartyManagement] = MessageSettings.partyManagement,
    -- the 0xB4 reader of the official client does nothing with it; the hints come in the 0xDC
    [MessageModes.TutorialHint] = MessageSettings.none,
    [MessageModes.BeyondLast] = MessageSettings.highNotice,
    [MessageModes.Report] = MessageSettings.notice,
    [MessageModes.GameHighlight] = MessageSettings.centerRed,
    [MessageModes.HotkeyUse] = MessageSettings.centerGreen,
    [MessageModes.Attention] = MessageSettings.serverLog,
    [MessageModes.BoostedCreature] = MessageSettings.notice,
    [MessageModes.OfflineTrainning] = MessageSettings.notice,
    [MessageModes.Transaction] = MessageSettings.notice,
    [MessageModes.ValuableLoot] = MessageSettings.valuableLoot,

    [254] = MessageSettings.private
}

-- Game Window options of the messages that have one; the others obey Show Messages only (FUN_14026c630, FUN_14026bcd0)
local ScreenOptions = {
    [MessageModes.PrivateFrom] = 'showPrivateMessagesOnScreen',
    [MessageModes.Potion] = 'showPotionMessagesOnScreen',
    [MessageModes.HotkeyUse] = 'showHotkeyUsageOnScreen',
    [MessageModes.Loot] = 'showLootMessagesOnScreen',
    [MessageModes.BoostedCreature] = 'showBoostedCreatureOnScreen',
    [MessageModes.OfflineTrainning] = 'showOfflineTrainingOnScreen',
    [MessageModes.Transaction] = 'showStoreMessagesOnScreen'
}

messagesPanel = nil

-- a sheet of sprites that does not load: told once a session, as the restart it asks for solves all of them.
-- The official text goes on to say that the next start repairs the files, which this client does not promise
local imageFileErrorTold = false
local function onImageFileError()
    if imageFileErrorTold or not g_game.isOnline() then
        return
    end
    imageFileErrorTold = true
    displayLocalMessage(tr('Could not load an image file. Please log out at a safe spot and restart Tibia.'), true)
end

local function onGameEnd()
    imageFileErrorTold = false
    clearMessages()
end

function init()
    for messageMode, _ in pairs(MessageTypes) do
        registerMessageMode(messageMode, displayMessage)
    end

    connect(g_game, { onGameEnd = onGameEnd, onImageFileError = onImageFileError })
    g_map.onClearScreenText = clearOldestScreenText
    messagesPanel = g_ui.loadUI('textmessage', modules.game_interface.getRootPanel())
    messagesPanel.onGeometryChange = placePrivateLabel
    placePrivateLabel()
end

function terminate()
    for messageMode, _ in pairs(MessageTypes) do
        unregisterMessageMode(messageMode, displayMessage)
    end

    disconnect(g_game, { onGameEnd = onGameEnd, onImageFileError = onImageFileError })
    g_map.onClearScreenText = nil
    clearMessages()
    messagesPanel:destroy()
    messagesPanel = nil
end

-- How long a text stays on the screen (client.exe 15.40): (characters + 60) * 50 ms; the status line always 5 s
local STATUS_TIME = 5000

function calculateVisibleTime(text)
    return (#text + 60) * 50
end

-- The centre of the window holds one text at a time, whichever of the three labels it uses
local CENTER_LABELS = { 'highCenterLabel', 'middleCenterLabel', 'lowCenterLabel' }

-- Private messages and the announcements of a gamemaster wait for their turn, each kind in its own line; with more
-- than this many waiting, the first ones are dropped
local MAX_WAITING = 9
local waiting = { privateLabel = {}, broadcastLabel = {} }

-- The tab of a guild, party or channel management message. ASSUMED(15.40): what the official client does with the
-- channel closed was not seen; here the line goes to the Server Log, so that nothing is lost.
local function getMessageTab(mode, channelId)
    -- Canary leaves the channel of the party messages at 0, which is the guild chat
    local isParty = mode == MessageModes.Party or mode == MessageModes.PartyManagement
    if channelId and not (isParty and channelId == 0) then
        local tab = modules.game_console.getChannelTab(channelId)
        if tab then
            return tab:getText()
        end
    end
    return tr('Server Log')
end

-- Whether a message may be written in the game window. name: who spoke, for the spells
function isShownOnScreen(mode, name)
    local getOption = modules.client_options.getOption
    if not getOption('displayText') then
        return false
    end
    local option = ScreenOptions[mode]
    if mode == MessageModes.Spell then
        option = name == g_game.getCharacterName() and 'showOwnSpellsOnScreen' or 'showOthersSpellsOnScreen'
    end
    return not option or getOption(option)
end

local function getLabel(id)
    return messagesPanel:recursiveGetChildById(id)
end

local function hideLabel(label)
    removeEvent(label.hideEvent)
    label.hideEvent = nil
    label.shownAt = nil
    label:setVisible(false)
end

local function showLabel(label, time, onHide)
    label:setVisible(true)
    removeEvent(label.hideEvent)
    label.shownAt = g_clock.millis()
    label.hideEvent = scheduleEvent(function()
        hideLabel(label)
        if onHide then
            onHide()
        end
    end, time)
end

local function showOnScreen(target, text, color, colored)
    if table.contains(CENTER_LABELS, target) then
        for _, id in ipairs(CENTER_LABELS) do
            hideLabel(getLabel(id))
        end
    end
    local label = getLabel(target)
    -- the colour goes first: setColoredText paints the parts without one with it
    label:setColor(color)
    if colored then
        label:setColoredText(text)
    else
        label:setText(text)
    end
    showLabel(label, target == 'statusLabel' and STATUS_TIME or calculateVisibleTime(label:getText()))
end

local function showNextWaiting(id)
    local message = table.remove(waiting[id], 1)
    if not message then
        return
    end
    local label = getLabel(id)
    label:setText(message.text)
    label:setColor(message.color)
    showLabel(label, message.time, function() showNextWaiting(id) end)
end

-- "Name:" and the text below. client.exe 15.40: shown at once, it stays twice as long as after a wait
local function waitForTurn(id, name, message, color, time)
    if not g_game.isOnline() then
        return
    end
    local busy = getLabel(id).shownAt ~= nil
    if #waiting[id] >= MAX_WAITING then
        table.remove(waiting[id], 1)
    end
    table.insert(waiting[id], { text = name .. ':\n' .. message, color = color, time = busy and time or time * 2 })
    if not busy then
        showNextWaiting(id)
    end
end

-- A message the client itself writes in the Server Log: white, and no option of the Console page filters it
-- (TGameActionAddTextMessage). onScreen: also in the status line
function displayLocalMessage(text, onScreen)
    if not g_game.isOnline() then
        return
    end
    modules.game_console.addText(text, MessageSettings.serverLog, tr('Server Log'))
    if onScreen and isShownOnScreen(MessageModes.Status) then
        showOnScreen('statusLabel', text, TextColors.white)
    end
end

function displayMessage(mode, text, channelId)
    if not g_game.isOnline() then
        return
    end
    -- report confirmations are worded as in the official client
    if modules.game_bugreport and modules.game_bugreport.officialConfirmation then
        text = modules.game_bugreport.officialConfirmation(text)
    end
    -- only what is shown: whoever reads the messages (bot, analysers) gets the text of the server
    text = trServerMessage(text)

    local msgtype = MessageTypes[mode]
    if not msgtype then
        return
    end

    if msgtype == MessageSettings.none then
        return
    end

    local isLoot = msgtype == MessageSettings.loot or msgtype == MessageSettings.valuableLoot
    local console = modules.game_console
    local lineType = msgtype
    if isLoot then
        if msgtype == MessageSettings.loot and not ItemsDatabase.isLootColoured() then
            lineType = MessageSettings.lootPlain
        end
        text = ItemsDatabase.setColorLootMessage(text)
        -- an open Loot channel gets every loot message, even without Show Info Messages (FUN_14026df90)
        local lootTab = tr(msgtype.consoleTab)
        local isOpen = console.getTab(lootTab) ~= nil
        if isOpen or not msgtype.consoleOption or modules.client_options.getOption(msgtype.consoleOption) then
            console.addText(text, lineType, isOpen and lootTab or tr('Server Log'))
        end
    elseif msgtype.channel then
        console.addText(text, msgtype, getMessageTab(mode, channelId))
    elseif msgtype.consoleTab and
        (not msgtype.consoleOption or modules.client_options.getOption(msgtype.consoleOption)) then
        console.addText(text, msgtype, tr(msgtype.consoleTab))
    end

    if msgtype.screenTarget and isShownOnScreen(mode) then
        showOnScreen(msgtype.screenTarget, text, lineType.color, lineType.colored)
    end
end

-- client.exe 15.40: one at a time. A message that finds none on the screen stays (characters + 60) * 50 ms, one that
-- has to wait stays half of it
function displayPrivateMessage(name, message)
    if isShownOnScreen(MessageModes.PrivateFrom) then
        waitForTurn('privateLabel', name, message, MessageSettings.private.color, calculateVisibleTime(message) / 2)
    end
end

-- what a gamemaster tells everybody, or only this character: in red, from the middle of the window down
function displayGamemasterMessage(name, message)
    if isShownOnScreen(MessageModes.GamemasterBroadcast) then
        waitForTurn('broadcastLabel', name, message, TextColors.red, calculateVisibleTime(message))
    end
end

-- client.exe 15.40: a private message ends at a quarter of the height of the window
function placePrivateLabel()
    getLabel('privateLabel'):setMarginBottom(-math.floor(messagesPanel:getHeight() / 4))
end

-- the oldest text a key press may remove: the one in the centre or the private message, never the status line
local function getOldestLabel()
    local oldest
    for _, id in ipairs({ 'highCenterLabel', 'middleCenterLabel', 'lowCenterLabel', 'privateLabel', 'broadcastLabel' }) do
        local label = getLabel(id)
        if label.shownAt and (not oldest or label.shownAt < oldest.shownAt) then
            oldest = label
        end
    end
    return oldest
end

-- "Clear oldest message from Game Window": removes at once the oldest text of the window, be it said on the map or
-- written on the screen (client.exe 15.40, FUN_140270650)
function clearOldestMessage()
    local label = getOldestLabel()
    g_map.clearOldestText(label and label.shownAt or -1)
end

function clearOldestScreenText()
    local label = getOldestLabel()
    if not label then
        return
    end
    hideLabel(label)
    if waiting[label:getId()] then
        showNextWaiting(label:getId())
    end
end

function displayStatusMessage(text)
    displayMessage(MessageModes.Status, text)
end

function displayFailureMessage(text)
    displayMessage(MessageModes.Failure, text)
end

function displayGameMessage(text)
    displayMessage(MessageModes.Game, text)
end

function displayBroadcastMessage(text)
    displayMessage(MessageModes.Warning, text)
end

function clearMessages()
    waiting = { privateLabel = {}, broadcastLabel = {} }
    for _, child in pairs(messagesPanel:recursiveGetChildren()) do
        if child:getId():match('Label') then
            hideLabel(child)
        end
    end
end

-- destination: where the walk would end (an older executable does not hand it over)
function LocalPlayer:onAutoWalkFail(status, destination)
    local reason = destination and getAutoWalkRefusal(self:getPosition(), destination)
    modules.game_textmessage.displayFailureMessage(reason or tr('There is no way.'))
end

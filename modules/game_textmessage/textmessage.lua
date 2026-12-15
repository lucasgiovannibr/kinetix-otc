-- Where each mode of the 0xB4 goes (client.exe 15.40, FUN_14026c630; table in
-- docs/funcionalidades/opcoes-interface/analise.md). consoleOption: the option of the Console page that filters it;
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
    screenWhite = {
        color = TextColors.white,
        screenTarget = 'middleCenterLabel'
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
    valuableLoot = {
        color = TextColors.white,
        consoleTab = 'Loot',
        screenTarget = 'statusLabel',
        consoleOption = 'showInfoMessagesInConsole',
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
    -- client.exe 15.40: white on the screen, never in the console. ASSUMED(15.40): in the middle, as the Game messages
    [MessageModes.ScreenOnly] = MessageSettings.screenWhite,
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
    [MessageModes.TutorialHint] = MessageSettings.statusSmall,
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
    [MessageModes.ValuableLoot] = 'showLootMessagesOnScreen',
    [MessageModes.BoostedCreature] = 'showBoostedCreatureOnScreen',
    [MessageModes.OfflineTrainning] = 'showOfflineTrainingOnScreen',
    [MessageModes.Transaction] = 'showStoreMessagesOnScreen'
}

messagesPanel = nil

function init()
    for messageMode, _ in pairs(MessageTypes) do
        registerMessageMode(messageMode, displayMessage)
    end

    connect(g_game, 'onGameEnd', clearMessages)
    messagesPanel = g_ui.loadUI('textmessage', modules.game_interface.getRootPanel())
end

function terminate()
    for messageMode, _ in pairs(MessageTypes) do
        unregisterMessageMode(messageMode, displayMessage)
    end

    disconnect(g_game, 'onGameEnd', clearMessages)
    clearMessages()
    messagesPanel:destroy()
    messagesPanel = nil
end

function calculateVisibleTime(text)
    return math.max(#text * 50, 4000)
end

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

function displayMessage(mode, text, channelId)
    if not g_game.isOnline() then
        return
    end
    -- report confirmations are worded as in the official client
    if modules.game_bugreport and modules.game_bugreport.officialConfirmation then
        text = modules.game_bugreport.officialConfirmation(text)
    end

    local msgtype = MessageTypes[mode]
    if not msgtype then
        return
    end

    if msgtype == MessageSettings.none then
        return
    end

    local isLoot = msgtype == MessageSettings.loot or msgtype == MessageSettings.valuableLoot
    local console = modules.game_console
    if isLoot then
        -- an open Loot channel gets every loot message, even without Show Info Messages (FUN_14026df90)
        local lootTab = tr(msgtype.consoleTab)
        local isOpen = console.getTab(lootTab) ~= nil
        if isOpen or modules.client_options.getOption(msgtype.consoleOption) then
            console.addText(ItemsDatabase.setColorLootMessage(text), msgtype, isOpen and lootTab or tr('Server Log'))
        end
    elseif msgtype.channel then
        console.addText(text, msgtype, getMessageTab(mode, channelId))
    elseif msgtype.consoleTab and
        (not msgtype.consoleOption or modules.client_options.getOption(msgtype.consoleOption)) then
        console.addText(text, msgtype, tr(msgtype.consoleTab))
    end

    if msgtype.screenTarget and isShownOnScreen(mode) then
        local label = messagesPanel:recursiveGetChildById(msgtype.screenTarget)
        if isLoot then
            label:setColoredText(ItemsDatabase.setColorLootMessage(text))
        else
            label:setText(text)
            label:setColor(msgtype.color)
        end

        label:setVisible(true)
        removeEvent(label.hideEvent)
        label.hideEvent = scheduleEvent(function()
            label:setVisible(false)
        end, calculateVisibleTime(text))
    end
end

function displayPrivateMessage(text)
    if not g_game.isOnline() or not isShownOnScreen(MessageModes.PrivateFrom) then
        return
    end
    
    local msgtype = MessageSettings.private
    if not msgtype or not msgtype.screenTarget then
        return
    end
    
    local label = messagesPanel:recursiveGetChildById(msgtype.screenTarget)
    if not label then
        return
    end
    
    label:setText(text)
    label:setColor(msgtype.color)
    label:setVisible(true)
    removeEvent(label.hideEvent)
    label.hideEvent = scheduleEvent(function()
        label:setVisible(false)
    end, calculateVisibleTime(text))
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
    for _i, child in pairs(messagesPanel:recursiveGetChildren()) do
        if child:getId():match('Label') then
            child:hide()
            removeEvent(child.hideEvent)
        end
    end
end

function LocalPlayer:onAutoWalkFail(player)
    modules.game_textmessage.displayFailureMessage(tr('There is no way.'))
end

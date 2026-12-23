consoleController = Controller:new()
SpeakTypesSettings = {
    none = {},
    say = {
        speakType = MessageModes.Say,
        color = TextColors.yellow
    },
    whisper = {
        speakType = MessageModes.Whisper,
        color = TextColors.yellow
    },
    yell = {
        speakType = MessageModes.Yell,
        color = TextColors.yellow
    },
    broadcast = {
        speakType = MessageModes.GamemasterBroadcast,
        color = TextColors.red
    },
    private = {
        speakType = MessageModes.PrivateTo,
        color = TextColors.lightblue,
        private = true
    },
    privateRed = {
        speakType = MessageModes.GamemasterTo,
        color = TextColors.red,
        private = true
    },
    privatePlayerToPlayer = {
        speakType = MessageModes.PrivateTo,
        color = TextColors.blue,
        private = true
    },
    privatePlayerToNpc = {
        speakType = MessageModes.NpcTo,
        color = TextColors.blue,
        private = true,
        npcChat = true
    },
    privateNpcToPlayer = {
        speakType = MessageModes.NpcFrom,
        color = TextColors.lightblue,
        private = true,
        npcChat = true
    },
    channelYellow = {
        speakType = MessageModes.Channel,
        color = TextColors.yellow
    },
    channelGreen = {
        speakType = MessageModes.ChannelManagement,
        color = TextColors.green
    },
    channelRed = {
        speakType = MessageModes.GamemasterChannel,
        color = TextColors.red
    },
    channelHighlight = {
        speakType = MessageModes.ChannelHighlight,
        color = TextColors.channelHighlight
    },
    -- players joining and leaving a channel (0xF3)
    channelEvent = {
        color = TextColors.white
    },
    -- magic words: in the chat like what is said, and "Name casts:" on the map (client.exe 15.40, FUN_14026bcd0)
    spell = {
        speakType = MessageModes.Spell,
        color = TextColors.yellow
    },
    -- mode 53: on the map as the other barks and also in the chat. ASSUMED(15.40): in orange, the colour of the barks
    barkLogged = {
        speakType = MessageModes.BarkLogged,
        color = TextColors.orange
    },
    monsterSay = {
        speakType = MessageModes.MonsterSay,
        color = TextColors.orange,
        hideInConsole = true
    },
    monsterYell = {
        speakType = MessageModes.MonsterYell,
        color = TextColors.orange,
        hideInConsole = true
    }
}

SpeakTypes = {
    [MessageModes.Say] = SpeakTypesSettings.say,
    [MessageModes.Whisper] = SpeakTypesSettings.whisper,
    [MessageModes.Yell] = SpeakTypesSettings.yell,
    [MessageModes.GamemasterBroadcast] = SpeakTypesSettings.broadcast,
    [MessageModes.PrivateTo] = SpeakTypesSettings.private,
    [MessageModes.PrivateFrom] = SpeakTypesSettings.private,
    [MessageModes.GamemasterPrivateFrom] = SpeakTypesSettings.privateRed,
    [MessageModes.NpcTo] = SpeakTypesSettings.privatePlayerToNpc,
    [MessageModes.NpcFrom] = SpeakTypesSettings.privateNpcToPlayer,
    [MessageModes.Channel] = SpeakTypesSettings.channelYellow,
    [MessageModes.ChannelManagement] = SpeakTypesSettings.channelGreen,
    [MessageModes.GamemasterChannel] = SpeakTypesSettings.channelRed,
    [MessageModes.ChannelHighlight] = SpeakTypesSettings.channelHighlight,
    [MessageModes.MonsterSay] = SpeakTypesSettings.monsterSay,
    [MessageModes.MonsterYell] = SpeakTypesSettings.monsterYell,
    [MessageModes.NpcFromStartBlock] = SpeakTypesSettings.privateNpcToPlayer,
    [MessageModes.Spell] = SpeakTypesSettings.spell,
    [MessageModes.BarkLogged] = SpeakTypesSettings.barkLogged,

    -- only on the map
    [MessageModes.BarkLow] = SpeakTypesSettings.none,
    [MessageModes.BarkLoud] = SpeakTypesSettings.none,
    [MessageModes.Potion] = SpeakTypesSettings.none
}

SayModes = {
    [1] = {
        speakTypeDesc = 'whisper',
        image = '/images/ui/console_whisper_small'
    },
    [2] = {
        speakTypeDesc = 'say',
        image = '/images/ui/console_say_small'
    },
    [3] = {
        speakTypeDesc = 'yell',
        image = '/images/ui/console_yell_small'
    }
}

-- chat_user_entered_channel and chat_user_left_channel; client.exe 15.40 writes nothing for the other events (invited,
-- excluded: FUN_14026d380)
ChannelEventFormats = {
    [ChannelEvent.Join] = '%s has entered the channel.',
    [ChannelEvent.Leave] = '%s has left the channel.'
}

MAX_HISTORY = 1000 -- client.exe 15.40: CHAT/maxChatInputHistoryLength, default 1000 (shared with the NPC dialog)
MAX_LINES = 1000 -- client.exe 15.40: CHAT/maxChatBacklogLength, default 1000
HELP_CHANNEL = 9
local LOOT_CHANNEL_ID = 0xFFF0
local OWNER_CHANNEL_ID = 0xFFFF

-- colours of the design system (data/styles/0-tokens.otui) through the styles of console.otui and chatdialogs.otui
local function styleValue(styleName, key)
    local style = g_ui.getStyle(styleName)
    return style and style[key or 'color']
end
-- caption of a chat tab (TibiaTabCaption.qml): Idle, Current, Flash (new entry) and NewMessage
function tabCaptionColor(mode)
    return styleValue('ConsoleTabCaption' .. mode)
end

consolePanel = nil
consoleContentPanel = nil
local extendedViewButtonToggleChat = nil
local extendedViewButtonShowAlphaChat = nil
local gameBottomPanel = nil
-- Tibia-like: when returnDisablesChat is enabled, pressing Enter in walk (WASD) mode opens a
-- temporary chat (marked with '*') that returns to WASD after a single message is sent.
local walkAfterSend = false
consoleTabBar = nil
consoleTextEdit = nil
consoleToggleChat = nil
channels = nil
channelsWindow = nil
communicationWindow = nil
ownPrivateName = nil
messageHistory = {}
currentMessageIndex = 0
ignoreNpcMessages = false
-- NPC conversation kept while the NPCs tab is closed (since 15.13 the tab does not open by itself
-- and only serves as history); each entry is a ready line: { text, speaktype, creatureName, statement }
npcHistory = {}
local npcTalkingTo = nil
local NPC_HISTORY_MAX = 1000 -- client.exe 15.40: CHAT/maxChatBacklogLength, default 1000 (FUN_14022e060)
defaultTab = nil
serverTab = nil
ignoredChannels = {}
filters = {}
local readOnlyButton = nil
local readOnlyPanel = nil
local activeactiveReadOnlyTabName = ""
local readOnlySplitter = nil
local readOnlyModeEnabled = false
local inviteNameWindow = nil
local excludeNameWindow = nil

-- Option: show underline/dots for highlighted text in console
local showHighlightedUnderline = false

local communicationSettings = {
    useIgnoreList = true,
    useWhiteList = true,
    privateMessages = false,
    yelling = false,
    allowVIPs = false,
    ignoredPlayers = {},
    whitelistedPlayers = {},
    -- names (lower case) kept only until the next login
    temporaryIgnored = {},
    temporaryWhitelisted = {}
}

function consoleController:onInit()
    g_ui.importStyle('chatdialogs')
    self:registerEvents(g_game, {
        onTalk = onTalk,
        onChannelList = onChannelList,
        onOpenChannel = onOpenChannel,
        onOpenPrivateChannel = onOpenPrivateChannel,
        onOpenOwnPrivateChannel = onOpenOwnPrivateChannel,
        onCloseChannel = onCloseChannel,
        onReceiveExivaOptions = onReceiveExivaOptions,
        onExivaSuppressed = onExivaSuppressed,
        onChannelEvent = onChannelEvent
    })
    gameBottomPanel = modules.game_interface.getBottomPanel()
    consolePanel = g_ui.loadUI('console', gameBottomPanel)
    consoleTextEdit = consolePanel:getChildById('consoleTextEdit')
    consoleContentPanel = consolePanel:getChildById('consoleContentPanel')
    consoleTabBar = consolePanel:getChildById('consoleTabBar')
    consoleTabBar:setContentWidget(consoleContentPanel)
    channels = {}
    defaultTab = addTab(tr('Local Chat'), true)
    serverTab = addTab(tr('Server Log'), false)

    readOnlyPanel = consolePanel:getChildById('readOnlyPanel')
    readOnlyPanel:hide()
    consoleContentPanel:removeAnchor(AnchorRight)
    consoleContentPanel:addAnchor(AnchorRight, "parent", AnchorRight)

    consolePanel.onDragEnter = onDragEnter
    consolePanel.onDragLeave = onDragLeave
    consolePanel.onDragMove = onDragMove
    consoleTabBar.onDragEnter = onDragEnter
    consoleTabBar.onDragLeave = onDragLeave
    consoleTabBar.onDragMove = onDragMove
    g_keyboard.bindKeyPress('Shift+Up', function()
        navigateMessageHistory(1)
    end, consolePanel)
    g_keyboard.bindKeyPress('Shift+Down', function()
        navigateMessageHistory(-1)
    end, consolePanel)
  
    g_keyboard.bindKeyDown('Enter', switchChatOnCall, consolePanel)
    g_keyboard.bindKeyDown('Escape', disableChatOnCall, consolePanel)

    -- apply buttom functions after loaded
    consoleTabBar:setNavigation(consolePanel:getChildById('prevChannelButton'),
        consolePanel:getChildById('nextChannelButton'))
    consoleTabBar.onTabChange = onTabChange
    consoleTabBar.onTabsScrolled = updateNavigationHighlight

    -- tibia like hotkeys
    local gameRootPanel = modules.game_interface.getRootPanel()
    Keybind.new("Chat Channel", "Next Channel", "Tab", "")
    Keybind.bind("Chat Channel", "Next Channel", {
        {
          type = KEY_PRESS,
          callback = function() consoleTabBar:selectNextTab() end,
        }
      }, consolePanel)

    Keybind.new("Chat Channel", "Previous Channel", "Shift+Tab", "")
    Keybind.bind("Chat Channel", "Previous Channel", {
        {
          type = KEY_PRESS,
          callback = function() consoleTabBar:selectPrevTab() end,
        }
    }, consolePanel)
    Keybind.new("Chat", "Send current chat line", { [CHAT_MODE.ON] = "Enter", [CHAT_MODE.OFF] = "" }, "")
    Keybind.bind("Chat", "Send current chat line", {
        {
          type = KEY_DOWN,
          callback = sendCurrentMessage,
        }
      }, consolePanel)
    Keybind.new("Chat Channel", "Open Channel List", "Ctrl+O", "")
    Keybind.bind("Chat Channel", "Open Channel List", {
        {
          type = KEY_DOWN,
          callback = g_game.requestChannels,
        }
      }, gameRootPanel)
    -- client.exe 15.40: game action OpenNPCChannel ("Chat Channel: Open NPC Channel"); no preset of the
    -- official clientoptions.json binds a key to it, so it starts without one
    Keybind.new("Chat Channel", "Open NPC Channel", "", "")
    Keybind.bind("Chat Channel", "Open NPC Channel", {
        {
          type = KEY_DOWN,
          callback = openNpcTab,
        }
      }, gameRootPanel)
    -- client.exe 15.40: game action OpenLootChannel ("Chat Channel: Open Loot Channel"); no key in the
    -- official presets either
    Keybind.new("Chat Channel", "Open Loot Channel", "", "")
    Keybind.bind("Chat Channel", "Open Loot Channel", {
        {
          type = KEY_DOWN,
          callback = function() openLootTab() end,
        }
      }, gameRootPanel)
    Keybind.new("Chat Channel", "Close Current Channel", "Ctrl+E", "")

    Keybind.bind("Chat Channel", "Close Current Channel", {
      {
        type = KEY_DOWN,
        callback = removeCurrentTab,
      }
    }, gameRootPanel)

    -- client.exe 15.40: game action ToggleShowServermessagesInCurrentChannel
    Keybind.new("Chat", "Show/hide Show Server messages in current channel", "Ctrl+M", "")
    Keybind.bind("Chat", "Show/hide Show Server messages in current channel", {
        {
          type = KEY_DOWN,
          callback = function() toggleServerMessages() end,
        }
      }, gameRootPanel)

    -- client.exe 15.40: game actions ShowExivaOptions and ToggleExiaAllowAll, no key in the official presets
    Keybind.new("Dialogs", "Open Exiva Options", "", "")
    Keybind.bind("Dialogs", "Open Exiva Options", {
        {
          type = KEY_DOWN,
          callback = function() requestExivaOptions() end,
        }
      }, gameRootPanel)
    Keybind.new("Misc.", "Allow/disallow all characters to Exiva me", "", "")
    Keybind.bind("Misc.", "Allow/disallow all characters to Exiva me", {
        {
          type = KEY_DOWN,
          callback = function() toggleExivaAllowAll() end,
        }
      }, gameRootPanel)

    -- the other chat actions, with the keys of the official presets (client.exe 15.40)
    for _, entry in ipairs(CHAT_KEYBINDS) do
        Keybind.new(entry[1], entry[2], entry[3], "")
        Keybind.bind(entry[1], entry[2], { { type = KEY_DOWN, callback = entry[4] } }, gameRootPanel)
    end

    -- toggle WASD
    consoleToggleChat = consolePanel:getChildById('toggleChat')
    -- clicking the field with the chat off turns it on, ready to type
    connect(consoleTextEdit, {
        onMousePress = function(_, _, mouseButton)
            if mouseButton ~= MouseLeftButton then
                return
            end
            clearOtherSelections()
            if consoleToggleChat.isChecked then
                toggleChat()
            end
        end
    })
    readOnlyButton = consolePanel:getChildById("readOnlyButton")
    readOnlyPanel = consolePanel:getChildById("readOnlyPanel")
    -- client.exe 15.40: either button opens the menu
    function readOnlyButton.onMousePress(_, mousePos, mouseButton)
        if mouseButton == MouseRightButton or mouseButton == MouseLeftButton then
            onReadOnlyMouseClick(mousePos)
            return true
        end
    end
    readOnlySplitter = consolePanel:getChildById('readOnlySplitter')
    readOnlySplitter.canUpdateMargin = function(self, margin)
        if self:isPressed() then
            self.dragged = true
        end
        return limitReadOnlySplitter(margin)
    end
    consoleTabBar:setDropTarget(readOnlyButton, function(target, draggedWidget)
        activateReadOnlyMode(draggedWidget:getText())
    end)
    load()
end

-- Chat On, Chat Off or Chat On* (temporary: back to Chat Off after one message)
function setChatMode(enabled, temporary)
    if not g_game.isOnline() then
        return
    end
    if isChatEnabled() ~= enabled then
        walkAfterSend = enabled and temporary or false
        toggleChat()
    elseif enabled and walkAfterSend ~= (temporary or false) then
        walkAfterSend = temporary or false
        consoleToggleChat:setText(walkAfterSend and (tr('Chat On') .. '*') or tr('Chat On'))
    end
end

-- "Chat Text: Copy to clipboard": what is selected in the line being typed, in the channel or in the read-only panel
function copyChatSelection()
    if consoleTextEdit:hasSelection() then
        copyToClipboard(consoleTextEdit:getSelection())
        return true
    end
    local tab = getCurrentTab()
    local selection = tab and tab.tabPanel:getChildById('consoleBuffer').selectionText or
        readOnlyPanel:getChildById('panel').selectionText
    if not selection then
        return false
    end
    copyToClipboard(selection)
    return true
end

-- "Chat Text: Select All"
-- ASSUMED(15.40): the line being typed when it has text, else the messages of the channel
function selectAllChatText()
    if #consoleTextEdit:getText() > 0 then
        consoleTextEdit:selectAll()
        return true
    end
    local tab = getCurrentTab()
    local buffer = tab and tab.tabPanel:getChildById('consoleBuffer')
    if not buffer then
        return false
    end
    clearOtherSelections(buffer)
    selectAll(buffer)
    return true
end

CHAT_KEYBINDS = {
    { "Chat Text", "Copy to clipboard", "Ctrl+C", function() copyChatSelection() end },
    { "Chat Text", "Select All", { [CHAT_MODE.ON] = "Ctrl+A", [CHAT_MODE.OFF] = "" },
        function() selectAllChatText() end },
    { "Chat Channel", "Open Help Channel", "Ctrl+T", function() openHelp() end },
    { "Chat Channel", "Open Server Channel", "", function() consoleTabBar:selectTab(serverTab) end },
    { "Chat Channel", "Show Default Channel", "Alt+D", function() consoleTabBar:selectTab(defaultTab) end },
    { "Chat Mode", "Set to Chat Off", "", function() setChatMode(false) end },
    { "Chat Mode", "Set to Chat On", "", function() setChatMode(true) end },
    { "Chat Mode", "Set to Chat On*", "", function() setChatMode(true, true) end },
    { "Dialogs", "Open Ignore List", "Ctrl+I", function() onClickIgnoreButton() end }
}

-- one selection in the whole chat: selecting in one place drops what was selected in the others.
-- consoleBuffer: where the selection begins, nil for the line being typed
function clearOtherSelections(consoleBuffer)
    local current = getCurrentTab()
    local buffers = { readOnlyPanel:getChildById('panel') }
    if current then
        buffers[2] = current.tabPanel:getChildById('consoleBuffer')
    end
    for _, buffer in ipairs(buffers) do
        if buffer ~= consoleBuffer and buffer.selection then
            clearSelection(buffer)
        end
    end
    if consoleBuffer and consoleTextEdit:hasSelection() then
        consoleTextEdit:clearSelection()
    end
end

function clearSelection(consoleBuffer)
    for _, label in pairs(consoleBuffer:getChildren()) do
        label:clearSelection()
    end
    consoleBuffer.selectionText = nil
    consoleBuffer.selection = nil
end

function selectAll(consoleBuffer)
    clearSelection(consoleBuffer)
    if consoleBuffer:getChildCount() > 0 then
        local text = {}
        for _, label in pairs(consoleBuffer:getChildren()) do
            label:selectAll()
            table.insert(text, label:getSelection())
        end
        consoleBuffer.selectionText = table.concat(text, '\n')
        consoleBuffer.selection = {
            first = consoleBuffer:getChildIndex(consoleBuffer:getFirstChild()),
            last = consoleBuffer:getChildIndex(consoleBuffer:getLastChild())
        }
    end
end

function toggleChat()
    if modules.game_interface.isInternalLocked() then
        return
    end
    
    consoleToggleChat.isChecked = not consoleToggleChat.isChecked
    if consoleToggleChat.isChecked then
        consoleToggleChat:setText(tr('Chat Off'))
    else
        consoleToggleChat:setText(walkAfterSend and (tr('Chat On') .. '*') or tr('Chat On'))
    end

    updateChatMode()
end

-- id of object first and then action
function updateChatMode()
    switchChat(not consoleToggleChat.isChecked)
end

-- with the chat off, Ctrl and the key of a direction turn the character (the walking keys are hotkeys of game_walk)
local boundTurnKeys = {}

local function unbindMovingKeys()
    for _, key in ipairs(boundTurnKeys) do
        modules.game_walk.unbindTurnKey(key)
    end
    boundTurnKeys = {}
    modules.game_walk.resetWalkKeys()
end

local function bindMovingKeys()
    unbindMovingKeys()
    for _, entry in ipairs({ { 'Go North', North }, { 'Go East', East }, { 'Go South', South }, { 'Go West', West } }) do
        local key = Keybind.getKeybindKeys('Movement', entry[1], CHAT_MODE.OFF).primary
        if key and key ~= '' then
            key = 'Control+' .. key
            modules.game_walk.bindTurnKey(key, entry[2])
            table.insert(boundTurnKeys, key)
        end
    end
end

-- the keys of a direction changed, or a field of another window that took the keyboard gave it back
function resumeMovingKeys()
    if isChatEnabled() then
        unbindMovingKeys()
    else
        bindMovingKeys()
    end
end

function suspendMovingKeys()
    unbindMovingKeys()
end

function switchChat(enabled)
    -- enabled should be true if we enabling the chat and false if disabling it
    -- consoleToggleChat:setChecked(not consoleToggleChat.isChecked)
    -- the field stays on screen with the chat off; it just takes no keys
    -- (they walk) until the chat is turned on again
    if not enabled then
        consoleTextEdit:setText('')
    end
    consoleTextEdit:setVisible(true)
    consoleTextEdit:setEditable(enabled)
    consoleTextEdit:setCursorVisible(enabled)
    consoleTextEdit:setFocusable(enabled)
    if enabled then
        consoleTextEdit:focus()
    elseif consoleTextEdit:isFocused() then
        -- a focused field would still swallow keys such as Home and End
        consolePanel:focusChild(nil, ActiveFocusReason)
    end

    if enabled then
        unbindMovingKeys()
        Keybind.setChatMode(CHAT_MODE.ON)
    else
        walkAfterSend = false -- leaving chat -> clear temporary state (covers manual button toggle too)
        bindMovingKeys()
        Keybind.setChatMode(CHAT_MODE.OFF)
    end

    -- the NPC dialog has its own entry line and Chat On/Off button that follow this mode
    local npcTrade = modules.game_npctrade
    if npcTrade and npcTrade.onChatModeChanged then
        npcTrade.onChatModeChanged(enabled)
    end
end

function switchChatOnCall()
    if not g_game.isOnline() or modules.game_hotkeys.areHotkeysDisabled() then
        return
    end

    if isChatEnabled() and consoleToggleChat.isChecked then
        toggleChat()
    else
        local message = consoleTextEdit:getText()
        if message == '' then
            if not isChatEnabled() then
                -- opening chat from walk mode: make it temporary ('*') when returnDisablesChat is on,
                -- so a single Enter later sends the message and returns to WASD (Tibia-like)
                if modules.client_options.getOption('returnDisablesChat') then
                    walkAfterSend = true
                end
                toggleChat()
            elseif walkAfterSend or modules.client_options.getOption('returnDisablesChat') then
                -- empty Enter: cancel temporary chat / disable chat -> back to WASD
                walkAfterSend = false
                toggleChat()
            end
        end
    end
end

function disableChatOnCall()
    if not g_game.isOnline() or modules.game_hotkeys.areHotkeysDisabled() then
        return
    end

    if isChatEnabled() and not consoleToggleChat.isChecked then
        toggleChat()
    end
end

function isChatEnabled()
    return not consoleToggleChat.isChecked
end

function consoleController:onTerminate()
    save()
    Keybind.delete("Chat Channel", "Close Current Channel")
    Keybind.delete("Chat Channel", "Next Channel")
    Keybind.delete("Chat Channel", "Previous Channel")
    Keybind.delete("Chat Channel", "Open Channel List")
    Keybind.delete("Chat Channel", "Open NPC Channel")
    Keybind.delete("Chat Channel", "Open Loot Channel")
    for _, entry in ipairs(CHAT_KEYBINDS) do
        Keybind.delete(entry[1], entry[2])
    end
    Keybind.delete("Dialogs", "Open Exiva Options")
    Keybind.delete("Misc.", "Allow/disallow all characters to Exiva me")
    Keybind.delete("Chat", "Show/hide Show Server messages in current channel")
    Keybind.delete("Chat", "Send current chat line")
    saveCommunicationSettings()
    clearReadOnlyTab()
    if readOnlyModeEnabled then
        toggleReadOnlyMode()
    end

    if channelsWindow then
        channelsWindow:destroy()
        channelsWindow = nil
    end

    destroyOwnChannelNameWindows()

    if communicationWindow then
        communicationWindow:destroy()
        communicationWindow = nil
    end

    if readOnlyButton then
        readOnlyButton:destroy()
        readOnlyButton = nil
    end

    if readOnlyPanel then
        readOnlyPanel:destroy()
        readOnlyPanel = nil
    end
    readOnlySplitter = nil

    if consolePanel then
        consolePanel:destroy()
        consolePanel = nil
    end

    defaultTab = nil
    serverTab = nil
    ignoredChannels = {}
    filters = {}
    channels = {}

    consoleTabBar = nil
    consoleContentPanel = nil
    consoleToggleChat = nil
    consoleTextEdit = nil
    ownPrivateName = nil
    gameBottomPanel = nil
    Console = nil
end

function save()
    local settings = {}
    settings.messageHistory = messageHistory
    settings.wasdMode = consoleToggleChat.isChecked
    settings.showHighlightedUnderline = showHighlightedUnderline
    g_settings.setNode('game_console', settings)
end

function load()
    local settings = g_settings.getNode('game_console')
    if settings then
        messageHistory = settings.messageHistory or {}
        consoleToggleChat.isChecked = settings.wasdMode or false
        showHighlightedUnderline = settings.showHighlightedUnderline or false
        if consoleToggleChat.isChecked then
            consoleToggleChat:setText(tr('Chat Off'))
        else
            consoleToggleChat:setText(tr('Chat On'))
        end
        -- Only update chat mode if game is online to avoid binding issues during initialization
        if g_game.isOnline() then
            updateChatMode()
        end
    end
    loadCommunicationSettings()

    if modules.client_options then
        setMaxLines(modules.client_options.getOption('consoleMaxLines'))
    end
end

function setShowHighlightedUnderline(value)
    showHighlightedUnderline = value
end

function setMaxLines(value)
    MAX_LINES = math.max(tonumber(value) or MAX_LINES, 1)

    if not consoleTabBar then
        return
    end

    for _, tab in ipairs(consoleTabBar:getTabs()) do
        local consoleBuffer = tab.tabPanel:getChildById('consoleBuffer')
        if consoleBuffer and consoleBuffer:getChildCount() > MAX_LINES then
            clearSelection(consoleBuffer)
            while consoleBuffer:getChildCount() > MAX_LINES do
                consoleBuffer:getFirstChild():destroy()
            end
        end
    end
end

function isEnabledWASD()
    return consoleToggleChat.isChecked --note: testing required
end

function onTabChange(tabBar, tab)
    local player = g_game.getLocalPlayer()
    local message = consoleTextEdit:getText()
    if tab == defaultTab or tab == serverTab then
        consolePanel:getChildById('closeChannelButton'):disable()
        consolePanel:getChildById('closeChannelButton'):hide()
        if player then
            player:setTyping(message ~= "")
        end
    else
        consolePanel:getChildById('closeChannelButton'):enable()
        consolePanel:getChildById('closeChannelButton'):show()
        if player then
            player:setTyping(false)
        end
    end

    updateServerMessagesButton(tab)

    -- client.exe 15.40 (ChatInput.qml, writeToLocalChat): only the tabs that write in the Local Chat have the button of
    -- the volume, which goes back to normal in the others; there the text being typed has another colour
    local isLocal = writesToLocalChat(tab)
    consolePanel:getChildById('sayModeButton'):setVisible(isLocal)
    if not isLocal then
        sayModeChange(2)
    end
    if not consoleTextEdit.defaultColor then
        consoleTextEdit.defaultColor = consoleTextEdit:getColor()
    end
    consoleTextEdit:setColor(isLocal and consoleTextEdit.defaultColor or SpeakTypesSettings.privatePlayerToNpc.color)

    if tab.isOnRedMessage then
        tab:setColor(tabCaptionColor('Current'))
        tab.isOnRedMessage = false
    end

    if tab.newMessageEvent ~= nil then
        tab:setColor(tabCaptionColor('Current'))
        removeEvent(tab.newMessageEvent)
        tab.newMessageEvent = nil
    end
    updateNavigationHighlight()
end

-- The Server Log and the Loot channel have nobody to talk to: what is typed there is said around the character.
-- By the name too: a new tab is selected before it gets its id
function writesToLocalChat(tab)
    return tab == defaultTab or tab == serverTab or tab.channelId == LOOT_CHANNEL_ID or tab:getText() == tr('Loot')
end

-- The arrows beside the tabs show that a tab out of sight has something new: flashing as it arrives, then red
function updateNavigationHighlight()
    if not consolePanel then
        return
    end
    for id, side in pairs({ prevChannelButton = { 'left', consoleTabBar.preTabs },
        nextChannelButton = { 'right', consoleTabBar.postTabs } }) do
        local suffix = ''
        for _, tab in ipairs(side[2]) do
            if tab.newMessageEvent then
                suffix = '-flash'
                break
            elseif tab.isOnRedMessage then
                suffix = '-update'
            end
        end
        consolePanel:getChildById(id):setSource('/images/ui/console-button' .. side[1] .. suffix)
    end
end

function clear()
    -- save last open channels
    local lastChannelsOpen = g_settings.getNode('lastChannelsOpen') or {}
    local char = g_game.getCharacterName()
    local savedChannels = {}
    local set = false
    for channelId, channelName in pairs(channels) do
        if type(channelId) == 'number' then
            savedChannels[channelName] = channelId
            set = true
        end
    end
    if set then
        lastChannelsOpen[char] = savedChannels
    else
        lastChannelsOpen[char] = nil
    end
    g_settings.setNode('lastChannelsOpen', lastChannelsOpen)
    if extendedViewButtonToggleChat and not gameBottomPanel:isVisible() then
        returnChat()
    end
    -- close channels
    for _, channelName in pairs(channels) do
        local tab = consoleTabBar:getTab(channelName)
        if tab and tab ~= defaultTab and tab ~= serverTab and not tab.npcChat then
            consoleTabBar:removeTab(tab)
        end
    end
    for _, tab in ipairs(consoleTabBar:getTabs()) do
        if tab.closedByServer then
            consoleTabBar:removeTab(tab)
        end
    end
    channels = {}
    ownPrivateName = nil

    if defaultTab then
        defaultTab.tabPanel:getChildById('consoleBuffer'):destroyChildren()
    end
    if serverTab then
        serverTab.tabPanel:getChildById('consoleBuffer'):destroyChildren()
    end

    local npcTab = consoleTabBar:getTab('NPCs')
    if npcTab then
        npcTab.tabPanel:getChildById('consoleBuffer'):destroyChildren()
    end
    npcHistory = {}
    npcTalkingTo = nil
    npcTalkingToByDialog = false

    consoleTextEdit:clearText()

    if channelsWindow then
        channelsWindow:destroy()
        channelsWindow = nil
    end

    destroyOwnChannelNameWindows()

    if readOnlyModeEnabled then
        toggleReadOnlyMode()
    end
end

function clearChannel(consoleTabBar)
    local currentTab = consoleTabBar:getCurrentTab()
    local currentTabName = currentTab:getText()
    currentTab.tabPanel:getChildById('consoleBuffer'):destroyChildren()
    
    if readOnlyModeEnabled and currentTabName == activeactiveReadOnlyTabName then
        readOnlyPanel:getChildById('panel'):destroyChildren()
    end
end

function setTextEditText(text)
    consoleTextEdit:setText(text)
    consoleTextEdit:setCursorPos(-1)
end

function destroyOwnChannelNameWindows()
    if inviteNameWindow then
        inviteNameWindow:destroy()
        inviteNameWindow = nil
    end

    if excludeNameWindow then
        excludeNameWindow:destroy()
        excludeNameWindow = nil
    end
end

function showOwnChannelPlayerWindow(windowType)
    local isInviteWindow = windowType == 'invite'
    local window = isInviteWindow and inviteNameWindow or excludeNameWindow
    local styleName = isInviteWindow and 'InviteNameWindow' or 'ExcludeNameWindow'

    if not window then
        window = g_ui.createWidget(styleName, rootWidget)
        if isInviteWindow then
            inviteNameWindow = window
        else
            excludeNameWindow = window
        end
    end

    local textEdit = window:recursiveGetChildById('characterName')
    local okButton = window:recursiveGetChildById('ok')
    local cancelButton = window:recursiveGetChildById('cancel')

    local closeWindow = function()
        if textEdit then
            textEdit:setText('', false)
        end
        window:hide()
    end

    if cancelButton then
        cancelButton.onClick = closeWindow
    end

    if okButton then
        okButton.onClick = function()
            local characterName = textEdit and textEdit:getText():trim() or ''
            if #characterName == 0 then
                return
            end

            if isInviteWindow then
                g_game.inviteToOwnChannel(characterName)
            else
                g_game.excludeFromOwnChannel(characterName)
            end

            closeWindow()
        end
    end

    window.onEnter = function()
        if okButton and okButton.onClick then
            okButton.onClick()
        end
    end

    window.onEscape = closeWindow

    window:show()
    window:raise()
    window:focus()
    if textEdit then
        textEdit:setText('', false)
        textEdit:focus()
    end
end

function getHelpChannelId()
    return 7 -- Canary: data/chatchannels/chatchannels.xml
end

function openHelp()
    g_game.joinChannel(getHelpChannelId())
end

function addTab(name, focus)
    local tab = getTab(name)
    if tab then -- is channel already open
        if not focus then
            focus = true
        end
    else
        tab = consoleTabBar:addTab(name, nil, processChannelTabMenu)
        -- what was said stays as it was written
        tab.tabPanel:getChildById('consoleBuffer').keepLanguage = true
    end
    if focus then
        consoleTabBar:selectTab(tab)
    end

    tab.onHoverChange = function()
        if consoleTabBar:getCurrentTab() ~= tab then
            if tab.isOnRedMessage then
                tab:setColor(tabCaptionColor('NewMessage'))
            end
            if tab.newMessageEvent ~= nil then
                tab:setColor(tabCaptionColor('Flash'))
            end
        end
    end

    return tab
end

function removeTab(tab)
    if type(tab) == 'string' then
        tab = consoleTabBar:getTab(tab)
    end

    if tab == defaultTab or tab == serverTab then
        return
    end

    if tab.channelId then
        if tab.ownerPrivateChannel or tab.channelId == OWNER_CHANNEL_ID then
            ownPrivateName = nil
        end

        -- notificate the server that we are leaving the channel
        for k, v in pairs(channels) do
            if (k == tab.channelId) then
                channels[k] = nil
            end
        end

        if tab.channelId ~= LOOT_CHANNEL_ID and tab.channelId ~= OWNER_CHANNEL_ID then
            g_game.leaveChannel(tab.channelId)
        end
    elseif tab:getText() == 'NPCs' then
        g_game.closeNpcChannel()
    end

    closeReadOnlyOf(tab)
    if getCurrentTab() == tab then
        consoleTabBar:selectTab(defaultTab)
    end
    consoleTabBar:removeTab(tab)
end

function removeCurrentTab()
    removeTab(consoleTabBar:getCurrentTab())
end

function getTab(name)
    return consoleTabBar:getTab(name)
end

function getChannelTab(channelId)
    local channel = channels[channelId]
    if channel then
        return getTab(channel)
    end
    return nil
end

function getCurrentTab()
    return consoleTabBar:getCurrentTab()
end

function addChannel(name, id)
    channels[id] = name
    local focus = not table.find(ignoredChannels, id)
    local tab = addTab(name, focus)
    tab.channelId = id
    tab.closedByServer = nil
    return tab
end

function addPrivateChannel(receiver)
    channels[receiver] = receiver
    return addTab(receiver, true)
end

-- A chat line is kept in parts, { name, level, message, time }, because Show Timestamps, Show Seconds in Timestamps and
-- Show Levels (Options > Console) also change what is already written (client.exe 15.40, FUN_14037a880).
function newLine(message, name, level)
    return { name = name, level = level, message = message, time = os.time() }
end

function composeLine(line)
    local options = modules.client_options
    local text = applyMessagePrefixies(line.name, line.level or 0, line.message)
    if options.getOption('showTimestampsInConsole') then
        text = os.date(options.getOption('showTimestampsSeconds') and '%H:%M:%S' or '%H:%M', line.time) .. ' ' .. text
    end
    return text
end

-- writes a line in its label, again when the options change
local function writeLine(label)
    local text, speaktype = composeLine(label.line), label.speaktype
    label.coloredData = nil
    if label.keywords then
        label.coloredData = getHighlightedText(text, speaktype.color, NPC_KEYWORD_COLOR)
    elseif speaktype.colored then
        label.coloredData = text
    end
    -- the colour goes first: setColoredText paints the parts without one with it
    label:setColor(speaktype.color)
    if label.coloredData then
        label:setColoredText(label.coloredData)
    else
        label:setText(text)
    end
end

-- a line in a tab or in the read-only panel; the words of an NPC are clickable
local function createLine(buffer, line, speaktype, creatureName)
    local label = g_ui.createWidget('ConsoleLabel', buffer)
    label:setId('consoleLabel' .. buffer:getChildCount())
    label.line = line
    label.speaktype = speaktype
    label.name = creatureName
    local ownName = g_game.getCharacterName()
    label.keywords = speaktype.npcChat and (ownName ~= creatureName or ownName == 'Account Manager') or nil
    writeLine(label)
    if label.keywords then
        label:setEventListener(EVENT_TEXT_CLICK)
        label:setEventListener(EVENT_TEXT_HOVER)
        connect(label, {
            onTextClick = onConsoleTextClicked,
            onTextHoverChange = onConsoleTextHovered
        })
    end
    return label
end

-- Show Timestamps, Show Seconds in Timestamps or Show Levels changed
function refreshLines()
    if not consoleTabBar then
        return
    end
    local buffers = { readOnlyPanel:getChildById('panel') }
    for _, tab in ipairs(consoleTabBar:getTabs()) do
        buffers[#buffers + 1] = tab.tabPanel:getChildById('consoleBuffer')
    end
    for _, buffer in ipairs(buffers) do
        clearSelection(buffer)
        for _, label in ipairs(buffer:getChildren()) do
            if label.line then
                writeLine(label)
            end
        end
    end
    local npcTrade = modules.game_npctrade
    if npcTrade and npcTrade.refreshNpcDialogLines then
        npcTrade.refreshNpcDialogLines()
    end
end

local function pushNpcHistory(entry)
    npcHistory[#npcHistory + 1] = entry
    if #npcHistory > NPC_HISTORY_MAX then
        table.remove(npcHistory, 1)
    end
    local npcTab = getTab('NPCs')
    if npcTab then
        -- quiet: the NPCs tab is only history now, it does not flash with new messages
        addTabText(entry.text, entry.speaktype, npcTab, entry.creatureName, true, entry.statement)
    end
end

-- NPC lines never open or select the NPCs tab (patch 15.13.6a3f05); they go to the history and
-- to the tab only if the player opened it.
function addNpcText(text, speaktype, creatureName, statement)
    -- Without the NPC dialog, "Talking to" goes before the first answer of each NPC. With it, the dialog
    -- writes the line when the 0x1C partner list changes (addNpcTalkingTo), like the official client.
    if not npcTalkingToByDialog and creatureName and creatureName ~= g_game.getCharacterName() and
        npcTalkingTo ~= creatureName then
        npcTalkingTo = creatureName
        pushNpcHistory({ text = newLine(tr('Talking to %s', creatureName)), speaktype = { color = TextColors.white } })
    end
    pushNpcHistory({ text = type(text) == 'table' and text or newLine(text), speaktype = speaktype, creatureName = creatureName, statement = statement })
end

-- "Talking to %1" from the NPC dialog: client.exe 15.40 writes it to the NPC channel (the history of the NPCs
-- tab) when the talk partner list changes (TChatStorage FUN_14026ec10 -> onNpcTalkPartnersChanged ->
-- FUN_14044f490). Returns the line, for the dialog to show the same one.
npcTalkingToByDialog = false
function addNpcTalkingTo(partners)
    npcTalkingToByDialog = true
    local line = newLine(tr('Talking to %s', partners))
    pushNpcHistory({ text = line, speaktype = { color = TextColors.white } })
    return line
end

-- Opens the NPCs tab (channel list, "Open NPC Channel") with the conversation so far.
function openNpcTab()
    local npcTab = getTab('NPCs')
    if npcTab then
        consoleTabBar:selectTab(npcTab)
        return npcTab
    end
    npcTab = addTab('NPCs', true)
    npcTab.npcChat = true
    for _, entry in ipairs(npcHistory) do
        addTabText(entry.text, entry.speaktype, npcTab, entry.creatureName, true, entry.statement)
    end
    return npcTab
end

-- Opens the Loot tab (channel list, "Open Loot Channel") or selects it when it is already open.
function openLootTab(name)
    local lootTab = getChannelTab(LOOT_CHANNEL_ID) or addChannel(name or tr('Loot'), LOOT_CHANNEL_ID)
    if lootTab then
        consoleTabBar:selectTab(lootTab)
    end
    return lootTab
end

-- What the player says to the NPCs, from the NPCs tab, the NPC dialog or a text hotkey.
function sendNpcMessage(message)
    if not message or #message == 0 then
        return
    end
    local player = g_game.getLocalPlayer()
    local level = player and player:getLevel() or 0
    local name = g_game.getCharacterName()
    g_game.talkPrivate(SpeakTypesSettings.privatePlayerToNpc.speakType, 'NPCs', message)
    addNpcText(newLine(message, name, level), SpeakTypesSettings.privatePlayerToNpc, name)
    -- the server does not send the player's own line back, so the dialog writes it here
    local npcTrade = modules.game_npctrade
    if npcTrade and npcTrade.onNpcTalk then
        npcTrade.onNpcTalk(name, level, MessageModes.NpcTo, message)
    end
end

local function isNpcDialogOpen()
    local npcTrade = modules.game_npctrade
    return npcTrade and npcTrade.isNpcDialogOpen and npcTrade.isNpcDialogOpen() or false
end

-- Text hotkeys (action bar, hotkeys, keybinds) go to the NPC while the NPC dialog is open
-- (fixed in Tibia on 2025-11-04/11); spells keep their own path.
function sendHotkeyText(text)
    if isNpcDialogOpen() then
        sendNpcMessage(text)
        return true
    end
    return sendMessage(text)
end

-- A text hotkey that is not sent automatically fills the dialog's entry line instead of the console's.
function setHotkeyText(text)
    if isNpcDialogOpen() then
        modules.game_npctrade.setNpcDialogInputText(text)
        return true
    end
    return false
end

-- "Show Link Copy Warning" (Options > Interface): texts of client.en.qm (link_copy_warning_*)
local LINK_PATTERNS = { '[Hh][Tt][Tt][Pp][Ss]?://', '[Ww][Ww][Ww]%.' }
local linkCopyBox

function hasLink(text)
    for _, pattern in ipairs(LINK_PATTERNS) do
        if text:find(pattern) then
            return true
        end
    end
    return false
end

function copyToClipboard(text)
    if not modules.client_options.getOption('showLinkCopyWarning') or not hasLink(text) then
        g_window.setClipboardText(text)
        return
    end
    if linkCopyBox then
        linkCopyBox:destroy()
    end
    local function close()
        if linkCopyBox then
            linkCopyBox:destroy()
            linkCopyBox = nil
        end
    end
    local function copy()
        close()
        g_window.setClipboardText(text)
    end
    linkCopyBox = displayGeneralBox(tr('Link Copy Warning'), tr('Warning!\n\nThe text you are trying to copy seems to include a link. Please be very careful when following links sent to you by other players as they might be used to hack your account! If you are not sure if the link is safe, do not continue.\n\nIf you do not want to see this warning again, you can deactivate it in the Options menu.\n\nContinue?'), {
        { text = tr('Yes'), callback = copy },
        { text = tr('No'), callback = close }
    }, copy, close)
end

function addPrivateText(text, speaktype, name, isPrivateCommand, creatureName, statement)
    if speaktype.npcChat then
        addNpcText(text, speaktype, creatureName, statement)
        return
    end
    local privateTab = getTab(name)
    if not privateTab then
        -- "Open New Tabs When Receiving Private Messages" (Options > Console) gives the sender a tab of their own;
        -- without it the message goes to the Local Chat
        if modules.client_options.getOption('openNewPrivateMessagesInNewTab') and not isPrivateCommand then
            privateTab = addTab(name, false)
            channels[name] = name
        else
            privateTab = defaultTab
        end
    end

    addTabText(text, speaktype, privateTab, creatureName, nil, statement)
end

function addText(text, speaktype, tabName, creatureName, statement)
    local tab = getTab(tabName)
    if tab ~= nil then
        addTabText(text, speaktype, tab, creatureName, nil, statement)
        if tab == serverTab then
            mirrorServerMessage(text, speaktype, creatureName)
        end
    end
end

-- Contains letter width for font "verdana-11px-antialised" as console is based on it
local letterWidth = { -- New line (10) and Space (32) have width 1 because they are printed and not replaced with spacer
    [10] = 1,
    [32] = 1,
    [33] = 3,
    [34] = 6,
    [35] = 8,
    [36] = 7,
    [37] = 13,
    [38] = 9,
    [39] = 3,
    [40] = 5,
    [41] = 5,
    [42] = 6,
    [43] = 8,
    [44] = 4,
    [45] = 5,
    [46] = 3,
    [47] = 8,
    [48] = 7,
    [49] = 6,
    [50] = 7,
    [51] = 7,
    [52] = 7,
    [53] = 7,
    [54] = 7,
    [55] = 7,
    [56] = 7,
    [57] = 7,
    [58] = 3,
    [59] = 4,
    [60] = 8,
    [61] = 8,
    [62] = 8,
    [63] = 6,
    [64] = 10,
    [65] = 9,
    [66] = 7,
    [67] = 7,
    [68] = 8,
    [69] = 7,
    [70] = 7,
    [71] = 8,
    [72] = 8,
    [73] = 5,
    [74] = 5,
    [75] = 7,
    [76] = 7,
    [77] = 9,
    [78] = 8,
    [79] = 8,
    [80] = 7,
    [81] = 8,
    [82] = 8,
    [83] = 7,
    [84] = 8,
    [85] = 8,
    [86] = 8,
    [87] = 12,
    [88] = 8,
    [89] = 8,
    [90] = 7,
    [91] = 5,
    [92] = 8,
    [93] = 5,
    [94] = 9,
    [95] = 8,
    [96] = 5,
    [97] = 7,
    [98] = 7,
    [99] = 6,
    [100] = 7,
    [101] = 7,
    [102] = 5,
    [103] = 7,
    [104] = 7,
    [105] = 3,
    [106] = 4,
    [107] = 7,
    [108] = 3,
    [109] = 11,
    [110] = 7,
    [111] = 7,
    [112] = 7,
    [113] = 7,
    [114] = 6,
    [115] = 6,
    [116] = 5,
    [117] = 7,
    [118] = 8,
    [119] = 10,
    [120] = 8,
    [121] = 8,
    [122] = 6,
    [123] = 7,
    [124] = 4,
    [125] = 7,
    [126] = 8,
    [127] = 1,
    [128] = 7,
    [129] = 6,
    [130] = 3,
    [131] = 7,
    [132] = 6,
    [133] = 11,
    [134] = 7,
    [135] = 7,
    [136] = 7,
    [137] = 13,
    [138] = 7,
    [139] = 4,
    [140] = 11,
    [141] = 6,
    [142] = 6,
    [143] = 6,
    [144] = 6,
    [145] = 4,
    [146] = 3,
    [147] = 7,
    [148] = 6,
    [149] = 6,
    [150] = 7,
    [151] = 10,
    [152] = 7,
    [153] = 10,
    [154] = 6,
    [155] = 5,
    [156] = 11,
    [157] = 6,
    [158] = 6,
    [159] = 8,
    [160] = 4,
    [161] = 3,
    [162] = 7,
    [163] = 7,
    [164] = 7,
    [165] = 8,
    [166] = 4,
    [167] = 7,
    [168] = 6,
    [169] = 10,
    [170] = 6,
    [171] = 8,
    [172] = 8,
    [173] = 16,
    [174] = 10,
    [175] = 8,
    [176] = 5,
    [177] = 8,
    [178] = 5,
    [179] = 5,
    [180] = 6,
    [181] = 7,
    [182] = 7,
    [183] = 3,
    [184] = 5,
    [185] = 6,
    [186] = 6,
    [187] = 8,
    [188] = 12,
    [189] = 12,
    [190] = 12,
    [191] = 6,
    [192] = 9,
    [193] = 9,
    [194] = 9,
    [195] = 9,
    [196] = 9,
    [197] = 9,
    [198] = 11,
    [199] = 7,
    [200] = 7,
    [201] = 7,
    [202] = 7,
    [203] = 7,
    [204] = 5,
    [205] = 5,
    [206] = 6,
    [207] = 5,
    [208] = 8,
    [209] = 8,
    [210] = 8,
    [211] = 8,
    [212] = 8,
    [213] = 8,
    [214] = 8,
    [215] = 8,
    [216] = 8,
    [217] = 8,
    [218] = 8,
    [219] = 8,
    [220] = 8,
    [221] = 8,
    [222] = 7,
    [223] = 7,
    [224] = 7,
    [225] = 7,
    [226] = 7,
    [227] = 7,
    [228] = 7,
    [229] = 7,
    [230] = 11,
    [231] = 6,
    [232] = 7,
    [233] = 7,
    [234] = 7,
    [235] = 7,
    [236] = 3,
    [237] = 4,
    [238] = 4,
    [239] = 4,
    [240] = 7,
    [241] = 7,
    [242] = 7,
    [243] = 7,
    [244] = 7,
    [245] = 7,
    [246] = 7,
    [247] = 9,
    [248] = 7,
    [249] = 7,
    [250] = 7,
    [251] = 7,
    [252] = 7,
    [253] = 8,
    [254] = 7,
    [255] = 8
}

-- Return information about start, end in the string and the highlighted words
-- NPC text markup, as the official client.exe 15.40 formats an NPC line (message type 1, "Name: text";
-- FUN_140698cf0 -> THtmlFormattingHelper FUN_14061df80):
--   1. "}<spaces>{" becomes the spaces: "{a} {b}" is one keyword "a b";
--   2. every "{...}" becomes a link (<a href="" style="color:#20A0FF; text-decoration:none">) with the
--      whole content as text and as the keyword sent on click.
-- The colour codings {#RRGGBB|text} and {number|text} (loot messages) are NOT applied to NPC lines: their
-- content is a keyword too. Player lines (type 2) get no markup.
-- Returns one piece per part: { text = ..., keyword = true|nil }.
NPC_KEYWORD_COLOR = "#20a0ff"

function parseNpcMarkup(text)
    local pieces = {}
    text = text:gsub("}(%s*){", "%1")
    local pos = 1
    for startPos, content, endPos in text:gmatch("()%{([^}]*)%}()") do
        if startPos > pos then
            pieces[#pieces + 1] = { text = text:sub(pos, startPos - 1) }
        end
        if content ~= "" then
            pieces[#pieces + 1] = { text = content, keyword = true }
        end
        pos = endPos
    end
    if pos <= #text then
        pieces[#pieces + 1] = { text = text:sub(pos) }
    end
    return pieces
end

-- Text without the markup, for the speech shown on the map.
function stripNpcMarkup(text)
    local parts = {}
    for _, piece in ipairs(parseNpcMarkup(text)) do
        parts[#parts + 1] = piece.text
    end
    return table.concat(parts)
end

-- Coloured text ({text, color} parts) for a console label; keywords become clickable text events.
-- Keyword colour: #20A0FF, the QColor the official NPC line formatter passes to the link template
-- (client.exe 15.40, constant at 0x1415b07b0).
function getHighlightedText(text, color, highlightColor)
    color = color or "white"
    highlightColor = highlightColor or NPC_KEYWORD_COLOR
    local parts = {}
    for _, piece in ipairs(parseNpcMarkup(text)) do
        if piece.text ~= "" then
            local shown = piece.text
            local pieceColor = color
            if piece.keyword then
                pieceColor = highlightColor
                if showHighlightedUnderline then
                    shown = string.format("[text-event]%s[/text-event]", shown)
                else
                    -- prefix with marker (0x01) to indicate "no underline" to UI widget
                    shown = string.format("[text-event]%s%s[/text-event]", string.char(1), shown)
                end
            end
            parts[#parts + 1] = string.format("{%s, %s}", shown, pieceColor)
        end
    end
    if #parts == 0 then
        return string.format("{%s, %s}", text, color)
    end
    return table.concat(parts)
end

local function changeNewNessageColor(tab)
    if tab.newMessageEvent ~= nil or tab.isOnRedMessage or isTabMuted(tab) then
        return
    end

    tab:setColor(tabCaptionColor('Flash'))
    tab.newMessageEvent = scheduleEvent(function()
        tab:setColor(tabCaptionColor('NewMessage'))
        tab.isOnRedMessage = true
        tab.newMessageEvent = nil
        updateNavigationHighlight()
    end, 1000)
    updateNavigationHighlight()
end

function onConsoleTextClicked(widget, text)
    local npcTab = consoleTabBar:getTab("NPCs")
    if npcTab then
        sendMessage(text, npcTab)
    end
end

function onConsoleTextHovered(widget, text, hovered)
    if not modules.client_options then
        return
    end
    
    local nativeCursor = modules.client_options.getOption('nativeCursor')
    local animatedCursor = modules.client_options.getOption('showAnimatedCursor')
    
    -- Only show cursor in animated mode
    if animatedCursor and not nativeCursor then
        if hovered then
            if not widget.consoleCursorPushed then
                g_mouse.pushCursor("pointerbutton")
                widget.consoleCursorPushed = true
            end
        else
            if widget.consoleCursorPushed then
                g_mouse.popCursor("pointerbutton")
                widget.consoleCursorPushed = false
            end
        end
    elseif nativeCursor and hovered then
        if not widget.consoleCursorPushed then
            g_window.setSystemCursor('hand')
            widget.consoleCursorPushed = true
        end
    elseif nativeCursor and not hovered then
        if widget.consoleCursorPushed then
            g_window.restoreMouseCursor()
            widget.consoleCursorPushed = false
        end
    end
end

-- the word at a position of a text (0 is before the first character): where it begins and ends
function findWord(text, pos)
    if pos < 0 or not text:find('^[%w_\128-\255]', pos + 1) then
        return nil
    end
    local first = pos
    while first > 0 and text:find('^[%w_\128-\255]', first) do
        first = first - 1
    end
    local _, last = text:find('^[%w_\128-\255]+', pos + 1)
    return first, last
end

-- statement: { id, text } of what a player said, kept on the row for Report Statement
-- Right-click menu (processMessageMenu) and mouse selection of one console line. Also used by the
-- NPC dialog with a stand-in tab: { npcChat = true, tabPanel = <has getChildById('consoleBuffer')> }.
function bindMessageLabel(label, consoleBuffer, tab, creatureName)
    consoleBuffer.onMouseRelease = function(self, mousePos, mouseButton)
        processMessageMenu(mousePos, mouseButton, nil, nil, nil, tab, consoleBuffer)
    end

    label.onMouseRelease = function(self, mousePos, mouseButton)
        if mouseButton == MouseRightButton then
            processMessageMenu(mousePos, mouseButton, creatureName, self:getText(), self, tab, consoleBuffer)
        end
    end
    label.onMousePress = function(self, mousePos, button)
        if button == MouseLeftButton then
            clearSelection(consoleBuffer)
            clearOtherSelections(consoleBuffer)
        end
    end
    -- client.exe 15.40 (ChatOutput.qml): a double click selects the word
    label.onDoubleClick = function(self, mousePos)
        local first, last = findWord(self:getText(), self:getTextPos(mousePos))
        if not first then
            return false
        end
        clearSelection(consoleBuffer)
        self:setSelection(first, last)
        local index = consoleBuffer:getChildIndex(self)
        consoleBuffer.selection = { first = index, last = index }
        consoleBuffer.selectionText = self:getSelection()
        return true
    end
    label.onDragEnter = function(self, mousePos)
        clearSelection(consoleBuffer)
        return true
    end
    label.onDragLeave = function(self, droppedWidget, mousePos)
        local text = {}
        for selectionChild = consoleBuffer.selection.first, consoleBuffer.selection.last do
            local label = self:getParent():getChildByIndex(selectionChild)
            table.insert(text, label:getSelection())
        end
        consoleBuffer.selectionText = table.concat(text, '\n')
        return true
    end
    label.onDragMove = function(self, mousePos, mouseMoved)
        local parent = self:getParent()
        local parentRect = parent:getPaddingRect()
        local selfIndex = parent:getChildIndex(self)
        local child = parent:getChildByPos(mousePos)

        -- find bonding children
        if not child then
            if mousePos.y < self:getY() then
                for index = selfIndex - 1, 1, -1 do
                    local label = parent:getChildByIndex(index)
                    if label:getY() + label:getHeight() > parentRect.y then
                        if (mousePos.y >= label:getY() and mousePos.y <= label:getY() + label:getHeight()) or index == 1 then
                            child = label
                            break
                        end
                    else
                        child = parent:getChildByIndex(index + 1)
                        break
                    end
                end
            elseif mousePos.y > self:getY() + self:getHeight() then
                for index = selfIndex + 1, parent:getChildCount(), 1 do
                    local label = parent:getChildByIndex(index)
                    if label:getY() < parentRect.y + parentRect.height then
                        if (mousePos.y >= label:getY() and mousePos.y <= label:getY() + label:getHeight()) or index ==
                            parent:getChildCount() then
                            child = label
                            break
                        end
                    else
                        child = parent:getChildByIndex(index - 1)
                        break
                    end
                end
            else
                child = self
            end
        end

        if not child then
            return false
        end

        local childIndex = parent:getChildIndex(child)

        -- remove old selection
        clearSelection(consoleBuffer)

        -- update self selection
        local textBegin = self:getTextPos(self:getLastClickPosition())
        local textPos = self:getTextPos(mousePos)
        self:setSelection(textBegin, textPos)

        consoleBuffer.selection = {
            first = math.min(selfIndex, childIndex),
            last = math.max(selfIndex, childIndex)
        }

        -- update siblings selection
        if child ~= self then
            for selectionChild = consoleBuffer.selection.first + 1, consoleBuffer.selection.last - 1 do
                parent:getChildByIndex(selectionChild):selectAll()
            end

            local textPos = child:getTextPos(mousePos)
            if childIndex > selfIndex then
                child:setSelection(0, textPos)
            else
                child:setSelection(string.len(child:getText()), textPos)
            end
        end

        return true
    end
end

-- text: what is written, or a line (newLine) when someone said it
function addTabText(text, speaktype, tab, creatureName, quiet, statement)
    local line = type(text) == 'table' and text or newLine(text)
    if not tab or tab.locked or not line.message or #line.message == 0 then
        return
    end

    local consoleBuffer = consoleTabBar:getTabPanel(tab):getChildById('consoleBuffer')
    local label = createLine(consoleBuffer, line, speaktype, creatureName)
    if readOnlyModeEnabled and activeactiveReadOnlyTabName == tab:getText() then
        addReadOnlyLine(tab, line, speaktype, creatureName, statement)
    end
    if not quiet and consoleTabBar:getCurrentTab() ~= tab then
        if not (readOnlyModeEnabled and activeactiveReadOnlyTabName == tab:getText()) then
            changeNewNessageColor(tab)
        end
    end
    label.statement = statement
    bindMessageLabel(label, consoleBuffer, tab, creatureName)

    if consoleBuffer:getChildCount() > MAX_LINES then
        local child = consoleBuffer:getFirstChild()
        clearSelection(consoleBuffer)
        child:destroy()
    end
end

-- like the official menu: as wide as the longest option plus a fixed padding,
-- 19px rows and 3px around the separators
local function addMessageSeparator(menu)
    menu:addSeparator()
    local separator = menu:getLastChild()
    separator:setMarginTop(3)
    separator:setMarginBottom(3)
end

local function fitMessageMenu(menu)
    local width = 0
    for _, child in ipairs(menu:getChildren()) do
        local text = child:getText()
        if text ~= '' then
            local needed = child:getTextSize().width
            local shortcut = child:getChildren()[1]
            if shortcut then
                needed = needed + shortcut:getTextSize().width + 10
            end
            width = math.max(width, needed)
        end
    end
    menu:setWidth(width + 49)
end

-- per channel choices of the tab menu, kept by name between sessions
local function hasTabOption(key, name)
    return table.contains(g_settings.getList(key), name)
end

local function setTabOption(key, name, enabled)
    local list = g_settings.getList(key)
    table.removevalue(list, name)
    if enabled then
        table.insert(list, name)
    end
    g_settings.setList(key, list)
end

function isTabMuted(tab)
    return hasTabOption('console_muted_tabs', tab:getText())
end

-- "Show server messages in this channel": the button beside the channels, Ctrl+M or the menu of the tab. The Local Chat
-- and the Server Log do not have it.
local function canShowServerMessages(tab)
    return tab ~= nil and tab ~= defaultTab and tab ~= serverTab
end

function updateServerMessagesButton(tab)
    local button = consolePanel:getChildById('serverMessagesButton')
    local available = canShowServerMessages(tab)
    button:setVisible(available)
    button:setChecked(available and hasTabOption('console_server_message_tabs', tab:getText()))
end

function toggleServerMessages(tab)
    tab = tab or getCurrentTab()
    if not canShowServerMessages(tab) then
        return
    end
    local key, name = 'console_server_message_tabs', tab:getText()
    setTabOption(key, name, not hasTabOption(key, name))
    updateServerMessagesButton(getCurrentTab())
end

-- repeats a Server Log line in the tabs that asked for server messages
function mirrorServerMessage(text, speaktype, creatureName)
    local names = g_settings.getList('console_server_message_tabs')
    for _, name in ipairs(names) do
        local tab = getTab(name)
        if canShowServerMessages(tab) then
            addTabText(text, speaktype, tab, creatureName, true)
        end
    end
end

-- "Show enter and leave messages": one choice for all the channels, on by default (client.exe 15.40,
-- consoleShowJoinLeaveMessages); the menu offers it in the guild and the team finder channels
function isShowingJoinLeave()
    return g_settings.getBoolean('console_show_join_leave', true)
end

local function hasJoinLeaveOption(tab)
    local id = tonumber(tab.channelId)
    return isGuildChannelTab(tab) or (id ~= nil and id >= 20000 and id < 30000)
end

local function stopTabHighlight(tab)
    if tab.newMessageEvent then
        removeEvent(tab.newMessageEvent)
        tab.newMessageEvent = nil
    end
    tab.isOnRedMessage = false
    tab:setColor(tabCaptionColor(consoleTabBar:getCurrentTab() == tab and 'Current' or 'Idle'))
    updateNavigationHighlight()
end

-- Guild chat: id 0 as Canary opens it, or the guild range 10000-19999 of client.exe 15.40 (0x140575fd0)
function isGuildChannelTab(tab)
    local id = tab and tonumber(tab.channelId)
    return id ~= nil and not tab.npcChat and tab:getText() ~= 'NPCs' and (id == 0 or (id >= 10000 and id < 20000))
end

-- "Edit guild message" (client.en.qm context_edit_guild_message): 0x9B GUILDMESSAGE is only the opcode
-- (15.40 client.exe); the server answers 0xAE with the current message, which game_textwindow opens for editing.
-- ASSUMED(15.40): offered on the guild chat to every member; the server decides who may edit it
function requestGuildMessage()
    local protocol = g_game.getProtocolGame()
    if not protocol then
        return false
    end
    local msg = OutputMessage.create()
    msg:addU8(ClientOpcodes.ClientGuildMessage)
    protocol:send(msg)
    return true
end

function processChannelTabMenu(tab, mousePos, mouseButton)
    local menu = g_ui.createWidget('StatusBarMenu')
    menu:setGameMenu(true)

    local worldName = g_game.getWorldName()
    local characterName = g_game.getCharacterName()
    local channelName = tab:getText()
    local isOwnPrivateTab = tab.ownerPrivateChannel or (ownPrivateName and channelName == ownPrivateName)

    if isGuildChannelTab(tab) then
        menu:addOption(tr('Edit guild message'), function()
            requestGuildMessage()
        end)
        addMessageSeparator(menu)
    end

    if isOwnPrivateTab then
        menu:addOption(tr('Invite player'), function()
            showOwnChannelPlayerWindow('invite')
        end)
        menu:addOption(tr('Exclude player'), function()
            showOwnChannelPlayerWindow('exclude')
        end)
        addMessageSeparator(menu)
    end

    if hasJoinLeaveOption(tab) then
        local showing = isShowingJoinLeave()
        menu:addOption(showing and tr('Hide enter and leave messages') or tr('Show enter and leave messages'), function()
            g_settings.set('console_show_join_leave', not showing)
        end)
        addMessageSeparator(menu)
    end

    -- Local Chat and Server Log stay open and have no server messages option
    if canShowServerMessages(tab) then
        menu:addOption(tr('Close'), function()
            removeTab(channelName)
        end)
        local showing = hasTabOption('console_server_message_tabs', channelName)
        menu:addOption(showing and tr('Hide server messages') or tr('Show server messages'), function()
            toggleServerMessages(tab)
        end)
        addMessageSeparator(menu)
    end

    if readOnlyModeEnabled and activeactiveReadOnlyTabName == channelName then
        menu:addOption(tr('Close Read-Only Tab'), function()
            clearReadOnlyTab()
            toggleReadOnlyMode()
        end)
    else
        menu:addOption(tr('Show in Read-Only Tab'), function()
            activateReadOnlyMode(channelName)
        end)
    end

    if tab ~= serverTab then
        addMessageSeparator(menu)
        local muted = isTabMuted(tab)
        menu:addOption(muted and tr('Unmute') or tr('Mute'), function()
            setTabOption('console_muted_tabs', channelName, not muted)
            if not muted then
                stopTabHighlight(tab)
            end
        end)
    end

    addMessageSeparator(menu)
    menu:addOption(tr('Save Window'), function()
        saveChannelMessages(tab, worldName, characterName, channelName)
    end)
    menu:addOption(tr('Clear Window'), function()
        clearTabByName(channelName)
        if readOnlyModeEnabled and activeactiveReadOnlyTabName == channelName then
            copyMessagesToReadOnlyPanel(channelName)
        end
    end)

    fitMessageMenu(menu)
    menu:display(mousePos)
end

-- consoleBuffer: where the line is, when it is not in the tab itself (the read-only tab)
function processMessageMenu(mousePos, mouseButton, creatureName, text, label, tab, consoleBuffer)
    if mouseButton ~= MouseRightButton then
        return
    end

    local menu = g_ui.createWidget('StatusBarMenu')
    menu:setGameMenu(true)

    local hasName = creatureName and #creatureName > 0
    -- NPCs have no player actions
    local isPlayer = hasName and creatureName ~= g_game.getCharacterName() and not tab.npcChat

    if isPlayer then
        menu:addOption(tr('Message to %s', creatureName), function()
            g_game.openPrivateChannel(creatureName)
        end)
        if not g_game.getLocalPlayer():hasVip(creatureName) then
            menu:addOption(tr('Add %s to VIP list', creatureName), function()
                g_game.addVip(creatureName)
            end)
        end
        if modules.game_console.getOwnPrivateTab() then
            menu:addOption(tr('Invite to private chat'), function()
                g_game.inviteToOwnChannel(creatureName)
            end)
            menu:addOption(tr('Exclude from private chat'), function()
                g_game.excludeFromOwnChannel(creatureName)
            end)
        end
        if isIgnored(creatureName) then
            menu:addOption(tr('Unignore %s', creatureName), function()
                removeIgnoredPlayer(creatureName)
            end)
        else
            menu:addOption(tr('Ignore %s', creatureName), function()
                addIgnoredPlayer(creatureName)
            end)
        end
        addMessageSeparator(menu)
    end

    consoleBuffer = consoleBuffer or tab.tabPanel:getChildById('consoleBuffer')
    local selection = consoleBuffer.selectionText
    if selection and #selection > 0 then
        menu:addOption(tr('Copy'), function()
            copyToClipboard(selection)
        end, '(Ctrl+C)')
    end
    menu:addOption(tr('Select all'), function()
        selectAll(consoleBuffer)
    end)
    if text then
        menu:addOption(tr('Copy Message'), function()
            copyToClipboard(text)
        end)
    end

    if isPlayer then
        addMessageSeparator(menu)
        -- only what another player said has a statement to report
        local statement = label and label.statement
        if statement then
            menu:addOption(tr('Report Statement'), function()
                modules.game_bugreport.showStatementReport(creatureName, statement.text, statement.id)
            end)
        end
        menu:addOption(tr('Report Name'), function()
            modules.game_bugreport.showNameReport(creatureName)
        end)
    elseif text and (tab.npcChat or not hasName) then
        -- what an NPC or the game itself said: a typo report with the speaker and the message
        addMessageSeparator(menu)
        menu:addOption(tr('Report Message'), function()
            modules.game_bugreport.showTypoReport(creatureName or '', text)
        end)
    end

    if hasName then
        addMessageSeparator(menu)
        menu:addOption(tr('Copy Name'), function()
            g_window.setClipboardText(creatureName)
        end)
    end

    fitMessageMenu(menu)
    menu:display(mousePos)
end

function sendCurrentMessage()
    -- Tibia-like: if chat was opened temporarily from walk mode (see switchChatOnCall),
    -- a single Enter sends the message and returns to WASD (no extra empty Enter needed).
    local hadText = #consoleTextEdit:getText() > 0
    sendCurrentMessageImpl()
    if hadText and walkAfterSend then
        walkAfterSend = false
        toggleChat()
    end
end

function sendCurrentMessageImpl()
    local message = consoleTextEdit:getText()
    if #message == 0 then
        return
    end
    if not isChatEnabled() then
        return
    end
    consoleTextEdit:clearText()

    -- send message (the tab is explicit: only hotkeys call sendMessage without one)
    sendMessage(message, getCurrentTab())
end

function addFilter(filter)
    table.insert(filters, filter)
end

function removeFilter(filter)
    table.removevalue(filters, filter)
end

local CHAT_COMMANDS = { s = 'say', w = 'whisper', y = 'yell', b = 'broadcast' }

local function addToHistory(message)
    currentMessageIndex = 0
    if #messageHistory == 0 or messageHistory[#messageHistory] ~= message then
        table.insert(messageHistory, message)
        if #messageHistory > MAX_HISTORY then
            table.remove(messageHistory, 1)
        end
    end
end

-- client.exe 15.40: a message with the e-mail of the account is not sent; a warning opens instead
local accountWarningBox
local function hasAccountData(message)
    local account = G and G.account
    if not account or not account:find('@', 1, true) or not message:lower():find(account:lower(), 1, true) then
        return false
    end
    if accountWarningBox and not accountWarningBox:isDestroyed() then
        accountWarningBox:destroy()
    end
    accountWarningBox = displayInfoBox(tr('Account Data Warning'), tr('Warning!\nNever give your password to anybody or tell anybody which email address is assigned to your Tibia account!\nCipSoft members will never ask you for your account data.\nPeople asking for your account data are trying to hack you!'))
    return true
end

function sendMessage(message, tab)
    local tab = tab or getCurrentTab()
    if not tab then
        return
    end

    for k, func in pairs(filters) do
        if func(message) then
            return true
        end
    end

    if hasAccountData(message) then
        return
    end

    -- when talking on server log, the message goes to default channel
    local name = tab:getText()
    if tab == serverTab then
        tab = defaultTab
        name = defaultTab:getText()
    end

    -- handling chat commands
    local channel = tab.channelId
    local originalMessage = message
    local chatCommandSayMode
    local chatCommandPrivate
    local chatCommandPrivateReady

    -- client.exe 15.40: "#" and a letter, then the text; what follows the letter up to the space is ignored and an
    -- unknown letter is only dropped. #s, #w and #y always go to the Local Chat
    local letter, rest = message:match('^%s*#(%S)%S*%s+(.*)$')
    if letter then
        letter = letter:lower()
        message = rest:trim()
        if letter == 'i' or letter == 'x' then
            if getOwnPrivateTab() and #message > 0 then
                if letter == 'i' then
                    g_game.inviteToOwnChannel(message)
                else
                    g_game.excludeFromOwnChannel(message)
                end
            end
            addToHistory(originalMessage)
            return
        elseif letter == 'c' then
            if not tonumber(tab.channelId) or tab.channelId == LOOT_CHANNEL_ID then
                modules.game_textmessage.displayFailureMessage(tr('This is not a chat channel.'))
                return
            end
            chatCommandSayMode = 'channelRed'
        else
            chatCommandSayMode = CHAT_COMMANDS[letter]
            if chatCommandSayMode then
                channel = 0
            end
        end
    end

    local findIni, findEnd, chatCommandInitial, chatCommandPrivate, chatCommandEnd, chatCommandMessage = message:find(
        '([%*%@])(.+)([%*%@])(.*)')
    if findIni ~= nil and findIni == 1 then -- player used private chat command
        if chatCommandInitial == chatCommandEnd then
            chatCommandPrivateRepeat = false
            if chatCommandInitial == '*' then
                setTextEditText('*' .. chatCommandPrivate .. '* ')
            end
            message = chatCommandMessage:trim()
            chatCommandPrivateReady = true
        end
    end

    message = message:gsub('^(%s*)(.*)', '%2') -- remove space characters from message init
    if #message == 0 then
        return
    end

    addToHistory(originalMessage)

    if tab.closedByServer and not chatCommandSayMode and not chatCommandPrivateReady then
        modules.game_textmessage.displayFailureMessage(tr('This is not a chat channel.'))
        return
    end

    local speaktypedesc
    local isLootChannelTab = channel == LOOT_CHANNEL_ID
    if (channel ~= nil or tab == defaultTab or isLootChannelTab) and not chatCommandPrivateReady then
        if tab == defaultTab or isLootChannelTab then
            speaktypedesc = chatCommandSayMode or
                                SayModes[consolePanel:getChildById('sayModeButton').sayMode].speakTypeDesc
            if speaktypedesc ~= 'say' then
                sayModeChange(2)
            end -- head back to say mode
            if isLootChannelTab then
                channel = 0
            end
        else
            speaktypedesc = chatCommandSayMode or 'channelYellow'
        end

        g_game.talkChannel(SpeakTypesSettings[speaktypedesc].speakType, channel, message)
        return
    else
        local isPrivateCommand = false
        local priv = true
        local tabname = name
        if chatCommandPrivateReady then
            speaktypedesc = 'privatePlayerToPlayer'
            name = chatCommandPrivate
            isPrivateCommand = true
        elseif tab.npcChat then
            speaktypedesc = 'privatePlayerToNpc'
        else
            speaktypedesc = 'privatePlayerToPlayer'
        end

        if speaktypedesc == 'privatePlayerToNpc' then
            sendNpcMessage(message)
            return
        end
        local speaktype = SpeakTypesSettings[speaktypedesc]
        local player = g_game.getLocalPlayer()
        g_game.talkPrivate(speaktype.speakType, name, message)
        local line = newLine(message, g_game.getCharacterName(), player:getLevel())
        addPrivateText(line, speaktype, tabname, isPrivateCommand, g_game.getCharacterName())
    end
end

function sayModeChange(sayMode)
    local buttom = consolePanel:getChildById('sayModeButton')
    if sayMode == nil then
        sayMode = buttom.sayMode + 1
    end

    if sayMode > #SayModes then
        sayMode = 1
    end

    buttom:setImageSource(SayModes[sayMode].image)
    buttom.sayMode = sayMode
end

function getOwnPrivateTab()
    if not ownPrivateName then
        return
    end
    return getTab(ownPrivateName)
end

function setIgnoreNpcMessages(ignore)
    ignoreNpcMessages = ignore
end

function navigateMessageHistory(step)
    if not isChatEnabled() then
        return
    end
    local numCommands = #messageHistory
    if numCommands > 0 then
        currentMessageIndex = math.min(math.max(currentMessageIndex + step, 0), numCommands)
        if currentMessageIndex > 0 then
            local command = messageHistory[numCommands - currentMessageIndex + 1]
            setTextEditText(command)
        else
            consoleTextEdit:clearText()
        end
    end
    local player = g_game.getLocalPlayer()
    if player then
        player:lockWalk(200) -- lock walk for 200 ms to avoid walk during release of shift
    end
end

function applyMessagePrefixies(name, level, message)
    if name and #name > 0 then
        if modules.client_options.getOption('showLevelsInConsole') and level > 0 then
            message = name .. ' [' .. level .. ']: ' .. message
        else
            message = name .. ': ' .. message
        end
    end
    return message
end

-- Which box of Options > UI Sounds rules the sound of a channel (client.exe 15.40, 0x140575fd0: the id ranges).
-- Canary opens the guild and the party chat with the ids 0 and 1.
function getChannelSoundSource(channelId)
    channelId = tonumber(channelId)
    if not channelId then
        return ChatSoundSource.None
    elseif channelId == 0 then
        return ChatSoundSource.Guild
    elseif channelId == 1 then
        return ChatSoundSource.Party
    elseif channelId < 10 then
        return ChatSoundSource.Global
    elseif channelId < 10000 then
        return ChatSoundSource.Private
    elseif channelId < 20000 then
        return ChatSoundSource.Guild
    elseif channelId < 30000 then
        return ChatSoundSource.TeamFinder
    elseif channelId < 65534 then
        return ChatSoundSource.Party
    end
    return ChatSoundSource.None
end

-- CHAT_MESSAGE_ARRIVED, or PRIVATE_MESSAGE_IN_LOCAL_CHAT for a private message that has no tab of its own. A muted
-- tab is silent. ASSUMED(15.40): the official client skips the names of a list it keeps, taken here as the own name
-- (ignored players never get here); what is said around the character makes no sound.
local function playChatSound(speaktype, name, channelId)
    if not g_sounds or name == g_game.getCharacterName() then
        return
    end

    local sound, source, tab = ClientSounds.ChatMessageArrived, nil, nil
    if speaktype.npcChat then
        source = ChatSoundSource.Npc
        tab = getTab('NPCs')
    elseif speaktype.private then
        source = ChatSoundSource.Private
        tab = getTab(name)
        if not tab then
            sound, source, tab = ClientSounds.PrivateMessageInLocalChat, ChatSoundSource.Local, defaultTab
        end
    else
        tab = getChannelTab(channelId)
        if not tab or tab == defaultTab then
            return
        end
        source = getChannelSoundSource(channelId)
    end

    if not tab or not isTabMuted(tab) then
        g_sounds.playNumericSound(sound, source)
    end
end

-- client.exe 15.40 (TWhiteBlacklist): everything depends on "Use Ignorelist"; the whitelist, and the VIPs when allowed,
-- only spare who is in it
function shouldIgnore(name, isYell, isPrivate)
    if not isUsingIgnoreList() or name == g_game.getCharacterName() then
        return false
    end
    local localPlayer = g_game.getLocalPlayer()
    if isUsingWhiteList() and (isWhitelisted(name) or (isAllowingVIPs() and localPlayer and localPlayer:hasVip(name))) then
        return false
    end
    return (isIgnored(name) or (isYell and isIgnoringYelling()) or (isPrivate and isIgnoringPrivate())) and true or false
end

-- the button of the ignore list blinks when a message is dropped. For 1 s from the last one
function flashIgnoreButton()
    local button = consolePanel:getChildById('ignoreButton')
    button.sourceUp = '/images/ui/console-buttonignore-up-flash'
    button:updateIconSource()
    removeEvent(button.flashEvent)
    button.flashEvent = scheduleEvent(function()
        button.flashEvent = nil
        if not button:isDestroyed() then
            button:setSource('/images/ui/console-buttonignore')
        end
    end, 1000)
end

-- 0xC9: the Exiva Options of this character kept someone from finding them; the button blinks for 1 s
function onExivaSuppressed()
    local button = consolePanel:getChildById('exivaOption')
    button:setIcon('/images/ui/icon-exiva-flash')
    removeEvent(button.flashEvent)
    button.flashEvent = scheduleEvent(function()
        button.flashEvent = nil
        if not button:isDestroyed() then
            button:setIcon(button:isEnabled() and '/images/ui/icon-exiva' or '/images/ui/icon-exiva-disabled')
        end
    end, 1000)
end

function onTalk(name, level, mode, message, channelId, creaturePos, statementId)
    -- client.exe 15.40: what a gamemaster says to everybody or in private goes, in red, to the Server Log and to the
    -- channels that show the server messages, and to the game window
    if mode == MessageModes.GamemasterBroadcast or mode == MessageModes.GamemasterPrivateFrom then
        addText(newLine(message, name, level), SpeakTypesSettings.broadcast, tr('Server Log'), name,
            { id = statementId or 0, text = message })
        modules.game_textmessage.displayGamemasterMessage(name, message)
        return
    end

    local isNpcMode = (mode == MessageModes.NpcFromStartBlock or mode == MessageModes.NpcFrom)

    if ignoreNpcMessages and isNpcMode then
        return
    end

    speaktype = SpeakTypes[mode]

    if not speaktype then
        perror('unhandled onTalk message mode ' .. mode .. ': ' .. message)
        return
    end

    if not isNpcMode and shouldIgnore(name, mode == MessageModes.Yell, speaktype.private) then
        flashIgnoreButton()
        return
    end

    -- client.exe 15.40: a yell is written in capitals, on the map and in the chat
    if mode == MessageModes.Yell then
        message = message:upper()
    end

    if (mode == MessageModes.Say or mode == MessageModes.Whisper or mode == MessageModes.Yell or mode == MessageModes.Spell or
        mode == MessageModes.MonsterSay or mode == MessageModes.MonsterYell or mode == MessageModes.NpcFrom or mode ==
        MessageModes.BarkLow or mode == MessageModes.BarkLoud or mode == MessageModes.BarkLogged or mode == MessageModes.NpcFromStartBlock or mode ==
        MessageModes.Potion) and creaturePos and modules.game_textmessage.isShownOnScreen(mode, name) then
        local staticText = StaticText.create()
        local staticMessage = message
        if isNpcMode then
            staticMessage = stripNpcMarkup(staticMessage)
            staticText:setColor(speaktype.color)
        end

        staticText:addMessage(name, mode, staticMessage)
        g_map.addStaticText(staticText, creaturePos)
    end

    -- said around the character: always in the Local Chat. It has no channel and comes with 0, the id of the guild chat
    local isLocal = mode == MessageModes.Say or mode == MessageModes.Whisper or mode == MessageModes.Yell or
        mode == MessageModes.Spell or mode == MessageModes.BarkLogged

    if speaktype == SpeakTypesSettings.none then
        return
    end

    if speaktype.hideInConsole then
        return
    end

    local line = newLine(message, name, level)
    local statement = { id = statementId or 0, text = message }

    if speaktype.private then
        addPrivateText(line, speaktype, name, false, name, statement)
        playChatSound(speaktype, name)
        if speaktype ~= SpeakTypesSettings.privateNpcToPlayer then
            modules.game_textmessage.displayPrivateMessage(name, message)
        end
    else
        local channel = not isLocal and channels[channelId]
        if not channel and (isLocal or channelId == 0) then
            channel = tr('Local Chat')
        end

        if channel then
            addText(line, speaktype, channel, name, statement)
            if not isLocal then
                playChatSound(speaktype, name, channelId)
            end
        else
            -- server sent a message on a channel that is not open
            pwarning('message in channel id ' .. channelId ..
                         ' which is unknown, this is a server bug, relogin if you want to see messages in this channel')
        end
    end
end

-- what the official client writes in a channel as it opens, by the id the server gives it
local CHANNEL_INTRODUCTIONS = {
    [5] = 'Here you can advertise all kinds of things. Among others, you can trade Tibia items, advertise ingame events, seek characters for a quest or a hunting group, find members for your guild or look for somebody to help you with something.\nIt goes without saying that all advertisements must conform to the Tibia Rules, e.g. it is illegal to advertise trades including real money.',
    [7] = 'Welcome to the help channel.\nIn this channel you can ask questions about Tibia. Experienced players will gladly help you to the best of their knowledge.\nFor detailed information about quests and other game content, please take a look at our supported fansites in the community section of the official Tibia website.'
}
CHANNEL_INTRODUCTIONS[6] = CHANNEL_INTRODUCTIONS[5]

-- the introduction and who is already in the channel (0xAC and 0xB2), in white and without a highlight on the tab
local function writeChannelOpening(tab, channelId, participants)
    local white = SpeakTypesSettings.channelEvent
    if CHANNEL_INTRODUCTIONS[channelId] then
        addTabText(tr(CHANNEL_INTRODUCTIONS[channelId]), white, tab, nil, true)
    end
    if participants and #participants > 0 then
        addTabText(tr('Channel participants: %s.', table.concat(participants, ', ')), white, tab, nil, true)
    end
end

function onOpenChannel(channelId, channelName, participants)
    local tab = addChannel(channelName, channelId)
    writeChannelOpening(tab, channelId, participants)
    if channelId == OWNER_CHANNEL_ID and tab then
        tab.ownerPrivateChannel = true
        ownPrivateName = channelName
    end
end

function onOpenPrivateChannel(receiver)
    addPrivateChannel(receiver)
end

function onOpenOwnPrivateChannel(channelId, channelName, participants)
    local privateTab = getTab(channelName)
    if privateTab == nil then
        privateTab = addChannel(channelName, channelId)
    else
        privateTab.channelId = channelId
        privateTab.closedByServer = nil
        channels[channelId] = channelName
    end
    writeChannelOpening(privateTab, channelId, participants)
    privateTab.ownerPrivateChannel = true
    ownPrivateName = channelName
end

function onCloseChannel(channelId)
    if channelId == OWNER_CHANNEL_ID then
        ownPrivateName = nil
    end

    local channel = channels[channelId]
    if channel then
        -- client.exe 15.40: the tab stays, with what was said and the notice in red
        local tab = getTab(channel)
        if tab then
            tab.channelId = nil
            tab.ownerPrivateChannel = nil
            tab.closedByServer = true
            -- the Team Finder channels have their own notice (client.exe 15.40, 0x140266360)
            local notice = getChannelSoundSource(channelId) == ChatSoundSource.TeamFinder and
                tr('The channel has been closed. Either the corresponding team has been unlisted or you have been rejected by the team leader.') or
                tr('The channel has been closed. You need to re-join the channel if you get invited.')
            addTabText(notice, SpeakTypesSettings.channelRed, tab)
        end
        channels[channelId] = nil
    end
end

-- rows of the lists of the chat windows: striped, the chosen one lighter
local function paintChatList(list)
    local focused = list:getFocusedChild()
    for index, child in ipairs(list:getChildren()) do
        if child.editing then
            child:setBackgroundColor(styleValue('ChatListRowEditing', 'background-color'))
        elseif child == focused then
            child:setBackgroundColor(styleValue('ChatListRowSelected', 'background-color'))
            child:setColor(styleValue('ChatListRowSelected'))
        else
            local row = index % 2 == 1 and 'ChatListRow' or 'ChatListRowAlternate'
            child:setBackgroundColor(styleValue(row, 'background-color'))
            child:setColor(styleValue(row))
        end
    end
end

function doChannelListSubmit()
    local channelListPanel = channelsWindow:getChildById('channelList')
    local openPrivateChannelWith = channelsWindow:getChildById('openPrivateChannelWith'):getText()
    if openPrivateChannelWith ~= '' then
        if openPrivateChannelWith:lower() ~= g_game.getCharacterName():lower() then
            g_game.openPrivateChannel(openPrivateChannelWith)
        else
            modules.game_textmessage.displayFailureMessage('You cannot create a private chat channel with yourself.')
        end
    else
        local selectedChannelLabel = channelListPanel:getFocusedChild()
        if not selectedChannelLabel then
            return
        end

        if selectedChannelLabel.channelId == 0 and selectedChannelLabel:getText() == 'NPCs' then
            openNpcTab()
        elseif selectedChannelLabel.channelId == OWNER_CHANNEL_ID then
            g_game.openOwnChannel()
        elseif selectedChannelLabel.channelId == LOOT_CHANNEL_ID then
            openLootTab(selectedChannelLabel:getText())
        else
            g_game.leaveChannel(selectedChannelLabel.channelId)
            g_game.joinChannel(selectedChannelLabel.channelId)
        end
    end

    channelsWindow:destroy()
end

function onChannelList(channelList)
    local hasNpcChannel = false
    local hasLootChannel = false
    for _, data in ipairs(channelList) do
        local channelId = tonumber(data[1])
        local channelName = data[2]
        if channelId == 0 and channelName == 'NPCs' then
            hasNpcChannel = true
        elseif channelId == LOOT_CHANNEL_ID or (channelName and channelName:lower() == 'loot') then
            hasLootChannel = true
        end
        if hasNpcChannel and hasLootChannel then
            break
        end
    end

    if not hasNpcChannel then
        table.insert(channelList, { 0, 'NPCs' })
    end

    if not hasLootChannel then
        table.insert(channelList, { LOOT_CHANNEL_ID, tr('Loot') })
    end

    if channelsWindow then
        channelsWindow:destroy()
        channelsWindow = nil
    end
    channelsWindow = g_ui.displayUI('channelswindow')
    local channelListPanel = channelsWindow:getChildById('channelList')
    channelsWindow.onEnter = doChannelListSubmit
    channelsWindow.onDestroy = function()
        channelsWindow = nil
    end
    g_keyboard.bindKeyPress('Down', function()
        channelListPanel:focusNextChild(KeyboardFocusReason)
    end, channelsWindow)
    g_keyboard.bindKeyPress('Up', function()
        channelListPanel:focusPreviousChild(KeyboardFocusReason)
    end, channelsWindow)
    channelListPanel.onChildFocusChange = function(self)
        paintChatList(self)
    end

    for _, v in ipairs(channelList) do
        local channelId = v[1]
        local channelName = v[2]

        if #channelName > 0 then
            local label = g_ui.createWidget('ChatListEntry', channelListPanel)
            label.channelId = channelId
            label:setText(channelName)
            label.onDoubleClick = doChannelListSubmit
        end
    end

    local firstChild = channelListPanel:getFirstChild()
    if firstChild then
        channelListPanel:focusChild(firstChild)
    end
    paintChatList(channelListPanel)
end

function loadCommunicationSettings()
    communicationSettings.whitelistedPlayers = {}
    communicationSettings.ignoredPlayers = {}
    communicationSettings.temporaryIgnored = {}
    communicationSettings.temporaryWhitelisted = {}

    local ignoreNode = g_settings.getNode('IgnorePlayers')
    if ignoreNode then
        for _, player in pairs(ignoreNode) do
            table.insert(communicationSettings.ignoredPlayers, player)
        end
    end

    local whitelistNode = g_settings.getNode('WhitelistedPlayers')
    if whitelistNode then
        for _, player in pairs(whitelistNode) do
            table.insert(communicationSettings.whitelistedPlayers, player)
        end
    end

    communicationSettings.useIgnoreList = g_settings.getBoolean('UseIgnoreList')
    communicationSettings.useWhiteList = g_settings.getBoolean('UseWhiteList')
    communicationSettings.privateMessages = g_settings.getBoolean('IgnorePrivateMessages')
    communicationSettings.yelling = g_settings.getBoolean('IgnoreYelling')
    communicationSettings.allowVIPs = g_settings.getBoolean('AllowVIPs')
end

function saveCommunicationSettings()
    local tmpIgnoreList = {}
    local ignoredPlayers = getIgnoredPlayers()
    for i = 1, #ignoredPlayers do
        if not communicationSettings.temporaryIgnored[ignoredPlayers[i]:lower()] then
            table.insert(tmpIgnoreList, ignoredPlayers[i])
        end
    end

    local tmpWhiteList = {}
    local whitelistedPlayers = getWhitelistedPlayers()
    for i = 1, #whitelistedPlayers do
        if not communicationSettings.temporaryWhitelisted[whitelistedPlayers[i]:lower()] then
            table.insert(tmpWhiteList, whitelistedPlayers[i])
        end
    end

    g_settings.set('UseIgnoreList', communicationSettings.useIgnoreList)
    g_settings.set('UseWhiteList', communicationSettings.useWhiteList)
    g_settings.set('IgnorePrivateMessages', communicationSettings.privateMessages)
    g_settings.set('IgnoreYelling', communicationSettings.yelling)
    g_settings.setNode('IgnorePlayers', tmpIgnoreList)
    g_settings.setNode('WhitelistedPlayers', tmpWhiteList)
end

function getIgnoredPlayers()
    return communicationSettings.ignoredPlayers
end

function getWhitelistedPlayers()
    return communicationSettings.whitelistedPlayers
end

function isUsingIgnoreList()
    return communicationSettings.useIgnoreList
end

function isUsingWhiteList()
    return communicationSettings.useWhiteList
end

function isIgnored(name)
    return table.find(communicationSettings.ignoredPlayers, name, true)
end

function addIgnoredPlayer(name)
    if isIgnored(name) then
        return
    end
    table.insert(communicationSettings.ignoredPlayers, name)
    communicationSettings.temporaryIgnored[name:lower()] = nil
    communicationSettings.useIgnoreList = true
    modules.game_textmessage.displayLocalMessage(tr('You are now ignoring player %s.', name))
end

function removeIgnoredPlayer(name)
    if not isIgnored(name) then
        return
    end
    table.removevalue(communicationSettings.ignoredPlayers, name)
    modules.game_textmessage.displayLocalMessage(tr('You are no longer ignoring player %s.', name))
end

function isWhitelisted(name)
    return table.find(communicationSettings.whitelistedPlayers, name, true)
end

function addWhitelistedPlayer(name)
    if isWhitelisted(name) then
        return
    end
    table.insert(communicationSettings.whitelistedPlayers, name)
    communicationSettings.temporaryWhitelisted[name:lower()] = nil
end

function removeWhitelistedPlayer(name)
    table.removevalue(communicationSettings.whitelistedPlayers, name)
end

function isIgnoringPrivate()
    return communicationSettings.privateMessages
end

function isIgnoringYelling()
    return communicationSettings.yelling
end

function isAllowingVIPs()
    return communicationSettings.allowVIPs
end

-- text of the row "Add" creates, as in the official client
local NEW_ENTRY = 'new entry'

-- list, Add / Delete and the "Permanently" box of one column of the window
local function setupCommunicationColumn(prefix, listId, names, temporary)
    local list = communicationWindow:getChildById(listId)
    local permanentBox = communicationWindow:recursiveGetChildById(prefix .. 'Permanent')
    local column = {
        list = list
    }
    local pending -- row still being typed

    local function refresh()
        paintChatList(list)
        local selected = list:getFocusedChild()
        permanentBox:setChecked(selected ~= nil and selected.permanent == true)
        permanentBox:setEnabled(selected ~= nil)
    end

    local function addEntry(name, permanent)
        local label = g_ui.createWidget('ChatListEntry', list)
        label:setText(name)
        label.permanent = permanent
        return label
    end

    function column.isTyping()
        return pending ~= nil
    end

    -- turns the typed row into an entry, or drops it. Leaving the row without
    -- Enter (explicit = false) never adds the untouched placeholder.
    function column.finish(accept, explicit)
        if not pending then
            return
        end
        local edit = pending
        pending = nil

        local name = edit:getText():trim()
        local permanent = edit.permanent
        local index = list:getChildIndex(edit)
        local wasSelected = list:getFocusedChild() == edit
        edit:destroy()

        if accept and name ~= '' and (explicit or name ~= NEW_ENTRY) then
            local entry
            for _, child in ipairs(list:getChildren()) do
                if child:getText():lower() == name:lower() then
                    entry = child
                    break
                end
            end
            if not entry then
                entry = addEntry(name, permanent)
                list:moveChildToIndex(entry, index)
            end
            if wasSelected then
                list:focusChild(entry)
            end
        end
        refresh()
    end

    for i = 1, #names do
        addEntry(names[i], not temporary[names[i]:lower()])
    end

    list.onChildFocusChange = function(_, focused)
        if pending and focused and focused ~= pending then
            -- the row cannot be replaced while the focus is still moving
            addEvent(function()
                if communicationWindow then
                    column.finish(true, false)
                end
            end)
        end
        refresh()
    end

    permanentBox.onCheckChange = function(_, checked)
        local selected = list:getFocusedChild()
        if selected and permanentBox:isEnabled() then
            selected.permanent = checked
        end
    end

    communicationWindow:getChildById(prefix .. 'Add').onClick = function()
        column.finish(true, false)
        local edit = g_ui.createWidget('ChatListEdit', list)
        edit.editing = true
        edit.permanent = false
        edit:setText(NEW_ENTRY)
        pending = edit
        -- the keys only reach the row if the list is on the focus path
        list:setFocusable(true)
        communicationWindow:focusChild(list)
        list:focusChild(edit)
        edit:selectAll()
        list:ensureChildVisible(edit)
        refresh()
    end

    communicationWindow:getChildById(prefix .. 'Delete').onClick = function()
        local selected = list:getFocusedChild()
        if not selected then
            return
        end
        if selected == pending then
            pending = nil
        end
        selected:destroy()
        refresh()
    end

    refresh()
    return column
end

function onClickIgnoreButton()
    if communicationWindow then
        return
    end
    communicationWindow = g_ui.displayUI('communicationwindow')
    communicationWindow.onDestroy = function()
        communicationWindow = nil
    end

    local function box(id)
        return communicationWindow:recursiveGetChildById(id)
    end

    box('checkboxUseIgnoreList'):setChecked(communicationSettings.useIgnoreList)
    box('checkboxUseWhiteList'):setChecked(communicationSettings.useWhiteList)
    box('checkboxIgnorePrivateMessages'):setChecked(communicationSettings.privateMessages)
    box('checkboxIgnoreYelling'):setChecked(communicationSettings.yelling)
    box('checkboxAllowVIPs'):setChecked(communicationSettings.allowVIPs)

    local columns = {
        setupCommunicationColumn('ignore', 'ignoreList', getIgnoredPlayers(),
            communicationSettings.temporaryIgnored),
        setupCommunicationColumn('whitelist', 'whiteList', getWhitelistedPlayers(),
            communicationSettings.temporaryWhitelisted)
    }
    local ignoreList, whiteList = columns[1].list, columns[2].list

    local function save()
        local function collect(list, add, temporary)
            for _, child in ipairs(list:getChildren()) do
                add(child:getText())
                if not child.permanent then
                    temporary[child:getText():lower()] = true
                end
            end
        end

        for _, column in ipairs(columns) do
            column.finish(true, false)
        end

        communicationSettings.ignoredPlayers = {}
        communicationSettings.temporaryIgnored = {}
        collect(ignoreList, addIgnoredPlayer, communicationSettings.temporaryIgnored)
        communicationSettings.whitelistedPlayers = {}
        communicationSettings.temporaryWhitelisted = {}
        collect(whiteList, addWhitelistedPlayer, communicationSettings.temporaryWhitelisted)

        communicationSettings.useIgnoreList = box('checkboxUseIgnoreList'):isChecked()
        communicationSettings.useWhiteList = box('checkboxUseWhiteList'):isChecked()
        communicationSettings.yelling = box('checkboxIgnoreYelling'):isChecked()
        communicationSettings.privateMessages = box('checkboxIgnorePrivateMessages'):isChecked()
        communicationSettings.allowVIPs = box('checkboxAllowVIPs'):isChecked()
        communicationWindow:destroy()
    end

    -- Enter and Escape belong to the row being typed, if there is one
    local function finishTyping(accept)
        for _, column in ipairs(columns) do
            if column.isTyping() then
                column.finish(accept, true)
                return true
            end
        end
        return false
    end

    box('buttonSave').onClick = save
    communicationWindow.onEnter = function()
        if not finishTyping(true) then
            save()
        end
    end
    communicationWindow.onEscape = function()
        if not finishTyping(false) then
            communicationWindow:destroy()
        end
    end
    box('buttonCancel').onClick = function()
        communicationWindow:destroy()
    end
end

-- client.exe 15.40, the options of a new character: Help, World Chat and English Chat, and the Loot channel
local FIRST_CHANNELS = { 7, 3, 4 }

function consoleController:onGameStart()
    consoleTabBar:selectTab(defaultTab)

    local active = g_game.canExivaOptions()
    local widget = consolePanel:getChildById('exivaOption')
    if widget then
        -- chat_open_exiva_options_tooltip / chat_open_exiva_options_disabled_tooltip (client.en.qm 15.40)
        widget:setTooltip(active and tr('Select characters that can Exiva you') or
            tr('Exiva Options are only available on Optional PvP game worlds'))
        widget:setEnabled(active)
        widget:setIcon(active and '/images/ui/icon-exiva' or '/images/ui/icon-exiva-disabled')
        widget.onClick = function()
            requestExivaOptions()
        end
    end

    -- Update chat mode when game comes online to ensure proper key binding
    updateChatMode()

    -- open last channels
    local lastChannelsOpen = g_settings.getNode('lastChannelsOpen')
    if lastChannelsOpen then
        local savedChannels = lastChannelsOpen[g_game.getCharacterName()]
        if savedChannels then
            for channelName, channelId in pairs(savedChannels) do
                channelId = tonumber(channelId)
                if channelId == LOOT_CHANNEL_ID then
                    if not getChannelTab(LOOT_CHANNEL_ID) then
                        addChannel(tr('Loot'), LOOT_CHANNEL_ID)
                    end
                elseif channelId ~= -1 and channelId < 100 then
                    if not table.find(channels, channelId) then
                        g_game.joinChannel(channelId)
                        table.insert(ignoredChannels, channelId)
                    end
                end
            end
        end
    end
    -- the channels open the first time, as in the official client; from then on they follow the saved ones, so
    -- closing one is remembered
    local helpOffered = g_settings.getNode('helpChannelOffered') or {}
    local character = g_game.getCharacterName()
    if not helpOffered[character] then
        helpOffered[character] = true
        g_settings.setNode('helpChannelOffered', helpOffered)
        for _, channelId in ipairs(FIRST_CHANNELS) do
            if not channels[channelId] and not table.contains(ignoredChannels, channelId) then
                g_game.joinChannel(channelId)
                table.insert(ignoredChannels, channelId)
            end
        end
        if not getChannelTab(LOOT_CHANNEL_ID) then
            addChannel(tr('Loot'), LOOT_CHANNEL_ID)
        end
    end
    scheduleEvent(function()
        ignoredChannels = {}
    end, 3000)
end

function consoleController:onGameEnd()
    clear()
    self:closeWindowExiva()
end

function onChannelEvent(channelId, name, type)
    local fmt = ChannelEventFormats[type]
    if not fmt or not isShowingJoinLeave() then
        return
    end

    local channel = channels[channelId]
    if channel then
        local tab = getTab(channel)
        if tab then
            addTabText(tr(fmt, name), SpeakTypesSettings.channelEvent, tab)
        end
    end
end

function onTextChange(text)
    local player = g_game.getLocalPlayer()
    local tab = tab or getCurrentTab()
    if tab == defaultTab or tab == serverTab then
        if player then
            player:setTyping(text ~= "")
        end
    else
        player:setTyping(false)
    end
end

function setExtendedView(bool)
    if bool then
        consolePanel:setMarginRight(10)
        consolePanel:setMarginBottom(10)
        consolePanel:getChildById('extendedViewDraggable'):show()
        consolePanel:getChildById('extendedViewHide'):show()
        consolePanel:getChildById('extendedViewHide'):setChecked(not gameBottomPanel:isVisible())
    else
        consolePanel:setMarginRight(0)
        consolePanel:setMarginBottom(0)
        consolePanel:getChildById('extendedViewDraggable'):hide()
        consolePanel:getChildById('extendedViewHide'):hide()
        gameBottomPanel:show(true)
        destroyButtonChat()
    end
    gameBottomPanel:setDraggable(not bool)
end

function extendedViewDraggable(bool)
    gameBottomPanel:setDraggable(not bool)
end

function extendedViewCanSee(bool)
    local consoleTabBar = gameBottomPanel:getChildById('consolePanel'):getChildById('consoleTabBar')
    local consoleBuffer = consoleTabBar:getCurrentTab().tabPanel:getChildById('consoleBuffer')

    local children = gameBottomPanel:getChildren()
    if bool then
        for _, child in pairs(children) do
            child:setVisible(false)
        end
        consoleBuffer:setVisible(true)
        gameBottomPanel:setPhantom(true)
        gameBottomPanel:setVisible(true)
        gameBottomPanel:getChildById('consolePanel'):setVisible(true)
        for _, child in pairs(gameBottomPanel:getChildById('consolePanel'):getChildren()) do
            if child:getId() == "consoleContentPanel" then
                child:disable()
                child:setVisible(true)
                child.tabPanel.consoleScrollBar:setVisible(false)
            else
                child:setVisible(false)
            end
        end
        consoleTabBar:getCurrentTab().tabPanel:getChildById('consoleBuffer'):setImageSource("")
        gameBottomPanel:setImageSource("")
    else
        for _, child in pairs(gameBottomPanel:getChildById('consolePanel'):getChildren()) do
            if child:getId() == "consoleContentPanel" then
                child:enable()
                child:setVisible(false)
            end
        end
    end
end

function returnChat()
    local consoleTabBar = gameBottomPanel:getChildById('consolePanel'):getChildById('consoleTabBar')
    local consoleBuffer = consoleTabBar:getCurrentTab().tabPanel:getChildById('consoleBuffer')

    local children = gameBottomPanel:getChildren()
    for _, child in pairs(children) do
        if child:getId() == "cooldownWindow" then
            child:setVisible(modules.client_options.getOption('showSpellGroupCooldowns'))
        else
            child:setVisible(true)
        end
    end
    gameBottomPanel:getChildById('consolePanel'):setVisible(true)
    for _, child in pairs(gameBottomPanel:getChildById('consolePanel'):getChildren()) do
        child:setVisible(true)
    end
    consoleTabBar:getCurrentTab().tabPanel:getChildById('consoleBuffer'):setImageSource(
        "/images/ui/3pixel-frame-borderimage")
    gameBottomPanel:setImageSource("/images/ui/background-dark")
    gameBottomPanel:setPhantom(false)
end

function extendedViewHide(bool)
    if bool then
        gameBottomPanel:hide()
        createButtonChat()
        extendedViewCanSee(extendedViewButtonShowAlphaChat:isOn())
    else
        consolePanel:getChildById('extendedViewHide'):setChecked(false)
        gameBottomPanel:show(true)
        extendedViewCanSee(false)
        returnChat()
        if extendedViewButtonShowAlphaChat then
            extendedViewButtonShowAlphaChat:setOn(false)
        end
        destroyButtonChat()
    end
end

function createButtonChat()
    if extendedViewButtonToggleChat then
        return
    end
    local mapPanel = modules.game_interface.getMapPanel()
    local stringNameMobileOrPc = g_platform.isMobile() and "GameAction" or "MainToggleButton"
    extendedViewButtonToggleChat = g_ui.createWidget(stringNameMobileOrPc, mapPanel)
    extendedViewButtonToggleChat:setId("test")
    local hightMobileWidget = 0
    if g_platform.isMobile() then
        hightMobileWidget = modules.game_joystick.getPanel():getHeight()
        extendedViewButtonToggleChat.image:setImageSource("/images/game/mobile/chat")
        extendedViewButtonToggleChat:addAnchor(AnchorRight, "parent", AnchorRight)
        extendedViewButtonToggleChat:setMarginBottom(hightMobileWidget)
        extendedViewButtonToggleChat:setMarginRight(15)
        extendedViewButtonToggleChat:setMarginBottom(hightMobileWidget)
        extendedViewButtonToggleChat:setSize("60 60")
    else
        extendedViewButtonToggleChat:setIcon("/images/game/npcicons/icon_chat")
        extendedViewButtonToggleChat:setMarginBottom(10)
        extendedViewButtonToggleChat:setSize("30 23")
        extendedViewButtonToggleChat:addAnchor(AnchorLeft, "parent", AnchorLeft)
    end
    extendedViewButtonToggleChat:addAnchor(AnchorBottom, "parent", AnchorBottom)
    extendedViewButtonToggleChat.onClick = function(a, b)
        extendedViewHide(modules.game_interface.currentViewMode ~= 2)
    end
    extendedViewButtonShowAlphaChat = g_ui.createWidget(stringNameMobileOrPc, mapPanel)
    extendedViewButtonShowAlphaChat:setIcon("/images/game/npcicons/icon_chat")
    extendedViewButtonShowAlphaChat:addAnchor(AnchorBottom, "parent", AnchorBottom)
    if g_platform.isMobile() then
        extendedViewButtonShowAlphaChat:setMarginBottom(hightMobileWidget)
        extendedViewButtonShowAlphaChat:setSize("60 60")
        extendedViewButtonShowAlphaChat:addAnchor(AnchorRight, "test", AnchorLeft)
    else
        extendedViewButtonShowAlphaChat:setSize("30 23")
        extendedViewButtonShowAlphaChat:addAnchor(AnchorLeft, "test", AnchorRight)
        extendedViewButtonShowAlphaChat:setMarginBottom(10)
    end
    extendedViewButtonShowAlphaChat:setMarginLeft(5)
    extendedViewButtonShowAlphaChat.onClick = function(a, b)
        if extendedViewButtonShowAlphaChat:isOn() then
            extendedViewButtonShowAlphaChat:setOn(false)
        else
            extendedViewButtonShowAlphaChat:setOn(true)
        end
        extendedViewCanSee(extendedViewButtonShowAlphaChat:isOn())
    end
end

function destroyButtonChat()
    if extendedViewButtonToggleChat and not extendedViewButtonToggleChat:isDestroyed() then
        extendedViewButtonToggleChat:destroy()
        extendedViewButtonToggleChat = nil
    end
    if extendedViewButtonShowAlphaChat and not extendedViewButtonShowAlphaChat:isDestroyed() then
        extendedViewButtonShowAlphaChat:destroy()
        extendedViewButtonShowAlphaChat = nil
    end
end

function activateReadOnlyMode(channelName)
    activeactiveReadOnlyTabName = channelName
    readOnlyButton:setText(activeactiveReadOnlyTabName)
    if activeactiveReadOnlyTabName:len() > 13 then
        readOnlyButton:setWidth(readOnlyButton:getTextSize().width + 10)
    else
        readOnlyButton:setWidth(readOnlyButton.tabWidth)
    end
    copyMessagesToReadOnlyPanel(channelName)
    local tab = consoleTabBar:getTab(channelName)
    if tab then
        if tab.newMessageEvent then
            removeEvent(tab.newMessageEvent)
            tab.newMessageEvent = nil
        end
        if tab.isOnRedMessage then
            tab:setColor(tabCaptionColor(consoleTabBar:getCurrentTab() == tab and 'Current' or 'Idle'))
            tab.isOnRedMessage = false
        end
        updateNavigationHighlight()
    end
    if not readOnlyModeEnabled then
        toggleReadOnlyMode()
    end
end

-- The menu of the read-only tab: the one of its channel, or the channels it may show
function onReadOnlyMouseClick(mousePos)
    if readOnlyModeEnabled and activeactiveReadOnlyTabName ~= "" then
        local sourceTab = consoleTabBar:getTab(activeactiveReadOnlyTabName)
        if sourceTab then
            processChannelTabMenu(sourceTab, mousePos, MouseRightButton)
            return
        end
    end
    local menu = g_ui.createWidget('StatusBarMenu')
    menu:setGameMenu(true)
    for _, tab in ipairs(consoleTabBar:getTabs()) do
        local tabName = tab:getText()
        menu:addOption(tr('Show %s', tabName), function()
            activateReadOnlyMode(tabName)
        end)
    end
    fitMessageMenu(menu)
    menu:display(mousePos)
end

-- A line of the read-only tab: selected, copied and with the menu of any other
function addReadOnlyLine(tab, line, speaktype, creatureName, statement)
    local buffer = readOnlyPanel:getChildById('panel')
    local label = createLine(buffer, line, speaktype, creatureName)
    label.statement = statement
    bindMessageLabel(label, buffer, tab, creatureName)
    if buffer:getChildCount() > MAX_LINES then
        clearSelection(buffer)
        buffer:getFirstChild():destroy()
    end
end

function closeReadOnlyOf(tab)
    if readOnlyModeEnabled and activeactiveReadOnlyTabName == tab:getText() then
        clearReadOnlyTab()
        toggleReadOnlyMode()
    end
end

function copyMessagesToReadOnlyPanel(channelName)
    local sourceTab = consoleTabBar:getTab(channelName)
    if not sourceTab then
        return
    end
    local readOnlyBuffer = readOnlyPanel:getChildById('panel')
    clearSelection(readOnlyBuffer)
    for _, child in pairs(readOnlyBuffer:getChildren()) do
        if child then
            child:destroy()
            child = nil
        end
    end
    for _, label in ipairs(consoleTabBar:getTabPanel(sourceTab):getChildById('consoleBuffer'):getChildren()) do
        addReadOnlyLine(sourceTab, label.line, label.speaktype, label.name, label.statement)
    end
end

function clearReadOnlyTab()
    for _, child in pairs(readOnlyPanel:getChildById('panel'):getChildren()) do
        if child then
            child:destroy()
            child = nil
        end
    end
    readOnlyButton:setIcon("")
    activeactiveReadOnlyTabName = ""
end

-- The line between the two halves, dragged with the mouse; each keeps at least 100 px (Chat.qml, chatOutputSplitView)
local READ_ONLY_MIN_WIDTH = 100
local READ_ONLY_RIGHT_MARGIN = 6

function limitReadOnlySplitter(margin)
    local room = consolePanel:getWidth() - READ_ONLY_MIN_WIDTH - readOnlySplitter:getWidth()
    return math.max(READ_ONLY_MIN_WIDTH + READ_ONLY_RIGHT_MARGIN, math.min(margin, room))
end

local function centerReadOnlySplitter()
    readOnlySplitter:setMarginRight(limitReadOnlySplitter(
        math.floor((consolePanel:getWidth() - readOnlySplitter:getWidth()) / 2)))
end

-- the chat changed its size: the halves stay equal until the line is dragged
function onReadOnlyResize()
    if not readOnlyModeEnabled or not readOnlySplitter then
        return
    end
    if readOnlySplitter.dragged then
        readOnlySplitter:setMarginRight(limitReadOnlySplitter(readOnlySplitter:getMarginRight()))
    else
        centerReadOnlySplitter()
    end
end

function toggleReadOnlyMode()
    consoleContentPanel:removeAnchor(AnchorRight)
    if readOnlyModeEnabled then
        consoleContentPanel:addAnchor(AnchorRight, "parent", AnchorRight)
        consoleContentPanel:setMarginRight(2)
        readOnlyPanel:hide()
        readOnlySplitter:hide()
        readOnlyButton:setText("")
        readOnlyButton:setIcon("/images/game/console/readOnly")
        readOnlyButton:setImageSource("")
        activeactiveReadOnlyTabName = ""
        readOnlyButton:setWidth(readOnlyButton.tabWidth)
    else
        consoleContentPanel:addAnchor(AnchorRight, "readOnlySplitter", AnchorLeft)
        consoleContentPanel:setMarginRight(0)
        readOnlySplitter.dragged = false
        centerReadOnlySplitter()
        readOnlyPanel:show()
        readOnlySplitter:show()
        readOnlyButton:removeAnchor(AnchorLeft)
        readOnlyButton:setIcon("")
        readOnlyButton:setImageSource("/images/ui/console-tab-active")
    end
    readOnlyModeEnabled = not readOnlyModeEnabled
end

function saveChannelMessages(tab, worldName, characterName, channelName)
    local tabPanel = consoleTabBar:getTabPanel(tab)
    local consoleBuffer = tabPanel:getChildById('consoleBuffer')
    local messageLines = {}
    for _, label in pairs(consoleBuffer:getChildren()) do
        table.insert(messageLines, label:getText())
    end
    local fileName = worldName .. ' - ' .. characterName .. ' - ' .. channelName .. '.txt'
    local filePath = '/' .. fileName
    table.insert(messageLines, 1, '\n' .. tr('Channel %s saved %s', channelName, os.date('%a %b %d %H:%M:%S %Y')))
    if g_resources.fileExists(filePath) then
        local existingContent = protectedcall(g_resources.readFileContents, filePath) or ''
        table.insert(messageLines, 1, existingContent)
    end
    g_resources.writeFileContents(filePath, table.concat(messageLines, '\n'))
    modules.game_textmessage.displayLocalMessage(tr("Channel %s appended to '%s'.", channelName, fileName))
end

function clearTabByName(tabName)
    local tab = getTab(tabName)
    if tab then
        local panel = consoleTabBar:getTabPanel(tab)
        local consoleBuffer = panel:getChildById('consoleBuffer')
        consoleBuffer:destroyChildren()
    end
end

function getConsole()
    return consoleTextEdit
end

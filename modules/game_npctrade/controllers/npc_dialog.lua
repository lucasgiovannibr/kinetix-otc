local NPC_DIALOG_HEADER_COLOR = "white"

-- Same line format as the console (and the official NPC channel the dialog shows): optional
-- "HH:MM " or "HH:MM:SS " (Show Timestamps), then "Name: text" or "Name [level]: text" (Show Levels). The line is
-- kept in the label, so the options also change what is already written (refreshNpcDialogLines).
local function writeDialogLine(label, entry)
    local console = modules.game_console
    local text = console.composeLine(entry.line)
    if entry.clickable then
        label.coloredData = console.getHighlightedText(text, entry.color)
        label:setColoredText(label.coloredData)
    else
        label:setText(text)
    end
    label:setColor(entry.color)
end

-- NpcDialogLabel (styles/npcdialog.otui) inherits ConsoleLabel from game_console, so it is imported
-- on first use, when the console styles are surely loaded
local dialogStyleLoaded = false
-- The dialog shows the NPC channel, whose backlog is CHAT/maxChatBacklogLength in client.exe 15.40 (read in
-- FUN_14022e060 with default 1000, minimum 5): the oldest lines go past 1000.
local DIALOG_BACKLOG_MAX = 1000
local dialogLabelCount = 0
local NPC_LINE_INTERVAL = 300
local function createDialogLabel(consoleBuffer, entry)
    if not dialogStyleLoaded then
        g_ui.importStyle('/game_npctrade/styles/npcdialog')
        dialogStyleLoaded = true
    end
    local label = g_ui.createWidget('NpcDialogLabel', consoleBuffer)
    dialogLabelCount = dialogLabelCount + 1
    label:setId("consoleLabel" .. dialogLabelCount)
    while consoleBuffer:getChildCount() > DIALOG_BACKLOG_MAX do
        consoleBuffer:getFirstChild():destroy()
    end

    label.entry = entry
    writeDialogLine(label, entry)

    if entry.name then
        label.name = entry.name
    end

    -- right-click menu (Copy, Select all, Copy Message, Copy Name) and mouse selection, like the
    -- chat lines of the console (the official dialog shows a ChatOutput)
    local console = modules.game_console
    if console and console.bindMessageLabel then
        consoleBuffer.dialogTab = consoleBuffer.dialogTab or {
            npcChat = true,
            tabPanel = { getChildById = function() return consoleBuffer end }
        }
        console.bindMessageLabel(label, consoleBuffer, consoleBuffer.dialogTab, entry.name)
    end

    if entry.clickable and not label:hasEventListener(EVENT_TEXT_CLICK) then
        label:setEventListener(EVENT_TEXT_CLICK)
        connect(label, {
            onTextClick = function(w, t)
                controllerNpcTrader:onConsoleTextClicked(w, t)
            end
        })
    end

    return label
end

-- "Talking to %1" (npc_dialog_talking_to) with all the talk partners (official print: "Talking to Benjamin and
-- Desmond Cheers"). client.exe 15.40: TChatStorage keeps the 0x1C id list and emits npcTalkPartnersChanged only
-- when the ids differ (FUN_14026ec10, memcmp); the dialog's onNpcTalkPartnersChanged (FUN_14044e7e0) then writes
-- the line with the whole variant of the names (FUN_14044f490). So it comes with the 0x1C, not with the next NPC
-- answer, and the same list does not repeat it. It also goes to the NPCs tab history.
function controllerNpcTrader:writeTalkingTo(consoleBuffer)
    local partners = self.creatureName
    local ids = table.concat(self.talkPartnerIds or {}, ",")
    if not consoleBuffer or not partners or partners == "" or self.talkingToIds == ids then
        return
    end
    self.talkingToIds = ids
    local console = modules.game_console
    createDialogLabel(consoleBuffer, {
        line = console.addNpcTalkingTo(partners),
        color = NPC_DIALOG_HEADER_COLOR
    })
end

function controllerNpcTrader:onConsoleTextClicked(widget, text)
    if type(widget) == "string" and not text then
        text = widget
        widget = nil
    end

    if not text or text == "" then
        return false
    end
    -- the server drops a line that comes less than 250 ms after the last one: without this the dialog
    -- would show a line the NPC never got (the margin covers packets that arrive closer together)
    local now = g_clock.millis()
    if self.lastNpcLineAt and now - self.lastNpcLineAt < NPC_LINE_INTERVAL then
        return false
    end
    self.lastNpcLineAt = now

    -- sendNpcMessage talks to the NPC, keeps the line in the NPC history and writes it here
    -- (onNpcTalk); the NPCs tab does not need to be open
    modules.game_console.sendNpcMessage(text)
    -- "bye" only goes to the NPC, like the official sendKeyword: the server ends the
    -- conversation and closes the window with 0x1C
    return true
end

function controllerNpcTrader:cloneConsoleMessages()
    local consoleBuffer = self:findWidget("#consoleBuffer")

    if consoleBuffer then
        consoleBuffer:destroyChildren()
        self.talkingToIds = nil
    end
end

-- ==============================================================================================
-- Geometry (official NpcDialog.qml). The root is transparent; the frame starts OUTFIT_OVERFLOW px
-- lower so the outfit can stick out above it. All positions below are frame coordinates.
-- ==============================================================================================
local SETTINGS_KEY = 'npcDialog'
local INPUT_HEIGHT = 16
local CHAT_BUTTON_WIDTH = 64
local KEYWORD_BUTTON_SIZE = 35
local MARGIN_RELATED = 5
local MARGIN_UNRELATED = 10
local SEPARATOR_WIDTH = 2
local FLAG_TEXT_LEFT = 87
local FLAG_TEXT_RIGHT = 12
local FLAG_MIN_TEXT_WIDTH = 70 -- "short flags look not nice" (TibiaDialog.qml)
-- The official print shows the whole flag image (186 px) with one short name ("Quentin"), not 87 + 70 + 12 = 169.
-- TibiaDialog.qml (client.exe 15.40) only sets Layout.preferredWidth = 87 + max(70, text) + 12 and no minimum, so
-- the 186 is from the print, not the QML: ASSUMED(15.40).
local FLAG_MIN_WIDTH = 186
local UNFOCUSED_OPACITY = 0.9

function controllerNpcTrader:getMinContentHeight()
    return self.MIN_DIALOG_HEIGHT - self.OUTFIT_OVERFLOW - self.CONTENT_TOP - self.DIALOG_MARGIN
end

function controllerNpcTrader:updateDialogGeometry()
    local margin, top = self.DIALOG_MARGIN, self.CONTENT_TOP
    local base = math.max(self.MIN_CONSOLE_WIDTH, self.baseWidth or self.DEFAULT_CONSOLE_WIDTH)
    local contentHeight = math.max(self:getMinContentHeight(), self.contentHeight or self.DEFAULT_CONTENT_HEIGHT)
    self.baseWidth = base
    self.contentHeight = contentHeight

    self.dialogWidth = base + (self.isTradeOpen and self.TRADE_EXTRA_WIDTH or 0)
    self.widthConsole = self.dialogWidth -- old name, kept for callers
    self.frameHeight = top + contentHeight + margin
    self.rootHeight = self.frameHeight + self.OUTFIT_OVERFLOW

    self.chatWidth = base - 2 * margin
    self.inputTop = top + contentHeight - INPUT_HEIGHT
    self.inputWidth = self.chatWidth - 2 - CHAT_BUTTON_WIDTH
    self.chatButtonLeft = margin + self.chatWidth - CHAT_BUTTON_WIDTH
    -- NpcDialog.qml (client.exe 15.40): the Item around the keyword row has
    -- preferredHeight: talkButtonLayout.height; a RowLayout without children is 0 high, so with no
    -- buttons the row collapses and the chat grows. The 5 px spacings of the column stay.
    local rowHeight = (self.buttons and #self.buttons > 0) and KEYWORD_BUTTON_SIZE or 0
    self.buttonsTop = self.inputTop - MARGIN_RELATED - rowHeight
    self.chatHeight = self.buttonsTop - MARGIN_RELATED - top
    self.tradeSeparatorLeft = margin + self.chatWidth + MARGIN_UNRELATED
    self.tradeLeft = self.tradeSeparatorLeft + SEPARATOR_WIDTH + MARGIN_UNRELATED

    -- NpcTrade.qml: top 34, spacing 5, list (fills), spacing 5, bottom (search 20 + 2 when
    -- shown, then 59: slider, Amount, Price, Gold | item 34 + 5 + button 20). Measured on the
    -- official print: the Buy button ends on the same line as the chat entry.
    local searchHeight = self.showSearchField and 22 or 0
    self.tradeListHeight = contentHeight - 34 - 5 - 5 - 59 - searchHeight
    self.tradeBottomTop = 34 + 5 + self.tradeListHeight + 5
    self.tradeAmountTop = self.tradeBottomTop + searchHeight
end

-- Flag caption width (TibiaDialog.qml): 87 + max(70, width of the first variant) + 12, never wider than the
-- dialog; the text shows the first variant that fits in the flag minus 87 + 12 (Qt multi-length string).
function controllerNpcTrader:updateFlagWidth()
    local textWidth = FLAG_MIN_TEXT_WIDTH
    local title = self:findWidget("#talkPartnerNames")
    local variants = self.talkPartnerVariants
    if not variants or #variants == 0 then
        variants = { self.creatureName or (title and title:getText()) or "" }
    end
    local font = title and title:getFont() or nil
    textWidth = math.max(textWidth, self:measureTextWidth(variants[1], font))
    local width = math.max(FLAG_MIN_WIDTH, FLAG_TEXT_LEFT + textWidth + FLAG_TEXT_RIGHT)
    self.flagWidth = math.min(width, self.dialogWidth or self.DEFAULT_CONSOLE_WIDTH)
    local available = self.flagWidth - FLAG_TEXT_LEFT - FLAG_TEXT_RIGHT
    local shown = variants[#variants]
    for _, variant in ipairs(variants) do
        if self:measureTextWidth(variant, font) <= available then
            shown = variant
            break
        end
    end
    self.talkPartnerTitle = shown
    if title and title:getText() ~= shown then
        title:setText(shown)
    end
end

-- remembersPosition: true. Position and size (without the trade addon) are kept between sessions.
function controllerNpcTrader:loadDialogSettings()
    local node = g_settings.getNode(SETTINGS_KEY) or {}
    self.baseWidth = tonumber(node.width) or self.DEFAULT_CONSOLE_WIDTH
    self.contentHeight = tonumber(node.height) or self.DEFAULT_CONTENT_HEIGHT
    self.savedPosition = nil
    if tonumber(node.x) and tonumber(node.y) then
        self.savedPosition = { x = tonumber(node.x), y = tonumber(node.y) }
    end
end

-- Only a place the player chose is saved (lockedPosition: dragged or restored); the centre the HTML
-- layout gives the window by itself is never written over it.
function controllerNpcTrader:saveDialogSettings()
    local node = { width = self.baseWidth, height = self.contentHeight }
    local pos = self.lockedPosition or self.savedPosition
    if pos then
        node.x, node.y = pos.x, pos.y
    end
    g_settings.setNode(SETTINGS_KEY, node)
end

-- Puts the window on lockedPosition. The HTML engine applies the placement in a task queue that runs after
-- the window was moved: with placement="center" the window showed for a moment in the centre. So the place
-- becomes the placement itself (top left corner plus margins) and the late task finds the same position.
function controllerNpcTrader:moveToLockedPosition()
    local window = self.ui
    local pos = self.lockedPosition
    if not window or window:isDestroyed() or not pos then
        return
    end
    window:breakAnchors()
    window:setPosition(pos)
    window:bindRectToParent()
    -- a smaller screen may have pushed it inside: that is its place now
    local now = window:getPosition()
    if now.x ~= pos.x or now.y ~= pos.y then
        self.lockedPosition = { x = now.x, y = now.y }
    end
    local parent = window:getParent()
    local area = parent and parent:getPaddingRect()
    if area then
        window:setMarginLeft(now.x - area.x)
        window:setMarginTop(now.y - area.y)
        window:setPlacement("top-left")
    end
end

function controllerNpcTrader:watchLockedPosition()
    local window = self.ui
    if not window then
        return
    end
    window.onGeometryChange = function(widget)
        local pos = self.lockedPosition
        if not pos or self.draggingDialog or widget ~= self.ui then
            return
        end
        local moved = widget:getPosition()
        if moved.x ~= pos.x or moved.y ~= pos.y then
            -- not inside the layout pass that moved it
            addEvent(function()
                if widget == self.ui and not widget:isDestroyed() and not self.draggingDialog then
                    local now = widget:getPosition()
                    if now.x ~= pos.x or now.y ~= pos.y then
                        self:moveToLockedPosition()
                    end
                end
            end)
        end
    end
end

-- the drop of a drag: this is the player's place
function controllerNpcTrader:onDialogDropped()
    self.draggingDialog = false
    if self.ui then
        local pos = self.ui:getPosition()
        self.lockedPosition = { x = pos.x, y = pos.y }
        self:moveToLockedPosition()
    end
    self.positionChanged = true
    self:saveDialogSettings()
end

function controllerNpcTrader:applySavedPosition()
    if not self.ui or not self.savedPosition then
        return
    end
    local window = self.ui
    local pos = self.savedPosition
    local parent = window:getParent()
    local area = parent and parent:getRect()
    if area and (pos.x + self.dialogWidth > area.x + area.width or pos.y + self.rootHeight > area.y + area.height) then
        return -- the screen got smaller: stay centred (the saved place is kept for a bigger screen)
    end
    self.positionChanged = true
    self.lockedPosition = { x = pos.x, y = pos.y }
    -- before the first frame; once more after the layout, when the window has its size
    self:moveToLockedPosition()
    addEvent(function()
        if window == self.ui then
            self:moveToLockedPosition()
        end
    end)
end

-- the header (and the transparent strip above it) moves the window
function controllerNpcTrader:setupWindowDragBehavior()
    if not self.ui then
        return
    end
    -- the header strip and the flag (with its title) move the window; the engine only starts a drag on
    -- the deepest widget under the mouse, so the title inside the flag lets the press through
    for _, id in ipairs({ "#dragHandle", "#captionFlag" }) do
        local handle = self:findWidget(id)
        if handle then
            handle:setDraggable(true)
            handle.onDragEnter = function(widget, mousePos)
                self.draggingDialog = true
                return self.ui:onDragEnter(mousePos)
            end
            handle.onDragMove = function(widget, mousePos, mouseMoved)
                self.ui:onDragMove(mousePos, mouseMoved)
                return true
            end
            handle.onDragLeave = function(widget, droppedWidget, mousePos)
                self:onDialogDropped()
                return true
            end
        end
    end
    for _, id in ipairs({ "#titleSlot", "#talkPartnerNames" }) do
        local child = self:findWidget(id)
        if child then
            child:setPhantom(true)
        end
    end
    self.ui.onDragEnter = function(widget, mousePos)
        self.draggingDialog = true
        return UIWindow.onDragEnter(widget, mousePos)
    end
    self.ui.onDragLeave = function(widget, droppedWidget, mousePos)
        self:onDialogDropped()
        return true
    end
    self:watchLockedPosition()

    -- resizeable: true. Bottom right corner, minimum 307 x 350 (see trader_const.lua).
    local resizer = self:findWidget("#resizer")
    if resizer then
        resizer:setDraggable(true)
        resizer.onDragEnter = function(widget, mousePos)
            widget.startMouse = { x = mousePos.x, y = mousePos.y }
            widget.startSize = { width = self.baseWidth, height = self.contentHeight }
            return true
        end
        resizer.onDragMove = function(widget, mousePos)
            if not widget.startMouse then
                return true
            end
            self:resizeDialog(widget.startSize.width + mousePos.x - widget.startMouse.x,
                widget.startSize.height + mousePos.y - widget.startMouse.y)
            return true
        end
        resizer.onDragLeave = function(widget)
            widget.startMouse = nil
            self:saveDialogSettings()
            return true
        end
    end

    -- opacity: hasFocus ? 1.0 : 0.90, the same for the whole window: without the group the chat area, drawn
    -- over the frame, stays almost opaque
    if self.ui.setGroupOpacity then
        self.ui:setGroupOpacity(true)
    end
    self.ui.dialogStack = true -- a dialog like the others: hidden while another one is open
    self.ui.onFocusChange = function(widget, focused)
        if focused then
            widget:raise()
        end
        widget:setOpacity(focused and 1.0 or UNFOCUSED_OPACITY)
        if self.isTradeOpen then
            self:scheduleTradeFocusUpdate() -- the white trade frame follows the window focus
        end
    end
    self.ui:setOpacity(self.ui:isFocused() and 1.0 or UNFOCUSED_OPACITY)
end

-- width without the trade addon, content height
function controllerNpcTrader:resizeDialog(width, contentHeight)
    if self.ui then
        local parent = self.ui:getParent()
        if parent then
            local area = parent:getRect()
            local pos = self.ui:getPosition()
            local extra = self.isTradeOpen and self.TRADE_EXTRA_WIDTH or 0
            width = math.min(width, area.x + area.width - pos.x - extra)
            contentHeight = math.min(contentHeight, area.y + area.height - pos.y - self.rootHeight + self.contentHeight)
        end
    end
    self.baseWidth = math.floor(width)
    self.contentHeight = math.floor(contentHeight)
    self:updateDialogGeometry()
    self:updateFlagWidth()
end

-- Official NpcDialog.qml: the caption is controller.talkPartnerNames. client.exe 15.40 (FUN_14044dc00) builds it
-- as a Qt multi-length string: the variants from the longest to the shortest, joined by U+009C, and the Text
-- shows the first one that fits. With names A, B, C, D (unknown ones become npc_dialog_talk_partner_name_fallback,
-- "Some NPC"): "A, B, C and D", "A, B and others", "A and others", "A..." (connecting_and " and ",
-- npc_dialog_talk_partner_elide_to_others "others", the "..." of the last variant is literal). One name: "A".
local MULTI_NPC_ICON = "/game_npctrade/assets/images/icon-npcdialog-multiplenpcs"
local MULTI_NPC_ICON_SIZE = { width = 57, height = 58 }

local function buildTalkPartnerVariants(names)
    local list = {}
    for i, name in ipairs(names) do
        list[i] = name
    end
    local variants = {}
    local total = #list
    local count = total
    while count > 0 do
        if count == 1 then
            local text = list[1]
            if #variants > 0 then
                text = text .. "..."
            end
            variants[#variants + 1] = text
            break
        end
        local last = count == total and list[count] or tr("others")
        list[count] = nil
        count = count - 1
        variants[#variants + 1] = table.concat(list, ", ") .. " " .. tr("and") .. " " .. last
    end
    return variants
end
controllerNpcTrader.buildTalkPartnerVariants = buildTalkPartnerVariants

-- Fills the talk partner state from the 0x1C id list (oldest first, active NPC last).
function controllerNpcTrader:setTalkPartners(npcIds)
    npcIds = npcIds or {}
    local names = {}
    for _, npcId in ipairs(npcIds) do
        local creature = g_map.getCreatureById(npcId)
        names[#names + 1] = creature and creature:getName() or tr("Some NPC")
    end

    -- the server builds the buttons from the LAST id, the NPC the player greeted last
    local active = #npcIds > 0 and g_map.getCreatureById(npcIds[#npcIds]) or nil
    self.talkPartnerIds = npcIds
    self.isMultiNpcTalk = #npcIds > 1
    self.talkPartnerVariants = buildTalkPartnerVariants(names)
    -- the full list: the flag width and the "Talking to" line use it (FUN_14044f490 takes the first variant)
    self.creatureName = self.talkPartnerVariants[1] or ""
    self.activeNpcName = active and active:getName() or names[#names] or self.creatureName
    -- QML: the outfit is hidden and icon-npcdialog-multiplenpcs shown when isMultiNpcTalk
    if active and not self.isMultiNpcTalk then
        self.outfit = active:getOutfit()
    else
        self.outfit = MULTI_NPC_ICON
    end
end

function controllerNpcTrader:refreshTalkPartnerView()
    self:updateFlagWidth()
    local creatureOutfit = self:findWidget("#creatureOutfit")
    if creatureOutfit then
        if type(self.outfit) == "string" then
            -- npcOutifFallback: natural size (57x58), same right/bottom anchors as the 64x64 outfit
            creatureOutfit:setCreature(nil)
            creatureOutfit:setImageSource(self.outfit)
            creatureOutfit:setImageRect({ x = 64 - MULTI_NPC_ICON_SIZE.width, y = 64 - MULTI_NPC_ICON_SIZE.height,
                width = MULTI_NPC_ICON_SIZE.width, height = MULTI_NPC_ICON_SIZE.height })
        elseif self.outfit then
            creatureOutfit:setImageSource("")
            creatureOutfit:setImageRect({ x = 0, y = 0, width = 0, height = 0 })
            creatureOutfit:setOutfit(self.outfit)
            if creatureOutfit.setCenterBoundingBox then
                creatureOutfit:setCenterBoundingBox(true)
            end
        end
    end
end

-- Opens the dialog, or only refreshes it when it is already open: a new 0x1C (another NPC
-- greets, the buttons change) keeps the conversation text, like the official chat model.
-- npcIds == nil keeps the current partners (trade opened without a 0x1C).
function controllerNpcTrader:initNpcWindow(npcIds, buttons)
    local opening = not self.ui or not self.ui:isVisible()
    if npcIds or opening then
        self:setTalkPartners(npcIds or self.talkPartnerIds)
    end
    self.buttons = buttons or self.buttons or self.buttonsDefault

    if opening then
        self:connectNpcTalkEvent()
        self.isTradeOpen = false
        self.tradeHasFocus = false
        self.positionChanged = false
        self.lockedPosition = nil
        self.draggingDialog = false
        self.inputHistoryIndex = 0
        self:loadDialogSettings()
        self:updateDialogGeometry()
        self.flagWidth = FLAG_MIN_WIDTH
        self.previousChatEnabled = modules.game_console.isChatEnabled()
        self:updateChatButton()
        self:loadHtml('templates/game_npctrader.html')
        self:applySavedPosition()
        self:setupWindowDragBehavior()
        self:cloneConsoleMessages()
        self:setupChatInput()
    else
        self:updateDialogGeometry() -- the keyword row may have gained or lost its buttons
        self:updateChatButton()
    end
    self:refreshTalkPartnerView()
    self:writeTalkingTo(self:findWidget("#consoleBuffer"))
end

function onNpcChatWindow(data)
    if type(data) ~= "table" or type(data.npcIds) ~= "table" or #data.npcIds == 0 then
        return
    end
    controllerNpcTrader:initNpcWindow(data.npcIds, data.buttons)
end

-- When leaving an NPC dialogue the previous chat mode is restored (patch 15.13.6a3f05).
function controllerNpcTrader:restoreChatMode()
    local previous = self.previousChatEnabled
    self.previousChatEnabled = nil
    if previous == nil or not g_game.isOnline() then
        return
    end
    local console = modules.game_console
    if console and console.isChatEnabled() ~= previous then
        console.toggleChat()
    end
end

-- Close button of the window. client.exe 15.40, TNpcDialogController virtual slot 13 (FUN_14044db40):
-- hides the dialog (dialogClosed), sends 0x9E CLOSENPCCHANNEL (opcode only, chat protocol handler
-- signal sendCloseNPCChannel) and then 0x7C CLOSENPCTRADE (TNPCTradeProtocolMessageHandler slot 11),
-- the 0x7C even when no trade is open. ESC does not close the dialog (TibiaDialog consumes it).
-- The Canary answers 0x9E with the NPC's walk-away text; 0x7C without a shop does nothing there.
function controllerNpcTrader:onCloseButtonClick()
    if g_game.isOnline() then
        g_game.closeNpcChannel()
        g_game.closeNpcTrade()
    end
    self:closeNpcDialog()
end

-- ChatInput.qml: Shift+Up / Shift+Down walk the input history; an empty newer entry stores what was
-- being typed. client.exe 15.40: the dialog gets the game window's TChatController (FUN_140237070 receives
-- the same object the chat uses), so the history is the one of the main chat line: here the console's
-- messageHistory. addEntryToChatInputHistory (FUN_1406991b0) skips empty text and a repeat of the newest
-- entry and drops the oldest when full (CHAT/maxChatInputHistoryLength, default 1000).
function controllerNpcTrader:getInputHistory()
    local console = modules.game_console
    if console and type(console.messageHistory) == 'table' then
        return console.messageHistory, console.MAX_HISTORY or 1000
    end
    self.inputHistory = self.inputHistory or {}
    return self.inputHistory, 1000
end

function controllerNpcTrader:addInputHistory(text)
    if not text or text == '' then
        return
    end
    local history, maxEntries = self:getInputHistory()
    if history[#history] ~= text then
        table.insert(history, text)
        while #history > maxEntries do
            table.remove(history, 1)
        end
    end
    self.inputHistoryIndex = 0
end

function controllerNpcTrader:navigateInputHistory(step)
    local input = self:findWidget(".inputConsole")
    local history = self:getInputHistory()
    if not input or not input:isEditable() then
        return
    end
    local index = math.min(math.max((self.inputHistoryIndex or 0) + step, 0), #history)
    if step < 0 and index == 0 and (self.inputHistoryIndex or 0) == 0 then
        self:addInputHistory(input:getText()) -- newer than the newest: keep the typed text
    end
    self.inputHistoryIndex = index
    local text = index > 0 and history[#history - index + 1] or ''
    input:setText(text)
    input:setCursorPos(#text)
end

function controllerNpcTrader:setupChatInput()
    local input = self:findWidget(".inputConsole")
    if not input then
        return
    end
    input:setMaxLength(255) -- TibiaStyle.chatInputMaxLength
    input:mergeStyle({ placeholder = tr('Type here to chat') })
    g_keyboard.bindKeyPress('Ctrl+C', function()
        local consoleBuffer = self:findWidget("#consoleBuffer")
        local selection = consoleBuffer and consoleBuffer.selectionText
        if selection and #selection > 0 then
            g_window.setClipboardText(selection)
        elseif input:hasSelection() then
            g_window.setClipboardText(input:getSelection())
        end
    end, self.ui)
    g_keyboard.bindKeyPress('Shift+Up', function() self:navigateInputHistory(1) end, input)
    g_keyboard.bindKeyPress('Shift+Down', function() self:navigateInputHistory(-1) end, input)
    -- a click on the line with the chat off turns the chat on, like the main chat line
    connect(input, {
        onMousePress = function(_, _, mouseButton)
            if mouseButton == MouseLeftButton and not modules.game_console.isChatEnabled() then
                self:toggleChatMode()
            end
        end
    })
    -- the rest of the dialog never takes the focus from the line (keepChatInputFocus)
    for _, id in ipairs({ "#chatSlot", "#consoleBuffer", "#tradeSeparator", "#windowButtons", "#captionFlag",
        "#podium", "#creatureOutfit" }) do
        local block = self:findWidget(id)
        if block then
            block:setFocusable(false)
        end
    end
    self:updateChatButton()
    self:focusChatInput() -- initialFocusItem: chatInput
end

-- Focuses the entry line and its parents, as a mouse press does. False with the chat off.
function controllerNpcTrader:focusChatInput()
    local input = self:findWidget(".inputConsole")
    if not input or not input:isEditable() or not input:isVisible() then
        return false
    end
    local widget = input
    while widget and widget ~= self.ui do
        widget:focus()
        widget = widget:getParent()
    end
    return true
end

function controllerNpcTrader:onConsoleKeyPress(event)
    if event.value == KeyEnter then
        local input = controllerNpcTrader:findWidget(".inputConsole")
        if input then
            local text = input:getText()
            if text and #text > 0 then
                -- refused (too soon after the last one): the text stays in the line
                if controllerNpcTrader:onConsoleTextClicked(nil, text) then
                    controllerNpcTrader:addInputHistory(text)
                    input:clearText()
                end
            end
        end
    end
end

function onNpcTalk(name, level, mode, text, channelId, creaturePos)
    if not controllerNpcTrader.ui or not controllerNpcTrader.ui:isVisible() then
        return
    end

    local isNpcFrom = mode == MessageModes.NpcFrom or mode == MessageModes.NpcFromStartBlock
    if not isNpcFrom and mode ~= MessageModes.NpcTo then
        return
    end
    local consoleBuffer = controllerNpcTrader:findWidget("#consoleBuffer")
    if not consoleBuffer then
        return
    end

    local consoleModule = modules.game_console
    local SpeakTypes = consoleModule and consoleModule.SpeakTypes or {}
    local color = SpeakTypes[mode] and SpeakTypes[mode].color or TextColors.lightblue

    if isNpcFrom then
        createDialogLabel(consoleBuffer, {
            line = consoleModule.newLine(text, name, level),
            color = color,
            name = name,
            clickable = true
        })
    else
        -- what the player said: plain text, with the player's level like the console
        local player = g_game.getLocalPlayer()
        createDialogLabel(consoleBuffer, {
            line = consoleModule.newLine(text, name, player and player:getLevel() or level),
            color = color,
            name = g_game.getCharacterName()
        })
    end
end

-- Show Timestamps, Show Seconds or Show Levels changed: rewrites the lines of the open dialog
function refreshNpcDialogLines()
    local consoleBuffer = isNpcDialogOpen() and controllerNpcTrader:findWidget("#consoleBuffer")
    for _, label in ipairs(consoleBuffer and consoleBuffer:getChildren() or {}) do
        if label.entry then
            writeDialogLine(label, label.entry)
        end
    end
end

function isNpcDialogOpen()
    return controllerNpcTrader.ui ~= nil and controllerNpcTrader.ui:isVisible()
end

-- Text hotkey without auto send: the text waits in the dialog's entry line.
function setNpcDialogInputText(text)
    local input = controllerNpcTrader:findWidget(".inputConsole")
    if not input then
        return
    end
    input:setText(text)
    input:setCursorPos(#text)
    controllerNpcTrader:focusChatInput()
end

-- Same states as the console button: "Chat On", "Chat On*" (chat opened for one message, it goes
-- back to WASD after sending) and "Chat Off".
function controllerNpcTrader:getChatModeText()
    local console = modules.game_console
    local button = console and console.consoleToggleChat
    if button and button.getText and button:getText() ~= '' then
        return button:getText()
    end
    return console.isChatEnabled() and tr('Chat On') or tr('Chat Off')
end

function controllerNpcTrader:updateChatButton()
    local isChatEnabled = modules.game_console.isChatEnabled()
    self.chatMode = self:getChatModeText()
    local inputConsole = self:findWidget(".inputConsole")
    if inputConsole then
        -- editable and not enabled: a disabled widget gets no mouse press
        inputConsole:setEditable(isChatEnabled)
        inputConsole:setCursorVisible(isChatEnabled)
        inputConsole:setFocusable(isChatEnabled)
        if not isChatEnabled and inputConsole:isFocused() then
            inputConsole:getParent():focusChild(nil, ActiveFocusReason)
        end
    end
end

-- called by game_console.switchChat: keep the entry line in step and, with the chat on, typing
-- goes to the dialog (keepChatInputFocus), not to the console line
function onChatModeChanged(enabled)
    if not isNpcDialogOpen() then
        return
    end
    controllerNpcTrader:updateChatButton()
    if enabled then
        controllerNpcTrader:focusChatInput()
    end
end

function controllerNpcTrader:toggleChatMode()
    modules.game_console.toggleChat()
    self:updateChatButton()
end

-- initial values for the HTML bindings (scripts load after the constants)
controllerNpcTrader:updateDialogGeometry()
controllerNpcTrader.flagWidth = FLAG_MIN_WIDTH

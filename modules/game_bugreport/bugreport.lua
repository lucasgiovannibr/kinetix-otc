-- TODO: find another hotkey for this. Ctrl+Z will be reserved to undo on textedits.
HOTKEY = 'Ctrl+Z'

-- "Reporting": bug reports by category. A map report carries a position: the one given by
-- "Report Coordinate", or the player's own.

local CLIENT_BUG_REPORT = 230
local SERVER_BUG_REPORTS_ALLOWED = 0x1A -- u8: 0 allowed, or why not (client.exe 140350d40)
local BUG_CATEGORY_MAP = 0
local BUG_CATEGORY_TYPO = 1
local MAX_BUG_LENGTH = 1024 -- BugReportDialog.qml: maximumLength 1024

-- BugReportType_t of Canary
local CATEGORIES = {
    { text = 'Map', value = 0 },
    { text = 'Typo', value = 1 },
    { text = 'Technical', value = 2 },
    { text = 'Other', value = 3 },
}

local REASON_NOT_SET = 'Bug reports are temporary not available.'
local NOT_ALLOWED_REASONS = {
    'Your participation to the bug reporting system has been revoked.',
    'You need to have at least 30 Loyalty Points to be able to send bug reports.',
    'You are not allowed to send more bug reports today.'
}

bugReportWindow = nil
local notAllowedReason = REASON_NOT_SET -- nil: allowed
local category = BUG_CATEGORY_MAP
local reportPosition = nil
local reportMessage = nil -- { speaker, text } of the "Report Message" of the chat

local function input()
    return bugReportWindow:recursiveGetChildById('comment'):getChildById('input')
end

local function updateSendButton()
    bugReportWindow:getChildById('send'):setEnabled(not notAllowedReason and input():getText():trim() ~= '')
end

local function updateAllowed()
    local help = bugReportWindow:getChildById('notAllowedHelp')
    bugReportWindow:getChildById('notAllowed'):setVisible(notAllowedReason ~= nil)
    help:setVisible(notAllowedReason ~= nil)
    help:setTooltip(notAllowedReason and tr(notAllowedReason) or '')
    updateSendButton()
end

local function onBugReportsAllowed(_, msg)
    local code = msg:getU8()
    notAllowedReason = code ~= 0 and (NOT_ALLOWED_REASONS[code] or REASON_NOT_SET) or nil
    updateAllowed()
end

function init()
    g_ui.importStyle('report')

    bugReportWindow = g_ui.createWidget('BugReportWindow', rootWidget)
    bugReportWindow:hide()

    input():setMaxLength(MAX_BUG_LENGTH)
    input().onTextChange = updateSendButton
    bugReportWindow:getChildById('send').onClick = doReport
    bugReportWindow:getChildById('cancel').onClick = function() bugReportWindow:hide() end

    connect(g_game, { onGameEnd = onGameEnd, onTextForReport = onTextForReport })
    ProtocolGame.unregisterOpcode(SERVER_BUG_REPORTS_ALLOWED)
    ProtocolGame.registerOpcode(SERVER_BUG_REPORTS_ALLOWED, onBugReportsAllowed)
    updateAllowed()

    Keybind.new("Dialogs", "Open Bugreport", HOTKEY, "")
    Keybind.bind("Dialogs", "Open Bugreport", {
      {
        type = KEY_DOWN,
        callback = show,
      }
    }, modules.game_interface.getRootPanel())
end

function terminate()
    disconnect(g_game, { onGameEnd = onGameEnd, onTextForReport = onTextForReport })
    ProtocolGame.unregisterOpcode(SERVER_BUG_REPORTS_ALLOWED)
    Keybind.delete("Dialogs", "Open Bugreport")
    closeRuleReport()
    bugReportWindow:destroy()
end

-- 0x81 TEXTFORREPORT: the server answered the "Report Text" of the item menu
function onTextForReport(textId, text, author)
    showTextReport(author, text, textId)
end

function onGameEnd()
    closeRuleReport()
    resetReportWait()
    bugReportWindow:hide()
    notAllowedReason = REASON_NOT_SET -- the next login says it again
end

-- written here (there is no C++ sender). 0xE6 BUGREPORT, 15.40 (client.exe 1406865a0): u8 category, string16 text; category 0 (Map): position;
-- category 1 (Typo): string16, string16
function doReport()
    local protocol = g_game.getProtocolGame()
    local comment = input():getText():trim()
    if not protocol or comment == '' or notAllowedReason then
        return
    end


    local msg = OutputMessage.create()
    msg:addU8(CLIENT_BUG_REPORT)
    msg:addU8(category)
    msg:addString(comment)
    if category == BUG_CATEGORY_MAP then
        local position = reportPosition or g_game.getLocalPlayer():getPosition()
        msg:addU16(position.x)
        msg:addU16(position.y)
        msg:addU8(position.z)
    elseif category == BUG_CATEGORY_TYPO then
        -- "Report Message" of the chat fills them; a report opened by its own window sends both empty.
        -- ASSUMED(15.40): the speaker comes first, then the message
        msg:addString(reportMessage and reportMessage.speaker or '')
        msg:addString(reportMessage and reportMessage.text or '')
    end
    protocol:send(msg)
    bugReportWindow:hide()
end

-- "Report Message" of the chat: the Typo category, with who said it and the message
function showTypoReport(speaker, text)
    show(nil, { speaker = speaker, text = text })
end

function show(position, message)
    if not g_game.isOnline() then
        return
    end

    -- the hotkey passes its own arguments, only a map position counts
    reportPosition = type(position) == 'table' and position.z and position or nil
    reportMessage = type(message) == 'table' and message.text and message or nil
    category = reportMessage and BUG_CATEGORY_TYPO or BUG_CATEGORY_MAP
    fillReportList(bugReportWindow:getChildById('categories'), CATEGORIES, category, function(value)
        category = value
    end)

    input():setText('')
    updateAllowed()
    bugReportWindow:show()
    bugReportWindow:raise()
    bugReportWindow:focus()
    input():focus()
end

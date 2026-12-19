-- TODO: find another hotkey for this. Ctrl+Z will be reserved to undo on textedits.
HOTKEY = 'Ctrl+Z'

-- "Reporting": bug reports by category. A map report carries a position: the one given by
-- "Report Coordinate", or the player's own.

local CLIENT_BUG_REPORT = 230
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

bugReportWindow = nil
local category = BUG_CATEGORY_MAP
local reportPosition = nil

local function input()
    return bugReportWindow:recursiveGetChildById('comment'):getChildById('input')
end

local function updateSendButton()
    bugReportWindow:getChildById('send'):setEnabled(input():getText():trim() ~= '')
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
end

-- written here (there is no C++ sender). 0xE6 BUGREPORT, 15.40 (client.exe 1406865a0): u8 category, string16 text; category 0 (Map): position;
-- category 1 (Typo): string16, string16
function doReport()
    local protocol = g_game.getProtocolGame()
    local comment = input():getText():trim()
    if not protocol or comment == '' then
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
        -- ASSUMED(15.40): the wrong text and its correction; BugReportDialog.qml has no fields for them, so
        -- both go empty (the text of the report is in the comment)
        msg:addString('')
        msg:addString('')
    end
    protocol:send(msg)
    bugReportWindow:hide()
end

function show(position)
    if not g_game.isOnline() then
        return
    end

    -- the hotkey passes its own arguments, only a map position counts
    reportPosition = type(position) == 'table' and position.z and position or nil
    category = BUG_CATEGORY_MAP
    fillReportList(bugReportWindow:getChildById('categories'), CATEGORIES, category, function(value)
        category = value
    end)

    input():setText('')
    updateSendButton()
    bugReportWindow:show()
    bugReportWindow:raise()
    bugReportWindow:focus()
    input():focus()
end

-- Server result dialog (0xED SHOWRESULTDIALOG): u8 code, string message and, for codes 0x5A and 0x50, an extra
-- value (15.40 (client.exe)). The official client shows it in a TibiaMessageDialog (plain text, one Ok button,
-- width from 300). A window that shows the message itself (Prey, Reward Wall) calls markHandled() and the generic
-- box is skipped; the check runs on the next event, after every module had the message.

local queue = {} -- messages waiting for the box, in arrival order
local round = {} -- messages that arrived since the last check
local handled = {} -- message text -> times another module showed it in this round
local handledAll = 0 -- markHandled() without text: the next messages of the round are taken
local flushEvent = nil
local box = nil

local function closeBox()
    if box and not box:isDestroyed() then
        box:destroy()
    end
    box = nil
end

local showNext

local function onBoxClosed()
    closeBox()
    showNext()
end

-- one box at a time; the next message opens when the current one is closed
showNext = function()
    if box or #queue == 0 then
        return
    end
    local message = table.remove(queue, 1)
    -- caption: the default of TibiaMessageDialog.qml (caption: "Message"), 15.40 QML
    box = displayGeneralBox(tr('Message'), trServerMessage(message), { { text = tr('Ok'), callback = onBoxClosed } }, onBoxClosed,
        onBoxClosed)
end

local function flush()
    flushEvent = nil
    local arrived = round
    round = {}
    for _, message in ipairs(arrived) do
        if handledAll > 0 then
            handledAll = handledAll - 1
        elseif (handled[message] or 0) > 0 then
            handled[message] = handled[message] - 1
        else
            queue[#queue + 1] = message
        end
    end
    handled, handledAll = {}, 0
    showNext()
end

-- code: 0x14 server message, 0x01 imbuement result... (any code shows the same box)
local function onServerError(code, message, extra)
    if type(message) ~= 'string' or message == '' then
        return
    end
    table.insert(round, message)
    if not flushEvent then
        flushEvent = addEvent(flush)
    end
end

-- another module showed the message in its own box; without text the next message of the round is taken
function markHandled(message)
    if message then
        handled[message] = (handled[message] or 0) + 1
    else
        handledAll = handledAll + 1
    end
    -- the mark only lives until the check of this round
    if not flushEvent then
        flushEvent = addEvent(flush)
    end
end

local function clear()
    if flushEvent then
        removeEvent(flushEvent)
        flushEvent = nil
    end
    queue, round, handled, handledAll = {}, {}, {}, 0
    closeBox()
end

-- for the offline tests
function getBox()
    return box
end

function getQueueSize()
    return #queue
end

function init()
    connect(g_game, {
        onServerError = onServerError,
        onGameEnd = clear
    })
end

function terminate()
    disconnect(g_game, {
        onServerError = onServerError,
        onGameEnd = clear
    })
    clear()
end

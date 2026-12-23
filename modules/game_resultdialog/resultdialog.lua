-- Server message dialog (0xED): u8 code (the window it belongs to), string message; code 0x5A is a warning that can
-- only be closed after some seconds (u8) and 0x50 the text of a spell book (u32 item id). The official client shows it in a TibiaMessageDialog (plain text, one Ok button,
-- width from 300). A window that shows the message itself (Prey, Reward Wall) calls markHandled() and the generic
-- box is skipped; the check runs on the next event, after every module had the message.

local queue = {} -- messages waiting for the box, in arrival order
local round = {} -- messages that arrived since the last check
local handled = {} -- message text -> times another module showed it in this round
local handledAll = 0 -- markHandled() without text: the next messages of the round are taken
local flushEvent = nil
local box = nil

-- codes of 0xED, 15.40 (client.exe 140542360, 140517210, 140302af0, 140263a00)
Codes = {
    PREY = 0x14,
    STASH = 0x1E,
    FORGE = 0x32,
    BOSS = 0x3C,
    CAPACITY = 0x46, -- no box: the warning under the capacity of the inventory (client.exe 140291ac0)
    SPELL_BOOK = 0x50,
    WARNING = 0x5A
}

-- NaggingMessageDialog.qml
local warnings = {} -- { message, seconds } waiting for the window, in arrival order
local warningBox = nil
local countdownEvent = nil

local function closeWarning()
    removeEvent(countdownEvent)
    countdownEvent = nil
    if warningBox and not warningBox:isDestroyed() then
        warningBox:destroy()
    end
    warningBox = nil
end

-- the button shows the seconds left and only then turns into "Ok"
local function showNextWarning()
    if warningBox or #warnings == 0 then
        return
    end
    local message, seconds = unpack(table.remove(warnings, 1))
    local function close()
        if seconds <= 0 then
            closeWarning()
            showNextWarning()
        end
    end
    warningBox = displayGeneralBox(tr('Warning'), trServerMessage(message), { { text = tr('Ok'), callback = close } }, close, close)
    local button = warningBox:getChildById('holder'):getChildByIndex(1)
    local function update()
        button:setText(seconds > 0 and tostring(seconds) or tr('Ok'))
        button:setEnabled(seconds <= 0)
    end
    countdownEvent = cycleEvent(function()
        seconds = seconds - 1
        update()
        if seconds <= 0 then
            removeEvent(countdownEvent)
            countdownEvent = nil
        end
    end, 1000)
    if seconds <= 0 then
        removeEvent(countdownEvent)
        countdownEvent = nil
    end
    update()
end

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

-- caption of the codes that have their own (client.exe); the others use the default of
-- TibiaMessageDialog.qml (caption: "Message")
local TITLES = { [Codes.FORGE] = 'Conversion Error', [Codes.BOSS] = 'Free Podium of Vigour' }

-- one box at a time; the next message opens when the current one is closed
showNext = function()
    if box or #queue == 0 then
        return
    end
    local message = table.remove(queue, 1)
    box = displayGeneralBox(tr(message.title or 'Message'), trServerMessage(message.text), { { text = tr('Ok'), callback = onBoxClosed } }, onBoxClosed,
        onBoxClosed)
end

local function flush()
    flushEvent = nil
    local arrived = round
    round = {}
    for _, message in ipairs(arrived) do
        if handledAll > 0 then
            handledAll = handledAll - 1
        elseif (handled[message.text] or 0) > 0 then
            handled[message.text] = handled[message.text] - 1
        else
            queue[#queue + 1] = message
        end
    end
    handled, handledAll = {}, 0
    showNext()
end

local function onServerError(code, message, extra)
    if code == Codes.CAPACITY then
        modules.game_inventory.showCapacityWarning()
        return
    end
    if type(message) ~= 'string' or message == '' then
        return
    end
    if code == Codes.WARNING then
        warnings[#warnings + 1] = { message, tonumber(extra) or 0 }
        return showNextWarning()
    end
    table.insert(round, { text = message, title = TITLES[code] })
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
    queue, round, handled, handledAll, warnings = {}, {}, {}, 0, {}
    closeBox()
    closeWarning()
end

-- for the offline tests
function clearAll()
    clear()
end

function getBox()
    return box
end

function getWarningBox()
    return warningBox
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

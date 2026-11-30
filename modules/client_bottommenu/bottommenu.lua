local bottomMenu
local calendarWindow
local activeScheduleEvent
local upcomingScheduleEvent
local calendarCurrentMonth
local calendarPrevButton
local calendarNextButton
local calendarCurrentDate
local showOffWindow
local hintCache = {}
local lastHintText

local eventSchedulerTimestamp
local eventSchedulerCalendar
-- events of each day, keyed by YYYYMMDD
local eventSchedulerDays
-- month shown in the calendar, counted from the current one
local calendarMonthOffset = 0

local boostedWindow
local monsterOutfit
local monsterImage
local bossOutfit
local bossImage

local CREATURE_BONUS_TEXT = "Today's boosted creature: %s\n\nBoosted creatures yield more experience\npoints, carry more loot than usual and\nrespawn at a faster rate."
local BOSS_BONUS_TEXT = "Today's boosted boss: %s\n\nBoosted bosses contain more loot and\ncount more kills for your Bosstiary."

local default_info = {
    -- hint 1
    {
        image = "images/randomhint",
        Title = "Enabling Boosted Creature Panel",
        description = "Boosted creatures panel requires configuring a webservice (init.lua) and having the assets of the selected client version installed.\n\nFor more hints, visit:\t\t https://github.com/mehah/otclient/wiki"
    },

    -- hint 2
    -- {image = "image of label", Title = "title", description = "your hint here"},
}

function init()
    g_ui.importStyle('calendar')
    bottomMenu = g_ui.displayUI('bottommenu')

    calendarWindow = g_ui.createWidget('CalendarGrid', rootWidget)
    calendarCurrentMonth = calendarWindow:recursiveGetChildById('calendarCurrentMonth')
    calendarCurrentDate = calendarWindow:recursiveGetChildById('calendarCurrentDate')
    calendarPrevButton = calendarWindow:recursiveGetChildById('calendarPrevButton')
    calendarNextButton = calendarWindow:recursiveGetChildById('calendarNextButton')
    buildCalendarBoard()
    calendarWindow:hide()

    showOffWindow = bottomMenu:recursiveGetChildById('showOffWindow')
    showOffWindow.title = showOffWindow:recursiveGetChildById('showOffWindowText')
    local contents = showOffWindow:getChildById('contentsPanel')
    contents:setMarginLeft(5)
    contents:setMarginTop(18)
    contents:setMarginRight(4)
    activeScheduleEvent = bottomMenu:recursiveGetChildById('activeScheduleEvent')
    upcomingScheduleEvent = bottomMenu:recursiveGetChildById('upcomingScheduleEvent')
    boostedWindow = bottomMenu:recursiveGetChildById('boostedWindow')
    monsterOutfit = boostedWindow:recursiveGetChildById('creature')
    bossOutfit = boostedWindow:recursiveGetChildById('boss')

--  if not Services.status and default_info then
    if default_info then
        math.randomseed(os.time())
        local randomItem = default_info[math.random(1, #default_info)]
        setHint({ title = tr(randomItem.Title), text = tr(randomItem.description), image = randomItem.image })
        monsterOutfit:setVisible(false)
        bossOutfit:setVisible(false)

        monsterImage = boostedWindow:recursiveGetChildById('monsterImage')
        bossImage = boostedWindow:recursiveGetChildById('bossImage')

        monsterImage:setImageSource("/images/icons/icon-questionmark")
        monsterImage:setVisible(true)
        bossImage:setImageSource("/images/icons/icon-questionmark")
        bossImage:setVisible(true)
    end
    if g_game.isOnline() then
        hide()
    else
        addEvent(refreshHint)
    end
end

function terminate()
    bottomMenu:destroy()
    bottomMenu = nil
    calendarWindow:destroy()
end

function hide()
    bottomMenu:hide()
    bottomMenu:lower()

    if not calendarWindow:isHidden() then
        onClickCloseCalendar()
    end
end

function show()
    local wasHidden = not bottomMenu:isVisible()
    bottomMenu:show()
    bottomMenu:raise()
    bottomMenu:focus()

    -- a new hint every time the login screen comes back
    if wasHidden then
        refreshHint()
    end
end

-- @ Hints (the left window)
-- Same format as the official hints.json: [{ title, richText, displayAfter?, displayUntil? }].
-- richText is a small HTML table with the picture and the text; the dates are unix times.

local HINT_ROW_HEIGHT = 80
local HINT_IMAGE_MAX = 96
local HINT_IMAGE_GAP = 3

local ENTITIES = { amp = '&', lt = '<', gt = '>', quot = '"', apos = "'", nbsp = ' ' }
-- punctuation outside Latin-1, as UTF-8 bytes
local PUNCTUATION = {
    ['\226\128\152'] = "'", ['\226\128\153'] = "'", ['\226\128\156'] = '"', ['\226\128\157'] = '"',
    ['\226\128\147'] = '-', ['\226\128\148'] = '-', ['\226\128\166'] = '...'
}

-- the client fonts are Latin-1 and the web sends UTF-8
local function toLatin1(text)
    text = text:gsub('\226\128[\128-\191]', PUNCTUATION)
    text = text:gsub('([\194\195])([\128-\191])', function(lead, rest)
        return string.char((lead:byte() - 194) * 64 + rest:byte())
    end)
    return text
end

local function decodeEntities(text)
    return (text:gsub('&(#?)(%w+);', function(isNumber, name)
        if isNumber == '' then
            return ENTITIES[name]
        end
        local code = tonumber(name:match('^[xX](%x+)$') or '', 16) or tonumber(name)
        if code and code < 256 then
            return string.char(code)
        end
    end))
end

local function parseHint(entry)
    if type(entry) ~= 'table' or type(entry.title) ~= 'string' or type(entry.richText) ~= 'string' then
        return nil
    end

    local html = entry.richText
    local tag = html:match('<[iI][mM][gG][^>]*>') or ''
    local text = html:gsub('<[iI][mM][gG][^>]*>', '')
    text = text:gsub('[\r\n\t ]+', ' ')
    text = text:gsub('<[bB][rR]%s*/?>', '\n')
    text = text:gsub('</[pP]>%s*<[pP][^>]*>', '\n\n')
    text = text:gsub('<[^>]+>', '')
    text = decodeEntities(toLatin1(text))
    text = text:gsub(' *\n *', '\n'):match('^%s*(.-)%s*$')

    return {
        title = decodeEntities(toLatin1(entry.title)),
        text = text,
        image = tag:match('src%s*=%s*"([^"]+)"') or tag:match("src%s*=%s*'([^']+)'"),
        width = tonumber(tag:match('width%s*=%s*["\']?(%d+)')),
        height = tonumber(tag:match('height%s*=%s*["\']?(%d+)'))
    }
end

-- hints of the current period, already parsed
local function availableHints()
    local now = os.time()
    local list = {}
    for _, entry in ipairs(hintCache) do
        local hint = parseHint(entry)
        if hint then
            local after, till = tonumber(entry.displayAfter), tonumber(entry.displayUntil)
            if (not after or now >= after) and (not till or now <= till) then
                table.insert(list, hint)
            end
        end
    end
    return list
end

-- hint: { title, text, image?, width?, height? }
function setHint(hint)
    local panel = showOffWindow:getChildById('contentsPanel')
    panel:destroyChildren()
    showOffWindow:getChildById('miniwindowScrollBar'):setValue(0)

    local widget = g_ui.createWidget('ShowOffWidget', panel)
    local image = widget:getChildById('image')
    local description = widget:getChildById('description')
    -- no tr() here: texts from the web may contain '%'
    showOffWindow.title:setText(hint.title)
    description:setText(hint.text)

    local imageWidth, imageHeight = 0, 0

    -- picture and text side by side, centred on each other; long texts scroll
    local function fit()
        if widget:isDestroyed() then
            return
        end
        local textLeft = imageWidth > 0 and imageWidth + HINT_IMAGE_GAP or HINT_IMAGE_GAP
        description:setMarginLeft(textLeft)

        -- the text edit only measures what is visible, so a hidden label does the measuring
        local probe = g_ui.createWidget('Label', rootWidget)
        probe:setVisible(false)
        probe:setFont(description:getFont())
        probe:setWidth(panel:getWidth() - textLeft)
        probe:setTextWrap(true)
        probe:setText(hint.text)
        local textHeight = probe:getTextSize().height
        probe:destroy()

        local rowHeight = math.max(HINT_ROW_HEIGHT, imageHeight, textHeight + 6)
        image:setSize({ width = imageWidth, height = imageHeight })
        image:setMarginTop(math.floor((rowHeight - imageHeight) / 2))
        description:setMarginTop(math.floor((rowHeight - textHeight) / 2))
        description:setHeight(textHeight + 6)
        widget:setHeight(rowHeight)
        -- resizing a child does not tell the scroll area by itself
        panel:updateLayout()
        panel:updateScrollBars()
    end

    -- the picture keeps its own size, unless the hint gives one
    local function showImage(source)
        image:setImageSource(source)
        local width = hint.width or image:getImageTextureWidth()
        local height = hint.height or image:getImageTextureHeight()
        local scale = math.min(1, HINT_IMAGE_MAX / math.max(width, height, 1))
        imageWidth, imageHeight = math.floor(width * scale), math.floor(height * scale)
        fit()
    end

    -- the width is only known after the layout
    addEvent(function()
        if widget:isDestroyed() then
            return
        end
        fit()

        local source = hint.image
        if not source then
            return
        end
        if source:sub(1, 4):lower() ~= 'http' then
            showImage(source)
            return
        end
        HTTP.downloadImage(source, function(path, err)
            if err then
                g_logger.warning('HTTP error: ' .. err .. ' - ' .. source)
            elseif not widget:isDestroyed() then
                showImage(path)
            end
        end)
    end)
end

local function showRandomHint()
    local list = availableHints()
    if #list == 0 then
        return
    end

    local index = math.random(1, #list)
    if #list > 1 and list[index].text == lastHintText then
        index = index % #list + 1
    end
    lastHintText = list[index].text
    setHint(list[index])
end

-- downloads hints.json and shows one at random; on failure the last good list is used
function refreshHint()
    if not Services or not Services.hints or Services.hints == '' then
        return
    end

    HTTP.get(Services.hints, function(data, err)
        if not bottomMenu then
            return
        end
        local ok, list = false, nil
        if not err then
            ok, list = pcall(json.decode, data)
        end
        if ok and type(list) == 'table' then
            hintCache = list
        else
            g_logger.warning('[hints] Could not read ' .. Services.hints)
        end
        showRandomHint()
    end)
end

-- @ Calendar/Events scheduler
-- Six weeks starting on Monday; the measures are relative to the board of calendar.otui.

local COLUMN_X = { 1, 108, 215, 322, 429, 536, 642 }
local COLUMN_WIDTH = { 105, 105, 105, 105, 105, 104, 105 }
local ROW_Y = { 17, 86, 155, 223, 291, 359 }
local ROW_HEIGHT = { 67, 67, 66, 66, 66, 66 }
local WEEK_DAYS = { 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday' }
local MONTHS = { 'January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October',
    'November', 'December' }
-- how far the arrows go, in months from the current one
local FIRST_MONTH_OFFSET = -1
local LAST_MONTH_OFFSET = 11
local MAX_DAY_ROWS = 3

local dayCells = {}

local function placeInBoard(style, board, x, y, width, height)
    local widget = g_ui.createWidget(style, board)
    widget:setMarginLeft(x)
    widget:setMarginTop(y)
    widget:setSize({ width = width, height = height })
    return widget
end

local function addBoardLine(board, x, y, width, height, color)
    placeInBoard('CalendarLine', board, x, y, width, height):setBackgroundColor(color)
end

-- builds once the grid that every month reuses
function buildCalendarBoard()
    local board = calendarWindow:getChildById('calendarBoard')
    local width, height = board:getWidth(), board:getHeight()

    dayCells = {}
    addBoardLine(board, 1, 1, width - 2, 14, '#363636')
    for row = 1, 6 do
        for column = 1, 7 do
            table.insert(dayCells, placeInBoard('CalendarDayCell', board, COLUMN_X[column], ROW_Y[row],
                COLUMN_WIDTH[column], ROW_HEIGHT[row]))
        end
    end
    for column, name in ipairs(WEEK_DAYS) do
        placeInBoard('CalendarWeekDay', board, COLUMN_X[column], 0, COLUMN_WIDTH[column], 14):setText(tr(name))
    end

    -- sunken frame
    addBoardLine(board, 0, 0, width, 1, '#181818')
    addBoardLine(board, 0, 1, 1, height - 1, '#181818')
    addBoardLine(board, width - 1, 1, 1, height - 1, '#757575')
    addBoardLine(board, 1, height - 1, width - 1, 1, '#757575')

    for column = 2, 7 do
        addBoardLine(board, COLUMN_X[column] - 2, 1, 1, height - 2, '#2b2b2b')
        addBoardLine(board, COLUMN_X[column] - 1, 1, 1, height - 2, '#757575')
    end
    -- the row lines cross the column lines
    for row = 1, 6 do
        addBoardLine(board, 1, ROW_Y[row] - 2, width - 2, 1, '#2b2b2b')
        addBoardLine(board, 1, ROW_Y[row] - 1, width - 2, 1, '#757575')
    end
end

-- noon of a day, so that adding 86400 never skips or repeats one
local function dayTimestamp(year, month, day)
    return os.time({ year = year, month = month, day = day, hour = 12 })
end

local function noonOf(timestamp)
    local date = os.date('*t', timestamp)
    return dayTimestamp(date.year, date.month, date.day)
end

local function dayKey(timestamp)
    return os.date('%Y%m%d', timestamp)
end

local function buildEventDays(events)
    -- the higher displaypriority goes on top; the list order breaks ties
    local ordered = {}
    for index, info in ipairs(events or {}) do
        table.insert(ordered, { info = info, index = index, priority = tonumber(info.displaypriority) or 0 })
    end
    table.sort(ordered, function(a, b)
        if a.priority ~= b.priority then
            return a.priority > b.priority
        end
        return a.index < b.index
    end)

    local days = {}
    for _, entry in ipairs(ordered) do
        local info = entry.info
        local first, last = tonumber(info.startdate), tonumber(info.enddate)
        if first and last and first > 0 and last >= first then
            local firstKey, lastKey = dayKey(first), dayKey(last)
            local timestamp = noonOf(first)
            -- a broken date range must not freeze the client
            for _ = 1, 400 do
                local key = dayKey(timestamp)
                if key > lastKey then
                    break
                end
                days[key] = days[key] or {}
                table.insert(days[key], {
                    active = (info.colorlight .. 'ff'),
                    inactive = (info.colordark .. 'ff'),
                    description = info.description,
                    priority = info.displaypriority,
                    season = info.isseasonal,
                    name = info.name,
                    special = info.specialevent,
                    firstDay = key == firstKey,
                    lastDay = key == lastKey
                })
                timestamp = timestamp + 86400
            end
        end
    end
    return days
end

-- cut by the real width, not by the number of letters
local function setCutText(widget, text, limit)
    widget:setText(text)
    local length = #text
    while length > 1 and widget:getTextSize().width > limit do
        length = length - 1
        widget:setText(text:sub(1, length) .. '...')
    end
end

local function addDayRow(cell, index, color, textColor)
    local row = g_ui.createWidget('CalendarDayEvent', cell)
    row:setMarginTop(15 + (index - 1) * 16)
    row:setBackgroundColor(color)
    row:setColor(textColor)
    return row
end

local function eventToolTip(events, first, last)
    local list = {}
    for i = first, last do
        table.insert(list, { header = events[i].name .. ':', info = events[i].description })
    end
    return list
end

local function fillDayCell(cell, timestamp, inMonth)
    local dayLabel = cell:getChildById('day')
    local season = cell:getChildById('season')
    for _, child in ipairs(cell:getChildren()) do
        if child ~= dayLabel and child ~= season then
            child:destroy()
        end
    end

    cell:setBackgroundColor(inMonth and '#484848' or '#414141')
    dayLabel:setText(tostring(os.date('*t', timestamp).day))

    local events = eventSchedulerDays and eventSchedulerDays[dayKey(timestamp)] or {}
    local seasonal = false
    for _, event in ipairs(events) do
        seasonal = seasonal or event.season == true
    end
    season:setVisible(seasonal)

    local textColor = inMonth and '#c0c0c0' or '#909090'
    -- when they do not fit, the last row counts the ones left
    local shown = #events > MAX_DAY_ROWS and MAX_DAY_ROWS - 1 or #events
    for i = 1, shown do
        local event = events[i]
        local row = addDayRow(cell, i, inMonth and event.active or event.inactive, textColor)
        local mark = (event.firstDay or event.lastDay) and '*' or ''
        setCutText(row, mark .. event.name, cell:getWidth() - 1)
        row:setSpecialToolTip(eventToolTip(events, i, i))
    end
    if shown < #events then
        local row = addDayRow(cell, MAX_DAY_ROWS, '#363636', textColor)
        row:setText('+' .. (#events - shown) .. ' more')
        row:setSpecialToolTip(eventToolTip(events, shown + 1, #events))
    end
end

function reloadEventsSchedulerCurrentPage()
    local today = os.date('*t')
    -- os.time takes care of months outside 1..12
    local month = os.date('*t', dayTimestamp(today.year, today.month + calendarMonthOffset, 1))
    local leading = (month.wday + 5) % 7 -- days of the previous month, weeks start on Monday

    for index, cell in ipairs(dayCells) do
        local timestamp = dayTimestamp(month.year, month.month, index - leading)
        fillDayCell(cell, timestamp, os.date('*t', timestamp).month == month.month)
    end

    calendarCurrentMonth:setText(tr(MONTHS[month.month]) .. ' ' .. month.year)

    local function setArrow(button, enabled)
        button:setEnabled(enabled)
        button:getChildById('arrow'):setOpacity(enabled and 1 or 0.35)
    end
    setArrow(calendarPrevButton, calendarMonthOffset > FIRST_MONTH_OFFSET)
    setArrow(calendarNextButton, calendarMonthOffset < LAST_MONTH_OFFSET)
end

function onClickOnCalendar()
    -- nothing to show before the web service answers
    if not eventSchedulerDays then
        return
    end

    calendarMonthOffset = 0
    reloadEventsSchedulerCurrentPage()
    calendarWindow:show()
    calendarWindow:raise()
    calendarWindow:focus()
    local root = calendarWindow:getParent()
    calendarWindow:setPosition({
        x = math.floor((root:getWidth() - calendarWindow:getWidth()) / 2),
        y = math.floor((root:getHeight() - calendarWindow:getHeight()) / 2)
    })
end

function onClickCloseCalendar()
    calendarWindow:hide()
    calendarWindow:lower()
end

function setEventsSchedulerTimestamp(time)
    eventSchedulerTimestamp = time
    calendarCurrentDate:setText(os.date("%Y-%m-%d, %H:%M CET", eventSchedulerTimestamp))
end

function reloadEventsSchedulerCalender()
    eventSchedulerDays = buildEventDays(eventSchedulerCalendar)

    local today = noonOf(os.time())
    activeScheduleEvent:clearEvents()
    for _, event in ipairs(eventSchedulerDays[dayKey(today)] or {}) do
        activeScheduleEvent:addScheduleEvent(event, true, onClickOnCalendar)
    end

    upcomingScheduleEvent:clearEvents()
    for _, event in ipairs(eventSchedulerDays[dayKey(today + 86400)] or {}) do
        upcomingScheduleEvent:addScheduleEvent(event, false, onClickOnCalendar)
    end

    if calendarWindow:isVisible() then
        reloadEventsSchedulerCurrentPage()
    end
end

function setEventsSchedulerCalender(calender)
    eventSchedulerCalendar = calender
    reloadEventsSchedulerCalender()
end

function onClickOnPreviousCalendar()
    if calendarMonthOffset > FIRST_MONTH_OFFSET then
        calendarMonthOffset = calendarMonthOffset - 1
        reloadEventsSchedulerCurrentPage()
    end
end

function onClickOnNextCalendar()
    if calendarMonthOffset < LAST_MONTH_OFFSET then
        calendarMonthOffset = calendarMonthOffset + 1
        reloadEventsSchedulerCurrentPage()
    end
end

-- (internal)
-- set creature/boss to boosted slot
local function applyToBoostedSlot(raceId, outfitWidget, imageWidget, fileName, tooltipText)
    -- check if raceId was provided in the JSON response
    if not raceId then
        return
    end

    -- fetch race data
    local raceData = g_things.getRaceData(raceId)

    -- check if race id is present in the staticdata
    if raceData.raceId == 0 then
        local msg = string.format("[%s] Creature with race id %s was not found.", fileName,tostring(raceId))
        g_logger.warning(msg)
        return
    end

    -- apply to selected widget
    outfitWidget:setOutfit(raceData.outfit)
    outfitWidget:getCreature():setStaticWalking(1000)
    outfitWidget:setVisible(true)
    imageWidget:setVisible(false)
    outfitWidget:setTooltip(tr(tooltipText, raceData.name or "Unknown"))
end

function setBoostedCreatureAndBoss(data)
    if not modules.game_things.isLoaded() then
        return
    end

    -- file name for error reporting
    local fileName = debug.getinfo(1, "S").source -- current file name - bottommenu.lua

    -- boosted creature
    -- before bosstiary was introduced, the webservice was sending creature race in 'raceid' field
    -- after bosstiary was added, it was changed to 'creatureraceid'
    -- this 'or' statement ensures backwards compatibility
    applyToBoostedSlot(data.creatureraceid or data.raceid, monsterOutfit, monsterImage, fileName, CREATURE_BONUS_TEXT)

    -- boosted boss
    applyToBoostedSlot(data.bossraceid, bossOutfit, bossImage, fileName, BOSS_BONUS_TEXT)
end

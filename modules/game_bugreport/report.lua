-- "Report Name" and "Report Bot/Macro": the three steps of the official client.
-- Canary reads them with the packet 0xF2 (parseRuleViolationReport) and answers with a message.

local CLIENT_RULE_VIOLATION_REPORT = 0xF2
local REPORT_TYPE_NAME = 0
local REPORT_TYPE_BOT = 2
local MAX_TEXT_LENGTH = 300

-- code: ReportReason_t of Canary
local OFFENSIVE = 'Names that are insulting, racist, sexually related, drug-related, harassing or generally ' ..
    'objectionable.'
local ADVERTISING = 'Names that advertise brands, products or services of third parties, content which is not ' ..
    'related to the game or trades for real money.'

local REASONS = {
    [REPORT_TYPE_NAME] = {
        { 'insulting', 0, OFFENSIVE },
        { 'racist', 0, OFFENSIVE },
        { 'sexually related', 0, OFFENSIVE },
        { 'drug-related', 0, OFFENSIVE },
        { 'harassing', 0, OFFENSIVE },
        { 'generally objectionable', 0, OFFENSIVE },
        { 'advertising brand, product or service of a third party', 2, ADVERTISING },
        { 'advertising content which is not related to the game', 2, ADVERTISING },
        { 'advertising a trade for real money', 2, ADVERTISING },
        { 'religious or political view', 3, 'Names that express religious or political views.' },
        { 'supporting rule violation', 4,
            'Names that support, incite, announce or imply a violation of the Tibia Rules.' },
    },
    [REPORT_TYPE_BOT] = {
        { 'using unofficial software to play', 13,
            'The player has used unofficial software e.g. a macro program or a so-called tasker or bot, or ' ..
            'manipulated the client program.' },
    },
}

local TITLES = {
    [REPORT_TYPE_NAME] = { window = 'Report Name', summary = 'Name' },
    [REPORT_TYPE_BOT] = { window = 'Report Bot/Macro', summary = 'Bot/Macro' },
}

local window = nil
local report = nil

local function widget(id)
    return window:recursiveGetChildById(id)
end

local function input(id)
    return widget(id):getChildById('input')
end

local function setReadOnlyText(id, text)
    local edit = input(id)
    edit:setEditable(false)
    edit:setCursorVisible(false)
    edit:setText(text)
end

-- fills a ReportList; onSelect receives the value of the chosen row
function fillReportList(list, entries, selected, onSelect)
    local rows = list:getChildById('rows')
    rows:destroyChildren()
    for i, entry in ipairs(entries) do
        local row = g_ui.createWidget('ReportRow', rows)
        row:setText(entry.text)
        row:setChecked(entry.value == selected)
        row.onClick = function()
            for _, other in ipairs(rows:getChildren()) do
                other:setChecked(other == row)
            end
            onSelect(entry.value)
        end
    end
end

local function sendReport()
    local protocol = g_game.getProtocolGame()
    if not protocol then
        return
    end

    local reason = REASONS[report.type][report.reason]
    local msg = OutputMessage.create()
    msg:addU8(CLIENT_RULE_VIOLATION_REPORT)
    msg:addU8(report.type)
    msg:addU8(reason[2])
    msg:addString(report.name)
    -- several rules share one code on the server: the chosen one goes with the comment
    msg:addString(report.type == REPORT_TYPE_NAME and '[' .. reason[1] .. '] ' .. report.comment or report.comment)
    if report.type == REPORT_TYPE_NAME then
        msg:addString(report.translation)
    end
    protocol:send(msg)
end

-- the buttons from right to left, as in the official client
local function placeButtons()
    local x = 486
    for _, id in ipairs({ 'send', 'next', 'previous' }) do
        local button = widget(id)
        if button:isExplicitlyVisible() then
            local gap = id == 'previous' and widget('send'):isExplicitlyVisible() and 6 or 5
            x = x - gap - button:getWidth()
            button:setMarginLeft(x)
        end
    end
end

local function updateDetails()
    local translation = input('translation'):getText()
    local comment = input('comment'):getText()
    report.translation, report.comment = translation, comment

    widget('translationLeft'):setText(tr('%d characters left', MAX_TEXT_LENGTH - #translation))

    local empty = comment:trim() == ''
    local notice = widget('commentLeft')
    notice:setText(empty and tr('Please enter a comment.') or
        tr('%d characters left', MAX_TEXT_LENGTH - #comment))
    notice:setColor(empty and '#d33c3c' or '#c0c0c0')
    widget('next'):setEnabled(not empty)
end

local function showStep(step)
    report.step = step
    local name = report.type == REPORT_TYPE_NAME

    widget('reasonPage'):setVisible(step == 1)
    widget('detailsPage'):setVisible(step == 2)
    widget('summaryPage'):setVisible(step == 3)
    widget('previous'):setVisible(step > 1)
    widget('next'):setVisible(step < 3)
    widget('send'):setVisible(step == 3)

    local text
    if step == 1 then
        text = tr('Please select the Tibia Rule which is violated.')
        widget('reasonError'):setVisible(not report.reason)
        widget('next'):setEnabled(report.reason ~= nil)
        setReadOnlyText('description', report.reason and REASONS[report.type][report.reason][3] or '')
    elseif step == 2 then
        text = tr('Add details on the report of "%s".', report.name)
        updateDetails()
    else
        text = tr('Please verify your %s report. If everything is correct, click on "Send" to forward the report ' ..
            'to customer support.', TITLES[report.type].summary)
        widget('name'):setText(report.name)
        widget('reason'):setText(REASONS[report.type][report.reason][1])
        setReadOnlyText('translationView', report.translation)
        setReadOnlyText('commentView', report.comment)
    end
    widget('step'):setText(tr('Step %d of 3:', step) .. '\n' .. text)
    -- the summary text takes one line more
    widget('headerLine'):setMarginTop(step == 3 and 74 or 61)
    placeButtons()
end

-- a bot has no translation: the comment takes the room of both boxes
local function layoutForType()
    local name = report.type == REPORT_TYPE_NAME
    for _, id in ipairs({ 'translationLabel', 'translation', 'translationLeft', 'translationTitle',
        'translationView' }) do
        widget(id):setVisible(name)
    end

    widget('commentLabel'):setMarginTop(name and 230 or 67)
    widget('comment'):setMarginTop(name and 248 or 85)
    widget('comment'):setHeight(name and 121 or 284)

    widget('commentTitle'):setMarginTop(name and 252 or 115)
    widget('commentView'):setMarginTop(name and 253 or 116)
    widget('commentView'):setHeight(name and 134 or 271)
end

local function createWindow()
    window = g_ui.createWidget('RuleReportWindow', g_ui.getRootWidget())

    for _, id in ipairs({ 'translation', 'comment' }) do
        local edit = input(id)
        edit:setMaxLength(MAX_TEXT_LENGTH)
        edit.onTextChange = function()
            if report and report.step == 2 then
                updateDetails()
            end
        end
    end

    widget('previous').onClick = function() showStep(report.step - 1) end
    widget('next').onClick = function() showStep(report.step + 1) end
    widget('send').onClick = function()
        sendReport()
        closeRuleReport()
    end
    widget('cancel').onClick = function() closeRuleReport() end
end

function closeRuleReport()
    if window then
        window:destroy()
        window = nil
    end
    report = nil
end

local function openRuleReport(reportType, targetName)
    if not g_game.isOnline() or not targetName or targetName == '' then
        return
    end

    closeRuleReport()
    createWindow()
    report = { type = reportType, name = targetName, translation = '', comment = '' }
    -- with a single rule there is nothing to choose
    if #REASONS[reportType] == 1 then
        report.reason = 1
    end

    window:setText(tr(TITLES[reportType].window))
    layoutForType()

    local entries = {}
    for i, reason in ipairs(REASONS[reportType]) do
        entries[i] = { text = reason[1], value = i }
    end
    fillReportList(widget('reasons'), entries, report.reason, function(index)
        report.reason = index
        showStep(1)
    end)

    showStep(1)
    window:raise()
    window:focus()
end

function showNameReport(targetName)
    openRuleReport(REPORT_TYPE_NAME, targetName)
end

function showBotReport(targetName)
    openRuleReport(REPORT_TYPE_BOT, targetName)
end

-- The confirmations of Canary are shown with the words of the official client
function officialConfirmation(text)
    if text:match('^Your report has been sent to .+%.$') then
        return tr('Thank you for your report. The issue will be reviewed carefully and appropriate action will be ' ..
            'taken if necessary. Please note that you will not receive feedback for this report. If you have a ' ..
            'problem with the game, then please contact our support team via email.')
    end

    local target = text:match('^Thank you for reporting (.-)%. Your report will be processed by .+ as soon as ' ..
        'possible%.$')
    if target then
        return tr('Thank you for reporting %s. Your report will be processed by customer support as soon as ' ..
            'possible. You can find the result of your report at your account page.', target)
    end
    return text
end

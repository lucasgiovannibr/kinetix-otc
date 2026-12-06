-- "Report Name", "Report Statement" and "Report Bot/Macro": the three steps of the official client.
-- Packet 0xF2 RULEVIOLATIONREPORT of 15.40: u8 type, u8 reason, string name, string comment,
-- string translation (not for bot), u32 statement id (statement only).
-- Canary reads it in parseRuleViolationReport and answers with a message.

local CLIENT_RULE_VIOLATION_REPORT = 0xF2
local REPORT_TYPE_NAME = 0
local REPORT_TYPE_STATEMENT = 1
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
    -- captions and explanations are the ones of the official client (client.en.qm).
    -- ASSUMED(15.40): the order of the list and the reason codes; the codes are the ones Canary
    -- reads (RuleViolationReasons_t), the numbers the official client sends were not captured
    [REPORT_TYPE_STATEMENT] = {
        { 'insulting', 5,
            'Statements can be reported if they are insulting or contain very offensive vocabulary. ' ..
            'Keep in mind that harmless words like "noob" might annoy you, but are tolerated and ' ..
            'should not be reported.' },
        { 'racist', 5,
            'Statements can be reported if they are made to insult a certain country or its ' ..
            'inhabitants, a certain nation or an ethnic group.' },
        { 'sexually related', 5,
            'Statements can be reported if they contain references to sex, sexual related body parts ' ..
            'or a sexual orientation.' },
        { 'drug-related', 5,
            'Statements can be reported if they refer to drugs in any way.' },
        { 'harassing', 5,
            'Statements can be reported if they are made to harass other players or to threaten other ' ..
            'players in real life.' },
        { 'generally objectionable', 5,
            'Statements can be reported if they are grossly distasteful, e.g. cynical remarks about ' ..
            'catastrophes.' },
        { 'excessively repeating identical or similar statements', 6,
            'Statements can be reported if they have been repeated excessively on the website or ' ..
            'ingame.' },
        { 'using badly formatted or nonsensical text', 6,
            'Statements can be reported if they only consist of nonsensical letter combinations like ' ..
            '"asdfsdfskhjkh" or "spamspamspam".' },
        { 'advertising brand, product or service of a third party', 7,
            'Statements can be reported if they are made to advertise certain goods, services or ' ..
            'brands of a third party.' },
        { 'advertising content which is not related to the game', 7,
            'Statements can be reported if they contain advertising for all kind of goods and ' ..
            'services that are not related to Tibia, e.g. sell my car.' },
        { 'advertising a trade for real money', 7,
            'Statements can be reported if they advertise trades of real money for Tibia goods. This ' ..
            'includes also offers to buy or sell Premium time.' },
        { 'off-topic public statements in a channel or board', 8,
            'Statements can be reported if they have been made in the wrong channel or on the wrong ' ..
            'board, e.g. trade messages in the help channel.' },
        { 'religious or political view', 8,
            'Statements can be reported if they deal with controversial topics like religion and ' ..
            'politics.' },
        { 'violating language restriction', 9,
            'Statements can be reported if a player repeatedly uses another language than English in ' ..
            'the English chat.' },
        { 'disclosing personal data of other people', 10,
            'Statements can be reported if they contain personal data of other people, e.g. email ' ..
            'address or phone number.' },
        { 'supporting rule violation', 11,
            'Statements can be reported if they support a rule break, encourage others to break a ' ..
            'Tibia Rule or announce or imply a violation of the Tibia Rules by the posting player.' },
        { 'bug abuse', 12,
            'Statements can be reported if they prove that a player has abused an obvious game error ' ..
            'or any other part of CipSoft\'s service.' },
        { 'using unofficial software to play', 13,
            'Statements can be reported if they prove that a player has manipulated the client ' ..
            'program or has used unofficial software, e.g. a macro program or a so-called tasker or ' ..
            'bot.' },
        { 'pretending to be CipSoft', 14,
            'Statements can be reported if they are made to make other players believe that a player ' ..
            'is a CipSoft member or has their powers or legitimation.' },
        { 'publishing clearly wrong information about CipSoft', 15,
            'Statements can be reported if they are made to publish clearly wrong information about ' ..
            'CipSoft or its services.' },
        { 'calling a boycott against CipSoft or its services', 15,
            'Statements can be reported if they are made to ask other players to boycott CipSoft or ' ..
            'its services.' },
        { 'false information to CipSoft', 16,
            'Statements can be reported if they prove that a player has intentionally given wrong or ' ..
            'misleading information concerning rule violation reports, complaints, bug reports or ' ..
            'support requests to CipSoft.' },
        { 'stealing other players\' account or personal data', 18,
            'Statements can be reported if they prove that a player has tried to steal another ' ..
            'player\'s account data or to hack an account or if they contain links to trick other ' ..
            'players into downloading malicious software.' },
        { 'attacking a CipSoft service', 19,
            'Statement can be reported if they prove that a player has or wants to attack, disrupt or ' ..
            'damage the operation of CipSoft servers, the game or any other part of CipSoft\'s ' ..
            'service.' },
        { 'violating the Tibia Service Agreement', 20,
            'Statements can be reported if they violate the Tibia Service Agreement or prove that the ' ..
            'Tibia Service Agreement has been be violated or is planned to be violated.' },
        { 'violating applicable law', 20,
            'Statements can be reported if they violate any applicable law or prove that an ' ..
            'applicable law has been or is planned to be violated.' },
        { 'violating a right of a third party', 20,
            'Statements can be reported if they violate the right of a third party or prove that the ' ..
            'right of a third party has been violated or is planned to be violated.' },
    },
    [REPORT_TYPE_BOT] = {
        { 'using unofficial software to play', 13,
            'The player has used unofficial software e.g. a macro program or a so-called tasker or bot, or ' ..
            'manipulated the client program.' },
    },
}

local TITLES = {
    [REPORT_TYPE_NAME] = { window = 'Report Name', summary = 'Name' },
    [REPORT_TYPE_STATEMENT] = { window = 'Report Statement', summary = 'Statement' },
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
    -- several rules share one code on the server: the chosen one goes with the comment.
    -- Canary keeps no log of what was said, so the statement goes with the comment too
    local comment = report.comment
    if report.type ~= REPORT_TYPE_BOT then
        comment = '[' .. reason[1] .. '] ' .. comment
    end
    if report.type == REPORT_TYPE_STATEMENT then
        comment = comment .. ' [statement: ' .. report.statement .. ']'
    end
    msg:addString(comment)
    if report.type ~= REPORT_TYPE_BOT then
        msg:addString(report.translation)
    end
    if report.type == REPORT_TYPE_STATEMENT then
        msg:addU32(report.statementId)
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
        text = report.type == REPORT_TYPE_STATEMENT and tr('Add details on the statement report.') or
            tr('Add details on the report of "%s".', report.name)
        updateDetails()
    else
        text = tr('Please verify your %s report. If everything is correct, click on "Send" to forward the report ' ..
            'to customer support.', TITLES[report.type].summary)
        widget('name'):setText(report.name)
        widget('reason'):setText(REASONS[report.type][report.reason][1])
        setReadOnlyText('statementView', report.statement or '')
        setReadOnlyText('translationView', report.translation)
        setReadOnlyText('commentView', report.comment)
    end
    widget('step'):setText(tr('Step %d of 3:', step) .. '\n' .. text)
    -- the summary text takes one line more
    widget('headerLine'):setMarginTop(step == 3 and 74 or 61)
    placeButtons()
end

-- a bot has no translation: the comment takes the room of both boxes.
-- a statement report also shows what was said in the summary
local function layoutForType()
    local bot = report.type == REPORT_TYPE_BOT
    local statement = report.type == REPORT_TYPE_STATEMENT
    for _, id in ipairs({ 'translationLabel', 'translation', 'translationLeft', 'translationTitle',
        'translationView' }) do
        widget(id):setVisible(not bot)
    end
    widget('statementTitle'):setVisible(statement)
    widget('statementView'):setVisible(statement)

    widget('commentLabel'):setMarginTop(bot and 67 or 230)
    widget('comment'):setMarginTop(bot and 85 or 248)
    widget('comment'):setHeight(bot and 284 or 121)

    -- summary: the boxes share the room between y=116 and y=387
    if statement then
        widget('translationTitle'):setMarginTop(181)
        widget('translationView'):setMarginTop(182)
        widget('translationView'):setHeight(100)
        widget('commentTitle'):setMarginTop(287)
        widget('commentView'):setMarginTop(288)
        widget('commentView'):setHeight(99)
    else
        widget('commentTitle'):setMarginTop(bot and 115 or 252)
        widget('commentView'):setMarginTop(bot and 116 or 253)
        widget('commentView'):setHeight(bot and 271 or 134)
    end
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

local function openRuleReport(reportType, targetName, statement, statementId)
    if not g_game.isOnline() or not targetName or targetName == '' then
        return
    end

    closeRuleReport()
    createWindow()
    report = { type = reportType, name = targetName, translation = '', comment = '', statement = statement,
        statementId = statementId or 0 }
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

-- statement: what the player said; statementId: the id the server sent with it (packet 0xAA TALK)
function showStatementReport(targetName, statement, statementId)
    if not statement or statement == '' then
        return
    end
    openRuleReport(REPORT_TYPE_STATEMENT, targetName, statement, statementId)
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

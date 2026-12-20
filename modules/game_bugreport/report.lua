-- "Report Name", "Report Statement", "Report Bot/Macro" and "Report Text": the three steps of the
-- official client.
-- Packet 0xF2 RULEVIOLATIONREPORT of 15.40: u8 type, u8 reason, string name, string comment,
-- string translation (not for bot), u32 id (statement, hireling and text).
-- Types: 0 name, 1 statement, 2 bot, 3 name of a hireling, 4 text.
-- Canary reads it in parseRuleViolationReport and answers with a message.
-- Report Text: the item menu sends 0x9D GETTEXTFORREPORT, the server answers 0x81 TEXTFORREPORT
-- (id, text, name of who wrote it) and only then the window opens (g_game.onTextForReport).

local CLIENT_RULE_VIOLATION_REPORT = 0xF2
local REPORT_TYPE_NAME = 0
local REPORT_TYPE_STATEMENT = 1
local REPORT_TYPE_BOT = 2
-- the name of a hireling: same rules and same window as the name of a player, plus the id of the
-- creature (official client: TGameActionReportHireling, action 0x9b, opens the dialog with type 3)
local REPORT_TYPE_HIRELING = 3
-- the official client sends 4 for a text (FUN_140483050: action 0x9c opens the dialog with type 4)
local REPORT_TYPE_TEXT = 4
local MAX_TEXT_LENGTH = 300

-- colour of a TibiaText* style of the design system (data/styles/components/text.otui), so no hex lives here
local function roleColor(style)
    local node = g_ui.getStyle(style)
    return node and node.color
end

-- code: ReportReason_t of Canary.
-- Names: captions, codes and order of client.exe 15.40 (FUN_1406b0410); the explanations are the
-- official ones, word by word (client.en.qm, keys *_name_example)
local REASONS = {
    [REPORT_TYPE_NAME] = {
        { 'insulting', 0, [[
Names can be reported if they contain very rude and offensive vocabulary or have been created to insult other character names.

Examples:

Illegal - You can report names like:
Stupid Retard, Katie the Moron, Dickhead

Legal - Names like the following are legal and must not be reported:
Noob, Crazy Guy, Silly Gerta, Charlie the fool]] },
        { 'racist', 0, [[
Names can be reported if they reflect prejudice or hatred against people from other races or other countries.

Examples:

Illegal - You can report names like:
Jew hater, White Power, Niggerkiller, Stupid Polak

Legal - Names like the following are legal and must not be reported:
Polish warrior, Tiago de Brasilia, Black Fighter]] },
        { 'sexually related', 0, [[
Names can be reported if they refer to sex, a sexual orientation or intimate body parts. Also names of well-known prostitutes or porn stars may be reported.

Examples:

Illegal - You can report names like:
Sixty-nine, Hetero Guy, Nipple, Breastfeeder

Legal - Names like the following are legal and must not be reported:
Sweet Kiss, Macho, Long Legs]] },
        { 'drug-related', 0, [[
Names can be reported if they explicitly relate to drugs and other illegal substances or to well-known drug dealers. The same is true for names that refer to alcoholism.

Examples:

Illegal - You can report names like:
Junkie, Weedsmoker, Pablo Escobar, Alcoholic

Legal - Names like the following are legal and must not be reported:
Water pipe, Tobacco Man, Rum bottle, Drunk Dwarf]] },
        { 'harassing', 0, [[
Names can be reported if they have been made to harass other players or to threaten other players in real life.

Examples:

Illegal - You can report names like:
Ikillyou Reallife, Wheelchair Marcin

Legal - Names like the following are legal and must not be reported:
Tomurka's friend, Bubble Two]] },
        { 'generally objectionable', 0, [[
Names can be reported if they are distasteful and likely to offend people, e.g. references to body fluids, excrements, serious diseases or organised crime, also names of contemporary persons known for serious crimes or inhuman actions.

Examples:

Illegal - You can report names like:
Snot, Moe the Mongolist, Mafia Hitman, Hitler

Legal - Names like the following are legal and must not be reported:
Vial of Blood, Blind beggar, Genghis Khan]] },
        { 'advertising brand, product or service of a third party', 2, [[
Names can be reported if they contain advertising for worldwide known products, services or companies including titles of other online games.

Examples:

Illegal - You can report names like:
Nike Shoes, Siemens, Frank Google, World of Warcraft

Legal - Names like the following are legal and must not be reported:
Goddess Nike, Jennifer Lopez, Harry Potter, Real Madrid]] },
        { 'advertising content which is not related to the game', 2, [[
Names can be reported if they contain advertising for content which is not related to the game.

Examples:

Illegal - You can report names like:
Mobile Sale, Buy headset, Sell My Car

Legal - Names like the following are legal and must not be reported:
Merchant, Potionbuyer]] },
        { 'advertising a trade for real money', 2, [[
Names can be reported if they contain advertising that imply the selling or buying of Tibia items for real life money.

Examples:

Illegal - You can report names like:
Premium Seller, Goldseller

Legal - Names like the following are legal and must not be reported:
Trader Frank, Goldcoin Collector]] },
        { 'religious or political view', 3, [[
Names can be reported if they refer to a specific religion or to a person or position that is connected to a certain religion. The same is true for names that express political views or refer to contemporary and well-known politicians.

Examples:

Illegal - You can report names like:
Hindu Master, Jesus Christ, Pope Frank, Anarchist, Lula da Silva

Legal - Names like the following are legal and must not be reported:
Jesus Gonzales, Elfish Priest, God of War, Satan, Abraham Lincoln]] },
        { 'supporting rule violation', 4, [[
Names can be reported if they support a rule break, encourage others to break a Tibia Rule or announce or imply a violation of the Tibia Rules. The same is true for names that have been created to fake an official position.

Examples:

Illegal - You can report names like:
Sellacc, Spam Sponsor, Bothater, God Durin, System Admin, Senator Kate

Legal - Names like the following are legal and must not be reported:
Evil Thief, Bad Guy, Steve Johnson, God of War, Count Stephan]] },
    },
    -- captions and explanations are the ones of the official client (client.en.qm); the order of
    -- the list and the code sent with each rule are the ones of client.exe 15.40 (FUN_1406b0410,
    -- the list of each report type). The codes are the same ones Canary reads (RuleViolationReasons_t)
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
        { 'religious or political view', 8,
            'Statements can be reported if they deal with controversial topics like religion and ' ..
            'politics.' },
        { 'off-topic public statements in a channel or board', 8,
            'Statements can be reported if they have been made in the wrong channel or on the wrong ' ..
            'board, e.g. trade messages in the help channel.' },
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
        { 'violating applicable law', 20,
            'Statements can be reported if they violate any applicable law or prove that an ' ..
            'applicable law has been or is planned to be violated.' },
        { 'violating the Tibia Service Agreement', 20,
            'Statements can be reported if they violate the Tibia Service Agreement or prove that the ' ..
            'Tibia Service Agreement has been be violated or is planned to be violated.' },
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

-- A text has the rules of a statement without the five that only make sense in a chat
-- (client.exe 15.40, FUN_1406b0410: 22 rules, same order, same codes and same explanations)
local NOT_FOR_TEXT = {
    ['excessively repeating identical or similar statements'] = true,
    ['using badly formatted or nonsensical text'] = true,
    ['off-topic public statements in a channel or board'] = true,
    ['violating language restriction'] = true,
    ['false information to CipSoft'] = true,
}
REASONS[REPORT_TYPE_HIRELING] = REASONS[REPORT_TYPE_NAME]
REASONS[REPORT_TYPE_TEXT] = {}
for _, reason in ipairs(REASONS[REPORT_TYPE_STATEMENT]) do
    if not NOT_FOR_TEXT[reason[1]] then
        table.insert(REASONS[REPORT_TYPE_TEXT], reason)
    end
end

local TITLES = {
    [REPORT_TYPE_NAME] = { window = 'Report Name', summary = 'Name' },
    [REPORT_TYPE_STATEMENT] = { window = 'Report Statement', summary = 'Statement', quoted = 'Statement:',
        details = 'Add details on the statement report.', id = true },
    [REPORT_TYPE_BOT] = { window = 'Report Bot/Macro', summary = 'Bot/Macro' },
    [REPORT_TYPE_HIRELING] = { window = 'Report Name', summary = 'Name', id = true },
    [REPORT_TYPE_TEXT] = { window = 'Report Text', summary = 'Text', quoted = 'Text:',
        details = 'Add details on the text report.', id = true },
}

-- The official client refuses to open a new report for 10 minutes after one was sent
-- (FUN_1404836d0: secsTo < 600, text new_report_too_soon_error, message mode 0x1e: the status
-- message, white at the bottom of the game window and in the console)
local REPORT_WAIT = 600
local lastReportTime = nil

local window = nil
local report = nil

local function widget(id)
    return window:recursiveGetChildById(id)
end

local function input(id)
    return widget(id):getChildById('input')
end

-- The explanation in the language of the client, line by line. The lists of example names (the
-- line right under another one) stay as the official client writes them
local function explain(text)
    local lines, previous = {}, ''
    for line in (text .. '\n'):gmatch('(.-)\n') do
        table.insert(lines, (#line > 0 and #previous == 0) and tr(line) or line)
        previous = line
    end
    return table.concat(lines, '\n')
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
        row:setText(tr(entry.text))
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
    -- as in the official client: only what the player typed. What was said or written is found by
    -- the server under the id at the end of the packet (Canary keeps it since 2026-12-06)
    msg:addString(report.comment)
    if report.type ~= REPORT_TYPE_BOT then
        msg:addString(report.translation)
    end
    -- the id of the statement (0xAA TALK), of the hireling (its creature) or of the text (0x96 or 0x81)
    if TITLES[report.type].id then
        msg:addU32(report.statementId)
    end
    protocol:send(msg)
    lastReportTime = os.time()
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
    -- ReportViolationDialog.qml l.313: textColors "Error" or "Dialog", read from the design system styles
    notice:setColor(roleColor(empty and 'TibiaTextError' or 'TibiaText'))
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
        setReadOnlyText('description', report.reason and explain(REASONS[report.type][report.reason][3]) or '')
    elseif step == 2 then
        local details = TITLES[report.type].details
        text = details and tr(details) or tr('Add details on the report of "%s".', report.name)
        updateDetails()
    else
        text = tr('Please verify your %s report. If everything is correct, click on "Send" to forward the report ' ..
            'to customer support.', tr(TITLES[report.type].summary))
        widget('name'):setText(report.name)
        widget('reason'):setText(tr(REASONS[report.type][report.reason][1]))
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
-- a statement or text report also shows what was said or written in the summary
local function layoutForType()
    local bot = report.type == REPORT_TYPE_BOT
    local statement = TITLES[report.type].quoted ~= nil
    for _, id in ipairs({ 'translationLabel', 'translation', 'translationLeft', 'translationTitle',
        'translationView' }) do
        widget(id):setVisible(not bot)
    end
    widget('statementTitle'):setVisible(statement)
    if statement then
        widget('statementTitle'):setText(tr(TITLES[report.type].quoted))
    end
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

    if lastReportTime and os.time() - lastReportTime < REPORT_WAIT then
        modules.game_textmessage.displayLocalMessage(tr('Report failed. Please wait a few minutes before you ' ..
            'report again as your previous report is currently still processed.'), true)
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

-- a new session starts without the wait between reports
function resetReportWait()
    lastReportTime = nil
end

function showNameReport(targetName)
    openRuleReport(REPORT_TYPE_NAME, targetName)
end

-- "Report Name" of the menu of a hireling; creatureId goes at the end of the packet
function showHirelingReport(targetName, creatureId)
    openRuleReport(REPORT_TYPE_HIRELING, targetName, nil, creatureId)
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

-- answer of the server to "Report Text" (0x81): author is who wrote the text of the item
function showTextReport(author, text, textId)
    if not text or text == '' then
        return
    end
    openRuleReport(REPORT_TYPE_TEXT, author, text, textId)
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

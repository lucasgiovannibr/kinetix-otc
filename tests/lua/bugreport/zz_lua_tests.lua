-- Report Statement offline tests: the 0xAA talk packet goes through the C++ reader and the 0xF2 report is
-- checked byte by byte against the official 15.40 layout.
--   powershell -File tools\run_lua_tests.ps1 -Suite bugreport
-- Each result goes to the log as "LUATEST PASS|FAIL <name>". Nothing here talks to a real server.

local passed, failed = 0, 0

local function report(name, ok, detail)
    if ok then
        passed = passed + 1
        g_logger.info('LUATEST PASS ' .. name)
    else
        failed = failed + 1
        g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(detail or ''))
    end
end

local function test(name, fn)
    report(name, pcall(fn))
end

local function eq(actual, expected, label)
    if actual ~= expected then
        error((label or 'value') .. ': expected ' .. tostring(expected) .. ', got ' .. tostring(actual), 2)
    end
end

local function b8(v) return string.char(v % 256) end
local function b16(v) return b8(v) .. b8(math.floor(v / 256)) end
local function b32(v) return b16(v % 65536) .. b16(math.floor(v / 65536)) end
local function bstr(s) return b16(#s) .. s end

local function run(finish)
    local bugreport = modules.game_bugreport

    -- 0xAA TALK: u32 statement id, string name, u8 suffix (only with an id), u16 level, u8 mode, [mode data],
    -- string text. Mode 4 is a private message (no extra field), mode 1 is "say" (position)
    local function talk(id, name, mode, text, extra)
        return b8(0xAA) .. b32(id) .. bstr(name) .. (id > 0 and b8(0) or '') .. b16(50) .. b8(mode) .. (extra or '') ..
            bstr(text)
    end
    test('C++ 0xAA: the statement id reaches g_game.onTalk, also on the packet after it', function()
        local talks = {}
        local handlers = { onTalk = function(...) talks[#talks + 1] = { ... } end }
        connect(g_game, handlers)
        local ok, err = pcall(function()
            ProtocolGame.create():parseTestBuffer(talk(70001, 'Bob', 4, 'first') ..
                talk(0, 'Ann', 1, 'second', b16(100) .. b16(200) .. b8(7)) .. talk(70003, 'Cid', 4, 'third'))
        end)
        disconnect(g_game, handlers)
        assert(ok, err)
        eq(#talks, 3, 'talks')
        eq(talks[1][1], 'Bob', 'name'); eq(talks[1][4], 'first', 'text'); eq(talks[1][7], 70001, 'statement id')
        eq(talks[2][4], 'second', 'text 2'); eq(talks[2][7], 0, 'no statement id')
        eq(talks[3][4], 'third', 'text 3'); eq(talks[3][7], 70003, 'statement id 3')
    end)

    local sent = {}
    local protocolOriginal, onlineOriginal = g_game.getProtocolGame, g_game.isOnline
    g_game.getProtocolGame = function() return { send = function(_, out) sent[#sent + 1] = out:getBuffer() end } end
    g_game.isOnline = function() return true end

    local function window()
        for _, child in ipairs(g_ui.getRootWidget():getChildren()) do
            if child:getStyleName() == 'RuleReportWindow' then
                return child
            end
        end
    end
    local function w(id) return window():recursiveGetChildById(id) end

    test('Report Statement opens with the official title and reasons, Next waits for a reason', function()
        bugreport.showStatementReport('Bob', 'buy gold at example', 70001)
        assert(window(), 'window not created')
        eq(window():getText(), 'Report Statement')
        local rows = w('reasons'):getChildById('rows'):getChildren()
        eq(#rows, 27, 'reasons')
        eq(rows[1]:getText(), 'insulting')
        eq(rows[11]:getText(), 'advertising a trade for real money')
        eq(w('next'):isEnabled(), false, 'next before choosing')
        rows[11].onClick()
        eq(w('next'):isEnabled(), true, 'next after choosing')
    end)

    test('details: translation and comment are shown, the comment is required', function()
        w('next').onClick()
        eq(w('detailsPage'):isVisible(), true, 'step 2')
        eq(w('translation'):isVisible(), true, 'translation box')
        eq(w('step'):getText(), 'Step 2 of 3:\nAdd details on the statement report.')
        eq(w('next'):isEnabled(), false, 'empty comment')
        w('translation'):getChildById('input'):setText('compre ouro')
        w('comment'):getChildById('input'):setText('seen twice')
        eq(w('next'):isEnabled(), true, 'with comment')
    end)

    test('summary shows the statement', function()
        w('next').onClick()
        eq(w('summaryPage'):isVisible(), true, 'step 3')
        eq(w('statementView'):isVisible(), true, 'statement box')
        eq(w('statementView'):getChildById('input'):getText(), 'buy gold at example')
        eq(w('name'):getText(), 'Bob')
        eq(w('reason'):getText(), 'advertising a trade for real money')
    end)

    test('0xF2 statement: type 1, reason, name, comment, translation, u32 statement id', function()
        w('send').onClick()
        eq(#sent, 1, 'packets')
        local comment = '[advertising a trade for real money] seen twice [statement: buy gold at example]'
        eq(sent[1], b8(0xF2) .. b8(1) .. b8(7) .. bstr('Bob') .. bstr(comment) .. bstr('compre ouro') .. b32(70001))
        eq(window(), nil, 'window closed')
    end)

    test('0xF2 name: type 0 keeps the translation and has no statement id', function()
        sent = {}
        bugreport.showNameReport('Bob')
        eq(w('statementView'):isVisible(), false, 'no statement box')
        w('reasons'):getChildById('rows'):getChildren()[1].onClick()
        w('next').onClick()
        w('comment'):getChildById('input'):setText('bad')
        w('next').onClick()
        w('send').onClick()
        eq(sent[1], b8(0xF2) .. b8(0) .. b8(0) .. bstr('Bob') .. bstr('[insulting] bad') .. bstr(''))
    end)

    test('0xF2 bot: type 2 has neither translation nor statement id', function()
        sent = {}
        bugreport.showBotReport('Bob')
        eq(w('translation'):isVisible(), false, 'no translation box')
        w('next').onClick()
        w('comment'):getChildById('input'):setText('runs in circles')
        w('next').onClick()
        w('send').onClick()
        eq(sent[1], b8(0xF2) .. b8(2) .. b8(13) .. bstr('Bob') .. bstr('runs in circles'))
    end)

    test('a statement without text opens nothing', function()
        bugreport.showStatementReport('Bob', '', 5)
        eq(window(), nil)
    end)

    g_game.getProtocolGame, g_game.isOnline = protocolOriginal, onlineOriginal
    bugreport.closeRuleReport()
    finish()
end

function init()
    scheduleEvent(function()
        local ok, err = pcall(run, function()
            g_logger.info(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
            scheduleEvent(function() g_app.exit() end, 300)
        end)
        if not ok then
            failed = failed + 1
            g_logger.info('LUATEST FAIL setup ' .. tostring(err))
            g_logger.info(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
            scheduleEvent(function() g_app.exit() end, 300)
        end
    end, 3000)
end

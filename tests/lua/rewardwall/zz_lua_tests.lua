-- Reward Wall offline tests: 0xE4 is simulated with a message that checks the type of each read, 0xE2 and 0xDE
-- by their g_game events.
--   powershell -File tools\run_lua_tests.ps1 -Suite rewardwall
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

local function has(text, part, label)
    if not tostring(text):find(part, 1, true) then
        error((label or 'text') .. ': "' .. tostring(text) .. '" does not contain "' .. part .. '"', 2)
    end
end

-- 0xE4 in the official 15.40 order: every item is { type, value }
local function packet(streak)
    local p = {}
    local function u8(v) p[#p + 1] = { 'u8', v } end
    local function u16(v) p[#p + 1] = { 'u16', v } end
    local function u32(v) p[#p + 1] = { 'u32', v } end
    local function str(v) p[#p + 1] = { 'str', v } end
    local function count(kind, free, premium)
        u8(1); u8(kind); u8(free)
        u8(1); u8(kind); u8(premium)
    end
    local function boost(free, premium)
        u8(1); u8(3); u16(30); u16(free)
        u8(1); u8(3); u16(30); u16(premium)
    end
    u8(7)
    count(4, 2, 4) -- cosmetic tokens
    count(2, 1, 2) -- prey wildcards
    for _ = 1, 2 do -- temple teleport scroll, free and premium
        u8(1); u8(1); u16(25718); str('temple teleport scroll'); u8(1)
    end
    boost(10, 25)
    count(4, 3, 6)
    count(2, 1, 2)
    boost(20, 50)
    -- Reward Streak Bonus table and current streak
    u8(7)
    for chance = 1, 7 do u32(chance) end
    u16(streak)
    return p
end

local function fakeMessage(items)
    local pos = 0
    local msg = {}
    local function take(kind)
        pos = pos + 1
        local item = items[pos]
        if not item then
            error('read past the end of the packet (item ' .. pos .. ', wanted ' .. kind .. ')', 3)
        end
        if item[1] ~= kind then
            error('item ' .. pos .. ' is ' .. item[1] .. ' but the client read ' .. kind, 3)
        end
        return item[2]
    end
    msg.getU8 = function() return take('u8') end
    msg.getU16 = function() return take('u16') end
    msg.getU32 = function() return take('u32') end
    msg.getString = function() return take('str') end
    msg.consumed = function() return pos == #items end
    return msg
end

local function run(finish)
    assert(modules.game_rewardwall and modules.game_rewardwall.rewardWallController, 'module not loaded')
    g_game.setClientVersion(g_game.getFixedClientVersion())
    g_game.setProtocolVersion(1540)
    modules.client_locales.setLocale('en')

    local balances = { [ResourceTypes.DAILYREWARD_STREAK] = 2, [ResourceTypes.DAILYREWARD_JOKERS] = 3 }
    local premium = false
    local player = {
        isPremium = function() return premium end,
        getResourceBalance = function(_, resource) return balances[resource] or 0 end
    }
    g_game.getLocalPlayer = function() return player end
    local claims = {}
    g_game.requestGetRewardDaily = function(shrine) claims[#claims + 1] = shrine end
    g_game.sendOpenRewardWall = function() end

    -- capture the handler that the module registers for 0xE4
    local handler
    local register = ProtocolGame.registerOpcode
    ProtocolGame.registerOpcode = function(opcode, callback)
        if opcode == 0xE4 then handler = callback end
        return register(opcode, callback)
    end
    g_modules.getModule('game_rewardwall'):reload()
    ProtocolGame.registerOpcode = register
    assert(handler, 'the 0xE4 handler was not registered')

    local controller = modules.game_rewardwall.rewardWallController
    controller:onGameStart()
    local window = controller.ui
    local bonus = window.bonus
    local daily = window.daily

    -- the box that a claim opens (displayGeneralBox), caught instead of shown
    local boxes = {}
    local env = modules.game_rewardwall
    env.displayGeneralBox = function(title, text, buttons)
        boxes[#boxes + 1] = { title = title, text = text, buttons = buttons }
        return { destroy = function() end }
    end

    -- shrine, next reward time, day index, taken, message, u16 of the state, deadline, streak, streak state
    local function wall(shrine, taken, stateU16, streak)
        local now = os.time()
        signalcall(g_game.onOpenRewardWall, shrine, taken and now + 3600 or 0, 0, taken and 1 or 0, '', stateU16,
            taken and 0 or now + 7200, streak, taken and 0 or 2)
    end

    -- every field of 0xE2; times in seconds from now
    local function state(f)
        local now = os.time()
        signalcall(g_game.onOpenRewardWall, f.shrine or 0, f.nextIn and now + f.nextIn or 0, f.day or 0, f.dayState or 0,
            f.message or '', f.jokers or 0, f.left and now + f.left or 0, f.streak or 5, f.streakState or 2)
    end
    local function day(index) return daily:getChildById('day' .. index) end
    local function bar(index) return daily:getChildById('state' .. index) end
    local function claim(index) return daily:getChildById('claim' .. index) end
    local function hoverText(widget)
        widget.onHoverChange(widget, true)
        local text = daily.info:getText()
        widget.onHoverChange(widget, false)
        eq(daily.info:getText(), '', 'text after the mouse left')
        return text
    end

    test('0xE4 is read in the official order, table and streak included', function()
        local msg = fakeMessage(packet(3))
        handler(nil, msg)
        assert(msg.consumed(), 'bytes left over or missing')
    end)

    test('streak bonus text comes from the table', function()
        wall(0, false, 0, 3)
        has(bonus.bonusText:getText(), 'grants you a 3% chance')
        wall(0, false, 0, 30)
        has(bonus.bonusText:getText(), 'grants you a 7% chance', 'streak above the table')
        wall(0, false, 0, 0)
        eq(bonus.bonusText:getText(), 'You currently have no Reward Streak Bonus.')
    end)

    test('the u16 of 0xE2 is the jokers needed and the balance is the resource 0x15', function()
        wall(0, false, 1, 5)
        eq(bonus.jokers:getText(), '1', 'needed')
        eq(window.jokerBalance:getText(), '3', 'balance')
        has(bonus.claimInfo:getTooltip(), 'To prevent a reset of your reward streak, 1 Daily Reward Joker will be used.')
        wall(0, false, 0, 5)
        eq(bonus.jokers:getText(), '0', 'needed')
        eq(bonus.claimInfo:getTooltip():find('To prevent', 1, true), nil, 'no joker needed')
        has(bonus.jokerInfo:getTooltip(), 'Characters can have up to 3 jokers.')
    end)

    test('more jokers needed than owned: red, and ">3" above the limit', function()
        balances[ResourceTypes.DAILYREWARD_JOKERS] = 1
        state({ jokers = 1, left = 7200 })
        eq(bonus.jokers:isOn(), false, 'enough')
        state({ jokers = 2, left = 7200 })
        eq(bonus.jokers:isOn(), true, 'not enough')
        eq(bonus.jokers:getText(), '2')
        state({ jokers = 4, left = 7200 })
        eq(bonus.jokers:getText(), '>3')
        balances[ResourceTypes.DAILYREWARD_JOKERS] = 3
    end)

    test('official reward texts of the days, free and Premium', function()
        state({ left = 7200 })
        local free = { '2 Cosmetic Tokens (with Premium: 4)', '1x Prey Wildcard (with Premium: 2)', '1 Temple Teleport Scroll',
            '30 minutes XP Boost 10% (with Premium: 25%)' }
        for index, text in ipairs(free) do
            eq(hoverText(day(index).frame), 'You get:\n\149 ' .. text, 'day ' .. index)
        end
        eq(day(4).frame.content.amount:getText(), '10%', 'amount')
        premium = true
        state({ left = 7200 })
        eq(hoverText(day(1).button), 'You get:\n\149 4 Cosmetic Tokens', 'Premium')
        eq(hoverText(day(4).frame), 'You get:\n\149 30 minutes XP Boost 25%', 'Premium')
        eq(day(1).button.content.banner:isExplicitlyVisible(), true, 'banner')
        eq(daily.premiumButton:isOn(), true, 'Premium button')
        premium = false
        state({ left = 7200 })
        eq(day(1).button.content.banner:isExplicitlyVisible(), false, 'banner')
    end)

    test('texts of the bars: panel, shrine, locked, collected and next ones', function()
        state({ left = 7290 })
        has(hoverText(claim(1)), 'The daily reward can be claimed now.\nIf you claim this reward now, it will cost you one')
        has(hoverText(claim(1)), 'Hurry! Claim your daily reward at latest in 2h 1min (before')
        has(bonus.claimInfo:getTooltip(), 'at latest in 2h 1min (before')
        state({ shrine = 1, left = 7200 })
        has(hoverText(claim(1)), "So it's absolutely free!")
        state({ day = 1, dayState = 1, nextIn = 3690, streakState = 0 })
        has(hoverText(bar(2)), 'Come back in 1h 1m to claim')
        has(hoverText(bar(1)), 'You have already collected this daily reward.')
        has(hoverText(bar(3)), 'This daily reward is still locked.')
    end)

    test('a day is a bar while locked and a button once it can be claimed', function()
        local function shown(index)
            return (bar(index):isExplicitlyVisible() and 'bar ' or '') .. (claim(index):isExplicitlyVisible() and 'claim ' or '')
                .. (day(index).button:isExplicitlyVisible() and 'button' or '') .. (day(index).frame:isExplicitlyVisible() and 'frame' or '')
        end
        state({ day = 1, dayState = 1, nextIn = 3690, streakState = 0 })
        eq(shown(1), 'bar frame')
        eq(shown(2), 'bar frame')
        eq(bar(2).time:getText(), '1h 1m')
        eq(bar(1).icon:getImageSource():find('icon-checkmark', 1, true) ~= nil, true, 'collected')
        eq(bar(3).icon:getImageSource():find('icon-lock-red', 1, true) ~= nil, true, 'locked')
        eq(day(2).dither:isExplicitlyVisible(), false, 'current')
        eq(day(1).dither:isExplicitlyVisible(), true, 'collected')
        state({ day = 1, left = 7200 })
        eq(shown(2), 'claim button')
        eq(shown(3), 'bar frame')
    end)

    test('the five states of the streak', function()
        local function look() return bonus.claimState.time:getText(), bonus.claimState.icon:getImageSource() or '' end
        local function check(f, text, icon, tooltip)
            state(f)
            local time, image = look()
            eq(time, text, 'text')
            eq(icon == '' and image == '' or icon ~= '' and image:find(icon, 1, true) ~= nil, true, 'icon ' .. image)
            has(bonus.claimInfo:getTooltip(), tooltip)
        end
        check({ streakState = 0, nextIn = 60, dayState = 1 }, '', 'icon-checkmark', 'Congratulations! You claimed')
        check({ streakState = 1, jokers = 2 }, 'expired', '', 'at least 2 Daily Reward Jokers to keep')
        check({ streakState = 2, left = 7290 }, '2h 1m', '', 'Hurry!')
        check({ streakState = 2, left = 30 }, '< 1 min', '', 'at latest in less than one minute (')
        check({ streakState = 3 }, '', 'icon-lock-red', 'currently paused')
        check({ streakState = 4, streak = 0 }, '', 'icon-checkmark', 'Welcome to the Reward Wall!')
    end)

    test('loop arrow is lit when the cycle starts again, not for the first reward ever', function()
        local function lit() return daily.loop:getImageSource():find('loop-active', 1, true) ~= nil end
        state({ day = 0, streak = 7 }) eq(lit(), true, 'again')
        state({ day = 0, streak = 0 }) eq(lit(), false, 'first')
        state({ day = 3, streak = 7 }) eq(lit(), false, 'middle')
    end)

    test('claim asks outside a shrine, with the official texts', function()
        state({ left = 7200 })
        balances[ResourceTypes.DAILYREWARD_STREAK] = 0
        claim(1).onClick()
        local box = boxes[#boxes]
        eq(box.title, 'Warning: No Sufficient Instant Reward Access')
        has(box.text, 'Remember! You can always collect your daily reward for free')
        has(box.text, '\n\nYou do not have an Instant Reward Access.')
        balances[ResourceTypes.DAILYREWARD_STREAK] = 1
        claim(1).onClick()
        has(boxes[#boxes].text, 'using your last Instant Reward Access?')
        balances[ResourceTypes.DAILYREWARD_STREAK] = 2
        day(1).button.onClick()
        has(boxes[#boxes].text, 'You currently own 2x Instant Reward Access.')
        eq(#claims, 0, 'nothing sent before the answer')
        boxes[#boxes].buttons[1].callback()
        eq(#claims, 1, 'claims')
        eq(claims[1], 1, 'byte outside a shrine')
    end)

    test('day state of 0xE2: 1 asks with the message of the server, 2 refuses', function()
        claims = {}
        state({ shrine = 1, left = 7200, dayState = 2, message = 'No room.' })
        claim(1).onClick()
        eq(boxes[#boxes].title, 'Reward Not Collectable')
        eq(boxes[#boxes].text, 'No room.')
        eq(#boxes[#boxes].buttons, 1, 'only Ok')
        eq(#claims, 0, 'refused')
        state({ shrine = 1, left = 7200, dayState = 1, message = 'Are you sure?' })
        claim(1).onClick()
        eq(boxes[#boxes].title, 'Warning')
        eq(boxes[#boxes].text, 'Are you sure?')
        boxes[#boxes].buttons[1].callback()
        eq(#claims, 1, 'claims after Ok')
    end)

    test('claim sends 0 at a shrine without asking; a locked day sends nothing', function()
        claims = {}
        local asked = #boxes
        wall(1, false, 0, 5)
        day(1).button.onClick()
        eq(#claims, 1, 'claims')
        eq(claims[1], 0, 'shrine byte')
        eq(#boxes, asked, 'no box')
        state({ shrine = 1, nextIn = 3600, dayState = 1, streakState = 0 })
        claim(1).onClick()
        eq(#claims, 1, 'locked')
    end)

    test('history table: rows, first one chosen, support entries in green with a tooltip', function()
        g_game.requestOpenRewardHistory = function() end
        state({ left = 7200 })
        controller:onClickHistory()
        eq(window.history:isExplicitlyVisible(), true, 'history')
        eq(daily:isExplicitlyVisible(), false, 'daily')
        eq(window.historyButton:getText(), 'Back')
        signalcall(g_game.onRewardHistory, { { os.time(), false, 'Claimed reward no.1.', 3 }, { os.time(), true, 'Set.', 12 } })
        local view = window.history.table
        eq(#view.rows, 2, 'rows')
        eq(view:getSelectedRow(), view.rows[1], 'chosen')
        eq(view.rows[1]:getChildByIndex(2):getText(), '3')
        eq(view.rows[2]:getChildByIndex(3):getText(), 'Set.')
        eq(view.rows[1]:getChildByIndex(3):isOn(), false, 'normal')
        eq(view.rows[2]:getChildByIndex(3):isOn(), true, 'support')
        has(view.rows[2]:getChildByIndex(2):getTooltip(), 'customer support')
        controller:onClickHistory()
        eq(daily:isExplicitlyVisible(), true, 'back')
        eq(window.historyButton:getText(), 'History')
    end)

    -- The C++ readers (parseOpenRewardWall, parseResourceBalance) over real bytes. Every packet is followed by
    -- a second one: if the first reader takes a byte too many or too few, the second event comes out wrong.
    local function b8(v) return string.char(v % 256) end
    local function b16(v) return b8(v) .. b8(math.floor(v / 256)) end
    local function b32(v) return b16(v % 65536) .. b16(math.floor(v / 65536)) end
    local function bstr(s) return b16(#s) .. s end
    local function feed(bytes)
        local walls, balances = {}, {}
        local handlers = {
            onOpenRewardWall = function(...) walls[#walls + 1] = { ... } end,
            onResourcesBalanceChange = function(value, _, kind) balances[#balances + 1] = { kind, value } end
        }
        connect(g_game, handlers)
        local ok, err = pcall(function() ProtocolGame.create():parseTestBuffer(bytes) end)
        disconnect(g_game, handlers)
        assert(ok, err)
        return walls, balances
    end
    -- fields of g_game.onOpenRewardWall: shrine, next time, day, state, message, u16, deadline, streak, streak state
    local function wallIs(event, expected)
        assert(event, 'no onOpenRewardWall')
        for index, value in ipairs(expected) do
            eq(event[index], value, 'field ' .. index)
        end
    end

    test('C++ 0xE2: reward available, streak state 2 reads deadline and jokers needed', function()
        local walls, balances = feed(b8(0xE2) .. b8(1) .. b32(1000) .. b8(3) .. b8(0) .. b8(2) .. b32(5000) ..
            b16(1) .. b16(12) .. b8(0xEE) .. b8(0x59) .. b32(77))
        eq(#walls, 1, 'walls')
        wallIs(walls[1], { 1, 1000, 3, 0, '', 1, 5000, 12, 2 })
        eq(#balances, 1, 'balances')
        eq(balances[1][1], ResourceTypes.COSMETIC_TOKENS, 'resource')
        eq(balances[1][2], 77, 'value')
    end)

    test('C++ 0xE2: collected, message and streak state 0 with nothing after it', function()
        local walls, balances = feed(b8(0xE2) .. b8(0) .. b32(2000) .. b8(6) .. b8(1) .. bstr('wait') .. b8(0) ..
            b16(9) .. b8(0xEE) .. b8(ResourceTypes.DAILYREWARD_JOKERS) .. b32(2) .. b32(0))
        eq(#walls, 1, 'walls')
        wallIs(walls[1], { 0, 2000, 6, 1, 'wait', 0, 0, 9, 0 })
        eq(#balances, 1, 'balances')
        eq(balances[1][1], ResourceTypes.DAILYREWARD_JOKERS, 'resource')
        eq(balances[1][2], 2, 'value (u64)')
    end)

    test('C++ 0xE2: streak state 1 reads only the u16; state 2 of the day also carries the message', function()
        local walls = feed(b8(0xE2) .. b8(0) .. b32(0) .. b8(0) .. b8(0) .. b8(1) .. b16(2) .. b16(4) ..
            b8(0xE2) .. b8(1) .. b32(7) .. b8(1) .. b8(2) .. bstr('no') .. b8(3) .. b16(30))
        eq(#walls, 2, 'walls')
        wallIs(walls[1], { 0, 0, 0, 0, '', 2, 0, 4, 1 })
        wallIs(walls[2], { 1, 7, 1, 2, 'no', 0, 0, 30, 3 })
    end)

    test('C++ 0xEE: resource 0x59 has 32 bits and reaches Lua as Cosmetic Tokens', function()
        local _, balances = feed(b8(0xEE) .. b8(0x59) .. b32(123456) .. b8(0xEE) ..
            b8(ResourceTypes.DAILYREWARD_STREAK) .. b32(5) .. b32(0))
        eq(#balances, 2, 'balances')
        eq(balances[1][1], ResourceTypes.COSMETIC_TOKENS, 'resource')
        eq(balances[1][2], 123456, 'value')
        eq(balances[2][1], ResourceTypes.DAILYREWARD_STREAK, 'resource after it')
        eq(balances[2][2], 5, 'value after it')
    end)

    -- the controller creates the button in a later event of the game start
    scheduleEvent(function()
    local button = modules.game_mainpanel.getButton('rewardWall')
    test('0xDE highlights the main panel button while a reward waits', function()
        assert(button, 'button not created')
        signalcall(g_game.onDailyRewardCollectionState, 1)
        eq(button:getChildById('highlight'):isExplicitlyVisible(), true, 'waiting')
        eq(button:getChildById('brightButton'):isExplicitlyVisible(), true, 'waiting')
        signalcall(g_game.onDailyRewardCollectionState, 0)
        eq(button:getChildById('highlight'):isExplicitlyVisible(), false, 'collected')
    end)

    test('not on the main continent: the official box instead of the wall', function()
        local premium, wall = modules.game_premium, modules.game_rewardwall
        local reached, request = premium.hasReachedMain, g_game.sendOpenRewardWall
        local onMain, asked = false, 0
        premium.hasReachedMain = function() return onMain end
        g_game.sendOpenRewardWall = function() asked = asked + 1 end
        local ok, err = pcall(function()
            wall.hide()
            wall.toggle()
            eq(asked, 0, 'nothing asked')
            local shown = boxes[#boxes]
            eq(shown and shown.title, 'No Daily Rewards Available')
            eq(shown.text, 'Characters who have not reached the main continent cannot claim daily rewards.')
            wall.hide()
            onMain = true
            wall.toggle()
            eq(asked, 1, 'asked on the main continent')
        end)
        premium.hasReachedMain, g_game.sendOpenRewardWall = reached, request
        assert(ok, err)
    end)

    controller:onGameEnd()
    finish()
    end, 300)
end

function init()
    scheduleEvent(function()
        local ok, err = pcall(run, function()
            g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
            scheduleEvent(function() g_app.exit() end, 300)
        end)
        if not ok then
            failed = failed + 1
            g_logger.info('LUATEST FAIL setup ' .. tostring(err))
            g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
            scheduleEvent(function() g_app.exit() end, 300)
        end
    end, 3000)
end

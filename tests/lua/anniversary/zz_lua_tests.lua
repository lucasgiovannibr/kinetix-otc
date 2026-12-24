-- Anniversary Calendar offline tests: the 0x5A packet is simulated with a message that checks the type of each read.
--   powershell -File tools\run_lua_tests.ps1 -Suite anniversary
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

-- the packet in the order of the official client: every item is { type, value }
local function packet()
    local p = {}
    local function u8(v) p[#p + 1] = { 'u8', v } end
    local function s32(v) p[#p + 1] = { 's32', v } end
    local function u32(v) p[#p + 1] = { 'u32', v } end
    local function str(v) p[#p + 1] = { 'str', v } end
    u8(0); u8(7); u8(50); u8(4) -- help icon, XP percent, limit of Prey Wildcards, days
    -- day 1: claimed
    u8(1); s32(5); u8(string.byte('x')); str('Cosmetic Reward Tokens'); u8(1)
    u8(0); u8(0); u8(0); u8(0)
    -- day 2: available, 1h left. A percentage goes in tenths (1000 = 100%) and the type is the official number
    u8(1); s32(1000); u8(string.byte('%')); str('Weapon Proficiency XP for 2h'); u8(3)
    u8(2); u8(0); u8(1); u8(1); u32(3600)
    -- day 3: locked, unlocks in 2h
    u8(1); s32(1000); u8(string.byte('x')); str('Hunting Task Points'); u8(4)
    u8(3); u8(0); u8(0); u8(1); u32(7200)
    -- day 4: two rewards, available and asking for confirmation (a bonus is running)
    u8(2)
    s32(15); u8(string.byte('%')); str('Onslaught for 2h'); u8(10)
    s32(35); u8(string.byte('%')); str('Ruse for 2h'); u8(11)
    u8(2); u8(1); u8(0); u8(1); u32(3600)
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
    msg.getU32 = function()
        pos = pos + 1
        local item = items[pos]
        if not item or (item[1] ~= 'u32' and item[1] ~= 's32') then
            error('item ' .. pos .. ' is not a 32 bit number', 2)
        end
        return item[2]
    end
    msg.getString = function() return take('str') end
    msg.consumed = function() return pos == #items end
    return msg
end

local function run(finish)
    local mod = modules.game_anniversary
    assert(mod and mod.anniversaryController, 'module not loaded')
    g_game.setClientVersion(g_game.getFixedClientVersion())
    g_game.setProtocolVersion(1540)
    modules.client_locales.setLocale('en')

    -- capture the handler that the module registers for 0x5A
    local handler
    local register = ProtocolGame.registerOpcode
    ProtocolGame.registerOpcode = function(opcode, callback)
        if opcode == 0x5A then handler = callback end
        return register(opcode, callback)
    end
    g_modules.getModule('game_anniversary'):reload()
    ProtocolGame.registerOpcode = register
    assert(handler, 'the 0x5A handler was not registered')

    local controller = modules.game_anniversary.anniversaryController
    local msg = fakeMessage(packet())
    test('packet is read in the official order', function()
        handler(nil, msg)
        assert(msg.consumed(), 'bytes left over or missing')
        eq(controller.ui:isVisible(), true, 'every packet opens the window')
        eq(controller.ui.content.counter:getText(), '1', 'claims: the days in the claimed state')
        eq(controller.ui.content.counter:getImageSource():find('progressbar-tip-grey', 1, true) ~= nil, true, 'circle')
        eq(controller.ui.content.counter:getX(), controller.ui.content.bar:getX() + controller.ui.content.bar:getWidth(), 'after the bar')
        eq(controller.ui.content.xp:getText(), '+7%', 'XP percent of the packet')
    end)

    local cards = controller.ui.content.area.list:getChildren()
    test('four cards were created', function() eq(#cards, 4, 'cards') end)
    test('titles come from the index, not from the packet', function()
        eq(cards[1].title:getText(), 'December 01')
        eq(cards[2].title:getText(), 'December 02')
        eq(cards[3].title:getText(), 'December 03')
    end)
    test('unit character decides the reward text', function()
        eq(cards[1].amount:getText(), '+5 x')
        eq(cards[1].text:getText(), 'Cosmetic Reward Tokens')
        eq(cards[2].amount:getText(), '+100%')
        eq(cards[2].text:getText(), 'Weapon Proficiency XP for 2h')
    end)
    test('states of the claim buttons', function()
        eq(cards[1].claim:isEnabled(), false, 'claimed')
        eq(cards[1].claim:getText(), 'Claimed')
        eq(cards[2].claim:isEnabled(), true, 'available')
        eq(cards[3].claim:isEnabled(), false, 'locked')
        eq(cards[1].claim:getTooltip() or '', '', 'claimed has no tooltip')
        eq(cards[3].claim:getTooltip(), 'This reward is not available yet.', 'locked tooltip')
        eq(cards[4].outline:isOn(), false, 'day before today: no yellow border')
        eq(cards[4].timer:isChecked(), true, 'day before today: red time')
        eq(controller.ui.content.hint:isExplicitlyVisible(), false, 'help only with the claims for the mount')
    end)
    test('a day with several rewards shows all of them, percentages in tenths', function()
        eq(cards[4].amount:getText(), '+1.5%')
        eq(cards[4].text:getText(), 'Onslaught for 2h')
        local lines = {}
        for _, child in ipairs(cards[4]:getChildren()) do lines[child:getText()] = child end
        assert(lines['+3.5%'] and lines['Ruse for 2h'], 'second line')
        assert(lines['Ruse for 2h']:getMarginTop() > cards[4].text:getMarginTop(), 'below the first')
        eq(cards[4].help:isExplicitlyVisible(), false, 'help only above five rewards')
    end)
    test('claim is sent at once, or only after the confirmation when a bonus is running', function()
        local sent = {}
        local original = g_game.getProtocolGame
        g_game.getProtocolGame = function() return { send = function(_, out) sent[#sent + 1] = out end } end
        local root = g_ui.getRootWidget()
        local before = root:getChildCount()
        local ok, err = pcall(function()
            controller:claim(1)
            eq(#sent, 1, 'day without confirmation')
            controller:claim(3)
            eq(#sent, 1, 'day with confirmation waits for the answer')
            eq(root:getChildCount(), before + 1, 'confirmation window')
        end)
        g_game.getProtocolGame = original
        assert(ok, err)
    end)
    test('Prey Wildcards above the limit of 50: the window says how many are lost', function()
        local sent = {}
        local protocol, localPlayer, general = g_game.getProtocolGame, g_game.getLocalPlayer, displayGeneralBox
        local owned, shown = 45, nil
        g_game.getProtocolGame = function() return { send = function(_, out) sent[#sent + 1] = out end } end
        g_game.getLocalPlayer = function() return { getResourceBalance = function() return owned end } end
        local ok, err = pcall(function()
            local items = { { 'u8', 0 }, { 'u8', 1 }, { 'u8', 50 }, { 'u8', 1 }, { 'u8', 1 }, { 's32', 10 },
                { 'u8', string.byte('x') }, { 'str', 'Prey Wildcards' }, { 'u8', 2 }, { 'u8', 2 }, { 'u8', 0 }, { 'u8', 1 },
                { 'u8', 0 } }
            handler(nil, fakeMessage(items))
            local root = g_ui.getRootWidget()
            local before = root:getChildCount()
            controller:claim(0)
            eq(#sent, 0, 'waits for the answer')
            for _, child in ipairs(root:getChildren()) do
                if child.title and child.title.getText and child.title:getText() == 'Prey Wildcard Limit Reached' then shown = child end
            end
            assert(shown, 'window of the limit')
            owned = 40
            controller:claim(0)
            eq(#sent, 1, 'exactly 50 fits')
        end)
        g_game.getProtocolGame, g_game.getLocalPlayer = protocol, localPlayer
        assert(ok, err)
    end)
    test('missed day, more than five rewards, official icons and the help of the last day', function()
        local items = {}
        local function add(kind, value) items[#items + 1] = { kind, value } end
        add('u8', 1); add('u8', 30); add('u8', 50); add('u8', 3)
        add('u8', 1); add('s32', 200); add('u8', string.byte('x')); add('str', 'Bounty Points'); add('u8', 0)
        add('u8', 1); add('u8', 0); add('u8', 0); add('u8', 0)
        add('u8', 9)
        for kind = 6, 13 do add('s32', 500); add('u8', string.byte('%')); add('str', 'Reward ' .. kind); add('u8', kind) end
        add('s32', 1000); add('u8', string.byte('%')); add('str', 'Weapon Proficiency XP'); add('u8', 3)
        add('u8', 2); add('u8', 0); add('u8', 1); add('u8', 1); add('u32', 7200)
        add('u8', 1); add('s32', 1000); add('u8', string.byte('%')); add('str', 'Bounty Task XP for 2h'); add('u8', 8)
        add('u8', 3); add('u8', 0); add('u8', 0); add('u8', 1); add('u32', 86400)
        handler(nil, fakeMessage(items))
        local list = controller.ui.content.area.list:getChildren()
        eq(list[1].claim:getText(), 'Missed', 'button')
        eq(list[1].cover:isExplicitlyVisible(), true, 'covered')
        eq(list[1].missedOutline:isExplicitlyVisible(), true, 'red border')
        eq(list[1].stateText:isExplicitlyVisible(), false, 'no text beside it')
        eq(list[1].icon:getImageClip().x, 6 * 32, 'Bounty Points icon')
        eq(list[3].icon:getImageClip().x, 14 * 32, 'Bounty Task XP icon')
        eq(list[2].icon:getImageClip().x, 2 * 32, 'several rewards icon')
        eq(list[2].help:isExplicitlyVisible(), true, 'help icon')
        assert(list[2].help:getTooltip():find('+100% Weapon Proficiency XP', 1, true), 'all rewards in the help')
        local texts = {}
        for _, child in ipairs(list[2]:getChildren()) do texts[#texts + 1] = child:getText() end
        texts = table.concat(texts, '|')
        assert(texts:find('Reward 10', 1, true) and not texts:find('Reward 11', 1, true), 'five lines: ' .. texts)
        assert(texts:find('...', 1, true), 'line with ...')
        eq(controller.ui.content.hint:isExplicitlyVisible(), true, 'help beside the text')
    end)
    test('the calendar does not come over the question on the screen', function()
        eq(controller.ui:isVisible(), false)
    end)

    for _, child in ipairs(g_ui.getRootWidget():getChildren()) do
        if child ~= controller.ui and child:isVisible() and child.holder then child:hide() end
    end
    controller.ui:show()
    controller.ui:raise()
    scheduleEvent(function() g_app.doScreenshot('wtest_anniversary.png') end, 500)
    scheduleEvent(finish, 2200)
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

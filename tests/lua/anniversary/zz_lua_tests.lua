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
    u8(0); u8(1); u8(30); u8(3) -- open, claims, required, days
    -- day 1: claimed
    u8(1); s32(5); u8(string.byte('x')); str('Cosmetic Reward Tokens'); u8(1)
    u8(2); u8(0); u8(0); u8(0)
    -- day 2: available, 1h left
    u8(1); s32(100); u8(string.byte('%')); str('Weapon Proficiency XP for 2h'); u8(2)
    u8(1); u8(0); u8(1); u8(1); u32(3600)
    -- day 3: locked, unlocks in 2h
    u8(1); s32(1000); u8(string.byte('x')); str('Hunting Task Points'); u8(3)
    u8(0); u8(0); u8(0); u8(1); u32(7200)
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
    g_game.setClientVersion(1540)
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
    end)

    local cards = controller.ui.content.area.list:getChildren()
    test('three cards were created', function() eq(#cards, 3, 'cards') end)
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
    end)
    test('window stays closed when the packet says open = 0', function()
        eq(controller.ui:isVisible(), false)
    end)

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

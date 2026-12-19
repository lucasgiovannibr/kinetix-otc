-- Phase 3 offline tests, audit 2026-12-17 item 09-9 (u16 of the Hunting Task Shop in the 0x5F).
-- The 0x5F goes through ProtocolGame:parseTestBuffer with the bytes exactly as the local Canary now writes them
-- (D:/OT SERVER/meu-server/canary/canary-main/src/creatures/players/components/wheel/player_wheel.cpp,
-- PlayerWheel::sendOpenWheelWindow with OfficialSkillWheelPayload):
--   1752 u8 0x5F | 1754 u32 player id | 1755 u8 can use | 1761 u8 options | 1762 u8 vocation
--   1764 u16 points | 1765 u16 extra points | 1767 36 x u16 slot points
--   1769 addPromotionScrolls (1066-1069): u16 n x {u16 item id, u8 points}
--   1776 u8 Monk quest (Shrines of Insight) bool | 1777 u16 getHuntingTaskShopPoints() (2183)
--   1781 addGems (1576-1605): u8 vessel mask, u16 revealed gems
--   1782 addGradeModifiers (1608-1630): u8 0x2E + 46 x {u8 pos, u8 grade}, u8 n + n x {u8 pos, u8 grade}
-- A 0xEF world time "sentinel" follows: it arrives with its values only when the reader took every byte.
-- Then the arguments go through the real handler (GemVessels.onDestinyWheel) and the tooltip of the promotion
-- points is built as SkillWheelPage.qml (promotionPointsText.tooltipText) does.
--   powershell -File tools\run_lua_tests.ps1 -Suite fase3_roda
-- Each result goes to the log as "LUATEST PASS|FAIL <name>". Nothing here talks to a server.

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
        error((label or 'text') .. ': "' .. part .. '" not in "' .. tostring(text) .. '"', 2)
    end
end

local function hasNot(text, part, label)
    if tostring(text):find(part, 1, true) then
        error((label or 'text') .. ': "' .. part .. '" should not be in "' .. tostring(text) .. '"', 2)
    end
end

local function b8(v) return string.char(v % 256) end
local function b16(v) return b8(v) .. b8(math.floor(v / 256)) end
local function b32(v) return b16(v % 65536) .. b16(math.floor(v / 65536)) end

-- 0xEF world time: u8 hour, u8 minute
local function sentinel(hour, minute) return b8(0xEF) .. b8(hour) .. b8(minute) end

local function newProtocol()
    local protocol = ProtocolGame.create()
    protocol.onOpcode = function() return false end
    return protocol
end

local function parse(bytes)
    local calls = { sentinel = {}, wheel = {} }
    local handlers = {
        onChangeWorldTime = function(hour, minute) table.insert(calls.sentinel, { hour, minute }) end,
        onDestinyWheelVessels = function(...) table.insert(calls.wheel, { n = select('#', ...), ... }) end,
    }
    connect(g_game, handlers, true)
    local ok, err = pcall(function() newProtocol():parseTestBuffer(bytes) end)
    disconnect(g_game, handlers)
    assert(ok, err)
    eq(#calls.sentinel, 1, 'sentinel count (message out of step)')
    eq(calls.sentinel[1][1], 7, 'sentinel hour')
    eq(calls.sentinel[1][2], 30, 'sentinel minute')
    eq(#calls.wheel, 1, 'onDestinyWheelVessels calls')
    return calls.wheel[1]
end

local MONK = 9 -- VOCATION_MONK (creatures_definitions.hpp:801)
local LEVEL_POINTS, EXTRA_POINTS = 250, 22

-- the 0x5F of player_wheel.cpp sendOpenWheelWindow, for a Monk with one scroll and no gems
local function wheelPacket(monkQuest, huntingTaskPoints)
    local bytes = b8(0x5F) .. b32(268435457) .. b8(1) -- player id, can use
        .. b8(1) .. b8(MONK) .. b16(LEVEL_POINTS) .. b16(EXTRA_POINTS)
    for _ = 1, 36 do bytes = bytes .. b16(0) end
    bytes = bytes .. b16(1) .. b16(43946) .. b8(5) -- one promotion scroll: item id, points
        .. b8(monkQuest and 1 or 0) .. b16(huntingTaskPoints)
        .. b8(0) .. b16(0) -- no gem in the vessels, no revealed gem
        .. b8(0x2E)
    for pos = 0, 0x2E - 1 do bytes = bytes .. b8(pos) .. b8(0) end
    bytes = bytes .. b8(2) .. b8(0) .. b8(0) .. b8(1) .. b8(0) -- two supreme mods, grade 0
    return bytes .. sentinel(7, 30)
end

local function run()
    g_game.setClientVersion(1540)
    g_game.setProtocolVersion(1540)

    local wheel = modules.game_wheel
    assert(wheel, 'game_wheel not loaded')
    local W = wheel.WheelOfDestiny
    local GemVessels = wheel.GemVessels
    assert(W and GemVessels, 'wheel classes not found')

    -- the window is not opened here: the real handler (GemVessels.onDestinyWheel, connected by wheel.lua) runs and
    -- hands over to this stub, which keeps the insight flag it passes as "earnedFromAchievements"
    local realOnDestinyWheel = W.onDestinyWheel
    local insight
    W.onDestinyWheel = function(...)
        insight = select(13, ...)
    end

    -- parses the packet, runs the handler with the same arguments and returns the arguments and the tooltip
    local function receive(monkQuest, huntingTaskPoints)
        insight = nil
        W.huntingTaskPoints = -1
        local args = parse(wheelPacket(monkQuest, huntingTaskPoints))
        GemVessels.onDestinyWheel(unpack(args, 1, args.n))
        local tooltip = W.buildPointsTooltip(LEVEL_POINTS, 0, 69, EXTRA_POINTS, (insight or 0) > 0, {},
            W.huntingTaskPoints)
        return args, tooltip
    end

    -- last words of the header: English text of the client, or its pt entry
    local function header(ending)
        local last = tr('Open options') == 'Open options' and 'of which you currently have ' or 'no momento voc\234 tem '
        return last .. EXTRA_POINTS .. ending
    end

    local ok, err = pcall(function()
        test('09-9: 0x5F Monk quest on and Hunting Task Shop u16 = 0', function()
            local args, tooltip = receive(true, 0)
            eq(args.n, 15, 'argument count')
            eq(args[5], LEVEL_POINTS, 'points')
            eq(args[6], EXTRA_POINTS, 'extra points')
            eq(args[14], true, 'monk quest')
            eq(args[15], 0, 'hunting task shop points')
            eq(insight, 1, 'insight flag passed on')
            eq(W.huntingTaskPoints, 0, 'stored hunting task shop points')
            has(tooltip, 'Path of Insight', 'tooltip')
            hasNot(tooltip, 'Hunting Task Shop.', 'tooltip (no purchase line)')
        end)

        test('09-9: 0x5F Monk quest off and Hunting Task Shop u16 = 7', function()
            local args, tooltip = receive(false, 7)
            eq(args[14], false, 'monk quest')
            eq(args[15], 7, 'hunting task shop points')
            eq(insight, 0, 'insight flag passed on')
            eq(W.huntingTaskPoints, 7, 'stored hunting task shop points')
            hasNot(tooltip, 'Path of Insight', 'tooltip')
            has(tooltip, tr('\n- You purchased %s bonus promotion point(s) in the Hunting Task Shop.', 7), 'tooltip')
        end)

        test('09-9: 0x5F Monk quest on and Hunting Task Shop u16 = 50 give both lines', function()
            local args, tooltip = receive(true, 50)
            eq(args[14], true, 'monk quest')
            eq(args[15], 50, 'hunting task shop points')
            has(tooltip, 'Path of Insight', 'tooltip')
            has(tooltip, tr('\n- You purchased %s bonus promotion point(s) in the Hunting Task Shop.', 50), 'tooltip')
            has(tooltip, header(':'), 'header ends with a colon')
        end)

        test('09-9: no quest and u16 = 0 end the header with a period', function()
            local _, tooltip = receive(false, 0)
            hasNot(tooltip, 'Path of Insight', 'tooltip')
            hasNot(tooltip, 'Hunting Task Shop.', 'tooltip')
            has(tooltip, header('.'), 'header ends with a period')
        end)
    end)
    W.onDestinyWheel = realOnDestinyWheel
    assert(ok, err)
end

function init()
    scheduleEvent(function()
        local ok, err = pcall(run)
        if not ok then
            failed = failed + 1
            g_logger.info('LUATEST FAIL setup ' .. tostring(err))
        end
        g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
        scheduleEvent(function() g_app.exit() end, 300)
    end, 2500)
end

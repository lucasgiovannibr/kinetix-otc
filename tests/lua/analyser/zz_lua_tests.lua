-- Analyser offline tests: texts and colours of the windows of game_analyser, as in the official QML (PartyHuntWidget,
-- HuntingSessionWidget, BossTrackingWidget, LootTrackingWidget, ProgressWidget, ImpactWidget, DamageInputWidget).
-- The graphs and gauges have their own suites (graph, gauge).
--   powershell -File tools\run_lua_tests.ps1 -Suite analyser
-- Each result goes to the log as "LUATEST PASS|FAIL <name>". Nothing here talks to a server.

local passed, failed = 0, 0

local DIALOG, DEFAULT, DISABLED = '#c0c0c0', '#f4f4f4', '#707070'
local POSITIVE, NEGATIVE, LEADER, CAPTION = '#44ad25', '#ff9854', '#f8db38', '#f7f7f7'

local function report(name, ok, detail)
    if ok then
        passed = passed + 1
        g_logger.info('LUATEST PASS ' .. name)
    else
        failed = failed + 1
        g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(detail or ''))
    end
end

local function eq(actual, expected, label)
    if actual ~= expected then
        error((label or 'value') .. ': expected ' .. tostring(expected) .. ', got ' .. tostring(actual), 2)
    end
end

local function test(name, fn)
    local ok, err = pcall(fn)
    report(name, ok, err)
end

local function color(widget)
    return colortostring(widget:getColor()):sub(1, 7)
end

local function run()
    local analyser = modules.game_analyser
    local party, hunting = analyser.PartyHuntAnalyser, analyser.HuntingAnalyser
    local list = party.window.contentsPanel.party

    local function setMembers(data)
        party.membersName = { [1] = 'Leader', [2] = 'Second', [3] = 'Gone' }
        party.membersData = data
        party:updateWindow(true, true)
    end

    test('party: leader in yellow with the shield, the others in the dialog colour', function()
        party.leaderID = 1
        setMembers({ [1] = { 1, 1, 50, 20, 7, 8 }, [2] = { 2, 1, 10, 40, 0, 0 } })
        local leader, second = list:getChildById(1), list:getChildById(2)
        eq(color(leader.name), LEADER); eq(leader.leaderIcon:isExplicitlyVisible(), true); eq(leader.name:getMarginLeft(), 14)
        eq(color(second.name), DIALOG); eq(second.leaderIcon:isExplicitlyVisible(), false); eq(second.name:getMarginLeft(), 0)
        eq(color(leader.damage), DIALOG); eq(color(leader.healing), DIALOG)
    end)

    test('party: balance positive or negative, of each member and of the party', function()
        local leader, second = list:getChildById(1), list:getChildById(2)
        eq(color(leader.balance), POSITIVE); eq(leader.balance:getText(), '30')
        eq(color(second.balance), NEGATIVE); eq(second.balance:getText(), '-30')
        eq(color(party.window.contentsPanel.balance), POSITIVE, 'zero')
        setMembers({ [1] = { 1, 1, 50, 20, 7, 8 }, [2] = { 2, 1, 10, 41, 0, 0 } })
        eq(color(party.window.contentsPanel.balance), NEGATIVE, 'below zero')
    end)

    test('party: the new leader changes in the same row', function()
        local second = list:getChildById(2)
        party.leaderID = 2
        party:updateWindow(true, true)
        eq(list:getChildById(2), second)
        eq(color(second.name), LEADER); eq(color(list:getChildById(1).name), DIALOG)
        eq(list:getChildById(1).name:getMarginLeft(), 0)
        party.leaderID = 1
    end)

    test('party: who left the party is grey, even with damage, and comes back', function()
        local data = { [3] = { 3, 0, 10, 40, 22, 33 } }
        setMembers(data)
        local gone = list:getChildById(3)
        for _, id in ipairs({ 'name', 'balance', 'damage', 'healing' }) do
            eq(color(gone[id]), DISABLED, id)
        end
        -- a disabled widget gets no hover: the tooltip of the balance is in an enabled area over it
        eq(gone.balanceTooltip:isEnabled(), true)
        eq(gone.balanceTooltip.parseColoreDisplay:find('Loot: 10', 1, true) ~= nil, true, 'tooltip')
        data[3][2] = 1
        party:updateWindow(true, true)
        eq(color(gone.name), DIALOG); eq(color(gone.balance), NEGATIVE)
    end)

    test('hunting: balance and the name of the XP per hour', function()
        local panel = hunting.window.contentsPanel
        -- the window only updates with a player in the game
        local getLocalPlayer = g_game.getLocalPlayer
        g_game.getLocalPlayer = function() return {} end
        hunting.supplies = 100
        for _, case in ipairs({ { 10, POSITIVE }, { 0, POSITIVE }, { -1, NEGATIVE } }) do
            hunting.loot = 100 + case[1]
            local ok, err = pcall(hunting.updateWindow, hunting, true)
            if not ok then
                g_game.getLocalPlayer = getLocalPlayer
                error(err)
            end
            eq(color(panel.balance), case[2], case[1])
        end
        g_game.getLocalPlayer = getLocalPlayer
        eq(panel.xpHourLabel:getText(), 'XP/h:')
        hunting:reset()
    end)

    test('boss cooldowns: orange only while there is a cooldown', function()
        local boss = analyser.BossCooldown
        boss.cooldown = { { bossId = 1, cooldown = 0, name = 'free' }, { bossId = 2, cooldown = os.time() + 40, name = 'soon' },
            { bossId = 3, cooldown = os.time() + 90000, name = 'later' } }
        boss:updateWindow()
        local found = {}
        for _, row in ipairs(boss.window.contentsPanel.bosses:getChildren()) do
            found[row.name] = color(row.bossNCooldown)
            eq(color(row.bossName), DEFAULT)
        end
        eq(found.free, DIALOG); eq(found.soon, NEGATIVE); eq(found.later, NEGATIVE)
        boss:reset()
    end)

    test('captions, tracked item and XP bar', function()
        local impact, input = analyser.ImpactAnalyser.window.contentsPanel, analyser.InputAnalyser.window.contentsPanel
        for _, label in ipairs({ impact.damageTypeLabel, impact.healingLabel, input.dmgTakenLabel, input.damageTypeLabel,
            input.damageSource, input.damageSourceName }) do
            eq(color(label), CAPTION, label:getId())
        end
        eq(color(impact.dmgLabel), DIALOG)
        local item = g_ui.createWidget('ItemPanel', rootWidget)
        eq(color(item.itemName), DEFAULT); eq(color(item.drops), DIALOG)
        item:destroy()
        local fill = analyser.XPAnalyser.window.contentsPanel.percent:getChildById('fill')
        eq(colortostring(fill:getBackgroundColor()):sub(1, 7), '#008000')
    end)

    party:reset()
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
    end, 3000)
end

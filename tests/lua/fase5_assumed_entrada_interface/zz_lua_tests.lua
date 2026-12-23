-- Phase 5 offline tests, audit 2026-12-17, group "assumed_entrada_interface" (items 16-12 and 01-16).
-- Official sources:
--   qml/SkillWidgetEntry.qml l.92-98 (ColorAnimation white2 -> Dialog, 1500 ms, loops 5); TibiaStyle.qml l.9, l.12
--   qml/BattleListEntry.qml l.23 (manaProgressbarColor "blue"), battlelist.qml l.282-283 (never bound)
--   qml/TibiaDailyRewardStatus.qml; client.exe 15.40 DailyRewardState keys (Collected, NotCollected, NotAvailable)
--   client.en.qm currency_view_monster_bonus_points_tooltip / currency_view_minor_charm_echoes_tooltip
--   pacotes 1540/INDICE.md: no server opcode 0x11 (UpdateNeeded)
--   powershell -File tools\run_lua_tests.ps1 -Suite fase5_assumed_entrada_interface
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

local function truthy(value, label)
    if not value then
        error((label or 'value') .. ' should be true', 2)
    end
end

local function has(text, part, label)
    if not tostring(text):find(part, 1, true) then
        error((label or 'text') .. ': "' .. part .. '" not in the text', 2)
    end
end

local function hasNot(text, part, label)
    if tostring(text):find(part, 1, true) then
        error((label or 'text') .. ': "' .. part .. '" should not be in the text', 2)
    end
end

local function rgb(color)
    return colortostring(color):lower():sub(1, 7)
end

local function source(path)
    local text = g_resources.readFileContents(path)
    truthy(text and #text > 0, path)
    return text
end

local created = {}
local function make(style, parent)
    local widget = g_ui.createWidget(style, parent or rootWidget)
    created[#created + 1] = widget
    return widget
end

local function cleanup()
    for _, widget in ipairs(created) do
        if not widget:isDestroyed() then
            widget:destroy()
        end
    end
    created = {}
end

-- markers this group turned into comments with the source; they must not come back
local CONFIRMED = {
    { '/modules/client_entergame/characterlist.lua', 'ASSUMED(15.40): 2 = deactivated' },
    { '/modules/corelib/ui/uiskillentry.lua', 'ASSUMED(15.40)' },
    { '/modules/gamelib/ui/uicreaturebutton.lua', 'ASSUMED(15.40): the QML default' },
    { '/modules/corelib/ui/uicurrencyview.lua', 'ASSUMED(15.40): the .qm text' },
}

local function run()
    -- 01-16: the 0x11 UpdateNeeded is not in the 15.40 list; its Lua handler is gone ----------------------------
    test('01-16: character list has no UpdateNeeded handler', function()
        eq(rawget(_G, 'onGameUpdateNeeded'), nil, 'global handler')
        local text = source('/modules/client_entergame/characterlist.lua')
        hasNot(text, 'onUpdateNeeded', 'connect/disconnect')
        hasNot(text, 'onGameUpdateNeeded', 'handler')
        -- the other signals of the list stay connected
        has(text, 'onLoginError = onGameLoginError', 'login error')
        has(text, 'onConnectionError = onGameConnectionError', 'connection error')
        has(text, 'onGameEnd = ', 'game end')
    end)

    test('01-16: no other module needs the UpdateNeeded signal', function()
        local paths = { '/modules/client_entergame/entergame.lua', '/modules/client_entergame/createcharacter.lua',
            '/modules/client_entergame/logindialogs.lua', '/modules/client_entergame/worldselection.lua' }
        for _, path in ipairs(paths) do
            hasNot(source(path), 'UpdateNeeded', path)
        end
    end)

    -- 16-12: daily reward states of the character list ------------------------------------------------------------
    test('16-12: daily reward state 2 is the deactivated icon (DailyRewardState order)', function()
        local text = source('/modules/client_entergame/characterlist.lua')
        has(text, "[0] = { image = 'icon-dailyrewarddone'", 'collected')
        has(text, "[1] = { image = 'icon-dailyrewardready'", 'not collected')
        has(text, "[2] = { image = 'icon-dailyrewarddeactivated'", 'not available')
        has(text, 'Daily rewards are deactivated on this game world.', 'dailyreward_state_not_available')
    end)

    -- 16-12: skill caption fade (SkillWidgetEntry.qml) -----------------------------------------------------------
    test('16-12: skill caption fades from white2 to Dialog', function()
        eq(UISkillEntry.fadeColor(0), '#F7F7F7', 'start white2')
        eq(UISkillEntry.fadeColor(15), '#C0C0C0', 'end Dialog')
        local middle = tonumber(UISkillEntry.fadeColor(7):sub(2, 3), 16)
        truthy(middle < 0xF7 and middle > 0xC0, 'grey between the two')
        local last = 0x100
        for phase = 0, 15 do
            local level = tonumber(UISkillEntry.fadeColor(phase):sub(2, 3), 16)
            truthy(level <= last, 'fade only darkens at phase ' .. phase)
            last = level
        end
    end)

    test('16-12: skill entry highlight starts white and runs 5 loops of 1500 ms', function()
        local entry = make('TibiaSkillEntry')
        entry:setValue('100')
        eq(entry:isHighlighting(), false, 'first value does not blink')
        entry:setValue('120')
        eq(entry:isHighlighting(), true, 'changed value blinks')
        eq(rgb(entry.name:getColor()), '#f7f7f7', 'white2 at the start')
        local text = source('/modules/corelib/ui/uiskillentry.lua')
        has(text, 'FADE_LOOPS, FADE_LOOP_MS, FADE_STEP_MS = 5, 1500, 100', 'official loops and duration')
        has(text, 'UISkillEntry.highlightFrameColor(step)', 'the cycleEvent draws the frame colours')
    end)

    test('16-12: each of the 5 loops jumps back to white2 and the last frame is Dialog', function()
        for _, step in ipairs({ 0, 15, 30, 45, 60 }) do
            eq(UISkillEntry.highlightFrameColor(step), '#F7F7F7', 'white2 at the start of loop at step ' .. step)
        end
        for loopStart = 0, 60, 15 do
            local last = 0x100
            for step = loopStart, loopStart + 14 do
                local level = tonumber(UISkillEntry.highlightFrameColor(step):sub(2, 3), 16)
                truthy(level < last, 'fade darkens inside the loop at step ' .. step)
                truthy(level > 0xC0, 'not Dialog before the end at step ' .. step)
                last = level
            end
        end
        eq(UISkillEntry.highlightFrameColor(75), '#C0C0C0', 'Dialog after 7.5 s')
    end)

    -- 16-12: party list mana colour ------------------------------------------------------------------------------
    test('16-12: party mana bar default stays blue (#0000FF)', function()
        local text = source('/modules/gamelib/ui/uicreaturebutton.lua')
        has(text, "local MANA_COLOR, OUT_OF_RANGE_COLOR = '#0000FF', '#707070'", 'colours')
        has(text, 'BattleListEntry.qml l.23', 'source cited')
    end)

    -- 16-12: currency names ----------------------------------------------------------------------------------------
    test('16-12: charm currencies have the whole official tooltip', function()
        eq(CurrencyDetails.MonsterBonusPoints[2], 'Charm Points\n\nEarned by unlocking entries in the Bestiary.', 'monster bonus points')
        eq(CurrencyDetails.MinorCharmEchoes[2],
            'Minor Charm Echoes\n\nEarned by unlocking or upgrading Major Charms and promoting your character.', 'minor charm echoes')
    end)

    test('16-12: confirmed markers do not come back; unconfirmed ones stay marked', function()
        for _, entry in ipairs(CONFIRMED) do
            hasNot(source(entry[1]), entry[2], entry[1])
        end
        -- no proof found: these stay marked (login needs official traffic)
        has(source('/modules/client_entergame/worldselection.lua'), 'ASSUMED(15.40)', 'world without BattlEye')
        has(source('/modules/client_entergame/logindialogs.lua'), 'ASSUMED(15.40)', 'login dialogs')
        -- the table of factory values was read (client.exe 1400f9420)
        hasNot(source('/modules/client_options/data_options.lua'), 'ASSUMED(15.40)', 'option defaults')
    end)
end

function init()
    scheduleEvent(function()
        local ok, err = pcall(run)
        if not ok then
            failed = failed + 1
            g_logger.info('LUATEST FAIL setup ' .. tostring(err))
        end
        pcall(cleanup)
        g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
        scheduleEvent(function() g_app.exit() end, 300)
    end, 2500)
end

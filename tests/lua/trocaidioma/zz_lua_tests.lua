-- Change of language with the client running: after it, every text, tooltip and width of the screen is the same of a client
-- that was opened in that language, and nothing closes (session, options page, mini windows, chat).
--   powershell -File tools\run_lua_tests.ps1 -Suite trocaidioma
-- The clients "opened in the language" come from loading every module again, so the state stays in _G. No server.
_G.zzTroca = _G.zzTroca or { stage = 0, passed = 0, failed = 0, opened = {} }
local state = _G.zzTroca
local STAGES = { 'en', 'pt' }
local RECORD = 'records/zz_troca.txt'

local function test(name, fn)
    local ok, err = pcall(fn)
    if ok then state.passed = state.passed + 1; g_logger.info('LUATEST PASS ' .. name)
    else state.failed = state.failed + 1; g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(err)) end
end
local function eq(a, b, label)
    if a ~= b then error((label or 'value') .. ': expected ' .. tostring(b) .. ', got ' .. tostring(a), 2) end
end
local locales = modules.client_locales
local function language() return locales.getCurrentLocale().name end

-- the clock, the FPS and the like change by themselves
local IGNORED = { fpsText = true, ping = true, showOffWindow = true, boostedWindow = true, highlightFrame = true,
    calendarCurrentDate = true, line = true, eventsWindow = true, statusLabel = true }
local function describe(widget, path, out)
    local id = widget:getId()
    if IGNORED[id] or path:find('zzIgnored') then return end
    if id:find('^widget%d+$') then id = 'widget' end
    path = path .. '/' .. id
    out.count[path] = (out.count[path] or 0) + 1
    local key = path .. '#' .. out.count[path]
    local editable = widget.isEditable and widget:isEditable()
    local fields = {}
    fields[#fields + 1] = editable and '' or widget:getText()
    fields[#fields + 1] = type(widget.tooltip) == 'string' and widget.tooltip or ''
    fields[#fields + 1] = type(widget.parseColoreDisplay) == 'string' and widget.parseColoreDisplay or ''
    fields[#fields + 1] = type(widget.guiHelpText) == 'string' and widget.guiHelpText or ''
    for _, option in ipairs(type(widget.options) == 'table' and widget.options or {}) do
        fields[#fields + 1] = type(option) == 'table' and tostring(option.text) or ''
    end
    out.texts[key] = table.concat(fields, ' | ')
    -- the damage types of the Impact Analyser are created again every second: the width may be from before the layout
    out.widths[key] = widget:isVisible() and not path:find('/dmgTypes#1/', 1, true) and widget:getWidth() or -1
    out.keys[#out.keys + 1] = key
    for _, child in ipairs(widget:getChildren()) do describe(child, key, out) end
end
local function dump()
    local out = { texts = {}, widths = {}, keys = {}, count = {} }
    describe(rootWidget, '', out)
    return out
end
local function short(key) return (key:gsub('#1', ''):sub(-110)) end
local function compare(name, got, expected)
    test(name, function()
        local wrong, missing, widths, seen = {}, 0, {}, 0
        for _, key in ipairs(expected.keys) do
            local a, b = got.texts[key], expected.texts[key]
            if a == nil then missing = missing + 1
                if missing < 6 then g_logger.info('LUATEST INFO missing ' .. short(key)) end
            else
                if b:find('%a') then seen = seen + 1 end
                if a ~= b then 
                    local from = 1
                    while a:byte(from) == b:byte(from) do from = from + 1 end
                    from = math.max(1, from - 12)
                    wrong[#wrong + 1] = short(key) .. ' = ' .. a:sub(from, from + 90):gsub('\n', '\\n') .. ' <> ' .. b:sub(from, from + 90):gsub('\n', '\\n')
                end
                if a == b and got.widths[key] ~= expected.widths[key] then
                    widths[#widths + 1] = short(key) .. ' ' .. got.widths[key] .. ' <> ' .. expected.widths[key] .. ' ' .. a:sub(1, 40)
                end
            end
        end
        g_logger.info(('LUATEST INFO %s: %d widgets with text, %d wrong, %d widths, %d missing'):format(name, seen, #wrong, #widths, missing))
        for i = 1, math.min(#wrong, 70) do g_logger.info('LUATEST INFO text ' .. wrong[i]) end
        for i = 1, math.min(#widths, 40) do g_logger.info('LUATEST INFO width ' .. widths[i]) end
        assert(seen > 1500, 'few widgets')
        assert(#wrong == 0, #wrong .. ' texts')
        assert(#widths == 0, #widths .. ' widths')
        assert(missing == 0, missing .. ' missing')
    end)
end

local OPENERS = {
    { 'skills', function() modules.game_skills.toggle() end },
    { 'unjustified', function() modules.game_unjustifiedpoints.toggle() end },
    { 'imbuements', function() modules.game_imbuementtracker.toggle() end },
    { 'analyser', function() modules.game_analyser.toggle() end },
    { 'analysers', function() for _, b in ipairs({ 'lootButton', 'supplyButton', 'impactButton', 'xpButton', 'inputButton' }) do modules.game_analyser.toggleAnalysers(b) end end },
    { 'quests', function() modules.game_questlog.questLogController:toggleMiniWindowsTracker() end },
    { 'bestiary', function() modules.game_cyclopedia.Cyclopedia.toggleBestiaryTracker() end },
    { 'bosstiary', function() modules.game_cyclopedia.Cyclopedia.toggleBosstiaryTracker() end },
    { 'tasks', function() modules.game_taskboard.TaskBoardController:toggleTracker() end },
    { 'spells', function() modules.game_spelllist.toggle() end },
    { 'cyclopedia', function() modules.game_cyclopedia.toggle() end },
}
local function change(name) locales.changeLocale(name) end
local WAIT = function() end

local function stageSteps(own, other)
    return {
        function()
            g_minimap.saveOtmm = function() end
            g_game.getCharacterName = function() return 'Troca' end
            g_game.setClientVersion(g_game.getFixedClientVersion())
            if EnterGame and EnterGame.hide then EnterGame.hide() end
            if own == 'en' then g_settings.remove('CharMiniWindows') end
            local file = assert(io.open(RECORD, 'w'))
            file:write('< 100 000F\n< 200000 1D\n') file:close()
            if g_game.isOnline() then return end
            g_game.playRecord('zz_troca.txt')
        end,
        WAIT, WAIT,
        function()
            os.remove(RECORD)
            -- the second client opens the saved windows by itself
            for _, opener in ipairs(own == 'en' and OPENERS or { OPENERS[#OPENERS] }) do
                local ok, err = pcall(opener[2])
                if not ok then g_logger.info('LUATEST INFO opener ' .. opener[1] .. ' ' .. tostring(err)) end
            end
        end,
        function()
            modules.client_options.toggle()
            modules.client_options.openOptionsCategory('Interface', 'HUD')
        end,
        WAIT,
        function()
            eq(language(), own, 'language of the stage')
            state[own] = dump()
            g_app.doScreenshot('wtest_troca_' .. own .. '.png')
            state.page = modules.client_options.controller.ui.selectedOption
            state.widget = modules.game_skills.skillsWindow
            local before = g_clock.realMillis()
            change(other)
            g_logger.info('LUATEST INFO change took ' .. (g_clock.realMillis() - before) .. ' ms, widgets ' .. #g_ui.getAllWidgets())
        end,
        WAIT,
        function()
            test(own .. ' to ' .. other .. ': session, page and windows stay', function()
                eq(language(), other); eq(g_game.isOnline(), true, 'online')
                local ui = modules.client_options.controller.ui
                assert(ui:isVisible(), 'options closed')
                assert(ui.selectedOption and ui.selectedOption:isVisible(), 'no page')
                eq(ui.selectedOption, state.page, 'page')
                assert(modules.game_interface.getRootPanel():isVisible(), 'game hidden')
                assert(not modules.client_background.getBackground():isVisible(), 'login background')
            end)
            state['changed_' .. other] = dump()
            g_app.doScreenshot('wtest_troca_' .. own .. '_' .. other .. '.png')
            change(own)
        end,
        WAIT,
        function()
            compare(own .. ' to ' .. other .. ' and back', dump(), state[own])
            for _ = 1, 10 do change(other) change(own) end
            for _, name in ipairs({ 'es', 'de', 'pl', other, own }) do change(name) end
        end,
        WAIT,
        function() compare('ten more changes and a turn by every language, back to ' .. own, dump(), state[own]) end,
    }
end

function init()
    state.stage = state.stage + 1
    local own = STAGES[state.stage]
    local steps, i = {}, 0
    if own and language() ~= own then
        state.stage = state.stage - 1
        scheduleEvent(function() locales.setLocale(own) g_modules.reloadModules() end, 1500)
        return
    end
    if own then
        steps = stageSteps(own, own == 'en' and 'pt' or 'en')
    end
    if own == 'en' then
        steps[#steps + 1] = function() g_game.forceLogout() end
        steps[#steps + 1] = function() locales.setLocale('pt') g_modules.reloadModules() end
    else
        steps[#steps + 1] = function()
            compare('en to pt = opened in pt', state.changed_pt, state.pt)
            compare('pt to en = opened in en', state.changed_en, state.en)
            g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', state.passed, state.failed))
            g_app.exit()
        end
    end
    local function nextStep()
        i = i + 1
                if not steps[i] then return end
        local ok, err = pcall(steps[i])
        if not ok then test('step ' .. i, function() error(err) end) end
        scheduleEvent(nextStep, 500)
    end
    scheduleEvent(nextStep, 2500)
end

-- Phase 5 offline tests, audit 2026-12-17, group "modulos_carregados" (items 07-16, 03-20, 10-15, 16-20, 13-22).
--   07-16: game_shop (OTS shop, extended opcode 201 on every login) left interface.otmod and moved to the backup
--   03-20: game_paperdolls demo (prints on attach) left interface.otmod and moved to the backup; g_paperdolls stays
--   10-15: mods/game_tasks (old OTS module, never loaded) moved to the backup
--   16-20, 13-22: client_debug_info, game_soundDebug and dev_otui are no longer loaded for the player; when loaded by
--                 hand (g_modules.ensureModuleLoaded) their update timers only run while the window is shown
--   powershell -File tools\run_lua_tests.ps1 -Suite fase5_modulos_carregados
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

local function hasNot(text, part, label)
    if tostring(text):find(part, 1, true) then
        error((label or 'text') .. ': "' .. part .. '" should not be in the text', 2)
    end
end

local REMOVED = { 'game_shop', 'game_paperdolls', 'game_tasks' }
local DEBUG_TOOLS = { 'client_debug_info', 'game_soundDebug', 'dev_otui' }

-- every text file under /modules and /mods, except the test module itself
local SCANNED = { lua = true, otmod = true, otui = true, html = true, css = true, otml = true, json = true }
local function walk(dir, out)
    for _, name in ipairs(g_resources.listDirectoryFiles(dir) or {}) do
        local path = dir .. '/' .. name
        if not name:find('^zz_') then
            if g_resources.directoryExists(path) then
                walk(path, out)
            else
                local ext = name:match('%.([%w]+)$')
                if ext and SCANNED[ext:lower()] then
                    out[#out + 1] = path
                end
            end
        end
    end
    return out
end

-- records every scheduleEvent made while fn runs: { callback, event }
local function recordSchedules(fn)
    local original = scheduleEvent
    local log = {}
    scheduleEvent = function(callback, delay)
        local event = original(callback, delay)
        log[#log + 1] = { callback = callback, event = event, delay = delay }
        return event
    end
    local ok, err = pcall(fn, log)
    scheduleEvent = original
    if not ok then
        error(err, 0)
    end
    return log
end

local function pendingFor(log, callback)
    local count = 0
    for _, entry in ipairs(log) do
        if entry.callback == callback and entry.event and not entry.event:isCanceled() then
            count = count + 1
        end
    end
    return count
end

local function run()
    -- 07-16, 03-20, 10-15: modules gone ----------------------------------------------------------------------
    test('07-16/03-20/10-15: removed modules are not discovered and their folders are gone', function()
        for _, name in ipairs(REMOVED) do
            eq(g_modules.getModule(name), nil, name .. ' module')
        end
        eq(g_resources.directoryExists('/modules/game_shop'), false, '/modules/game_shop')
        eq(g_resources.directoryExists('/modules/game_paperdolls'), false, '/modules/game_paperdolls')
        eq(g_resources.directoryExists('/mods/game_tasks'), false, '/mods/game_tasks')
    end)

    test('07-16/03-20/16-20/13-22: interface.otmod and client.otmod no longer load them', function()
        local iface = g_resources.readFileContents('/modules/game_interface/interface.otmod')
        hasNot(iface, '- game_shop', 'interface.otmod')
        hasNot(iface, '- game_paperdolls', 'interface.otmod')
        hasNot(iface, '- game_soundDebug', 'interface.otmod')
        local client = g_resources.readFileContents('/modules/client/client.otmod')
        hasNot(client, '- client_debug_info', 'client.otmod')
        local devOtui = g_resources.readFileContents('/modules/dev_otui/dev_otui.otmod')
        truthy(devOtui:find('autoload: false', 1, true), 'dev_otui autoload: false')
    end)

    test('07-16/03-20/10-15: nothing in modules or mods names the removed modules', function()
        local files = walk('/modules', {})
        walk('/mods', files)
        truthy(#files > 100, 'scanned files')
        for _, path in ipairs(files) do
            local text = g_resources.readFileContents(path) or ''
            for _, name in ipairs(REMOVED) do
                hasNot(text, name, path)
            end
            hasNot(text, 'PaperdollManager', path)
            hasNot(text, 'GAME_SHOP_CODE', path)
        end
    end)

    test('03-20: the paperdoll engine stays (g_paperdolls, Creature paperdoll bindings, feature constant)', function()
        truthy(g_paperdolls, 'g_paperdolls')
        truthy(Creature.attachPaperdoll, 'Creature.attachPaperdoll')
        eq(GameCreaturePaperdoll, 128, 'GameCreaturePaperdoll')
    end)

    -- 16-20, 13-22: debug tools not loaded and not required ---------------------------------------------------
    test('16-20/13-22: debug tools are present but not loaded at startup', function()
        for _, name in ipairs(DEBUG_TOOLS) do
            local module = g_modules.getModule(name)
            truthy(module, name .. ' discovered')
            eq(module:isLoaded(), false, name .. ' loaded')
        end
        eq(g_modules.getModule('dev_otui'):isAutoLoad(), false, 'dev_otui autoload')
    end)

    test('16-20/13-22: no other module depends on the debug tools', function()
        local files = walk('/modules', {})
        walk('/mods', files)
        for _, path in ipairs(files) do
            local owner = path:match('^/modules/([^/]+)/') or path:match('^/mods/([^/]+)/')
            local text = g_resources.readFileContents(path) or ''
            for _, name in ipairs(DEBUG_TOOLS) do
                if owner ~= name then
                    hasNot(text, name, path)
                end
            end
        end
    end)

    -- 16-20: debug_info timers only while shown ----------------------------------------------------------------
    test('16-20: debug_info schedules nothing on load, updates while shown, stops on hide', function()
        local module = g_modules.getModule('client_debug_info')
        local log = recordSchedules(function(log)
            module:load()
            truthy(module:isLoaded(), 'loaded by hand')
            local env = modules.client_debug_info
            eq(pendingFor(log, env.update), 0, 'update scheduled on load')
            eq(pendingFor(log, env.monitor), 0, 'monitor scheduled on load')
            env.toggle()
            eq(pendingFor(log, env.update), 1, 'update while shown')
            eq(pendingFor(log, env.monitor), 1, 'monitor while shown')
            env.toggle()
            eq(pendingFor(log, env.update), 0, 'update after hide')
            eq(pendingFor(log, env.monitor), 0, 'monitor after hide')
            env.toggle()
            eq(pendingFor(log, env.update), 1, 'update shown again')
            env.onMiniWindowClose()
            eq(pendingFor(log, env.update), 0, 'update after close button')
            env.toggle()
            module:unload()
            eq(pendingFor(log, env.update), 0, 'update after unload')
            eq(pendingFor(log, env.monitor), 0, 'monitor after unload')
        end)
        truthy(#log > 0, 'schedules recorded')
        eq(module:isLoaded(), false, 'unloaded again')
    end)

    -- 13-22: soundDebug timer only while shown -----------------------------------------------------------------
    test('13-22: soundDebug schedules nothing on load, updates while shown, stops on hide', function()
        g_modules.ensureModuleLoaded('game_interface')
        local module = g_modules.getModule('game_soundDebug')
        recordSchedules(function(log)
            module:load()
            truthy(module:isLoaded(), 'loaded by hand')
            local env = modules.game_soundDebug
            eq(pendingFor(log, env.update), 0, 'update scheduled on load')
            env.toggle()
            eq(pendingFor(log, env.update), 1, 'update while shown')
            env.toggle()
            eq(pendingFor(log, env.update), 0, 'update after hide')
            env.toggle()
            env.onMiniWindowClose()
            eq(pendingFor(log, env.update), 0, 'update after close button')
            env.toggle()
            module:unload()
            eq(pendingFor(log, env.update), 0, 'update after unload')
        end)
        eq(module:isLoaded(), false, 'unloaded again')
    end)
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

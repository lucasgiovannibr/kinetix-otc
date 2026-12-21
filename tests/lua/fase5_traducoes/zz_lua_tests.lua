-- Phase 5 (audit 2026-12-17), group "traducoes": texts with tr() that still came out in English in the pt locale.
--   Source of the English keys: the modules (client.en.qm texts where the screen copies the official client).
--   data/locales/pt.lua is cp1252 (locale.charset): accented letters are one byte, compared here with \ddd escapes.
--   The same inventory runs offline: python tests/lua/fase5_traducoes/inventario.py
--   powershell -File tools\run_lua_tests.ps1 -Suite fase5_traducoes
-- Each result goes to the log as "LUATEST PASS|FAIL <name>".

local passed, failed = 0, 0
local function report(name, ok, detail)
    if ok then passed = passed + 1; g_logger.info('LUATEST PASS ' .. name)
    else failed = failed + 1; g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(detail or '')) end
end
local function test(name, fn) report(name, pcall(fn)) end
local function eq(a, b, label)
    if a ~= b then error((label or 'value') .. ': expected ' .. tostring(b) .. ', got ' .. tostring(a), 2) end
end

local locales = modules.client_locales
local savedLocale = locales.getCurrentLocale() and locales.getCurrentLocale().name or 'en'

-- module folders left out of the audit (game_bot, game_shop and the development modules stay in English)
local SKIP = { 'game_bot', 'dev_otui', 'game_shop', 'soundDebug', 'debug_info', 'paperdolls' }
local function skipped(path)
    if path:find('/zz_', 1, true) then return true end
    for _, name in ipairs(SKIP) do
        if path:find(name, 1, true) then return true end
    end
    return false
end

-- literal keys of tr('...') / tr("...") followed by ',' or ')' (no escapes: those are checked offline)
local function literalKeys(src, out, where)
    for _, quote in ipairs({ "'", '"' }) do
        local pattern = '()tr%(%s*' .. quote .. '([^' .. quote .. '\\\n]*)' .. quote .. '%s*[,)]'
        for pos, key in src:gmatch(pattern) do
            local before = pos > 1 and src:sub(pos - 1, pos - 1) or ''
            -- numbers never reach the table: _G.tr formats them (client_locales/locales.lua)
            if not before:match('[%w_.:]') and not tonumber(key) then
                out[key] = out[key] or where
            end
        end
    end
end

local function collectKeys()
    local keys = {}
    for _, root in ipairs({ '/modules/', '/mods/' }) do
        if g_resources.directoryExists(root:sub(1, -2)) then
            for _, file in ipairs(g_resources.listDirectoryFiles(root, true, false, true)) do
                if (file:ends('.lua') or file:ends('.otui') or file:ends('.html')) and not skipped(file) then
                    local ok, src = pcall(g_resources.readFileContents, file)
                    if ok and src then literalKeys(src, keys, file) end
                end
            end
        end
    end
    return keys
end

local function formats(text)
    local list = {}
    for spec in text:gmatch('%%[-+ #0]*%d*%.?%d*[%a%%]') do list[#list + 1] = spec end
    return table.concat(list, ' ')
end

local steps = {}
local function step(fn) steps[#steps + 1] = fn end

step(function()
    if EnterGame and EnterGame.hide then EnterGame.hide() end
    local pt = locales.getInstalledLocales()['pt']

    test('pt locale installed with charset cp1252 (encoding kept)', function()
        assert(pt, 'pt locale')
        eq(pt.charset, 'cp1252', 'charset')
        -- "Lider" with i acute is one byte 237 in cp1252 (two bytes in UTF-8)
        eq(pt.translation['Leader'], 'L\237der', 'Leader')
        eq(pt.translation['Blessings'], 'B\234n\231\227os', 'Blessings')
    end)

    test('every literal tr() key of modules/ and mods/ has a pt entry', function()
        local missing = {}
        for key, where in pairs(collectKeys()) do
            if pt.translation[key] == nil then missing[#missing + 1] = key .. ' (' .. where .. ')' end
        end
        table.sort(missing)
        assert(#missing == 0, #missing .. ' without pt: ' .. table.concat(missing, ' | ', 1, math.min(#missing, 15)))
    end)

    test('pt entries keep the %s/%d of the English key, in the same order', function()
        local bad = {}
        for key, value in pairs(pt.translation) do
            if type(value) == 'string' and formats(key) ~= formats(value) then bad[#bad + 1] = key end
        end
        assert(#bad == 0, table.concat(bad, ' | ', 1, math.min(#bad, 10)))
    end)

    -- the areas named in "Resultado da Fase 4": report, Exiva, trade, VIP, frame rate, combat, sidebar, containers
    test('Phase 4 leftovers are translated (pt table)', function()
        local expected = {
            ['Reporting Rule Violations'] = 'Reportar viola\231\245es de regra',
            ['Please select a reason.'] = 'Escolha um motivo.',
            ['Exiva Options Not Available'] = 'Op\231\245es de Exiva indispon\237veis',
            ['Select characters that can Exiva you'] = 'Escolha quem pode usar Exiva em voc\234',
            ['Accept offer'] = 'Aceitar oferta',
            ['Reject offer'] = 'Recusar oferta',
            ['Please wait for\nyour partner to accept.'] = 'Aguarde o seu\nparceiro aceitar.',
            ['Edit VIP'] = 'Editar VIP',
            ['Add new group'] = 'Adicionar novo grupo',
            ['Notify on login'] = 'Avisar no login',
            ['Stand while fighting'] = 'Ficar parado ao lutar',
            ['Chase opponent'] = 'Perseguir oponente',
            ['Open new sidebar'] = 'Abrir nova barra lateral',
            ['Last sidebar cannot be closed'] = 'A \250ltima barra lateral n\227o pode ser fechada',
            ['Sort Ascending by Weight'] = 'Ordenar crescente por peso',
            ['Sort Nested Containers'] = 'Ordenar containers aninhados',
            ['Open secondary battle list'] = 'Abrir 2\170 lista de batalha',
            ['Hunting Session Analyser'] = 'Analisador de Ca\231a',
        }
        for key, value in pairs(expected) do eq(pt.translation[key], value, key) end
        -- the frame-rate help keeps the 10 to 200 fps of OptionsPageGraphics.qml
        local fps = pt.translation['By using this slider, you can modify the preset frame rate limit from 10 to 200 fps (frames per second). If you find your computer\'s performance is bad when running Tibia, you should try reducing the frame rate. Note that this function is not available if you have checked "No Frame Rate Limit".']
        assert(fps and fps:find('de 10 a 200 fps', 1, true), 'frame rate help')
    end)

    test('tr() in pt returns the translation and fills the arguments', function()
        locales.setLocale('pt')
        eq(tr('Open new sidebar'), 'Abrir nova barra lateral', 'plain')
        eq(tr('Slot %d: Locked', 3), 'Slot 3: bloqueado', '%d')
        eq(tr('Name: %s', 'Bob'), 'Nome: Bob', '%s')
        eq(tr('Sort Ascending by %% Hit Points'), 'Ordenar crescente por % de vida', '%% from the .otui')
        eq(tr('Step %d of 3:', 2), 'Passo 2 de 3:', 'report step')
        eq(tr('Add %s to Exiva whitelist', 'Alice'), 'P\244r Alice na lista de permiss\227o do Exiva', 'VIP menu')
        eq(tr('Loot: %s ', '10'), 'Loot: 10 ', 'trailing space kept')
    end)

    -- tooltips kept in tables reach tr() through a variable: the literal inventory above does not see them
    test('tooltip tables have a pt entry', function()
        local missing, total = {}, 0
        local function scan(file, first, last, pattern)
            local src = g_resources.readFileContents(file)
            local from = assert(src:find(first, 1, true), file .. ': ' .. first)
            local to = assert(src:find(last, from, true), file .. ': ' .. last)
            for key in src:sub(from, to):gmatch(pattern) do
                key = key:gsub('\\n', '\n')
                total = total + 1
                if key:find('%a%a%a') and pt.translation[key] == nil then missing[#missing + 1] = key end
            end
        end
        scan('/modules/game_mainpanel/mainpanel.lua', 'BUTTON_BAR_TOOLTIPS = {', '\n}', '[\'"](%u%l+ [^\'"]+)[\'"]')
        scan('/modules/game_proficiency/const.lua', 'PerkTextData', '\n}', 'desc%s*=%s*"([^"]+)"')
        scan('/modules/game_proficiency/const.lua', 'AugmentPerkIcons', '\n}', 'desc%s*=%s*"([^"]+)"')
        scan('/modules/game_notifications/controllers/infobanner.lua', 'local TEXTS = {', '\n}', '"(%u[^"]+)"')
        scan('/modules/game_notifications/controllers/infobanner.lua', 'local TEXTS = {', '\n}', "'(%u[^']+)'")
        assert(total > 60, 'only ' .. total .. ' texts found')
        assert(#missing == 0, table.concat(missing, ' | ', 1, math.min(#missing, 15)))
    end)

    test('Wheel tooltips: plain "%" signs are translated without a format error', function()
        locales.setLocale('pt')
        local widget = g_ui.createWidget('UIWidget', rootWidget)
        modules.game_wheel.setPerkTooltip(widget, '+40% Base Damage')
        eq(widget.tooltip, '+40% de dano base', 'tooltip')
        widget:destroy()
    end)

    test('trServer: numbers become arguments, unknown texts stay as they came', function()
        locales.setLocale('pt')
        eq(trServer('Converted 60 dust to 3 slivers.'), '60 dust convertidos em 3 slivers.', 'numbers')
        eq(trServer('Spent 1,500 dust to increase the dust limit to 101.'),
            '1,500 dust gastos para aumentar o limite de dust para 101.', 'number before the final stop')
        eq(trServer('30% more loot.'), '30% mais loot.', 'plain percent')
        eq(trServer('Successful (convergence)'), 'Sucesso (converg\234ncia)', 'exact')
        eq(trServer('You already have 3 slots released.'), 'Voc\234 j\225 tem 3 espa\231os liberados.', 'reason')
        eq(trServer('Fiery Horseshoe 100% 7'), 'Fiery Horseshoe 100% 7', 'no entry')
        eq(trServer(''), '', 'empty')
        eq(trServer(nil), nil, 'nil')
        locales.setLocale('en')
        eq(trServer('Converted 60 dust to 3 slivers.'), 'Converted 60 dust to 3 slivers.', 'en')
        eq(trServer('30% more loot.'), '30% more loot.', 'en percent')
    end)

    test('tr() in en keeps the official English text', function()
        locales.setLocale('en')
        eq(tr('Open new sidebar'), 'Open new sidebar', 'en')
        eq(tr('Slot %d: Locked', 3), 'Slot 3: Locked', 'en format')
    end)
end)

step(function()
    locales.setLocale(savedLocale)
    g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
    g_app.exit()
end)

function init()
    local i = 0
    local function nextStep()
        i = i + 1
        if steps[i] then
            local ok, err = pcall(steps[i])
            if not ok then report('step ' .. i, false, err) end
            scheduleEvent(nextStep, 500)
        end
    end
    scheduleEvent(nextStep, 3000)
end

-- Phase 5 offline tests, audit 2026-12-17, group "documentacao" (items 07-26, 10-20, 09-20, 01-22 and the Phase 5
-- record in versao-unica.md, catalogo-modulos.md and design-system.md).
--   Each case checks that what a document (or a new catalog card) now says is what the code does:
--   07-26: Store button opens the Character Auction window; 0xE1 forwarded to purchasedata.lua
--   10-20: the Reward Wall reads 0xE4 in Lua (game_rewardwall.lua registerOpcode) and listens to 0xDE
--   09-20, 10-20: the new cards (forja-imbuement, roda, recompensas) are valid and point to files that exist
--   01-22: no "DDoS Protection" option in the client (text only in client.en.qm, no screen in the extracted QML)
--   record: modules moved to the backup are gone and not required; old version branches stay out
--   powershell -File tools\run_lua_tests.ps1 -Suite fase5_documentacao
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
        error((label or 'text') .. ': "' .. part .. '" not found', 2)
    end
end

local function hasNot(text, part, label)
    if tostring(text):find(part, 1, true) then
        error((label or 'text') .. ': "' .. part .. '" should not be in the text', 2)
    end
end

-- files of the repository: the resource paths (/modules, /mods, /data) first, then the work dir on disk, which
-- also reaches docs/ and src/
local function workPath(path)
    return g_resources.getWorkDir() .. path:gsub('^/', '')
end

local function readText(path)
    if g_resources.fileExists(path) then
        local ok, text = pcall(g_resources.readFileContents, path)
        if ok and text then
            return text
        end
    end
    local file = io.open(workPath(path), 'rb')
    if not file then
        error('cannot read ' .. path, 2)
    end
    local text = file:read('*a')
    file:close()
    return text
end

local function exists(path)
    if g_resources.fileExists(path) or g_resources.directoryExists(path) then
        return true
    end
    local file = io.open(workPath(path), 'rb')
    if file then
        file:close()
        return true
    end
    -- a folder outside the resource paths: renaming it to itself only works when it exists
    return os.rename(workPath(path), workPath(path)) == true
end

-- every text file under a resource dir, except the test module itself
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

-- cards written by this group (docs/catalogo/dados/<area>/<id>.json); gen_catalogo.py checks the rest
local CARDS = {
    ['forja-imbuement'] = { 'imbuing' },
    roda = { 'roda-do-destino', 'gem-atelier', 'fragment-workshop', 'proficiencia' },
    recompensas = { 'prey', 'task-board', 'quest-log', 'reward-wall' },
}
local REQUIRED = { 'id', 'nome', 'tipo', 'ordem', 'estado', 'testado', 'resumo', 'modulo', 'arquivos' }
local STATES = { igual = true, diferenca = true, pendente = true }

local function run()
    -- 07-26 ------------------------------------------------------------------------------------------------------
    test('07-26: Store auction button opens the Character Auction window', function()
        local otui = readText('/modules/game_store/game_store.otui')
        has(otui, 'id: btnAuction', 'game_store.otui')
        has(otui, 'modules.game_charactertrade.show()', 'game_store.otui')
        has(readText('/modules/game_interface/interface.otmod'), 'game_charactertrade', 'interface.otmod')
        truthy(g_modules.getModule('game_charactertrade'), 'game_charactertrade module')
    end)

    test('07-26: 0xE1 is forwarded to purchasedata.lua (world transfer, main character change)', function()
        has(readText('/modules/game_store/game_store.lua'), 'PurchaseData.onRequestPurchaseData', 'game_store.lua')
        local purchase = readText('/modules/game_store/purchasedata.lua')
        has(purchase, 'function PurchaseData.openWorldTransfer', 'purchasedata.lua')
        has(purchase, 'function PurchaseData.openMainCharacterChange', 'purchasedata.lua')
    end)

    test('07-26: Store and Character Auction documents no longer say the button does nothing', function()
        local store = readText('/docs/funcionalidades/store/analise.md')
        hasNot(store, 'Aparece e não faz nada', 'store/analise.md')
        hasNot(store, 'O botão continua aparecendo sem fazer nada', 'store/analise.md')
        hasNot(store, '**Conferido (2026-12-03): nada a fazer.**', 'store/analise.md')
        has(store, '`0xE1`', 'store/analise.md')
        local plan = readText('/docs/funcionalidades/character-auction/plano.md')
        hasNot(plan, 'nada foi implementado nem testado', 'character-auction/plano.md')
    end)

    -- 10-20 ------------------------------------------------------------------------------------------------------
    test('10-20: Reward Wall reads 0xE4 in Lua and listens to 0xDE', function()
        local lua = readText('/modules/game_rewardwall/game_rewardwall.lua')
        has(lua, 'local OPCODE_DAILY_REWARD = 228', 'opcode 0xE4')
        has(lua, 'ProtocolGame.registerOpcode(OPCODE_DAILY_REWARD, onDailyRewardPacket)', 'Lua reader')
        has(lua, 'onDailyRewardCollectionState = onDailyRewardCollectionState', '0xDE listener')
        local doc = readText('/docs/funcionalidades/daily-reward/analise.md')
        hasNot(doc, 'lê, **ninguém usa**', 'daily-reward/analise.md')
        has(doc, 'lê no Lua', 'daily-reward/analise.md')
    end)

    -- 09-20, 10-20: catalog cards ----------------------------------------------------------------------------------
    test('09-20/10-20: new catalog cards are valid and point to files that exist', function()
        for area, ids in pairs(CARDS) do
            local base = '/docs/catalogo/dados/' .. area .. '/'
            local areaInfo = json.decode(readText(base .. '_area.json'))
            truthy(areaInfo.nome and areaInfo.resumo, area .. ' _area.json')
            for _, id in ipairs(ids) do
                local where = area .. '/' .. id
                local card = json.decode(readText(base .. id .. '.json'))
                for _, key in ipairs(REQUIRED) do
                    truthy(card[key] ~= nil, where .. ' field ' .. key)
                end
                eq(card.id, id, where .. ' id')
                truthy(STATES[card.estado], where .. ' estado')
                if card.estado == 'diferenca' then
                    truthy(card.diferencas and #card.diferencas > 0, where .. ' diferencas')
                end
                truthy(exists('/' .. card.modulo), where .. ' module ' .. card.modulo)
                for _, file in ipairs(card.arquivos) do
                    truthy(exists('/' .. file.caminho), where .. ' file ' .. file.caminho)
                end
                for _, packet in ipairs(card.pacotes or {}) do
                    truthy(packet.fonte and packet.fonte ~= '', where .. ' packet source')
                    truthy(packet.campos and #packet.campos > 0, where .. ' packet fields')
                    if packet.nosso then
                        truthy(exists('/' .. packet.nosso.arquivo), where .. ' ' .. packet.nosso.arquivo)
                    end
                end
            end
        end
    end)

    test('09-20/10-20: each card names a reader or sender that exists in the code', function()
        local sources = {}
        for area, ids in pairs(CARDS) do
            for _, id in ipairs(ids) do
                local card = json.decode(readText('/docs/catalogo/dados/' .. area .. '/' .. id .. '.json'))
                for _, packet in ipairs(card.pacotes or {}) do
                    if packet.nosso then
                        local file = packet.nosso.arquivo
                        sources[file] = sources[file] or readText('/' .. file)
                        has(sources[file], packet.nosso.funcao, area .. '/' .. id .. ' ' .. packet.opcode)
                    end
                end
            end
        end
    end)

    -- 01-22 ------------------------------------------------------------------------------------------------------
    test('01-22: no DDoS Protection option in the client, as the login analysis says', function()
        local files = walk('/modules', {})
        walk('/mods', files)
        for _, path in ipairs(files) do
            hasNot(readText(path):lower(), 'ddos', path)
        end
        local doc = readText('/docs/funcionalidades/login-e-conta/analise.md')
        hasNot(doc, 'Oficial também tem "Connect Using DDoS Protection"', 'login-e-conta/analise.md')
        has(doc, 'sem tela no QML extraído', 'login-e-conta/analise.md')
    end)

    -- Phase 5 record ---------------------------------------------------------------------------------------------
    test('record: modules moved to the backup are gone and no module requires them', function()
        for _, name in ipairs({ 'game_shop', 'game_paperdolls', 'game_tasks' }) do
            eq(g_modules.getModule(name), nil, name .. ' module')
        end
        local files = walk('/modules', {})
        walk('/mods', files)
        for _, path in ipairs(files) do
            if path:match('%.otmod$') then
                local text = readText(path)
                for _, name in ipairs({ 'game_shop', 'game_paperdolls', 'game_tasks' }) do
                    hasNot(text, '- ' .. name, path)
                end
            end
        end
        local doc = readText('/docs/referencia/catalogo-modulos.md')
        hasNot(doc, '`game_shop` (loja custom via extended opcode)', 'catalogo-modulos.md')
    end)

    test('record: debug tools are not loaded for the player', function()
        for _, name in ipairs({ 'client_debug_info', 'game_soundDebug', 'dev_otui' }) do
            local module = g_modules.getModule(name)
            if module then
                eq(module:isLoaded(), false, name .. ' loaded')
            end
        end
    end)

    test('record: tokens and old variables are as design-system.md says', function()
        local tokens = readText('/data/styles/0-tokens.otui')
        local doc = readText('/docs/referencia/design-system.md')
        -- tokens added in Phase 5 (TibiaStyle.qml l.328-333, l.386-395; DawnportTutorialPopup.qml; ProgressWidget.qml)
        for _, name in ipairs({ 'margin-cooldown-bar', 'cooldown-bar-height', 'cooldown-bar-icon-overlay-opacity',
                                 'lenshelp-background', 'lenshelp-border', 'tutorial-background', 'dawnport-caption-line',
                                 'dawnport-caption-line-right', 'progress-widget-bar' }) do
            has(tokens, '&' .. name .. ':', '0-tokens.otui')
            has(doc, '`&' .. name .. '`', 'design-system.md')
        end
        -- duplicates removed: each defined once
        for _, name in ipairs({ 'sidebar-width', 'widget-border-width', 'dialog-frame-width', 'dialog-header-line-height',
                                 'dialog-margin-border' }) do
            local _, count = tokens:gsub('\n&' .. name:gsub('%-', '%%-') .. ':', '')
            eq(count, 1, name .. ' definitions')
        end
        -- 0-vars.otui keeps only the five variables in use
        local vars = readText('/data/styles/0-vars.otui')
        local defined = {}
        for name in vars:gmatch('\n&([%w%-]+):') do
            defined[#defined + 1] = name
        end
        eq(#defined, 5, '0-vars.otui variables')
        for _, name in ipairs(defined) do
            has(doc, '`&' .. name .. '`', 'design-system.md')
        end
        eq(exists('/data/styles/global_alias_test.otui'), false, 'global_alias_test.otui')
        eq(exists('/data/styles/20-tables.otui'), false, '20-tables.otui')
    end)

    test('record: old version branches stay out (fight mode, map move position, 0x11, old market requests)', function()
        for _, name in ipairs({ 'GameMapMovePosition', 'GamePVPMode', 'GameTacticsWithoutFightMode',
                                 'FightOffensive', 'FightBalanced', 'FightDefensive' }) do
            eq(rawget(_G, name), nil, name)
        end
        eq(MarketRequest.OldMyOffers, nil, 'MarketRequest.OldMyOffers')
        eq(MarketRequest.OldMyHistory, nil, 'MarketRequest.OldMyHistory')
        hasNot(readText('/modules/client_entergame/characterlist.lua'), 'onGameUpdateNeeded', 'characterlist.lua')
        local doc = readText('/docs/referencia/versao-unica.md')
        has(doc, 'GameMapMovePosition', 'versao-unica.md')
        has(doc, 'Fase 5', 'versao-unica.md')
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

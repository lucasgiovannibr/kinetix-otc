-- Phase 5 offline tests, group "assumed_sistemas_loja": 11-35 (Team Finder activity cache without a version key),
-- 11-25 (marker on the vocation mask) and 16-12 (review of the ASSUMED(15.40) of Store, Social and game systems).
--   powershell -File tools\run_lua_tests.ps1 -Suite fase5_assumed_sistemas_loja
-- Each result goes to the log as "LUATEST PASS|FAIL <name>". Sources: TibiaMessageDialog.qml,
-- BossDifficultySelectionDialog.qml, StoreOfferPage.qml, client.en.qm (15.40), docs/referencia/versao-unica.md.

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

local function eq(actual, expected, label)
    if actual ~= expected then
        error((label or 'value') .. ': expected ' .. tostring(expected) .. ', got ' .. tostring(actual), 2)
    end
end

local function test(name, fn)
    local ok, err = pcall(fn)
    report(name, ok, err)
end

-- replaces tbl[name] while fn runs, restoring it even on error
local function withField(tbl, name, stub, fn)
    local real = tbl[name]
    tbl[name] = stub
    local ok, err = pcall(fn)
    tbl[name] = real
    if not ok then error(err, 0) end
end

local function source(path)
    local text = g_resources.readFileContents(path)
    assert(text and #text > 0, 'cannot read ' .. path)
    return text
end

local function count(text, needle)
    local n, start = 0, 1
    while true do
        local i = text:find(needle, start, true)
        if not i then return n end
        n, start = n + 1, i + #needle
    end
end

-- ------------------------------------------------------------------------------------------------ 11-35 / 11-25
local function runSocial()
    local social = modules.game_social
    assert(social and social.getActivities, 'game_social not loaded')

    test('11-35: the activity lists are loaded once and shared, whatever the version reports', function()
        local first = social.getActivities()
        assert(type(first) == 'table' and first.all and first.byKey, 'lists')
        local asked = 0
        withField(g_game, 'getClientVersion', function()
            asked = asked + 1
            return 1
        end, function()
            eq(social.getActivities(), first, 'same table after a version change')
        end)
        eq(asked, 0, 'getClientVersion asked again after the first load')
    end)

    test('11-35: every activity kind still starts with the "-- unspecified --" entry (id 0)', function()
        local lists = social.getActivities()
        for kind = 1, #social.ActivityNames do
            local entry = lists.byKey[kind .. ':0']
            assert(entry, 'kind ' .. kind)
            eq(entry.name, '-- unspecified --', 'kind ' .. kind)
        end
        local prefix, name = social.activityName(1, 0)
        eq(prefix, 'Boss'); eq(name, '-- unspecified --')
    end)

    test('11-35: data.lua keeps no cache by version', function()
        local text = source('/modules/game_social/data.lua')
        eq(count(text, 'activityCache'), 0, 'activityCache')
        eq(count(text, 'activityCache[version]'), 0, 'cache key')
    end)

    test('11-25: the 2^id vocation mask of the Team Finder carries ASSUMED(15.40)', function()
        local text = source('/modules/game_social/data.lua')
        assert(text:find('ASSUMED(15.40): the team\'s vocation mask uses 2^id', 1, true), 'marker')
        eq(#social.Vocations, 5, 'vocations')
    end)
end

-- ------------------------------------------------------------------------------------------------ 16-12
-- markers left after the review (each still without proof in the QML, client.en.qm, packets or decompiled code)
local REMAINING = {
    ['/modules/game_store/purchasedata.lua'] = 10,
    ['/modules/game_store/game_store.lua'] = 2,
    ['/modules/game_social/protocol.lua'] = 7,
    ['/modules/game_social/tab_assemble.lua'] = 2,
    ['/modules/game_social/tab_join.lua'] = 1,
    ['/modules/game_social/data.lua'] = 1,
    ['/modules/game_highscore/game_highscore.lua'] = 6,
    ['/modules/game_blessing/blessing.lua'] = 4,
    ['/modules/game_anniversary/anniversary.lua'] = 4,
    ['/modules/game_outfit/outfit.lua'] = 3,
    ['/modules/game_creaturepodium/creaturepodium.lua'] = 3,
    ['/modules/game_wheel/classes/wheelclass.lua'] = 2,
    ['/modules/game_wheel/classes/icons.lua'] = 2,
    ['/modules/game_wheel/classes/gematelier.lua'] = 2,
    ['/modules/game_skills/skills.lua'] = 2,
    ['/modules/game_questlog/game_questlog.lua'] = 2,
    ['/modules/game_playerdeath/playerdeath.lua'] = 2,
    ['/modules/game_npctrade/controllers/npc_trader.lua'] = 2,
    ['/modules/game_npctrade/controllers/npc_dialog.lua'] = 1,
    ['/modules/game_rewardwall/game_rewardwall.lua'] = 1,
    ['/modules/game_resultdialog/resultdialog.lua'] = 0,
    ['/modules/game_proficiency/shaped_perks.lua'] = 1,
    ['/modules/game_proficiency/proficiency_reshape.otui'] = 1,
    ['/modules/game_outfitmemorial/outfitmemorial.lua'] = 1,
    ['/modules/game_healthcircle/statusiconbar.lua'] = 1,
    ['/modules/game_healthcircle/game_healthcircle.lua'] = 1,
    ['/modules/game_charactertrade/charactertrade.lua'] = 1,
    ['/modules/game_bugreport/bugreport.lua'] = 1,
    ['/modules/game_bossdifficulty/bossdifficulty.lua'] = 0,
}

local function runReview()
    test('16-12: markers left per file after the review', function()
        local wrong = {}
        for path, expected in pairs(REMAINING) do
            local found = count(source(path), 'ASSUMED(15.40)')
            if found ~= expected then
                wrong[#wrong + 1] = string.format('%s %d (expected %d)', path, found, expected)
            end
        end
        assert(#wrong == 0, table.concat(wrong, '; '))
    end)

    test('16-12: confirmed ones became a comment with the source', function()
        assert(source('/modules/game_resultdialog/resultdialog.lua'):find('TibiaMessageDialog.qml (caption: "Message")', 1, true),
            'resultdialog')
        assert(source('/modules/game_bossdifficulty/bossdifficulty.lua'):find('controller.playerNames[0..4]', 1, true),
            'bossdifficulty')
        assert(source('/modules/game_store/game_store.lua'):find('store_offer_bundle_contents") = "This package contains:"', 1, true),
            'game_store')
    end)

    test('16-12 store: the bundle caption is the official "This package contains:"', function()
        local text = source('/modules/game_store/game_store.lua')
        assert(text:find("tr('This package contains:')", 1, true), 'official caption')
        eq(count(text, 'Bundle Contents:'), 0, 'old caption')
    end)
end

local function run()
    -- the expected texts are the English ones of client.en.qm: run in 'en' and give back the user's language
    local locale = modules.client_locales.getCurrentLocale and modules.client_locales.getCurrentLocale().name
    modules.client_locales.setLocale('en')
    local ok, err = pcall(function()
        runSocial()
        runReview()
    end)
    if locale then modules.client_locales.setLocale(locale) end
    if not ok then error(err, 0) end
end

function init()
    scheduleEvent(function()
        local ok, err = pcall(run)
        if not ok then
            failed = failed + 1
            g_logger.info('LUATEST FAIL setup ' .. tostring(err))
        end
        g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
        scheduleEvent(function() g_app.exit() end, 1200)
    end, 3000)
end

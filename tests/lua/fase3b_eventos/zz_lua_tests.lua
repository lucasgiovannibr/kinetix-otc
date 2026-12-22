-- Phase 3, part 2 (audit 2026-12-17), group "eventos_dialogos":
--   14-15 Info Banners: captions, texts and icons of InfoBannerWrapper.qml / InfoBannerIcon.qml (client.en.qm keys
--         info_banner_*), outfit, addon and mount apart, spell, weekly "any creature", Attack Stopped;
--   13-14 "Quick Loot Nearby Corpses" live on the Gameplay and Basic pages (OptionsPageGameplay.qml:45-46) and the 0x8F
--         variant of the mouse quick loot (1 on, 0 off; ASSUMED(15.40));
--   01-14 About ("Info") dialog of the Help page (AboutDialog.qml);
--   12-7  Spellbook: 0x96 of a spellbook opens ShowSpellBookDialog.qml instead of Edit Text;
--   05-5  guild message: 0x9B GUILDMESSAGE (opcode only) from the guild chat menu, 0xAE opens the edit window and Ok
--         sends 0x9C EDITGUILDMESSAGE (string16), as cliente_para_servidor/chat/0x9B_GUILDMESSAGE.txt and
--         0x9C_EDITGUILDMESSAGE.txt (15.40 client.exe).
-- Readers: the 0x75 GAMEEVENT bytes are the ones the Canary writes in ProtocolGame::sendTakeScreenshot
-- (src/server/network/protocol/protocolgame.cpp, branch GameEventPayload): achievement 0x02 + string, level 0x04 + u16,
-- skill 0x05 + u8 + u16, bestiary 0x06 + u16 race + u8 step. They go through ProtocolGame:parseTestBuffer (C++ reader
-- parseClientEvent) and the arguments of g_game.onClientEvent are turned into a banner by bannerInfo.
-- The other 0x75 types (cosmetic, spell, weekly, simple 9+) are not sent by the Canary: their arguments are given as the
-- C++ reader passes them (protocolgameparse.cpp, parseClientEvent).
-- 0xAE is read in C++ by the protocol group (g_game.onEditGuildMessage(text)); here the event is called directly.
--   powershell -File tools\run_lua_tests.ps1 -Suite fase3b_eventos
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

local function b8(v) return string.char(v % 256) end
local function b16(v) return b8(v) .. b8(math.floor(v / 256)) end
local function bstr(s) return b16(#s) .. s end

local steps = {}
local function step(fn) steps[#steps + 1] = fn end

local options = modules.client_options
local ICON = '/game_notifications/assets/images/nodo/icon-infobanner-'

-- event categories of the 0x75 payload (game_notifications/controllers/infobanner.lua, Otc::ClientEventType_t)
local CAT = { SIMPLE = 1, ACHIEVEMENT = 2, TITLE = 3, LEVEL = 4, SKILL = 5, BESTIARY = 6, BOSSTIARY = 7, QUEST = 8,
    COSMETIC = 9, PROFICIENCY = 10, BOUNTY = 11, WEEKLY = 12, SPELL = 13 }

local function banner(...)
    return modules.game_notifications.notificationsController.bannerInfo(...)
end

-- 0x75 bytes through the C++ reader; returns the arguments of every g_game.onClientEvent
local function parseGameEvent(bytes)
    local calls = {}
    local handlers = { onClientEvent = function(...) calls[#calls + 1] = { ... } end }
    connect(g_game, handlers, true)
    local protocol = ProtocolGame.create()
    protocol.onOpcode = function() return false end
    local ok, err = pcall(function() protocol:parseTestBuffer(bytes) end)
    disconnect(g_game, handlers)
    assert(ok, err)
    return calls
end

local function raceName(raceId)
    local race = g_things.getRaceData(raceId)
    return race and race.name ~= '' and race.name:capitalizeWords() or 'unknown'
end

-- a protocol that keeps what is sent, as g_game.getProtocolGame
local realGetProtocolGame
local captureProtocol
local function startCapture()
    captureProtocol = ProtocolGame.create()
    captureProtocol:setTestCapture(true)
    realGetProtocolGame = g_game.getProtocolGame
    g_game.getProtocolGame = function() return captureProtocol end
end
local function stopCapture()
    g_game.getProtocolGame = realGetProtocolGame
    captureProtocol:setTestCapture(false)
end

local savedShowInfoBanner, savedQuickLoot, savedLocale
step(function()
    if EnterGame and EnterGame.hide then EnterGame.hide() end
    savedShowInfoBanner = options.getOption('showInfoBanner')
    savedQuickLoot = options.getOption('quickLootAllCorpsesInArea')
    -- the expected captions are the English ones of client.en.qm
    savedLocale = modules.client_locales.getCurrentLocale and modules.client_locales.getCurrentLocale().name
    modules.client_locales.setLocale('en')
    -- the banners of the parsed events are not shown on the screen
    options.setOption('showInfoBanner', false, true)
end)

-- 14-15 -------------------------------------------------------------------------------------------------------------
step(function()
    test('14-15 outfit, addon and mount have their own captions (info_banner_*_unlocked)', function()
        local outfit = banner(CAT.COSMETIC, 128, 'Citizen', 0)
        eq(outfit.title, 'Outfit Unlocked', 'outfit caption')
        eq(outfit.desc, 'You have unlocked "Citizen".', 'outfit text')
        eq(outfit.img, ICON .. 'unlock', 'outfit icon')
        eq(outfit.extraData.creatureId, 128, 'outfit preview')
        local addon1 = banner(CAT.COSMETIC, 128, 'Citizen', 1)
        eq(addon1.title, 'Addon Unlocked', 'addon caption')
        eq(addon1.desc, 'You have unlocked "Citizen (Addon 1)".', 'addon 1 text')
        eq(banner(CAT.COSMETIC, 128, 'Citizen', 2).desc, 'You have unlocked "Citizen (Addon 2)".', 'addon 2 text')
        local mount = banner(CAT.COSMETIC, 368, 'Widow Queen', 3)
        eq(mount.title, 'Mount Unlocked', 'mount caption')
        eq(mount.desc, 'You have unlocked "Widow Queen".', 'mount text')
        eq(banner(CAT.COSMETIC, 128, '', 0), nil, 'no name, no banner (official returns {})')
        eq(banner(CAT.COSMETIC, 128, 'Citizen', 7), nil, 'unknown type')
    end)
    test('14-15 level 20 shows the promotion text and icon; other levels the level-up ones', function()
        local twenty = banner(CAT.LEVEL, 20)
        eq(twenty.title, 'Level 20', 'caption')
        eq(twenty.desc, 'Premium players can now receive a promotion.', 'text')
        eq(twenty.img, ICON .. 'promotion', 'icon')
        local other = banner(CAT.LEVEL, 21)
        eq(other.desc, 'You gained hit points, mana, and capacity.', 'text')
        eq(other.img, ICON .. 'levelup', 'icon')
    end)
    test('14-15 skill: caption charinfo_skill_*, text with capital Y, skill icon', function()
        local sword = banner(CAT.SKILL, 2, 50)
        eq(sword.title, 'Sword Fighting', 'caption')
        eq(sword.desc, 'Your skill has advanced to level 50', 'text')
        eq(sword.img, ICON .. 'skill-sword', 'icon')
        eq(banner(CAT.SKILL, 99, 50), nil, 'unknown skill')
    end)
    test('14-15 simple events: Attack Stopped exists and Capacity Limit uses the hint icon', function()
        local stopped = banner(CAT.SIMPLE, 9)
        eq(stopped.title, 'Attack Stopped', 'caption')
        eq(stopped.desc, 'Only click once to attack your target.', 'text')
        eq(stopped.img, ICON .. 'hint', 'icon')
        eq(banner(CAT.SIMPLE, 10).img, ICON .. 'hint', 'capacity icon (was the quest one)')
        eq(banner(CAT.SIMPLE, 14).img, ICON .. 'offtonewshores', 'leave Newhaven icon')
    end)
    test('14-15 quest, achievement and title texts of client.en.qm', function()
        eq(banner(CAT.QUEST, 'The Queen of the Banshees', 0).desc, 'You have begun "The Queen of the Banshees".', 'started')
        local done = banner(CAT.QUEST, 'The Queen of the Banshees', 1)
        eq(done.title, 'Quest completed', 'completed caption')
        eq(done.desc, 'You have finished "The Queen of the Banshees".', 'completed text')
        eq(banner(CAT.ACHIEVEMENT, 'Allow Cookies?').desc, 'You have earned "Allow Cookies?".', 'achievement')
        eq(banner(CAT.ACHIEVEMENT, ''), nil, 'achievement without name')
        local title = banner(CAT.TITLE, 'Big Spender')
        eq(title.title, 'Title Gained', 'title caption')
        eq(title.img, ICON .. 'title', 'title icon')
    end)
    test('14-15 weekly task: simple event 15 is "Any creature" with the weekly icon', function()
        local any = banner(1, 15)
        eq(any.title, 'Weekly Task', 'caption')
        eq(any.desc, 'Completed task: Any creature.', 'text')
        eq(any.img, ICON .. 'weeklytask', 'icon')
    end)
    test('14-15 spell unlocked: name of the spell and its icon', function()
        local spell = Spells.getSpellDataById(1)
        assert(spell, 'no spell 1 in SpellInfo')
        local info = banner(CAT.SPELL, 1)
        eq(info.title, 'New Spell Unlocked', 'caption')
        eq(info.desc, string.format('You have unlocked a new spell: "%s".', spell.name), 'text')
        eq(info.img, ICON .. 'unlock', 'icon')
        eq(info.extraData.spellClientId, spell.clientId, 'spell icon')
        eq(banner(CAT.SPELL, 999999), nil, 'unknown spell')
    end)
end)

step(function()
    test('14-15 Canary bytes: achievement 0x75 0x02 + string', function()
        local calls = parseGameEvent(b8(0x75) .. b8(0x02) .. bstr('Allow Cookies?'))
        eq(#calls, 1, 'events')
        local info = banner(unpack(calls[1]))
        eq(info.title, 'New Achievement', 'caption')
        eq(info.desc, 'You have earned "Allow Cookies?".', 'text')
    end)
    test('14-15 Canary bytes: level 0x75 0x04 + u16 20', function()
        local calls = parseGameEvent(b8(0x75) .. b8(0x04) .. b16(20))
        eq(#calls, 1, 'events')
        local info = banner(unpack(calls[1]))
        eq(info.title, 'Level 20', 'caption')
        eq(info.img, ICON .. 'promotion', 'icon')
    end)
    -- the u8 is the wire id of the official client (client.exe 1406717b0): 1 magic, 2 sword, 3 club, 4 axe,
    -- 5 fist, 6 distance, 7 shielding, 8 fishing. The Canary converts its CipbiaSkills_t (sword 8) to it
    -- (ProtocolGame::sendTakeScreenshot).
    test('14-15 Canary bytes: skill 0x75 0x05 + u8 2 (wire id of Sword) + u16 50', function()
        local calls = parseGameEvent(b8(0x75) .. b8(0x05) .. b8(2) .. b16(50))
        eq(#calls, 1, 'events')
        local info = banner(unpack(calls[1]))
        eq(info.title, 'Sword Fighting', 'caption')
        eq(info.desc, 'Your skill has advanced to level 50', 'text')
    end)
    test('14-15 queue as InfoBannerWrapper.qml: 5 counting the open one, no repeated banner', function()
        local nc = modules.game_notifications.notificationsController
        nc:hideImmediate()
        local ok, err = pcall(function()
            nc:show('A', 'same', nil, 1000, {}, 'k1')
            eq(nc.currentKey, 'k1', 'first one is open')
            nc:show('A', 'same', nil, 1000, {}, 'k1')
            eq(#nc.queue, 0, 'equal to the open one: dropped')
            nc:show('B', 'b', nil, 1000, {}, 'k2')
            nc:show('B', 'b', nil, 1000, {}, 'k2')
            eq(#nc.queue, 1, 'equal to one in the queue: dropped')
            for i = 3, 9 do
                nc:show('C' .. i, 'c', nil, 1000, {}, 'k' .. i)
            end
            eq(#nc.queue, 4, 'at most 5 counting the open one')
            eq(nc.queue[4].key, 'k5', 'the later ones are dropped')
        end)
        nc:hideImmediate()
        assert(ok, err)
    end)
    test('14-15 skill wire ids 1..8 of the official client, nothing outside', function()
        local names = { 'Magic Level', 'Sword Fighting', 'Club Fighting', 'Axe Fighting', 'Fist Fighting',
            'Distance Fighting', 'Shielding', 'Fishing' }
        for id, name in ipairs(names) do
            local calls = parseGameEvent(b8(0x75) .. b8(0x05) .. b8(id) .. b16(10))
            eq(banner(unpack(calls[1])).title, name, 'wire id ' .. id)
        end
        for _, id in ipairs({ 0, 9, 10, 11, 13 }) do
            local calls = parseGameEvent(b8(0x75) .. b8(0x05) .. b8(id) .. b16(10))
            eq(banner(unpack(calls[1])), nil, 'no banner for id ' .. id)
        end
    end)
    test('14-15 Canary bytes: bestiary 0x75 0x06 + u16 race + u8 step (1 revealed, other stage)', function()
        local RAT = 21
        local first = parseGameEvent(b8(0x75) .. b8(0x06) .. b16(RAT) .. b8(1))
        eq(#first, 1, 'events')
        local revealed = banner(unpack(first[1]))
        eq(revealed.title, 'New Bestiary', 'step 1 caption')
        eq(revealed.desc, string.format('You have discovered "%s".', raceName(RAT)), 'step 1 text')
        eq(revealed.extraData.raceId, RAT, 'creature in the icon')
        local later = banner(unpack(parseGameEvent(b8(0x75) .. b8(0x06) .. b16(RAT) .. b8(2))[1]))
        eq(later.title, 'Bestiary Progress', 'step 2 caption')
        eq(later.desc, string.format('You have progressed "%s".', raceName(RAT)), 'step 2 text')
    end)
end)

-- the banners are checked in English; the pages below were built in the user's language, so it comes back here
step(function()
    if savedLocale then modules.client_locales.setLocale(savedLocale) end
end)

-- 13-14 -------------------------------------------------------------------------------------------------------------
local QUICK_LOOT_HELP = "If \"Quick Loot Nearby Corpses\" is enabled, your character will loot up to 30 monster corpses per field, including the field you're standing on and the adjacent fields. If disabled, only the top corpse on the targeted field will be quick looted."

step(function()
    test('13-14 Quick Loot Nearby Corpses is a live box on Gameplay and Basic, with the official help', function()
        for _, name in ipairs({ 'gameplay', 'basicPanel' }) do
            local box = options.panels[name]:recursiveGetChildById('quickLootAllCorpsesInArea')
            assert(box, 'no box on ' .. name)
            eq(box:getStyle().__class, 'UIMenuOptionCheckBox', name .. ' class (no longer UnavailableOptionLine)')
            eq(box:getText(), tr('Quick Loot Nearby Corpses'), name .. ' text')
            assert(box.guiHelp, name .. ' no help')
            eq(box.guiHelp:getTooltip(), tr(QUICK_LOOT_HELP), name .. ' help')
        end
    end)
    test('13-14 Dash Walk and Show Spell Preview Tooltips are gone from Gameplay', function()
        local column = options.panels.gameplay:recursiveGetChildById('column')
        for _, child in ipairs(column:getChildren()) do
            local text = child.getText and child:getText() or ''
            assert(text ~= tr('Dash Walk') and text ~= tr('Show Spell Preview Tooltips'), 'extra line: ' .. text)
        end
    end)
    test('13-14 the box picks the 0x8F variant of the mouse quick loot: on 1, off 0', function()
        local box = options.panels.gameplay:recursiveGetChildById('quickLootAllCorpsesInArea')
        box:setChecked(true)
        eq(options.getOption('quickLootAllCorpsesInArea'), true, 'option on')
        eq(modules.game_interface.quickLootMapVariant(), 1, 'variant on')
        eq(options.panels.basicPanel:recursiveGetChildById('quickLootAllCorpsesInArea'):isChecked(), true, 'Basic follows')
        box:setChecked(false)
        eq(modules.game_interface.quickLootMapVariant(), 0, 'variant off')
    end)
    test('13-14 Reset of the Gameplay page restores it (on from the factory)', function()
        options.setOption('quickLootAllCorpsesInArea', false, true)
        options.resetOptions({ 'quickLootAllCorpsesInArea' })
        eq(options.getOption('quickLootAllCorpsesInArea'), true, 'default')
    end)
end)

-- 01-14 -------------------------------------------------------------------------------------------------------------
step(function()
    test('01-14 Info opens the About dialog of AboutDialog.qml (caption Info, width 250, website, Ok)', function()
        local dialog = options.showAboutDialog()
        assert(dialog and not dialog:isDestroyed(), 'no dialog')
        eq(dialog:getId(), 'aboutDialog', 'id')
        eq(dialog:getText(), tr('Info'), 'caption')
        eq(dialog:getWidth(), 250, 'width')
        local frame = dialog:getChildById('infoFrame')
        eq(frame:getChildById('clientType'):getText(), g_app.getName(), 'client type')
        eq(frame:getChildById('clientVersion'):getText(), tr('Version %s', g_app.getVersion()), 'version')
        local row = frame:getChildById('websiteRow')
        eq(row:getChildById('websiteLabel'):getText(), tr('Official Website'), 'website label')
        eq(row:getChildById('websiteButton'):getText(), 'www.tibia.com', 'website button')
        local ok = dialog:getChildById('okButton')
        eq(ok:getText(), tr('Ok'), 'Ok')
        assert(ok:getY() + ok:getHeight() <= dialog:getY() + dialog:getHeight(), 'Ok inside the frame')
        ok:onClick()
        assert(dialog:isDestroyed(), 'Ok closes it')
    end)
    test('01-14 Esc closes the About dialog', function()
        local dialog = options.showAboutDialog()
        dialog:onEscape()
        assert(dialog:isDestroyed(), 'Esc closes it')
    end)
end)

-- 12-7 --------------------------------------------------------------------------------------------------------------
local function findWindow(id)
    for _, child in ipairs(rootWidget:getChildren()) do
        if child:getId() == id and not child:isDestroyed() then
            return child
        end
    end
    return nil
end

step(function()
    local textwindow = modules.game_textwindow
    test('12-7 0x96 of a spellbook (3059, read only) opens the Spellbook dialog', function()
        local text = 'Spells for Level 8\n  exura - Light Healing : 20\n'
        -- arguments as the 0x96 reader passes them for the Canary spellbook.lua (showTextDialog(item:getId(), text))
        textwindow.onGameEditText(7, 3059, #text, text, '', '', false)
        local window = findWindow('spellBookWindow')
        assert(window, 'no Spellbook window')
        assert(not findWindow('textWindow'), 'Edit Text opened too')
        eq(window:getText(), tr('Spellbook'), 'caption')
        eq(window:getChildById('description'):getText(), tr('You read the following:'), 'sentence')
        eq(window:getChildById('textItem'):getItemId(), 3059, 'book')
        local edit = window:getChildById('text')
        eq(edit:getText(), text, 'text')
        eq(edit:isEditable(), false, 'read only')
        local archive = window:getChildById('magicalArchiveButton')
        eq(archive:getText(), tr('Magical Archive'), 'archive button')
        eq(archive:getWidth(), 100, 'archive width')
        eq(window:getChildById('cancelButton'):isVisible(), false, 'no Cancel')
        eq(window:getChildById('reportButton'):isVisible(), false, 'no Report Text')
        window:getChildById('okButton'):onClick()
        assert(window:isDestroyed(), 'Ok closes it')
    end)
    test('12-7 every spellbook id of the Canary script is known; another book keeps Show Text', function()
        for _, id in ipairs({ 3059, 6120, 8072, 8073, 8074, 8075, 8076, 8090, 11691, 14769, 16107, 20088, 21400, 22755,
            25699, 29431, 20089, 20090, 34153 }) do
            assert(textwindow.isSpellBook(id), 'not a spellbook: ' .. id)
        end
        textwindow.onGameEditText(8, 2821, 0, 'A book.', 'Someone', '', false)
        local window = findWindow('textWindow')
        assert(window, 'no Edit Text window for a book')
        assert(not findWindow('spellBookWindow'), 'Spellbook opened for a book')
        window:destroy()
    end)
end)

-- 05-5 --------------------------------------------------------------------------------------------------------------
step(function()
    local console = modules.game_console
    local function fakeTab(id, text, npc)
        return { channelId = id, npcChat = npc, getText = function() return text end }
    end
    test('05-5 the guild chat (id 0 or 10000-19999) gets "Edit guild message"', function()
        eq(console.isGuildChannelTab(fakeTab(0, 'Guild')), true, 'id 0')
        eq(console.isGuildChannelTab(fakeTab(10005, 'Guild')), true, 'guild range')
        eq(console.isGuildChannelTab(fakeTab(5, 'Trade')), false, 'trade')
        eq(console.isGuildChannelTab(fakeTab(20000, 'Team')), false, 'team finder')
        eq(console.isGuildChannelTab(fakeTab(0, 'NPCs')), false, 'NPCs')
        eq(console.isGuildChannelTab(fakeTab(nil, 'Local Chat')), false, 'no channel')
    end)
    test('05-5 the option sends 0x9B with the opcode alone', function()
        startCapture()
        local ok, err = pcall(function()
            eq(console.requestGuildMessage(), true, 'sent')
            eq(captureProtocol:takeTestSent(), string.char(0x9B), '0x9B bytes')
        end)
        stopCapture()
        assert(ok, err)
    end)
    test('05-5 0xAE opens the edit window and Ok sends 0x9C with the text (string16)', function()
        startCapture()
        local ok, err = pcall(function()
            -- the C++ reader of 0xAE calls g_game.onEditGuildMessage(text)
            g_game.onEditGuildMessage('Hunt at 8')
            local window = findWindow('textWindow')
            assert(window, 'no edit window')
            eq(window:getText(), tr('Edit Text'), 'caption')
            eq(window:getChildById('textItem'):isVisible(), false, 'no item')
            local edit = window:getChildById('text')
            eq(edit:getText(), 'Hunt at 8', 'current message')
            eq(edit:isEditable(), true, 'editable')
            eq(window:getChildById('cancelButton'):isVisible(), true, 'Cancel')
            edit:setText('Meet at the depot')
            window:getChildById('okButton'):onClick()
            assert(window:isDestroyed(), 'Ok closes it')
            local text = 'Meet at the depot'
            eq(captureProtocol:takeTestSent(), string.char(0x9C) .. bstr(text), '0x9C bytes')
        end)
        stopCapture()
        assert(ok, err)
    end)
    test('05-5 Cancel sends nothing', function()
        startCapture()
        local ok, err = pcall(function()
            local window = modules.game_textwindow.onGameEditGuildMessage('')
            eq(window:getChildById('description'):getText(),
                tr('It is currently empty.') .. '\n' .. tr('You can enter new text.'), 'empty sentence')
            window:getChildById('cancelButton'):onClick()
            assert(window:isDestroyed(), 'Cancel closes it')
            eq(captureProtocol:takeTestSent(), '', 'nothing sent')
        end)
        stopCapture()
        assert(ok, err)
    end)
end)

step(function()
    options.setOption('showInfoBanner', savedShowInfoBanner, true)
    options.setOption('quickLootAllCorpsesInArea', savedQuickLoot, true)
end)
step(function()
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
            scheduleEvent(nextStep, 400)
        end
    end
    scheduleEvent(nextStep, 3000)
end

-- Sound offline tests: 0x83 sounds and 0x85 triggers, the option filter, music, chat sounds, the three Sound pages
-- and the "Mute Anthem" button, no server.
--   powershell -File tools\run_lua_tests.ps1 -Suite sounds
-- The sounds really play, at 1 % of master volume. Captures go to the client config folder as wtest_sounds_<name>.png.

local passed, failed = 0, 0
local function report(name, ok, detail)
    if ok then passed = passed + 1; g_logger.info('LUATEST PASS ' .. name)
    else failed = failed + 1; g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(detail or '')) end
end
local function test(name, fn) report(name, pcall(fn)) end
local function eq(a, b, label)
    if a ~= b then error((label or 'value') .. ': expected ' .. tostring(b) .. ', got ' .. tostring(a), 2) end
end
local function near(a, b, label)
    if math.abs(a - b) > 0.011 then error((label or 'value') .. ': expected ' .. b .. ', got ' .. a, 2) end
end

local function b8(v) return string.char(v % 256) end
local function b16(v) return string.char(v % 256, math.floor(v / 256) % 256) end

local steps = {}
local function step(fn, delay) steps[#steps + 1] = { fn = fn, delay = delay or 100 } end

local GLOBAL, OWN, OTHERS, CREATURES = 0, 1, 2, 3
local HERE = { x = 1000, y = 1000, z = 7 }
local LEVEL_UP = 2772 -- event sound, volume and pitch always 1.0
local ACHIEVEMENT = 2771
local protocol, options, set
local byType = {}

local function mapSound(dx, dy, dz, source, effect, enum)
    local out = b8(0x83) .. b16(HERE.x + dx) .. b16(HERE.y + dy) .. b8(HERE.z + dz)
    out = out .. (enum and (b8(7) .. b8(enum)) or b8(6)) .. b8(source) .. b16(effect)
    return out .. b8(0)
end
local function trigger(kind, id) return b8(0x85) .. b8(kind) .. b16(id) end
local function events(effect)
    local out = {}
    for _, event in ipairs(g_sounds.getDebugSnapshot().events) do
        if event.soundEffectId == effect then out[#out + 1] = event end
    end
    return out
end
local function clearEvents()
    set('soundMaster', 0)
    set('soundMaster', 1)
end
local function enabled(type, source, chat) return g_sounds.isNumericSoundEnabled(byType[type], source, chat or 0) end
local function channel(type, source) return g_sounds.getNumericSoundChannel(byType[type], source) end

local PAGES = {
    { 'soundMaster', 'soundMusic', 'soundAnthem', 'soundAmbience', 'soundItems', 'soundFoodAndBeverages', 'soundMoveItem',
        'soundEventVolume' },
    { 'battleSoundOwnBattle', 'battleSoundOwnBattlesubChannelsSpells', 'battleSoundOwnBattleSubChannelsAttack',
        'battleSoundOwnBattleSoundSubChannelsHealing', 'battleSoundOwnBattleSoundSubChannelsSupport',
        'battleSoundOwnBattleSoundSubChannelsWeapons', 'battleSoundOtherPlayers', 'battleSoundOtherPlayersSubChannelsSpells',
        'battleSoundOtherPlayersSubChannelsAttack', 'battleSoundOtherPlayersSubChannelsHealing',
        'battleSoundOtherPlayersSubChannelsSupport', 'battleSoundOtherPlayersSubChannelsWeapons', 'battleSoundCreature',
        'battleSoundCreatureSubChannelsNoises', 'battleSoundCreatureSubChannelsNoisesDeath',
        'battleSoundCreatureSubChannelsAttacksAndSpells' },
    { 'soundUI', 'soundUIsubChannelsInteractions', 'soundUIsubChannelsJoinLeaveParty', 'soundUIsubChannelsVipLoginLogout',
        'soundNotificationConsoleMessages', 'soundNotificationsubChannelsParty', 'soundNotificationsubChannelsGuild',
        'soundNotificationsubChannelsLocalChat', 'soundNotificationsubChannelsPrivateMessages',
        'soundNotificationsubChannelsNPC', 'soundNotificationsubChannelsGlobal', 'soundNotificationsubChannelsTeamFinder',
        'soundNotificationsubChannelsRaidAnnouncements', 'soundNotificationsubChannelsSystemAnnouncements' }
}

step(function()
    options = modules.client_options
    set = options.setOption
    set('soundMaster', 0)
    g_game.setClientVersion(g_game.getFixedClientVersion())
    g_game.setProtocolVersion(1540)
    g_modules.ensureModuleLoaded('game_interface')
    for id = 1, 3000 do
        local kind = g_sounds.getSoundEffectType(id)
        if kind ~= 0 and not byType[kind] then byType[kind] = id end
    end
    protocol = ProtocolGame.create()
end, 500)

-- defaults and volumes
step(function()
    for _, keys in ipairs(PAGES) do options.resetOptions(keys) end
    test('official defaults: master 100, music 50, the rest 100 and every box ticked', function()
        for _, keys in ipairs(PAGES) do
            for _, key in ipairs(keys) do
                local value = options.getOption(key)
                if type(value) == 'number' then eq(value, key == 'soundMusic' and 50 or 100, key) else eq(value, true, key) end
            end
        end
    end)
    set('soundMaster', 1)
    test('1 % is a real volume', function()
        eq(g_sounds.isAudioEnabled(), true, 'audio')
        near(g_sounds.getChannel(SoundChannels.Music):getGain() * 100, 0.5, 'music gain x 100')
    end)
    test('each slider reaches its own channel', function()
        local channels = { soundMusic = 'Music', soundAmbience = 'Ambient', soundItems = 'Item', soundEventVolume = 'Event',
            soundUI = 'SoundUI', battleSoundOwnBattle = 'OwnBattles', battleSoundOtherPlayers = 'OthersPlayers',
            battleSoundCreature = 'Creature' }
        for key, name in pairs(channels) do
            local old = options.getOption(key)
            set(key, 40)
            near(g_sounds.getChannel(SoundChannels[name]):getGain() * 100, 0.4, key)
            set(key, old)
        end
    end)
end)

-- filter by type and origin (client.exe 0x140575780)
step(function()
    test('channel of each type and origin', function()
        for _, kind in ipairs({ 1, 2, 3, 4, 19 }) do
            eq(channel(kind, OWN), SoundChannels.OwnBattles, kind .. ' own')
            eq(channel(kind, OTHERS), SoundChannels.OthersPlayers, kind .. ' others')
            eq(channel(kind, CREATURES), SoundChannels.Creature, kind .. ' creatures')
            eq(channel(kind, GLOBAL), SoundChannels.Effect, kind .. ' global: master only')
        end
        for _, kind in ipairs({ 5, 6 }) do -- the 15.40 bank has no sound of type 7 (creature attack)
            for source = 0, 3 do eq(channel(kind, source), SoundChannels.Creature, kind .. ' from ' .. source) end
        end
        eq(channel(8, 0), SoundChannels.Ambient, 'ambience')
        eq(channel(9, 1), SoundChannels.Item, 'food'); eq(channel(10, 1), SoundChannels.Item, 'move')
        eq(channel(11, 1), SoundChannels.Event, 'event')
        for kind = 12, 18 do eq(channel(kind, 1), SoundChannels.SoundUI, kind .. ' ui') end
    end)
    local function only(key, kind, source, chat)
        eq(enabled(kind, source, chat), true, key .. ' on')
        set(key, false)
        local off = enabled(kind, source, chat)
        set(key, true)
        eq(off, false, key .. ' off')
    end
    test('every box turns its sound off', function()
        only('battleSoundOwnBattlesubChannelsSpells', 1, OWN); only('battleSoundOwnBattleSubChannelsAttack', 1, OWN)
        only('battleSoundOwnBattlesubChannelsSpells', 2, OWN); only('battleSoundOwnBattleSoundSubChannelsHealing', 2, OWN)
        only('battleSoundOwnBattlesubChannelsSpells', 3, OWN); only('battleSoundOwnBattleSoundSubChannelsSupport', 3, OWN)
        only('battleSoundOwnBattleSoundSubChannelsWeapons', 4, OWN)
        only('battleSoundOtherPlayersSubChannelsSpells', 1, OTHERS); only('battleSoundOtherPlayersSubChannelsAttack', 1, OTHERS)
        only('battleSoundOtherPlayersSubChannelsHealing', 2, OTHERS); only('battleSoundOtherPlayersSubChannelsSupport', 3, OTHERS)
        only('battleSoundOtherPlayersSubChannelsWeapons', 4, OTHERS)
        for _, kind in ipairs({ 1, 2, 3, 4, 19 }) do only('battleSoundCreatureSubChannelsAttacksAndSpells', kind, CREATURES) end
        only('battleSoundCreatureSubChannelsNoises', 5, CREATURES); only('battleSoundCreatureSubChannelsNoisesDeath', 6, CREATURES)
        only('soundFoodAndBeverages', 9, OWN); only('soundMoveItem', 10, OWN); only('soundUIsubChannelsInteractions', 12, GLOBAL)
        only('soundUIsubChannelsJoinLeaveParty', 15, OWN); only('soundUIsubChannelsVipLoginLogout', 16, OWN)
        only('soundNotificationsubChannelsRaidAnnouncements', 17, GLOBAL)
        only('soundNotificationsubChannelsSystemAnnouncements', 18, GLOBAL)
        only('soundNotificationConsoleMessages', 13, GLOBAL); only('soundNotificationsubChannelsLocalChat', 13, GLOBAL)
    end)
    test('each chat has its own box, under Console Messages', function()
        local boxes = { LocalChat = 1, NPC = 2, PrivateMessages = 3, Party = 4, Guild = 5, Global = 6, TeamFinder = 7 }
        for name, chat in pairs(boxes) do
            only('soundNotificationsubChannels' .. name, 14, GLOBAL, chat)
            only('soundNotificationConsoleMessages', 14, GLOBAL, chat)
        end
        eq(enabled(14, GLOBAL, 0), false, 'unknown chat')
    end)
    test('party, VIP and interface sounds do not depend on Console Messages', function()
        set('soundNotificationConsoleMessages', false)
        local all = enabled(12, 0) and enabled(15, 0) and enabled(16, 0)
        set('soundNotificationConsoleMessages', true)
        eq(all, true, 'enabled')
    end)
    test('generic spell sound needs Spells and any of its boxes', function()
        local keys = { 'battleSoundOwnBattleSubChannelsAttack', 'battleSoundOwnBattleSoundSubChannelsHealing',
            'battleSoundOwnBattleSoundSubChannelsSupport' }
        set(keys[1], false); set(keys[2], false)
        local one = enabled(19, OWN)
        set(keys[3], false)
        local none = enabled(19, OWN)
        for _, key in ipairs(keys) do set(key, true) end
        eq(one, true, 'one box'); eq(none, false, 'no box')
    end)
    test('a volume at zero silences its sounds', function()
        set('soundEventVolume', 0)
        local off = enabled(11, OWN)
        set('soundEventVolume', 100)
        eq(off, false, 'event')
    end)
end)

-- 0x83: the local player only exists while a login is under way; the connection below is refused by this machine
step(function()
    test('0x83 sounds: distance, floors, one sound per effect, the loudest', function()
        g_game.loginWorld('a', 'b', 'Test', '127.0.0.1', 1, 'Tester', '', '', '')
        g_game.getLocalPlayer():setPosition(HERE)
        g_map.addThing(Item.create(2113, 1), { x = HERE.x + 2, y = HERE.y, z = HERE.z }, -1) -- object ambience 8
        protocol:parseTestBuffer(mapSound(5, 2, 0, OWN, LEVEL_UP) .. mapSound(3, 0, 0, OWN, LEVEL_UP) .. mapSound(0, 7, 0, OWN, LEVEL_UP))
        protocol:parseTestBuffer(mapSound(1, 0, 1, OWN, ACHIEVEMENT)) -- 1 step and one floor: 100 - 10 x 4
        protocol:parseTestBuffer(mapSound(10, 0, 0, OWN, 2773)) -- 10 steps: silent
        protocol:parseTestBuffer(mapSound(0, 0, 0, OWN, 2770, 1)) -- second sound, 250 ms later
    end)
end, 120)
step(function()
    test('0x83 results', function()
        local loud = events(LEVEL_UP)
        eq(#loud, 1, 'plays once'); near(loud[1].gain, 0.7, 'loudest is 3 steps away'); eq(loud[1].channelId, SoundChannels.Event, 'channel')
        near(events(ACHIEVEMENT)[1].gain, 0.6, 'floor counts 3 steps')
        eq(#events(2773), 0, 'out of reach')
        eq(#events(2770), 0, 'second sound waits')
    end)
end, 300)
step(function()
    test('0x83 type 7 plays after the impact delay', function()
        eq(#events(2770), 1, 'played'); eq(events(2770)[1].secondary, true, 'secondary')
    end)
    test('no cooldown: the same effect plays again right away', function()
        protocol:parseTestBuffer(mapSound(0, 0, 0, OWN, LEVEL_UP))
    end)
end, 500)
step(function()
    test('object ambience: 10 % less for each step, looping', function()
        local item = g_sounds.getDebugSnapshot().items[1]
        assert(item, 'state'); eq(item.effectId, 8, 'effect'); near(item.distance, 2, 'distance')
        local found
        for _, source in ipairs(g_sounds.getDebugSnapshot().sources) do
            if source.channelId == SoundChannels.Ambient and source.looping then found = source end
        end
        assert(found, 'source'); near(found.gain * 100, 0.8, 'gain x 100 (80 % of 1 %)')
        g_map.clean()
    end)
    test('second play happened', function() eq(#events(LEVEL_UP), 2, 'events') end)
    g_game.cancelLogin()
    g_sounds.setMusicTemplate(0) -- the anthem takes 2 s to fade out
end, 2500)

-- 0x85
step(function()
    test('0x85 is read as u8 type + u16 id', function()
        protocol:parseTestBuffer(trigger(0, 3) .. trigger(1, 22) .. trigger(2, LEVEL_UP))
        eq(g_sounds.getAmbienceStreamId(), 3, 'ambience'); eq(g_sounds.getMusicTemplateId(), 22, 'music')
    end)
end, 300)
step(function()
    test('immediate music starts at once and ambience loops', function()
        eq(g_sounds.getMusicTrackId(), 22, 'track')
        local loop, music
        for _, source in ipairs(g_sounds.getDebugSnapshot().sources) do
            if source.channelId == SoundChannels.Ambient and source.looping then loop = source end
            if source.channelId == SoundChannels.Music then music = source end
        end
        assert(loop, 'ambience source'); assert(music, 'music source')
        near(music.gain * 100, 0.5, 'music at 50 % of 1 %')
    end)
    test('a slider reaches what is already playing', function()
        set('soundMusic', 20)
        local gain
        for _, source in ipairs(g_sounds.getDebugSnapshot().sources) do
            if source.channelId == SoundChannels.Music then gain = source.gain end
        end
        set('soundMusic', 50)
        near(gain * 100, 0.2, 'gain x 100')
    end)
    test('numeric trigger plays with the event volume', function() eq(#events(LEVEL_UP), 1, 'events') end)
    protocol:parseTestBuffer(trigger(0, 0) .. trigger(1, 1))
end, 2600)
step(function()
    test('id 0 stops the ambience; a common track waits after an immediate one', function()
        eq(g_sounds.getAmbienceStreamId(), 0, 'ambience')
        eq(g_sounds.getMusicTrackId(), 0, 'immediate track faded out')
        local pause = g_sounds.getMusicPause()
        assert(pause >= 110 and pause <= 600, 'pause ' .. pause)
        for _, source in ipairs(g_sounds.getDebugSnapshot().sources) do -- a short effect of the ambience may still be ending
            assert(source.channelId ~= SoundChannels.Ambient or not source.looping, 'ambience still on') end
    end)
    g_sounds.setMusicTemplate(0)
    eq(g_sounds.playTitleMusic(), true, 'title')
end, 300)
step(function()
    test('anthem: title track of the bank, follows its box', function()
        eq(g_sounds.getMusicTrackId(), 7, 'track')
        set('soundAnthem', false)
    end)
end, 300)
step(function()
    test('anthem muted', function() eq(g_sounds.getMusicTrackId(), 0, 'track') end)
    set('soundAnthem', true)
end, 300)
step(function()
    test('anthem back', function() eq(g_sounds.getMusicTrackId(), 7, 'track') end)
    set('soundMaster', 0)
end, 300)
step(function()
    test('master off stops everything and keeps what was asked for', function()
        eq(g_sounds.getMusicTrackId(), 0, 'track'); eq(g_sounds.getMusicTemplateId(), 7, 'template')
    end)
    set('soundMaster', 1)
end, 300)
step(function()
    test('master on brings the music back', function() eq(g_sounds.getMusicTrackId(), 7, 'track') end)
end)

-- "Mute Anthem" button of the login bar
step(function()
    if EnterGame and EnterGame.firstShow then EnterGame.show() end
    local button = g_ui.getRootWidget():recursiveGetChildById('muteAnthemButton')
    test('Mute Anthem button', function()
        assert(button, 'exists')
        eq(button:isOn(), false, 'idle'); eq(button:isEnabled(), true, 'enabled'); eq(button:getTooltip(), tr('Mute Anthem'), 'tooltip')
        button:onClick()
        eq(modules.client_options.getOption('soundAnthem'), false, 'option')
        eq(button:isOn(), true, 'pressed'); eq(button:getTooltip(), tr('Unmute Anthem'), 'tooltip pressed')
        set('soundMusic', 0)
        eq(button:isEnabled(), false, 'disabled with music off')
        assert(button:getTooltip():find('"'), 'official reason')
        set('soundMusic', 50); set('soundAnthem', true)
        eq(button:isEnabled(), true, 'enabled again'); eq(button:isOn(), false, 'idle again')
    end)
end, 300)
step(function() g_app.doScreenshot('wtest_sounds_login.png') end, 300)

-- chat
step(function()
    test('channel ids', function()
        local source = modules.game_console.getChannelSoundSource
        eq(source(0), ChatSoundSource.Guild, '0'); eq(source(1), ChatSoundSource.Party, '1'); eq(source(3), ChatSoundSource.Global, '3')
        eq(source(50), ChatSoundSource.Private, '50'); eq(source(10000), ChatSoundSource.Guild, '10000')
        eq(source(20000), ChatSoundSource.TeamFinder, '20000'); eq(source(30000), ChatSoundSource.Party, '30000')
        eq(source(65535), ChatSoundSource.None, '65535')
    end)
    test('messages ask for the right sound', function()
        local console = modules.game_console
        local asked = {}
        local real, realPlayer, realOption = g_sounds.playNumericSound, g_game.getLocalPlayer, options.getOption
        g_sounds.playNumericSound = function(id, chat) asked[#asked + 1] = id .. ':' .. chat end
        g_game.getLocalPlayer = function() return { hasVip = function() return false end, setTyping = function() end } end
        local newTab = true
        options.getOption = function(key)
            if key == 'openNewPrivateMessagesInNewTab' then return newTab end
            if key == 'showPrivateMessagesOnScreen' then return false end
            return realOption(key)
        end
        local ok, err = pcall(function()
            console.addChannel('Advertising', 5)
            console.onTalk('Someone', 10, MessageModes.Channel, 'hello', 5)
            newTab = false
            console.onTalk('Stranger', 10, MessageModes.PrivateFrom, 'psst', 0)
            newTab = true
            console.onTalk('Friend', 10, MessageModes.PrivateFrom, 'psst', 0)
            console.onTalk('Seller', 0, MessageModes.NpcFrom, 'hi', 0)
            console.onTalk('Someone', 10, MessageModes.Say, 'public speech', 0, nil)
        end)
        g_sounds.playNumericSound, g_game.getLocalPlayer, options.getOption = real, realPlayer, realOption
        assert(ok, err)
        eq(table.concat(asked, ' '), '2782:6 2783:1 2782:3 2782:2', 'asked')
    end)
end)

-- press and release of a button, opening of a window
step(function()
    clearEvents()
    local window = g_ui.createWidget('TibiaMainDialog', g_ui.getRootWidget())
    window:setId('zzSoundDialog')
    window:setSize({ width = 200, height = 100 })
    local hidden = g_ui.createWidget('TibiaMainDialog', g_ui.getRootWidget())
    hidden:hide()
    scheduleEvent(function() window:destroy() hidden:destroy() end, 250)
end, 200)
step(function()
    test('a dialog plays the open sound once', function() eq(#events(ClientSounds.OpenDialogOrWidget), 1, 'events') end)
end, 300)

-- pages
local function page() return options.controller.ui.selectedOption end
local function child(id) return page():recursiveGetChildById(id) end
local function openPage(sub)
    options.openOptionsCategory('Sound', sub)
end
step(function()
    if EnterGame and EnterGame.hide then EnterGame.hide() end
    options.toggle()
end, 200)
step(function()
    openPage()
    set('soundMaster', 100)
    test('slider texts', function()
        eq(child('soundMaster'):getText(), tr('Master Volume:') .. ' 100 %', 'master')
        eq(child('soundMusic'):getText(), tr('Music Volume:') .. ' 50 %', 'music')
        set('soundMaster', 0)
        eq(child('soundMaster'):getText(), tr('Master Volume:') .. ' 0 % ' .. tr('(off)'), 'off')
    end)
    test('master off disables the rest and keeps the marks', function()
        eq(child('soundMaster'):isEnabled(), true, 'master'); eq(child('soundMusic'):isEnabled(), false, 'music')
        eq(child('soundAnthem'):isEnabled(), false, 'anthem'); eq(child('soundAnthem'):isChecked(), true, 'anthem mark')
    end)
end, 300)
step(function() g_app.doScreenshot('wtest_sounds_sound_off.png') end, 300)
step(function()
    set('soundMaster', 1)
    test('a volume at zero disables only its boxes', function()
        set('soundMusic', 0); eq(child('soundAnthem'):isEnabled(), false, 'anthem'); eq(child('soundMoveItem'):isEnabled(), true, 'item')
        set('soundItems', 0); eq(child('soundMoveItem'):isEnabled(), false, 'move'); eq(child('soundFoodAndBeverages'):isEnabled(), false, 'food')
        set('soundMusic', 50); set('soundItems', 100)
        eq(child('soundAnthem'):isEnabled() and child('soundMoveItem'):isEnabled(), true, 'back')
    end)
end, 200)
step(function() g_app.doScreenshot('wtest_sounds_sound.png') end, 300)
local SUB = {
    { 'Battle Sounds', 'battle', 'battleSoundOwnBattlesubChannelsSpells', 'battleSoundOwnBattleSubChannelsAttack' },
    { 'UI Sounds', 'ui', 'soundNotificationConsoleMessages', 'soundNotificationsubChannelsParty' }
}
for _, sub in ipairs(SUB) do
    step(function()
        openPage(sub[1])
        test(sub[1] .. ': children are disabled with the parent and keep the mark', function()
            eq(child('info'):isVisible(), false, 'warning')
            child(sub[3]):setChecked(false)
            eq(child(sub[4]):isEnabled(), false, 'child'); eq(child(sub[4]):isChecked(), true, 'mark')
            eq(g_settings.getBoolean(sub[4]), true, 'saved')
        end)
    end, 200)
    step(function() g_app.doScreenshot('wtest_sounds_' .. sub[2] .. '_parent_off.png') end, 300)
    step(function() child(sub[3]):setChecked(true) end, 200)
    step(function()
        test(sub[1] .. ': parent back', function() eq(child(sub[4]):isEnabled(), true, 'child') end)
        g_app.doScreenshot('wtest_sounds_' .. sub[2] .. '.png')
    end, 300)
    step(function() set('soundMaster', 0) end, 200)
    step(function()
        test(sub[1] .. ': warning with the sound off', function()
            eq(child('info'):isVisible(), true, 'warning'); eq(child('content'):isEnabled(), false, 'content')
        end)
        g_app.doScreenshot('wtest_sounds_' .. sub[2] .. '_off.png')
    end, 300)
    step(function() set('soundMaster', 1) end)
end
step(function()
    test('texts fit the page', function()
        for _, sub in ipairs({ false, 'Battle Sounds', 'UI Sounds' }) do
            openPage(sub or nil)
            local function walk(widget)
                for _, w in ipairs(widget:getChildren()) do
                    local class = w:getStyle().__class
                    if (class == 'UICheckBox' or class == 'UIMenuOptionCheckBox' or class == 'UIMenuSlider') and #w:getText() > 0 then
                        assert(w:getTextSize().width <= w:getWidth(), w:getText() .. ' is cut')
                    end
                    walk(w)
                end
            end
            walk(page())
        end
    end)
    options.toggle()
end)

local function runSteps(i, finish)
    if i > #steps then return finish() end
    local ok, err = pcall(steps[i].fn)
    if not ok then report('step ' .. i, false, err) end
    scheduleEvent(function() runSteps(i + 1, finish) end, steps[i].delay)
end

function init()
    scheduleEvent(function()
        runSteps(1, function()
            g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
            scheduleEvent(function() g_app.exit() end, 300)
        end)
    end, 3000)
end

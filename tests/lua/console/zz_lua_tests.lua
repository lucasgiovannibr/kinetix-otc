-- Console offline tests: where each message of the 0xB4 and 0xAA goes (through the C++ reader), the options of the
-- Console and Game Window pages and the lines already written, no server.
--   powershell -File tools\run_lua_tests.ps1 -Suite console

local passed, failed = 0, 0
local function report(name, ok, detail)
    if ok then passed = passed + 1; g_logger.info('LUATEST PASS ' .. name)
    else failed = failed + 1; g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(detail or '')) end
end
local function test(name, fn) report(name, pcall(fn)) end
local function eq(a, b, label)
    if a ~= b then error((label or 'value') .. ': expected ' .. tostring(b) .. ', got ' .. tostring(a), 2) end
end
-- the Reset asks first: presses Ok in its box
local function acceptReset()
    for _, child in ipairs(rootWidget:getChildren()) do
        if child.title and child.title:getText() == tr('Reset Options') then return signalcall(child.onEnter, child) end
    end
    error('no reset box')
end


local options = modules.client_options
local console = modules.game_console
local textmessage = modules.game_textmessage
local protocol = ProtocolGame.create()
local steps = {}
local function step(fn) steps[#steps + 1] = fn end

local function b8(v) return string.char(v % 256) end
local function b16(v) return b8(v) .. b8(math.floor(v / 256)) end
local function b32(v) return b16(v % 65536) .. b16(math.floor(v / 65536)) end
local function str(s) return b16(#s) .. s end
local function pos() return b16(100) .. b16(100) .. b8(7) end

-- 0xB4: extra is what comes between the mode and the text
local function message(mode, text, extra) protocol:parseTestBuffer(b8(0xB4) .. b8(mode) .. (extra or '') .. str(text)) end
-- 0xAA without a statement id
local function talk(mode, name, level, text, extra)
    protocol:parseTestBuffer(b8(0xAA) .. b32(0) .. str(name) .. b16(level) .. b8(mode) .. (extra or '') .. str(text))
end

local function buffer(tab) return tab.tabPanel:getChildById('consoleBuffer') end
local function last(tab) return buffer(tab):getLastChild() end
local function find(tab, text)
    for _, label in ipairs(buffer(tab):getChildren()) do
        if label:getText():find(text, 1, true) then return label end
    end
end
-- names of the open tabs where the text is, and the labels of the screen
local function where(text)
    local out = {}
    for _, tab in ipairs({ console.defaultTab, console.serverTab, console.getTab('Guild'), console.getTab('Party'),
        console.getTab('Trade'), console.getTab(tr('Loot')) }) do
        if find(tab, text) then out[#out + 1] = tab:getText() end
    end
    return table.concat(out, ',')
end
local function screen(text)
    for _, id in ipairs({ 'lowCenterLabel', 'middleCenterLabel', 'highCenterLabel', 'statusLabel', 'privateLabel', 'broadcastLabel' }) do
        local label = textmessage.messagesPanel:recursiveGetChildById(id)
        if label:isVisible() and label:getText():find(text, 1, true) then return id end
    end
    return 'no'
end
local function color(widget)
    local c = widget:getColor()
    if type(c) ~= 'table' then return tostring(c):lower() end
    return string.format('#%02x%02x%02x', c.r, c.g, c.b)
end

local FILTERS = { 'showInfoMessagesInConsole', 'showEventMessagesInConsole', 'showStatusMessagesInConsole',
    'showOthersStatusMessagesInConsole' }
local function filters(value)
    for _, key in ipairs(FILTERS) do options.setOption(key, value) end
end

local online, serverTabs, texts, addStaticText
local SERVER_LOG = tr('Server Log')
local LOCAL_CHAT = tr('Local Chat')

step(function()
    g_game.setClientVersion(g_game.getFixedClientVersion())
    if EnterGame and EnterGame.hide then EnterGame.hide() end
    for _, name in ipairs({ 'client_background', 'client_bottommenu' }) do
        if modules[name] and modules[name].hide then modules[name].hide() end
    end
    modules.game_interface.show()
    g_game.loginWorld('a', 'b', 'Test', '127.0.0.1', 1, 'Tester', '', '', '')
    online = g_game.isOnline
    g_game.isOnline = function() return true end
    serverTabs = g_settings.getList('console_server_message_tabs')
    g_settings.setList('console_server_message_tabs', {})
    test('Show Status Messages of Others is on by default', function()
        eq(dofile('/modules/client_options/data_options').showOthersStatusMessagesInConsole, true, 'default')
    end)
    options.setOption('showTimestampsInConsole', false)
    options.setOption('showTimestampsSeconds', false)
    options.setOption('showLevelsInConsole', true)
    options.setOption('openNewPrivateMessagesInNewTab', false)
    for _, key in ipairs({ 'displayText', 'showLootMessagesOnScreen', 'showPrivateMessagesOnScreen', 'showPotionMessagesOnScreen',
        'showOwnSpellsOnScreen', 'showOthersSpellsOnScreen', 'showHotkeyUsageOnScreen', 'showBoostedCreatureOnScreen',
        'showOfflineTrainingOnScreen', 'showStoreMessagesOnScreen' }) do options.setOption(key, true) end
    console.addChannel('Guild', 0)
    console.addChannel('Party', 1)
    console.addChannel('Trade', 5)
    console.consoleTabBar:selectTab(console.defaultTab)
    -- the map is not there: keeps what would be written on it
    texts = {}
    addStaticText = g_map.addStaticText
    g_map.addStaticText = function(text) texts[#texts + 1] = text end
end)

step(function()
    test('0xB4 with the four filters off: what always goes to the console, and what does not', function()
        filters(false)
        -- mode, extra, console, screen
        for _, row in ipairs({
            { 17, '', 'no', 'statusLabel' }, { 18, '', SERVER_LOG, 'lowCenterLabel' }, { 19, '', 'no', 'middleCenterLabel' },
            { 20, '', SERVER_LOG, 'lowCenterLabel' }, { 21, '', 'no', 'statusLabel' }, { 22, '', 'no', 'highCenterLabel' },
            { 30, '', 'no', 'statusLabel' }, { 32, '', 'no', 'highCenterLabel' }, { 33, b16(0), 'Guild', 'no' },
            { 34, b16(1), 'Party', 'middleCenterLabel' }, { 35, b16(1), 'Party', 'no' }, { 6, b16(5), 'Trade', 'no' },
            { 38, '', SERVER_LOG, 'middleCenterLabel' }, { 39, '', 'no', 'highCenterLabel' },
            { 43, pos() .. b32(0) .. b8(0), 'no', 'no' }, { 44, '', SERVER_LOG, 'highCenterLabel' },
            { 48, '', SERVER_LOG, 'no' }, { 49, '', SERVER_LOG, 'middleCenterLabel' },
            { 50, '', SERVER_LOG, 'middleCenterLabel' }, { 51, '', SERVER_LOG, 'middleCenterLabel' },
            { 54, '', 'no', 'statusLabel' },
            { 40, '', 'no', 'no' }
        }) do
            local text = 'filtered mode ' .. row[1] .. '.'
            message(row[1], text, row[2])
            local tab = where(text)
            eq(tab == '' and 'no' or tab, row[3], 'console, mode ' .. row[1])
            eq(screen(text), row[4], 'screen, mode ' .. row[1])
        end
    end)
    test('0xB4: the option of each filtered mode', function()
        local value = pos() .. b32(0) .. b8(0)
        local damage = value .. b32(0) .. b8(0)
        local experience = pos() .. b32(0) .. b32(0) .. b8(0)
        for i, modes in ipairs({ { { 22 }, { 32 }, { 39 } }, { { 17 }, { 19 } },
            { { 23, damage }, { 24, damage }, { 25, value }, { 26, experience }, { 30 }, { 43, value } },
            { { 27, damage }, { 28, value }, { 29, experience } } }) do
            filters(false)
            options.setOption(FILTERS[i], true)
            for _, row in ipairs(modes) do
                local text = 'allowed mode ' .. row[1] .. '.'
                message(row[1], text, row[2])
                eq(where(text), SERVER_LOG, FILTERS[i] .. ', mode ' .. row[1])
            end
        end
        filters(true)
    end)
    test('party messages without a channel (Canary sends 0) and closed channels go to the Server Log', function()
        message(34, 'you left the party', b16(0)); eq(where('you left the party'), SERVER_LOG, '34 with 0')
        message(35, 'cleansed', b16(0)); eq(where('cleansed'), SERVER_LOG, '35 with 0')
        message(33, 'closed channel', b16(77)); eq(where('closed channel'), SERVER_LOG, 'channel 77')
    end)
    test('loot: Info, or always with the Loot channel open; the screen obeys Show Loot Messages', function()
        options.setOption('showInfoMessagesInConsole', false)
        message(31, 'Loot of a rat: one.'); eq(where('rat: one'), '', 'Info off, channel closed')
        local tab = console.openLootTab()
        message(31, 'Loot of a rat: two.'); eq(where('rat: two'), tr('Loot'), 'Info off, channel open')
        options.setOption('showLootMessagesOnScreen', false)
        message(31, 'Loot of a rat: three.'); eq(screen('rat: three'), 'no', 'loot hidden')
        textmessage.displayMessage(MessageModes.ValuableLoot, 'Valuable rat'); eq(screen('Valuable rat'), 'statusLabel', 'no option hides it')
        options.setOption('showLootMessagesOnScreen', true)
        console.removeTab(tab)
        textmessage.displayMessage(MessageModes.ValuableLoot, 'Valuable dog'); eq(where('Valuable dog'), SERVER_LOG, 'Info off, valuable')
        options.setOption('showInfoMessagesInConsole', true)
        message(31, 'Loot of a rat: four.'); eq(where('rat: four'), SERVER_LOG, 'Info on, channel closed')
    end)
    test('official colours', function()
        message(22, 'green look'); eq(color(last(console.serverTab)), '#00f000', 'look')
        message(18, 'red admin'); eq(color(last(console.serverTab)), '#f86060', 'admin')
        message(33, 'white guild', b16(0)); eq(color(last(console.getTab('Guild'))), '#f0f0f0', 'guild')
        message(34, 'green party', b16(1)); eq(color(last(console.getTab('Party'))), '#00f000', 'party management')
        talk(8, 'Tutor', 50, 'highlight', b16(5)); eq(color(last(console.getTab('Trade'))), '#f0b400', 'channel highlight')
        talk(7, 'Ann', 8, 'yellow', b16(5)); eq(color(last(console.getTab('Trade'))), '#f0f000', 'channel')
    end)
end)

-- the colour each part of a line is drawn with: the pairs "position, colour" of the engine are not bound to Lua, so
-- the text given to setColoredText is compared
local LOOT = 'Loot of a demon: {1|zero}, {2|grey}, {3|green}, {4|blue}, {5|purple}, {6|yellow}. (active prey bonus)'
-- the beginning of the line in the language of the client
local DEMON = trServerMessage(LOOT):match('^.-: ')
local PRICES = { 0, 999, 1000, 99999, 100000, 1000000 }
local lootValue, frames
step(function()
    frames = options.getOption('framesRarity')
    lootValue = ItemsDatabase.getLootValue
    ItemsDatabase.getLootValue = function(id) return PRICES[id] or 0 end
    test('loot: colour by value, white text; the whole line green with Colourise Loot Value at None', function()
        for _, value in ipairs({ 'frames', 'corners' }) do
            options.setOption('framesRarity', value)
            message(22, 'look before ' .. value)
            message(31, LOOT)
            local label = last(console.serverTab)
            eq(label.coloredData, DEMON .. '{zero, #f0f0f0}, {grey, #aaaaaa}, {green, #00f000}, {blue, #20a0ff}, ' ..
                '{purple, #ff68ff}, {yellow, #f0f000}. (active prey bonus)', value)
            eq(color(label), '#f0f0f0', value .. ', text')
            eq(color(textmessage.messagesPanel:recursiveGetChildById('highCenterLabel')), '#f0f0f0', 'screen after a look')
        end
        options.setOption('framesRarity', 'none')
        message(31, LOOT)
        local label = last(console.serverTab)
        eq(label:getText(), DEMON .. 'zero, grey, green, blue, purple, yellow. (active prey bonus)', 'none')
        eq(label.coloredData, nil, 'none, no parts'); eq(color(label), '#00f000', 'none, line')
        eq(color(textmessage.messagesPanel:recursiveGetChildById('highCenterLabel')), '#00f000', 'none, screen')
    end)
    test('Valuable Loot: #f0b400, white commas between coloured items, one colour with None', function()
        local tracker = modules.game_analyser.DropTrackerAnalyser or DropTrackerAnalyser
        local tracked = tracker.trackedItems
        tracker.trackedItems = {}
        for _, id in ipairs({ 3031, 3035 }) do
            tracker.trackedItems[id] = { monsterDrop = {}, recordStartTimestamp = 0, dropCount = 0, persistent = true }
        end
        local drops = { Item.create(3031, 1), Item.create(3035, 1) }
        local update = tracker.updateWindow
        tracker.updateWindow = function() end
        options.setOption('framesRarity', 'frames')
        tracker:checkMonsterKilled('Demon', { type = 35 }, drops)
        local label = last(console.serverTab)
        eq(color(label), '#f0b400', 'base'); assert(label.coloredData:find('}{, , #f0f0f0}{', 1, true), label.coloredData)
        local text = label:getText()
        options.setOption('framesRarity', 'none')
        tracker:checkMonsterKilled('Demon', { type = 35 }, drops)
        label = last(console.serverTab)
        eq(label:getText(), text, 'same words'); eq(color(label), '#f0b400', 'none, base')
        assert(not label.coloredData:find('#'), 'none, no parts'); g_logger.info('LUATEST TEXT ' .. text)
        tracker.trackedItems, tracker.updateWindow = tracked, update
    end)
    test('what the client itself writes: always in the Server Log, white, with the four filters off', function()
        filters(false)
        local function wrote(text, target)
            eq(where(text), SERVER_LOG, text); eq(color(last(console.serverTab)), '#f0f0f0', text)
            eq(screen(text), target, text .. ' on the screen')
        end
        local preset = Keybind.currentPreset
        local other = Keybind.presets[1] ~= preset and Keybind.presets[1] or Keybind.presets[2]
        eq(Keybind.selectPreset(other), true, 'preset')
        wrote(tr("Switched to hotkey preset '%s'.", other), 'statusLabel')
        Keybind.selectPreset(preset)
        local banners = modules.game_notifications.notificationsController
        local shown = options.getOption('showInfoBanner')
        options.setOption('showInfoBanner', false)
        for _, row in ipairs({ { 9, 'Attack Stopped', 'Only click once to attack your target.' },
            { 15, 'Weekly Task', 'Completed task: Any creature.' },
            { 16, 'Promotion Granted', 'You now benefit from various new bonuses.' } }) do
            banners:onClientEvent(1, row[1])
            wrote(tr(row[2]) .. '. ' .. tr(row[3]), 'no')
        end
        banners:onClientEvent(4, 20)
        wrote(tr('Level %s', 20) .. '. ' .. tr('Premium players can now receive a promotion.'), 'no')
        local count = buffer(console.serverTab):getChildCount()
        banners:onClientEvent(4, 21); eq(buffer(console.serverTab):getChildCount(), count, 'level 21 is not logged')
        options.setOption('showInfoBanner', shown)
        local vips = modules.game_viplist
        vips.onAddVip(987654, 'Vip Tester', VipState.Offline, '', 0, true, {})
        vips.onVipStateChange(987654, VipState.Online)
        wrote(tr('%s has logged in.', 'Vip Tester'), 'statusLabel')
        count = buffer(console.serverTab):getChildCount()
        vips.onVipStateChange(987654, VipState.Offline)
        eq(buffer(console.serverTab):getChildCount(), count, 'who leaves is not said')
        console.saveChannelMessages(console.getTab('Trade'), 'W', 'C', 'Wtest Trade')
        local file = 'W - C - Wtest Trade.txt'
        wrote(tr("Channel %s appended to '%s'.", 'Wtest Trade', file), 'no')
        assert(g_resources.readFileContents('/' .. file):find(tr('Channel %s saved %s', 'Wtest Trade', ''), 1, true), 'header')
        g_resources.deleteFile('/' .. file)
        filters(true)
    end)
    options.setOption('framesRarity', 'frames')
    options.setOption('showTimestampsInConsole', true)
    console.consoleTabBar:selectTab(console.serverTab)
    message(31, LOOT .. ' ' .. LOOT .. ' ' .. LOOT)
    message(22, 'You see ' .. string.rep('a long description of an item, ', 8))
    local label = last(console.serverTab)
    test('a wrapped line keeps its text (copy and save) and grows', function()
        assert(label:getHeight() > 14, 'one line: ' .. label:getWidth())
        assert(not label:getText():find('\n'), 'line break in the text')
    end)
end)
step(function() g_app.doScreenshot('wtest_server_log.png') end)
step(function()
    ItemsDatabase.getLootValue = lootValue
    options.setOption('framesRarity', frames)
    options.setOption('showTimestampsInConsole', false)
    console.consoleTabBar:selectTab(console.defaultTab)
end)

step(function()
    test('0xAA spell: yellow line in the Local Chat, even with the guild chat (id 0) open, and text on the map', function()
        texts = {}
        talk(9, 'Ann', 80, 'exura', pos())
        eq(where('exura'), LOCAL_CHAT, 'tab')
        eq(last(console.defaultTab):getText(), 'Ann [80]: exura', 'line')
        eq(color(last(console.defaultTab)), '#f0f000', 'colour')
        eq(#texts, 1, 'map')
        talk(1, 'Ann', 80, 'hello all', pos()); eq(where('hello all'), LOCAL_CHAT, 'say')
        talk(7, 'Ann', 80, 'hello guild', b16(0)); eq(where('hello guild'), 'Guild', 'guild chat')
    end)
    test('0xAA potion: only on the map', function()
        texts = {}
        talk(52, 'Ann', 80, 'Aaaah...', pos())
        eq(#texts, 1, 'map'); eq(where('Aaaah'), '', 'console')
    end)
    test('0xAA logged bark (53): on the map and in the Local Chat', function()
        texts = {}
        talk(53, 'Ferumbras', 0, 'NO ONE WILL STOP ME', pos())
        eq(#texts, 1, 'map'); eq(where('NO ONE WILL'), LOCAL_CHAT, 'console')
        eq(color(last(console.defaultTab)), '#ff6600', 'colour')
        options.setOption('displayText', false)
        talk(53, 'Ferumbras', 0, 'only in the chat', pos())
        eq(#texts, 1, 'map, Show Messages off'); eq(where('only in the chat'), LOCAL_CHAT, 'console')
        options.setOption('displayText', true)
    end)
    test('modes 53 and 54 do not lose the packets behind them', function()
        protocol:parseTestBuffer(b8(0xB4) .. b8(54) .. str('white text') .. b8(0xAA) .. b32(0) .. str('Boss') .. b16(0) ..
            b8(53) .. pos() .. str('bark in the middle') .. b8(0xB4) .. b8(18) .. str('still read'))
        eq(where('still read'), SERVER_LOG, 'next packet')
    end)
    test('private message without a tab: Local Chat, or a new tab with Open New Tabs', function()
        talk(4, 'Wtest Alpha', 20, 'psst one')
        eq(console.getTab('Wtest Alpha'), nil, 'no tab'); eq(where('psst one'), LOCAL_CHAT, 'Local Chat')
        eq(color(last(console.defaultTab)), '#60f8f8', 'colour'); eq(screen('psst one'), 'privateLabel', 'screen')
        options.setOption('openNewPrivateMessagesInNewTab', true)
        talk(4, 'Wtest Alpha', 20, 'psst two')
        local tab = console.getTab('Wtest Alpha')
        assert(tab and find(tab, 'psst two'), 'new tab'); eq(where('psst two'), '', 'not in the Local Chat')
        options.setOption('openNewPrivateMessagesInNewTab', false)
        talk(4, 'Wtest Alpha', 20, 'psst three'); assert(find(tab, 'psst three'), 'open tab keeps receiving')
        console.removeTab(tab)
    end)
    test('0xF3: who enters and leaves, in white; nothing for the other events', function()
        local tab = console.getTab('Trade')
        local function event(name, type) protocol:parseTestBuffer(b8(0xF3) .. b16(5) .. str(name) .. b8(type)) end
        event('Ann', 0)
        eq(last(tab):getText(), tr('%s has entered the channel.', 'Ann'), 'entered'); eq(color(last(tab)), '#f0f0f0', 'colour')
        event('Ann', 1); eq(last(tab):getText(), tr('%s has left the channel.', 'Ann'), 'left')
        local count = buffer(tab):getChildCount()
        event('Ann', 2); event('Ann', 3); eq(buffer(tab):getChildCount(), count, 'invited and excluded')
    end)
end)

step(function()
    test('time, seconds and level change the lines already written', function()
        talk(1, 'Ann', 80, 'old line', pos())
        local label = last(console.defaultTab)
        eq(label:getText(), 'Ann [80]: old line', 'before')
        options.setOption('showLevelsInConsole', false); eq(label:getText(), 'Ann: old line', 'no level')
        options.setOption('showTimestampsInConsole', true)
        assert(label:getText():match('^%d%d:%d%d Ann: old line$'), label:getText())
        options.setOption('showTimestampsSeconds', true)
        assert(label:getText():match('^%d%d:%d%d:%d%d Ann: old line$'), label:getText())
        label.line.time = label.line.time - 3600
        local hour = os.date('%H:%M:%S', label.line.time)
        options.setOption('showLevelsInConsole', true)
        eq(label:getText(), hour .. ' Ann [80]: old line', 'the time is when it was said')
    end)
    test('the NPC keeps its keywords and its colour when the line is rewritten', function()
        console.onTalk('Quentin', 0, MessageModes.NpcFrom, 'Hello {there}.', 0, nil)
        local tab = console.openNpcTab()
        local label = last(tab)
        assert(label:getText():match('^%d%d:%d%d:%d%d Quentin: Hello there%.$'), label:getText())
        options.setOption('showTimestampsInConsole', false)
        eq(label:getText(), 'Quentin: Hello there.', 'no time'); eq(color(label), '#60f8f8', 'colour')
        assert(label.coloredData:find('text%-event'), 'keyword')
        console.consoleTabBar:removeTab(tab)
    end)
    test('read-only panel: copied, filled and rewritten with the tab', function()
        console.activateReadOnlyMode(LOCAL_CHAT)
        local panel = console.consolePanel:getChildById('readOnlyPanel'):getChildById('panel')
        eq(panel:getChildCount(), buffer(console.defaultTab):getChildCount(), 'copied')
        talk(1, 'Ann', 80, 'in both', pos())
        eq(panel:getLastChild():getText(), 'Ann [80]: in both', 'filled')
        options.setOption('showLevelsInConsole', false); eq(panel:getLastChild():getText(), 'Ann: in both', 'rewritten')
        options.setOption('showLevelsInConsole', true)
        console.toggleReadOnlyMode()
    end)
end)

-- Game Window: option, what must disappear from the screen with it off. The console keeps receiving
local SCREEN_OPTIONS = { 'showPrivateMessagesOnScreen', 'showPotionMessagesOnScreen', 'showOwnSpellsOnScreen',
    'showOthersSpellsOnScreen', 'showHotkeyUsageOnScreen', 'showLootMessagesOnScreen', 'showBoostedCreatureOnScreen',
    'showOfflineTrainingOnScreen', 'showStoreMessagesOnScreen' }
local function screenOptions(value)
    options.setOption('displayText', value)
    for _, key in ipairs(SCREEN_OPTIONS) do options.setOption(key, value) end
end
-- sends one of each and tells what was written in the game window
local round = 0
local function shown()
    round = round + 1
    local out = {}
    local function try(name, send, map)
        local text = name .. ' round ' .. round
        texts = {}
        textmessage.clearMessages()
        send(text)
        if (map and #texts == 1) or (not map and screen(text) ~= 'no') then out[#out + 1] = name end
        return text
    end
    local me = g_game.getCharacterName()
    try('say', function(text) talk(1, 'Ann', 80, text, pos()) end, true)
    try('monster', function(text) talk(36, 'Rat', 0, text, pos()) end, true)
    try('private', function(text) talk(4, 'Ann', 80, text) end)
    try('potion', function(text) talk(52, 'Ann', 80, text, pos()) end, true)
    try('own', function(text) talk(9, me, 80, text, pos()) end, true)
    try('others', function(text) talk(9, 'Ann', 80, text, pos()) end, true)
    for _, row in ipairs({ { 'hotkey', 39 }, { 'loot', 31 }, { 'boosted', 49 }, { 'training', 50 }, { 'store', 51 },
        { 'look', 22 }, { 'game', 19 }, { 'status', 30 }, { 'admin', 18 } }) do
        local text = try(row[1], function(text) message(row[2], text) end)
        eq(where(text), SERVER_LOG, 'console, ' .. row[1])
    end
    return table.concat(out, ' ')
end

local ALL = 'say monster private potion own others hotkey loot boosted training store look game status admin'
step(function()
    assert(g_game.getCharacterName() ~= 'Ann' and g_game.getCharacterName() ~= '', 'character name')
    test('Game Window: each option hides only its messages, and the console keeps them', function()
        filters(true)
        screenOptions(true); eq(shown(), ALL, 'all on')
        for i, name in ipairs({ 'private', 'potion', 'own', 'others', 'hotkey', 'loot', 'boosted', 'training', 'store' }) do
            options.setOption(SCREEN_OPTIONS[i], false)
            eq(shown(), (ALL:gsub(' ' .. name .. ' ', ' ')), SCREEN_OPTIONS[i])
            options.setOption(SCREEN_OPTIONS[i], true)
        end
    end)
    test('Show Messages off: nothing on the screen, rows disabled with the marks kept, damage numbers still on', function()
        options.setOption('displayText', false)
        eq(shown(), '', 'all off')
        eq(g_app.isDrawingTexts(), true, 'damage numbers')
        for _, key in ipairs(SCREEN_OPTIONS) do
            local row = options.panels.gameWindow:recursiveGetChildById(key)
            eq(row:isEnabled(), false, key .. ' enabled'); eq(row:isChecked(), true, key .. ' mark')
        end
        eq(options.panels.gameWindow:recursiveGetChildById('showPvpFrames'):isEnabled(), true, 'PvP frames')
        options.setOption('displayText', true)
        eq(options.panels.gameWindow:recursiveGetChildById('showPotionMessagesOnScreen'):isEnabled(), true, 'back')
        eq(shown(), ALL, 'back on')
    end)
    test('Game Window page: official order, Reset, scales in the Interface page', function()
        local page, rows, reset = options.panels.gameWindow, {}, nil
        for _, row in ipairs(page:recursiveGetChildById('column'):getChildren()) do
            rows[#rows + 1] = row:getId() ~= 'targetRow' and row:getText() or row:getId()
        end
        local official = { 'Show Textual Effects', 'Show Messages', 'Show Private Messages', 'Show Potion Sound Effects',
            'Show Spells', 'Show Spells of Others', 'Show Hotkey Usage Notifications', 'Show Loot Messages',
            'Show Loot Highlighting', 'Show Boosted Creature', 'Show Offline Training Progress',
            'Show Store Notifications in Combat', 'Show Combat Frames', 'Show PvP Frames', 'Show Melee Attack Animation',
            'Show Info Banner' }
        for i, text in ipairs(official) do eq(rows[i], tr(text), 'row ' .. i) end
        eq(rows[17], 'targetRow', 'row 17'); eq(#rows, 17, 'count')
        screenOptions(false)
        local combo = page:recursiveGetChildById('markTarget')
        eq(combo:isEnabled(), true, 'markTarget'); eq(#combo.options, 4, 'markTarget options')
        for value, row in ipairs({ { 'Frame & Highlight', true, true }, { 'Frame Only', true, false },
            { 'Highlight Only', false, true }, { 'None', false, false } }) do
            options.setOption('markTarget', value)
            eq(combo:getText(), tr(row[1]), 'markTarget ' .. value)
            eq(g_game.isShowTargetFrame(), row[2], row[1] .. ', frame'); eq(g_game.isShowTargetHighlight(), row[3], row[1] .. ', highlight')
        end
        for key, read in pairs({ showTextualEffects = function() return g_app.isDrawingTexts() end,
            showCombatFrames = g_game.isShowCombatFrames, showLootHighlighting = g_game.isShowLootHighlight }) do
            eq(read(), true, key .. ' at start'); options.setOption(key, false); eq(read(), false, key .. ' off')
            eq(page:recursiveGetChildById(key):isChecked(), false, key .. ' mark')
        end
        for _, child in ipairs(page:recursiveGetChildren()) do
            if child:getStyleName() == 'OptionResetButton' then reset = child end
        end
        reset:onClick(); acceptReset()
        eq(g_app.isDrawingTexts() and g_game.isShowCombatFrames() and g_game.isShowLootHighlight() and
            g_game.isShowTargetFrame() and g_game.isShowTargetHighlight(), true, 'Reset, engine')
        eq(options.getOption('markTarget'), 1, 'Reset, markTarget')
        eq(options.getOption('displayText'), true, 'displayText')
        for _, key in ipairs(SCREEN_OPTIONS) do eq(options.getOption(key), true, key) end
        eq(page:recursiveGetChildById('hudScale'), nil, 'scale here')
        for _, key in ipairs({ 'hudScale', 'creatureInformationScale', 'staticTextScale', 'animatedTextScale' }) do
            assert(options.panels.interface:recursiveGetChildById(key):getText() ~= '', key)
        end
    end)
end)

local banners = modules.game_notifications.notificationsController
step(function()
    options.setOption('showInfoBanner', true)
    banners:onClientEvent(4, 50); banners:onClientEvent(4, 51)
    eq(banners.state, 'opening', 'state'); eq(#banners.queue, 1, 'queue')
end)
step(function() end)
step(function()
    test('Show Info Banner off: the open banner closes, the queue is dropped, no new one', function()
        eq(banners.state, 'holding', 'open')
        options.setOption('showInfoBanner', false)
        eq(banners.state, 'closing', 'closing'); eq(#banners.queue, 0, 'queue')
        banners:onClientEvent(4, 52); eq(#banners.queue, 0, 'new one')
    end)
end)
step(function() end)
step(function()
    test('the banner is gone, and comes back with the option', function()
        eq(banners.state, 'idle', 'state')
        options.setOption('showInfoBanner', true)
        banners:onClientEvent(4, 53); eq(banners.state, 'opening', 'new one')
        options.setOption('showInfoBanner', false); eq(banners.state, 'idle', 'turned off before it unrolls')
        options.setOption('showInfoBanner', true)
    end)
end)

local button
step(function()
    button = console.consolePanel:getChildById('serverMessagesButton')
    test('Show server messages in this channel: button, Ctrl+M and mirror', function()
        console.consoleTabBar:selectTab(console.serverTab); eq(button:isVisible(), false, 'Server Log')
        console.consoleTabBar:selectTab(console.defaultTab); eq(button:isVisible(), false, 'Local Chat')
        local tab = console.getTab('Trade')
        console.consoleTabBar:selectTab(tab)
        eq(button:isVisible(), true, 'channel'); eq(button:isChecked(), false, 'up')
        eq(button:getTooltip(), tr('Show server messages in this channel (Ctrl+M)'), 'tooltip')
        message(18, 'not mirrored'); eq(where('not mirrored'), SERVER_LOG, 'off')
        button:onClick()
        eq(button:isChecked(), true, 'down')
        eq(button:getTooltip(), tr('Hide server messages in this channel (Ctrl+M)'), 'tooltip, down')
        message(18, 'mirrored'); eq(where('mirrored'):find('Trade') ~= nil, true, 'on')
        local action = Keybind.getAction('Chat', 'Show/hide Show Server messages in current channel')
        eq(Keybind.getKeybindKeys('Chat', 'Show/hide Show Server messages in current channel', CHAT_MODE.ON, nil, true).primary,
            'Ctrl+M', 'key')
        action.callbacks[1].callback(); eq(button:isChecked(), false, 'Ctrl+M')
        action.callbacks[1].callback(); eq(button:isChecked(), true, 'Ctrl+M again')
    end)
end)
step(function() g_app.doScreenshot('wtest_console_chat.png') end)

step(function()
    test('Console page: official rows, Seconds follows Timestamps, Reset restores everything', function()
        local page = options.panels.interfaceConsole
        eq(page:recursiveGetChildById('showPrivateMessagesInConsole'), nil, 'Show Private Messages removed')
        local rows = {}
        for _, row in ipairs(page:recursiveGetChildById('column'):getChildren()) do rows[#rows + 1] = row:getId() end
        eq(table.concat(rows, ' '), 'showInfoMessagesInConsole showEventMessagesInConsole showStatusMessagesInConsole ' ..
            'showOthersStatusMessagesInConsole openNewPrivateMessagesInNewTab showTimestampsInConsole ' ..
            'showTimestampsSeconds showLevelsInConsole lineGroup', 'rows')
        local seconds = page:recursiveGetChildById('showTimestampsSeconds')
        options.setOption('showTimestampsSeconds', true)
        options.setOption('showTimestampsInConsole', true); eq(seconds:isEnabled(), true, 'enabled')
        options.setOption('showTimestampsInConsole', false)
        eq(seconds:isEnabled(), false, 'disabled'); eq(seconds:isChecked(), true, 'mark kept')
        options.setOption('openNewPrivateMessagesInNewTab', true)
        filters(false)
        local reset
        for _, child in ipairs(page:recursiveGetChildren()) do
            if child:getStyleName() == 'OptionResetButton' then reset = child end
        end
        reset:onClick(); acceptReset()
        eq(options.getOption('openNewPrivateMessagesInNewTab'), false, 'new tabs')
        eq(options.getOption('showTimestampsSeconds'), false, 'seconds')
        eq(options.getOption('showTimestampsInConsole'), true, 'time')
        eq(options.getOption('showOthersStatusMessagesInConsole'), true, 'others')
        options.setOption('showTimestampsInConsole', false)
    end)
    options.show()
    for _, tab in ipairs(options.controller.ui.optionsTabBar:getChildren()) do
        for _, child in ipairs(tab:recursiveGetChildren()) do
            if child.open == 'interfaceConsole' then child.Button:onClick() end
        end
    end
end)
step(function()
    local page = options.panels.interfaceConsole
    for name, panel in pairs(options.panels) do panel:setVisible(name == 'interfaceConsole') end
    page:setVisible(true)
end)
step(function() g_app.doScreenshot('wtest_console_page.png') end)

-- ---------------------------------------------------------------- the chat itself (client.exe 15.40)
local panel, bar, sent
local function keyOf(category, action, mode)
    return Keybind.getKeybindKeys(category, action, mode or CHAT_MODE.ON, nil, true).primary
end
local function visibleLabels()
    local out = {}
    for _, id in ipairs({ 'highCenterLabel', 'middleCenterLabel', 'lowCenterLabel', 'privateLabel', 'broadcastLabel', 'statusLabel' }) do
        local label = textmessage.messagesPanel:recursiveGetChildById(id)
        if label:isVisible() then out[#out + 1] = id .. '=' .. label:getText() end
    end
    return table.concat(out, ' ')
end
local function openChannel(id, name, joined)
    local names = ''
    for _, who in ipairs(joined or {}) do names = names .. str(who) end
    protocol:parseTestBuffer(b8(0xAC) .. b16(id) .. str(name) .. b16(#(joined or {})) .. names .. b16(0))
end
local function menuTexts()
    local out = {}
    for _, child in ipairs(rootWidget:getChildren()) do
        if child:getStyleName() == 'StatusBarMenu' then
            for _, option in ipairs(child:recursiveGetChildren()) do
                local text = option:getText()
                if text and #text > 0 then out[#out + 1] = text end
            end
            child:destroy()
        end
    end
    return table.concat(out, '|')
end

step(function() modules.game_viplist.onAddVip(990001, 'Zz Trainer', VipState.Training, '', 0, false, {}) end)
step(function()
    test('VIP list: status of who trains on a dummy', function()
        local label = modules.game_viplist.vipWindow:recursiveGetChildById('vip990001')
        assert(label, 'row')
        assert(label:getTooltip():find(tr('Exercise Dummy Training'), 1, true), label:getTooltip())
        modules.game_viplist.onVipStateChange(990001, VipState.Online)
    end)
end)
step(function()
    test('VIP list: the status goes back to Online', function()
        local text = modules.game_viplist.vipWindow:recursiveGetChildById('vip990001'):getTooltip()
        assert(text:find(tr('Status: %s', tr('Online')), 1, true), text)
    end)
end)
step(function()
    options.hide()
    panel, bar = console.consolePanel, console.consoleTabBar
    test('0xB3: the Team Finder channels (20000 to 29999) have their own closing notice', function()
        local rejoin = tr('The channel has been closed. You need to re-join the channel if you get invited.')
        local team = tr('The channel has been closed. Either the corresponding team has been unlisted or you have been rejected by the team leader.')
        for id, text in pairs({ [19999] = rejoin, [20000] = team, [29999] = team, [30000] = rejoin }) do
            local name = 'Zz Closed ' .. id
            openChannel(id, name)
            local tab = console.getTab(name)
            protocol:parseTestBuffer(b8(0xB3) .. b16(id))
            assert(find(tab, text), 'notice of ' .. id .. ': ' .. last(tab):getText())
            console.removeTab(tab)
        end
    end)
    test('official keys of the chat and of the game window', function()
        for _, row in ipairs({ { 'Misc.', 'Clear oldest message from Game Window', 'Alt+W' },
            { 'Chat Channel', 'Open Help Channel', 'Ctrl+T' }, { 'Chat Channel', 'Show Default Channel', 'Alt+D' },
            { 'Dialogs', 'Open Ignore List', 'Ctrl+I' }, { 'Chat Channel', 'Open Channel List', 'Ctrl+O' },
            { 'Chat Channel', 'Close Current Channel', 'Ctrl+E' } }) do
            eq(keyOf(row[1], row[2]), row[3], row[2]); eq(keyOf(row[1], row[2], CHAT_MODE.OFF), row[3], row[2] .. ', off')
        end
        for _, action in ipairs({ 'Set to Chat Off', 'Set to Chat On', 'Set to Chat On*' }) do
            assert(Keybind.getAction('Chat Mode', action), action)
        end
    end)
    test('centre of the window: one text at a time; the status line is apart and lasts 5 s', function()
        textmessage.clearMessages()
        message(30, 'status'); message(19, 'white'); message(22, 'green')
        eq(visibleLabels(), 'highCenterLabel=green statusLabel=status', 'green over white')
        message(18, 'red')
        eq(visibleLabels(), 'lowCenterLabel=red statusLabel=status', 'red over green')
        eq(textmessage.calculateVisibleTime(('x'):rep(40)), 5000, '(40 + 60) * 50')
    end)
    test('private messages on the screen wait for their turn, nine at most', function()
        textmessage.clearMessages()
        for i = 1, 12 do textmessage.displayPrivateMessage('Ann', 'm' .. i) end
        eq(visibleLabels(), 'privateLabel=Ann:\nm1', 'first')
        textmessage.clearMessages()
        textmessage.displayPrivateMessage('Ann', 'one'); textmessage.displayPrivateMessage('Bob', 'two')
    end)
end)
-- the texts of the map are only handled with a game on the screen, or with the window minimized: the runner does it
step(function() g_logger.warning('LUATEST WINDOW minimize') end)
local waited = 0
step(function()
    waited = waited + 1
    if g_window.isVisible() and waited < 20 then return 'again' end
    textmessage.clearMessages()
    textmessage.displayPrivateMessage('Ann', 'one'); textmessage.displayPrivateMessage('Bob', 'two')
end)
step(function()
    message(19, 'centre')
    textmessage.clearOldestMessage()
end)
step(function()
    test('Alt+W: the oldest goes, one for each press, and the next private message takes its place', function()
        eq(visibleLabels(), 'middleCenterLabel=centre privateLabel=Bob:\ntwo', 'first press')
    end)
    textmessage.clearOldestMessage()
end)
step(function()
    test('Alt+W, second press', function() eq(visibleLabels(), 'privateLabel=Bob:\ntwo', 'the centre was older') end)
    textmessage.clearMessages()
    message(30, 'status')
    textmessage.clearOldestMessage()
end)
local bubble
step(function()
    test('Alt+W never removes the status line', function() eq(visibleLabels(), 'statusLabel=status', 'status') end)
    textmessage.clearMessages()
    bubble = StaticText.create()
    bubble:addMessage('Ann', MessageModes.Say, 'said first'); bubble:addMessage('Ann', MessageModes.Say, 'said second')
    addStaticText(bubble, { x = 100, y = 100, z = 7 })
end)
step(function()
    message(19, 'after the speech')
    textmessage.clearOldestMessage()
end)
step(function()
    test('Alt+W: what was said on the map goes before a newer text of the centre', function()
        eq(bubble:getText():find('said first') ~= nil, false, 'first line gone: ' .. bubble:getText())
        assert(bubble:getText():find('said second'), 'second line stays: ' .. bubble:getText())
        eq(visibleLabels(), 'middleCenterLabel=after the speech', 'centre stays')
    end)
    g_logger.warning('LUATEST WINDOW restore')
end)

step(function()
    sent = {}
    g_game.talkChannel = function(mode, id, text) sent[#sent + 1] = table.concat({ 'channel', mode, id or 'nil', text }, ' ') end
    g_game.talkPrivate = function(mode, name, text) sent[#sent + 1] = 'private ' .. name .. ' ' .. text end
    g_game.inviteToOwnChannel = function(name) sent[#sent + 1] = 'invite ' .. name end
    g_game.excludeFromOwnChannel = function(name) sent[#sent + 1] = 'exclude ' .. name end
    local modes = console.SpeakTypesSettings
    local function says(text, tab)
        sent = {}
        console.sendMessage(text, tab)
        return table.concat(sent, ',')
    end
    test('commands: #s #w #y #b #c #i #x, *Name* and the closed ones', function()
        local trade = console.getTab('Trade')
        eq(says('#y hello', trade), 'channel ' .. modes.yell.speakType .. ' 0 hello', '#y')
        eq(says('#W hello', trade), 'channel ' .. modes.whisper.speakType .. ' 0 hello', '#W')
        eq(says('#s hello', trade), 'channel ' .. modes.say.speakType .. ' 0 hello', '#s')
        eq(says('#b hello', trade), 'channel ' .. modes.broadcast.speakType .. ' 0 hello', '#b')
        eq(says('#c hello', trade), 'channel ' .. modes.channelRed.speakType .. ' 5 hello', '#c')
        eq(says('#c hello', console.defaultTab), '', '#c in the Local Chat'); eq(screen(tr('This is not a chat channel.')), 'statusLabel', 'notice')
        eq(says('hello', trade), 'channel ' .. modes.channelYellow.speakType .. ' 5 hello', 'plain')
        eq(says('*Ann* hi', trade), 'private Ann hi', 'private'); eq(console.consoleTextEdit:getText(), '*Ann* ', 'kept to go on')
        console.consoleTextEdit:clearText()
        eq(says('#i Ann', trade), '', '#i without a channel of my own')
        protocol:parseTestBuffer(b8(0xB2) .. b16(0xFFFF) .. str('My Channel') .. b16(1) .. str('Ann') .. b16(0))
        assert(find(console.getTab('My Channel'), tr('Channel participants: %s.', 'Ann')), 'participants of my channel')
        eq(says('#i Bob', trade), 'invite Bob', '#i'); eq(says('#x Bob', trade), 'exclude Bob', '#x')
    end)
    test('a message with the e-mail of the account is not sent', function()
        local account = G.account
        G.account = 'Someone@Example.com'
        eq(says('write to someone@example.com', console.defaultTab), '', 'held')
        local box
        for _, child in ipairs(rootWidget:getChildren()) do
            if child.title and child.title:getText() == tr('Account Data Warning') then box = child end
        end
        assert(box, 'warning'); box:destroy()
        G.account = account
    end)
    test('volume button: only where the text goes to the Local Chat; back to normal elsewhere', function()
        local volume = panel:getChildById('sayModeButton')
        bar:selectTab(console.defaultTab); eq(volume:isVisible(), true, 'Local Chat')
        eq(volume:getTooltip(), tr('Adjust chat distance'), 'tooltip')
        local normal = color(console.consoleTextEdit)
        console.sayModeChange(3)
        bar:selectTab(console.getTab('Trade'))
        eq(volume:isVisible(), false, 'channel'); eq(volume.sayMode, 2, 'normal')
        eq(color(console.consoleTextEdit), '#a0a0ff', 'colour of the line')
        bar:selectTab(console.openLootTab() or console.getTab(tr('Loot'))); eq(volume:isVisible(), true, 'Loot')
        bar:selectTab(console.serverTab); eq(volume:isVisible(), true, 'Server Log')
        eq(color(console.consoleTextEdit), normal, 'colour back')
    end)
    test('channel opened and closed by the server: participants, introduction, notice', function()
        openChannel(7, 'Help', { 'Ann', 'Bob' })
        local tab = console.getTab('Help')
        eq(last(tab):getText(), tr('Channel participants: %s.', 'Ann, Bob'), 'participants')
        eq(color(last(tab)), '#f0f0f0', 'white')
        eq(buffer(tab):getChildCount(), 2, 'two lines'); assert(buffer(tab):getFirstChild():getText():find('Help', 1, true) or
            buffer(tab):getFirstChild():getText():find('help channel', 1, true), 'introduction')
        protocol:parseTestBuffer(b8(0xB3) .. b16(7))
        tab = console.getTab('Help')
        assert(tab, 'the tab stays'); eq(color(last(tab)), '#f86060', 'red')
        eq(says('anyone?', tab), '', 'nothing is sent'); eq(screen(tr('This is not a chat channel.')), 'statusLabel', 'notice')
        openChannel(7, 'Help'); eq(says('anyone?', console.getTab('Help')):find('7 anyone') ~= nil, true, 'joined again')
        console.removeTab('Help')
    end)
    test('enter and leave messages can be hidden; the menu offers it in the guild chat', function()
        local guild = console.getTab('Guild')
        local function enter(name) protocol:parseTestBuffer(b8(0xF3) .. b16(0) .. str(name) .. b8(0)) end
        g_settings.set('console_show_join_leave', true)
        console.processChannelTabMenu(guild, { x = 100, y = 100 }, MouseRightButton)
        assert(menuTexts():find(tr('Hide enter and leave messages'), 1, true), 'Hide')
        enter('Seen'); assert(find(guild, 'Seen'), 'shown')
        g_settings.set('console_show_join_leave', false)
        enter('Unseen'); eq(find(guild, 'Unseen'), nil, 'hidden')
        console.processChannelTabMenu(guild, { x = 100, y = 100 }, MouseRightButton)
        assert(menuTexts():find(tr('Show enter and leave messages'), 1, true), 'Show')
        g_settings.set('console_show_join_leave', true)
        console.processChannelTabMenu(console.getTab('Trade'), { x = 100, y = 100 }, MouseRightButton)
        eq(menuTexts():find(tr('Hide enter and leave messages'), 1, true), nil, 'not in a public channel')
    end)
    test('ignore list: whitelist and VIPs only spare; off, nobody is ignored; the button blinks', function()
        local settings = { console.isUsingIgnoreList, console.isUsingWhiteList, console.isIgnored, console.isWhitelisted,
            console.isIgnoringYelling, console.isIgnoringPrivate, console.isAllowingVIPs }
        local on = {}
        console.isUsingIgnoreList = function() return on.list end
        console.isUsingWhiteList = function() return on.white end
        console.isIgnored = function(name) return name == 'Bad' end
        console.isWhitelisted = function(name) return name == 'Friend' end
        console.isIgnoringYelling = function() return on.yell end
        console.isIgnoringPrivate = function() return on.private end
        console.isAllowingVIPs = function() return false end
        on = { white = true, yell = true, private = true }
        eq(console.shouldIgnore('Bad', true, true), false, 'list off')
        on = { list = true, white = true }
        eq(console.shouldIgnore('Bad'), true, 'ignored'); eq(console.shouldIgnore('Ann'), false, 'stranger')
        on = { list = true, white = true, yell = true, private = true }
        eq(console.shouldIgnore('Ann', true), true, 'yell'); eq(console.shouldIgnore('Ann', false, true), true, 'private')
        eq(console.shouldIgnore('Ann'), false, 'plain'); eq(console.shouldIgnore('Friend', true, true), false, 'whitelisted')
        on = { list = true }
        talk(1, 'Bad', 8, 'dropped line', pos()); eq(where('dropped line'), '', 'not written')
        eq(panel:getChildById('ignoreButton'):getImageSource():find('ignore%-up%-flash') ~= nil, true, 'blink')
        console.isUsingIgnoreList, console.isUsingWhiteList, console.isIgnored, console.isWhitelisted,
            console.isIgnoringYelling, console.isIgnoringPrivate, console.isAllowingVIPs = unpack(settings)
    end)
    test('a gamemaster: red, in the Server Log and from the middle of the window down, one at a time', function()
        textmessage.clearMessages()
        talk(13, 'GM Ann', 2, 'server save soon', '')
        local line = find(console.getTab(SERVER_LOG), 'server save soon')
        assert(line, 'Server Log'); eq(color(line), '#f86060', 'colour')
        assert(line:getText():find('GM Ann'), 'name')
        talk(13, 'GM Ann', 2, 'second one', '')
        eq(visibleLabels(), 'broadcastLabel=GM Ann:\nserver save soon', 'the first one')
        message(22, 'You see a wall.'); textmessage.displayPrivateMessage('Bob', 'hi')
    end)
    test('0xC9: the button of the Exiva Options blinks', function()
        protocol:parseTestBuffer(b8(0xC9))
        assert(panel:getChildById('exivaOption').flashEvent, 'blinking')
    end)
    test('a yell is written in capitals', function()
        talk(3, 'Ann', 80, 'look out', pos()); assert(find(console.defaultTab, 'LOOK OUT'), 'capitals')
    end)
    test('double click: the word under the mouse', function()
        local function word(text, at)
            local first, final = console.findWord(text, at)
            return first and text:sub(first + 1, final)
        end
        eq(word('Ann [80]: look out', 12), 'look', 'middle'); eq(word('Ann [80]: look out', 0), 'Ann', 'start')
        eq(word('Ann [80]: look out', 17), 'out', 'end'); eq(word('Ann [80]: look out', 3), nil, 'space')
        eq(word('Ann', 3), nil, 'past the end'); eq(word('Ann', -1), nil, 'out of the line')
        bar:selectTab(console.defaultTab)
    end)
end)
step(function()
    test('double click on a line selects and can be copied', function()
        local label = last(console.defaultTab)
        local at = label:getPosition()
        assert(label.onDoubleClick(label, { x = at.x + 8, y = at.y + 6 }), 'word')
        eq(buffer(console.defaultTab).selectionText, 'Ann', 'selected')
    end)
    test('the chat in two: equal halves, a line to drag, at least 100 px each', function()
        console.activateReadOnlyMode('Trade')
    end)
end)
step(function()
    local left, right = panel:getChildById('consoleContentPanel'), panel:getChildById('readOnlyPanel')
    local splitter = panel:getChildById('readOnlySplitter')
    test('the two halves', function()
        eq(splitter:isVisible(), true, 'line'); eq(right:isVisible(), true, 'right')
        assert(math.abs(left:getWidth() - right:getWidth()) <= 8, left:getWidth() .. ' x ' .. right:getWidth())
        assert(left:getX() + left:getWidth() <= splitter:getX() + 1, 'left ends at the line')
        assert(right:getX() >= splitter:getX() + splitter:getWidth() - 1, 'right begins after it')
        eq(splitter:canUpdateMargin(0), 106, 'right side, 100 px')
        eq(splitter:canUpdateMargin(99999), panel:getWidth() - 104, 'left side, 100 px')
        talk(7, 'Bob', 80, 'in the read-only tab', b16(5))
        local line = right:getChildById('panel'):getLastChild()
        eq(line:getText(), 'Bob [80]: in the read-only tab', 'line'); assert(line.onMouseRelease and line.onDragMove, 'menu and selection')
    end)
    test('read-only tab: the menu of its channel; without a channel, all of them', function()
        local button = panel:getChildById('readOnlyButton')
        eq(button:getTooltip(), tr('Drop a channel tab here to open the read-only channel tab.'), 'tooltip')
        button.onMousePress(button, { x = 100, y = 100 }, MouseLeftButton)
        local texts = menuTexts()
        assert(texts:find(tr('Close Read-Only Tab'), 1, true), texts); assert(texts:find(tr('Save Window'), 1, true), texts)
    end)
end)
step(function()
    test('where each text of the game window is', function()
        textmessage.clearMessages()
        talk(13, 'GM Ann', 2, 'server save soon', ''); message(22, 'You see a wall.'); textmessage.displayPrivateMessage('Bob', 'hi')
    end)
    protocol:parseTestBuffer(b8(0xC9))
end)
step(function()
    test('private ends at a quarter, the centre at the middle, the gamemaster begins there', function()
        local window = textmessage.messagesPanel
        local function edge(id, side) local r = window:recursiveGetChildById(id):getRect(); return (side == 'top' and r.y or r.y + r.height) - window:getY() end
        local height = window:getHeight()
        assert(math.abs(edge('privateLabel') - height / 4) <= 3, 'private ' .. edge('privateLabel') .. ' of ' .. height)
        assert(math.abs(edge('highCenterLabel') - height / 2) <= 4, 'centre ' .. edge('highCenterLabel') .. ' of ' .. height)
        assert(math.abs(edge('broadcastLabel', 'top') - height / 2) <= 3, 'gamemaster ' .. edge('broadcastLabel', 'top') .. ' of ' .. height)
    end)
end)
step(function() g_app.doScreenshot('wtest_console_split.png') end)
step(function()
    test('closing the channel closes its read-only tab', function()
        console.removeTab('Trade')
        eq(panel:getChildById('readOnlyPanel'):isVisible(), false, 'closed')
        eq(panel:getChildById('readOnlySplitter'):isVisible(), false, 'line')
        local button = panel:getChildById('readOnlyButton')
        button.onMousePress(button, { x = 100, y = 100 }, MouseRightButton)
        local texts = menuTexts()
        assert(texts:find(tr('Show %s', LOCAL_CHAT), 1, true) and texts:find(tr('Show %s', SERVER_LOG), 1, true), texts)
        bar:selectTab(console.defaultTab)
        for i = 1, 20 do console.addChannel('Room ' .. i, 100 + i) end
        bar:selectTab(console.defaultTab)
    end)
end)
step(function()
    local before, after = panel:getChildById('prevChannelButton'), panel:getChildById('nextChannelButton')
    test('arrows: only with tabs out of sight, they scroll without choosing, and tell of new messages', function()
        eq(before:isVisible(), false, 'nothing to the left'); eq(after:isVisible(), true, 'more to the right')
        eq(bar:getTabs()[#bar:getTabs()]:getText(), 'Room 20', 'order kept')
        after:onClick()
        eq(before:isVisible(), true, 'scrolled'); eq(bar:getCurrentTab(), console.defaultTab, 'same channel')
        before:onClick(); eq(before:isVisible(), false, 'back')
        talk(7, 'Bob', 80, 'far away', b16(120))
        assert(after:getImageSource():find('right%-flash%-up'), after:getImageSource())
    end)
end)
step(function()
    test('0xC9: one second later the button is back to normal', function()
        local button = panel:getChildById('exivaOption')
        eq(button.flashEvent, nil, 'blinking'); eq(button:getIconClip().width, 12, 'icon')
    end)
end)
step(function()
    test('first login: Help, World Chat, English Chat and Loot; not again later', function()
        local join, exiva, offered = g_game.joinChannel, g_game.canExivaOptions, g_settings.getNode('helpChannelOffered')
        local joined = {}
        g_game.joinChannel = function(id) joined[#joined + 1] = id end
        g_game.canExivaOptions = function() return false end
        local saved = g_settings.getNode('lastChannelsOpen')
        g_settings.setNode('lastChannelsOpen', { nobody = { Help = 7 } })
        g_settings.setNode('helpChannelOffered', { nobody = true })
        local ok, err = pcall(function()
            console.consoleController:__onGameStart()
            local first = table.concat(joined, ',')
            joined = {}
            console.consoleController:__onGameStart()
            eq(table.concat(joined, ','), '', 'second login')
            eq(first, '7,3,4', 'first login')
            assert(console.getChannelTab(console.LOOT_CHANNEL_ID or 0) or console.getTab(tr('Loot')), 'loot')
            eq(panel:getChildById('exivaOption'):isEnabled(), false, 'exiva button outside Optional PvP')
        end)
        g_game.joinChannel, g_game.canExivaOptions = join, exiva
        g_settings.setNode('helpChannelOffered', offered or {})
        g_settings.setNode('lastChannelsOpen', saved or {})
        if not ok then error(err, 0) end
    end)
end)
step(function() g_app.doScreenshot('wtest_console_tabs.png') end)
step(function() end)
step(function()
    local after = panel:getChildById('nextChannelButton')
    test('arrows: red after the flash, normal once read', function()
        assert(after:getImageSource():find('right%-update%-up'), after:getImageSource())
        bar:selectTab(console.getTab('Room 20'))
        eq(bar:getCurrentTab():isVisible(), true, 'chosen tab in sight')
        eq(after:isVisible(), false, 'last one'); assert(panel:getChildById('prevChannelButton'):isVisible(), 'left')
        bar:selectNextTab(); eq(bar:getCurrentTab(), bar:getTabs()[1], 'Tab goes round to the first')
        eq(bar:getCurrentTab():isVisible(), true, 'and shows it')
        for i = 1, 20 do console.removeTab('Room ' .. i) end
        eq(after:isVisible(), false, 'all in sight again')
    end)
end)

step(function()
    -- the entries are cp1252: accented letters are one byte (\ddd)
    local locales = modules.client_locales
    local before = locales.getCurrentLocale().name
    local function check(text, expected) eq(trServerMessage(text), expected, text) end
    test('server messages in Portuguese: names, numbers, times and several sentences', function()
        locales.setLocale('pt')
        check('A dragon loses 120 hitpoints due to your attack.', 'Dragon perde 120 de vida com o seu ataque.')
        check('A dragon loses 1 hitpoint due to your critical attack. (Onslaught)',
            'Dragon perde 1 de vida com o seu ataque cr\237tico. (Onslaught)')
        check('You lose 35 hitpoints due to an attack by a cave rat.', 'Voc\234 perde 35 de vida com um ataque de cave rat.')
        check('You lose 35 hitpoints due to your own critical attack.', 'Voc\234 perde 35 de vida com o seu pr\243prio ataque.')
        check('You heal Bob the Knight for 90 hitpoints.', 'Voc\234 cura 90 de vida de Bob the Knight.')
        check('You gained 1500 experience points. (Hazard)', 'Voc\234 ganhou 1500 de experi\234ncia. (Hazard)')
        check('You advanced to sword fighting level 91.', 'Voc\234 avan\231ou para o n\237vel 91 de Combate com Espada.')
        check('You must wait 2 hours, 5 minutes and 1 second before using bestiary betterment again.',
            'Voc\234 precisa esperar 2 horas, 5 minutos e 1 segundo para usar bestiary betterment de novo.')
        check('Loot of a dragon: {3031|94 gold coins}, {3583|a dragon ham}.',
            'Loot de dragon: {3031|94 gold coins}, {3583|a dragon ham}.')
        check('Loot of a rat: nothing', 'Loot de rat: nada')
        check('Ana has invited you to her party (Share range: 80-180).',
            'Ana convidou voc\234 para a party (faixa de n\237veis: 80-180).')
        check('Paid 1,200 gold from bank account. Your account balance is now 5,300 gold.',
            'Voc\234 pagou 1,200 de gold da conta do banco. O seu saldo agora \233 5,300.')
    end)
    test('server messages in Portuguese: the Look', function()
        check('You see a sword (Atk:14, Def:12 +1).\nIt weighs 35.00 oz.', 'Voc\234 v\234: sword (Atk:14, Def:12 +1).\nPesa 35.00 oz.')
        check('You see Ana (Level 80). She is an elder druid. She is Member of the Red Rose, which has 3 members, 1 of them online.',
            'Voc\234 v\234: Ana (n\237vel 80). Ela \233 elder druid. Ela \233 Member da Red Rose, que tem 3 membro(s), 1 online.')
        check('You see yourself. You are a knight.', 'Voc\234 v\234 a si mesmo. Voc\234 \233 knight.')
        check('You see a sign.\nYou read: Welcome to Thais.', 'Voc\234 v\234: sign.\nVoc\234 l\234: Welcome to Thais.')
    end)
    test('server messages in Portuguese: the boxes of the login, with lines left empty', function()
        check('Your account has been banned until 24 Dec 2026 by Ana.\n\nReason specified:\nbad name',
            'A sua conta foi banida at\233 24 Dec 2026 por Ana.\n\nMotivo informado:\nbad name')
        check('You may only login with 1 character\nof your account at the same time.',
            'Voc\234 s\243 pode entrar com 1 personagem(ns)\nda sua conta ao mesmo tempo.')
    end)
    test('server messages: a text without a translation stays, also outside the Look', function()
        for _, text in ipairs({ 'You are not on the list of the king.', 'You have found the door. It is closed, for now.',
            '100% {odd} %s text', 'He is Bob.', 'line one\n\nline three' }) do check(text, text) end
        eq(trServerMessage(''), '', 'empty'); eq(trServerMessage(nil), nil, 'nil')
        locales.setLocale('en'); check('You are exhausted.', 'You are exhausted.')
    end)
    test('server messages: the screen shows the translation, the listeners get the text of the server', function()
        locales.setLocale('pt'); filters(true)
        local raw
        local function listen(_, text) raw = text end
        registerMessageMode(MessageModes.Failure, listen)
        message(21, 'You are exhausted.')
        unregisterMessageMode(MessageModes.Failure, listen)
        eq(raw, 'You are exhausted.', 'listener')
        eq(screen('Voc\234 est\225 exausto.'), 'statusLabel', 'screen')
        message(22, 'You see a dead rat.')
        eq(screen('Voc\234 v\234: dead rat.'), 'highCenterLabel', 'look')
        eq(where('Voc\234 v\234: dead rat.'), SERVER_LOG, 'console')
    end)
    test('server messages: quick enough for a hunt', function()
        local start = g_clock.realMillis()
        for i = 1, 2000 do trServerMessage('A dragon lord hatchling says ' .. i .. ' things nobody translated, due to your attack.') end
        local time = g_clock.realMillis() - start
        assert(time < 400, '2000 texts took ' .. time .. ' ms')
        g_logger.info('LUATEST INFO 2000 texts ' .. time .. ' ms')
    end)
    locales.setLocale(before)
end)
step(function() g_app.doScreenshot('wtest_console_pt.png') end)
step(function() end)

step(function()
    g_settings.setList('console_server_message_tabs', serverTabs)
    options.hide()
    g_game.isOnline = online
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
            if ok and err == 'again' then i = i - 1 end
            scheduleEvent(nextStep, 500)
        end
    end
    scheduleEvent(nextStep, 3000)
end

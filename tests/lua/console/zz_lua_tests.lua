-- Console offline tests: where each message of the 0xB4 and 0xAA goes (through the C++ reader), the options of the
-- Console and Game Window pages and the lines already written (docs/funcionalidades/opcoes-interface/analise.md), no server.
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
    for _, id in ipairs({ 'lowCenterLabel', 'middleCenterLabel', 'highCenterLabel', 'statusLabel', 'privateLabel' }) do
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

local online, serverTabs, texts
local SERVER_LOG = tr('Server Log')
local LOCAL_CHAT = tr('Local Chat')

step(function()
    g_game.setClientVersion(g_game.getFixedClientVersion())
    if EnterGame and EnterGame.hide then EnterGame.hide() end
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
            { 54, '', 'no', 'middleCenterLabel' }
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
        message(31, 'Loot of a rat: one.'); eq(where('a rat: one'), '', 'Info off, channel closed')
        local tab = console.openLootTab()
        message(31, 'Loot of a rat: two.'); eq(where('a rat: two'), tr('Loot'), 'Info off, channel open')
        options.setOption('showLootMessagesOnScreen', false)
        message(31, 'Loot of a rat: three.'); eq(screen('a rat: three'), 'no', 'loot hidden')
        textmessage.displayMessage(MessageModes.ValuableLoot, 'Valuable rat'); eq(screen('Valuable rat'), 'no', 'valuable hidden')
        options.setOption('showLootMessagesOnScreen', true)
        textmessage.displayMessage(MessageModes.ValuableLoot, 'Valuable cat'); eq(screen('Valuable cat'), 'statusLabel', 'valuable shown')
        console.removeTab(tab)
        options.setOption('showInfoMessagesInConsole', true)
        message(31, 'Loot of a rat: four.'); eq(where('a rat: four'), SERVER_LOG, 'Info on, channel closed')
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
            scheduleEvent(nextStep, 500)
        end
    end
    scheduleEvent(nextStep, 3000)
end

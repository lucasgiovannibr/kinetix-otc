-- Phase 4 (audit 2026-12-17), group "console_social_opcoes": what can be checked by code, no server.
--   05-10  Exiva: each whitelist box holds 2200 characters (not 200 lines) and is enabled only by its own option
--          (ExivaOptionsDialog.qml l.106, l.175-178, l.210-213)
--   05-25  Exiva window 450 px wide (ExivaOptionsDialog.qml l.11); option lines are TibiaMenuOptionCheckBox
--   05-11  Trade: status text and tooltips of playertrade.qml l.172-209 (client.en.qm player_trade_*)
--   05-14  Console keeps 1000 lines per tab (client.exe CHAT/maxChatBacklogLength); time to fill and open such a tab
--   05-15  VIP: "Add new group" is the official menu entry (context_add_vip_group); the dialog caption is
--          add_new_vip_group_caption with the groups left of the 0xD4; edit caption edit_vip_group_caption
--   13-N1  Frame Rate Limit from 10 to 200, disabled only by "No Frame Rate Limit" (OptionsPageGraphics.qml l.204-216)
--   15-4/15-18 (console lot): texts and colours come from the components and tokens (data/styles/0-tokens.otui)
--   powershell -File tools\run_lua_tests.ps1 -Suite fase4_console_social_opcoes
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
-- colours compared without case and alpha: "#C0C0C0" == "#c0c0c0ff"
local function color(value)
    if type(value) == 'table' then value = colortostring(value) end
    value = tostring(value):lower()
    if #value == 9 and value:sub(8, 9) == 'ff' then value = value:sub(1, 7) end
    return value
end
local function sameColor(a, b, label) eq(color(a), color(b), label) end
local function token(styleName) return g_ui.getStyle(styleName).color end

local function withStubs(target, stubs, fn)
    local saved = {}
    for k, v in pairs(stubs) do saved[k] = target[k]; target[k] = v end
    local ok, err = pcall(fn)
    for k, v in pairs(saved) do target[k] = v end
    assert(ok, err)
end

local steps = {}
local function step(fn) steps[#steps + 1] = fn end

local console = modules.game_console
local options = modules.client_options
local vip = modules.game_viplist
local trade = modules.game_playertrade

step(function()
    if EnterGame and EnterGame.hide then EnterGame.hide() end
end)

-- ------------------------------------------------------------------ 05-10 / 05-25 Exiva Options

step(function()
    local controller = console.consoleController
    controller:closeWindowExiva()
    console.onReceiveExivaOptions(false, false, false, false, false, false, { 'Alice' }, {}, { 'Guild A' }, {})
    controller:openWindow()
    local function w(id) return controller:findWidget('#' .. id) end

    test('05-25 the Exiva window is 450 px wide (ExivaOptionsDialog.qml l.11)', function()
        eq(controller.ui:getId(), 'exivaOptionsWindow', 'window id')
        eq(controller.ui:getWidth(), 450, 'width')
    end)
    test('05-25 option lines are TibiaMenuOptionCheckBox (22 px, 1pixel-down-frame), no hex border', function()
        for _, id in ipairs({ 'membersOfGuildCheckBox', 'membersOfPartyCheckBox', 'allVipCheckBox', 'charWhiteListCheckBox',
            'guildWhiteListCheckBox' }) do
            local box = w(id)
            eq(box:getStyle().__class, 'UIMenuOptionCheckBox', id .. ' class')
            eq(box:getHeight(), 22, id .. ' height')
            eq(box:getImageSource(), '/images/ui/1pixel-down-frame', id .. ' frame')
        end
        eq(w('membersOfGuildCheckBox'):getText(), tr('Members of my guild'), 'text')
    end)
    test('15-4 Exiva captions are TibiaText and the radios use $text-dialog', function()
        for _, id in ipairs({ 'charWhiteListLabel', 'guildWhiteListLabel', 'noteLabel' }) do
            eq(w(id):getStyleName(), 'TibiaText', id .. ' style')
        end
        sameColor(w('charWhiteListLabel'):getColor(), token('TibiaText'), 'caption colour')
        sameColor(w('allowAllCheckBox'):getColor(), '#C0C0C0', 'radio colour ($text-dialog)')
    end)
    test('05-10 "Allow all" disables the whole group, boxes included', function()
        w('allowAllCheckBox'):onClick() -- the radio group follows the click (UIRadioGroup:addWidget)
        eq(w('membersOfGuildCheckBox'):isEnabled(), false, 'guild')
        eq(w('charWhiteListCheckBox'):isEnabled(), false, 'char box option')
        eq(w('charWhiteListTextEdit'):isEnabled(), false, 'char text')
        eq(w('guildWhiteListTextEdit'):isEnabled(), false, 'guild text')
    end)
    test('05-10 "Allow only": each whitelist box follows only its own option', function()
        w('allowOnlyCheckBox'):onClick()
        w('charWhiteListCheckBox'):setChecked(false)
        w('guildWhiteListCheckBox'):setChecked(false)
        eq(w('membersOfGuildCheckBox'):isEnabled(), true, 'guild')
        eq(w('charWhiteListLabel'):isEnabled(), true, 'caption follows the group, not the box')
        eq(w('charWhiteListTextEdit'):isEnabled(), false, 'char text without its option')
        eq(w('guildWhiteListTextEdit'):isEnabled(), false, 'guild text without its option')
        w('charWhiteListCheckBox'):setChecked(true)
        eq(w('charWhiteListTextEdit'):isEnabled(), true, 'char text with its option')
        eq(w('guildWhiteListTextEdit'):isEnabled(), false, 'guild text still off')
        w('guildWhiteListCheckBox'):setChecked(true)
        eq(w('guildWhiteListTextEdit'):isEnabled(), true, 'guild text with its option')
        w('charWhiteListCheckBox'):setChecked(false)
        eq(w('charWhiteListTextEdit'):isEnabled(), false, 'char text off again')
    end)
    test('05-10 the boxes take at most 2200 characters (maximumLength)', function()
        eq(w('charWhiteListTextEdit'):getMaxLength(), 2200, 'characters')
        eq(w('guildWhiteListTextEdit'):getMaxLength(), 2200, 'guilds')
    end)
    test('05-10 more than 200 lines are accepted while under 2200 characters', function()
        local names = {}
        for i = 1, 250 do names[i] = 'N' .. i end
        w('charWhiteListTextEdit'):setText(table.concat(names, '\n'))
        local args, errors = nil, 0
        withStubs(g_game, { sendExivaOptions = function(...) args = { ... } end }, function()
            withStubs(_G, { displayErrorBox = function() errors = errors + 1 end }, function()
                controller:onApply()
            end)
        end)
        eq(errors, 0, 'error boxes')
        assert(args, 'nothing sent')
        eq(#args[7], 250, 'added names')
    end)
    test('05-10 more than 2200 characters (text set from outside) is refused with the error box', function()
        w('charWhiteListTextEdit'):setText(string.rep('a', 2201))
        local sent, message = false, nil
        withStubs(g_game, { sendExivaOptions = function() sent = true end }, function()
            withStubs(_G, { displayErrorBox = function(_, text) message = text end }, function()
                controller:onApply()
            end)
        end)
        eq(sent, false, 'sent')
        eq(message, tr('Character whitelist exceeds the maximum allowed 2200 characters.'), 'error text')
    end)
    controller:closeWindowExiva()
end)

-- ------------------------------------------------------------------ 05-11 Trade

step(function()
    local calls = {}
    local ok, err = pcall(function()
        withStubs(g_game, {
            acceptTrade = function() calls[#calls + 1] = 'accept' end,
            rejectTrade = function() calls[#calls + 1] = 'reject' end
        }, function()
            trade.onGameOwnTrade('Fulano', {})
            local window = trade.tradeWindow
            assert(window, 'no trade window')
            -- the window sits in the right panel, hidden offline: visibility is checked on the widget itself
            local function c(id) return window:recursiveGetChildById(id) end

            test('05-11 before the counteroffer: player_trade_wait_for_offer and "Cancel offer"', function()
                eq(c('waiting'):isExplicitlyVisible(), true, 'status visible')
                eq(c('waiting'):getText(), tr('Please wait for a\ncounteroffer'), 'status text')
                eq(c('acceptButton'):isExplicitlyVisible(), false, 'accept hidden')
                eq(c('rejectButton'):getText(), tr('Cancel'), 'right button')
                eq(c('rejectButton'):getTooltip(), tr('Cancel offer'), 'right tooltip')
            end)
            test('15-4 trade texts are TibiaText in the small font with the design system colour', function()
                eq(c('ownName'):getStyleName(), 'TradeName', 'name style')
                eq(c('ownName'):getFont(), 'cipsoftFont', 'name font ($font-small)')
                sameColor(c('ownName'):getColor(), '#FFFFFF', 'name colour ($font-small-dialog)')
                eq(c('waiting'):getStyleName(), 'TradeText', 'status style')
            end)

            trade.onGameCounterTrade('Ciclano', {})
            test('05-11 counteroffer: Accept with "Accept offer", Reject with "Reject offer"', function()
                eq(c('acceptButton'):isExplicitlyVisible(), true, 'accept shown')
                eq(c('acceptButton'):getTooltip(), tr('Accept offer'), 'accept tooltip')
                eq(c('waiting'):isExplicitlyVisible(), false, 'status hidden')
                eq(c('rejectButton'):getText(), tr('Reject'), 'right button')
                eq(c('rejectButton'):getTooltip(), tr('Reject offer'), 'right tooltip')
            end)
            test('05-11 Accept: the button goes away and player_trade_wait_for_partner shows', function()
                c('acceptButton'):onClick()
                eq(calls[#calls], 'accept', 'accept sent')
                eq(c('acceptButton'):isExplicitlyVisible(), false, 'accept hidden')
                eq(c('waiting'):isExplicitlyVisible(), true, 'status shown')
                eq(c('waiting'):getText(), tr('Please wait for\nyour partner to accept.'), 'status text')
            end)
            trade.onGameCloseTrade()
        end)
    end)
    if trade.tradeWindow then trade.onGameCloseTrade() end
    assert(ok, err)
end)

-- ------------------------------------------------------------------ 05-15 / 15-4 VIP

step(function()
    test('15-4 VIP name colours are the TibiaStyle tokens (vipwidget.qml styleType)', function()
        sameColor(vip.getVipNameColor({ state = VipState.Online }), '#60F860', 'online')
        sameColor(vip.getVipNameColor({ state = VipState.Offline }), '#F86060', 'offline')
        sameColor(vip.getVipNameColor({ state = VipState.Pending }), '#FF9854', 'pending (orange1)')
        sameColor(vip.getVipNameColor({ state = VipState.Training }), '#9966CC', 'training (purple3)')
        sameColor(vip.getVipNameColor({ state = VipState.Online, justLogged = true }), '#F7F7F7', 'highlight (white2)')
    end)
    test('15-4 VIP group header is TibiaText in $text-vip-group', function()
        local header = g_ui.createWidget('VipGroupHeader', rootWidget)
        local ok, err = pcall(function()
            eq(header:getChildById('name'):getStyleName(), 'TibiaText', 'style')
            sameColor(header:getChildById('name'):getColor(), '#F7F7F7', 'colour')
        end)
        header:destroy()
        assert(ok, err)
    end)
    test('05-15 add group dialog: add_new_vip_group_caption with the groups left', function()
        vip.onVipGroupChange({}, 3)
        vip.createAddGroupWindow()
        local window = vip.addGroupWindow
        assert(window, 'no window')
        eq(window:getChildById('title'):getText(), tr('Add VIP group (User-Created groups left: %s)', 3), 'caption')
        eq(window:getChildById('title'):getStyleName(), 'TibiaTextCaption', 'caption style')
        eq(window:getChildById('question'):getStyleName(), 'TibiaText', 'question style')
        eq(window:getChildById('question'):getText(), tr('Please enter a group name:'), 'question')
        vip.destroyAddGroupWindow()
    end)
    test('05-15 edit group dialog: edit_vip_group_caption', function()
        vip.createEditGroupWindow('Friends', 1)
        eq(vip.addGroupWindow:getChildById('title'):getText(), tr('Edit VIP group'), 'caption')
        vip.destroyAddGroupWindow()
    end)
    vip.onVipGroupChange({}, 0)
end)

-- ------------------------------------------------------------------ 05-14 Console 1000 lines

local consoleTab
local savedMaxLines
step(function()
    savedMaxLines = options.getOption('consoleMaxLines')
    test('05-14 the console keeps 1000 lines by default (option and module)', function()
        -- the module value is read from the source: setOption would overwrite it
        local source = g_resources.readFileContents('/modules/game_console/console.lua')
        assert(source:find('\nMAX_LINES = 1000', 1, true), 'MAX_LINES = 1000 in console.lua')
        options.resetOptions({ 'consoleMaxLines' })
        eq(options.getOption('consoleMaxLines'), 1000, 'option default')
        eq(console.MAX_LINES, 1000, 'module')
    end)

    -- migrations of saved settings: each case prepares g_settings and puts the old values back
    local function withSettings(keys, fn)
        local saved = {}
        for _, key in ipairs(keys) do
            saved[key] = g_settings.exists(key) and g_settings.getString(key) or nil
        end
        local ok, err = pcall(fn)
        for _, key in ipairs(keys) do
            if saved[key] ~= nil then g_settings.set(key, saved[key]) else g_settings.remove(key) end
        end
        assert(ok, err)
    end
    test('13-N1 migration: a saved limit is kept, 501 becomes "no limit", 300 becomes 200 with a limit', function()
        withSettings({ 'backgroundFrameRate', 'noFrameLimit' }, function()
            for _, case in ipairs({ { 60, false, 60 }, { 501, true, 200 }, { 300, false, 200 }, { 200, false, 200 } }) do
                g_settings.set('backgroundFrameRate', case[1])
                g_settings.remove('noFrameLimit')
                options.migrateFrameRateLimit()
                eq(g_settings.getBoolean('noFrameLimit'), case[2], case[1] .. ': noFrameLimit')
                eq(g_settings.getNumber('backgroundFrameRate'), case[3], case[1] .. ': limit')
            end
            -- an already migrated choice is not touched
            g_settings.set('backgroundFrameRate', 60)
            g_settings.set('noFrameLimit', true)
            options.migrateFrameRateLimit()
            eq(g_settings.getBoolean('noFrameLimit'), true, 'migrated choice kept')
        end)
    end)
    test('05-14 migration: a saved 100 lines becomes 1000 once, another value is kept', function()
        withSettings({ 'consoleMaxLines', 'consoleMaxLinesRevision' }, function()
            g_settings.remove('consoleMaxLinesRevision')
            g_settings.set('consoleMaxLines', 100)
            options.migrateConsoleMaxLines()
            eq(g_settings.getNumber('consoleMaxLines'), 1000, '100 -> 1000')
            g_settings.set('consoleMaxLines', 100)
            options.migrateConsoleMaxLines()
            eq(g_settings.getNumber('consoleMaxLines'), 100, 'only once')
            g_settings.remove('consoleMaxLinesRevision')
            g_settings.set('consoleMaxLines', 500)
            options.migrateConsoleMaxLines()
            eq(g_settings.getNumber('consoleMaxLines'), 500, '500 kept')
        end)
    end)
    test('05-14 a tab holds 1000 lines and drops the oldest after that (time logged)', function()
        consoleTab = console.addTab('wtest fase4', false)
        local buffer = consoleTab.tabPanel:getChildById('consoleBuffer')
        local start = g_clock.millis()
        for i = 1, 1005 do
            console.addTabText('wtest line ' .. i, console.SpeakTypesSettings.say, consoleTab, nil, true)
        end
        local fill = g_clock.millis() - start
        eq(buffer:getChildCount(), 1000, 'lines kept')
        assert(buffer:getFirstChild():getText():find('wtest line 6', 1, true), 'oldest dropped')
        start = g_clock.millis()
        console.consoleTabBar:selectTab(consoleTab)
        local open = g_clock.millis() - start
        g_logger.info(string.format('LUATEST INFO 05-14 fill 1005 lines: %d ms; open the tab: %d ms', fill, open))
        assert(open < 1000, 'opening the tab took ' .. open .. ' ms')
    end)
end)

step(function()
    test('15-4 tab captions follow TibiaTabCaption (idle, current, flash, new message)', function()
        sameColor(console.tabCaptionColor('Idle'), '#7F7F7F', 'idle')
        sameColor(console.tabCaptionColor('Current'), '#DFDFDF', 'current')
        sameColor(console.tabCaptionColor('Flash'), '#F7F7F7', 'flash (white2)')
        sameColor(console.tabCaptionColor('NewMessage'), '#F75F5F', 'new message (red1)')
        sameColor(consoleTab:getColor(), '#DFDFDF', 'selected tab')
        console.consoleTabBar:selectTab(console.defaultTab)
        sameColor(consoleTab:getColor(), '#7F7F7F', 'tab left behind')
    end)
    test('15-4 a new message flashes white2 and turns red1 after 1 s', function()
        console.addTabText('wtest flash', console.SpeakTypesSettings.say, consoleTab)
        sameColor(consoleTab:getColor(), '#F7F7F7', 'flash')
    end)
end)

step(function()
    test('15-4 ... red1 after the flash', function()
        sameColor(consoleTab:getColor(), '#F75F5F', 'new message')
    end)
end)

step(function()
    test('15-4 chat dialog pieces: caption TibiaTextCaption, frame TibiaFrame1PixelDown, list colours by token', function()
        local frame = g_ui.createWidget('ChatDialogFrame', rootWidget)
        local ok, err = pcall(function()
            eq(frame:getImageSource(), '/images/ui/1pixel-down-frame', 'frame image')
            eq(frame:getHeight(), 22, 'height')
        end)
        frame:destroy()
        assert(ok, err)
        sameColor(g_ui.getStyle('ChatListRow').color, '#C0C0C0', 'row text')
        sameColor(g_ui.getStyle('ChatListRow')['background-color'], '#484848', 'row')
        sameColor(g_ui.getStyle('ChatListRowAlternate')['background-color'], '#414141', 'alternate row')
        sameColor(g_ui.getStyle('ChatListRowSelected')['background-color'], '#585858', 'selected row')
        sameColor(g_ui.getStyle('ChatListRowSelected').color, '#F4F4F4', 'selected text')
        sameColor(g_ui.getStyle('ChatListRowEditing')['background-color'], '#363636', 'editing row')
    end)
    if consoleTab then console.removeTab(consoleTab) end
    options.setOption('consoleMaxLines', savedMaxLines, true)
end)

-- ------------------------------------------------------------------ 13-N1 Frame Rate Limit

local savedFps = {}
step(function()
    savedFps.limit = options.getOption('backgroundFrameRate')
    savedFps.unlimited = options.getOption('noFrameLimit')
    local graphics = options.panels.graphicsPanel
    local slider = graphics:recursiveGetChildById('backgroundFrameRate')
    local box = graphics:recursiveGetChildById('noFrameLimit')

    test('13-N1 the slider goes from 10 to 200 with the official caption and help', function()
        local bar = slider:recursiveGetChildById('valueBar')
        eq(bar:getMinimum(), 10, 'minimum')
        eq(bar:getMaximum(), 200, 'maximum')
        options.setOption('noFrameLimit', false, true)
        options.setOption('backgroundFrameRate', 60, true)
        eq(slider:getText(), tr('Frame Rate Limit:') .. ' 60', 'caption')
        assert(slider:getChildById('guiHelp'):isExplicitlyVisible(), 'help icon') -- the Options window is closed in the test
    end)
    test('13-N1 only the box turns the limit off; the slider is disabled while it is checked', function()
        options.setOption('noFrameLimit', false, true)
        options.setOption('backgroundFrameRate', 60, true)
        eq(slider:isEnabled(), true, 'slider on')
        eq(g_app.getMaxFps(), 60, 'limit applied')
        box:setChecked(true)
        eq(options.getOption('noFrameLimit'), true, 'option')
        eq(slider:isEnabled(), false, 'slider off')
        eq(g_app.getMaxFps(), 0, 'no limit')
        eq(options.getOption('backgroundFrameRate'), 60, 'the value is kept')
        box:setChecked(false)
        eq(slider:isEnabled(), true, 'slider back')
        eq(g_app.getMaxFps(), 60, 'limit back')
    end)
    test('13-N1 the top of the slider (200) is a limit, not "off"', function()
        options.setOption('noFrameLimit', false, true)
        options.setOption('backgroundFrameRate', 200, true)
        eq(g_app.getMaxFps(), 200, 'limit 200')
        eq(box:isChecked(), false, 'box untouched')
    end)
    test('13-N1 Reset of the page: box and slider back to the defaults', function()
        options.resetOptions({ 'noFrameLimit', 'backgroundFrameRate' })
        eq(options.getOption('noFrameLimit'), true, 'no limit by default (as before)')
        eq(options.getOption('backgroundFrameRate'), 200, 'limit default')
        eq(slider:isEnabled(), false, 'slider off')
    end)
    test('15-4 the hotkey table colours come from tokens', function()
        sameColor(g_ui.getStyle('KeybindColorCategory').color, '#F7F7F7', 'category (white2)')
        sameColor(g_ui.getStyle('KeybindColorAction').color, '#C0C0C0', 'action ($text-dialog)')
    end)
end)

step(function()
    options.setOption('noFrameLimit', savedFps.unlimited, true)
    options.setOption('backgroundFrameRate', savedFps.limit, true)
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
            -- the flash of a new chat message lasts 1 s (console.lua changeNewNessageColor)
            scheduleEvent(nextStep, 1200)
        end
    end
    scheduleEvent(nextStep, 3000)
end

-- Sidebar mini windows offline tests:
--   * 0xD0 TRACKQUESTFLAGS sent byte by byte as the official 15.40 (ends in the two bools, no extra byte);
--   * 0x5D IMBUEMENTDURATIONS through the C++ reader with slot 0 empty and slot 1 imbued: the imbuement shows;
--   * header buttons declared in the frame (header-buttons): which show and where (step 4);
--   * images of the rcc: Battle secondary list button, Spell List "Show More" button, empty imbuement slot;
--   * Quest Log: with no tracking slot left (0xD0 from the server) the "Show in quest tracker" checkbox is
--     disabled for an untracked mission and the help icon appears; a tracked mission keeps it enabled.
--   powershell -File tools\run_lua_tests.ps1 -Suite minijanelas
-- Each result goes to the log as "LUATEST PASS|FAIL <name>". Nothing here talks to a real server.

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

local function b8(v) return string.char(v % 256) end
local function b16(v) return b8(v) .. b8(math.floor(v / 256)) end
local function b32(v) return b16(v % 65536) .. b16(math.floor(v / 65536)) end
local function hex(color)
    return string.format('#%02x%02x%02x', color.r, color.g, color.b)
end
local function bstr(s) return b16(#s) .. s end

local QUEST_FILE = '/settings/questtracking.json'
local PLATE_ARMOR = 3357

-- item bytes as the 15.40 item reader expects them for this id
local function itemBytes(id)
    local item = Item.create(id)
    local out = b16(id)
    if item:getClassification() > 0 then
        out = out .. b8(0)
    end
    return out
end

local function run(finish)
    g_game.setClientVersion(g_game.getFixedClientVersion())
    g_game.setProtocolVersion(1540)
    g_modules.ensureModuleLoaded('game_interface')
    g_modules.ensureModuleLoaded('game_questlog')
    g_modules.ensureModuleLoaded('game_imbuementtracker')
    if modules.game_interface and modules.game_interface.show then
        modules.game_interface.show()
    end

    local protocol = ProtocolGame.create()

    test('0xD0 sent: count, u16 ids, two bools and nothing after (official 140686c50)', function()
        protocol:setTestCapture(true)
        protocol:sendRequestTrackerQuestLog({ 300, 0x1234 }, true, false)
        eq(protocol:takeTestSent(), b8(0xD0) .. b8(2) .. b16(300) .. b16(0x1234) .. b8(1) .. b8(0), 'two missions')
        protocol:sendRequestTrackerQuestLog({}, false, true)
        eq(protocol:takeTestSent(), b8(0xD0) .. b8(0) .. b8(0) .. b8(1), 'empty list')
        protocol:setTestCapture(false)
    end)

    test('0x5D: slot 0 empty and slot 1 imbued keeps the imbuement in the tracker', function()
        -- one item: armor slot (4), plate armor, 2 slots: [0] empty, [1] imbued (name, icon, seconds, running)
        local packet = b8(0x5D) .. b8(1) .. b8(4) .. itemBytes(PLATE_ARMOR) .. b8(2) ..
            b8(0) ..
            b8(1) .. bstr('Powerful Void') .. b16(1) .. b32(7200) .. b8(1)
        protocol:parseTestBuffer(packet)
        local tracker = modules.game_interface.getRightPanel():recursiveGetChildById('imbuementTracker') or
            g_ui.getRootWidget():recursiveGetChildById('imbuementTracker')
        assert(tracker, 'tracker window')
        local panel = tracker:recursiveGetChildById('contentsPanel')
        local tracked = panel:getChildren()[1]
        assert(tracked, 'tracked item row')
        local slots = tracked:recursiveGetChildById('imbuementSlots')
        assert(slots:getChildById('inactiveSlot0'), 'empty slot 0')
        local imbued = slots:getChildById('slot1')
        assert(imbued, 'imbued slot 1 missing (sparse slots table)')
        assert(imbued:getTooltip():find('Powerful Void', 1, true), imbued:getTooltip())
        local empty = slots:getChildById('inactiveSlot0')
        eq(empty:getTooltip(), tr('Empty slot'), 'empty slot tooltip')
        assert(empty:getImageSource():find('1pixel-up-frame', 1, true), empty:getImageSource())
    end)

    test('TibiaImbuementInfoCell: frame, time colour, tooltip and the 3 cells of ImbuementInfoLayout', function()
        local tracker = g_ui.getRootWidget():recursiveGetChildById('imbuementTracker')
        local slots = tracker:recursiveGetChildById('contentsPanel'):getChildren()[1]:recursiveGetChildById('imbuementSlots')
        eq(slots:getChildCount(), 3, 'always 3 cells')
        -- RowLayout spacing containerSlotsMargin 3: item, 3 px, cell, 3 px, cell
        local item = slots:getParent():getChildById('item')
        local cells = slots:getChildren()
        eq(cells[1]:getX() - (item:getX() + item:getWidth()), 3, 'item to the first cell')
        eq(cells[2]:getX() - (cells[1]:getX() + cells[1]:getWidth()), 3, 'between cells')
        local imbued = slots:getChildById('slot1')
        assert(imbued:getImageSource():find('1pixel-down-frame', 1, true), imbued:getImageSource())
        eq(imbued.remainingTime:getText(), '2h00', 'time text: the long form does not fit')
        eq(hex(imbued.remainingTime:getColor()), '#f8db38', 'Used colour (1 h to 3 h)')
        eq(imbued:getTooltip(), 'Powerful Void\n\n' .. tr('Time remaining:') .. ' 2h 0min', 'tooltip')
        eq(imbued:getWidth(), 34, 'width')
        local reserved = slots:getChildById('reservedSlot2')
        eq(reserved:getOpacity(), 0, 'cell past the slot count hidden')
        eq(reserved:isExplicitlyVisible(), true, 'but keeps its place')
        local cell = g_ui.createWidget('TibiaImbuementInfoCell', g_ui.getRootWidget())
        cell:setImbuement(1, 'X', 9000)
        eq(cell.remainingTime:getText(), '2h30', 'short form: the long one does not fit')
        eq(cell:getTooltip(), 'X\n\n' .. tr('Time remaining:') .. ' 2h 30min', 'the tooltip has the long form')
        for seconds, texts in pairs({ [45] = { '45s', '45s' }, [545] = { '9m05', '9min 5s' }, [2700] = { '45m', '45min' },
            [35999] = { '9h59', '9h 59min' }, [36060] = { '10h', '10h 1min' } }) do
            eq(UIImbuementInfoCell.formatTime(seconds), texts[1], 'short ' .. seconds)
            eq(UIImbuementInfoCell.formatLongTime(seconds), texts[2], 'long ' .. seconds)
        end
        cell:setImbuement(1, 'X', 1800)
        eq(hex(cell.remainingTime:getColor()), '#d33c3c', 'AlmostGone')
        cell:setImbuement(1, 'X', 72000)
        eq(hex(cell.remainingTime:getColor()), '#bfbfbf', 'AlmostNew')
        eq(cell.remainingTime:getText(), '20h', 'AlmostNew text')
        cell:setEmpty()
        eq(cell.remainingTime:isVisible(), false, 'no time when empty')
        cell:destroy()
    end)

    g_modules.ensureModuleLoaded('game_battle')
    g_modules.ensureModuleLoaded('game_spelllist')
    -- battleWindow is a local of the module and has no parent offline: toggle() puts it in a panel and opens it
    pcall(function()
        local battleButton = g_ui.getRootWidget():recursiveGetChildById('battleButton')
        if battleButton then battleButton:setOn(false) end
        modules.game_battle.toggle()
    end)
    local battle = g_ui.getRootWidget():recursiveGetChildById('battleWindow')
    local spells = modules.game_spelllist.spelllistWindow

    test('Battle: secondary list button of battlelist.qml (12x12, icon-additionalwidget, grey with Premium)', function()
        assert(battle, 'battle window')
        battle:open()
        local button = battle:getChildById('additionalButton')
        eq(button:getWidth(), 12, 'width'); eq(button:getHeight(), 12, 'height')
        assert(button:getImageSource():find('button-verydarkgrey', 1, true), button:getImageSource())
        eq(button:getIconClip().width, 8, 'icon 8x8')
        eq(button:isVisible(), true, 'visible offline')
        eq(button:getTooltip(), tr('Open secondary battle list'))
        -- a free account: blue
        local realOnline, realPlayer = g_game.isOnline, g_game.getLocalPlayer
        g_game.isOnline = function() return true end
        g_game.getLocalPlayer = function() return { isPremium = function() return false end } end
        local ok, err = pcall(modules.game_battle.onPremiumChange)
        g_game.isOnline, g_game.getLocalPlayer = realOnline, realPlayer
        assert(ok, err)
        assert(button:getImageSource():find('button-blue', 1, true), button:getImageSource())
        g_logger.info('LUATEST RECT battle ' .. battle:getX() .. ' ' .. battle:getY() .. ' ' .. battle:getWidth() .. ' ' .. battle:getHeight())
    end)

    test('Spell List: Show More is a TibiaButton with the official text', function()
        assert(spells, 'spell list window')
        spells:open()
        local showMore = spells:recursiveGetChildById('showMore')
        eq(showMore:getText(), tr('Show More'), 'text')
        eq(showMore:getIconWidth(), 0, 'no image with the text')
        g_logger.info('LUATEST RECT spells ' .. spells:getX() .. ' ' .. spells:getY() .. ' ' .. spells:getWidth() .. ' ' .. spells:getHeight())
    end)

    test('Spell List: TibiaSpellListRow, selection colour and texts, arrows, right click opens the filter menu', function()
        local list = spells:recursiveGetChildById('list')
        local first = list:getChildByIndex(1)
        eq(first:getStyleName(), 'TibiaSpellListRow', 'component')
        first:focus()
        eq(hex(first:getBackgroundColor()), '#808080', 'comboBoxSelectionColor')
        eq(first:getBackgroundColor().a, 0x55, 'alpha 55')
        eq(hex(first.name:getColor()), '#f4f4f4', 'selected text')
        local second = first:sibling(1)
        eq(hex(second.name:getColor()), '#c0c0c0', 'other rows')
        first:onKeyPress(KeyDown, KeyboardNoModifier)
        eq(list:getFocusedChild(), second, 'down selects the next row')
        eq(hex(first.name:getColor()), '#c0c0c0', 'previous row back to normal')
        second:onKeyPress(KeyUp, KeyboardNoModifier)
        eq(list:getFocusedChild(), first, 'up selects the previous row')
        -- castPossible: the dither over the icon
        first:setCastPossible(false)
        eq(first.icon.gray:isExplicitlyVisible(), true, 'cannot cast')
        first:setCastPossible(true)
        eq(first.icon.gray:isExplicitlyVisible(), false, 'can cast')
        -- the right click opens the filter menu (no "Show in Magical Archive")
        local options = {}
        local realCreate = g_ui.createWidget
        g_ui.createWidget = function(style, parent)
            local widget = realCreate(style, parent)
            if style == 'PopupMenu' then
                widget.addOption = function(_, text) options[#options + 1] = text end
                widget.addCheckBox = function(_, text) options[#options + 1] = text end
                widget.display = function() end
            end
            return widget
        end
        local ok, err = pcall(function() first:onMouseRelease(first:getPosition(), MouseRightButton) end)
        g_ui.createWidget = realCreate
        assert(ok, err)
        assert(#options > 0, 'menu')
        for _, text in ipairs(options) do
            assert(text ~= tr('Show in Magical Archive'), 'no archive item')
        end
    end)

    -- Spell List filters (texts of client.en.qm, options saved with the client.exe names) and 0x2E / 0x60
    local function captureSpellMenu()
        local options = {}
        local realCreate = g_ui.createWidget
        g_ui.createWidget = function(style, parent)
            local widget = realCreate(style, parent)
            if style == 'PopupMenu' then
                widget.addCheckBox = function(_, text, checked, callback)
                    options[#options + 1] = { text = text, checked = checked, callback = callback }
                end
                widget.addSeparator = function() options[#options + 1] = { text = '-' } end
                widget.display = function() end
            end
            return widget
        end
        local list = spells:recursiveGetChildById('list')
        local first = list:getChildByIndex(1)
        local ok, err = pcall(function() first:onMouseRelease(first:getPosition(), MouseRightButton) end)
        g_ui.createWidget = realCreate
        assert(ok, err)
        local byText = {}
        for _, option in ipairs(options) do
            byText[option.text] = option
        end
        return options, byText
    end
    local function visibleSpell(name)
        local row = spells:recursiveGetChildById('list'):getChildById(name)
        return row and row:isExplicitlyVisible()
    end
    test('Spell List: official filter menu, saved options, Learnt Spells by 0x2E, mana and cooldown by 0x60', function()
        local options, byText = captureSpellMenu()
        local texts = {}
        for _, option in ipairs(options) do
            texts[#texts + 1] = option.text
        end
        local expected = { tr('All Vocations'), tr('Character Vocation'), tr('Knight'), tr('Paladin'), tr('Sorcerer'),
            tr('Druid'), tr('Monk'), '-', tr('All Spell Groups'), tr('Attack'), tr('Healing'), tr('Support'), '-',
            tr('Instant Spells'), tr('Rune Spells'), '-', tr('Free Account'), tr('Premium Account'), '-',
            tr('Character Level'), tr('Learnt Spells') }
        eq(table.concat(texts, '|'), table.concat(expected, '|'), 'items')
        eq(byText[tr('All Vocations')].checked, true, 'all vocations on by default')
        eq(byText[tr('Learnt Spells')].checked, false, 'learnt off by default')
        -- Rune Spells off: the runes go away and the option is saved with the official name
        assert(visibleSpell('Sudden Death Rune'), 'rune shown')
        byText[tr('Rune Spells')].callback(nil, false)
        eq(visibleSpell('Sudden Death Rune'), false, 'rune hidden')
        eq(visibleSpell('Light'), true, 'instant still shown')
        eq(g_settings.getNode('spelllist').showRuneSpells, false, 'saved as showRuneSpells')
        byText[tr('Rune Spells')].callback(nil, true)
        -- All Spell Groups off hides the attack/healing/support spells
        _, byText = captureSpellMenu()
        byText[tr('All Spell Groups')].callback(nil, false)
        eq(visibleSpell('Light Healing'), false, 'healing hidden')
        _, byText = captureSpellMenu()
        eq(byText[tr('Healing')].checked, false, 'group box unchecked')
        byText[tr('All Spell Groups')].callback(nil, true)
        eq(visibleSpell('Light Healing'), true, 'healing back')
        -- Druid off: a druid only spell goes away (Terra Wave), Light (all vocations) stays
        _, byText = captureSpellMenu()
        byText[tr('Druid')].callback(nil, false)
        eq(visibleSpell('Terra Wave'), false, 'druid spell hidden')
        eq(visibleSpell('Light'), true, 'shared spell stays')
        _, byText = captureSpellMenu()
        eq(byText[tr('All Vocations')].checked, false, 'all vocations unchecked')
        byText[tr('All Vocations')].callback(nil, true)
        -- 0x2E: u16 n + n x u16 spell id (Light Healing 1, Light 10)
        local protocol = ProtocolGame.create()
        protocol:parseTestBuffer(b8(0x2E) .. b16(2) .. b16(1) .. b16(10))
        eq(Spells.isUnlocked(SpellInfo['Default']['Light']), true, 'unlocked')
        eq(Spells.isUnlocked(SpellInfo['Default']['Terra Wave']), false, 'not unlocked')
        _, byText = captureSpellMenu()
        byText[tr('Learnt Spells')].callback(nil, true)
        eq(visibleSpell('Light'), true, 'learnt shown')
        eq(visibleSpell('Terra Wave'), false, 'not learnt hidden')
        _, byText = captureSpellMenu()
        byText[tr('Learnt Spells')].callback(nil, false)
        eq(visibleSpell('Terra Wave'), true, 'back')
        -- 0x60: u16 n + n x {u16 spell id, u8 type, s32 value}. Official (1406d27e0): 0 mana, 1 cooldown, 2 primary
        -- group cooldown, 3 secondary, all deltas. Light: mana 20 - 5, cooldown 2000 - 500, group 2000 - 1000 ms
        local s32 = function(v) return b32(v % 0x100000000) end
        protocol:parseTestBuffer(b8(0x60) .. b16(3) .. b16(10) .. b8(0) .. s32(-5) .. b16(10) .. b8(1) .. s32(-500) ..
            b16(10) .. b8(2) .. s32(-1000))
        local light = SpellInfo['Default']['Light']
        eq(Spells.getModification(light, SpellModification.Mana), -5, 'mana delta')
        eq(Spells.applyModification(light, SpellModification.Mana, light.mana), 15, 'mana 20 - 5')
        local _, groupText = Spells.getGroupTexts(light)
        eq(groupText, Spells.formatCooldown(1000), 'primary group cooldown 2000 - 1000')
        local row = spells:recursiveGetChildById('list'):getChildById('Light')
        row:focus()
        local panel = spells:recursiveGetChildById('info')
        eq(panel:getChildById('mana'):getChildById('value'):getText(), '15 / 0', 'mana in the panel')
        eq(panel:getChildById('cooldown'):getChildById('value'):getText(),
            Spells.formatCooldown(1500) .. ' / ' .. Spells.formatCooldown(1000), 'cooldowns in the panel')
        -- the next packet replaces the whole table
        protocol:parseTestBuffer(b8(0x60) .. b16(1) .. b16(10) .. b8(1) .. s32(1000))
        eq(Spells.getModification(light, SpellModification.Mana), nil, 'old mana delta gone')
        eq(Spells.applyModification(light, SpellModification.CooldownMilliseconds, light.exhaustion), 3000, 'cooldown + 1000')
        Spells.clearModifications()
        Spells.setUnlockedSpells(nil)
    end)

    -- header buttons declared with header-buttons (TibiaSidebarWidget.qml head line): only the declared ones show,
    -- touching, 4 px from [minimize][close], close 3 px from the right border, the title ends 4 px before them
    local FRAME_BUTTONS = { 'additionalButton', 'contextMenuButton', 'toggleFilterButton', 'newWindowButton', 'lockButton' }
    local function checkHeader(window, declared)
        local x = window:getX() + window:getWidth()
        local close = window:getChildById('closeButton')
        local minimize = window:getChildById('minimizeButton')
        eq(close:getX() + close:getWidth(), x - 3, 'close 3 px from the border')
        eq(minimize:getX() + minimize:getWidth(), close:getX(), 'minimize touches close')
        local isDeclared = {}
        for _, id in ipairs(declared) do isDeclared[id] = true end
        for _, id in ipairs(FRAME_BUTTONS) do
            eq(window:getChildById(id):isExplicitlyVisible(), isDeclared[id] == true, id .. ' visible')
        end
        local right, group = minimize:getX(), 'fixed'
        for i = #declared, 1, -1 do
            local id = declared[i]
            local button = window:getChildById(id)
            local buttonGroup = id == 'lockButton' and id or 'custom'
            local gap = buttonGroup ~= group and 4 or 0
            eq(button:getWidth(), 12, id .. ' width')
            eq(button:getY(), close:getY(), id .. ' top')
            eq(button:getX() + 12 + gap, right, id .. ' x')
            right, group = button:getX(), buttonGroup
        end
        local title = window:getChildById('miniwindowTitle')
        eq(title:getX() + title:getWidth() + 4, right, 'title ends 4 px before the buttons')
    end

    local headers = {
        { 'ui:/modules/game_skills/skills', { 'additionalButton', 'contextMenuButton' } },
        { 'battleWindow', { 'additionalButton', 'contextMenuButton', 'toggleFilterButton' } },
        { 'spelllistWindow', { 'contextMenuButton' } },
        { 'ui:/modules/game_viplist/viplist', { 'contextMenuButton' } },
        { 'imbuementTracker', { 'contextMenuButton' } },
        { 'ui:/modules/game_unjustifiedpoints/unjustifiedpoints', {} },
        { 'style:QuestLogTracker', { 'additionalButton', 'contextMenuButton' } },
        { 'style:BestiaryTracker', { 'additionalButton', 'contextMenuButton' } },
        { 'style:TaskBoardKillTracker', {} },
        { 'ui:/modules/game_partylist/partylist', { 'contextMenuButton', 'toggleFilterButton' } },
    }
    for _, mod in ipairs({ 'game_skills', 'game_viplist', 'game_imbuementtracker', 'game_unjustifiedpoints',
        'game_questlog', 'game_cyclopedia', 'game_partylist' }) do
        pcall(g_modules.ensureModuleLoaded, mod)
    end
    pcall(g_ui.importStyle, '/modules/game_taskboard/trackers/styles/kill_tracker.otui')
    pcall(g_ui.importStyle, '/modules/game_questlog/styles/game_questlog.otui')
    pcall(g_ui.importStyle, '/modules/game_cyclopedia/cyclopedia_widgets.otui')
    local panel = modules.game_interface.getRightPanel()
    local created = {}
    for _, entry in ipairs(headers) do
        local id, declared = entry[1], entry[2]
        test('Header buttons of ' .. id .. ': ' .. (#declared > 0 and table.concat(declared, ' ') or 'none'), function()
            local window
            if id:find('^ui:') then
                window = g_ui.loadUI(id:sub(4), panel)
                table.insert(created, window)
            elseif id:find('^style:') then
                window = g_ui.createWidget(id:sub(7), panel)
                table.insert(created, window)
            else
                window = g_ui.getRootWidget():recursiveGetChildById(id)
                assert(window, 'window ' .. id)
                if not window:getParent() or window:getParent() == g_ui.getRootWidget() then
                    panel:addChild(window)
                end
            end
            window:setVisible(true)
            window:getParent():updateLayout()
            window:updateLayout()
            checkHeader(window, declared)
        end)
    end
    -- capture: the created windows, header only, in a column over the game screen
    local column = g_ui.createWidget('UIWidget', g_ui.getRootWidget())
    column:setPosition({ x = 40, y = 40 })
    column:setSize({ width = 176, height = 400 })
    column:setLayout(UIVerticalLayout.create(column))
    column:getLayout():setSpacing(4)
    for _, window in ipairs(created) do
        window:setParent(column)
        window:setHeight(40)
    end
    scheduleEvent(function()
        g_app.doScreenshot('wtest_minijanelas_headers.png')
        column:destroy()
    end, 150)

    -- Kill Tracker rows (KillTrackerWidget.qml): TibiaTrackerRow with the official tooltips and bar colours
    test('Kill Tracker: TibiaTrackerRow, official tooltips, green1 finished, Weekly expired keeps the rows in red2', function()
        local taskboard = modules.game_taskboard
        taskboard.TaskBoardController:initTracker()
        local Tracker = taskboard.Tracker
        -- opens the module's window in a sidebar panel
        taskboard.TaskBoardController:toggleTracker()
        Tracker.Bounty.onKillUpdate(0, 10, 50, 0)
        -- the header test made copies with the same id: the module's window is the one with rows
        local function findTracker(widget)
            for _, child in ipairs(widget:getChildren()) do
                if child:getId() == 'taskboardKillTracker' and child.contentsPanel.bounty.rows:getChildCount() > 0 then
                    return child
                end
                local found = findTracker(child)
                if found then return found end
            end
        end
        local tracker = findTracker(g_ui.getRootWidget())
        assert(tracker, 'tracker window')
        Tracker.Weekly.loadFromServerData({ { raceId = 0, current = 3, total = 6, state = 0 },
            { raceId = 0, current = 6, total = 6, state = 1 } }, false)
        local contents = tracker.contentsPanel
        local bounty = contents.bounty.rows:getChildById('bounty1')
        eq(bounty:getStyleName(), 'TibiaTrackerRow', 'component')
        eq(bounty:getTooltip(), tr('Creature: %s\nAmount: %d / %d\n\nClick in this window to open the Task Board dialog.',
            tr('Unknown'), 10, 50), 'bounty tooltip')
        eq(hex(bounty.bar.fill:getBackgroundColor()), '#c28400', 'running orange2')
        -- SlimProgressbar with progressbarBackgroundColor "transparent": black 1 px border, no black inside
        eq(bounty.bar:getBackgroundColor().a, 0, 'transparent background')
        eq(bounty.bar:getBorderTopWidth(), 1, 'black border')
        eq(hex(bounty.bar:getBorderTopColor()), '#000000', 'border black')
        -- the bar fills the row up to the 6 px end icon with the 5 px of the RowLayout
        eq(bounty:getX() + bounty:getWidth() - (bounty.bar:getX() + bounty.bar:getWidth()), 11, 'bar to the end icon')
        eq(bounty.icon:getImageSource() ~= '', true, 'bounty points icon')
        local weekly1, weekly2 = contents.weekly.rows:getChildById('weekly1'), contents.weekly.rows:getChildById('weekly2')
        eq(weekly1:getDisplayName(), tr('Any Creature'), 'raceId 0')
        eq(weekly1.placeholder:isExplicitlyVisible(), true, 'arbitrary monster image')
        eq(hex(weekly2.bar.fill:getBackgroundColor()), '#44ad25', 'finished green1')
        assert(not weekly2:getTooltip():find('Completed'), 'no "Completed!" line')
        Tracker.Weekly.loadFromServerData({ { raceId = 0, current = 3, total = 6, state = 0 },
            { raceId = 0, current = 6, total = 6, state = 1 } }, true)
        local expired = contents.weekly.rows:getChildById('weekly2')
        assert(expired, 'expired rows kept')
        eq(expired:getDisplayName(), tr('Expired'), 'expired name')
        eq(hex(expired.bar.fill:getBackgroundColor()), '#d33c3c', 'expired red2')
        eq(expired:getTooltip(), tr('Expired Task.\n\nClick in this window to open the Task Board dialog. ' ..
            'Claim your reward to start a new task.'))
        -- a long name is cut by the width
        bounty:setName('A Creature Name Much Longer Than The Row')
        assert(bounty.name:getText():sub(-3) == '...', bounty.name:getText())
        assert(bounty.name:getTextSize().width <= bounty.name:getWidth(), 'elided name fits')
        Tracker.Weekly.loadFromServerData({ { raceId = 0, current = 3, total = 6, state = 0 },
            { raceId = 0, current = 6, total = 6, state = 1 } }, false)
        tracker:open()
        tracker:setParent(g_ui.getRootWidget())
        tracker:setPosition({ x = 520, y = 60 })
        tracker:setHeight(200)
        scheduleEvent(function() g_app.doScreenshot('wtest_minijanelas_killtracker.png') end, 120)
    end)

    test('Kill Tracker: the tooltip of a prey has duration, value and type of the bonus', function()
        signalcall(g_game.onPreyActive, 0, 'rotworm', { type = 26 }, 2, 30, 7, 3660, 0, 5, 0)
        local row
        local function find(widget)
            for _, child in ipairs(widget:getChildren()) do
                local tooltip = child:getTooltip()
                if tooltip and tooltip:find('Rotworm') then row = child end
                find(child)
            end
        end
        find(g_ui.getRootWidget())
        assert(row, 'row of the prey')
        local name, text = modules.game_prey.describeBonus(2, 30)
        eq(row:getTooltip(), tr('Creature: %s\nDuration: %s\nValue: %d/10\nType: %s\n%s\n%s\n\nClick in this window to ' ..
            'open the prey dialog.', 'Rotworm', '01:01', 7, name, tr('Automatic Extend Prey') .. ': ' .. tr('disabled'), text))
        assert(#name > 0 and text:find('30'), name .. text)
    end)

    test('map texts: the words around the name follow the language', function()
        local before = modules.client_locales.getCurrentLocale().name
        local function say(mode)
            local text = StaticText.create()
            text:addMessage('Rotworm', mode, 'hi')
            return text:getText()
        end
        local ok, err = pcall(function()
            modules.client_locales.setLocale('en')
            assert(say(MessageModes.Say):find('Rotworm says:', 1, true), say(MessageModes.Say))
            modules.client_locales.setLocale('pt')
            assert(say(MessageModes.Say):find('Rotworm diz:', 1, true), say(MessageModes.Say))
            assert(say(MessageModes.Whisper):find('sussurra:', 1, true), say(MessageModes.Whisper))
            assert(say(MessageModes.Yell):find('grita:', 1, true), say(MessageModes.Yell))
        end)
        modules.client_locales.setLocale(before)
        assert(ok, err)
    end)

    -- Battle List rows (BattleListEntry.qml): TibiaBattleListEntry filled with stand-in creatures
    local function fakeCreature(id, name, health, opts)
        opts = opts or {}
        local square
        return {
            getId = function() return id end,
            getName = function() return name end,
            getOutfit = function() return { type = opts.look or 26 } end,
            getHealthPercent = function() return health end,
            getSkull = function() return opts.skull or SkullNone end,
            getShield = function() return opts.shield or ShieldNone end,
            getEmblem = function() return opts.emblem or EmblemNone end,
            getIcons = function() return opts.icons or {} end,
            isLeaderMonster = function() return opts.leader or false end,
            isLeaderMinionMonster = function() return opts.minion or false end,
            getNameGlow = Creature.getNameGlow,
            isMonster = function() return opts.monster or false end,
            getPosition = function() return opts.pos end,
            hasPvpFrame = function() return false end, isTimedSquareVisible = function() return false end,
            showStaticSquare = function(_, color) square = color end,
            hideStaticSquare = function() square = nil end,
            getSquare = function() return square end
        }
    end
    local battleRows
    test('Battle List: TibiaBattleListEntry, 22 px, name colours, stacked frames, status icons on the right, life bands', function()
        g_ui.importStyle('/modules/game_battle/battlebutton.otui')
        local realPlayer = g_game.getLocalPlayer
        g_game.getLocalPlayer = function() return { getPosition = function() return { x = 100, y = 100, z = 7 } end } end
        battleRows = g_ui.createWidget('UIWidget', g_ui.getRootWidget())
        battleRows:setSize({ width = 160, height = 150 })
        battleRows:setPosition({ x = 40, y = 470 })
        battleRows:setLayout(UIVerticalLayout.create(battleRows))
        local near = fakeCreature(1, 'Rotworm', 100, { monster = true, pos = { x = 102, y = 101, z = 7 } })
        local far = fakeCreature(2, 'Dragon Lord', 50, { monster = true, pos = { x = 120, y = 100, z = 7 } })
        local player = fakeCreature(3, 'A Player With A Very Long Name', 25,
            { skull = SkullWhite, shield = ShieldBlue, pos = { x = 101, y = 100, z = 7 }, look = 128 })
        local lowOpts = { monster = true, pos = { x = 100, y = 103, z = 7 } }
        local low = fakeCreature(4, 'Demon', 3, lowOpts)
        local rows = {}
        for _, c in ipairs({ near, far, player, low }) do
            local row = g_ui.createWidget('BattleButton', battleRows)
            row:setup(c, true)
            rows[#rows + 1] = row
        end
        battleRows:getLayout():update()
        local r1, r2, r3, r4 = unpack(rows)
        local children = r4:getChildCount()
        lowOpts.icons = { { 5, 1, 0 } }; r4:updateIcons(lowOpts.icons)
        eq(#r4.nameGlow, 8, 'fiendish glow'); eq(r4.nameGlow[1]:getText(), 'Demon', 'glow text')
        eq(hex(r4.nameGlow[1]:getColor()), '#ee8413', 'glow colour')
        lowOpts.icons, lowOpts.minion = nil, true; r4:updateIcons({})
        eq(#r4.nameGlow, 8, 'empowered glow'); eq(hex(r4.nameGlow[8]:getColor()), '#c850c0', 'empowered colour')
        lowOpts.leader = true; r4:updateIcons({}); eq(hex(r4.nameGlow[1]:getColor()), '#ff2020', 'Echo Warden colour')
        lowOpts.leader, lowOpts.minion = nil, nil
        r4:updateIcons({}); eq(r4.nameGlow, nil, 'no glow'); eq(r4:getChildCount(), children, 'copies removed')
        lowOpts.icons = { { 5, 1, 0 } }; r4:updateIcons(lowOpts.icons)
        eq(r1:getHeight(), 22, 'row height')
        eq(r1:getStyleName(), 'BattleButton', 'module style')
        eq(hex(r1.label:getColor()), '#c0c0c0', 'in the viewport')
        eq(hex(r2.label:getColor()), '#808080', 'out of the viewport')
        r1.isHovered = true
        r1.isTarget = true
        r1.isFollowed = true
        r1:update()
        eq(hex(r1.label:getColor()), '#f7f7f7', 'hovered')
        eq(r1.box.frame1:getBorderTopWidth(), 1, 'outer frame')
        eq(hex(r1.box.frame1:getBorderTopColor()), '#ff8080', 'attacked, mouse over')
        eq(r1.box.frame2:getBorderTopWidth(), 0, 'the target is a single frame')
        eq(near.getSquare(), '#FF8080', 'square on the map')
        r1.isTarget = false; r1:update(); eq(near.getSquare(), '#80FF80', 'followed, mouse over')
        r1.isHovered = false; r1:update(); eq(near.getSquare(), '#00FF00', 'followed')
        r1.isHovered, r1.isFollowed = true, false; r1:update(); eq(near.getSquare(), '#FFFFFF', 'only hovered')
        -- Mark Target Visually: the list keeps the frame with any of the two, and loses it with None
        r1.isTarget, r1.isHovered = true, false
        local frame, highlight = g_game.isShowTargetFrame(), g_game.isShowTargetHighlight()
        g_game.setShowTargetFrame(false); g_game.setShowTargetHighlight(true)
        r1:update(); eq(r1.box.frame1:getBorderTopWidth(), 1, 'highlight only')
        g_game.setShowTargetHighlight(false); r1:update()
        eq(r1.box.frame1:getBorderTopWidth(), 0, 'none'); eq(near.getSquare(), nil, 'none, square')
        g_game.setShowTargetFrame(frame); g_game.setShowTargetHighlight(highlight)
        r1:update(); eq(near.getSquare(), '#FF0000', 'attacked')
        -- status icons right of the name, the name cut with the tooltip
        eq(r3.statusIcons.skull:isExplicitlyVisible(), true, 'skull')
        eq(r3.statusIcons.shield:isExplicitlyVisible(), true, 'party shield')
        assert(r3.statusIcons:getX() > r3.label:getX(), 'icons on the right')
        assert(r3.label:getText():sub(-3) == '...', r3.label:getText())
        eq(r3:getTooltip(), 'A Player With A Very Long Name', 'tooltip of the cut name')
        eq(r1:getTooltip(), nil, 'no tooltip when it fits')
        -- life bands <4, <10, <30, <60, <95
        eq(hex(r4.lifeBar.fill:getBackgroundColor()), '#850c0c', 'below 4')
        eq(UICreatureButton.getLifeBarColor(95), '#00BC00', '95 and up')
        eq(UICreatureButton.getLifeBarColor(94), '#50A150', 'below 95')
        -- party view: 26 px, mana under the life, both full in #707070 outside the shared XP distance
        local member = fakeCreature(5, 'Party Member', 70, { shield = ShieldBlueSharedExp, pos = { x = 101, y = 101, z = 7 }, look = 130 })
        local p1 = g_ui.createWidget('TibiaBattleListEntryParty', battleRows)
        p1:setup(member, true)
        p1:setManaPercent(40)
        local p2 = g_ui.createWidget('TibiaBattleListEntryParty', battleRows)
        p2:setup(fakeCreature(6, 'Far Member', 70, { shield = ShieldBlue, pos = { x = 140, y = 101, z = 7 }, look = 136 }), true)
        p2:setManaPercent(40)
        p2:setOutOfRange(true)
        battleRows:getLayout():update()
        eq(p1:getHeight(), 26, 'party row height')
        eq(p1.manaBar:isExplicitlyVisible(), true, 'mana bar')
        eq(p1.manaBar:getPercent(), 40, 'mana percent')
        eq(hex(p1.manaBar.fill:getBackgroundColor()), '#0000ff', 'mana colour')
        eq(p1.manaBar:getY() - p1.lifeBar:getY(), 6, 'mana 1 px under the life bar')
        eq(p2:isOutOfRange(), true, 'out of range')
        eq(p2.lifeBar:getPercent(), 100, 'life full')
        eq(hex(p2.lifeBar.fill:getBackgroundColor()), '#707070', 'life grey3')
        eq(hex(p2.manaBar.fill:getBackgroundColor()), '#707070', 'mana grey3')
        p2:setOutOfRange(false)
        eq(p2.lifeBar:getPercent(), 70, 'back in range')
        p2:setOutOfRange(true)
        g_game.getLocalPlayer = realPlayer
        scheduleEvent(function() g_app.doScreenshot('wtest_minijanelas_battlerows.png') end, 100)
        scheduleEvent(function() if battleRows then battleRows:destroy() end end, 400)
    end)

    -- Skills (skillswidget.qml, SkillWidgetEntry.qml): rows filled through the module's functions
    local skillsModule = modules.game_skills
    local skillsWin = skillsModule.skillsWindow
    local function fillSkills()
        skillsModule.setSkillValue('level', '120')
        skillsModule.setSkillPercent('level', 37, 'You have 63 percent to go', '#c00000')
        skillsModule.setSkillValue('experience', '27,544,600')
        skillsModule.setSkillValue('health', '1,145')
        skillsModule.setSkillValue('mana', '3,515')
        skillsModule.setSkillValue('soul', '100')
        skillsModule.setSkillValue('speed', '262')
        skillsModule.setSkillValue('magiclevel', '78')
        skillsModule.setSkillPercent('magiclevel', 40)
        skillsModule.setSkillValue('skillId2', '80')
        skillsModule.setSkillBase('skillId2', 80, 70)
        skillsModule.setSkillPercent('skillId2', 0)
        skillsModule.setSkillValue('skillId5', '60')
        skillsModule.setSkillBase('skillId5', 60, 75)
        skillsModule.setSkillPercent('skillId5', 99)
    end
    test('Skills: TibiaSkillEntry rows, official colours, caption blink on change, bar toggled by the click', function()
        assert(skillsWin, 'skills window')
        fillSkills()
        local contents = skillsWin:getChildById('contentsPanel')
        local health, sword, shielding = contents.health, contents.skillId2, contents.skillId5
        eq(health:getStyleName(), 'TibiaSkillEntry', 'component')
        eq(contents.level:getStyleName(), 'TibiaSkillEntryBar', 'bar row')
        eq(sword:getStyleName(), 'TibiaSkillEntryIcon', 'icon row')
        eq(contents.fireResist:getStyleName(), 'TibiaSkillEntryResist', 'resist row')
        eq(health.name:getText(), tr('Hit Points'), 'caption translated')
        eq(hex(health.name:getColor()), '#c0c0c0', 'caption Dialog')
        eq(hex(sword.value:getColor()), '#44ad25', 'ModifierPositive')
        eq(hex(shielding.value:getColor()), '#ff9854', 'ModifierNegative')
        eq(hex(health.value:getColor()), '#c0c0c0', 'value Dialog')
        eq(contents.criticalChance.name:getMarginLeft(), 10, 'Critical Hit sub row indented')
        eq(contents.fireResist.value:getMarginRight(), 14, 'value before the resist icon')
        -- the caption blinks when a shown value changes
        skillsModule.setSkillValue('health', '1,200')
        eq(health:isHighlighting(), true, 'blinking')
        eq(hex(health.name:getColor()), '#f7f7f7', 'WhiteCaption')
        skillsModule.setSkillValue('health', '1,145')
        -- the click on a row with a bar hides and shows it
        local visible = sword.percent:isExplicitlyVisible()
        sword:onClick()
        eq(sword.percent:isExplicitlyVisible(), not visible, 'bar toggled')
        sword:onClick()
        eq(sword.percent:isExplicitlyVisible(), visible, 'bar back')
    end)

    -- Bestiary / Bosstiary Tracker (CreatureTrackerWidget.qml): 0xB9 u8 type, u8 count, per creature u16 race,
    -- u32 kills, u16 goal 1..3, bool complete
    local function trackerPacket(kind, entries)
        local out = b8(0xB9) .. b8(kind) .. b8(#entries)
        for _, e in ipairs(entries) do
            out = out .. b16(e[1]) .. b32(e[2]) .. b16(e[3]) .. b16(e[4]) .. b16(e[5]) .. b8(e[2] >= e[5] and 1 or 0)
        end
        return out
    end
    local function knownRaces(count)
        local races = {}
        for raceId = 1, 3000 do
            local data = g_things.getRaceData(raceId)
            if data and data.name and data.name ~= '' and data.outfit and (data.outfit.type or 0) > 0 then
                races[#races + 1] = raceId
                if #races == count then break end
            end
        end
        return races
    end
    test('VIP: states 4 and 5 (vipwidget.qml) are shown as online and offline', function()
        local vip = modules.game_viplist
        local window = g_ui.getRootWidget():recursiveGetChildById('vipWindow')
        vip.onAddVip(990001, 'Vip Login', 4, '', 0, false, {})
        vip.redraw()
        assert(vip.vipWindow, 'vip window')
        local label = vip.vipWindow:recursiveGetChildById('vip990001')
        assert(label, 'vip row (window ' .. tostring(vip.vipWindow:getId()) .. ', rows ' ..
            #vip.vipWindow:getChildById('contentsPanel'):getChildren() .. ')')
        assert(label:getTooltip():find(tr('Status: %s', tr('Online')), 1, true), label:getTooltip())
        vip.onVipStateChange(990001, 5)
        vip.redraw()
        label = vip.vipWindow:recursiveGetChildById('vip990001')
        assert(label:getTooltip():find(tr('Status: %s', tr('Offline')), 1, true), label:getTooltip())
        vip.removeVip(990001)
    end)

    -- 0xD0 server -> client: the first u16 is the mission (quest flag, the key of the official tracked map), the
    -- second the quest line, in both modes (1406af5a0)
    test('0xD0 received: mission id first, quest line second, same order in the update', function()
        local got
        local old = g_game.onUpdateQuestTracker
        g_game.onUpdateQuestTracker = function(questId, missionId) got = { questId, missionId } end
        protocol:parseTestBuffer(b8(0xD0) .. b8(0) .. b16(0x0102) .. b16(0x0007) .. bstr('Quest') .. bstr('Mission') .. bstr('Desc'))
        g_game.onUpdateQuestTracker = old
        assert(got, 'update callback')
        eq(got[1], 7, 'quest line')
        eq(got[2], 0x0102, 'mission')
    end)

    -- 0xA1 specialized magic levels (CharacterInfoMagicSkillBoost): tooltip of the Magic Level row
    test('Skills: 0xA1 magic level per element in the Magic Level tooltip (special_magic_skillboost_*)', function()
        local skills = modules.game_skills
        skills.onSpecializedMagicLevels({ { 1, 3 }, { 6, -2 } })
        local row = skills.skillsWindow:recursiveGetChildById('magiclevel')
        local tip = row:getTooltip() or ''
        assert(tip:find(tr('Additional magic level modifiers:'), 1, true), tip)
        assert(tip:find(tr('%s magic level %s%d', tr('Fire'), '+', 3), 1, true), tip)
        assert(tip:find(tr('%s magic level %s%d', tr('Death'), '', -2), 1, true), tip)
        skills.onSpecializedMagicLevels({})
        tip = row:getTooltip() or ''
        eq(tip:find(tr('Additional magic level modifiers:'), 1, true), nil, 'cleared')
    end)

    -- cooldownEndString of the official Boss Cooldowns (140349a30, 140621ce0/750/a90)
    test('Boss Cooldowns: official time format (s, min, min s, h min, d h min)', function()
        local f = UIBossCooldownRow.formatRemaining
        eq(f(40), '40s'); eq(f(60), '1min'); eq(f(125), '2min 5s'); eq(f(3600), '60min')
        eq(f(3601), '1h 0min'); eq(f(7260), '2h 1min'); eq(f(86400), '24h 0min'); eq(f(90000), '1d 1h 0min')
    end)

    -- canTrackMoreMonsters = count < 50 (TMonsterDialogController, 140178ce0)
    test('Bestiary: Track Kills is disabled at 50 tracked creatures unless already checked', function()
        local Cyclopedia = modules.game_cyclopedia.Cyclopedia
        local saved = Cyclopedia.storedTrackerData
        local parent = g_ui.createWidget('UIWidget', g_ui.getRootWidget())
        local box = g_ui.createWidget('TibiaCheckBox', parent)
        -- the reason is in the orange help icon next to the box (MonstersDialog.qml)
        local limit = g_ui.createWidget('TibiaGuiHelpOrange', parent)
        limit:setId('TrackLimit')
        local full = {}
        for i = 1, 49 do full[i] = { 100000 + i, 0, 1, 1, 1, 1 } end
        Cyclopedia.storedTrackerData = full
        Cyclopedia.setBestiaryTrackCheck(box, false)
        eq(box:isEnabled(), true, '49 tracked: can add')
        eq(limit:isVisible(), false, 'no warning')
        full[50] = { 100050, 0, 1, 1, 1, 1 }
        Cyclopedia.setBestiaryTrackCheck(box, false)
        eq(box:isEnabled(), false, '50 tracked: disabled')
        eq(limit:isVisible(), true, 'warning')
        Cyclopedia.setBestiaryTrackCheck(box, true)
        eq(box:isEnabled(), true, 'checked stays enabled to untrack')
        parent:destroy()
        Cyclopedia.storedTrackerData = saved
    end)

    test('Creature Tracker: options menu (Show sort options) opens with the 5 official items', function()
        local Cyclopedia = modules.game_cyclopedia.Cyclopedia
        assert(Cyclopedia and Cyclopedia.createTrackerContextMenu, 'menu function')
        local realCreate, menu = g_ui.createWidget, nil
        g_ui.createWidget = function(style, parent)
            local widget = realCreate(style, parent)
            if style == 'bestiaryTrackerMenu' then
                menu = widget
            end
            return widget
        end
        local ok, err = pcall(Cyclopedia.createTrackerContextMenu, 'bestiary', { x = 300, y = 300 })
        g_ui.createWidget = realCreate
        assert(ok, err)
        assert(menu, 'menu created')
        local texts = {}
        for _, child in ipairs(menu:getChildren()) do
            if child:getStyleName() == 'TibiaContextMenuCheckEntry' then
                texts[#texts + 1] = child:getText()
            end
        end
        eq(table.concat(texts, '|'), table.concat({ tr('Sort by name'), tr('Sort by completion percentage'),
            tr('Sort by remaining kills'), tr('Sort ascending'), tr('Sort descending') }, '|'), 'items')
        local checked = 0
        for _, child in ipairs(menu:getChildren()) do
            if child.isChecked and child:isChecked() then
                checked = checked + 1
            end
        end
        eq(checked, 2, 'one sort and one direction checked')
        -- the whole text fits the frame
        for _, child in ipairs(menu:getChildren()) do
            if child:getStyleName() == 'TibiaContextMenuCheckEntry' then
                assert(child:getTextOffset().x + child:getTextSize().width <= child:getWidth(), child:getText())
            end
        end
        menu:destroy()
        -- next to the right and bottom edges of the screen the menu opens to the left of and above the mouse
        local root = g_ui.getRootWidget()
        local corner = { x = root:getWidth() - 20, y = root:getHeight() - 20 }
        g_ui.createWidget = function(style, parent)
            local widget = realCreate(style, parent)
            if style == 'bestiaryTrackerMenu' then
                menu = widget
            end
            return widget
        end
        ok, err = pcall(Cyclopedia.createTrackerContextMenu, 'bestiary', corner)
        g_ui.createWidget = realCreate
        assert(ok, err)
        eq(menu:getX() + menu:getWidth(), corner.x, 'opens to the left of the mouse')
        eq(menu:getY() + menu:getHeight(), corner.y, 'opens above the mouse')
        menu:destroy()
        -- with room it opens to the right of and below the mouse
        g_ui.createWidget = function(style, parent)
            local widget = realCreate(style, parent)
            if style == 'bestiaryTrackerMenu' then
                menu = widget
            end
            return widget
        end
        ok, err = pcall(Cyclopedia.createTrackerContextMenu, 'bestiary', { x = 100, y = 100 })
        g_ui.createWidget = realCreate
        assert(ok, err)
        eq(menu:getX(), 100, 'at the mouse x')
        eq(menu:getY(), 100, 'at the mouse y')
        menu:destroy()
    end)

    test('Creature Tracker: TibiaCreatureTrackerRow from 0xB9, 3 steps of 14 with 1 px, kills in the middle, tooltips, cooldown', function()
        local cyclopedia = modules.game_cyclopedia
        -- the module makes the two windows on game start: offline, the same style
        if not cyclopedia.trackerMiniWindow then
            g_ui.importStyle('/modules/game_cyclopedia/cyclopedia_widgets.otui')
            cyclopedia.trackerMiniWindow = g_ui.createWidget('BestiaryTracker', g_ui.getRootWidget())
            cyclopedia.trackerMiniWindowBosstiary = g_ui.createWidget('BestiaryTracker', g_ui.getRootWidget())
            cyclopedia.trackerMiniWindow:setTranslatedCaption('Bestiary Tracker', 'Bestiary')
            cyclopedia.trackerMiniWindowBosstiary:setTranslatedCaption('Bosstiary Tracker', 'Bosstiary')
            cyclopedia.trackerMiniWindowBosstiary:getChildById('miniwindowIcon'):setImageSource(
                '/images/icons/icon-bosstiarytracker-widget')
        end
        local window = cyclopedia.trackerMiniWindow
        assert(window, 'bestiary tracker window')
        local races = knownRaces(3)
        assert(#races == 3, 'race data')
        protocol:parseTestBuffer(trackerPacket(0, { { races[1], 1234, 25, 250, 500 }, { races[2], 600, 25, 250, 500 } }))
        local row = window.contentsPanel:getChildById(tostring(races[1]))
        assert(row, 'row')
        eq(row:getStyleName(), 'TibiaCreatureTrackerRow', 'component')
        local segments = row.progress.segments
        eq(#segments, 3, 'steps')
        eq(row.progress:getHeight(), 14, 'height 14')
        eq(segments[2]:getMarginLeft() - (segments[1]:getMarginLeft() + segments[1]:getWidth()), 1, '1 px between')
        eq(segments[2].label:getText(), '1,234', 'kills in the middle step')
        eq(segments[1].label:getText(), '', 'no number in the first')
        eq(segments[3]:getTooltip(), '1,234 / 500' .. tr(' (fully unlocked)'), 'tooltip of a step')
        local done = window.contentsPanel:getChildById(tostring(races[2]))
        eq(done.progress.segments[1]:getTooltip(), '600 / 25' .. tr(' (fully unlocked)'))
        eq(done.cooldown:isExplicitlyVisible(), false, 'no cooldown in the Bestiary')
        -- Bosstiary mode: the cooldown of the 0xBD
        local boss = modules.game_analyser.BossCooldown
        boss.cooldown = { { bossId = races[3], cooldown = os.time() + 7200, name = 'x' } }
        protocol:parseTestBuffer(trackerPacket(1, { { races[3], 3, 2, 10, 15 } }))
        local bossWindow = cyclopedia.trackerMiniWindowBosstiary
        local bossRow = bossWindow.contentsPanel:getChildById(tostring(races[3]))
        assert(bossRow, 'boss row')
        eq(bossRow.cooldown:isExplicitlyVisible(), true, 'cooldown icon')
        eq(bossRow.cooldown:getImageSource():find('icon%-cooldown%-running') ~= nil, true, 'running')
        eq(bossRow.cooldown:getTooltip(), '2h 0min', 'time left')
        boss.cooldown = { { bossId = races[3], cooldown = os.time() - 10, name = 'x' } }
        protocol:parseTestBuffer(trackerPacket(1, { { races[3], 3, 2, 10, 15 } }))
        bossRow = bossWindow.contentsPanel:getChildById(tostring(races[3]))
        eq(bossRow.cooldown:getImageSource():find('icon%-cooldown%-finished') ~= nil, true, 'finished')
        boss.cooldown = {}
        -- the context menu text
        local menuText
        local realCreate = g_ui.createWidget
        g_ui.createWidget = function(style, parent)
            local widget = realCreate(style, parent)
            if style == 'PopupMenu' then
                widget.addOption = function(_, text) menuText = text end
                widget.display = function() end
            end
            return widget
        end
        local ok = pcall(function() row:onMouseRelease(row:getPosition(), MouseRightButton) end)
        g_ui.createWidget = realCreate
        eq(menuText, tr('Stop tracking "%s"', row:getDisplayName()), 'stop tracking')
        -- capture
        window:setParent(g_ui.getRootWidget())
        window:show()
        window:open()
        window:setPosition({ x = 760, y = 60 })
        window:setHeight(120)
        bossWindow:setParent(g_ui.getRootWidget())
        bossWindow:show()
        bossWindow:open()
        bossWindow:setPosition({ x = 760, y = 190 })
        bossWindow:setHeight(80)
        boss.cooldown = { { bossId = races[3], cooldown = os.time() + 7200, name = 'x' } }
        protocol:parseTestBuffer(trackerPacket(1, { { races[3], 3, 2, 10, 15 } }))
        boss.cooldown = {}
        scheduleEvent(function() g_app.doScreenshot('wtest_minijanelas_creaturetracker.png') end, 300)
    end)

    -- Quest Log limit. The module saves its cache in /settings/questtracking.json: keep the user's file.
    local savedQuestFile = g_resources.fileExists(QUEST_FILE) and g_resources.readFileContents(QUEST_FILE) or nil
    local realName = g_game.getCharacterName
    g_game.getCharacterName = function() return 'Zz Quest Limit Test' end

    local function trackerList(missions)
        -- 0xD0 type 1: remaining slots, count, per mission u16 mission, u16 quest, quest, mission, description
        local out = b8(0xD0) .. b8(1) .. b8(0) .. b8(#missions)
        for _, id in ipairs(missions) do
            out = out .. b16(id) .. b16(7) .. bstr('Test Quest') .. bstr('Mission ' .. id) .. bstr('Text ' .. id)
        end
        return out
    end

    local ok, err = pcall(function()
        modules.game_questlog.show()
        protocol:parseTestBuffer(trackerList({ 101, 102, 103, 104, 105 }))
        -- quest line 7 with two missions: 101 (tracked) and 200 (not tracked)
        protocol:parseTestBuffer(b8(0xF1) .. b16(7) .. b8(2) ..
            b16(101) .. bstr('Mission 101') .. bstr('Text 101') ..
            b16(200) .. bstr('Mission 200') .. bstr('Text 200'))
    end)

    -- the Quest Log ignores mission clicks for 100 ms after a quest line arrives (isNavigating)
    scheduleEvent(function()
        local ui = modules.game_questlog.questLogController.ui
        local line = ui and ui.panelQuestLineSelected.ScrollAreaQuestList.questList
        local checkbox = ui and ui.panelQuestLineSelected.checkboxShowInQuestTracker
        local help = ui and ui.panelQuestLineSelected.trackLimitHelp

        test('Quest Log: no slot left disables the checkbox of an untracked mission and shows the help', function()
            assert(ok, err)
            assert(checkbox and help, 'widgets')
            local mission = line:getChildById('200')
            assert(mission, 'mission 200')
            line:focusChild(mission, MouseFocusReason)
            mission:onClick()
            eq(checkbox:isChecked(), false, 'untracked')
            eq(checkbox:isEnabled(), false, 'checkbox disabled')
            eq(help:isExplicitlyVisible(), true, 'help visible')
            eq(help:getTooltip(), tr('You are tracking the maximum number of items. Remove other items from tracking to track this item.'))
        end)

        test('Quest Log: a tracked mission keeps the checkbox enabled to untrack it', function()
            local mission = line:getChildById('101')
            line:focusChild(mission, MouseFocusReason)
            mission:onClick()
            eq(checkbox:isChecked(), true, 'tracked')
            eq(checkbox:isEnabled(), true, 'enabled')
            eq(help:isExplicitlyVisible(), false, 'help hidden')
        end)

        test('Quest Log: one slot left enables the checkbox again', function()
            local out = b8(0xD0) .. b8(1) .. b8(1) .. b8(4)
            for _, id in ipairs({ 101, 102, 103, 104 }) do
                out = out .. b16(id) .. b16(7) .. bstr('Test Quest') .. bstr('Mission ' .. id) .. bstr('Text ' .. id)
            end
            protocol:parseTestBuffer(out)
            local mission = line:getChildById('200')
            line:focusChild(mission, MouseFocusReason)
            mission:onClick()
            eq(checkbox:isEnabled(), true, 'enabled')
            eq(help:isExplicitlyVisible(), false, 'help hidden')
        end)

        -- back to the unlimited state for the screenshot of the limit
        protocol:parseTestBuffer(trackerList({ 101, 102, 103, 104, 105 }))
        local mission = line and line:getChildById('200')
        if mission then
            line:focusChild(mission, MouseFocusReason)
            mission:onClick()
        end

        -- Quest Tracker rows (questtrackerwidget.qml): updates of 0xD0 type 0, quest u16, mission u16, 3 strings
        local function trackerUpdate(questId, missionId, questName, missionName, text)
            -- 0xD0 update: mission id first, then the quest line (1406af5a0)
            protocol:parseTestBuffer(b8(0xD0) .. b8(0) .. b16(missionId) .. b16(questId) .. bstr(questName) ..
                bstr(missionName) .. bstr(text))
        end
        local function findTracker(widget)
            for _, child in ipairs(widget:getChildren()) do
                if child:getId() == 'QuestLogTracker' and child.contentsPanel and child.contentsPanel.list and
                    child.contentsPanel.list:getChildCount() > 0 then
                    return child
                end
                local found = findTracker(child)
                if found then return found end
            end
        end
        local trackerWindow
        local rowsOk, rowsErr = pcall(function()
            trackerUpdate(7, 103, 'Test Quest', 'Mission 103 (completed)', 'Text 103')
            trackerUpdate(7, 102, 'A Very Long Quest Line Name That Does Not Fit', 'Mission 102', 'Text 102')
            trackerUpdate(8, 105, 'Other Quest', 'Mission 105', 'Text 105')
            trackerWindow = findTracker(g_ui.getRootWidget())
            assert(trackerWindow, 'tracker window')
            trackerWindow:open()
        end)
        scheduleEvent(function()
            test('Quest Tracker: TibiaQuestTrackerRow with separator, colours, completed icon, elide, highlight and pin', function()
                assert(rowsOk, rowsErr)
                local list = trackerWindow.contentsPanel.list
                eq(list:getChildCount(), 5, 'rows')
                local first, second = list:getChildByIndex(1), list:getChildByIndex(2)
                eq(first:getStyleName(), 'TibiaQuestTrackerRow', 'component')
                eq(first.separatorBox:isExplicitlyVisible(), false, 'no separator on the first row')
                eq(second.separatorBox:isExplicitlyVisible(), true, 'separator from the second row')
                eq(hex(first.questRow.quest:getColor()), '#f7f7f7', 'quest WhiteCaption')
                eq(hex(first.missionRow.mission:getColor()), '#c0c0c0', 'mission Dialog')
                local done = list:getChildById('103')
                eq(done.missionRow.completedIcon:isExplicitlyVisible(), true, 'completed icon')
                eq(done.missionRow.mission:getText(), 'Mission 103', 'mission without (completed)')
                eq(hex(done.description:getColor()), '#f7f7f7', 'updated: highlighted')
                local long = list:getChildById('102').questRow.quest
                assert(long:getText():sub(-3) == '...', long:getText())
                assert(long:getTextSize().width <= long:getWidth(), 'elided text fits')
                local other = list:getChildById('105')
                eq(other.questRow.pinButton:getOpacity(), 0, 'pin hidden without the mouse')
                other.questRow.pinButton:onClick()
                eq(list:getChildIndex(other), 1, 'pinned quest line goes to the top')
                eq(other.questRow.pinButton:getOpacity(), 1, 'pinned: pin shown')
                eq(other.separatorBox:isExplicitlyVisible(), false, 'pinned row is first: no separator')
                eq(first.separatorBox:isExplicitlyVisible(), true, 'former first row has a separator now')
                other.questRow.pinButton:onClick()
                g_logger.info('LUATEST RECT tracker ' .. trackerWindow:getX() .. ' ' .. trackerWindow:getY() .. ' ' ..
                    trackerWindow:getWidth() .. ' ' .. trackerWindow:getHeight())
            end)
            -- capture: the tracker over the game screen, the update of 102 still highlighted
            if trackerWindow then
                trackerWindow:setParent(g_ui.getRootWidget())
                trackerWindow:setPosition({ x = 300, y = 60 })
                trackerWindow:setHeight(330)
                scheduleEvent(function() g_app.doScreenshot('wtest_minijanelas_questtracker.png') end, 100)
            end
        end, 200)


        scheduleEvent(function()
            g_app.doScreenshot('wtest_minijanelas_questlog_limit.png')
            modules.game_questlog.questLogController.ui:hide()
            scheduleEvent(function()
                g_app.doScreenshot('wtest_minijanelas_sidebar.png')
                -- capture: the Spell List with the second row selected
                spells:setParent(g_ui.getRootWidget())
                spells:setPosition({ x = 980, y = 60 })
                spells:setHeight(330)
                report('spell list: only the list scrolls', not spells:getChildById('miniwindowScrollBar'):isVisible())
                local second = spells:recursiveGetChildById('list'):getChildByIndex(2)
                if second then second:focus() end
                scheduleEvent(function() g_app.doScreenshot('wtest_minijanelas_spelllist.png') end, 150)
                if skillsWin then
                    skillsWin:setParent(g_ui.getRootWidget())
                    skillsWin:show()
                    skillsWin:open()
                    skillsWin:setPosition({ x = 1200, y = 60 })
                    skillsWin:setHeight(400)
                    fillSkills()
                    scheduleEvent(function() g_app.doScreenshot('wtest_minijanelas_skills.png') end, 250)
                end
                g_game.getCharacterName = realName
                if savedQuestFile then
                    g_resources.writeFileContents(QUEST_FILE, savedQuestFile)
                elseif g_resources.fileExists(QUEST_FILE) then
                    g_resources.deleteFile(QUEST_FILE)
                end
                scheduleEvent(finish, 400)
            end, 300)
        end, 600)
    end, 300)
end

function init()
    scheduleEvent(function()
        local ok, err = pcall(run, function()
            g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
            scheduleEvent(function() g_app.exit() end, 300)
        end)
        if not ok then
            failed = failed + 1
            g_logger.info('LUATEST FAIL setup ' .. tostring(err))
            g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
            scheduleEvent(function() g_app.exit() end, 300)
        end
    end, 3000)
end

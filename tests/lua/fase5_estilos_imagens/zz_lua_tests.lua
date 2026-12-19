-- Phase 5 offline tests, audit 2026-12-17, group "estilos_imagens" (items 15-9, 15-10, 15-11, 15-12 and the Phase 4
-- leftovers: unused images and particles, missing tokens). Official sources:
--   TibiaStyle.qml l.189-254, 411 (dialog and sidebar tokens), l.328-333 (COOLDOWNBAR), l.386-395 (LENSHELP, TUTORIAL)
--   qml/CooldownBar.qml (opacityOfCooldownBarIconOverlay, cooldownBarHeight, marginCooldownBar)
--   qml/TibiaRadiusedSemiTranspartentRectangle.qml (lenshelpBackgroundColor, lenshelpBorderColor)
--   qml/DawnportTutorialPopup.qml l.284, 306, 332 (caption lines); qml/ProgressWidget.qml l.112 ("green")
--   powershell -File tools\run_lua_tests.ps1 -Suite fase5_estilos_imagens
-- Each result goes to the log as "LUATEST PASS|FAIL <name>". Nothing here talks to a server.
-- Files moved out are listed in D:/OT SERVER/backup/fase5-2026-12-18/LISTA-estilos_imagens.md.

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
        error((label or 'text') .. ': "' .. part .. '" not in the text', 2)
    end
end

local function hasNot(text, part, label)
    if tostring(text):find(part, 1, true) then
        error((label or 'text') .. ': "' .. part .. '" should not be in the text', 2)
    end
end

local function rgba(color)
    return colortostring(color):lower()
end

local function read(path)
    local text = g_resources.readFileContents(path)
    truthy(text and #text > 0, path)
    return text
end

-- lines that start a definition "Name < Base" (or a root alias "&name:") in an OTUI text
local function countDefinitions(text, name)
    local count = 0
    for line in (text .. '\n'):gmatch('(.-)\r?\n') do
        if line:match('^' .. name:gsub('%-', '%%-') .. '%s*<') or line:match('^&' .. name:gsub('%-', '%%-') .. '%s*:') then
            count = count + 1
        end
    end
    return count
end

local created = {}
local function make(style, parent)
    local widget = g_ui.createWidget(style, parent or rootWidget)
    created[#created + 1] = widget
    return widget
end

local function cleanup()
    for i = #created, 1, -1 do
        local widget = created[i]
        if widget and not widget:isDestroyed() then
            widget:destroy()
        end
    end
    created = {}
end

local REMOVED_STYLES = {
    -- 10-buttons.otui
    'TextButton', 'ImageButton', 'PreviousConsoleQtButton', 'PreviousConsoleRedQtButton', 'NextConsoleQtButton',
    'NextConsoleRedQtButton', 'PreviousQtButton', 'NextQtButton', 'MiniPremiumButton',
    -- 10-labels.otui, 10-progressbars.otui
    'MenuLabel', 'ThickProgressBar', 'LifeProgressBar', 'HealthBar', 'ManaBar',
    -- 10-windows.otui
    'HeadlessWindow', 'MainWindowHigh', 'UpdaterMainWindow', 'NewStaticWindow', 'NewStaticMainWindow',
    'WindowCyclopedia', 'WindowPodium', 'WindowPanel', 'TransparentWindow', 'RulesWindow',
    -- 20-tabbars.otui, 20-tables.otui (moved out), 20-popupmenus.otui
    'TabBarVertical', 'TabBarVerticalPanel', 'TabBarVerticalButton',
    'Table', 'TableData', 'TableRow', 'TableColumn', 'TableHeaderRow', 'TableHeaderColumn', 'SortableTableHeaderColumn',
    'PopupMenuSeparator', 'PopupScrollMenu', 'PopupScrollMenuButton', 'PopupScrollMenuSeparator',
    -- global_alias_test.otui (moved out)
    'TestGlobalStyle', 'DerivedPanel',
}

-- still used: by name, as a base, by a name built in Lua (<style>Button, <style>Panel...), by custom.css or by a suite
local KEPT_STYLES = {
    'Button', 'TabButton', 'AddButton', 'QtButton', 'NextButton', 'PreviousButton',
    'Label', 'FlatLabel', 'GameLabel', 'ProgressBar', 'ProgressRect',
    'Window', 'MainWindow', 'WindowHigh', 'StaticWindow', 'StaticMainWindow', 'NewWindow', 'NewMainWindow',
    'NewHeadlessWindow', 'ActionAssignWindow',
    'MoveableTabBar', 'MoveableTabBarPanel', 'MoveableTabBarButton', 'TabBar', 'TabBarPanel', 'TabBarButton',
    'TabBarQtVertical', 'TabBarQtVerticalPanel', 'TabBarQtVerticalButton',
    'PopupMenu', 'PopupMenuButton', 'PopupMenuShortcutLabel', 'PopupMenuCheckBox', 'PopupScrollMenuShortcutLabel',
    'GameMenu', 'GameMenuButton', 'GameMenuShortcutLabel', 'StatusBarMenu', 'StatusBarMenuButton',
    'StatusBarMenuCheckBox', 'TibiaContextMenuSeparator',
    'StatsBarDarkBackground', 'StatsBarNoBackground', 'StatsHorizontalBarGrade', 'StatsVerticalLeftBarGrade',
    'StatsBarUp', 'InvManaBar',
}

local MOVED_FILES = {
    '/styles/20-tables.otui', '/styles/global_alias_test.otui',
    '/particles/background_particles.otps', '/particles/background_particles2.otps',
    '/images/inventory/purse.png', '/images/ui/topstats_button_panel.png',
    '/images/game/analyzer/bossButton.png', '/images/game/analyzer/damageButton.png',
    '/images/game/analyzer/dropButton.png', '/images/game/analyzer/huntingButton.png',
    '/images/game/analyzer/impactButton.png', '/images/game/analyzer/lootButton.png',
    '/images/game/analyzer/miscButton.png', '/images/game/analyzer/partyButton.png',
    '/images/game/analyzer/supplyButton.png', '/images/game/analyzer/xpButton.png',
    '/images/ui/console_direction_button.png', '/images/ui/regular_direction_button.png',
    '/images/ui/miniStoreIcon.png', '/images/ui/window_headless.png', '/images/ui/progress.png',
    '/images/ui/scrollbar.png', '/images/ui/spinbox.png', '/images/ui/textedit.png',
    '/images/ui/character/helmet.png', '/images/ui/test/button-darkgrey-up.png',
    '/images/ui/miniwindow/button-verydarkgrey-up.png', '/images/ui/button-unjustpoints-up.png',
}

-- images reached only through a name built in Lua or an icon button "source" (+ -up/-down): they must stay
local KEPT_IMAGES = {
    '/images/ui/button-store-storexp-up.png', '/images/ui/button-store-storexp-down.png',     -- game_skills source:
    '/images/ui/rarity_frames-34.png', '/images/ui/containerslot-coloredges-34.png',         -- gamelib/items.lua .. "-34"
    '/images/ui/unjustified-points-bar-texture-green.png',                                    -- uitibiaunjustifiedpoints.lua
    '/images/ui/unjustified-points-bar-texture-yellow.png',
    '/images/ui/unjustified-points-bar-texture-red.png',
    '/images/ui/spells/icon-magicalarchive-combatstats.png',                                  -- magicalArchives.lua
    '/images/ui/spells/icon-magicalarchive-additionalinfo.png',
    '/images/ui/spells/icon-magicalarchive-runeinfo.png',
    '/images/ui/buttons/button-verydarkgrey-up.png', '/images/ui/buttons/button-blue-up.png', -- uiminiwindow.lua
    '/images/ui/console-buttonmessages-up.png', '/images/ui/container-browse-left-up.png',
    '/images/ui/slider-buttonleft-up.png', '/images/ui/miniwindow/min-button-small-up.png',
    '/images/ui/character/offhand.png',                                                       -- game_htmlsample
    '/images/ui/window-high.png',                                                             -- WindowHigh
    '/particles/particle2.png',                                                               -- creature-particles
}

local function run()
    -- 15-9 dead styles ----------------------------------------------------------------------------------------
    test('15-9: the removed old styles are no longer registered', function()
        for _, name in ipairs(REMOVED_STYLES) do
            eq(g_ui.getStyle(name), nil, name)
        end
    end)

    test('15-9: the styles still in use are kept', function()
        for _, name in ipairs(KEPT_STYLES) do
            truthy(g_ui.getStyle(name), name)
        end
    end)

    test('15-9: no remaining style file inherits from or creates a removed style', function()
        local files = g_resources.listDirectoryFiles('/styles/', true, false, true)
        for _, file in ipairs(files) do
            if file:match('%.otui$') then
                local text = g_resources.readFileContents(file) or ''
                for _, name in ipairs(REMOVED_STYLES) do
                    for line in (text .. '\n'):gmatch('(.-)\r?\n') do
                        local code = line:gsub('//.*$', '')
                        if code:match('<%s*' .. name .. '%s*$') or code:match('^%s+' .. name .. '%s*$') then
                            error(file .. ' still uses ' .. name)
                        end
                    end
                end
            end
        end
    end)

    test('15-9: context menus still build their rows from <style>Button / ShortcutLabel / CheckBox', function()
        local menu = make('GameMenu')
        menu:addOption('Look', function() end, 'Shift+Click')
        menu:addSeparator()
        local rows = menu:getChildren()
        eq(rows[1]:getStyleName(), 'GameMenuButton', 'option row')
        local shortcut
        for _, child in ipairs(rows[1]:getChildren()) do
            if child:getStyleName() == 'GameMenuShortcutLabel' then
                shortcut = child
            end
        end
        truthy(shortcut, 'GameMenuShortcutLabel row part')
        eq(rows[2]:getStyleName(), 'TibiaContextMenuSeparator', 'separator (not PopupMenuSeparator)')
        menu:addText('Info')
        eq(menu:getLastChild():getStyleName(), 'PopupScrollMenuShortcutLabel', 'addText row')
        local bar = make('StatusBarMenu')
        bar:addCheckBox('Show', true, function() end)
        eq(bar:getChildren()[1]:getStyleName(), 'StatusBarMenuCheckBox', 'status bar check row')
        local plain = make('PopupMenu')
        plain:addOption('Copy', function() end)
        eq(plain:getChildren()[1]:getStyleName(), 'PopupMenuButton', 'plain menu row')
    end)

    test('15-9: combo boxes find their list styles without PopupScrollMenu', function()
        local combo = make('ComboBox')
        for i = 1, 3 do
            combo:addOption('Option ' .. i)
        end
        truthy(combo:getPopupContentHeight() > 0, 'list height from the item style')
        truthy(g_ui.getStyle('TibiaComboBoxPopupScrollMenu'), 'scroll list style of the component')
        truthy(g_ui.getStyle('ComboBoxPopupScrollMenu'), 'scroll list style of ComboBox')
    end)

    -- 15-10 statsbar duplicates -------------------------------------------------------------------------------
    test('15-10: each statsbar style is defined once in 30-statsbar.otui', function()
        local text = read('/styles/30-statsbar.otui')
        for _, name in ipairs({ 'StatsBarDarkBackground', 'StatsBarNoBackground', 'StatsHorizontalBarGrade',
            'StatsVerticalLeftBarGrade', 'StatsBarUp', 'InvManaBar' }) do
            eq(countDefinitions(text, name), 1, name)
        end
    end)

    test('15-10: StatsBarUp keeps the copy that was in force (text in $progressbar-text)', function()
        local bar = make('StatsBarUp')
        local text = bar:getChildById('text')
        truthy(text, 'text label')
        eq(rgba(text:getColor()):sub(1, 7), '#ffffff', 'text colour')
        truthy(bar:getChildById('bar'), 'fill')
        truthy(bar:getChildById('horizontalGrade'), 'grade')
    end)

    -- 15-11 tokens and variables -----------------------------------------------------------------------------
    test('15-11: the duplicated tokens are defined once with the official values', function()
        local text = read('/styles/0-tokens.otui')
        local expected = { ['dialog-header-line-height'] = '17', ['dialog-frame-width'] = '4',
            ['dialog-margin-border'] = '16', ['sidebar-width'] = '176', ['widget-border-width'] = '4' }
        for name, value in pairs(expected) do
            eq(countDefinitions(text, name), 1, name)
            has(text, '&' .. name .. ': ' .. value, name .. ' value')
        end
    end)

    test('15-11: 0-vars.otui keeps only the five variables still read', function()
        local text = read('/styles/0-vars.otui')
        local count = 0
        for _ in text:gmatch('\n?&[%w%-]+%s*:') do
            count = count + 1
        end
        eq(count, 5, 'variables')
        for _, name in ipairs({ 'var-font', 'var-text-color', 'var-text-color-disabled', 'var-cip-font-new',
            'var-cip-font-wheel' }) do
            eq(countDefinitions(text, name), 1, name)
        end
        local label = make('Label')
        eq(rgba(label:getColor()):sub(1, 7), '#dfdfdf', 'Label colour from $var-text-color')
        eq(label:getFont(), 'verdana-11px-antialised', 'Label font from $var-font')
    end)

    test('15-11: global_alias_test.otui is no longer loaded and nobody needs it', function()
        eq(g_resources.fileExists('/styles/global_alias_test.otui'), false, 'file')
        eq(g_ui.getStyle('TestGlobalStyle'), nil, 'TestGlobalStyle')
        eq(g_ui.getStyle('DerivedPanel'), nil, 'DerivedPanel')
    end)

    -- 15-12 and Phase 4 leftovers: files moved out -----------------------------------------------------------
    test('15-12: the unused images, styles and particles are out of data/', function()
        for _, path in ipairs(MOVED_FILES) do
            eq(g_resources.fileExists(path), false, path)
        end
    end)

    test('15-12: images reached through built names stay', function()
        for _, path in ipairs(KEPT_IMAGES) do
            truthy(g_resources.fileExists(path), path)
        end
    end)

    test('15-12: the remaining old style files only point at images that exist', function()
        for _, file in ipairs({ '10-buttons', '10-labels', '10-progressbars', '10-windows', '20-tabbars',
            '20-popupmenus', '30-statsbar' }) do
            local text = read('/styles/' .. file .. '.otui')
            for source in text:gmatch('image%-source:%s*(/[%w_%-/%.]+)') do
                local path = source:match('%.png$') and source or (source .. '.png')
                truthy(g_resources.fileExists(path), file .. ': ' .. source)
            end
        end
    end)

    test('15-12: the login background particles are gone, the cooldown and creature ones stay', function()
        local types = g_particles.getEffectsTypes() or {}
        eq(types['background-effect'], nil, 'background-effect')
        eq(types['background2-effect'], nil, 'background2-effect')
        truthy(types['groupcooldown-effect'], 'groupcooldown-effect (cooldown.otui)')
        truthy(types['creature-effect'], 'creature-effect')
    end)

    -- Phase 4 leftovers: tokens -------------------------------------------------------------------------------
    test('tokens: new tokens carry the values the screens used before', function()
        local text = read('/styles/0-tokens.otui')
        local expected = {
            ['margin-cooldown-bar'] = '3', ['cooldown-bar-height'] = '24',
            ['cooldown-bar-icon-overlay-opacity'] = '0.7',
            ['lenshelp-background'] = '#00000080', ['lenshelp-border'] = '#808080',
            ['tutorial-background'] = '#00A000AA',
            ['dawnport-caption-line'] = '#646464', ['dawnport-caption-line-right'] = '#767676',
            ['progress-widget-bar'] = '#008000',
        }
        for name, value in pairs(expected) do
            eq(countDefinitions(text, name), 1, name)
            has(text, '&' .. name .. ': ' .. value, name .. ' value')
        end
    end)

    test('tokens: the screens use the tokens instead of the literals', function()
        local cooldown = read('/game_cooldown/cooldown.otui')
        has(cooldown, 'opacity: $cooldown-bar-icon-overlay-opacity', 'cooldown shade')
        has(cooldown, 'margin-left: $margin-cooldown-bar', 'cooldown spacing')
        has(cooldown, 'height: $cooldown-bar-height', 'cooldown height')
        hasNot(cooldown, 'opacity: 0.7', 'cooldown literal opacity')
        local lens = read('/game_lenshelp/lenshelp.otui')
        has(lens, 'background-color: $lenshelp-background', 'lens help background')
        has(lens, 'border-color: $lenshelp-border', 'lens help border')
        hasNot(lens, '#00000080', 'lens help literal')
        local hint = read('/game_tutorial/template/tutorial_styles.otui')
        has(hint, 'background-color: $tutorial-background', 'tutorial background')
        has(hint, 'border-color: $lenshelp-border', 'tutorial border')
        hasNot(hint, '#00A000AA', 'tutorial literal')
        local popup = read('/game_tutorial/template/dawnport_popup.otui')
        hasNot(popup, 'background-color: #646464', 'dawnport line literal')
        hasNot(popup, 'background-color: #767676', 'dawnport right line literal')
        local xp = read('/game_analyser/styles/xp.otui')
        has(xp, 'fill-color: $progress-widget-bar', 'XP Analyser bar')
        hasNot(xp, 'fill-color: #008000', 'XP Analyser literal')
    end)

    test('tokens: the cooldown overlay still shades the icon at 0.7 over 20 px', function()
        truthy(g_ui.getStyle('CooldownBarOverlay'), 'game_cooldown loaded its styles')
        local overlay = make('CooldownBarOverlay')
        overlay:setSize({ width = 22, height = 24 })
        local shade = overlay:getChildById('shade')
        truthy(shade, 'shade')
        truthy(math.abs(shade:getOpacity() - 0.7) < 0.001, 'opacity ' .. tostring(shade:getOpacity()))
        eq(shade:getWidth(), 20, 'shade width')
    end)

    test('tokens: the lens help and tutorial boxes keep their colours', function()
        if not g_ui.getStyle('LenshelpBox') then
            g_ui.importStyle('/game_lenshelp/lenshelp')
        end
        local lens = make('LenshelpBox')
        eq(rgba(lens:getBackgroundColor()), '#00000080', 'lens help background')
        eq(rgba(lens:getBorderTopColor()):sub(1, 7), '#808080', 'lens help border')
        eq(lens:getBorderTopWidth(), 2, 'lens help border width')
        if not g_ui.getStyle('TutorialHintBox') then
            g_ui.importStyle('/game_tutorial/template/tutorial_styles')
        end
        local hint = make('TutorialHintBox')
        eq(rgba(hint:getBackgroundColor()), '#00a000aa', 'tutorial background')
        eq(rgba(hint:getBorderTopColor()):sub(1, 7), '#808080', 'tutorial border')
        eq(hint:getBorderTopWidth(), 2, 'tutorial border width')
    end)
end

function init()
    scheduleEvent(function()
        local ok, err = pcall(run)
        if not ok then
            failed = failed + 1
            g_logger.info('LUATEST FAIL setup ' .. tostring(err))
        end
        pcall(cleanup)
        g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
        scheduleEvent(function() g_app.exit() end, 300)
    end, 2500)
end

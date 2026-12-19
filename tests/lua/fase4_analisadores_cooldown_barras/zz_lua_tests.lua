-- Phase 4 (audit 2026-12-17), group analisadores_cooldown_barras. No server needed.
--   12-6   cooldown bar as CooldownBar.qml (TibiaStyle.qml COOLDOWNBAR, rcc skin/classic/button-textured-up.png)
--   13-19  Analytics Selector as AnalyticsSelectorWidget.qml (TibiaButton with text, Premium rule)
--   13-20  title huntinganalyser_caption = "Hunt Analyser" (client.en.qm)
--   15-4/15-18 TibiaText and tokens in spell list, action button, hotkeys and analysers
--   powershell -File tools\run_lua_tests.ps1 -Suite fase4_analisadores_cooldown_barras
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
local function near(a, b, tolerance, label)
    if math.abs(a - b) > tolerance then
        error((label or 'value') .. ': expected ' .. tostring(b) .. ' +-' .. tolerance .. ', got ' .. tostring(a), 2)
    end
end
local function color(c) return colortostring(c):sub(1, 7):lower() end
local function has(text, part, label)
    if not tostring(text):find(part, 1, true) then error((label or 'value') .. ': "' .. tostring(text) .. '" without "' .. part .. '"', 2) end
end

local steps = {}
local function step(fn) steps[#steps + 1] = fn end

-- TibiaStyle.qml textColors and palette
local DIALOG, DEFAULT, WHITE1 = '#c0c0c0', '#f4f4f4', '#ffffff'

-- 12-6: cooldown bar
step(function()
    local cd = modules.game_cooldown
    local panel = cd and cd.contentsPanel
    test('12-6 group icon: button-textured-up frame, icon + 2 by icon + 4 (CooldownBar.qml)', function()
        assert(panel, 'game_cooldown not loaded')
        local icon = panel:getChildById('groupIconAttack')
        eq(icon:getWidth(), 22, 'width'); eq(icon:getHeight(), 24, 'height (cooldownBarHeight)')
        has(icon:getImageSource(), 'button-textured-up', 'frame')
        eq(icon:getImageBorderLeft(), 1, 'border')
        local rect = icon:getIconRect()
        eq(rect.x, 1, 'icon x'); eq(rect.y, 1, 'icon y'); eq(rect.width, 20, 'icon w'); eq(rect.height, 20, 'icon h')
        local clip = panel:getChildById('groupIconHealing'):getIconClip()
        eq(clip.x, 20, 'healing clip')
    end)
    test('12-6 spacing marginCooldownBar 3 and the separator of cooldownBarHeight, rotated', function()
        -- measured on the screen, not on the margin: 3 px between the icons (a step of 22 + 3)
        panel:getLayout():update()
        local function id(name) return panel:getChildById(name) end
        eq(id('groupIconHealing'):getX() - id('groupIconAttack'):getX(), 25, 'group step')
        eq(id('groupIconVirtue'):getX() - id('groupIconBurstsOfNature'):getX(), 25, 'last group step')
        local separator = id('separator')
        eq(separator:getHeight(), 24, 'separator height'); eq(separator:getRotation(), 180, 'rotation 180')
        local virtue = id('groupIconVirtue')
        eq(separator:getX() - (virtue:getX() + virtue:getWidth()), 3, 'gap before the separator')
        eq(id('cooldownPanel'):getX() - (separator:getX() + separator:getWidth()), 3, 'gap before the spells')
    end)
    test('12-6 overlay: black shade 0.7 over the icon, bar of 2 px black with the white fill', function()
        local overlay = panel:getChildById('progressRectAttack')
        local shade = overlay:getChildById('shade')
        near(shade:getOpacity(), 0.7, 0.001, 'opacityOfCooldownBarIconOverlay')
        eq(color(shade:getBackgroundColor()), '#000000', 'shade colour')
        eq(shade:getWidth(), 20, 'shade w'); eq(shade:getHeight(), 20, 'shade h')
        local background = overlay:getChildById('barBackground')
        eq(background:getHeight(), 2, 'bar height (24 - 1 - 20 - 1)')
        eq(color(background:getBackgroundColor()), '#000000', 'bar background')
        eq(color(background:getChildById('barFill'):getBackgroundColor()), '#ffffff', 'bar fill')
        eq(overlay:getTooltip(), tr('Attack'), 'tooltip')
    end)
    test('12-6 group cooldown follows the clock: full, half, then shaded again', function()
        local overlay = panel:getChildById('progressRectAttack')
        local icon = panel:getChildById('groupIconAttack')
        local fill = overlay:getChildById('barBackground'):getChildById('barFill')
        local shade = overlay:getChildById('shade')
        eq(shade:isExplicitlyVisible(), true, 'shaded without cooldown')
        local start = g_clock.millis()
        cd.onSpellGroupCooldown(1, 2000)
        eq(icon:isOn(), true, 'on'); eq(shade:isExplicitlyVisible(), false, 'no shade on cooldown')
        eq(fill:getWidth(), 20, 'full bar')
        eq(cd.isGroupCooldownIconActive(1), true, 'active')
        cd.updateCooldowns(start + 1000)
        near(fill:getWidth(), 10, 1, 'half bar after half the time')
        cd.updateCooldowns(start + 2100)
        eq(fill:getWidth(), 0, 'empty'); eq(shade:isExplicitlyVisible(), true, 'shaded again')
        eq(icon:isOn(), false, 'off'); eq(cd.groupCooldown[1], nil, 'state cleared')
    end)
    test('12-6 a cooldown that comes with the bar hidden is kept and shown when it comes back', function()
        local window = cd.cooldownWindow
        local wasVisible = window:isExplicitlyVisible()
        cd.setSpellGroupCooldownsVisible(false)
        local start = g_clock.millis()
        cd.onSpellGroupCooldown(2, 4000)
        eq(cd.isGroupCooldownIconActive(2), true, 'state recorded while hidden')
        cd.setSpellGroupCooldownsVisible(true)
        local overlay = panel:getChildById('progressRectHealing')
        eq(overlay:getChildById('shade'):isExplicitlyVisible(), false, 'shown on cooldown')
        cd.updateCooldowns(start + 3000)
        near(overlay:getChildById('barBackground'):getChildById('barFill'):getWidth(), 5, 1, 'a quarter left')
        cd.updateCooldowns(start + 5000)
        eq(cd.isGroupCooldownIconActive(2), false, 'ended')
        cd.setSpellGroupCooldownsVisible(wasVisible)
    end)
    test('12-6 a single spell only shows while its cooldown lasts, with the official tooltip', function()
        local spellName, info = next(SpellInfo['Default'])
        local _, _, name = Spells.getSpellByIcon(info.id)
        assert(name, 'spell ' .. tostring(spellName))
        local start = g_clock.millis()
        cd.onSpellCooldown(info.id, 1500)
        local icon = cd.cooldownPanel:getChildById(info.id)
        assert(icon, 'spell icon')
        eq(icon:getStyleName(), 'SpellIcon', 'component'); eq(icon:getHeight(), 24, 'height')
        local overlay = icon:getChildById(info.id)
        eq(overlay:getTooltip(), tr('%s (%s sec. cooldown)', name, info.exhaustion / 1000), 'spellcooldown_individual_spell')
        eq(cd.isCooldownIconActive(info.id), true, 'active')
        cd.updateCooldowns(start + 1600)
        eq(cd.cooldownPanel:getChildById(info.id), nil, 'removed at the end')
        eq(cd.isCooldownIconActive(info.id), false, 'ended')
    end)
end)

-- 13-19 and 13-20: Analytics Selector and Hunt Analyser
step(function()
    local analyser = modules.game_analyser
    local window = analyser.analyserMiniWindow
    local TEXTS = {
        huntingButton = 'Hunting Session Analyser', lootButton = 'Loot Analyser', supplyButton = 'Supply Analyser',
        impactButton = 'Impact Analyser', damageButton = 'Damage Input Analyser', xpButton = 'XP Analyser',
        dropButton = 'Drop Tracker', partyButton = 'Party Hunt Analyser', bossButton = 'Boss Cooldowns'
    }
    test('13-19 nine TibiaButton with the cyclopedia_open_* texts', function()
        assert(window, 'analyser window')
        for id, text in pairs(TEXTS) do
            local button = window:recursiveGetChildById(id)
            assert(button, id)
            eq(button:getStyleName(), 'AnalyticsSelectorButton', id .. ' component')
            eq(button:getText(), tr(text), id .. ' text')
            has(button:getImageSource(), 'button-grey-up', id .. ' grey')
            eq(button:getHeight(), 20, id .. ' buttonHeightDefault')
        end
        -- measured on the screen: buttons of 20 with marginNarrow (2) between them, a step of 22
        local hunting = window:recursiveGetChildById('huntingButton')
        hunting:getParent():getLayout():update()
        local loot = window:recursiveGetChildById('lootButton')
        local boss = window:recursiveGetChildById('bossButton')
        local party = window:recursiveGetChildById('partyButton')
        eq(loot:getY() - hunting:getY(), 22, 'step hunting -> loot')
        eq(boss:getY() - party:getY(), 22, 'step party -> boss')
    end)
    test('13-19 checked while the analyser is open: the down image', function()
        local button = window:recursiveGetChildById('lootButton')
        local was = button:isOn()
        button:setOn(true)
        has(button:getImageSource(), 'button-grey-down', 'checked')
        button:setOn(false)
        has(button:getImageSource(), 'button-grey-up', 'unchecked')
        button:setOn(was)
    end)
    test('13-19 without Premium: blue button with the image and the premium tooltip, it does not open', function()
        local normal = window:recursiveGetChildById('huntingButton')
        local premium = window:recursiveGetChildById('huntingPremiumButton')
        analyser.updatePremiumState(false)
        eq(normal:isExplicitlyVisible(), false, 'text button hidden')
        eq(premium:isExplicitlyVisible(), true, 'premium button shown')
        has(premium:getImageSource(), 'button-blue-up', 'blue')
        eq(premium:getText(), '', 'no text')
        eq(premium:getTooltip(), tr('The Hunting Session Analyser is available for players with a Premium account. Premium time can be obtained from the Store.'), 'cyclopedia_hunting_analyser_premium_only')
        eq(premium:getY(), normal:getY(), 'same place')
        local hunting = analyser.openedWindows['huntingButton']
        local wasOpen = hunting:isVisible()
        if not wasOpen then
            analyser.toggleAnalysers('huntingButton')
            eq(hunting:isVisible(), false, 'does not open without Premium')
        end
        analyser.updatePremiumState(true)
        eq(normal:isExplicitlyVisible(), true, 'text button back')
        eq(premium:isExplicitlyVisible(), false, 'premium button hidden')
        analyser.updatePremiumState()
    end)
    test('13-19 premium image is the rcc file cyclopedia-hunting-session-premium', function()
        eq(g_resources.fileExists('/modules/game_analyser/images/cyclopedia-hunting-session-premium.png'), true, 'file')
    end)
    test('13-19 selector height: 9 buttons, 8 x marginNarrow, no scroll', function()
        eq(analyser.SELECTOR_HEIGHT, 229, 'height')
        eq(window:getMaximumHeight(), 229, 'max height')
    end)
    test('13-20 Hunt Analyser title (huntinganalyser_caption)', function()
        local hunting = analyser.openedWindows['huntingButton']
        eq(hunting.captionText, tr('Hunt Analyser'), 'caption')
        eq(hunting:getText(), tr('Hunt Analyser'), 'text')
    end)
    test('15-18 XP Analyser bar: TibiaSlimProgressBarTransparent with the Qt green', function()
        local xp = analyser.openedWindows['xpButton']
        local bar = xp:recursiveGetChildById('percent')
        eq(bar:getStyleName(), 'TibiaSlimProgressBarTransparent', 'component')
    end)
end)

-- 15-4/15-18: TibiaText and tokens
step(function()
    test('15-4 Spell List detail: captions Dialog, values Default, Verdana 11 bold', function()
        g_modules.ensureModuleLoaded('game_spelllist')
        local window = modules.game_spelllist.spelllistWindow
        local info = window:recursiveGetChildById('info')
        local row = info:getChildById('vocation')
        local caption, value = row:getChildById('caption'), row:getChildById('value')
        eq(caption:getStyleName(), 'TibiaText', 'caption component'); eq(color(caption:getColor()), DIALOG, 'caption')
        eq(value:getStyleName(), 'TibiaTextDefault', 'value component'); eq(color(value:getColor()), DEFAULT, 'value')
        eq(value:isPhantom(), false, 'value keeps its tooltip')
        eq(caption:getFont(), 'Verdana Bold-11px', 'font')
        local name = info:getChildById('name')
        eq(name:getStyleName(), 'TibiaTextDefault', 'name'); eq(color(name:getColor()), DEFAULT, 'name colour')
        local value2 = info:getChildById('formula'):getChildById('value2')
        eq(color(value2:getColor()), DEFAULT, 'second formula line')
    end)
    test('15-4 action button texts: TibiaText in ActionButtonOverlay colour and font', function()
        g_modules.ensureModuleLoaded('game_actionbar')
        local button = g_ui.createWidget('ActionButton', rootWidget)
        local ok, err = pcall(function()
            for _, label in ipairs({ button:getChildById('hotkeyLabel'), button:getChildById('parameterText'),
                button:getChildById('item'):getChildById('text') }) do
                eq(label:getStyleName(), 'TibiaText', label:getId() .. ' component')
                eq(color(label:getColor()), WHITE1, label:getId() .. ' colour')
                eq(label:isPhantom(), true, label:getId() .. ' phantom')
            end
        end)
        button:destroy()
        if not ok then error(err) end
    end)
    test('15-4 hotkeys manager: TibiaText labels and a selection lighter than the light list', function()
        local window = g_ui.loadUI('/modules/game_hotkeys/hotkeys_manager', rootWidget)
        local ok, err = pcall(function()
            for _, id in ipairs({ 'currentHotkeysLabel', 'hotKeyActionLabel', 'hotKeyTextLabel' }) do
                local label = window:getChildById(id)
                eq(label:getStyleName(), 'TibiaText', id); eq(color(label:getColor()), DIALOG, id .. ' colour')
            end
            local style = g_ui.getStyle('HotkeyListLabel')
            local focus = style and style['$focus']
            assert(focus, 'focus state')
            -- $list-selection-overlay: a white veil (the opaque #585858 would be darker than the TextList)
            has(tostring(focus['background-color']):lower(), 'ffffff22', 'list-selection-overlay')
        end)
        window:destroy()
        if not ok then error(err) end
    end)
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

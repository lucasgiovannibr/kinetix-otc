-- Phase 4 offline tests, audit 2026-12-17 group "jogador_status": items 03-12, 03-13 (Blessings, qml/BlessingsDialog.qml),
-- 03-17 (Inspect, qml/InspectObjectDialog.qml / InspectPlayerDialog.qml), 03-21 (Skills, qml/SkillWidgetEntry.qml and
-- client.en.qm stamina_left_* / xp_gain_*) and the 15-4/15-18 migration of Blessings, Inspect, Skills, Health Info and
-- the death window to TibiaText and the tokens.
--   powershell -File tools\run_lua_tests.ps1 -Suite fase4_jogador_status
-- Each result goes to the log as "LUATEST PASS|FAIL|SKIP <name>". Nothing here talks to a real server.

local passed, failed, skipped = 0, 0, 0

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

-- Phase 5 translated these texts: a widget made at module load keeps the locale of the user (pt) even after the
-- suite turns to en, so the official English text or its pt entry both pass
local function ptText(english, norm)
    norm = norm or function(s) return s end
    local pt = modules.client_locales.getInstalledLocales().pt
    if not pt or english == nil then return nil end
    local direct = pt.translation[english]
    if direct then return norm(direct) end
    for key, value in pairs(pt.translation) do
        if type(value) == 'string' and norm(key) == english then return norm(value) end
    end
end
local function eqText(actual, english, label, norm)
    if actual == english or (actual ~= nil and actual == ptText(english, norm)) then return end
    error((label or 'value') .. ': expected ' .. tostring(english) .. ' (or its pt entry), got ' .. tostring(actual), 2)
end

local function has(text, part, label)
    if not tostring(text or ''):find(part, 1, true) then
        error((label or 'text') .. ': "' .. tostring(part) .. '" not in "' .. tostring(text) .. '"', 2)
    end
end

local function hex(color)
    return string.format('#%02x%02x%02x', color.r, color.g, color.b)
end

local steps = {}
local function test(name, fn)
    steps[#steps + 1] = { name = name, fn = fn }
end

local realGetLocalPlayer, realRequestBless
local premium, blessings = false, 0
local storeTime, dailyTime = 3600, 0

local function fakePlayer()
    return {
        isPremium = function() return premium end,
        getBlessings = function() return blessings end,
        getId = function() return 1 end,
        getStoreExpBoostTime = function() return storeTime end,
        getDailyExpBoostTime = function() return dailyTime end,
        getStamina = function() return 2460 end
    }
end

--------------------------------------------------------------------------- Blessings (03-12, 03-13)

local blessing

-- 0x9B as Canary sends it: the 8 blessings in bit order (Twist of Fate first), then the penalty fields
local function blessData(over)
    local data = {
        totalBless = 8,
        blesses = {
            { blessBitwise = Blessings.TwistOfFate, playerBlessCount = 0, store = 0 },
            { blessBitwise = Blessings.WisdomOfSolitude, playerBlessCount = 2, store = 1 },
            { blessBitwise = Blessings.SparkOfPhoenix, playerBlessCount = 1, store = 0 },
            { blessBitwise = Blessings.FireOfSuns, playerBlessCount = 0, store = 0 },
            { blessBitwise = Blessings.SpiritualShielding, playerBlessCount = 3, store = 3 },
            { blessBitwise = Blessings.EmbraceOfTibia, playerBlessCount = 1, store = 0 },
            { blessBitwise = Blessings.HeartOfMountain, playerBlessCount = 0, store = 0 },
            { blessBitwise = Blessings.BloodOfMountain, playerBlessCount = 1, store = 1 },
        },
        premium = 1, promotion = 30, pvpMinXpLoss = 54, pvpMaxXpLoss = 66, pveExpLoss = 54,
        equipPvpLoss = 0, equipPveLoss = 0, skull = 0, aol = 0, logs = {}
    }
    for k, v in pairs(over or {}) do
        data[k] = v
    end
    return data
end

local function blessWindow()
    return blessing.getWindow()
end

local function blessingTests()
    test('Blessings: window 615 wide, official captions, TibiaButton History/Close', function()
        blessing.show()
        local w = blessWindow()
        assert(w, 'window')
        eq(w:getWidth(), 615, 'width (BlessingsDialog.qml)')
        eq(w.record.title:getText(), tr('Record of Blessings'), 'inventory header')
        eq(w.promotion.title:getText(), tr('Promotion and Premium Status'), 'promotion header')
        eq(w.penalty.title:getText(), tr('Effect on Death Penalty'), 'death penalty header')
        eq(w.record:getStyleName(), 'TibiaFrame2PixelUpFilledWithCaption', 'frame component')
        eq(w.historyButton:getStyleName(), 'TibiaButton', 'History button component')
        eq(w.closeButton:getText(), tr('Close'), 'Close')
        eq(w.historyButton:getText(), tr('History'), 'History')
        eq(w.closeButton:getWidth(), 43, 'buttonWidthDefault')
    end)

    test('Blessings: entries 66x88, rcc icon frames, dither and Store button without charges', function()
        premium = true
        blessing.onUpdateBlessDialog(blessData())
        local entries = blessWindow().record.entries:getChildren()
        eq(#entries, 8, 'entries')
        local twist, wisdom = entries[1], entries[2]
        eq(twist:getWidth(), 66, 'entry width')
        eq(twist:getHeight(), 88, 'entry height')
        eq(twist.slot:getWidth(), 66, 'slot 66')
        eq(twist.slot:getStyleName(), 'TibiaFrame1PixelDownBackdrop', 'backdrop-dark-grey + TibiaFrame1PixelDown')
        has(twist.slot.icon:getImageSource(), 'blessings-icons', 'rcc blessings-icons.png')
        local clip = twist.slot.icon:getImageClip()
        eq(clip.x, 8 * 64, 'Twist of Fate is frame 8 (crossed swords)')
        eq(clip.width, 64, 'frame 64')
        eq(wisdom.slot.icon:getImageClip().x, 3 * 64, 'Wisdom of Solitude is frame 3')
        eq(entries[6].slot.icon:getImageClip().x, 1 * 64, 'Embrace of Tibia is frame 1')
        -- no charges: dither over the icon and the Store button in place of the charges
        eq(twist.slot.dither:isExplicitlyVisible(), true, 'dither without charges')
        eq(twist.store:isExplicitlyVisible(), true, 'Store button without charges')
        eq(twist.count:isExplicitlyVisible(), false, 'no charges box')
        eq(twist.store:getStyleName(), 'TibiaIconButton', 'Store button component')
        has(twist.store:getImageSource(), 'button-store-small-up', 'rcc button-store-small-up')
        eq(twist.store:getWidth(), 66, 'Store button 66x20')
        eq(twist.slot:getTooltip(), 'Twist of Fate', 'blessing name tooltip')
        -- with charges: "%1 (%2)" and blessings_dialog_charges_tooltip
        eq(wisdom.slot.dither:isExplicitlyVisible(), false, 'no dither with charges')
        eq(wisdom.store:isExplicitlyVisible(), false, 'no Store button with charges')
        eq(wisdom.count:getStyleName(), 'TibiaCurrencyView', 'charges component')
        eq(wisdom.count:getText(), '2 (1)', 'blessings_dialog_charges_value')
        eq(wisdom.count:getTooltip(), tr('You own this blessing %d x. %d of them have been bought in the Store.', 2, 1),
            'blessings_dialog_charges_tooltip')
    end)

    test('Blessings: Store button pressed image', function()
        local store = blessWindow().record.entries:getChildren()[1].store
        -- the press is simulated (there is no setPressed binding): UIIconButton reads isPressed()
        store.isPressed = function() return true end
        store:updateIconSource()
        has(store:getImageSource(), 'button-store-small-down', 'pressed')
        store.isPressed = nil
        store:updateIconSource()
        has(store:getImageSource(), 'button-store-small-up', 'released')
    end)

    test('Blessings: promotion texts of the .qm for the four states', function()
        local ctrl = blessing.BlessingController
        has(ctrl.promotionText(false, true, 30), 'If your account had Premium status, your XP loss would be ', 'nopremium_promoted')
        has(ctrl.promotionText(false, false, 30), 'If your character were promoted your account had Premium status', 'nopremium_unpromoted')
        has(ctrl.promotionText(true, true, 30), 'Your character is promoted and your account has Premium status. As a result, your XP loss is reduced by ', 'premium_promoted')
        has(ctrl.promotionText(true, false, 30), 'If your character were promoted, your XP loss would be ', 'premium_unpromoted')
        -- the value in red1 (#F75F5F) and no manual line break
        has(ctrl.promotionText(true, true, 30), '{30%, ', 'value coloured')
        has(ctrl.promotionText(true, true, 30):lower(), '#f75f5f', 'value in red1')
        assert(not ctrl.promotionText(false, true, 30):find('\n'), 'no manual break')
    end)

    test('Blessings: premium button grey checked and disabled with Premium, blue and enabled without', function()
        local button = blessWindow().promotion.premium
        eq(button:getWidth(), 128, 'premiumStateButtonWidth')
        eq(button:getHeight(), 37, 'premiumStateButtonHeight')
        eq(button:isOn(), true, 'premium: checked')
        eq(button:isEnabled(), false, 'premium: disabled')
        has(button:getImageSource(), 'button-grey-down', 'premium: grey')
        -- rcc images/imbuing/imbuing-icon-nopremium.png (22x19) on the button without Premium
        local style = g_ui.getStyle('BlessPremiumButton')
        has(style and style['icon-source'], 'imbuing-icon-nopremium', 'no premium icon')
        premium = false
        blessing.onUpdateBlessDialog(blessData())
        eq(button:isOn(), false, 'no premium: unchecked')
        eq(button:isEnabled(), true, 'no premium: enabled')
        has(button:getImageSource(), 'button-blue-up', 'no premium: blue')
    end)

    test('Blessings: death penalty lines from the .qm (range, PvE, container, items), wrapped, no manual breaks', function()
        local lines = blessWindow().penalty.lines:getChildren()
        eq(#lines, 4, 'lines')
        eq(lines[1]:getStyleName(), 'BlessPenaltyLine', 'line component')
        eq(lines[1]:isTextWrap(), true, 'Text.Wrap')
        eq(lines[1].bullet:getText(), string.char(149), 'bullet')
        has(lines[1]:getText(), 'Depending on the fair fight rules, you will lose between ', 'pvp_death_range_chance')
        has(lines[2]:getText(), 'less XP and skill points upon your next PvE death.', 'pve_death')
        has(lines[3]:getText(), 'chance that you will lose your equipped container on your next death.', 'backpack_loss')
        has(lines[4]:getText(), 'chance that you will lose items upon your next death.', 'items_loss')
        for i, line in ipairs(lines) do
            assert(not line:getText():find('\n'), 'line ' .. i .. ' has a manual break')
        end
        eq(hex(lines[1]:getColor()), '#c0c0c0', 'Dialog text')
    end)

    test('Blessings: single PvP chance, skull, Amulet of Loss and Adventurer lines', function()
        local ctrl = blessing.BlessingController
        local single = ctrl.penaltyLines(blessData({ pvpMinXpLoss = 54, pvpMaxXpLoss = 54 }))
        has(single[1], 'upon you next PvP death.', 'pvp_death_single_chance')
        local both = ctrl.penaltyLines(blessData({ skull = 1, aol = 1, equipPvpLoss = 255, equipPveLoss = 255 }))
        eq(#both, 6, 'the chances stay with a skull')
        has(both[3], '100%', 'container with a skull')
        has(both[4], '100%', 'items with a skull')
        has(both[5], 'even if you are wearing an Amulet of Loss', 'amulet_of_loss_disabled_by_skull')
        has(both[6], 'As long as you have a red or black skull', 'has_skull')
        local aol = ctrl.penaltyLines(blessData({ aol = 1, equipPvpLoss = 45, equipPveLoss = 70 }))
        has(aol[3], 'your next PvP death.', 'backpack_loss_pvp_pve')
        has(aol[3], '70%', 'container in PvE')
        has(aol[4], '{4%,', 'items: a tenth of the container, rounded down')
        has(aol[4], '{7%,', 'items in PvE')
        has(aol[5], 'You are protected by an Amulet of Loss.', 'amulet_of_loss')
        local data = blessData()
        table.insert(data.blesses, 1, { blessBitwise = Blessings.Adventurer, playerBlessCount = 1, store = 0 })
        has(ctrl.penaltyLines(data)[5], "You are protected by the Adventurer's Blessing.", 'adventurers_blessing')
        blessing.onUpdateBlessDialog(data)
        eq(#blessWindow().record.entries:getChildren(), 8, 'no icon for the Adventurer\'s Blessing')
        blessing.onUpdateBlessDialog(blessData())
    end)

    test('Blessings: the window follows the death penalty lines (ColumnLayout)', function()
        local w = blessWindow()
        local penalty = w.penalty
        eq(penalty:getHeight(), penalty.lines:getHeight() + 37, 'penalty = lines + caption + 2 * marginUnrelated')
        eq(w.promotion:getMarginTop(), 10, 'marginUnrelated between frames')
        eq(w:getHeight(), 29 + 125 + 10 + 74 + 10 + penalty:getHeight() + 10 + 2 + 10 + 20 + 16, 'window height')
        eq(w.history:getHeight(), 125 + 74 + penalty:getHeight() + 20, 'history takes the three frames')
    end)

    test('Blessings: History shows the table and Back returns', function()
        local w = blessWindow()
        blessing.onUpdateBlessDialog(blessData({ logs = {
            { timestamp = 1700000000, colorMessage = 1, historyMessage = 'Received Wisdom of Solitude' },
            { timestamp = 1700000100, colorMessage = 0, historyMessage = 'Lost Wisdom of Solitude' } } }))
        blessing.BlessingController:showHistory()
        eq(w.history:isExplicitlyVisible(), true, 'history visible')
        eq(w.record:isExplicitlyVisible(), false, 'record hidden')
        eq(w.historyButton:getText(), tr('Back'), 'Back')
        eq(w.history.table:getStyleName(), 'TibiaTableView', 'TibiaTableView')
        local header = w.history.table:getChildById('header'):getChildren()
        eq(header[1]:getText(), tr('Date'), 'date_column_header')
        eq(header[2]:getText(), tr('Event'), 'blessings_dialog_history_event_header')
        -- lost line in red1 also when chosen, gained line in the textfield colour; message in the row tooltip
        local rows = w.history.table.dataSpace:getChildren()
        eq(#rows, 2, 'two rows')
        local function cellColor(row) return hex(row:getChildren()[2]:getColor()) end
        assert(cellColor(rows[1]) ~= '#f75f5f', 'gained line not red: ' .. cellColor(rows[1]))
        eq(cellColor(rows[2]), '#f75f5f', 'lost line in red1')
        eq(rows[1]:getTooltip(), 'Received Wisdom of Solitude', 'row tooltip')
        eq(rows[2]:getTooltip(), 'Lost Wisdom of Solitude', 'row tooltip lost')
        w.history.table:selectRow(rows[2])
        eq(cellColor(rows[2]), '#f75f5f', 'lost line chosen')
        w.history.table:selectRow(rows[1])
        eq(cellColor(rows[2]), '#f75f5f', 'lost line after choosing another')
        blessing.BlessingController:showHistory()
        eq(w.history:isExplicitlyVisible(), false, 'history hidden')
        eq(w.historyButton:getText(), tr('History'), 'History again')
        blessing.hide()
    end)
end

--------------------------------------------------------------------------- Inspect (03-17)

local inspect

local function inspectTests()
    test('Inspect Object: width 450 + 2*16, inspect_inspecting, TibiaText rows, copy button of the rcc', function()
        local ctrl = inspect.InspectController
        eq(ctrl.inspectingText('Sword'), 'You are inspecting: Sword', 'inspect_inspecting')
        ctrl:onInspection({ inspectionType = InspectObjectTypes.INSPECT_NORMALOBJECT, itemName = 'Sword',
            descriptions = { { detail = 'Weight', description = '35.00 oz' } } })
        local ui = ctrl.ui
        assert(ui, 'window')
        eq(ui:getWidth(), 450 + 2 * 16, 'InspectObjectDialog width')
        eq(ui:getText(), tr('Inspect Object'), 'inspect_object_caption')
        local name = ui:recursiveGetChildById('name')
        eq(name:getStyleName(), 'TibiaText', 'name component')
        eq(name:getText(), 'You are inspecting: Sword', 'name text')
        local row = ui:recursiveGetChildById('details'):getChildren()[1]
        eq(row.key:getStyleName(), 'TibiaText', 'key component')
        eq(row.key:getText(), 'Weight:', 'key')
        eq(hex(row.value:getColor()), '#c0c0c0', 'value Dialog')
        eq(ui:recursiveGetChildById('details'):getStyleName(), 'TibiaScrollView', 'list component')
        local copy = ui:recursiveGetChildById('copyButton')
        eq(copy:getStyleName(), 'TibiaIconButton', 'copy component')
        has(copy:getImageSource(), 'button-copytoclipboard-up', 'rcc copy image')
        eq(copy:getTooltip(), tr('Copy information'), 'inspect_copy_information')
        local close = ui:recursiveGetChildById('closeButton')
        eq(close:getStyleName(), 'InspectFooterButton', 'close component')
        eq(close:getWidth(), 43, 'buttonWidthDefault')
        eq(ui:recursiveGetChildById('box'):getStyleName(), 'TibiaFrame1PixelDown', 'text area frame')
        eq(ui:recursiveGetChildById('cyclopediaButton'):getTooltip(),
            tr('Open the Character tab of the Cyclopedia to view more information.'), 'inspect_open_charinfo_tooltip')
        eq(ui:recursiveGetChildById('proficiencyButton'):getTooltip(),
            tr('Open Weapon Proficiency dialog to view more information.'), 'proficiency tooltip')
        ctrl:hide()
    end)

    test('Inspect Character: caption with the name, details/equipment and wheel tooltips', function()
        local ctrl = inspect.InspectController
        ctrl:onInspection({ inspectionType = InspectObjectTypes.INSPECT_CYCLOPEDIA, playerName = 'Knight',
            playerDescriptions = {}, inventoryItems = {}, creatureId = 1 })
        local ui = ctrl.ui
        eq(ui:getText(), tr('Inspect Character') .. ' Knight', 'inspect_player_caption')
        eq(ui:getWidth(), 700, 'InspectPlayerDialog width')
        local preview = ui:recursiveGetChildById('previewButton')
        eq(preview:getTooltip(), tr('Show Character Details'), 'inspect_player_details_toolitp')
        eq(ui:recursiveGetChildById('wheelButton'):getTooltip(), tr('Show Wheel of Destiny'), 'skillwheel tooltip')
        ctrl:toggleCyclopediaPreview()
        eq(preview:getTooltip(), tr('Show Equipment Details'), 'inspect_equipment_details_tooltip')
        ctrl:hide()
    end)
end

--------------------------------------------------------------------------- Skills (03-21)

local skills

local function skillsTests()
    test('Skills: stamina tooltips of the .qm', function()
        eq(skills.getStaminaTooltip(41, 0, 2460), 'You have 41 hours and 0 minutes left and receive 50% more experience (Premium only)',
            'stamina_left_premium_tooltip')
        eq(skills.getStaminaTooltip(20, 5, 1205), 'You have 20 hours and 5 minutes left', 'stamina_left_tooltip')
        eq(skills.getStaminaTooltip(13, 59, 839), 'You have 13 hours and 59 minutes left and receive 50% less experience and no loot',
            'stamina_left_malus_tooltip')
        eq(skills.getStaminaTooltip(39, 0, 2340), 'You have 39 hours and 0 minutes left', '39 h is still normal')
        eq(skills.getStaminaTooltip(39, 1, 2341), 'You have 39 hours and 1 minutes left and receive 50% more experience (Premium only)',
            'the bonus starts above 39 h')
        eq(skills.getStaminaTooltip(0, 0, 0), 'You have no stamina left and receive no more experience and no loot',
            'no_stamina_left_tooltip')
    end)

    test('Skills: XP gain tooltip lines of the .qm and value colours', function()
        local player = fakePlayer()
        skills.onExperienceRateChange(player, ExperienceRate.BASE, 100)
        skills.onExperienceRateChange(player, ExperienceRate.LOW_LEVEL, 50)
        skills.onExperienceRateChange(player, ExperienceRate.XP_BOOST, 50)
        skills.onExperienceRateChange(player, ExperienceRate.STAMINA_MULTIPLIER, 150)
        local row = skills.skillsWindow:recursiveGetChildById('xpGainRate')
        local tooltip = row:getTooltip()
        has(tooltip, 'Your current XP gain rate amounts to 300%.\nYour XP gain rate is calculated as follows:\n- Base XP gain rate: 100%', 'xp_gain_default_tooltip')
        has(tooltip, '\n- Low level bonus: +50% (until level 50)', 'xp_gain_lowlevel_tooltip')
        has(tooltip, '\n- Store XP boost: +50% (01:00 h remaining)', 'xp_gain_storeboost_running_tooltip')
        has(tooltip, '\n- Stamina bonus: x1.5 (', 'xp_gain_hunting_bonus_tooltip')
        eq(hex(row.value:getColor()), '#44ad25', 'ModifierPositive above 100%')
        assert(not tooltip:find('Daily Reward', 1, true), 'no Daily Reward line without time left')
        -- the Daily Reward boost and the Calendar are summed before the stamina factor: (100+50+50+50+5) x 1.5
        dailyTime = 1741
        skills.onExperienceRateChange(player, ExperienceRate.DAILY_REWARD_BOOST, 50)
        skills.onExperienceRateChange(player, ExperienceRate.CALENDAR, 5)
        tooltip = row:getTooltip()
        has(tooltip, 'amounts to 382.5%.', 'total with the two bonuses')
        eq(row.value:getText(), '382.5%', 'value of the row')
        has(tooltip, '\n- Daily Reward XP boost: +50% (00:30 h remaining)\n- Anniversary Calendar bonus: +5%', 'lines and their order, minutes rounded up')
        -- time left and no percentage: paused
        skills.onExperienceRateChange(player, ExperienceRate.DAILY_REWARD_BOOST, 0)
        skills.onExperienceRateChange(player, ExperienceRate.XP_BOOST, 0)
        has(row:getTooltip(), '\n- Store XP boost: +0% (paused)\n- Daily Reward XP boost: +0% (paused)', 'paused boosts')
        -- the time ended
        storeTime, dailyTime = 0, 0
        skills.onExpBoostTimeChange(player)
        assert(not row:getTooltip():find('XP boost', 1, true), 'no line without time left')
        storeTime = 3600
        skills.onExperienceRateChange(player, ExperienceRate.CALENDAR, 0)
        skills.onExperienceRateChange(player, ExperienceRate.LOW_LEVEL, 0)
        skills.onExperienceRateChange(player, ExperienceRate.XP_BOOST, 0)
        skills.onExperienceRateChange(player, ExperienceRate.STAMINA_MULTIPLIER, 50)
        has(row:getTooltip(), '\n- Stamina malus: x0.5', 'xp_gain_hunting_malus_tooltip')
        eq(hex(row.value:getColor()), '#ff9854', 'ModifierNegative under 100%')
        skills.onExperienceRateChange(player, ExperienceRate.STAMINA_MULTIPLIER, 100)
        eq(hex(row.value:getColor()), '#c0c0c0', 'Dialog at 100%')
        skills.onExperienceRateChange(player, ExperienceRate.BASE, 0)
        eq(hex(row.value:getColor()), '#d33c3c', 'ModifierZero at 0%')
        skills.onExperienceRateChange(player, ExperienceRate.BASE, 100)
    end)

    test('Skills: XP Boost button is the TibiaIconButton of SkillWidgetEntry.qml', function()
        local button = skills.skillsWindow:recursiveGetChildById('xpBoostButton')
        eq(button:getStyleName(), 'TibiaIconButton', 'component')
        has(button:getImageSource(), 'button-store-storexp-up', 'rcc up image')
        eq(button:getWidth(), 78, 'width')
        eq(button:getHeight(), 14, 'height')
        eqText(button:getTooltip(), tr('Increase your experience gain with a temporary XP Boost!'), 'store_xp_boost_tooltip')
        eq(button:getParent():getHeight(), 16, 'separator 16 with the button')
        button.isPressed = function() return true end
        button:updateIconSource()
        has(button:getImageSource(), 'button-store-storexp-down', 'pressed image')
        button.isPressed = nil
        button:updateIconSource()
    end)
end

--------------------------------------------------------------------------- Health Info and death window (15-4)

local function migrationTests()
    test('Health Info: numbers are TibiaText in Dialog colour', function()
        local panel = g_ui.loadUI('/modules/game_healthinfo/healthinfo', rootWidget)
        local ok, err = pcall(function()
            eq(panel.health.text:getStyleName(), 'TibiaText', 'health component')
            eq(panel.mana.text:getStyleName(), 'TibiaText', 'mana component')
            eq(hex(panel.health.text:getColor()), '#c0c0c0', 'health Dialog')
            eq(hex(panel.mana.text:getColor()), '#c0c0c0', 'mana Dialog')
            eq(panel.health.text:getFont(), 'verdana-11px-antialised-wide', 'font measured on the prints')
        end)
        panel:destroy()
        assert(ok, err)
    end)

    test('Death window: TibiaText and TibiaButton, official text', function()
        local death = modules.game_playerdeath
        death.openWindow(DeathType.Regular, 100, false)
        local ui = death.deathController.ui
        assert(ui, 'window')
        local label = ui:getChildById('labelText')
        eq(label:getStyleName(), 'TibiaText', 'text component')
        has(label:getText(), 'Alas! Brave adventurer, you have met a sad fate.', 'death_dialog_regular_death')
        eq(ui:getChildById('buttonOk'):getStyleName(), 'TibiaButton', 'Ok component')
        eq(ui:getChildById('buttonStore'):getText(), tr('Store'), 'Store')
        death.deathController.ui = death.destroyWindows()
    end)
end

--------------------------------------------------------------------------- Offline training (0x1B, answered by 0x74)

local function offlineTrainingTests()
    test('Offline training: 0x1B opens the dialog and each Train sends the EOfflineTrainingSkillType of client.exe', function()
        local controller = skills.skillController or rawget(_G, 'skillController')
        local sent = {}
        local realSend, realPlayer = g_game.sendStartOfflineTraining, g_game.getLocalPlayer
        local level = function() return 10 end
        g_game.getLocalPlayer = function()
            return {
                getMagicLevel = level, getBaseMagicLevel = level, getMagicLevelPercent = level,
                getSkillLevel = level, getSkillBaseLevel = level, getSkillLevelPercent = level
            }
        end
        g_game.sendStartOfflineTraining = function(skill) sent[#sent + 1] = skill end
        local ok, err = pcall(function()
            local function trainButtons()
                local modal = controller.offlineTrainingModal
                if not modal then
                    skills.onMultiOfflineTrainingDialog()
                    modal = controller.offlineTrainingModal
                end
                assert(modal and modal.ui, 'dialog not opened by 0x1B')
                local buttons = {}
                local function walk(widget)
                    for _, child in ipairs(widget:getChildren()) do
                        if child:getText() == 'Train' then buttons[#buttons + 1] = child end
                        walk(child)
                    end
                end
                walk(modal.ui)
                return buttons
            end
            eq(#trainButtons(), 6, 'Train buttons')
            for i = 1, 6 do
                local button = trainButtons()[i]
                signalcall(button.onClick, button)
                eq(controller.offlineTrainingModal, nil, 'dialog closed after Train')
            end
            -- rows in the order of the window: Magic, Fist, Club, Sword, Axe, Distance
            eq(table.concat(sent, ','), '5,6,3,1,2,4', 'skill types sent')
        end)
        g_game.sendStartOfflineTraining, g_game.getLocalPlayer = realSend, realPlayer
        pcall(function() controller:hideOfflineTrainingDialog() end)
        assert(ok, err)
    end)

    -- The explanation wraps to 4 lines: the label grows to the text and the window down to Cancel
    -- (the fit runs on the next events, so the check is the following step).
    local fitUi, fitPlayer
    test('Offline training: open the dialog to check the wrapped explanation', function()
        local lv = function() return 10 end
        fitPlayer = g_game.getLocalPlayer
        g_game.getLocalPlayer = function()
            return { getMagicLevel = lv, getBaseMagicLevel = lv, getMagicLevelPercent = lv,
                getSkillLevel = lv, getSkillBaseLevel = lv, getSkillLevelPercent = lv,
                getPosition = function() return { x = 100, y = 200, z = 7 } end }
        end
        skills.onMultiOfflineTrainingDialog()
        fitUi = skills.skillController.offlineTrainingModal.ui
        assert(fitUi, 'dialog')
    end)
    test('Offline training: whole explanation visible, window 240 wide, Cancel inside', function()
        local ok, err = pcall(function()
            local label = fitUi:recursiveGetChildById('offlineDescription')
            local cancel = fitUi:recursiveGetChildById('offlineCancel')
            local list = fitUi:recursiveGetChildById('skillsList')
            eq(fitUi:getWidth(), 240, 'width (MultiOfflineTrainingDialog.qml)')
            assert(label:getHeight() >= label:getTextSize().height, 'text taller than the label')
            assert(label:getHeight() > 30, 'explanation still one line high: ' .. label:getHeight())
            eq(list:getY() - (label:getY() + label:getHeight()), 10, 'gap text to skills (marginUnrelated)')
            assert(cancel:getY() + cancel:getHeight() < fitUi:getY() + fitUi:getHeight(), 'Cancel outside the window')
            eqText(fitUi:getText(), 'Offline Training', 'title')
            eq(fitUi:getY() + fitUi:getHeight() - (cancel:getY() + cancel:getHeight()), 35, 'space below Cancel')
        end)
        if not ok then
            g_game.getLocalPlayer = fitPlayer
            pcall(function() skills.skillController:hideOfflineTrainingDialog() end)
        end
        assert(ok, err)
    end)
    test('Offline training: a wrong height (640, seen in game) comes back when the text is laid out again', function()
        local ok, err = pcall(function()
            local cancel = fitUi:recursiveGetChildById('offlineCancel')
            local label = fitUi:recursiveGetChildById('offlineDescription')
            fitUi:setHeight(640)
            assert(label.onGeometryChange, 'height does not follow the text')
            label.onGeometryChange(label)
            eq(fitUi:getY() + fitUi:getHeight() - (cancel:getY() + cancel:getHeight()), 35, 'space below Cancel')
        end)
        if not ok then
            g_game.getLocalPlayer = fitPlayer
            pcall(function() skills.skillController:hideOfflineTrainingDialog() end)
        end
        assert(ok, err)
    end)
    test('Offline training: walking away closes the dialog, turning in place does not', function()
        local controller = skills.skillController
        local ok, err = pcall(function()
            local origin = controller.offlineTrainingOrigin
            assert(origin, 'opening position not kept')
            local me = { isLocalPlayer = function() return true end }
            controller.closeOfflineTrainingOnWalk(me, { x = origin.x, y = origin.y, z = origin.z }, origin)
            assert(controller.offlineTrainingModal, 'closed without moving')
            controller.closeOfflineTrainingOnWalk(me, { x = origin.x + 1, y = origin.y, z = origin.z }, origin)
            eq(controller.offlineTrainingModal, nil, 'still open after a step')
        end)
        g_game.getLocalPlayer = fitPlayer
        pcall(function() controller:hideOfflineTrainingDialog() end)
        assert(ok, err)
    end)
end

--------------------------------------------------------------------------- run

local function setup()
    modules.client_locales.setLocale('en')
    for _, mod in ipairs({ 'game_blessing', 'game_inspect', 'game_skills', 'game_healthinfo', 'game_playerdeath' }) do
        pcall(g_modules.ensureModuleLoaded, mod)
    end
    blessing = modules.game_blessing
    inspect = modules.game_inspect
    skills = modules.game_skills
    assert(blessing and inspect and skills, 'modules not loaded')
    realGetLocalPlayer = g_game.getLocalPlayer
    realRequestBless = g_game.requestBless
    g_game.getLocalPlayer = fakePlayer
    g_game.requestBless = function() end

    blessingTests()
    inspectTests()
    skillsTests()
    offlineTrainingTests()
    migrationTests()
end

local function finish()
    pcall(function() blessing.hide() end)
    pcall(function() inspect.InspectController:hide() end)
    g_game.getLocalPlayer = realGetLocalPlayer or g_game.getLocalPlayer
    g_game.requestBless = realRequestBless or g_game.requestBless
    g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d skipped=%d', passed, failed, skipped))
    scheduleEvent(function() g_app.exit() end, 300)
end

local function runStep(index)
    local step = steps[index]
    if not step then
        return finish()
    end
    local ok, err = pcall(step.fn)
    report(step.name, ok, err)
    scheduleEvent(function() runStep(index + 1) end, 10)
end

function init()
    scheduleEvent(function()
        local ok, err = pcall(setup)
        if not ok then
            failed = failed + 1
            g_logger.info('LUATEST FAIL setup ' .. tostring(err))
            return finish()
        end
        runStep(1)
    end, 3000)
end

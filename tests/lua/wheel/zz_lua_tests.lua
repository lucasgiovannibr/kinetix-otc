-- Wheel of Destiny offline tests: states and colours of the perk texts, presets, Gem Atelier costs and Fragment
-- Workshop grades, as in the official QML (SkillWheelTileInformation, SkillWheelLargePerkInformation, SkillWheelPage...).
--   powershell -File tools\run_lua_tests.ps1 -Suite wheel
-- Each result goes to the log as "LUATEST PASS|FAIL <name>". Nothing here talks to a server.

local passed, failed = 0, 0

local DIALOG, SELECTED, DISABLED = '#c0c0c0', '#f4f4f4', '#707070'
local LOW_BALANCE, WARNING = '#d33c3c', '#ff9854'
local SLICE, AUGMENT_SLICE, EMPTY_SLICE = 14, 8, 20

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

local function color(widget)
    return colortostring(widget:getColor()):sub(1, 7)
end

local function run()
    g_game.setClientVersion(1540)
    g_game.setProtocolVersion(1540)

    local wheel = modules.game_wheel
    local W = wheel.WheelOfDestiny

    -- the wheel reads balances, vocation and premium from the player
    local balance, premium = {}, true
    local player = setmetatable({
        getId = function() return 1 end,
        getVocation = function() return 11 end,
        isPremium = function() return premium end,
        hasState = function() return true end,
        getResourceBalance = function(_, kind) return balance[kind] or 0 end,
    }, { __index = function() return function() return 0 end end })
    g_game.getLocalPlayer = function() return player end
    W.saveWheelPresets = function() end

    local function points(values)
        local list = {}
        for i = 1, 36 do
            list[i] = values[i] or 0
        end
        return list
    end

    local invested = { [15] = 50, [9] = 75, [14] = 30 }
    local gems = { { gemID = 1, gemType = 2, locked = 0, gemDomain = 0, lesserBonus = 3, regularBonus = 12, supremeBonus = 1 } }
    local function preset(name, values)
        return { presetName = name, pointInvested = points(values), equipedGems = {}, availablePoints = 350, usedPoints = 0 }
    end
    local function open()
        W.internalPreset = { preset('Main', invested), preset('Copy', invested), preset('Boss', { [15] = 20 }) }
        W.currentPreset = W.internalPreset[1]
        W.onDestinyWheel(1, 1, 1, 1, 350, 0, points(invested), {}, {}, gems, { [0] = 1, [1] = 3 }, { [0] = 0 }, 0)
    end
    open()

    local window = wheel.wheelOfDestinyWindow
    local selection = window.selection.tabContent
    local information = window.info.tabContent.information

    test('small and medium perk texts light up by points', function()
        W.configureDedication(SLICE)
        W.configureConviction(SLICE)
        eq(color(selection.dedication), DIALOG, 'dedication with points')
        eq(color(selection.conviction), DISABLED, 'conviction of an unfilled slice')
        W.configureDedication(15)
        W.configureConviction(15)
        eq(color(selection.conviction), DIALOG, 'conviction of a full slice')
        W.configureDedication(EMPTY_SLICE)
        eq(color(selection.dedication), DISABLED, 'dedication without points')
    end)

    test('chain mods and the barrages of the Paladin (15.40)', function()
        local env = modules.game_wheel
        local workshop = env.Workshop
        for _, id in ipairs({ 25, 97, 105 }) do
            local data = nil
            for _, mods in pairs(env.VocationSupremeMods) do data = data or mods[id] end
            eq(data.type, 'chain', 'type of the mod ' .. id)
            eq(workshop.getSideBonusDescription(data, 0), tr('Jumps to +%s additional targets', 1), 'grade I')
            eq(workshop.getSideBonusDescription(data, 3),
                tr('Jumps to +%s additional targets', 2) .. '\n' .. tr('+%s Range', 2), 'grade IV')
            eq(workshop.getBonusValue(data, 3, true), 2, 'targets of grade IV')
            eq(workshop.getBonusValue(data, 1, false), 1, 'range of grade II')
        end
    end)

    test('augment text: name, icons and effects', function()
        W.configureConviction(AUGMENT_SLICE)
        local text = selection.conviction:getText()
        eq(text:match('^[^\n]+'), tr('Augmented %s', 'Shield Slam'))
        eq(text:find('\n\178: ', 1, true) ~= nil, true, 'inactive icon I')
        eq(text:find('\n\179: ', 1, true) ~= nil, true, 'inactive icon II')
        eq(type(selection.conviction.parseColoreDisplay), 'string', 'coloured tooltip')
        eq(selection.conviction.tooltip, nil, 'plain tooltip')
    end)

    test('large perk: lit from stage 1, with its tooltip', function()
        W.passivePoints[1], W.extraPassivePoints[1] = 249, 0
        W.onWheelPassiveClick(1)
        eq(color(selection.dedication), DISABLED, '249 points')
        eq(selection.conviction:getText(), tr('Locked'))
        W.passivePoints[1] = 250
        W.onWheelPassiveClick(1)
        eq(color(selection.dedication), DIALOG, '250 points')
        eq(selection.conviction:getText(), tr('Stage 1'))
        eq(color(selection.conviction), DIALOG, 'stage')
        local tip = selection.information1.parseColoreDisplay or ''
        eq(tip:find('[color=#ffffff]20%', 1, true) ~= nil, true, 'value of the current stage in white')
    end)

    test('help of the conviction perk: augmentations have their own text', function()
        local real = W.getSliceIndex
        for id, bonus in pairs(wheel.WheelBonus) do
            W.getSliceIndex = function() return id + 1 end
            W.onWheelClick({ x = 0, y = 0 })
            local expected = bonus.conviction:find('^spell_') and wheel.AugmentationTooltip or wheel.ConvictionTooltip
            eq(selection.information1.tooltip, tr(expected), 'slice ' .. id + 1)
        end
        W.getSliceIndex = real
    end)

    test('information panel: texts of the slice under the mouse', function()
        local real = W.getSliceIndex
        W.getSliceIndex = function() return SLICE end
        W.mouseIndex = 0
        W.onMouseMove(nil, { x = 0, y = 0 })
        W.getSliceIndex = real
        eq(color(information.tabContent.dedication2), DIALOG, 'dedication')
        eq(color(information.tabContent.conviction2), DISABLED, 'conviction')
        eq(information.tabContent.hint:getText(), tr('Fill or empty a slice with a right-click.'))
    end)

    test('information panel: large perk under the mouse, and back to the slice', function()
        local content = information.tabContent
        W.passivePoints[4], W.extraPassivePoints[4] = 600, 0
        W.onLargePerkHover(4, true)
        eq(content:isExplicitlyVisible(), true, 'panel')
        eq(content.dedicationTitle2:getText(), tr('Revelation Perk'))
        eq(content.dedicationPB2.label:getText(), '600 / 1000')
        eq(content.convictionTitle2:getText(), tr('Stage 2'))
        eq(content.conviction2:isExplicitlyVisible(), false, 'conviction text')
        -- leaving another icon late does not clear the panel of this one
        W.onLargePerkHover(1, false)
        eq(content:isExplicitlyVisible(), true, 'panel after another icon')
        W.onLargePerkHover(4, false)
        eq(content:isExplicitlyVisible(), false, 'panel after leaving')
        local real = W.getSliceIndex
        W.getSliceIndex = function() return SLICE end
        W.onMouseMove(nil, { x = 0, y = 0 })
        W.getSliceIndex = real
        eq(content.dedicationTitle2:getText(), tr('Dedication Perk'))
        eq(content.conviction2:isExplicitlyVisible(), true)
        eq(content.dedication2:getHeight(), 26)
    end)

    test('premium notice in the warning colour', function()
        premium = false
        wheel.showInformationIdle(true)
        eq(information.premiumNotice:isExplicitlyVisible(), true)
        eq(color(information.premiumNotice), WARNING)
        premium = true
        wheel.showInformationIdle(true)
        eq(information.premiumNotice:isExplicitlyVisible(), false)
    end)

    local list = window:recursiveGetChildById('presetList')
    local function row(name)
        for _, r in ipairs(list.rows) do
            if r.presetData.presetName == name then
                return r
            end
        end
    end
    local function selected()
        local r = list:getSelectedRow()
        return r and r.presetData.presetName
    end

    test('presets: sorted list, points and colours', function()
        wheel.toggleTabBarButtons('managePresetsButton')
        W.configurePresets()
        eq(#list.rows, 3)
        eq(list.rows[1]:getChildByIndex(1):getText(), 'Boss')
        eq(row('Main'):getChildByIndex(2):getText(), '155')
        eq(selected(), 'Main')
        eq(color(row('Main'):getChildByIndex(1)), SELECTED, 'chosen preset')
        eq(color(row('Boss'):getChildByIndex(1)), DIALOG, 'other preset')
        eq(list.data.ownScrollBarWidget:isExplicitlyVisible(), false, 'no bar with three rows')
    end)

    test('presets: opening the tab keeps the unsaved changes', function()
        W.pointInvested[SLICE] = 31
        W.configurePresets()
        eq(W.pointInvested[SLICE], 31)
        W.pointInvested[SLICE] = 30
    end)

    test('presets: a copy with the same points can be chosen', function()
        list:selectRow(row('Copy'))
        eq(W.currentPreset.presetName, 'Copy')
        eq(selected(), 'Copy')
        list:selectRow(row('Boss'))
        eq(W.currentPreset.presetName, 'Boss')
        eq(W.pointInvested[15], 20)
        eq(wheel.wheelWindow.presetLabel:getText(), tr('Current Preset:') .. ' Boss')
    end)

    test('questions of the wheel: caption, buttons, Enter and Esc of the official client', function()
        local real = { wheel.displayGeneralBox, W.hasPendingChanges, W.canChange, W.changeState, wheel.revertWheelChanges,
            wheel.onWheelOfDestinyApply, W.isPresetDirty, W.onPresetClick, W.updateCurrentPreset }
        local box, did
        wheel.displayGeneralBox = function(title, _, options, enter, escape)
            local texts = {}
            for i, option in ipairs(options) do texts[i] = option.text end
            box = { title = title, buttons = table.concat(texts, ' '), enter = enter, escape = escape, options = options }
            return { destroy = function() end }
        end
        W.hasPendingChanges = function() return true end
        W.canChange = function() return true end
        W.changeState = 1
        wheel.revertWheelChanges = function() did = 'reverted' end
        wheel.onWheelOfDestinyApply = function() did = 'applied' end
        local ok, err = pcall(function()
            local yesNo = tr('Yes') .. ' ' .. tr('No')
            wheel.closeWheel()
            eq(box.title, tr('Save?')); eq(box.buttons, yesNo)
            box.escape(); eq(did, 'reverted', 'Esc is No')
            eq(wheel.wheelWindow:isVisible(), false, 'closed')
            wheel.closeWheel()
            box.enter(); eq(did, 'applied', 'Enter is Yes')
            wheel.wheelWindow:show()

            W.onExportPreset()
            eq(box.enter, nil, 'export: Enter does nothing')
            eq(box.escape, box.options[3].callback, 'export: Esc is Cancel')
            box.escape()
            eq(wheel.wheelWindow:isVisible(), true, 'export: the wheel is back')

            W.onDeletePreset()
            eq(box.title, tr('Warning')); eq(box.buttons, yesNo)
            eq(box.enter, box.options[1].callback, 'delete: Enter is Yes')
            box.escape()
            eq(wheel.wheelWindow:isVisible(), true, 'delete: Esc keeps it')
        end)
        wheel.displayGeneralBox, W.hasPendingChanges, W.canChange, W.changeState, wheel.revertWheelChanges,
            wheel.onWheelOfDestinyApply, W.isPresetDirty, W.onPresetClick, W.updateCurrentPreset = unpack(real, 1, 9)
        wheel.wheelWindow:show()
        assert(ok, err)
    end)

    test('presets: the answer about unsaved changes', function()
        local real = { displayGeneralBox, g_game.sendApplyWheelVessels }
        local buttons, sent = nil, 0
        local function answer(text)
            for _, button in ipairs(buttons) do
                if button.text == tr(text) then
                    return button.callback()
                end
            end
        end
        local keys
        wheel.displayGeneralBox = function(_, _, options, enter, escape)
            buttons, keys = options, { enter, escape }
            return { destroy = function() end }
        end
        g_game.sendApplyWheelVessels = function() sent = sent + 1 end
        local function stored(name)
            for _, data in ipairs(W.internalPreset) do
                if data.presetName == name then
                    return data.pointInvested[15]
                end
            end
        end

        local ok, err = pcall(function()
            W.pointInvested[15] = 21
            eq(stored('Boss'), 20, 'a change does not reach the preset before it is saved')
            list:selectRow(row('Main'))
            eq(buttons ~= nil, true, 'asks first')
            eq(keys[1], buttons[1].callback, 'Enter is Yes'); eq(keys[2], buttons[2].callback, 'Esc is No')
            eq(W.currentPreset.presetName, 'Boss', 'nothing changes before the answer')
            answer('No')
            eq(W.currentPreset.presetName, 'Main', 'No: chosen preset')
            eq(stored('Boss'), 20, 'No: changes dropped')

            list:selectRow(row('Boss'))
            buttons = nil
            W.pointInvested[15] = 22
            list:selectRow(row('Main'))
            answer('Yes')
            eq(W.currentPreset.presetName, 'Main', 'Yes: chosen preset')
            eq(selected(), 'Main', 'Yes: chosen row')
            eq(W.pointInvested[15], 50, 'Yes: points of the chosen preset')
            eq(stored('Boss'), 22, 'Yes: changes saved')
            eq(sent, 0, 'nothing sent')
        end)
        wheel.displayGeneralBox, g_game.sendApplyWheelVessels = real[1], real[2]
        assert(ok, err)
        list:selectRow(row('Boss'))
    end)

    test('presets: buttons and why they are disabled', function()
        local manage = window:recursiveGetChildById('manage')
        W.checkApplyButton()
        local apply = manage:recursiveGetChildById('applyPresetChanges')
        eq(apply:isEnabled(), false)
        eq(apply:getParent().tooltip, tr("You haven't made any changes in the Wheel of Destiny."))
        W.internalPreset = { W.currentPreset }
        W.checkApplyButton()
        local delete = manage:recursiveGetChildById('deletePreset')
        eq(delete:isEnabled(), false)
        eq(delete:getParent().tooltip, tr('You cannot delete the last preset.'))
    end)

    test('presets: the bar shows when the rows do not fit', function()
        for i = 1, 20 do -- more than the limit of 10, only to fill the list
            table.insert(W.internalPreset, preset('P' .. i, {}))
        end
        W.configurePresets()
        eq(list.data.ownScrollBarWidget:isExplicitlyVisible(), true)
        open()
        W.configurePresets()
        eq(list.data.ownScrollBarWidget:isExplicitlyVisible(), false)
    end)

    test('Gem Atelier: costs in red only without balance', function()
        wheel.loadMenu('gemMenu')
        local atelier = wheel.gemAtelierWindow
        atelier:getChildById('gems'):getChildById('list'):getFirstChild().onClick()
        local entry = atelier:getChildById('modify'):getChildById('modList'):getFirstChild()
        eq(color(entry.gold), LOW_BALANCE, 'gold')
        eq(color(entry.fragment), LOW_BALANCE, 'fragments')
        balance[ResourceTypes.BANK_BALANCE] = 1000000000
        wheel.GemAtelier.refresh()
        entry = atelier:getChildById('modify'):getChildById('modList'):getFirstChild()
        eq(color(entry.gold), DIALOG, 'gold with balance')
        eq(color(entry.fragment), LOW_BALANCE, 'fragments without balance')
    end)

    test('Gem Atelier: Reshape asks with action 5 and Replace confirms with action 2', function()
        local sent = {}
        local original = g_game.gemAction
        g_game.gemAction = function(...) sent[#sent + 1] = table.concat({ ... }, ',') end
        local ok, err = pcall(function()
            local entry = wheel.gemAtelierWindow:getChildById('modify'):getChildById('modList'):getFirstChild()
            entry:getChildById('reshape').onClick()
            eq(sent[1]:sub(1, 2), '5,', 'attemptReshapeGem')
            wheel.GemAtelier.onReshapeOffer(0, { 1, 2, 3 })
            eq(wheel.GemAtelier.isReshapeOpen(), true, 'dialog')
            rootWidget:recursiveGetChildById('replace').onClick()
            eq(sent[2], '2,' .. sent[1]:sub(3), 'same gem and slot')
            eq(wheel.GemAtelier.isReshapeOpen(), false, 'closed')
        end)
        g_game.gemAction = original
        assert(ok, err)
    end)

    test('Fragment Workshop: only the current grade is lit', function()
        wheel.Workshop.createFragments()
        wheel.loadMenu('fragmentMenu')
        local fragments = wheel.fragmentWindow
        local cards = fragments:recursiveGetChildById('fragmentContent')
        local function choose(modID, supreme)
            for _, card in ipairs(cards:getChildren()) do
                if card.cache and card.cache.modID == modID and card.cache.supreme == supreme then
                    cards:focusChild(nil)
                    cards:focusChild(card)
                    return
                end
            end
            error('mod not on the page')
        end
        local function lit()
            local out = {}
            for i = 0, 3 do
                table.insert(out, color(fragments:recursiveGetChildById('grade' .. i)) == DIALOG and '1' or '0')
                eq(color(fragments:recursiveGetChildById('bonus' .. i)), color(fragments:recursiveGetChildById('grade' .. i)))
            end
            return table.concat(out)
        end
        choose(0, false)
        eq(lit(), '0100', 'grade II')
        local enhance = fragments:recursiveGetChildById('enhanceButton')
        eq(enhance:isEnabled(), false, 'no fragments')
        eq(#enhance:getParent().tooltip > 0, true, 'reason')
        choose(0, true)
        eq(lit(), '1000', 'grade I')
        eq(fragments:recursiveGetChildById('modDesc'):getText(), tr('Dodge'))
        choose(1, false)
        eq(lit(), '0001', 'grade IV')
        eq(enhance:isExplicitlyVisible(), false, 'nothing to enhance')
        eq(enhance:getParent().tooltip, tr('This mod cannot be enhanced further.'))
    end)

    test('Fragment Workshop: filters by the option value, search in both languages', function()
        local locales = modules.client_locales
        local before = locales.getCurrentLocale().name
        local box = wheel.fragmentWindow:recursiveGetChildById('affinitiesBox')
        box:setCurrentOptionByData('Supreme Mods')
        local cards = wheel.fragmentWindow:recursiveGetChildById('fragmentContent')
        for _, card in ipairs(cards:getChildren()) do
            if card:isExplicitlyVisible() then
                eq(card.cache.supreme, true)
            end
        end
        box:setCurrentOptionByData('All')
        locales.setLocale('pt')
        local ok, err = pcall(function()
            eq(#wheel.Workshop.searchModifications('dodge') > 0, true, 'English')
            eq(#wheel.Workshop.searchModifications('esquiva'), #wheel.Workshop.searchModifications('dodge'), 'Portuguese')
            eq(wheel.wheelText('Aug. Front Sweep'), 'Melh. Front Sweep')
            eq(wheel.wheelText('  Fire'), '  Fogo')
            eq(wheel.wheelText('RM Gift of Life'), 'RM Gift of Life')
        end)
        locales.setLocale(before)
        assert(ok, err)
    end)

    test('Revelation Perks: official texts and values of the five vocations, in both languages', function()
        local locales = modules.client_locales
        local before, vocation = locales.getCurrentLocale().name, W.vocationId
        local expected = {
            [1] = { "Executioner's Throw", '2/3/4 nearby enemies', 'Combat Mastery', '14%/12%/10% missing hp' },
            [2] = { 'Divine Grenade', '+16% base damage per additional stage', 'Divine Empowerment', '8%/10%/12%' },
            [3] = { 'Beam Mastery', 'dealing 25%/40%/70% of the initial damage', 'Lord of Destruction', '15.00%/25.50%/30.00%' },
            [4] = { 'Blessing of the Grove', '5%/7.5%/10% against targets below 60%', 'Twin Bursts', 'more than 60% of their hit points' },
            [5] = { 'Spiritual Outburst', '37.5%/50%/62.5%', 'Ascetic', '100%/200%/300%' }
        }
        local function plain(parts)
            local text = ''
            for i = 1, #parts, 2 do text = text .. parts[i] end
            for line in (text .. '\n'):gmatch('([^\n]*)\n') do assert(#line <= 59, #line .. ': ' .. line) end
            return (text:gsub('\n', ' '))
        end
        local ok, err = pcall(function()
            for domain = 1, 4 do W.passivePoints[domain], W.extraPassivePoints[domain] = 0, 0 end
            for _, language in ipairs({ 'en', 'pt' }) do
                locales.setLocale(language)
                for id, texts in pairs(expected) do
                    W.vocationId = id
                    for domain = 1, 4 do
                        local short, details = wheel.getPassiveInfo(domain)
                        assert(#short:match('\n(.+)$') > 10, 'short text')
                        assert(not plain(details):find('[%c]') and not plain(details):find('%%s'), plain(details))
                    end
                    for side = 0, 1 do
                        local short, details = wheel.getPassiveInfo(2 + side)
                        eq(short:match('^[^\n]+'), texts[1 + side * 2])
                        if language == 'en' then
                            assert(plain(details):find(texts[2 + side * 2], 1, true), plain(details))
                        end
                    end
                end
            end
            locales.setLocale('en')
            W.passivePoints[1], W.extraPassivePoints[1] = 400, 150
            local _, details = wheel.getPassiveInfo(1)
            assert(plain(details):find('and 20%/25%/30% of your maximum mana is restored', 1, true), plain(details))
            local white = {}
            for i = 1, #details, 2 do if details[i + 1] == '#ffffff' then white[#white + 1] = details[i] end end
            eq(table.concat(white, ' '), '25% 25% 25% 20h', 'values of stage 2, with the Revelation Mastery points')
        end)
        W.vocationId = vocation
        W.passivePoints[1], W.extraPassivePoints[1] = 0, 0
        locales.setLocale(before)
        assert(ok, err)
    end)

    test('URL: address of the official planner with the code', function()
        local url = W.getExportUrl(W.internalPreset[1], 1)
        local prefix = 'https://www.tibia.com/community/?subtopic=wheelofdestinyplanner&code='
        eq(url:sub(1, #prefix), prefix)
        local code = url:sub(#prefix + 1)
        assert(#code > 0 and not code:find('[^%w_-]'), code)
        eq(code, W.getExportCode(W.internalPreset[1], 1), 'same code')
        eq(W.getExportUrl(nil), '', 'no preset')
    end)

    wheel.hide()
end

function init()
    scheduleEvent(function()
        local ok, err = pcall(run)
        if not ok then
            failed = failed + 1
            g_logger.info('LUATEST FAIL setup ' .. tostring(err))
        end
        g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
        -- last screen: the large perk under the mouse
        pcall(function()
            local W = modules.game_wheel.WheelOfDestiny
            W.passivePoints[4], W.extraPassivePoints[4] = 600, 0
            modules.game_wheel.wheelWindow:show()
            modules.game_wheel.wheelWindow:raise()
            modules.game_wheel.loadMenu('wheelMenu')
            W.onLargePerkHover(4, true)
        end)
        scheduleEvent(function() g_app.doScreenshot('wheel_perk_hover.png') end, 600)
        -- the detailed text of a large perk, with the short text in the Selection panel
        for step, case in ipairs({ { 'en', 3, 2 }, { 'pt', 4, 2 }, { 'pt', 1, 1 } }) do
            scheduleEvent(function()
                local W, wheel = modules.game_wheel.WheelOfDestiny, modules.game_wheel
                modules.client_locales.setLocale(case[1])
                W.vocationId = case[2]
                W.onLargePerkHover(4, false)
                W.passivePoints[case[3]], W.extraPassivePoints[case[3]] = 600, 0
                W.onWheelPassiveClick(case[3])
                g_tooltip.parseColoreDisplay(wheel.wheelWindow:recursiveGetChildById('tabContent') and
                    wheel.wheelOfDestinyWindow.selection.tabContent.information1.parseColoreDisplay)
            end, 200 + step * 1000)
            scheduleEvent(function() g_app.doScreenshot('wheel_perk_' .. step .. '.png') end, 900 + step * 1000)
        end
        -- the full summary (sigma button), which lists the four large perks with their stages
        scheduleEvent(function()
            modules.game_wheel.toggleSummary()
            modules.game_wheel.WheelOfDestiny.configureSummary()
        end, 4200)
        scheduleEvent(function() g_app.doScreenshot('wheel_summary.png') end, 4800)
        scheduleEvent(function() g_app.exit() end, 5500)
    end, 2500)
end

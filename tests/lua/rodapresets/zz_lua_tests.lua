-- Wheel of Destiny as the official 15.40: export codes (K1, K0, the first version and the address of the planner),
-- presets against the wheel of the server, limit of ten, notices, tabs, reasons of the disabled buttons and Momentum.
--   powershell -File tools\run_lua_tests.ps1 -Suite rodapresets
-- The captures wtest_rodapresets_*.png are checked by eye. Nothing here talks to a server.

local passed, failed = 0, 0
local function report(name, ok, detail)
    if ok then passed = passed + 1; g_logger.info('LUATEST PASS ' .. name)
    else failed = failed + 1; g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(detail or '')) end
end
local function test(name, fn) report(name, pcall(fn)) end
local function eq(a, b, label)
    if a ~= b then error((label or 'value') .. ': expected ' .. tostring(b) .. ', got ' .. tostring(a), 2) end
end

local steps = {}
local function step(fn) steps[#steps + 1] = fn end
local function shot(name) step(function() g_app.doScreenshot('wtest_rodapresets_' .. name .. '.png') end) end

local wheel, W, C
local premium, vocation = true, 11
local balance = {}
local boxes = {}
local saves = 0

local function points(values)
    local list = {}
    for i = 1, 36 do list[i] = values[i] or 0 end
    return list
end
local function gem(id, quality, a, b, c, locked)
    return { gemID = id, gemType = quality, locked = locked or 0, gemDomain = 0, lesserBonus = a, regularBonus = b or 0,
        supremeBonus = c or 0 }
end
local FULL = { [15] = 50, [9] = 75, [10] = 75, [14] = 30 }
local function server(values, vessels, gems, options)
    options = options or {}
    boxes = {}
    W.onDestinyWheel(options.id or 1, options.canView or 1, options.state or 1, options.vocation or 1,
        options.points or 350, 0, points(values), {}, vessels or {}, gems or {}, {}, options.grades or {}, 0)
end
local function login(presets)
    W.internalPreset, W.currentPreset, W.presetsNoticeShown = {}, {}, false
    for i, data in ipairs(presets) do
        W.internalPreset[i] = { presetName = data[1], exportString = data[2], pointInvested = points({}) }
    end
end
local function names()
    local list = {}
    for i, data in ipairs(W.internalPreset) do list[i] = data.presetName end
    return table.concat(list, ',')
end
local function manage(id) return wheel.wheelWindow:recursiveGetChildById('manage'):recursiveGetChildById(id) end
local function tab(id) return wheel.wheelWindow.optionsTabBar:getTab(id) end

local function run()
    g_game.setClientVersion(1540)
    g_game.setProtocolVersion(1540)
    wheel = modules.game_wheel
    W, C = wheel.WheelOfDestiny, wheel.WheelPresetCodes
    local player = setmetatable({
        getId = function() return 1 end,
        getVocation = function() return vocation end,
        isPremium = function() return premium end,
        hasState = function() return true end,
        getResourceBalance = function(_, kind) return balance[kind] or 0 end,
    }, { __index = function() return function() return 0 end end })
    g_game.getLocalPlayer = function() return player end
    g_map.getCreatureById = function() return { getName = function() return 'Bubble' end } end
    W.saveWheelPresets = function() saves = saves + 1 end
    local realInfo = wheel.displayInfoBox
    wheel.displayInfoBox = function(title, text)
        boxes[#boxes + 1] = text
        return { destroy = function() end }
    end

    -- ------------------------------------------------------------ codes

    test('code: one written by the official client', function()
        local data = C.decode('K1Y2AgDP7jAAA')
        eq(data.vocation, 1); eq(data.old, false)
        for i = 1, 36 do eq(data.points[i], 0) end
        for i = 1, 8 do eq(data.mods[i], nil) end
    end)

    test('code: streams of zlib with fixed and dynamic blocks', function()
        local data = C.decode('K1Y2CAAG8QIWfEgA0w_8cOAA')
        eq(data.points[15], 50); eq(data.points[9], 75); eq(data.points[14], 30)
        eq(data.mods[1][1], 3); eq(data.mods[1][2], nil); eq(data.mods[2], nil)
        data = C.decode('K1U5p4WMBRru5QccWyRFOJGvbkvNmHjzBsKnLZYTVdKpCdlW1ZF5OENq-0HqMin4GMvDKfGJ82n4GsEKOUsiYA')
        local expected = { 34, 145, 195, 16, 65, 30, 126, 194, 115, 120, 166, 97, 53, 24, 124, 7, 99, 110, 155, 195, 196, 0,
            178, 114, 68, 184, 58, 151, 26, 81, 7, 5, 6, 166, 138, 2 }
        for i = 1, 36 do eq(data.points[i], expected[i], 'slice ' .. i) end
    end)

    test('code: older version, first version and address of the planner', function()
        local data = C.decode('K0Y2CAAG8QIWfEgA38xwEA')
        eq(data.old, true); eq(data.points[15], 50); eq(next(data.mods), nil)
        data = C.decode('EKAAAAAAAAAABLAAAAAB4yAAAAAAAAAAAAAAAAAAAAAAAAAAAA')
        eq(data.old, true); eq(data.vocation, 1); eq(data.points[9], 75)
        data = C.decode(' https://www.tibia.com/community/?subtopic=wheelofdestinyplanner&code=K1Y2CAAG8QIWfEgA0w_8cOAA ')
        eq(data.points[14], 30)
    end)

    test('code: what this client wrote before the official format', function()
        local data = C.decode('D0vwAyAAAAAAAAAAAyAEsAAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAD//////////w==')
        eq(data.vocation, 4); eq(data.points[15], 50); eq(data.points[16], 50)
        eq(#data.gems, 8); eq(data.gems[2], -1)
    end)

    test('code: written and read back for the five vocations', function()
        for vocationId, letter in ipairs({ 'K', 'P', 'S', 'D', 'M' }) do
            local values = {}
            for i = 1, 36 do values[i] = (i * 37 * vocationId) % 201 end
            local code = C.encode(vocationId, values, { [1] = { 5 }, [2] = { 7, 48 }, [8] = { 1, 2, 113 } })
            eq(code:sub(1, 2), letter .. '1')
            assert(not code:find('[^%w_-]'), code)
            local data = C.decode(code)
            eq(data.vocation, vocationId)
            for i = 1, 36 do eq(data.points[i], values[i], 'slice ' .. i) end
            eq(table.concat(data.mods[8], ','), '1,2,113'); eq(table.concat(data.mods[2], ','), '7,48')
            eq(data.mods[3], nil)
        end
        g_logger.info('LUATEST CODE ' .. C.encode(1, points(FULL), {}))
    end)

    test('code: rubbish is refused', function()
        for _, code in ipairs({ '', 'K', 'K1', 'X1Y2AgDP7jAAA', 'K2Y2AgDP7jAAA', 'K1!!!!', 'K1AAAA', 'K1Y2AgDP7j', 'EKAAAA' }) do
            eq(C.decode(code), nil, code)
        end
    end)

    test('points: the slices must lead to the centre and fit the total', function()
        eq(W.isValidDistribution(points(FULL)), true)
        eq(W.isValidDistribution(points({ [15] = 49, [9] = 10 })), false, 'open slice')
        eq(W.isValidDistribution(points({ [15] = 51 })), false, 'too many')
        local fitted = W.fitPoints(points(FULL), 190)
        eq(fitted[14], 0, 'first the slice that is not full'); eq(fitted[15], 50, 'the way stays')
        local sum = 0
        for i = 1, 36 do sum = sum + fitted[i] end
        eq(sum, 190); eq(W.isValidDistribution(fitted), true)
    end)

    -- ------------------------------------------------------------ presets and the server

    local gems = { gem(1, 0, 3), gem(2, 0, 3), gem(3, 1, 5, 9), gem(4, 0, 11) }
    local own = C.encode(1, points(FULL), { [1] = { 3 } })

    test('login: the same wheel, nothing said', function()
        login({ { 'Main', own }, { 'Other', C.encode(1, points({ [15] = 50 }), {}) } })
        server(FULL, { 1 }, gems)
        eq(#boxes, 0); eq(W.currentPreset.presetName, 'Main'); eq(W.currentPreset.equipedGems[1], 1)
    end)

    test('login: the nearest preset takes the wheel of the server, with the notice once', function()
        login({ { 'Far', C.encode(1, points({ [15] = 50 }), {}) }, { 'Near', C.encode(1, points({ [15] = 50, [9] = 75 }), {}) },
            { 'No', C.encode(1, points({ [16] = 50 }), {}) } })
        server(FULL, { 1 }, gems)
        eq(W.currentPreset.presetName, 'Near'); eq(W.currentPreset.pointInvested[10], 75)
        eq(#boxes, 1); eq(boxes[1], tr('Your presets for the Wheel of Destiny had to be adjusted.'))
        eq(W.internalPreset[1].pointInvested[9], 0, 'the others stay')
        server({ [15] = 50, [9] = 75, [10] = 75 }, {}, gems)
        eq(#boxes, 0, 'once for each login')
    end)

    test('login: no preset fits, Default-Preset takes the place of the smallest', function()
        local list = {}
        for i = 1, 10 do list[i] = { 'P' .. i, C.encode(1, points({ [16] = i == 4 and 10 or 50 }), {}) } end
        login(list)
        server({ [15] = 50 }, {}, gems)
        eq(#W.internalPreset, 10); eq(W.currentPreset.presetName, 'Default-Preset')
        eq(names():find('P4', 1, true), nil); eq(#boxes, 1)
    end)

    test('login: wrong vocation, impossible points, too many points and a lost gem', function()
        login({ { 'Main', own }, { 'Druid', C.encode(4, points({}), {}) }, { 'Bad', C.encode(1, points({ [1] = 200 }), {}) },
            { 'Gem', C.encode(1, points({ [15] = 50 }), { [1] = { 40 } }) } })
        server(FULL, { 1 }, gems)
        eq(names(), 'Main,Gem'); eq(W.internalPreset[2].equipedGems[1], -1); eq(#boxes, 1)
        login({ { 'Main', own }, { 'Big', C.encode(1, points({ [15] = 50, [16] = 50, [21] = 50, [22] = 50 }), {}) } })
        server({ [15] = 50, [9] = 75 }, {}, gems, { points = 125 })
        local sum = 0
        for i = 1, 36 do sum = sum + W.internalPreset[2].pointInvested[i] end
        eq(sum, 125)
    end)

    test('gems renumbered by the server: the preset keeps its gem by the mods', function()
        login({ { 'Main', own }, { 'Gem', C.encode(1, points({ [15] = 50 }), { [1] = { 11 } }) } })
        server(FULL, { 1 }, gems)
        eq(W.internalPreset[2].equipedGems[1], 4)
        server(FULL, { 1 }, { gem(1, 0, 3), gem(2, 1, 5, 9), gem(3, 0, 11) })
        eq(W.internalPreset[2].equipedGems[1], 3)
    end)

    test("another player's wheel and the preview leave the presets alone", function()
        login({ { 'Main', own } })
        saves = 0
        server({ [16] = 50 }, {}, {}, { id = 2 })
        eq(W.internalPreset[1].exportString, own); eq(#boxes, 0); eq(saves, 0)
        server({}, {}, {}, { points = 0 })
        eq(W.internalPreset[1].exportString, own); eq(saves, 0)
        server(FULL, { 1 }, gems)
        eq(W.currentPreset.presetName, 'Main'); eq(#boxes, 0)
    end)

    test('limit of ten presets: New and Import say why', function()
        eq(manage('new'):isEnabled(), true)
        for i = 2, 10 do
            table.insert(W.internalPreset, { presetName = 'P' .. i, pointInvested = points({}), equipedGems = {} })
        end
        W.checkApplyButton()
        for _, id in ipairs({ 'new', 'import' }) do
            eq(manage(id):isEnabled(), false, id)
            eq(manage(id):getParent():getTooltip(), tr('You have reached the maximum number of presets.'), id)
        end
        for i = 10, 2, -1 do table.remove(W.internalPreset, i) end
        W.checkApplyButton()
    end)

    test('a gem change alone makes the preset dirty', function()
        eq(W.isPresetDirty(), false)
        W.equipedGems[1] = 2
        eq(W.isPresetDirty(), true)
        W.equipedGems[1] = 1
    end)

    test('import: gems by their mods, points that fit, old code with the notice', function()
        local content = wheel.newPresetWindow.contentPanel
        local function import(name, code)
            W.onImportPreset()
            content.presetName:setText(name)
            content.presetCode:setText(code)
            eq(content.ok:isEnabled(), true, 'Ok of ' .. name)
            boxes = {}
            W.onConfirmCreatePreset()
        end
        import('X', C.encode(1, points({ [15] = 50 }), { [1] = { 11 }, [2] = { 5, 9 } }))
        eq(W.currentPreset.presetName, 'X', 'a name of one letter is good')
        eq(W.equipedGems[1], 4); eq(W.equipedGems[2], 3); eq(W.pointInvested[15], 50); eq(W.pointInvested[9], 0)
        eq(#boxes, 0)
        import('Old', 'EKAAAAAAAAAABLAAAAAB4yAAAAAAAAAAAAAAAAAAAAAAAAAAAA')
        eq(W.pointInvested[9], 75); eq(#boxes, 1); eq(boxes[1]:find('^' .. tr('You have imported an older')) ~= nil or #boxes[1] > 60, true)
        W.onImportPreset()
        content.presetName:setText('Y'); content.presetCode:setText('P1Y2AgDP7jAAA')
        eq(content.ok:isEnabled(), false)
        eq(content.importTooltip:getTooltip(), tr("Export code does not match the character's vocation."))
        content.presetName:setText('X')
        eq(content.presetNameTooltip:isExplicitlyVisible(), true, 'the name repeats')
        W.onCancelConfig()
    end)

    test('wheel that can only be looked at: the new preset has its points', function()
        local presets, current = W.internalPreset, W.currentPreset
        W.internalPreset, W.currentPreset = {}, nil
        server(FULL, {}, gems, { state = 0 })
        eq(W.currentPreset.presetName, W.DEFAULT_PRESET); eq(W.currentPreset.pointInvested[15], 50)
        server(FULL, {}, gems, { state = 0 })
        eq(#W.internalPreset, 1)
        W.internalPreset, W.currentPreset = presets, current
        server(FULL, {}, gems)
    end)

    -- ------------------------------------------------------------ window

    test('tabs: closed for another player, notice of empty vessels', function()
        server(FULL, {}, gems, { id = 2 })
        eq(tab('gemMenu').tabEnabled, false); eq(tab('fragmentMenu').tabEnabled, false)
        eq(tab('gemMenu'):getTooltip(), tr('You can only access the Gem Atelier for your own Wheel of Destiny if you are in a protection zone.'))
        eq(tab('gemMenu'):getChildById('notice'):isExplicitlyVisible(), false)
        local information = wheel.wheelOfDestinyWindow.info.tabContent.information
        wheel.showInformationIdle(true)
        eq(information.inspecting:getText(), tr('This is the Wheel of Destiny of %s.', 'Bubble'))
        eq(information.inspecting:isExplicitlyVisible(), true); eq(information.help:isExplicitlyVisible(), false)
        server(FULL, {}, gems)
        eq(tab('gemMenu').tabEnabled, true)
        eq(tab('gemMenu'):getChildById('notice'):isExplicitlyVisible(), true, 'open vessels without a gem')
        W.equipedGems[1], W.equipedGems[2] = 1, 3
        W.updateFooterButtons()
        eq(tab('gemMenu'):getChildById('notice'):isExplicitlyVisible(), false)
        eq(information.inspecting:isExplicitlyVisible(), false)
    end)

    local atelier = wheel.gemAtelierWindow
    local function chosen() return atelier:getChildById('modify') end
    local function cards() return atelier:getChildById('gems'):getChildById('list') end

    test('Gem Atelier: reasons outside the zone and without Premium', function()
        premium = false
        server(FULL, { 1 }, gems, { state = 2 })
        wheel.loadMenu('gemMenu')
        cards():getChildByIndex(4).onClick()
        local text = chosen():getChildById('place'):getTooltip()
        eq(text:find(tr('Your account must have Premium status to place or remove gems from Vessels.') .. '\n' ..
            tr('You must be inside a protection zone to place or remove gems from Vessels.'), 1, true), 1)
        eq(chosen():getChildById('dismantle'):getTooltip(), tr('Your account must have Premium status to dismantle gems.') ..
            '\n' .. tr('You must be inside a protection zone to dismantle gems.'))
        eq(wheel.wheelWindow:isVisible(), true, 'window')
        local reshape = chosen():getChildById('modList'):getFirstChild():getChildById('reshape'):getTooltip()
        assert(reshape:find(tr('Your account must have Premium status to reshape gems.') .. '\n' ..
            tr('You need to be inside a protection zone to reshape gems.'), 1, true), reshape)
        local reveal = atelier:getChildById('revelation'):getChildById('reveal0'):getChildById('button'):getTooltip()
        assert(reveal:find(tr('Your account must have Premium status to reveal gems.'), 1, true), reveal)
        local locker = cards():getFirstChild():getChildById('locker')
        eq(locker:isEnabled(), false)
        eq(locker:getTooltip(), tr('You must be inside a protection zone to lock or unlock gems.'))
    end)
    step(function() end) -- the window is drawn before the first screenshot
    shot('atelier_sem_premium')

    step(function()
        test('Gem Atelier: a gem taken out only leaves its vessel when applied', function()
            premium = true
            server(FULL, { 1 }, gems)
            wheel.loadMenu('gemMenu')
            cards():getChildByIndex(1).onClick()
            eq(chosen():getChildById('dismantle'):getTooltip(), tr('The gem must be removed from its Vessel before it can be dismantled.'))
            chosen():getChildById('place').onClick()
            eq(W.equipedGems[1], -1)
            eq(chosen():getChildById('dismantle'):isEnabled(), false)
            eq(chosen():getChildById('dismantle'):getTooltip(),
                tr('Before you can dismantle the gem, you must apply the changes to your vessel configuration.'))
            cards():getChildByIndex(1).onClick()
            eq(chosen():getChildById('modList'):getChildCount(), 0, 'a second click lets the gem go')
        end)
    end)
    shot('atelier_aviso')

    step(function()
        test('Momentum: its own line and the limits', function()
            -- supreme mods 6 and 7 of the Knight are cooldown ones, here in grades II and IV
            server({ [15] = 50, [9] = 75, [10] = 75, [16] = 50, [22] = 50 , [21] = 50 }, { -1, -1, 9 }, { gem(9, 2, 1, 2, 7) }, { grades = { [7] = 3 } })
            local real = wheel.GemVessels.unlockedVessels
            wheel.GemVessels.unlockedVessels = function() return 3 end
            wheel.GemVessels.rebuildBonuses()
            local found
            for _, data in ipairs(wheel.getVesselBonus()) do
                if data.bonusType == 'momentum' then found = data end
            end
            wheel.GemVessels.unlockedVessels = real
            assert(found, 'no line')
            eq(found.value, 1, 'grade IV')
            wheel.loadMenu('wheelMenu')
            for _, id in ipairs({ 'summary', 'convictionPerks', 'vessels' }) do
                local tip = wheel.wheelOfDestinyWindow[id].headerInfo:getTooltip()
                assert(tip:find('50%', 1, true) and not tip:find('%%', 1, true), tip)
            end
        end)
    end)
    step(function()
        test('closed tab: whole icon in every state', function()
            local bar = wheel.wheelWindow.mainPanel.wheelMenu.info.presetTabBar
            local info, manage = bar:getChildById('informationButton'), bar:getChildById('managePresetsButton')
            local function clip(button, y, width)
                local rect = button:getImageClip()
                eq(rect.x .. ' ' .. rect.y .. ' ' .. rect.width .. ' ' .. rect.height, '0 ' .. y .. ' ' .. width .. ' 34')
            end
            wheel.toggleTabBarButtons('managePresetsButton')
            clip(manage, 0, 174); clip(info, 0, 34)
            wheel.toggleTabBarButtons('informationButton')
            clip(info, 0, 174); clip(manage, 0, 34)
            manage:setEnabled(false); clip(manage, 68, 34)
            manage:setEnabled(true); clip(manage, 0, 34)
        end)
    end)
    shot('roda')
    step(function()
        wheel.toggleTabBarButtons('managePresetsButton')
        W.configurePresets()
    end)
    shot('presets')
    step(function() wheel.toggleSummary() end)
    step(function()
        test('Momentum in the summary, with its sign and percent', function()
            local found
            for _, row in ipairs(wheel.wheelOfDestinyWindow.summary.tabContent:getChildren()) do
                if row.perk and row.perk:getText() == wheel.wheelText('Momentum') then found = row.value:getText() end
            end
            eq(found, '+1%')
        end)
    end)
    shot('resumo')
    step(function()
        wheel.toggleSummary()
        premium = false
        server(FULL, {}, gems, { id = 2 })
        wheel.toggleTabBarButtons('informationButton')
    end)
    shot('outro_jogador')
    step(function()
        premium = true
        wheel.displayInfoBox = realInfo
        login({ { 'Near', C.encode(1, points({ [15] = 50, [9] = 75 }), {}) } })
        server(FULL, {}, gems)
    end)
    shot('ajustados')
    step(function()
        test('the wheel comes back when the notice is closed', function()
            for _, w in ipairs(g_ui.getRootWidget():getChildren()) do
                if w:getClassName() == 'UIMessageBox' then w:destroy() end
            end
            eq(wheel.wheelWindow:isVisible(), true)
        end)
        test('no wheel: the box offers the preview', function()
            local buttons, text
            local real = wheel.displayGeneralBox
            wheel.displayGeneralBox = function(_, message, options) buttons, text = options, message; return { destroy = function() end } end
            W.onDestinyWheel(1, 0, 0, 0, 0, 0, {}, {}, {}, {}, {}, {}, 0)
            wheel.displayGeneralBox = real
            eq(#buttons, 2)
            assert(text:find(tr('Click on "%s" to see a preview of the Wheel of Destiny for your vocation.', tr('Ok')), 1, true), text)
            buttons[1].callback()
            eq(W.isPreview, true); eq(wheel.wheelWindow:isVisible(), true)
            vocation = 0
            wheel.displayGeneralBox = function(_, _, options) buttons = options; return { destroy = function() end } end
            W.onDestinyWheel(1, 0, 0, 0, 0, 0, {}, {}, {}, {}, {}, {}, 0)
            wheel.displayGeneralBox = real
            eq(#buttons, 1, 'without a vocation')
            buttons[1].callback()
            vocation = 11
        end)
        W.onDestinyWheel(1, 0, 0, 0, 0, 0, {}, {}, {}, {}, {}, {}, 0)
    end)
    shot('sem_roda')
end

function init()
    scheduleEvent(function()
        local ok, err = pcall(run)
        if not ok then report('setup', false, err) end
        local index = 0
        local function nextStep()
            index = index + 1
            if not steps[index] then
                g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
                scheduleEvent(function() g_app.exit() end, 300)
                return
            end
            local okStep, errStep = pcall(steps[index])
            if not okStep then report('step ' .. index, false, errStep) end
            scheduleEvent(nextStep, 450)
        end
        nextStep()
    end, 2500)
end

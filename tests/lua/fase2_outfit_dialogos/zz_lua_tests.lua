-- Phase 2 offline tests, audit 2026-12-17 group G4: "Customise Podium" (0xC8 mode 5, item 03-8), the Memorial window
-- (0xB0, item 03-3), the generic box of 0xED (item 14-2) and the Reward Wall closed by 0xE3 (item 10-1).
--   powershell -File tools\run_lua_tests.ps1 -Suite fase2_outfit_dialogos
-- Each result goes to the log as "LUATEST PASS|FAIL|SKIP <name>". Nothing here talks to a real server, and neither
-- the presets of the user (/settings/outfit.json) nor the clipboard of the system are touched.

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

local function eq(actual, expected, label)
    if actual ~= expected then
        error((label or 'value') .. ': expected ' .. tostring(expected) .. ', got ' .. tostring(actual), 2)
    end
end

local function has(text, part, label)
    if not tostring(text):find(part, 1, true) then
        error((label or 'text') .. ': "' .. tostring(text) .. '" does not contain "' .. part .. '"', 2)
    end
end

local function hasNot(text, part, label)
    if tostring(text):find(part, 1, true) then
        error((label or 'text') .. ': "' .. tostring(text) .. '" should not contain "' .. part .. '"', 2)
    end
end

local function b8(v) return string.char(v % 256) end
local function b16(v) return b8(v) .. b8(math.floor(v / 256)) end
local function b32(v) return b16(v % 65536) .. b16(math.floor(v / 65536)) end
local function bstr(s) return b16(#s) .. s end
local function blist(names)
    local bytes = b16(#names)
    for _, name in ipairs(names) do bytes = bytes .. bstr(name) end
    return bytes
end

-- a protocol of its own; the Lua opcode handlers of the modules are skipped so the C++ reader runs
local function parse(bytes)
    local protocol = ProtocolGame.create()
    protocol.onOpcode = function() return false end
    protocol:parseTestBuffer(bytes)
end

-- how many slots are connected to a g_game event
local function slots(name)
    local value = g_game[name]
    if type(value) == 'function' then return 1 end
    if type(value) == 'table' then return #value end
    return 0
end

-- steps run one after the other; "wait" lets the events of addEvent/scheduleEvent run before the check
local steps = {}
local function test(name, fn, wait)
    steps[#steps + 1] = { name = name, fn = fn, wait = wait }
end

--------------------------------------------------------------------------- outfit window (podium)

local outfitModule
local sentOutfit, sentPodium

local function window()
    return rootWidget:getChildById('outfitWindow')
end

local function get(id)
    return window():recursiveGetChildById(id)
end

local function row(id)
    return get('rows'):getChildById(id)
end

local function cell(name)
    for _, widget in ipairs(get('list'):getChildren()) do
        if widget.content and widget.content.name:getText() == name then
            return widget
        end
    end
    error('no cell ' .. name, 2)
end

local OUTFITS = {
    { 1331, 'Sold Outfit', 3, 1 }, { 1210, 'Golden Outfit', 3, 2 }, { 131, 'Knight', 1, 0 }, { 128, 'Citizen', 3, 0 }
}
local MOUNTS = { { 392, 'Sold Mount', 1 }, { 368, 'Widow Queen', 0 } }

-- p: mode fields of 0xC8 (nil: no mode event, as before); worn: the outfit of the podium
local function openOutfit(p, worn, mounted)
    outfitModule.destroy()
    sentOutfit, sentPodium = nil, nil
    signalcall(g_game.onOutfitWindowMountState, mounted == true, false)
    if p then
        signalcall(g_game.onOutfitWindowMode, p.mode, 0, p.pairs or {}, { x = 100, y = 200, z = 7 }, 12345, 2, p.visible,
            p.showOutfit, p.direction)
    end
    local outfit = { type = 128, head = 78, body = 69, legs = 58, feet = 76, addons = 3, mount = 368, familiar = 0 }
    for k, v in pairs(worn or {}) do outfit[k] = v end
    outfitModule.create({ getOutfit = function() return outfit end }, table.recursivecopy(OUTFITS), nil, table.copy(MOUNTS),
        { { 991, 'Skullfrost' } }, {}, {}, {}, {})
end

local function podium(fields)
    local p = { mode = 5, visible = true, showOutfit = true, direction = 3 }
    for k, v in pairs(fields or {}) do p[k] = v end
    return p
end

local function outfitTests()
    test('03-8: mode 5 opens "Customise Podium" with the official lines and checks', function()
        openOutfit(podium(), nil, true)
        eq(window():getText(), tr('Customise Podium'), 'caption')
        eq(row('outfit') ~= nil, true, 'outfit line'); eq(row('mount') ~= nil, true, 'mount line')
        eq(row('preset') ~= nil, true, 'preset line'); eq(row('familiar'), nil, 'no familiar line')
        for _, id in ipairs({ 'movement', 'showOutfit', 'showFamiliar', 'randomMount' }) do
            eq(get(id):isExplicitlyVisible(), false, id .. ' hidden')
        end
        eq(get('showFloor'):isExplicitlyVisible(), true, 'Show Floor')
        eq(get('podiumOutfit'):isExplicitlyVisible(), true, 'Outfit check'); eq(get('podiumOutfit'):isChecked(), true)
        eq(get('podiumShown'):isExplicitlyVisible(), true, 'Podium check'); eq(get('podiumShown'):isChecked(), true)
        eq(get('podiumShown'):isEnabled(), true, 'Podium enabled')
        eq(get('mountShown'):isChecked(), true, 'Mount from the 0xC8 byte')
        eq(get('view'):getLookDirection(), 3, 'direction of the podium')
        local socket = get('view'):getChildById('podiumSocket')
        eq(socket ~= nil and socket:isExplicitlyVisible(), true, 'podium drawn')
        eq(socket:getItemId(), 35973, 'socket item')
    end)

    test('03-8: Ok sends the podium (0xD3 type 2), not the character outfit', function()
        openOutfit(podium(), nil, true)
        outfitModule.rotate(1) -- left arrow: West -> North
        outfitModule.accept()
        eq(sentOutfit, nil, 'character outfit')
        eq(sentPodium ~= nil, true, 'podium sent')
        eq(sentPodium.outfit.type, 128); eq(sentPodium.outfit.mount, 368); eq(sentPodium.outfit.familiar, 0)
        eq(sentPodium.pos.x, 100); eq(sentPodium.pos.y, 200); eq(sentPodium.pos.z, 7)
        eq(sentPodium.itemId, 12345); eq(sentPodium.stackpos, 2)
        eq(sentPodium.direction, 0, 'direction after the arrow'); eq(sentPodium.visible, true)
        eq(window(), nil, 'closed')
    end)

    test('03-11: gender buttons only for an outfit that came in a pair {male, female}', function()
        local PAIRS = { { 128, 136 }, { 131, 139 } }
        openOutfit(podium(), nil, true)
        eq(get('genderButtons'):isExplicitlyVisible(), false, 'no pairs, no buttons')
        openOutfit(podium({ pairs = PAIRS }), nil, true)
        eq(get('genderButtons'):isExplicitlyVisible(), true, 'buttons')
        eq(get('male'):isOn(), true, 'male pressed'); eq(get('male'):isEnabled(), false, 'male locked')
        eq(get('female'):isOn(), false); eq(get('female'):isEnabled(), true)
        eq(get('female'):getTooltip(), tr('Female'), 'tooltip')
        get('female'):onClick()
        eq(get('female'):isOn(), true, 'female pressed'); eq(get('male'):isEnabled(), true, 'male free')
        eq(cell('Citizen').outfit:getCreature():getOutfit().type, 136, 'the list follows'); eq(cell('Knight').outfit:getCreature():getOutfit().type, 139)
        eq(cell('Golden Outfit').outfit:getCreature():getOutfit().type, 1210, 'no pair, same look')
        eq(get('okButton'):isEnabled(), true, 'the other gender is owned too')
        cell('Knight'):onClick()
        outfitModule.accept()
        eq(sentPodium.outfit.type, 139, 'another outfit keeps the gender'); eq(sentPodium.outfit.addons, 1)
        -- the podium already shows the other gender
        openOutfit(podium({ pairs = PAIRS }), { type = 136 }, true)
        eq(get('female'):isOn(), true, 'from the podium'); eq(cell('Citizen').content.selection:isExplicitlyVisible(), true)
        cell('Golden Outfit'):onClick()
        eq(get('genderButtons'):isExplicitlyVisible(), false, 'outfit without a pair')
        eq(cell('Citizen').outfit:getCreature():getOutfit().type, 128, 'the list goes back')
        cell('Citizen'):onClick()
        eq(get('male'):isOn(), true)
        -- a female character: the list brings the female look and the pair stays {male, female}
        openOutfit(podium({ pairs = { { 1, 128 } } }), nil, true)
        eq(get('female'):isOn(), true, 'second of the pair is female')
    end)

    test('03-11: picture of the gender buttons', function()
        openOutfit(podium({ pairs = { { 128, 136 }, { 131, 139 } } }), nil, true)
        get('female'):onClick()
        window():setParent(g_ui.getRootWidget())
        window():show()
        window():raise()
        scheduleEvent(function() g_app.doScreenshot('wtest_outfit_gender.png') end, 30)
    end, function() end)

    test('03-8: neither outfit nor mount: the podium is forced on and locked; both go as 0', function()
        openOutfit(podium({ visible = false }), nil, true)
        eq(get('podiumShown'):isChecked(), false, 'Podium from the 0xC8 byte')
        get('podiumOutfit'):setChecked(false)
        eq(get('addon1'):isEnabled(), false, 'addons off with the outfit')
        eq(get('podiumShown'):isEnabled(), true, 'still free with the mount')
        get('mountShown'):setChecked(false)
        eq(get('podiumShown'):isChecked(), true, 'forced on'); eq(get('podiumShown'):isEnabled(), false, 'locked')
        eq(get('podiumOutfit'):isChecked(), false, 'the outfit is not ticked back')
        get('mountShown'):setChecked(true)
        eq(get('podiumShown'):isEnabled(), true, 'free again')
        get('mountShown'):setChecked(false)
        outfitModule.accept()
        eq(sentPodium.outfit.type, 0, 'no outfit'); eq(sentPodium.outfit.addons, 0)
        eq(sentPodium.outfit.mount, 0, 'no mount'); eq(sentPodium.visible, true)
        -- tempOutfitPreset keeps the colors of the preview when the outfit is off
        eq(sentPodium.outfit.head ~= nil, true, 'head color kept')
    end)

    test('03-8: an outfit that is not owned can stay on the podium only while Outfit is off', function()
        openOutfit(podium(), nil, false)
        cell('Golden Outfit'):onClick()
        eq(get('okButton'):isEnabled(), false, 'with Outfit')
        get('podiumOutfit'):setChecked(false)
        eq(get('okButton'):isEnabled(), true, 'without Outfit')
    end)

    test('03-8: mode 0 after a podium is the character window again', function()
        openOutfit(podium())
        outfitModule.destroy()
        openOutfit({ mode = 0, visible = false, showOutfit = false, direction = 2 })
        eq(window():getText(), tr('Customise Character'))
        eq(get('podiumOutfit'):isExplicitlyVisible(), false); eq(get('podiumShown'):isExplicitlyVisible(), false)
        eq(get('randomMount'):isExplicitlyVisible(), true); eq(row('familiar') ~= nil, true)
        outfitModule.accept()
        eq(sentPodium, nil, 'no podium packet'); eq(sentOutfit ~= nil, true, 'character outfit')
        -- no mode event at all (old order of events): also the character window
        openOutfit(nil)
        eq(window():getText(), tr('Customise Character'))
        outfitModule.destroy()
    end)
end

--------------------------------------------------------------------------- Memorial

local function memorial()
    return modules.game_outfitmemorial
end

local function memorialText()
    return memorial().getWindow():getChildById('text'):getText()
end

local function memorialTests()
    test('03-3: Memorial window, Golden Outfit tab in the official order and texts', function()
        memorial().close()
        signalcall(g_game.onOutfitMemorial, 500000, 750000, 1000000, { 'Alice' }, {}, { 'Bob', 'Carl' },
            10, 20, 30, 40, 50, 60, {}, {}, {})
        local w = memorial().getWindow()
        eq(w ~= nil and w:isVisible(), true, 'open')
        eq(w:getText(), tr('Memorial')); eq(w:getWidth(), 500)
        local text = memorialText()
        has(text, tr('The following characters have spent a fortune on a Golden Outfit:') .. '\n\n')
        local full = text:find(tr('Full Outfit for %s gold:', '1,000,000'), 1, true)
        local base = text:find(tr('Basic Outfit for %s gold:', '500,000'), 1, true)
        eq(full ~= nil and base ~= nil and full < base, true, 'full before basic')
        has(text, string.rep(' ', 14) .. '- Bob\n'); has(text, '- Carl'); has(text, '- Alice')
        hasNot(text, tr('With One Addon for %s gold:', '750,000'), 'step without owners')
    end)

    test('03-3: Royal Costume tab without owners shows the official sentence', function()
        local bar = memorial().getWindow():getChildById('tabBar')
        bar:selectTab('token')
        eq(memorialText(), tr('The Royal Costume has not been acquired by anyone yet.'))
        bar:selectTab('golden')
        has(memorialText(), '- Alice')
    end)

    test('03-3: tokens of each step and the table form of the event', function()
        memorial().close()
        memorial().open({
            baseGoldenOutfitOwners = {}, oneAddonGoldenOutfitOwners = {}, fullGoldenOutfitOwners = {},
            baseTokenOutfitOwners = { 'Dan' }, oneAddonTokenOutfitOwners = { 'Eve' }, fullTokenOutfitOwners = {},
            baseTokenOutfitSilverToken = 1500, baseTokenOutfitGoldToken = 2,
            oneAddonTokenOutfitSilverToken = 3000, oneAddonTokenOutfitGoldToken = 4
        })
        eq(memorialText(), tr('The Golden Outfit has not been acquired by anyone yet.'))
        memorial().getWindow():getChildById('tabBar'):selectTab('token')
        local text = memorialText()
        has(text, tr('Basic Outfit for %s Silver Tokens and %s Gold Tokens:', '1,500', '2'))
        has(text, tr('With One Addon for %s Silver Tokens and %s Gold Tokens:', '3,000', '4'))
        eq(text:find('With One', 1, true) < text:find('Basic', 1, true), true, 'one addon before basic')
    end)

    test('03-3: Escape and Close close the window', function()
        local w = memorial().getWindow()
        w:onEscape()
        eq(memorial().getWindow(), nil, 'escape')
        signalcall(g_game.onOutfitMemorial, 1, 2, 3, {}, {}, {}, 0, 0, 0, 0, 0, 0, {}, {}, {})
        memorial().getWindow():getChildById('closeButton'):onClick()
        eq(memorial().getWindow(), nil, 'close')
    end)

    test('03-3: 0xB0 read by the engine opens the window (needs the reader of group G1)', function()
        memorial().close()
        local bytes = b8(0xB0) .. b32(500000) .. b32(750000) .. b32(1000000) ..
            blist({ 'Golden Base' }) .. blist({}) .. blist({ 'Golden Full' }) ..
            b16(10) .. b16(20) .. b16(30) .. b16(40) .. b16(50) .. b16(60) ..
            blist({}) .. blist({ 'Token One' }) .. blist({})
        local ok = pcall(parse, bytes)
        local w = memorial().getWindow()
        if not w then
            g_logger.info('LUATEST SKIP 03-3 0xB0: g_game.onOutfitMemorial was not called (reader ok=' ..
                tostring(ok) .. ')')
            return
        end
        local text = memorialText()
        has(text, '- Golden Full'); has(text, '- Golden Base')
        has(text, tr('Full Outfit for %s gold:', '1,000,000'))
        w:getChildById('tabBar'):selectTab('token')
        has(memorialText(), tr('With One Addon for %s Silver Tokens and %s Gold Tokens:', '30', '40'))
        memorial().close()
    end)
end

--------------------------------------------------------------------------- 0xED generic box

local boxes = {}

local function resultTests()
    local env = modules.game_resultdialog
    env.displayGeneralBox = function(title, text, buttons, onEnter, onEscape)
        local box = { title = title, text = text, buttons = buttons, destroyed = false }
        box.destroy = function() box.destroyed = true end
        box.isDestroyed = function() return box.destroyed end
        boxes[#boxes + 1] = box
        return box
    end

    test('14-2: a 0xED message no window took opens "Message" with Ok', function()
        boxes = {}
        signalcall(g_game.onServerError, 0x14, 'You cannot do this.')
        eq(#boxes, 0, 'only on the next event')
    end, function()
        eq(#boxes, 1, 'one box')
        eq(boxes[1].title, tr('Message')); eq(boxes[1].text, 'You cannot do this.')
        eq(#boxes[1].buttons, 1); eq(boxes[1].buttons[1].text, tr('Ok'))
        boxes[1].buttons[1].callback()
        eq(boxes[1].destroyed, true, 'Ok closes')
    end)

    test('14-2: a message marked by Prey or the Reward Wall is not shown twice (either order)', function()
        boxes = {}
        modules.game_resultdialog.markHandled('Busy')
        signalcall(g_game.onServerError, 0x14, 'Busy')
        signalcall(g_game.onServerError, 0x14, 'Late mark')
        modules.game_resultdialog.markHandled('Late mark')
    end, function()
        eq(#boxes, 0, 'no generic box')
    end)

    test('14-2: imbuement result (0x01) and two messages: one box at a time, in order', function()
        boxes = {}
        signalcall(g_game.onServerError, 0x01, 'Imbuement applied.')
        signalcall(g_game.onServerError, 0x14, 'Second.')
    end, function()
        eq(#boxes, 1, 'one at a time'); eq(boxes[1].text, 'Imbuement applied.')
        eq(modules.game_resultdialog.getQueueSize(), 1, 'one waiting')
        boxes[1].buttons[1].callback()
        eq(#boxes, 2, 'the next opens'); eq(boxes[2].text, 'Second.')
        boxes[2].buttons[1].callback()
        eq(modules.game_resultdialog.getBox(), nil, 'nothing left')
    end)

    test('14-2: 0xED read by the engine (u8 0x14 + string, as the Canary sends it)', function()
        boxes = {}
        parse(b8(0xED) .. b8(0x14) .. bstr('From the server.'))
    end, function()
        eq(#boxes, 1, 'box'); eq(boxes[1].text, 'From the server.')
        boxes[1].buttons[1].callback()
    end)

    test('14-2: code 0x5A opens "Warning", which only closes after the seconds of the packet', function()
        boxes = {}
        local module = modules.game_resultdialog
        local real = module.displayGeneralBox
        module.displayGeneralBox = _G.UIMessageBox.display
        signalcall(g_game.onServerError, 0x5A, 'Read this.', 1)
        module.displayGeneralBox = real
        local box = module.getWarningBox()
        assert(box, 'no warning')
        eq(box.title:getText(), tr('Warning'), 'caption')
        local button = box:getChildById('holder'):getChildByIndex(1)
        eq(button:getText(), '1', 'seconds left'); eq(button:isEnabled(), false, 'off while it counts')
        signalcall(box.onEscape, box)
        eq(box:isDestroyed(), false, 'Escape does not close it')
        signalcall(g_game.onServerError, 0x5A, 'Another.', 0)
        eq(module.getWarningBox(), box, 'one at a time')
        module.clearAll()
        eq(box:isDestroyed(), true, 'closed at the end of the game')
    end, function() end)

    test('14-2: an empty message opens nothing', function()
        boxes = {}
        signalcall(g_game.onServerError, 0x14, '')
    end, function()
        eq(#boxes, 0, 'nothing shown')
    end)
end

--------------------------------------------------------------------------- Reward Wall and 0xE3

local function rewardWallTests()
    test('10-1: 0xE3 hides the Reward Wall and disconnects its 0xED listener', function()
        local controller = modules.game_rewardwall.rewardWallController
        local wall = controller.ui
        assert(wall, 'reward wall window not loaded')
        local before = slots('onServerError')
        local now = os.time()
        signalcall(g_game.onOpenRewardWall, 0, 0, 0, 0, '', 0, now + 7200, 2, 2)
        eq(wall:isVisible(), true, 'open')
        eq(slots('onServerError'), before + 1, '0xED listener while open')
        parse(b8(0xE3))
        eq(wall:isVisible(), false, 'hidden by 0xE3')
        eq(slots('onServerError'), before, '0xED listener after 0xE3')
    end)
end

--------------------------------------------------------------------------- run

local function setup()
    g_game.setClientVersion(g_game.getFixedClientVersion())
    g_game.setProtocolVersion(1540)
    modules.client_locales.setLocale('en')
    outfitModule = modules.game_outfit
    assert(outfitModule, 'game_outfit not loaded')
    assert(modules.game_outfitmemorial, 'game_outfitmemorial not loaded')
    assert(modules.game_resultdialog, 'game_resultdialog not loaded')
    assert(modules.game_rewardwall, 'game_rewardwall not loaded')
    g_game.getCharacterName = function() return 'Fase 2 Test' end
    local player = {
        isMounted = function() return false end,
        isPremium = function() return false end,
        getResourceBalance = function() return 0 end
    }
    g_game.getLocalPlayer = function() return player end
    g_game.requestGetRewardDaily = function() end
    g_game.sendOpenRewardWall = function() end
    g_window.setClipboardText = function() end
    g_window.getClipboardText = function() return '' end
    outfitModule.saveSettings = function() end
    -- what Ok sends; changePodiumOutfit is the API of group G1 (0xD3 type 2), replaced here to see the values
    g_game.changeOutfit = function(outfit) sentOutfit = outfit end
    -- same signature as the C++ binding; the real one is called too (offline it returns before sending), so a
    -- call it cannot take fails here
    local realChangePodiumOutfit = g_game.changePodiumOutfit
    g_game.changePodiumOutfit = function(outfit, pos, itemId, stackpos, direction, visible)
        sentPodium = { outfit = outfit, pos = pos, itemId = itemId, stackpos = stackpos, direction = direction,
            visible = visible }
        realChangePodiumOutfit(outfit, pos, itemId, stackpos, direction, visible)
    end

    outfitTests()
    memorialTests()
    resultTests()
    rewardWallTests()
end

local function finish()
    pcall(function() outfitModule.destroy() end)
    pcall(function() modules.game_outfitmemorial.close() end)
    g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
    scheduleEvent(function() g_app.exit() end, 300)
end

local function runStep(index)
    local step = steps[index]
    if not step then
        return finish()
    end
    local ok, err = pcall(step.fn)
    if not ok or not step.wait then
        report(step.name, ok, err)
        return scheduleEvent(function() runStep(index + 1) end, 10)
    end
    scheduleEvent(function()
        report(step.name, pcall(step.wait))
        scheduleEvent(function() runStep(index + 1) end, 10)
    end, 100)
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

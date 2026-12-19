-- Phase 3 offline tests, audit 2026-12-17 item 03-8 (hireling): the outfit window in the mode HirelingSelectOutfit
-- of OutfitDialog.qml / outfitdialog.js (0xC8 mode 3 with the u32 hireling id) and its Ok, 0xD3 type 1 through
-- g_game.changeHirelingOutfit(outfit, hirelingId).
--   powershell -File tools\run_lua_tests.ps1 -Suite fase3_hireling
-- Each result goes to the log as "LUATEST PASS|FAIL|SKIP <name>". Nothing here talks to a real server, and neither
-- the presets of the user (/settings/outfit.json) nor the clipboard of the system are touched.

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

local function b8(v) return string.char(v % 256) end
local function b16(v) return b8(v) .. b8(math.floor(v / 256)) end
local function b32(v) return b16(v % 65536) .. b16(math.floor(v / 65536)) end
local function bstr(s) return b16(#s) .. s end

-- a protocol of its own; the Lua opcode handlers of the modules are skipped so the C++ reader runs
local function parse(bytes)
    local protocol = ProtocolGame.create()
    protocol.onOpcode = function() return false end
    protocol:parseTestBuffer(bytes)
end

local steps = {}
local function test(name, fn)
    steps[#steps + 1] = { name = name, fn = fn }
end

--------------------------------------------------------------------------- outfit window (hireling)

local outfitModule
local sentOutfit, sentPodium, sentHireling
local realChangeHirelingOutfit

-- largest u32 the server can send, so a value read or kept as a signed or 16-bit number is caught
local HIRELING_ID = 4000000000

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

-- the dresses of the hireling ({id, name, addons, mode, offerId}); one sold in the Store to see Ok locked
local OUTFITS = { { 1107, 'Hireling Banker', 0, 0 }, { 1108, 'Hireling Cook', 0, 0 }, { 1109, 'Hireling Trader', 0, 1, 77 } }
local MOUNTS = { { 368, 'Widow Queen', 0 } }

-- mode/modeValue as parseOpenOutfitWindow passes them (onOutfitWindowMode), then onOpenOutfitWindow
local function openOutfit(mode, modeValue, worn, mounts)
    outfitModule.destroy()
    sentOutfit, sentPodium, sentHireling = nil, nil, nil
    signalcall(g_game.onOutfitWindowMountState, true, true)
    signalcall(g_game.onOutfitWindowMode, mode, modeValue or 0, {}, { x = 0, y = 0, z = 0 }, 0, 0, false, false, 2)
    local outfit = { type = 1107, head = 10, body = 20, legs = 30, feet = 40, addons = 0, mount = 0, familiar = 0 }
    for k, v in pairs(worn or {}) do outfit[k] = v end
    outfitModule.create({ getOutfit = function() return outfit end }, table.copy(OUTFITS), nil,
        table.copy(mounts or {}), { { 991, 'Skullfrost' } }, {}, {}, {}, {})
end

local function outfitTests()
    test('03-8: mode 3 opens "Customise Hireling" with the outfit line alone and Close', function()
        openOutfit(3, HIRELING_ID, nil, MOUNTS)
        eq(window():getText(), tr('Customise Hireling'), 'caption (hireling_select_outfit_caption)')
        eq(get('cancelButton'):getText(), tr('Close'), 'second button (close)')
        eq(get('okButton'):isExplicitlyVisible(), true, 'Ok shown in HirelingSelectOutfit')
        eq(row('outfit') ~= nil, true, 'outfit line')
        for _, id in ipairs({ 'mount', 'familiar', 'preset', 'wings', 'auras', 'effects', 'shaders' }) do
            eq(row(id), nil, 'no ' .. id .. ' line')
        end
        eq(#get('rows'):getChildren(), 1, 'one line')
    end)

    test('03-8: Preview has Show Floor alone; Configure says "Nothing to configure"', function()
        openOutfit(3, HIRELING_ID, nil, MOUNTS)
        eq(get('showFloor'):isExplicitlyVisible(), true, 'Show Floor')
        for _, id in ipairs({ 'movement', 'showOutfit', 'showFamiliar' }) do
            eq(get(id):isExplicitlyVisible(), false, id .. ' hidden (upper checks)')
        end
        for _, id in ipairs({ 'podiumOutfit', 'addon1', 'addon2', 'mountShown', 'randomMount', 'podiumShown' }) do
            eq(get(id):isExplicitlyVisible(), false, id .. ' hidden (lower checks)')
        end
        eq(get('noConfiguration'):isExplicitlyVisible(), true, 'outfit_no_configuration shown')
        eq(get('noConfiguration'):getText(), tr('Nothing to configure'), 'text of outfit_no_configuration')
        -- the outfit is always shown, the mount never, even when 0xC8 says mounted
        eq(get('showOutfit'):isChecked(), true, 'outfit shown')
        eq(get('mountShown'):isChecked(), false, 'no mount')
        eq(get('randomMount'):isChecked(), false, 'no random mount')
        eq(get('movement'):isChecked(), false, 'no movement')
        eq(get('showFamiliar'):isChecked(), false, 'no familiar')
    end)

    test('03-8: Ok sends 0xD3 type 1 through changeHirelingOutfit with the u32 id of 0xC8', function()
        openOutfit(3, HIRELING_ID, nil, MOUNTS)
        cell('Hireling Cook'):onClick()
        eq(get('okButton'):isEnabled(), true, 'Ok with an owned dress')
        outfitModule.accept()
        eq(sentOutfit, nil, 'character outfit not sent')
        eq(sentPodium, nil, 'podium not sent')
        eq(sentHireling ~= nil, true, 'hireling sent')
        eq(sentHireling.id, HIRELING_ID, 'hireling id')
        local outfit = sentHireling.outfit
        eq(outfit.type, 1108, 'looktype')
        eq(outfit.head, 10); eq(outfit.body, 20); eq(outfit.legs, 30); eq(outfit.feet, 40)
        eq(outfit.addons, 0, 'addons')
        eq(outfit.mount, 0, 'no mount'); eq(outfit.familiar, 0, 'no familiar')
        eq(window(), nil, 'closed')
    end)

    test('03-8: a dress sold in the Store cannot be confirmed', function()
        openOutfit(3, HIRELING_ID)
        cell('Hireling Trader'):onClick()
        eq(get('okButton'):isEnabled(), false, 'Ok locked')
        outfitModule.accept()
        eq(sentHireling, nil, 'nothing sent')
        eq(window() ~= nil, true, 'still open')
    end)

    test('03-8: without g_game.changeHirelingOutfit Ok sends nothing else and keeps the window', function()
        openOutfit(3, 7)
        local stub = g_game.changeHirelingOutfit
        g_game.changeHirelingOutfit = nil
        local ok, err = pcall(outfitModule.accept)
        g_game.changeHirelingOutfit = stub
        eq(ok, true, 'no error: ' .. tostring(err))
        eq(sentOutfit, nil, 'character outfit not sent')
        eq(window() ~= nil, true, 'still open')
        outfitModule.destroy()
    end)

    test('03-8: mode 0 after a hireling is the character window again', function()
        openOutfit(3, HIRELING_ID, nil, MOUNTS)
        outfitModule.destroy()
        openOutfit(0, 0, nil, MOUNTS)
        eq(window():getText(), tr('Customise Character'), 'caption')
        eq(get('cancelButton'):getText(), tr('Cancel'), 'Cancel')
        eq(get('noConfiguration'):isExplicitlyVisible(), false, 'no "Nothing to configure"')
        for _, id in ipairs({ 'movement', 'showOutfit', 'addon1', 'addon2', 'mountShown', 'randomMount' }) do
            eq(get(id):isExplicitlyVisible(), true, id .. ' shown')
        end
        eq(row('mount') ~= nil, true, 'mount line'); eq(row('preset') ~= nil, true, 'preset line')
        outfitModule.accept()
        eq(sentHireling, nil, 'no hireling packet'); eq(sentOutfit ~= nil, true, 'character outfit')
    end)

    -- 0xC8 in the official 15.40 layout (pacotes 1540/servidor_para_cliente/jogador/0xC8_OUTFIT.txt): the Canary
    -- writes it in data/libs/systems/hireling.lua, Player:sendHirelingOutfitWindow (rewritten in the same Phase 3 by
    -- the protocol group: mode 3 + u32 hireling id after "is mounted", without the OTCR wing/aura/effect/shader fields)
    test('03-8: official 0xC8 mode 3 bytes open the hireling window with the u32 id', function()
        outfitModule.destroy()
        sentHireling = nil
        local bytes = b8(0xC8)
            .. b16(1107) .. b8(10) .. b8(20) .. b8(30) .. b8(40) .. b8(0) -- looktype, colours, addons
            .. b16(0) .. b8(0) .. b8(0) .. b8(0) .. b8(0)                -- mount and its colours
            .. b16(0)                                                    -- familiar
            .. b16(2)                                                    -- outfits
            .. b16(1107) .. bstr('Hireling Banker') .. b8(0) .. b8(0)    -- id, name, addons, mode 0
            .. b16(1108) .. bstr('Hireling Cook') .. b8(0) .. b8(0)
            .. b16(0)                                                    -- mounts
            .. b16(0)                                                    -- familiars
            .. b8(3) .. b8(0)                                            -- mode 3, not mounted
            .. b32(HIRELING_ID)                                          -- hireling id
        parse(bytes)
        assert(window(), 'window not opened')
        eq(window():getText(), tr('Customise Hireling'), 'caption')
        eq(row('mount'), nil, 'no mount line')
        outfitModule.accept()
        eq(sentHireling ~= nil, true, 'hireling sent')
        eq(sentHireling.id, HIRELING_ID, 'id read as u32 and kept')
    end)
end

--------------------------------------------------------------------------- run

local function setup()
    g_game.setClientVersion(g_game.getFixedClientVersion())
    g_game.setProtocolVersion(1540)
    -- the official layout of 0xC8; the OTCR extension of the Canary is not under test here
    g_game.disableFeature(GameWingsAurasEffectsShader)
    modules.client_locales.setLocale('en')
    outfitModule = modules.game_outfit
    assert(outfitModule, 'game_outfit not loaded')
    g_game.getCharacterName = function() return 'Fase 3 Test' end
    local player = {
        isMounted = function() return false end,
        isPremium = function() return false end,
        getResourceBalance = function() return 0 end
    }
    g_game.getLocalPlayer = function() return player end
    g_window.setClipboardText = function() end
    g_window.getClipboardText = function() return '' end
    outfitModule.saveSettings = function() end
    g_game.changeOutfit = function(outfit) sentOutfit = outfit end
    g_game.changePodiumOutfit = function(outfit) sentPodium = outfit end
    -- contract of the protocol group (0xD3 type 1); the real binding is called too when it exists (offline it
    -- returns before sending), so a call it cannot take fails here
    realChangeHirelingOutfit = g_game.changeHirelingOutfit
    if not realChangeHirelingOutfit then
        skipped = skipped + 1
        g_logger.info('LUATEST SKIP real g_game.changeHirelingOutfit not bound yet: only the stub is called')
    end
    g_game.changeHirelingOutfit = function(outfit, hirelingId)
        sentHireling = { outfit = outfit, id = hirelingId }
        if realChangeHirelingOutfit then
            realChangeHirelingOutfit(outfit, hirelingId)
        end
    end

    outfitTests()
end

local function finish()
    pcall(function() outfitModule.destroy() end)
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

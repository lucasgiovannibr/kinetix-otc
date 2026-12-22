-- Phase 3 (audit 2026-12-17), item 13-4: "Allow All to Inspect Me" (OptionsPageGameplay.qml and OptionsPageBasic.qml,
-- allowAllToInspectPlayer) is a live option and goes to the server in 0xCE (6 on, 7 off); option 0 of 0x2E
-- SETCLIENTOPTIONS (15.40 client.exe, FUN_140688e60: u8 option id, bool value) is "always turn".
-- No server: g_game.isOnline and g_game.sendClientOption are replaced by stubs that record the calls (the binding comes
-- from the protocol group of Phase 3; the stub only needs its signature sendClientOption(id, value)).
-- The Canary reads the two bytes and drops them (protocolgame.cpp, parsePacket case 0x2E): nothing to read here.
--   powershell -File tools\run_lua_tests.ps1 -Suite fase3_opcoes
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

local steps = {}
local function step(fn) steps[#steps + 1] = fn end

local KEY = 'allowAllToInspectPlayer'
local HELP = 'Check this box to allow other players to see details about your character, such as your equipped items, guild, outfit or active preys. Keep in mind that the permission to let others inspect you is valid for all your characters using this client.'

local options = modules.client_options
local function page(name) return options.panels[name] end
local function box(name) return page(name):recursiveGetChildById(KEY) end

local real = {}
local online = false
local sent = {}     -- 0xCE, "Allow All to Inspect Me"
local turnSent = {} -- 0x2E, "Always turn towards the direction of movement"
local function clearSent() sent, turnSent = {}, {} end
local function lastSent() return sent[#sent] end

local saved
local defaultAfterReset
step(function()
    saved = options.getOption(KEY)
    if EnterGame and EnterGame.hide then EnterGame.hide() end
    real.isOnline, real.sendClientOption, real.inspectCharacter = g_game.isOnline, g_game.sendClientOption, g_game.inspectCharacter
    g_game.isOnline = function() return online end
    g_game.sendClientOption = function(id, value) turnSent[#turnSent + 1] = { id = id, value = value } end
    g_game.inspectCharacter = function(id, action) sent[#sent + 1] = { id = id, value = action == 6, action = action } end
    -- the default of data_options.lua, read before the value is forced: checked, then Reset to the default
    options.setOption(KEY, true, true)
    options.resetOptions({ KEY })
    defaultAfterReset = options.getOption(KEY)
    options.setOption(KEY, false, true)
    clearSent()
end)

step(function()
    test('13-4 the box is live on the Gameplay and Basic pages, with the official text and help', function()
        for _, name in ipairs({ 'gameplay', 'basicPanel' }) do
            local widget = box(name)
            assert(widget, 'no box on ' .. name)
            eq(widget:getStyle().__class, 'UIMenuOptionCheckBox', name .. ' class (no longer UnavailableOptionLine)')
            eq(widget:getText(), tr('Allow All to Inspect Me'), name .. ' text')
            assert(widget.guiHelp, name .. ' no help')
            eq(widget.guiHelp:getTooltip(), tr(HELP), name .. ' help')
        end
    end)
    test('13-4 default unchecked in both pages', function()
        eq(defaultAfterReset, false, 'default of data_options.lua (Reset from checked)')
        eq(options.getOption(KEY), false, 'option')
        eq(box('gameplay'):isChecked(), false, 'gameplay')
        eq(box('basicPanel'):isChecked(), false, 'basic')
    end)
    test('13-4 offline: changing the box saves it but sends nothing', function()
        online = false
        clearSent()
        box('gameplay'):setChecked(true)
        eq(options.getOption(KEY), true, 'option')
        eq(g_settings.getBoolean(KEY), true, 'saved')
        eq(#sent, 0, 'packets')
        box('gameplay'):setChecked(false)
        eq(#sent, 0, 'packets after unchecking')
    end)
end)

step(function()
    test('13-4 online: checking sends 0xCE action 6, unchecking sends action 7', function()
        online = true
        clearSent()
        box('gameplay'):setChecked(true)
        eq(#sent, 1, 'one packet')
        eq(lastSent().id, 0, 'no creature')
        eq(lastSent().value, true, 'value')
        eq(box('basicPanel'):isChecked(), true, 'Basic page follows')
        box('basicPanel'):setChecked(false)
        eq(#sent, 2, 'second packet')
        eq(lastSent().action, 7, 'value unchecked')
        eq(box('gameplay'):isChecked(), false, 'Gameplay page follows')
    end)
    test('13-4 the same value twice sends nothing new', function()
        clearSent()
        box('gameplay'):setChecked(false)
        eq(#sent, 0, 'packets')
    end)
end)

step(function()
    test('13-4 Cancel undoes the box and sends the restored value', function()
        online = true
        options.toggle()
        clearSent()
        box('gameplay'):setChecked(true)
        eq(lastSent().value, true, 'preview sent')
        options.cancelOptions()
        eq(options.getOption(KEY), false, 'undone')
        eq(box('gameplay'):isChecked(), false, 'gameplay box')
        eq(box('basicPanel'):isChecked(), false, 'basic box')
        eq(#sent, 2, 'packets')
        eq(lastSent().id, 0, 'no creature')
        eq(lastSent().value, false, 'restored value sent')
    end)
    test('13-4 Ok keeps the box and sends nothing more', function()
        options.toggle()
        clearSent()
        box('gameplay'):setChecked(true)
        options.okOptions()
        eq(options.getOption(KEY), true, 'kept')
        eq(#sent, 1, 'packets')
    end)
    test('13-4 Reset of the Gameplay page puts it back to unchecked and sends it', function()
        clearSent()
        options.resetOptions({ KEY })
        eq(options.getOption(KEY), false, 'default')
        eq(box('gameplay'):isChecked(), false, 'box')
        eq(lastSent() and lastSent().value, false, 'sent')
    end)
end)

step(function()
    test('13-4 game start sends the current value (checked)', function()
        online = false
        options.setOption(KEY, true)
        online = true
        clearSent()
        -- the Controller wraps onGameStart and runs the module's function later (addEvent); call that function itself
        local controller = options.controller
        local onGameStart = controller.__onGameStart or controller.onGameStart
        onGameStart(controller)
        eq(#sent, 1, 'packets')
        eq(lastSent().id, 0, 'no creature')
        eq(lastSent().value, true, 'value')
    end)
    test('13-4 game start sends the current value (unchecked)', function()
        online = false
        options.setOption(KEY, false)
        local savedTurn = options.getOption('alwaysTurnTowardsMoveDirection')
        options.setOption('alwaysTurnTowardsMoveDirection', false)
        online = true
        clearSent()
        options.sendClientOptions()
        eq(#sent, 1, 'packets')
        eq(lastSent().value, false, 'value')
        eq(#turnSent, 1, 'the turn option goes too'); eq(turnSent[1].id, 0); eq(turnSent[1].value, false)
        options.setOption('alwaysTurnTowardsMoveDirection', true)
        eq(turnSent[2] and turnSent[2].value, true, 'sent when it changes')
        options.setOption('alwaysTurnTowardsMoveDirection', savedTurn)
    end)
    test('13-4 the bytes that really go out: 2E 00 01 and 2E 00 00 (0x2E_SETCLIENTOPTIONS.txt)', function()
        assert(ProtocolGame and ProtocolGame.create, 'no ProtocolGame')
        local protocol = ProtocolGame.create()
        protocol:setTestCapture(true)
        local ok, err = pcall(function()
            protocol:sendClientOption(0, true)
            eq(protocol:takeTestSent(), string.char(0x2E, 0x00, 0x01), 'checked')
            protocol:sendClientOption(0, false)
            eq(protocol:takeTestSent(), string.char(0x2E, 0x00, 0x00), 'unchecked')
            protocol:sendInspectCharacter(0, 6)
            eq(protocol:takeTestSent(), string.char(0xCE, 0x06), 'allow all, no creature')
            protocol:sendInspectCharacter(0, 7)
            eq(protocol:takeTestSent(), string.char(0xCE, 0x07), 'revoke all')
        end)
        protocol:setTestCapture(false)
        assert(ok, err)
    end)
end)

step(function()
    online = false
    options.setOption(KEY, saved, true)
    g_game.isOnline, g_game.sendClientOption, g_game.inspectCharacter = real.isOnline, real.sendClientOption, real.inspectCharacter
    if options.controller.ui:isVisible() then options.okOptions() end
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

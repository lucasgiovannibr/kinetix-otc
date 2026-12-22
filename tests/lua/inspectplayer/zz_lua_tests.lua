-- Offline tests of the inspection of another character (0xCE, 0x77, 0x76 window type 1) and of the Improved Respawn Rate
-- in the Cyclopedia Map (0xDD subtype 9).
--   powershell -File tools\run_lua_tests.ps1 -Suite inspectplayer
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
    local ok, err = pcall(fn)
    report(name, ok, err)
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

local CREATURE = 0x10000123

-- the two inspection lines of the menu for a state, and what each one sends
local function menuFor(state, allowAll)
    local real = Creature.create()
    real:setInspectionState(state)
    eq(real:getInspectionState(), state, 'state kept by the creature')
    local creature = { getId = function() return CREATURE end, getName = function() return 'Elfa' end,
        getInspectionState = function() return real:getInspectionState() end }
    local lines, sent = {}, {}
    local menu = { addOption = function(_, text, action) lines[#lines + 1] = { text = text, action = action } end }
    local getOption, inspect = modules.client_options.getOption, g_game.inspectCharacter
    modules.client_options.getOption = function(key)
        if key == 'allowAllToInspectPlayer' then return allowAll end
        return getOption(key)
    end
    g_game.inspectCharacter = function(id, action)
        eq(id, CREATURE, 'creature id')
        sent[#sent + 1] = action
    end
    local ok, err = pcall(function()
        modules.game_interface.addInspectPlayerOptions(menu, creature)
        for _, line in ipairs(lines) do line.action() end
    end)
    modules.client_options.getOption, g_game.inspectCharacter = getOption, inspect
    if not ok then error(err, 0) end
    local texts = {}
    for i, line in ipairs(lines) do texts[i] = line.text end
    return table.concat(texts, '|'), table.concat(sent, ',')
end

local function run(done)
    modules.client_locales.setLocale('en')

    test('menu: nothing allowed offers Ask and Invite', function()
        local texts, sent = menuFor(0, false)
        eq(texts, 'Ask to inspect Elfa|Invite Elfa to inspect me')
        eq(sent, '2,1')
    end)
    test('menu: the other one asked: Allow', function()
        local texts, sent = menuFor(1, false)
        eq(texts, 'Ask to inspect Elfa|Allow Elfa to inspect me')
        eq(sent, '2,3')
    end)
    test('menu: both allowed: Inspect and Revoke', function()
        local texts, sent = menuFor(12, false)
        eq(texts, "Inspect Elfa|Revoke Elfa's allowance to inspect me")
        eq(sent, '4,5')
    end)
    test('menu: with "Allow All to Inspect Me" only the first line stays', function()
        eq((menuFor(8, true)), 'Ask to inspect Elfa')
        eq((menuFor(4, true)), 'Inspect Elfa')
    end)

    test('0xCE: u8 action, u32 character', function()
        local protocol = ProtocolGame.create()
        protocol:setTestCapture(true)
        for action = 1, 5 do
            protocol:sendInspectCharacter(CREATURE, action)
            eq(protocol:takeTestSent(), b8(0xCE) .. b8(action) .. b32(CREATURE), 'action ' .. action)
        end
        protocol:setTestCapture(false)
    end)

    test('0x77: u32 character, u8 state', function()
        local seen = {}
        local handler = { onInspectionState = function(id, state) seen[#seen + 1] = id .. ':' .. state end }
        connect(g_game, handler)
        ProtocolGame.create():parseTestBuffer(b8(0x77) .. b32(CREATURE) .. b8(4) .. b8(0x77) .. b32(CREATURE) .. b8(9))
        disconnect(g_game, handler)
        eq(table.concat(seen, ' '), CREATURE .. ':4 ' .. CREATURE .. ':9')
    end)

    test('0x76 window type 1 opens the window of the other character', function()
        -- registerEvents returns the event object the Controller connects when the game starts
        local ctrl, events = modules.game_inspect.InspectController, {}
        local register = ctrl.registerEvents
        ctrl.registerEvents = function(...)
            events[#events + 1] = register(...)
            return events[#events]
        end
        ctrl:__onGameStart()
        ctrl.registerEvents = nil
        for _, event in ipairs(events) do event:connect() end
        ProtocolGame.create():parseTestBuffer(b8(0x76) .. b8(1) .. b8(3) .. b32(CREATURE) .. b8(0) .. bstr('Elfa') ..
            b16(136) .. b8(78) .. b8(69) .. b8(58) .. b8(76) .. b8(0) ..
            b8(2) .. bstr('Level') .. bstr('321') .. bstr('Vocation') .. bstr('Elder Druid'))
        for _, event in ipairs(events) do event:disconnect() end
        local window = ctrl.ui
        assert(window and window:isVisible(), 'window not open')
        local found = {}
        for _, child in ipairs(window:recursiveGetChildren()) do
            local text = child:getText()
            if text:find('You are inspecting: Elfa', 1, true) then found.name = true end
            if text:find('Elder Druid', 1, true) then found.vocation = true end
        end
        assert(found.name, 'name missing')
        assert(found.vocation, 'summary missing')
    end)
    scheduleEvent(function() g_app.doScreenshot('wtest_inspectplayer.png') end, 600)

    scheduleEvent(function()
        local C = modules.game_cyclopedia.Cyclopedia
        test('map: an improved area takes no donation, the others do', function()
            modules.game_inspect.InspectController:hide()
            g_minimap.saveOtmm = function() end
            local known = { getId = 1, getName = 'Tester', getVocation = 1, getLevel = 100, isPremium = true,
                getPosition = { x = 32369, y = 32241, z = 7 }, isLocalPlayer = true,
                getOutfit = { type = 128, head = 78, body = 69, legs = 58, feet = 76, addons = 0 } }
            local player = setmetatable({}, { __index = function(_, key)
                if key == 'isDestroyed' or key == 'getPaperdolls' then return nil end
                return function() if known[key] == nil then return 0 end return known[key] end
            end })
            g_game.getLocalPlayer = function() return player end
            modules.game_interface.getRootPanel():show()
            modules.game_cyclopedia.controllerCyclopedia:onGameStart()
            -- the Controller runs its start in a later event
            scheduleEvent(function() modules.game_cyclopedia.show('map') end, 800)
        end)
        scheduleEvent(function()
            test('map: donations of the server', function()
                C.applyMapData({ subtype = 9, threshold = 10000000,
                    areas = { { id = 24, won = true, donated = 0 }, { id = 3, won = false, donated = 2500000 } } })
                local thais = { x = 32369, y = 32241, z = 7 }
                C.focusMap(thais)
                C.selectSubarea(thais)
                C.setZoom(false)
                C.setZoom(false)
                local ui = modules.game_cyclopedia.controllerCyclopedia.ui
                local amount = ui:recursiveGetChildById('Amount')
                eq(amount:isEnabled(), false, 'amount of the improved area')
                eq(ui:recursiveGetChildById('DonateButton'):isEnabled(), false, 'Donate of the improved area')
                C.applyMapData({ subtype = 9, threshold = 10000000, areas = { { id = 24, won = false, donated = 5 } } })
                eq(amount:isEnabled(), true, 'amount of an area that is not improved')
                C.applyMapData({ subtype = 9, threshold = 10000000,
                    areas = { { id = 24, won = true, donated = 0 }, { id = 3, won = false, donated = 2500000 } } })
            end)
            scheduleEvent(function() g_app.doScreenshot('wtest_improvedrespawn.png') end, 600)
            scheduleEvent(done, 1500)
        end, 3500)
    end, 1200)
end

local function summary()
    g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
    scheduleEvent(function() g_app.exit() end, 300)
end

function init()
    scheduleEvent(function()
        local ok, err = pcall(run, summary)
        if not ok then
            failed = failed + 1
            g_logger.info('LUATEST FAIL setup ' .. tostring(err))
            summary()
        end
    end, 3000)
end

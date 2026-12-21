-- Beginner tutorial offline tests: the converted recording plays to the end without a reading error and every lesson is
-- done by what the player does (click on the target, item dragged, keyword said). No server.
--   powershell -File tools\run_lua_tests.ps1 -Suite tutorialsession
-- The captures wtest_tutorialsession_*.png are checked by eye.

local passed, failed = 0, 0
local function report(name, ok, detail)
    if ok then passed = passed + 1; g_logger.info('LUATEST PASS ' .. name)
    else failed = failed + 1; g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(detail or '')) end
end
local function test(name, fn) report(name, pcall(fn)) end
local function eq(a, b, label)
    if a ~= b then error((label or 'value') .. ': expected ' .. tostring(b) .. ', got ' .. tostring(a), 2) end
end

local T, ended, saved, over
local restore = {}

-- what the player does in each step
local function act(session)
    local step, data = session.step, session.step.data
    assert(not step.fallback, 'step ' .. session.index .. ' has no target on the screen')
    if data.move then
        local item = g_game.getContainer(data.from.container):getItem(data.from.index)
        assert(item, 'no item to drag')
        local to = data.to.slot and { x = 65535, y = data.to.slot, z = 0 } or { x = 65535, y = 64 + data.to.container, z = 0 }
        g_game.move(item, { x = 65535, y = 3, z = 0 }, 1)
        eq(session.step, step, 'item moved to another place')
        g_game.move(item, to, 1)
    elseif data.word then
        g_game.talkPrivate(0, 'NPCs', 'hello')
        eq(session.step, step, 'another word')
        g_game.talkPrivate(0, 'NPCs', data.word)
    elseif data.second then
        step.spots[2].area.onClick()
        eq(session.step, step, 'ropespot before the rope')
        step.spots[1].area.onClick()
        eq(session.targetCursor, true, 'target cursor')
        step.spots[2].area.onClick()
        eq(session.targetCursor, false, 'cursor back')
    else
        step.spots[1].area.onClick()
    end
    assert(session.step ~= step, 'not completed')
end

local CHECKS = {
    [1] = function() eq(modules.game_inventory.getCapacityWarning(), nil, 'capacity warning') end,
    [2] = function() assert(g_game.getContainer(0), 'chest closed') end,
    [3] = function() eq(g_game.getLocalPlayer():getInventoryItem(6):getId(), 3267, 'weapon') end,
    [4] = function() assert(g_game.getContainer(1), 'backpack closed') end,
    [5] = function() eq(g_game.getContainer(1):getItem(0):getId(), 7876, 'potion in the backpack') end,
    [6] = function() assert(g_map.getCreatureById(1073769963), 'no goblin') end,
    [7] = function(session) assert(session.step.data.button, 'spell button') end,
    [9] = function() eq(g_game.getLocalPlayer():getExperience(), 102, 'experience of the goblin') end,
    [12] = function() assert(g_map.getCreatureById(1073742646), 'no NPC') end,
    [16] = function() eq(g_game.getLocalPlayer():getPosition().z, 8, 'floor') end,
}

local seen
local function drive()
    local session = T:getSession()
    if over or not session then return end
    local popup = g_ui.getRootWidget():getChildById('worldAwaitsWindow')
    if popup then
        g_app.doScreenshot('wtest_tutorialsession_00.png')
        session.sawPopup = true
        scheduleEvent(function() modules.game_tutorial.closeHintWindows() end, 300)
        scheduleEvent(drive, 700)
        return
    end
    if session.step and session.index ~= seen then
        seen = session.index
        local index = seen
        scheduleEvent(function()
            g_app.doScreenshot(('wtest_tutorialsession_%02d.png'):format(index))
        end, 700)
        scheduleEvent(function()
            if CHECKS[index] then test('before step ' .. index, function() CHECKS[index](session) end) end
            local ok, err = pcall(act, session)
            report('step ' .. index .. ' ' .. T.SESSION_STEPS[index].text, ok, err)
            if not ok then
                if session.step then session.step.data = { move = false }; session.step = nil; session.index = index + 1 end
            end
            drive()
        end, 1100)
        return
    end
    -- the parts between two lessons play faster than in the game
    if not session.step and session.sawPopup then
        session.last = session.last - 400
    end
    scheduleEvent(drive, 100)
end

local function finish()
    g_minimap.saveOtmm = restore.saveOtmm
    g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
    g_app.exit()
end

-- a character with the flag: the list plays the tutorial and then enters the game, and only once
local function fromTheList()
    local logins = {}
    restore.loginWorld = g_game.loginWorld
    g_game.loginWorld = function(_, _, world, _, _, name) logins[#logins + 1] = world .. '/' .. name end
    G.characters = { { name = 'New Hero', level = 1, vocation = 'None', worldName = 'Lobera', worldIp = '127.0.0.1',
        worldPort = 7172, isMale = false, tutorial = true, outfitid = 136 } }
    G.characterAccount = { status = AccountStatus.Ok, premDays = 0, subStatus = SubscriptionStatus.Free }
    CharacterList.create(G.characters, G.characterAccount)
    CharacterList.show()
    CharacterList.doLogin()
    test('the list plays the tutorial first', function()
        eq(T:isSessionActive(), true, 'session')
        eq(#logins, 0, 'logins')
    end)
    scheduleEvent(function()
        modules.game_tutorial.closeHintWindows()
        modules.game_interface.tryExit()
        local clock
        scheduleEvent(function()
            clock = T:getSession().clock
            g_app.doScreenshot('wtest_tutorialsession_exit.png')
        end, 300)
        scheduleEvent(function()
            test('the recording waits while the exit window is open', function()
                assert(modules.game_interface.exitWindow, 'no exit window')
                eq(T:getSession().clock, clock, 'clock')
            end)
            T:getSession().skipButton.onClick()
            scheduleEvent(function()
                test('Skip Tutorial enters the game', function()
                    eq(table.concat(logins, ' '), 'Lobera/New Hero', 'logins')
                    eq(G.characters[1].tutorial, false, 'flag')
                end)
                g_game.loginWorld = restore.loginWorld
                finish()
            end, 1000)
        end, 600)
    end, 1500)
end

local function afterEnd()
    test('played to the end', function()
        eq(ended, true, 'completed')
        eq(g_game.isOnline(), false, 'offline')
        eq(T:isSessionActive(), false, 'session over')
        eq(saved, 0, 'the minimap was not saved')
        eq(seen, #T.SESSION_STEPS, 'last step')
        eq(g_game.move, restore.move, 'g_game.move')
        eq(g_game.talkPrivate, restore.talkPrivate, 'g_game.talkPrivate')
        eq(g_resources.fileExists('/records/tutorial-session.txt'), false, 'record removed')
        eq(#T:getTutorialMarkers(), 0, 'markers')
    end)
    ended = nil
    over = true
    test('left in the middle by a logout', function()
        eq(T:startSession({ female = true, onEnd = function(completed) ended = completed end }), true, 'started')
        eq(T:startSession({}), false, 'only one at a time')
    end)
    scheduleEvent(function()
        test('female outfit', function() eq(g_game.getLocalPlayer():getOutfit().type, 137, 'looktype') end)
        g_game.safeLogout()
        scheduleEvent(function()
            test('logout ends it without completing', function()
                eq(ended, false, 'completed')
                eq(g_game.move, restore.move, 'g_game.move')
            end)
            fromTheList()
        end, 1000)
    end, 1500)
end

function init()
    scheduleEvent(function()
        T = modules.game_tutorial.TutorialController
        restore = { saveOtmm = g_minimap.saveOtmm, move = g_game.move, talkPrivate = g_game.talkPrivate }
        saved = 0
        g_minimap.saveOtmm = function() saved = saved + 1 end
        g_game.setClientVersion(g_game.getFixedClientVersion())
        if EnterGame and EnterGame.hide then EnterGame.hide() end
        test('recording', function()
            local packets = T.readRecording()
            assert(packets, 'not read')
            eq(#packets, 290, 'packets')
        end)
        test('session starts', function()
            eq(T:startSession({ female = false, onEnd = function(completed) ended = completed; afterEnd() end }), true)
        end)
        scheduleEvent(drive, 500)
        scheduleEvent(function()
            if ended == nil and seen ~= #T.SESSION_STEPS then report('too slow', false, 'step ' .. tostring(seen)); finish() end
        end, 90000)
    end, 3000)
end

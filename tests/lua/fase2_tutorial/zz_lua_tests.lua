-- Phase 2, group G10 (audit of 2026-12-17): offline tests of the tutorial, Player Guide and lens help.
--   14-20 0xDC tutorial hints: 7-10 "Arrival in Thais", 13 "Welcome to Tibia" with the world map and the pin,
--         14 "The World Awaits" (15.40 client.exe TTutorialHintDialogController); map helpers (base64, JPEG size,
--         zoom and pan clamp, world position on the map picture)
--   14-21 Dawnport popup: pages Vocations, Combat and Loot and Gold, Back/Next/Ok, caption strips
--   14-22 tutorial overlays: marker found by widget id, hint box places, mouse filter, mouse trail steps, plain text
--   14-16 Player Guide: new spells of the vocation for a level up, split into available / learnable, level-up view
--   14-17 lens help: widget id / parent / style / prefix lookup, map object ids (also cut to a byte), plain text
--   powershell -File tools\run_lua_tests.ps1 -Suite fase2_tutorial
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

local function near(actual, expected, label)
    if math.abs(actual - expected) > 0.001 then
        error((label or 'value') .. ': expected ' .. tostring(expected) .. ', got ' .. tostring(actual), 2)
    end
end

local function withStubs(target, stubs, fn)
    local originals = {}
    for k, v in pairs(stubs) do
        originals[k] = target[k]
        target[k] = v
    end
    local ok, err = pcall(fn)
    for k, _ in pairs(stubs) do
        target[k] = originals[k]
    end
    assert(ok, err)
end

local function b8(v) return string.char(v % 256) end

local function root()
    return g_ui.getRootWidget()
end

local function tutorial()
    local module = modules.game_tutorial
    assert(module and module.TutorialController, 'game_tutorial not loaded')
    return module.TutorialController
end

-- --------------------------------------------------------------------- 14-20 hints

local function testHints()
    local T = tutorial()

    test('hints table arrival 7-10', function()
        for id = 7, 10 do
            eq(T.HINTS[id] and T.HINTS[id].template, 'arrival_main', 'hint ' .. id)
        end
    end)

    test('hints table 13 and 14', function()
        eq(T.HINTS[13].template, 'welcome_to_tibia', 'hint 13')
        eq(T.HINTS[13].map, true, 'hint 13 map')
        eq(T.HINTS[14].template, 'world_awaits', 'hint 14')
        eq(T.HINTS[11].image, 'hint_11_vocationmonk', 'hint 11 monk')
        eq(T.HINTS[12], nil, 'hint 12 opens nothing')
    end)

    test('hint 8 opens Arrival in Thais', function()
        T:onTutorialHint(8)
        local window = root():getChildById('arrivalMainWindow')
        assert(window, 'arrivalMainWindow not created')
        eq(window:getText(), 'Arrival in Thais', 'caption')
        local image = window:recursiveGetChildById('hintImage')
        assert(image, 'hintImage missing')
        closeHintWindowsForTest()
        eq(root():getChildById('arrivalMainWindow'), nil, 'closed')
    end)

    test('hint 13 opens Welcome to Tibia', function()
        T:onTutorialHint(13)
        local window = root():getChildById('welcomeToTibiaWindow')
        assert(window, 'welcomeToTibiaWindow not created')
        assert(window:recursiveGetChildById('journeyOnButton'), 'Journey on button')
        assert(window:recursiveGetChildById('youAreHerePin'), 'pin')
        eq(T.lastHintId, 13, 'last hint')
        closeHintWindowsForTest()
        eq(root():getChildById('welcomeToTibiaWindow'), nil, 'closed')
    end)

    test('hint 12 opens nothing', function()
        local before = root():getChildCount()
        T:onTutorialHint(12)
        eq(root():getChildCount(), before, 'root children')
    end)

    test('0xDC reads one byte', function()
        local calls = {}
        local handlers = {
            onTutorialHint = function(id) table.insert(calls, id) end,
            onChangeWorldTime = function(hour, minute) table.insert(calls, 'time ' .. hour .. ':' .. minute) end
        }
        connect(g_game, handlers, true)
        local protocol = ProtocolGame.create()
        protocol.onOpcode = function() return false end
        local ok, err = pcall(function()
            protocol:parseTestBuffer(b8(0xDC) .. b8(13) .. b8(0xEF) .. b8(10) .. b8(20))
        end)
        disconnect(g_game, handlers)
        assert(ok, err)
        eq(calls[1], 13, 'hint id')
        eq(calls[2], 'time 10:20', 'sentinel after the hint')
    end)

    test('base64 vectors', function()
        eq(T.base64Encode('Man'), 'TWFu', 'Man')
        eq(T.base64Encode('Ma'), 'TWE=', 'Ma')
        eq(T.base64Encode('M'), 'TQ==', 'M')
        eq(T.base64Encode(''), '', 'empty')
        eq(T.base64Encode('\255\254\253'), '//79', 'high bytes')
    end)

    test('jpeg size', function()
        -- SOI, APP0 (length 4), SOF0: length 17, precision 8, height 2592, width 2784
        local data = '\255\216' .. '\255\224\0\4\0\0' .. '\255\192\0\17\8' .. '\10\32' .. '\10\224' .. string.rep('\0', 12)
        local width, height = T.jpegSize(data)
        eq(width, 2784, 'width')
        eq(height, 2592, 'height')
        eq(T.jpegSize('not a jpeg'), nil, 'not a jpeg')
    end)

    test('world map position', function()
        local thais = T.worldToMapImage({ x = 32369, y = 32241, z = 7 })
        eq(thais.x, 753, 'x')
        eq(thais.y, 1521, 'y')
    end)

    test('map scale and pan clamp', function()
        local state = { imageWidth = 2784, imageHeight = 2592, viewWidth = 468, viewHeight = 419 }
        T.scaleAndMove(state, 5, 100, 100)
        eq(state.scale, 1, 'max scale')
        eq(state.panX, 0, 'pan x kept inside')
        eq(state.panY, 0, 'pan y kept inside')
        T.scaleAndMove(state, 1, -99999, -99999)
        eq(state.panX, 468 - 2784, 'pan x right edge')
        eq(state.panY, 419 - 2592, 'pan y bottom edge')
        T.scaleAndMove(state, 0.01, 0, 0)
        eq(state.scale, 0.25, 'min scale')
        -- 2784 * 0.25 = 696 > 468, 2592 * 0.25 = 648 > 419: still clamped, not centred
        eq(state.panX, 0, 'pan x at min')
        local small = { imageWidth = 400, imageHeight = 300, viewWidth = 468, viewHeight = 419 }
        T.scaleAndMove(small, 1, -50, -50)
        eq(small.panX, 34, 'small picture centred x')
        near(small.panY, 59.5, 'small picture centred y')
    end)

    test('map zoom keeps the point', function()
        local state = { imageWidth = 2784, imageHeight = 2592, viewWidth = 468, viewHeight = 419 }
        T.scaleAndMove(state, 0.5, -300, -300)
        local mx, my = 200, 150
        local wx = (mx - state.panX) / state.scale
        local wy = (my - state.panY) / state.scale
        assert(T.zoomAt(state, mx, my, 1), 'zoom in')
        near((mx - state.panX) / state.scale, wx, 'world x under the mouse')
        near((my - state.panY) / state.scale, wy, 'world y under the mouse')
        T.scaleAndMove(state, 1, state.panX, state.panY)
        eq(T.zoomAt(state, mx, my, 1), false, 'no zoom past the maximum')
    end)
end

-- --------------------------------------------------------------------- 14-21 Dawnport popup

local function testDawnportPopup()
    local T = tutorial()

    test('dawnport popup pages', function()
        local popup = T:showDawnportPopup()
        assert(popup, 'popup not created')
        local ok, err = pcall(function()
            eq(T:getDawnportPage(), 0, 'first page')
            eq(popup:getChildById('pageVocations'):isVisible(), true, 'vocations visible')
            eq(popup:getChildById('pageCombat'):isVisible(), false, 'combat hidden')
            eq(popup:getChildById('backButton'):isEnabled(), false, 'back disabled')
            eq(popup:getChildById('nextButton'):getText(), 'Next', 'next text')
            local knight = popup:recursiveGetChildById('cardKnight'):getChildById('vocationText')
            eq(knight:getText(), 'Resilient Melee Fighter\n\nSword, Axe and Club', 'knight text')

            T:dawnportNext()
            eq(T:getDawnportPage(), 1, 'second page')
            eq(popup:getChildById('pageCombat'):isVisible(), true, 'combat visible')
            eq(popup:getChildById('backButton'):isEnabled(), true, 'back enabled')
            local attack = popup:recursiveGetChildById('attackCard'):getChildById('cardText'):getText()
            eq(attack:sub(1, 2), '\149 ', 'bullet (cp1252 0x95) instead of "- "')

            T:dawnportNext()
            eq(T:getDawnportPage(), 2, 'third page')
            eq(popup:getChildById('nextButton'):getText(), 'Ok', 'ok on the last page')
            eq(popup:getChildById('pageLoot'):isVisible(), true, 'loot visible')
            -- the current strip is on top
            local frame = popup:getChildById('captionFrame')
            eq(frame:getLastChild():getId(), 'stripLoot', 'loot strip on top')

            T:dawnportBack()
            eq(T:getDawnportPage(), 1, 'back to combat')
            eq(frame:getLastChild():getId(), 'stripCombat', 'combat strip on top')
            T:setDawnportPage(2)
            T:dawnportNext()
        end)
        local closed = T:getDawnportPopup() == nil
        T:closeDawnportPopup()
        assert(ok, err)
        eq(closed, true, 'Ok closes the popup')
    end)

    test('markdown bullets', function()
        eq(T.markdownBullets('- a\n- b\nc - d'), '\149 a\n\149 b\nc - d', 'bullets')
    end)
end

-- --------------------------------------------------------------------- 14-22 overlays

local function testOverlays()
    local T = tutorial()

    test('hint box places', function()
        local rect = { x = 100, y = 100, width = 50, height = 20 }
        local size = { width = 30, height = 10 }
        local p = T.hintBoxPosition(rect, size, nil, 15)
        eq(p.x, 110, 'topCenter x')
        eq(p.y, 75, 'topCenter y')
        p = T.hintBoxPosition(rect, size, 'rightCenter', 25)
        eq(p.x, 175, 'rightCenter x')
        eq(p.y, 105, 'rightCenter y')
        p = T.hintBoxPosition(rect, size, 'bottomLeft', 15)
        eq(p.x, 100, 'bottomLeft x')
        eq(p.y, 135, 'bottomLeft y')
        p = T.hintBoxPosition(rect, size, 'leftTop', 15)
        eq(p.x, 55, 'leftTop x')
        eq(p.y, 100, 'leftTop y')
    end)

    test('mouse trail steps', function()
        local drag = T.mouseTrailSteps('draganddrop', { x = 0, y = 0 }, { x = 10, y = 10 })
        assert(drag and #drag > 0, 'drag steps')
        local sawDrag, sawMove, sawDrop = false, false, false
        for _, step in ipairs(drag) do
            if step[1] == 'press' and step[2] == TutorialCursorTextForTest().Drag then sawDrag = true end
            if step[1] == 'move' and step[2].x == 10 then sawMove = true end
            if step[1] == 'text' and step[2] == TutorialCursorTextForTest().Drop then sawDrop = true end
        end
        assert(sawDrag and sawMove and sawDrop, 'drag, move and drop')
        assert(T.mouseTrailSteps('multiuse', { x = 0, y = 0 }, { x = 5, y = 5 }), 'multiuse steps')
        eq(T.mouseTrailSteps('other', { x = 0, y = 0 }, { x = 5, y = 5 }), nil, 'unknown type')
    end)

    test('marker by widget id', function()
        local target = g_ui.createWidget('UIWidget', root())
        target:setId('zzTutorialTarget')
        target:setRect({ x = 300, y = 300, width = 40, height = 40 })
        local ok, err = pcall(function()
            local before = root():getChildCount()
            local overlay = T:addTutorialMarker('zzTutorialTarget',
                { caption = 'Caption', text = '<p>One</p><p>Two</p>', blockInput = true })
            assert(overlay, 'overlay')
            eq(overlay.target, target, 'target found by id')
            assert(overlay.marker, 'marker')
            assert(overlay.box, 'hint box')
            eq(overlay.box:getChildById('text'):getText(), 'One\n\nTwo', 'plain text')
            assert(#overlay.filters >= 1, 'mouse filters')
            eq(#T:getTutorialMarkers(), 1, 'one overlay')
            eq(T:addTutorialMarker('zzNoSuchWidget'), nil, 'missing target')
            T:removeAllTutorialMarkers()
            eq(#T:getTutorialMarkers(), 0, 'removed')
            eq(root():getChildCount(), before, 'widgets removed')
        end)
        T:removeAllTutorialMarkers()
        target:destroy()
        assert(ok, err)
    end)

    test('plain text', function()
        eq(T.plainText('a<br>b<br/>c'), 'a\nb\nc', 'breaks')
        eq(T.plainText('<b>x</b>&nbsp;y'), 'x y', 'tags')
    end)
end

-- --------------------------------------------------------------------- 14-16 Player Guide

local function testPlayerGuide()
    local P = modules.game_playerguide
    assert(P and P.getNewSpells, 'game_playerguide not loaded')

    test('player guide new spells', function()
        -- 1 = sorcerer: Light (8) is for every vocation, Light Healing (8) for sorcerers too
        local spells = P.getNewSpells(1, 7, 8)
        local names = {}
        for _, info in ipairs(spells) do
            names[info.name] = true
            assert(info.level == 8, 'only level 8: ' .. info.name)
        end
        assert(names['Light'], 'Light')
        assert(names['Light Healing'], 'Light Healing')
        eq(#P.getNewSpells(1, 8, 8), 0, 'no level up, no spells')
        -- 4 = knight: no Light Healing
        for _, info in ipairs(P.getNewSpells(4, 7, 8)) do
            assert(info.name ~= 'Light Healing', 'knight without Light Healing')
        end
    end)

    test('player guide split', function()
        local spells = { { id = 1, name = 'A', level = 8 }, { id = 2, name = 'B', level = 8 } }
        withStubs(Spells, { isUnlocked = function(info) return info.id == 1 end }, function()
            local auto, manual = P.splitSpells(spells)
            eq(#auto, 1, 'available')
            eq(auto[1].name, 'A', 'available name')
            eq(#manual, 1, 'learnable')
            eq(manual[1].name, 'B', 'learnable name')
        end)
        withStubs(Spells, { isUnlocked = function() return nil end }, function()
            local auto, manual = P.splitSpells(spells)
            eq(#auto, 2, 'without 0x2E all available')
            eq(#manual, 0, 'nothing learnable')
        end)
    end)

    test('player guide level up view', function()
        local window = P.playerGuideWindow
        assert(window, 'window')
        withStubs(Spells, { isUnlocked = function(info) return info.name ~= 'Light Healing' end }, function()
            P.showLevelUp(8, P.getNewSpells(1, 7, 8))
        end)
        eq(P.getView(), 'levelup', 'view')
        local contents = window:getChildById('contentsPanel')
        eq(contents:recursiveGetChildById('levelUpLevel'):getText(), '8', 'level')
        eq(contents:recursiveGetChildById('levelUpImage'):isExplicitlyVisible(), true, 'picture')
        eq(contents:recursiveGetChildById('manualList'):getChildCount(), 1, 'learnable rows')
        assert(contents:recursiveGetChildById('autoList'):getChildCount() >= 1, 'available rows')
        eq(contents:recursiveGetChildById('recentTitle'):isVisible(), false, 'entries hidden')
        P.offline()
    end)

    test('player guide level change filter', function()
        local shown = {}
        withStubs(P, { showLevelUp = function(level) table.insert(shown, level) end }, function()
            local fake = {
                isLocalPlayer = function() return true end,
                getVocation = function() return 1 end
            }
            -- login value and level loss do nothing
            P.onLevelChange(fake, 8, 0, 0)
            P.onLevelChange(fake, 7, 0, 8)
        end)
        eq(#shown, 0, 'no level up view')
    end)

    test('player guide level up: 7 -> 8 shows level 8 with the new spells of the vocation', function()
        local shownLevel, shownSpells, delay
        withStubs(P, {
            showLevelUp = function(level, spells) shownLevel, shownSpells = level, spells end,
            -- runs the delayed view at once and keeps the delay
            scheduleEvent = function(fn, ms) delay = ms; fn(); return nil end
        }, function()
            local fake = {
                isLocalPlayer = function() return true end,
                getVocation = function() return 3 end -- Sorcerer (client id 3)
            }
            P.onLevelChange(fake, 8, 0, 7)
        end)
        eq(shownLevel, 8, 'level shown')
        eq(delay, 500, 'shown after 500 ms')
        local names = {}
        for _, info in ipairs(shownSpells or {}) do names[info.name] = true end
        assert(names['Light'], 'Light learnt at level 8')
    end)
end

-- --------------------------------------------------------------------- unlocked entries of the Compendium

local function testUnlockedEntries()
    local P, C = modules.game_playerguide, modules.game_compendium
    assert(C and C.getUnlockedGuides, 'game_compendium not loaded')
    local function headers(level)
        local names = {}
        for _, entry in ipairs(C.getUnlockedGuides(level)) do names[#names + 1] = entry.header end
        return table.concat(names, ' | ')
    end
    local function contents() return P.playerGuideWindow:getChildById('contentsPanel') end
    local function child(id) return contents():recursiveGetChildById(id) end

    test('unlocked entries: highest level first, then the name, three at most', function()
        eq(headers(1), 'Basics | Combat and Hunting | NPC Interaction', 'level 1')
        eq(headers(3), 'Quest Log and Tracker | Basics | Combat and Hunting', 'level 3')
        eq(headers(10), 'Depot Chest and Inboxes | The Market | The Stash', 'level 10')
        eq(headers(50), 'Tibiadrome | Improved Respawn Rate | Bestiary and Charms', 'level 50')
        eq(headers(500), 'Exaltation Forge | Bosstiary | The Soulpit', 'level 500')
    end)

    test('unlocked entries: the widget shows them and a click opens the entry', function()
        local level, opened = 12, {}
        withStubs(g_game, { getLocalPlayer = function() return { getLevel = function() return level end } end,
            getCharacterName = function() return 'Guide Test' end }, function()
            P.offline()
            P.refreshView()
            eq(child('recentTitle'):isExplicitlyVisible(), true, 'title')
            eq(child('recentButton'):getText(), 'Daily Rewards', 'recent')
            eq(child('previousList'):getChildCount(), 2, 'others')
            eq(child('previousList'):getChildByIndex(1):getText(), "Temple and Adventurers' Guild", 'second')
            withStubs(C, { showEntry = function(id) opened[#opened + 1] = id end }, function()
                child('recentButton'):onClick()
                child('previousList'):getChildByIndex(2):onClick()
            end)
            level = 4
            P.refreshView()
            eq(child('recentButton'):getText(), 'Quest Log and Tracker', 'a lost level takes the entry away')
        end)
        eq(#opened, 2, 'clicks')
        assert(tostring(opened[1]):find('30$'), 'Daily Rewards is the entry 30')
    end)

    test('unlocked entries: the Compendium opens on the entry', function()
        local id = C.getUnlockedGuides(12)[1].newsEntryID
        withStubs(C, { requestRemoteNews = function() end }, function() eq(C.showEntry(id), true, 'found') end)
        local ui = C.compendiumController.ui
        eq(ui:isExplicitlyVisible(), true, 'window')
        local tree = ui:recursiveGetChildById('compendiumTreeView')
        eq(tree:getSelectedSubCategory().flags.id, id, 'entry selected')
        eq(tree:getSelectedSubCategory():isExplicitlyVisible(), true, 'entry listed')
        eq(C.showEntry('nothing'), false, 'unknown entry')
        ui:raise()
        eq(C.showEntry(id), true, 'again')
        eq(tree:getSelectedSubCategory().flags.id, id, 'still selected')
    end)

    test('Compendium: Ctrl+F5 asks once in ten seconds, a failed query goes to the status line', function()
        local now, posts, answer, status = 100000, 0, nil, {}
        local savedStatus = Services.status
        Services.status = 'http://127.0.0.1/none'
        local ok, err = pcall(withStubs, g_clock, { millis = function() return now end }, function()
            withStubs(HTTP, { post = function(_, _, callback) posts = posts + 1; answer = callback; return 0 end }, function()
                withStubs(g_game, { isOnline = function() return true end }, function()
                    withStubs(modules.game_textmessage, { displayStatusMessage = function(t) status[#status + 1] = t end }, function()
                        eq(C.refresh(), true, 'first')
                        answer(nil, 'refused')
                        eq(C.refresh(), false, 'too soon')
                        now = now + 10000
                        eq(C.refresh(), true, 'ten seconds later')
                        -- newer news with all the categories (the ones that come with the client), not saved
                        local news = json.decode(g_resources.readFileContents('/game_compendium/compendium.json'))
                        news.lastupdatetimestamp = 4102444800
                        withStubs(g_resources, { writeFileContents = function() return true end }, function()
                            answer(json.encode(news))
                        end)
                    end)
                end)
            end)
        end)
        Services.status = savedStatus
        assert(ok, err)
        eq(posts, 2, 'requests')
        eq(#status, 1, 'messages')
        eq(status[1], tr('Could not retrieve game compendium.'), 'text')
    end)

    test('Compendium: official order, captions and tooltips of the tabs', function()
        C.compendiumController.ui:raise()
        local tabs = C.compendiumController.ui:recursiveGetChildById('categoryPanel'):getChildren()
        local expected = {
            { 'Player Guide', 'Info on player Guide and gameplay features.' },
            { 'Client Features', 'Info on client customisation and other interface options.' },
            { 'Useful Info', 'Various hints and useful info about Tibia.' },
            { 'Major Updates', 'Short overviews of major game updates.' },
            { 'Support', 'Info on support related topics.' },
        }
        for i, tab in ipairs(expected) do
            eq(tabs[i]:getText(), tr(tab[1]), 'caption ' .. i)
            eq(tabs[i]:getTooltip(), tr(tab[2]), 'tooltip ' .. i)
        end
    end)

    test('Compendium: the headline is the caption of the content frame', function()
        local panel = C.compendiumController.ui:recursiveGetChildById('contentPanel')
        panel:setText('Headline')
        eq(panel:getChildById('title'):getText(), 'Headline', 'caption bar')
    end)
end

-- --------------------------------------------------------------------- level milestones 9, 10 and 20

local function testMilestones()
    local P = modules.game_playerguide
    local node = 'PlayerGuideMilestones'
    local original = g_settings.getNode(node)
    local char, level = 'Milestone Test', 8
    local event = { cancel = function() end }
    local player = {
        isLocalPlayer = function() return true end,
        getVocation = function() return 3 end,
        getLevel = function() return level end
    }
    local gameStubs = { getCharacterName = function() return char end, getLocalPlayer = function() return player end }
    local function levelTo(value)
        local old = level
        level = value
        P.onLevelChange(player, value, 0, old)
    end
    local function contents() return P.playerGuideWindow:getChildById('contentsPanel') end

    withStubs(g_game, gameStubs, function()
        g_settings.setNode(node, {})
        P.offline()

        test('milestones: only levels 9, 10 and 20, once per character', function()
            for _, value in ipairs({ 1, 8, 11, 19, 21, 100 }) do
                eq(P.registerMilestone(value), false, 'level ' .. value)
            end
            eq(P.registerMilestone(10), true, 'level 10')
            eq(P.registerMilestone(9), true, 'level 9')
            eq(P.registerMilestone(9), false, 'level 9 again')
            eq(P.getPendingMilestone(10), 9, 'lowest first')
            eq(P.getPendingMilestone(8), nil, 'not below its level')
            P.confirmMilestone(9)
            eq(P.getPendingMilestone(10), 10, 'then the next')
            eq(P.registerMilestone(9), false, 'confirmed is not offered again')
            char = 'Other Character'
            eq(P.getPendingMilestone(10), nil, 'lists are per character')
            char = 'Milestone Test'
            g_settings.setNode(node, {})
        end)

        test('milestones: the button comes after the level-up view', function()
            local delayed = {}
            withStubs(P, { scheduleEvent = function(fn, ms) delayed[ms] = fn; return event end, removeEvent = function() end,
                toggle = function() end }, function()
                levelTo(9)
                delayed[500]()
                eq(P.getView(), 'levelup', 'first the level up')
                delayed[15000]()
            end)
            eq(P.getView(), 'milestone', 'then the milestone')
            eq(contents():recursiveGetChildById('milestoneButton'):getText(), tr('Managing your riches'), 'name')
            eq(contents():recursiveGetChildById('levelUpImage'):isVisible(), false, 'level up hidden')
        end)

        test('milestones: the click opens the dialog and ends the offer', function()
            contents():recursiveGetChildById('milestoneButton'):onClick()
            local dialog = root():getChildById('playerGuideMilestoneWindow')
            assert(dialog, 'dialog')
            eq(P.getView(), 'entries', 'button gone')
            eq(P.getPendingMilestone(9), nil, 'nothing pending')
            eq(P.getMilestonePage(), 1, 'first page')
            eq(dialog:getChildById('iconRow'):getChildCount(), 3, 'icons')
            eq(dialog:getChildById('backButton'):isEnabled(), false, 'back at the first page')
            eq(dialog:getHeight(), 108 + 305 + 53, 'height of the depot page')
            P.milestoneNext()
            eq(dialog:getHeight(), 108 + 358 + 53, 'height of the stash page')
            eq(dialog:getChildById('backButton'):isEnabled(), true, 'back at the second page')
            P.milestoneNext()
            eq(P.getMilestonePage(), 3, 'third page')
            eq(dialog:getChildById('nextButton'):getText(), tr('Close'), 'close at the last page')
            P.milestoneBack()
            eq(P.getMilestonePage(), 2, 'back')
            P.milestoneNext()
            P.milestoneNext()
            eq(root():getChildById('playerGuideMilestoneWindow'), nil, 'closed')
        end)

        test('milestones: one picture has no icons and no Back', function()
            local dialog = P.showMilestoneDialog(20)
            eq(dialog:getChildById('iconRow'):isVisible(), false, 'icons')
            eq(dialog:getChildById('backButton'):isVisible(), false, 'back')
            eq(dialog:getChildById('nextButton'):getText(), tr('Close'), 'close')
            eq(dialog:getHeight(), 510, 'height')
            P.closeMilestoneDialog()
        end)

        test('milestones: opens the widget only without a choice of the player', function()
            local opened = 0
            local stubs = { toggle = function() opened = opened + 1 end,
                playerGuideButton = { isOn = function() return false end },
                scheduleEvent = function() return event end, removeEvent = function() end }
            local windows = g_settings.getNode('CharMiniWindows')
            withStubs(P, stubs, function()
                levelTo(10)
                eq(opened, 1, 'opened')
                local changed = table.copy(windows or {})
                changed[char] = { playerGuideWindow = { closed = true } }
                g_settings.setNode('CharMiniWindows', changed)
                levelTo(20)
            end)
            g_settings.setNode('CharMiniWindows', windows or {})
            eq(opened, 1, 'not opened again')
        end)

        P.offline()
        g_settings.setNode(node, original or {})
    end)
end

-- --------------------------------------------------------------------- 14-17 lens help

local function testLensHelp()
    local L = modules.game_lenshelp
    assert(L and L.lensHelpFindEntry, 'game_lenshelp not loaded')

    test('lens help object ids', function()
        eq(L.lensHelpObjectKey(1100), 'ladder', '1100')
        eq(L.lensHelpObjectKey(1112), 'book', '1112')
        eq(L.lensHelpObjectKey(0), nil, 'no lens help')
        -- the engine keeps the whole id (it was cut to a byte): every id of the assets has its text
        local found = 0
        for _, thingType in ipairs(g_things.getThingTypes(ThingCategoryItem)) do
            if thingType:hasLensHelp() then
                local id = thingType:getLensHelp()
                assert(L.lensHelpObjectKey(id), 'item ' .. thingType:getId() .. ' with the lens help ' .. id)
                found = found + 1
            end
        end
        assert(found > 0, 'no item with lens help')
    end)

    test('lens help widget lookup', function()
        local window = g_ui.createWidget('UIWidget', root())
        window:setId('skillWindow')
        local inner = g_ui.createWidget('UIWidget', window)
        local leaf = g_ui.createWidget('UIWidget', inner)
        local panel = g_ui.createWidget('UIWidget', root())
        panel:setId('mainoptionspanel')
        local store = g_ui.createWidget('UIWidget', panel)
        store:setId('store')
        local lonelyStore = g_ui.createWidget('UIWidget', root())
        lonelyStore:setId('store')
        local bar = g_ui.createWidget('UIWidget', root())
        bar:setId('actionbar.3')
        -- the Skills window has its own "capacity" and "soul" lines: the inventory help is only for the inventory
        local skillCapacity = g_ui.createWidget('UIWidget', window)
        skillCapacity:setId('capacity')
        local inventory = g_ui.createWidget('UIWidget', root())
        inventory:setId('maininventorypanel')
        local inventoryCapacity = g_ui.createWidget('UIWidget', inventory)
        inventoryCapacity:setId('capacity')
        local ok, err = pcall(function()
            local entry = L.lensHelpFindEntry(leaf)
            assert(entry, 'parent walk')
            eq(entry[2], 'skills_lensehelp', 'skills text key')
            local caption, text = L.lensHelpText(entry)
            eq(caption, tr('Skills'), 'caption')
            assert(text and #text > 20 and not text:find('<', 1, true), 'plain text')
            eq(L.lensHelpFindEntry(store)[2], 'store_button_lenshelp', 'store in the main panel')
            eq(L.lensHelpFindEntry(lonelyStore), nil, 'store elsewhere')
            eq(L.lensHelpFindEntry(bar)[2], 'actionbar_lenshelp', 'action bar prefix')
            eq(L.lensHelpFindEntry(skillCapacity)[2], 'skills_lensehelp', 'capacity of the Skills window')
            eq(L.lensHelpFindEntry(inventoryCapacity)[2], 'inventory_capacity_lenshelp', 'capacity of the inventory')
        end)
        inventory:destroy()
        window:destroy()
        panel:destroy()
        lonelyStore:destroy()
        bar:destroy()
        assert(ok, err)
    end)

    test('lens help every key has a text', function()
        for id, entry in pairs(L.LensHelpWidgets) do
            assert(L.LensHelpTexts[entry[1]], 'caption of ' .. id)
            assert(L.LensHelpTexts[entry[2]], 'text of ' .. id)
        end
        for _, key in pairs(L.LensHelpObjects) do
            assert(L.LensHelpTexts['lenshelp_' .. key .. '_title'], 'title of ' .. key)
            assert(L.LensHelpTexts['lenshelp_' .. key .. '_text'], 'text of ' .. key)
        end
        eq(L.LensHelpTexts['buttonbar_lenshelp_tooltip'], 'Activate client help', 'button tooltip')
    end)

    test('lens help plain text', function()
        eq(L.lensHelpPlainText('<p>A</p> <p>B<br>C</p>'), 'A\n\nB\nC', 'paragraphs')
        eq(L.lensHelpPlainText("x <img src='/images/a.png'> y"), 'x y', 'images removed')
        eq(L.lensHelpPlainText('<p>one\n two</p>\n<p>three</p>'), 'one two\n\nthree', 'source line breaks are spaces')
    end)

    test('lens help in Portuguese', function()
        for key, text in pairs(L.LensHelpLocalizedTexts.pt) do
            assert(L.LensHelpTexts[key], 'not an official key: ' .. key)
            assert(not text:find('<') and not text:find('&'), 'markup in ' .. key)
        end
        local missing = {}
        local function check(entry)
            for i = 1, 2 do
                if entry[i] ~= 'buttonbar_lenshelp_caption' and not L.LensHelpLocalizedTexts.pt[entry[i]] then
                    missing[#missing + 1] = entry[i]
                end
            end
        end
        for _, entry in pairs(L.LensHelpWidgets) do check(entry) end
        for _, entry in pairs(L.LensHelpStyles) do check(entry) end
        for _, prefix in ipairs(L.LensHelpPrefixes) do check(prefix[2]) end
        for _, key in pairs(L.LensHelpObjects) do check({ 'lenshelp_' .. key .. '_title', 'lenshelp_' .. key .. '_text' }) end
        eq(table.concat(missing, ' '), '', 'keys without Portuguese text')
    end)

    test('lens help mode', function()
        local before = g_mouse.isCursorChanged and g_mouse.isCursorChanged()
        L.startLensHelp()
        local ok, err = pcall(function()
            eq(L.isLensHelpActive(), true, 'active')
        end)
        L.stopLensHelp()
        assert(ok, err)
        eq(L.isLensHelpActive(), false, 'stopped')
        if g_mouse.isCursorChanged then
            eq(g_mouse.isCursorChanged(), before, 'cursor back')
        end
    end)
end

-- helpers that reach the sandboxed globals of game_tutorial
function closeHintWindowsForTest()
    local env = modules.game_tutorial
    if env.closeHintWindows then
        env.closeHintWindows()
    end
end

function TutorialCursorTextForTest()
    return modules.game_tutorial.TutorialCursorText
end

local function run(finish)
    g_game.setClientVersion(g_game.getFixedClientVersion())
    g_game.setProtocolVersion(1540)
    modules.client_locales.setLocale('en')

    local suites = {
        { 'hints', testHints },
        { 'dawnport popup', testDawnportPopup },
        { 'overlays', testOverlays },
        { 'player guide', testPlayerGuide },
        { 'unlocked entries', testUnlockedEntries },
        { 'milestones', testMilestones },
        { 'lens help', testLensHelp }
    }
    for _, suite in ipairs(suites) do
        local ok, err = pcall(suite[2])
        if not ok then
            report('setup ' .. suite[1], false, err)
        end
    end
    finish()
end

function init()
    scheduleEvent(function()
        local ok, err = pcall(run, function()
            g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
            -- capture of the Compendium, with time to draw and to write the file
            modules.client_locales.changeLocale('pt') -- the longest captions
            modules.game_compendium.show()
            scheduleEvent(function() g_app.doScreenshot('wtest_compendium.png') end, 700)
            scheduleEvent(function() g_app.exit() end, 2200)
        end)
        if not ok then
            failed = failed + 1
            g_logger.info('LUATEST FAIL setup ' .. tostring(err))
            g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
            scheduleEvent(function() g_app.exit() end, 300)
        end
    end, 3000)
end

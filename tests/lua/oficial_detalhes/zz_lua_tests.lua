-- Small details that follow the official client 15.40: Quest Log filters, search of the Magical Archives, frames of the
-- Battle List, clicks of the Imbuement Tracker, Class/Tier of the Market and the actions of the Forge history.
--   powershell -File tools\run_lua_tests.ps1 -Suite oficial_detalhes

local passed, failed = 0, 0

local function test(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        g_logger.info('LUATEST PASS ' .. name)
    else
        failed = failed + 1
        g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(err))
    end
end

local function eq(actual, expected, label)
    if actual ~= expected then
        error((label or 'value') .. ': expected ' .. tostring(expected) .. ', got ' .. tostring(actual), 2)
    end
end

-- value of a local of a module function
local function upvalue(fn, name)
    for i = 1, 60 do
        local key, value = debug.getupvalue(fn, i)
        if not key then
            break
        end
        if key == name then
            return value, i
        end
    end
    error('no local ' .. name)
end

local function questLog()
    local quests = modules.game_questlog
    local filter = quests.filterQuestList
    local boxes = upvalue(filter, 'UICheckBox')
    local cache = upvalue(filter, 'questLogCache')
    local savedItems, savedComplete, savedHidden = cache.items, boxes.showComplete, boxes.showShidden
    local checked = { complete = true, hidden = false }
    boxes.showComplete = { isChecked = function() return checked.complete end }
    boxes.showShidden = { isChecked = function() return checked.hidden end }

    local function line(name, complete, hidden)
        return { isComplete = complete, isHiddenQuestLog = hidden, getText = function() return name end,
            setVisible = function(self, visible) self.shown = visible end }
    end
    local normal, done, hidden = line('Normal', false, false), line('Done', true, false), line('Hidden', false, true)
    cache.items = { normal, done, hidden }
    local function shown(search)
        -- the colours and the selection need the real list
        pcall(filter, search or '')
        return tostring(normal.shown) .. ' ' .. tostring(done.shown) .. ' ' .. tostring(hidden.shown)
    end
    local ok, err = pcall(function()
        eq(shown(), 'true true false', 'hidden off')
        checked.hidden = true
        eq(shown(), 'true true true', 'hidden on: together with the others')
        checked.complete = false
        eq(shown(), 'true false true', 'complete off')
        eq(shown('hid'), 'false false true', 'search')
    end)
    cache.items, boxes.showComplete, boxes.showShidden = savedItems, savedComplete, savedHidden
    if not ok then error(err, 0) end
end

local function archive()
    local info = { words = 'exura gran' }
    local function found(text) return modules.game_cyclopedia.MagicalArchive.matchesSearch('Intense Healing', info, text) end
    eq(found(''), true, 'empty')
    eq(found('intense'), true, 'name')
    eq(found('heal int'), true, 'pieces in any order')
    eq(found('gran exu'), true, 'pieces of the words')
    eq(found('intense exura'), false, 'one piece in each')
    eq(found('  heal  '), true, 'spaces around')
    eq(found('fire'), false, 'absent')
end

local function battleFrames()
    local pvp, timed
    local squares = {}
    local creature = {
        getPosition = function() end,
        hasPvpFrame = function() return pvp ~= nil end,
        getPvpFrameColor = function() return pvp end,
        isTimedSquareVisible = function() return timed ~= nil end,
        getTimedSquareColor = function() return timed end,
        showStaticSquare = function(_, color) squares.color = color end,
        hideStaticSquare = function() squares.color = nil end
    }
    local button = g_ui.createWidget('TibiaBattleListEntry', rootWidget)
    button.creature = creature
    local showPvp, showCombat = g_game.isShowPvpFrames(), g_game.isShowCombatFrames()
    g_game.setShowPvpFrames(true)
    g_game.setShowCombatFrames(true)
    local function frames()
        button:refreshFrames()
        local out = {}
        for i = 1, 3 do
            local frame = button.box['frame' .. i]
            out[i] = frame:getBorderTopWidth() > 0 and colortostring(frame:getBorderTopColor()):sub(1, 7):lower() or '-'
        end
        return table.concat(out, ' ')
    end
    local ok, err = pcall(function()
        eq(frames(), '- - -', 'nothing')
        timed = { r = 0, g = 0, b = 0, a = 255 }
        eq(frames(), '#000000 - -', 'combat alone')
        eq(squares.color, nil, 'the map does not get the combat frame twice')
        pvp = { r = 255, g = 255, b = 0, a = 255 }
        eq(frames(), '#ffff00 #000000 -', 'PvP outside the combat frame')
        button.isTarget = true
        eq(frames(), '#ff0000 #ffff00 #000000', 'target outside the others')
        eq(squares.color, '#FF0000', 'square of the map: only the target')
        g_game.setShowPvpFrames(false)
        eq(frames(), '#ff0000 #000000 -', 'PvP option off')
        timed = nil
        eq(frames(), '#ff0000 - -', 'the combat frame ends')
    end)
    g_game.setShowPvpFrames(showPvp)
    g_game.setShowCombatFrames(showCombat)
    button:destroy()
    if not ok then error(err, 0) end
end

local function battleRefresh()
    local battle = modules.game_battle
    battle.startFramesRefresh()
    battle.refreshBattleFrames()
    battle.stopFramesRefresh()
end

local function imbuementClick()
    local tracker = modules.game_imbuementtracker
    local plate = Item.create(3357)
    tracker.onUpdateImbuementTracker({ { slot = 4, item = plate, totalSlots = 1,
        slots = { [1] = { id = 0, name = 'Powerful Void', iconId = 1, duration = 9000, state = true } } } })
    local panel = g_ui.getRootWidget():recursiveGetChildById('imbuementTracker'):recursiveGetChildById('contentsPanel')
    local widget = panel:getChildren()[1].item
    local realPlayer, realAction = g_game.getLocalPlayer, modules.game_interface.processMouseAction
    local asked, action
    g_game.getLocalPlayer = function()
        return { getInventoryItem = function(_, slot) asked = slot; return plate end }
    end
    modules.game_interface.processMouseAction = function(_, button, _, look, use) action = { button, look, use } return true end
    local ok, err = pcall(function()
        local pos = { x = widget:getX() + 5, y = widget:getY() + 5 }
        eq(widget.onMouseRelease(widget, pos, MouseRightButton), true, 'handled')
        eq(asked, 4, 'slot of the inventory')
        eq(action and action[1], MouseRightButton, 'button')
        eq(action[2] == plate and action[3] == plate, true, 'acts on the item of the slot')
        action = nil
        eq(widget.onMouseRelease(widget, { x = pos.x - 500, y = pos.y - 500 }, MouseLeftButton), false, 'released outside')
        eq(action, nil, 'nothing done')
    end)
    g_game.getLocalPlayer, modules.game_interface.processMouseAction = realPlayer, realAction
    tracker.onUpdateImbuementTracker({})
    if not ok then error(err, 0) end
end

local function marketClasses()
    local market = modules.game_market
    market.sendMarketAction, market.sendMarketLeave = function() end, function() end
    market.getTotalMoney = function() return 5000 end
    market.checkSortMarketOptions = function() return true end
    market.onMarketEnter({ { 3264, 0, 4 } }, 0, 0, 0)
    local panel = market.marketWindow.contentPanel
    local expected = { [1] = true, [5] = false, [6] = false, [10] = false, [12] = false, [22] = nil, [104] = true, [106] = true }
    local ok, err = pcall(function()
        local seen = 0
        for _, row in ipairs(panel.category.rows) do
            if expected[row.categoryId] ~= nil then
                seen = seen + 1
                row:focus()
                eq(panel.classFilter:isEnabled(), expected[row.categoryId], 'Class in category ' .. row.categoryId)
                eq(panel.tierFilter:isEnabled(), expected[row.categoryId], 'Tier in category ' .. row.categoryId)
            end
        end
        eq(seen, 7, 'categories found')
    end)
    market.hide()
    if not ok then error(err, 0) end
end

local function forgeHistory()
    local forge = modules.game_forge
    local controller = forge.ForgeController
    local realFill = controller.fillHistoryTable
    controller.fillHistoryTable = function() end
    local list = {}
    for action = 0, 4 do
        list[#list + 1] = { createdAt = 1765500000, actionType = action,
            description = action == 2 and 'Converted 60 dust to 3 slivers.' or 'Successful (convergence) <br><br>Fusion partners:' }
    end
    local ok, err = pcall(function()
        forge.onBrowseForgeHistory(0, 1, 5, list)
        local shown = controller.history.list
        for i, label in ipairs({ 'Fusion', 'Transfer', 'Conversion', 'Convergence Fusion', 'Convergence Transfer' }) do
            eq(shown[i].actionType, label, 'action ' .. i - 1)
        end
        eq(shown[4].description, 'Successful (convergence)', 'only the outcome')
        eq(shown[3].description, 'Converted 60 dust to 3 slivers.', 'conversion keeps the text')
    end)
    controller.fillHistoryTable = realFill
    if not ok then error(err, 0) end
end

function init()
    scheduleEvent(function()
        modules.client_locales.setLocale('en')
        g_game.setClientVersion(1540)
        g_game.setProtocolVersion(1540)
        if modules.game_interface and modules.game_interface.show then
            modules.game_interface.show()
        end
        for _, name in ipairs({ 'game_questlog', 'game_cyclopedia', 'game_battle', 'game_imbuementtracker', 'game_market',
            'game_forge' }) do
            g_modules.ensureModuleLoaded(name)
        end
        test('Quest Log: Show hidden lists the hidden ones with the others', questLog)
        test('Magical Archives: every piece of the search in the name or in the words', archive)
        test('Battle List: target, PvP and combat frames, one inside the other', battleFrames)
        test('Battle List: refresh of the open lists', battleRefresh)
        test('Imbuement Tracker: a click acts on the item of the slot', imbuementClick)
        test('Market: Class and Tier follow the items of the category', marketClasses)
        test('Forge: the five actions of the history', forgeHistory)
        g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
        scheduleEvent(function() g_app.exit() end, 300)
    end, 2500)
end

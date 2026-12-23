-- Imbuement Shrine offline tests: official captions, slot label, tiers of a scroll, grid and widths as in
-- ImbuingDialog.qml, and the caption of the Forge errors (0xED).
--   powershell -File tools\run_lua_tests.ps1 -Suite imbuing
-- Each result goes to the log as "LUATEST PASS|FAIL <name>". Nothing here talks to a server: the player and the
-- packets are fake. Screenshots "wtest_imbuing_*.png" go to the configuration folder of the client.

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

local player = {
    getResourceBalance = function(_, kind) return kind == ResourceTypes.BANK_BALANCE and 12250000 or 0 end,
    isPremium = function() return true end
}

-- 10 imbuements a tier: two rows of icons
local BASES = { 46, 49, 1, 70, 52, 55, 58, 64, 61, 67 }
local function imbuements(first)
    local list = {}
    for tier = first, 3 do
        local group = ({ 'Basic', 'Intricate', 'Powerful' })[tier]
        for i, icon in ipairs(BASES) do
            list[#list + 1] = { id = tier * 100 + i, name = group .. ' ' .. i, description = 'Raises something.', group = group,
                imageId = icon + tier - 1, duration = 72000, sources = {}, cost = 7500, premiumOnly = tier > 1 }
        end
    end
    return list
end

local function find(id) return g_ui.getRootWidget():recursiveGetChildById(id) end
local function window() return find('imbuingWindow') end
local function panel(id) return window():getChildById(id) end
local function right(widget) return widget:getX() + widget:getWidth() end
local function shoot(name) return function() g_app.doScreenshot('wtest_imbuing_' .. name .. '.png') end end

local steps = {}
local function step(open, check, picture)
    steps[#steps + 1] = open
    steps[#steps + 1] = function() check(); if picture then shoot(picture)() end end
    steps[#steps + 1] = function() end
end

local function openItem(slots, active)
    return function() signalcall(g_game.onImbuementItem, 3364, 0, slots, active or {}, imbuements(1), {}) end
end

step(function() signalcall(g_game.onOpenImbuementWindow) end, function()
    test('nothing picked: no slot label, official width', function()
        eq(window():getWidth(), 740, 'width')
        eq(panel('pickPanel'):getWidth(), 710, 'panel')
        eq(panel('pickPanel'):getChildById('selectSlot'):isVisible(), false, 'label')
    end)
end, 'choice')

for slots = 1, 3 do
    step(openItem(slots), function()
        test('item with ' .. slots .. ' slots: "Select Slot:" between the item and the slots', function()
            local pick = panel('pickPanel')
            local label, item, list = pick:getChildById('selectSlot'), pick:getChildById('item'), pick:getChildById('slots')
            eq(label:getText(), 'Select Slot:'); eq(label:isVisible(), true, 'visible')
            assert(right(item) <= label:getX(), 'over the item')
            eq(list:getX() - right(label), 5, 'space to the slots')
            assert(right(list) <= right(pick) - 12, 'slots outside')
            assert(pick:getChildById('itemName'):getX() >= right(pick:getChildById('imbueScroll')), 'name over the button')
        end)
        test('item with ' .. slots .. ' slots: grid centered as a whole', function()
            local grid = panel('selectionPanel'):getChildById('list')
            eq(panel('selectionPanel').title:getText(), 'Select Quality and Imbuement')
            eq(grid:getChildCount(), 10)
            eq(grid:getChildByIndex(1):getX() - grid:getX(), 42, 'left')
            eq(grid:getChildByIndex(10):getX(), grid:getChildByIndex(1):getX(), 'second row')
        end)
    end, 'item' .. slots)
end

step(openItem(3, { [0] = { imbuements(1)[1], 36000, 15000 } }), function()
    test('imbued slot: time bar without a title, official hover text', function()
        local clear = panel('clearPanel')
        eq(clear:isVisible(), true)
        for _, child in ipairs(clear:getChildren()) do
            assert(not child:getText():lower():find('time remaining'), 'extra title')
        end
        local bar = clear:getChildById('timeBar')
        signalcall(bar.onHoverChange, bar, true)
        eq(clear:getChildById('hint'):getText(), 'Shows the time the imbuement is still active for.')
        assert(right(bar) < clear:getChildById('clear'):getX(), 'bar over the button')
    end)
end, 'active')

step(function() signalcall(g_game.onImbuementScroll, imbuements(2), {}) end, function()
    test('scroll: official caption, Intricate and Powerful', function()
        local selection = panel('selectionPanel')
        eq(selection.title:getText(), 'Select an Imbuement')
        eq(selection:getChildById('tier1'):isVisible(), false, 'Basic')
        eq(selection:getChildById('tier2'):isVisible(), true, 'Intricate')
        eq(selection:getChildById('tier3'):isOn(), true, 'Powerful chosen')
        eq(panel('pickPanel'):getChildById('selectSlot'):isVisible(), false, 'label')
        assert(panel('imbuePanel').title:getText():find('Powerful'), 'first Powerful one')
    end)
end, 'scroll')

step(function()
    local tier = panel('selectionPanel'):getChildById('tier2')
    tier.onClick(tier)
end, function()
    test('scroll: the Intricate button changes the list', function()
        assert(panel('imbuePanel').title:getText():find('Intricate'), panel('imbuePanel').title:getText())
    end)
end)

step(function()
    modules.game_imbuing.hide()
    signalcall(g_game.onServerError, 0x32, 'Something went wrong.')
    signalcall(g_game.onServerError, 0x14, 'Another window.')
end, function()
    test('0xED of the Forge: caption "Conversion Error"; the others keep "Message"', function()
        local dialogs = modules.game_resultdialog
        eq(dialogs.getBox().title:getText(), 'Conversion Error')
        local ok = dialogs.getBox():getChildById('holder'):getChildByIndex(1)
        signalcall(ok.onClick, ok)
        eq(dialogs.getBox().title:getText(), 'Message')
        dialogs.clearAll()
    end)
end)

local function finish()
    g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
    scheduleEvent(function() g_app.exit() end, 300)
end

function init()
    scheduleEvent(function()
        g_game.getLocalPlayer = function() return player end
        modules.client_locales.setLocale('en')
        for i, action in ipairs(steps) do
            scheduleEvent(function()
                local ok, err = pcall(action)
                if not ok then test('step ' .. i, function() error(err, 0) end) end
            end, i * 300)
        end
        scheduleEvent(finish, (#steps + 2) * 300)
    end, 3000)
end

function terminate()
end

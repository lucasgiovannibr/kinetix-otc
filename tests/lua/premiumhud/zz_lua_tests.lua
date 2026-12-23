-- Premium Features panel (0x9E, 0x9F, store link), tooltips of the status bars, proficiency progress of the bars on the
-- sides and the aim of "Trade with ...", with a simulated session. No server.
--   powershell -File tools\run_lua_tests.ps1 -Suite premiumhud
-- The captures wtest_premiumhud_*.png are checked by eye.

local passed, failed = 0, 0
local function report(name, ok, detail)
    if ok then passed = passed + 1; g_logger.info('LUATEST PASS ' .. name)
    else failed = failed + 1; g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(detail or '')) end
end
local function test(name, fn) report(name, pcall(fn)) end
local function eq(a, b, label)
    if a ~= b then error((label or 'value') .. ': expected ' .. tostring(b) .. ', got ' .. tostring(a), 2) end
end

local RECORD = 'records/zz_premiumhud.txt'
local SWORD = 3264
local DAY = 86400
local HERE = { x = 1000, y = 1000, z = 7 }
local interface, premium = modules.game_interface, modules.game_premium
local StatsBar = interface.StatsBar
local protocol, language
local steps = {}
local function step(fn) steps[#steps + 1] = fn end
local function shot(name) step(function() g_app.doScreenshot('wtest_premiumhud_' .. name .. '.png') end) end

local function b8(v) return string.char(v % 256) end
local function b16(v) return b8(v) .. b8(math.floor(v / 256)) end
local function b32(v) return b16(v % 65536) .. b16(math.floor(v / 65536)) end

local function playerData(isPremium, premiumEnd)
    protocol:parseTestBuffer(b8(0x9F) .. b8(isPremium and 1 or 0) .. b32(premiumEnd) .. b8(1) .. b8(0) .. b16(0) .. b8(0))
end
-- another packet follows, so a byte too many or too few shows up
local function trigger(...)
    local ids = { ... }
    local bytes = b8(0x9E) .. b8(#ids)
    for _, id in ipairs(ids) do bytes = bytes .. b8(id) end
    protocol:parseTestBuffer(bytes .. b8(0x19) .. b8(0) .. b8(0))
end
local function panel() return premium.premiumController.ui end
local function creature(id, dx, kind, name)
    protocol:parseTestBuffer(b8(0x6A) .. b16(HERE.x + dx) .. b16(HERE.y) .. b8(HERE.z) .. b8(1) .. b16(0x61) ..
        b32(0) .. b32(id) .. b8(kind) .. b16(#name) .. name .. b8(70) .. b8(2) ..
        b16(128) .. b8(1) .. b8(2) .. b8(3) .. b8(4) .. b8(0) .. b16(0) .. b8(0) .. b8(0) .. b16(100) .. b8(0) .. b8(0) ..
        b8(0) .. b8(0) .. b8(0) .. b8(kind) .. (kind == 0 and b8(1) or '') .. b8(0) .. b8(255) .. b8(0) .. b8(1))
    return g_map.getCreatureById(id)
end
local function sideBar(side)
    return interface.getRootPanel():getChildById(side == 'left' and 'gameLeftStatsBarPanel' or 'gameRightStatsBarPanel')
end
local function find(widget, fn)
    if fn(widget) then return widget end
    for _, child in ipairs(widget:getChildren()) do
        local found = find(child, fn)
        if found then return found end
    end
end
local function tree(root)
    return find(root, function(w) return w:getStyleName() == 'ProficiencyTreeIcon' and w:isVisible() end)
end

step(function()
    g_minimap.saveOtmm = function() end -- the explored minimap of the user stays as it is
    language = modules.client_locales.getCurrentLocale().name
    modules.client_locales.changeLocale('en')
    g_game.setClientVersion(g_game.getFixedClientVersion())
    if EnterGame and EnterGame.hide then EnterGame.hide() end
    local file = assert(io.open(RECORD, 'w'))
    file:write('< 100 000F\n< 200000 1D\n')
    file:close()
    g_game.playRecord('zz_premiumhud.txt')
end)
step(function() end)
step(function()
    os.remove(RECORD)
    test('simulated session', function() eq(g_game.isOnline(), true) end)
    protocol = ProtocolGame.create()
    for x = -10, 10 do for y = -8, 8 do
        g_map.addThing(Item.create(4515, 1), { x = HERE.x + x, y = HERE.y + y, z = HERE.z }, 0)
    end end
    creature(101, 0, 0, 'Player')
    interface.getMapPanel():followCreature(g_game.getLocalPlayer())
    g_game.getLocalPlayer():setHealth(600, 1000)
    g_game.getLocalPlayer():setMana(400, 1000)
    test('hidden before the server speaks', function() eq(panel():isVisible(), false) end)
    playerData(false, 0)
    test('0x9F still reaches the engine', function() eq(g_game.getLocalPlayer():getVocation(), 1) end)
    trigger(0, 5, 6, 33)
    test('free account: minimised, golden button', function()
        eq(panel():isVisible(), true, 'panel')
        eq(panel().maxButton:isVisible(), true, 'max'); eq(panel().minButton:isVisible(), false, 'min')
        eq(panel().maxButton:getImageSource():find('highlight', 1, true) ~= nil, true, 'highlight')
        eq(panel():getHeight(), 18, 'height')
    end)
end)
shot('minimised')
step(function()
    panel().maxButton.onClick()
    test('maximised: messages in the order of the server', function()
        eq(panel().list:isVisible(), true, 'list'); eq(panel().list:getChildCount(), 4, 'count')
        eq(panel().list:getChildByIndex(2).message:getText():gsub('%s+', ' '), '50% XP boost for 3 hours every day', 'text')
        eq(panel().list:getChildByIndex(2).icon:getImageClip().x, 100, 'icon')
        eq(panel().maxButton:getImageSource():find('highlight', 1, true), nil, 'highlight ended')
    end)
end)
step(function()
    test('the panel holds the whole list', function()
        eq(panel():getHeight(), 21 + panel().list:getHeight() + 2, 'height')
        local last = panel().list:getLastChild()
        eq(last:getY() + last:getHeight() + 3, panel().list:getY() + panel().list:getHeight(), 'bottom')
    end)
end)
shot('maximised')
step(function()
    local all = {}
    for id = 0, 35 do if id ~= 13 then all[#all + 1] = id end end
    trigger(unpack(all))
    test('every message; unknown ones are left out', function()
        eq(panel().list:getChildCount(), 35, 'known')
        trigger(1, 200, 1)
        eq(panel().list:getChildCount(), 1, 'unknown and repeated')
        local windows = 0
        for _, window in ipairs(interface.getRightPanel():getChildren()) do windows = windows + (window:isVisible() and 1 or 0) end
        trigger(unpack(all))
        local now = 0
        for _, window in ipairs(interface.getRightPanel():getChildren()) do now = now + (window:isVisible() and 1 or 0) end
        eq(now, windows, 'windows below stay open')
    end)
end)
shot('all')
step(function()
    trigger(13, 12)
    test('when it shows', function()
        playerData(true, 0); eq(panel():isVisible(), false, 'premium for good')
        playerData(true, os.time() + 30 * DAY); eq(panel():isVisible(), false, '30 days')
        playerData(false, os.time() - DAY); eq(panel():isVisible(), false, 'ended')
        playerData(true, os.time() + 3 * DAY + 60); eq(panel():isVisible(), true, '3 days')
        eq(panel().list:getFirstChild().message:getText():gsub('%s+', ' '),
            'Your Premium time will expire in 3 days. Renew your Premium time now.', 'days')
        playerData(true, os.time() + DAY + 60)
        eq(panel().list:getFirstChild().message:getText():find('1 day. ', 1, true) ~= nil or
            panel().list:getFirstChild().message:getText():find('1 day.', 1, true) ~= nil, true, 'day')
    end)
    test('language change', function()
        modules.client_locales.changeLocale('pt')
        eq(panel().caption:getText(), 'Vantagens Premium', 'caption')
        eq(panel().maxButton:getTooltip(), 'Mostrar as vantagens Premium', 'tooltip')
    end)
end)
shot('renew_pt')
step(function()
    modules.client_locales.changeLocale('en')
    panel().minButton.onClick()
    test('store link: golden for longer; the Home does nothing', function()
        local function golden() return panel().maxButton:getImageSource():find('highlight', 1, true) ~= nil end
        eq(golden(), false, 'before')
        signalcall(g_game.onStoreDeepLink, 0, 0, '', '', 0, 0); eq(golden(), false, 'home')
        signalcall(g_game.onStoreDeepLink, 4, 10, '', '', 0, 1); eq(golden(), false, 'source 1')
        signalcall(g_game.onStoreDeepLink, 4, 10, '', '', 0, 0); eq(golden(), true, 'offer')
    end)
end)

local MENU = 'Right-click for more options'
local PERKS = "New perks are available for your current weapon's Proficiency!"
for _, place in ipairs({ 'top', 'bottom', 'left', 'right' }) do
    for _, style in ipairs({ 'default', 'parallel', 'large', 'compact' }) do
        step(function()
            g_game.getLocalPlayer():setInventoryItem(InventorySlotLeft, Item.create(SWORD, 1))
            StatsBar.updateStatsBarOption(style, place)
            modules.game_proficiency.onWeaponProficiencyExperience(SWORD, 900, place ~= 'top' or style ~= 'parallel')
        end)
        step(function()
            test(place .. ' ' .. style .. ': tooltips', function()
                local vertical = place == 'left' or place == 'right'
                local bar = vertical and sideBar(place) or StatsBar.getCurrentStatsBarWithPosition()
                eq(bar:getTooltip(), MENU, 'bar')
                local icon = tree(bar)
                eq(icon ~= nil, style == 'default' or style == 'parallel', 'tree')
                if icon then
                    local perks = place ~= 'top' or style ~= 'parallel'
                    eq(icon:isOn(), perks, 'lit'); eq(icon:getTooltip(), perks and PERKS or nil, 'perks')
                    eq(icon:isPhantom(), not perks, 'phantom')
                end
            end)
        end)
        shot(place .. '_' .. style)
    end
end
step(function()
    g_game.getLocalPlayer():setInventoryItem(InventorySlotLeft, nil)
    StatsBar.updateStatsBarOption('default', 'left')
    modules.game_proficiency.updateTopBarProficiency()
    test('no weapon: no progress on the side', function() eq(tree(sideBar('left')), nil) end)
end)
shot('left_no_weapon')

step(function()
    local knight, dragon = creature(102, 2, 0, 'Knight'), creature(103, -2, 1, 'Dragon')
    local start, trade, fail = TargetSelection.start, g_game.requestTrade, modules.game_textmessage.displayFailureMessage
    local traded, text, target, status
    TargetSelection.start = function(callback) callback(target, status) end
    g_game.requestTrade = function(_, who) traded = who end
    modules.game_textmessage.displayFailureMessage = function(message) text = message end
    local function aim(what, how)
        traded, text, target, status = nil, nil, what, how or 'selected'
        interface.startTradeWith(Item.create(SWORD, 1))
    end
    test('Trade with: only another player', function()
        local HINT = 'Select a player to trade with.'
        aim({ kind = 'creature', creature = knight }); eq(traded, knight, 'player'); eq(text, nil, 'no text')
        aim({ kind = 'creature', creature = dragon }); eq(traded, nil, 'monster'); eq(text, HINT, 'monster text')
        aim({ kind = 'creature', creature = g_game.getLocalPlayer() }); eq(traded, nil, 'self'); eq(text, HINT, 'self text')
        aim({ kind = 'item' }); eq(text, HINT, 'item')
        aim(nil, 'missed'); eq(text, HINT, 'missed')
        aim(nil, 'cancelled'); eq(text, nil, 'Esc')
    end)
    TargetSelection.start, g_game.requestTrade = start, trade
    modules.game_textmessage.displayFailureMessage = fail
end)
step(function()
    modules.client_locales.changeLocale(language)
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
            scheduleEvent(nextStep, 350)
        end
    end
    scheduleEvent(nextStep, 3000)
end

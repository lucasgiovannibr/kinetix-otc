-- Page of another character, opened from the account search of the Social dialog (0xE5 / 0xDA). No server: the bytes are
-- written in the order the server sends them and go through the real reader.
--   powershell -File tools\run_lua_tests.ps1 -Suite characterinfo
-- Captures wtest_charinfo_*.png.

local passed, failed = 0, 0
local function report(name, ok, detail)
    if ok then passed = passed + 1; g_logger.info('LUATEST PASS ' .. name)
    else failed = failed + 1; g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(detail or '')) end
end
local function test(name, fn) report(name, pcall(fn)) end
local function eq(a, b, label)
    if a ~= b then error((label or 'value') .. ': expected ' .. tostring(b) .. ', got ' .. tostring(a), 2) end
end

local RECORD = 'records/zz_charinfo.txt'
local HERE = { x = 1000, y = 1000, z = 7 }
local social, cyclopedia = modules.game_social, modules.game_cyclopedia
local protocol
local asked, actions = {}, {}
local steps = {}
local function step(fn) steps[#steps + 1] = fn end
local function shot(name) step(function() end) step(function() g_app.doScreenshot('wtest_charinfo_' .. name .. '.png') end) end

local function b8(v) return string.char(v % 256) end
local function b16(v) return b8(v) .. b8(math.floor(v / 256)) end
local function b32(v) return b16(v % 65536) .. b16(math.floor(v / 65536)) end
local function str(s) return b16(#s) .. s end
local function answer(kind, bytes) protocol:parseTestBuffer(b8(0xDA) .. b8(kind) .. b8(0) .. bytes) end
local function refuse(kind, code) protocol:parseTestBuffer(b8(0xDA) .. b8(kind) .. b8(code)) end
local OUTFIT = b16(128) .. b8(78) .. b8(69) .. b8(58) .. b8(76) .. b8(3)
local function base(name, own) answer(0, str(name) .. str('Elite Knight') .. b16(412) .. OUTFIT .. b8(own and 1 or 0) .. str('Gold Hoarder')) end
local function stats(experience)
    answer(1, b32(experience) .. b32(0) .. b16(412) .. b16(2500) .. b16(100) .. b16(0) .. b16(0) .. b16(150) .. b16(0) ..
        b8(1) .. b32(5000) .. b32(6000) .. b32(700) .. b32(900) .. b8(100) .. b16(2400) .. b16(600) .. b16(720) ..
        b16(500) .. b16(480) .. b32(1000000) .. b32(900000) .. b32(123400) ..
        b8(2) .. b8(1) .. b16(12) .. b16(11) .. b16(0) .. b16(5000) .. b8(11) .. b16(30) .. b16(30) .. b16(0) .. b16(2000) ..
        b8(0) .. b16(0) .. b16(0) .. b16(0))
end
local function inspection(name)
    answer(9, b8(1) .. b8(1) .. str('golden helmet') .. b16(3365) ..
        ((Item.create(3365):getClassification() or 0) > 0 and b8(0) or '') .. b8(0) .. b8(1) .. str('Armor') .. str('12') ..
        str(name) .. OUTFIT .. b8(2) .. str('Level') .. str('412') .. str('Vocation') .. str('Elite Knight'))
end
local function find(id) return rootWidget:recursiveGetChildById(id) end
local function page() return find('Cat6New') end
local function menuIds()
    local ids = {}
    for _, group in ipairs(page().Menu.Groups:getChildren()) do ids[#ids + 1] = group:getChildByIndex(1):getId() end
    return table.concat(ids, ' ')
end
local function press(id)
    local button = page().Menu.Groups:recursiveGetChildById(id)
    button.onClick(button)
end
local function askedList()
    local list = {}
    for _, r in ipairs(asked) do list[#list + 1] = r[1] .. ':' .. r[2] end
    asked = {}
    return table.concat(list, ' ')
end

local function result(overrides)
    local data = {
        accountId = 9, isFriendOrInvited = false, isOnBlacklist = false, showAccountInfo = true, isOnline = true,
        lastGameLogin = 1766000000, isPremium = true, loyaltyTitle = 'Sage of Tibia', badges = {}, characters = {}
    }
    for i = 1, 5 do data.badges[i] = { id = i, name = 'Badge ' .. i } end
    for i = 1, 5 do
        data.characters[i] = { id = 100 + i, name = 'Friend Number ' .. i, isMain = i == 1, title = i == 2 and 'Gold Hoarder' or '',
            vocation = 'Elite Knight', world = 'Canary', level = 400 + i, isOnline = i == 1,
            outfit = { type = 128, head = 78, body = 69, legs = 58, feet = 76, addons = 3 } }
    end
    for k, v in pairs(overrides or {}) do data[k] = v end
    return data
end
local FirstRow
local function details(i)
    local found = {}
    for _, w in ipairs(find('socialWindow'):recursiveGetChildren()) do
        if w:getStyleName() == 'SocialDetailsButton' and w:isVisible() then found[#found + 1] = w end
    end
    return found[i]
end

step(function()
    g_minimap.saveOtmm = function() end -- the explored minimap of the user stays as it is
    g_game.setClientVersion(g_game.getFixedClientVersion())
    if EnterGame and EnterGame.hide then EnterGame.hide() end
    local file = assert(io.open(RECORD, 'w'))
    file:write('< 100 000F\n< 200000 1D\n')
    file:close()
    g_game.playRecord('zz_charinfo.txt')
end)
step(function() end)
step(function()
    os.remove(RECORD)
    test('simulated session', function() eq(g_game.isOnline(), true, 'online') end)
    protocol = ProtocolGame.create()
    g_game.requestCharacterInfo = function(...) asked[#asked + 1] = { ... } end
    social.sendFriendAction = function(...) actions[#actions + 1] = { ... } end
    social.show()
    social.selectTab('search')
    social.setSearchResult(result())
end)
shot('search')
step(function()
    test('search: both buttons need a main character and no friendship (official condition)', function()
        local invite, blacklist
        for _, w in ipairs(find('socialWindow'):recursiveGetChildren()) do
            if w:getText() == tr('Invite as friend') then invite = w end
            if w:getText() == tr('Add to Blacklist') then blacklist = w end
        end
        eq(invite:isEnabled(), true) eq(blacklist:isEnabled(), true)
        social.setSearchResult(result({ isFriendOrInvited = true }))
        eq(invite:isEnabled(), false, 'friend invite') eq(blacklist:isEnabled(), false, 'friend blacklist')
        social.setSearchResult(result())
    end)
    test('search: the button opens the page of that character, asked by its id', function()
        eq(details(2) ~= nil, true, 'button')
        details(2).onClick(details(2))
        eq(askedList(), '102:0 102:10 102:9')
        eq(page():isVisible(), true, 'page')
        eq(find('backButton'):isVisible(), true, 'Back')
        eq(page().CharacterBox:getText(), tr('Loading...'))
    end)
    test('the answers that came before the character is known are left out', function()
        stats(1)
        eq(page().Stats.Left.Rows.experience.Value:getText(), '-')
    end)
    test('achievements: the public ones of the official client, with the texts of 15.40', function()
        local list = modules.game_cyclopedia.ACHIEVEMENTS
        local public = 0
        for id, achievement in pairs(list) do
            assert(achievement.name and achievement.description and achievement.grade, 'incomplete ' .. id)
            if not achievement.secret then
                public = public + 1
            end
        end
        eq(public, 380)
        eq(list[623].name, 'Enemy Mine')
        eq(list[623].grade, 2)
        eq(list[572].name, 'Errand Runner')
    end)
    base('Friend Number 2', false)
    inspection('Friend Number 2')
    test('box and menu of another character: no Store Summary nor Character Titles', function()
        eq(page().CharacterBox:getText(), 'Friend Number 2')
        eq(page().CharacterBox.Title:getText(), 'Gold Hoarder')
        eq(menuIds(), 'general battle achievements items appearances')
    end)
    test('an item without market data has its own name in the summary', function()
        local gold = g_things.getThingType(3031, ThingCategoryItem)
        eq(gold:getName():lower(), 'gold coin') eq(gold:getMarketData().name, '', 'market name')
    end)
    test('equipment of the other character', function()
        local items = 0
        for _, cell in ipairs(page().Inspect.Equipment:getChildren()) do
            if cell.Item:isVisible() and cell.Item:getItemId() == 3365 then items = items + 1 end
        end
        eq(items, 1) eq(page().Inspect.WheelButton:isVisible(), false, 'wheel')
    end)
end)
shot('inspect')
step(function()
    press('general')
    test('stats are asked for the same id', function() eq(askedList(), '102:1 102:10') end)
    stats(987654321)
    answer(10, b8(1) .. b8(1) .. b8(1) .. str('Sage of Tibia') .. b8(2) .. b32(1) .. str('A') .. b32(2) .. str('B'))
    test('stats of the packet, not of the player', function()
        eq(page().Stats.Left.Rows.experience.Value:getText(), comma_value(987654321))
        eq(page().Stats.Left.Rows.capacity.Value:getText(), comma_value(1234))
    end)
end)
shot('stats')
step(function()
    answer(10, b8(0))
    test('account kept to itself: no account rows nor badges', function()
        local rows = page().Stats.Left.Rows
        for _, id in ipairs({ 'accountStatus', 'accountOnline', 'loyalty', 'line250' }) do eq(rows[id]:isVisible(), false, id) end
        eq(page().Stats.Right.Badges:isVisible(), false, 'badges')
        eq(page().Stats.Right.BadgesTitle:isVisible(), false, 'title')
    end)
end)
shot('stats_no_account')
step(function()
    press('battle')
    answer(3, b16(1) .. b16(1) .. b16(1) .. b32(1766000000) .. str('Died at level 400 by a dragon'))
    test('deaths', function() eq(page().History.Table.data:getChildCount(), 1) end)
    refuse(9, 3)
    test('an error of another view does not cover the page', function() eq(page().Error:isVisible(), false) end)
    page().CharacterBox.onClick()
    refuse(9, 3)
    test('inspection refused: official text', function()
        eq(page().Error:isVisible(), true)
        eq(page().Error.Text:getText(), tr('You are not allowed to inspect this character.'))
    end)
end)
shot('refused')
step(function()
    asked = {}
    local back = find('backButton')
    back.onClick(back)
    test('Back returns to the result of the search', function()
        eq(page(), nil, 'page') eq(back:isVisible(), false, 'Back') eq(details(1) ~= nil, true, 'table')
    end)
    details(1).onClick(details(1))
    base('Friend Number 1', true)
    test('own character of the account: the seven entries', function()
        eq(menuIds(), 'general battle achievements items appearances store titles')
    end)
    social.selectTab('friends')
    test('another tab closes the page', function() eq(page(), nil) eq(find('backButton'):isVisible(), false) end)
    social.setFriends({ { accountId = 9, name = 'Friend Number 1', title = 'Gold Hoarder', level = 412, vocation = 'Elite Knight',
        world = 'Canary', group = 2, outfit = { type = 128, head = 78, body = 69, legs = 58, feet = 76, addons = 3 } } })
end)
shot('friends')
step(function()
    actions = {}
    details(1).onClick(details(1))
    test('the button of the friend searches its account', function()
        eq(actions[#actions][1], social.FriendAction.SearchAccount) eq(actions[#actions][2], 'Friend Number 1')
    end)
    social.setSearchResult(result({ showAccountInfo = false }))
end)
shot('search_no_account')
step(function()
    local badges = {}
    for i = 1, 11 do badges[i] = { id = i, name = 'Badge ' .. i } end
    social.setSearchResult(result({ badges = badges, isOnline = false, isFriendOrInvited = true }))
end)
shot('search_badges')
step(function()
    details(1).onClick(details(1))
    refuse(0, 2)
    test('character refused: official text and its name', function()
        eq(page().Error.Text:getText(), tr("You are not allowed to see this character's data."))
        eq(page().CharacterBox:getText(), 'Friend Number 1')
    end)
    social.hide()
    asked = {}
    cyclopedia.show('character')
    test('own page after it: id 0 and the data of the player', function()
        eq(askedList(), '0:0 0:11 0:10 0:9')
        base('Me', true)
        eq(page().CharacterBox:getText(), g_game.getLocalPlayer():getName())
        eq(menuIds(), 'general battle achievements items appearances store titles')
        eq(page().Inspect.WheelButton:isVisible(), true, 'wheel')
    end)
end)
shot('own')
step(function() local b = page().Menu.Groups:recursiveGetChildById('items') b.onClick(b) end)
step(function()
    signalcall(g_game.onUpdateCyclopediaCharacterItemSummary, { inventory = { { itemId = 3031, tier = 0, amount = 57 }, { itemId = 3365, tier = 0, amount = 1 } } })
    test('item summary: gold coin by its name', function()
        local texts = {}
        for _, w in ipairs(page().Items.List.data:recursiveGetChildren()) do texts[#texts + 1] = w:getText():lower() end
        eq(table.contains(texts, 'gold coin'), true) eq(table.contains(texts, '?'), false, 'question mark')
    end)
end)
shot('items')
step(function()
    cyclopedia.hide()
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

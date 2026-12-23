-- Phase 4 offline tests, group "battle_social_market": Battle List (11-13 filter tooltips, 11-14 configuration menu,
-- 11-16 heights and filters button), Team Finder (11-24 texts, status tooltips, join/leave button, errors, Info box,
-- "x Any"), Market Class/Tier (06-11) and the colours that moved from the Lua to styles/tokens (15-4/15-18).
--   powershell -File tools\run_lua_tests.ps1 -Suite fase4_battle_social_market
-- Each result goes to the log as "LUATEST PASS|FAIL <name>". Sources: battlelist.qml, TeamJoinPage.qml,
-- TeamAssemblePage.qml, TibiaTeamFinderStatus.qml, MarketCategorySelection.qml, client.en.qm (15.40).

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

local function test(name, fn)
    local ok, err = pcall(fn)
    report(name, ok, err)
end

-- replaces tbl[name] while fn runs, restoring it even on error
local function withField(tbl, name, stub, fn)
    local real = tbl[name]
    tbl[name] = stub
    local ok, err = pcall(fn)
    tbl[name] = real
    if not ok then error(err, 0) end
end

local function hex(color)
    if type(color) == 'string' then
        return color:lower()
    end
    return string.format('#%02x%02x%02x', color.r, color.g, color.b)
end

local function styleValue(styleName, key)
    local style = g_ui.getStyle(styleName)
    assert(style, 'style ' .. styleName .. ' missing')
    return style[key]
end

-- first descendant of parent whose text is `text`
local function findByText(parent, text)
    for _, child in ipairs(parent:recursiveGetChildren()) do
        if child.getText and child:getText() == text then
            return child
        end
    end
end

-- runs fn while g_ui.createWidget records the widgets of the given style
local function captureCreated(styleName, fn)
    local created = {}
    local real = g_ui.createWidget
    withField(g_ui, 'createWidget', function(style, parent)
        local widget = real(style, parent)
        if style == styleName then
            created[#created + 1] = widget
        end
        return widget
    end, fn)
    return created
end

local FILTERS = {
    { 'hidePlayers', 'Players' }, { 'hideKnights', 'Knights' }, { 'hidePaladins', 'Paladins' },
    { 'hideDruids', 'Druids' }, { 'hideSorcerers', 'Sorcerers' }, { 'hideMonks', 'Monks' },
    { 'hideSummons', 'Summons' }, { 'hideNPCs', 'NPCs' }, { 'hideMonsters', 'Monsters' },
    { 'hideSkulls', 'Non-Skulled Players' }, { 'hideParty', 'Party Members' },
    { 'hideMembersOwnGuild', 'Members of Own Guild' },
}

local function runBattle()
    local battle = modules.game_battle
    assert(battle and battle.getBattleListInstances, 'game_battle not loaded')
    local main = battle.getBattleListInstances()[0]
    assert(main and main.window, 'main battle list missing')
    local window = main.window

    -- 11-13 -------------------------------------------------------------------------------------------------------
    test('11-13 battle: tooltip "Hide %1" while shown and "Show %1" while hidden (battlelist_configure_menuentry_*)', function()
        for _, filter in ipairs(FILTERS) do
            local button = window:recursiveGetChildById(filter[1])
            assert(button, filter[1] .. ' missing')
            local was = button:isChecked()
            -- toggle first: the tooltip is rebuilt on a change, so it is made again in the language of the test
            button:setChecked(not was)
            button:setChecked(false)
            eq(button:getTooltip(), 'Hide ' .. filter[2], filter[1] .. ' shown')
            button:setChecked(true)
            eq(button:getTooltip(), 'Show ' .. filter[2], filter[1] .. ' hidden')
            button:setChecked(was)
            eq(battle.getFilterTooltip(filter[1], false), 'Hide ' .. filter[2], 'getFilterTooltip')
        end
        eq(battle.getFilterTooltip('nothing', true), nil, 'unknown id')
    end)

    test('11-13 battle: filter buttons are TibiaButton grey 20x20, down while the group is shown', function()
        eq(styleValue('BattleIcon', 'image-source'), '/images/ui/buttons/button-grey-down', 'shown')
        eq(styleValue('BattleIcon', '$checked')['image-source'], '/images/ui/buttons/button-grey-up', 'hidden')
        eq(styleValue('BattleIcon', '$pressed')['image-source'], '/images/ui/buttons/button-grey-down', 'pressed')
        local button = window:recursiveGetChildById('hidePlayers')
        eq(button:getWidth(), 20, 'width')
        eq(button:getHeight(), 20, 'height')
        local was = button:isChecked()
        button:setChecked(false)
        eq(button:getImageSource(), '/images/ui/buttons/button-grey-down', 'widget shown')
        button:setChecked(true)
        eq(button:getImageSource(), '/images/ui/buttons/button-grey-up', 'widget hidden')
        button:setChecked(was)
    end)

    -- 11-14 -------------------------------------------------------------------------------------------------------
    test('11-14 battle: configuration menu has the official entries, the groups and nothing invented', function()
        local menus = captureCreated('BattleListSubMenu', function()
            main:showContextMenu(window:getChildById('contextMenuButton'), { x = 50, y = 50 }, MouseLeftButton)
        end)
        eq(#menus, 1, 'menu created')
        local menu = menus[1]
        local ok, err = pcall(function()
            eq(menu:getChildById('editBattleListName'):getText(), 'Edit Name', 'battlelist_rename')
            eq(menu:getChildById('openNewBattleList'):getText(), 'Open secondary battle list', 'battlelist_open_secondary')
            eq(menu:getChildById('makePrimaryBattleList'):getText(), 'Set as primary battle list', 'battlelist_make_primary')
            eq(menu:getChildById('sortAscByHitPoints'):getText(), 'Sort Ascending by % Hit Points', 'sortby_hitpoints')
            for _, filter in ipairs(FILTERS) do
                local entry = menu:getChildById('menu_' .. filter[1])
                assert(entry, 'menu_' .. filter[1] .. ' missing')
                eq(entry:getText(), filter[2], filter[1] .. ' text')
                local button = window:recursiveGetChildById(filter[1])
                eq(entry:isChecked(), not button:isChecked(), filter[1] .. ' checked = shown')
            end
            for _, invented in ipairs({ 'Create New Battle List', 'Clear Configurations', 'Close Battle List' }) do
                eq(findByText(menu, invented), nil, invented)
            end
        end)
        menu:destroy()
        assert(ok, err)
    end)

    test('11-14 battle: a group entry of the menu toggles the filter button', function()
        local button = window:recursiveGetChildById('hideNPCs')
        local was = button:isChecked()
        local menus = captureCreated('BattleListSubMenu', function()
            main:showContextMenu(window:getChildById('contextMenuButton'), { x = 50, y = 50 }, MouseLeftButton)
        end)
        local entry = menus[1]:getChildById('menu_hideNPCs')
        entry:setChecked(not entry:isChecked())
        eq(button:isChecked(), not was, 'button toggled')
        eq(button:getTooltip(), (not was) and 'Show NPCs' or 'Hide NPCs', 'tooltip follows')
        button:onClick() -- back
        eq(button:isChecked(), was, 'restored')
        if not menus[1]:isDestroyed() then
            menus[1]:destroy()
        end
    end)

    test('11-14 battle: right click on the window opens the same configuration menu', function()
        local popups
        local menus = captureCreated('BattleListSubMenu', function()
            popups = captureCreated('PopupMenu', function()
                eq(window.onMousePress(window, { x = 60, y = 60 }, MouseRightButton), true, 'handled')
            end)
        end)
        eq(#menus, 1, 'BattleListSubMenu opened')
        eq(#popups, 0, 'no invented PopupMenu')
        menus[1]:destroy()
    end)

    test('15-4 battle: "(Premium feature)" is TibiaText in blue2 with the menu font', function()
        local menus = captureCreated('BattleListSubMenu', function()
            main:showContextMenu(window:getChildById('contextMenuButton'), { x = 50, y = 50 }, MouseLeftButton)
        end)
        local tag = menus[1]:recursiveGetChildById('premiumTag')
        eq(hex(tag:getColor()), '#1872c3', 'context_premium_feature colour')
        eq(tag:getText(), '(Premium feature)', 'text')
        menus[1]:destroy()
    end)

    -- 11-16 -------------------------------------------------------------------------------------------------------
    test('11-16 battle: heights of battlelist.qml (initial 75, min 48 + 38, + 19 of frame)', function()
        eq(battle.getBattleListInitialHeight(), 94, 'initial')
        eq(battle.getBattleListMinimumHeight(true), 105, 'minimum with filters')
        eq(battle.getBattleListMinimumHeight(false), 57, 'minimum without filters')
        local shown = not toboolean(tostring(main:isHidingFilters()))
        local border = window:getChildById('bottomResizeBorder')
        eq(border:getMinimum(), battle.getBattleListMinimumHeight(shown), 'resize border minimum')
        if not window:isOn() then
            assert(window:getHeight() >= battle.getBattleListMinimumHeight(shown), 'window below the minimum')
        end
    end)

    test('11-16 battle: filters button disabled while minimized', function()
        local button = window:getChildById('toggleFilterButton')
        local wasMinimized = window:isOn()
        window:minimize(true)
        eq(button:isEnabled(), false, 'minimized')
        window:maximize(true)
        eq(button:isEnabled(), true, 'maximized')
        if wasMinimized then
            window:minimize(true)
        end
    end)

    test('15-18 battle: colours of battle.lua come from tokens (styles of battle.otui)', function()
        eq(hex(styleValue('BattleListPrimaryCaption', 'color')), '#dfdfdf', 'WidgetCaptionHighilght (white1)')
        eq(hex(styleValue('BattleListPremiumMark', 'color')), '#1872c3', 'blue2')
        eq(hex(styleValue('BattleListTooltipText', 'color')), '#3f3f3f', 'tooltip-text')
    end)
end

local function runSocial()
    local social = modules.game_social
    assert(social and social.Tabs, 'game_social not loaded')

    test('social tabs: official tooltips, on the chosen tab too', function()
        local online = g_game.isOnline
        g_game.isOnline = function() return true end
        local ok, err = pcall(social.show)
        g_game.isOnline = online
        assert(ok, err)
        local window
        for _, child in ipairs(g_ui.getRootWidget():getChildren()) do
            if child:getStyleName() == 'SocialWindow' then window = child end
        end
        assert(window, 'no window')
        local seen = {}
        for _, child in ipairs(window.tabBar:recursiveGetChildren()) do
            local text = child:getTooltip()
            if text and text ~= '' then seen[text] = (seen[text] or 0) + 1 end
        end
        for _, text in ipairs({ 'Join Team', 'Assemble Team', 'Friend List', 'Friends Invitations', 'Friends Search', 'Badges', 'Friends Config' }) do
            eq(seen[tr(text)], 1, text)
        end
        window:hide()
    end)

    test('11-24 team finder: official texts of the join list', function()
        eq(social.formatStartTime(0), 'Immediately', 'teamfinder_start_time_immediately')
        eq(social.formatLevels(0, 0), 'Any', 'any')
        local texts = {}
        for _, entry in ipairs(social.JitterTimes) do
            texts[#texts + 1] = entry[1] .. '=' .. entry[2]
        end
        eq(table.concat(texts, ','), '0min=0,15min=15,30min=30,1h=60,2h=120,3h=180,6h=360,12h=720', 'jitterTimeModel')
    end)

    test('11-24 team finder: status tooltips of TibiaTeamFinderStatus (teamfinder_state_*)', function()
        local M = social.MemberStatus
        eq(social.getStatusTooltip(M.Pending), 'Pending', 'pending')
        eq(social.getStatusTooltip(M.Invited), 'Invited', 'invited')
        eq(social.getStatusTooltip(M.Accepted), 'Accepted', 'accepted')
        eq(social.getStatusTooltip(M.Rejected), 'Rejected', 'rejected')
        eq(social.getStatusTooltip(M.None), nil, 'not in team: no icon')
        eq(social.getStatusIcon(M.Pending)[1], 'icon-pending', 'pending image')
        eq(social.getStatusIcon(M.Accepted)[1], '/images/icons/icon-yes', 'accepted image')
    end)

    test('11-24 team finder: join/leave button (onJoinLeaveTeamClicked) instead of the menu', function()
        local M = social.MemberStatus
        eq(social.joinLeaveText(M.None), 'Join Team', 'temfinder_join')
        eq(social.joinLeaveText(M.Pending), 'Leave Team', 'temfinder_leave')
        local team = { leader = 'Somebody', leaderId = 77, status = M.None }
        eq(social.canJoinOrLeave(team, true), true, 'selected')
        eq(social.canJoinOrLeave(team, false), false, 'not selected')
        team.status = M.Rejected
        eq(social.canJoinOrLeave(team, true), false, 'rejected')
        local sent = {}
        withField(social, 'sendJoinTeam', function(id) sent[#sent + 1] = 'join' .. id end, function()
            withField(social, 'sendLeaveTeam', function(id) sent[#sent + 1] = 'leave' .. id end, function()
                social.onJoinLeaveTeamClicked({ leaderId = 77, status = M.None })
                social.onJoinLeaveTeamClicked({ leaderId = 77, status = M.Accepted })
            end)
        end)
        eq(table.concat(sent, ','), 'join77,leave77', 'sent')
    end)

    test('11-24 team finder: member menu with Accept / Invite / Reject only', function()
        local M = social.MemberStatus
        local function texts(status)
            local list = {}
            for _, option in ipairs(social.memberStatusOptions({ id = 5, status = status })) do
                list[#list + 1] = option[1]
            end
            return table.concat(list, ',')
        end
        eq(texts(M.Pending), 'Accept,Invite,Reject', 'pending')
        eq(texts(M.Invited), 'Accept,Reject', 'invited')
        eq(texts(M.Accepted), 'Reject', 'accepted')
        eq(texts(M.Rejected), 'Accept,Invite', 'rejected')
        eq(#social.memberStatusOptions({ status = M.Pending }), 0, 'no id (leader)')
    end)

    test('11-24 team finder: official errors (teamfinder_*_error) with the bullet', function()
        local bullet = '\149 '
        local function errors(team)
            return social.validateTeam(team)
        end
        local base = { minLevel = 0, maxLevel = 0, slots = 0, freeSlots = 0, accepted = 1 }
        eq(#errors(base), 0, 'valid')
        local e = errors({ minLevel = 50, maxLevel = 40, slots = 0, freeSlots = 0 })
        eq(e[1], bullet .. 'Miniumm level must not be higher than maximum level', 'level range')
        e = errors({ minLevel = 0, maxLevel = 0, slots = 2, freeSlots = 0, accepted = 3, freeTyped = false })
        eq(e[1], bullet .. 'Team size must equal at least the number of accepted team members', 'team size')
        e = errors({ minLevel = 0, maxLevel = 0, slots = 5, freeSlots = 5, accepted = 1, freeTyped = true })
        eq(e[1], bullet .. 'Combined number of free slots and accepted members must be lower than number of entered team size',
            'free spots')
        e = errors({ minLevel = 0, maxLevel = 0, slots = 5, freeSlots = 5, accepted = 1, freeTyped = false })
        eq(#e, 0, 'empty Free Slots is filled by the client')
        e = errors({ minLevel = 0, maxLevel = 0, slots = 0, freeSlots = 0, timeMissing = true })
        eq(e[1], bullet .. 'No start time selected', 'start time')
    end)

    test('11-24 team finder: externalMembers and "accepted+external/size"', function()
        eq(social.externalMembers(10, 3, 2), 5, 'size 10, 3 free, 2 accepted')
        eq(social.externalMembers(0, 3, 2), 0, 'no team size')
        eq(social.acceptedStatusText(2, 5, 10), '2+5/10', 'all parts')
        eq(social.acceptedStatusText(2, 0, 0), '2', 'only accepted')
    end)

    test('15-18 social: colours by style and token, none in the Lua', function()
        eq(hex(styleValue('SocialRow', 'background-color')), '#484848', 'tableViewItemColor')
        eq(hex(styleValue('SocialRow', '$on')['background-color']), '#414141', 'tableViewAlternateColor')
        eq(hex(styleValue('SocialRow', '$checked')['background-color']), '#585858', 'tableViewSelectionColor')
        eq(hex(styleValue('SocialText', 'color')), '#c0c0c0', 'Dialog / TextFieldText')
        eq(hex(styleValue('SocialText', '$on')['color']), '#f4f4f4', 'TextFieldTextSelected')
        eq(hex(styleValue('SocialTitleText', 'color')), '#909090', 'Caption')
        eq(hex(styleValue('SocialKindText', 'color')), '#f7f7f7', 'WhiteCaption')
        eq(hex(styleValue('SocialVipNameText', '$on')['color']), '#60f860', 'VipOnline')
        eq(hex(styleValue('SocialOnlineStatusText', 'color')), '#f86060', 'VipOffline')
        eq(hex(styleValue('SocialTable', 'background-color')), '#404040', 'tableViewBackgroundColor')
        eq(hex(styleValue('SocialHeader', 'background-color')), '#363636', 'header')
        eq(styleValue('SocialEmpty', 'font'), styleValue('TibiaText', 'font'), 'empty text is TibiaText')
        eq(social.RowColors, nil, 'RowColors table gone')
    end)

    test('11-24 join tab: empty list text, chosen row, edit button and its tooltip', function()
        local panel = g_ui.createWidget('UIWidget', rootWidget)
        panel:setSize({ width = 750, height = 421 })
        local ok, err = pcall(function()
            withField(social, 'isPremium', function() return true end, function()
                withField(social, 'requestTeamList', function() end, function()
                    social.Tabs.join.create(panel)
                    social.Tabs.join.show()
                    assert(findByText(panel, 'Currently no one is assembling a team. Assemble your own team!'),
                        'teamfinder_no_teams')
                    local M = social.MemberStatus
                    social.onTeamList({ exceeded = false, teams = {
                        { leaderId = 11, leader = 'Leader One', minLevel = 0, maxLevel = 0, vocations = 0, slots = 5,
                          usedSlots = 1, startTime = 0, type = 1, activityId = 1, status = M.None },
                        { leaderId = 12, leader = 'Leader Two', minLevel = 0, maxLevel = 0, vocations = 0, slots = 5,
                          usedSlots = 2, startTime = 0, type = 1, activityId = 1, status = M.Pending },
                    } })
                    local cell = findByText(panel, 'Leader One')
                    assert(cell, 'row of Leader One')
                    local row = cell:getParent()
                    eq(row:isChecked(), false, 'not chosen')
                    eq(row:isOn(), false, 'first row: item colour')
                    eq(row.edit:isVisible(), false, 'edit hidden on a row not chosen')
                    row.onClick()
                    eq(row:isChecked(), true, 'chosen')
                    eq(cell:isOn(), true, 'text TextFieldTextSelected')
                    eq(row.edit:isVisible(), true, 'edit on the chosen row')
                    eq(row.edit:getTooltip(), 'Join Team', 'tooltip join')
                    eq(row.status:isVisible(), false, 'no status icon when not in the team')
                    local second = findByText(panel, 'Leader Two'):getParent()
                    eq(second:isOn(), true, 'second row: alternate colour')
                    eq(second.status:getTooltip(), 'Pending', 'status tooltip')
                    second.onClick()
                    eq(second.edit:getTooltip(), 'Leave Team', 'tooltip leave')
                    eq(findByText(panel, 'Currently no one is assembling a team. Assemble your own team!'), nil,
                        'no empty text with teams')
                end)
            end)
        end)
        social.Tabs.join.reset()
        panel:destroy()
        assert(ok, err)
    end)

    test('11-24 assemble tab: listed team shows Update Team Settings, Unlist Team, Info and "x Any"', function()
        local panel = g_ui.createWidget('UIWidget', rootWidget)
        panel:setSize({ width = 750, height = 421 })
        local ok, err = pcall(function()
            withField(social, 'isPremium', function() return true end, function()
                withField(social, 'requestOwnTeam', function() end, function()
                    social.Tabs.assemble.create(panel)
                    social.Tabs.assemble.show()
                    local start = findByText(panel, 'Start Assembling Team')
                    assert(start and start:isVisible(), 'teamfinder_start_team')
                    eq(start:getWidth(), 128, 'buttonWidthWidest')
                    local M = social.MemberStatus
                    social.onOwnTeam({ minLevel = 0, maxLevel = 0, vocations = 0, slots = 10, freeSlots = 3,
                        startTime = 0, type = 2, activityId = 1, members = {
                            { id = 1, name = 'Leader', level = 100, vocation = 1, status = M.Accepted, leader = true },
                            { id = 2, name = 'Member', level = 90, vocation = 2, status = M.Accepted },
                            { id = 3, name = 'Asker', level = 80, vocation = 3, status = M.Pending },
                        } })
                    local update = findByText(panel, 'Update Team Settings')
                    assert(update and update:isVisible(), 'teamfinder_upate_team_settings')
                    local unlist = findByText(panel, 'Unlist Team')
                    assert(unlist and unlist:isVisible(), 'teamfinder_unlist_team')
                    eq(unlist:getWidth(), 128, 'unlist width')
                    assert(unlist:getMarginTop() > update:getMarginTop(), 'one button per row')
                    local info = findByText(panel, 'Info')
                    assert(info and info:isVisible(), 'Info box')
                    local any = findByText(panel, '5 x Any')
                    assert(any and any:isVisible(), '"x Any" line (10 - 3 - 2)')
                    assert(findByText(panel, '2+5/10'), 'accepted+external/size')
                    local search = findByText(panel, 'Search:')
                    eq(search:isVisible(), false, 'search hidden once listed')

                    social.onOwnTeam(nil)
                    eq(unlist:isVisible(), false, 'unlist hidden without a team')
                    eq(info:isVisible(), false, 'Info hidden without a team')
                    eq(search:isVisible(), true, 'search back')
                    assert(findByText(panel, 'Start Assembling Team'), 'start again')
                end)
            end)
        end)
        social.Tabs.assemble.reset()
        panel:destroy()
        assert(ok, err)
    end)
end

local function runMarket()
    local market = modules.game_market
    assert(market and market.getMarketTierLimit, 'game_market not loaded')

    test('06-11 market: tier options follow the class (availableTiers)', function()
        eq(market.getMarketTierLimit(-1), 10, 'All')
        eq(market.getMarketTierLimit(0), nil, 'None: no tier')
        eq(market.getMarketTierLimit(1), 1, 'class 1')
        eq(market.getMarketTierLimit(2), 2, 'class 2')
        eq(market.getMarketTierLimit(3), 3, 'class 3')
        eq(market.getMarketTierLimit(4), 10, 'class 4')
    end)

    test('06-11 market: Class and Tier disabled without classification, Tier by the chosen class', function()
        local panel = market.marketWindow and market.marketWindow.contentPanel
        assert(panel, 'market window missing')
        local class, tier = panel.classFilter, panel.tierFilter
        market.updateMarketClassFilter(false)
        eq(class:isEnabled(), false, 'class disabled')
        eq(tier:isEnabled(), false, 'tier disabled')
        eq(class:getText(), 'All', 'class text')
        market.updateMarketClassFilter(true)
        eq(class:isEnabled(), true, 'class enabled')
        eq(tier:isEnabled(), true, 'tier enabled with All')
        eq(#tier.options, 11, 'Tier 0..10')
        eq(tier.options[11].text, 'Tier 10', 'market_filter_tier')
        class:setCurrentIndex(4) -- Class 2
        eq(#tier.options, 3, 'Tier 0..2 for class 2')
        eq(tier:isEnabled(), true, 'tier enabled for class 2')
        class:setCurrentIndex(2) -- None
        eq(tier:isEnabled(), false, 'tier disabled for None')
        eq(tier:getText(), 'Tier 0', 'tier back to 0')
        class:setCurrentIndex(1)
        market.updateMarketClassFilter(false)
        eq(hex(tier:getColor()), '#707070', 'disabled text (TibiaComboBox $disabled)')
    end)

    test('06-11 market: typing a search enables Class, clearing it without a category disables it again', function()
        local panel = market.marketWindow and market.marketWindow.contentPanel
        assert(panel, 'market window missing')
        local okSearch = pcall(function()
            panel.searchText:setText('sword')
            market.onSearchItem(panel.searchText)
        end)
        assert(okSearch, 'search failed')
        eq(panel.classFilter:isEnabled(), true, 'class with a search')
        panel.searchText:setText('')
        market.onSearchItem(panel.searchText)
        eq(panel.classFilter:isEnabled(), false, 'class after clearing the search')
        eq(panel.tierFilter:isEnabled(), false, 'tier after clearing the search')
    end)

    test('15-18 market: dubious offer colours come from styles (MarketOffersView.qml)', function()
        eq(hex(styleValue('MarketDubiousText', 'color')), '#c87d7d', 'dubious')
        eq(hex(styleValue('MarketDubiousTextSelected', 'color')), '#b01111', 'dubious selected')
    end)
end

local function run()
    -- the expected texts are the English ones of client.en.qm: run in 'en' and give back the user's language
    local locale = modules.client_locales.getCurrentLocale and modules.client_locales.getCurrentLocale().name
    modules.client_locales.setLocale('en')
    local ok, err = pcall(function()
        runBattle()
        runSocial()
        runMarket()
    end)
    if locale then modules.client_locales.setLocale(locale) end
    if not ok then error(err, 0) end
end

function init()
    scheduleEvent(function()
        local ok, err = pcall(run)
        if not ok then
            failed = failed + 1
            g_logger.info('LUATEST FAIL setup ' .. tostring(err))
        end
        g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
        scheduleEvent(function() g_app.exit() end, 1200)
    end, 3000)
end

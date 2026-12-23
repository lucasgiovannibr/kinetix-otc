-- Analysers and Options as the official 15.40: configure tooltips, windows that ask for a target, menus, export of the
-- hunting session, Drop Tracker; helps, warnings, big cursor and backup files of the Options. Simulated session.
--   powershell -File tools\run_lua_tests.ps1 -Suite analisadoresopcoes
-- The captures wtest_analisadoresopcoes_*.png are checked by eye.

local passed, failed = 0, 0
local function report(name, ok, detail)
    if ok then passed = passed + 1; g_logger.info('LUATEST PASS ' .. name)
    else failed = failed + 1; g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(detail or '')) end
end
local function test(name, fn) report(name, pcall(fn)) end
local function eq(a, b, label)
    if a ~= b then error((label or 'value') .. ': expected ' .. tostring(b) .. ', got ' .. tostring(a), 2) end
end
local function has(text, part, label)
    if not tostring(text):find(part, 1, true) then
        error((label or 'text') .. ': "' .. part .. '" not in "' .. tostring(text) .. '"', 2)
    end
end

local RECORD = 'records/zz_analisadores.txt'
local A = modules.game_analyser
local steps, language, saved = {}, nil, {}
local premium = true
local function step(fn) steps[#steps + 1] = fn end
local function shot(name) step(function() g_app.doScreenshot('wtest_analisadoresopcoes_' .. name .. '.png') end) end

local function menu()
    for _, w in ipairs(g_ui.getRootWidget():getChildren()) do
        if w:getClassName() == 'UIPopupMenu' then return w end
    end
    error('no menu')
end
local function options()
    local list = {}
    for _, w in ipairs(menu():getChildren()) do
        if w:getText() ~= '' then list[#list + 1] = w:getText() end
    end
    return table.concat(list, '|')
end
local function choose(text)
    for _, w in ipairs(menu():getChildren()) do
        if w:getText() == text then signalcall(w.onClick, w, { x = 300, y = 200 }); return end
    end
    error('no option ' .. text)
end
local function configure(id)
    local button = A.openedWindows[id]:getChildById('contextMenuButton')
    signalcall(button.onClick, button, { x = 500, y = 120 })
end
local function place(id, x, height)
    local window = A.openedWindows[id]
    window:setParent(g_ui.getRootWidget())
    window:show(); window:open()
    window:setPosition({ x = x, y = 60 })
    if height then window:setHeight(height) end
    return window
end
local function item(id, count)
    return { getId = function() return id end, getCount = function() return count or 1 end }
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
    g_game.playRecord('zz_analisadores.txt')
end)
step(function() end)
step(function()
    assert(g_game.isOnline(), 'not online')
    os.remove(RECORD)
    saved.isPremium, saved.shield, saved.value = LocalPlayer.isPremium, LocalPlayer.getShield, ItemsDatabase.getLootValue
    LocalPlayer.isPremium = function() return premium end
    ItemsDatabase.getLootValue = function(id) return id == 3043 and 10000 or 100 end
    g_map.getSpectators = function() return {} end -- the record has no map
end)

step(function()
    test('every analyser says what its button configures', function()
        for id, name in pairs({ huntingButton = 'Hunting Session Analyser', partyButton = 'Hunting Session Analyser',
            impactButton = 'Impact Analyser', damageButton = 'Damage Input Analyser', xpButton = 'XP Analyser',
            dropButton = 'Drop Tracker', lootButton = 'Loot Analyser', supplyButton = 'Supply Analyser' }) do
            local window = A.openedWindows[id]
            local button = window:getChildById('contextMenuButton')
            eq(button:getTooltip(), 'Click here to configure the ' .. name .. '.', id)
            eq(button:isExplicitlyVisible(), true, id)
            eq(window:getChildById('toggleFilterButton'):isExplicitlyVisible(), false, id)
            eq(window:getChildById('newWindowButton'):isExplicitlyVisible(), false, id)
        end
    end)
    place('huntingButton', 200); place('xpButton', 380); place('impactButton', 560, 300)
    place('damageButton', 740, 300); place('lootButton', 920); place('partyButton', 1100)
end)

local targets = {
    { 'xpButton', 'Set XP Per Hour Target', 'Set the desired XP per Hour target to compare your current performance with the desired value. Only numbers are allowed.', function() return A.XPAnalyser.target end },
    { 'lootButton', 'Set Loot Per Hour Target', 'Set the desired loot per hour target to compare your current performance with the desired value. Only numbers are allowed.', function() return A.LootAnalyser.target end, 'Set Loot Target' },
    { 'supplyButton', 'Set Supply Per Hour Target', 'Set the desired supply per hour target to compare your current loss with the desired value. Only numbers are allowed.', function() return A.SupplyAnalyser.target end, 'Set Supply Target' },
    { 'impactButton', 'Set DPS target', 'Set the desired DPS target to compare your current performance with the desired value:', function() return A.ImpactAnalyser.targetDPS end, 'Set DPS Target' },
    { 'impactButton', 'Set HPS target', 'Set the desired HPS target to compare your current performance with the desired value:', function() return A.ImpactAnalyser.targetHPS end, 'Set HPS Target' },
    { 'dropButton', nil, 'Enter a value in gold here. If you have a Premium account, all item drops that exceed this value will automatically appear in the tracking window.\n\nEnter "0" to disable automatic tracking. You will need to select items to track in the Item Information dialog.', function() return A.DropTrackerAnalyser.autoTrackAboveValue end, 'Drop Tracker Configuration' },
}
for i, case in ipairs(targets) do
    step(function()
        test('value window: ' .. (case[5] or case[2]), function()
            configure(case[1])
            if case[2] then choose(case[2]) end
            local box = A.valueWindow
            assert(box and box:isVisible(), 'no window')
            eq(box:getText(), case[5] or case[2])
            eq(box:getChildByIndex(1):getText(), case[3])
            box.lineEdit:setText('')
            for char in ('12a34-5'):gmatch('.') do box.lineEdit:appendText(char) end
            eq(box.lineEdit:getText(), '12345', 'only numbers')
        end)
    end)
    step(function()
        g_app.doScreenshot('wtest_analisadoresopcoes_alvo' .. i .. '.png')
        test('value window: Ok keeps the number ' .. i, function()
            A.valueWindow.onEnter()
            eq(A.valueWindow, nil); eq(case[4](), 12345)
            local boxes = {}
            for _, w in ipairs(g_ui.getRootWidget():getChildren()) do
                if w:getClassName() == 'UIInputBox' then boxes[#boxes + 1] = w:getText() .. tostring(w:isVisible()) end
            end
            eq(table.concat(boxes, ','), '', 'boxes left')
        end)
    end)
end

step(function()
    test('impact and input: Show Session Values and Show Recent Values take turns', function()
        for _, id in ipairs({ 'impactButton', 'damageButton' }) do
            configure(id); has(options(), 'Show Session Values', id); choose('Show Session Values')
            configure(id); has(options(), 'Show Recent Values', id); choose('Show Recent Values')
            configure(id); has(options(), 'Show Session Values', id); menu():destroy()
        end
    end)
    test('input: the percentage of a source tells the absolute value', function()
        A.InputAnalyser:addInputDamage(1500, 0, 'dragon')
        A.InputAnalyser:updateWindow(true)
        local row = A.InputAnalyser.window.contentsPanel.dmgSrc:getChildById('dragon')
        eq(row.desc:getTooltip(), 'Absolute: 1,500')
    end)
end)

step(function()
    local party = A.PartyHuntAnalyser
    local shield, reset, price = ShieldNone, 0, nil
    LocalPlayer.getShield = function() return shield end
    local realReset, realPrice, realValue = g_game.sendPartyAnalyzerReset, g_game.sendPartyAnalyzerPriceType, g_game.sendPartyAnalyzerPriceValue
    g_game.sendPartyAnalyzerReset = function() reset = reset + 1 end
    g_game.sendPartyAnalyzerPriceType = function(kind) price = kind end
    g_game.sendPartyAnalyzerPriceValue = function() end
    test('party menu: without a party it clears the last session', function()
        party.membersData = { [0] = { 0, 1, 50, 20, 7, 8 }, [7] = { 7, 1, 5, 2, 7, 8 } }
        party.membersName = { [0] = '3 others', [7] = 'Somebody' }
        party:updateWindow(true, true)
        local list = party.window.contentsPanel.party
        eq(list:getChildById(0).nameTooltip:isExplicitlyVisible(), true)
        eq(list:getChildById(0).nameTooltip:getTooltip(), 'Shows summarised values of all members that exceed the limit for individual display.')
        eq(list:getChildById(7).nameTooltip:isExplicitlyVisible(), false)
        configure('partyButton')
        eq(options():match('^[^|]+|[^|]+'), 'Reset Data of Last Session|Copy to Clipboard')
        choose('Reset Data of Last Session')
        eq(next(party.membersData), nil); eq(reset, 0, 'nothing sent')
    end)
    test('party menu: the leader chooses the prices, a member does not', function()
        shield = ShieldYellow
        party.lootType = PriceTypeEnum.Market
        configure('partyButton')
        eq(options():match('^[^|]+|[^|]+'), 'Reset Data of Current Party Session|Use Leader Configured Values')
        choose('Use Leader Configured Values'); eq(price, PriceTypeEnum.Leader)
        party.lootType = PriceTypeEnum.Leader
        configure('partyButton'); choose('Use Market Value'); eq(price, PriceTypeEnum.Market)
        shield = ShieldBlue
        configure('partyButton'); eq(options():match('^[^|]+'), 'Copy to Clipboard'); menu():destroy()
    end)
    g_game.sendPartyAnalyzerReset, g_game.sendPartyAnalyzerPriceType, g_game.sendPartyAnalyzerPriceValue = realReset, realPrice, realValue
end)

step(function()
    local hunt = A.HuntingAnalyser
    hunt.session = os.time() - 3720
    hunt.killedMonsters = { rat = 2, dragon = 5 }
    hunt.lootedItemsName = {}
    test('hunting: text of the session', function()
        local text = hunt:getSessionText()
        has(text, 'Session data: From '); has(text, '\nSession: 01:02h\nRaw XP Gain: ')
        has(text, 'Killed Monsters:\n  5x dragon\n  2x rat\nLooted Items:\n  None')
    end)
    test('hunting: fields of the json file', function()
        local data = hunt:getSessionTable()
        eq(data['Session length'], '01:02h'); eq(data['Killed Monsters'][1].Name, 'dragon'); eq(data['Killed Monsters'][1].Count, 5)
        for _, key in ipairs({ 'Session start', 'Session end', 'XP/h', 'Raw XP Gain', 'Raw XP/h', 'Damage/h', 'Healing/h', 'Looted Items' }) do
            assert(data[key] ~= nil, key)
        end
        assert(json.decode(json.encode(data, 2))['XP Gain'] == '0')
    end)
end)

step(function()
    local drop = A.DropTrackerAnalyser
    local kill = function(list) drop:checkMonsterKilled('dragon lord', { type = 39 }, list) end
    drop.trackedItems = {}
    place('dropButton', 200, 220)
    test('drop tracker: by value only with Premium, and only above the value', function()
        drop.autoTrackAboveValue = 10000
        kill({ item(3043) }); eq(drop.trackedItems[3043], nil, 'the same value')
        drop.autoTrackAboveValue = 9999
        premium = false; kill({ item(3043) }); eq(drop.trackedItems[3043], nil, 'free account')
        premium = true; kill({ item(3043, 2) }); eq(drop.trackedItems[3043].dropCount, 2)
        drop.autoTrackAboveValue = 0
        kill({ item(3035) }); eq(drop.trackedItems[3035], nil, 'switched off')
    end)
    test('drop tracker: texts and tooltips of the row', function()
        local start = os.time() - 7200
        drop.trackedItems[3043].recordStartTimestamp = start
        kill({ item(3043) })
        eq(drop.trackedItems[3043].recordStartTimestamp, start, 'a drop does not restart the tracking')
        drop:updateWindow(true)
        local row = drop.window.contentsPanel.dropItems:getChildById('ItemPanel_3043')
        eq(row.itemTooltip:getTooltip(), 'Item value: 10,000gp')
        eq(row.drops:getText(), 'Loot Drops: 3')
        eq(row.drops:getTooltip(), 'Tracked since: ' .. os.date('%Y-%m-%d, %H:%M:%S', start))
        local monster = row.dropMonster:getChildByIndex(1)
        eq(monster.name:getText(), 'Dragon Lord (2)')
        has(monster.name:getTooltip(), 'Drop time: ' .. os.date('%Y-%m-%d'))
        eq(drop.window.contentsPanel.trackedDropButton:getText(), 'Add Tracked Drop')
    end)
end)
step(function() end)
shot('analisadores')

step(function()
    test('gauges and graphs: Premium feature', function()
        local loot = A.LootAnalyser
        loot.window.contentsPanel.gauge:setVisible(true)
        premium = false; A.updatePremiumState()
        eq(loot.window.contentsPanel.gauge:isExplicitlyVisible(), false, 'hidden'); eq(loot.gaugeVisible, true, 'still chosen')
        configure('lootButton')
        local entry
        for _, w in ipairs(menu():getChildren()) do
            if w:getText() == 'Loot Per Hour Gauge' then entry = w end
        end
        eq(entry:isChecked(), false); eq(entry:getChildByIndex(1):getText(), '(Premium feature)')
        local link, real = nil, modules.game_store.openCategoryLink
        modules.game_store.openCategoryLink = function(category) link = category end
    choose('Loot Per Hour Gauge')
        modules.game_store.openCategoryLink = real
        eq(link, StoreCategoryLink.PremiumTime); eq(loot.gaugeVisible, true)
        configure('lootButton')
    end)
end)
step(function() end)
shot('menu_sem_premium')
step(function()
    menu():destroy()
    test('gauges and graphs: back with Premium', function()
        premium = true; A.updatePremiumState()
        eq(A.LootAnalyser.window.contentsPanel.gauge:isExplicitlyVisible(), true)
        configure('lootButton'); eq(menu():getChildren()[4]:getChildCount(), 0); menu():destroy()
    end)
end)

local O = modules.client_options
local function box(title)
    for _, child in ipairs(g_ui.getRootWidget():getChildren()) do
        if child.title and child.title:getText() == title then return child end
    end
end
local function press(window, text)
    for _, button in ipairs(window.holder:getChildren()) do
        if button:getText() == text then return signalcall(button.onClick, button) end
    end
    error('no button ' .. text)
end
local ui
step(function()
    for _, window in pairs(A.openedWindows) do window:close() end
    for _, key in ipairs({ 'rotateWithCtrl', 'rotateWithShift', 'rotateWithAlt', 'showBigCursor', 'showExpiryInInvetory',
        'showExpiryInContainers', 'showExpiryOnUnusedItems' }) do saved[key] = O.getOption(key) end
    ui = O.controller and O.controller.ui or g_ui.getRootWidget():recursiveGetChildById('optionsTabContent'):getParent()
    O.toggle()
end)
step(function() O.openOptionsCategory('Interface') end)
step(function()
    test('big cursor: option and engine', function()
        local check = ui:recursiveGetChildById('showBigCursor')
        eq(check:getText(), 'Show Big Mouse Cursor')
        O.setOption('showBigCursor', false)
        local small = g_mouse.getCursorId('target')
        check:setChecked(true)
        eq(g_mouse.isBigCursor(), true); assert(g_mouse.getCursorId('target') ~= small and g_mouse.getCursorId('target') >= 0)
        g_mouse.pushCursor('target'); g_mouse.popCursor('target'); eq(g_mouse.isCursorChanged(), false)
        check:setChecked(false); eq(g_mouse.getCursorId('target'), small)
    end)
    test('expiry on unused items: only with one of the other two', function()
        local check = ui:recursiveGetChildById('showExpiryOnUnusedItems')
        O.setOption('showExpiryInInvetory', false); O.setOption('showExpiryInContainers', false)
        eq(check:isEnabled(), false)
        O.setOption('showExpiryInContainers', true); eq(check:isEnabled(), true)
        eq(check:isChecked(), O.getOption('showExpiryOnUnusedItems'))
        assert(UIItem.setShowExpiryOnUnused)
    end)
end)
step(function() end)
shot('interface')
step(function() O.openOptionsCategory('Misc.') end)
step(function() end)
shot('misc')
step(function()
    test('rotation: warns when no key is left', function()
        for _, key in ipairs({ 'rotateWithCtrl', 'rotateWithShift', 'rotateWithAlt' }) do O.setOption(key, false) end
        O.saveOptions()
        has(box('Warning').content:getText(), 'Select one of the keys to rotate you character!')
    end)
end)
step(function() end)
shot('rotacao')
step(function()
    press(box('Warning'), 'Ok')
    O.setOption('rotateWithCtrl', true); O.saveOptions()
    test('rotation: silent with one key', function() eq(box('Warning'), nil) end)
    test('hotkeys: the reset speaks of the three lists', function()
        O.resetActions()
        has(box('Reset Options').content:getText(), 'You are about to delete all your "Custom Hotkeys" and reset all key bindings of "General Hotkeys" and "Action Bar Hotkeys" to their default values.')
    end)
end)
step(function() end)
shot('restaurar')

-- the picker of the system is replaced: it answers at once
local ZIP = (g_resources.getWriteDir() .. '/zz_backup_a\231ao.zip'):gsub('\231', '\195\167')
local WRITTEN = '/characterdata/zz_teste/zz.json'
step(function()
    press(box('Reset Options'), 'Cancel')
    saved.dialog = { g_platform.openZipDialog, g_platform.isFileDialogOpen, g_platform.getDialogFile, g_app.restart }
    local asked, picked = nil, ''
    g_platform.openZipDialog = function(...) asked = { ... }; return true end
    g_platform.isFileDialogOpen = function() return false end
    g_platform.getDialogFile = function() return picked end
    g_app.restart = function() saved.restarted = true end
    test('export: nothing when cancelled, a ZIP with the files of each character', function()
        g_resources.makeDir('/characterdata/zz_teste')
        g_resources.writeFileContents(WRITTEN, 'before')
        O.requestExportAllOptions()
        eq(asked[1], 'Select export file...'); eq(asked[2], true); eq(asked[4], 'ZIP archives (*.zip)'); eq(box('Info'), nil)
        picked = ZIP
        O.requestExportAllOptions()
        eq(box('Info').content:getText(), 'Export completed.'); press(box('Info'), 'Ok')
        g_resources.writeFileContents(WRITTEN, 'after')
    end)
    test('import: asks first, then waits for the next start', function()
        O.requestImportAllOptions()
        has(box('Info').content:getText(), 'Do you really want to import either your client options or your minimap backup?')
        press(box('Info'), 'Ok')
        eq(asked[2], false); eq(asked[1], 'Select import file...')
        eq(g_resources.readFileContents(WRITTEN), 'after', 'not yet')
        for _, file in ipairs({ '/config.otml', '/settings/clientoptions.json', WRITTEN }) do
            assert(g_resources.fileExists(PendingImport.DIR .. file), file)
        end
        -- only this file is put in place here: the others are the ones of the user
        eq(g_resources.readFileContents(PendingImport.DIR .. WRITTEN), 'before')
        PendingImport.discard()
        g_resources.writeFileContents(PendingImport.DIR .. WRITTEN, 'before')
        PendingImport.apply()
        eq(g_resources.readFileContents(WRITTEN), 'before'); eq(PendingImport.applied, true); PendingImport.applied = false
        eq(g_resources.fileExists(PendingImport.DIR .. WRITTEN), false)
    end)
    test('import: a file that is not a backup', function()
        g_resources.writeFileContents('/zz_not.zip', 'nothing here')
        picked = g_resources.getWriteDir() .. '/zz_not.zip'
        O.requestImportAllOptions(); press(box('Info'), 'Ok')
        eq(box('Import Error').content:getText(), 'The format of your backup is not supported.'); press(box('Import Error'), 'Ok')
    end)
    test('zip: only allowed entries leave it', function()
        eq(g_resources.extractZip(ZIP, PendingImport.DIR, { 'characterdata/zz_teste/' }), 1)
        eq(g_resources.extractZip(ZIP, PendingImport.DIR, { 'nothing/' }), 0)
        PendingImport.discard()
    end)
end)
step(function() end)
step(function()
    test('import: the client restarts by itself', function() eq(saved.restarted, true) end)
    g_platform.openZipDialog, g_platform.isFileDialogOpen, g_platform.getDialogFile, g_app.restart = unpack(saved.dialog)
    g_platform.removeFile(ZIP)
    g_resources.deleteFile('/zz_not.zip'); g_resources.deleteFile(WRITTEN); g_resources.deleteFile('/characterdata/zz_teste')
    for key, value in pairs(saved) do
        if type(value) == 'boolean' and key ~= 'restarted' then O.setOption(key, value) end
    end
    O.okOptions()
end)

step(function()
    A.DropTrackerAnalyser.trackedItems = {}
    A.DropTrackerAnalyser.autoTrackAboveValue = 0
    LocalPlayer.isPremium, LocalPlayer.getShield, ItemsDatabase.getLootValue = saved.isPremium, saved.shield, saved.value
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

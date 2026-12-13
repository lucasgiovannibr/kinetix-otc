-- "Customise Character" offline tests: the window is opened with the lists of the server, as the engine does.
--   powershell -File tools\run_lua_tests.ps1 -Suite outfitwindow
-- Each result goes to the log as "LUATEST PASS|FAIL <name>". Nothing here talks to a real server, and neither the
-- presets of the user (/settings/outfit.json) nor the clipboard of the system are touched.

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

local module
local sent, clipboard = nil, ''

local function window()
    return rootWidget:getChildById('outfitWindow')
end

local function get(id)
    return window():recursiveGetChildById(id)
end

local function row(id)
    return get('rows'):getChildById(id)
end

local function choose(id)
    row(id).radio:onClick()
end

local function cells()
    return get('list'):getChildren()
end

local function cell(name)
    for _, widget in ipairs(cells()) do
        if widget.content.name:getText() == name then
            return widget
        end
    end
    error('no cell ' .. name, 2)
end

local function chosen()
    local names = {}
    for _, widget in ipairs(cells()) do
        if widget.content.selection:isExplicitlyVisible() then
            names[#names + 1] = widget.content.name:getText()
        end
    end
    return table.concat(names, ',')
end

local function worn()
    return get('view').creature:getCreature():getOutfit()
end

-- o: worn (outfit), mounted, random, mounts, familiars, wings
local function open(o)
    o = o or {}
    module.destroy()
    sent = nil
    signalcall(g_game.onOutfitWindowMountState, o.mounted == true, o.random == true)
    local outfit = { type = 128, head = 78, body = 69, legs = 58, feet = 76, addons = 3, mount = 0, familiar = 0 }
    for k, v in pairs(o.worn or {}) do outfit[k] = v end
    module.create({ getOutfit = function() return outfit end }, {
        { 1331, 'Sold Outfit', 3, 1 }, { 1210, 'Golden Outfit', 3, 2 }, { 1456, 'Royal Costume', 3, 3 },
        { 131, 'Knight', 1, 0 }, { 128, 'Citizen', 3, 0 }, { 328, 'Newly Wed', 0, 0 }
    }, nil, o.mounts or { { 392, 'Sold Mount', 1 }, { 1282, 'Mammoth', 0 }, { 368, 'Widow Queen', 0 } },
        o.familiars or { { 991, 'Skullfrost' }, { 992, 'Snowbash' } }, o.wings or {}, {}, {}, {})
end

local function test(name, fn)
    report(name, pcall(fn))
    pcall(module.destroy)
end

local function run()
    module = modules.game_outfit
    g_game.getCharacterName = function() return 'Outfit Window Test' end
    g_game.getLocalPlayer = function() return { isMounted = function() return false end } end
    g_game.changeOutfit = function(outfit, random, onFoot)
        sent = { outfit = outfit, random = random, onFoot = onFoot }
    end
    g_window.setClipboardText = function(text) clipboard = text end
    g_window.getClipboardText = function() return clipboard end
    module.saveSettings = function() end

    test('list: owned by id, golden, royal, Store', function()
        open()
        local names = {}
        for _, widget in ipairs(cells()) do names[#names + 1] = widget.content.name:getText() end
        eq(table.concat(names, ','), 'Citizen,Knight,Newly Wed,Golden Outfit,Royal Costume,Sold Outfit')
        eq(chosen(), 'Citizen')
        eq(cell('Sold Outfit'):getStyleName(), 'OutfitCellStore')
        eq(cell('Golden Outfit').content.info:isExplicitlyVisible(), true)
        eq(cell('Golden Outfit').content.info:getTooltip():find('King Tibianus', 1, true) ~= nil, true, 'golden tip')
        eq(cell('Royal Costume').content.info:getTooltip():find('Percybald', 1, true) ~= nil, true, 'royal tip')
        eq(cell('Citizen').content.info:isExplicitlyVisible(), false)
    end)

    test('the official size: 756 x 537, and shorter without mounts and familiars', function()
        open()
        eq(window():getWidth(), 756); eq(window():getHeight(), 537)
        open({ mounts = {}, familiars = {} })
        eq(window():getHeight(), 493)
        eq(row('mount'), nil); eq(row('familiar'), nil)
        eq(get('mountShown'):isEnabled(), false); eq(get('showFamiliar'):isEnabled(), false)
        eq(get('showFamiliar'):isChecked(), false)
    end)

    test('outfit that is not owned: can be tried, not worn', function()
        open()
        eq(get('okButton'):isEnabled(), true)
        for _, name in ipairs({ 'Golden Outfit', 'Royal Costume', 'Sold Outfit' }) do
            cell(name):onClick()
            eq(chosen(), name); eq(get('okButton'):isEnabled(), false, name)
            module.accept()
            eq(sent, nil, name)
        end
        eq(row('outfit').store:isExplicitlyVisible(), true); eq(row('outfit').store:getText(), 'Sold Outfit')
        eq(row('outfit').frame:isExplicitlyVisible(), false)
        cell('Knight'):onClick()
        eq(row('outfit').store:isExplicitlyVisible(), false); eq(row('outfit').frame.name:getText(), 'Knight')
        module.accept()
        eq(sent.outfit.type, 131); eq(window(), nil)
    end)

    test('addons: the wanted ones come back with an outfit that has them', function()
        open()
        eq(get('addon1'):isChecked() and get('addon2'):isChecked(), true)
        cell('Knight'):onClick()
        eq(get('addon1'):isChecked(), true); eq(get('addon2'):isEnabled(), false); eq(get('addon2'):isChecked(), false)
        eq(worn().addons, 1)
        cell('Newly Wed'):onClick()
        eq(get('addon1'):isEnabled(), false); eq(worn().addons, 0)
        cell('Citizen'):onClick()
        eq(worn().addons, 3)
        get('addon1'):setChecked(false)
        eq(worn().addons, 2)
        cell('Knight'):onClick(); eq(worn().addons, 0)
        cell('Citizen'):onClick(); eq(worn().addons, 2)
        eq(cell('Citizen').outfit:getCreature():getOutfit().addons, 3, 'the list shows all')
        module.accept()
        eq(sent.outfit.addons, 2)
    end)

    test('mount: one is always chosen and "Mount" says if it is used', function()
        open()
        eq(row('mount').frame.name:getText(), 'Widow Queen')
        eq(worn().mount, 0)
        module.accept()
        eq(sent.outfit.mount, 368); eq(sent.onFoot, true); eq(sent.random, false)
        open({ mounted = true, random = true, worn = { mount = 1282 } })
        eq(get('mountShown'):isChecked(), true); eq(get('randomMount'):isChecked(), true)
        eq(worn().mount, 1282)
        module.accept()
        eq(sent.outfit.mount, 1282); eq(sent.onFoot, false); eq(sent.random, true)
    end)

    test('mount of the Store: Ok closes only while it is shown', function()
        open({ mounted = true })
        choose('mount')
        eq(chosen(), 'Widow Queen')
        cell('Sold Mount'):onClick()
        eq(get('okButton'):isEnabled(), false)
        get('mountShown'):setChecked(false)
        eq(get('okButton'):isEnabled(), true)
        module.accept()
        eq(sent.onFoot, true)
    end)

    test('Show Outfit: free only with the mount on screen', function()
        open()
        eq(get('showOutfit'):isEnabled(), false); eq(get('showOutfit'):isChecked(), true)
        get('mountShown'):setChecked(true)
        eq(get('showOutfit'):isEnabled(), true)
        get('showOutfit'):setChecked(false)
        eq(worn().type, 368, 'the mount alone'); eq(get('addon1'):isEnabled(), false)
        get('mountShown'):setChecked(false)
        eq(get('showOutfit'):isChecked(), true); eq(get('showOutfit'):isEnabled(), false)
        eq(worn().type, 128); eq(get('addon1'):isChecked(), true)
    end)

    test('familiar: unknown until one is chosen, beside the character', function()
        open()
        eq(row('familiar').frame.name:getText(), tr('(unknown)'))
        local x = get('view').creature:getX()
        choose('familiar')
        eq(#cells(), 2); eq(chosen(), ''); eq(get('onlyMine'):isExplicitlyVisible(), false)
        cell('Snowbash'):onClick()
        eq(get('view').familiar:getCreature():getOutfit().type, 992)
        eq(x - get('view').creature:getX(), 64); eq(get('view').familiar:getX() - get('view').creature:getX(), 128)
        get('showFamiliar'):setChecked(false)
        eq(get('view').familiar:isExplicitlyVisible(), false); eq(get('view').creature:getX(), x)
        module.accept()
        eq(sent.outfit.familiar, 992)
    end)

    test('familiar in use: chosen from the start and sent back', function()
        open({ worn = { familiar = 992 } })
        eq(row('familiar').frame.name:getText(), 'Snowbash')
        eq(get('view').familiar:getCreature():getOutfit().type, 992)
        module.accept()
        eq(sent.outfit.familiar, 992)
        open({ worn = { familiar = 5 } }) -- not in the list: the first one, as the official client
        eq(row('familiar').frame.name:getText(), 'Skullfrost')
    end)

    test('colours of the mount: their own, only on a mount that has them', function()
        -- 1282 has a colour layer, 368 has not
        open({ mounted = true, worn = { mount = 1282, mountHead = 10, mountBody = 20, mountLegs = 30, mountFeet = 40 } })
        choose('mount')
        eq(get('colors'):isEnabled(), true); eq(get('colors'):getSelectedColorIndex(), 10)
        get('feet'):onClick() eq(get('colors'):getSelectedColorIndex(), 40)
        get('colors'):setSelectedColorIndex(94)
        eq(worn().mountFeet, 94); eq(worn().feet, 76, 'the outfit keeps its own')
        eq(cell('Mammoth').outfit:getCreature():getOutfit().feet, 94)
        get('copyColors'):onClick()
        eq(json.decode(base64.decode(clipboard)).detail, 94)
        get('showOutfit'):setChecked(false)
        eq(worn().type, 1282); eq(worn().feet, 94, 'the mount alone')
        get('showOutfit'):setChecked(true)
        cell('Widow Queen'):onClick() eq(get('colors'):isEnabled(), false)
        cell('Mammoth'):onClick()
        choose('outfit') get('colors'):setSelectedColorIndex(7)
        eq(worn().feet, 7); eq(worn().mountFeet, 94)
        get('copyAll'):onClick()
        eq(json.decode(base64.decode(clipboard)).mount.color.torso, 20)
        module.accept()
        eq(sent.outfit.mountHead, 10); eq(sent.outfit.mountFeet, 94); eq(sent.outfit.feet, 7)
    end)

    test('search and Only mine start again with each list', function()
        open()
        get('onlyMine'):setChecked(true)
        eq(cell('Golden Outfit'):isExplicitlyVisible(), false); eq(cell('Sold Outfit'):isExplicitlyVisible(), false)
        eq(cell('Knight'):isExplicitlyVisible(), true)
        get('search'):setText('CIT')
        eq(cell('Knight'):isExplicitlyVisible(), false); eq(cell('Citizen'):isExplicitlyVisible(), true)
        choose('mount')
        eq(get('search'):getText(), ''); eq(get('onlyMine'):isChecked(), false)
        eq(cell('Sold Mount'):isExplicitlyVisible(), true)
        open({ mounts = { { 392, 'Sold Mount', 1 } } })
        choose('mount')
        eq(get('onlyMine'):isEnabled(), false, 'nothing owned')
    end)

    test('colours: closed for mount, familiar, preset and an outfit without them', function()
        open()
        local function state(expected, label)
            eq(get('colors'):isEnabled(), expected, label); eq(get('head'):isEnabled(), expected, label)
            eq(get('copyColors'):isEnabled(), expected, label)
            eq(get('colorOverlay'):isExplicitlyVisible(), not expected, label)
        end
        state(true, 'outfit')
        for _, id in ipairs({ 'mount', 'familiar', 'preset' }) do choose(id) state(false, id) end
        choose('outfit') state(true, 'outfit again')
        get('body'):onClick()
        eq(get('colors'):getSelectedColorIndex(), 69)
        get('colors'):setSelectedColorIndex(5)
        eq(worn().body, 5); eq(worn().head, 78); eq(cell('Knight').outfit:getCreature():getOutfit().body, 5)
    end)

    test('presets: new, choose, rename, save, delete', function()
        open()
        choose('familiar') cell('Skullfrost'):onClick()
        choose('preset')
        eq(get('filterPanel'):getText(), tr('Manage Presets')); eq(get('presetRename'):isEnabled(), false)
        module.newPreset()
        eq(#cells(), 1); eq(chosen(), ''); eq(row('preset').frame.name:getText(), tr('No Preset'))
        choose('outfit') cell('Sold Outfit'):onClick()
        choose('preset') module.newPreset()
        eq(cells()[1]:getStyleName(), 'OutfitPresetCell'); eq(cells()[2]:getStyleName(), 'OutfitPresetCellUnowned')
        eq(cells()[2].content.info:isExplicitlyVisible(), true)
        cells()[1]:onClick()
        eq(worn().type, 128); eq(row('preset').frame.name:getText(), 'Preset'); eq(get('presetSave'):isEnabled(), true)
        module.renamePreset()
        local box = rootWidget:getChildren()[#rootWidget:getChildren()]
        eq(box:getText(), tr('Rename Preset'))
        for _, child in ipairs(box:getChildren()) do
            if child:getStyleName() == 'InputBoxLineEdit' then
                eq(child:getText(), 'Preset')
                child:setText('  Hunting ')
            end
        end
        box:onEnter()
        eq(cells()[1].content.name:getText(), 'Hunting'); eq(row('preset').frame.name:getText(), 'Hunting')
        choose('outfit') cell('Knight'):onClick()
        choose('preset') module.savePreset()
        eq(cells()[1].preview.creature:getCreature():getOutfit().type, 131); eq(cells()[1].content.name:getText(), 'Hunting')
        module.deletePreset()
        eq(#cells(), 1); eq(get('presetDelete'):isEnabled(), false)
    end)

    test('copy and paste with the text of the official client', function()
        clipboard = 'just some text'
        open({ worn = { mount = 1282 } })
        eq(get('paste'):isEnabled(), false); eq(get('paste'):getText(), tr('Paste'))
        get('copyAll'):onClick()
        local data = json.decode(base64.decode(clipboard))
        eq(data.outfit.id, 128); eq(data.outfit.firstAddOn, true); eq(data.outfit.color.torso, 69)
        eq(data.outfit.color.detail, 76); eq(data.mount.id, 1282); eq(data.summon.id, 0)
        eq(get('paste'):getText(), tr('Paste\n(all)'))
        get('copyColors'):onClick()
        data = json.decode(base64.decode(clipboard))
        eq(data.head, 78); eq(data.outfit, nil)
        eq(get('paste'):getText(), tr('Paste\n(colours)'))
        choose('familiar') eq(get('paste'):isEnabled(), false, 'colours with a familiar')
        choose('outfit')
        clipboard = base64.encode(json.encode({ name = '', outfit = { id = 131, firstAddOn = true, secondAddOn = false,
            color = { head = 1, torso = 2, legs = 3, detail = 200 } },
            mount = { id = 368, color = { head = 0, torso = 0, legs = 0, detail = 0 } }, summon = { id = 992 } }))
        get('paste'):onClick()
        eq(worn().type, 131); eq(worn().body, 2); eq(worn().feet, 0, 'unknown colour'); eq(worn().addons, 1)
        eq(row('mount').frame.name:getText(), 'Widow Queen'); eq(row('familiar').frame.name:getText(), 'Snowbash')
        eq(chosen(), 'Knight')
    end)

    test('rotation and walk of the preview', function()
        open()
        local view = get('view')
        eq(view:getLookDirection(), Directions.South)
        module.rotate(1) eq(view:getLookDirection(), Directions.West)
        module.rotate(-1) module.rotate(-1) eq(view:getLookDirection(), Directions.East)
        local x, y = view.floor:getX(), view.floor:getY()
        get('movement'):setChecked(true)
        view:walk(300) -- half a tile to the east: 16 px at scale 2
        eq(view.floor:getX(), x - 32); eq(view.floor:getY(), y)
        view:walk(600 * 4 - 300) eq(view.floor:getX(), x, 'the floor repeats')
        get('movement'):setChecked(false)
        eq(view.walkEvent, nil); eq(view.floor:getX(), x)
        get('showFloor'):setChecked(false) eq(view.floor:isExplicitlyVisible(), false)
    end)

    -- the C++ reader and writer over real bytes; a second packet tells if a byte too many or too few was read
    local function b8(v) return string.char(v % 256) end
    local function b16(v) return b8(v) .. b8(math.floor(v / 256)) end
    local function b32(v) return b16(v % 65536) .. b16(math.floor(v / 65536)) end
    local function bstr(text) return b16(#text) .. text end
    local function outfitPacket(mount, familiar)
        return b8(0xC8) .. b16(128) .. b8(78) .. b8(69) .. b8(58) .. b8(76) .. b8(3) .. b16(mount) ..
            b8(11) .. b8(12) .. b8(13) .. b8(14) .. b16(familiar) ..
            b16(1) .. b16(128) .. bstr('Citizen') .. b8(3) .. b8(0) ..
            b16(1) .. b16(368) .. bstr('Widow Queen') .. b8(1) .. b32(9) ..
            b16(1) .. b16(992) .. bstr('Snowbash') .. b8(0) .. b8(0) .. b8(1) .. b8(0)
    end

    test('C++ 0xC8: familiar in use and colours of the mount, with and without a mount', function()
        module.destroy()
        module.ignoreNextOutfitWindow = g_clock.millis() -- only the events are wanted
        local opened, states = {}, {}
        local handlers = {
            onOpenOutfitWindow = function(creature) opened[#opened + 1] = creature:getOutfit() end,
            onOutfitWindowMountState = function(mounted, random) states[#states + 1] = { mounted, random } end
        }
        connect(g_game, handlers)
        local ok, err = pcall(function()
            ProtocolGame.create():parseTestBuffer(outfitPacket(368, 992) .. outfitPacket(0, 0))
        end)
        disconnect(g_game, handlers)
        module.ignoreNextOutfitWindow = 0
        assert(ok, err)
        eq(#opened, 2, 'windows')
        eq(opened[1].mount, 368); eq(opened[1].familiar, 992); eq(opened[2].mount, 0); eq(opened[2].familiar, 0)
        for _, outfit in ipairs(opened) do
            eq(outfit.mountHead, 11); eq(outfit.mountBody, 12); eq(outfit.mountLegs, 13); eq(outfit.mountFeet, 14)
            eq(outfit.head, 78); eq(outfit.feet, 76)
        end
        eq(states[2][1], true); eq(states[2][2], false)
    end)

    test('C++ 0xC8: the lists keep the mode and the Store offer of outfits, mounts and familiars', function()
        module.destroy()
        module.ignoreNextOutfitWindow = g_clock.millis()
        local lists
        local handlers = { onOpenOutfitWindow = function(_, outfits, _, mounts, familiars)
            lists = { outfits = outfits, mounts = mounts, familiars = familiars }
        end }
        connect(g_game, handlers)
        local packet = b8(0xC8) .. b16(128) .. b8(78) .. b8(69) .. b8(58) .. b8(76) .. b8(3) .. b16(0) ..
            b8(0) .. b8(0) .. b8(0) .. b8(0) .. b16(0) ..
            b16(2) .. b16(128) .. bstr('Citizen') .. b8(3) .. b8(0) .. b16(1331) .. bstr('Sold Outfit') .. b8(3) .. b8(1) .. b32(77) ..
            b16(1) .. b16(368) .. bstr('Widow Queen') .. b8(1) .. b32(9) ..
            b16(2) .. b16(991) .. bstr('Skullfrost') .. b8(1) .. b32(55) .. b16(992) .. bstr('Snowbash') .. b8(0) ..
            b8(0) .. b8(1) .. b8(0)
        local ok, err = pcall(function() ProtocolGame.create():parseTestBuffer(packet) end)
        disconnect(g_game, handlers)
        module.ignoreNextOutfitWindow = 0
        assert(ok, err)
        eq(lists.outfits[1][4], 0); eq(lists.outfits[1][5], 0)
        eq(lists.outfits[2][4], 1); eq(lists.outfits[2][5], 77, 'outfit offer')
        eq(lists.mounts[1][3], 1); eq(lists.mounts[1][4], 9, 'mount offer')
        eq(lists.familiars[1][3], 1); eq(lists.familiars[1][4], 55, 'familiar offer')
        eq(lists.familiars[2][3], 0)
    end)

    test('blue name: opens the offer in the Store; a familiar of the Store is not owned', function()
        local store = modules.game_store
        local realOpen, opened = store.openOffer, nil
        store.openOffer = function(offerId, name) opened = { offerId, name } end
        local ok, err = pcall(function()
            module.destroy()
            module.create({ getOutfit = function() return { type = 128, head = 0, body = 0, legs = 0, feet = 0, addons = 0, mount = 0, familiar = 0 } end },
                { { 1331, 'Sold Outfit', 3, 1, 77 }, { 128, 'Citizen', 3, 0, 0 } }, nil, {},
                { { 991, 'Skullfrost', 1, 55 }, { 992, 'Snowbash', 0, 0 } }, {}, {}, {}, {})
            cell('Sold Outfit'):onClick()
            row('outfit').store:onClick()
            eq(opened and opened[1], 77, 'offer id'); eq(opened and opened[2], 'Sold Outfit')
            choose('familiar')
            cell('Skullfrost'):onClick()
            eq(row('familiar').store:isExplicitlyVisible(), true, 'familiar of the Store in blue')
            eq(get('okButton'):isEnabled(), false, 'Ok with a familiar of the Store')
        end)
        store.openOffer = realOpen
        assert(ok, err)
    end)

    test('C++ 0xD3: colours of the mount, "mounted" of its own and the familiar', function()
        local protocol = ProtocolGame.create()
        protocol:setTestCapture(true)
        local outfit = { type = 128, head = 1, body = 2, legs = 3, feet = 4, addons = 3, mount = 368, mountHead = 11,
            mountBody = 12, mountLegs = 13, mountFeet = 14, familiar = 992 }
        local function packet(mounted, random)
            return b8(0xD3) .. b8(0) .. b16(128) .. b8(1) .. b8(2) .. b8(3) .. b8(4) .. b8(3) .. b16(outfit.mount) ..
                b8(11) .. b8(12) .. b8(13) .. b8(14) .. b8(mounted) .. b16(992) .. b8(random)
        end
        protocol:sendChangeOutfit(outfit, false, false) eq(protocol:takeTestSent(), packet(1, 0), 'riding')
        protocol:sendChangeOutfit(outfit, true, true) eq(protocol:takeTestSent(), packet(0, 1), 'on foot')
        outfit.mount = 0
        protocol:sendChangeOutfit(outfit, false, false) eq(protocol:takeTestSent(), packet(0, 0), 'no mount')
        protocol:setTestCapture(false)
    end)

    test('wings of the server: a line, a check and a taller window', function()
        open({ wings = { { 1, 'Wing' } } })
        eq(window():getHeight(), 559); eq(row('wings') ~= nil, true)
        eq(get('configureChecks'):getChildById('showWings') ~= nil, true)
        choose('wings')
        eq(#cells(), 2); eq(chosen(), tr('None'))
    end)
end

function init()
    scheduleEvent(function()
        local ok, err = pcall(run)
        if not ok then
            failed = failed + 1
            g_logger.info('LUATEST FAIL setup ' .. tostring(err))
        end
        g_logger.warning(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
        scheduleEvent(function() g_app.exit() end, 300)
    end, 3000)
end

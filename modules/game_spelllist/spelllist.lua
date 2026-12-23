local PROFILE = 'Default'

spelllistWindow = nil
local spelllistButton = nil
local list = nil
local selectedSpell = nil

-- filters of the official menu, saved with the names client.exe 15.40 uses for them (g_settings node 'spelllist')
local SETTINGS_NODE = 'spelllist'
local DEFAULT_FILTERS = {
    showOnlyCurrentVocation = false,
    showKnightSpells = true,
    showPaladinSpells = true,
    showSorcererSpells = true,
    showDruidSpells = true,
    showMonkSpells = true,
    showAttackSpellGroup = true,
    showHealingSpellGroup = true,
    showSupportSpellGroup = true,
    showInstantSpells = true,
    showRuneSpells = true,
    showFreeSpells = true,
    showPremiumOnlySpells = true,
    showOnlyCurrentLevel = false,
    showOnlyKnownSpells = false
}
-- vocation checkboxes: option, text id of the .qm, vocation ids of spells.lua (base and promoted)
local VOCATION_FILTERS = {
    { 'showKnightSpells', 'Knight', { 4, 8 } },
    { 'showPaladinSpells', 'Paladin', { 3, 7 } },
    { 'showSorcererSpells', 'Sorcerer', { 1, 5 } },
    { 'showDruidSpells', 'Druid', { 2, 6 } },
    { 'showMonkSpells', 'Monk', { 9, 10 } }
}
-- group checkboxes: option, text, SpellGroups id
local GROUP_FILTERS = {
    { 'showAttackSpellGroup', 'Attack', 1 },
    { 'showHealingSpellGroup', 'Healing', 2 },
    { 'showSupportSpellGroup', 'Support', 3 }
}
local filters = {}

local function loadFilters()
    local saved = g_settings.getNode(SETTINGS_NODE) or {}
    for key, default in pairs(DEFAULT_FILTERS) do
        if saved[key] == nil then
            filters[key] = default
        else
            filters[key] = saved[key] == true
        end
    end
end

local function saveFilters()
    g_settings.setNode(SETTINGS_NODE, filters)
end
-- icon that follows the mouse while a spell is dragged to the action bars
local dragIcon = nil

local function stopDrag()
    if dragIcon then
        dragIcon:destroy()
        dragIcon = nil
    end
    if modules.game_actionbar then
        modules.game_actionbar.clearSpellDropHighlight()
    end
end

local function moveDrag(mousePos)
    if not dragIcon then
        return
    end
    dragIcon:setPosition({ x = mousePos.x - 16, y = mousePos.y - 16 })
    if modules.game_actionbar then
        modules.game_actionbar.highlightSpellDrop(mousePos)
    end
end

local function makeDraggable(row, info)
    row.onDragEnter = function(self, mousePos)
        stopDrag()
        self:focus()
        local icon = self:getChildById('icon')
        dragIcon = g_ui.createWidget('UIWidget', rootWidget)
        dragIcon:setSize({ width = 32, height = 32 })
        dragIcon:setImageSource(SpelllistSettings[PROFILE].iconFile)
        dragIcon:setImageClip(icon:getImageClip())
        dragIcon:setPhantom(true)
        moveDrag(mousePos)
        return true
    end
    row.onDragMove = function(_, mousePos)
        moveDrag(mousePos)
        return true
    end
    row.onDragLeave = function(_, _, mousePos)
        stopDrag()
        if modules.game_actionbar then
            modules.game_actionbar.dropSpell(mousePos, info.words)
        end
        return true
    end
end

-- first line with the words that fit; the rest goes to a second line, cut with "..." if needed
local function fitTwoLines(first, second, text, width)
    local current, rest = '', {}
    for word in text:gmatch('%S+') do
        local candidate = current == '' and word or current .. ' ' .. word
        first:setText(candidate)
        if #rest == 0 and (current == '' or first:getTextSize().width <= width) then
            current = candidate
        else
            rest[#rest + 1] = word
        end
    end
    Spells.fitText(first, current, width)
    Spells.fitText(second, table.concat(rest, ' '), width)
end

-- captions explained by a tooltip (spelllistwidget.qml)
local CAPTION_TOOLTIPS = {
    group = 'Spell Group',
    cooldown = 'Spell / Primary Spell Group / Secondary Spell Group',
    mana = 'Mana / Soul Points'
}

local function updateInfo(spellName)
    local info = SpellInfo[PROFILE][spellName]
    if not info then
        return
    end
    selectedSpell = spellName

    local panel = spelllistWindow:recursiveGetChildById('info')
    local group, groupCooldown = Spells.getGroupTexts(info)
    Spells.fitText(panel:getChildById('name'), spellName, panel:getWidth() - 8)
    -- the server (0x60) adds its deltas to the values of spells.lua
    local cooldown = Spells.applyModification(info, SpellModification.CooldownMilliseconds, info.exhaustion)
    local mana = Spells.applyModification(info, SpellModification.Mana, info.mana)
    local cooldowns = Spells.formatCooldown(cooldown)
    if groupCooldown ~= '' then
        cooldowns = cooldowns .. ' / ' .. groupCooldown
    end
    local rows = {
        formula = { tr('Formula'), info.words },
        vocation = { tr('Vocation'), Spells.getVocationText(info) },
        group = { tr('Group'), group },
        type = { tr('Type'), Spells.isRuneName(spellName) and tr('Rune') or tr(info.type) },
        magicType = { tr('Magic Type'), select(3, Spells.getCombatStatTexts(info)) },
        cooldown = { tr('Cooldown'), cooldowns },
        mana = { tr('Mana / SP'), mana .. ' / ' .. info.soul },
        level = { tr('Min Level'), tostring(info.level) },
        premium = { tr('Premium'), info.premium and tr('Yes') or tr('No') }
    }
    -- GridLayout of the official: the first column is as wide as its longest label and the values take the rest
    local captionWidth = 0
    for id, data in pairs(rows) do
        local caption = panel:getChildById(id):getChildById('caption')
        caption:setText(data[1] .. ':')
        caption:setTooltip(CAPTION_TOOLTIPS[id] and tr(CAPTION_TOOLTIPS[id]) or '')
        captionWidth = math.max(captionWidth, caption:getTextSize().width + 2)
    end
    local valueWidth = panel:getWidth() - captionWidth - 10
    for id, data in pairs(rows) do
        local row = panel:getChildById(id)
        local value = row:getChildById('value')
        row:getChildById('caption'):setWidth(captionWidth)
        if id == 'formula' then
            local second = row:getChildById('value2')
            fitTwoLines(value, second, data[2], valueWidth)
        else
            Spells.fitText(value, data[2], valueWidth)
        end
        value:setTooltip(value:getText() ~= data[2] and data[2] or '')
    end
end

local function passesVocation(info, player)
    if #info.vocations == 0 then
        return true
    end
    if filters.showOnlyCurrentVocation and player then
        local vocation = translateVocation(player:getVocation())
        return vocation == 0 or table.contains(info.vocations, vocation)
    end
    for _, filter in ipairs(VOCATION_FILTERS) do
        if filters[filter[1]] then
            for _, id in ipairs(filter[3]) do
                if table.contains(info.vocations, id) then
                    return true
                end
            end
        end
    end
    return false
end

-- a spell without attack, healing or support group is never hidden by these boxes
local function passesGroup(info)
    local hasGroup = false
    for _, filter in ipairs(GROUP_FILTERS) do
        if info.group[filter[3]] then
            hasGroup = true
            if filters[filter[1]] then
                return true
            end
        end
    end
    return not hasGroup
end

function matchesFilters(spellName, info, player)
    if not passesVocation(info, player) or not passesGroup(info) then
        return false
    end
    local isRune = Spells.isRuneName(spellName)
    if (isRune and not filters.showRuneSpells) or (not isRune and not filters.showInstantSpells) then
        return false
    end
    if (info.premium and not filters.showPremiumOnlySpells) or (not info.premium and not filters.showFreeSpells) then
        return false
    end
    if filters.showOnlyCurrentLevel and player and info.level > player:getLevel() then
        return false
    end
    -- ASSUMED(15.40): without the 0x2E list the "Learnt Spells" filter hides nothing
    if filters.showOnlyKnownSpells and Spells.isUnlocked(info) == false then
        return false
    end
    return true
end

local function matches(spellName, info, search, player)
    if search ~= '' and not spellName:lower():find(search, 1, true) and
        not info.words:lower():find(search, 1, true) then
        return false
    end
    return matchesFilters(spellName, info, player)
end

local function updateList()
    local search = spelllistWindow:recursiveGetChildById('search'):getText():lower()
    local player = g_game.getLocalPlayer()
    for _, row in ipairs(list:getChildren()) do
        local info = SpellInfo[PROFILE][row:getId()]
        row:setVisible(matches(row:getId(), info, search, player))
        row:setCastPossible(Spells.canCast(info, player))
    end
end

-- the page of the spell in the Cyclopedia
local function openArchive(spellName)
    local cyclopedia = modules.game_cyclopedia
    if spellName and cyclopedia and cyclopedia.openMagicalArchive then
        cyclopedia.openMagicalArchive(spellName)
    end
end

local showFilterMenu

local function createRows()
    list:destroyChildren()
    local names = {}
    for name in pairs(SpellInfo[PROFILE]) do
        names[#names + 1] = name
    end
    table.sort(names)

    for _, name in ipairs(names) do
        local info = SpellInfo[PROFILE][name]
        -- TibiaSpellListRow (data/styles/components/spelllistrow.otui)
        local row = g_ui.createWidget('TibiaSpellListRow', list)
        row:setId(name)
        row:setSpell(name, info.words, SpelllistSettings[PROFILE].iconFile,
            Spells.getImageClip(tonumber(info.clientId), PROFILE))
        makeDraggable(row, info)
        -- spelllistwidget.qml: the right click anywhere in the widget opens the filter menu
        row.onMouseRelease = function(self, mousePos, mouseButton)
            if mouseButton ~= MouseRightButton or not self:containsPoint(mousePos) then
                return false
            end
            showFilterMenu(mousePos)
            return true
        end
        row.onSelect = function()
            updateInfo(name)
        end
    end
end

local function setFilter(key, value)
    filters[key] = value
    saveFilters()
    updateList()
end

local function allChecked(group)
    for _, filter in ipairs(group) do
        if not filters[filter[1]] then
            return false
        end
    end
    return true
end

local function setAll(group, value)
    for _, filter in ipairs(group) do
        filters[filter[1]] = value
    end
    saveFilters()
    updateList()
end

-- texts of client.en.qm (spelllist_*); the items are built in C++ by the official client.
-- ASSUMED(15.40): the order, the separators and "All ..." as a checkbox that sets the whole group
showFilterMenu = function(mousePos)
    local menu = g_ui.createWidget('PopupMenu')
    menu:setGameMenu(true)
    menu:addCheckBox(tr('All Vocations'), allChecked(VOCATION_FILTERS), function(_, checked)
        setAll(VOCATION_FILTERS, checked)
    end)
    menu:addCheckBox(tr('Character Vocation'), filters.showOnlyCurrentVocation, function(_, checked)
        setFilter('showOnlyCurrentVocation', checked)
    end)
    for _, filter in ipairs(VOCATION_FILTERS) do
        menu:addCheckBox(tr(filter[2]), filters[filter[1]], function(_, checked)
            setFilter(filter[1], checked)
        end)
    end
    menu:addSeparator()
    menu:addCheckBox(tr('All Spell Groups'), allChecked(GROUP_FILTERS), function(_, checked)
        setAll(GROUP_FILTERS, checked)
    end)
    for _, filter in ipairs(GROUP_FILTERS) do
        menu:addCheckBox(tr(filter[2]), filters[filter[1]], function(_, checked)
            setFilter(filter[1], checked)
        end)
    end
    menu:addSeparator()
    menu:addCheckBox(tr('Instant Spells'), filters.showInstantSpells, function(_, checked)
        setFilter('showInstantSpells', checked)
    end)
    menu:addCheckBox(tr('Rune Spells'), filters.showRuneSpells, function(_, checked)
        setFilter('showRuneSpells', checked)
    end)
    menu:addSeparator()
    menu:addCheckBox(tr('Free Account'), filters.showFreeSpells, function(_, checked)
        setFilter('showFreeSpells', checked)
    end)
    menu:addCheckBox(tr('Premium Account'), filters.showPremiumOnlySpells, function(_, checked)
        setFilter('showPremiumOnlySpells', checked)
    end)
    menu:addSeparator()
    menu:addCheckBox(tr('Character Level'), filters.showOnlyCurrentLevel, function(_, checked)
        setFilter('showOnlyCurrentLevel', checked)
    end)
    menu:addCheckBox(tr('Learnt Spells'), filters.showOnlyKnownSpells, function(_, checked)
        setFilter('showOnlyKnownSpells', checked)
    end)
    menu:display(mousePos)
end

local function createWindow()
    spelllistWindow = g_ui.createWidget('SpellListWindow')
    spelllistWindow:setTranslatedCaption('Spell List', 'Spells')
    list = spelllistWindow:recursiveGetChildById('list')
    list.keepLanguage = true -- the names of the spells are the same in every language

    -- header (spelllistwidget.qml): menu, minimize, close (header-buttons in spelllist.otui)
    local menuButton = spelllistWindow:getChildById('contextMenuButton')
    menuButton:setTooltip(tr('Click here to configure the filters of the spell list.'))
    menuButton.onClick = function(_, mousePos)
        showFilterMenu(mousePos)
        return true
    end

    local search = spelllistWindow:recursiveGetChildById('search')
    search.onTextChange = updateList
    -- a mini window is not focusable: if the box is already the focused child of its panel, the click
    -- would not bring the keyboard back to it, so reconnect the whole focus chain
    search.onMousePress = function(widget)
        local child, parent = widget, widget:getParent()
        while parent do
            parent:focusChild(child, MouseFocusReason)
            child, parent = parent, parent:getParent()
        end
        return false
    end
    search:getChildById('searchClear').onClick = function()
        search:clearText()
    end

    spelllistWindow:recursiveGetChildById('showMore').onClick = function()
        openArchive(selectedSpell)
    end

    createRows()
    spelllistWindow:setContentMinimumHeight(240)
    spelllistWindow:setup()
    spelllistWindow:close(true)
end

function onOpen()
    if spelllistButton then
        spelllistButton:setOn(true)
    end
    updateList()
    local row = list:getFocusedChild() or list:getChildByIndex(1)
    if row then
        row:focus()
        -- the width of the panel is only known after the window is laid out
        addEvent(function()
            if spelllistWindow then
                updateInfo(row:getId())
            end
        end)
    end
end

function onClose()
    stopDrag()
    if spelllistButton then
        spelllistButton:setOn(false)
    end
end

function toggle()
    if spelllistWindow:isVisible() then
        spelllistWindow:close()
        return
    end
    if not g_game.isOnline() then
        return
    end
    if not spelllistWindow:getParent() then
        local panel = modules.game_interface.findContentPanelAvailable(spelllistWindow,
            spelllistWindow:getMinimumHeight())
        if not panel then
            return
        end
        panel:addChild(spelllistWindow)
    end
    spelllistWindow:open()
end

local function online()
    if not spelllistButton then
        spelllistButton = modules.game_mainpanel.addToggleButton('spelllistButton', tr('Spell List'),
            '/images/options/button_spells', toggle, false, 4)
        spelllistButton:setOn(false)
    end
    spelllistWindow:setupOnStart()
end

local function offline()
    stopDrag()
    spelllistWindow:setParent(nil, true)
end

local function onPlayerChange()
    if spelllistWindow and spelllistWindow:isVisible() then
        updateList()
    end
end

-- 0x2E: the learnt spells (filter "Learnt Spells")
local function onUnlockedSpells(spellIds)
    Spells.setUnlockedSpells(spellIds)
    onPlayerChange()
end

-- 0x60: mana and cooldowns changed by the server
local function onSpellDataModification(list)
    Spells.setModifications(list)
    if selectedSpell and spelllistWindow and spelllistWindow:isVisible() then
        updateInfo(selectedSpell)
    end
end

local function onGameEnd()
    Spells.setUnlockedSpells(nil)
    Spells.clearModifications()
end

local function onLanguageChanged()
    if selectedSpell and spelllistWindow then
        updateInfo(selectedSpell)
    end
end

function init()
    connect(g_app, { onLanguageChanged = onLanguageChanged })
    connect(g_game, { onGameStart = online, onGameEnd = offline })
    connect(g_game, { onUnlockedSpells = onUnlockedSpells, onSpellDataModification = onSpellDataModification,
        onGameEnd = onGameEnd })
    connect(LocalPlayer, { onLevelChange = onPlayerChange, onVocationChange = onPlayerChange })
    loadFilters()
    g_ui.importStyle('spelllist')
    createWindow()
    Keybind.new("Windows", "Show/hide spell list", "Alt+L", "")
    Keybind.bind("Windows", "Show/hide spell list", { { type = KEY_DOWN, callback = toggle } })

    if g_game.isOnline() then
        online()
    end
end

function terminate()
    disconnect(g_app, { onLanguageChanged = onLanguageChanged })
    disconnect(g_game, { onGameStart = online, onGameEnd = offline })
    disconnect(g_game, { onUnlockedSpells = onUnlockedSpells, onSpellDataModification = onSpellDataModification,
        onGameEnd = onGameEnd })
    disconnect(LocalPlayer, { onLevelChange = onPlayerChange, onVocationChange = onPlayerChange })
    Keybind.delete("Windows", "Show/hide spell list")
    stopDrag()
    spelllistWindow:destroy()
    spelllistWindow = nil
    if spelllistButton then
        spelllistButton:destroy()
        spelllistButton = nil
    end
end

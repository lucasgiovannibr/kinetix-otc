local UI = nil

local PROFILE = 'Default'
-- offsets of images/icons/icons-vocations (9x9 each), by base vocation id
local VOCATION_ICONS = { { id = 4, x = 0, name = 'Knight' }, { id = 3, x = 9, name = 'Paladin' },
    { id = 1, x = 18, name = 'Sorcerer' }, { id = 2, x = 27, name = 'Druid' }, { id = 9, x = 36, name = 'Monk' } }
local BASE_VOCATION = { [5] = 1, [6] = 2, [7] = 3, [8] = 4, [10] = 9 }

local filter = { vocation = 0, learnt = false, search = '' }
local selected = nil
local pendingSpell = nil

MagicalArchive = MagicalArchive or {}

local function contains(list, value)
    for _, item in ipairs(list or {}) do
        if item == value then
            return true
        end
    end
    return false
end

function MagicalArchive.buildSpellNames(spellInfo)
    local names = {}
    for name in pairs(spellInfo) do
        names[#names + 1] = name
    end
    table.sort(names)
    return names
end

-- base vocation id (1-4, 9) matches its promotion too; 0 means every vocation
function MagicalArchive.matchesVocation(info, vocationId)
    if vocationId == 0 or contains(info.vocations, vocationId) then
        return true
    end
    return contains(info.vocations, vocationId == 9 and 10 or vocationId + 4)
end

function MagicalArchive.matchesSearch(name, info, searchText)
    if not searchText or searchText == '' then
        return true
    end
    local needle = searchText:lower()
    return name:lower():find(needle, 1, true) ~= nil or (info.words or ''):lower():find(needle, 1, true) ~= nil
end

local function setShown(widgetId, visible)
    UI:recursiveGetChildById(widgetId):setVisible(visible)
end

local function showTab(name)
    for _, tab in ipairs({ 'combat', 'additional', 'rune' }) do
        UI:recursiveGetChildById(tab .. 'Tab'):setOn(tab == name)
        setShown(tab .. 'Page', tab == name)
    end
end

local function setColumn(id, lines)
    local label = UI:recursiveGetChildById(id):getChildById('text')
    label:setText('')
    local fitted = {}
    for _, line in ipairs(lines) do
        Spells.fitText(label, tostring(line), label:getWidth())
        fitted[#fitted + 1] = label:getText()
    end
    label:setText(table.concat(fitted, '\n'))
end

-- vocation icons of the rune spell tab, from the left
local function setRuneVocations(info)
    local panel = UI:recursiveGetChildById('runeVocations')
    panel:destroyChildren()
    local left = 0
    for _, vocation in ipairs(VOCATION_ICONS) do
        if MagicalArchive.matchesVocation(info, vocation.id) then
            local widget = g_ui.createWidget('UIWidget', panel)
            widget:addAnchor(AnchorTop, 'parent', AnchorTop)
            widget:addAnchor(AnchorLeft, 'parent', AnchorLeft)
            widget:setMarginLeft(left)
            widget:setSize({ width = 9, height = 9 })
            widget:setImageSource('/images/icons/icons-vocations')
            widget:setImageClip(vocation.x .. ' 0 9 9')
            widget:setTooltip(tr(vocation.name))
            left = left + 14
        end
    end
end

-- "mana" or "mana / soul points", as the official window writes it
local function manaText(info, emptyAsDash)
    local soul = info.soul or 0
    if emptyAsDash and info.mana == 0 and soul == 0 then
        return '-'
    end
    return info.mana .. (soul > 0 and (' / ' .. soul) or '')
end

-- vocation icons, a divider and the premium crown, aligned to the right
local function setVocations(info, premium)
    local panel = UI:recursiveGetChildById('vocations')
    panel:destroyChildren()
    local right = 0
    local function add(style, width, height, source, clip)
        local widget = g_ui.createWidget(style, panel)
        widget:addAnchor(AnchorTop, 'parent', AnchorTop)
        widget:addAnchor(AnchorRight, 'parent', AnchorRight)
        widget:setMarginTop(math.floor((12 - height) / 2))
        widget:setMarginRight(right)
        widget:setSize({ width = width, height = height })
        if source then
            widget:setImageSource(source)
        end
        if clip then
            widget:setImageClip(clip)
        end
        right = right + width + 5
        return widget
    end

    if premium then
        add('UIWidget', 12, 12, '/images/icons/pic-premium'):setTooltip(tr('Premium'))
        add('VerticalSeparator', 2, 12)
    end
    for i = #VOCATION_ICONS, 1, -1 do
        local vocation = VOCATION_ICONS[i]
        if MagicalArchive.matchesVocation(info, vocation.id) then
            add('UIWidget', 9, 9, '/images/icons/icons-vocations', vocation.x .. ' 0 9 9')
                :setTooltip(tr(vocation.name))
        end
    end
end

local function selectSpell(name)
    local info = SpellInfo[PROFILE][name]
    if not info then
        return
    end
    selected = name
    local isRune = Spells.isRuneName(name)

    local header = UI:recursiveGetChildById('header')
    local icon = header:getChildById('icon')
    icon:setImageSource(SpelllistSettings[PROFILE].iconFile)
    icon:setImageClip(Spells.getImageClip(tonumber(info.clientId), PROFILE))
    header:getChildById('name'):setText(name)
    header:getChildById('words'):setText(info.words)
    -- official rule (client 15.40, Magical Archive QML): the header and the combat stats show the data of the
    -- use (for a rune, the rune itself); the rune spell tab shows the spell that conjures it
    local usage = Spells.getUsageInfo(info)
    isRune = isRune and usage ~= info
    if isRune then
        header:getChildById('level'):setText(tr('Magic Level %s', usage.maglevel))
    elseif (info.level or 0) > 0 then
        header:getChildById('level'):setText(tr('Level %s', info.level))
    else
        header:getChildById('level'):setText(tr('No Restriction'))
    end
    setVocations(usage, info.premium)

    local group, groupCooldown = Spells.getGroupTexts(usage)
    local basePower, scalesWith, magicType = Spells.getCombatStatTexts(info)
    setColumn('leftNames', { (usage.soul or 0) > 0 and tr('Mana / SP') or tr('Mana'), tr('Spell group'),
        tr('Base Power'), tr('Scales with') })
    setColumn('leftValues', { manaText(usage, true), group, basePower, scalesWith })
    -- the whole text when the column cuts it
    UI:recursiveGetChildById('leftValues'):setTooltip(scalesWith ~= '-' and scalesWith or '')
    setColumn('rightNames', { tr('Cooldown'), tr('Group Cooldown'), tr('Magic Type'), tr('Range') })
    setColumn('rightValues', { Spells.formatCooldown(usage.exhaustion), groupCooldown, magicType,
        info.range > 0 and info.range or '-' })

    SpellPreviewArea.show(UI:recursiveGetChildById('area'), name, info)

    local source = UI:recursiveGetChildById('sourceValue'):getChildById('text')
    source:setText(Spells.getSourceText(info))
    UI:recursiveGetChildById('description'):setText(SpellDescriptions[name] or info.description or '')
    UI:recursiveGetChildById('descriptionScrollBar'):setValue(0)

    setShown('runeTab', isRune)
    if isRune then
        local runeGroup, runeGroupCooldown = Spells.getGroupTexts(info)
        setColumn('runeNames', { tr('Mana / SP'), tr('Spell group'), tr('Restriction'), tr('Amount') })
        setColumn('runeValues', { manaText(info), runeGroup, tr('Level %s', info.level),
            SpellRuneParams[info.id].amount })
        setColumn('runeRightNames', { tr('Cooldown'), tr('Group Cooldown'), tr('Vocations') })
        setColumn('runeRightValues', { Spells.formatCooldown(info.exhaustion), runeGroupCooldown })
        setRuneVocations(info)
    elseif UI:recursiveGetChildById('runeTab'):isOn() then
        showTab('combat')
    end
end

local function rebuildList()
    local list = UI:recursiveGetChildById('spellList')
    list:destroyChildren()
    local player = g_game.getLocalPlayer()
    for _, name in ipairs(MagicalArchive.buildSpellNames(SpellInfo[PROFILE])) do
        local info = SpellInfo[PROFILE][name]
        local learnt = Spells.canCast(info, player)
        if MagicalArchive.matchesVocation(info, filter.vocation) and
            MagicalArchive.matchesSearch(name, info, filter.search) and (learnt or not filter.learnt) then
            local row = g_ui.createWidget('ArchiveSpellRow', list)
            row:setId(name)
            local icon = row:getChildById('icon')
            icon:setImageSource(SpelllistSettings[PROFILE].iconFile)
            icon:setImageClip(Spells.getImageClip(tonumber(info.clientId), PROFILE))
            icon:getChildById('gray'):setVisible(not learnt)
            Spells.fitText(row:getChildById('name'), name, 118)
            row.onFocusChange = function(_, focused)
                row:getChildById('name'):setColor(focused and '#f4f4f4' or '#c0c0c0')
                if focused then
                    selectSpell(name)
                end
            end
        end
    end

    local current = selected and list:getChildById(selected)
    if current then
        current:focus()
        list:ensureChildVisible(current)
    end
end

local function showFilterMenu(button)
    local menu = g_ui.createWidget('PopupMenu')
    menu:setGameMenu(true)
    local vocations = { { 0, 'All Vocations' }, { 4, 'Knight' }, { 3, 'Paladin' }, { 1, 'Sorcerer' },
        { 2, 'Druid' }, { 9, 'Monk' } }
    for _, vocation in ipairs(vocations) do
        menu:addCheckBox(tr(vocation[2]), filter.vocation == vocation[1], function()
            filter.vocation = vocation[1]
            rebuildList()
            menu:destroy()
        end)
    end
    menu:addSeparator()
    menu:addCheckBox(tr('Only learnt spells'), filter.learnt, function(_, checked)
        filter.learnt = checked
        rebuildList()
        menu:destroy()
    end)
    local position = button:getPosition()
    menu:display({ x = position.x, y = position.y + button:getHeight() })
end

function showMagicalArchives()
    g_ui.importStyle('magicalArchives_styles')
    UI = g_ui.loadUI('magicalArchives', contentContainer)
    controllerCyclopedia.ui.CharmsBase:setVisible(false)
    controllerCyclopedia.ui.GoldBase:setVisible(false)
    controllerCyclopedia.ui.BestiaryTrackerButton:setVisible(false)
    if g_game.getClientVersion() >= 1410 then
        controllerCyclopedia.ui.CharmsBase1410:setVisible(false)
    end

    -- the list starts with the spells of the character's vocation
    local player = g_game.getLocalPlayer()
    local vocation = player and translateVocation(player:getVocation()) or 0
    filter.vocation = BASE_VOCATION[vocation] or 0
    filter.learnt = false
    filter.search = ''
    selected = pendingSpell
    pendingSpell = nil
    -- a spell of another vocation (opened from the Spell List) is only listed with every vocation
    local pendingInfo = selected and SpellInfo[PROFILE][selected]
    if pendingInfo and not MagicalArchive.matchesVocation(pendingInfo, filter.vocation) then
        filter.vocation = 0
    end

    local filterButton = UI:recursiveGetChildById('filterButton')
    filterButton.onClick = function()
        showFilterMenu(filterButton)
    end
    local search = UI:recursiveGetChildById('search')
    search.onTextChange = function(_, text)
        filter.search = text
        rebuildList()
    end
    search:getChildById('searchClear').onClick = function()
        search:clearText()
    end

    for tab, image in pairs({ combat = 'combatstats', additional = 'additionalinfo', rune = 'runeinfo' }) do
        local button = UI:recursiveGetChildById(tab .. 'Tab')
        button:getChildById('icon'):setImageSource('/images/ui/spells/icon-magicalarchive-' .. image)
        button.onClick = function()
            showTab(tab)
        end
    end

    UI:recursiveGetChildById('assignButton').onClick = function()
        local actionBar = modules.game_actionbar
        if selected and actionBar and actionBar.assignSpellToFreeButton then
            actionBar.assignSpellToFreeButton(SpellInfo[PROFILE][selected].words)
        end
    end

    showTab('combat')
    rebuildList()
    if selected then
        selectSpell(selected)
    else
        local first = UI:recursiveGetChildById('spellList'):getChildByIndex(1)
        if first then
            first:focus()
        end
    end
end

-- "Show More" of the Spell List window
function openMagicalArchive(spellName)
    if not controllerCyclopedia.ui or g_game.getClientVersion() < 1310 then
        return
    end
    pendingSpell = spellName
    if controllerCyclopedia.ui:isVisible() then
        SelectWindow('magicalArchives', false)
        controllerCyclopedia.ui:raise()
    else
        modules.game_cyclopedia.show('magicalArchives')
    end
end

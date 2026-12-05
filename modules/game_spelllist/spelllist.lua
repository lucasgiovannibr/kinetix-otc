local PROFILE = 'Default'
local TEXT_WIDTH = 118

spelllistWindow = nil
local spelllistButton = nil
local list = nil
local selectedSpell = nil

-- group holds the hidden group ids
local filters = { level = false, vocation = false, group = {} }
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

local function updateInfo(spellName)
    local info = SpellInfo[PROFILE][spellName]
    if not info then
        return
    end
    selectedSpell = spellName

    local panel = spelllistWindow:recursiveGetChildById('info')
    local group, groupCooldown = Spells.getGroupTexts(info)
    Spells.fitText(panel:getChildById('name'), spellName, panel:getWidth() - 8)
    local rows = {
        formula = { 'Formula', info.words },
        vocation = { 'Vocation', Spells.getVocationText(info) },
        group = { 'Group', group },
        type = { 'Type', Spells.isRuneName(spellName) and 'Rune' or info.type },
        magicType = { 'Magic Type', select(3, Spells.getCombatStatTexts(info)) },
        cooldown = { 'Cooldown', Spells.formatCooldown(info.exhaustion) .. ' / ' .. groupCooldown },
        mana = { 'Mana / SP', info.mana .. ' / ' .. info.soul },
        level = { 'Min Level', tostring(info.level) },
        premium = { 'Premium', info.premium and 'Yes' or 'No' }
    }
    for id, data in pairs(rows) do
        local row = panel:getChildById(id)
        local value = row:getChildById('value')
        row:getChildById('caption'):setText(data[1] .. ':')
        if id == 'formula' then
            local second = row:getChildById('value2')
            fitTwoLines(value, second, data[2], panel:getWidth() - 88)
        else
            Spells.fitText(value, data[2], panel:getWidth() - 88)
        end
        value:setTooltip(value:getText() ~= data[2] and data[2] or '')
    end
end

local function matches(spellName, info, search, player)
    if search ~= '' and not spellName:lower():find(search, 1, true) and
        not info.words:lower():find(search, 1, true) then
        return false
    end
    if player then
        if filters.level and info.level > player:getLevel() then
            return false
        end
        local vocation = translateVocation(player:getVocation())
        if filters.vocation and vocation ~= 0 and not table.contains(info.vocations, vocation) then
            return false
        end
    end
    for groupId in pairs(filters.group) do
        if info.group[groupId] then
            return false
        end
    end
    return true
end

local function updateList()
    local search = spelllistWindow:recursiveGetChildById('search'):getText():lower()
    local player = g_game.getLocalPlayer()
    for _, row in ipairs(list:getChildren()) do
        local info = SpellInfo[PROFILE][row:getId()]
        row:setVisible(matches(row:getId(), info, search, player))
        row:getChildById('icon'):getChildById('gray'):setVisible(not Spells.canCast(info, player))
    end
end

-- the page of the spell in the Cyclopedia
local function openArchive(spellName)
    local cyclopedia = modules.game_cyclopedia
    if spellName and cyclopedia and cyclopedia.openMagicalArchive then
        cyclopedia.openMagicalArchive(spellName)
    end
end

local function showSpellMenu(spellName, mousePos)
    local menu = g_ui.createWidget('PopupMenu')
    menu:setGameMenu(true)
    menu:addOption(tr('Show in Magical Archive'), function()
        openArchive(spellName)
    end)
    menu:display(mousePos)
end

local function createRows()
    list:destroyChildren()
    local names = {}
    for name in pairs(SpellInfo[PROFILE]) do
        names[#names + 1] = name
    end
    table.sort(names)

    for _, name in ipairs(names) do
        local info = SpellInfo[PROFILE][name]
        local row = g_ui.createWidget('SpellListRow', list)
        local icon = row:getChildById('icon')
        row:setId(name)
        icon:setImageSource(SpelllistSettings[PROFILE].iconFile)
        icon:setImageClip(Spells.getImageClip(tonumber(info.clientId), PROFILE))
        Spells.fitText(row:getChildById('name'), name, TEXT_WIDTH)
        Spells.fitText(row:getChildById('words'), info.words, TEXT_WIDTH)
        makeDraggable(row, info)
        row.onMouseRelease = function(self, mousePos, mouseButton)
            if mouseButton ~= MouseRightButton or not self:containsPoint(mousePos) then
                return false
            end
            self:focus()
            showSpellMenu(name, mousePos)
            return true
        end
        row.onFocusChange = function(_, focused)
            local color = focused and '#f4f4f4' or '#c0c0c0'
            row:getChildById('name'):setColor(color)
            row:getChildById('words'):setColor(color)
            if focused then
                updateInfo(name)
            end
        end
    end
end

local function showFilterMenu(mousePos)
    local menu = g_ui.createWidget('PopupMenu')
    menu:setGameMenu(true)
    menu:addCheckBox(tr('Hide spells for higher levels'), filters.level, function(_, checked)
        filters.level = checked
        updateList()
    end)
    menu:addCheckBox(tr('Hide spells for other vocations'), filters.vocation, function(_, checked)
        filters.vocation = checked
        updateList()
    end)
    menu:addSeparator()
    for groupId = 1, 3 do
        menu:addCheckBox('Show ' .. SpellGroups[groupId] .. ' spells', not filters.group[groupId], function(_, checked)
            filters.group[groupId] = not checked or nil
            updateList()
        end)
    end
    menu:display(mousePos)
end

local function createWindow()
    spelllistWindow = g_ui.createWidget('SpellListWindow')
    list = spelllistWindow:recursiveGetChildById('list')

    -- header, right to left: close, minimize, menu
    for _, id in ipairs({ 'toggleFilterButton', 'newWindowButton', 'lockButton' }) do
        local button = spelllistWindow:getChildById(id)
        if button then
            button:setVisible(false)
        end
    end
    local menuButton = spelllistWindow:getChildById('contextMenuButton')
    menuButton:breakAnchors()
    menuButton:addAnchor(AnchorTop, 'minimizeButton', AnchorTop)
    menuButton:addAnchor(AnchorRight, 'minimizeButton', AnchorLeft)
    menuButton:setMarginRight(7)
    menuButton:setVisible(true)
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
    -- only the list scrolls: the window's own scrollbar stays hidden, also after maximizing
    local windowScrollBar = spelllistWindow:getChildById('miniwindowScrollBar')
    windowScrollBar:hide()
    spelllistWindow.onMaximize = function()
        windowScrollBar:hide()
    end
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
    if g_game.getFeature(GameSpellList) and not spelllistButton then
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

function init()
    connect(g_game, { onGameStart = online, onGameEnd = offline })
    connect(LocalPlayer, { onLevelChange = onPlayerChange, onVocationChange = onPlayerChange })
    g_ui.importStyle('spelllist')
    createWindow()
    Keybind.new("Windows", "Show/hide spell list", "Alt+L", "")
    Keybind.bind("Windows", "Show/hide spell list", { { type = KEY_DOWN, callback = toggle } })

    if g_game.isOnline() then
        online()
    end
end

function terminate()
    disconnect(g_game, { onGameStart = online, onGameEnd = offline })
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

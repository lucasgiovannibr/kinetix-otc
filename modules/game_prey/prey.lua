-- sponsored by kivera-global.com
-- remade by Vithrax#5814
Prey = {}
preyWindow = nil
preyButton = nil
local preyTracker = nil
local preyTrackerButton = nil
local msgWindow = nil
local confirmWindow = nil

local PREY_BONUS_DAMAGE_BOOST = 0
local PREY_BONUS_DAMAGE_REDUCTION = 1
local PREY_BONUS_XP_BONUS = 2
local PREY_BONUS_IMPROVED_LOOT = 3

local PREY_ACTION_LISTREROLL = 0
local PREY_ACTION_BONUSREROLL = 1
local PREY_ACTION_MONSTERSELECTION = 2
local PREY_ACTION_REQUEST_ALL_MONSTERS = 3
local PREY_ACTION_CHANGE_FROM_ALL = 4
local PREY_ACTION_OPTION = 5
local PREY_OPTION_UNTOGGLE = 0
local PREY_OPTION_TOGGLE_AUTOREROLL = 1
local PREY_OPTION_TOGGLE_LOCK_PREY = 2

-- unlock state of a locked slot, as in src/client/const.h
local UNLOCK_STORE_AND_PREMIUM = 0
local UNLOCK_NONE = 2

local PICK_COST = 5
local BONUS_COST = 1
local LOCK_COST = 5
local DURATION = 2 * 60 * 60 -- seconds a prey stays active
local FREE_REROLL = 20 * 60  -- minutes between free list rerolls

local IMAGES = '/images/game/prey/official/'
local TEXT_COLOR = '#c0c0c0'
local RED = '#d33c3c'
local BLUE = '#1b7fd0'

local BONUS = {
    [PREY_BONUS_DAMAGE_BOOST] = { name = 'Damage Boost', image = 'damage-boost', small = 'prey_damage',
        text = 'You deal +%s%% extra damage against your prey creature.' },
    [PREY_BONUS_DAMAGE_REDUCTION] = { name = 'Damage Reduction', image = 'damage-reduction', small = 'prey_defense',
        text = 'You take %s%% less damage from your prey creature.' },
    [PREY_BONUS_XP_BONUS] = { name = 'XP Bonus', image = 'improved-xp', small = 'prey_xp',
        text = 'Killing your prey creature rewards +%s%% extra XP.' },
    [PREY_BONUS_IMPROVED_LOOT] = { name = 'Improved Loot', image = 'improved-loot', small = 'prey_loot',
        text = 'Your creature has a +%s%% chance to drop additional loot.' }
}

local RANDOM_BONUS = 'The bonus for your prey will be selected randomly from one of the following: damage boost, ' ..
    'damage reduction, bonus XP, improved loot.'

local slots = {}       -- data of each slot, indexed 0..2
local rerollPrice = 0

-- ---------------------------------------------------------------- helpers

local function getSlot(slot)
    slots[slot] = slots[slot] or { state = 'inactive', freeTime = 0, timeLeft = 0 }
    return slots[slot]
end

local function getSlotWidget(slot)
    return preyWindow and preyWindow:getChildById('slot' .. (slot + 1))
end

local function child(widget, id)
    return widget:recursiveGetChildById(id)
end

local function getGold()
    local player = g_game.getLocalPlayer()
    return player and player:getTotalMoney() or 0
end

local function getWildcards()
    local player = g_game.getLocalPlayer()
    return player and player:getResourceBalance(ResourceTypes.PREY_WILDCARDS) or 0
end

local function clockText(minutes)
    return string.format('%02d:%02d', math.floor(minutes / 60), minutes % 60)
end

local function capitalize(text)
    local words = {}
    for _, word in ipairs(string.split(text, ' ')) do
        words[#words + 1] = word:gsub('^%l', string.upper)
    end
    return table.concat(words, ' ')
end

local function fitTitle(widget, text)
    widget:setText(text)
    local size = #text
    while size > 1 and widget:getTextSize().width > widget:getWidth() - 12 do
        size = size - 1
        widget:setText(text:sub(1, size) .. '...')
    end
end

-- ---------------------------------------------------------------- description box

-- splits a paragraph in lines that fit the box: each line is its own label, 13px apart
local function wrapLines(measure, text, width)
    local lines, current = {}, ''
    for word in text:gmatch('%S+') do
        local candidate = current == '' and word or current .. ' ' .. word
        measure:setText(candidate)
        if current ~= '' and measure:getTextSize().width > width then
            lines[#lines + 1] = current
            current = word
        else
            current = candidate
        end
    end
    lines[#lines + 1] = current
    return lines
end

-- a line is a string (wrapped paragraph) or { text, color, onClick, stars }.
-- "" inside a text is replaced by the wildcard icon.
local function showHelp(lines)
    if not preyWindow then
        return
    end
    local box = preyWindow:getChildById('description')
    box:destroyChildren()

    local measure = g_ui.createWidget('PreyDescription', preyWindow)
    measure:setVisible(false)
    measure:setTextAutoResize(true)

    local function addLabel(text, line)
        local label = g_ui.createWidget('PreyDescription', box)
        label:setColor(line.color or TEXT_COLOR)
        label:setTextAlign(AlignTopLeft)

        local icons = {}
        while true do
            local index = text:find('', 1, true)
            if not index then
                break
            end
            measure:setText(text:sub(1, index - 1))
            icons[#icons + 1] = measure:getTextSize().width
            text = text:sub(1, index - 1) .. '    ' .. text:sub(index + 1)
        end
        label:setText(text)

        local function addImage(left, top, width, height, source)
            local image = g_ui.createWidget('UIWidget', label)
            image:addAnchor(AnchorTop, 'parent', AnchorTop)
            image:addAnchor(AnchorLeft, 'parent', AnchorLeft)
            image:setMarginTop(top)
            image:setMarginLeft(left)
            image:setSize({ width = width, height = height })
            image:setImageSource(source)
            image:setPhantom(true)
        end
        for _, left in ipairs(icons) do
            addImage(left, 1, 12, 12, '/images/game/prey/prey_wildcard')
        end
        if line.stars then
            -- as many solid stars as the grade of the prey, the rest hollow
            measure:setText(text)
            local left = measure:getTextSize().width
            for i = 1, 10 do
                addImage(left + 1 + (i - 1) * 12, 3, 10, 8,
                    '/images/game/prey/value-star-' .. (i <= line.stars and 'full' or 'empty'))
            end
        end

        if line.onClick then
            label:setPhantom(false)
            label.onClick = line.onClick
        end
    end

    for _, line in ipairs(lines or {}) do
        if type(line) == 'string' then
            line = { text = line }
        end
        local text = line.text or ''
        -- lines with icons or stars already come broken as in the reference
        if text:find('', 1, true) or line.stars or text:match('^%s*$') then
            addLabel(text, line)
        else
            for _, part in ipairs(wrapLines(measure, text, box:getWidth() - 10)) do
                addLabel(part, line)
            end
        end
    end
    measure:destroy()
end

-- the description follows the widget under the mouse; "lines" is evaluated at hover time
local function setHelp(widget, lines)
    widget.helpLines = lines
    widget.onHoverChange = function(self, hovered)
        if hovered then
            showHelp(self.helpLines())
        elseif not self.keepHelp then
            showHelp()
        end
    end
end

local function activeHelp(slot)
    local data = getSlot(slot)
    local bonus = BONUS[data.bonusType]
    if not bonus then
        return {}
    end
    return {
        'Creature: ' .. data.name,
        'Duration: ' .. clockText(math.floor(data.timeLeft / 60)),
        { text = 'Value: ', stars = data.bonusGrade },
        'Type: ' .. bonus.name,
        string.format(bonus.text, data.bonusValue)
    }
end

local function inactiveHelp()
    return { 'This prey is currently inactive.', 'To activate this prey, roll for a new creature list.',
        'A prey stays active for 2 hours hunting time.' }
end

local function selectionHelp()
    return { 'Select a new prey creature for the next 2 hours hunting time. ' .. RANDOM_BONUS }
end

local function stateHelp(slot)
    local state = getSlot(slot).state
    if state == 'active' then
        return activeHelp(slot)
    elseif state == 'selection' or state == 'list' then
        return selectionHelp()
    elseif state == 'locked' then
        return { 'This prey is not available for your character yet.',
            'Check the large blue button(s) to learn how to unlock this prey slot.' }
    end
    return inactiveHelp()
end

local function listRerollHelp(slot)
    if getSlot(slot).state == 'inactive' then
        return { 'Click here for a new list with 9 creatures to select a new prey creature from.',
            'This prey will be active for the next 2 hours hunting time.', RANDOM_BONUS }
    end
    return { 'If you like to select another prey creature, click here to get a new list with 9 creatures to choose from.',
        'The newly selected prey will be active for 2 hours hunting time again.' }
end

local function listPriceHelp(slot)
    local data = getSlot(slot)
    if data.freeTime == 0 then
        return { 'Your next List Reroll is free of charge.', 'You get a Free List Reroll every 20 hours for each slot.' }
    end
    if getGold() < rerollPrice then
        return { 'You do not have enough gold to buy a List Reroll. You get a Free List Reroll every 20 hours for each ' ..
            'prey slot. You can also purchase further List Rerolls. The gold for the purchase needs to be in your ' ..
            'inventory or in your bank account.' }
    end
    return { 'You can buy a List Reroll for ' .. comma_value(rerollPrice) .. ' gold. You get a Free List Reroll every ' ..
        '20 hours for each prey slot. The gold for the purchase needs to be in your inventory or in your bank account.' }
end

-- opens the Store on the product asked by this window; a client without the Store keeps its old shop
local function openStoreAt(request)
    if g_game.getFeature(GameIngameStore) then
        modules.game_store.openShortcut(request)
    else
        modules.game_mainpanel.toggleStore()
    end
end

function openWildcardStore()
    openStoreAt(function() g_game.sendRequestUsefulThings(StoreConst.PREY_WILDCARD) end)
end

local function pickHelp(slot)
    if getWildcards() < PICK_COST then
        return { {
            text = 'Go to the Store to get more Prey Wildcards.',
            color = BLUE,
            onClick = openWildcardStore
        }, 'You do not have enough Prey Wildcards to choose a creature directly from all possible creatures.' }
    end
    local data = getSlot(slot)
    local bonus = data.state == 'active' and BONUS[data.bonusType]
    return { 'If you like to select another prey creature, click here to choose from all available creatures.',
        'The newly selected prey will be active for 2 hours hunting time again.',
        bonus and string.format('Your current bonus +%s%% %s will not be affected.', data.bonusValue, bonus.name) or
            'Your current bonus will not be affected.' }
end

local function bonusRerollHelp()
    return { 'Click here to get a bonus with a higher value. ' .. RANDOM_BONUS ..
        ' Your prey will be active for 2 hours hunting time again. Your prey creature will stay the same.' }
end

local function autoRerollHelp()
    return { 'If you tick this option, you will automatically roll for a new prey bonus whenever your prey is about',
        'to expire. This will also extend the hunting time of your active prey creature for another 2 hours.',
        ' ',
        { text = 'Beware! Each time the Automatic Bonus Reroll is triggered, 1 of your Prey Wildcards \1 will be',
            color = RED },
        { text = 'consumed. If there are not enough Prey Wildcards \1 left, this function will be deactivated.',
            color = RED } }
end

local function lockPreyHelp()
    return { 'If you tick this option, you will lock your prey creature and prey bonus. This means whenever your',
        'prey is about to expire its hunting time is simply extended by another 2 hours.',
        ' ',
        { text = 'Beware! Each time the Lock Prey is triggered, 5 of your Prey Wildcards \1 will be consumed. If there',
            color = RED },
        { text = 'are not enough Prey Wildcards \1 left, this function will be deactivated.', color = RED } }
end

local function unlockPermanentHelp()
    return { 'Go to the Store to purchase the Permanent Prey Slot. Once you have completed the purchase, you can ' ..
        'activate a prey here, no matter if your character is on a free or a Premium account.' }
end

local function unlockTemporaryHelp()
    return { 'You can activate this prey whenever your account has Premium Status.' }
end

local function confirmHelp(slot)
    local data = getSlot(slot)
    local name = data.selected and data.selected.name
    if not name then
        return selectionHelp()
    end
    return { 'Click on this button to confirm ' .. name .. ' as your prey creature for the next 2 hours hunting time. ' ..
        RANDOM_BONUS }
end

-- ---------------------------------------------------------------- confirmations

-- the question replaces the prey window until it is answered
local function askConfirmation(title, message, onYes, onNo)
    if confirmWindow then
        return
    end

    local function close()
        if not confirmWindow then
            return
        end
        local box = confirmWindow
        confirmWindow = nil
        box:destroy()
        if preyWindow then
            preyWindow:show()
            preyWindow:raise()
            preyWindow:focus()
        end
    end
    local function yes()
        close()
        onYes()
    end
    local function no()
        close()
        if onNo then
            onNo()
        end
    end

    preyWindow:hide()
    confirmWindow = displayGeneralBox(title, message, {
        { text = 'No', callback = no },
        { text = 'Yes', callback = yes }
    }, yes, no)
end

local function askListReroll(slot)
    local function reroll()
        g_game.preyAction(slot, PREY_ACTION_LISTREROLL, 0)
    end
    local title = tr('Confirmation of Using List Reroll')
    if getSlot(slot).freeTime == 0 then
        return askConfirmation(title, tr('Are you sure you want to use the Free List Reroll?'), reroll)
    end
    askConfirmation(title, tr('Do you want to spend %s gold for a List Reroll?\nYou currently have %s gold available ' ..
        'for the purchase.', comma_value(rerollPrice), comma_value(getGold())), reroll)
end

local function askWildcards(cost, onYes)
    askConfirmation(tr('Confirmation of Using Prey Wildcards'),
        tr('Are you sure you want to use %s of your remaining %s Prey Wildcards?', cost, getWildcards()), onYes)
end

-- ---------------------------------------------------------------- rendering

local function setPrice(widget, value, icon, color, old)
    local content = widget:getChildById('content')
    local oldLabel, label = content:getChildById('old'), content:getChildById('value')
    local iconWidget = content:getChildById('icon')

    oldLabel:setTextAutoResize(true)
    label:setTextAutoResize(true)
    oldLabel:setText(old or '')
    oldLabel:setWidth(old and oldLabel:getTextSize().width or 0)
    label:setMarginLeft(old and 5 or 0)
    label:setText(value)
    label:setColor(color or TEXT_COLOR)

    local iconWidth = 0
    if icon == 'gold' then
        iconWidget:setImageSource('/images/game/prey/prey_gold')
        iconWidget:setSize({ width = 9, height = 9 })
        iconWidth = 10
    elseif icon == 'wildcard' then
        iconWidget:setImageSource('/images/game/prey/prey_wildcard')
        iconWidget:setSize({ width = 12, height = 12 })
        iconWidth = 12
    end
    iconWidget:setVisible(iconWidth > 0)
    iconWidget:setMarginLeft(1)
    content:setWidth((old and oldLabel:getTextSize().width + 5 or 0) + label:getTextSize().width + 1 + iconWidth)
end

local function setCard(button, image, width, height, enabled, onClick)
    local card = button:getChildById('card')
    card:setSize({ width = width, height = height })
    card:setImageSource(IMAGES .. image .. (enabled and '' or '-disabled'))
    card:setMarginTop(math.floor((button:getHeight() - height) / 2))
    -- the button stays enabled so that hovering it still explains why it is not available
    button.onClick = enabled and onClick or nil
end

local function setBar(bar, ratio, text)
    local width = math.floor((bar:getWidth() - 2) * math.max(0, math.min(1, ratio)))
    local fill = bar:getChildById('fill')
    fill:setWidth(width)
    fill:setVisible(width > 0)
    bar:getChildById('text'):setText(text)
end

local function setStars(panel, grade)
    panel:destroyChildren()
    for i = 1, 10 do
        local star = g_ui.createWidget('PreyStar', panel)
        if i <= grade then
            star:setImageSource('/images/game/prey/prey_star')
        end
        star:setPhantom(true)
    end
end

local function renderRerollButtons(slot, widget)
    local data = getSlot(slot)
    local inactive = data.state == 'inactive'
    local selecting = data.state == 'selection' or data.state == 'list'
    local free = data.freeTime == 0
    local affordable = free or getGold() >= rerollPrice
    local wildcards = getWildcards()

    -- list reroll: card, timer or "Free" and price
    local listReroll = child(widget, 'listReroll')
    setCard(listReroll, inactive and 'prey-list-reroll-reactivate' or 'prey-list-reroll', 58, 45, affordable,
        function() askListReroll(slot) end)
    local timer = listReroll:getChildById('timer')
    timer:setVisible(true)
    listReroll:getChildById('card'):setMarginTop(3)
    setBar(timer, free and 0 or data.freeTime / FREE_REROLL, free and tr('Free') or clockText(data.freeTime))
    if free then
        setPrice(child(widget, 'listPrice'), '0', 'gold', nil, comma_value(rerollPrice))
    else
        setPrice(child(widget, 'listPrice'), comma_value(rerollPrice), 'gold', not affordable and RED)
    end

    -- pick a creature from the whole list
    setCard(child(widget, 'pickSpecific'), inactive and 'prey-choose-prey-reactivate' or 'prey-choose-prey', 64, 64,
        wildcards >= PICK_COST and not selecting, function()
            askWildcards(PICK_COST, function()
                g_game.preyAction(slot, PREY_ACTION_REQUEST_ALL_MONSTERS, 0)
            end)
        end)
    setPrice(child(widget, 'pickPrice'), tostring(PICK_COST), 'wildcard', wildcards < PICK_COST and RED)

    setCard(child(widget, 'bonusReroll'), 'prey-bonus-reroll', 35, 52,
        data.state == 'active' and wildcards >= BONUS_COST, function()
            askWildcards(BONUS_COST, function()
                g_game.preyAction(slot, PREY_ACTION_BONUSREROLL, 0)
            end)
        end)
    setPrice(child(widget, 'bonusPrice'), tostring(BONUS_COST), 'wildcard', wildcards < BONUS_COST and RED)
    setPrice(child(widget, 'autoPrice'), tostring(BONUS_COST), 'wildcard', wildcards < BONUS_COST and RED)
    setPrice(child(widget, 'lockPrice'), tostring(LOCK_COST), 'wildcard', wildcards < LOCK_COST and RED)
end

local function renderOptions(slot, widget)
    local data = getSlot(slot)
    local rows = {
        { id = 'autoReroll', option = PREY_OPTION_TOGGLE_AUTOREROLL, label = 'Automatic Bonus Reroll',
            question = 'Do you want to enable the Automatic Bonus Reroll?\nEach time the Automatic Bonus Reroll is ' ..
                'triggered, 1 of your Prey Wildcards will be consumed.' },
        { id = 'lockPrey', option = PREY_OPTION_TOGGLE_LOCK_PREY, label = 'Lock Prey',
            question = 'Do you want to enable the Lock Prey?\nEach time the Lock Prey is triggered, 5 of your Prey ' ..
                'Wildcards will be consumed.' }
    }
    for _, row in ipairs(rows) do
        local check = child(widget, row.id):getChildById('check')
        check:setText(tr(row.label))
        check.onCheckChange = nil
        check:setChecked(data.state == 'active' and data.option == row.option)
        check.onCheckChange = function(_, checked)
            if data.state ~= 'active' then
                check:setChecked(false)
            elseif not checked then
                data.option = PREY_OPTION_UNTOGGLE
                g_game.preyAction(slot, PREY_ACTION_OPTION, PREY_OPTION_UNTOGGLE)
            else
                -- only marked after the question is answered with yes
                check:setChecked(false)
                askConfirmation(tr('Confirmation of Using Prey Wildcards'), tr(row.question), function()
                    data.option = row.option
                    g_game.preyAction(slot, PREY_ACTION_OPTION, row.option)
                    renderOptions(slot, widget)
                end)
            end
        end
    end
end

local function selectCreature(slot, entry, widgetSelected)
    local data = getSlot(slot)
    local widget = getSlotWidget(slot)
    data.selected = entry
    local container = data.state == 'list' and child(widget, 'races') or child(widget, 'grid')
    for _, item in ipairs(container:getChildren()) do
        item:setOn(item == widgetSelected)
    end
    fitTitle(widget, entry and ('Selected: ' .. entry.name) or 'Select your prey creature')
    setCard(child(widget, 'confirm'), 'prey-confirm-monster-selection', 44, 35, entry ~= nil, function()
        if data.state == 'list' then
            g_game.preyAction(slot, PREY_ACTION_CHANGE_FROM_ALL, entry.raceId)
        else
            g_game.preyAction(slot, PREY_ACTION_MONSTERSELECTION, entry.index)
        end
    end)
end

local function renderGrid(slot, widget)
    local data = getSlot(slot)
    local grid = child(widget, 'grid')
    grid:destroyChildren()
    for index, creature in ipairs(data.creatures) do
        local box = g_ui.createWidget('PreyCreatureBox', grid)
        box:getChildById('creature'):setOutfit(creature.outfit)
        box:setTooltip(creature.name)
        setHelp(box, selectionHelp)
        box.onClick = function()
            selectCreature(slot, { index = index - 1, name = creature.name }, box)
        end
    end
end

local function renderRaces(slot, widget)
    local data = getSlot(slot)
    local races = child(widget, 'races')
    local filter = child(widget, 'search'):getText():lower()
    races:destroyChildren()
    for _, entry in ipairs(data.races) do
        if filter == '' or entry.name:lower():find(filter, 1, true) then
            local label = g_ui.createWidget('PreyRaceLabel', races)
            label:setText(entry.name)
            label:setOn(data.selected ~= nil and data.selected.raceId == entry.raceId)
            setHelp(label, selectionHelp)
            label.onClick = function()
                selectCreature(slot, entry, label)
            end
        end
    end
end

local function renderSlot(slot)
    local widget = getSlotWidget(slot)
    if not widget then
        return
    end
    local data = getSlot(slot)
    local state = data.state
    local locked = state == 'locked'
    local selecting = state == 'selection' or state == 'list'
    local active = state == 'active'

    local function visible(id, value)
        child(widget, id):setVisible(value)
    end
    visible('creatureBox', not selecting)
    visible('bonusBox', not selecting)
    visible('timeBar', not selecting)
    visible('grid', state == 'selection')
    visible('fullList', state == 'list')
    visible('confirm', selecting)
    for _, id in ipairs({ 'listReroll', 'listPrice', 'pickSpecific', 'pickPrice' }) do
        visible(id, not locked)
    end
    for _, id in ipairs({ 'bonusReroll', 'bonusPrice', 'autoReroll', 'autoPrice', 'lockPrey', 'lockPrice' }) do
        visible(id, not locked and not selecting)
    end
    visible('unlockPermanent', locked and data.unlockState ~= UNLOCK_NONE)
    visible('unlockTemporary', locked and data.unlockState == UNLOCK_STORE_AND_PREMIUM)

    -- while choosing, the two reroll buttons move below the creature grid
    local top = selecting and 230 or 183
    for _, id in ipairs({ 'listReroll', 'pickSpecific' }) do
        child(widget, id):setMarginTop(top)
        child(widget, id):setHeight(selecting and 67 or 66)
    end
    child(widget, 'listPrice'):setMarginTop(selecting and 301 or 251)
    child(widget, 'pickPrice'):setMarginTop(selecting and 301 or 251)

    if locked then
        widget:setText('Locked')
    elseif active then
        fitTitle(widget, data.name)
    elseif not selecting then
        widget:setText('Inactive')
    end

    local creature = child(widget, 'creature')
    local bonus = active and BONUS[data.bonusType]
    child(widget, 'noPrey'):setVisible(not active)
    creature:setVisible(active)
    if active then
        creature:setOutfit(data.outfit)
    end
    child(widget, 'banner'):setImageSource(IMAGES .. 'prey-bonus-' .. (bonus and bonus.image or 'none'))
    setStars(child(widget, 'stars'), active and data.bonusGrade or 0)
    setBar(child(widget, 'timeBar'), active and data.timeLeft / DURATION or 0,
        active and clockText(math.floor(data.timeLeft / 60)) or '')

    if not locked then
        renderRerollButtons(slot, widget)
        renderOptions(slot, widget)
    end

    if state == 'selection' then
        renderGrid(slot, widget)
        selectCreature(slot, nil)
    elseif state == 'list' then
        child(widget, 'search').onTextChange = function()
            renderRaces(slot, widget)
        end
        renderRaces(slot, widget)
        selectCreature(slot, nil)
    end
end

local function renderBalances()
    if not preyWindow then
        return
    end
    setPrice(preyWindow:getChildById('gold'), comma_value(getGold()), 'gold')
    setPrice(preyWindow:getChildById('wildcards'), tostring(getWildcards()), 'wildcard')
    -- balances are right aligned, unlike the prices of the slots
    for _, id in ipairs({ 'gold', 'wildcards' }) do
        local content = preyWindow:getChildById(id):getChildById('content')
        content:breakAnchors()
        content:addAnchor(AnchorRight, 'parent', AnchorRight)
        content:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
        content:setMarginRight(0)
    end
end

local function renderAll()
    renderBalances()
    for slot = 0, 2 do
        renderSlot(slot)
    end
end

local function setupSlotHelp(slot)
    local widget = getSlotWidget(slot)
    local function help(id, lines)
        setHelp(child(widget, id), function() return lines(slot) end)
    end
    help('creatureBox', stateHelp)
    help('bonusBox', stateHelp)
    help('timeBar', stateHelp)
    help('listReroll', listRerollHelp)
    help('listPrice', listPriceHelp)
    help('pickSpecific', pickHelp)
    help('pickPrice', pickHelp)
    help('bonusReroll', bonusRerollHelp)
    help('bonusPrice', bonusRerollHelp)
    help('autoReroll', autoRerollHelp)
    help('autoPrice', autoRerollHelp)
    help('lockPrey', lockPreyHelp)
    help('lockPrice', lockPreyHelp)
    help('confirm', confirmHelp)
    help('unlockPermanent', unlockPermanentHelp)
    help('unlockTemporary', unlockTemporaryHelp)
    -- the check box covers its row
    setHelp(child(widget, 'autoReroll'):getChildById('check'), autoRerollHelp)
    setHelp(child(widget, 'lockPrey'):getChildById('check'), lockPreyHelp)

    local unlocks = { unlockPermanent = { 'prey-unlock-permanently', 154 },
        unlockTemporary = { 'prey-unlock-temporarily', 148 } }
    for id, image in pairs(unlocks) do
        local button = child(widget, id)
        local label = button:getChildById('label')
        label:setImageSource(IMAGES .. image[1])
        label:setSize({ width = image[2], height = 16 })
        button.onClick = function()
            openStoreAt(function()
                if id == 'unlockPermanent' then
                    g_game.sendRequestUsefulThings(StoreConst.PREY_THIRDSLOT_REAL)
                else
                    g_game.requestStoreOffers("Premium Time", "", 0, 1)
                end
            end)
        end
    end
end

-- ---------------------------------------------------------------- tracker mini window

local function updateTracker(slot)
    local tracker = preyTracker and preyTracker.contentsPanel['slot' .. (slot + 1)]
    if not tracker then
        return
    end
    local data = getSlot(slot)
    if data.state == 'locked' then
        tracker:hide()
        preyTracker:setContentMaximumHeight(preyTracker:getHeight())
        return
    end
    tracker:show()

    local tooltip = 'Inactive Prey. \n\nClick in this window to open the prey dialog.'
    local bonus = data.state == 'active' and BONUS[data.bonusType]
    tracker.creature:setVisible(bonus ~= nil and bonus ~= false)
    tracker.noCreature:setVisible(not bonus)
    if bonus then
        tracker.creatureName:setText(data.name)
        tracker.creature:setOutfit(data.outfit)
        tracker.preyType:setImageSource('/images/game/prey/' .. bonus.small)
        tracker.time:setPercent(data.timeLeft / DURATION * 100)
        tooltip = string.format('Creature: %s\nDuration: %s\nValue: %d/10\nType: %s\n%s\n\nClick in this window to ' ..
            'open the prey dialog.', data.name, clockText(math.floor(data.timeLeft / 60)), data.bonusGrade, bonus.name,
            string.format(bonus.text, data.bonusValue))
    else
        tracker.creatureName:setText('Inactive')
        tracker.time:setPercent(0)
        tracker.preyType:setImageSource('/images/game/prey/prey_no_bonus')
    end

    for _, element in pairs({ tracker.creatureName, tracker.creature, tracker.preyType, tracker.time }) do
        element:setTooltip(tooltip)
        element.onClick = function()
            show()
        end
    end
end

local function refresh(slot)
    updateTracker(slot)
    renderSlot(slot)
    renderBalances()
end

-- ---------------------------------------------------------------- protocol

-- the slot packets send the time until the free reroll in seconds (onPreyFreeRerolls sends minutes)
local function freeMinutes(seconds)
    seconds = seconds or 0
    if seconds > 720000 then
        return 0
    end
    return math.ceil(seconds / 60)
end

local function onPreyFreeRerolls(slot, timeLeft)
    getSlot(slot).freeTime = timeLeft or 0
    renderSlot(slot)
end

local function onPreyTimeLeft(slot, timeLeft)
    local data = getSlot(slot)
    data.timeLeft = timeLeft
    updateTracker(slot)
    local widget = getSlotWidget(slot)
    if widget and data.state == 'active' then
        setBar(child(widget, 'timeBar'), timeLeft / DURATION, clockText(math.floor(timeLeft / 60)))
    end
end

local function onPreyRerollPrice(price)
    rerollPrice = price
    renderAll()
end

local function onPreyLocked(slot, unlockState, nextFreeReroll)
    slots[slot] = { state = 'locked', unlockState = unlockState, freeTime = freeMinutes(nextFreeReroll), timeLeft = 0 }
    refresh(slot)
end

local function onPreyInactive(slot, nextFreeReroll)
    slots[slot] = { state = 'inactive', freeTime = freeMinutes(nextFreeReroll), timeLeft = 0 }
    refresh(slot)
end

local function onPreyActive(slot, name, outfit, bonusType, bonusValue, bonusGrade, timeLeft, nextFreeReroll, wildcards,
                            option)
    slots[slot] = {
        state = 'active',
        name = capitalize(name),
        outfit = outfit,
        bonusType = bonusType,
        bonusValue = bonusValue,
        bonusGrade = bonusGrade,
        timeLeft = timeLeft,
        freeTime = freeMinutes(nextFreeReroll),
        option = option or PREY_OPTION_UNTOGGLE
    }
    refresh(slot)
end

local function setSelectionState(slot, names, outfits, nextFreeReroll)
    local creatures = {}
    for i, name in ipairs(names) do
        creatures[i] = { name = capitalize(name), outfit = outfits[i] }
    end
    slots[slot] = { state = 'selection', creatures = creatures, freeTime = freeMinutes(nextFreeReroll), timeLeft = 0 }
    refresh(slot)
end

local function onPreySelection(slot, names, outfits, nextFreeReroll)
    setSelectionState(slot, names, outfits, nextFreeReroll)
end

local function onPreySelectionChangeMonster(slot, names, outfits, bonusType, bonusValue, bonusGrade, nextFreeReroll)
    setSelectionState(slot, names, outfits, nextFreeReroll)
end

local function onPreyListSelection(slot, raceList, nextFreeReroll)
    local races = {}
    for _, raceId in ipairs(raceList) do
        local race = g_things.getRaceData(raceId)
        local name = race and race.name or ''
        races[#races + 1] = {
            raceId = raceId,
            name = name ~= '' and capitalize(name) or tr('Unknown Creature (%d)', raceId)
        }
    end
    table.sort(races, function(a, b) return a.name < b.name end)
    slots[slot] = { state = 'list', races = races, freeTime = freeMinutes(nextFreeReroll), timeLeft = 0 }
    local widget = getSlotWidget(slot)
    if widget then
        child(widget, 'search'):clearText()
    end
    refresh(slot)
end

local function onPreyWildcardSelection(slot)
    renderSlot(slot)
end

function Prey.onResourcesBalanceChange(balance, oldBalance, type)
    if type == ResourceTypes.BANK_BALANCE or type == ResourceTypes.GOLD_EQUIPPED or
        type == ResourceTypes.PREY_WILDCARDS then
        renderAll()
    end
end

local events = {
    onResourcesBalanceChange = Prey.onResourcesBalanceChange,
    onPreyFreeRerolls = onPreyFreeRerolls,
    onPreyTimeLeft = onPreyTimeLeft,
    onPreyRerollPrice = onPreyRerollPrice,
    onPreyLocked = onPreyLocked,
    onPreyInactive = onPreyInactive,
    onPreyActive = onPreyActive,
    onPreySelection = onPreySelection,
    onPreySelectionChangeMonster = onPreySelectionChangeMonster,
    onPreyListSelection = onPreyListSelection,
    onPreyWildcardSelection = onPreyWildcardSelection
}

-- ---------------------------------------------------------------- module

local function createTracker()
    preyTracker = g_ui.createWidget('PreyTracker', modules.game_interface.getRightPanel())
    preyTracker:setup()
    preyTracker:setContentMaximumHeight(110)
    preyTracker:setContentMinimumHeight(70)
    preyTracker:hide()

    for _, id in ipairs({ 'toggleFilterButton', 'contextMenuButton', 'newWindowButton' }) do
        local button = preyTracker:recursiveGetChildById(id)
        if button then
            button:setVisible(false)
        end
    end

    local title = preyTracker:getChildById('miniwindowTitle')
    if title then
        title:setText('Prey')
    end
    local icon = preyTracker:getChildById('miniwindowIcon')
    if icon then
        icon:setImageSource('/images/game/prey/icon-prey-widget')
    end

    -- the lock button takes the place of the filter button
    local lockButton = preyTracker:recursiveGetChildById('lockButton')
    local minimizeButton = preyTracker:recursiveGetChildById('minimizeButton')
    if lockButton and minimizeButton then
        lockButton:breakAnchors()
        lockButton:addAnchor(AnchorTop, minimizeButton:getId(), AnchorTop)
        lockButton:addAnchor(AnchorRight, minimizeButton:getId(), AnchorLeft)
        lockButton:setMarginRight(7)
        lockButton:setMarginTop(0)
    end
end

function init()
    connect(g_game, { onGameStart = check, onGameEnd = onGameEnd })
    connect(g_game, events)

    preyWindow = g_ui.displayUI('prey')
    preyWindow:hide()
    for slot = 0, 2 do
        setupSlotHelp(slot)
    end
    createTracker()
    renderAll()

    if g_game.isOnline() then
        check()
    end
end

function terminate()
    disconnect(g_game, { onGameStart = check, onGameEnd = onGameEnd })
    disconnect(g_game, events)

    if preyButton then
        preyButton:destroy()
        preyButton = nil
    end
    if preyTrackerButton then
        preyTrackerButton:destroy()
        preyTrackerButton = nil
    end
    if confirmWindow then
        confirmWindow:destroy()
        confirmWindow = nil
    end
    if msgWindow then
        msgWindow:destroy()
        msgWindow = nil
    end
    preyWindow:destroy()
    preyWindow = nil
    preyTracker:destroy()
    preyTracker = nil
end

function check()
    if g_game.getFeature(GamePrey) then
        if not preyButton then
            preyButton = modules.game_mainpanel.addToggleButton('preyButton', tr('Prey Dialog'),
                '/images/options/button_preydialog', toggle)
        end
        if g_game.getFeature(GameTaskboard) then
            if preyTrackerButton then
                preyTrackerButton:destroy()
                preyTrackerButton = nil
            end
            return
        end
        if not preyTrackerButton then
            preyTrackerButton = modules.game_mainpanel.addToggleButton('preyTrackerButton', tr('Prey Tracker'),
                '/images/options/button_prey', toggleTracker)
        end
    elseif preyButton then
        preyButton:destroy()
        preyButton = nil
    end
end

function onGameEnd()
    slots = {}
    rerollPrice = 0
    if confirmWindow then
        confirmWindow:destroy()
        confirmWindow = nil
    end
    showHelp()
    renderAll()
    hide()
end

function toggleTracker()
    if preyTracker:isVisible() then
        preyTracker:hide()
        onMiniWindowClose()
        return
    end
    if not preyTracker:getParent() then
        local panel = modules.game_interface.findContentPanelAvailable(preyTracker, preyTracker:getMinimumHeight())
        if not panel then
            return
        end
        panel:addChild(preyTracker)
    end
    preyTracker:show()
    onMiniWindowOpen()
end

function onMiniWindowOpen()
    if preyTrackerButton then
        preyTrackerButton:setOn(true)
    end
end

function onMiniWindowClose()
    if preyTrackerButton then
        preyTrackerButton:setOn(false)
    end
end

function hide()
    preyWindow:hide()
    if preyButton then
        preyButton:setOn(false)
    end
    if msgWindow then
        msgWindow:destroy()
        msgWindow = nil
    end
end

function show()
    if not g_game.getFeature(GamePrey) then
        return hide()
    end
    showHelp()
    renderAll()
    preyWindow:show()
    preyWindow:raise()
    preyWindow:focus()
    if preyButton then
        preyButton:setOn(true)
    end
    g_game.preyRequest() -- update preys, it's for tibia 12
end

function toggle()
    if preyWindow:isVisible() then
        return hide()
    end
    show()
end

function showMessage(title, message)
    if msgWindow then
        msgWindow:destroy()
    end
    msgWindow = displayInfoBox(title, message)
    msgWindow:show()
    msgWindow:raise()
    msgWindow:focus()
end

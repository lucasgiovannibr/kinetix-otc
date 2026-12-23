-- sponsored by kivera-global.com
-- remade by Vithrax#5814
Prey = {}
preyWindow = nil
preyButton = nil
local preyTracker = nil
local preyTrackerButton = nil
local confirmWindow = nil
local noticeBox = nil -- the reasons why the window does not open
local freeRerollEvent = nil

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

-- wildcard costs; the server sends them with the reroll price (these are the defaults)
local PICK_COST = 5 -- choosing from the whole list, also the cost of each Lock Prey
local BONUS_COST = 1 -- bonus reroll, also the cost of each Automatic Bonus Reroll
local LOCK_COST = 5
local DURATION = 2 * 60 * 60 -- seconds a prey stays active
local FREE_REROLL = 20 * 60  -- minutes between free list rerolls
local SERVER_MESSAGE = 20 -- code of the message dialogs sent by the server

local IMAGES = '/images/game/prey/official/'
-- styles of the description lines (prey.otui); the colours are there, never here
local WARNING = 'PreyDescriptionWarning'
local LINK = 'PreyDescriptionLink'

local BONUS = {
    [PREY_BONUS_DAMAGE_BOOST] = { name = 'Damage Boost', image = 'damage-boost',
        text = 'You deal +%s%% extra damage against your prey creature.' },
    [PREY_BONUS_DAMAGE_REDUCTION] = { name = 'Damage Reduction', image = 'damage-reduction',
        text = 'You take %s%% less damage from your prey creature.' },
    [PREY_BONUS_XP_BONUS] = { name = 'Bonus XP', image = 'improved-xp',
        text = 'Killing your prey creature rewards +%s%% extra XP.' },
    [PREY_BONUS_IMPROVED_LOOT] = { name = 'Improved Loot', image = 'improved-loot',
        text = 'Your prey creature has a +%s%% chance to drop additional loot.' }
}

local RANDOM_BONUS = 'The bonus for your prey will be selected randomly from one of the following: damage boost, ' ..
    'damage reduction, bonus XP, improved loot.'

local slots = {}       -- data of each slot, indexed 0..2
local rerollPrice = 0
local loaded = false     -- the server sent the prey data of this session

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

-- cuts the text with "..." when it is wider than "width"
local function fitText(widget, text, width)
    widget:setText(text)
    local size = #text
    while size > 1 and widget:getTextSize().width > width do
        size = size - 1
        widget:setText(text:sub(1, size) .. '...')
    end
    widget.elidedText = { text = text, width = width, shown = widget:getText() }
end

-- title bar of a slot, cut when it does not fit
local function setTitle(slotWidget, text)
    local title = slotWidget:getChildById('title')
    fitText(title, text, title:getWidth() - 8)
end

-- the slots abbreviate big gold prices: 42000 is shown as "42 k"
local function shortPrice(value)
    if value < 10000 then
        return comma_value(value)
    end
    return comma_value(math.floor(value / 1000)) .. ' k'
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

-- a line is a string (wrapped paragraph) or { text, style, onClick, stars }.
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
        local label = g_ui.createWidget(line.style or 'PreyDescription', box)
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
            addImage(left, 1, 12, 12, '/images/game/prey/official/prey-wildcards-icon')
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
        tr('Creature: %s', data.name),
        tr('Duration: %s', clockText(math.floor(data.timeLeft / 60))),
        { text = tr('Value: '), stars = data.bonusGrade },
        tr('Type: %s', tr(bonus.name)),
        tr(bonus.text, data.bonusValue)
    }
end

local function inactiveHelp()
    return { tr('This prey is currently inactive.'), tr('To activate this prey, roll for a new creature list.'),
        tr('A prey stays active for 2 hours hunting time.') }
end

-- the bonus of the slot, when choosing a creature will not change it
local function keptBonus(data)
    if not data then
        return nil
    end
    if data.state == 'active' and BONUS[data.bonusType] then
        return { type = data.bonusType, value = data.bonusValue }
    end
    return data.keptBonus
end

-- "+15%" and the name of the bonus the slot keeps; nil when a new prey gets a random one
local function keptBonusTexts(slot)
    local kept = keptBonus(getSlot(slot))
    if not kept or not BONUS[kept.type] then
        return nil
    end
    return kept.value, tr(BONUS[kept.type].name)
end

local function bonusOutcome(slot)
    local value, name = keptBonusTexts(slot)
    if not value then
        return tr(RANDOM_BONUS)
    end
    return tr('You will benefit from the following bonus: +%s%% %s.', value, name)
end

-- last lines of the two buttons that lead to a new creature
local function newPreyHelp(slot, reactivate, switch)
    local value, name = keptBonusTexts(slot)
    if not value then
        return { tr(reactivate), tr('This prey will be active for the next 2 hours hunting time.'), tr(RANDOM_BONUS) }
    end
    return { tr(switch), tr('The newly selected prey will be active for 2 hours hunting time again.'),
        tr('Your current bonus +%s%% %s will not be affected.', value, name) }
end

local function selectionHelp(slot)
    return { tr('Select a new prey creature for the next 2 hours hunting time.') .. ' ' .. bonusOutcome(slot) }
end

local function stateHelp(slot)
    local state = getSlot(slot).state
    if state == 'active' then
        return activeHelp(slot)
    elseif state == 'selection' or state == 'list' then
        return selectionHelp(slot)
    elseif state == 'locked' then
        return { tr('This prey is not available for your character yet.'),
            tr('Check the large blue button(s) to learn how to unlock this prey slot.') }
    end
    return inactiveHelp()
end

local function listRerollHelp(slot)
    if getSlot(slot).freeTime > 0 and getGold() < rerollPrice then
        return { tr('You do not have enough gold to buy a List Reroll. You get a Free List Reroll every 20 hours for each ' ..
            'prey slot. You can also purchase further List Rerolls. The gold for the purchase needs to be in your ' ..
            'inventory or in your bank account.') }
    end
    return newPreyHelp(slot, 'Click here for a new list with 9 creatures to select a new prey creature from.',
        'If you like to select another prey creature, click here to get a new list with 9 creatures to choose from.')
end

-- the bar at the bottom of the List Reroll button
local function freeRerollHelp(slot)
    local minutes = getSlot(slot).freeTime
    local first = tr('Your next List Reroll is free of charge.')
    if minutes > 0 then
        first = tr('You will get your next Free List Reroll in %s.',
            minutes > 1 and clockText(minutes) or tr('less than one minute'))
    end
    return { first, tr('You get a Free List Reroll every 20 hours for each slot.') }
end

function openWildcardStore()
    modules.game_store.openOfferLink(StoreOfferLink.PreyWildcard)
end

local function storeLine()
    return { text = tr('Go to the Store to get more Prey Wildcards.'), style = LINK, onClick = openWildcardStore }
end

local function pickHelp(slot)
    if getWildcards() < PICK_COST then
        return { storeLine(),
            tr('You do not have enough Prey Wildcards to choose a creature directly from all possible creatures.') }
    end
    return newPreyHelp(slot, 'Click here to choose your new prey creature from all available prey creatures.',
        'If you like to select another prey creature, click here to choose from all available creatures.')
end

local function bonusRerollHelp(slot)
    if getSlot(slot).state ~= 'active' then
        return { tr('You cannot use any Bonus Rerolls because no prey creature and no bonus has been selected yet. ' ..
            'Roll for a creature list and select a prey creature to see the randomly selected bonus.') }
    end
    local last = tr('Your prey will be active for 2 hours hunting time again. Your prey creature will stay the same.')
    if getWildcards() < BONUS_COST then
        return { storeLine(), tr('Click here to get a bonus with a higher value.') .. ' ' ..
            tr('The bonus for your prey will be selected randomly.') .. ' ' .. last }
    end
    return { tr('Click here to get a bonus with a higher value.') .. ' ' .. tr(RANDOM_BONUS) .. ' ' .. last }
end

-- these lines carry the wildcard icon, so they come already broken
local function autoRerollHelp()
    return { tr('If you tick this option, you will automatically roll for a new prey bonus whenever your prey is about'),
        tr('to expire. This will also extend the hunting time of your active prey creature for another 2 hours.'),
        ' ',
        { text = tr('Beware! Each time the Automatic Bonus Reroll is triggered, %d of your Prey Wildcards \1 will be',
            BONUS_COST), style = WARNING },
        { text = tr('consumed. If there are not enough Prey Wildcards \1 left, this function will be deactivated.'),
            style = WARNING } }
end

local function lockPreyHelp()
    return { tr('If you tick this option, you will lock your prey creature and prey bonus. This means whenever your'),
        tr('prey is about to expire its hunting time is simply extended by another 2 hours.'),
        ' ',
        { text = tr('Beware! Each time the Lock Prey is triggered, %d of your Prey Wildcards \1 will be consumed. If there',
            LOCK_COST), style = WARNING },
        { text = tr('are not enough Prey Wildcards \1 left, this function will be deactivated.'), style = WARNING } }
end

local function unlockPermanentHelp()
    return { tr('Go to the Store to purchase the Permanent Prey Slot. Once you have completed the purchase, you can ' ..
        'activate a prey here, no matter if your character is on a free or a Premium account.') }
end

local function unlockTemporaryHelp()
    return { tr('You can activate this prey whenever your account has Premium Status.') }
end

local function confirmHelp(slot)
    local data = getSlot(slot)
    local name = data.selected and data.selected.name
    if not name then
        return { tr('You still need to select a prey creature. Choose one by clicking on it. To confirm your choice, ' ..
            'click on this button.') }
    end
    return { tr('Click on this button to confirm %s as your prey creature for the next 2 hours hunting time.', name) ..
        ' ' .. bonusOutcome(slot) }
end

-- ---------------------------------------------------------------- confirmations

-- the questions of this window use the bold font and 43px buttons; only these boxes are changed
local function styleConfirmation(box, message)
    -- no wrapping: the box takes the width of the longest line of the message
    local content = box:getChildById('content')
    content:setTextWrap(false)
    content:setFont('Verdana Bold-11px')
    content:setText(message)
    content:resizeToText()
    box:setWidth(math.max(246, content:getTextSize().width + 30))
    box:setHeight(content:getHeight() + 84)

    local buttons = box:getChildById('holder'):getChildren()
    for index, button in ipairs(buttons) do
        button:setWidth(43)
        if index < #buttons then
            button:setMarginRight(8)
        end
    end
end

local function closeDialog()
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

-- the question replaces the prey window until it is answered
local function askConfirmation(title, message, onYes, onNo)
    if confirmWindow then
        return
    end

    local close = closeDialog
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
        { text = tr('Yes'), callback = yes },
        { text = tr('No'), callback = no }
    }, yes, no)
    styleConfirmation(confirmWindow, message)
end

-- a box with a single button takes the place of the prey window until it is closed
local function showBox(title, message, buttonText)
    if confirmWindow then
        return
    end
    preyWindow:hide()
    confirmWindow = displayGeneralBox(title, message, { { text = buttonText, callback = closeDialog } }, closeDialog,
        closeDialog)
end

local function askListReroll(slot)
    local function reroll()
        g_game.preyAction(slot, PREY_ACTION_LISTREROLL, 0)
    end
    local title = tr('Confirmation of Using List Reroll')
    if getSlot(slot).freeTime == 0 then
        return askConfirmation(title, tr('Are you sure you want to use the Free List Reroll?'), reroll)
    end
    local gold = getGold()
    if gold < rerollPrice then
        return showBox(title, tr('You only have %s gold left. To buy a List Reroll, you need %s gold.', comma_value(gold),
            comma_value(rerollPrice)), tr('Cancel'))
    end
    askConfirmation(title, tr('Do you want to spend %s gold for a List Reroll?\nYou currently have %s gold available ' ..
        'for the purchase.', comma_value(rerollPrice), comma_value(gold)), reroll)
end

local function askWildcards(cost, onYes)
    local title = tr('Confirmation of Using Prey Wildcards')
    local wildcards = getWildcards()
    if wildcards < cost then
        return showBox(title, tr('There are not enough Prey Wildcards left.\n\nGo to the Store to purchase more Prey ' ..
            'Wildcards!'), tr('Cancel'))
    end
    if wildcards == cost then
        return askConfirmation(title, tr('Are you sure you want to use the last %s of your Prey Wildcards?\n\nGo to the ' ..
            'Store to purchase more Prey Wildcards!', cost), onYes)
    end
    askConfirmation(title, tr('Are you sure you want to use %s of your remaining %s Prey Wildcards?', cost, wildcards),
        onYes)
end

-- ---------------------------------------------------------------- rendering

-- low: the balance does not reach the price (value in red, prey.otui PreyPrice)
local function setPrice(widget, value, icon, low, old)
    local content = widget:getChildById('content')
    local oldLabel, label = content:getChildById('old'), content:getChildById('value')
    local iconWidget = content:getChildById('icon')

    oldLabel:setTextAutoResize(true)
    label:setTextAutoResize(true)
    oldLabel:setText(old or '')
    oldLabel:setWidth(old and oldLabel:getTextSize().width or 0)
    label:setMarginLeft(old and 6 or 0)
    label:setText(value)
    label:setOn(low == true)

    local iconWidth = 0
    if icon == 'gold' then
        iconWidget:setImageSource('/images/icons/icon-goldcoin')
        iconWidget:setSize({ width = 9, height = 9 })
        iconWidth = 10
    elseif icon == 'wildcard' then
        iconWidget:setImageSource('/images/game/prey/official/prey-wildcards-icon')
        iconWidget:setSize({ width = 12, height = 12 })
        iconWidth = 12
    end
    iconWidget:setVisible(iconWidth > 0)
    iconWidget:setMarginLeft(2)

    -- gold prices of the slots are right aligned, wildcard costs are centred
    if icon == 'gold' then
        content:breakAnchors()
        content:addAnchor(AnchorRight, 'parent', AnchorRight)
        content:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
        content:setMarginRight(0)
    end
    content:setWidth((old and oldLabel:getTextSize().width + 6 or 0) + label:getTextSize().width + 2 + iconWidth)
end

local function setCard(button, image, width, height, enabled, onClick)
    local card = button:getChildById('card')
    card:setSize({ width = width, height = height })
    card:setImageSource(IMAGES .. image .. (enabled and '' or '-disabled'))
    card:setMarginTop(math.floor((button:getHeight() - height) / 2))
    -- the button stays enabled so that hovering it still explains why it is not available
    button.onClick = enabled and onClick or nil
end

-- TibiaProgressBar with the prey text over it
local function setBar(bar, ratio, text)
    bar:setPercent(math.max(0, math.min(1, ratio)) * 100)
    bar:getChildById('text'):setText(text)
end

local function setStars(panel, grade)
    panel:destroyChildren()
    for i = 1, 10 do
        local star = g_ui.createWidget('PreyStar', panel)
        if i <= grade then
            star:setImageSource('/images/icons/icon-star-gold')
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
    listReroll:getChildById('card'):setMarginTop(selecting and 3 or 2)
    setBar(timer, free and 0 or data.freeTime / FREE_REROLL,
        data.freeTime > 1 and clockText(data.freeTime) or tr('< 1 min'))
    if free then
        -- the longer text only where it fits, as the official
        local label = timer:getChildById('text')
        label:setText(tr('Roll for free'))
        if label:getTextSize().width > listReroll:getWidth() - 4 then
            label:setText(tr('Free'))
        end
    end
    if free then
        setPrice(child(widget, 'listPrice'), '0', 'gold', nil, shortPrice(rerollPrice))
    else
        setPrice(child(widget, 'listPrice'), shortPrice(rerollPrice), 'gold', not affordable)
    end

    -- pick a creature from the whole list
    setCard(child(widget, 'pickSpecific'), inactive and 'prey-choose-prey-reactivate' or 'prey-choose-prey', 64, 64,
        wildcards >= PICK_COST and data.state ~= 'list', function()
            askWildcards(PICK_COST, function()
                g_game.preyAction(slot, PREY_ACTION_REQUEST_ALL_MONSTERS, 0)
            end)
        end)
    if selecting then
        child(widget, 'pickSpecific'):getChildById('card'):setMarginTop(3)
    end
    setPrice(child(widget, 'pickPrice'), tostring(PICK_COST), 'wildcard', wildcards < PICK_COST)

    setCard(child(widget, 'bonusReroll'), 'prey-bonus-reroll', 35, 52,
        data.state == 'active' and wildcards >= BONUS_COST, function()
            askWildcards(BONUS_COST, function()
                g_game.preyAction(slot, PREY_ACTION_BONUSREROLL, 0)
            end)
        end)
    setPrice(child(widget, 'bonusPrice'), tostring(BONUS_COST), 'wildcard', wildcards < BONUS_COST)
    setPrice(child(widget, 'autoPrice'), tostring(BONUS_COST), 'wildcard', wildcards < BONUS_COST)
    setPrice(child(widget, 'lockPrice'), tostring(LOCK_COST), 'wildcard', wildcards < LOCK_COST)
end

local function renderOptions(slot, widget)
    local data = getSlot(slot)
    local rows = {
        { id = 'autoReroll', option = PREY_OPTION_TOGGLE_AUTOREROLL, label = 'Automatic Bonus Reroll',
            question = tr('Do you want to enable the Automatic Bonus Reroll?\nEach time the Automatic Bonus Reroll is ' ..
                'triggered, %d of your Prey Wildcards will be consumed.', BONUS_COST) },
        { id = 'lockPrey', option = PREY_OPTION_TOGGLE_LOCK_PREY, label = 'Lock Prey',
            question = tr('Do you want to enable the Lock Prey?\nEach time the Lock Prey is triggered, %d of your Prey ' ..
                'Wildcards will be consumed.', LOCK_COST) }
    }
    for _, row in ipairs(rows) do
        local check = child(widget, row.id):getChildById('check')
        -- 150px is what the row fits: "Automatic Bonus Rer..."
        fitText(check, tr(row.label), 150)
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
                askConfirmation(tr('Confirmation of Using Prey Wildcards'), row.question, function()
                    -- the server answers with the slot data, which marks the box
                    g_game.preyAction(slot, PREY_ACTION_OPTION, row.option)
                end)
            end
        end
    end
end

-- title and confirm button of a slot that is choosing a creature
local function updateSelection(slot)
    local data = getSlot(slot)
    local widget = getSlotWidget(slot)
    local entry = data.selected
    setTitle(widget, entry and tr('Selected: %s', entry.name) or tr('Select your prey creature'))
    setCard(child(widget, 'confirm'), 'prey-confirm-monster-selection', 44, 35, entry ~= nil, function()
        if data.state == 'list' then
            g_game.preyAction(slot, PREY_ACTION_CHANGE_FROM_ALL, entry.raceId)
        else
            g_game.preyAction(slot, PREY_ACTION_MONSTERSELECTION, entry.index)
        end
    end)
end

local function selectCreature(slot, entry, widgetSelected)
    local data = getSlot(slot)
    local widget = getSlotWidget(slot)
    data.selected = entry
    local container = data.state == 'list' and child(widget, 'races') or child(widget, 'grid')
    for _, item in ipairs(container:getChildren()) do
        item:setOn(item == widgetSelected)
    end
    updateSelection(slot)
end

local function renderGrid(slot, widget)
    local data = getSlot(slot)
    local grid = child(widget, 'grid')
    if grid.builtFor == data then
        return
    end
    grid.builtFor = data
    grid:destroyChildren()
    for index, creature in ipairs(data.creatures) do
        local box = g_ui.createWidget('PreyCreatureBox', grid)
        box:getChildById('creature'):setOutfit(creature.outfit)
        box:setTooltip(creature.name)
        setHelp(box, function() return selectionHelp(slot) end)
        box.onClick = function()
            selectCreature(slot, { index = index - 1, name = creature.name }, box)
        end
    end
end

local function renderRaces(slot, widget)
    local data = getSlot(slot)
    local races = child(widget, 'races')
    local filter = child(widget, 'search'):getText():lower()
    races.builtFor = data
    races:destroyChildren()
    for _, entry in ipairs(data.races) do
        if filter == '' or entry.name:lower():find(filter, 1, true) then
            local label = g_ui.createWidget('PreyRaceLabel', races)
            label:setText(entry.name)
            label:setOn(data.selected ~= nil and data.selected.raceId == entry.raceId)
            setHelp(label, function() return selectionHelp(slot) end)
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
    -- a Premium account opens only the second slot; the server sends the same state for the third one
    visible('unlockTemporary', locked and slot == 1 and data.unlockState == UNLOCK_STORE_AND_PREMIUM)

    -- while choosing, the two reroll buttons move below the creature grid
    for _, id in ipairs({ 'listReroll', 'pickSpecific' }) do
        child(widget, id):setMarginTop(selecting and 231 or 183)
        child(widget, id):setHeight(selecting and 69 or 66)
    end
    child(widget, 'listPrice'):setMarginTop(selecting and 302 or 251)
    child(widget, 'pickPrice'):setMarginTop(selecting and 302 or 251)

    if locked then
        setTitle(widget, tr('Locked'))
    elseif active then
        setTitle(widget, data.name)
    elseif not selecting then
        setTitle(widget, tr('Inactive'))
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
        updateSelection(slot)
    elseif state == 'list' then
        child(widget, 'search').onTextChange = function()
            renderRaces(slot, widget)
        end
        -- hundreds of rows: a redraw of prices must not build them again
        if child(widget, 'races').builtFor ~= data then
            renderRaces(slot, widget)
        end
        updateSelection(slot)
    end
end

-- the gold and wildcard balances are TibiaCurrentBalanceView: they follow the balances by themselves
local function renderAll()
    for slot = 0, 2 do
        renderSlot(slot)
    end
end

local function setupSlotHelp(slot)
    local widget = getSlotWidget(slot)
    -- the big creature of an active prey is scaled without blur
    local creature = child(widget, 'creature')
    if creature.setSharpScaling then
        creature:setSharpScaling(true)
    end

    local function help(id, lines)
        setHelp(child(widget, id), function() return lines(slot) end)
    end
    help('creatureBox', stateHelp)
    help('bonusBox', stateHelp)
    help('timeBar', stateHelp)
    help('listReroll', listRerollHelp)
    help('listPrice', listRerollHelp)
    help('pickSpecific', pickHelp)
    help('pickPrice', pickHelp)
    help('bonusReroll', bonusRerollHelp)
    help('bonusPrice', bonusRerollHelp)
    help('autoReroll', autoRerollHelp)
    help('autoPrice', autoRerollHelp)
    help('lockPrey', lockPreyHelp)
    help('lockPrice', lockPreyHelp)
    help('confirm', confirmHelp)
    -- the bar has its own explanation; a click on it is a click on the button
    local listReroll = child(widget, 'listReroll')
    local timer = listReroll:getChildById('timer')
    timer:setPhantom(false)
    timer.onClick = function()
        signalcall(listReroll.onClick, listReroll)
    end
    setHelp(timer, function() return freeRerollHelp(slot) end)
    help('unlockPermanent', unlockPermanentHelp)
    help('unlockTemporary', unlockTemporaryHelp)
    -- the check box covers its row
    setHelp(child(widget, 'autoReroll'):getChildById('check'), autoRerollHelp)
    setHelp(child(widget, 'lockPrey'):getChildById('check'), lockPreyHelp)

    local unlocks = { unlockPermanent = { 'prey-unlock-permanently', 154, 'Unlock permanently' },
        unlockTemporary = { 'prey-unlock-temporarily', 148, 'Unlock temporarily' } }
    for id, image in pairs(unlocks) do
        local button = child(widget, id)
        local label = button:getChildById('label')
        label:setImageSource(IMAGES .. image[1])
        label:setSize({ width = image[2], height = 16 })
        -- the image has the English text
        local text = tr(image[3])
        local translated = button:getChildById('translated')
        label:setVisible(text == image[3])
        translated:setText(text ~= image[3] and text or '')
        translated:setVisible(text ~= image[3])
        button.onClick = function()
            if id == 'unlockPermanent' then
                modules.game_store.openOfferLink(StoreOfferLink.PermanentPreySlot)
            else
                modules.game_store.openCategoryLink(StoreCategoryLink.PremiumTime)
            end
        end
    end
end

-- ---------------------------------------------------------------- tracker mini window

-- name and explanation of a prey bonus, also for the Kill Tracker
function describeBonus(bonusType, value)
    local bonus = BONUS[bonusType]
    if not bonus then
        return '', ''
    end
    return tr(bonus.name), tr(bonus.text, value or 0)
end

-- automaticExtendTypeText of the official: "Lock Prey: enabled".
-- ASSUMED(15.40): the words of the two states; their texts are not in the resources read
local function describeOption(option)
    if option == PREY_OPTION_TOGGLE_AUTOREROLL then
        return tr('%s: %s', tr('Automatic Bonus Reroll'), tr('enabled'))
    elseif option == PREY_OPTION_TOGGLE_LOCK_PREY then
        return tr('%s: %s', tr('Lock Prey'), tr('enabled'))
    end
    return tr('%s: %s', tr('Automatic Extend Prey'), tr('disabled'))
end

-- tooltip of an active prey in the trackers; "data" as in the slots of this module
function describeActivePrey(data)
    local bonusName, bonusText = describeBonus(data.bonusType, data.bonusValue)
    return tr('Creature: %s\nDuration: %s\nValue: %d/10\nType: %s\n%s\n%s\n\nClick in this window to open the prey ' ..
        'dialog.', data.name, clockText(math.floor(data.timeLeft / 60)), data.bonusGrade or 0, bonusName,
        describeOption(data.option), bonusText)
end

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

    local tooltip = tr('Inactive prey.\n\nUse the prey dialog to activate it. You can open the prey dialog by ' ..
        'clicking in this window.')
    local bonus = data.state == 'active' and BONUS[data.bonusType]
    tracker.creature:setVisible(bonus ~= nil and bonus ~= false)
    tracker.noCreature:setVisible(not bonus)
    if bonus then
        tracker.creatureName:setText(data.name)
        tracker.creature:setOutfit(data.outfit)
        tracker.preyType:setImageSource(IMAGES .. 'prey-bonus-' .. bonus.image .. '-small')
        tracker.time:setPercent(data.timeLeft / DURATION * 100)
        tooltip = describeActivePrey(data)
    else
        tracker.creatureName:setText(tr('Inactive'))
        tracker.time:setPercent(0)
        tracker.preyType:setImageSource('/images/game/prey/official/prey-bonus-none-small')
    end

    for _, element in pairs({ tracker.creatureName, tracker.creature, tracker.preyType, tracker.time }) do
        element:setTooltip(tooltip)
        element.onClick = function()
            show()
        end
    end
end

local function refresh(slot)
    local data = getSlot(slot)
    data.freeAt = os.time() + data.freeTime * 60
    loaded = true
    updateTracker(slot)
    renderSlot(slot)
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
    local data = getSlot(slot)
    data.freeTime = timeLeft or 0
    data.freeAt = os.time() + data.freeTime * 60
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

local function setCosts(bonusCost, pickCost)
    BONUS_COST = bonusCost
    PICK_COST = pickCost
    LOCK_COST = pickCost
end

local function onPreyRerollPrice(price, bonusCost, pickCost)
    rerollPrice = price
    -- old protocols send zero
    setCosts((bonusCost or 0) > 0 and bonusCost or 1, (pickCost or 0) > 0 and pickCost or 5)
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
    getSlot(slot).keptBonus = { type = bonusType, value = bonusValue }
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
    slots[slot] = { state = 'list', races = races, freeTime = freeMinutes(nextFreeReroll), timeLeft = 0,
        keptBonus = keptBonus(slots[slot]) }
    local widget = getSlotWidget(slot)
    if widget then
        child(widget, 'search'):clearText()
    end
    refresh(slot)
end

-- the server refuses an action with a message dialog; without this the click seems to do nothing
local function onServerError(code, message)
    if code == SERVER_MESSAGE and preyWindow and preyWindow:isVisible() then
        -- the generic box of game_resultdialog is skipped for this message
        if modules.game_resultdialog and modules.game_resultdialog.markHandled then
            modules.game_resultdialog.markHandled(message)
        end
        showMessage(tr('Prey'), trServerMessage(message))
    end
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
    -- same arguments as the list selection
    onPreyWildcardSelection = onPreyListSelection,
    onServerError = onServerError
}

-- ---------------------------------------------------------------- module

-- the server only sends the time of the free reroll with the slot data; rounded up,
-- so "Free" is never shown before the server agrees
function updateFreeRerolls()
    for slot = 0, 2 do
        local data = slots[slot]
        if data and data.freeAt then
            local minutes = math.ceil(math.max(0, data.freeAt - os.time()) / 60)
            if minutes ~= data.freeTime then
                data.freeTime = minutes
                renderSlot(slot)
            end
        end
    end
end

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
        title:setText(tr('Prey'))
    end
    local icon = preyTracker:getChildById('miniwindowIcon')
    if icon then
        icon:setImageSource('/images/icons/icon-prey-widget')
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

local function closeNotice()
    if noticeBox then
        noticeBox:destroy()
        noticeBox = nil
    end
end

-- the official checks both before opening the window
local function canOpen()
    if not modules.game_premium.hasReachedMain() then
        closeNotice()
        noticeBox = displayGeneralBox(tr('Prey not available'),
            tr('Characters who have not reached the main continent cannot select a prey.'),
            { { text = tr('Ok'), callback = closeNotice } }, closeNotice, closeNotice)
        return false
    end
    if not loaded then
        modules.game_textmessage.displayStatusMessage(
            tr('Server could not load all required data. Please try again!'))
        return false
    end
    return true
end

local function onLanguageChanged()
    for slot = 0, 2 do
        setupSlotHelp(slot)
    end
    renderAll()
end

function init()
    connect(g_app, { onLanguageChanged = onLanguageChanged })
    connect(g_game, { onGameStart = check, onGameEnd = onGameEnd })
    connect(g_game, events)

    preyWindow = g_ui.displayUI('prey')
    preyWindow:hide()
    for slot = 0, 2 do
        setupSlotHelp(slot)
    end
    createTracker()
    renderAll()
    freeRerollEvent = cycleEvent(updateFreeRerolls, 10000)

    if g_game.isOnline() then
        check()
    end
end

function terminate()
    disconnect(g_app, { onLanguageChanged = onLanguageChanged })
    disconnect(g_game, { onGameStart = check, onGameEnd = onGameEnd })
    disconnect(g_game, events)
    removeEvent(freeRerollEvent)
    freeRerollEvent = nil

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
    closeNotice()
    preyWindow:destroy()
    preyWindow = nil
    preyTracker:destroy()
    preyTracker = nil
end

function check()
    if not preyButton then
        preyButton = modules.game_mainpanel.addToggleButton('preyButton', tr('Prey Dialog'),
            '/images/options/button_preydialog', toggle)
    end
    -- the Prey Tracker button is not created: with the Task Board the trackers belong to game_taskboard
    if preyTrackerButton then
        preyTrackerButton:destroy()
        preyTrackerButton = nil
    end
end

function onGameEnd()
    slots = {}
    rerollPrice = 0
    loaded = false
    setCosts(1, 5)
    if confirmWindow then
        confirmWindow:destroy()
        confirmWindow = nil
    end
    closeNotice()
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
    modules.game_interface.placeMiniWindow(preyTracker)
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
end

function show()
    -- an open question keeps the place of the window
    if confirmWindow then
        confirmWindow:raise()
        confirmWindow:focus()
        return
    end
    if not canOpen() then
        return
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
    if UIDialogStack.bringToFront(preyWindow) then
        return
    end
    if preyWindow:isVisible() then
        return hide()
    end
    show()
end

function showMessage(title, message)
    showBox(title, message, tr('Ok'))
end

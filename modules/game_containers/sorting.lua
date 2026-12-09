-- Sorts one container.
--
-- As the official client, the server is asked with 0x75 (ContainerActionSort: container, criterion
-- 0..7, containers first, nested); it sends the container again in the new order. A server that
-- leaves the container as it was does not know 0x75: then the older request is tried (extended
-- opcode, canary data/scripts/creaturescripts/others/container_sort.lua), and without an answer
-- to it the items are moved from here instead:
--
-- The server puts every moved item in the first slot, so the wanted order is built from
-- its end: the last item is moved first. Moving to "anywhere" (255) of the same container
-- never stacks the item on another one nor drops it into a bag. The server refuses the
-- move when the container is completely full.
--
-- All the moves go out at once, each one with the position the item has after the ones
-- before it. The server disconnects who sends more than 25 packets in a second, so only
-- BURST moves are sent every WINDOW; the rest of the 25 is left for everything else.

local ANYWHERE = 255
local BURST = 18
local WINDOW = 2100       -- ms
local POLL_DELAY = 50     -- how often the answer of the server is looked for
local TIMEOUT = 1500      -- without the expected result, what is missing is sent again
local ATTEMPTS = 3

local sentAt = {}         -- when each of the last moves was sent

local SORT_OPCODE = 224
local ANSWER_TIMEOUT = 1200

-- criterion of 0x75: ascending, descending is the next value (EContainerSortCriteria of client.exe)
local OFFICIAL_CRITERIA = { Name = 0, Weight = 2, Expiry = 4, StackSize = 6 }

local officialSorts       -- nil until the server is seen to sort after 0x75, or not to
local serverSorts         -- nil until the server answers, or does not
local pendingRequest      -- timer of the request waiting for an answer
local job

local function say(text)
    if modules.game_textmessage then
        modules.game_textmessage.displayFailureMessage(text)
    end
end

-- what identifies an item inside a container: equal ones are interchangeable
local function itemKey(item)
    return item:getId() .. ':' .. item:getCountOrSubType() .. ':' .. (item:getTier() or 0)
end

local function readKeys(container)
    local keys = {}
    for _, item in ipairs(container:getItems()) do
        table.insert(keys, itemKey(item))
    end
    return keys
end

local function sameKeys(a, b)
    if #a ~= #b then
        return false
    end
    for index, key in ipairs(a) do
        if key ~= b[index] then
            return false
        end
    end
    return true
end

-- Item has no getName outside the editor build
local function itemName(item)
    local thingType = g_things.getThingType(item:getId(), ThingCategoryItem)
    if not thingType then
        return ''
    end
    local name = thingType:getName() or ''
    if name == '' and thingType:isMarketable() then
        name = thingType:getMarketData().name or ''
    end
    return name:lower()
end

local function stackSize(item)
    local charges = item:getCharges() or 0
    if charges > 0 then
        return charges
    end
    return item:isStackable() and item:getCount() or 1
end

-- value compared for each sorting; names break every tie
local criteria = {
    Name = function() return 0 end,
    Expiry = function(item)
        local duration = item:getDurationTime() or 0
        return duration > 0 and duration or (item:getCharges() or 0)
    end,
    StackSize = stackSize
}

-- the items in the wanted order, as positions of the current one
local function wantedOrder(items, value, descending, containersFirst)
    local entries = {}
    for index, item in ipairs(items) do
        table.insert(entries, {
            index = index,
            value = value(item),
            name = itemName(item),
            container = item:isContainer()
        })
    end

    table.sort(entries, function(a, b)
        if containersFirst and a.container ~= b.container then
            return a.container
        end
        if a.value ~= b.value then
            if descending then
                return a.value > b.value
            end
            return a.value < b.value
        end
        if a.name ~= b.name then
            if descending then
                return a.name > b.name
            end
            return a.name < b.name
        end
        return a.index < b.index
    end)
    return entries
end

-- Which items to move, one after the other: current positions, the first to be sent first.
-- "current" and "wanted" are lists of item keys. The end of the wanted order that already
-- appears, in sequence, in the current one stays where it is; everything before it is moved
-- to the front, from its last to its first. Equal items are told apart here, by position.
function planSorting(current, wanted)
    local kept = {}
    local position = #current
    local moves = 0
    for index = #wanted, 1, -1 do
        while position > 0 and current[position] ~= wanted[index] do
            position = position - 1
        end
        if position == 0 then
            moves = index
            break
        end
        kept[position] = true
        position = position - 1
    end

    local plan = {}
    for index = moves, 1, -1 do
        for candidate, key in ipairs(current) do
            if not kept[candidate] and key == wanted[index] then
                kept[candidate] = true
                table.insert(plan, candidate)
                break
            end
        end
    end
    return plan
end

function stopSorting()
    if job then
        removeEvent(job.event)
        job = nil
    end
end

local function currentContainer()
    local container = g_game.getContainer(job.id)
    if not container or container:getName() ~= job.name or container:getContainerItem():getId() ~= job.itemId then
        return nil
    end
    return container
end

-- the same items, in whatever order
local function sameContents(a, b)
    local left, right = {}, {}
    for index, key in ipairs(a) do
        left[index] = key
    end
    for index, key in ipairs(b) do
        right[index] = key
    end
    table.sort(left)
    table.sort(right)
    return sameKeys(left, right)
end

-- how many moves may be sent now
local function allowance()
    local now = g_clock.millis()
    while sentAt[1] and now - sentAt[1] >= WINDOW do
        table.remove(sentAt, 1)
    end
    return BURST - #sentAt
end

local sendMoves

local function awaitResult(expected, waited)
    job.event = scheduleEvent(function()
        local container = job and currentContainer()
        if not container then
            stopSorting()
            return
        end
        local keys = readKeys(container)
        if sameKeys(keys, expected) then
            job.attempts = 0
            sendMoves()
        elseif waited < TIMEOUT then
            awaitResult(expected, waited + POLL_DELAY)
        elseif not sameContents(keys, job.order) then
            say(tr('The sorting stopped: the container was changed.'))
            stopSorting()
        else
            -- some moves were lost, for example right after using an item
            job.attempts = job.attempts + 1
            if job.attempts >= ATTEMPTS then
                say(tr('The sorting stopped: the container did not change as expected.'))
                stopSorting()
            else
                sendMoves()
            end
        end
    end, POLL_DELAY)
end

sendMoves = function()
    local container = job and currentContainer()
    if not container then
        stopSorting()
        return
    end

    local keys = readKeys(container)
    if not sameContents(keys, job.order) then
        say(tr('The sorting stopped: the container was changed.'))
        stopSorting()
        return
    end

    local plan = planSorting(keys, job.order)
    if #plan == 0 then
        stopSorting()
        return
    end

    local available = allowance()
    if available <= 0 then
        job.event = scheduleEvent(sendMoves, WINDOW - (g_clock.millis() - sentAt[1]) + 10)
        return
    end

    local items = {}
    local tokens = {}
    for position, item in ipairs(container:getItems()) do
        items[position] = { id = item:getId(), count = item:getCount() }
        tokens[position] = position
    end

    local target = container:getSlotPosition(ANYWHERE)
    local sent = 0
    for _, token in ipairs(plan) do
        if sent >= available then
            break
        end
        -- where that item is by then: the ones moved before it went to the top
        local index
        for position, other in ipairs(tokens) do
            if other == token then
                index = position
                break
            end
        end
        -- already first: the server would change nothing
        if index > 1 then
            local entry = items[token]
            -- the container on screen does not have that position yet, so a copy is sent
            local item = Item.create(entry.id)
            item:setPosition(container:getSlotPosition(index - 1))
            table.insert(tokens, 1, table.remove(tokens, index))
            table.insert(keys, 1, table.remove(keys, index))
            table.insert(sentAt, g_clock.millis())
            sent = sent + 1
            g_game.move(item, target, entry.count)
        end
    end

    if sent == 0 then
        stopSorting()
        return
    end
    awaitResult(keys, 0)
end

-- the sorting done from the client, for a server that cannot sort
local function sortByMoving(container, criterion, descending, containersFirst, nested)
    if nested then
        say(tr('Nested containers are not sorted yet.'))
    end
    local value = criteria[criterion]
    if not value then
        say(tr('Sorting by weight is not available: the client does not know the weight of the items.'))
        return
    end
    if not container:isUnlocked() then
        return
    end
    if container:getSize() > container:getCapacity() then
        say(tr('Only containers with a single page can be sorted.'))
        return
    end

    local items = container:getItems()
    local order = {}
    for _, entry in ipairs(wantedOrder(items, value, descending, containersFirst)) do
        table.insert(order, itemKey(items[entry.index]))
    end

    local keys = readKeys(container)
    local plan = planSorting(keys, order)
    if #plan == 0 then
        return
    end
    if #items >= container:getCapacity() and not container:hasPages() then
        say(tr('You need one free slot in this container to sort it.'))
        return
    end

    job = {
        id = container:getId(),
        name = container:getName(),
        itemId = container:getContainerItem():getId(),
        order = order,
        attempts = 0
    }
    sendMoves()
end

local function clearRequest()
    removeEvent(pendingRequest)
    pendingRequest = nil
end

local function onSortAnswer(protocol, opcode, answer)
    serverSorts = true
    clearRequest()
    if answer == 'denied' then
        say(tr('This container cannot be sorted.'))
    end
end

local legacySorting

-- is the container already in the order the criterion asks for (as far as the client can tell)?
local function alreadySorted(container, criterion, descending, containersFirst)
    local value = criteria[criterion]
    if not value then
        return false
    end
    local items = container:getItems()
    for position, entry in ipairs(wantedOrder(items, value, descending, containersFirst)) do
        if itemKey(items[entry.index]) ~= itemKey(items[position]) then
            return false
        end
    end
    return true
end

--- sorts the container by "Name", "Weight", "Expiry" or "StackSize"
function startSorting(container, criterion, descending, containersFirst, nested)
    stopSorting()
    clearRequest()

    if officialSorts == false then
        legacySorting(container, criterion, descending, containersFirst, nested)
        return
    end

    local before = readKeys(container)
    g_game.sortContainer(container, OFFICIAL_CRITERIA[criterion] + (descending and 1 or 0), containersFirst, nested)
    if officialSorts then
        return
    end

    -- the first request finds out whether the server sorts
    local id = container:getId()
    pendingRequest = scheduleEvent(function()
        pendingRequest = nil
        local current = g_game.getContainer(id)
        if not current then
            return
        end
        if not sameKeys(readKeys(current), before) then
            officialSorts = true
            return
        end
        -- unchanged: nothing to do, or the server ignores 0x75
        if alreadySorted(current, criterion, descending, containersFirst) then
            return
        end
        officialSorts = false
        legacySorting(current, criterion, descending, containersFirst, nested)
    end, ANSWER_TIMEOUT)
end

legacySorting = function(container, criterion, descending, containersFirst, nested)
    local protocol = g_game.getProtocolGame()
    if serverSorts == false or not protocol then
        sortByMoving(container, criterion, descending, containersFirst, nested)
        return
    end

    local flag = function(value) return value and 1 or 0 end
    protocol:sendExtendedOpcode(SORT_OPCODE, string.format('%d:%s:%d:%d:%d', container:getId(), criterion:lower(),
        flag(descending), flag(containersFirst), flag(nested)))
    if serverSorts then
        return
    end

    -- the first request finds out whether the server answers
    local id = container:getId()
    pendingRequest = scheduleEvent(function()
        pendingRequest = nil
        serverSorts = false
        local current = g_game.getContainer(id)
        if current then
            sortByMoving(current, criterion, descending, containersFirst, nested)
        end
    end, ANSWER_TIMEOUT)
end

local function forgetServer()
    stopSorting()
    clearRequest()
    officialSorts = nil
    serverSorts = nil
    sentAt = {}
end

function initSorting()
    ProtocolGame.registerExtendedOpcode(SORT_OPCODE, onSortAnswer)
    connect(g_game, { onGameStart = forgetServer, onGameEnd = forgetServer })
end

function terminateSorting()
    forgetServer()
    disconnect(g_game, { onGameStart = forgetServer, onGameEnd = forgetServer })
    ProtocolGame.unregisterExtendedOpcode(SORT_OPCODE)
end

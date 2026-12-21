-- The beginner tutorial, played before the first login of a character created with "Play Tutorial: Yes".
-- The official client carries a recorded game session (tutorial-sessiondump) and a script (.hints) that stops it at each
-- lesson until the player does what the green hint asks (TTutorialSessiondumpGameSession). Here the recording comes
-- converted to packets (assets/tutorial-session.bin, made by tools/gen_tutorial_record.py) and STEPS is the script.
-- No server takes part: the packets go straight to the parser and nothing the player does leaves the client.

local DATA_FILE = "/game_tutorial/assets/tutorial-session.bin"
local RECORD_NAME = "tutorial-session.txt"
local DAY_MS = 24 * 60 * 60 * 1000
local TICK_MS = 50
local WORLD_AWAITS_MS = 199    -- SHOW_TUTORIAL_HINT 14
local END_MS = 1500            -- time to see the last floor before the login
local TARGET_WAIT_MS = 2500    -- after it, a step whose target is not on the screen is done by clicking on the hint
local HINT_OFFSET, HINT_OFFSET_MARKER = 15, 25
local OPCODE_LOGIN, OPCODE_ENTER_GAME, OPCODE_STATS = 23, 15, 160
local INVENTORY, FIRST_CONTAINER = 65535, 64
local ICE_STRIKE_ICON = 31

local OUTFITS = { -- the "outfit" of the script, by sex
    male = { type = 129, head = 115, body = 113, legs = 39, feet = 115, addons = 0 },
    female = { type = 137, head = 115, body = 113, legs = 39, feet = 115, addons = 0 }
}

-- time: where the recording stops. Targets: tile, creature, slot (inventory), container + index, button (action bar 1),
-- word (NPC conversation). move: item dragged from "from" to "to". second: target of the second click.
local STEPS = {
    { time = 750, tile = { x = 32518, y = 32510, z = 6 }, anchor = "topCenter", clear = true,
      text = "Left-click on chest<br>to open it" },
    { time = 2049, move = true, from = { container = 0, index = 1 }, to = { slot = 6 }, anchor = "topCenter",
      text = "Equip weapon" },
    { time = 2399, slot = 3, anchor = "topRight", text = "Left-click on backpack<br>to open it" },
    { time = 2699, move = true, from = { container = 0, index = 0 }, to = { container = 1 }, anchor = "topCenter",
      text = "Put health potion<br>into backpack" },
    { time = 3099, tile = { x = 32523, y = 32507, z = 6 }, anchor = "bottomCenter", clear = true,
      text = "Left-click to<br>walk down the stairs" },
    { time = 5599, creature = 1073769963, anchor = "bottomCenter", clear = true,
      text = "Left-click on enemy<br>to attack", battleText = "Left-click here<br>on an enemy's name<br>to attack" },
    { time = 10649, button = 3, anchor = "topLeft",
      text = "Left-click here<br>on the action bar button<br>to cast an attack spell" },
    { time = 15699, button = 1, anchor = "topLeft",
      text = "Left-click here<br>on the action bar button<br>to drink a health potion" },
    { time = 20699, tile = { x = 32520, y = 32508, z = 7 }, anchor = "topCenter",
      text = "Left-click on corpses<br>to loot them" },
    { time = 21000, move = true, from = { container = 0, index = 0 }, to = { container = 1 }, anchor = "bottomCenter",
      text = "Put loot into backpack" },
    { time = 21149, tile = { x = 32521, y = 32512, z = 7 }, anchor = "bottomCenter",
      text = "Left-click here<br>to leave the house" },
    { time = 22449, creature = 1073742646, anchor = "bottomCenter",
      text = "Left-click on NPCs to talk", battleText = "Left-click here<br>on an NPC's name<br>to talk" },
    { time = 23549, word = "yes", anchor = "bottomLeft", text = "Left-click on the keyword<br>to answer the NPC" },
    { time = 24649, word = "farewell", anchor = "bottomLeft", text = "Left-click on the keyword<br>to answer the NPC" },
    { time = 24699, tile = { x = 32527, y = 32509, z = 7 }, anchor = "bottomCenter",
      text = "Left-click to<br>climb down into the hole" },
    { time = 29199, slot = 10, anchor = "topRight", text = "Left-click on<br>the torch to light it" },
    { time = 29699, container = 1, index = 0, second = { tile = { x = 32533, y = 32499, z = 8 } }, anchor = "leftBottom",
      text = "First left-click on rope<br>and then on ropespot to climb<br>Hint: ropespots are shown as<br>yellow dots on the minimap" }
}
TutorialController.SESSION_STEPS = STEPS

local session -- { packets, next, clock, last, step, widgets, ... } while the tutorial runs

local function root()
    return g_ui.getRootWidget()
end

-- --------------------------------------------------------------------- recording

local function u16(data, i)
    local a, b = data:byte(i, i + 1)
    return a + b * 256
end

-- { { time, bytes }, ... }, or nil when the file is missing or cut
function TutorialController.readRecording()
    if not g_resources.fileExists(DATA_FILE) then
        return nil
    end
    local data = g_resources.readFileContents(DATA_FILE)
    local packets, i = {}, 1
    while i + 5 <= #data do
        local size = u16(data, i + 4)
        if i + 5 + size > #data then
            return nil
        end
        packets[#packets + 1] = { u16(data, i) + u16(data, i + 2) * 65536, data:sub(i + 6, i + 5 + size) }
        i = i + 6 + size
    end
    return #packets > 0 and packets or nil
end

function TutorialController:canPlaySession()
    return g_resources.fileExists(DATA_FILE)
end

function TutorialController:isSessionActive()
    return session ~= nil
end

function TutorialController:getSession()
    return session
end

local function toHex(bytes)
    return (bytes:gsub(".", function(c) return ("%02X"):format(c:byte()) end))
end

-- The session needs a game that is on: a record with the login packet and the start of the game does it, and an entry
-- a day away keeps it on (the player of records disconnects after the last one). The first stats go along, so the
-- windows do not open with an empty character.
local function writeRecord(packets)
    local first = {}
    for _, packet in ipairs(packets) do
        local opcode = packet[2]:byte()
        first[opcode] = first[opcode] or packet[2]
    end
    local login, stats = first[OPCODE_LOGIN], first[OPCODE_STATS]
    local file = login and stats and io.open("records/" .. RECORD_NAME, "w")
    if not file then
        return false
    end
    file:write("< 50 00", toHex(login .. stats), "0F\n< ", DAY_MS, " 1D\n")
    file:close()
    return true
end

-- --------------------------------------------------------------------- targets

local function visible(widget)
    if not widget or widget:isDestroyed() or not widget:isVisible() then
        return nil
    end
    local rect = widget:getRect()
    return rect.width > 0 and rect.height > 0 and rect or nil
end

local function battleRow(id)
    local battle = modules.game_battle
    for _, instance in pairs(battle and battle.getBattleListInstances() or {}) do
        local button = instance.battleButtons[id]
        if visible(button) and visible(instance.panel) then
            return button
        end
    end
end

local function mapRect(position)
    local rect = modules.game_interface.getMapPanel():getTileRect(position)
    return rect and rect.width > 0 and rect or nil
end

-- the row of buttons of the lesson: over the first action bar, or over the map when the bar is hidden
local function actionButton(index)
    local widget = session.actionButtons[index]
    local bar = root():recursiveGetChildById("1." .. index)
    local rect = visible(bar)
    if not rect then
        local map = modules.game_interface.getMapPanel():getRect()
        rect = { x = map.x + math.floor(map.width / 2) + (index - 2) * 38 - 17, y = map.y + map.height - 50,
                 width = 34, height = 34 }
    end
    widget:setRect(rect)
    widget:raise()
    return rect
end

-- the line of the conversation with the keyword; the keyword itself is what gets clicked
local function wordLine(word)
    local dialog = modules.game_npctrade and modules.game_npctrade.controllerNpcTrader
    local buffer = dialog and dialog.ui and dialog:findWidget("#consoleBuffer")
    if not visible(buffer) then
        return nil
    end
    for i = buffer:getChildCount(), 1, -1 do
        local line = buffer:getChildByIndex(i)
        if line:getText():lower():find(word, 1, true) then
            return visible(line)
        end
    end
end

-- rect of a target, or nil while it is not on the screen
local function rectOf(target)
    if target.tile then
        return mapRect(target.tile)
    elseif target.creature then
        local creature = g_map.getCreatureById(target.creature)
        return creature and mapRect(creature:getPosition())
    elseif target.slot then
        return visible(modules.game_inventory.getSlotWidget(target.slot))
    elseif target.container then
        local container = g_game.getContainer(target.container)
        local panel = container and container.itemsPanel
        if not panel or not visible(panel) then
            return nil
        end
        return visible(target.index and panel:getChildById("item" .. target.index) or panel)
    elseif target.button then
        return actionButton(target.button)
    elseif target.word then
        return wordLine(target.word)
    end
end

-- --------------------------------------------------------------------- hints of a step

local function create(style, parent)
    local widget = g_ui.createWidget(style, parent or root())
    session.widgets[#session.widgets + 1] = widget
    return widget
end

local function clearStep()
    for _, widget in ipairs(session.widgets) do
        if not widget:isDestroyed() then
            widget:destroy()
        end
    end
    session.widgets = {}
    session.step = nil
    TutorialController:removeAllTutorialMarkers()
    if session.targetCursor then
        g_mouse.popCursor("target")
        session.targetCursor = false
    end
end

-- keeps the box beside the target and inside the window: without room above or below it goes to the other side
local function placeBox(box, rect, anchor, offset)
    local size, limits = box:getSize(), root():getRect()
    if anchor:find("^top") and rect.y - offset - size.height < 0 then
        anchor = anchor:gsub("^top", "bottom")
    elseif anchor:find("^bottom") and rect.y + rect.height + offset + size.height > limits.height then
        anchor = anchor:gsub("^bottom", "top")
    end
    local position = TutorialController.hintBoxPosition(rect, size, anchor, offset)
    box:setPosition({ x = math.max(0, math.min(position.x, limits.width - size.width)),
                      y = math.max(0, math.min(position.y, limits.height - size.height)) })
end

local function createHint(text)
    local box = create("TutorialHintBox")
    TutorialController.fillHintBox(box, "Hint", text)
    return box
end

-- one green hint at a target: frame, box and the area that takes the click
local function createSpot(target, text, anchor, onClick, border)
    local spot = { target = target, anchor = anchor, border = border }
    spot.area = create(onClick and "TutorialClickArea" or "TutorialSpot")
    if border then
        spot.marker = create("TibiaTutorialMarker")
        spot.marker:setTarget(spot.area)
    end
    spot.box = text and createHint(text)
    spot.area.onClick = onClick
    return spot
end

local function completeStep()
    local step = session.step
    if not step then
        return
    end
    clearStep()
    session.index = session.index + 1
    if step.data.clear then
        modules.game_textmessage.clearOldestMessage()
    end
end

local function placeSpots(step)
    for _, spot in ipairs(step.spots) do
        local rect = rectOf(spot.target)
        if not rect then
            return false
        end
        spot.area:setRect(rect)
        spot.area:raise()
        if spot.box then
            placeBox(spot.box, rect, spot.anchor, spot.border and HINT_OFFSET_MARKER or HINT_OFFSET)
            spot.box:raise()
        end
    end
    return true
end

-- the target is not on the screen (window closed, panel hidden): the hint in the middle of the map takes the click
local function useFallback()
    local step = session.step
    local text = step.data.text
    clearStep()
    session.step = { data = step.data, spots = {}, fallback = true }
    local filter = create("TutorialMouseFilter")
    filter:setRect(root():getRect())
    local box = createHint(text)
    placeBox(box, modules.game_interface.getMapPanel():getRect(), "center", 0)
    local area = create("TutorialClickArea")
    area:setRect(box:getRect())
    area.onClick = completeStep
    session.skipButton:raise()
end

local function startStep(data)
    local step = { data = data, spots = {}, started = g_clock.millis() }
    session.step = step
    local filter = create("TutorialMouseFilter")
    -- an item is dragged between windows, and a keyword is clicked in the conversation: only the map is closed then
    step.filterArea = (data.move or data.word) and modules.game_interface.getMapPanel() or root()
    step.filter = filter
    local function add(...)
        step.spots[#step.spots + 1] = createSpot(...)
    end
    if data.move then
        add(data.from, nil, nil, nil, true)
        add(data.to, data.text, data.anchor, nil, true)
        step.trail = "draganddrop"
    elseif data.second then
        add(data, data.text, data.anchor, function()
            session.step.secondClick = true
            session.targetCursor = g_mouse.pushCursor("target") ~= false
        end, true)
        add(data.second, nil, nil, function()
            if session.step.secondClick then
                completeStep()
            end
        end, true)
        step.trail = "multiuse"
    elseif data.word then
        add(data, data.text, data.anchor, nil, true)
    else
        add(data, data.text, data.anchor, completeStep, not data.tile and not data.creature)
        local row = data.creature and battleRow(data.creature)
        if row then
            local spot = createSpot(data, data.battleText, data.anchor, completeStep, true)
            step.battle = { spot = spot, row = row }
        end
    end
end

local function updateStep()
    local step = session.step
    if step.fallback then
        return
    end
    step.filter:setRect(step.filterArea:getRect())
    if not placeSpots(step) then
        if g_clock.millis() - step.started > TARGET_WAIT_MS then
            useFallback()
        end
        return
    end
    if step.battle then
        local spot, rect = step.battle.spot, visible(step.battle.row)
        if rect then
            spot.area:setRect(rect)
            spot.area:raise()
            placeBox(spot.box, rect, spot.anchor, HINT_OFFSET_MARKER)
            spot.box:raise()
        end
    end
    if step.trail and not step.trailStarted then
        step.trailStarted = true
        TutorialController:addMouseTrailHint(step.spots[1].area, step.spots[2].area, step.trail)
    end
    session.skipButton:raise()
end

-- --------------------------------------------------------------------- what the player does

-- position the client gives to an item of a target
local function matches(target, position)
    if position.x ~= INVENTORY then
        return false
    elseif target.slot then
        return position.y == target.slot
    end
    return position.y == FIRST_CONTAINER + target.container and (not target.index or position.z == target.index)
end

function TutorialController:onSessionMove(from, to)
    local data = session and session.step and session.step.data
    if data and data.move and matches(data.from, from) and matches(data.to, to) then
        completeStep()
    end
end

function TutorialController:onSessionTalk(text)
    local data = session and session.step and session.step.data
    if data and data.word and text:trim():lower() == data.word then
        completeStep()
    end
end

-- the engine sends nothing in a session without connection, so the two actions are taken here
local function hookActions()
    local move, talkPrivate = g_game.move, g_game.talkPrivate
    session.restoreActions = function()
        g_game.move, g_game.talkPrivate = move, talkPrivate
    end
    g_game.move = function(thing, position)
        TutorialController:onSessionMove(thing:getPosition(), position)
    end
    g_game.talkPrivate = function(_, _, message)
        TutorialController:onSessionTalk(message)
    end
end

-- --------------------------------------------------------------------- playing

local function dress()
    local player = g_game.getLocalPlayer()
    local outfit = player:getOutfit()
    if outfit.type ~= 0 and outfit.type ~= session.outfit.type then
        for key, value in pairs(session.outfit) do
            outfit[key] = value
        end
        player:setOutfit(outfit)
    end
end

local function feed(limit)
    local protocol = g_game.getProtocolGame()
    while session and session.next <= #session.packets do
        local packet = session.packets[session.next]
        if packet[1] > limit then
            return
        end
        session.next = session.next + 1
        local opcode = packet[2]:byte()
        if opcode ~= OPCODE_LOGIN and opcode ~= OPCODE_ENTER_GAME then
            protocol:parseTestBuffer(packet[2])
        end
        dress()
    end
end

local function tick()
    if not session or not g_game.isOnline() then
        return
    end
    if not session.actionButtons then
        local potion, spell = g_ui.createWidget("TutorialActionButton", root()), g_ui.createWidget("TutorialActionButton", root())
        potion:getChildById("item"):setItemId(7876)
        spell:getChildById("item"):hide()
        spell:setImageSource(SpelllistSettings["Default"].iconFile)
        spell:setImageClip(Spells.getImageClip(ICE_STRIKE_ICON, "Default"))
        session.actionButtons = { [1] = potion, [3] = spell }
        session.skipButton = g_ui.createWidget("TutorialSkipButton", modules.game_interface.getMapPanel())
        session.skipButton.onClick = function() TutorialController:finishSession(true) end
        session.last = g_clock.millis()
    end

    local now = g_clock.millis()
    local elapsed = now - session.last
    session.last = now
    local interface = modules.game_interface
    if root():getChildById("worldAwaitsWindow") or interface.exitWindow or interface.logoutWindow then
        return -- the recording waits for the window to be closed
    end
    if session.step then
        updateStep()
        return
    end

    local step = STEPS[session.index]
    local clock = session.clock + elapsed
    if not session.greeted and clock >= WORLD_AWAITS_MS then
        session.greeted = true
        session.clock = WORLD_AWAITS_MS
        feed(session.clock)
        TutorialController:onTutorialHint(14)
        return
    end
    session.clock = step and math.min(clock, step.time) or clock
    feed(session.clock)
    if not session then
        return
    end
    if step and session.clock >= step.time then
        startStep(step)
        updateStep()
    elseif not step and session.next > #session.packets and session.clock > session.packets[#session.packets][1] + END_MS then
        TutorialController:finishSession(true)
    end
end

local function destroyWidgets()
    clearStep()
    for _, widget in pairs(session.actionButtons or {}) do
        widget:destroy()
    end
    if session.skipButton and not session.skipButton:isDestroyed() then
        session.skipButton:destroy()
    end
end

-- the game is over: by finishSession, or because the player left it (logout)
local function onSessionGameEnd()
    if not session then
        return
    end
    local ended = session
    removeEvent(ended.event)
    destroyWidgets()
    ended.restoreActions()
    disconnect(g_game, { onGameEnd = onSessionGameEnd })
    closeHintWindows()
    -- the other modules still have to see that this game was the tutorial (the minimap is not saved)
    addEvent(function()
        session = nil
        if ended.onEnd then
            ended.onEnd(ended.completed == true)
        end
    end)
end

-- options: { female, onEnd(completed) }; false when it cannot be played
function TutorialController:startSession(options)
    if session or g_game.isOnline() then
        return false
    end
    local packets = TutorialController.readRecording()
    if not packets or not writeRecord(packets) then
        g_logger.warning("[game_tutorial] the tutorial recording cannot be played")
        return false
    end
    session = { packets = packets, next = 1, clock = 0, last = g_clock.millis(), index = 1, widgets = {},
                outfit = options.female and OUTFITS.female or OUTFITS.male, onEnd = options.onEnd }
    hookActions()
    connect(g_game, { onGameEnd = onSessionGameEnd })
    g_game.playRecord(RECORD_NAME)
    os.remove("records/" .. RECORD_NAME)
    session.event = cycleEvent(tick, TICK_MS)
    return true
end

function TutorialController:finishSession(completed)
    if session then
        session.completed = completed
        g_game.forceLogout()
    end
end

function isSessionActive()
    return session ~= nil
end

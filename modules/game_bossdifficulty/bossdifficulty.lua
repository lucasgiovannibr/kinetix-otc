-- Boss Difficulty System (Summer Update 2026): window to choose the difficulty of a boss fight.
-- The server opens it when the leader pulls the lever of a boss (packet 0x2F) and the client answers with 0xC2.
-- Layout and meaning read from client.exe 15.40 (docs/funcionalidades/boss-difficulty/sistema.md): parser 14065e240, translator
-- 1402e7050 (protobuf -> TBossDifficultySelectionDialogData) and the dialog controller 140146cf0/140343960.
-- Type 0: u32 selection id (sent back in every 0xC2), bool (0 = this player is the leader), u16 race id,
-- u16 lowestDifficulty, u16 highestDifficultyOfGroup, u16 personalHighestDifficulty, u32 bad luck bonus x1000, 5 strings.
-- The five strings are the names of the players on the lever fields: BossDifficultySelectionDialog.qml (15.40)
-- shows controller.playerNames[0..4] in the pill labels around the start button.

bossDifficultyController = Controller:new()

local OPCODE_WINDOW = 0x2F
local OPCODE_ACTION = 0xC2
local OPCODE_COOLDOWN = 229 -- extended opcode (EXTENSION of our server): cooldown mask, apart from the official 0x2F

local WINDOW_FULL = 0
local WINDOW_CLOSE = 1 -- official: the translator closes the dialog on type 1 (no payload)
local WINDOW_UPDATE = 2

-- 0xC2 actions of the official controller: Start Fight (leader only) sends 0 with the level, Cancel sends 1 (any
-- player), changing the level sends 2 with the level (leader, after a short timer). 3 is never sent.
local ACTION_START = 0
local ACTION_CANCEL = 1
local ACTION_SELECT = 2

local PITY_SCALE = 1000 -- the official client divides the u32 by 1000.0

-- plate (player1..player5, left to right) that shows each string of the packet, from BossDifficultySelectionDialog.qml:
-- playerNames[0] bottom centre, [1] upper left, [2] upper right, [3] lower left, [4] lower right.
local PLATE_OF_STRING = { 3, 1, 5, 2, 4 }

-- GridLayout columnSpacing between the labels and the values of the left panel
local VALUE_SPACING = 30

-- the bitmap font makes the text 2 px higher than its lines of 13 px
local TEXT_EXTRA_HEIGHT = 2

local FLAME_FRAMES = 9 -- animation-fire-bowl.png (288x48): 9 frames of 32x48
local FLAME_INTERVAL = 100
local FLAME_RIGHT_START = 6 -- the right bowl starts at this frame, so the two flames do not move together

local ICON_CON = '/game_bossdifficulty/images/bds_con_icon'
local ICON_PRO = '/game_bossdifficulty/images/bds_pro_icon'

local window
local state -- { selectionId, bossId, leader, minLevel, groupCap, personalCap, pity, players, bossName, level, effects, rewards }
local updating = false

-- ---------------------------------------------------------------- sending

local function sendAction(action, level)
    local protocol = g_game.getProtocolGame()
    if not protocol or not state then
        return
    end
    local msg = OutputMessage.create()
    msg:addU8(OPCODE_ACTION)
    msg:addU32(state.selectionId)
    msg:addU8(action)
    if action == ACTION_START or action == ACTION_SELECT then
        msg:addU16(level or state.level)
    end
    protocol:send(msg)
end

-- ---------------------------------------------------------------- drawing

local function fillList(list, lines, icon)
    list:destroyChildren()
    for _, line in ipairs(lines) do
        local widget = g_ui.createWidget('BossDifficultyLine', list)
        widget.icon:setImageSource(icon)
        widget.text:setText(line)
        widget:setHeight(widget.text:getHeight() - TEXT_EXTRA_HEIGHT)
    end
end

-- the TibiaSpinBox keeps the limits and enables its four buttons; the value set here does not go to the server
local function setLevelText(value)
    local spin = window.content.level
    updating = true
    spin:setMinimum(state.minLevel)
    spin:setMaximum(state.groupCap)
    spin:setValue(value, true)
    spin:setText(tostring(value))
    updating = false
end

local function flameSteps(first)
    local steps = {}
    for i = 0, FLAME_FRAMES - 1 do
        steps[#steps + 1] = { (first + i) % FLAME_FRAMES, FLAME_INTERVAL }
    end
    return steps
end

local function stopAnimations()
    window.content.flameLeft:stop()
    window.content.flameRight:stop()
    window.dragon:stop()
end

local function startAnimations()
    window.content.flameLeft:play(flameSteps(0), { loop = true })
    window.content.flameRight:play(flameSteps(FLAME_RIGHT_START), { loop = true })
    window.dragon:play(DialogDragonSteps, { loop = true })
end

-- second column of the values: after the widest label
local function placeValues(content)
    local width = 0
    for _, id in ipairs({ 'groupLabel', 'personalLabel', 'bonusLabel' }) do
        width = math.max(width, content[id]:getMarginLeft() + content[id]:getWidth())
    end
    for _, id in ipairs({ 'groupValue', 'personalValue', 'bonusValue' }) do
        content[id]:setMarginLeft(width + VALUE_SPACING)
    end
end

local function drawBoss(content)
    local raceData = state.bossId and g_things.getRaceData and g_things.getRaceData(state.bossId)
    local name = ''
    if raceData and raceData.name and raceData.name ~= '' then
        name = raceData.name:capitalizeWords()
        if raceData.outfit then
            content.creature:setOutfit(raceData.outfit)
            local creature = content.creature:getCreature()
            if creature and creature.setStaticWalking then
                creature:setStaticWalking(1000)
            end
        end
    end
    state.bossName = name
    content.bossBox:setText(name)
end

local function draw()
    if not window or not state then
        return
    end
    local content = window.content
    drawBoss(content)
    content.groupValue:setText(tostring(state.groupCap))
    content.personalValue:setText(tostring(state.personalCap))
    content.bonusValue:setText(string.format('%g%%', math.floor(state.pity / PITY_SCALE * 100 + 0.5) / 100)) -- two decimals at most
    placeValues(content)
    setLevelText(state.level)

    local editable = state.leader
    -- the official client shows "Selected Difficulty:" to the four players who are not the leader
    -- (boss_difficulty_selection_difficulty_selection_passive in client.en.qm 15.40)
    content.selectLabel:setText(editable and tr('Select Difficulty:') or tr('Selected Difficulty:'))
    content.level:setVisible(editable)
    content.levelText:setVisible(not editable)
    content.levelText:setText(tostring(state.level))

    local cooldownNames = {}
    for i = 1, 5 do
        local plate = content['player' .. PLATE_OF_STRING[i]]
        local name = state.players[i] or ''
        local cooldown = name ~= '' and state.cooldown[i] == true
        if cooldown then
            cooldownNames[#cooldownNames + 1] = name
        end
        plate:setText(name)
        plate:setEnabled(not cooldown)
    end
    state.blocked = #cooldownNames > 0
    local start = content.startButton
    start:setEnabled(editable and not state.blocked)
    if state.blocked then
        start:setTooltip(tr('The fight cannot start: %s must wait before facing this boss again.', table.concat(cooldownNames, ', ')))
    else
        start:removeTooltip()
    end

    fillList(content.effectsList, state.effects, ICON_CON)
    fillList(content.rewardsList, state.rewards, ICON_PRO)
end

local function showWindow()
    window:show()
    window:raise()
    window:focus()
    startAnimations()
end

local function hideWindow()
    if window then
        stopAnimations()
        window:hide()
    end
end

-- ---------------------------------------------------------------- user input

-- a value above the limit snaps back to the highest allowed one, as in the official window
local function changeLevel(value)
    if not state or not state.leader then
        return
    end
    value = math.max(state.minLevel, math.min(state.groupCap, value))
    if value ~= state.level then
        state.level = value
        sendAction(ACTION_SELECT, value) -- the answer of the server brings the texts of the new level
    end
end

-- buttons, mouse wheel and typing of the spin box (it already keeps the value inside the limits)
local function onLevelValueChange(_, value)
    if updating then
        return
    end
    changeLevel(value)
end

function bossDifficultyController:requestClose()
    if state then
        sendAction(ACTION_CANCEL) -- the official Cancel does not check for the leader
    end
    hideWindow()
end

function bossDifficultyController:start()
    if state and state.leader and not state.blocked then
        sendAction(ACTION_START, state.level)
    end
end

-- ---------------------------------------------------------------- packet

local function readLines(msg)
    local lines = {}
    for _ = 1, msg:getU8() do
        lines[#lines + 1] = msg:getString()
    end
    return lines
end

local function onWindowPacket(_, msg)
    local kind = msg:getU8()
    if kind == WINDOW_CLOSE then
        hideWindow()
        state = nil
        return true
    end
    if kind ~= WINDOW_FULL and kind ~= WINDOW_UPDATE then
        return true
    end
    local data = state
    if kind == WINDOW_FULL then
        data = {
            selectionId = msg:getU32(),
            leader = msg:getU8() == 0, -- the official translator sets isActiveUser = (bool == 0)
            bossId = msg:getU16(),
            minLevel = msg:getU16(),
            groupCap = msg:getU16(),
            personalCap = msg:getU16(),
            pity = msg:getU32(),
            players = {}
        }
        for i = 1, 5 do
            data.players[i] = msg:getString()
        end
    elseif not data then
        -- an update with no open window: read it to keep the stream in step and ignore it
        data = {}
    end
    data.level = msg:getU16()
    data.effects = readLines(msg)
    data.rewards = readLines(msg)
    if kind == WINDOW_FULL then
        data.cooldown = {} -- filled by the extended opcode that follows the window
    end
    if not window or kind == WINDOW_UPDATE and not state then
        return true
    end
    state = data
    draw()
    if kind == WINDOW_FULL then
        showWindow()
    end
    return true
end

local function setCooldownMask(mask)
    if not state then
        return
    end
    state.cooldown = {}
    for i = 1, 5 do
        state.cooldown[i] = (math.floor(mask / 2 ^ (i - 1)) % 2) == 1
    end
    draw()
end

local function onCooldownOpcode(_, _, buffer)
    setCooldownMask(tonumber(buffer) or 0)
end

-- ---------------------------------------------------------------- lifecycle

function bossDifficultyController:onInit()
    bossDifficultyController:loadUI('bossdifficulty')
    window = bossDifficultyController.ui
    if not window then
        g_logger.error('[game_bossdifficulty] failed to load bossdifficulty.otui')
        return
    end
    window:hide()
    local content = window.content
    stopAnimations() -- they only run while the window is open
    content.creature:setSharpScaling(true) -- smoothTextureFiltering: false
    content.level.onValueChange = onLevelValueChange
    content.startButton.onClick = function() bossDifficultyController:start() end
    content.cancelButton.onClick = function() bossDifficultyController:requestClose() end
    ProtocolGame.unregisterOpcode(OPCODE_WINDOW)
    ProtocolGame.registerOpcode(OPCODE_WINDOW, onWindowPacket)
    pcall(ProtocolGame.unregisterExtendedOpcode, OPCODE_COOLDOWN)
    ProtocolGame.registerExtendedOpcode(OPCODE_COOLDOWN, onCooldownOpcode)
end

function bossDifficultyController:onGameEnd()
    state = nil
    hideWindow()
end

function bossDifficultyController:onTerminate()
    ProtocolGame.unregisterOpcode(OPCODE_WINDOW)
    pcall(ProtocolGame.unregisterExtendedOpcode, OPCODE_COOLDOWN)
    window = nil
    state = nil
end

-- "Customise Podium" of a creature (Podium of Tenacity: bestiary, Podium of Vigour: bosstiary), as
-- ConfigureCreaturePodiumDialog.qml and BossOutfitSelection.qml of the official client 15.40.
-- The menu option "Customise Podium" sends 0x86; for these podiums the server answers 0xC2 CONFIGURECREATUREPODIUM,
-- 15.40 (client.exe): visual of the podium, u16 chosen race, bool boss list, u16 n x (u16 race [+ string16 name +
-- visual when boss]), position, u16 item, u8 stackpos, bool podium visible, bool creature visible, u8 direction.
-- The engine gives it to g_game.onConfigureCreaturePodium(outfit, raceId, isBoss, list, pos, itemId, stackpos,
-- podiumVisible, creatureVisible, direction), each entry of the list { raceId, name, outfit } (name and outfit only
-- for bosses). Ok sends 0x9F SETCREATUREPODIUMCONFIGURATION, 15.40 (client.exe): u32 race, position, u16 item,
-- u8 stackpos, u8 direction, bool podium visible, bool creature visible
-- (g_game.setCreaturePodium(raceId, pos, itemId, stackpos, direction, podiumVisible, creatureVisible)).

local SETTING_SHOW_FLOOR = 'creaturePodiumShowFloor'

local window = nil
-- ASSUMED(15.40): the u16 +0x38 of the 0xC2 is the chosen race (currentRaceID: controller.chosenRace of the QML); the
-- bytes do not name it and the Canary sends 0. It goes back as the race of the 0x9F.
local state = nil -- { raceId, isBoss, entries, pos, itemId, stackpos, direction }

local function get(id)
    return window and window:recursiveGetChildById(id)
end

local function check(frameId)
    local frame = get(frameId)
    return frame and frame.check
end

-- the look of an entry: a creature outfit, or an item shown as the creature (looktype 0)
local function hasLook(outfit)
    return outfit ~= nil and ((outfit.type or 0) > 0 or (outfit.auxType or 0) > 0)
end

local function selectedEntry()
    if not state then
        return nil
    end
    for _, entry in ipairs(state.entries) do
        if entry.raceId == state.raceId then
            return entry
        end
    end
    return nil
end

--------------------------------------------------------------------------- entries

-- an entry of the bestiary list brings only the race; its name and look come from the static data of the client
local function toEntry(raw, isBoss)
    local raceId = raw.raceId or raw[1] or 0
    local name = raw.name or raw[2]
    local outfit = raw.outfit or raw[3]
    if not isBoss or not name or name == '' or not hasLook(outfit) then
        local raceData = g_things.getRaceData and g_things.getRaceData(raceId)
        if raceData and raceData.raceId ~= 0 then
            if not name or name == '' then
                name = raceData.name
            end
            -- a bestiary entry arrives with the default Outfit of the engine ({ type = 0, ... }), not nil
            if not hasLook(outfit) then
                outfit = raceData.outfit
            end
        end
    end
    name = name or ''
    if name ~= '' then
        name = name:capitalizeWords()
    end
    return { raceId = raceId, name = name, outfit = outfit }
end

-- the values of the event: positional in the order of 0xC2 or one table with the same names
local function toState(first, ...)
    local v = { first, ... }
    local d
    if type(first) == 'table' and first.itemId ~= nil then
        d = first
    else
        d = {
            outfit = v[1], raceId = v[2], isBoss = v[3], list = v[4], pos = v[5], itemId = v[6], stackpos = v[7],
            podiumVisible = v[8], creatureVisible = v[9], direction = v[10]
        }
    end
    local isBoss = d.isBoss == true or d.isBoss == 1
    local entries = {}
    for _, raw in ipairs(d.list or d.entries or {}) do
        entries[#entries + 1] = toEntry(raw, isBoss)
    end
    return {
        outfit = d.outfit,
        raceId = d.raceId or d.chosenRace or 0, -- ASSUMED(15.40): u16 +0x38 is the chosen race
        isBoss = isBoss,
        entries = entries,
        pos = d.pos or d.position,
        itemId = d.itemId or 0,
        stackpos = d.stackpos or d.stackPos or 0,
        podiumVisible = d.podiumVisible ~= false and d.podiumVisible ~= 0,
        creatureVisible = d.creatureVisible == true or d.creatureVisible == 1,
        direction = d.direction or Directions.South
    }
end

--------------------------------------------------------------------------- preview

-- the podium under the figure (socketID: the podium being customised), on the tile of the feet, the figure raised by
-- the elevation of the podium (same placement as the outfit window)
local function placeSocket(view)
    local socket = view:getChildById('podiumSocket')
    if not socket then
        socket = g_ui.createWidget('UIItem', view)
        socket:setId('podiumSocket')
        socket:setPhantom(true)
        socket:addAnchor(AnchorTop, 'parent', AnchorTop)
        socket:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        view:moveChildToIndex(socket, 2) -- over the floor, under the figures
    end
    local shown = state ~= nil and state.itemId > 0 and check('showPodiumFrame'):isChecked()
    socket:setVisible(shown)
    if not shown then
        return
    end
    if socket:getItemId() ~= state.itemId then
        socket:setItemId(state.itemId)
    end
    local scale = view.previewScale or 1
    local tile = 32 * scale
    local item = socket:getItem()
    local size = math.max(32, item and item:getExactSize() or 32) * scale
    local creature = view.creature
    local left, top = creature:getMarginLeft() + 2 * tile, creature:getMarginTop() + 2 * tile
    socket:setSize({ width = size, height = size })
    socket:setMarginLeft(left - size)
    socket:setMarginTop(top - size)
    local thing = g_things.getThingType(state.itemId, ThingCategoryItem)
    local elevation = (thing and thing:getElevation() or 0) * scale
    if elevation > 0 then
        creature:setMarginLeft(creature:getMarginLeft() - elevation)
        creature:setMarginTop(creature:getMarginTop() - elevation)
    end
end

-- Ok is off when nothing would be on the podium: neither the podium nor a shown creature (okButton.enabled of the QML)
local function updateOk()
    local entry = selectedEntry()
    -- QML: enabled unless !showPodium && (outfitPreset.outfitID == 0 || !showOutfit); only the looktype counts
    local creatureShown = check('showCreatureFrame'):isChecked() and entry ~= nil and entry.outfit ~= nil and
        (entry.outfit.type or 0) > 0
    get('okButton'):setEnabled(check('showPodiumFrame'):isChecked() or creatureShown)
end

local function updatePreview()
    if not window then
        return
    end
    local view = get('view')
    local entry = selectedEntry()
    local outfit = nil
    if check('showCreatureFrame'):isChecked() and entry and hasLook(entry.outfit) then
        outfit = table.copy(entry.outfit)
        outfit.mount = 0
        outfit.familiar = 0
    end
    -- setPreview places the figures, and onFiguresPlaced puts the podium under them
    view:setPreview(outfit, 0)
    view:setLookDirection(state.direction)
    updateOk()
end

--------------------------------------------------------------------------- list

local function markSelection()
    for _, cell in ipairs(get('list'):getChildren()) do
        cell.selection:setVisible(cell.raceId == state.raceId)
    end
end

-- outfitNameFilter of the official model: the names that contain the text, case ignored
local function applyFilter()
    local text = get('search'):getText():lower()
    for _, cell in ipairs(get('list'):getChildren()) do
        cell:setVisible(text == '' or cell.entryName:lower():find(text, 1, true) ~= nil)
    end
end

local function fillList()
    local list = get('list')
    list:destroyChildren()
    for _, entry in ipairs(state.entries) do
        local cell = g_ui.createWidget('PodiumCreatureCell', list)
        cell.raceId = entry.raceId
        cell.entryName = entry.name
        cell.name:setText(entry.name)
        if hasLook(entry.outfit) then
            cell.outfit:setOutfit(entry.outfit)
        end
        cell.onClick = function()
            selectRace(entry.raceId)
        end
    end
    markSelection()
    applyFilter()
end

-- a click on a creature of the list (onIndexChanged of the official controller)
function selectRace(raceId)
    if not state then
        return
    end
    state.raceId = raceId
    markSelection()
    updatePreview()
end

--------------------------------------------------------------------------- window

function close()
    if window then
        window:destroy()
        window = nil
    end
    state = nil
end

function rotate(steps)
    if not window then
        return
    end
    local view = get('view')
    view:rotate(steps)
    state.direction = view:getLookDirection()
end

-- Ok: 0x9F with the chosen race (0 when none), the podium and the two checks
function accept()
    if not window or not get('okButton'):isEnabled() then
        return
    end
    if not g_game.setCreaturePodium then
        g_logger.error('[game_creaturepodium] g_game.setCreaturePodium is missing: the podium was not changed')
        return close()
    end
    g_game.setCreaturePodium(state.raceId or 0, state.pos, state.itemId, state.stackpos, state.direction,
        check('showPodiumFrame'):isChecked(), check('showCreatureFrame'):isChecked())
    close()
end

function open(...)
    close()
    state = toState(...)
    window = g_ui.displayUI('creaturepodium')
    if not window then
        g_logger.error('[game_creaturepodium] failed to load creaturepodium.otui')
        state = nil
        return
    end

    check('showCreatureFrame'):setText(tr('Show Creature'))
    check('showPodiumFrame'):setText(tr('Show Podium'))
    check('showFloorFrame'):setText(tr('Show Floor'))
    check('showCreatureFrame'):setChecked(state.creatureVisible)
    check('showPodiumFrame'):setChecked(state.podiumVisible)
    -- ASSUMED(15.40): Show Floor is a setting of the client (controller.showFloor), kept between openings
    check('showFloorFrame'):setChecked(g_settings.getBoolean(SETTING_SHOW_FLOOR, false))

    local view = get('view')
    view.onFiguresPlaced = function(panel)
        if window and state then
            placeSocket(panel)
        end
    end
    view:setFloorVisible(check('showFloorFrame'):isChecked())

    check('showCreatureFrame').onCheckChange = updatePreview
    check('showPodiumFrame').onCheckChange = updatePreview
    check('showFloorFrame').onCheckChange = function(_, checked)
        g_settings.set(SETTING_SHOW_FLOOR, checked)
        get('view'):setFloorVisible(checked)
    end
    get('search').onTextChange = applyFilter

    fillList()
    updatePreview()
    window:show()
    window:raise()
    window:focus()
end

-- for the offline tests
function getWindow()
    return window
end

function getState()
    return state
end

function init()
    connect(g_game, {
        onConfigureCreaturePodium = open,
        onGameEnd = close
    })
end

function terminate()
    disconnect(g_game, {
        onConfigureCreaturePodium = open,
        onGameEnd = close
    })
    close()
end

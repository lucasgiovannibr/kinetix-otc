-- "Customise Character": outfit, mount, familiar and presets of the character (layout of the official
-- client). Wings, aura, effects and shader only appear when the server sends them.

local OWNED, IN_STORE, GOLDEN, ROYAL = 0, 1, 2, 3
local SPECIAL_TIPS = {
    [GOLDEN] = "Golden Outfit: a special outfit, shown with what your character has unlocked.",
    [ROYAL] = "Royal Costume: a special outfit, shown with what your character has unlocked."
}
local COLOR_PARTS = { "head", "body", "legs", "feet" }
local COLOR_COLUMNS, COLOR_LINES = 19, 7
local FLOOR_BASE = -291 -- the floor picture starts 33px (plus one period of 256px) before the view
local FLOOR_PERIOD = 256

-- the lines of "Change Appearance", in order; "data" is the list of the server
local CATEGORIES = {
    { id = "outfit", label = "Outfit:", title = "Filter Outfits", data = "outfits" },
    { id = "mount", label = "Mount:", title = "Filter Mounts", data = "mounts" },
    { id = "familiar", label = "Familiar:", title = "Filter Familiars", data = "familiars" },
    { id = "preset", label = "Preset:", title = "Manage Presets" },
    { id = "wings", label = "Wings:", title = "Filter Wings", data = "wings", check = "showWings", extra = true },
    { id = "auras", label = "Aura:", title = "Filter Auras", data = "auras", check = "showAura", extra = true },
    { id = "effects", label = "Effects:", title = "Filter Effects", data = "effects", check = "showEffects",
      extra = true },
    { id = "shaders", label = "Shader:", title = "Filter Shaders", data = "shaders", check = "showShader",
      extra = true }
}

local EXTRA_CHECKS = {
    showWings = "Show Wings", showAura = "Show Aura", showEffects = "Show Effects", showShader = "Show Shader"
}

local window = nil
local settingsFile = "/settings/outfit.json"
local settings = {}
local tempOutfit = {}
local ServerData = {}
local checks = {}
local rows = {}
local colorBoxes = {}
local selected = "outfit"
local colorMode = "head"
local pickedPreset = nil -- preset marked in the list: the one Rename, Save and Delete act on
local PRESET_TIP = "Note that you won't be able to use the parts of this preset that you\ndo not own."
local walkEvent = nil
local walkOffset = { x = 0, y = 0 }
local direction = Directions.South
local mountState = {} -- told by the server just before the window opens
local originalOutfit = {} -- the one worn when the window opened
local updating = false

-- colours (and outfit) kept by the "Copy" buttons while the client is open
local clipboard = nil

ignoreNextOutfitWindow = 0

local function hasMounts()
    return g_game.getFeature(GamePlayerMounts)
end

local function hasFamiliars()
    return g_game.getFeature(GamePlayerFamiliars)
end

local function get(id)
    return window:getChildById(id)
end

local function categoryById(id)
    for _, category in ipairs(CATEGORIES) do
        if category.id == id then
            return category
        end
    end
end

local function entryOf(data, value)
    for _, entry in ipairs(ServerData[data] or {}) do
        if entry[1] == value then
            return entry
        end
    end
end

-- state of an outfit or mount: outfits are {id, name, addons, state}, mounts {id, name, state}
local function stateOf(data, entry)
    if data == "outfits" then
        return entry[4] or OWNED
    elseif data == "mounts" then
        return entry[3] or OWNED
    end
    return OWNED
end

local function isOwned(data, value)
    for _, entry in ipairs(ServerData[data] or {}) do
        if entry[1] == value and stateOf(data, entry) ~= IN_STORE then
            return true
        end
    end
    return false
end

local function attachedName(id)
    if type(id) ~= "number" or id <= 0 or not modules.game_attachedeffects then
        return "None"
    end
    return modules.game_attachedeffects.getName(id)
end

local function setEnabled(check, enabled)
    check:setEnabled(enabled)
    check.dither:setVisible(not enabled)
end

local function setChecked(check, value)
    local was = updating
    updating = true
    check:setChecked(value == true)
    updating = was
end

local function mountWanted()
    return hasMounts() and checks.mount:isChecked()
end

--------------------------------------------------------------------------- preview

local function applyAttached(creature)
    creature:clearAttachedEffects()
    for _, kind in ipairs({ { "wings", "showWings" }, { "auras", "showAura" }, { "effects", "showEffects" } }) do
        local id = tempOutfit[kind[1]]
        if settings[kind[2]] and type(id) == "number" and id > 0 and g_attachedEffects.getById(id) then
            creature:attachEffect(g_attachedEffects.getById(id))
        end
    end
end

local function updatePreview()
    if not window then
        return
    end
    local view = get("view")
    local creature = view:getChildById("creature")
    local familiar = view:getChildById("familiar")

    local outfit = table.copy(tempOutfit)
    outfit.mount = mountWanted() and (tempOutfit.mount or 0) or 0
    outfit.familiar = 0
    creature:setOutfit(outfit)
    creature:getCreature():setDirection(direction)

    if g_game.getFeature(GameWingsAurasEffectsShader) then
        applyAttached(creature:getCreature())
        local shader = settings.showShader and tempOutfit.shaders
        creature:getCreature():setShader(shader and shader ~= "" and shader or "Outfit - Default")
    end

    local localPlayer = g_game.getLocalPlayer()
    for _, paperdoll in ipairs(localPlayer.getPaperdolls and localPlayer:getPaperdolls() or {}) do
        if paperdoll:canDrawOnUI() then
            creature:getCreature():attachPaperdoll(paperdoll:clone())
        end
    end

    local showFamiliar = hasFamiliars() and settings.showFamiliar and (tempOutfit.familiar or 0) > 0
    familiar:setVisible(showFamiliar)
    if showFamiliar then
        familiar:setOutfit({ type = tempOutfit.familiar })
        familiar:getCreature():setDirection(direction)
    end
    -- with the familiar, the character moves one tile to the left and the familiar stands one to the right
    creature:setMarginLeft(showFamiliar and 40 or 104)

    local walking = settings.movement and 1000 or 0
    creature:getCreature():setStaticWalking(walking)
    if showFamiliar then
        familiar:getCreature():setStaticWalking(walking)
    end
end

local function placeFloor()
    local floor = get("view"):getChildById("floor")
    floor:setMarginLeft(FLOOR_BASE + walkOffset.x)
    floor:setMarginTop(FLOOR_BASE + walkOffset.y)
end

-- the floor runs under a walking character, opposite to the side it faces
local function walk()
    if not window or not settings.movement then
        return
    end
    local step = 8
    if direction == Directions.North then
        walkOffset.y = (walkOffset.y + step) % FLOOR_PERIOD
    elseif direction == Directions.South then
        walkOffset.y = (walkOffset.y - step) % FLOOR_PERIOD
    elseif direction == Directions.East then
        walkOffset.x = (walkOffset.x - step) % FLOOR_PERIOD
    else
        walkOffset.x = (walkOffset.x + step) % FLOOR_PERIOD
    end
    placeFloor()
end

local function stopWalk()
    if walkEvent then
        removeEvent(walkEvent)
        walkEvent = nil
    end
end

local function updateWalk()
    stopWalk()
    walkOffset = { x = 0, y = 0 }
    placeFloor()
    if settings.movement then
        walkEvent = cycleEvent(walk, 50)
    end
end

function rotate(value)
    if not window then
        return
    end
    direction = (direction + value) % 4
    walkOffset = { x = 0, y = 0 }
    placeFloor()
    updatePreview()
end

--------------------------------------------------------------------------- appearance lines

local function nameOf(category)
    local id = category.id
    if id == "preset" then
        local preset = settings.presets[settings.currentPreset]
        return preset and preset.title or "No Preset"
    elseif id == "shaders" then
        local shader = tempOutfit.shaders
        return shader and shader ~= "" and shader or "Outfit - Default"
    elseif category.extra then
        return attachedName(tempOutfit[id])
    end
    local value = id == "outfit" and tempOutfit.type or tempOutfit[id]
    local entry = entryOf(category.data, value)
    if not entry then
        return "None"
    end
    return entry[2], stateOf(category.data, entry)
end

local function updateRows()
    for _, category in ipairs(CATEGORIES) do
        local row = rows[category.id]
        if row then
            local text, state = nameOf(category)
            local name = row.name
            name:setText(text)
            -- something sold in the Store is only being tried: blue, with the store icon before the name
            if state == IN_STORE then
                name:setImageSource("/game_store/images/button-blue-up")
                name:setImageBorder(3)
                name:setIcon("/game_store/images/icon-tibiastore")
                name:setIconAlign(AlignCenter)
                name:setTextOffset({ x = 11, y = 0 })
                name:setIconOffset({ x = -math.floor(name:getTextSize().width / 2) - 1, y = 0 })
            else
                name:setImageSource("/images/ui/1pixel_down_frame")
                name:setImageBorder(1)
                name:setIcon("")
                name:setTextOffset({ x = 0, y = 0 })
            end
            row.radio:setImageClip({ x = 0, y = category.id == selected and 12 or 0, width = 12, height = 12 })
        end
    end
end

--------------------------------------------------------------------------- configure

local function updateConfigure()
    local entry = entryOf("outfits", tempOutfit.type)
    local available = entry and entry[3] or 0
    local addons = tempOutfit.addons or 0
    for i, bit in ipairs({ 1, 2 }) do
        local check = checks["addon" .. i]
        local has = math.floor(available / bit) % 2 == 1
        setEnabled(check, has)
        setChecked(check, has and math.floor(addons / bit) % 2 == 1)
    end

    if hasMounts() then
        local any = #(ServerData.mounts or {}) > 0
        local chosen = (tempOutfit.mount or 0) > 0
        setEnabled(checks.mount, any and (chosen or checks.randomMount:isChecked()))
        if not any or not (chosen or checks.randomMount:isChecked()) then
            setChecked(checks.mount, false)
        end
        setEnabled(checks.randomMount, any)
    end
end

local function updateColors()
    -- a preset brings its own colours: with "Preset" chosen only "Copy (all)" is left
    local closed = selected == "preset"
    updating = true
    for i, part in ipairs(COLOR_PARTS) do
        get(part):setOn(not closed and part == colorMode)
        get(part):setEnabled(not closed)
        get("colorDither" .. i):setVisible(closed)
    end
    get("paletteDither"):setVisible(closed)
    get("copyColors"):setEnabled(not closed)
    get("copyColorsDither"):setVisible(closed)
    for colorId, box in pairs(colorBoxes) do
        local on = colorId == tempOutfit[colorMode]
        box:setChecked(on)
        box:setBorderWidth(on and 1 or 0) -- white square around the colour in use
    end
    updating = false
    local canPaste = not closed and clipboard ~= nil
    get("paste"):setEnabled(canPaste)
    get("pasteDither"):setVisible(not canPaste)
end

local function refresh()
    updateConfigure()
    updateRows()
    updateColors()
    updatePreview()
end

local function deselectPreset()
    settings.currentPreset = 0
end

--------------------------------------------------------------------------- list

local function filterList()
    if not window then
        return
    end
    local text = get("search"):getText():lower()
    local onlyMine = get("onlyMine"):isChecked() and selected ~= "preset"
    for _, cell in ipairs(get("list"):getChildren()) do
        local owned = cell.state ~= IN_STORE
        cell:setVisible(cell.name:getText():lower():find(text, 1, true) ~= nil and (owned or not onlyMine))
    end
end

local function createCell(list, id, name, state)
    local cell = g_ui.createWidget("OutfitCell", list)
    cell.value = id
    cell.state = state or OWNED
    cell.name:setText(name)
    if state == IN_STORE then
        cell:setImageSource("/game_store/images/button-blue-up")
    elseif SPECIAL_TIPS[state] then
        cell.info:setVisible(true)
        cell.info:setTooltip(SPECIAL_TIPS[state])
    end
    return cell
end

local function paintOutfit(cell, entry)
    local outfit = table.copy(tempOutfit)
    outfit.type = entry[1]
    -- the addons ticked in "Configure", as far as the character has them
    outfit.addons = bit32 and bit32.band(entry[3] or 0, tempOutfit.addons or 0) or entry[3]
    outfit.mount = 0
    outfit.familiar = 0
    outfit.wings, outfit.auras, outfit.effects, outfit.shaders = 0, 0, 0, "Outfit - Default"
    cell.outfit:setOutfit(outfit)
end

local function chooseEntry(category, value)
    local id = category.id
    if id == "outfit" then
        tempOutfit.type = value
        -- a new outfit comes with every addon the character has for it
        local entry = entryOf("outfits", value)
        tempOutfit.addons = entry and entry[3] or 0
    else
        tempOutfit[id] = value
    end
    if id == "mount" then
        setChecked(checks.mount, value > 0 and (checks.mount:isChecked() or mountState.mounted))
    end
    deselectPreset()
    refresh()
end

local function showEntries(category)
    local list = get("list")
    local id = category.id
    local current = id == "outfit" and tempOutfit.type or tempOutfit[id]
    local focused = nil

    local function add(cell)
        cell.onClick = function()
            cell:focus()
            chooseEntry(category, cell.value)
        end
        if cell.value == current then
            focused = cell
        end
    end

    if id ~= "outfit" then
        add(createCell(list, id == "shaders" and "Outfit - Default" or 0,
                       id == "shaders" and "Outfit - Default" or "None"))
    end

    for _, entry in ipairs(ServerData[category.data] or {}) do
        local cell
        if id == "outfit" then
            cell = createCell(list, entry[1], entry[2], stateOf("outfits", entry))
            paintOutfit(cell, entry)
        elseif id == "mount" or id == "familiar" then
            cell = createCell(list, entry[1], entry[2], stateOf(category.data, entry))
            cell.outfit:setOutfit({ type = entry[1] })
        elseif id == "shaders" then
            cell = createCell(list, entry[2], entry[2])
            cell.outfit:setOutfit({ type = tempOutfit.type, addons = tempOutfit.addons })
            cell.outfit:getCreature():setShader(entry[2])
        else
            cell = createCell(list, entry[1], entry[2])
            local kind = modules.game_attachedeffects.getCategory(entry[1])
            if kind == 1 then
                cell.outfit:setOutfit({ type = modules.game_attachedeffects.thingId(entry[1]) })
            elseif kind == 5 then
                cell.outfit:setImageSource(modules.game_attachedeffects.getTexture(entry[1]))
            else
                cell.outfit:setOutfit({ type = tempOutfit.type, addons = tempOutfit.addons })
                cell.outfit:getCreature():attachEffect(g_attachedEffects.getById(entry[1]))
            end
        end
        add(cell)
    end

    if focused then
        focused:focus()
        addEvent(function()
            if window and not focused:isDestroyed() then
                list:ensureChildVisible(focused)
            end
        end)
    end
end

--------------------------------------------------------------------------- presets

local function ownsPreset(preset)
    local outfit = preset.outfit
    return isOwned("outfits", outfit.type)
        and (not hasMounts() or (outfit.mount or 0) == 0 or isOwned("mounts", outfit.mount))
        and (not hasFamiliars() or (tonumber(preset.familiar) or 0) == 0 or isOwned("familiars", preset.familiar))
end

local function paintPreset(cell, preset)
    local outfit = table.copy(preset.outfit)
    outfit.familiar = 0
    cell.outfit:setOutfit(outfit)
    local familiar = tonumber(preset.familiar) or 0
    cell.familiar:setVisible(familiar > 0)
    if familiar > 0 then
        cell.familiar:setOutfit({ type = familiar })
    end
    cell.name:setText(preset.title)
    if not ownsPreset(preset) then
        cell.info:setVisible(true)
        cell.info:setTooltip(PRESET_TIP)
    end
end

local function updatePresetButtons()
    local any = pickedPreset ~= nil and settings.presets[pickedPreset] ~= nil
    for _, id in ipairs({ "presetRename", "presetSave", "presetDelete" }) do
        get(id):setEnabled(any)
        get(id).dither:setVisible(not any)
    end
    get("presetNew").dither:setVisible(false)
end

local function applyPreset(presetId)
    local preset = settings.presets[presetId]
    if not preset then
        return
    end
    settings.currentPreset = presetId
    pickedPreset = presetId
    tempOutfit = table.copy(preset.outfit)
    if hasFamiliars() and type(preset.familiar) == "number" then
        tempOutfit.familiar = preset.familiar
    end
    tempOutfit.wings = tonumber(preset.wings) or 0
    tempOutfit.auras = tonumber(preset.auras) or 0
    tempOutfit.effects = tonumber(preset.effects) or 0
    tempOutfit.shaders = preset.shaders and preset.shaders ~= "None" and preset.shaders or "Outfit - Default"
    if hasMounts() then
        setChecked(checks.mount, preset.mounted and (tempOutfit.mount or 0) > 0)
    end
    refresh()
    updatePresetButtons()
end

local function showPresetEntries()
    local list = get("list")
    for presetId, preset in ipairs(settings.presets) do
        local cell = g_ui.createWidget("OutfitPresetCell", list)
        cell.presetId = presetId
        cell.state = OWNED
        cell.outfit:setMarginLeft(45)
        cell.outfit:setMarginTop(3)
        paintPreset(cell, preset)
        cell.onClick = function()
            cell:focus()
            applyPreset(presetId)
        end
        if presetId == pickedPreset then
            cell:focus()
        end
    end
end

local function showCategory(id)
    selected = id
    local category = categoryById(id)
    local preset = id == "preset"

    get("filterPanel"):setText(category.title)
    for _, widgetId in ipairs({ "onlyMine", "search", "clearSearch" }) do
        get(widgetId):setVisible(not preset)
    end
    for _, widgetId in ipairs({ "presetNew", "presetRename", "presetSave", "presetDelete" }) do
        get(widgetId):setVisible(preset)
    end

    local list = get("list")
    list:destroyChildren()
    -- two columns of figures, or one preset per line
    local layout = list:getLayout()
    layout:setCellSize({ width = preset and 218 or 108, height = 100 })
    layout:setNumColumns(preset and 1 or 2)
    get("search"):setText("")
    if preset then
        showPresetEntries()
        updatePresetButtons()
    else
        showEntries(category)
        filterList()
    end
    get("listScroll"):setValue(0)
    updateRows()
    updateColors()
end

local function pickedCell()
    if selected ~= "preset" or not pickedPreset or not settings.presets[pickedPreset] then
        return
    end
    for _, cell in ipairs(get("list"):getChildren()) do
        if cell.presetId == pickedPreset then
            return cell
        end
    end
end

local function snapshot(title)
    return {
        title = title,
        outfit = table.copy(tempOutfit),
        mounted = mountWanted(),
        familiar = tempOutfit.familiar or 0,
        wings = tempOutfit.wings or 0,
        auras = tempOutfit.auras or 0,
        effects = tempOutfit.effects or 0,
        shaders = tempOutfit.shaders or "Outfit - Default"
    }
end

-- a new preset only joins the list; it is chosen with a click
function newPreset()
    if not window then
        return
    end
    table.insert(settings.presets, snapshot("Preset"))
    showCategory("preset")
end

function savePreset()
    if not pickedCell() then
        return
    end
    settings.presets[pickedPreset] = snapshot(settings.presets[pickedPreset].title)
    settings.currentPreset = pickedPreset
    showCategory("preset")
end

function deletePreset()
    if not pickedCell() then
        return
    end
    table.remove(settings.presets, pickedPreset)
    pickedPreset = nil
    settings.currentPreset = 0
    showCategory("preset")
end

function renamePreset()
    local cell = pickedCell()
    if not cell then
        return
    end
    local presetId = pickedPreset
    local input = cell.rename.input
    cell.name:hide()
    cell.rename:show()
    input:setText(settings.presets[presetId].title)
    input:selectAll()
    input:focus()
    -- Enter keeps the new name instead of closing the window
    input.onKeyPress = function(_, keyCode)
        if keyCode ~= KeyEnter then
            return false
        end
        saveRename(presetId)
        return true
    end
end

function saveRename(presetId)
    if not window then
        return
    end
    for _, cell in ipairs(get("list"):getChildren()) do
        if cell.presetId == presetId and cell.rename:isVisible() then
            local title = cell.rename.input:getText():trim()
            if title ~= "" then
                settings.presets[presetId].title = title
            end
            cell.rename:hide()
            cell.name:setText(settings.presets[presetId].title)
            cell.name:show()
        end
    end
    updateRows()
end

--------------------------------------------------------------------------- window

local function createRows()
    local panel = get("settings")
    local extras = false
    for _, category in ipairs(CATEGORIES) do
        local data = category.data and ServerData[category.data]
        local available = category.id == "outfit" or category.id == "preset"
            or (category.id == "mount" and hasMounts())
            or (category.id == "familiar" and hasFamiliars() and not table.empty(data))
            or (category.extra and not table.empty(data))
        if available then
            local row = g_ui.createWidget("OutfitRow", panel)
            row:setId(category.id)
            row.label:setText(category.label)
            row.onClick = function()
                showCategory(category.id)
            end
            rows[category.id] = row
            extras = extras or category.extra == true
        end
    end
    -- with more than four lines the panel scrolls and leaves room for the bar
    panel:setWidth(extras and 297 or 310)
    get("settingsScroll"):setVisible(extras)
end

local function createChecks()
    local function bind(name, onChange)
        local check = get(name).check
        checks[name] = check
        check.onCheckChange = function(_, value)
            if not updating then
                onChange(value)
            end
        end
        return check
    end

    local function setting(name, label)
        local check = bind(name, function(value)
            settings[name] = value
            if name == "showFloor" then
                get("view"):getChildById("floor"):setVisible(value)
            elseif name == "movement" then
                updateWalk()
            end
            refresh()
        end)
        check:setText(label)
        setChecked(check, settings[name])
    end

    setting("movement", "Movement")
    -- the character is always shown here; as in the official client the box is only there, locked
    local showOutfit = get("showOutfit").check
    checks.showOutfit = showOutfit
    showOutfit:setText("Show Outfit")
    setChecked(showOutfit, true)
    setEnabled(showOutfit, false)
    setting("showFamiliar", "Show Familiar")
    setting("showFloor", "Show Floor")
    get("showFamiliar"):setVisible(hasFamiliars())

    local extras = get("extras")
    for _, category in ipairs(CATEGORIES) do
        if category.extra and rows[category.id] then
            local name = category.check
            local check = g_ui.createWidget("OutfitExtraCheck", extras)
            check:setText(EXTRA_CHECKS[name])
            setChecked(check, settings[name])
            check.onCheckChange = function(_, value)
                settings[name] = value
                updatePreview()
            end
            extras:setVisible(true)
        end
    end

    for i, bit in ipairs({ 1, 2 }) do
        bind("addon" .. i, function(value)
            tempOutfit.addons = (tempOutfit.addons or 0) + (value and bit or -bit)
            deselectPreset()
            if selected == "outfit" then
                showCategory("outfit")
            end
            refresh()
        end):setText("Addon " .. i)
    end

    bind("mount", function()
        deselectPreset()
        refresh()
    end):setText("Mount")

    bind("randomMount", function(value)
        if value then
            setEnabled(checks.mount, true)
            setChecked(checks.mount, true)
        end
        refresh()
    end):setText("Random Mount")

    get("mount"):setVisible(hasMounts())
    get("randomMount"):setVisible(hasMounts() and g_game.getClientVersion() >= 1281)
end

local function createColors()
    local palette = get("colors")
    for i = 0, COLOR_COLUMNS * COLOR_LINES - 1 do
        local box = g_ui.createWidget("ColorBox", palette)
        box:setBackgroundColor(getOutfitColor(i))
        box:setBorderColor("white")
        box.onClick = function()
            if not updating and selected ~= "preset" then
                tempOutfit[colorMode] = i
                deselectPreset()
                if selected == "outfit" then
                    showCategory(selected)
                end
                refresh()
            end
        end
        colorBoxes[i] = box
    end

    for _, part in ipairs(COLOR_PARTS) do
        get(part).onClick = function()
            colorMode = part
            updateColors()
        end
    end

    local function copy(all)
        clipboard = { type = all and tempOutfit.type or nil, addons = all and tempOutfit.addons or nil }
        for _, part in ipairs(COLOR_PARTS) do
            clipboard[part] = tempOutfit[part]
        end
        updateColors()
    end
    get("copyAll").onClick = function()
        copy(true)
    end
    get("copyColors").onClick = function()
        copy(false)
    end
    get("paste").onClick = function()
        if not clipboard then
            return
        end
        -- an outfit copied from another character is only pasted when this one has it in the list
        if clipboard.type and entryOf("outfits", clipboard.type) then
            tempOutfit.type = clipboard.type
            tempOutfit.addons = clipboard.addons
        end
        for _, part in ipairs(COLOR_PARTS) do
            tempOutfit[part] = clipboard[part]
        end
        deselectPreset()
        showCategory(selected)
        refresh()
    end
end

function create(currentOutfit, outfitList, creatureMount, mountList, familiarList, wingList, auraList, effectList,
                shaderList)
    if ignoreNextOutfitWindow and g_clock.millis() < ignoreNextOutfitWindow + 1000 then
        return
    end
    -- the engine sends a creature that wears the current outfit
    currentOutfit = currentOutfit:getOutfit()
    destroy()

    loadSettings()
    if not settings or not settings.presets then
        loadDefaultSettings()
    end
    ServerData = {
        outfits = outfitList,
        mounts = mountList,
        familiars = familiarList,
        wings = wingList,
        auras = auraList,
        effects = effectList,
        shaders = shaderList
    }

    originalOutfit = currentOutfit
    tempOutfit = table.copy(currentOutfit)
    if not tempOutfit.shaders or tempOutfit.shaders == "" then
        tempOutfit.shaders = "Outfit - Default"
    end

    window = g_ui.displayUI("outfitwindow")
    pickedPreset = settings.presets[settings.currentPreset] and settings.currentPreset or nil
    selected, colorMode, direction = "outfit", "head", Directions.South
    walkOffset = { x = 0, y = 0 }

    createRows()
    createChecks()
    createColors()

    local localPlayer = g_game.getLocalPlayer()
    if mountState.mounted == nil then
        mountState = { mounted = localPlayer:isMounted(), random = false }
    end
    if hasMounts() then
        setChecked(checks.randomMount, mountState.random)
        setChecked(checks.mount, mountState.mounted and (tempOutfit.mount or 0) > 0)
    end

    local view = get("view")
    for _, id in ipairs({ "creature", "familiar" }) do
        view:getChildById(id):setCenter(true)
    end
    view:getChildById("floor"):setVisible(settings.showFloor)

    local search = get("search")
    search.onTextChange = filterList
    get("clearSearch").onClick = function()
        search:setText("")
    end
    get("onlyMine").onCheckChange = filterList

    showCategory("outfit")
    refresh()
    updateWalk()
end

function destroy()
    if not window then
        return
    end
    stopWalk()
    saveSettings()
    settings = {}
    window:destroy()
    window = nil
    checks, rows, colorBoxes = {}, {}, {}
    ServerData = {}
    mountState = {}
end

local function onMountState(mounted, random)
    mountState = { mounted = mounted, random = random }
end

function init()
    connect(g_game, {
        onOpenOutfitWindow = create,
        onOutfitWindowMountState = onMountState,
        onGameEnd = destroy
    })
end

function terminate()
    disconnect(g_game, {
        onOpenOutfitWindow = create,
        onOutfitWindowMountState = onMountState,
        onGameEnd = destroy
    })
    destroy()
end

function onOutfitChange(creature, outfit, oldOutfit)
    -- Dummy function to handle engine callbacks
    -- This prevents the "luaCallLuaField(onOutfitChange) is being called outside the context of the lua call" warnings
end

function saveSettings()
    if not g_resources.fileExists(settingsFile) then
        g_resources.makeDir("/settings")
        -- Safely attempt to write initial file
        local writeStatus, writeError = pcall(function()
            return g_resources.writeFileContents(settingsFile, "[]")
        end)

        if not writeStatus then
            g_logger.debug("Could not create outfit settings file during logout: " .. tostring(writeError))
            return
        end
    end

    local fullSettings = {}
    do
        local json_status, json_data = pcall(function()
            return json.decode(g_resources.readFileContents(settingsFile))
        end)

        if not json_status then
            g_logger.error("[saveSettings] Couldn't load JSON: " .. json_data)
            return
        end
        fullSettings = json_data
    end

    fullSettings[g_game.getCharacterName()] = settings

    local json_status, json_data = pcall(function()
        return json.encode(fullSettings)
    end)

    if not json_status then
        g_logger.error("[saveSettings] Couldn't save JSON: " .. json_data)
        return
    end

    -- Safely attempt to write the settings file
    local writeStatus, writeError = pcall(function()
        return g_resources.writeFileContents(settingsFile, json.encode(fullSettings))
    end)

    if not writeStatus then
        g_logger.debug("Could not save outfit settings during logout: " .. tostring(writeError))
    end
end

function loadSettings()
    if not g_resources.fileExists(settingsFile) then
        g_resources.makeDir("/settings")
    end

    if g_resources.fileExists(settingsFile) then
        local json_status, json_data = pcall(function()
            return json.decode(g_resources.readFileContents(settingsFile))
        end)

        if not json_status then
            g_logger.error("[loadSettings] Couldn't load JSON: " .. json_data)
            return
        end

        settings = json_data[g_game.getCharacterName()]
        if not settings then
            loadDefaultSettings()
        end
    else
        loadDefaultSettings()
    end
end

function loadDefaultSettings()
    settings = {
        movement = false,
        showFloor = true,
        showFamiliar = true,
        showWings = true,
        showAura = true,
        showShader = true,
        showEffects = true,
        presets = {},
        currentPreset = 0
    }
end

function accept()
    if not window then
        return
    end
    local outfit = table.copy(tempOutfit)
    if settings.presets[settings.currentPreset] then
        if not isOwned("outfits", outfit.type) then
            outfit.type, outfit.addons = originalOutfit.type, originalOutfit.addons
        end
        if hasMounts() and (outfit.mount or 0) > 0 and not isOwned("mounts", outfit.mount) then
            outfit.mount = originalOutfit.mount
        end
        if hasFamiliars() and (outfit.familiar or 0) > 0 and not isOwned("familiars", outfit.familiar) then
            outfit.familiar = originalOutfit.familiar
        end
    end
    local mounted = mountWanted() and ((outfit.mount or 0) == 0 or isOwned("mounts", outfit.mount)
        or not settings.presets[settings.currentPreset])
    local random = mounted and checks.randomMount:isChecked()
    if hasMounts() then
        if not mounted then
            outfit.mount = 0 -- the server mounts whenever a mount is sent
        elseif (outfit.mount or 0) == 0 then
            for _, entry in ipairs(ServerData.mounts) do
                if stateOf("mounts", entry) ~= IN_STORE then
                    outfit.mount = entry[1] -- "Random Mount" needs one to be sent
                    break
                end
            end
        end
        -- before 12.81 the outfit packet does not mount or dismount
        if g_game.getClientVersion() < 1281 then
            local player = g_game.getLocalPlayer()
            if mounted and not player:isMounted() then
                player:mount()
            elseif not mounted and player:isMounted() then
                player:dismount()
            end
        end
    end
    g_game.changeOutfit(outfit, random)
    destroy()
end

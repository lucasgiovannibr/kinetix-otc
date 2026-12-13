-- "Customise Character": outfit, mount, familiar and presets of the character, as OutfitDialog.qml and outfitdialog.js of
-- the official client 15.40. Wings, aura, effects and shader are not official: they only appear when the server sends
-- them.

-- how the character has an outfit or mount (TibiaEnums.OutfitType...); only OWNED can be worn
local OWNED, IN_STORE, GOLDEN, ROYAL = 0, 1, 2, 3
-- order of the list: what is owned, the golden outfit, the royal costume and what the Store sells
local STATE_ORDER = { [OWNED] = 1, [GOLDEN] = 2, [ROYAL] = 3, [IN_STORE] = 4 }
local STATE_TIPS = {
    [GOLDEN] = "If you have saved a little fortune, you can go to King Tibianus, Queen Eloise or Emperor Kruzak to buy this precious suit of armor directly out of their royal treasury.",
    [ROYAL] = "If you have saved quantities of gold and silver tokens, you can go to Alyxo or Percybald to buy this magnificent costume directly out of their stage equipment."
}
local PRESET_TIP = "Note that you won't be able to use the parts of this preset that you do not own."
local COLOR_PARTS = { "head", "body", "legs", "feet" }
-- the mount has its own four colours
local MOUNT_COLORS = { head = "mountHead", body = "mountBody", legs = "mountLegs", feet = "mountFeet" }
local COLOR_COUNT = 133
local DEFAULT_SHADER = "Outfit - Default"
local PRESET_NAME_LENGTH = 60

-- the lines of "Change Appearance", in order; "data" is the list of the server
local CATEGORIES = {
    { id = "outfit", label = "Outfit:", data = "outfits", owned = true },
    { id = "mount", label = "Mount:", data = "mounts", owned = true },
    { id = "familiar", label = "Familiar:", data = "familiars" },
    { id = "preset", label = "Preset:" },
    { id = "wings", label = "Wings:", data = "wings", check = "showWings", checkLabel = "Show Wings" },
    { id = "auras", label = "Aura:", data = "auras", check = "showAura", checkLabel = "Show Aura" },
    { id = "effects", label = "Effects:", data = "effects", check = "showEffects", checkLabel = "Show Effects" },
    { id = "shaders", label = "Shader:", data = "shaders", check = "showShader", checkLabel = "Show Shader" }
}

-- names of the colours in the clipboard text
local CLIPBOARD_COLORS = { head = "head", body = "torso", legs = "legs", feet = "detail" }

local window = nil
local settingsFile = "/settings/outfit.json"
local settings = {}
-- what is chosen, owned or not; "addons" is always what the chosen outfit has among the wanted ones
local tempOutfit = {}
-- the addons the player wants, kept while outfits without them are tried (firstAddOnShouldBeSelected)
local wantedAddons = 0
local ServerData = {}
local checks = {}
local rows = {}
local selected = "outfit"
local colorMode = "head"
local selectedPreset = nil -- position in settings.presets: the one Rename, Save and Delete act on
local mountState = {} -- told by the server just before the window opens
local updating = false
local renameBox = nil
local clipboardEvent = nil
local clipboardText = nil
local clipboardData = nil

ignoreNextOutfitWindow = 0

local function get(id)
    return window:recursiveGetChildById(id)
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

-- outfits are {id, name, addons, state}, mounts {id, name, state}; a familiar is always owned
-- entries of the server: outfits {id, name, addons, mode, offerId}; mounts and familiars {id, name, mode, offerId}
local function stateOf(data, entry)
    if data == "outfits" then
        return entry[4] or OWNED
    elseif data == "mounts" or data == "familiars" then
        return entry[3] or OWNED
    end
    return OWNED
end

-- the Store offer of something sold there (0 when the server does not say)
local function offerOf(data, entry)
    return (data == "outfits" and entry[5] or entry[4]) or 0
end

local function isOwned(data, value)
    local entry = entryOf(data, value)
    return entry ~= nil and stateOf(data, entry) == OWNED
end

local function ownsAny(data)
    for _, entry in ipairs(ServerData[data] or {}) do
        if stateOf(data, entry) == OWNED then
            return true
        end
    end
    return false
end

local function sortEntries(data)
    table.sort(ServerData[data] or {}, function(a, b)
        local first, second = STATE_ORDER[stateOf(data, a)] or 5, STATE_ORDER[stateOf(data, b)] or 5
        if first ~= second then
            return first < second
        end
        return a[1] < b[1]
    end)
end

local function hasAny(data)
    return #(ServerData[data] or {}) > 0
end

local function hasAddon(addons, flag)
    return math.floor((addons or 0) / flag) % 2 == 1
end

local function attachedName(id)
    if type(id) ~= "number" or id <= 0 or not modules.game_attachedeffects then
        return tr("None")
    end
    return modules.game_attachedeffects.getName(id)
end

-- field of tempOutfit the palette changes for a part: the mount on the line "Mount", the outfit on the others
local function colorField(part)
    return selected == "mount" and MOUNT_COLORS[part] or part
end

local function validColor(value)
    value = math.floor(tonumber(value) or 0)
    return value >= 0 and value < COLOR_COUNT and value or 0
end

local function setChecked(check, value)
    local was = updating
    updating = true
    check:setChecked(value == true)
    updating = was
end

-- the chosen outfit, or the first of the list when the one worn is not in it (findModelDataForOutfitID)
local function chooseOutfit(value)
    local entry = entryOf("outfits", value) or (ServerData.outfits or {})[1]
    tempOutfit.type = entry and entry[1] or 0
end

local function updateAddons()
    local entry = entryOf("outfits", tempOutfit.type)
    tempOutfit.addons = 0
    for _, flag in ipairs({ 1, 2 }) do
        if entry and hasAddon(entry[3], flag) and hasAddon(wantedAddons, flag) then
            tempOutfit.addons = tempOutfit.addons + flag
        end
    end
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
    local view = get("view")
    local mount = checks.mountShown:isChecked() and tempOutfit.mount or 0
    local outfit = table.copy(tempOutfit)
    outfit.mount = mount
    outfit.familiar = 0
    if not checks.showOutfit:isChecked() then
        outfit = { type = mount } -- the mount alone
        for part, field in pairs(MOUNT_COLORS) do
            outfit[part] = tempOutfit[field]
        end
    end
    view:setPreview(outfit.type > 0 and outfit or nil, checks.showFamiliar:isChecked() and tempOutfit.familiar or 0)

    local creature = view.creature:getCreature()
    if not creature then
        return
    end
    if g_game.getFeature(GameWingsAurasEffectsShader) then
        applyAttached(creature)
        local shader = settings.showShader and tempOutfit.shaders
        creature:setShader(shader and shader ~= "" and shader or DEFAULT_SHADER)
    end
    local localPlayer = g_game.getLocalPlayer()
    for _, paperdoll in ipairs(localPlayer.getPaperdolls and localPlayer:getPaperdolls() or {}) do
        if paperdoll:canDrawOnUI() then
            creature:attachPaperdoll(paperdoll:clone())
        end
    end
end

function rotate(steps)
    if window then
        get("view"):rotate(steps)
    end
end

--------------------------------------------------------------------------- appearance lines

local function nameOf(category)
    local id = category.id
    if id == "preset" then
        local preset = settings.presets[selectedPreset]
        return preset and preset.title or tr("No Preset")
    elseif id == "shaders" then
        local shader = tempOutfit.shaders
        return shader and shader ~= "" and shader or DEFAULT_SHADER
    elseif category.check then
        return attachedName(tempOutfit[id])
    end
    local entry = entryOf(category.data, id == "outfit" and tempOutfit.type or tempOutfit[id])
    if not entry then
        return tr("(unknown)")
    end
    return entry[2], stateOf(category.data, entry), offerOf(category.data, entry)
end

local function updateRows()
    for _, category in ipairs(CATEGORIES) do
        local row = rows[category.id]
        if row then
            local text, state, offerId = nameOf(category)
            local inStore = state == IN_STORE
            row.frame.name:setText(text)
            row.frame:setVisible(not inStore)
            row.store:setVisible(inStore)
            row.store:setText(inStore and text or "")
            -- official onClickedOpenStoreOffer(storeOfferID)
            row.store.onClick = function()
                modules.game_store.openOffer(offerId, text)
            end
            -- the icon of the Store stays right before the name, whatever its length
            row.store:setIconOffset({ x = -math.floor(row.store:getTextSize().width / 2) - 1, y = 0 })
            row.radio:setChecked(category.id == selected)
        end
    end
end

--------------------------------------------------------------------------- configure

local function updateConfigure()
    local showOutfit = checks.showOutfit:isChecked()
    local entry = entryOf("outfits", tempOutfit.type)
    for i, flag in ipairs({ 1, 2 }) do
        local check = checks["addon" .. i]
        local has = showOutfit and entry ~= nil and hasAddon(entry[3], flag)
        check:setEnabled(has)
        setChecked(check, has and hasAddon(wantedAddons, flag))
    end
    -- the outfit or the mount is always on screen
    checks.showOutfit:setEnabled(checks.mountShown:isChecked())
end

-- an outfit or a mount that is only being tried cannot be worn (checkIfCustomizationCanBeConfirmed)
local function canConfirm()
    return isOwned("outfits", tempOutfit.type)
        and (not checks.mountShown:isChecked() or isOwned("mounts", tempOutfit.mount))
end

--------------------------------------------------------------------------- colours

-- only an outfit or a mount with a colour layer can be dyed
local function canBeColorized()
    local id = selected == "outfit" and tempOutfit.type or selected == "mount" and tempOutfit.mount or 0
    if id == 0 then
        return false
    end
    local thing = g_things.getThingType(id, ThingCategoryCreature)
    return thing ~= nil and thing:getLayers() > 1
end

local function updateColors()
    local open = canBeColorized()
    updating = true
    for _, part in ipairs(COLOR_PARTS) do
        get(part):setOn(part == colorMode)
        get(part):setEnabled(open)
    end
    get("colors"):setEnabled(open)
    get("colors"):setSelectedColorIndex(tempOutfit[colorField(colorMode)] or 0)
    get("colorOverlay"):setVisible(not open)
    updating = false
    get("copyColors"):setEnabled(open)

    local paste = get("paste")
    if not clipboardData then
        paste:setText(tr("Paste"))
        paste:setEnabled(false)
    elseif clipboardData.outfit then
        paste:setText(tr("Paste\n(all)"))
        paste:setEnabled(true)
    else
        paste:setText(tr("Paste\n(colours)"))
        paste:setEnabled(open)
    end
end

local function refresh()
    updateConfigure()
    updateRows()
    updateColors()
    updatePreview()
    get("okButton"):setEnabled(canConfirm())
end

--------------------------------------------------------------------------- list

local function filterList()
    local text = get("search"):getText():lower()
    local onlyMine = get("onlyMine"):isChecked()
    for _, cell in ipairs(get("list"):getChildren()) do
        if cell.state then
            local found = cell.content.name:getText():lower():find(text, 1, true) ~= nil
            cell:setVisible(found and (cell.state == OWNED or not onlyMine))
        end
    end
end

local function markCell(chosen)
    for _, cell in ipairs(get("list"):getChildren()) do
        cell.content.selection:setVisible(cell == chosen)
    end
end

local function createCell(id, name, state)
    local cell = g_ui.createWidget(state == IN_STORE and "OutfitCellStore" or "OutfitCell", get("list"))
    cell.value = id
    cell.state = state or OWNED
    cell.content.name:setText(name)
    if STATE_TIPS[state] then
        cell.content.info:setVisible(true)
        cell.content.info:setTooltip(tr(STATE_TIPS[state]))
    end
    return cell
end

-- the list shows every addon the character has for the outfit, not the ones ticked in "Configure"
local function paintOutfit(cell)
    local outfit = { type = cell.entry[1], addons = selected == "outfit" and cell.entry[3] or 0 }
    for _, part in ipairs(COLOR_PARTS) do
        outfit[part] = tempOutfit[colorField(part)]
    end
    cell.outfit:setOutfit(outfit)
end

-- new colours: the cells stay, so the search and the scroll of the list are kept while the mouse is dragged
local function repaintOutfits()
    for _, cell in ipairs(get("list"):getChildren()) do
        if cell.entry then
            paintOutfit(cell)
        end
    end
end

local function chooseEntry(id, value)
    if id == "outfit" then
        tempOutfit.type = value
        updateAddons()
    else
        tempOutfit[id] = value
    end
    refresh()
end

local function showEntries(category)
    local list = get("list")
    local id = category.id
    local current = id == "outfit" and tempOutfit.type or tempOutfit[id] or 0

    local function add(cell)
        cell.onClick = function()
            markCell(cell)
            chooseEntry(id, cell.value)
        end
        if cell.value == current then
            cell.content.selection:setVisible(true)
            addEvent(function()
                if window and not cell:isDestroyed() then
                    list:ensureChildVisible(cell)
                end
            end)
        end
    end

    if id == "shaders" then
        add(createCell(DEFAULT_SHADER, DEFAULT_SHADER))
    elseif category.check then
        add(createCell(0, tr("None")))
    end

    for _, entry in ipairs(ServerData[category.data] or {}) do
        local cell
        if id == "outfit" or id == "mount" then
            cell = createCell(entry[1], entry[2], stateOf(category.data, entry))
            cell.entry = entry
            paintOutfit(cell)
        elseif id == "familiar" then
            cell = createCell(entry[1], entry[2], stateOf(category.data, entry))
            cell.outfit:setOutfit({ type = entry[1] })
        elseif id == "shaders" then
            cell = createCell(entry[2], entry[2])
            cell.outfit:setOutfit({ type = tempOutfit.type, addons = tempOutfit.addons })
            cell.outfit:getCreature():setShader(entry[2])
        else
            cell = createCell(entry[1], entry[2])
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
end

--------------------------------------------------------------------------- presets

local function ownsPreset(preset)
    local outfit, familiar = preset.outfit, tonumber(preset.familiar) or 0
    return isOwned("outfits", outfit.type)
        and ((outfit.mount or 0) == 0 or isOwned("mounts", outfit.mount))
        and (familiar == 0 or isOwned("familiars", familiar))
end

local function updatePresetButtons()
    local any = settings.presets[selectedPreset] ~= nil
    for _, id in ipairs({ "presetRename", "presetSave", "presetDelete" }) do
        get(id):setEnabled(any)
    end
end

-- puts on what a preset or the clipboard brings; what it does not have stays as it is (changeToOutfitPreset)
local function wear(outfit, familiar)
    if (outfit.type or 0) > 0 then
        chooseOutfit(outfit.type)
        for _, part in ipairs(COLOR_PARTS) do
            tempOutfit[part] = validColor(outfit[part])
        end
        wantedAddons = outfit.addons or 0
        updateAddons()
    end
    for _, field in pairs(MOUNT_COLORS) do
        -- a preset saved before the mount had colours does not change them
        tempOutfit[field] = validColor(outfit[field] or tempOutfit[field])
    end
    if hasAny("mounts") then
        if (outfit.mount or 0) > 0 then
            local entry = entryOf("mounts", outfit.mount) or ServerData.mounts[1]
            tempOutfit.mount = entry[1]
        else
            setChecked(checks.mountShown, false)
            setChecked(checks.showOutfit, true)
        end
    end
    if (familiar or 0) > 0 and hasAny("familiars") then
        local entry = entryOf("familiars", familiar) or ServerData.familiars[1]
        tempOutfit.familiar = entry[1]
    end
end

local function applyPreset(presetId)
    local preset = settings.presets[presetId]
    selectedPreset = presetId
    wear(preset.outfit, tonumber(preset.familiar))
    tempOutfit.wings = tonumber(preset.wings) or 0
    tempOutfit.auras = tonumber(preset.auras) or 0
    tempOutfit.effects = tonumber(preset.effects) or 0
    tempOutfit.shaders = preset.shaders and preset.shaders ~= "None" and preset.shaders or DEFAULT_SHADER
    refresh()
    updatePresetButtons()
end

local function showPresetEntries()
    for presetId, preset in ipairs(settings.presets) do
        local owned = ownsPreset(preset)
        local cell = g_ui.createWidget(owned and "OutfitPresetCell" or "OutfitPresetCellUnowned", get("list"))
        local outfit = table.copy(preset.outfit)
        outfit.familiar = 0
        cell.preview:setPreview(outfit, tonumber(preset.familiar))
        cell.content.name:setText(preset.title)
        if not owned then
            cell.content.info:setVisible(true)
            cell.content.info:setTooltip(tr(PRESET_TIP))
        end
        cell.content.selection:setVisible(presetId == selectedPreset)
        cell.onClick = function()
            markCell(cell)
            applyPreset(presetId)
        end
    end
end

local function showCategory(id)
    selected = id
    local category = categoryById(id)
    local preset = id == "preset"

    local panel = get("filterPanel")
    panel:setText(preset and tr("Manage Presets") or tr("Filter Outfits"))
    panel:setHeight(preset and 49 or 51) -- the buttons are 2 px lower than the search field
    get("filter"):setVisible(not preset)
    get("presetButtons"):setVisible(preset)

    local list = get("list")
    list:destroyChildren()

    -- the search and "Only mine" start again with each list; a familiar is always owned
    local onlyMine, search = get("onlyMine"), get("search")
    search:setText("")
    onlyMine:setChecked(false)
    onlyMine:setVisible(category.owned == true)
    onlyMine:setEnabled(category.owned == true and ownsAny(category.data))
    search:setWidth(category.owned and 134 or 226)

    -- two columns of figures, or one preset per line
    local layout = list:getLayout()
    layout:setCellSize({ width = preset and 218 or 108, height = 100 })
    layout:setNumColumns(preset and 1 or 2)
    if preset then
        showPresetEntries()
        updatePresetButtons()
    else
        showEntries(category)
        search:focus()
    end
    updateRows()
    updateColors()
end

local function snapshot(title)
    return {
        title = title,
        outfit = table.copy(tempOutfit),
        familiar = tempOutfit.familiar or 0,
        wings = tempOutfit.wings or 0,
        auras = tempOutfit.auras or 0,
        effects = tempOutfit.effects or 0,
        shaders = tempOutfit.shaders or DEFAULT_SHADER
    }
end

-- a new preset only joins the list; it is chosen with a click
function newPreset()
    if window then
        table.insert(settings.presets, snapshot("Preset"))
        showCategory("preset")
    end
end

function savePreset()
    if window and settings.presets[selectedPreset] then
        settings.presets[selectedPreset] = snapshot(settings.presets[selectedPreset].title)
        showCategory("preset")
    end
end

function deletePreset()
    if window and settings.presets[selectedPreset] then
        table.remove(settings.presets, selectedPreset)
        selectedPreset = nil
        showCategory("preset")
    end
end

local function closeRename()
    if renameBox and not renameBox:isDestroyed() then
        renameBox:destroy()
    end
    renameBox = nil
end

function renamePreset()
    local preset = window and settings.presets[selectedPreset]
    if not preset then
        return
    end
    closeRename()
    -- ASSUMED(15.40): the description is the one of the hotkey presets; only the caption is sure to be of this dialog
    renameBox = displayInputBox(tr("Rename Preset"), tr("Enter a new name for the preset:"), function(title)
        title = title:trim()
        if window and title ~= "" then
            preset.title = title
            showCategory("preset")
        end
    end, nil, preset.title, PRESET_NAME_LENGTH)
end

--------------------------------------------------------------------------- clipboard

-- Copy and Paste use the clipboard of the system with the text of the official client (base64 of a JSON), so a look can
-- be sent to another player or brought from another client

-- fields: MOUNT_COLORS for the mount, nil for the outfit
local function colorsToJson(fields)
    local colors = {}
    for part, field in pairs(CLIPBOARD_COLORS) do
        colors[field] = tempOutfit[fields and fields[part] or part] or 0
    end
    return colors
end

local function colorsFromJson(data)
    if type(data) ~= "table" then
        return
    end
    local colors = {}
    for part, field in pairs(CLIPBOARD_COLORS) do
        local value = tonumber(data[field])
        if not value then
            return
        end
        colors[part] = validColor(value)
    end
    return colors
end

-- {outfit = {...}, familiar = id} for a whole look, {colors = {...}} for the colours alone, nil for anything else
local function readClipboard(text)
    if text == "" or #text > 4096 or text:find("[^%w%+/=%s]") then
        return
    end
    local ok, data = pcall(function()
        return json.decode(base64.decode(text))
    end)
    if not ok or type(data) ~= "table" then
        return
    end
    if type(data.outfit) == "table" and type(data.mount) == "table" then
        local outfit = colorsFromJson(data.outfit.color)
        if not outfit then
            return
        end
        outfit.type = tonumber(data.outfit.id) or 0
        outfit.addons = (data.outfit.firstAddOn == true and 1 or 0) + (data.outfit.secondAddOn == true and 2 or 0)
        outfit.mount = tonumber(data.mount.id) or 0
        for part, color in pairs(colorsFromJson(data.mount.color) or {}) do
            outfit[MOUNT_COLORS[part]] = color
        end
        return { outfit = outfit, familiar = type(data.summon) == "table" and tonumber(data.summon.id) or 0 }
    end
    local colors = colorsFromJson(data)
    return colors and { colors = colors }
end

local function checkClipboard()
    local text = g_window.getClipboardText()
    if text ~= clipboardText then
        clipboardText = text
        clipboardData = readClipboard(text)
        updateColors()
    end
end

local function copyToClipboard(data)
    g_window.setClipboardText(base64.encode(json.encode(data)))
    checkClipboard()
end

local function copyAll()
    copyToClipboard({
        name = "",
        outfit = {
            id = tempOutfit.type,
            firstAddOn = hasAddon(tempOutfit.addons, 1),
            secondAddOn = hasAddon(tempOutfit.addons, 2),
            color = colorsToJson()
        },
        mount = { id = tempOutfit.mount or 0, color = colorsToJson(MOUNT_COLORS) },
        summon = { id = tempOutfit.familiar or 0 }
    })
end

local function paste()
    checkClipboard()
    if not clipboardData then
        return
    end
    if clipboardData.outfit then
        wear(clipboardData.outfit, clipboardData.familiar)
        showCategory(selected)
    else
        for part, color in pairs(clipboardData.colors) do
            tempOutfit[colorField(part)] = color
        end
        repaintOutfits()
    end
    refresh()
end

--------------------------------------------------------------------------- window

-- "Change Appearance" ends right after the colours: the window grows with its lines and with the checks of "Configure"
local function fitHeight(lineCount, checkCount)
    local lines = lineCount * 22 - 2
    local content = math.max(lines + 5 + 114, checkCount * 27 - 5)
    get("rows"):setHeight(lines)
    get("appearancePanel"):setHeight(content + 29)
    window:setHeight(content + 332)
end

local function createRows()
    local lineCount, checkCount = 0, 4
    for _, category in ipairs(CATEGORIES) do
        if not category.data or category.id == "outfit" or hasAny(category.data) then
            local row = g_ui.createWidget("OutfitRow", get("rows"))
            row:setId(category.id)
            row.radio:setText(tr(category.label))
            row.radio.onClick = function()
                showCategory(category.id)
            end
            rows[category.id] = row
            lineCount = lineCount + 1
            if category.check then
                local check = g_ui.createWidget("TibiaMenuOptionCheckBox", get("configureChecks"))
                check:setId(category.check)
                check:setText(tr(category.checkLabel))
                checkCount = checkCount + 1
            end
        end
    end
    fitHeight(lineCount, checkCount)
end

local function bindCheck(name, value, onChange)
    local check = get(name)
    checks[name] = check
    setChecked(check, value)
    check.onCheckChange = function(_, checked)
        if updating then
            return
        end
        if onChange then
            onChange(checked)
        end
        refresh()
    end
    return check
end

local function createChecks()
    local view = get("view")
    bindCheck("movement", settings.movement, function(checked)
        settings.movement = checked
        view:setMoving(checked)
    end)
    bindCheck("showFloor", settings.showFloor, function(checked)
        settings.showFloor = checked
        view:setFloorVisible(checked)
    end)
    bindCheck("showFamiliar", settings.showFamiliar and hasAny("familiars"), function(checked)
        settings.showFamiliar = checked
    end):setEnabled(hasAny("familiars"))

    for i, flag in ipairs({ 1, 2 }) do
        bindCheck("addon" .. i, false, function(checked)
            wantedAddons = wantedAddons % 4 + (checked and flag or -flag)
            updateAddons()
        end)
    end

    bindCheck("showOutfit", true)
    bindCheck("mountShown", hasAny("mounts") and mountState.mounted, function(checked)
        if not checked then
            setChecked(checks.showOutfit, true)
        end
    end):setEnabled(hasAny("mounts"))
    bindCheck("randomMount", mountState.random)

    for _, category in ipairs(CATEGORIES) do
        if category.check and rows[category.id] then
            bindCheck(category.check, settings[category.check], function(checked)
                settings[category.check] = checked
            end)
        end
    end
end

local function createColors()
    local colors = {}
    for i = 0, COLOR_COUNT - 1 do
        colors[i + 1] = getOutfitColor(i)
    end
    local palette = get("colors")
    palette:setColors(colors)
    palette.onSelectedColorIndexChange = function(_, index)
        if not updating then
            tempOutfit[colorField(colorMode)] = index
            repaintOutfits()
            refresh()
        end
    end

    for _, part in ipairs(COLOR_PARTS) do
        get(part).onClick = function()
            colorMode = part
            updateColors()
        end
    end

    get("copyAll"):setText(tr("Copy\n(all)"))
    get("copyAll").onClick = copyAll
    get("copyColors"):setText(tr("Copy\n(colours)"))
    get("copyColors").onClick = function()
        copyToClipboard(colorsToJson(selected == "mount" and MOUNT_COLORS or nil))
    end
    get("paste").onClick = paste
end

function create(currentOutfit, outfitList, creatureMount, mountList, familiarList, wingList, auraList, effectList,
                shaderList)
    if ignoreNextOutfitWindow and g_clock.millis() < ignoreNextOutfitWindow + 1000 then
        return
    end
    local state = mountState
    destroy()
    mountState = state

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
    for _, data in ipairs({ "outfits", "mounts", "familiars" }) do
        sortEntries(data)
    end

    -- the engine sends a creature that wears the current outfit
    tempOutfit = table.copy(currentOutfit:getOutfit())
    wantedAddons = tempOutfit.addons or 0
    chooseOutfit(tempOutfit.type)
    updateAddons()
    if hasAny("mounts") and not entryOf("mounts", tempOutfit.mount) then
        tempOutfit.mount = ServerData.mounts[1][1] -- one is always chosen; "Mount" says if it is used
    end
    if (tempOutfit.familiar or 0) > 0 and hasAny("familiars") and not entryOf("familiars", tempOutfit.familiar) then
        tempOutfit.familiar = ServerData.familiars[1][1]
    end
    if not tempOutfit.shaders or tempOutfit.shaders == "" then
        tempOutfit.shaders = DEFAULT_SHADER
    end
    if mountState.mounted == nil then
        mountState = { mounted = g_game.getLocalPlayer():isMounted(), random = false }
    end

    window = g_ui.displayUI("outfitwindow")
    selected, colorMode, selectedPreset = "outfit", "head", nil
    clipboardText, clipboardData = nil, nil

    createRows()
    createChecks()
    createColors()
    get("onlyMine").onCheckChange = filterList
    get("search").onTextChange = filterList

    local view = get("view")
    view:setFloorVisible(settings.showFloor == true)
    showCategory("outfit")
    checkClipboard()
    refresh()
    view:setMoving(settings.movement == true)
    clipboardEvent = cycleEvent(checkClipboard, 500)
end

function destroy()
    if not window then
        return
    end
    removeEvent(clipboardEvent)
    clipboardEvent = nil
    closeRename()
    saveSettings()
    settings = {}
    window:destroy()
    window = nil
    checks, rows = {}, {}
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
        presets = {}
    }
end

function accept()
    if not window or not canConfirm() then
        return
    end
    -- the mount is sent even on foot: the last argument says that it is only chosen
    g_game.changeOutfit(table.copy(tempOutfit), checks.randomMount:isChecked(), not checks.mountShown:isChecked())
    destroy()
end

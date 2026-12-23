-- Character tab (character1410.otui). It replaces, at the end of this file, the functions of the old screen in
-- character.lua, which still holds the shared helpers.
local UI = nil
local ICONS = "/game_cyclopedia/images/character/"
local OPCODE_CHARACTER_INFO = 218

local state = {
    view = nil,        -- key of the selected menu entry
    group = nil,       -- expanded menu group
    items = {},
    itemFilters = { inventory = true },
    itemSearch = "",
    appearances = {},
    appearanceType = "outfits",
    appearanceSource = "all", -- all, standard, quest or store
    achievements = { points = 0, unlocked = {} },
    achievementFilter = "accomplished",
    achievementSort = "Alphabetically",
    titles = { current = 0, list = {} },
    titleFilter = "all",
    titleSearch = "",
    titleSelected = nil,
    loyaltyTitle = nil,
    inspection = nil,
    history = { page = 1, pages = 1 },
    target = nil,      -- character of another list (Social dialog): { id, name }; nil is the own character
    own = true,        -- own character: Store Summary and Character Titles
    base = nil,        -- name, vocation, level, outfit and title of the target (0xDA type 0)
    pendingBases = 0   -- answers of type 0 still to come; until the last one the data is of the previous character
}
-- official texts of the errors of 0xDA (client.en.qm)
local INFO_ERRORS = {
    [1] = "No data available at the moment. Please try again later. " ..
        "Note that it takes approximately 15 minutes if this character has recently logged out from a game world.",
    [2] = "You are not allowed to see this character's data.",
    [3] = "You are not allowed to inspect this character."
}

local ELEMENTS = {
    [0] = "Physical", "Fire", "Earth", "Energy", "Ice", "Holy", "Death", "Healing", "Drowning", "Life Drain",
    "Mana Drain", "Agony"
}
local SKILL_NAMES = {
    [1] = "Magic Level", [6] = "Shielding", [7] = "Distance Fighting", [8] = "Sword Fighting",
    [9] = "Club Fighting", [10] = "Axe Fighting", [11] = "Fist Fighting", [13] = "Fishing"
}

local function alive()
    return UI ~= nil and not UI:isDestroyed()
end

local function info(type, a, b)
    if g_game.isOnline() then
        local id = state.target and state.target.id or 0
        if a then
            g_game.requestCharacterInfo(id, type, a, b)
        else
            g_game.requestCharacterInfo(id, type)
        end
    end
end

local function elementName(id)
    return ELEMENTS[id] and tr(ELEMENTS[id]) or "?"
end

local function percentText(value, sign)
    local number = math.floor(value * 10000 + 0.5) / 100
    return (sign and number >= 0 and "+" or "") .. number .. "%"
end

local function clock(minutes)
    return string.format("%02d:%02d", math.floor(minutes / 60), minutes % 60)
end

-- left box ------------------------------------------------------------------------------------------
local function updateTargetBox()
    local box, base = UI.CharacterBox, state.base
    local known = base ~= nil and base.outfit.type ~= 0
    box.Outfit:setVisible(known)
    box.Unknown:setVisible(not known)
    if known then
        box.Outfit:setOutfit(base.outfit)
    end
    box:setText(base and base.name or tr("Loading..."))
    box.Info:setText(base and tr("Level %d", base.level) .. "\n" .. base.vocation or "")
    box.Title:setText(base and base.title or "")
end

local function updateCharacterBox()
    if not alive() then
        return
    end
    if state.target then
        return updateTargetBox()
    end
    local player = g_game.getLocalPlayer()
    if not player then
        return
    end
    local box = UI.CharacterBox
    box:setText(player:getName())
    box.Outfit:setOutfit(player:getOutfit())
    box.Info:setText(tr("Level %d", player:getLevel()) .. "\n" .. (player:getVocationNameByClientId()))
    local title = ""
    for _, entry in ipairs(state.titles.list) do
        if entry.id == state.titles.current then
            title = entry.name
        end
    end
    box.Title:setText(title)
end

-- menu ----------------------------------------------------------------------------------------------
local MENU = {
    { key = "general", text = "General Stats", icon = "icon-character-generalstats", subs = {
        { key = "stats", text = "Character Stats", icon = "icon-character-generalstats-overview" },
        { key = "offence", text = "Offence Stats", icon = "icon-character-generalstats-offence" },
        { key = "defence", text = "Defence Stats", icon = "icon-character-generalstats-defence" },
        { key = "misc", text = "Misc. Stats", icon = "icon-character-generalstats-misc" }
    } },
    { key = "battle", text = "Battle Results", icon = "icon-character-battleresults", subs = {
        { key = "deaths", text = "Recent Deaths", icon = "icon-character-battleresults-recentdeaths" },
        { key = "kills", text = "Recent PvP Kills", icon = "icon-character-battleresults-recentpvpkills" }
    } },
    { key = "achievements", text = "Achievements", icon = "icon-character-achievement" },
    { key = "items", text = "Item Summary", icon = "icon-character-items" },
    { key = "appearances", text = "Appearances", icon = "icon-character-outfitsmounts" },
    { key = "store", text = "Store Summary", icon = "icon-character-store", own = true },
    { key = "titles", text = "Character Titles", icon = "icon-character-titles", own = true }
}

local VIEWS = {
    inspect = "Inspect", stats = "Stats", offence = "Columns", defence = "Columns", misc = "Columns",
    deaths = "History", kills = "History", achievements = "Achievements", items = "Items",
    appearances = "Appearances", store = "Store", titles = "Titles"
}

local selectView, buildMenu

local function menuButton(parent, entry, selected, arrow)
    local button = g_ui.createWidget("CharMenuButton", parent)
    button:setId(entry.key)
    button:setText(tr(entry.text))
    button.Icon:setImageSource(ICONS .. entry.icon)
    button:setOn(selected)
    if selected then
        button.Arrow:setImageSource("/images/ui/icon-arrow7x7-right")
    elseif arrow then
        button.Arrow:setImageSource("/images/ui/icon-arrow7x7-down")
    end
    return button
end

buildMenu = function()
    UI.Menu.Groups:destroyChildren()
    for _, entry in ipairs(MENU) do
        if entry.own and not state.own then
            break -- the last two, only of the own character
        end
        local group = g_ui.createWidget("CharMenuGroup", UI.Menu.Groups)
        local expanded = entry.subs and state.group == entry.key
        local button = menuButton(group, entry, not entry.subs and state.view == entry.key,
            entry.subs and not expanded)
        button.onClick = function()
            if entry.subs then
                state.group = entry.key
                selectView(entry.subs[1].key)
            else
                state.group = nil
                selectView(entry.key)
            end
        end
        if expanded then
            for _, sub in ipairs(entry.subs) do
                local child = menuButton(group, sub, state.view == sub.key, false)
                child.onClick = function()
                    selectView(sub.key)
                end
            end
        end
        group:setHeight(2 + 20 * (expanded and 1 + #entry.subs or 1))
    end
end

-- inspection ----------------------------------------------------------------------------------------
local SLOTS = {
    { InventorySlotHead, 41, 5 }, { InventorySlotNeck, 5, 22 }, { InventorySlotBack, 77, 22 },
    { InventorySlotBody, 41, 39 }, { InventorySlotLeft, 5, 58 }, { InventorySlotRight, 77, 58 },
    { InventorySlotFinger, 5, 93 }, { InventorySlotLeg, 41, 75 }, { InventorySlotAmmo, 77, 93 },
    { InventorySlotFeet, 41, 111 }
}

local renderInspection

-- labels of the character details, which the server sends in English; any other one (item details) stays as it came
local DETAIL_LABELS = {
    ["Character Title"] = true, ["Level"] = true, ["Vocation"] = true, ["Loyalty Title"] = true, ["Married to"] = true
}
local function detailLabel(key)
    local slot = key:match("^Active Prey (%d+)$")
    if slot then
        return tr("Active Prey %s", slot)
    end
    return DETAIL_LABELS[key] and tr(key) or key
end

-- image of an empty slot
local EMPTY_SLOTS = {
    [InventorySlotHead] = "head", [InventorySlotNeck] = "neck", [InventorySlotBack] = "back",
    [InventorySlotBody] = "torso", [InventorySlotRight] = "right-hand", [InventorySlotLeft] = "left-hand",
    [InventorySlotLeg] = "legs", [InventorySlotFeet] = "feet", [InventorySlotFinger] = "finger",
    [InventorySlotAmmo] = "hip"
}

local function selectEquipment(slot)
    state.inspectionSlot = slot
    for _, cell in ipairs(UI.Inspect.Equipment:getChildren()) do
        cell:setOn(cell.slot == slot)
    end
    renderInspection()
end

local function buildEquipment()
    local panel = UI.Inspect.Equipment
    panel:destroyChildren()
    local player = g_game.getLocalPlayer()
    for _, slot in ipairs(SLOTS) do
        local id, x, y = slot[1], slot[2], slot[3]
        local widget = g_ui.createWidget("CharItemCell", panel)
        widget:setSize({ width = 34, height = 34 })
        widget:addAnchor(AnchorTop, "parent", AnchorTop)
        widget:addAnchor(AnchorLeft, "parent", AnchorLeft)
        widget:setMarginTop(y)
        widget:setMarginLeft(x)
        widget.Amount:setText("")
        widget.slot = id
        widget.Item:setPhantom(true)
        widget.onClick = function()
            -- the descriptions come with the answer of the inspection request
            if state.inspectionItems and state.inspectionItems[id] then
                selectEquipment(id)
            end
        end
        local item
        if state.target then
            local entry = state.inspectionItems and state.inspectionItems[id]
            item = entry and entry.item
        else
            item = player and player:getInventoryItem(id)
        end
        if item then
            widget.Item:setItem(item)
        else
            local image = EMPTY_SLOTS[id]
            widget.Item:setVisible(false)
            if image then
                local icon = g_ui.createWidget("UIWidget", widget)
                icon:addAnchor(AnchorHorizontalCenter, "parent", AnchorHorizontalCenter)
                icon:addAnchor(AnchorVerticalCenter, "parent", AnchorVerticalCenter)
                icon:setSize({ width = 32, height = 32 })
                icon:setImageSource("/images/inventory/inventory-" .. image)
                icon:setPhantom(true)
            end
        end
    end
end

function renderInspection()
    if not alive() then
        return
    end
    local player = g_game.getLocalPlayer()
    local target = state.target
    if not player or (target and not state.base) then
        return
    end
    local view = UI.Inspect
    view.InspectLabel:setText(tr("You are inspecting: %s", target and state.base.name or player:getName()))
    view.BigOutfit:setOutfit(target and state.base.outfit or player:getOutfit())

    local selected = state.inspectionSlot and state.inspectionItems and state.inspectionItems[state.inspectionSlot]
    local rows = state.inspection
    if selected then
        view.InspectLabel:setText(tr("You are inspecting: %s", selected.name))
        rows = {}
        for _, d in ipairs(selected.descriptions or {}) do
            table.insert(rows, { key = d.detail or d.key or d[1], value = d.description or d.value or d[2] })
        end
    elseif not rows then
        rows = {
            { key = "Level", value = tostring(target and state.base.level or player:getLevel()) },
            { key = "Vocation", value = target and state.base.vocation or player:getVocationNameByClientId() }
        }
        if state.loyaltyTitle then
            table.insert(rows, { key = "Loyalty Title", value = state.loyaltyTitle })
        end
    end

    local list = view.Details.list
    list:destroyChildren()
    for _, entry in ipairs(rows) do
        local row = g_ui.createWidget("CharDetailRow", list)
        row.Title:setText(detailLabel(entry.key or "") .. ":")
        row.Value:setText(entry.value)
        local height = math.max(14, row.Value:getTextSize().height)
        row.Value:setHeight(height + 2)
        row:setHeight(height + 6)
    end
end

local function showEquipment(equipment)
    UI.Inspect.Equipment:setVisible(equipment)
    UI.Inspect.BigOutfit:setVisible(not equipment)
    local button = UI.Inspect.DetailsButton
    button.Icon:setImageSource("/game_cyclopedia/images/icon-" .. (equipment and "playerdetails" or "equipmentdetails"))
    button:setTooltip(equipment and tr("Show Outfit") or tr("Show Equipment"))
end

-- character stats ------------------------------------------------------------------------------------
-- id, label, y of the label, has a bar, style
local MAIN_ROWS = {
    { "level", "Level", 4, true }, { "experience", "Experience", 29 }, { "xprate", "XP Gain Rate", 47 },
    { "health", "Hit Points", 86 }, { "mana", "Mana", 104 }, { "soul", "Soul Points", 122 },
    { "capacity", "Capacity", 140 }, { "speed", "Speed", 158 }, { "food", "Food", 176 },
    { "stamina", "Stamina", 194, true }, { "trainer", "Offline Training", 219, true },
    { "accountStatus", "Account Status:", 261 }, { "accountOnline", "Account Online:", 279, false, "CharOnlineRow" },
    { "loyalty", "Loyalty Title:", 297 }
}
-- label, client skill id (nil = magic level), icon in icons-skills
local SKILLS = {
    { "Magic", nil, 3 }, { "Fist", Skill.Fist, 0 }, { "Club", Skill.Club, 5 }, { "Sword", Skill.Sword, 4 },
    { "Axe", Skill.Axe, 6 }, { "Distance", Skill.Distance, 2 }, { "Shielding", Skill.Shielding, 7 },
    { "Fishing", Skill.Fishing, 8 }
}

local function buildStats()
    local rows = UI.Stats.Left.Rows
    rows:destroyChildren()
    for _, spec in ipairs(MAIN_ROWS) do
        local row = g_ui.createWidget(spec[5] or "CharMainRow", rows)
        row:setId(spec[1])
        row:addAnchor(AnchorTop, "parent", AnchorTop)
        row:addAnchor(AnchorLeft, "parent", AnchorLeft)
        row:addAnchor(AnchorRight, "parent", AnchorRight)
        row:setMarginTop(spec[3])
        row:setHeight(spec[4] and 20 or 14)
        row.Name:setText(tr(spec[2]))
        row.Value:setText("-")
        if row.Bar then
            row.Bar:setVisible(spec[4] == true)
        end
    end

    for _, y in ipairs({ 73, 250 }) do
        local line = g_ui.createWidget("CharSeparator", rows)
        line:setId("line" .. y)
        line:addAnchor(AnchorTop, "parent", AnchorTop)
        line:addAnchor(AnchorLeft, "parent", AnchorLeft)
        line:addAnchor(AnchorRight, "parent", AnchorRight)
        line:setMarginTop(y)
        line:setMarginLeft(1)
    end

    local boost = g_ui.createWidget("CharBoostButton", rows)
    boost:setVisible(state.target == nil)
    boost.onClick = function()
        modules.game_store.openCategoryLink(StoreCategoryLink.XpBoost)
    end

    local skills = UI.Stats.Right.Skills
    skills:destroyChildren()
    for index, spec in ipairs(SKILLS) do
        local row = g_ui.createWidget("CharSkillRow", skills)
        row:setId("skill" .. index)
        row.Name:setText(tr(spec[1]))
        row.Value:setText("-")
        row.Icon:setImageClip({ x = spec[3] * 9, y = 0, width = 9, height = 9 })
        row.Bar:setPercent(0)
    end
end

-- above (positive) or below (negative) the base value; nothing to compare with keeps the plain text
local function percentToGo(percent)
    if percent > 99 then
        return tr("You have less than 1 percent to go")
    end
    return tr("You have %s percent to go", 100 - percent)
end

local function setModifier(label, value, base)
    local known = base ~= nil and base > 0
    label:setOn(known and value > base)
    label:setChecked(known and value < base)
end

local function setRow(id, value, percent, barColor, tooltip)
    local row = UI.Stats.Left.Rows:getChildById(id)
    if not row then
        return nil
    end
    row.Value:setText(value)
    if percent then
        row.Bar:setPercent(math.floor(math.max(0, math.min(100, percent))))
        if barColor then
            row.Bar:setFillColor(barColor)
        end
        row.Bar:setTooltip(tooltip or string.format("%d%%", percent))
    end
    return row
end

local function setSkill(index, level, base, percent)
    local row = UI.Stats.Right.Skills:getChildById("skill" .. index)
    row.Value:setText(tostring(level))
    setModifier(row.Value, level, base)
    if base and base > 0 and level ~= base then
        row:setTooltip(base .. (level > base and " +" or " ") .. level - base)
    else
        row:removeTooltip()
    end
    row.Bar:setPercent(math.floor(percent))
    row.Bar:setTooltip(percentToGo(percent))
end

-- extra: Daily Reward boost, its seconds left and Calendar bonus
local function loadStats(data, skills, _, extra)
    local player = g_game.getLocalPlayer()
    if not alive() or not player then
        return
    end
    setRow("level", comma_value(data.level), data.levelPercent, "#c00000", percentToGo(data.levelPercent))
    setRow("experience", comma_value(state.target and data.experience or player:getExperience()))
    extra = extra or { 0, 0, 0 }
    local _, rateTooltip, rate = modules.game_skills.getXpGain({
        base = data.baseExpGain, lowLevel = data.lowLevelExpBonus or 0, storeBoost = data.XpBoostPercent,
        dailyBoost = extra[1], calendar = extra[3], stamina = data.staminaExpBonus or 100,
        storeTime = data.XpBoostBonusRemainingTime or 0, dailyTime = extra[2], staminaMinutes = data.staminaMinutes,
        premium = not state.target and player:isPremium()
    })
    local rateRow = setRow("xprate", rate .. "%")
    rateRow:setPhantom(false)
    rateRow:setTooltip(rateTooltip)
    setRow("health", comma_value(data.maxHealth))
    setRow("mana", comma_value(data.mana))
    setRow("soul", tostring(data.soul))
    -- the packet has the capacity in hundredths
    setRow("capacity", comma_value(math.floor(state.target and data.freeCapacity / 100 or player:getFreeCapacity())))
    setModifier(setRow("speed", comma_value(math.floor(data.speed))).Value, data.speed, data.baseSpeed)
    setRow("food", string.format("%02d:%02d", math.floor(data.regenerationCondition / 3600),
        math.floor(data.regenerationCondition % 3600 / 60)))
    setRow("stamina", clock(data.staminaMinutes), 100 * data.staminaMinutes / 2520,
        data.staminaMinutes > 2400 and "#00ff00" or (data.staminaMinutes > 840 and "#ffa500" or "#c00000"),
        tr("You have %s left", clock(data.staminaMinutes)))
    setRow("trainer", clock(data.offlineTrainingTime), 100 * data.offlineTrainingTime / 720, "#c00000")

    setSkill(1, data.magicLevel, data.baseMagicLevel, data.magicLevelPercent / 100)
    for index = 2, #SKILLS do
        local entry = skills[SKILLS[index][2] + 1]
        if entry then
            setSkill(index, entry[1], entry[2], entry[3])
        end
    end
end

local function loadBadges(showAccountInformation, online, premium, loyaltyTitle, badges)
    if not alive() then
        return
    end
    -- accountInfos.canShowAccountInfos of CharacterInfoDialog.qml: the owner may keep the account to itself
    local shown = showAccountInformation ~= 0
    for _, id in ipairs({ "line250", "accountStatus", "accountOnline", "loyalty" }) do
        UI.Stats.Left.Rows:getChildById(id):setVisible(shown)
    end
    UI.Stats.Right.BadgesTitle:setVisible(shown and #badges > 0)
    UI.Stats.Right.Badges:setVisible(shown and #badges > 0)
    state.loyaltyTitle = loyaltyTitle ~= "" and loyaltyTitle or (shown and tr("None") or nil)
    setRow("accountStatus", premium == 1 and tr("premium") or tr("free")).Value:setOn(premium == 1)
    setRow("accountOnline", online == 1 and tr("online") or tr("offline")).Value:setOn(online == 1)
    setRow("loyalty", state.loyaltyTitle)

    local list = UI.Stats.Right.Badges.list
    list:destroyChildren()
    local row
    for index, badge in ipairs(badges) do
        if (index - 1) % 3 == 0 then
            row = g_ui.createWidget("UIWidget", list)
            row:setHeight(68)
        end
        local cell = g_ui.createWidget("CharBadge", row)
        cell:addAnchor(AnchorTop, "parent", AnchorTop)
        cell:addAnchor(AnchorLeft, "parent", AnchorLeft)
        cell:setMarginTop(2)
        cell:setMarginLeft(5 + ((index - 1) % 3) * 74)
        cell:setImageClip({ x = (badge[1] - 1) * 64, y = 0, width = 64, height = 64 })
        cell:setTooltip(badge[2])
    end
    renderInspection()
end

-- offence, defence and misc columns ------------------------------------------------------------------
-- Sources of a combat value (ECombatStatSource of the official client), in the order the page lists them
local TACTICS_TOOLTIP = "This bonus is permanently active."
local EQUIPMENT_TOOLTIP = "Modifying effects come from all worn equipment, excluding imbuements."
local WHEEL_TOOLTIP = "Sources include all unlocked perks from your Wheel of Destiny."
local FLAT_TOOLTIP = "This flat bonus is the main source of your character's power, added to most of the damage and healing values you cause."
local SOURCES = {
    { key = "flat", name = "Flat Bonus", tooltip = FLAT_TOOLTIP },
    { key = "level", name = "Character Level" },
    { key = "equipment", name = "Equipment", tooltip = EQUIPMENT_TOOLTIP },
    { key = "amplification", name = "Amplification" },
    { key = "imbuement", name = "Imbuement" },
    { key = "skill", name = "Skill" },
    { key = "wheel", name = "Wheel of Destiny", tooltip = WHEEL_TOOLTIP },
    { key = "concoction", name = "Concoction" },
    { key = "event", name = "Event Bonus" },
    { key = "tactics", name = "Offensive Tactics", tooltip = TACTICS_TOOLTIP },
    -- the Shielding skill and the defence value have the same name in some languages
    { key = "defence", name = "Defence", from = "from Defence" },
    { key = "calendar", name = "Ann. Calendar", tooltip = "Anniversary Calendar" }
}
-- the mitigation has its own order: the two sums first, then the multipliers
local MITIGATION_SOURCES = { "defence", "skill", "equipment", "wheel", "tactics" }
local MITIGATION_SUMS = { defence = true, skill = true }
-- caption of each augment type; the types in AUGMENT_WITHOUT_VALUE only show the caption
local AUGMENTS = {
    "Mana Cost", "Base Damage", "Healing", "Duration increased", "Additional Targets", "Cooldown",
    "Secondary group cooldown", "Affected area enlarged", "Increased Damage Reduction", "Range",
    "Affected area enlarged", "Enhanced effect", "Increased skill", "Life Leech", "Mana Leech",
    "Critical Extra Damage", "Critical Hit Chance", nil, "Expanded Shape", "Reduced Delay",
    "damage from the next hostile auto attack"
}
local AUGMENT_WITHOUT_VALUE = { [4] = true, [8] = true, [11] = true, [12] = true, [19] = true }
local AUGMENT_PLAIN = { [1] = true, [5] = true, [6] = true, [7] = true, [10] = true, [20] = true }
local AUGMENT_SECONDS = { [6] = true, [7] = true, [20] = true }

local function column(side)
    return UI.Columns[side].list
end

local function line(side)
    if column(side):getChildCount() > 0 then
        g_ui.createWidget("CharLine", column(side))
    end
end

local function describe(row, text)
    if text and text ~= "" then
        row:setPhantom(false)
        row:setTooltip(text)
    end
end

local function stat(side, name, value, element, tooltip)
    local row = g_ui.createWidget("CharStatRow", column(side))
    row.Name:setText(name)
    row.Value:setText(value or "")
    if name:find("\n", 1, true) then
        row:setHeight(32)
        row.Name:setHeight(28)
    end
    if element and Cyclopedia.clientCombat[element] then
        row.Icon:setImageSource(Cyclopedia.clientCombat[element].path)
        -- the value stays left of the icon
        row.Value:setMarginRight(19)
    end
    describe(row, tooltip)
    return row
end

local function indented(side, name, value, element, tooltip)
    local row = stat(side, name, value, element, tooltip)
    row.Name:setMarginLeft(14)
    return row
end

-- "from Equipment"; the skill has its own name
local function fromSource(source, skillType)
    if source.from then
        return tr(source.from)
    end
    return tr("from %s", tr(source.key == "skill" and SKILL_NAMES[skillType] or source.name))
end

-- lines of the sources with a value, in the official order
local function sourceLines(values, isPercent, skillType)
    local lines = {}
    for _, source in ipairs(SOURCES) do
        local value = values[source.key]
        if value and value ~= 0 then
            table.insert(lines, {
                value = isPercent and percentText(value, true) or comma_value(value),
                name = fromSource(source, skillType),
                tooltip = source.tooltip and tr(source.tooltip)
            })
        end
    end
    return lines
end

-- CharacterCombatStatBlock.qml: the value and, when there are two or more (or always), the lines of its sources
local function block(side, name, total, options)
    options = options or {}
    local lines = options.lines or {}
    if options.margin ~= false then
        line(side)
    end
    local row = (options.indent and indented or stat)(side, name, total, options.element, options.tooltip)
    if #lines > 1 or options.always then
        for _, entry in ipairs(lines) do
            local source = g_ui.createWidget("CharSubRow", column(side))
            source.Value:setText(entry.value)
            source.Name:setText(entry.name)
            if options.indent then
                source.Value:setMarginLeft(14)
            end
            -- a name that does not fit in the column is complete in the tooltip
            local room = column(side):getWidth() - source.Value:getWidth() - (options.indent and 40 or 30)
            local tooltip = entry.tooltip or ""
            if source.Name:getTextSize().width > room then
                tooltip = entry.name .. (tooltip ~= "" and "\n" .. tooltip or "")
            end
            describe(source, tooltip)
        end
    end
    return row
end

-- block of a percentage: hidden while the total is zero
local function percentBlock(side, name, total, values, tooltip, options)
    if not total or total == 0 then
        return
    end
    options = options or {}
    options.lines = options.lines or sourceLines(values or {}, true)
    options.tooltip = tooltip and tr(tooltip, percentText(total):sub(1, -2))
    return block(side, name, percentText(total, true), options)
end

-- block that only has lines ("Critical Chance by Type"): hidden without any
local function linesBlock(side, name, lines, tooltip, options)
    if #lines == 0 then
        return
    end
    options = options or {}
    options.lines, options.always, options.tooltip = lines, true, tooltip and tr(tooltip)
    return block(side, name, options.total or "", options)
end

local function gainBlock(side, name, value, tooltip)
    if value and value > 0 then
        block(side, tr(name), "+" .. comma_value(value), { tooltip = tr(tooltip) })
    end
end

local function fitColumns()
    for _, side in ipairs({ "Left", "Right" }) do
        local height = 0
        for _, child in ipairs(column(side):getChildren()) do
            height = height + child:getHeight()
        end
        local overflows = height > 411
        UI.Columns[side].bar:setVisible(overflows)
        column(side):setMarginRight(overflows and 12 or 0)
    end
end

local function resetColumns()
    column("Left"):destroyChildren()
    column("Right"):destroyChildren()
    -- fitted again once the rows are in
    addEvent(function()
        if alive() then
            fitColumns()
        end
    end)
end

-- extra critical chance or damage of a kind of attack
local function criticalByType(elements, runes, autoAttack)
    local lines = {}
    local function add(value, name)
        if value and value ~= 0 then
            table.insert(lines, { value = percentText(value, true), name = tr("for %s", name) })
        end
    end
    for _, entry in ipairs(elements or {}) do
        add(entry.value, tr("%s Spells and Runes", elementName(entry.element)))
    end
    add(runes, tr("Offensive Runes"))
    add(autoAttack, tr("Auto-Attack"))
    return lines
end

-- "12 from Sword Fighting": extra damage or healing worth a part of the skill
local function skillBonus(entries, tooltip)
    local lines, total = {}, 0
    for _, entry in ipairs(entries or {}) do
        local skill = tr(SKILL_NAMES[entry.skillId] or "Skill")
        total = total + entry.valueB
        table.insert(lines, {
            value = "+" .. comma_value(entry.valueB),
            name = tr("from %s", skill),
            tooltip = tr(tooltip, percentText(entry.valueA):sub(1, -2), skill)
        })
    end
    return lines, "+" .. comma_value(total)
end

-- neighbour distances with the same chance share a line; a single chance is the value itself
local function accuracyLines(entries)
    local groups = {}
    for _, entry in ipairs(entries or {}) do
        local last = groups[#groups]
        if last and last.chance == entry.chance and last.to == entry.range - 1 then
            last.to = entry.range
        else
            table.insert(groups, { from = entry.range, to = entry.range, chance = entry.chance })
        end
    end
    local lines = {}
    for _, group in ipairs(groups) do
        local range = group.from == group.to and tr("Range %s", group.from) or
            tr("Range %s - %s", group.from, group.to)
        table.insert(lines, { value = percentText(group.chance or 0), name = tr("from %s", range) })
    end
    return lines
end

local function loadOffence(data)
    if not alive() or state.view ~= "offence" then
        return
    end
    resetColumns()
    block("Left", tr("Flat Damage and Healing"), comma_value(data.flatDamage or 0), {
        tooltip = tr(FLAT_TOOLTIP),
        lines = sourceLines({ level = data.flatDamageBase, wheel = data.flatDamageWheel })
    })
    block("Left", tr("Attack Value"), comma_value(data.weaponAttack or 0), {
        element = data.weaponElement,
        tooltip = tr("This is your character's basic attack power whenever you enter a fight with a weapon or your fists. It does not apply to any spells you cast. The attack value is calculated from the weapon's attack value, the corresponding weapon skill, the bonus received from the Revelation Perks and the player's level. The value represents the average damage you would inflict on a creature which had no kind of defence or protection."),
        lines = sourceLines({ flat = data.weaponFlatModifier, equipment = data.weaponDamage,
            skill = data.weaponSkillLevel, tactics = data.weaponSkillModifier }, false, data.weaponSkillType)
    })
    if (data.weaponElementDamage or 0) > 0 then
        block("Left", tr("Converted Damage"), percentText(data.weaponElementDamage), {
            element = data.weaponElementType,
            tooltip = tr("%s of your attack value will be converted into %s damage.",
                percentText(data.weaponElementDamage), elementName(data.weaponElementType))
        })
    else
        block("Left", tr("Converted Damage"), tr("None"), {
            tooltip = tr("Your attack value will not be converted into other damage.")
        })
    end
    percentBlock("Left", tr("Life Leech"), data.lifeLeechTotal, { equipment = data.lifeLeechEquipament,
        imbuement = data.lifeLeechImbuement, wheel = data.lifeLeechWheel, event = data.lifeLeechEventBonus },
        "You get %s%% of the damage dealt as hit points")
    gainBlock("Left", "Life Gain on Hit", data.lifeGainHit, "Gain hit points on bloody hits.")
    gainBlock("Left", "Life Gain on Kill", data.lifeGainKill, "Gain hit points when you kill an enemy.")
    percentBlock("Left", tr("Mana Leech"), data.manaLeechTotal, { equipment = data.manaLeechEquipament,
        imbuement = data.manaLeechImbuement, wheel = data.manaLeechWheel, event = data.manaLeechEventBonus },
        "You get %s%% of the damage dealt as mana")
    gainBlock("Left", "Mana Gain on Hit", data.manaGainHit, "Gain mana on bloody hits.")
    gainBlock("Left", "Mana Gain on Kill", data.manaGainKill, "Gain mana when you kill an enemy.")
    percentBlock("Left", tr("Onslaught"), data.onslaught, { equipment = data.onslaughtBase,
        amplification = data.onslaughtBonus, event = data.onslaughtEventBonus, calendar = data.onslaughtReward },
        "You have a %s%% chance to trigger Onslaught, granting you 60%% increased damage for all attacks.")

    local targets = {}
    if (data.damagePowerfulFoes or 0) ~= 0 then
        table.insert(targets, { value = percentText(data.damagePowerfulFoes, true),
            name = tr("against %s", tr("powerful foes")) })
    end
    for _, entry in ipairs(data.damageSpecificTargets or {}) do
        table.insert(targets, { value = percentText(entry.value, true), name = tr("against %s", entry.name) })
    end
    linesBlock("Left", tr("Damage against specific targets"), targets,
        "Grants additional damage when attacking specific creatures.")

    local lines, total = skillBonus(data.extraDamageSkills, "Auto-attacks deal extra damage equal to %s%% of your %s.")
    linesBlock("Left", tr("Auto-Attack Extra Damage"), lines,
        "Auto-attacks deal extra damage based on a percentage of your skill level.", { total = total })
    lines, total = skillBonus(data.extraDamageSpells, "Spells deal extra damage equal to %s%% of your %s.")
    linesBlock("Left", tr("Extra Spell Damage"), lines,
        "Adds extra spell damage based on a percentage of your skill level.", { total = total })
    lines, total = skillBonus(data.extraHealingSpells, "Spells provide extra healing equal to %s%% of your %s.")
    linesBlock("Left", tr("Extra Spell Healing"), lines,
        "Adds extra spell healing based on a percentage of your skill level.", { total = total })

    local critical = tr("You have a %s%% chance to cause %s%% extra damage",
        percentText(data.critChanceTotal or 0):sub(1, -2), percentText(data.critDamageTotal or 0):sub(1, -2))
    stat("Right", tr("Critical Hit:"), nil, nil, tr("Critical Hits deal more damage than normal attacks. They have a chance to be triggered during combat, inflicting additional damage beyond the standard amount."))
    block("Right", tr("Chance"), percentText(data.critChanceTotal or 0, true), {
        indent = true, margin = false, tooltip = critical,
        lines = sourceLines({ flat = data.critChanceFlat, equipment = data.critChanceEquipament,
            imbuement = data.critChanceImbuement, wheel = data.critChanceWheel,
            concoction = data.critChanceConcoction, event = data.critChanceEvent }, true)
    })
    linesBlock("Right", tr("Critical Chance by Type"),
        criticalByType(data.damageElements, data.offensiveRuneDamage, data.autoAttackDamage),
        "Additional critical hit chances for specific attack types.", { indent = true })
    block("Right", tr("Extra Damage"), percentText(data.critDamageTotal or 0, true), {
        indent = true, tooltip = critical,
        lines = sourceLines({ flat = data.critDamageFlat, equipment = data.critDamageEquipament,
            imbuement = data.critDamageImbuement, wheel = data.critDamageWheel,
            concoction = data.critDamageConcoction }, true)
    })
    linesBlock("Right", tr("Critical Damage by Type"),
        criticalByType(data.critDamageElements, data.critDamageOffensiveRunes, data.critDamageAutoAttack),
        "Additional critical hit damage for specific attack types.", { indent = true })
    percentBlock("Right", tr("Cleave"), data.cleavePercent, nil, "You cause %s%% cleave damage to nearby enemies")

    local accuracy = accuracyLines(data.weaponAccuracy)
    if #accuracy > 0 then
        block("Right", tr("Distance Fighting Accuracy"), #accuracy == 1 and accuracy[1].value or "", {
            lines = accuracy,
            tooltip = tr("Shows your chance to hit creatures with your currently equipped ranged weapon and ammunition. Area of effect ammunition always has a 100%% chance to hit.")
        })
    end
    local shots = {}
    for range, damage in ipairs(data.perfectShotDamage or {}) do
        if damage > 0 then
            table.insert(shots, { value = "+" .. damage, name = tr("from %s", tr("Range %s", range)),
                tooltip = tr("You deal additional +%s damage to enemies at range %s", damage, range) })
        end
    end
    linesBlock("Right", tr("Perfect Shot Damage Bonus:"), shots)
    percentBlock("Right", tr("Damage against targets\nabove 95%% hit points"), data.damageHighHp, nil,
        "%s %% from Weapon Proficiency")
    percentBlock("Right", tr("Damage against targets\nbelow 30%% hit points"), data.damageLowHp, nil,
        "%s %% from Weapon Proficiency")
    percentBlock("Right", tr("Armor Penetration"), data.armorPenetration, nil,
        "%s %% from Weapon Proficiency (max: 100%%)")
    local pierce = {}
    for _, entry in ipairs(data.elementalPierce or {}) do
        table.insert(pierce, { value = percentText(entry.value, true), name = tr("from %s", elementName(entry.element)) })
    end
    linesBlock("Right", tr("Elemental Pierce"), pierce, "Elemental Pierce from Weapon Proficiency")
end

-- defence and skill add up; equipment and wheel multiply the sum ("* 105%") and are left out while they change nothing
local function mitigationLines(data)
    local values = { defence = data.mitigationDefence, skill = data.mitigationSkill,
        equipment = data.mitigationEquipment, wheel = data.mitigationWheel }
    local lines = {}
    for _, key in ipairs(MITIGATION_SOURCES) do
        local value = values[key]
        if value and value ~= 0 and (MITIGATION_SUMS[key] or value ~= 1) then
            local source
            for _, entry in ipairs(SOURCES) do
                source = entry.key == key and entry or source
            end
            table.insert(lines, {
                value = MITIGATION_SUMS[key] and percentText(value, true) or "* " .. percentText(value),
                name = fromSource(source, data.defenseSkillType),
                tooltip = source.tooltip and tr(source.tooltip)
            })
        end
    end
    return lines
end

local function loadDefence(data)
    if not alive() or state.view ~= "defence" then
        return
    end
    resetColumns()
    block("Left", tr("Defence Value"), comma_value(data.defense or 0), {
        tooltip = tr("This is your protection against all physical attacks in close combat as well as all distance physical attacks. The higher the defence value, the less damage you will take from melee physical hits. The defence value is calculated from your shield and/or weapon defence and the corresponding skill. Careful! Your defence value protects you only from hits of two creatures in a single round."),
        lines = sourceLines({ equipment = data.defenseEquipment, skill = data.shieldingSkill,
            wheel = data.defenseWheel }, false, data.defenseSkillType)
    })
    block("Left", tr("Armor Value"), comma_value(data.armor or 0),
        { tooltip = tr("This shows how well your armor protects you from all physical attacks.") })
    if (data.mantra or 0) > 0 then
        block("Left", tr("Mantra Value"), comma_value(data.mantra),
            { tooltip = tr("This shows how well your mantra protects you from all elemental attacks.") })
    end
    percentBlock("Left", tr("Mitigation"), data.mitigation, nil,
        "Mitigation reduces most of the damage you take and varies based on your shielding skill, equipped weapon and any mitigation multipliers acquired in your Wheel of Destiny.",
        { lines = mitigationLines(data) })
    if (data.magicShieldCapacity or 0) > 0 then
        local percent = percentText(data.magicShieldCapacityPercent or 0, true)
        local lines = {}
        if (data.magicShieldCapacityFlat or 0) > 0 then
            table.insert(lines, { value = "+" .. comma_value(data.magicShieldCapacityFlat),
                name = tr("from %s", tr("Direct Bonus")) })
        end
        if (data.magicShieldCapacityPercent or 0) ~= 0 then
            table.insert(lines, { value = percent, name = tr("from %s", tr("Percentage Bonus")) })
        end
        block("Left", tr("Magic Shield Capacity"), "+" .. comma_value(data.magicShieldCapacity), {
            lines = lines,
            tooltip = tr("Your Magic Shield Capacity is increased by +%s and %s%%",
                comma_value(data.magicShieldCapacityFlat or 0), (percent:gsub("[+%%]", "")))
        })
    end
    percentBlock("Left", tr("Dodge"), data.dodgeTotal, { equipment = data.dodgeBase, amplification = data.dodgeBonus,
        event = data.dodgeEvent, wheel = data.dodgeWheel, calendar = data.dodgeReward },
        "When attacked, you have a %s%% chance to trigger Dodge, which will fully mitigate the damage.")
    if (data.reflectPhysical or 0) > 0 then
        block("Left", tr("Damage Reflection Amount"), comma_value(data.reflectPhysical),
            { tooltip = tr("You reflect %s of the taken damage to the attacker", comma_value(data.reflectPhysical)) })
    end

    local note = tr("Note that the damage reduction is calculated from the individual damage reductions of your equipment as well as from bonuses unlocked in the Wheel of Destiny. However, these values are not simply added up. It depends on various factors to which extent the damage reduction is added to your overall damage reduction. For example, the benefit of damage reduction diminishes when wearing equipment with the same damage resistance.")
    stat("Right", tr("Damage Reduction:"), nil, nil, note)
    for _, entry in ipairs(data.resistances or {}) do
        local text = entry.value < 0 and "Any %s damage you receive from attacks is increased by %s%%.\n%s" or
            "Any %s damage you receive from attacks is reduced by %s%%.\n%s"
        local row = indented("Right", elementName(entry.element), percentText(entry.value, true), entry.element,
            tr(text, elementName(entry.element), percentText(math.abs(entry.value)):sub(1, -2), note))
        -- official: negative orange, anything else green
        row.Value:setOn(entry.value >= 0)
        row.Value:setChecked(entry.value < 0)
    end
    if #(data.resistances or {}) == 0 then
        indented("Right", tr("None"), nil, nil, tr("You do not have any damage reduction."))
    end
end

-- "-4s", "+8%", "+1"; the penalty of the next auto attack comes positive and is shown negative
local function augmentValue(kind, value)
    if AUGMENT_WITHOUT_VALUE[kind] then
        return ""
    end
    local shown = kind == 21 and -value or value
    local text = math.floor(shown * (AUGMENT_PLAIN[kind] and 100 or 10000) + 0.5) / 100
    return (shown >= 0 and "+" or "") .. text .. (AUGMENT_PLAIN[kind] and "" or "%") .. (AUGMENT_SECONDS[kind] and "s" or "")
end

-- one block per spell, with its augments below
local function augmentBlocks(side, header, tooltip, list)
    local spells, order = {}, {}
    for _, augment in ipairs(list or {}) do
        if not spells[augment.spellId] then
            local spell = Spells.getSpellDataById(augment.spellId)
            spells[augment.spellId] = { name = spell and spell.name or tr("Spell %s", augment.spellId), augments = {} }
            table.insert(order, spells[augment.spellId])
        end
        table.insert(spells[augment.spellId].augments, augment)
    end
    if #order == 0 then
        return
    end
    table.sort(order, function(a, b) return a.name < b.name end)
    line(side)
    stat(side, tr(header), nil, nil, tr(tooltip))
    for _, spell in ipairs(order) do
        table.sort(spell.augments, function(a, b) return a.type < b.type end)
        local lines = {}
        for _, augment in ipairs(spell.augments) do
            table.insert(lines, { value = augmentValue(augment.type, augment.value),
                name = tr(AUGMENTS[augment.type] or "Unknown") })
        end
        block(side, spell.name, "", { indent = true, margin = false, always = true, lines = lines })
    end
end

local function shortTime(seconds)
    if seconds >= 86400 then
        return math.floor(seconds / 86400) .. "d"
    elseif seconds >= 3600 then
        return math.floor(seconds / 3600) .. "h"
    elseif seconds >= 60 then
        return math.floor(seconds / 60) .. "m"
    end
    return seconds .. "s"
end

-- slots of the active concoctions and of the consumables on cooldown, with the time left
local function itemSlots(side, header, list)
    if not list or #list == 0 then
        return
    end
    line(side)
    stat(side, tr(header))
    local grid = g_ui.createWidget("CharItemGrid", column(side))
    for _, entry in ipairs(list) do
        local slot = g_ui.createWidget("CharItemSlot", grid)
        slot:setItemId(entry.id)
        slot.Time:setText(shortTime(entry.duration))
        local thing = g_things.getThingType(entry.id, ThingCategoryItem)
        local name = thing and thing:getMarketData().name or ""
        local left = clock(math.ceil(entry.duration / 60))
        slot:setTooltip(name ~= "" and name .. ": " .. left or left)
    end
    grid:setHeight(math.ceil(#list / 6) * 39)
end

local function loadMisc(data)
    if not alive() or state.view ~= "misc" then
        return
    end
    resetColumns()
    percentBlock("Left", tr("Momentum"), data.momentumTotal, { equipment = data.momentumBase,
        amplification = data.momentumBonus, wheel = data.momentumWheel, event = data.momentumEvent,
        calendar = data.momentumReward },
        "During combat, you have a %s%% chance to trigger Momentum, which reduces all spell cooldowns by 2 seconds.")
    -- the second and third groups of the packet are Transcendence and Amplification
    percentBlock("Left", tr("Transcendence"), data.dodgeTotal, { equipment = data.dodgeBase,
        amplification = data.dodgeBonus, event = data.dodgeEvent, calendar = data.dodgeReward },
        "During combat, you have a %s%% chance to trigger Transcendence, which transforms your character into a vocation-specific avatar for 7 seconds. While in this form, you will benefit from a 15%% damage reduction and guaranteed critical hits that deal an additional 15%% damage.")
    percentBlock("Left", tr("Amplification"), data.damageReflectionTotal, { equipment = data.damageReflectionBase,
        event = data.damageReflectionEvent, calendar = data.damageReflectionReward },
        "Effects of tiered items are amplified by %s%%.")
    line("Left")
    local blessings = stat("Left", tr("Blessings"),
        string.format("%d/%d", data.haveBlesses or 0, data.totalBlesses or 0), nil,
        tr("You are protected by %s out of %s blessings, which lower your death penalty and item loss.",
            data.haveBlesses or 0, data.totalBlesses or 0))
    blessings.Value:setMarginRight(22)
    blessings.Icon:setSize({ width = 12, height = 12 })
    blessings.Icon:setMarginTop(5)
    blessings.Icon:setImageSource(ICONS ..
        ((data.haveBlesses or 0) > 0 and "button-blessings-green" or "button-blessings-grey"))
    -- the icon opens the Blessings window, which is always of the own character
    if not state.target then
        blessings:setPhantom(false)
        blessings.Icon:setPhantom(false)
        blessings.Icon:setTooltip(tr("Open Blessings dialog"))
        blessings.Icon.onClick = function()
            if modules.game_blessing then
                modules.game_blessing.show()
            end
        end
    end

    augmentBlocks("Left", "Weapon Proficiency Spell Augments",
        "Spell augments granted by the weapon proficiency tree.", data.weaponProficiencyAugments)
    augmentBlocks("Left", "Wheel of Destiny Spell Augments",
        "Spell augments granted by the Wheel of Destiny.", data.wheelAugments)
    augmentBlocks("Left", "Equipment Spell Augments",
        "Spell augments granted by your equipment.", data.equippedAugments)
    itemSlots("Right", "Active Concoctions:", data.concoctions)
    itemSlots("Right", "Consumable Cooldowns:", data.activeFoods)
end

-- deaths and kills ------------------------------------------------------------------------------------
local HISTORY = {
    deaths = { type = 3, columns = { { text = "Date and Time", width = 155 }, { text = "Cause of Death" } } },
    kills = { type = 4, columns = { { text = "Date and Time", width = 155 }, { text = "Description", width = 245 },
        { text = "Status" } } }
}
-- status of a kill: text and cell (official colours of codes 0, 1 and 2)
local PVP_STATUS = {
    [0] = { text = "Justified", style = "CharKillJustified" },
    [1] = { text = "Unjustified", style = "CharKillUnjustified" },
    [2] = { text = "Guild War", style = "CharKillGuildWar" },
    [3] = { text = "Unjustified" }
}

local function buildHistory(kind)
    local history = UI.History.Table
    history:clearData()
    local columns = {}
    for _, column in ipairs(HISTORY[kind].columns) do
        table.insert(columns, { text = tr(column.text), width = column.width })
    end
    history:setColumns(columns)
end

local function updatePaging()
    local view = UI.History
    view.Page:setText(tr("Page %d / %d", state.history.page, state.history.pages))
    view.Previous:setEnabled(state.history.page > 1)
    view.Next:setEnabled(state.history.page < state.history.pages)
end

local function requestHistory(page)
    state.history.page = page
    info(HISTORY[state.view].type, 23, page)
end

local function loadHistory(kind, page, pages, entries)
    if not alive() or state.view ~= kind then
        return
    end
    state.history.page, state.history.pages = math.max(1, page), math.max(1, pages)
    local history = UI.History.Table
    history:clearData()
    for _, entry in ipairs(entries) do
        local cells = { os.date("%Y-%m-%d, %H:%M:%S", entry.timestamp), entry.text, entry.status }
        history:addRow(cells):setTooltip(entry.text)
    end
    updatePaging()
end

-- achievements ----------------------------------------------------------------------------------------
local function addStars(parent, grade)
    parent:destroyChildren()
    for _ = 1, grade do
        local star = g_ui.createWidget("UIWidget", parent)
        star:setSize({ width = 11, height = 11 })
        star:setImageSource(ICONS .. "icon-achievement")
    end
end

local function achievementData(id)
    local unlocked = state.achievements.unlocked[id]
    local fixed = ACHIEVEMENTS[id] or {}
    return {
        id = id,
        name = unlocked and unlocked.name or fixed.name or tr("Achievement %s", id),
        description = unlocked and unlocked.description or fixed.description or "",
        grade = unlocked and unlocked.grade or fixed.grade or 1,
        secret = (unlocked and unlocked.secret) or fixed.secret == true,
        timestamp = unlocked and unlocked.timestamp
    }
end

local function setCount(bar, done, total)
    bar:setValue(math.min(done, total), 0, math.max(total, 1))
    bar.label:setText(done .. "/" .. total)
end

local function renderAchievements()
    if not alive() then
        return
    end
    local view = UI.Achievements
    local data = state.achievements

    local totalRegular, totalSecret = 0, 0
    for _, fixed in pairs(ACHIEVEMENTS) do
        if fixed.secret then
            totalSecret = totalSecret + 1
        else
            totalRegular = totalRegular + 1
        end
    end
    local grades, regular, secret = { 0, 0, 0, 0 }, 0, 0
    for id in pairs(data.unlocked) do
        local entry = achievementData(id)
        grades[entry.grade] = (grades[entry.grade] or 0) + 1
        if entry.secret then
            secret = secret + 1
        else
            regular = regular + 1
        end
    end

    view.Points:setText(tr("Achievement Points: %s", data.points))
    describe(view.Points, tr("Achievement Points are awarded based on Achievement Grade:\n- Grade 1: 1-3 points\n- Grade 2: 4-6 points\n- Grade 3: 7-9 points\n- Grade 4: 10 and more points"))
    view.Grades:destroyChildren()
    for grade = 1, 4 do
        local row = g_ui.createWidget("UIWidget", view.Grades)
        row:setHeight(13)
        local stars = g_ui.createWidget("UIWidget", row)
        stars:addAnchor(AnchorTop, "parent", AnchorTop)
        stars:addAnchor(AnchorRight, "parent", AnchorLeft)
        stars:setMarginRight(-45)
        stars:setSize({ width = 44, height = 11 })
        local layout = UIHorizontalLayout.create(stars)
        layout:setAlignRight(true)
        stars:setLayout(layout)
        addStars(stars, grade)
        local label = g_ui.createWidget("CharLabel", row)
        label:addAnchor(AnchorTop, "parent", AnchorTop)
        label:addAnchor(AnchorLeft, "parent", AnchorLeft)
        label:setMarginLeft(48)
        label:setText(tr("Grade %d: %d", grade, grades[grade]))
    end
    setCount(view.Regular, regular, totalRegular)
    setCount(view.Secret, secret, totalSecret)

    local entries = {}
    if state.achievementFilter ~= "locked" then
        for id in pairs(data.unlocked) do
            table.insert(entries, achievementData(id))
        end
    end
    if state.achievementFilter ~= "accomplished" then
        for id, fixed in pairs(ACHIEVEMENTS) do
            -- locked secret achievements stay hidden
            if not data.unlocked[id] and not fixed.secret then
                table.insert(entries, achievementData(id))
            end
        end
    end
    table.sort(entries, function(a, b)
        if state.achievementSort == "By Grade" and a.grade ~= b.grade then
            return a.grade > b.grade
        elseif state.achievementSort == "By Unlock Date" and (a.timestamp or 0) ~= (b.timestamp or 0) then
            return (a.timestamp or 0) > (b.timestamp or 0)
        end
        return a.name:lower() < b.name:lower()
    end)

    local list = view.List.list
    list:destroyChildren()
    for _, entry in ipairs(entries) do
        local card = g_ui.createWidget("CharAchievement", list)
        addStars(card.Stars, entry.grade)
        g_ui.createWidget("CharAchievementName", card.Header):setText(entry.name)
        if entry.secret then
            g_ui.createWidget("CharAchievementSecret", card.Header)
        end
        card.Date:setText(entry.timestamp and os.date("%Y-%m-%d", entry.timestamp) or "")
        card.Description:setText(entry.description)
        local height = math.max(14, card.Description:getTextSize().height)
        card.Description:setHeight(height + 3) -- the descenders of the last line
        card:setHeight(height + 35)
    end
end

-- items ------------------------------------------------------------------------------------------------
local function renderItems()
    if not alive() then
        return
    end
    local view = UI.Items
    local merged = {}
    for _, source in ipairs({ "inventory", "store", "stash", "depot", "inbox" }) do
        if state.itemFilters[source] then
            for _, entry in pairs(state.items[source] or {}) do
                local key = entry.itemId .. ":" .. (entry.tier or 0)
                merged[key] = merged[key] or { itemId = entry.itemId, tier = entry.tier or 0, amount = 0 }
                merged[key].amount = merged[key].amount + entry.amount
            end
        end
    end

    -- where the objects are: always the five places, also those the filters leave out of the amount
    local places = {}
    for i, source in ipairs({ "inventory", "stash", "depot", "inbox", "store" }) do
        for _, entry in pairs(state.items[source] or {}) do
            local key = entry.itemId .. ":" .. (entry.tier or 0)
            places[key] = places[key] or { 0, 0, 0, 0, 0 }
            places[key][i] = places[key][i] + entry.amount
        end
    end

    local entries = {}
    local search = state.itemSearch:lower()
    for _, entry in pairs(merged) do
        local thing = g_things.getThingType(entry.itemId, ThingCategoryItem)
        -- the name of the object itself: an item that is not sold in the Market (gold coin) has no market data
        local name = thing and thing:getName() or ""
        entry.name = name ~= "" and name:lower() or "?"
        if search == "" or entry.name:find(search, 1, true) then
            table.insert(entries, entry)
        end
    end
    table.sort(entries, function(a, b)
        if (a.name == "?") ~= (b.name == "?") then
            return b.name == "?"
        end
        return a.name < b.name
    end)

    local list, grid = view.List, view.GridBase.grid
    list:clearData()
    grid:destroyChildren()
    for _, entry in ipairs(entries) do
        local row = list:addRow({ { text = entry.name, style = "CharItemName" }, tostring(entry.amount) })
        local origin = tr("Inventory: %s, Stash: %s, Depot: %s, Inbox: %s, Store Inbox: %s",
            unpack(places[entry.itemId .. ":" .. entry.tier]))
        row:getChildByIndex(2):setTooltip(origin)
        local slot = row:getChildByIndex(1).Item
        slot:setItemId(entry.itemId)
        ItemsDatabase.setRarityItem(slot, slot:getItem())
        local cell = g_ui.createWidget("CharItemCell", grid)
        cell.Item:setItemId(entry.itemId)
        cell.Amount:setText(tostring(entry.amount))
        cell:setTooltip(entry.name .. "\n\n" .. origin)
        ItemsDatabase.setRarityItem(cell.Item, cell.Item:getItem())
        if entry.tier > 0 then
            ItemsDatabase.setTier(slot, entry.tier)
            ItemsDatabase.setTier(cell.Item, entry.tier)
        end
    end
end

local function loadItems(data)
    state.items = data
    renderItems()
end

-- appearances -----------------------------------------------------------------------------------------
-- options of the list by type and the source byte of the 0xDA (type 7): 0 standard, 1 quest, 2 Store. The mounts have no
-- standard option and the familiars no Store one (CharacterInfoDialog.qml); there the choice falls back to all
local SOURCE_BYTE = { standard = 0, quest = 1, store = 2 }
local SOURCE_FILTERS = {
    outfits = { { "all", "Show All" }, { "standard", "Show Standard Outfits" }, { "quest", "Show Quest Outfits" },
        { "store", "Show Store Outfits" } },
    mounts = { { "all", "Show All" }, { "quest", "Show Quest Mounts" }, { "store", "Show Store Mounts" } },
    familiars = { { "all", "Show All" }, { "standard", "Show Standard Familiars" },
        { "quest", "Show Quest Familiars" } }
}
local STORE_TOOLTIPS = {
    outfits = "This outfit can be purchased in the Store.",
    mounts = "This mount can be purchased in the Store."
}

local function renderAppearances()
    if not alive() then
        return
    end
    local grid = UI.Appearances.GridBase.grid
    grid:destroyChildren()
    for _, entry in ipairs(state.appearances) do
        if entry.type == state.appearanceType and
            (state.appearanceSource == "all" or entry.source == SOURCE_BYTE[state.appearanceSource]) then
            local card = g_ui.createWidget("CharAppearance", grid)
            card.Name:setText(entry.name)
            card.Creature:setOutfit(entry.outfit)
            if entry.source == SOURCE_BYTE.store and STORE_TOOLTIPS[entry.type] then
                card.Store:setVisible(true)
                card.Store:setTooltip(tr(STORE_TOOLTIPS[entry.type]))
            end
        end
    end
end

local function fillSourceFilter()
    local show = UI.Appearances.Filters.Show
    local options = SOURCE_FILTERS[state.appearanceType]
    local known = false
    show.onOptionChange = nil
    show:clearOptions()
    for _, option in ipairs(options) do
        show:addOption(tr(option[2]), option[1])
        known = known or option[1] == state.appearanceSource
    end
    if not known then
        state.appearanceSource = "all"
    end
    show:setCurrentOptionByData(state.appearanceSource, true)
    show.onOptionChange = function(_, _, source)
        state.appearanceSource = source
        renderAppearances()
    end
end

local function loadAppearances(colors, outfits, mounts, familiars)
    state.appearances = {}
    local function insert(container, kind)
        for _, value in pairs(container or {}) do
            table.insert(state.appearances, {
                type = kind,
                name = value.name,
                source = value.type,
                outfit = {
                    type = kind == "mounts" and value.mountId or value.lookType,
                    head = colors.lookHead, body = colors.lookBody, legs = colors.lookLegs, feet = colors.lookFeet,
                    addons = kind == "outfits" and value.addons or 0
                }
            })
        end
    end
    insert(outfits, "outfits")
    insert(mounts, "mounts")
    insert(familiars, "familiars")
    renderAppearances()
end

-- store summary ----------------------------------------------------------------------------------------
local function section(title, rows, height)
    local box = g_ui.createWidget("CharStoreSection", UI.Store.list)
    box:setText(title)
    box:setHeight(height or (24 + rows * 18))
    box:setMarginTop(UI.Store.list:getChildCount() == 1 and 5 or 10)
    return box
end

local function storeRow(box, name, value)
    local row = g_ui.createWidget("CharStatRow", box.rows)
    row.Name:setMarginLeft(0)
    row.Name:setText(name)
    row.Value:setMarginRight(1)
    row.Value:setText(value or "")
    return row
end

-- job byte of the 0xDA (type 8), client.exe 14029eb10
local HIRELING_JOBS = { [0] = "Banker", "Trader", "Cook", "Steward" }

-- section whose height follows what is inside: 19 px of title and 5 px at the bottom
local function fitSection(box)
    local height = 24
    for _, row in ipairs(box.rows:getChildren()) do
        height = height + row:getHeight()
    end
    box:setHeight(height)
end

local function storeSubRow(box, left, right)
    local row = storeRow(box, left)
    row:setHeight(15)
    row.Name:setMarginLeft(10)
    if right then
        row.Value:breakAnchors()
        row.Value:addAnchor(AnchorTop, "parent", AnchorTop)
        row.Value:addAnchor(AnchorLeft, "parent", AnchorLeft)
        row.Value:setMarginLeft(238)
        row.Value:setText(right)
    end
end

local function loadStore(xpBoost, rewardXpBoost, blessings, preySlots, wildcards, weeklyExpansion, instantRewards,
    charmExpansion, hirelings, hirelingSkills, houseItems, hirelingOutfits)
    if not alive() then
        return
    end
    UI.Store.list:destroyChildren()
    local function yesNo(value)
        return value and value ~= 0 and tr("Yes") or tr("No")
    end
    local function time(seconds)
        return string.format("%02d:%02d", math.floor(seconds / 3600), math.floor(seconds % 3600 / 60))
    end

    local box = section(tr("XP Boosts"), 2)
    storeRow(box, tr("Remaining Store XP Boost Time:"), time(xpBoost))
    storeRow(box, tr("Remaining Daily Reward XP Boost Time:"), time(rewardXpBoost))

    local half = math.ceil(#blessings / 2)
    box = section(tr("Blessings"), nil, 47 + half * 15)
    storeRow(box, tr("Available Blessings:"))
    for index = 1, half do
        local row = storeRow(box, string.format("   %dx %s", blessings[index][2], blessings[index][1]))
        row:setHeight(15)
        local other = blessings[index + half]
        if other then
            row.Value:breakAnchors()
            row.Value:addAnchor(AnchorTop, "parent", AnchorTop)
            row.Value:addAnchor(AnchorLeft, "parent", AnchorLeft)
            row.Value:setMarginLeft(229)
            row.Value:setText(string.format("%dx %s", other[2], other[1]))
        end
    end

    box = section(tr("Prey"), 2)
    storeRow(box, tr("Permanent Prey Slots:"), preySlots .. "x")
    storeRow(box, tr("Prey Wildcards:"), wildcards .. "x")
    box = section(tr("Task Board"), 1)
    storeRow(box, tr("Permanent Weekly Task Expansion:"), yesNo(weeklyExpansion))
    box = section(tr("Daily Reward"), 1)
    storeRow(box, tr("Instant Reward Access:"), instantRewards .. "x")
    box = section(tr("Charms"), 1)
    storeRow(box, tr("Charm Expansion:"), yesNo(charmExpansion))
    box = section(tr("Hirelings"), 1)
    storeRow(box, tr("Purchased Hirelings:"), hirelings .. "x")
    storeRow(box, tr("Hireling Jobs:"))
    local jobs = {}
    for _, skill in ipairs(hirelingSkills or {}) do
        local name = HIRELING_JOBS[skill]
        table.insert(jobs, name and tr(name) or "?")
    end
    for index = 1, math.max(1, #jobs), 2 do
        storeSubRow(box, jobs[index] or tr("None"), jobs[index + 1])
    end
    storeRow(box, tr("Hireling Outfits:"))
    for _, outfit in ipairs(hirelingOutfits or {}) do
        storeSubRow(box, string.format("%dx %s", outfit[2], outfit[1]))
    end
    if #(hirelingOutfits or {}) == 0 then
        storeSubRow(box, tr("None"))
    end
    fitSection(box)

    houseItems = houseItems or {}
    box = section(tr("Purchased House Items"), 1)
    if #houseItems == 0 then
        storeSubRow(box, tr("None"))
    end
    for index = 1, #houseItems, 2 do
        local row = g_ui.createWidget("CharHouseItemRow", box.rows)
        for side, item in ipairs({ houseItems[index], houseItems[index + 1] }) do
            local cell = row[side == 1 and "left" or "right"]
            cell:setVisible(true)
            cell.Frame.Item:setItemId(item[1])
            cell.Name:setText(string.format("%s\n(%dx)", item[2], item[3]))
        end
    end
    fitSection(box)
end

-- titles -------------------------------------------------------------------------------------------------
-- 0x81, action 14: id of the title, 0 to remove it. The server answers with the titles again (0xDA, 11)
local function setTitle(id)
    local social = modules.game_social
    if social and social.sendFriendAction then
        social.sendFriendAction(social.FriendAction.SetCharacterTitle, id)
    end
end

local function showTitleMenu(id)
    local menu = g_ui.createWidget("PopupMenu")
    menu:setGameMenu(false)
    if id == state.titles.current then
        menu:addOption(tr("Remove current character title"), function() setTitle(0) end)
    else
        menu:addOption(tr("Set as character title"), function() setTitle(id) end)
    end
    menu:display(g_window.getMousePosition())
end

local function renderTitles()
    if not alive() then
        return
    end
    local view = UI.Titles
    local current, locked
    for _, entry in ipairs(state.titles.list) do
        if entry.id == state.titles.current then
            current, locked = entry.name, not entry.unlocked
        end
    end
    view.CurrentBox.Current:setText(current or tr("(No character title selected)"))
    -- a title kept from before that is locked now does not show in the game
    view.CurrentBox.Current:setOn(current == nil or locked)
    view.CurrentBox.locked:setVisible(current ~= nil and locked)
    view.CurrentBox.clear:setVisible(current ~= nil)

    local search = state.titleSearch:lower()
    local list = view.AvailableBox.List
    list:clearData()
    local selected
    for _, entry in ipairs(state.titles.list) do
        local filter = state.titleFilter
        if (filter == "all" or (filter == "permanent" and entry.permanent) or
                (filter == "temporary" and not entry.permanent) or (filter == "unlocked" and entry.unlocked) or
                (filter == "locked" and not entry.unlocked)) and
                (search == "" or entry.name:lower():find(search, 1, true)) then
            local row = list:addRow({
                { text = entry.name, style = entry.id == state.titles.current and "CharTitleCurrent" or "CharTitleName" },
                { text = "", style = "CharTitleMark" }, { text = "", style = "CharTitleUnlocked" }
            })
            row.titleId = entry.id
            row.titleUnlocked = entry.unlocked
            row:getChildByIndex(1).edit.onClick = function()
                showTitleMenu(entry.id)
            end
            row:setTooltip(entry.description)
            row:getChildByIndex(2).mark:setOn(entry.permanent)
            row:getChildByIndex(3).mark:setOn(entry.unlocked)
            row:getChildByIndex(3).help:setTooltip(entry.description)
            if entry.id == state.titleSelected then
                selected = row
            end
        end
    end
    if selected then
        list:selectRow(selected)
    else
        list:selectFirstRow()
    end
end

local function loadTitles(current, list)
    state.titles = { current = current, list = list }
    updateCharacterBox()
    renderTitles()
end

-- view selection -------------------------------------------------------------------------------------
local REQUESTS = {
    stats = function() info(1) info(10) end,
    offence = function() info(13) end,
    defence = function() info(14) end,
    misc = function() info(15) end,
    deaths = function() buildHistory("deaths") state.history = { page = 1, pages = 1 } updatePaging() info(3, 23, 1) end,
    kills = function() buildHistory("kills") state.history = { page = 1, pages = 1 } updatePaging() info(4, 23, 1) end,
    achievements = function() renderAchievements() info(5) end,
    items = function() renderItems() info(6) end,
    appearances = function() renderAppearances() info(7) end,
    store = function() info(8) end,
    titles = function() renderTitles() info(11) end
}

selectView = function(key)
    state.view = key
    UI.Error:setVisible(false)
    for _, id in pairs(VIEWS) do
        UI[id]:setVisible(false)
    end
    UI[VIEWS[key]]:setVisible(true)
    if VIEWS[key] == "Columns" then
        resetColumns()
    end
    buildMenu()
    if REQUESTS[key] then
        REQUESTS[key]()
    end
end

-- packets the engine drops or reads with another layout ----------------------------------------------
-- 0xDA type 0: string16 name, string16 vocation, u16 level, outfit, bool own character, string16 title
local function readBase(msg)
    local base = { name = msg:getString(), vocation = msg:getString(), level = msg:getU16() }
    local outfit = { type = msg:getU16(), head = 0, body = 0, legs = 0, feet = 0, addons = 0 }
    if outfit.type ~= 0 then
        outfit.head, outfit.body, outfit.legs, outfit.feet = msg:getU8(), msg:getU8(), msg:getU8(), msg:getU8()
        outfit.addons = msg:getU8()
    else
        msg:getU16() -- item shown instead of the outfit
    end
    base.outfit = outfit
    base.own = msg:getU8() ~= 0
    base.title = msg:getString()
    return base
end

local function showError(code)
    if not alive() or not state.target then
        return
    end
    for _, id in pairs(VIEWS) do
        UI[id]:setVisible(false)
    end
    UI.Error.Text:setText(tr(INFO_ERRORS[code] or INFO_ERRORS[1]))
    UI.Error:setVisible(true)
end

-- the view that asks for each type; an error of another one (title, badges) does not cover the page
local ERROR_VIEWS = {
    [1] = "stats", [3] = "deaths", [4] = "kills", [5] = "achievements", [6] = "items", [7] = "appearances",
    [9] = "inspect", [13] = "offence", [14] = "defence", [15] = "misc"
}

local function readCharacterInfo(protocol, msg)
    local kind = msg:peekU8()
    if kind ~= 0 and kind ~= 3 and kind ~= 4 and kind ~= 5 and kind ~= 8 and kind ~= 11 then
        if not state.target then
            return false -- the engine reads the other views
        end
        local failed = msg:peekU16() >= 256 -- the error comes right after the type
        if not failed then
            return false
        end
    end
    msg:getU8()
    local code = msg:getU8()
    if kind == 0 then
        local base = code == 0 and readBase(msg) or nil
        state.pendingBases = math.max(0, state.pendingBases - 1)
        if state.pendingBases == 0 and state.target and alive() then
            if base then
                state.base, state.own = base, base.own
                updateCharacterBox()
                buildMenu()
                renderInspection()
            else
                UI.CharacterBox:setText(state.target.name)
                showError(code)
            end
        end
        return
    end
    if code > 0 then
        if state.pendingBases == 0 and state.view == ERROR_VIEWS[kind] then
            showError(code)
        end
        return
    end

    if kind == 3 or kind == 4 then
        local page, pages = msg:getU16(), msg:getU16()
        local entries = {}
        for _ = 1, msg:getU16() do
            local entry = { timestamp = msg:getU32(), text = msg:getString() }
            if kind == 4 then
                local status = msg:getU8()
                local known = PVP_STATUS[status]
                entry.status = { text = known and tr(known.text) or tostring(status), style = known and known.style }
            end
            table.insert(entries, entry)
        end
        if state.pendingBases == 0 then
            loadHistory(kind == 3 and "deaths" or "kills", page, pages, entries)
        end
    elseif kind == 5 then
        local data = { points = msg:getU16(), unlocked = {} }
        msg:getU16() -- secret achievements unlocked
        for _ = 1, msg:getU16() do
            local id = msg:getU16()
            local entry = { timestamp = msg:getU32() }
            if msg:getU8() == 1 then
                entry.secret = true
                entry.name = msg:getString()
                entry.description = msg:getString()
                entry.grade = msg:getU8()
            end
            data.unlocked[id] = entry
        end
        if state.pendingBases == 0 then
            state.achievements = data
            renderAchievements()
        end
    elseif kind == 8 then
        -- read here because the engine drops the outfits of the hirelings
        local function list(count, read)
            local entries = {}
            for _ = 1, count do
                table.insert(entries, read())
            end
            return entries
        end
        local xpBoost, rewardXpBoost = msg:getU32(), msg:getU32()
        local function named() return { msg:getString(), msg:getU8() } end
        local blessings = list(msg:getU8(), named)
        local preySlots, wildcards, weeklyExpansion = msg:getU8(), msg:getU8(), msg:getU8()
        local instantRewards, charmExpansion, hirelings = msg:getU8(), msg:getU8(), msg:getU8()
        local jobs = list(msg:getU8(), function() return msg:getU8() end)
        local outfits = list(msg:getU8(), named)
        local houseItems = list(msg:getU16(), function()
            return { msg:getU16(), msg:getString(), msg:getU8() }
        end)
        if state.pendingBases == 0 then
            loadStore(xpBoost, rewardXpBoost, blessings, preySlots, wildcards, weeklyExpansion, instantRewards,
                charmExpansion, hirelings, jobs, houseItems, outfits)
        end
    else
        local current = msg:getU8()
        local list = {}
        for _ = 1, msg:getU8() do
            table.insert(list, {
                id = msg:getU8(),
                name = msg:getString(),
                description = msg:getString(),
                permanent = msg:getU8() == 1,
                unlocked = msg:getU8() == 1
            })
        end
        if state.pendingBases == 0 then
            loadTitles(current, list)
        end
    end
end

local function loadInspection(data)
    state.inspectionItems = {}
    for _, entry in ipairs(data.inventoryItems or {}) do
        state.inspectionItems[entry.slot] = entry
    end
    if data.playerDescriptions and #data.playerDescriptions > 0 then
        state.inspection = data.playerDescriptions
        renderInspection()
    end
    if state.target and alive() then
        buildEquipment()
    end
end

-- window ---------------------------------------------------------------------------------------------
local function radioGroup(parent, ids, selected, onChange)
    local function select(id)
        for _, other in ipairs(ids) do
            parent[other]:setChecked(other == id)
        end
    end
    for _, id in ipairs(ids) do
        parent[id].onClick = function()
            select(id)
            onChange(id)
        end
    end
    select(selected)
end

-- the options are known by their English text (data); only the label is translated
local function combo(widget, options, current, onChange)
    for _, option in ipairs(options) do
        widget:addOption(tr(option), option)
    end
    widget:setCurrentOptionByData(current, true)
    widget.onOptionChange = function(_, _, option)
        onChange(option)
    end
end

local function setupControls()
    UI.Inspect.DetailsButton.onClick = function()
        showEquipment(not UI.Inspect.Equipment:isVisible())
        selectEquipment(nil)
    end
    UI.Inspect.WheelButton.onClick = function()
        if modules.game_wheel then
            modules.game_wheel.toggle()
        end
    end
    UI.History.Previous.onClick = function() requestHistory(state.history.page - 1) end
    UI.History.Next.onClick = function() requestHistory(state.history.page + 1) end

    local achievements = UI.Achievements
    radioGroup(achievements.Filters, { "all", "locked", "accomplished" }, state.achievementFilter, function(id)
        state.achievementFilter = id
        renderAchievements()
    end)
    combo(achievements.Sort, { "Alphabetically", "By Grade", "By Unlock Date" }, state.achievementSort,
        function(option)
            state.achievementSort = option
            renderAchievements()
        end)

    local items = UI.Items
    items.List:setColumns({ { text = tr("Name"), width = 350 }, { text = tr("Amount") } })
    for _, id in ipairs({ "inventory", "depot", "inbox", "stash", "store" }) do
        local check = items.Filters[id]
        check:setChecked(state.itemFilters[id] == true)
        check.onCheckChange = function(_, checked)
            state.itemFilters[id] = checked
            renderItems()
        end
    end
    items.Filters.Search.onTextChange = function(_, text)
        state.itemSearch = text
        renderItems()
    end
    radioGroup(items.Mode, { "list", "grid" }, "list", function(id)
        items.List:setVisible(id == "list")
        items.GridBase:setVisible(id == "grid")
    end)

    radioGroup(UI.Appearances.Filters, { "outfits", "mounts", "familiars" }, state.appearanceType, function(id)
        state.appearanceType = id
        fillSourceFilter()
        renderAppearances()
    end)
    fillSourceFilter()

    local titles = UI.Titles.AvailableBox
    radioGroup(titles, { "all", "permanent", "temporary", "unlocked", "locked" }, state.titleFilter, function(id)
        state.titleFilter = id
        renderTitles()
    end)
    -- official places of the filters (50, 148 and 234); a longer translation pushes the next ones to the right
    local function rightOf(...)
        local right = 0
        for _, id in ipairs({ ... }) do
            right = math.max(right, titles[id]:getMarginLeft() + 15 + titles[id]:getTextSize().width)
        end
        return right + 6
    end
    local function place(left, ...)
        for _, id in ipairs({ ... }) do
            titles[id]:setMarginLeft(left)
        end
    end
    place(math.max(50, rightOf("all")), "permanent", "temporary")
    place(math.max(148, rightOf("permanent", "temporary")), "unlocked", "locked")
    local searchLeft = math.max(234, rightOf("unlocked", "locked"))
    place(searchLeft, "Search")
    titles.Search:setWidth(487 - searchLeft)
    titles.List:setColumns({ { text = tr("Name") }, { text = tr("Permanent"), shortText = tr("Perm."), width = 80 }, { text = tr("Unlocked"), width = 80 } })
    titles.List.onSelectionChange = function(_, row, previous)
        if previous and not previous:isDestroyed() then
            previous:getChildByIndex(3).help:setVisible(false)
            previous:getChildByIndex(1).edit:setVisible(false)
        end
        if row then
            state.titleSelected = row.titleId
            row:getChildByIndex(3).help:setVisible(true)
            row:getChildByIndex(1).edit:setVisible(row.titleUnlocked)
        end
    end
    UI.Titles.CurrentBox.clear.onClick = function()
        setTitle(0)
    end
    titles.Search.onTextChange = function(_, text)
        state.titleSearch = text
        renderTitles()
    end
end

-- Called when the game ends: without the Lua handler the C++ reader of 0xDA takes the packet again.
function Cyclopedia.unregisterCharacterPackets()
    state.target, state.base, state.own, state.pendingBases = nil, nil, true, 0
    ProtocolGame.unregisterOpcode(OPCODE_CHARACTER_INFO)
end

-- one page at a time: the answers do not say which character they are of
local function closePage()
    if alive() then
        UI:destroy()
    end
    UI = nil
end

local function openPage(parent, target)
    local changed = (state.target and state.target.id) ~= (target and target.id)
    closePage()
    UI = g_ui.loadUI("/game_cyclopedia/tab/character/character1410", parent)
    UI:show()
    ProtocolGame.unregisterOpcode(OPCODE_CHARACTER_INFO)
    ProtocolGame.registerOpcode(OPCODE_CHARACTER_INFO, readCharacterInfo)

    state.target, state.base, state.own = target, nil, target == nil
    if changed then
        state.items, state.appearances = {}, {}
        state.achievements = { points = 0, unlocked = {} }
        state.titles = { current = 0, list = {} }
        state.loyaltyTitle = nil
        state.pendingBases = state.pendingBases + 1
        info(0)
    elseif target then
        state.pendingBases = state.pendingBases + 1
        info(0)
    end
    state.view, state.group, state.inspection = "inspect", nil, nil
    state.inspectionItems, state.inspectionSlot = nil, nil
    state.itemSearch, state.titleSearch = "", ""
    UI.Inspect.WheelButton:setVisible(target == nil)
    UI.CharacterBox.onClick = function()
        state.group = nil
        selectView("inspect")
        info(9)
    end
    setupControls()
    buildStats()
    buildEquipment()
    showEquipment(true)
    updateCharacterBox()
    renderInspection()
    selectView("inspect")
    if not target then
        info(11) -- current title
    end
    info(10) -- loyalty title
    info(9)  -- details of the inspection
end

local function showModern()
    controllerCyclopedia.ui.CharmsBase:setVisible(true)
    controllerCyclopedia.ui.GoldBase:setVisible(true)
    controllerCyclopedia.ui.BestiaryTrackerButton:setVisible(false)
    controllerCyclopedia.ui.CharmsBase1410:setVisible(true)
    openPage(contentContainer, nil)
end

-- The page of a character of the account search, inside the window that asks for it (CharacterInfoDialog in
-- FriendsAccountSearchPage.qml). The id comes with the character in 0x74; the server checks what may be seen.
function Cyclopedia.openCharacterInfo(id, name, parent)
    if controllerCyclopedia.ui and controllerCyclopedia.ui:isVisible() then
        hide()
    end
    openPage(parent, { id = id, name = name })
end

function Cyclopedia.closeCharacterInfo()
    if state.target then
        closePage()
    end
end

-- this screen replaces the one of character.lua (single-version client: the legacy functions there are dead code,
-- to be removed when the two files are merged) -----------------------------
local function replace(name, modern)
    Cyclopedia[name] = function(...)
        -- an answer of the character that was on screen before
        if state.pendingBases == 0 then
            return modern(...)
        end
    end
end

function showCharacter()
    return showModern()
end

replace("loadCharacterGeneralStats", loadStats)
replace("loadCharacterBadges", loadBadges)
replace("loadCharacterRecentDeaths", function() end) -- read with the pages above
replace("loadCharacterRecentKills", function() end)
replace("loadCharacterItems", loadItems)
replace("loadCharacterAppearances", loadAppearances)
replace("onParseCyclopediaStoreSummary", loadStore)
replace("onCyclopediaCharacterOffenceStats", loadOffence)
replace("onCyclopediaCharacterDefenceStats", loadDefence)
replace("onCyclopediaCharacterMiscStats", loadMisc)
replace("loadCharacterCombatStats", function() end)
replace("loadCharacterInspection", loadInspection)

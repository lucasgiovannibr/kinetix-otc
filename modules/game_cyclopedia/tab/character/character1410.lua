-- Character tab of the 1410+ clients (character1410.otui). Older clients keep character.lua; the
-- functions this screen replaces are wrapped at the end of this file.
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
    achievements = { points = 0, unlocked = {} },
    achievementFilter = "accomplished",
    achievementSort = "Alphabetically",
    titles = { current = 0, list = {} },
    titleFilter = "all",
    titleSearch = "",
    titleSelected = nil,
    loyaltyTitle = nil,
    inspection = nil,
    history = { page = 1, pages = 1 }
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
        if a then
            g_game.requestCharacterInfo(0, type, a, b)
        else
            g_game.requestCharacterInfo(0, type)
        end
    end
end

local function percentText(value, sign)
    local number = math.floor(value * 10000 + 0.5) / 100
    return (sign and number >= 0 and "+" or "") .. number .. "%"
end

local function clock(minutes)
    return string.format("%02d:%02d", math.floor(minutes / 60), minutes % 60)
end

-- left box ------------------------------------------------------------------------------------------
local function updateCharacterBox()
    local player = g_game.getLocalPlayer()
    if not alive() or not player then
        return
    end
    local box = UI.CharacterBox
    box:setText(player:getName())
    box.Outfit:setOutfit(player:getOutfit())
    box.Info:setText(string.format("Level %d\n%s", player:getLevel(), player:getVocationNameByClientId()))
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
    { key = "store", text = "Store Summary", icon = "icon-character-store" },
    { key = "titles", text = "Character Titles", icon = "icon-character-titles" }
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
    button:setText(entry.text)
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

local function selectEquipment(slot)
    state.inspectionSlot = slot
    for _, cell in ipairs(UI.Inspect.Equipment:getChildren()) do
        cell:setBorderWidth(cell.slot == slot and 1 or 0)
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
        widget:setBorderColor("#ffffff")
        widget:setBorderWidth(0)
        widget.Item:setPhantom(true)
        widget.onClick = function()
            -- the descriptions come with the answer of the inspection request
            if state.inspectionItems and state.inspectionItems[id] then
                selectEquipment(id)
            end
        end
        local item = player and player:getInventoryItem(id)
        if item then
            widget.Item:setItem(item)
        else
            local style = Cyclopedia.InventorySlotStyles[id]
            widget.Item:setVisible(false)
            if style then
                local icon = g_ui.createWidget("UIWidget", widget)
                icon:addAnchor(AnchorHorizontalCenter, "parent", AnchorHorizontalCenter)
                icon:addAnchor(AnchorVerticalCenter, "parent", AnchorVerticalCenter)
                icon:setSize({ width = 32, height = 32 })
                icon:setImageSource(style.icon)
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
    if not player then
        return
    end
    local view = UI.Inspect
    view.InspectLabel:setText("You are inspecting: " .. player:getName())
    view.BigOutfit:setOutfit(player:getOutfit())

    local selected = state.inspectionSlot and state.inspectionItems and state.inspectionItems[state.inspectionSlot]
    local rows = state.inspection
    if selected then
        view.InspectLabel:setText("You are inspecting: " .. selected.name)
        rows = {}
        for _, d in ipairs(selected.descriptions or {}) do
            table.insert(rows, { key = d.detail or d.key or d[1], value = d.description or d.value or d[2] })
        end
    elseif not rows then
        rows = {
            { key = "Level", value = tostring(player:getLevel()) },
            { key = "Vocation", value = player:getVocationNameByClientId() }
        }
        if state.loyaltyTitle then
            table.insert(rows, { key = "Loyalty Title", value = state.loyaltyTitle })
        end
    end

    local list = view.Details.list
    list:destroyChildren()
    for _, entry in ipairs(rows) do
        local row = g_ui.createWidget("CharDetailRow", list)
        row.Title:setText(entry.key .. ":")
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
-- id, label, y of the label, has a bar
local MAIN_ROWS = {
    { "level", "Level", 4, true }, { "experience", "Experience", 29 }, { "xprate", "XP Gain Rate", 47 },
    { "health", "Hit Points", 86 }, { "mana", "Mana", 104 }, { "soul", "Soul Points", 122 },
    { "capacity", "Capacity", 140 }, { "speed", "Speed", 158 }, { "food", "Food", 176 },
    { "stamina", "Stamina", 194, true }, { "trainer", "Offline Training", 219, true },
    { "accountStatus", "Account Status:", 261 }, { "accountOnline", "Account Online:", 279 },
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
        local row = g_ui.createWidget("CharMainRow", rows)
        row:setId(spec[1])
        row:addAnchor(AnchorTop, "parent", AnchorTop)
        row:addAnchor(AnchorLeft, "parent", AnchorLeft)
        row:addAnchor(AnchorRight, "parent", AnchorRight)
        row:setMarginTop(spec[3])
        row:setHeight(spec[4] and 20 or 14)
        row.Name:setText(spec[2])
        row.Value:setText("-")
        row.Bar:setVisible(spec[4] == true)
    end

    for _, y in ipairs({ 73, 250 }) do
        local line = g_ui.createWidget("CharSeparator", rows)
        line:addAnchor(AnchorTop, "parent", AnchorTop)
        line:addAnchor(AnchorLeft, "parent", AnchorLeft)
        line:addAnchor(AnchorRight, "parent", AnchorRight)
        line:setMarginTop(y)
        line:setMarginLeft(1)
    end

    local boost = g_ui.createWidget("UIButton", rows)
    boost:addAnchor(AnchorTop, "parent", AnchorTop)
    boost:addAnchor(AnchorHorizontalCenter, "parent", AnchorHorizontalCenter)
    boost:setMarginTop(67)
    boost:setSize({ width = 77, height = 14 })
    boost:setImageSource("/images/ui/buttons/button-blue-up")
    boost:setImageBorder(3)
    boost:setFont("Verdana Bold-11px")
    boost:setColor("#c0c0c0")
    boost:setText("XP Boost")
    boost:setTextOffset({ x = 8, y = 0 })
    local icon = g_ui.createWidget("UIWidget", boost)
    icon:addAnchor(AnchorLeft, "parent", AnchorLeft)
    icon:addAnchor(AnchorVerticalCenter, "parent", AnchorVerticalCenter)
    icon:setMarginLeft(3)
    icon:setSize({ width = 16, height = 10 })
    icon:setImageSource("/images/icons/icon-store-16x10")
    icon:setPhantom(true)
    boost.onClick = function()
        modules.game_mainpanel.toggleStore()
    end

    local skills = UI.Stats.Right.Skills
    skills:destroyChildren()
    for index, spec in ipairs(SKILLS) do
        local row = g_ui.createWidget("CharSkillRow", skills)
        row:setId("skill" .. index)
        row.Name:setText(spec[1])
        row.Value:setText("-")
        row.Icon:setImageClip({ x = spec[3] * 9, y = 0, width = 9, height = 9 })
        row.Bar:setPercent(0)
    end
end

local function setRow(id, value, color, percent, barColor, tooltip)
    local row = UI.Stats.Left.Rows:getChildById(id)
    if not row then
        return
    end
    row.Value:setText(value)
    row.Value:setColor(color or "#c0c0c0")
    if percent then
        row.Bar:setPercent(math.floor(math.max(0, math.min(100, percent))))
        if barColor then
            row.Bar:setBackgroundColor(barColor)
        end
        row.Bar:setTooltip(tooltip or string.format("%d%%", percent))
    end
end

local function setSkill(index, level, base, percent)
    local row = UI.Stats.Right.Skills:getChildById("skill" .. index)
    row.Value:setText(tostring(level))
    local color = "#c0c0c0"
    if base and base > 0 and level > base then
        color = "#44ad25"
        row:setTooltip(base .. " +" .. level - base)
    elseif base and base > 0 and level < base then
        color = "#b22222"
        row:setTooltip(base .. " " .. level - base)
    end
    row.Value:setColor(color)
    row.Bar:setPercent(math.floor(percent))
    row.Bar:setTooltip(string.format("You have %s percent to go", 100 - percent))
end

local function loadStats(data, skills)
    local player = g_game.getLocalPlayer()
    if not alive() or not player then
        return
    end
    setRow("level", comma_value(data.level), nil, data.levelPercent, "#c00000",
        string.format("You have %s percent to go", 100 - data.levelPercent))
    setRow("experience", comma_value(player:getExperience()))
    local rate = data.baseExpGain + data.XpBoostPercent
    if data.staminaMinutes >= 180 then
        rate = rate * 1.5
    end
    setRow("xprate", comma_value(math.floor(rate)) .. "%")
    setRow("health", comma_value(data.maxHealth))
    setRow("mana", comma_value(data.mana))
    setRow("soul", tostring(data.soul))
    setRow("capacity", comma_value(math.floor(player:getFreeCapacity())))
    setRow("speed", comma_value(math.floor(data.speed)), data.speed > data.baseSpeed and "#44ad25" or nil)
    setRow("food", string.format("%02d:%02d", math.floor(data.regenerationCondition / 3600),
        math.floor(data.regenerationCondition % 3600 / 60)))
    setRow("stamina", clock(data.staminaMinutes), nil, 100 * data.staminaMinutes / 2520,
        data.staminaMinutes > 2400 and "#00ff00" or (data.staminaMinutes > 840 and "#ffa500" or "#c00000"),
        "You have " .. clock(data.staminaMinutes) .. " left")
    setRow("trainer", clock(data.offlineTrainingTime), nil, 100 * data.offlineTrainingTime / 720, "#c00000")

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
    state.loyaltyTitle = loyaltyTitle ~= "" and loyaltyTitle or "None"
    setRow("accountStatus", premium == 1 and "premium" or "free")
    setRow("accountOnline", online == 1 and "online" or "offline", online == 1 and "#60f060" or "#d33c3c")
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
local function column(side)
    return UI.Columns[side].list
end

local function line(side)
    if column(side):getChildCount() > 0 then
        g_ui.createWidget("CharLine", column(side))
    end
end

local function stat(side, name, value, color, element)
    local row = g_ui.createWidget("CharStatRow", column(side))
    row.Name:setText(name)
    row.Value:setText(value or "")
    if color then
        row.Value:setColor(color)
    end
    if element and Cyclopedia.clientCombat[element] then
        row.Icon:setImageSource(Cyclopedia.clientCombat[element].path)
        -- the value stays left of the icon
        row.Value:setMarginRight(19)
    end
    return row
end

local function indented(side, name, value, color, element)
    local row = stat(side, name, value, color, element)
    row.Name:setMarginLeft(14)
    return row
end

local function sub(side, value, name)
    local row = g_ui.createWidget("CharSubRow", column(side))
    row.Value:setText(value)
    row.Name:setText(name)
end

-- adds the "from" line only when there is something to show
local function from(side, value, name, isPercent)
    if value and value ~= 0 then
        sub(side, isPercent and percentText(value, true) or comma_value(value), name)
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

local function percentBlock(side, name, total, parts)
    if not total or total == 0 then
        return
    end
    line(side)
    stat(side, name, percentText(total, true))
    for _, part in ipairs(parts or {}) do
        from(side, part[1], part[2], true)
    end
end

local function loadOffence(data)
    if not alive() or state.view ~= "offence" then
        return
    end
    resetColumns()
    stat("Left", "Flat Damage and Healing", comma_value(data.flatDamage or 0))
    line("Left")
    local attack = stat("Left", "Attack Value", comma_value(data.weaponAttack or 0), nil, data.weaponElement)
    attack.Name:setText("Attack Value")
    from("Left", data.weaponFlatModifier, "from Flat Bonus")
    from("Left", data.weaponDamage, "from Equipment")
    from("Left", data.weaponSkillLevel, "from " .. (SKILL_NAMES[data.weaponSkillType] or "Fighting Skill"))
    from("Left", data.weaponSkillModifier, "from Offensive Tactics")
    if (data.weaponElementDamage or 0) > 0 then
        percentBlock("Left", "Converted Damage", data.weaponElementDamage,
            { { data.weaponElementDamage, "to " .. (ELEMENTS[data.weaponElementType] or "?") } })
    end
    percentBlock("Left", "Life Leech", data.lifeLeechTotal)
    percentBlock("Left", "Mana Leech", data.manaLeechTotal)
    percentBlock("Left", "Onslaught", data.onslaught,
        { { data.onslaughtBase, "from Equipment" }, { data.onslaughtBonus, "from Amplification" },
            { data.onslaughtReward, "from Reward of the Month" } })
    if (data.lifeGainHit or 0) > 0 or (data.manaGainHit or 0) > 0 then
        line("Left")
        stat("Left", "Life Gain on Hit", tostring(data.lifeGainHit or 0))
        stat("Left", "Mana Gain on Hit", tostring(data.manaGainHit or 0))
    end

    stat("Right", "Critical Hit:")
    indented("Right", "Chance", percentText(data.critChanceTotal or 0, true))
    indented("Right", "Extra Damage", percentText(data.critDamageTotal or 0, true))
    percentBlock("Right", "Cleave", data.cleavePercent)
    percentBlock("Right", "Armor Penetration", data.armorPenetration)
    if data.elementalPierce and #data.elementalPierce > 0 then
        line("Right")
        stat("Right", "Elemental Pierce:")
        for _, entry in ipairs(data.elementalPierce) do
            indented("Right", ELEMENTS[entry.element] or "?", percentText(entry.value, true), nil, entry.element)
        end
    end
    if data.weaponAccuracy and #data.weaponAccuracy > 0 then
        line("Right")
        stat("Right", "Distance Accuracy:")
        for _, entry in ipairs(data.weaponAccuracy) do
            indented("Right", "Range " .. entry.range, percentText(entry.chance or 0))
        end
    end
end

local function loadDefence(data)
    if not alive() or state.view ~= "defence" then
        return
    end
    resetColumns()
    stat("Left", "Defence Value", comma_value(data.defense or 0))
    from("Left", data.defenseEquipment, "from Equipment")
    from("Left", data.shieldingSkill, "from Shielding")
    from("Left", data.defenseWheel, "from Wheel")
    line("Left")
    stat("Left", "Armor Value", comma_value(data.armor or 0))
    percentBlock("Left", "Mitigation", data.mitigation, {
        { data.mitigationBase, "from Base" }, { data.mitigationEquipment, "from Defence" },
        { data.mitigationShield, "from Shielding" }, { data.mitigationWheel, "from Wheel" }
    })
    percentBlock("Left", "Dodge", data.dodgeTotal, {
        { data.dodgeBase, "from Equipment" }, { data.dodgeBonus, "from Amplification" },
        { data.dodgeWheel, "from Wheel" }, { data.dodgeReward, "from Reward of the Month" }
    })
    if (data.magicShieldCapacity or 0) > 0 then
        line("Left")
        stat("Left", "Magic Shield Capacity", comma_value(data.magicShieldCapacity))
    end
    if (data.reflectPhysical or 0) > 0 then
        line("Left")
        stat("Left", "Reflect Physical", comma_value(data.reflectPhysical))
    end

    stat("Right", "Damage Reduction:")
    for _, entry in ipairs(data.resistances or {}) do
        local color = entry.value > 0 and "#44ad25" or (entry.value < 0 and "#ff9940" or "#c0c0c0")
        indented("Right", ELEMENTS[entry.element] or "?", percentText(entry.value, true), color, entry.element)
    end
end

local function loadMisc(data)
    if not alive() or state.view ~= "misc" then
        return
    end
    resetColumns()
    percentBlock("Left", "Momentum", data.momentumTotal, {
        { data.momentumBase, "from Equipment" }, { data.momentumBonus, "from Amplification" },
        { data.momentumWheel, "from Wheel" }, { data.momentumReward, "from Reward of the Month" }
    })
    if g_game.getClientVersion() >= 1540 then
        -- 15.40: the second and third groups of the packet are Transcendence and Amplification
        percentBlock("Left", "Transcendence", data.dodgeTotal, {
            { data.dodgeBase, "from Equipment" }, { data.dodgeBonus, "from Amplification" },
            { data.dodgeReward, "from Reward of the Month" }
        })
        percentBlock("Left", "Amplification", data.damageReflectionTotal, {
            { data.damageReflectionBase, "from Equipment" }, { data.damageReflectionReward, "from Reward of the Month" }
        })
    else
        percentBlock("Left", "Damage Reflection", data.damageReflectionTotal)
    end
    line("Left")
    local blessings = stat("Left", "Blessings",
        string.format("%d/%d", data.haveBlesses or 0, data.totalBlesses or 0))
    blessings.Value:setMarginRight(22)
    blessings.Icon:setSize({ width = 12, height = 12 })
    blessings.Icon:setMarginTop(5)
    blessings.Icon:setImageSource(ICONS ..
        ((data.haveBlesses or 0) > 0 and "button-blessings-green" or "button-blessings-grey"))
    -- the icon opens the Blessings window
    blessings:setPhantom(false)
    blessings.Icon:setPhantom(false)
    blessings.Icon:setTooltip(tr("Open Blessings dialog"))
    blessings.Icon.onClick = function()
        if modules.game_blessing then
            modules.game_blessing.show()
        end
    end

    local function augments(list, header)
        if not list or #list == 0 then
            return
        end
        line("Right")
        stat("Right", header)
        for _, augment in ipairs(list) do
            local spell = Spells.getSpellDataById(augment.spellId)
            indented("Right", spell and spell.name or ("Spell " .. augment.spellId))
        end
    end
    augments(data.weaponProficiencyAugments, "Proficiency Augments:")
    augments(data.wheelAugments, "Wheel Augments:")
    augments(data.equippedAugments, "Equipment Augments:")
end

-- deaths and kills ------------------------------------------------------------------------------------
local HISTORY = {
    deaths = { type = 3, columns = { { "Date and Time", 0, 155 }, { "Cause of Death", 155, 325 } } },
    kills = { type = 4, columns = { { "Date and Time", 0, 155 }, { "Description", 155, 245 },
        { "Status", 400, 80 } } }
}
local PVP_STATUS = { [0] = "Justified", [1] = "Unjustified", [2] = "Guild War", [3] = "Unjustified" }

local function verticalLine(parent, x)
    local separator = g_ui.createWidget("CharColumnLine", parent)
    separator:addAnchor(AnchorTop, "parent", AnchorTop)
    separator:addAnchor(AnchorBottom, "parent", AnchorBottom)
    separator:addAnchor(AnchorLeft, "parent", AnchorLeft)
    separator:setMarginLeft(x)
end

local function buildHistory(kind)
    local spec = HISTORY[kind]
    local view = UI.History
    local header = view.Table.Header
    header:destroyChildren()
    view.Table.list:destroyChildren()
    for index, column_ in ipairs(spec.columns) do
        local cell = g_ui.createWidget("CharCell", header)
        cell:addAnchor(AnchorTop, "parent", AnchorTop)
        cell:addAnchor(AnchorLeft, "parent", AnchorLeft)
        cell:setMarginLeft(column_[2] - 1)
        cell:setWidth(column_[3])
        cell:setText(column_[1])
        if index > 1 then
            verticalLine(header, column_[2] - 1)
        end
    end
end

local function updatePaging()
    local view = UI.History
    view.Page:setText(string.format("Page %d / %d", state.history.page, state.history.pages))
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
    local spec = HISTORY[kind]
    local list = UI.History.Table.list
    list:destroyChildren()
    for index, entry in ipairs(entries) do
        local row = g_ui.createWidget("CharTableRow", list)
        row:setBackgroundColor(index % 2 == 1 and "#484848" or "#404040")
        local values = { os.date("%Y-%m-%d, %H:%M:%S", entry.timestamp), entry.text, entry.status }
        for i, column_ in ipairs(spec.columns) do
            local cell = g_ui.createWidget("CharCell", row)
            cell:addAnchor(AnchorTop, "parent", AnchorTop)
            cell:addAnchor(AnchorLeft, "parent", AnchorLeft)
            cell:setMarginLeft(column_[2])
            cell:setWidth(column_[3])
            cell:setText(values[i] or "")
            if i > 1 then
                verticalLine(row, column_[2] - 2)
            end
        end
        row:setTooltip(entry.text)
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
        name = unlocked and unlocked.name or fixed.name or ("Achievement " .. id),
        description = unlocked and unlocked.description or fixed.description or "",
        grade = unlocked and unlocked.grade or fixed.grade or 1,
        secret = (unlocked and unlocked.secret) or fixed.secret == true,
        timestamp = unlocked and unlocked.timestamp
    }
end

local function setCount(box, done, total)
    box:destroyChildren()
    local fill = g_ui.createWidget("UIWidget", box)
    fill:addAnchor(AnchorTop, "parent", AnchorTop)
    fill:addAnchor(AnchorBottom, "parent", AnchorBottom)
    fill:addAnchor(AnchorLeft, "parent", AnchorLeft)
    fill:setMargin(1)
    fill:setWidth(total > 0 and math.max(done > 0 and 4 or 0, math.floor(142 * done / total)) or 0)
    fill:setBackgroundColor("#7a5200")
    local label = g_ui.createWidget("CharLabel", box)
    label:addAnchor(AnchorHorizontalCenter, "parent", AnchorHorizontalCenter)
    label:addAnchor(AnchorVerticalCenter, "parent", AnchorVerticalCenter)
    label:setText(done .. "/" .. total)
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

    view.Points:setText("Achievement Points: " .. data.points)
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
        label:setText(string.format("Grade %d: %d", grade, grades[grade]))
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
        local name = g_ui.createWidget("CharLabel", card.Header)
        name:setColor("#909090")
        name:setText(entry.name)
        if entry.secret then
            local mark = g_ui.createWidget("CharLabel", card.Header)
            mark:setColor("#f75f5f")
            mark:setMarginLeft(10)
            mark:setText("Secret")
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

    local entries = {}
    local search = state.itemSearch:lower()
    for _, entry in pairs(merged) do
        local thing = g_things.getThingType(entry.itemId, ThingCategoryItem)
        local market = thing and thing:getMarketData()
        entry.name = market and market.name ~= "" and market.name:lower() or "?"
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

    local list, grid = view.List.list, view.GridBase.grid
    list:destroyChildren()
    grid:destroyChildren()
    for index, entry in ipairs(entries) do
        local row = g_ui.createWidget("CharItemRow", list)
        row:setBackgroundColor(index % 2 == 1 and "#484848" or "#414141")
        row.Item:setItemId(entry.itemId)
        row.Name:setText(entry.name)
        row.Amount:setText(tostring(entry.amount))
        ItemsDatabase.setRarityItem(row.Item, row.Item:getItem())
        local cell = g_ui.createWidget("CharItemCell", grid)
        cell.Item:setItemId(entry.itemId)
        cell.Amount:setText(tostring(entry.amount))
        cell:setTooltip(entry.name)
        ItemsDatabase.setRarityItem(cell.Item, cell.Item:getItem())
        if entry.tier > 0 then
            ItemsDatabase.setTier(row.Item, entry.tier)
            ItemsDatabase.setTier(cell.Item, entry.tier)
        end
    end
end

local function loadItems(data)
    state.items = data
    renderItems()
end

-- appearances -----------------------------------------------------------------------------------------
local function renderAppearances()
    if not alive() then
        return
    end
    local grid = UI.Appearances.GridBase.grid
    grid:destroyChildren()
    for _, entry in ipairs(state.appearances) do
        if entry.type == state.appearanceType then
            local card = g_ui.createWidget("CharAppearance", grid)
            card.Name:setText(entry.name)
            card.Creature:setOutfit(entry.outfit)
        end
    end
end

local function loadAppearances(colors, outfits, mounts, familiars)
    state.appearances = {}
    local function insert(container, kind)
        for _, value in pairs(container or {}) do
            table.insert(state.appearances, {
                type = kind,
                name = value.name,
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
    local row = g_ui.createWidget("CharStatRow", box)
    row.Name:setMarginLeft(0)
    row.Name:setText(name)
    row.Value:setMarginRight(1)
    row.Value:setText(value or "")
    return row
end

local function loadStore(xpBoost, rewardXpBoost, blessings, preySlots, wildcards, weeklyExpansion, instantRewards,
    charmExpansion, hirelings, hirelingSkills, houseItems)
    if not alive() then
        return
    end
    UI.Store.list:destroyChildren()
    local function yesNo(value)
        return value and value ~= 0 and "Yes" or "No"
    end
    local function time(seconds)
        return string.format("%02d:%02d", math.floor(seconds / 3600), math.floor(seconds % 3600 / 60))
    end

    local box = section("XP Boosts", 2)
    storeRow(box, "Remaining Store XP Boost Time:", time(xpBoost))
    storeRow(box, "Remaining Daily Reward XP Boost Time:", time(rewardXpBoost))

    local half = math.ceil(#blessings / 2)
    box = section("Blessings", nil, 47 + half * 15)
    storeRow(box, "Available Blessings:")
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

    box = section("Prey", 2)
    storeRow(box, "Permanent Prey Slots:", preySlots .. "x")
    storeRow(box, "Prey Wildcards:", wildcards .. "x")
    box = section("Task Board", 1)
    storeRow(box, "Permanent Weekly Task Expansion:", yesNo(weeklyExpansion))
    box = section("Daily Reward", 1)
    storeRow(box, "Instant Reward Access:", instantRewards .. "x")
    box = section("Charms", 1)
    storeRow(box, "Charm Expansion:", yesNo(charmExpansion))
    box = section("Hirelings", 1)
    storeRow(box, "Purchased Hirelings:", tostring(hirelings))
    if houseItems and #houseItems > 0 then
        box = section("House Items", #houseItems)
        for _, item in ipairs(houseItems) do
            storeRow(box, item[2], item[3] .. "x")
        end
    end
end

-- titles -------------------------------------------------------------------------------------------------
local renderTitles
renderTitles = function()
    if not alive() then
        return
    end
    local view = UI.Titles
    local current = "-"
    for _, entry in ipairs(state.titles.list) do
        if entry.id == state.titles.current then
            current = entry.name
        end
    end
    view.CurrentBox.Current:setText(current)

    local search = state.titleSearch:lower()
    local list = view.AvailableBox.List.list
    list:destroyChildren()
    local matches = {}
    local selected = nil
    for _, entry in ipairs(state.titles.list) do
        local filter = state.titleFilter
        if (filter == "all" or (filter == "permanent" and entry.permanent) or
                (filter == "temporary" and not entry.permanent) or (filter == "unlocked" and entry.unlocked) or
                (filter == "locked" and not entry.unlocked)) and
                (search == "" or entry.name:lower():find(search, 1, true)) then
            table.insert(matches, entry)
            if entry.id == state.titleSelected then
                selected = entry
            end
        end
    end
    selected = selected or matches[1]

    for index, entry in ipairs(matches) do
        local row = g_ui.createWidget("CharTableRow", list)
        local isSelected = entry == selected
        row:setBackgroundColor(isSelected and "#585858" or (index % 2 == 1 and "#484848" or "#414141"))
        row:setTooltip(entry.description)
        row.onClick = function()
            state.titleSelected = entry.id
            -- the row is destroyed by the redraw, so wait for the click to end
            addEvent(renderTitles)
        end
        local name = g_ui.createWidget("CharCell", row)
        name:addAnchor(AnchorTop, "parent", AnchorTop)
        name:addAnchor(AnchorLeft, "parent", AnchorLeft)
        name:setWidth(300)
        name:setText(entry.name)
        if isSelected then
            name:setColor("#f7f7f7")
            local details = g_ui.createWidget("UIWidget", row)
            details:addAnchor(AnchorTop, "parent", AnchorTop)
            details:addAnchor(AnchorLeft, "parent", AnchorLeft)
            details:setMarginTop(2)
            details:setMarginLeft(452)
            details:setSize({ width = 12, height = 12 })
            details:setImageSource("/images/icons/show-gui-help-grey")
            details:setTooltip(entry.description)
        end
        verticalLine(row, 304)
        verticalLine(row, 384)
        for column_, value in pairs({ [340] = entry.permanent, [420] = entry.unlocked }) do
            local mark = g_ui.createWidget("UIWidget", row)
            mark:addAnchor(AnchorTop, "parent", AnchorTop)
            mark:addAnchor(AnchorLeft, "parent", AnchorLeft)
            mark:setMarginTop(3)
            mark:setMarginLeft(column_)
            mark:setSize({ width = 12, height = 9 })
            mark:setImageSource(value and "/images/icons/icon-yes" or "/images/icons/icon-no")
            mark:setPhantom(true)
        end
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
local function readCharacterInfo(protocol, msg)
    local kind = msg:peekU8()
    if kind ~= 3 and kind ~= 4 and kind ~= 5 and kind ~= 11 then
        return false -- the engine reads the other views
    end
    msg:getU8()
    if msg:getU8() > 0 then
        return
    end

    if kind == 3 or kind == 4 then
        local page, pages = msg:getU16(), msg:getU16()
        local entries = {}
        for _ = 1, msg:getU16() do
            local entry = { timestamp = msg:getU32(), text = msg:getString() }
            if kind == 4 then
                local status = msg:getU8()
                entry.status = PVP_STATUS[status] or tostring(status)
            end
            table.insert(entries, entry)
        end
        loadHistory(kind == 3 and "deaths" or "kills", page, pages, entries)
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
        state.achievements = data
        renderAchievements()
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
        loadTitles(current, list)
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

local function combo(widget, options, current, onChange)
    for _, option in ipairs(options) do
        widget:addOption(option)
    end
    widget:setCurrentOption(current, true)
    widget.onOptionChange = function(_, text)
        onChange(text)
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
        function(text)
            state.achievementSort = text
            renderAchievements()
        end)

    local items = UI.Items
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
        renderAppearances()
    end)
    combo(UI.Appearances.Filters.Show, { "Show All" }, "Show All", function() end)

    local titles = UI.Titles.AvailableBox
    radioGroup(titles, { "all", "permanent", "temporary", "unlocked", "locked" }, state.titleFilter, function(id)
        state.titleFilter = id
        renderTitles()
    end)
    titles.SearchClear.onClick = function()
        titles.Search:setText("")
    end
    titles.Search.onTextChange = function(_, text)
        state.titleSearch = text
        renderTitles()
    end
end

local function showModern()
    UI = g_ui.loadUI("character1410", contentContainer)
    UI:show()
    ProtocolGame.unregisterOpcode(OPCODE_CHARACTER_INFO)
    ProtocolGame.registerOpcode(OPCODE_CHARACTER_INFO, readCharacterInfo)

    controllerCyclopedia.ui.CharmsBase:setVisible(true)
    controllerCyclopedia.ui.GoldBase:setVisible(true)
    controllerCyclopedia.ui.BestiaryTrackerButton:setVisible(false)
    controllerCyclopedia.ui.CharmsBase1410:setVisible(true)

    state.view, state.group, state.inspection = "inspect", nil, nil
    state.inspectionItems, state.inspectionSlot = nil, nil
    state.itemSearch, state.titleSearch = "", ""
    setupControls()
    buildStats()
    buildEquipment()
    showEquipment(true)
    updateCharacterBox()
    renderInspection()
    selectView("inspect")
    info(11) -- current title
    info(10) -- loyalty title
    info(9)  -- details of the inspection
end

-- the modern screen replaces the legacy one; older clients keep the previous functions ----------------
local function replace(name, modern)
    local legacy = Cyclopedia[name]
    Cyclopedia[name] = function(...)
        if g_game.getClientVersion() >= 1410 then
            return modern(...)
        end
        return legacy and legacy(...)
    end
end

local showLegacy = showCharacter
function showCharacter()
    if g_game.getClientVersion() >= 1410 then
        return showModern()
    end
    return showLegacy()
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
Cyclopedia.loadCharacterInspection = loadInspection

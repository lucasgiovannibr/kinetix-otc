-- Lens help (client help mode), 15.40: button "Activate client help" on the button bar (ButtonBarPanel.qml, icon
-- /images/icon-lenshelp.png). While the mode is on the cursor is the lens (cursor "lenshelp") and an info box
-- (LenshelpTemplate.qml) shows the caption and text of the element under the mouse. Texts: client.en.qm
-- (lenshelp_texts.lua). Map objects: the lens help id of the item type (appearances), 15.40 (client.exe) table
-- 1000 creatures .. 1112 book. The module only reads other widgets: nothing is changed in other modules.

lensHelpButton = nil

local overlay = nil
local box = nil
local active = false
local hovered = nil -- key of the box on screen

local BOX_WIDTH = 440 -- LenshelpTemplate.qml width
local BOX_OFFSET = 16 -- distance from the mouse (ASSUMED(15.40): the QML template is placed by the C++ controller)

-- Map objects: lens help id of the item type -> key (lenshelp_<key>_title / _text), 15.40 (client.exe)
LensHelpObjects = {
    [1000] = "creatures", [1001] = "player", [1002] = "container",
    [1100] = "ladder", [1101] = "sewergrate", [1102] = "dungeonfloor", [1103] = "lever", [1104] = "door",
    [1105] = "nameddoor", [1106] = "stairs", [1107] = "mailbox", [1108] = "depotbox", [1109] = "dustbin",
    [1110] = "stonepile", [1111] = "sign", [1112] = "book"
}

-- Interface: widget id -> caption key and text key (the QML TibiaLenshelpArea of each widget). Buttons of the button
-- bar share the caption "Shortcuts".
local SHORTCUTS = "buttonbar_lenshelp_caption"
LensHelpWidgets = {
    -- sidebar widgets
    skillWindow = { "skills_caption", "skills_lensehelp" },
    battleWindow = { "battlelist_caption", "battlelist_lenshelp" },
    partyListWindow = { "battlelist_party_caption", "battlelist_party_lenshelp" },
    vipWindow = { "vip_caption", "vip_widget_lenshelp" },
    spelllistWindow = { "spelllistwidget_lenshelp_caption", "spelllistwidget_lenshelp" },
    unjustifiedPointsWindow = { "unjustified_lenshelp_caption", "unjustified_lenshelp" },
    QuestLogTracker = { "quest_tracker_widget_lenshelp_caption", "quest_tracker_widget_lenshelp" },
    BestiaryTracker = { "bestiary_tracker_widget_lenshelp_caption", "bestiary_tracker_widget_lenshelp" },
    preyTracker = { "killtrackerwidget_lenshelp_caption", "killtrackerwidget_lenshelp" },
    imbuementTracker = { "imbuementtrackerwidget_lenshelp_caption", "imbuementtrackerwidget_lenshelp" },
    depotSearchWindow = { "depot_search_lenshelp_caption", "depot_search_lenshelp" },
    playerGuideWindow = { "playerguidewidget_lenshelp_caption", "playerguidewidget_lenshelp" },
    analyserMiniWindow = { "cyclopedia_analytics_lenshelp_caption", "cyclopedia_analytics_lenshelp" },
    huntingAnalyserMiniWindow = { "huntinganalyser_lenshelp_caption", "huntinganalyser_lenshelp" },
    lootAnalyserMiniWindow = { "loot_lenshelp_caption", "loot_lenshelp" },
    supplyAnalyserMiniWindow = { "waste_lenshelp_caption", "waste_lenshelp" },
    xpAnalyserMiniWindow = { "progress_lenshelp_caption", "progress_lenshelp" },
    impactAnalyserMiniWindow = { "impact_caption", "impact_lenshelp" },
    inputAnalyserMiniWindow = { "damageinput_caption", "damageinput_lenshelp" },
    phAnalyserMiniWindow = { "partyhunt_lenshelp_caption", "partyhunt_lenshelp" },
    dropTrackerMiniWindow = { "loottracker_lenshelp_caption", "loottracker_lenshelp" },
    bossCdAnalyserMiniWindow = { "bosstracker_lenshelp_caption", "bosstracker_lenshelp" },
    -- main panel; generic ids (capacity, soul, icons...) count only inside the inventory panel (the Skills window
    -- also has "capacity" and "soul")
    mainmappanel = { "minimap_lenshelp_caption", "minimap_lenshelp" },
    mainhealthmanapanel = { "hp_mana_lenshelp_caption", "hp_mana_lenshelp" },
    maininventorypanel = { "inventory_lenshelp_caption", "inventory_lenshelp" },
    blessings = { "inventory_blessing_lenshelp_caption", "inventory_blessing_lenshelp", parent = "maininventorypanel" },
    capacityPanel = { "inventory_capacity_lenshelp_caption", "inventory_capacity_lenshelp", parent = "maininventorypanel" },
    capacity = { "inventory_capacity_lenshelp_caption", "inventory_capacity_lenshelp", parent = "maininventorypanel" },
    soulPanel = { "inventory_soulpoints_lenshelp_caption", "inventory_soulpoints_lenshelp", parent = "maininventorypanel" },
    soul = { "inventory_soulpoints_lenshelp_caption", "inventory_soulpoints_lenshelp", parent = "maininventorypanel" },
    icons = { "inventory_states_lenshelp_caption", "inventory_states_lenshelp", parent = "maininventorypanel" },
    stop = { "inventory_stop_lenshelp_caption", "inventory_stop_lenshelp", parent = "maininventorypanel" },
    purseButton = { "inventory_store_inbox_lenshelp_caption", "inventory_store_inbox_lenshelp" },
    expert = { "inventory_expert_button_lenshelp_caption", "inventory_expert_button_lenshelp", parent = "maininventorypanel" },
    pvp = { "combatpanel_secure_mode_lenshelp_caption", "combatpanel_secure_mode_lenshelp", parent = "maininventorypanel" },
    store = { "store_button_lenshelp_caption", "store_button_lenshelp", parent = "mainoptionspanel" },
    cooldownWindow = { "spellcooldown_lenshelp_caption", "spellcooldown_lenshelp" },
    -- console
    consoleTabBar = { "chat_tab_lenshelp_caption", "chat_tab_lenshelp" },
    consolePanel = { "chat_lenshelp_caption", "chat_lenshelp" },
    -- button bar
    skillsButton = { SHORTCUTS, "buttonbar_lenshelp_skills" },
    battleButton = { SHORTCUTS, "buttonbar_lenshelp_battle" },
    partyListButton = { SHORTCUTS, "buttonbar_lenshelp_party" },
    vipListButton = { SHORTCUTS, "buttonbar_lenshelp_vip" },
    questLogButton = { SHORTCUTS, "buttonbar_lenshelp_quests" },
    spelllistButton = { SHORTCUTS, "buttonbar_lenshelp_spells" },
    unjustifiedPointsButton = { SHORTCUTS, "buttonbar_lenshelp_unjustified" },
    trackerButton = { SHORTCUTS, "buttonbar_lenshelp_questtracker" },
    QuestLogTrackerButton = { SHORTCUTS, "buttonbar_lenshelp_questtracker" },
    bosstiarytrackerButton = { SHORTCUTS, "buttonbar_lenshelp_bosstiarytracker" },
    taskHuntButton = { SHORTCUTS, "buttonbar_lenshelp_killtracker" },
    analyzerButton = { SHORTCUTS, "buttonbar_lenshelp_analytics" },
    rewardWall = { SHORTCUTS, "buttonbar_lenshelp_dailyreward" },
    compendiumButton = { SHORTCUTS, "buttonbar_lenshelp_compendium" },
    CyclopediaButton = { SHORTCUTS, "buttonbar_lenshelp_cyclopedia" },
    preyButton = { SHORTCUTS, "buttonbar_lenshelp_prey_window" },
    socialButton = { SHORTCUTS, "buttonbar_lenshelp_social" },
    ForgeButton = { SHORTCUTS, "buttonbar_lenshelp_exaltation_forge" },
    bosstiary = { SHORTCUTS, "buttonbar_lenshelp_bosstiary" },
    bossSlot = { SHORTCUTS, "buttonbar_lenshelp_bossslots" },
    wheelButton = { SHORTCUTS, "buttonbar_lenshelp_skill_wheel" },
    imbuementTrackerButton = { SHORTCUTS, "buttonbar_lenshelp_imbuementtrackerwidget" },
    ProficiencyButton = { SHORTCUTS, "buttonbar_lenshelp_weapon_proficiency" },
    controButtons = { SHORTCUTS, "buttonbar_lenshelp_manage_shortcuts" },
    playerGuideButton = { SHORTCUTS, "buttonbar_lenshelp_playerguidewidget" },
    taskboardTrackerButton = { SHORTCUTS, "buttonbar_lenshelp_taskboard" },
    optionsMainButton = { SHORTCUTS, "buttonbar_lenshelp_options" },
    logoutButton = { SHORTCUTS, "buttonbar_lenshelp_logout" },
    lensHelpButton = { SHORTCUTS, "buttonbar_lenshelp_lenshelp" }
}

-- by style (widgets created many times)
LensHelpStyles = {
    ContainerWindow = { "container_lenshelp_caption", "container_lenshelp" }
}

-- by id prefix
LensHelpPrefixes = {
    { "actionbar.", { "actionbar_lenshelp_caption", "actionbar_lenshelp" } }
}

-- --------------------------------------------------------------------- texts

-- the rich text of the official box as plain text: paragraphs and line breaks kept, images and tags removed
function lensHelpPlainText(text)
    -- a line break of the source is only a space, as in any HTML
    text = text:gsub("%s+", " ")
    text = text:gsub("<[bB][rR]%s*/?>", "\n")
    text = text:gsub("</[pP]>%s*<[pP][^>]*>", "\n\n")
    text = text:gsub("</[tT][rR]>%s*", "\n")
    text = text:gsub("</[tT][dD]>%s*", " ")
    text = text:gsub("<[lL][iI][^>]*>", "\n\149 ") -- cp1252 bullet (the fonts have no UTF-8)
    text = text:gsub("<[^>]+>", "")
    text = text:gsub("&nbsp;", " "):gsub("&lt;", "<"):gsub("&gt;", ">"):gsub("&quot;", "\""):gsub("&amp;", "&")
    text = text:gsub("[ \t]+\n", "\n"):gsub("\n[ \t]+", "\n"):gsub("\n\n\n+", "\n\n"):gsub("  +", " ")
    return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- the text of LensHelpLocalizedTexts in the language of the client, already plain
local function localized(key)
    local locales = modules.client_locales
    local locale = locales and locales.getCurrentLocale and locales.getCurrentLocale()
    local texts = locale and LensHelpLocalizedTexts[locale.name]
    return texts and texts[key]
end

local function translated(key)
    local english = LensHelpTexts[key]
    if not english then
        return nil
    end
    return tr(english)
end

-- caption and plain text of an entry { captionKey, textKey }
function lensHelpText(entry)
    local caption = localized(entry[1]) or translated(entry[1])
    local text = localized(entry[2])
    if not text then
        text = translated(entry[2])
        text = text and lensHelpPlainText(text)
    end
    if not caption or not text then
        return nil
    end
    return caption, text
end

-- --------------------------------------------------------------------- lookup

-- lens help id of an item type (appearances). The C++ ThingType keeps it in a uint8_t, so 1000..1112 arrive cut to
-- their low byte (1000 -> 232, 1100 -> 76): both forms are accepted.
local LOW_BYTE = {}
for id, key in pairs(LensHelpObjects) do
    LOW_BYTE[id % 256] = key
end

function lensHelpObjectKey(lensId)
    lensId = tonumber(lensId) or 0
    if lensId <= 0 then
        return nil
    end
    return LensHelpObjects[lensId] or LOW_BYTE[lensId]
end

local function objectEntry(key)
    return { "lenshelp_" .. key .. "_title", "lenshelp_" .. key .. "_text" }
end

local function thingEntry(thing)
    if not thing then
        return nil
    end
    if thing:isCreature() then
        return objectEntry(thing:isLocalPlayer() and "player" or "creatures")
    end
    if thing:isItem() then
        local thingType = g_things.getThingType(thing:getId(), ThingCategoryItem)
        if thingType and thingType:hasLensHelp() then
            local key = lensHelpObjectKey(thingType:getLensHelp())
            if key then
                return objectEntry(key)
            end
        end
        if thing:isContainer() then
            return objectEntry("container")
        end
    end
    return nil
end

local function mapEntry(gameMap, mousePos)
    if not gameMap.getTile then
        return nil
    end
    local tile = gameMap:getTile(mousePos)
    if not tile then
        return nil
    end
    local creature = tile:getTopCreature()
    if creature then
        return thingEntry(creature)
    end
    return thingEntry(tile:getTopLookThing())
end

local function widgetEntry(widget)
    local id = widget:getId() or ""
    local entry = LensHelpWidgets[id]
    if entry then
        if not entry.parent then
            return entry
        end
        local parent = widget:getParent()
        while parent do
            if parent:getId() == entry.parent then
                return entry
            end
            parent = parent:getParent()
        end
    end
    for _, prefix in ipairs(LensHelpPrefixes) do
        if id:sub(1, #prefix[1]) == prefix[1] then
            return prefix[2]
        end
    end
    local style = widget.getStyleName and widget:getStyleName()
    if style and LensHelpStyles[style] then
        return LensHelpStyles[style]
    end
    return nil
end

-- the entry of a widget or of its nearest parent with lens help; the game map asks the tile under the mouse
function lensHelpFindEntry(widget, mousePos)
    -- stops below the root: the root has no style and UIWidget::getStyleName() on it crashes the client
    while widget and widget:getParent() do
        if widget:getId() == "gameMapPanel" then
            return mousePos and mapEntry(widget, mousePos) or nil
        end
        local entry = widgetEntry(widget)
        if entry then
            return entry
        end
        widget = widget:getParent()
    end
    return nil
end

-- --------------------------------------------------------------------- box

local function placeBox(mousePos)
    local root = g_ui.getRootWidget()
    local x = mousePos.x + BOX_OFFSET
    local y = mousePos.y + BOX_OFFSET
    if x + box:getWidth() > root:getWidth() then
        x = mousePos.x - BOX_OFFSET - box:getWidth()
    end
    if y + box:getHeight() > root:getHeight() then
        y = mousePos.y - BOX_OFFSET - box:getHeight()
    end
    box:setPosition({ x = math.max(0, x), y = math.max(0, y) })
end

function showLensHelpBox(caption, text, mousePos)
    if not box then
        box = g_ui.createWidget("LenshelpBox", g_ui.getRootWidget())
    end
    box:getChildById("caption"):setText(caption)
    box:getChildById("content"):setText(text)
    box:show()
    box:raise()
    if mousePos then
        -- the height follows the wrapped text after the layout
        addEvent(function()
            if box and box:isVisible() then
                placeBox(mousePos)
            end
        end)
        placeBox(mousePos)
    end
end

function hideLensHelpBox()
    hovered = nil
    if box then
        box:hide()
    end
end

local function update(mousePos)
    if not active or not overlay then
        return
    end
    overlay:setPhantom(true)
    local widget = g_ui.getRootWidget():recursiveGetChildByPos(mousePos, false)
    overlay:setPhantom(false)
    if box and widget then
        local parent = widget
        while parent do
            if parent == box then
                return
            end
            parent = parent:getParent()
        end
    end
    local entry = widget and lensHelpFindEntry(widget, mousePos)
    if not entry then
        hideLensHelpBox()
        return
    end
    local caption, text = lensHelpText(entry)
    if not caption then
        hideLensHelpBox()
        return
    end
    local key = entry[2]
    if hovered ~= key then
        hovered = key
        showLensHelpBox(caption, text, mousePos)
    else
        placeBox(mousePos)
    end
end

-- --------------------------------------------------------------------- mode

function isLensHelpActive()
    return active
end

function startLensHelp()
    if active then
        return
    end
    active = true
    overlay = g_ui.createWidget("LenshelpOverlay", g_ui.getRootWidget())
    overlay:fill("parent")
    overlay:raise()
    overlay:focus()
    overlay.onMouseMove = function(_, mousePos)
        update(mousePos)
        return true
    end
    -- ASSUMED(15.40): any click ends the help mode (the click is not passed to the widget below)
    overlay.onMousePress = function()
        return true
    end
    overlay.onMouseRelease = function()
        stopLensHelp()
        return true
    end
    overlay.onMouseWheel = function()
        return true
    end
    overlay.onKeyDown = function(_, keyCode)
        if keyCode == KeyEscape then
            stopLensHelp()
            return true
        end
        return false
    end
    g_mouse.pushCursor("lenshelp")
    if lensHelpButton then
        lensHelpButton:setOn(true)
    end
    update(g_window.getMousePosition())
end

function stopLensHelp()
    if not active then
        return
    end
    active = false
    g_mouse.popCursor("lenshelp")
    hideLensHelpBox()
    if overlay then
        overlay:destroy()
        overlay = nil
    end
    if lensHelpButton then
        lensHelpButton:setOn(false)
    end
end

function toggleLensHelp()
    if active then
        stopLensHelp()
    else
        startLensHelp()
    end
end

-- --------------------------------------------------------------------- button

local function createButton()
    if lensHelpButton or not modules.game_mainpanel or not modules.game_mainpanel.addToggleButton then
        return
    end
    lensHelpButton = modules.game_mainpanel.addToggleButton("lensHelpButton", tr("Activate client help"),
        "/images/options/button_empty", toggleLensHelp)
    local icon = g_ui.createWidget("UIWidget", lensHelpButton)
    icon:setId("lensHelpIcon")
    icon:setImageSource("/game_lenshelp/images/icon-lenshelp")
    icon:setSize({ width = 8, height = 13 })
    icon:addAnchor(AnchorHorizontalCenter, "parent", AnchorHorizontalCenter)
    icon:addAnchor(AnchorVerticalCenter, "parent", AnchorVerticalCenter)
    icon:setPhantom(true)
    lensHelpButton:setOn(false)
end

function online()
    createButton()
end

function offline()
    stopLensHelp()
end

function init()
    installLensHelpTranslations()
    g_ui.importStyle("lenshelp")
    connect(g_game, { onGameStart = online, onGameEnd = offline })
    if g_game.isOnline() then
        online()
    end
end

function terminate()
    disconnect(g_game, { onGameStart = online, onGameEnd = offline })
    stopLensHelp()
    if box then
        box:destroy()
        box = nil
    end
    if lensHelpButton then
        lensHelpButton:destroy()
        lensHelpButton = nil
    end
end

-- LuaFormatter off
local DEBUG_MODE = false

local function debugPrint(...)
    if DEBUG_MODE then
        print("InfoBanner Debug:", ...)
    end
end

local ROLL_FRAMES = {
    "/game_notifications/assets/images/infobanner/backdrop-infobanner-anim0",
    "/game_notifications/assets/images/infobanner/backdrop-infobanner-anim1",
    "/game_notifications/assets/images/infobanner/backdrop-infobanner-anim2", 
    "/game_notifications/assets/images/infobanner/backdrop-infobanner-anim3",
    "/game_notifications/assets/images/infobanner/backdrop-infobanner-anim4",
    "/game_notifications/assets/images/infobanner/backdrop-infobanner-anim5",
    "/game_notifications/assets/images/infobanner/backdrop-infobanner-anim6", 
    "/game_notifications/assets/images/infobanner/backdrop-infobanner-anim7"
}

-- Tempos e medidas do InfoBanner.qml e do InfoBannerAnimation.qml oficiais (15.40, lidos do client.exe):
-- o banner aparece em FADE_MS, desenrola em ANIMATION_MS (easing OutQuad), fica HOLD_MS aberto e fecha
-- no sentido inverso (enrola em ANIMATION_MS e some em FADE_MS).
local FADE_MS = 150
local ANIMATION_MS = 570
local DEFAULT_HOLD_MS = 3500
local TICK_MS = 16

-- Linha do tempo de referencia (0..570 ms) que decide largura do papel e quadro do rolo.
local REFERENCE_DURATION_MS = 570
local GROWTH_START_MS = 300
local GROWTH_STOP_MS = 560
local CLOSED_WIDTH = 76
local NEARLY_OPENED_WIDTH = 273
local OPENED_WIDTH = 289

-- Posicao do papel dentro do container (ver templates/infobanner.otui) e encaixe do rolo na borda direita.
local PAPER_X = 12
local PAPER_Y = 18
local PAPER_HEIGHT = 88
local ROLL_HEIGHT = 105
local ROLL_BOTTOM_MARGIN = 1
-- O papel fica 26 px abaixo do topo do mapa no oficial (topMargin do InfoBannerManager).
local BANNER_TOP_MARGIN = 26

local eventCategory = {
    CLIENT_EVENT_TYPE_SIMPLE = 1,
    CLIENT_EVENT_TYPE_ACHIEVEMENT = 2,
    CLIENT_EVENT_TYPE_TITLE = 3,
    CLIENT_EVENT_TYPE_LEVEL = 4,
    CLIENT_EVENT_TYPE_SKILL = 5,
    CLIENT_EVENT_TYPE_BESTIARY = 6,
    CLIENT_EVENT_TYPE_BOSSTIARY = 7,
    CLIENT_EVENT_TYPE_QUEST = 8,
    CLIENT_EVENT_TYPE_COSMETIC = 9,
    CLIENT_EVENT_TYPE_PROFICIENCY = 10,
    CLIENT_EVENT_TYPE_BOUNTY_TASK = 11,
    CLIENT_EVENT_TYPE_WEEKLY_TASK = 12,
    CLIENT_EVENT_TYPE_SPELL_UNLOCKED = 13,
    CLIENT_EVENT_TYPE_LEADER_MONSTER_KILLED = 14,
    CLIENT_EVENT_TYPE_SUBAREA_UNLOCKED = 15,
    CLIENT_EVENT_TYPE_AREA_UNLOCKED = 16,
    CLIENT_EVENT_TYPE_LAST = 17
}

local eventType = {
    CLIENT_EVENT_NONE = 0,
    CLIENT_EVENT_BOSSDEFEATED = 1,
    CLIENT_EVENT_DEATHPVE = 2,
    CLIENT_EVENT_DEATHPVP = 3,
    CLIENT_EVENT_PLAYERKILLASSIST = 4,
    CLIENT_EVENT_PLAYERKILL = 5,
    CLIENT_EVENT_PLAYERATTACKING = 6,
    CLIENT_EVENT_TREASUREFOUND = 7,
    CLIENT_EVENT_GIFTOFLIFE = 8,
    CLIENT_EVENT_ATTACKSTOPPED = 9,
    CLIENT_EVENT_CAPACITYLIMIT = 10,
    CLIENT_EVENT_OUTOFAMMO = 11,
    CLIENT_EVENT_TARGETTOOCLOSE = 12,
    CLIENT_EVENT_OUTOFSOULPOINTS = 13,
    CLIENT_EVENT_TUTORIALCOMPLETE = 14,
    CLIENT_EVENT_WEEKLYTASKANYCREATURE = 15,
    CLIENT_EVENT_PROMOTION = 16,
    CLIENT_EVENT_LAST = 17
}

local skinType = {
    outfit = 0,
    addon1 = 1,
    addon2 = 2,
    mount = 3
}

local SkillId = {
    Magic = 1,
    Sword = 2,
    Club = 3,
    Axe = 4,
    Fist = 5,
    Distance = 6,
    Shielding = 7,
    Fishing = 8
}

local skillNames = {
    [SkillId.Magic]     = { name = "Magic Level",        icon = "magic" },
    [SkillId.Sword]     = { name = "Sword Fighting",     icon = "sword" },
    [SkillId.Club]      = { name = "Club Fighting",      icon = "club" },
    [SkillId.Axe]       = { name = "Axe Fighting",       icon = "axe" },
    [SkillId.Fist]      = { name = "Fist Fighting",      icon = "fist" },
    [SkillId.Distance]  = { name = "Distance Fighting",  icon = "distance" },
    [SkillId.Shielding] = { name = "Shielding",          icon = "shielding" },
    [SkillId.Fishing]   = { name = "Fishing",            icon = "fishing" }
}

-- LuaFormatter on

-- nome da área ou subárea da Cyclopedia (map-*.dat); nil quando o id não existe
local function cyclopediaAreaName(areaId)
    local mapData = modules.game_cyclopedia and modules.game_cyclopedia.CyclopediaMapData
    if not mapData then
        return nil
    end
    local ok, data = pcall(mapData.get, g_game.getClientVersion())
    local area = ok and data and data.areas and data.areas[areaId]
    return area and area.name ~= '' and area.name or nil
end

-- Official texts: InfoBannerWrapper.qml (bannerTypeToInfo) and client.en.qm (keys info_banner_*), 15.40 (client.exe).
-- The .qm uses "%1"/"%2"; here they are "%s" for tr()/string.format.
local TEXTS = {
    auto_attack_spamming = { "Attack Stopped", "Only click once to attack your target." },
    capacity_warning = { "Capacity Limit", "Remove items before adding new ones." },
    ammunition_depleted = { "Out of Ammunition", "You have no arrow or bolt equipped." },
    adjacent_target = { "Target Too Close", "You are using a ranged auto-attack at melee distance." },
    soulpoints_depleted = { "Out of Soul Points", "You don't have enough soul points to cast this spell." },
    leave_newhaven = { "Off to New Shores", "Leave the village and set sail to start your real adventure." },
    weekly_task_any_creature_finished = { "Weekly Task", "Completed task: Any creature." },
    promotion_unlocked = { "Promotion Granted", "You now benefit from various new bonuses." },
    level_up = { "Level %s", "You gained hit points, mana, and capacity." },
    promotion_text = "Premium players can now receive a promotion.",
    skill_up_text = "Your skill has advanced to level %s",
    bestiary_revealed = { "New Bestiary", 'You have discovered "%s".' },
    bestiary_stage_unlocked = { "Bestiary Progress", 'You have progressed "%s".' },
    bosstiary_revealed = { "New Bosstiary", 'You have discovered "%s".' },
    bosstiary_stage_unlocked = { "Bosstiary Progress", 'You have progressed "%s".' },
    quest_started = { "Quest started", 'You have begun "%s".' },
    quest_completed = { "Quest completed", 'You have finished "%s".' },
    achievement = { "New Achievement", 'You have earned "%s".' },
    title = { "Title Gained", 'You have earned "%s".' },
    outfit_unlocked = { "Outfit Unlocked", 'You have unlocked "%s".' },
    addon_unlocked = { "Addon Unlocked", 'You have unlocked "%s (Addon %s)".' },
    mount_unlocked = { "Mount Unlocked", 'You have unlocked "%s".' },
    weapon_proficiency = { "Weapon Proficiency", 'You have improved "%s".' },
    bounty_task_finished = { "Bounty Task", 'Completed task: "%s".' },
    weekly_task_specific_creature_finished = { "Weekly Task", 'Completed task: "%s".' },
    spell_unlocked = { "New Spell Unlocked", 'You have unlocked a new spell: "%s".' },
    leader_monster_killed = { "Echo Warden Killed", "You have received %d Charm Points." }, -- %d: key of the locales
    subarea_unlocked = { "Subarea Unlocked", '"%s"' },
    area_unlocked = { "Area Unlocked", '"%s"' }
}

-- Icons: InfoBannerIcon.qml (qrc:/images/tutorial/icon-infobanner-*.png of graphics_resources.rcc)
local ICON_PATH = "/game_notifications/assets/images/nodo/icon-infobanner-"
local function icon(name)
    return ICON_PATH .. name
end

-- Simple events (u8 after the type): eventType of the 0x75 payload that reach Lua (the lower ones take screenshots)
local simpleBanners = {
    [eventType.CLIENT_EVENT_ATTACKSTOPPED] = { key = "auto_attack_spamming", icon = "hint" },
    [eventType.CLIENT_EVENT_CAPACITYLIMIT] = { key = "capacity_warning", icon = "hint" },
    [eventType.CLIENT_EVENT_OUTOFAMMO] = { key = "ammunition_depleted", icon = "hint" },
    [eventType.CLIENT_EVENT_TARGETTOOCLOSE] = { key = "adjacent_target", icon = "hint" },
    [eventType.CLIENT_EVENT_OUTOFSOULPOINTS] = { key = "soulpoints_depleted", icon = "hint" },
    [eventType.CLIENT_EVENT_TUTORIALCOMPLETE] = { key = "leave_newhaven", icon = "offtonewshores" },
    [eventType.CLIENT_EVENT_WEEKLYTASKANYCREATURE] = { key = "weekly_task_any_creature_finished", icon = "weeklytask" },
    [eventType.CLIENT_EVENT_PROMOTION] = { key = "promotion_unlocked", icon = "promotion" }
}

local function info(key, iconName, extraData, ...)
    local entry = TEXTS[key]
    return {
        title = tr(entry[1]),
        desc = tr(entry[2], ...),
        img = icon(iconName),
        extraData = extraData or {}
    }
end

local function raceName(raceId)
    local race = raceId and g_things.getRaceData(raceId)
    if race and race.name and race.name ~= '' then
        return race.name:capitalizeWords()
    end
    return nil
end

-- Builds { title, desc, img, extraData } for one 0x75 event as the official bannerTypeToInfo; nil = no banner
-- (the official returns {} and shows nothing when a name is missing).
function notificationsController.bannerInfo(eventCat, ...)
    local args = { ... }
    if eventCat == eventCategory.CLIENT_EVENT_TYPE_SIMPLE then
        local entry = simpleBanners[args[1]]
        return entry and info(entry.key, entry.icon) or nil

    elseif eventCat == eventCategory.CLIENT_EVENT_TYPE_LEVEL then
        local level = tonumber(args[1]) or -1
        -- level 20: promotion text and icon (InfoBannerWrapper.qml / InfoBannerIcon.qml)
        local result = {
            title = tr(TEXTS.level_up[1], level),
            desc = tr(level == 20 and TEXTS.promotion_text or TEXTS.level_up[2]),
            img = icon(level == 20 and "promotion" or "levelup"),
            extraData = {}
        }
        return result

    elseif eventCat == eventCategory.CLIENT_EVENT_TYPE_SKILL then
        local data = skillNames[args[1]]
        if not data then
            return nil
        end
        return {
            title = tr(data.name),
            desc = tr(TEXTS.skill_up_text, tonumber(args[2]) or -1),
            img = icon("skill-" .. data.icon),
            extraData = {}
        }

    elseif eventCat == eventCategory.CLIENT_EVENT_TYPE_BESTIARY or eventCat == eventCategory.CLIENT_EVENT_TYPE_BOSSTIARY then
        local prefix = eventCat == eventCategory.CLIENT_EVENT_TYPE_BESTIARY and "bestiary" or "bosstiary"
        local raceId, stage = args[1], tonumber(args[2]) or 1
        local name = raceName(raceId) or "unknown"
        -- stage 1 = revealed, any other = stage unlocked (official); ASSUMED(15.40): the u8 is the stage
        local key = prefix .. (stage == 1 and "_revealed" or "_stage_unlocked")
        return info(key, "unlock", { raceId = raceId }, name)

    elseif eventCat == eventCategory.CLIENT_EVENT_TYPE_QUEST then
        local completed = args[2] == 1 or args[2] == true
        return info(completed and "quest_completed" or "quest_started", "quests", nil, args[1] or "unknown")

    elseif eventCat == eventCategory.CLIENT_EVENT_TYPE_ACHIEVEMENT then
        if not args[1] or args[1] == '' then
            return nil
        end
        return info("achievement", "achievements", nil, args[1])

    elseif eventCat == eventCategory.CLIENT_EVENT_TYPE_TITLE then
        if not args[1] or args[1] == '' then
            return nil
        end
        return info("title", "title", nil, args[1])

    elseif eventCat == eventCategory.CLIENT_EVENT_TYPE_COSMETIC then
        -- u16 outfit id, string name, u8 type; ASSUMED(15.40): 0 outfit, 1 addon 1, 2 addon 2, 3 mount
        local lookType, name, kind = args[1], args[2], tonumber(args[3])
        if not name or name == '' then
            return nil
        end
        local extraData = { creatureId = lookType, skinType = kind }
        if kind == skinType.outfit then
            return info("outfit_unlocked", "unlock", extraData, name)
        elseif kind == skinType.addon1 or kind == skinType.addon2 then
            return info("addon_unlocked", "unlock", extraData, name, kind)
        elseif kind == skinType.mount then
            return info("mount_unlocked", "unlock", extraData, name)
        end
        return nil

    elseif eventCat == eventCategory.CLIENT_EVENT_TYPE_PROFICIENCY then
        -- u16 object id, string name (the official shows the object in the icon)
        if not args[2] or args[2] == '' then
            return nil
        end
        return info("weapon_proficiency", "unlock", { itemId = args[1] }, args[2])

    elseif eventCat == eventCategory.CLIENT_EVENT_TYPE_BOUNTY_TASK then
        -- ASSUMED(15.40): the u16 is the race id (the C++ reader calls it taskId; the InfoBannerIcon.qml shows a
        -- creature through its raceRendererComponent)
        local name = raceName(args[1])
        if not name then
            return nil
        end
        return info("bounty_task_finished", "unlock", { raceId = args[1] }, name)

    elseif eventCat == eventCategory.CLIENT_EVENT_TYPE_WEEKLY_TASK then
        -- ASSUMED(15.40): race 0 is the "any creature" task (own icon, no creature)
        if not args[1] or args[1] == 0 then
            return info("weekly_task_any_creature_finished", "weeklytask")
        end
        local name = raceName(args[1])
        if not name then
            return nil
        end
        return info("weekly_task_specific_creature_finished", "unlock", { raceId = args[1] }, name)

    elseif eventCat == eventCategory.CLIENT_EVENT_TYPE_SPELL_UNLOCKED then
        local spell = Spells and Spells.getSpellDataById and Spells.getSpellDataById(args[1])
        if not spell or not spell.name or spell.name == '' then
            return nil
        end
        return info("spell_unlocked", "unlock", { spellClientId = spell.clientId }, spell.name)

    elseif eventCat == eventCategory.CLIENT_EVENT_TYPE_LEADER_MONSTER_KILLED then
        local raceId = args[1]
        local extraData = {}
        if raceId and g_things.getRaceData(raceId) then
            extraData.raceId = raceId
        end
        return info("leader_monster_killed", "unlock", extraData, tonumber(args[2]) or 0)

    elseif eventCat == eventCategory.CLIENT_EVENT_TYPE_SUBAREA_UNLOCKED or eventCat == eventCategory.CLIENT_EVENT_TYPE_AREA_UNLOCKED then
        -- the official shows no banner when it does not find the name
        local name = cyclopediaAreaName(args[1])
        if not name then
            g_logger.debug(string.format("Info banner: area %s not found in the Cyclopedia map data.", tostring(args[1])))
            return nil
        end
        local key = eventCat == eventCategory.CLIENT_EVENT_TYPE_AREA_UNLOCKED and "area_unlocked" or "subarea_unlocked"
        return info(key, "pointofinterest", nil, name)
    end
    return nil
end

notificationsController.event = nil
notificationsController.state = "idle"
notificationsController.queue = {}
notificationsController.widgets = {}

-- the hints and level 20 also go to the Server Log, as "Caption. Text", even without the banner (FUN_1402ea170)
local function isLogged(eventCat, value)
    return eventCat == eventCategory.CLIENT_EVENT_TYPE_SIMPLE or
        (eventCat == eventCategory.CLIENT_EVENT_TYPE_LEVEL and tonumber(value) == 20)
end

function notificationsController:onClientEvent(eventCat, ...)
    local banner = notificationsController.bannerInfo(eventCat, ...)
    if banner and isLogged(eventCat, ...) then
        modules.game_textmessage.displayLocalMessage(banner.title .. '. ' .. banner.desc)
    end
    if not modules.client_options.getOption("showInfoBanner") then
        g_logger.debug("The server has sent infobaner, but the checkbox in client_options is disabled..")
        return
    end
    if not banner then
        debugPrint("No info banner for eventCat:", eventCat)
        return
    end
    -- same type and same data = same banner (compareFunction of InfoBannerWrapper.qml)
    local parts = { tostring(eventCat) }
    for i = 1, select('#', ...) do
        parts[#parts + 1] = tostring((select(i, ...)))
    end
    self:show(banner.title, banner.desc, banner.img, DEFAULT_HOLD_MS, banner.extraData, table.concat(parts, '\0'))
end
-- Show Info Banner turned off: the open banner rolls up and the waiting ones are dropped
function closeInfoBanners()
    notificationsController.queue = {} -- ASSUMED(15.40): only the open one was seen closing
    if notificationsController.state == "opening" and notificationsController.percent == 0 then
        notificationsController:hideImmediate()
    elseif notificationsController.state == "opening" or notificationsController.state == "holding" then
        notificationsController:close()
    end
end

function infoBanner_onTerminate()
    notificationsController:hideImmediate()
end

function notificationsController:ensure()
    if self.ui and not self.ui:isDestroyed() then
        return
    end

    g_ui.importStyle('/game_notifications/templates/infobanner')
    self.ui = g_ui.createWidget('InfoBannerWindow', modules.game_interface.getMapPanel())
    self.ui:hide()

    self.widgets = {
        clip = self.ui:getChildById('clip'),
        anim = self.ui:getChildById('animation'),
        icon = self.ui:getChildById('icon'),
        title = self.ui:recursiveGetChildById('title'),
        desc = self.ui:recursiveGetChildById('desc'),
        append = self.ui:getChildById('append')
    }

    debugPrint("Widget Initialized/Ensured")
end

function notificationsController:updateBannerPosition()
    if not self.ui or self.ui:isDestroyed() then
        return
    end

    local statsBarHeight = modules.game_interface.StatsBar.getHeight()
    local marginTop = statsBarHeight + BANNER_TOP_MARGIN - PAPER_Y
    self.ui:setMarginTop(marginTop)
    debugPrint("Banner margin-top set to:", marginTop)
end

function notificationsController:cancelEvent()
    if self.event then
        removeEvent(self.event)
        self.event = nil
    end
end

-- InfoBannerWrapper.qml (onShowInfoBanner): at most 5 banners counting the open one, and a banner equal to the
-- open one or to one in the queue is dropped
local MAX_BANNERS = 5

function notificationsController:show(title, desc, img, holdMs, extraData, key)
    key = key or table.concat({ tostring(title), tostring(desc), tostring(img) }, '\0')
    local shown = self.state ~= "idle" and self.currentKey ~= nil
    if #self.queue >= MAX_BANNERS - (shown and 1 or 0) then
        debugPrint("Queue full, banner dropped ->", tostring(title))
        return
    end
    if shown and self.currentKey == key then
        return
    end
    for _, queued in ipairs(self.queue) do
        if queued.key == key then
            return
        end
    end

    self:ensure()
    debugPrint("Adding to queue ->", tostring(title))

    table.insert(self.queue, {
        title = title,
        desc = desc,
        img = img,
        holdMs = holdMs or DEFAULT_HOLD_MS,
        extraData = extraData or {},
        key = key
    })
    if self.state == "idle" then
        self:processNext()
    end
end

-- calculateBackdropWidth do oficial: parado fechado ate 300 ms, cresce em linha ate 273 px em 560 ms
-- e so no fim (570 ms) abre os ultimos pixels, quando o rolo ja se desfez na borda do papel.
local function backdropWidth(timestamp)
    if timestamp <= GROWTH_START_MS then
        return CLOSED_WIDTH
    elseif timestamp <= GROWTH_STOP_MS then
        local progress = (timestamp - GROWTH_START_MS) / (GROWTH_STOP_MS - GROWTH_START_MS)
        return CLOSED_WIDTH + (NEARLY_OPENED_WIDTH - CLOSED_WIDTH) * progress
    elseif timestamp < REFERENCE_DURATION_MS then
        return NEARLY_OPENED_WIDTH
    end
    return OPENED_WIDTH
end

-- calculateRightBorderFrame do oficial: 0 parado, 1 antes de crescer, 2..5 pela largura (a espiral
-- diminui conforme o papel sai do rolo), 6 e 7 o rolo se achatando na borda; -1 = sem rolo.
local function rollFrame(timestamp, width)
    if timestamp == 0 then
        return 0
    elseif timestamp < GROWTH_START_MS then
        return 1
    elseif width < 176 then
        return 2
    elseif width < 210 then
        return 3
    elseif width < 229 then
        return 4
    elseif width < 254 then
        return 5
    elseif timestamp < GROWTH_STOP_MS then
        return 6
    elseif timestamp < REFERENCE_DURATION_MS then
        return 7
    end
    return -1
end

local function rollLeftMargin(frame)
    if frame < 2 then
        return -7
    elseif frame == 6 then
        return 0
    end
    return -6
end

local function outQuad(x)
    return 1 - (1 - x) * (1 - x)
end

-- percent vai de 0 a 100, como o animationPercent do oficial.
function notificationsController:applyAnimationPercent(percent)
    self.percent = percent
    local timestamp = REFERENCE_DURATION_MS * (percent / 100)
    local width = math.floor(backdropWidth(timestamp))
    local frame = rollFrame(timestamp, width)

    self.widgets.clip:setWidth(width)

    local roll = self.widgets.anim
    if frame < 0 then
        roll:hide()
        return
    end
    roll:setImageSource(ROLL_FRAMES[frame + 1])
    roll:setMarginLeft(PAPER_X + width + rollLeftMargin(frame))
    roll:setMarginTop(PAPER_Y + PAPER_HEIGHT - ROLL_BOTTOM_MARGIN - ROLL_HEIGHT)
    roll:show()
end

-- Roda fn(t) com t de 0 a 1 ao longo de durationMs e chama onDone no fim.
function notificationsController:tween(durationMs, fn, onDone)
    local startTime = g_clock.millis()
    local function step()
        self.event = nil
        if not self.ui or self.ui:isDestroyed() then
            self.state = "idle"
            return
        end
        local t = math.min(1, (g_clock.millis() - startTime) / durationMs)
        fn(t)
        if t < 1 then
            self.event = scheduleEvent(step, TICK_MS)
        else
            onDone()
        end
    end
    fn(0)
    self.event = scheduleEvent(step, TICK_MS)
end

function notificationsController:resetBanner()
    local w = self.ui
    w:setOpacity(0)
    w:show()

    if self.widgets.append then
        self.widgets.append:destroyChildren()
    end

    self:applyAnimationPercent(0)
end

-- Item, criatura ou outfit no lugar do icone (InfoBannerIcon do oficial).
function notificationsController:fillAppend(extraData)
    local appendW = self.widgets.append
    appendW:destroyChildren()

    local function create(class)
        local widget = g_ui.createWidget(class, appendW)
        widget:setSize({ width = 64, height = 64 })
        widget:addAnchor(AnchorHorizontalCenter, 'parent', AnchorHorizontalCenter)
        widget:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
        widget:setPhantom(true)
        return widget
    end

    if extraData.itemId then
        create('UIItem'):setItemId(extraData.itemId)
    elseif extraData.raceId then
        local raceData = g_things.getRaceData(extraData.raceId)
        if not raceData or (raceData.raceId == 0 and (not raceData.outfit or raceData.outfit.type == 0)) then
            g_logger.warning(string.format("Creature with race id %s was not found.", extraData.raceId))
        else
            create('UICreature'):setOutfit(raceData.outfit)
        end
    elseif extraData.spellClientId then
        -- spell icon inside the spell border (spellRendererComponent of InfoBannerIcon.qml)
        local spellIcon = create('UIWidget')
        spellIcon:setSize({ width = 32, height = 32 })
        spellIcon:setImageSource(Spells.getIconFileByProfile('Default'))
        spellIcon:setImageClip(Spells.getImageClip(extraData.spellClientId, 'Default'))
        local border = g_ui.createWidget('UIWidget', spellIcon)
        border:fill('parent')
        border:setPhantom(true)
        border:setImageSource('/game_tutorial/assets/images/border-vocationinfo-spells')
    elseif extraData.creatureId then
        -- colors 95, 113, 39, 15 of outfitRendererComponent (InfoBannerIcon.qml); ASSUMED(15.40): the official
        -- createColorFromEightBitHSV index is the outfit color index
        local outfit = { type = extraData.creatureId, head = 95, body = 113, legs = 39, feet = 15 }
        if extraData.skinType == skinType.addon1 or extraData.skinType == skinType.addon2 then
            outfit.addons = extraData.skinType
        end
        create('UICreature'):setOutfit(outfit)
    end
end

function notificationsController:processNext()
    self:cancelEvent()
    if #self.queue == 0 then
        debugPrint("Queue empty. Unloading UI.")
        self.currentKey = nil
        self.state = "idle"
        if self.ui then
            self:destroyUI()
            self.widgets = {}
        end
        return
    end
    self:updateBannerPosition()
    local data = table.remove(self.queue, 1)
    self.currentKey = data.key
    if not self.ui or self.ui:isDestroyed() then
        self.currentKey = nil
        self.state = "idle"
        return
    end
    self:resetBanner()
    if data.img then
        self.widgets.icon:setImageSource(data.img)
    end
    self.widgets.title:setText(data.title or "")
    self.widgets.desc:setText(data.desc or "")

    if data.extraData and self.widgets.append then
        self:fillAppend(data.extraData)
    end

    self.state = "opening"
    debugPrint("Starting Banner ->", data.title)
    self:animateOpen(data.holdMs)
end

-- Transicao closed -> open do oficial: opacidade 0 -> 1 em 150 ms, depois desenrola em 570 ms (OutQuad)
-- e so entao comeca a contar o tempo aberto.
function notificationsController:animateOpen(holdMs)
    self:tween(FADE_MS, function(t)
        self.ui:setOpacity(t)
    end, function()
        self:tween(ANIMATION_MS, function(t)
            self:applyAnimationPercent(100 * outQuad(t))
        end, function()
            self.state = "holding"
            self.event = scheduleEvent(function()
                self:close()
            end, holdMs)
        end)
    end)
end

-- Transicao open -> closed do oficial: enrola de volta em 570 ms (OutQuad) e some em 150 ms.
function notificationsController:close()
    if not self.ui or self.ui:isDestroyed() then
        return
    end
    self:cancelEvent()
    self.state = "closing"
    local from = self.percent
    debugPrint("Closing phase.")
    self:tween(ANIMATION_MS, function(t)
        self:applyAnimationPercent(from * (1 - outQuad(t)))
    end, function()
        self:tween(FADE_MS, function(t)
            self.ui:setOpacity(1 - t)
        end, function()
            self:exit()
        end)
    end)
end

function notificationsController:exit()
    if not self.ui or self.ui:isDestroyed() then
        return
    end
    self:cancelEvent()
    debugPrint("Exit finished.")
    self.ui:hide()
    self.ui:setOpacity(1)
    self.state = "idle"
    self:processNext()
end

function notificationsController:hideImmediate()
    self:cancelEvent()
    if self.ui then
        self:destroyUI()
        self.widgets = {}
    end
    self.queue = {}
    self.currentKey = nil
    self.state = "idle"
    debugPrint("Reset Immediate and Unloaded.")
end

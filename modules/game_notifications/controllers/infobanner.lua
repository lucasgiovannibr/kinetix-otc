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
    CLIENT_EVENT_LAST = 15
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

local infoPopUp = {
    [eventCategory.CLIENT_EVENT_TYPE_BOUNTY_TASK] = {
        --type(int), raceId(int)
        {
            title = "Bounty Task Completed",
            description = "Claim your reward for '%s'",
            img = "/game_notifications/assets/images/nodo/icon-infobanner-unlock"
        }
    },
    [eventCategory.CLIENT_EVENT_TYPE_WEEKLY_TASK] = {
        --type(int), raceId(int)
        {
            title = "Weekly Task Completed",
            description = "You have finished hunting '%s'",
            img = "/game_notifications/assets/images/nodo/icon-infobanner-weeklytask"
        }
    },
    [eventCategory.CLIENT_EVENT_TYPE_COSMETIC] = {
        --type(int), lookType(int), skinName(string), skinType(int)
        {
            title = "Outfit Unlocked",
            description = "You have unlocked '%s'", --skinName
            hasCreatureId = true,
            img = "/game_notifications/assets/images/nodo/icon-infobanner-unlock"
        }
    },
    [eventCategory.CLIENT_EVENT_TYPE_BOSSTIARY] = {
        --type(int), raceId(int), progressLevel(int)
        {
            title = "Bosstiary Progress",
            description = "You have progressed '%s'",--progressLevel
            hasRaceId = true,
            img = "/game_notifications/assets/images/nodo/icon-infobanner-unlock"
        }
    },
    [eventCategory.CLIENT_EVENT_TYPE_BESTIARY] = {
        --type(int), raceId(int), progressLevel(int)
        {
            title = "Bestiary Progress",
            description = "You have progressed '%s'", --progressLevel
            hasRaceId = true,
            img = "/game_notifications/assets/images/nodo/icon-infobanner-unlock"
        }
    },
    [eventCategory.CLIENT_EVENT_TYPE_ACHIEVEMENT] = {
        -- type(int), name(string)
        {
            title = "New Achievement",
            description = "You have earned '%s'", --name
            img = "/game_notifications/assets/images/nodo/icon-infobanner-achievements"
        }
    },
    [eventCategory.CLIENT_EVENT_TYPE_TITLE] = {
        -- type(int), name(string)
        {
            title = "Title Gained",
            description = "You have earned '%s'", --name
            img = "/game_notifications/assets/images/nodo/icon-infobanner-title"
        }
    },
    [eventCategory.CLIENT_EVENT_TYPE_PROFICIENCY] = {
        -- type(int), itemId(int), message(string)
        {
            title = "Weapon Proficiency",
            description = "you have improved '%s'", -- message
            hasItemId = true,
            img = "/game_notifications/assets/images/nodo/icon-infobanner-unlock"
        }
    },
    [eventCategory.CLIENT_EVENT_TYPE_QUEST] = {
        -- type(int), questName(string), isCompleted(bool)
        [true] = { -- isCompleted(bool)
            title = "Quest completed",
            description = "you have finished '%s'",
            img = "/game_notifications/assets/images/nodo/icon-infobanner-quests"
        },
        [false] = { -- isCompleted(bool)
            title = "Quest started",
            description = "you have begun '%s'",
            img = "/game_notifications/assets/images/nodo/icon-infobanner-quests"
        }
    },
    [eventCategory.CLIENT_EVENT_TYPE_LEVEL] = {
        {
            title = "Level %d!",
            description = "You gained hit points, mana, and capacity.",
            img = "/game_notifications/assets/images/nodo/icon-infobanner-levelup"
        }
    },
    [eventCategory.CLIENT_EVENT_TYPE_SKILL] = {
        -- type(int), skillId(int), level(int)
        {
            title = "%s",
            description = "your skill has advanced to level %d",
            img = "/game_notifications/assets/images/nodo/icon-infobanner-skill-%s"
        }
    },
    -- textos e ícones do oficial: InfoBannerWrapper.qml / InfoBannerIcon.qml e client.en.qm
    [eventCategory.CLIENT_EVENT_TYPE_LEADER_MONSTER_KILLED] = {
        -- type(int), raceId(int), charmPoints(int)
        {
            title = "Echo Warden Killed",
            description = "You have received %d Charm Points.",
            img = "/game_notifications/assets/images/nodo/icon-infobanner-unlock"
        }
    },
    [eventCategory.CLIENT_EVENT_TYPE_SUBAREA_UNLOCKED] = {
        -- type(int), subAreaId(int)
        {
            title = "Subarea Unlocked",
            description = '"%s"',
            img = "/game_notifications/assets/images/nodo/icon-infobanner-pointofinterest"
        }
    },
    [eventCategory.CLIENT_EVENT_TYPE_AREA_UNLOCKED] = {
        -- type(int), areaId(int)
        {
            title = "Area Unlocked",
            description = '"%s"',
            img = "/game_notifications/assets/images/nodo/icon-infobanner-pointofinterest"
        }
    },
    [eventCategory.CLIENT_EVENT_TYPE_SIMPLE] = {
        -- type(int), eventType(int)  
        [eventType.CLIENT_EVENT_CAPACITYLIMIT] = {
            title = "Capacity Limit",
            description = "Remove items before adding new ones.",
            img = "/game_notifications/assets/images/nodo/icon-infobanner-quests"
        },
        [eventType.CLIENT_EVENT_OUTOFAMMO] = {
            title = "Out of Ammunition",
            description = "You have no arrow or bolt equipped.",
            img = "/game_notifications/assets/images/nodo/icon-infobanner-hint"
        },
        [eventType.CLIENT_EVENT_TARGETTOOCLOSE] = {
            title = "Target Too Close",
            description = "You are using a ranged auto-attack at melee distance.",
            img = "/game_notifications/assets/images/nodo/icon-infobanner-hint"
        },
        [eventType.CLIENT_EVENT_OUTOFSOULPOINTS] = {
            title = "Out of Soul Points",
            description = "You don't have enough soul points to cast this spell.",
            img = "/game_notifications/assets/images/nodo/icon-infobanner-hint"
        },
        [eventType.CLIENT_EVENT_TUTORIALCOMPLETE] = {
            title = "Off to New Shores",
            description = "Leave the village and set sail to start your real adventure.",
            img = "/game_notifications/assets/images/nodo/icon-infobanner-offtonewshores"
        }
    }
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

notificationsController.event = nil
notificationsController.state = "idle"
notificationsController.queue = {}
notificationsController.widgets = {}

function notificationsController:onClientEvent(eventCat, ...)
    if not modules.client_options.getOption("showInfoBanner") then
        g_logger.debug("The server has sent infobaner, but the checkbox in client_options is disabled..")
        return
    end
    local args = {...}
    local popupTemplate = nil
    if eventCat == eventCategory.CLIENT_EVENT_TYPE_SIMPLE then
        local eventType = args[1]
        popupTemplate = infoPopUp[eventCat] and infoPopUp[eventCat][eventType]

    elseif eventCat == eventCategory.CLIENT_EVENT_TYPE_QUEST then
        local isCompleted = args[2] == 1 or args[2] == true
        popupTemplate = infoPopUp[eventCat] and infoPopUp[eventCat][isCompleted]

    elseif infoPopUp[eventCat] and infoPopUp[eventCat][1] then
        popupTemplate = infoPopUp[eventCat][1]
    end

    if not popupTemplate then
        debugPrint("No infoPopUp found for eventCat:", eventCat)
        return
    end

    local title = popupTemplate.title
    local description = popupTemplate.description
    local img = popupTemplate.img

    local extraData = {}

    if eventCat == eventCategory.CLIENT_EVENT_TYPE_QUEST then
        local questName = args[1]
        title = type(title) == 'string' and title:format(questName) or title
        description = type(description) == 'string' and description:format(questName) or description

    elseif eventCat == eventCategory.CLIENT_EVENT_TYPE_PROFICIENCY then
        local itemId = args[1]
        local message = args[2]
        description = type(description) == 'string' and description:format(message) or description
        if popupTemplate.hasItemId then
            extraData.itemId = itemId
        end

    elseif eventCat == eventCategory.CLIENT_EVENT_TYPE_LEVEL then
        local level = args[1]
        title = type(title) == 'string' and title:format(level) or title

    elseif eventCat == eventCategory.CLIENT_EVENT_TYPE_SKILL then
        local skillId = args[1]
        local level = args[2]
        local data = skillNames[skillId] or {
            name = "Skill",
            icon = "fist"
        }
        title = type(title) == 'string' and title:format(data.name) or title
        description = type(description) == 'string' and description:format(level) or description
        img = type(img) == 'string' and img:format(data.icon) or img

    elseif eventCat == eventCategory.CLIENT_EVENT_TYPE_COSMETIC then
        local lookType = args[1]
        local skinName = args[2]
        local skinType = tonumber(args[3])
        if skinType == 1 then
            skinName = skinName .. " (Addon 1)"
        elseif skinType == 2 then
            skinName = skinName .. " (Addon 2)"
        end
        description = type(description) == 'string' and description:format(skinName) or description
        if popupTemplate.hasCreatureId then
            extraData.creatureId = lookType
            extraData.skinType = skinType
        end
    elseif eventCat == eventCategory.CLIENT_EVENT_TYPE_BESTIARY or eventCat == eventCategory.CLIENT_EVENT_TYPE_BOSSTIARY then
        local raceId = args[1]
        local progressLevel = args[2]
        description = type(description) == 'string' and description:format(progressLevel) or description
        if popupTemplate.hasRaceId then
            extraData.raceId = raceId
        end

    elseif eventCat == eventCategory.CLIENT_EVENT_TYPE_BOUNTY_TASK or eventCat == eventCategory.CLIENT_EVENT_TYPE_WEEKLY_TASK then
        local raceId = args[1]
        local race = g_things.getRaceData(raceId)
        local name = race and race.name ~= '' and race.name:capitalizeWords() or tr('Unknown')
        title = tr(title)
        description = tr(description, name)
        if eventCat == eventCategory.CLIENT_EVENT_TYPE_BOUNTY_TASK then
            extraData.raceId = raceId
        end

    elseif eventCat == eventCategory.CLIENT_EVENT_TYPE_ACHIEVEMENT then
        local name = args[1]
        description = type(description) == 'string' and description:format(name) or description

    elseif eventCat == eventCategory.CLIENT_EVENT_TYPE_TITLE then
        local name = args[1]
        description = type(description) == 'string' and description:format(name) or description

    elseif eventCat == eventCategory.CLIENT_EVENT_TYPE_LEADER_MONSTER_KILLED then
        local raceId = args[1]
        local charmPoints = tonumber(args[2]) or 0
        title = tr(title)
        description = tr(description, charmPoints)
        if g_things.getRaceData(raceId) then
            extraData.raceId = raceId
        end

    elseif eventCat == eventCategory.CLIENT_EVENT_TYPE_SUBAREA_UNLOCKED or eventCat == eventCategory.CLIENT_EVENT_TYPE_AREA_UNLOCKED then
        -- o oficial não mostra o banner quando não encontra o nome
        local name = cyclopediaAreaName(args[1])
        if not name then
            g_logger.debug(string.format("Info banner: area %s not found in the Cyclopedia map data.", tostring(args[1])))
            return
        end
        title = tr(title)
        description = tr(description, name)
    end

    self:show(title, description, img, DEFAULT_HOLD_MS, extraData)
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

function notificationsController:show(title, desc, img, holdMs, extraData)
    self:ensure()
    debugPrint("Adding to queue ->", tostring(title))

    table.insert(self.queue, {
        title = title,
        desc = desc,
        img = img,
        holdMs = holdMs or DEFAULT_HOLD_MS,
        extraData = extraData or {}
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
    elseif extraData.creatureId then
        local outfit = { type = extraData.creatureId }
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
        self.state = "idle"
        if self.ui then
            self:destroyUI()
            self.widgets = {}
        end
        return
    end
    self:updateBannerPosition()
    local data = table.remove(self.queue, 1)
    if not self.ui or self.ui:isDestroyed() then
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
    self.state = "idle"
    debugPrint("Reset Immediate and Unloaded.")
end

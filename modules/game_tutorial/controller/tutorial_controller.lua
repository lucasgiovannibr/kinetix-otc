TutorialController = Controller:new()

local INFO_HEIGHT = 227
local ANIM_DURATION = 600
local START_BUTTON_IMAGE = "/game_tutorial/assets/images/button_startplaying_idle"

TutorialController.vocations = TutorialVocations or {
    --[[
    {
        {
            id: string,
            vocationId: number,
            name: string,
            role: string,
            specialties: string,
            spells: number[],
            gear: number[]
        },
        ...
    }
]]
}

TutorialController.selectedVocation = nil
--[[
    {
        id: string,
        vocationId: number,
        name: string,
        ...
    }
]]

TutorialController.vocationWidgets = {
    --[["VocationName": {
        "card": [UIWidget],
        "info": [UIWidget],
        "startButton": [UIWidget],
        "confirmPanel": [UIWidget],
        "highlight": [UIWidget] 
]]
}
TutorialController.animTokens = {
    --[[
    {
        "WidgetId": table (unique_token)
    }
]]
}

-- Hint ids of the 0xDC packet (see const/vocations.lua). The vocation list is shown for tutorialStep.chooseVocation (2).
-- The "Welcome to Newhaven" popup (official art kept in assets/) has no known hint id yet, so nothing opens it.
TutorialController.WELCOME_STEP = 100
-- false: hint 2 opens "Welcome to Newhaven" and then "Choose your vocation" (official print, newest flow).
-- true: skips the welcome and shows the older "Your goal: Reach level 8..." ribbon (Dawnport-era print).
TutorialController.goalRibbon = false
TutorialController.tutorialStep = 2 -- default step

local GOAL_TEXT = "Your goal: Reach level 8 and head for the main continent."
local hintWindows = {}
-- /*=============================================
-- =            Local Functions                  =
-- =============================================*/

local function findVocation(vocationId)
    for _, vocation in ipairs(TutorialController.vocations) do
        if vocation.id == vocationId then
            return vocation
        end
    end
    return nil
end

local function resetCard(w)
    if w.startButton then
        w.startButton:show()
        w.startButton:setImageSource(START_BUTTON_IMAGE)
    end
    if w.selectButton then
        w.selectButton:setChecked(false)
    end
    if w.confirmPanel then
        w.confirmPanel:hide()
    end
    if w.highlight then
        w.highlight:hide()
    end
    if w.info then
        w.info:setMarginTop(INFO_HEIGHT)
    end
end

local function resetAllCards(self)
    self.selectedVocation = nil
    for _, widgets in pairs(self.vocationWidgets) do
        resetCard(widgets)
    end
end

local function animateInfo(self, info, toMargin)
    if not info or info:isDestroyed() then
        return
    end
    local id = info:getId()
    local token = {}
    self.animTokens[id] = token
    local fromMargin = info:getMarginTop()
    if fromMargin == toMargin then
        return
    end
    local startTime = g_clock.millis()

    local function step()
        if self.animTokens[id] ~= token or not info or info:isDestroyed() then
            return
        end
        local t = math.min((g_clock.millis() - startTime) / ANIM_DURATION, 1)
        local eased = 1 - math.pow(1 - t, 3)
        info:setMarginTop(math.floor(fromMargin + (toMargin - fromMargin) * eased))
        if t < 1 then
            self:scheduleEvent(step, 16)
        end
    end

    step()
end

local function bindCardHover(self, vocationId, w)
    if not w.card or not w.info then
        return
    end
    local function onHover()
        self:scheduleEvent(function()
            if not self.ui then
                return
            end
            local hovered = w.card:isHovered() or w.card:isChildHovered()
            animateInfo(self, w.info, hovered and 0 or INFO_HEIGHT)
            if w.highlight then
                if hovered then
                    w.highlight:show()
                else
                    w.highlight:hide()
                end
            end
        end, 30, "hover_" .. vocationId)
    end
    w.card.onHoverChange = onHover
    if w.startButton then
        w.startButton.onHoverChange = onHover
    end
    if w.selectButton then
        w.selectButton.onHoverChange = onHover
    end
    if w.confirmPanel then
        w.confirmPanel.onHoverChange = onHover
    end
    if w.confirmButton then
        w.confirmButton.onHoverChange = onHover
    end
end

local function setupCards(self)
    if not self.ui then
        return false
    end
    local cards = self:findWidgets(".vocationSelectionCard") or {}
    if #cards == 0 then
        return false
    end
    self.vocationWidgets = {}
    for index, card in ipairs(cards) do
        local vocation = card.vocation or self.vocations[index]
        if vocation and vocation.id then
            local startButton = card:querySelector(".selectionActionButtonContainer")
            local confirmPanel = card:querySelector(".confirmationButtonContainer")
            local widgets = {
                card = card,
                info = card:querySelector(".vocationDetailsContent"),
                startButton = startButton,
                selectButton = startButton and startButton:querySelector(".actionButton"),
                confirmPanel = confirmPanel,
                confirmButton = confirmPanel and confirmPanel:querySelector(".actionButton"),
                highlight = card:querySelector(".vocationSelectionHighlight")
            }

            self.vocationWidgets[vocation.id] = widgets
            bindCardHover(self, vocation.id, widgets)
        end
    end
    return true
end

local function applyVocationKeybinds(vocationName)
    if not Keybind or not Keybind.selectPreset then
        return
    end
    Keybind.selectPreset(vocationName)
    local actionbar = modules.game_actionbar
    if actionbar and actionbar.selectHotkeySet then
        if not actionbar.selectHotkeySet(vocationName) then
            g_logger.warning(string.format("[game_tutorial] Failed to sync action bar hotkey set '%s'.", vocationName))
        end
    end
end

local function applyVocationUI(self)
    self:scheduleEvent(function()
        local healthCircle = modules.game_healthcircle
        if healthCircle and healthCircle.refreshArcs then
            healthCircle.refreshArcs()
        end
    end, 500)
end

-- /*=============================================
-- =           Controller Methods                =
-- =============================================*/

function TutorialController:onInit()
    -- styles of the tutorial cursor, hint box and mouse filter (controller/tutorial_overlay.lua)
    g_ui.importStyle("/game_tutorial/template/tutorial_styles")
    installTutorialTranslations()
end

function TutorialController:onGameStart()
    self:registerEvents(g_game, {
        onTutorialHint = function(...)
            self:onTutorialHint(...)
        end
    })
end

function TutorialController:onTerminate()
    self:hide()
end

function TutorialController:onGameEnd()
    self:hide()
end

-- /*=============================================
-- =            Packet Handlers                  =
-- =============================================*/

-- 0xDC TUTORIALHINT (u8 id). What TTutorialHintDialogController fills for each id, 15.40 (client.exe FUN_1404f5220):
-- caption, image, and for 13 and 14 the banner, the button text and the bevel frame (13 also the world map).
-- Ids outside this table (0, 12, 15+) open nothing in the official client either; 2 is the vocation choice.
TutorialController.HINTS = {
    [1] = { template = "alternative_controls" },
    [3] = { template = "combat_basics", image = "hint_03_vocationknight" },
    [4] = { template = "combat_basics", image = "hint_04_vocationpaladin" },
    [5] = { template = "combat_basics", image = "hint_05_vocationsorcerer" },
    [6] = { template = "combat_basics", image = "hint_06_vocationdruid" },
    [7] = { template = "arrival_main" },
    [8] = { template = "arrival_main" },
    [9] = { template = "arrival_main" },
    [10] = { template = "arrival_main" },
    [11] = { template = "combat_basics", image = "hint_11_vocationmonk" },
    [13] = { template = "welcome_to_tibia", map = true },
    [14] = { template = "world_awaits" }
}

function TutorialController:onTutorialHint(id)
    if id == tutorialStep.chooseVocation then
        self:setTutorialStep(self.goalRibbon and 2 or self.WELCOME_STEP)
        self:show()
        return
    end
    local hint = self.HINTS[id]
    if not hint then
        g_logger.debug("[game_tutorial] tutorial hint without dialog: " .. tostring(id))
        return
    end
    self.lastHintId = id
    self:showHintWindow(hint.template, function(window)
        if hint.image then
            window:recursiveGetChildById("hintImage"):setImageSource("/images/game/tutorial/" .. hint.image)
        end
        if hint.map then
            self:setupWorldMap(window)
        end
    end)
end

-- /*=============================================
-- =            UI Methods                  =
-- =============================================*/

function TutorialController:show()
    if self.ui then
        self.ui:raise()
        self.ui:focus()
        return
    end
    self:loadHtml("template/html/tutorial.html")
    if not self.ui then
        g_logger.error("[game_tutorial] failed to load tutorial.html")
        return
    end
end

-- Small OTUI windows of the hints (Alternative Controls, Combat Basics, Arrival in Thais, Welcome to Tibia, The World
-- Awaits): one open at a time
function TutorialController:showHintWindow(name, setup)
    closeHintWindows()
    local window = g_ui.loadUI("/game_tutorial/template/" .. name, g_ui.getRootWidget())
    if not window then
        g_logger.error("[game_tutorial] failed to load " .. name)
        return
    end
    hintWindows[#hintWindows + 1] = window
    if setup then
        setup(window)
    end
    window:raise()
    window:focus()
end

function closeHintWindows()
    if TutorialController.releaseWorldMap then
        TutorialController:releaseWorldMap()
    end
    for _, window in ipairs(hintWindows) do
        if not window:isDestroyed() then
            window:destroy()
        end
    end
    hintWindows = {}
end

-- Ribbon text: first letter in red (the official ribbon has a red drop cap; only the regular font is available here)
function TutorialController:applyGoalText()
    local label = self.ui and self.ui:recursiveGetChildById("goalBannerText")
    if not label then
        return
    end
    local text = tr(GOAL_TEXT)
    local first = text:match("^[%z\1-\127\194-\244][\128-\191]*") or ""
    label:setColoredText("{" .. first .. ", #d11a2a}" .. text:sub(#first + 1))
end

function TutorialController:hide()
    closeHintWindows()
    if self.closeDawnportPopup then
        self:closeDawnportPopup()
    end
    if self.removeAllTutorialMarkers then
        self:removeAllTutorialMarkers()
    end
    self.selectedVocation = nil
    self.animTokens = {}
    self.vocationWidgets = {}

    if self.ui then
        self:unloadHtml()
    end
end

-- /*=============================================
-- =      HTML-bound methods  Callbacks          =
-- =============================================*/

function TutorialController:onVocationCardsRendered()
    if not setupCards(self) then
        return
    end
    resetAllCards(self)
    self:applyGoalText()
    self.ui:show()
    self.ui:raise()
    self.ui:focus()
end

function TutorialController:getSpellIconSource()
    local settings = SpelllistSettings and SpelllistSettings["Default"]
    return settings and settings.iconFile or ""
end

function TutorialController:getSpellImageClip(clientId)
    if not Spells or not Spells.getImageClip then
        return ""
    end
    return Spells.getImageClip(clientId, "Default")
end

function TutorialController:selectVocation(vocationId)
    local vocation = findVocation(vocationId)
    if not vocation then
        g_logger.error("[game_tutorial] unknown vocation: " .. tostring(vocationId))
        return
    end

    if self.selectedVocation and self.selectedVocation.id ~= vocation.id then
        local prev = self.vocationWidgets[self.selectedVocation.id]
        if prev then
            resetCard(prev)
        end
    end
    self.selectedVocation = vocation
    local w = self.vocationWidgets[vocation.id]
    if not w then
        return
    end
    if w.startButton then
        w.startButton:setImageSource("")
    end
    if w.selectButton then
        w.selectButton:setChecked(true)
    end
    if w.confirmPanel then
        w.confirmPanel:show()
        w.confirmPanel:raise()
    end
end

function TutorialController:confirmVocation()
    local vocation = self.selectedVocation
    if not vocation then
        return
    end
    g_game.sendTutorialChangeVocation(vocation.vocationId)
    applyVocationKeybinds(vocation.name)
    applyVocationUI(self)
    self:hide()
end

function TutorialController:setTutorialStep(step)
    self.tutorialStep = step
end

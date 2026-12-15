-- Capturas de tela: pagina "Screenshots" das Opcoes (OptionsPageScreenshots.qml) e o TScreenshotManager do
-- client.exe 15.40. Guia: docs/funcionalidades/capturas-de-tela/analise.md
--
-- Quem dispara cada evento no oficial:
--   servidor, 0x75 GameEvent tipo 1 (simples): BossDefeated, DeathPvE, DeathPvP, PlayerKillAssist, PlayerKill,
--     PlayerAttacking, TreasureFound, GiftOfLife (chega aqui por LocalPlayer.onTakeScreenshot)
--   servidor, 0x75 tipos 2/4/5/6: Achievement, LevelUp, SkillUp, Bestiary (chega por g_game.onClientEvent)
--   o proprio cliente: ValuableLoot (Drop Tracker), HighestDamageDealt/HighestHealingDone (Impact Analyser),
--     LowHealth (vida entra no vermelho escuro) e Hotkey (atalho "Misc.: Take Screenshot")

-- LuaFormatter off
-- key: sufixo da chave do clientoptions.json oficial (screenshots<key>Enabled); file: nome do evento no arquivo e na
-- mensagem (strings do client.exe); default: valor do clientoptions.json oficial. A ordem e a do QML (2 colunas, 8 + 9).
local AutoScreenshotEvents = {
    { key = "LevelUp",          file = "LevelUp",                label = "Level Up",                 default = true },
    { key = "SkillUp",          file = "SkillUp",                label = "Skill Up",                 default = true },
    { key = "Achievement",      file = "Achievement",            label = "Achievement",              default = true },
    { key = "BestiaryPartly",   file = "BestiaryEntryUnlocked",  label = "Bestiary Entry Unlocked",  default = false },
    { key = "BestiaryFull",     file = "BestiaryEntryCompleted", label = "Bestiary Entry Completed", default = false },
    { key = "RewardChest",      file = "TreasureFound",          label = "Treasure Found",           default = false },
    { key = "TrackedLoot",      file = "ValuableLoot",           label = "Valuable Loot",            default = false },
    { key = "BossKill",         file = "BossDefeated",           label = "Boss Defeated",            default = false },
    { key = "DeathPvE",         file = "DeathPvE",               label = "Death PvE",                default = true },
    { key = "DeathPvP",         file = "DeathPvP",               label = "Death PvP",                default = true },
    { key = "PlayerKillFull",   file = "PlayerKill",             label = "Player Kill",              default = false },
    { key = "PlayerKillAssist", file = "PlayerKillAssist",       label = "Player Kill Assist",       default = false },
    { key = "PvPAttack",        file = "PlayerAttacking",        label = "Player Attacking",         default = false },
    { key = "NewMaxDamage",     file = "HighestDamageDealt",     label = "Highest Damage Dealt",     default = false },
    { key = "NewMaxHealing",    file = "HighestHealingDone",     label = "Highest Healing Done",     default = false },
    { key = "LowHitPoints",     file = "LowHealth",              label = "Low Health",               default = false },
    { key = "GiftOfLife",       file = "GiftOfLife",             label = "Gift of Life Triggered",   default = true },
}

-- 0x75 tipo 1 (simples): subtipo -> evento (Otc::ClientEvent_t; o Canary manda 1..8 nesta ordem)
local SimpleEventToFile = {
    [1] = "BossDefeated",
    [2] = "DeathPvE",
    [3] = "DeathPvP",
    [4] = "PlayerKillAssist",
    [5] = "PlayerKill",
    [6] = "PlayerAttacking",
    [7] = "TreasureFound",
    [8] = "GiftOfLife",
}

-- tipos do 0x75 (Otc::ClientEventType_t)
local ClientEventType = {
    ACHIEVEMENT = 2,
    LEVEL = 4,
    SKILL = 5,
    BESTIARY = 6,
}

-- nomes antigos das chaves (antes desta versao), para nao perder o que o jogador ja tinha marcado
local LegacyKeys = {
    LevelUp = "LevelUp", SkillUp = "SkillUp", Achievement = "Achievement",
    BestiaryPartly = "BestiaryEntryUnlocked", BestiaryFull = "BestiaryEntryCompleted",
    RewardChest = "TreasureFound", TrackedLoot = "ValuableLoot", BossKill = "BossDefeated",
    DeathPvE = "DeathPvE", DeathPvP = "DeathPvP", PlayerKillFull = "PlayerKill",
    PlayerKillAssist = "PlayerKillAssist", PvPAttack = "PlayerAttacking",
    NewMaxDamage = "HighestDamageDealt", NewMaxHealing = "HighestHealingDone",
    LowHitPoints = "LowHealth", GiftOfLife = "GiftofLifeTriggered",
}
-- LuaFormatter on

-- chaves das opcoes gerais (nomes do clientoptions.json oficial; o oficial grava "screnshotsOnlyGameWindow", com erro)
local KEY_AUTO = "screenshotsAutoScreenshotsEnabled"
local KEY_ONLY_GAME_WINDOW = "screenshotsOnlyGameWindow"
local KEY_USE_BACKLOG = "screenshotsUseBacklog"
local DEFAULT_ONLY_GAME_WINDOW = true -- clientoptions.json oficial: screnshotsOnlyGameWindow = true
local DEFAULT_AUTO = false
local DEFAULT_USE_BACKLOG = false

local SCREENSHOT_DIR = "screenshots" -- pasta do oficial ("screenshots" no client.exe)
local BACKLOG_INTERVAL = 1000 -- "takes a screenshot every second and caches the last 5 of them"
local SOUND_SCREENSHOT = 2773 -- ACTION_SCREENSHOT; o oficial toca ao gravar (FUN_140569a20)
-- ASSUMED(15.40): "threshold of deep red health" = a faixa vermelho-escuro da barra de vida (8% ou menos),
-- a mesma de Creature::setHealthPercent
local LOW_HEALTH_PERCENT = 8
-- ASSUMED(15.40): no 0x75 tipo 6 o passo 4 do Bestiario e a entrada completa; 1 a 3 sao desbloqueios parciais
local BESTIARY_COMPLETED_STEP = 4

local optionPanel = nil
local eventsByFile = {}
local eventCheckBoxes = {}
local lowHealthArmed = false

for _, screenshotEvent in ipairs(AutoScreenshotEvents) do
    eventsByFile[screenshotEvent.file] = screenshotEvent
end

local function eventSettingKey(screenshotEvent)
    return "screenshots" .. screenshotEvent.key .. "Enabled"
end

local function readBoolean(key, default)
    if g_settings.exists(key) then
        return g_settings.getBoolean(key)
    end
    return default
end

function screenshot_migrateLegacySettings()
    for _, screenshotEvent in ipairs(AutoScreenshotEvents) do
        local newKey = eventSettingKey(screenshotEvent)
        local oldKey = LegacyKeys[screenshotEvent.key]
        if oldKey and g_settings.exists(oldKey) then
            if not g_settings.exists(newKey) then
                g_settings.set(newKey, g_settings.getBoolean(oldKey))
            end
            g_settings.remove(oldKey)
        end
    end
    local legacyGeneral = {
        enableScreenshots = KEY_AUTO,
        onlyCaptureGameWindow = KEY_ONLY_GAME_WINDOW,
    }
    for oldKey, newKey in pairs(legacyGeneral) do
        if g_settings.exists(oldKey) then
            if not g_settings.exists(newKey) then
                g_settings.set(newKey, g_settings.getBoolean(oldKey))
            end
            g_settings.remove(oldKey)
        end
    end
end

local function isAutoEnabled()
    return readBoolean(KEY_AUTO, DEFAULT_AUTO)
end

local function isOnlyGameWindow()
    return readBoolean(KEY_ONLY_GAME_WINDOW, DEFAULT_ONLY_GAME_WINDOW)
end

local function isBacklogEnabled()
    return readBoolean(KEY_USE_BACKLOG, DEFAULT_USE_BACKLOG)
end

local function isEventEnabled(screenshotEvent)
    return readBoolean(eventSettingKey(screenshotEvent), screenshotEvent.default)
end

local function screenshotDirectory()
    return (g_resources.getWriteDir() .. SCREENSHOT_DIR):gsub("[/\\]+", "\\")
end

local function captureArea()
    if isOnlyGameWindow() then
        local mapPanel = modules.game_interface and modules.game_interface.getMapPanel()
        if mapPanel and mapPanel:isVisible() then
            return mapPanel:getRect()
        end
    end
    return g_ui.getRootWidget():getRect()
end

-- nome do oficial: "yyyy-MM-dd_hhmmsszzz%1%2%3.png" com %1 = "_<personagem>", %2 = "_<evento>" e %3 = "_<n>"
-- quando o backlog grava mais de uma imagem (str_screenshot_saved.c)
local function screenshotBaseName(eventFile)
    local name = "/" .. SCREENSHOT_DIR .. "/" .. os.date("%Y-%m-%d_%H%M%S") ..
        string.format("%03d", g_clock.realMillis() % 1000)
    local player = g_game.getLocalPlayer()
    local characterName = player and player:getName() or ""
    characterName = characterName:gsub('[\\/:%*%?"<>|]', "")
    if characterName ~= "" then
        name = name .. "_" .. characterName
    end
    return name .. "_" .. eventFile
end

-- @param eventFile nome do evento do oficial (LevelUp, DeathPvE, Hotkey...)
function takeScreenshot(eventFile)
    if not g_game.isOnline() then
        return
    end
    eventFile = eventFile or "Screenshot"

    if not g_resources.directoryExists(SCREENSHOT_DIR) then
        g_resources.makeDir(SCREENSHOT_DIR)
    end

    local baseName = screenshotBaseName(eventFile)
    -- espera 1 quadro para a tela ja mostrar o que causou o evento (mensagem de morte, barra de vida...)
    scheduleEvent(function()
        if not g_game.isOnline() then
            return
        end
        local area = captureArea()
        if isBacklogEnabled() then
            g_app.saveScreenshotWithBacklog(baseName, area)
        else
            g_app.doScreenshotArea(baseName .. ".png", area)
        end
    end, 50)

    if g_sounds and g_sounds.playUiSoundById then
        g_sounds.playUiSoundById(SOUND_SCREENSHOT)
    end

    -- oficial: screenshot_saved, mensagem de status (branca embaixo do mapa e no Server Log)
    local message = tr("Screenshot for event %s has been saved to location '%s'.", eventFile, screenshotDirectory())
    modules.game_textmessage.displayMessage(MessageModes.Status, message)
end

-- dispara a captura automatica de um evento, se a captura automatica e o evento estiverem marcados
function onAutoScreenshotEvent(eventFile)
    local screenshotEvent = eventsByFile[eventFile]
    if not screenshotEvent or not isAutoEnabled() or not isEventEnabled(screenshotEvent) then
        return
    end
    takeScreenshot(eventFile)
end

-- 0x75 tipo 1 (C++ LocalPlayer::takeScreenshot)
function onServerScreenshot(localPlayer, eventType)
    local eventFile = SimpleEventToFile[eventType]
    if eventFile then
        onAutoScreenshotEvent(eventFile)
    end
end

-- 0x75 tipos com dados (C++ g_game.onClientEvent)
function onScreenshotClientEvent(eventType, ...)
    if eventType == ClientEventType.LEVEL then
        onAutoScreenshotEvent("LevelUp")
    elseif eventType == ClientEventType.SKILL then
        onAutoScreenshotEvent("SkillUp")
    elseif eventType == ClientEventType.ACHIEVEMENT then
        onAutoScreenshotEvent("Achievement")
    elseif eventType == ClientEventType.BESTIARY then
        local _, progressLevel = ...
        if progressLevel and progressLevel >= BESTIARY_COMPLETED_STEP then
            onAutoScreenshotEvent("BestiaryEntryCompleted")
        else
            onAutoScreenshotEvent("BestiaryEntryUnlocked")
        end
    end
end

function onScreenshotHealthChange(localPlayer, health, maxHealth)
    if not maxHealth or maxHealth <= 0 then
        return
    end
    local inDeepRed = health > 0 and (health * 100 / maxHealth) <= LOW_HEALTH_PERCENT
    if inDeepRed and lowHealthArmed then
        lowHealthArmed = false
        onAutoScreenshotEvent("LowHealth")
    elseif not inDeepRed then
        lowHealthArmed = true
    end
end

-- backlog: um quadro por segundo enquanto a opcao estiver marcada e o jogador estiver em jogo
local function updateBacklogCycle()
    if g_game.isOnline() and isBacklogEnabled() then
        notificationsController:cycleEvent(function()
            if not isBacklogEnabled() or not g_game.isOnline() then
                g_app.clearScreenshotBacklog()
                return false
            end
            g_app.captureScreenshotBacklog(captureArea())
        end, BACKLOG_INTERVAL, 'screenshotBacklog')
    else
        g_app.clearScreenshotBacklog()
    end
end

-- caption e eventos ficam desativados com a captura automatica desmarcada (enabled: autoScreenshotsEnabled.checked)
local function updateEventsEnabled()
    if not optionPanel then
        return
    end
    local enabled = isAutoEnabled()
    optionPanel:recursiveGetChildById("eventsLabel"):setEnabled(enabled)
    for _, checkBox in pairs(eventCheckBoxes) do
        checkBox:setEnabled(enabled)
    end
end

local function refreshPanel()
    if not optionPanel then
        return
    end
    optionPanel:recursiveGetChildById("onlyCaptureGameWindow"):setChecked(isOnlyGameWindow())
    optionPanel:recursiveGetChildById("keepBacklog"):setChecked(isBacklogEnabled())
    optionPanel:recursiveGetChildById("enableScreenshots"):setChecked(isAutoEnabled())
    for key, checkBox in pairs(eventCheckBoxes) do
        checkBox:setChecked(isEventEnabled(checkBox.screenshotEvent))
    end
    updateEventsEnabled()
end

-- @ chamadas pelo .otui
function onEventCheckChange(widget, checked)
    if widget and widget.screenshotEvent then
        g_settings.set(eventSettingKey(widget.screenshotEvent), checked)
    end
end

function onOnlyGameWindowChange(checked)
    g_settings.set(KEY_ONLY_GAME_WINDOW, checked)
    g_app.clearScreenshotBacklog() -- os quadros guardados tem o tamanho da area antiga
end

function onKeepBacklogChange(checked)
    g_settings.set(KEY_USE_BACKLOG, checked)
    updateBacklogCycle()
end

function onAutoScreenshotsChange(checked)
    g_settings.set(KEY_AUTO, checked)
    updateEventsEnabled()
end

function resetValues()
    g_settings.set(KEY_ONLY_GAME_WINDOW, DEFAULT_ONLY_GAME_WINDOW)
    g_settings.set(KEY_USE_BACKLOG, DEFAULT_USE_BACKLOG)
    g_settings.set(KEY_AUTO, DEFAULT_AUTO)
    for _, screenshotEvent in ipairs(AutoScreenshotEvents) do
        g_settings.set(eventSettingKey(screenshotEvent), screenshotEvent.default)
    end
    refreshPanel()
    updateBacklogCycle()
end

function OpenFolder()
    if not g_resources.directoryExists(SCREENSHOT_DIR) then
        g_resources.makeDir(SCREENSHOT_DIR)
    end
    g_platform.openDir(screenshotDirectory())
end
-- @

local function createOptionsPanel()
    optionPanel = g_ui.loadUI('/modules/game_notifications/templates/screenshot', modules.client_options:getPanel())
    if not optionPanel then
        g_logger.error("[game_notifications] failed to load the screenshot options page")
        return
    end

    eventCheckBoxes = {}
    local columns = { optionPanel:recursiveGetChildById("firstColumn"), optionPanel:recursiveGetChildById("secondColumn") }
    for index, screenshotEvent in ipairs(AutoScreenshotEvents) do
        local column = columns[index <= 8 and 1 or 2]
        local checkBox = g_ui.createWidget("ScreenshotEventCheckBox", column)
        checkBox:setId(screenshotEvent.key)
        checkBox:setText(tr(screenshotEvent.label))
        checkBox.screenshotEvent = screenshotEvent
        eventCheckBoxes[screenshotEvent.key] = checkBox
    end

    refreshPanel()
    modules.client_options.addButton("Misc.", "Screenshots", optionPanel)
end

function destroyOptionsModule()
    if modules.client_options and modules.client_options.removeButton then
        modules.client_options.removeButton("Misc.", "Screenshots")
    end
    if optionPanel and not optionPanel:isDestroyed() then
        optionPanel:destroy()
    end
    optionPanel = nil
    eventCheckBoxes = {}
end

function screenshot_onInit()
    screenshot_migrateLegacySettings()

    -- oficial: label_gameactionidentifier_TakeScreenshot ("Misc.: Take Screenshot"), sem tecla padrao
    Keybind.new("Misc.", "Take Screenshot", "", "")
    Keybind.bind("Misc.", "Take Screenshot", {
        {
            type = KEY_DOWN,
            callback = function()
                takeScreenshot("Hotkey")
            end,
        }
    })
end

function screenshot_onTerminate()
    Keybind.delete("Misc.", "Take Screenshot")
    g_app.clearScreenshotBacklog()
    destroyOptionsModule()
end

function screenshot_onGameStart()
    if not optionPanel then
        createOptionsPanel()
    end

    local player = g_game.getLocalPlayer()
    lowHealthArmed = not player or player:getMaxHealth() <= 0 or
        (player:getHealth() * 100 / player:getMaxHealth()) > LOW_HEALTH_PERCENT

    notificationsController:registerEvents(LocalPlayer, {
        onTakeScreenshot = onServerScreenshot,
        onHealthChange = onScreenshotHealthChange,
    })
    notificationsController:registerEvents(g_game, {
        onClientEvent = onScreenshotClientEvent,
    })
    updateBacklogCycle()
end

function screenshot_onGameEnd()
    g_app.clearScreenshotBacklog()
    destroyOptionsModule()
end

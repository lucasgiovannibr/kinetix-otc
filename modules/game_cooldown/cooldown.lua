-- CooldownBar.qml: the fill of each icon goes from remaining/total of BAR_WIDTH to 0 in remaining ms (NumberAnimation).
-- Here one cycle event redraws every running cooldown from the clock (end time against g_clock.millis()), so a busy
-- client never makes the bar late and a hidden bar shows the right state when it comes back.
local BAR_WIDTH = 20 -- spellIcon.width: the bar spans the icon
local TICK_MS = 50

-- key -> { overlay, endTime, total, finish }
local running = {}
local tickEvent = nil

local function stopTicking()
    if tickEvent then
        removeEvent(tickEvent)
        tickEvent = nil
    end
end

cooldownWindow = nil

contentsPanel = nil
cooldownPanel = nil
lastPlayer = nil

cooldown = {}
groupCooldown = {}
tierUpgradeFeatureEnabled = false

function init()
    connect(g_game, {
        onGameEnd = offline,
        onGameStart = online,
        onSpellGroupCooldown = onSpellGroupCooldown,
        onSpellCooldown = onSpellCooldown
    })

    if modules.client_options.getOption('showSpellGroupCooldowns') then
        modules.client_options.setOption('showSpellGroupCooldowns', true)
    else
        modules.client_options.setOption('showSpellGroupCooldowns', false)
    end

    cooldownWindow = g_ui.loadUI('cooldown', modules.game_interface.getBottomPanel())
    contentsPanel = cooldownWindow:getChildById('contentsPanel2')
    cooldownPanel = contentsPanel:getChildById('cooldownPanel')
    -- group tooltips: the official texts (client.en.qm) are in cooldown.otui (!tooltip)

    -- preload cooldown images
    for k, v in pairs(SpelllistSettings) do
        g_textures.preload(v.iconFile)
        g_textures.preload(v.iconsForGameCooldown)
    end

    if g_game.isOnline() then
        online()
    end
end

function terminate()
    disconnect(g_game, {
        onGameEnd = offline,
        onGameStart = online,
        onSpellGroupCooldown = onSpellGroupCooldown,
        onSpellCooldown = onSpellCooldown
    })

    stopTicking()
    running = {}
    cooldownWindow:destroy()
end

function loadIcon(iconId)
    local spell, profile, spellName = Spells.getSpellByIcon(iconId)
    if not spellName then
        print('[WARNING] loadIcon: empty spellName for server spell id: ' .. iconId)
        return nil, nil
    end
    if not profile then
        print('[WARNING] loadIcon: empty profile for server spell id: ' .. iconId)
        return nil, nil
    end

    local spellSettings = SpelllistSettings[profile]
    if not spellSettings then
        print('[WARNING] loadIcon: empty spell icon for server spell id: ' .. iconId)
        return nil, nil
    end

    local icon = cooldownPanel:getChildById(iconId)
    if not icon then
        icon = g_ui.createWidget('SpellIcon')
        icon:setId(iconId)
    end
    icon:setIcon(spellSettings.iconsForGameCooldown)
    icon:setIconClip(Spells.getImageClipCooldown(spell.clientId, profile))
    icon.spellName = spellName

    local progressRect = icon:getChildById(iconId)
    if not progressRect then
        progressRect = g_ui.createWidget('SpellProgressRect', icon)
        progressRect:setId(iconId)
        progressRect:fill('parent')
    end
    progressRect.icon = icon
    -- spellcooldown_individual_spell: "%1 (%2 sec. cooldown)"
    progressRect:setTooltip(tr("%s (%s sec. cooldown)", spellName, spell.exhaustion / 1000))
    return icon, spellName
end

function online()
    tierUpgradeFeatureEnabled = true

    local console = modules.game_console.consolePanel
    if console then
        console:addAnchor(AnchorTop, cooldownWindow:getId(), AnchorBottom)
    end

    if not lastPlayer or lastPlayer ~= g_game.getCharacterName() then
        refresh()
        lastPlayer = g_game.getCharacterName()
    end
end

function offline()
    tierUpgradeFeatureEnabled = false

    local console = modules.game_console.consolePanel
    if console then
        console:removeAnchor(AnchorTop)
        console:fill('parent')
    end
end

-- drops the single spells (the groups stay; their cooldowns end by themselves)
function refresh()
    for key, entry in pairs(running) do
        if entry.spell then
            running[key] = nil
        end
    end
    cooldown = {}
    if cooldownPanel then
        cooldownPanel:destroyChildren()
    end
end

-- draws one icon: fill width of remaining/total, the 0.7 black shade only without cooldown
function setCooldownBar(overlay, remaining, total)
    if not overlay or overlay:isDestroyed() then
        return
    end
    local background = overlay:getChildById('barBackground')
    local fill = background and background:getChildById('barFill')
    local shade = overlay:getChildById('shade')
    local width = 0
    if remaining > 0 and total > 0 then
        width = math.floor(BAR_WIDTH * math.min(remaining / total, 1) + 0.5)
    end
    if fill then
        fill:setWidth(width)
    end
    if shade then
        shade:setVisible(remaining <= 0)
    end
end

-- redraws every running cooldown at the time now (default: the clock) and ends the expired ones
function updateCooldowns(now)
    now = now or g_clock.millis()
    for key, entry in pairs(running) do
        local remaining = entry.endTime - now
        if remaining <= 0 or not entry.overlay or entry.overlay:isDestroyed() then
            running[key] = nil
            setCooldownBar(entry.overlay, 0, entry.total)
            entry.finish()
        else
            setCooldownBar(entry.overlay, remaining, entry.total)
        end
    end
    if not next(running) then
        stopTicking()
    end
end

local function startCooldown(key, overlay, duration, finish, isSpell)
    running[key] = {
        overlay = overlay,
        endTime = g_clock.millis() + duration,
        total = duration,
        finish = finish,
        spell = isSpell
    }
    setCooldownBar(overlay, duration, duration)
    if duration <= 0 then
        updateCooldowns()
        return
    end
    if not tickEvent then
        tickEvent = cycleEvent(function() updateCooldowns() end, TICK_MS)
    end
end

function removeCooldown(progressRect)
    if progressRect and progressRect.icon then
        if not progressRect.icon:isDestroyed() then
            progressRect.icon:destroy()
        end
        progressRect.icon = nil
    end
end

function turnOffCooldown(progressRect)
    if progressRect and progressRect.icon then
        progressRect.icon:setOn(false)
    end
end

function hasTierUpgradeFeature()
    return tierUpgradeFeatureEnabled
end

-- end time of the cooldown (g_clock.millis), kept also with the bar hidden
function isGroupCooldownIconActive(groupId)
    local current = groupCooldown[groupId]
    return type(current) == 'number' and g_clock.millis() < current
end

function isCooldownIconActive(iconId)
    local current = cooldown[iconId]
    return type(current) == 'number' and g_clock.millis() < current
end

-- 0xA4: the widgets are updated even with the bar hidden (Options), so showing it again shows the right state
function onSpellCooldown(iconId, duration)
    local icon = loadIcon(iconId)
    if not icon then
        print('[WARNING] Can not load cooldown icon on spell with id: ' .. iconId)
        return
    end
    if icon:getParent() ~= cooldownPanel then
        icon:setParent(cooldownPanel)
    end

    local progressRect = icon:getChildById(iconId)
    cooldown[iconId] = g_clock.millis() + duration
    startCooldown('spell' .. iconId, progressRect, duration, function()
        removeCooldown(progressRect)
        cooldown[iconId] = nil
    end, true)
end

-- 0xA5
function onSpellGroupCooldown(groupId, duration)
    if not SpellGroups[groupId] then
        return
    end

    local icon = contentsPanel:getChildById('groupIcon' .. SpellGroups[groupId])
    local progressRect = contentsPanel:getChildById('progressRect' .. SpellGroups[groupId])
    if not progressRect then
        return
    end
    if icon then
        icon:setOn(true)
    end
    progressRect.icon = icon
    groupCooldown[groupId] = g_clock.millis() + duration
    startCooldown('group' .. groupId, progressRect, duration, function()
        turnOffCooldown(progressRect)
        groupCooldown[groupId] = nil
    end, false)
end

function setSpellGroupCooldownsVisible(visible)
    if visible then
        cooldownWindow:setHeight(30)
        cooldownWindow:show()
        updateCooldowns()
    else
        cooldownWindow:hide()
        cooldownWindow:setHeight(10)
    end
end

skillController = Controller:new()

skillsWindow = nil
skillsButton = nil
skillsSettings = nil
local ExpRating = {}

local TEXT_ROW_HEIGHT = 14
-- altura da janela fora do conteúdo (cabeçalho e bordas), já sem as margens do contentsPanel
local WINDOW_CHROME_HEIGHT = 14
local savedHeight = nil
local savedHeightEvent = nil

local GROUP_SEPARATORS = {
    offence = 'separadorOnOffenceInfoChange',
    defence = 'separadorOnDefenseInfoChange',
    misc = 'separadorOnForgeBonusesChange'
}

-- altura da linha com a barra visível (as linhas com ícone são mais altas)
local function barRowHeight(button)
    return button:getChildById('icon') and 23 or 20
end

-- Cache for stats data when UI elements are hidden
local statsCache = {
    flatDamageHealing = 0,
    attackValue = 0,
    attackElement = 0,
    convertedDamage = 0,
    convertedElement = 0,
    lifeLeech = 0,
    manaLeech = 0,
    critChance = 0,
    critDamage = 0,
    onslaught = 0,
    defense = 0,
    armor = 0,
    mantra = 0,
    mitigation = 0,
    dodge = 0,
    damageReflection = 0,
    combatAbsorbValues = {
        [0] = 0, -- physicalResist
        [1] = 0, -- fireResist
        [2] = 0, -- earthResist
        [3] = 0, -- energyResist
        [4] = 0, -- IceResist
        [5] = 0, -- HolyResist
        [6] = 0, -- deathResist
        [7] = 0, -- HealingResist
        [8] = 0, -- drowResist
        [9] = 0, -- lifedrainResist
        [10] = 0 -- manadRainResist
    },
    momentum = 0,
    transcendence = 0,
    amplification = 0
}

-- header (skillswidget.qml): the "+" opens the Cyclopedia Character and the menu configures the window; the
-- frame shows and places them (header-buttons in skills.otui)
local function setupUIButtons()
    local additionalButton = skillsWindow:getChildById('additionalButton')
    additionalButton:setTooltip(tr('Open the Cyclopedia Character dialog to view more information about your skills and stats'))
    skillsWindow:getChildById('contextMenuButton'):setTooltip(tr('Click here to configure the skills window.'))
    additionalButton.onClick = function()
        if modules.game_cyclopedia then
            modules.game_cyclopedia.show("character")
        end
    end
    skillsWindow:getChildById('contextMenuButton').onClick = function(widget, mousePos, mouseButton)
        return showSkillsContextMenu(widget, mousePos, mouseButton)
    end
end

-- specialized magic level per element (0xA1, CharacterInfoMagicSkillBoost): element id -> name of the official
-- damagetype_* texts, in the order of the client (140629f00)
local MAGIC_BOOST_ELEMENTS = { [0] = 'Physical', 'Fire', 'Earth', 'Energy', 'Ice', 'Holy', 'Death', 'Healing', 'Drowning',
    'Life Drain', 'Mana Drain', 'Agony' }
local magicBoosts = {}

-- "Additional magic level modifiers:" + one "<element> magic level <+value>" line each (special_magic_skillboost_*)
local function magicBoostText()
    if #magicBoosts == 0 then
        return nil
    end
    local lines = { tr('Additional magic level modifiers:') }
    for _, boost in ipairs(magicBoosts) do
        local element, bonus = boost[1], boost[2]
        lines[#lines + 1] = tr('%s magic level %s%d', tr(MAGIC_BOOST_ELEMENTS[element] or 'Physical'),
            bonus > 0 and '+' or '', bonus)
    end
    return table.concat(lines, '\n')
end

local function refreshMagicBoostTooltip()
    if not skillsWindow then
        return
    end
    local player = g_game.getLocalPlayer()
    if player then
        setSkillBase('magiclevel', player:getMagicLevel(), player:getBaseMagicLevel())
    end
    local skill = skillsWindow:recursiveGetChildById('magiclevel')
    -- keep only the base part of the tooltip, then add the current modifiers
    local current = skill:getTooltip() or ''
    local header = tr('Additional magic level modifiers:')
    local cut = current:find(header, 1, true)
    if cut then
        current = current:sub(1, cut - 1):gsub('\n$', '')
    end
    local extra = magicBoostText()
    local text = extra and ((current ~= '' and (current .. '\n') or '') .. extra) or current
    if text == '' then
        skill:removeTooltip()
    else
        skill:setTooltip(text)
    end
end

function onSpecializedMagicLevels(list)
    magicBoosts = list or {}
    refreshMagicBoostTooltip()
end

function getMagicBoosts()
    return magicBoosts
end

function skillController:onInit()
    skillController:registerEvents(g_game, {
        onSpecializedMagicLevels = onSpecializedMagicLevels
    })
    skillController:registerEvents(LocalPlayer, {
        onExperienceChange = onExperienceChange,
        onLevelChange = onLevelChange,
        onHealthChange = onHealthChange,
        onManaChange = onManaChange,
        onSoulChange = onSoulChange,
        onFreeCapacityChange = onFreeCapacityChange,
        onTotalCapacityChange = onTotalCapacityChange,
        onBaseCapacityChange = onBaseCapacityChange,
        onStaminaChange = onStaminaChange,
        onOfflineTrainingChange = onOfflineTrainingChange,
        onRegenerationChange = onRegenerationChange,
        onSpeedChange = onSpeedChange,
        onBaseSpeedChange = onBaseSpeedChange,
        onMagicLevelChange = onMagicLevelChange,
        onBaseMagicLevelChange = onBaseMagicLevelChange,
        onSkillChange = onSkillChange,
        onBaseSkillChange = onBaseSkillChange,
        -- 14.12
        onFlatDamageHealingChange = onFlatDamageHealingChange,
        onAttackInfoChange = onAttackInfoChange,
        onConvertedDamageChange = onConvertedDamageChange,
        onImbuementsChange = onImbuementsChange,
        onDefenseInfoChange = onDefenseInfoChange,
        onCombatAbsorbValuesChange = onCombatAbsorbValuesChange,
        onForgeBonusesChange = onForgeBonusesChange,
        onExperienceRateChange = onExperienceRateChange,
        -- 15.24
        onMultiOfflineTrainingDialog = onMultiOfflineTrainingDialog
    })
    skillsButton = modules.game_mainpanel.addToggleButton('skillsButton', tr('Skills') .. ' (Alt+S)',
                                                                   '/images/options/button_skills', toggle, false, 1)
    skillsButton:setOn(true)
    skillsWindow = g_ui.loadUI('skills')
    skillsWindow:setTranslatedCaption('Skills')
    skillsWindow:setContentMinimumHeight(80)

    Keybind.new("Windows", "Show/hide skills windows", "Alt+S", "")
    Keybind.bind("Windows", "Show/hide skills windows", {
      {
        type = KEY_DOWN,
        callback = toggle,
      }
    })

    skillSettings = g_settings.getNode('skills-hide')
    if not skillSettings then
        skillSettings = {}
    end

    setupUIButtons()
    -- the click on a row with a bar shows or hides it (TibiaSkillEntry, data/styles/components/skillentry.otui)
    for _, row in ipairs(skillsWindow:getChildById('contentsPanel'):getChildren()) do
        if row.percent then
            row.onClick = onSkillButtonClick
        end
    end
    skillsWindow:setup()
end

function skillController:onTerminate()
    Keybind.delete("Windows", "Show/hide skills windows")
    skillsWindow:destroy()
    skillsButton:destroy()

    skillsWindow = nil
    skillsButton = nil
end

local SKILL_GROUPS = {
    offence = {
        'damageHealing', 'attackValue', 'convertedDamage', 'convertedElement',
        'lifeLeech', 'manaLeech', 'criticalChance', 'criticalExtraDamage', 'onslaught'
    },
    defence = {
        'physicalResist', 'fireResist', 'earthResist', 'energyResist', 'IceResist', 
        'HolyResist', 'deathResist', 'HealingResist', 'drowResist', 'lifedrainResist', 
        'manadRainResist', 'defenceValue', 'armorValue', 'mantraValue', 'mitigation', 'dodge', 
        'damageReflection'
    },
    misc = {
        'momentum', 'transcendence', 'amplification'
    },
    individual = {
        'level', 'stamina', 'offlineTraining', 'magiclevel', 'skillId0', 'skillId1', 
        'skillId2', 'skillId3', 'skillId4', 'skillId5', 'skillId6'
    }
}

local function setSkillGroupVisibility(groupName, visible)
    local skills = SKILL_GROUPS[groupName]
    if not skills then return end

    for _, skillId in pairs(skills) do
        local skill = skillsWindow:recursiveGetChildById(skillId)
        if skill then
            if visible then
                local valueWidget = skill:getChildById('value')
                local text = valueWidget and valueWidget:getText() or ""
                skill:setVisible(text ~= "" and text ~= "0" and text ~= "0%" and
                    text ~= "+0%" and text ~= "0.0%" and text ~= "+0.0%")
            else
                skill:setVisible(false)
            end
        end
    end

    local separator = GROUP_SEPARATORS[groupName] and skillsWindow:recursiveGetChildById(GROUP_SEPARATORS[groupName])
    if separator then
        local hasRow = false
        for _, skillId in pairs(skills) do
            local skill = skillsWindow:recursiveGetChildById(skillId)
            hasRow = hasRow or (skill ~= nil and skill:isExplicitlyVisible())
        end
        separator:setVisible(visible and hasRow)
    end

    if groupName == 'offence' then
        local criticalHitWidget = skillsWindow:recursiveGetChildById('criticalHit')
        if criticalHitWidget then
            local hasCritValue = math.abs(statsCache.critChance or 0) > 0.0001 or
                                 math.abs(statsCache.critDamage or 0) > 0.0001
            criticalHitWidget:setVisible(visible and hasCritValue)
        end
    end
end

local function areStatsVisible(groupName)

    local settings = skillSettings[g_game.getCharacterName()]
    return not settings or settings[groupName .. 'Stats_visible'] ~= false
end

local function refreshGroupData(groupName)
    -- When stats are made visible, apply cached data to the UI elements
    local player = g_game.getLocalPlayer()
    if not player then
        return
    end
    
    scheduleEvent(function()
        if groupName == 'offence' then
            -- Apply cached offence data
            onFlatDamageHealingChange(player, statsCache.flatDamageHealing)
            onAttackInfoChange(player, statsCache.attackValue, statsCache.attackElement)
            onConvertedDamageChange(player, statsCache.convertedDamage, statsCache.convertedElement)
            onImbuementsChange(player, statsCache.lifeLeech, statsCache.manaLeech, statsCache.critChance, statsCache.critDamage, statsCache.onslaught)
        elseif groupName == 'defence' then
            -- Apply cached defence data
            onDefenseInfoChange(player, statsCache.defense, statsCache.armor, statsCache.mantra, statsCache.mitigation, statsCache.dodge, statsCache.damageReflection)
            onCombatAbsorbValuesChange(player, statsCache.combatAbsorbValues)
        elseif groupName == 'misc' then
            -- Apply cached misc data
            onForgeBonusesChange(player, statsCache.momentum, statsCache.transcendence, statsCache.amplification)
        end
    end, 50)
end

local function toggleGroupVisibility(groupName)
    
    local shouldShow = not areStatsVisible(groupName)
    setSkillGroupVisibility(groupName, shouldShow)
    
    -- If we're showing stats, refresh the data
    if shouldShow then
        refreshGroupData(groupName)
    end
    
    local char = g_game.getCharacterName()
    if not skillSettings[char] then
        skillSettings[char] = {}
    end
    skillSettings[char][groupName .. 'Stats_visible'] = shouldShow
    g_settings.setNode('skills-hide', skillSettings)
    updateHeight()
end

local function showStatGroups()
    setSkillGroupVisibility('offence', true)
    setSkillGroupVisibility('defence', true)
    setSkillGroupVisibility('misc', true)
end

function showSkillsContextMenu(widget, mousePos, mouseButton)
    local menu = g_ui.createWidget('SkillsListSubMenu')
    menu:setGameMenu(true)

    for _, choice in ipairs(menu:getChildren()) do
        local choiceId = choice:getId()
        if choiceId and choiceId ~= 'HorizontalSeparator' then
            if choiceId == 'resetExperienceCounter' then
                choice.onClick = function()
                    onSkillsMenuAction(choiceId)
                    menu:destroy()
                end
            else
                local currentState = getSkillVisibilityState(choiceId)
                choice:setChecked(currentState)
                choice.onCheckChange = function()
                    onSkillsMenuAction(choiceId)
                    menu:destroy()
                end
            end
        end
    end
    
    local buttonPos = widget:getPosition()
    local buttonSize = widget:getSize()
    local menuWidth = menu:getWidth()
    
    local buttonCenterX = buttonPos.x + buttonSize.width / 2
    local buttonCenterY = buttonPos.y + buttonSize.height / 2
    
    local menuX = buttonCenterX - menuWidth
    local menuY = buttonCenterY
    
    menu:display({x = menuX, y = menuY})
    return true
end

function onSkillsMenuAction(actionId)
    if actionId == 'resetExperienceCounter' then
        resetExperienceCounter()
    elseif actionId == 'showOffenceStats' then
        toggleGroupVisibility('offence')
    elseif actionId == 'showDefenceStats' then
        toggleGroupVisibility('defence')
    elseif actionId == 'showMiscStats' then
        toggleGroupVisibility('misc')
    elseif actionId == 'showAllSkillBars' then
        toggleAllSkillBars()
    else
        local skillMap = {
            showLevel = 'level',
            showStamina = 'stamina',
            showOfflineTraining = 'offlineTraining',
            showMagic = 'magiclevel',
            showFist = 'skillId0',
            showClub = 'skillId1',
            showSword = 'skillId2',
            showAxe = 'skillId3',
            showDistance = 'skillId4',
            showShielding = 'skillId5',
            showFishing = 'skillId6'
        }
        local skillId = skillMap[actionId]
        if skillId then
            toggleSkillProgressBar(skillId)
        end
    end
end

function getSkillVisibilityState(actionId)
    local skillMap = {
        showLevel = 'level',
        showStamina = 'stamina',
        showOfflineTraining = 'offlineTraining',
        showMagic = 'magiclevel',
        showFist = 'skillId0',
        showClub = 'skillId1',
        showSword = 'skillId2',
        showAxe = 'skillId3',
        showDistance = 'skillId4',
        showShielding = 'skillId5',
        showFishing = 'skillId6'
    }
    
    local groupMap = {
        showOffenceStats = 'offence',
        showDefenceStats = 'defence',
        showMiscStats = 'misc'
    }
    
    local skillId = skillMap[actionId]
    if skillId then
        return isSkillPercentBarVisible(skillId)
    end
    
    local groupName = groupMap[actionId]
    if groupName then
        return areStatsVisible(groupName)
    end
    
    if actionId == 'showAllSkillBars' then
        return areAllSkillBarsVisible()
    end
    
    return false
end

function isSkillVisible(skillId)
    local skill = skillsWindow:recursiveGetChildById(skillId)
    return skill and skill:isVisible()
end

function isSkillPercentBarVisible(skillId)
    local skill = skillsWindow:recursiveGetChildById(skillId)
    if skill then
        local percentBar = skill:getChildById('percent')
        return percentBar and percentBar:isVisible()
    end
    return false
end

function toggleSkillProgressBar(skillId)
    local skill = skillsWindow:recursiveGetChildById(skillId)
    if skill then
        local percentBar = skill:getChildById('percent')
        local skillIcon = skill:getChildById('icon')
        
        if percentBar then
            local isVisible = percentBar:isVisible()
            percentBar:setVisible(not isVisible)
            
            -- Also toggle skill icon if it exists
            if skillIcon then
                skillIcon:setVisible(not isVisible)
            end
            
            -- Adjust skill button height
            skill:setHeight(isVisible and TEXT_ROW_HEIGHT or barRowHeight(skill))
            
            -- Save the setting
            local char = g_game.getCharacterName()
            if not skillSettings[char] then
                skillSettings[char] = {}
            end
            skillSettings[char][skillId] = isVisible and 1 or 0  -- 1 = hidden, 0 = visible
            g_settings.setNode('skills-hide', skillSettings)
        end
    end
end

function toggleSkillVisibility(skillId)
    local skill = skillsWindow:recursiveGetChildById(skillId)
    if skill then
        local percentBar = skill:getChildById('percent')
        local skillIcon = skill:getChildById('icon')
        
        if percentBar then
            local isVisible = percentBar:isVisible()
            percentBar:setVisible(not isVisible)
            
            -- Also toggle skill icon if it exists
            if skillIcon then
                skillIcon:setVisible(not isVisible)
            end
            
            -- Adjust skill button height
            skill:setHeight(isVisible and TEXT_ROW_HEIGHT or barRowHeight(skill))
            
            -- Save the setting
            local char = g_game.getCharacterName()
            if not skillSettings[char] then
                skillSettings[char] = {}
            end
            skillSettings[char][skillId] = isVisible and 1 or 0  -- 1 = hidden, 0 = visible
            g_settings.setNode('skills-hide', skillSettings)
        end
    end
end

function resetExperienceCounter()
    local player = g_game.getLocalPlayer()
    if player then
        -- zera o histórico usado no "XP por hora" do tooltip
        player.lastExps = nil
        player.expSpeed = 0
        onExperienceChange(player, player:getExperience())
        modules.game_textmessage.displayGameMessage(tr('Experience counter has been reset.'))
    end
end

function areOffenceStatsVisible()
    return areStatsVisible('offence')
end

function toggleOffenceStatsVisibility()
    toggleGroupVisibility('offence')
end

function areDefenceStatsVisible()
    return areStatsVisible('defence')
end

function toggleDefenceStatsVisibility()
    toggleGroupVisibility('defence')
end

function areMiscStatsVisible()
    return areStatsVisible('misc')
end

function toggleMiscStatsVisibility()
    toggleGroupVisibility('misc')
end

function areAllSkillBarsVisible()
    for _, skillId in pairs(SKILL_GROUPS.individual) do
        local skill = skillsWindow:recursiveGetChildById(skillId)
        if skill then
            local percentBar = skill:getChildById('percent')
            if percentBar and not percentBar:isVisible() then
                return false
            end
        end
    end
    return true
end

function toggleAllSkillBars()
    local shouldShow = not areAllSkillBarsVisible()
    
    for _, skillId in pairs(SKILL_GROUPS.individual) do
        local skill = skillsWindow:recursiveGetChildById(skillId)
        if skill then
            local percentBar = skill:getChildById('percent')
            local skillIcon = skill:getChildById('icon')
            
            if percentBar then
                percentBar:setVisible(shouldShow)
                
                if skillIcon then
                    skillIcon:setVisible(shouldShow)
                end
                
                skill:setHeight(shouldShow and barRowHeight(skill) or TEXT_ROW_HEIGHT)
                
                local char = g_game.getCharacterName()
                if not skillSettings[char] then
                    skillSettings[char] = {}
                end
                skillSettings[char][skillId] = shouldShow and 0 or 1
            end
        end
    end
    
    g_settings.setNode('skills-hide', skillSettings)
end

function expForLevel(level)
    return math.floor((50 * level * level * level) / 3 - 100 * level * level + (850 * level) / 3 - 200)
end

function expToAdvance(currentLevel, currentExp)
    return expForLevel(currentLevel + 1) - currentExp
end

function resetSkillColor(id)
    local skill = skillsWindow:recursiveGetChildById(id)
    local widget = skill:getChildById('value')
    widget:setColor(UISkillEntry.COLORS.default)
end

-- nas linhas com barra, o percentual continua no tooltip junto do valor base
local function percentLine(skill)
    local bar = skill:getChildById('icon') and skill:getChildById('percent')
    return bar and bar:getTooltip()
end

function setSkillBase(id, value, baseValue)
    if baseValue <= 0 or value < 0 then
        return
    end
    local skill = skillsWindow:recursiveGetChildById(id)
    local widget = skill:getChildById('value')

    -- SkillWidgetEntry.qml: ModifierPositive / ModifierNegative / Dialog
    if value > baseValue then
        skill:setValueColor(UISkillEntry.COLORS.positive)
        local line = percentLine(skill)
        skill:setTooltip(baseValue .. ' +' .. (value - baseValue) .. (line and ('\n' .. line) or ''))
    elseif value < baseValue then
        skill:setValueColor(UISkillEntry.COLORS.negative)
        local line = percentLine(skill)
        skill:setTooltip(baseValue .. ' ' .. (value - baseValue) .. (line and ('\n' .. line) or ''))
    else
        skill:setValueColor(UISkillEntry.COLORS.default)
        local line = percentLine(skill)
        if line then
            skill:setTooltip(line)
        else
            skill:removeTooltip()
        end
    end
end

function setSkillValue(id, value)
    local skill = skillsWindow:recursiveGetChildById(id)
    if not skill then
        return
    end
    local widget = skill:getChildById('value')
    skill:setValue(value)

    if id == 'capacity' then
        local player = g_game.getLocalPlayer()
        if player then
            local totalCap = player:getTotalCapacity()
            local baseCap = player:getBaseCapacity()
            local freeCap = player:getFreeCapacity()
            if freeCap == 0 then
                skill:setValueColor(UISkillEntry.COLORS.negative)
            elseif totalCap > 0 and baseCap > 0 and baseCap ~= 4294967295 and totalCap ~= baseCap then
                skill:setValueColor(UISkillEntry.COLORS.positive)
            else
                local ratio = totalCap > 0 and (freeCap / totalCap * 100) or 100
                skill:setValueColor(ratio <= 20 and UISkillEntry.COLORS.negative or UISkillEntry.COLORS.default)
            end
            if totalCap > 0 then
                skill:setTooltip(tr('You have %s of %s capacity left', comma_value(freeCap), comma_value(totalCap)))
            end
        end
    end
end

function setSkillColor(id, value)
    local skill = skillsWindow:recursiveGetChildById(id)
    if skill then
        local widget = skill:getChildById('value')
        widget:setColor(value)
    end
end

function setSkillTooltip(id, value)
    local skill = skillsWindow:recursiveGetChildById(id)
    if skill then
        if value then
            skill:setTooltip(value)
        else
            skill:removeTooltip()
        end
    end
end

function setSkillPercent(id, percent, tooltip, color)
    local skill = skillsWindow:recursiveGetChildById(id)
    if skill then
        local widget = skill:getChildById('percent')
        if widget then
            -- TibiaSlimProgressBar: in 0% the bar is empty
            widget:setPercent(math.floor(percent))

            if tooltip then
                widget:setTooltip(tooltip)
            end

            if color then
                widget:setFillColor(color)
            end
        end
    end
end

function checkAlert(id, value, maxValue, threshold, greaterThan)
    if greaterThan == nil then
        greaterThan = false
    end
    local alert = false

    -- maxValue can be set to false to check value and threshold
    -- used for regeneration checking
    if type(maxValue) == 'boolean' then
        if maxValue then
            return
        end

        if greaterThan then
            if value > threshold then
                alert = true
            end
        else
            if value < threshold then
                alert = true
            end
        end
    elseif type(maxValue) == 'number' then
        if maxValue < 0 then
            return
        end

        local percent = math.floor((value / maxValue) * 100)
        if greaterThan then
            if percent > threshold then
                alert = true
            end
        else
            if percent < threshold then
                alert = true
            end
        end
    end

    if alert then
        setSkillColor(id, UISkillEntry.COLORS.negative)
    else
        resetSkillColor(id)
    end
end

function update()
    local offlineTraining = skillsWindow:recursiveGetChildById('offlineTraining')
    offlineTraining:show()

    local regenerationTime = skillsWindow:recursiveGetChildById('regenerationTime')
    regenerationTime:show()
    local xpBoostButton = skillsWindow:recursiveGetChildById('xpBoostButton')
    local xpGainRate = skillsWindow:recursiveGetChildById('xpGainRate')
    xpBoostButton:show()
    xpGainRate:show()
end

function skillController:onGameStart()
    savedHeight = skillsWindow:getSettings('height')
    skillsWindow:setupOnStart()
    skillsWindow:unlock()
    -- as estatísticas chegam depois; até lá a altura máxima é menor que a salva
    removeEvent(savedHeightEvent)
    savedHeightEvent = scheduleEvent(function()
        savedHeight = nil
        savedHeightEvent = nil
    end, 3000)
    refresh()

    scheduleEvent(function() 
        loadSkillsVisibilitySettings() 
    end, 100)
    showStatGroups()
    updateHeight()
end

function refresh()
    local player = g_game.getLocalPlayer()
    if not player then
        return
    end

    if expSpeedEvent then
        expSpeedEvent:cancel()
        expSpeedEvent = nil
    end
    expSpeedEvent = cycleEvent(checkExpSpeed, 30 * 1000)

    onExperienceChange(player, player:getExperience())
    onLevelChange(player, player:getLevel(), player:getLevelPercent())
    onHealthChange(player, player:getHealth(), player:getMaxHealth())
    onManaChange(player, player:getMana(), player:getMaxMana())
    onSoulChange(player, player:getSoul())
    onFreeCapacityChange(player, player:getFreeCapacity())
    onStaminaChange(player, player:getStamina())
    onMagicLevelChange(player, player:getMagicLevel(), player:getMagicLevelPercent())
    onOfflineTrainingChange(player, player:getOfflineTrainingTime())
    onRegenerationChange(player, player:getRegenerationTime())
    onSpeedChange(player, player:getSpeed())

    for i = Skill.Fist, Skill.Fishing do
        onSkillChange(player, i, player:getSkillLevel(i), player:getSkillLevelPercent(i))
    end
    update()
    updateHeight()
    onFlatDamageHealingChange(player, statsCache.flatDamageHealing)
    onAttackInfoChange(player, statsCache.attackValue, statsCache.attackElement)
    onConvertedDamageChange(player, statsCache.convertedDamage, statsCache.convertedElement)
    onImbuementsChange(player, statsCache.lifeLeech, statsCache.manaLeech, statsCache.critChance, statsCache.critDamage, statsCache.onslaught)
    onDefenseInfoChange(player, statsCache.defense, statsCache.armor, statsCache.mantra, statsCache.mitigation, statsCache.dodge, statsCache.damageReflection)
    onCombatAbsorbValuesChange(player, statsCache.combatAbsorbValues)
    onForgeBonusesChange(player, statsCache.momentum, statsCache.transcendence, statsCache.amplification)
end

function loadSkillsVisibilitySettings()
    local char = g_game.getCharacterName()
    if not char or not skillSettings[char] then
        return
    end
    
    local settings = skillSettings[char]
    
    for _, skillId in pairs(SKILL_GROUPS.individual) do
        if settings[skillId] ~= nil then
            local skill = skillsWindow:recursiveGetChildById(skillId)
            if skill then
                local percentBar = skill:getChildById('percent')
                local skillIcon = skill:getChildById('icon')
                
                if percentBar then
                    local shouldShow = settings[skillId] ~= 1
                    percentBar:setVisible(shouldShow)
                    
                    if skillIcon then
                        skillIcon:setVisible(shouldShow)
                    end
                    
                    skill:setHeight(shouldShow and barRowHeight(skill) or TEXT_ROW_HEIGHT)
                end
            end
        end
    end
    
    local groupSettings = {
        {name = 'offence', key = 'offenceStats_visible'},
        {name = 'defence', key = 'defenceStats_visible'},
        {name = 'misc', key = 'miscStats_visible'}
    }
        
    for _, group in pairs(groupSettings) do
        if settings[group.key] == nil then
            settings[group.key] = true
            g_settings.setNode('skills-hide', skillSettings)
        end
            
        if settings[group.key] ~= nil then
            setSkillGroupVisibility(group.name, settings[group.key])
        end
    end
end

function updateHeight()
    local maximumHeight = WINDOW_CHROME_HEIGHT
    local minimumHeight = 80 -- ensure minimum height is maintained

    if g_game.isOnline() then
        local char = g_game.getCharacterName()

        if not skillSettings[char] then
            skillSettings[char] = {}
        end

        local skillsButtons = skillsWindow:recursiveGetChildById('experience'):getParent():getChildren()

        for _, skillButton in pairs(skillsButtons) do
            local percentBar = skillButton:getChildById('percent')

            if skillButton:isExplicitlyVisible() then
                if percentBar then
                    showPercentBar(skillButton, skillSettings[char][skillButton:getId()] ~= 1)
                end
                maximumHeight = maximumHeight + skillButton:getMarginTop() + skillButton:getHeight() + skillButton:getMarginBottom()
            end
        end
    else
        maximumHeight = 390
    end

    if skillsWindow:isOn() then -- minimizada: não mexer na altura
        return
    end
    local wasFull = skillsWindow:getHeight() >= skillsWindow:getMaximumHeight()
    skillsWindow:setContentMinimumHeight(math.max(minimumHeight, 44))
    skillsWindow:setContentMaximumHeight(maximumHeight)
    -- na altura máxima a janela acompanha o conteúdo; menor, só encolhe se sobrar espaço
    local newMaximum = skillsWindow:getMaximumHeight()
    if skillsWindow:getHeight() > newMaximum or (wasFull and skillsWindow:getHeight() < newMaximum) then
        skillsWindow:setHeight(newMaximum)
    end

    if savedHeight and g_game.isOnline() then
        local height = math.min(savedHeight, skillsWindow:getMaximumHeight())
        if height ~= skillsWindow:getHeight() then
            skillsWindow:setHeight(height)
        end
    end
end

local function resetTable(t)
    for k, v in pairs(t) do
        if type(v) == "table" then
            resetTable(v)
        else
            t[k] = 0
        end
    end
end

function skillController:onGameEnd()
    removeEvent(savedHeightEvent)
    savedHeightEvent = nil
    savedHeight = nil
    skillsWindow:setParent(nil, true)
    if expSpeedEvent then
        expSpeedEvent:cancel()
        expSpeedEvent = nil
    end
    
    local allGroups = {'offence', 'defence', 'misc'}
    for _, groupName in pairs(allGroups) do
        local skills = SKILL_GROUPS[groupName]
        if skills then
            for _, skillId in pairs(skills) do
                local skill = skillsWindow:recursiveGetChildById(skillId)
                if skill then
                    if not string.find(skillId, "separador") then
                        local valueWidget = skill:getChildById('value')
                        if valueWidget then
                            valueWidget:setText("0")
                        end
                        skill:setVisible(false)
                    end
                end
            end
        end
    end
    resetTable(statsCache)
    g_settings.setNode('skills-hide', skillSettings)
end

function toggle()
    if skillsButton:isOn() then
        skillsWindow:close()
        skillsButton:setOn(false)
    else
        if not skillsWindow:getParent() then
            local panel = modules.game_interface.findContentPanelAvailable(skillsWindow, skillsWindow:getMinimumHeight())
            if not panel then
                return
            end
            panel:addChild(skillsWindow)
        end
        skillsWindow:open()
        skillsButton:setOn(true)
        updateHeight()
    end
end

function checkExpSpeed()
    local player = g_game.getLocalPlayer()
    if not player then
        return
    end

    local currentExp = player:getExperience()
    local currentTime = g_clock.seconds()
    
    if player.lastExps == nil then
        player.lastExps = {}
    end
    
    table.insert(player.lastExps, {currentExp, currentTime})
    if #player.lastExps > 30 then
        table.remove(player.lastExps, 1)
    end
    
    if #player.lastExps >= 2 then
        local oldestEntry = player.lastExps[1]
        local expGained = currentExp - oldestEntry[1]
        local timeElapsed = currentTime - oldestEntry[2]
        
        player.expSpeed = timeElapsed > 0 and (expGained / timeElapsed) or 0
        
        onLevelChange(player, player:getLevel(), player:getLevelPercent())
        onExperienceChange(player, player:getExperience())
    end
end

function onMiniWindowOpen()
    if skillsButton then
        skillsButton:setOn(true)
    end
end

function onMiniWindowClose()
    if skillsButton then
        skillsButton:setOn(false)
    end
end

function onSkillButtonClick(button)
    local percentBar = button:getChildById('percent')
    local skillIcon = button:getChildById('icon')
    if percentBar and skillIcon then
        -- explicit: with the window closed every child reports hidden
        showPercentBar(button, not percentBar:isExplicitlyVisible())

        local char = g_game.getCharacterName()
        skillSettings[char] = skillSettings[char] or {}
        if percentBar:isExplicitlyVisible() then
            skillsWindow:modifyMaximumHeight(barRowHeight(button) - TEXT_ROW_HEIGHT)
            skillSettings[char][button:getId()] = 0
        else
            skillsWindow:modifyMaximumHeight(TEXT_ROW_HEIGHT - barRowHeight(button))
            skillSettings[char][button:getId()] = 1
        end
    end
end

function showPercentBar(button, show)
    local percentBar = button:getChildById('percent')
    local skillIcon = button:getChildById('icon')
    if percentBar and skillIcon then
        percentBar:setVisible(show)
        skillIcon:setVisible(show)
        if show then
            button:setHeight(barRowHeight(button))
        else
            button:setHeight(TEXT_ROW_HEIGHT)
        end
    end
end

-- percentual que falta, com duas casas: o servidor só manda o inteiro, então as casas vêm
-- da experiência; se a fórmula não bater (servidor com tabela própria), usa o inteiro
local function getLevelPercentToGo(localPlayer)
    local percent = localPlayer:getLevelPercent()
    local level = localPlayer:getLevel()
    local base = expForLevel(level)
    local done = (localPlayer:getExperience() - base) * 100 / (expForLevel(level + 1) - base)
    if math.abs(done - percent) > 1 then
        done = percent
    end
    return string.format('%.2f', 100 - math.floor(done * 100) / 100)
end

local function getPercentToGoTooltip(localPlayer)
    return tr('You have %s percent to go', getLevelPercentToGo(localPlayer))
end

local function getExperienceTooltip(localPlayer)
    local expNeeded = expToAdvance(localPlayer:getLevel(), localPlayer:getExperience())
    if expNeeded <= 0 then
        return getPercentToGoTooltip(localPlayer)
    end

    local text = tr('%s XP for next level', comma_value(expNeeded)) .. '\n' ..
                     getPercentToGoTooltip(localPlayer)

    local expPerHour = math.floor((localPlayer.expSpeed or 0) * 3600)
    if expPerHour > 0 then
        local hoursLeft = expNeeded / expPerHour
        local minutesLeft = math.floor((hoursLeft - math.floor(hoursLeft)) * 60)
        text = text .. '\n' .. tr('%s of experience per hour', comma_value(expPerHour)) .. '\n' ..
                   tr('Next level in %d hours and %d minutes', math.floor(hoursLeft), minutesLeft)
    end
    return text
end

function onExperienceChange(localPlayer, value)
    if not localPlayer then
        return
    end
    setSkillValue('experience', comma_value(value))
    onLevelChange(localPlayer, localPlayer:getLevel(), localPlayer:getLevelPercent())
end

function onLevelChange(localPlayer, value, percent)
    if not localPlayer then
        return
    end
    -- The C++ onLevelChange callback passes m_levelPercent raw, which is centipercent
    -- (0-10000) once GameLevelPercentU16 is enabled (protocol >= 1520), not the 0-100 the
    -- UI expects. getLevelPercent() normalizes it, so always use the getter: otherwise the
    -- bar renders full and the tooltip reads "-5500 percent to go" at high levels.
    percent = localPlayer:getLevelPercent()
    setSkillValue('level', comma_value(value))
    setSkillPercent('level', percent, getPercentToGoTooltip(localPlayer))

    local tooltip = getExperienceTooltip(localPlayer)
    setSkillTooltip('level', tooltip)
    setSkillTooltip('experience', tooltip)
end

function onHealthChange(localPlayer, health, maxHealth)
    setSkillValue('health', comma_value(health))
    setSkillTooltip('health', tr('You have %s of %s Hit Points left', comma_value(health), comma_value(maxHealth)))
    checkAlert('health', health, maxHealth, 30)
end

function onManaChange(localPlayer, mana, maxMana)
    setSkillValue('mana', comma_value(mana))
    setSkillTooltip('mana', tr('You have %s of %s Mana left', comma_value(mana), comma_value(maxMana)))
    checkAlert('mana', mana, maxMana, 30)
end

function onSoulChange(localPlayer, soul)
    setSkillValue('soul', soul)
end

function onFreeCapacityChange(localPlayer, freeCapacity)
    setSkillValue('capacity', comma_value(freeCapacity))
end

function onTotalCapacityChange(localPlayer, totalCapacity)
    local player = g_game.getLocalPlayer()
    if player then
        setSkillValue('capacity', comma_value(player:getFreeCapacity()))
    end
end

function onBaseCapacityChange(localPlayer, baseCapacity)
    local player = g_game.getLocalPlayer()
    if player then
        setSkillValue('capacity', comma_value(player:getFreeCapacity()))
    end
end

local function formatTime(minutes)
    local hours = math.floor(minutes / 60)
    local mins = minutes % 60
    if mins < 10 then
        mins = '0' .. mins
    end
    return hours .. ':' .. mins
end

-- client.en.qm stamina_left_tooltip / stamina_left_premium_tooltip / stamina_left_malus_tooltip; the %1 is
-- time_hours_and_minutes ("%1 hours and %2 minutes"). ASSUMED(15.40): the premium text is shown above 40 h to every
-- account (it says "Premium only") and the malus one from 14 h down, as the bar colours below
local STAMINA_TEXTS = {
    time = "%d hours and %d minutes",
    left = "You have %s left",
    premium = "You have %s left and receive 50%% more experience (Premium only)",
    malus = "You have %s left and receive 50%% less experience and no loot",
}

function getStaminaTooltip(hours, minutes, stamina)
    local time = tr(STAMINA_TEXTS.time, hours, minutes)
    if stamina > 2400 then
        return tr(STAMINA_TEXTS.premium, time)
    elseif stamina <= 840 then
        return tr(STAMINA_TEXTS.malus, time)
    end
    return tr(STAMINA_TEXTS.left, time)
end

function onStaminaChange(localPlayer, stamina)
    local hours = math.floor(stamina / 60)
    local minutes = stamina % 60
    local percent = math.floor(100 * stamina / (42 * 60))
    
    setSkillValue('stamina', formatTime(stamina))
    
    local tooltip = getStaminaTooltip(hours, minutes, stamina)
    local color = 'orange'
    
    if stamina > 2400 then
        color = localPlayer:isPremium() and '#00ff00' or '#89F013'
    elseif stamina <= 840 and stamina > 0 then
        color = '#c00000'
    elseif stamina == 0 then
        color = 'black'
    end
    
    setSkillPercent('stamina', percent, tooltip, color)
    setSkillTooltip('stamina', tooltip)
end

function onOfflineTrainingChange(localPlayer, offlineTrainingTime)
    local percent = 100 * offlineTrainingTime / (12 * 60)
    setSkillValue('offlineTraining', formatTime(offlineTrainingTime))
    local tooltip = tr('You have %d hours and %d minutes of offline training time left',
                       math.floor(offlineTrainingTime / 60), offlineTrainingTime % 60)
    setSkillPercent('offlineTraining', percent, tooltip)
    setSkillTooltip('offlineTraining', tooltip)
end

function onRegenerationChange(localPlayer, regenerationTime)
    if regenerationTime < 0 then
        return
    end
    local minutes = math.floor(regenerationTime / 60)
    local seconds = regenerationTime % 60
    local fmt = string.format("%02d:%02d", minutes, seconds)
    local alert = 0
    setSkillValue('regenerationTime', fmt)
    if regenerationTime == 0 then
        setSkillTooltip('regenerationTime', tr('You are hungry.\nEat something to regenerate hit points and mana faster over time.'))
    else
        setSkillTooltip('regenerationTime', tr(
            'You are regenerating hit points and mana faster for %d minutes and %d seconds', minutes, seconds))
    end
    checkAlert('regenerationTime', regenerationTime, false, alert)
end

function onSpeedChange(localPlayer, speed)
    setSkillValue('speed', comma_value(speed))

    onBaseSpeedChange(localPlayer, localPlayer:getBaseSpeed())
end

function onBaseSpeedChange(localPlayer, baseSpeed)
    setSkillBase('speed', localPlayer:getSpeed(), baseSpeed)
end

-- "You have 37.89 percent to go"; as casas vêm do executável (getSkillLevelPercentExact)
local function getSkillToGoTooltip(percent, exact)
    local done = percent
    if exact and exact > 0 and math.floor(exact / 100) == percent then
        done = exact / 100
    end
    return tr('You have %.2f percent to go', 100 - done)
end

function onMagicLevelChange(localPlayer, magiclevel, percent)
    setSkillValue('magiclevel', magiclevel)
    local exact = localPlayer.getMagicLevelPercentExact and localPlayer:getMagicLevelPercentExact()
    local tooltip = getSkillToGoTooltip(percent, exact)
    setSkillPercent('magiclevel', percent, tooltip)
    setSkillTooltip('magiclevel', tooltip)

    onBaseMagicLevelChange(localPlayer, localPlayer:getBaseMagicLevel())
end

function onBaseMagicLevelChange(localPlayer, baseMagicLevel)
    refreshMagicBoostTooltip()
end

function onSkillChange(localPlayer, id, level, percent)
    if id > Skill.Fishing then
        return -- 15.40 only sends Fist..Fishing here; the other stats come in the Offence/Defence/Misc groups
    end
    setSkillValue('skillId' .. id, level)
    local exact = localPlayer.getSkillLevelPercentExact and localPlayer:getSkillLevelPercentExact(id)
    local tooltip = getSkillToGoTooltip(percent, exact)
    setSkillPercent('skillId' .. id, percent, tooltip)
    setSkillTooltip('skillId' .. id, tooltip)

    onBaseSkillChange(localPlayer, id, localPlayer:getSkillBaseLevel(id))
end

function onBaseSkillChange(localPlayer, id, baseLevel)
    if id > Skill.Fishing then
        return
    end
    setSkillBase('skillId' .. id, localPlayer:getSkillLevel(id), baseLevel)
end

-- client.en.qm xp_gain_*_tooltip: the default text and one line per active modifier, in the .qm order. The 0xA0
-- gives the base rate, the low level and Store boost addends, the stamina factor and the boost time; the Daily Reward
-- boost and the paused state are not read yet (ASSUMED(15.40) in the three u16 at the end of the 0xA0), so those lines
-- are not shown. The Anniversary Calendar bonus comes from the claimed days of its own packet (0x5A)
local XP_GAIN_TEXTS = {
    default = "Your current XP gain rate amounts to %d%%.\nYour XP gain rate is calculated as follows:\n- Base XP gain rate: %d%%",
    lowLevel = "\n- Low level bonus: +%d%% (until level 50)",
    storeBoostRunning = "\n- Store XP boost: +%d%% (%s h remaining)",
    calendar = "\n- Anniversary Calendar bonus: +%d%%",
    huntingBonus = "\n- Stamina bonus: x%s (%s h remaining)",
    huntingMalus = "\n- Stamina malus: x%s",
}

local function getCalendarBonus()
    local calendar = modules.game_anniversary
    return calendar and calendar.getExperienceBonus and calendar.getExperienceBonus() or 0
end

function getXpGainTooltip(localPlayer, total, baseRate)
    local tooltip = tr(XP_GAIN_TEXTS.default, total, baseRate)
    local lowLevel = ExpRating[ExperienceRate.LOW_LEVEL] or 0
    if lowLevel > 0 then
        tooltip = tooltip .. tr(XP_GAIN_TEXTS.lowLevel, lowLevel)
    end
    local storeBoost = ExpRating[ExperienceRate.XP_BOOST] or 0
    if storeBoost > 0 then
        tooltip = tooltip .. tr(XP_GAIN_TEXTS.storeBoostRunning, storeBoost,
            formatTimeBySeconds(localPlayer:getStoreExpBoostTime()))
    end
    local calendar = getCalendarBonus()
    if calendar > 0 then
        tooltip = tooltip .. tr(XP_GAIN_TEXTS.calendar, calendar)
    end
    local factor = ExpRating[ExperienceRate.STAMINA_MULTIPLIER] or 100
    if factor > 100 then
        tooltip = tooltip .. tr(XP_GAIN_TEXTS.huntingBonus, string.format("%.1f", factor / 100),
            formatTimeByMinutes(math.max(0, localPlayer:getStamina() - 2340)))
    elseif factor < 100 then
        tooltip = tooltip .. tr(XP_GAIN_TEXTS.huntingMalus, string.format("%.1f", factor / 100))
    end
    return tooltip
end

local function updateExperienceRate(localPlayer)
    local baseRate = ExpRating[ExperienceRate.BASE] or 100
    local expRateTotal = baseRate + getCalendarBonus()

    for type, value in pairs(ExpRating) do
        if type ~= ExperienceRate.BASE and type ~= ExperienceRate.STAMINA_MULTIPLIER then
            expRateTotal = expRateTotal + (value or 0)
        end
    end

    local staminaMultiplier = ExpRating[ExperienceRate.STAMINA_MULTIPLIER] or 100
    expRateTotal = expRateTotal * staminaMultiplier / 100

    local xpgainrate = skillsWindow:recursiveGetChildById("xpGainRate")
    if not xpgainrate then
        return
    end

    local widget = xpgainrate:getChildById("value")
    if not widget then
        return
    end

    widget:setText(math.floor(expRateTotal) .. "%")

    xpgainrate:setTooltip(getXpGainTooltip(localPlayer, math.floor(expRateTotal), baseRate))

    -- value styleType of SkillWidgetEntry.qml: ModifierZero, ModifierPositive, ModifierNegative or Dialog
    local color = UISkillEntry.COLORS.default
    if expRateTotal == 0 then
        color = UISkillEntry.COLORS.zero
    elseif expRateTotal > 100 then
        color = UISkillEntry.COLORS.positive
    elseif expRateTotal < 100 then
        color = UISkillEntry.COLORS.negative
    end
    widget:setColor(color)
end

-- the calendar changed
function refreshExperienceRate()
    local player = g_game.getLocalPlayer()
    if player and skillsWindow then
        updateExperienceRate(player)
    end
end

function onExperienceRateChange(localPlayer, type, value)
    ExpRating[type] = value
    updateExperienceRate(localPlayer)
end

local heightUpdatePending = false

-- as estatísticas chegam depois do login; sem recalcular, a janela não cresce até elas
local function queueHeightUpdate()
    if heightUpdatePending then
        return
    end
    heightUpdatePending = true
    scheduleEvent(function()
        heightUpdatePending = false
        if skillsWindow and g_game.isOnline() then
            updateHeight()
        end
    end, 100)
end

local function setSkillValueWithTooltips(id, value, tooltip, showPercentage, color)
    queueHeightUpdate()

    local skill = skillsWindow:recursiveGetChildById(id)
    if not skill then
        return
    end
    
    local char = g_game.getCharacterName()
    if char and skillSettings and skillSettings[char] then
        local settings = skillSettings[char]
            
        for groupName, groupStats in pairs({offence = SKILL_GROUPS.offence, defence = SKILL_GROUPS.defence, misc = SKILL_GROUPS.misc}) do
            for _, statId in pairs(groupStats) do
                if id == statId and settings[groupName .. 'Stats_visible'] == false then
                    skill:setVisible(false)
                    return
                end
            end
        end
    end
    
    if value ~= nil then
        local shouldHide = false
        if value == 0 or (type(value) == "number" and math.abs(value) < 0.0001) then
            shouldHide = true
        elseif showPercentage then
            local percentValue = math.floor(value * 10000 + 0.5) / 100
            shouldHide = (percentValue == 0 or math.abs(percentValue) < 0.01)
        end
        if shouldHide then
            skill:setVisible(false)
            return
        end
        
        skill:show()
        local widget = skill:getChildById('value')
        if not widget then
            return
        end
        if color then
            widget:setColor(color)
        end
        if showPercentage then
            local percentValue = math.floor(value * 10000 + 0.5) / 100
            local sign = percentValue > 0 and "+" or ""
            widget:setText(sign .. percentValue .. "%")
            if percentValue < 0 then
                widget:setColor(UISkillEntry.COLORS.negative)
            end
        else
            widget:setText(tostring(value))
        end
        if tooltip then
            skill:setTooltip(tooltip)
        end
    elseif string.find(id, "separador") then
        -- Separators should be shown when the group is visible, regardless of value
        skill:show()
    else
        skill:setVisible(false)
    end
end

function onFlatDamageHealingChange(localPlayer, flatBonus)
    -- Cache the data regardless of visibility
    statsCache.flatDamageHealing = flatBonus or 0
    
    local char = g_game.getCharacterName()
    if char and skillSettings and skillSettings[char] and skillSettings[char]['offenceStats_visible'] ~= false then
        skillsWindow:recursiveGetChildById("separadorOnOffenceInfoChange"):setVisible(true)
    end
    local tooltips = "This flat bonus is the main source of your character's power, added\nto most of the damage and healing values you cause."
    setSkillValueWithTooltips('damageHealing', flatBonus, tr(tooltips), false)
end

function onAttackInfoChange(localPlayer, attackValue, attackElement)
    -- Cache the data regardless of visibility
    statsCache.attackValue = attackValue or 0
    statsCache.attackElement = attackElement or 0
    
    local char = g_game.getCharacterName()
    if char and skillSettings and skillSettings[char] and skillSettings[char]['offenceStats_visible'] ~= false then
        skillsWindow:recursiveGetChildById("separadorOnOffenceInfoChange"):setVisible(true)
    end
    local tooltips = "This is your character's basic attack power whenever you enter a\nfight with a weapon or your fists. It does not apply to any spells\nyou cast. The attack value is calculated from the weapon's attack\nvalue, the corresponding weapon skill, combat tactics, the bonus\nreceived from the Revelation Perks and the player's level. The\nvalue represents the average damage you would inflict on a\ncreature which had no kind of defence or protection."
    setSkillValueWithTooltips('attackValue', attackValue, tr(tooltips), false)
    local skill = skillsWindow:recursiveGetChildById("attackValue")
    if skill then
        local element = clientCombat[attackElement]
        if element then
            skill:getChildById('icon'):setImageSource(element.path)
            skill:getChildById('icon'):setImageSize({width = 9, height = 9})
        end
    end
end

function onConvertedDamageChange(localPlayer, convertedDamage, convertedElement)
    -- Cache the data regardless of visibility
    statsCache.convertedDamage = convertedDamage or 0
    statsCache.convertedElement = convertedElement or 0
    
    setSkillValueWithTooltips('convertedDamage', convertedDamage, false, true)
    setSkillValueWithTooltips('convertedElement', convertedElement, false, true)
end

function onImbuementsChange(localPlayer, lifeLeech, manaLeech, critChance, critDamage, onslaught)
    -- Cache the data regardless of visibility
    statsCache.lifeLeech = lifeLeech or 0
    statsCache.manaLeech = manaLeech or 0
    statsCache.critChance = critChance or 0
    statsCache.critDamage = critDamage or 0
    statsCache.onslaught = onslaught or 0
    
    local char = g_game.getCharacterName()
    if char and skillSettings and skillSettings[char] and skillSettings[char]['offenceStats_visible'] ~= false then
        skillsWindow:recursiveGetChildById("separadorOnOffenceInfoChange"):setVisible(true)
    end
    
    local function asPercent(value)
        return math.floor((value or 0) * 10000 + 0.5) / 100
    end
    local critical = tr('You have a +%s%% chance to cause +%s%% extra damage', asPercent(critChance),
                                   asPercent(critDamage))
    local tooltips = {
        lifeLeech = tr('You get +%s%% of the damage dealt as hit points', asPercent(lifeLeech)),
        manaLeech = tr('You get +%s%% of the damage dealt as mana', asPercent(manaLeech)),
        critChance = critical,
        critDamage = critical,
        onslaught = tr('You have a +%s%% chance to trigger Onslaught, granting you 60%% increased\ndamage for all attacks.',
                                  asPercent(onslaught))
    }
    
    setSkillValueWithTooltips('lifeLeech', lifeLeech, tooltips.lifeLeech, true)
    setSkillValueWithTooltips('manaLeech', manaLeech, tooltips.manaLeech, true)
    setSkillValueWithTooltips('criticalChance', critChance, tooltips.critChance, true)
    setSkillValueWithTooltips('criticalExtraDamage', critDamage, tooltips.critDamage, true)
    setSkillValueWithTooltips('onslaught', onslaught, tooltips.onslaught, true)
    local criticalHitWidget = skillsWindow:recursiveGetChildById("criticalHit")
    if criticalHitWidget then
        local hasCritValue = math.abs(critChance or 0) > 0.0001 or math.abs(critDamage or 0) > 0.0001
        local groupHidden = (function()
            local char = g_game.getCharacterName()
            return char and skillSettings and skillSettings[char] and skillSettings[char]['offenceStats_visible'] == false
        end)()
        criticalHitWidget:setVisible(hasCritValue and not groupHidden)
        criticalHitWidget:setTooltip(critical)
    end
end

local combatIdToWidgetId = {
    [0] = "physicalResist",
    [1] = "fireResist",
    [2] = "earthResist",
    [3] = "energyResist",
    [4] = "IceResist",
    [5] = "HolyResist",
    [6] = "deathResist",
    [7] = "HealingResist",
    [8] = "drowResist",
    [9] = "lifedrainResist",
    [10] = "manadRainResist"
}

function onCombatAbsorbValuesChange(localPlayer, absorbValues)
    -- Cache the data regardless of visibility
    statsCache.combatAbsorbValues = absorbValues or {}
    
    for id, widgetId in pairs(combatIdToWidgetId) do
        local skill = skillsWindow:recursiveGetChildById(widgetId)
        if skill then
                local value = absorbValues[id]
                if value ~= nil then
                    setSkillValueWithTooltips(widgetId, value, false, true, UISkillEntry.COLORS.positive)
                else
                    skill:setVisible(false)
                end
        end
    end
end

function onDefenseInfoChange(localPlayer, defense, armor, mantra, mitigation, dodge, damageReflection)
    -- Cache the data regardless of visibility
    statsCache.defense = defense or 0
    statsCache.armor = armor or 0
    statsCache.mantra = mantra or 0
    statsCache.mitigation = mitigation or 0
    statsCache.dodge = dodge or 0
    statsCache.damageReflection = damageReflection or 0
    
    -- Show separator if defense stats are visible
    local char = g_game.getCharacterName()
    if char and skillSettings and skillSettings[char] and skillSettings[char]['defenceStats_visible'] ~= false then
        local separator = skillsWindow:recursiveGetChildById("separadorOnDefenseInfoChange")
        if separator then
            separator:setVisible(true)
        end
    end
    
    local tooltips = {
        defense = "This is your protection against all physical attacks in close combat\nas well as all distance physical attacks. The higher the defence value,\nthe less damage you will take from melee physical hits. The defence\nvalue is calculated from your shield and/or weapon defence and the\ncorresponding skill. Careful! Your defence value protects you only\nfrom hits of two creatures in a single round.",
        armor = "This shows how well your armor protects you from all physical\nattacks.",
        mantra = "Mantra is a special bonus stat granted by certain monk equipment.\nIt improves your monk-specific abilities and combat effectiveness.",
        mitigation = "Mitigation reduces most of the damage you take and varies based\non your shielding skill, equipped weapon, chosen combat tactics\nand any mitigation multipliers acquired in your Wheel of Destiny.",
        dodge = tr('You have a +%s%% chance to trigger Dodge, which\nwill fully mitigate the damage.',
                              math.floor((dodge or 0) * 10000 + 0.5) / 100)
    }
    
    setSkillValueWithTooltips('defenceValue', defense, tr(tooltips.defense), false)
    setSkillValueWithTooltips('armorValue', armor, tr(tooltips.armor), false)
    setSkillValueWithTooltips('mantraValue', mantra, tr(tooltips.mantra), false)
    setSkillValueWithTooltips('mitigation', mitigation, tr(tooltips.mitigation), true)
    setSkillValueWithTooltips('dodge', dodge, tooltips.dodge, true)
    setSkillValueWithTooltips('damageReflection', damageReflection, false, true)
end

function onForgeBonusesChange(localPlayer, momentum, transcendence, amplification)
    -- Cache the data regardless of visibility
    statsCache.momentum = momentum or 0
    statsCache.transcendence = transcendence or 0
    statsCache.amplification = amplification or 0
    
    local char = g_game.getCharacterName()
    if char and skillSettings and skillSettings[char] and skillSettings[char]['miscStats_visible'] ~= false then
        local hasValue = statsCache.momentum ~= 0 or statsCache.transcendence ~= 0 or statsCache.amplification ~= 0
        skillsWindow:recursiveGetChildById("separadorOnForgeBonusesChange"):setVisible(hasValue)
    end
    
    local tooltips = {
        momentum = tr("During combat, you have a +%s%% chance to trigger Momentum,\nwhich reduces all spell cooldowns by 2 seconds.", math.floor(momentum * 10000) / 100),
        transcendence = tr("During combat, you have a +%s%% chance to trigger\nTranscendence, which transforms your character into a vocation-\nspecific avatar for 7 seconds. While in this form, you will benefit\nfrom a 15%% damage reduction and guaranteed critical hits that \ndeal an additional 15%% damage.", math.floor(transcendence * 10000) / 100),
        amplification = tr("Effects of tiered items are amplified by +%s%%.", math.floor(amplification * 10000) / 100)
    }

    setSkillValueWithTooltips('momentum', momentum, tooltips.momentum, true)
    setSkillValueWithTooltips('transcendence', transcendence, tooltips.transcendence, true)
    setSkillValueWithTooltips('amplification', amplification, tooltips.amplification, true)
end

-- Function to get experience rate values for other modules
function getExpRating(type)
    if type then
        return ExpRating[type] or 0
    else
        return ExpRating
    end
end

-- Function to calculate the total experience rate multiplier (excluding base rate)
function getTotalExpRateMultiplier()
    local baseRate = ExpRating[ExperienceRate.BASE] or 100
    local expRateTotal = baseRate + getCalendarBonus()

    for type, value in pairs(ExpRating) do
        if type ~= ExperienceRate.BASE and type ~= ExperienceRate.STAMINA_MULTIPLIER then
            expRateTotal = expRateTotal + (value or 0)
        end
    end

    local staminaMultiplier = ExpRating[ExperienceRate.STAMINA_MULTIPLIER] or 100
    expRateTotal = expRateTotal * staminaMultiplier / 100

    return expRateTotal / 100  -- Return as a decimal multiplier
end

-- Function to get just the base experience rate
function getBaseExpRate()
    return ExpRating[ExperienceRate.BASE] or 100
end

-- Arcs around the own character, drawn by UIArcProgressBar with the rules of HitpointsManaArcHud.qml and CreatureHUD.qml:
-- health on the left, mana on the right (split with the mana shield), harmony and serenity inside the chosen one.
-- The experience and skill arcs do not exist in the official client.

mapPanel = modules.game_interface.getMapPanel()
-- parent of the arcs and of the conditions list: hidden with the HUD of the own character
hudPanel = nil
optionPanel = nil

-- unscaled size of the official map window: 15 x 11 fields of 32 pixels
local MAP_WIDTH, MAP_HEIGHT = 480, 352
-- thickness in unscaled pixels and length as a part of the map height (OptionsPageHud.qml)
local ARC_SIZES = {
    small = { thickness = 6, length = 0.35 * 0.6 },
    default = { thickness = 10, length = 0.35 },
    large = { thickness = 16, length = 0.35 * 1.6 }
}
local MIN_OPACITY = 20
local MANA_COLOR, SHIELD_COLOR, HARMONY_COLOR = '#0000FF', '#9800C1', '#FF9854'
local EXPERIENCE_COLOR = '#ECFF57'
local HEALTH_COLORS = { { 92, '#00BC00' }, { 60, '#50A150' }, { 30, '#A1A100' }, { 8, '#BF0A0A' }, { 3, '#910F0F' } }
local SKILLS = {
    magic = { color = '#00FFCC' },
    fist = { id = 0, color = '#9900CC' },
    club = { id = 1, color = '#CC3399' },
    sword = { id = 2, color = '#FF7F00' },
    axe = { id = 3, color = '#696969' },
    distance = { id = 4, color = '#A62A2A' },
    shielding = { id = 5, color = '#663300' },
    fishing = { id = 6, color = '#FFFF33' }
}

local arcs = {}
local harmonyGroup = nil

-- stored inverted (true is off); off until the player chooses, as in the official client
isHealthCircle = not g_settings.getBoolean('healthcircle_hpcircle', true)
isManaCircle = not g_settings.getBoolean('healthcircle_mpcircle', true)
isExpCircle = g_settings.getBoolean('healthcircle_expcircle')
isSkillCircle = g_settings.getBoolean('healthcircle_skillcircle')
skillTypes = g_settings.getNode('healthcircle_skilltypes') or {}
skillsLoaded = false

local function getOption(key)
    return modules.client_options.getOption(key)
end

local function onLanguageChanged()
    ConditionsHUD.setupHudList()
end

function init()
    connect(g_app, { onLanguageChanged = onLanguageChanged })
    g_ui.importStyle("game_healthcircle.otui")
    hudPanel = g_ui.createWidget('HudPanel', mapPanel)
    for _, side in ipairs({ 'left', 'right', 'top', 'bottom' }) do
        arcs[side] = g_ui.createWidget('HudArc', hudPanel)
        arcs[side]:setId(side .. 'Arc')
        arcs[side]:setArcSide(side)
    end

    -- the opacity was stored by this module before it became an option
    if g_settings.exists('healthcircle_opacity') then
        local stored = g_settings.getNumber('healthcircle_opacity') * 100
        modules.client_options.setOption('playerHudArcOpacity', math.max(MIN_OPACITY, math.min(100, math.floor(stored + 0.5))))
        g_settings.remove('healthcircle_opacity')
    end

    StatusIconBar.init()
    addToOptionsModule()

    connect(LocalPlayer, arcEvents)
    connect(mapPanel, { onGeometryChange = refreshArcs })
    connect(g_game, { onGameStart = onGameStart, onGameEnd = refreshArcs })
    refreshHudShown()
end

function terminate()
    disconnect(g_app, { onLanguageChanged = onLanguageChanged })
    StatusIconBar.terminate()
    disconnect(LocalPlayer, arcEvents)
    disconnect(mapPanel, { onGeometryChange = refreshArcs })
    disconnect(g_game, { onGameStart = onGameStart, onGameEnd = refreshArcs })

    destroyOptionsModule()
    hudPanel:destroy()
    hudPanel = nil
    arcs = {}
    statsBarMenuLoaded = false
end

-- The arcs and the conditions are part of the HUD of the own character: they need its box and at least one of its parts
-- (FUN_140704f10). Called by the options of that HUD.
function refreshHudShown()
    if not hudPanel then
        return
    end

    hudPanel:setVisible(getOption('playerHudEnabled') and (getOption('playerShowName') or getOption('playerShowHealth') or
        getOption('displayMana') or getOption('displayHarmony') or getOption('playerShowMarks')))
    refreshArcs()
end

-------------------------------------------------
-- Arcs
-------------------------------------------------

local function ratio(value, max)
    return max > 0 and math.max(0, math.min(1, value / max)) or 0
end

local function healthColor(rate)
    local percent = math.floor(rate * 100)
    for _, entry in ipairs(HEALTH_COLORS) do
        if percent > entry[1] then
            return entry[2]
        end
    end
    return '#850C0C'
end

-- bars: list of { rate, color }, the first one outside; they share the thickness of the arc
local function setBars(arc, size, bars)
    arc:setArcSize(size.length, size.thickness / #bars)
    arc:setBarCount(#bars)
    for i, bar in ipairs(bars) do
        arc:setBar(i, bar[1], bar[2])
    end
end

local function refreshValues(player, size)
    local showHarmony = player:isMonk() and getOption('displayHarmony') and (isHealthCircle or isManaCircle)
    local onLeft = getOption('playerHudHarmonyLeft')
    local harmony = { player:getHarmony() / 5, HARMONY_COLOR }

    local health = ratio(player:getHealth(), player:getMaxHealth())
    local left = {}
    if isHealthCircle or not (showHarmony and onLeft) then
        table.insert(left, { health, healthColor(health) })
    end
    if showHarmony and onLeft then
        table.insert(left, harmony)
    end
    setBars(arcs.left, size, left)
    arcs.left:setDividedBar(showHarmony and onLeft and #left or 0)
    arcs.left:setSerene(showHarmony and onLeft, player:isSerene())
    arcs.left:setVisible(isHealthCircle or (showHarmony and onLeft))

    -- the mana shield takes the place of the harmony
    local right = { { ratio(player:getMana(), player:getMaxMana()), MANA_COLOR } }
    local shield = player:getManaShield()
    if shield > 0 then
        table.insert(right, { ratio(shield, math.max(shield, player:getMaxManaShield())), SHIELD_COLOR })
    elseif showHarmony and not onLeft then
        table.insert(right, harmony)
    end
    setBars(arcs.right, size, right)
    arcs.right:setDividedBar(showHarmony and not onLeft and shield <= 0 and 2 or 0)
    arcs.right:setSerene(showHarmony and not onLeft, player:isSerene())
    arcs.right:setVisible(isManaCircle)

    setBars(arcs.top, size, { { player:getLevelPercent() / 100, EXPERIENCE_COLOR } })
    arcs.top:setVisible(isExpCircle)

    local skill = SKILLS[skillTypes[player:getName()]] or SKILLS.magic
    local percent = skill.id and player:getSkillLevelPercent(skill.id) or player:getMagicLevelPercent()
    setBars(arcs.bottom, size, { { percent / 100, skill.color } })
    arcs.bottom:setVisible(isSkillCircle)
end

-- the part of the panel where the map is drawn (UIMap::updateMapSize)
local function getMapArea()
    local width, height = mapPanel:getWidth() - 2, mapPanel:getHeight() - 2
    local x, y = mapPanel:getX() + 1, mapPanel:getY() + 1
    if mapPanel:isKeepAspectRatioEnabled() then
        local dimension = mapPanel:getVisibleDimension()
        local scale = math.min(width / dimension.width, height / dimension.height)
        x = x + (width - dimension.width * scale) / 2
        y = y + (height - dimension.height * scale) / 2
        width, height = dimension.width * scale, dimension.height * scale
    end
    return x, y, width, height
end

-- redoes everything: the widgets only draw again what changed
function refreshArcs()
    if not hudPanel then
        return
    end

    local player = g_game.getLocalPlayer()
    if not g_game.isOnline() or not player then
        for _, arc in pairs(arcs) do
            arc:hide()
        end
        return
    end

    local mapX, mapY, mapWidth, mapHeight = getMapArea()
    local scale = mapHeight / MAP_HEIGHT
    local opacity = math.max(MIN_OPACITY, getOption('playerHudArcOpacity')) / 100
    local arcSize = ARC_SIZES[getOption('playerHudArcSize')] or ARC_SIZES.default
    local size = {
        length = math.max(60, math.ceil(arcSize.length * mapHeight)),
        thickness = math.ceil(arcSize.thickness * scale)
    }
    refreshValues(player, size)

    -- official anchor: the one of the name, plus 10. ASSUMED(15.40): creature moved by 8 pixels, as ours is drawn
    local centerX = mapX + mapWidth / 2 - 8 * scale
    local centerY = mapY + mapHeight / 2 - 14 * scale
    local distance = getOption('playerHudArcDistance') / 100
    local leftWidth, rightWidth = arcs.left:getWidth(), arcs.right:getWidth()
    local gap = math.max(0, MAP_WIDTH * scale - leftWidth - rightWidth) * distance
    local total = leftWidth + gap + rightWidth
    local left = centerX - total / 2

    -- the conditions stay beside the health arc and never leave the map: the arc gives them room
    StatusIconBar.setScale(scale, opacity)
    local conditionsWidth = StatusIconBar.getPanel() and StatusIconBar.getPanel():getWidth() or 0
    local margin = math.floor(6 * scale)
    local conditionsX = math.max(mapX, left - conditionsWidth - margin)
    StatusIconBar.setAnchor(math.floor(conditionsX), math.floor(centerY))

    local top = math.floor(centerY - size.length / 2)
    arcs.left:setX(math.floor(math.max(left, conditionsX + conditionsWidth + margin)))
    arcs.left:setY(top)
    arcs.right:setX(math.floor(math.min(left + total, mapX + mapWidth) - rightWidth))
    arcs.right:setY(top)

    -- above and below, far enough not to cross the other two
    local offset = math.max(gap / 2, size.length / 2 + size.thickness)
    arcs.top:setX(math.floor(centerX - size.length / 2))
    arcs.top:setY(math.floor(math.max(mapY, centerY - offset - arcs.top:getHeight())))
    arcs.bottom:setX(math.floor(centerX - size.length / 2))
    arcs.bottom:setY(math.floor(math.min(mapY + mapHeight - arcs.bottom:getHeight(), centerY + offset)))

    for _, arc in pairs(arcs) do
        arc:setOpacity(opacity)
    end
end

arcEvents = {}
for _, event in ipairs({ 'onHealthChange', 'onManaChange', 'onManaShieldChange', 'onSkillChange', 'onMagicLevelChange',
    'onLevelChange', 'onHarmonyChange', 'onSereneChange', 'onVocationChange' }) do
    arcEvents[event] = function() refreshArcs() end
end

function onGameStart()
    setPlayerValues()
    refreshArcs()
end

-------------------------------------------------
-- Controls
-------------------------------------------------

function setHealthCircle(value)
    isHealthCircle = toboolean(value)
    g_settings.set('healthcircle_hpcircle', not isHealthCircle)
    refreshArcStates()
    refreshArcs()
end

function setManaCircle(value)
    isManaCircle = toboolean(value)
    g_settings.set('healthcircle_mpcircle', not isManaCircle)
    refreshArcStates()
    refreshArcs()
end

function setExpCircle(value)
    isExpCircle = toboolean(value)
    g_settings.set('healthcircle_expcircle', isExpCircle)
    refreshArcStates()
    refreshArcs()
end

function setSkillCircle(value)
    isSkillCircle = toboolean(value)
    g_settings.set('healthcircle_skillcircle', isSkillCircle)
    refreshArcStates()
    refreshArcs()
end

local syncingArcs = false

-- "Show Arcs" is on while any arc is on. The sliders also rule the conditions, which stay beside the arcs
function refreshArcStates()
    if not optionPanel then
        return
    end

    local any = isHealthCircle or isManaCircle or isExpCircle or isSkillCircle
    syncingArcs = true
    optionPanel:recursiveGetChildById('showArcsCheckBox'):setChecked(any)
    syncingArcs = false
    for _, id in ipairs({ 'playerHudArcDistance', 'playerHudArcOpacity' }) do
        optionPanel:recursiveGetChildById(id):setEnabled(any or ConditionsHUD.settings.showInHud)
    end
    optionPanel:recursiveGetChildById('chooseSkillComboBox'):setEnabled(isSkillCircle)
end

function setShowArcs(value)
    if syncingArcs or not healthCheckBox then
        return
    end

    healthCheckBox:setChecked(value)
    manaCheckBox:setChecked(value)
    if not value then
        experienceCheckBox:setChecked(false)
        skillCheckBox:setChecked(false)
    end
end

local syncingStatusBars = false

function refreshStatusBarsState()
    if not optionPanel or not chooseStatsBarDimension then
        return
    end

    local option = chooseStatsBarDimension:getCurrentOption()
    local visible = option ~= nil and option.data ~= 'hide'
    syncingStatusBars = true
    optionPanel:recursiveGetChildById('showCustomStatusBarsCheckBox'):setChecked(visible)
    syncingStatusBars = false
end

function setShowCustomStatusBars(value)
    if syncingStatusBars or not chooseStatsBarDimension then
        return
    end
    local last = g_settings.getString('statsbar_last_dimension')
    chooseStatsBarDimension:setCurrentOptionByData(value and (last ~= '' and last or 'default') or 'hide')
end

function refreshSideStatusBarsState()
    if optionPanel then
        optionPanel:recursiveGetChildById('showStatusBarsCheckBox'):setChecked(modules.game_healthinfo.isStatusBarsShown())
    end
end

function setSkillType(skill)
    if not skillsLoaded then
        return
    end

    local char = g_game.getCharacterName()

    skillTypes[char] = skill
    refreshArcs()
    g_settings.setNode('healthcircle_skilltypes', skillTypes)
end

-------------------------------------------------
-- Option Settings--------------------------------
-------------------------------------------------

healthCheckBox = nil
manaCheckBox = nil
experienceCheckBox = nil
skillCheckBox = nil
chooseSkillComboBox = nil
chooseStatsBarDimension = nil
chooseStatsBarPlacement = nil

function refreshHarmonySide()
    if harmonyGroup then
        local id = getOption('playerHudHarmonyLeft') and 'harmonyOnHealthArc' or 'harmonyOnManaArc'
        harmonyGroup:selectWidget(optionPanel:recursiveGetChildById(id), true)
    end
end

function addToOptionsModule()
    -- the arcs and status bar settings live in Options > Interface > HUD
    optionPanel = modules.client_options.panels.interfaceHUD

    -- UI values
    healthCheckBox = optionPanel:recursiveGetChildById('healthCheckBox')
    manaCheckBox = optionPanel:recursiveGetChildById('manaCheckBox')
    experienceCheckBox = optionPanel:recursiveGetChildById('experienceCheckBox')
    skillCheckBox = optionPanel:recursiveGetChildById('skillCheckBox')
    chooseSkillComboBox = optionPanel:recursiveGetChildById('chooseSkillComboBox')
    chooseStatsBarDimension = optionPanel:recursiveGetChildById('chooseStatsBarDimension')
    chooseStatsBarPlacement = optionPanel:recursiveGetChildById('chooseStatsBarPlacement')

    -- ComboBox start values
    local arcSize = optionPanel:recursiveGetChildById('playerHudArcSize')
    arcSize:addOption(tr('Small Size'), 'small')
    arcSize:addOption(tr('Default Size'), 'default')
    arcSize:addOption(tr('Large Size'), 'large')
    arcSize:setCurrentOptionByData(getOption('playerHudArcSize'), true)
    arcSize.onOptionChange = function(_, _, data)
        modules.client_options.setOption('playerHudArcSize', data)
    end

    harmonyGroup = UIRadioGroup.create()
    harmonyGroup:addWidget(optionPanel:recursiveGetChildById('harmonyOnHealthArc'))
    harmonyGroup:addWidget(optionPanel:recursiveGetChildById('harmonyOnManaArc'))
    refreshHarmonySide()
    harmonyGroup.onSelectionChange = function(_, selected)
        modules.client_options.setOption('playerHudHarmonyLeft', selected:getId() == 'harmonyOnHealthArc')
    end

    chooseSkillComboBox:addOption(tr('Magic Level'), 'magic')
    chooseSkillComboBox:addOption(tr('Fist Fighting'), 'fist')
    chooseSkillComboBox:addOption(tr('Club Fighting'), 'club')
    chooseSkillComboBox:addOption(tr('Sword Fighting'), 'sword')
    chooseSkillComboBox:addOption(tr('Axe Fighting'), 'axe')
    chooseSkillComboBox:addOption(tr('Distance Fighting'), 'distance')
    chooseSkillComboBox:addOption(tr('Shielding'), 'shielding')
    chooseSkillComboBox:addOption(tr('Fishing'), 'fishing')

    chooseStatsBarPlacement:addOption(tr('Top'), 'top')
    chooseStatsBarPlacement:addOption(tr('Bottom'), 'bottom')
    chooseStatsBarPlacement:addOption(tr('Left'), 'left')
    chooseStatsBarPlacement:addOption(tr('Right'), 'right')

    chooseStatsBarDimension:addOption(tr('Hide'), 'hide')
    chooseStatsBarDimension:addOption(tr('Compact'), 'compact')
    chooseStatsBarDimension:addOption(tr('Default'), 'default')
    chooseStatsBarDimension:addOption(tr('Large'), 'large')
    chooseStatsBarDimension:addOption(tr('Parallel'), 'parallel')

    statsBarMenuLoaded = true

    -- fall back to the same defaults as the stats bar itself, otherwise an
    -- empty/unknown setting would silently select the first option ('hide')
    local storedDimension = g_settings.getString('statsbar_dimension')
    local storedPlacement = g_settings.getString('statsbar_placement')
    chooseStatsBarDimension:setCurrentOptionByData(storedDimension ~= "" and storedDimension or 'default', true)
    chooseStatsBarPlacement:setCurrentOptionByData(storedPlacement ~= "" and storedPlacement or 'top', true)

    -- Set values
    healthCheckBox:setChecked(isHealthCircle)
    manaCheckBox:setChecked(isManaCircle)
    experienceCheckBox:setChecked(isExpCircle)
    skillCheckBox:setChecked(isSkillCircle)
    refreshArcStates()
    refreshStatusBarsState()
    optionPanel:recursiveGetChildById('showStatusBarsCheckBox'):setChecked(modules.game_healthinfo.isStatusBarsShown())

    -- Prevent skill overwritten before initialize
    skillsLoaded = true
end

function updateStatsBar()
    if not statsBarMenuLoaded then
        return
    end

    local dimensionOption = chooseStatsBarDimension:getCurrentOption()
    local placementOption = chooseStatsBarPlacement:getCurrentOption()
    -- a selection can be empty while the stored stats bar state is still unknown,
    -- there is nothing to apply in that case
    if not dimensionOption or not placementOption then
        return
    end

    modules.game_interface.updateStatsBar(dimensionOption.data, placementOption.data)
    refreshStatusBarsState()
end

function setPlayerValues()
    local skillType = skillTypes[g_game.getCharacterName()]
    if not skillType then
        skillType = 'magic'
    end
    chooseSkillComboBox:setCurrentOptionByData(skillType, true)
end

function setStatsBarOption(dimension, placement)
    if not chooseStatsBarDimension or not chooseStatsBarPlacement then
        return
    end
    chooseStatsBarDimension:setCurrentOptionByData(dimension, true)
    chooseStatsBarPlacement:setCurrentOptionByData(placement, true)
    refreshStatusBarsState()
end

-- "Reset": every option of the page goes back to the official default
function resetHudPage()
    modules.client_options.resetOptions({ 'playerHudEnabled', 'playerHudShowBars', 'playerShowName', 'playerShowHealth',
        'displayMana', 'displayHarmony', 'playerHudHarmonyLeft', 'playerShowMarks', 'creatureHudEnabled', 'displayNames',
        'displayHealth', 'creatureShowMarks', 'creatureShowNpcIcon', 'playerHudArcSize', 'playerHudArcDistance',
        'playerHudArcOpacity' })
    optionPanel:recursiveGetChildById('showArcsCheckBox'):setChecked(false)
    chooseSkillComboBox:setCurrentOptionByData('magic')
    ConditionsHUD.reset()
    chooseStatsBarPlacement:setCurrentOptionByData('top')
    chooseStatsBarDimension:setCurrentOptionByData('default')
    optionPanel:recursiveGetChildById('showStatusBarsCheckBox'):setChecked(false)
end

function destroyOptionsModule()
    harmonyGroup:destroy()
    harmonyGroup = nil
    healthCheckBox = nil
    manaCheckBox = nil
    experienceCheckBox = nil
    skillCheckBox = nil
    chooseSkillComboBox = nil
    chooseStatsBarDimension = nil
    chooseStatsBarPlacement = nil

    optionPanel = nil
end

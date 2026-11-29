-- Status bars on the left / right of the game window.
--
-- The official client draws the same layout as the top bar turned to a side:
-- "u" runs along the bar, from the bottom up, and "cross" runs from the outer
-- edge of the window to the map. Elements are placed with absolute positions
-- and rotated one by one (UIWidget:setRotation only changes the drawing).

VerticalStatsBar = {}

local ARROWS_WIDTH = 8 -- the side panel arrows stay on the outer edge
local BOTTOM_MARGIN = 15
local TOP_MARGIN = 7
local HEALTH_CROSS = 4
local SKILL_BAR_THICKNESS = 5
local XP_BOOST_LENGTH = 76
local XP_BOOST_THICKNESS = 14
-- offsets of a line along the bar, same as in the horizontal widget
local VALUE_U, VALUE_LENGTH = 7, 30
local ICON_U, ICON_SIZE = 43, 9
local BAR_U = 57
local COMPACT_BAR_U = 14
local COLUMN_GAP = 3
local HALF_GAP = 3
local MARKER_LENGTH, MARKER_THICKNESS = 7, 11
local ROOT_NAMES = { left = 'gameLeftStatsBarPanel', right = 'gameRightStatsBarPanel' }

local bars = {}

local function placeAt(widget, x, y, width, height)
    widget:breakAnchors()
    widget:addAnchor(AnchorTop, 'parent', AnchorTop)
    widget:addAnchor(AnchorLeft, 'parent', AnchorLeft)
    widget:setSize({ width = width, height = height })
    widget:setMarginLeft(x)
    widget:setMarginTop(y)
end

-- places a widget that is drawn turned by 90 degrees: it occupies the column
-- (x, y, thickness, length) on screen
local function placeTurned(widget, x, y, thickness, length, angle)
    if (length - thickness) % 2 ~= 0 then
        length = length - 1
    end
    placeAt(widget, x + math.floor((thickness - length) / 2), y + math.floor((length - thickness) / 2),
        length, thickness)
    widget:setRotation(angle)
end

local function screenX(bar, cross, thickness)
    if bar.side == 'left' then
        return ARROWS_WIDTH + cross
    end
    return bar.root:getWidth() - ARROWS_WIDTH - cross - thickness
end

local function screenY(bar, u, length)
    return bar.root:getHeight() - BOTTOM_MARGIN - u - length
end

local function totalLength(bar)
    return bar.root:getHeight() - BOTTOM_MARGIN - TOP_MARGIN
end

local function textAngle(bar)
    return bar.side == 'left' and -90 or 90
end

local function newWidget(bar, style)
    local widget = g_ui.createWidget(style, bar.content)
    widget:setPhantom(true)
    return widget
end

local function addStatsBar(bar, style, statsType, statsSize, cross, thickness, u, length)
    local widget = newWidget(bar, style)
    widget.statsType = statsType
    widget.statsSize = statsSize
    widget.statsOrientation = 'horizontal'
    widget.showText = false
    -- always turned to the left so that the bar fills from the bottom up
    placeTurned(widget, screenX(bar, cross, thickness), screenY(bar, u, length), thickness, length, -90)
    widget.text:hide()
    return widget
end

local function addLabel(bar, cross, thickness, u, length, font)
    local label = newWidget(bar, 'Label')
    if font and font ~= '' then
        label:setFont(font)
    end
    label:setTextAlign(AlignCenter)
    label:setColor('#c0c0c0')
    placeTurned(label, screenX(bar, cross, thickness), screenY(bar, u, length), thickness, length, textAngle(bar))
    return label
end

local function addMarkers(bar, cross, u, length)
    local image = bar.side == 'left' and '/images/bars/marker_left' or '/images/bars/marker_right'
    local x = screenX(bar, cross, MARKER_THICKNESS)
    for _, fraction in ipairs({ 0.25, 0.5, 0.75 }) do
        local marker = newWidget(bar, 'UIWidget')
        marker:setImageSource(image)
        local markerU = u + math.floor((length - 2) * fraction) - math.floor(MARKER_LENGTH / 2)
        placeAt(marker, x, screenY(bar, markerU, MARKER_LENGTH), MARKER_THICKNESS, MARKER_LENGTH)
    end
end

local function addBackground(bar)
    local back = newWidget(bar, 'UIWidget')
    back:setImageSource('/images/ui/background')
    back:setImageRepeated(true)
    back:fill('parent')

    -- the frame: a dark line towards the map
    local line = newWidget(bar, 'UIWidget')
    line:setBackgroundColor('#00000059')
    local width = bar.root:getWidth()
    placeAt(line, bar.side == 'left' and width - 2 or 0, 0, 2, bar.root:getHeight())
end

-- health and mana, and where the conditions box goes
local function addMainBars(bar, dimension, height)
    local u = totalLength(bar)
    local thickness = dimension == 'large' and 27 or 14
    local size = dimension == 'large' and 'large' or 'small'
    local font

    local function pair(cross, from, length, kind)
        local widget = addStatsBar(bar, 'StatsBarUp', kind, size, cross, thickness, from, length)
        font = widget.text:getFont()
        local label = addLabel(bar, cross, thickness, from, length, font)
        label:setColor(widget.text:getColor())
        return { bar = widget, label = label }
    end

    local group = { cross = HEALTH_CROSS, boxThickness = 13, boxLength = 103, button = 13, gap = 5 }
    if dimension == 'large' then
        group = { cross = HEALTH_CROSS, boxThickness = 27, boxLength = 52, button = 28, gap = 5 }
    elseif dimension ~= 'compact' then
        group = { cross = height - 17, boxThickness = 13, boxLength = 106, button = 13, gap = 2 }
    end
    group.length = group.boxLength
    if g_game.getFeature(GameProficiency) then
        group.length = group.boxLength + group.gap + group.button
    end
    group.u = math.floor((u - group.length) / 2)

    if dimension == 'parallel' then
        bar.mana = pair(HEALTH_CROSS + 16, 0, u, 'mana')
        bar.health = pair(HEALTH_CROSS, 0, u, 'health')
    elseif dimension == 'default' then
        local half = math.floor((u - HALF_GAP) / 2)
        bar.mana = pair(HEALTH_CROSS, 0, half, 'mana')
        bar.health = pair(HEALTH_CROSS, half + HALF_GAP, u - half - HALF_GAP, 'health')
    else
        local below = group.u - 5
        local above = group.u + group.length + 5
        bar.mana = pair(HEALTH_CROSS, 0, below, 'mana')
        bar.health = pair(HEALTH_CROSS, above, u - above, 'health')
    end

    return group
end

local function addConditionsBox(bar, dimension, group)
    local boxU = group.u + group.length - group.boxLength
    local x = screenX(bar, group.cross, group.boxThickness)
    local y = screenY(bar, boxU, group.boxLength)
    if dimension == 'large' then
        bar.icons:setImageSource('/images/ui/containerslot')
        bar.icons:setImageBorder(3)
    else
        bar.icons:setImageSource('/images/game/topbar/inventory-states-bar-vertical')
        bar.icons:setImageBorder(2)
    end
    placeAt(bar.icons, x, y, group.boxThickness, group.boxLength)
    bar.icons:raise()

    if g_game.getFeature(GameProficiency) then
        local button = g_ui.createWidget('UIButton', bar.content)
        button:setImageSource('/images/game/topbar/proficiency-button')
        button:setImageClip({ x = 0, y = 0, width = 13, height = 13 })
        button:setTooltip(tr('Open Weapon Proficiency'))
        button.onClick = function()
            if modules.game_proficiency and modules.game_proficiency.toggle then
                modules.game_proficiency.toggle()
            end
        end
        local inset = math.floor((group.button - 13) / 2)
        placeAt(button, screenX(bar, group.cross + inset, 13), screenY(bar, group.u + inset, 13), 13, 13)
    end
end

local function addXpBoost(bar, cross)
    local u = totalLength(bar) - XP_BOOST_LENGTH
    local image = '/images/game/topbar/button-storexp-noborder-' .. bar.side
    local button = g_ui.createWidget('UIButton', bar.content)
    button:setImageSource(image .. '-idle')
    button.onMousePress = function()
        button:setImageSource(image .. '-pressed')
        return false
    end
    button.onMouseRelease = function()
        button:setImageSource(image .. '-idle')
        return false
    end
    button.onClick = function()
        if modules.game_store and modules.game_store.toggle then
            modules.game_store.toggle()
            g_game.sendRequestStorePremiumBoost()
        end
    end
    placeAt(button, screenX(bar, cross, XP_BOOST_THICKNESS), screenY(bar, u, XP_BOOST_LENGTH), XP_BOOST_THICKNESS,
        XP_BOOST_LENGTH)
end

local function addLine(bar, dimension, entry, cross)
    local tuple = entry.tuple
    local total = totalLength(bar)
    local half = math.floor(total / 2)
    local from, to = 0, total
    if entry.column == 1 then
        to = half - COLUMN_GAP
    elseif entry.column == 2 then
        from = half + COLUMN_GAP
    end

    local compact = dimension == 'compact'
    local barFrom = from + (compact and COMPACT_BAR_U or BAR_U)
    local barTo = to
    if tuple.key == 'experience' then
        barTo = to - XP_BOOST_LENGTH - 5
        addXpBoost(bar, cross - 5)
    end

    local line = { tuple = tuple }
    local textCross = cross + math.floor(SKILL_BAR_THICKNESS / 2) - 6
    if not compact then
        line.value = addLabel(bar, textCross, 14, from + VALUE_U, VALUE_LENGTH, 'Verdana Bold-11px')
        -- the number sits next to the icon, which is above it
        line.value:setTextAlign(bar.side == 'left' and AlignRightCenter or AlignLeftCenter)
    end

    local icon = g_ui.createWidget('UIWidget', bar.content)
    icon:setImageSource(tuple.icon)
    icon:setTooltip(tr(tuple.name))
    local iconU = from + (compact and 0 or ICON_U)
    placeAt(icon, screenX(bar, cross - 2, ICON_SIZE), screenY(bar, iconU, ICON_SIZE), ICON_SIZE, ICON_SIZE)
    icon:setRotation(textAngle(bar))

    local length = barTo - barFrom
    local kind = tuple.key == 'experience' and 'experience' or 'skill'
    local widget = addStatsBar(bar, 'StatsBarUpTransparent', kind, 'tiny', cross, SKILL_BAR_THICKNESS, barFrom,
        length)
    widget.statsGradeColor = '#070707ff'
    widget.statsGrade = nil
    widget:reloadBorder()
    line.bar = widget
    addMarkers(bar, cross, barFrom, length)

    table.insert(bar.lines, line)
end

local function build(bar)
    local player = g_game.getLocalPlayer()
    if not player or not bar.dimension then
        return
    end

    bar.content:destroyChildren()
    bar.lines = {}

    local entries, lineCount = StatsBar.getLineEntries()
    local height, metrics = StatsBar.getBarThickness(bar.dimension, lineCount)
    local width = height + ARROWS_WIDTH
    bar.root:setWidth(width)
    bar.root:updateParentLayout()

    -- the root only gets its final rect on the next layout pass
    if bar.root:getWidth() ~= width or bar.root:getHeight() < 100 then
        return
    end

    addBackground(bar)
    local group = addMainBars(bar, bar.dimension, height)

    local baseCross = metrics.skillsTop + 7
    for _, entry in ipairs(entries) do
        addLine(bar, bar.dimension, entry, baseCross + StatsBar.getLineOffset(entry.line))
    end
    addConditionsBox(bar, bar.dimension, group)

    VerticalStatsBar.update()
end

function VerticalStatsBar.update()
    local player = g_game.getLocalPlayer()
    if not player then
        return
    end

    for _, bar in pairs(bars) do
        if bar.dimension and bar.health then
            local health, maxHealth = player:getHealth(), player:getMaxHealth()
            bar.health.bar:setValue(health, maxHealth)
            bar.health.label:setText(health .. '/' .. maxHealth)

            local mana, maxMana = player:getMana(), player:getMaxMana()
            bar.mana.bar:setValue(mana, maxMana)
            local manaText = mana .. '/' .. maxMana
            local shield = player.getManaShield and player:getManaShield() or 0
            local maxShield = player.getMaxManaShield and player:getMaxManaShield() or 0
            local warrior = player:isKnight() or player:isPaladin() or
                (player:isMonk() and g_game.getFeature(GameVocationMonk))
            if shield > 0 and maxShield > 0 and not warrior then
                manaText = string.format('%s (%d/%d)', manaText, shield, maxShield)
            end
            bar.mana.label:setText(manaText)

            for _, line in ipairs(bar.lines) do
                local value, color, percent = StatsBar.getSkillState(line.tuple, player)
                line.bar:setValue(percent, 100)
                if line.value then
                    line.value:setText(value)
                    line.value:setColor(color)
                end
            end
        end
    end
end

local function anchorActionPanel(side, shown)
    local interface = modules.game_interface
    if side == 'left' then
        interface.getLeftActionPanel():addAnchor(AnchorLeft,
            shown and 'gameLeftStatsBarPanel' or 'gameLeftExtraPanel', AnchorRight)
    else
        interface.getRightActionPanel():addAnchor(AnchorRight,
            shown and 'gameRightStatsBarPanel' or 'gameRightExtraPanel', AnchorLeft)
    end
end

function VerticalStatsBar.show(side, dimension)
    local bar = bars[side]
    if not bar then
        return
    end
    bar.dimension = dimension
    bar.root:show()
    anchorActionPanel(side, true)
    build(bar)
    -- the height of the root may not be known yet right after the login
    addEvent(function()
        if bar.dimension and #bar.content:getChildren() == 0 then
            build(bar)
        end
    end)
end

function VerticalStatsBar.hideAll()
    for side, bar in pairs(bars) do
        if bar.dimension then
            bar.dimension = nil
            bar.health = nil
            bar.mana = nil
            bar.content:destroyChildren()
            bar.root:setWidth(0)
            bar.root:hide()
            anchorActionPanel(side, false)
        end
    end
end

function VerticalStatsBar.getIconsPanels()
    local panels = {}
    for _, bar in pairs(bars) do
        table.insert(panels, bar.icons)
    end
    return panels
end

function VerticalStatsBar.init(rootPanel, onMousePress)
    for side, name in pairs(ROOT_NAMES) do
        local root = rootPanel:getChildById(name)
        if root then
            local content = g_ui.createWidget('UIWidget', root)
            content:setId('content')
            content:setPhantom(true)
            content:fill('parent')

            -- kept while the bar is rebuilt, so that no condition icon is lost
            local icons = g_ui.createWidget('VerticalStatsBarIcons', root)

            local bar = { side = side, root = root, content = content, icons = icons, lines = {} }
            bars[side] = bar

            root.onMousePress = onMousePress
            root.onGeometryChange = function(_, newRect, oldRect)
                if bar.dimension and newRect.height ~= oldRect.height then
                    addEvent(function() build(bar) end)
                end
            end
        end
    end
end

function VerticalStatsBar.terminate()
    VerticalStatsBar.hideAll()
    bars = {}
end

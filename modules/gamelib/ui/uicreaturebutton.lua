-- @docclass
-- Row of the Battle List (TibiaBattleListEntry, data/styles/components/battlelistentry.otui), as the official
-- BattleListEntry.qml.
UICreatureButton = extends(UIWidget, 'UICreatureButton')

-- colours of the frames around the outfit (and of the square on the map): battlelist_lenshelp says red attacked,
-- green followed, white hovered. Tones of client.exe 15.40 (FUN_1405b2530): lighter while the mouse is over
local CreatureButtonColors = {
    onIdle = { notHovered = '#C0C0C0', hovered = '#FFFFFF' },
    onTargeted = { notHovered = '#FF0000', hovered = '#FF8080' },
    onFollowed = { notHovered = '#00FF00', hovered = '#80FF80' }
}

-- name: #F7F7F7 hovered (isTemporarySelected), #C0C0C0 in the viewport, #808080 outside
local NAME_HOVERED, NAME_IN_VIEW, NAME_OUT_OF_VIEW = '#F7F7F7', '#C0C0C0', '#808080'

-- life bar: the bands of TibiaStyle.qml (<4, <10, <30, <60, <95 and the rest). ASSUMED(15.40): the colours
-- (GetColorForHealthPercent is C++); the tones the OTClient already used
local LifeBarColors = {
    { below = 4, color = '#850C0C' },
    { below = 10, color = '#910F0F' },
    { below = 30, color = '#BF0A0A' },
    { below = 60, color = '#A1A100' },
    { below = 95, color = '#50A150' },
    { below = math.huge, color = '#00BC00' }
}

-- ASSUMED(15.40): "in the viewport" as the visible map area of the client (8 x 6 squares around the player, same floor)
local VIEW_RANGE_X, VIEW_RANGE_Y = 8, 6

function UICreatureButton.create()
    local button = UICreatureButton.internalCreate()
    button:setFocusable(false)
    button.creature = nil
    button.isHovered = false
    button.isTarget = false
    button.isFollowed = false
    button.fullName = ''
    return button
end

function UICreatureButton.getCreatureButtonColors()
    return CreatureButtonColors
end

function UICreatureButton.getLifeBarColor(percent)
    for _, band in ipairs(LifeBarColors) do
        if percent < band.below then
            return band.color
        end
    end
    return LifeBarColors[#LifeBarColors].color
end

function UICreatureButton:setCreature(creature)
    self.creature = creature
end

function UICreatureButton:getCreature()
    return self.creature
end

function UICreatureButton:getCreatureId()
    return self.creature:getId()
end

function UICreatureButton:getCreatureWidget()
    return self.box and self.box.creature or self:recursiveGetChildById('creature')
end

-- the name is cut by the width; the whole name goes to the tooltip only when it was cut
function UICreatureButton:setName(name)
    self.fullName = name or ''
    elideLabelText(self.label, self.fullName)
    if self.label:getText() ~= self.fullName then
        self:setTooltip(self.fullName)
    else
        self:removeTooltip()
    end
    self:refreshNameGlow()
end

-- BattleListEntry.qml: the name of a fiendish monster, of an Echo Warden and of the creatures it empowers glows
-- (Creature:getNameGlow). The glow is the name drawn around itself in that colour, behind the label
local GLOW_OFFSETS = { { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 }, { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } }

-- color: nil takes the glow off
function UICreatureButton:setNameGlow(color)
    if color == self.nameGlowColor then
        return
    end
    self.nameGlowColor = color
    if self.nameGlow and color then
        for _, copy in ipairs(self.nameGlow) do
            copy:setColor(color)
        end
        return
    end
    if not color then
        for _, copy in ipairs(self.nameGlow) do
            copy:destroy()
        end
        self.nameGlow = nil
        return
    end
    self.nameGlow = {}
    for i, offset in ipairs(GLOW_OFFSETS) do
        local copy = g_ui.createWidget('TibiaBattleListNameGlow', self)
        copy:setMarginLeft(self.label:getMarginLeft() + offset[1])
        copy:setMarginRight(self.label:getMarginRight() - offset[1])
        copy:setMarginTop(self.label:getMarginTop() + offset[2])
        copy:setColor(color)
        copy:setOpacity(i <= 4 and 0.6 or 0.3)
        self:moveChildToIndex(copy, 1)
        self.nameGlow[i] = copy
    end
    self:refreshNameGlow()
end

function UICreatureButton:refreshNameGlow()
    for _, copy in ipairs(self.nameGlow or {}) do
        copy:setText(self.label:getText())
    end
end

function UICreatureButton:setup(creature, onlyOutfit)
    self.creature = creature
    local creatureWidget = self:getCreatureWidget()
    if onlyOutfit == true then
        creatureWidget:setOutfit(creature:getOutfit())
    else
        creatureWidget:setCreature(creature)
    end
    self:setId('CreatureButton_' .. creature:getName():gsub('%s', '_'))
    self:setName(creature:getName())
    self:setLifeBarPercent(creature:getHealthPercent())
    self:updateSkull(creature:getSkull())
    self:updateShield(creature:getShield())
    self:updateEmblem(creature:getEmblem())
    self:updateIcons(creature:getIcons())
    self:update()
end

function UICreatureButton:isInViewport()
    local player = g_game.getLocalPlayer()
    local from = player and player:getPosition()
    local to = self.creature and self.creature:getPosition()
    if not from or not to then
        return false
    end
    return from.z == to.z and math.abs(from.x - to.x) <= VIEW_RANGE_X and math.abs(from.y - to.y) <= VIEW_RANGE_Y
end

function UICreatureButton:refreshNameColor()
    if self.isHovered then
        self.label:setColor(NAME_HOVERED)
    else
        self.label:setColor(self:isInViewport() and NAME_IN_VIEW or NAME_OUT_OF_VIEW)
    end
end

-- The target frame is a single one: attacked, or followed, or only hovered (FUN_1405b2530). The list keeps it while
-- "Mark Target Visually" has the frame or the highlight (FUN_1406952f0); the map needs the frame.
function UICreatureButton:getTargetColor()
    if not g_game.isShowTargetFrame() and not g_game.isShowTargetHighlight() then
        return nil
    end
    local tone = self.isHovered and 'hovered' or 'notHovered'
    if self.isTarget then
        return CreatureButtonColors.onTargeted[tone]
    elseif self.isFollowed then
        return CreatureButtonColors.onFollowed[tone]
    elseif self.isHovered then
        return CreatureButtonColors.onIdle.hovered
    end
    return nil
end

-- frames outer to inner, one inside the other (FUN_1405cd650): target, PvP, combat. The last two are the ones of the
-- creature on the map, and follow the same options
function UICreatureButton:getFrameColors()
    local colors = { self:getTargetColor() }
    local creature = self.creature
    if creature and creature:hasPvpFrame() and g_game.isShowPvpFrames() then
        colors[#colors + 1] = colortostring(creature:getPvpFrameColor())
    end
    if creature and creature:isTimedSquareVisible() and g_game.isShowCombatFrames() then
        colors[#colors + 1] = colortostring(creature:getTimedSquareColor())
    end
    return colors
end

-- the PvP and the combat frames change without an event: the list calls this often, and only a change draws again
function UICreatureButton:refreshFrames()
    if self.creature and table.concat(self:getFrameColors(), ' ') ~= self.frameColors then
        self:update()
    end
end

function UICreatureButton:update()
    local colors = self:getFrameColors()
    self.frameColors = table.concat(colors, ' ')
    for index = 1, 3 do
        local frame = self.box['frame' .. index]
        if colors[index] then
            frame:setBorderWidth(1)
            frame:setBorderColor(colors[index])
        else
            frame:setBorderWidth(0)
        end
    end
    if self.creature then
        local targetColor = self:getTargetColor()
        if targetColor then
            self.creature:showStaticSquare(targetColor)
        else
            self.creature:hideStaticSquare()
        end
    end
    self:refreshNameColor()
end

local function setStatusIcon(widget, image)
    widget:setVisible(image ~= nil)
    if image then
        widget:setImageSource(image)
    end
end

function UICreatureButton:updateSkull(skullId)
    if not self.creature then
        return
    end
    skullId = skullId or self.creature:getSkull()
    setStatusIcon(self.statusIcons.skull, skullId ~= SkullNone and getSkullImagePath(skullId) or nil)
end

-- the party shield also shows in the battle list (official statusIcons)
function UICreatureButton:updateShield(shieldId)
    if not self.creature then
        return
    end
    shieldId = shieldId or self.creature:getShield()
    local image = shieldId ~= ShieldNone and getShieldImagePathAndBlink(shieldId) or nil
    setStatusIcon(self.statusIcons.shield, image)
end

function UICreatureButton:updateEmblem(emblemId)
    if not self.creature then
        return
    end
    emblemId = emblemId or self.creature:getEmblem()
    setStatusIcon(self.statusIcons.emblem, emblemId ~= EmblemNone and getEmblemImagePath(emblemId) or nil)
end

function UICreatureButton:setLifeBarPercent(percent)
    self.healthPercent = percent
    self:refreshBars()
end

-- Party List: mana bar (nil hides it). Colour "blue" (#0000FF): default of BattleListEntry.qml l.23, which
-- battlelist.qml l.282-283 never binds; grey3 (#707070) out of the shared XP range (l.171).
local MANA_COLOR, OUT_OF_RANGE_COLOR = '#0000FF', '#707070'

function UICreatureButton:setManaPercent(percent)
    if not self.manaBar then
        return
    end
    self.manaPercent = percent
    self.manaBar:setVisible(percent ~= nil)
    if percent then
        self:refreshBars()
    end
end

-- Party List: outside the shared XP distance both bars are full in grey3 #707070
function UICreatureButton:setOutOfRange(outOfRange)
    self.outOfRange = outOfRange and true or false
    self:refreshBars()
end

function UICreatureButton:isOutOfRange()
    return self.outOfRange == true
end

function UICreatureButton:refreshBars()
    if self.outOfRange then
        self.lifeBar:setPercent(100)
        self.lifeBar:setFillColor(OUT_OF_RANGE_COLOR)
        if self.manaBar then
            self.manaBar:setPercent(100)
            self.manaBar:setFillColor(OUT_OF_RANGE_COLOR)
        end
        return
    end
    local health = self.healthPercent or 100
    self.lifeBar:setPercent(health)
    self.lifeBar:setFillColor(UICreatureButton.getLifeBarColor(health))
    if self.manaBar and self.manaPercent then
        self.manaBar:setPercent(self.manaPercent)
        self.manaBar:setFillColor(MANA_COLOR)
    end
end

function UICreatureButton:updateIcons(icons)
    if not self.creature or not self.creature:isMonster() then
        return
    end
    -- the three slots are always redrawn: an icon the server removed must go away
    for index = 1, 3 do
        local widget = self.statusIcons['iconsMonsterSlot' .. index]
        local iconData = icons and icons[index] -- { icon, category, count }
        widget:setVisible(iconData ~= nil)
        if iconData then
            widget:setImageSource(getIconsImagePath(iconData[2]))
            widget:setImageClip(torect((iconData[1] - 1) * 11 .. ' 0 11 11'))
        end
    end
    local glow = self.creature:getNameGlow()
    self:setNameGlow(glow and glow.color or nil)
end

-- the label narrows when status icons appear: cut the name again with the new width
function UICreatureButton:onSetup()
    self.label.onGeometryChange = function()
        if self.fullName ~= '' then
            self:setName(self.fullName)
        end
    end
end

function UICreatureButton:resetState()
    self.isHovered = false
    self.isTarget = false
    self.isFollowed = false
    self.frameColors = nil
    if self.creature then
        self.creature:hideStaticSquare()
    end
    for index = 1, 3 do
        self.box['frame' .. index]:setBorderWidth(0)
    end
    self.label:setColor(NAME_IN_VIEW)
    for _, icon in ipairs(self.statusIcons:getChildren()) do
        icon:setVisible(false)
    end
end

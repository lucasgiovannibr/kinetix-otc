-- @docclass
-- TibiaCreatureTrackerRow (data/styles/components/trackercreaturerow.otui): one creature of the Bestiary or Bosstiary
-- Tracker, as the delegate of the official CreatureTrackerWidget.qml. The screen sets onLeftClick(row) (open the
-- entry) and onRightClick(row, mousePos) (context menu).
UICreatureTrackerRow = extends(UIWidget, 'UICreatureTrackerRow')

-- visible size of each outfit, measured once and shared by every row
local creatureSizes = {}

function UICreatureTrackerRow.create()
    local row = UICreatureTrackerRow.internalCreate()
    row.displayName = ''
    return row
end

-- the widget shows a 64px canvas: a 32px creature needs a widget twice the 16px icon box
function UICreatureTrackerRow:applyCreatureSize(size)
    local box = math.floor(16 * 64 / math.max(32, math.min(size, 64)))
    self.creature:setSize({ width = box, height = box })
    self.creature:setMarginLeft(8 - math.floor(box / 2))
    self.creature:setMarginTop(8 - math.floor(box / 2))
end

function UICreatureTrackerRow:fitCreature(outfit, tries)
    local key = outfit.type or 0
    if creatureSizes[key] then
        self:applyCreatureSize(creatureSizes[key])
        return
    end
    self:applyCreatureSize(32)
    -- measure only after the creature was drawn, so its texture is loaded: asked earlier, getExactSize() starts an
    -- asynchronous load and answers 32 for every creature. A separate Creature is measured (the answer is cached)
    scheduleEvent(function()
        if self:isDestroyed() then
            return
        end
        if not self:isVisible() then
            if (tries or 0) < 20 then
                self:fitCreature(outfit, (tries or 0) + 1)
            end
            return
        end
        local probe = Creature.create()
        probe:setOutfit(outfit)
        creatureSizes[key] = probe:getExactSize()
        self:applyCreatureSize(creatureSizes[key])
    end, 200)
end

function UICreatureTrackerRow:setCreature(raceId, name, outfit)
    self.raceId = raceId
    self.displayName = tostring(name or '')
    elideLabelText(self.name, self.displayName)
    if outfit then
        self.creature:setOutfit(outfit)
        self:fitCreature(outfit)
    end
end

function UICreatureTrackerRow:getDisplayName()
    return self.displayName
end

function UICreatureTrackerRow:setKills(kills, first, second, third)
    self.progress:setKills(kills, first, second, third)
end

-- Bosstiary mode: icon-cooldown-running (or -finished when it is over) with the end of the cooldown as tooltip;
-- nil hides it (official creatureHasCooldown)
function UICreatureTrackerRow:setCooldown(text, finished)
    local shown = text ~= nil
    self.cooldown:setVisible(shown)
    self.name:setMarginRight(shown and 20 or 5)
    if shown then
        self.cooldown:setImageSource(finished and '/images/icons/icon-cooldown-finished' or
            '/images/icons/icon-cooldown-running')
        self.cooldown:setTooltip(text)
    end
    elideLabelText(self.name, self.displayName)
end

-- hand cursor over the whole row (official MouseArea cursorShape)
function UICreatureTrackerRow:setHandCursor(hovered)
    if hovered and not self.handCursor then
        g_mouse.pushCursor('pointerbutton')
        self.handCursor = true
    elseif not hovered and self.handCursor then
        g_mouse.popCursor('pointerbutton')
        self.handCursor = false
    end
end

function UICreatureTrackerRow:onHoverChange(hovered)
    self:setHandCursor(hovered)
end

function UICreatureTrackerRow:onMouseRelease(mousePos, mouseButton)
    if not self:containsPoint(mousePos) then
        return false
    end
    if mouseButton == MouseLeftButton then
        return signalcall(self.onLeftClick, self) and true or false
    elseif mouseButton == MouseRightButton then
        return signalcall(self.onRightClick, self, mousePos) and true or false
    end
    return false
end

function UICreatureTrackerRow:onGeometryChange()
    if self.displayName ~= '' then
        elideLabelText(self.name, self.displayName)
    end
end

-- the list is rebuilt on every kill: do not leave the hand behind
function UICreatureTrackerRow:onDestroy()
    self:setHandCursor(false)
end

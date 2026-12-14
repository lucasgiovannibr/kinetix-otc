-- @docclass
-- TibiaTrackerRow (data/styles/components/trackerrow.otui): one row of a sidebar tracker, as the row of the official
-- KillTrackerWidget.qml: creature (or a placeholder image), small icon, name cut with "..." and a slim progress bar.
UITrackerRow = extends(UIWidget, 'UITrackerRow')

-- bar colours of the official tracker (TibiaStyle preyProgressBarColor and the finished / expired ones)
UITrackerRow.PROGRESS = '#C28400'
UITrackerRow.FINISHED = '#44AD25'
UITrackerRow.EXPIRED = '#D33C3C'

-- the creature is fitted into the same 18x18 box as the placeholder, centred at this point of the row
local CREATURE_BOX = 18
local CREATURE_CENTER = { x = 14, y = 9 }

function UITrackerRow.create()
    local row = UITrackerRow.internalCreate()
    row.displayName = ''
    return row
end

-- UICreature draws a 64x64 canvas into the widget, so the widget is enlarged until the visible part of the sprite
-- fills the box
function UITrackerRow:fitCreature()
    local creature = self.creature:getCreature()
    local size = creature and creature:getExactSize() or 0
    local canvas = math.floor(64 * CREATURE_BOX / (size > 0 and size or 32) + 0.5)
    self.creature:setSize({ width = canvas, height = canvas })
    self.creature:setMarginLeft(CREATURE_CENTER.x - math.floor(canvas / 2))
    self.creature:setMarginTop(CREATURE_CENTER.y - math.floor(canvas / 2))
end

-- an outfit with a look shows the creature; nil (or no look) shows the placeholder
function UITrackerRow:setCreature(outfit)
    local visible = outfit ~= nil and ((outfit.type or 0) > 0 or (outfit.auxType or 0) > 0)
    if visible then
        self.creature:setOutfit(outfit)
        self.creature:setCenter(true)
        self:fitCreature()
        -- the size is only right after the sprite is loaded, which happens in the background
        for _, delay in ipairs({ 100, 500, 2000 }) do
            scheduleEvent(function()
                if not self:isDestroyed() then
                    self:fitCreature()
                end
            end, delay)
        end
    end
    self.creature:setVisible(visible)
    self.placeholder:setVisible(not visible)
end

-- image shown without a creature; size and top margin when it is not the 18x18 default
function UITrackerRow:setPlaceholder(image, size, marginTop)
    self.placeholder:setImageSource(image)
    if size then
        self.placeholder:setSize(size)
    end
    if marginTop then
        self.placeholder:setMarginTop(marginTop)
    end
end

-- the small icon; rect = { x, y, width, height } inside the row when it is not the 15x15 default
function UITrackerRow:setIcon(image, rect)
    if image then
        self.icon:setImageSource(image)
    end
    if rect then
        self.icon:setSize({ width = rect.width, height = rect.height })
        self.icon:setMarginLeft(rect.x)
        self.icon:setMarginTop(rect.y)
    end
end

function UITrackerRow:setName(name)
    self.displayName = tostring(name or '')
    elideLabelText(self.name, self.displayName)
end

function UITrackerRow:getDisplayName()
    return self.displayName
end

-- ratio 0..1; any progress shows at least 1 px
function UITrackerRow:setProgress(ratio, color)
    local percent = math.max(0, math.min(1, ratio or 0)) * 100
    if percent > 0 then
        percent = math.max(percent, 100 / (self.bar:getWidth() - 2))
    end
    self.bar:setFillColor(color or UITrackerRow.PROGRESS)
    self.bar:setPercent(percent)
end

-- the icon after the bar (prey extension); nil hides it
function UITrackerRow:setOption(image)
    if image then
        self.option:setImageSource(image)
    end
    self.option:setVisible(image ~= nil)
end

function UITrackerRow:onGeometryChange()
    if self.displayName ~= '' then
        elideLabelText(self.name, self.displayName)
    end
end

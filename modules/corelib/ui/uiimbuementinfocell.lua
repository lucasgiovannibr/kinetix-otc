-- @docclass
-- TibiaImbuementInfoCell (data/styles/components/imbuementinfocell.otui): one imbuement slot, as the official
-- ImbuementInfoLayout. setImbuement(iconId, name, seconds) shows the icon, the time left in the colour of its
-- visualization and the tooltip "<name>\n\nTime remaining: <time>"; setEmpty() the raised frame and "Empty slot";
-- setReserved() keeps the place of a slot the item does not have (official: always 3 cells, opacity 0).
UIImbuementInfoCell = extends(UIWidget, 'UIImbuementInfoCell')

-- ASSUMED(15.40): the limits of AlmostGone (< 1 h) and AlmostNew (>= 3 h) and the time format were not found in the
-- decompiled client; they are the ones the OTClient already used.
local ALMOST_GONE = 3600
local ALMOST_NEW = 10800
local FONT_DEFAULT = 'Verdana Bold-11px-outline'
local FONT_COMPACT = 'Verdana Bold-11px-outline-compact'

function UIImbuementInfoCell.create()
    return UIImbuementInfoCell.internalCreate()
end

function UIImbuementInfoCell.formatTime(seconds)
    seconds = math.max(0, math.floor(seconds or 0))
    local hours = math.floor(seconds / 3600)
    local minutes = math.floor(seconds / 60) - hours * 60
    if seconds < 60 then
        return string.format('%ds', seconds)
    elseif seconds < 3600 then
        return string.format('%dm', minutes)
    elseif seconds < ALMOST_NEW then
        return string.format('%dh%02d', hours, minutes)
    end
    return string.format('%02dh', hours)
end

-- the token of the visualization: $text-remaining-time-almost-gone / -used / -almost-new
function UIImbuementInfoCell.colorFor(seconds)
    if seconds < ALMOST_GONE then
        return '#D33C3C'
    elseif seconds < ALMOST_NEW then
        return '#F8DB38'
    end
    return '#BFBFBF'
end

function UIImbuementInfoCell:setImbuement(iconId, name, seconds)
    self:setOpacity(1)
    self:setOn(true)
    self.icon:setImageSource('/images/game/imbuing/icons/' .. tostring(iconId))
    self.icon:setVisible(true)
    local text = UIImbuementInfoCell.formatTime(seconds)
    local label = self.remainingTime
    label:setFont(FONT_DEFAULT)
    label:setText(text)
    -- official: a narrower font when the text does not fit
    if label:getTextSize().width > self:getWidth() - 2 then
        label:setFont(FONT_COMPACT)
    end
    label:setColor(UIImbuementInfoCell.colorFor(seconds))
    label:setVisible(true)
    self:setTooltip(name .. '\n\n' .. tr('Time remaining:') .. ' ' .. text)
end

function UIImbuementInfoCell:setEmpty()
    self:setOpacity(1)
    self:setOn(false)
    self.icon:setVisible(false)
    self.remainingTime:setVisible(false)
    self:setTooltip(tr('Empty slot'))
end

function UIImbuementInfoCell:setReserved()
    self:setEmpty()
    self:setOpacity(0)
    self:removeTooltip()
end

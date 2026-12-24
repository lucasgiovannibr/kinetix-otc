-- @docclass
-- TibiaImbuementInfoCell (data/styles/components/imbuementinfocell.otui): one imbuement slot, as the official
-- ImbuementInfoLayout. setImbuement(iconId, name, seconds) shows the icon, the time left in the colour of its
-- visualization and the tooltip "<name>\n\nTime remaining: <time>"; setEmpty() the raised frame and "Empty slot";
-- setReserved() keeps the place of a slot the item does not have (official: always 3 cells, opacity 0).
UIImbuementInfoCell = extends(UIWidget, 'UIImbuementInfoCell')

-- client.exe 15.40: AlmostGone below 1 h, AlmostNew from 3 h on. The time comes in two lengths and the cell shows the
-- longest one that fits: "2h 30min" or "2h30"; the tooltip always has room for the long one.
local ALMOST_GONE = 3600
local ALMOST_NEW = 10800
local FONT_DEFAULT = 'Verdana Bold-11px-outline'
local FONT_COMPACT = 'Verdana Bold-11px-outline-compact'

function UIImbuementInfoCell.create()
    return UIImbuementInfoCell.internalCreate()
end

-- short form: 45s, 9m05, 45m, 2h30, 12h
function UIImbuementInfoCell.formatTime(seconds)
    seconds = math.max(0, math.floor(seconds or 0))
    local days = math.floor(seconds / 86400)
    local hours = math.floor(seconds / 3600)
    local minutes = math.floor(seconds / 60)
    if seconds < 60 then
        return string.format('%ds', seconds)
    elseif seconds < 600 then
        return string.format('%dm%02d', minutes, seconds % 60)
    elseif seconds < 3600 then
        return string.format('%dm', minutes)
    elseif seconds < 36000 then
        return string.format('%dh%02d', hours, minutes % 60)
    elseif seconds < 86400 then
        return string.format('%dh', hours)
    end
    return string.format('%dd', days)
end

-- long form, the same of the Boss Cooldowns: 45s, 9min 5s, 45min, 2h 30min
function UIImbuementInfoCell.formatLongTime(seconds)
    return UIBossCooldownRow.formatRemaining(seconds)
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
    local long = UIImbuementInfoCell.formatLongTime(seconds)
    local label = self.remainingTime
    label:setFont(FONT_DEFAULT)
    label:setText(long)
    if label:getTextSize().width > self:getWidth() - 2 then
        label:setText(UIImbuementInfoCell.formatTime(seconds))
    end
    -- official: a narrower font when even the short one does not fit
    if label:getTextSize().width > self:getWidth() - 2 then
        label:setFont(FONT_COMPACT)
    end
    label:setColor(UIImbuementInfoCell.colorFor(seconds))
    label:setVisible(true)
    self:setTooltip(name .. '\n\n' .. tr('Time remaining:') .. ' ' .. long)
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

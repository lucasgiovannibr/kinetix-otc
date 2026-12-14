-- @docclass
-- TibiaBossCooldownRow (data/styles/components/bosscooldownrow.otui): one boss of the Boss Cooldowns, as the delegate
-- of the official BossTrackingWidget.qml. The 0xBD gives the race and the instant the cooldown ends; the name and the
-- look come from the race data. refresh() redraws the time left and returns its kind ('nocd', 'second', 'timed'),
-- so the screen knows when to sort again.
UIBossCooldownRow = extends(UIWidget, 'UIBossCooldownRow')

-- a boss whose look is an item (official outfitIsObject) or that has no race data
local FALLBACK_OUTFIT = { type = 130, head = 0, body = 0, legs = 0, feet = 0, addons = 0 }

function UIBossCooldownRow.create()
    local row = UIBossCooldownRow.internalCreate()
    row.cooldownEnd = 0
    row.displayName = ''
    return row
end

-- ASSUMED(15.40): the official cooldownEndString was not found; this is the count the OTClient already showed
function UIBossCooldownRow.formatRemaining(seconds)
    if seconds <= 60 then
        return seconds .. 's'
    end
    local days = math.floor(seconds / 86400)
    local hours = math.floor((seconds % 86400) / 3600)
    local minutes = math.floor((seconds % 3600) / 60)
    if days > 0 then
        return string.format('%dd %02dh %02dmin', days, hours, minutes)
    end
    return string.format('%02dh %02dmin', hours, minutes)
end

function UIBossCooldownRow:setBoss(raceId, name, outfit)
    self.raceId = raceId
    self.displayName = name or ''
    local look = outfit
    if not look or ((look.type or 0) == 0 and (look.auxType or 0) == 0) then
        look = FALLBACK_OUTFIT
    end
    self.creature:setOutfit(look)
    elideLabelText(self.bossName, self.displayName)
    self:setTooltip(self.displayName)
end

function UIBossCooldownRow:setCooldownEnd(instant)
    self.cooldownEnd = tonumber(instant) or 0
    return self:refresh()
end

function UIBossCooldownRow:getRemaining(now)
    return math.max(0, self.cooldownEnd - (now or os.time()))
end

-- the end used to sort by cooldown: bosses without one go last
function UIBossCooldownRow:getSortKey(now)
    local remaining = self:getRemaining(now)
    return remaining > 0 and remaining or math.huge
end

function UIBossCooldownRow:refresh(now)
    local remaining = self:getRemaining(now)
    local label = self.bossCooldown
    if remaining <= 0 then
        label:setText(tr('No Cooldown'))
        label:setOn(false)
        return 'nocd'
    end
    label:setText(UIBossCooldownRow.formatRemaining(remaining))
    label:setOn(true)
    return remaining <= 60 and 'second' or 'timed'
end

function UIBossCooldownRow:onGeometryChange()
    elideLabelText(self.bossName, self.displayName)
end

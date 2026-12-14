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

-- official cooldownEndString (client 15.40, model data 140349a30 role 0x105):
-- up to 1 h -> "%1s" below a minute, "%1min" on a whole minute, "%1min %2s" otherwise (140621ce0);
-- above 1 h -> whole minutes: "%1h %2min" up to 24 h (140621750), "%1d %2h %3min" above (140621a90); no zero padding
function UIBossCooldownRow.formatRemaining(seconds)
    seconds = math.max(0, math.floor(seconds))
    if seconds <= 3600 then
        if seconds < 60 then
            return tr('%ds', seconds)
        end
        local minutes, rest = math.floor(seconds / 60), seconds % 60
        if rest == 0 then
            return tr('%dmin', minutes)
        end
        return tr('%dmin %ds', minutes, rest)
    end
    local minutes = math.floor(seconds / 60)
    if minutes <= 1440 then
        return tr('%dh %dmin', math.floor(minutes / 60), minutes % 60)
    end
    return tr('%dd %dh %dmin', math.floor(minutes / 1440), math.floor((minutes % 1440) / 60), minutes % 60)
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

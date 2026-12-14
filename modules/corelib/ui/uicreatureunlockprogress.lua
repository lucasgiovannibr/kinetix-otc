-- @docclass
-- TibiaCreatureUnlockProgress (data/styles/components/trackercreaturerow.otui): the official CreatureUnlockProgress,
-- 3 steps of a Bestiary/Bosstiary entry with 1 px between them, the kills in the middle one and a tooltip per step.
-- the ui folder is loaded in alphabetical order and extends() keeps the base it gets now
if not UIProgressBarSegmented then
    dofile('uiprogressbarsegmented')
end
UICreatureUnlockProgress = extends(UIProgressBarSegmented, 'UICreatureUnlockProgress')

function UICreatureUnlockProgress.create()
    local bar = UICreatureUnlockProgress.internalCreate()
    bar.thresholds = {}
    bar.segments = {}
    bar.maxSegmentCount = 0
    bar.totalProgress = 0
    bar.segmentStyle = 'TibiaProgressBar'
    bar.segmentGap = 0
    return bar
end

function UICreatureUnlockProgress:onStyleApply(styleName, node)
    UIProgressBarSegmented.onStyleApply(self, styleName, node)
    if node['segment-gap'] then
        self.segmentGap = tonumber(node['segment-gap']) or 0
    end
end

-- the gap is taken from the end of every step but the last
function UICreatureUnlockProgress:placeSegment(segment, index)
    local x, width = self:getSegmentGeometry(index)
    if index < #self.thresholds then
        width = width - self.segmentGap
    end
    segment:setMarginLeft(x)
    segment:setWidth(width)
end

-- kills and the total needed by each step (the goals of the 0xB9)
function UICreatureUnlockProgress:setKills(kills, first, second, third)
    self.kills = kills or 0
    local thresholds = { first or 0, second or 0, third or 0 }
    local same = #self.segments == 3
    for i = 1, 3 do
        same = same and self.thresholds[i] == thresholds[i]
    end
    if same then
        self.totalProgress = self.kills
        self:updateSegments()
    else
        self.totalProgress = self.kills
        self:setModel(thresholds, 3)
    end
end

function UICreatureUnlockProgress:updateSegments()
    UIProgressBarSegmented.updateSegments(self)
    local full = self:isFullyUnlocked()
    for i, segment in ipairs(self.segments) do
        -- monsters_unlock_state "%1 / %2%3", monsters_fully_unlocked " (fully unlocked)"
        segment:setTooltip(string.format('%s / %s%s', comma_value(self.totalProgress), comma_value(self.thresholds[i]),
            full and tr(' (fully unlocked)') or ''))
        segment.label:setText(i == 2 and comma_value(self.totalProgress) or '')
    end
end

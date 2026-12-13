-- TibiaProgressBarSegmented (official QML): one bar per step, all of the same width, filled by one total. With less
-- steps than the maximum, an empty bar takes the place that is left. Style in data/styles/components/progressbar.otui.
--
--   bar:setModel({ 1750, 25000, 100000 }, 7)   total needed by each step; maximum of steps (default: how many there are)
--   bar:setTotalProgress(10341)
--   bar:getSegmentInfo(i)                      from 1: index, min, max, remaining, range, progress, fillPercentage (0..1),
--                                              unlocked, totalProgress, isFullyUnlocked
--   bar:getSegmentGeometry(i)                  x and width of a step, for columns under it; i = steps + 1 is the empty one
--   bar.onSegmentUpdate(bar, segment, info)    tooltip and decoration of each step
-- @docclass
UIProgressBarSegmented = extends(UIWidget, 'UIProgressBarSegmented')

function UIProgressBarSegmented.create()
    local bar = UIProgressBarSegmented.internalCreate()
    bar.thresholds = {}
    bar.segments = {}
    bar.maxSegmentCount = 0
    bar.totalProgress = 0
    bar.segmentStyle = 'TibiaProgressBar'
    return bar
end

function UIProgressBarSegmented:onStyleApply(styleName, node)
    signalcall(UIWidget.onStyleApply, self, styleName, node)
    for name, value in pairs(node) do
        if name == 'fill-source' then
            self.fillSource = value
        elseif name == 'fill-source-full' then
            self.fillSourceFull = value
        elseif name == 'backdrop-source' then
            self.backdropSource = value
        elseif name == 'segment-style' then
            self.segmentStyle = value
        end
    end
end

function UIProgressBarSegmented:createSegment(style)
    local segment = g_ui.createWidget(style, self)
    segment:addAnchor(AnchorTop, 'parent', AnchorTop)
    segment:addAnchor(AnchorBottom, 'parent', AnchorBottom)
    segment:addAnchor(AnchorLeft, 'parent', AnchorLeft)
    segment.backdrop:setImageSource(self.backdropSource)
    return segment
end

function UIProgressBarSegmented:setModel(thresholds, maxSegmentCount)
    self:destroyChildren()
    self.thresholds = thresholds
    self.maxSegmentCount = math.max(maxSegmentCount or 0, #thresholds)
    self.segments = {}
    for i = 1, #thresholds do
        self.segments[i] = self:createSegment(self.segmentStyle)
    end
    self.filler = self:hasFiller() and self:createSegment('TibiaProgressBar') or nil
    self:updateSegments()
end

function UIProgressBarSegmented:setTotalProgress(total)
    self.totalProgress = total
    self:updateSegments()
end

function UIProgressBarSegmented:hasFiller()
    return self.maxSegmentCount > #self.thresholds
end

function UIProgressBarSegmented:isFullyUnlocked()
    return self.totalProgress >= (self.thresholds[#self.thresholds] or 0)
end

function UIProgressBarSegmented:getSegmentInfo(index)
    local min, max = self.thresholds[index - 1] or 0, self.thresholds[index]
    local info = {
        index = index, min = min, max = max, range = max - min,
        remaining = math.max(max - self.totalProgress, 0), progress = self.totalProgress - min,
        totalProgress = self.totalProgress, isFullyUnlocked = self:isFullyUnlocked()
    }
    local range = math.max(info.range, 1)
    info.fillPercentage = info.isFullyUnlocked and 1 or math.min(math.max(info.progress, 0), range) / range
    info.unlocked = info.fillPercentage >= 1
    return info
end

function UIProgressBarSegmented:getSegmentGeometry(index)
    local width = math.floor(self:getWidth() / math.max(self.maxSegmentCount, 1))
    local x = (index - 1) * width
    -- the last step, or the empty bar, takes what is left
    if index == #self.thresholds + (self:hasFiller() and 1 or 0) then
        width = self:getWidth() - x
    end
    return x, width
end

function UIProgressBarSegmented:placeSegment(segment, index)
    local x, width = self:getSegmentGeometry(index)
    segment:setMarginLeft(x)
    segment:setWidth(width)
end

function UIProgressBarSegmented:updateSegments()
    local source = self:isFullyUnlocked() and self.fillSourceFull or self.fillSource
    for i, segment in ipairs(self.segments) do
        local info = self:getSegmentInfo(i)
        self:placeSegment(segment, i)
        segment:setFillSource(source)
        segment:setValue(info.fillPercentage, 0, 1)
        signalcall(self.onSegmentUpdate, self, segment, info)
    end
    if self.filler then
        self:placeSegment(self.filler, #self.segments + 1)
    end
end

function UIProgressBarSegmented:onGeometryChange(oldRect, newRect)
    if oldRect.width ~= newRect.width then
        self:updateSegments()
    end
end

-- Bar and skull of the Unjustified Points window (QML 15.40: TibiaUnjustifiedPointsProgressBar and
-- TibiaUnjustifiedPointsSkull). Styles: data/styles/components/unjustifiedpoints.otui.
--   bar:setProgress(percent, killsToNextSkull)   percent 0 to 100, as in 0xB7
--   skull:setSkull(image)                        nil or '' leaves the empty dent

-- @docclass
UITibiaUnjustifiedPointsProgressBar = extends(UIWidget, 'UITibiaUnjustifiedPointsProgressBar')

local TEXTURE = '/images/ui/unjustified-points-bar-texture-'

function UITibiaUnjustifiedPointsProgressBar.create()
    local bar = UITibiaUnjustifiedPointsProgressBar.internalCreate()
    bar:setFocusable(false)
    return bar
end

function UITibiaUnjustifiedPointsProgressBar.getBarColor(killsToNextSkull)
    if killsToNextSkull > 2 then
        return 'green'
    elseif killsToNextSkull > 1 then
        return 'yellow'
    end
    return 'red'
end

function UITibiaUnjustifiedPointsProgressBar:setProgress(percent, killsToNextSkull)
    local fill = self:getChildById('fill')
    percent = math.max(0, math.min(100, tonumber(percent) or 0))
    -- official: Math.floor(fillPercentage * parent.width), the width of the whole frame
    local width = math.floor(percent * self:getWidth() / 100)
    fill:setImageSource(TEXTURE .. self.getBarColor(tonumber(killsToNextSkull) or 0))
    fill:setWidth(width)
    fill:setVisible(width > 0)
end

-- @docclass
UITibiaUnjustifiedPointsSkull = extends(UIWidget, 'UITibiaUnjustifiedPointsSkull')

function UITibiaUnjustifiedPointsSkull.create()
    local skull = UITibiaUnjustifiedPointsSkull.internalCreate()
    skull:setFocusable(false)
    return skull
end

function UITibiaUnjustifiedPointsSkull:setSkull(source)
    local image = self:getChildById('image')
    image:setImageSource(source or '')
    image:setVisible(source ~= nil and source ~= '')
end

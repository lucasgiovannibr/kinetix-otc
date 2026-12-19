-- @docclass
-- TibiaSpriteAnimation (data/styles/components/dialog.otui): a strip of frames side by side in one image, played by steps. A
-- frame is as high as the image and has the proportions of the widget, which may be drawn at twice the size. It is the SequentialAnimation of PropertyAnimations over "image://<animation>/<frame>" of
-- the official QML: there a step of duration d waits d and only then shows its frame, so here each step is
-- { frame, how long it stays }.
--   widget:play({ { 0, 150 }, { 1, 150 } }, { loop = true })
--   widget:play(steps, { onEnd = function() ... end })
--   onStart runs at the beginning of each turn (the ScriptAction that opens the official animations)
UISpriteAnimation = extends(UIWidget, 'UISpriteAnimation')

-- DialogHeaderDragon.qml
DialogDragonSteps = { { 1, 150 }, { 2, 150 }, { 3, 300 }, { 4, 150 }, { 5, 150 }, { 6, 3000 } }

function UISpriteAnimation.create()
    local widget = UISpriteAnimation.internalCreate()
    widget:setPhantom(true)
    widget:setFocusable(false)
    widget.frame = 0
    return widget
end

-- The interface is only redrawn 10 times per second and setImageClip, show and hide do not ask for more: frames shorter than
-- 100 ms would be skipped. setBackgroundColor, with the same color, asks for a redraw right away.
local function requestRedraw(widget)
    widget:setBackgroundColor(widget:getBackgroundColor())
end

function UISpriteAnimation:setFrame(frame)
    self.frame = frame
    local width, height = self:getWidth(), self:getHeight()
    local textureHeight = self:getImageTextureHeight()
    if textureHeight > 0 and height > 0 and textureHeight ~= height then
        width, height = math.floor(width * textureHeight / height + 0.5), textureHeight
    end
    self:setImageClip({ x = frame * width, y = 0, width = width, height = height })
end

function UISpriteAnimation:getFrame()
    return self.frame
end

function UISpriteAnimation:stop()
    if self.animationEvent then
        removeEvent(self.animationEvent)
        self.animationEvent = nil
    end
end

function UISpriteAnimation:isPlaying()
    return self.animationEvent ~= nil
end

function UISpriteAnimation:play(steps, options)
    options = options or {}
    self:stop()
    local index = 0
    local function nextStep()
        self.animationEvent = nil
        if self:isDestroyed() then
            return
        end
        index = index + 1
        if index > #steps and options.loop then
            index = 1
        end
        local step = steps[index]
        if not step then
            if options.onEnd then
                options.onEnd(self)
            end
            if not self:isDestroyed() then
                requestRedraw(self)
            end
            return
        end
        if index == 1 and options.onStart then
            options.onStart(self)
        end
        self:setFrame(step[1])
        requestRedraw(self)
        self.animationEvent = scheduleEvent(nextStep, step[2])
    end
    nextStep()
end

function UISpriteAnimation:onDestroy()
    self:stop()
end

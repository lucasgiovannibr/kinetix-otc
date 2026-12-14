-- @docclass
-- TibiaSkillEntry (data/styles/components/skillentry.otui): one row of the Skills window, as the official
-- SkillWidgetEntry.qml: caption (Dialog), value with the colour of its state and an optional slim bar.
UISkillEntry = extends(UIButton, 'UISkillEntry')

-- TibiaStyle text styles used by the value
UISkillEntry.COLORS = {
    positive = '#44AD25', -- ModifierPositive
    negative = '#FF9854', -- ModifierNegative
    zero = '#D33C3C',     -- ModifierZero
    default = '#C0C0C0'   -- Dialog
}
local HIGHLIGHT = '#F7F7F7' -- WhiteCaption
-- changeHighlight: from WhiteCaption back to Dialog in 1500 ms, 5 times (ASSUMED(15.40): shown as 5 blinks)
local BLINKS, BLINK_MS = 5, 150

function UISkillEntry.create()
    local entry = UISkillEntry.internalCreate()
    return entry
end

function UISkillEntry:onSetup()
    if self.skillName then
        self.name:setText(self.skillName)
    end
    if self.nameMargin then
        self.name:setMarginLeft(self.nameMargin)
    end
    if self.valueMargin then
        self.value:setMarginRight(self.valueMargin)
    end
    if self.iconSource and self.icon then
        self.icon:setImageSource(self.iconSource)
    end
    if self.barTop and self.percent then
        self.percent:setMarginTop(self.barTop)
    end
end

function UISkillEntry:setValueColor(color)
    self.value:setColor(color or UISkillEntry.COLORS.default)
end

-- state: 'positive', 'negative', 'zero' or nil (Dialog); the caption blinks when a value that was shown changes
function UISkillEntry:setValue(text, state)
    text = tostring(text or '')
    local old = self.value:getText()
    self.value:setText(text)
    self:setValueColor(UISkillEntry.COLORS[state or 'default'])
    if old ~= '' and old ~= text then
        self:highlightChange()
    end
end

function UISkillEntry:highlightChange()
    removeEvent(self.highlightEvent)
    local step = 0
    self.name:setColor(HIGHLIGHT)
    self.highlightEvent = cycleEvent(function()
        step = step + 1
        if step >= BLINKS * 2 then
            self.name:setColor(UISkillEntry.COLORS.default)
            removeEvent(self.highlightEvent)
            self.highlightEvent = nil
            return
        end
        self.name:setColor(step % 2 == 0 and HIGHLIGHT or UISkillEntry.COLORS.default)
    end, BLINK_MS)
end

function UISkillEntry:isHighlighting()
    return self.highlightEvent ~= nil
end

function UISkillEntry:onDestroy()
    removeEvent(self.highlightEvent)
end

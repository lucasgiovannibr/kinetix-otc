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
-- changeHighlight (SkillWidgetEntry.qml l.92-98): ColorAnimation from white2 (#F7F7F7) to Dialog (#C0C0C0),
-- duration 1500 ms, loops 5; each loop jumps back to white and fades again. Drawn here in steps of 100 ms.
local FADE_LOOPS, FADE_LOOP_MS, FADE_STEP_MS = 5, 1500, 100
local FADE_STEPS = FADE_LOOP_MS / FADE_STEP_MS
local FADE_FROM, FADE_TO = 0xF7, 0xC0 -- grey levels of white2 and white5 (TibiaStyle.qml l.9, l.12)

-- colour of the caption after `phase` steps of one loop (0 = white2, FADE_STEPS = Dialog)
function UISkillEntry.fadeColor(phase)
    local level = math.floor(FADE_FROM + (FADE_TO - FADE_FROM) * phase / FADE_STEPS + 0.5)
    return string.format('#%02X%02X%02X', level, level, level)
end

-- colour of the caption at `step` (100 ms each) of the highlight: every loop starts at white2 (phase 0) and fades
-- towards Dialog; after FADE_LOOPS loops the caption is Dialog again
function UISkillEntry.highlightFrameColor(step)
    if step >= FADE_LOOPS * FADE_STEPS then
        return UISkillEntry.COLORS.default
    end
    local phase = step % FADE_STEPS
    return phase == 0 and HIGHLIGHT or UISkillEntry.fadeColor(phase)
end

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
        if step >= FADE_LOOPS * FADE_STEPS then
            self.name:setColor(UISkillEntry.COLORS.default)
            removeEvent(self.highlightEvent)
            self.highlightEvent = nil
            return
        end
        self.name:setColor(UISkillEntry.highlightFrameColor(step))
    end, FADE_STEP_MS)
end

function UISkillEntry:isHighlighting()
    return self.highlightEvent ~= nil
end

function UISkillEntry:onDestroy()
    removeEvent(self.highlightEvent)
end

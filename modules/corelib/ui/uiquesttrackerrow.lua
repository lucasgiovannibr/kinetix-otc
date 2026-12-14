-- @docclass
-- TibiaQuestTrackerRow (data/styles/components/questtrackerrow.otui): one tracked mission, as the delegate of the
-- official questtrackerwidget.qml. The separator shows from the second row on (worked out from the row's place, so
-- it follows removals); the pin shows with the mouse over the row or while pinned; highlight() whitens the mission
-- and the description for 5 s (official HIGHLIGHT_TIME_MILLISECONDS).
UIQuestTrackerRow = extends(UIWidget, 'UIQuestTrackerRow')

local HIGHLIGHT_TIME = 5000
local COLOR_DIALOG = '#C0C0C0'       -- $text-dialog
local COLOR_HIGHLIGHT = '#F7F7F7'    -- $text-white-caption

function UIQuestTrackerRow.create()
    local row = UIQuestTrackerRow.internalCreate()
    row.pinned = false
    return row
end

-- kept for the screens that call it; the helper is elideLabelText (corelib/util.lua)
function UIQuestTrackerRow.elide(label, text)
    elideLabelText(label, text)
end

function UIQuestTrackerRow:onSetup()
    local pin = self.questRow.pinButton
    pin.onClick = function()
        self:setPinned(not self.pinned)
        signalcall(self.onPinnedChanged, self, self.pinned)
        return true
    end
    pin.onHoverChange = function()
        self:updatePin()
    end
end

function UIQuestTrackerRow:updatePin()
    local pin = self.questRow.pinButton
    local inside = self:containsPoint(g_window.getMousePosition())
    pin:setOpacity((self.pinned or inside) and 1 or 0)
    pin:setChecked(self.pinned)
    pin:setTooltip(self.pinned and tr('Remove pin from this quest line.') or
        tr('Pin this quest line to always show it at the top of the list.'))
end

function UIQuestTrackerRow:onHoverChange(hovered)
    self:updatePin()
end

-- the separator from the second row on; called on every move (a row removed above) and by the screen after sorting
function UIQuestTrackerRow:refreshSeparator()
    local parent = self:getParent()
    local first = not parent or parent:getChildIndex(self) == 1
    if self.separatorBox:isExplicitlyVisible() == first then
        self.separatorBox:setVisible(not first)
    end
end

function UIQuestTrackerRow:onGeometryChange()
    self:refreshSeparator()
    self:elideTexts()
end

function UIQuestTrackerRow:elideTexts()
    UIQuestTrackerRow.elide(self.questRow.quest, self.questText)
    UIQuestTrackerRow.elide(self.missionRow.mission, self.missionText)
end

function UIQuestTrackerRow:setQuest(name)
    self.questText = name or ''
    UIQuestTrackerRow.elide(self.questRow.quest, self.questText)
end

function UIQuestTrackerRow:setMission(name, completed)
    self.missionText = name or ''
    local mission = self.missionRow.mission
    self.missionRow.completedIcon:setVisible(completed == true)
    mission:setMarginLeft(completed and 14 or 0)
    UIQuestTrackerRow.elide(mission, self.missionText)
end

function UIQuestTrackerRow:setDescription(text)
    self.description:setText(text or '')
end

function UIQuestTrackerRow:setPinned(pinned)
    self.pinned = pinned == true
    self:updatePin()
end

function UIQuestTrackerRow:isPinned()
    return self.pinned
end

function UIQuestTrackerRow:highlight()
    removeEvent(self.highlightEvent)
    self.missionRow.mission:setColor(COLOR_HIGHLIGHT)
    self.description:setColor(COLOR_HIGHLIGHT)
    self.highlightEvent = scheduleEvent(function()
        self.highlightEvent = nil
        if not self:isDestroyed() then
            self.missionRow.mission:setColor(COLOR_DIALOG)
            self.description:setColor(COLOR_DIALOG)
        end
    end, HIGHLIGHT_TIME)
end

function UIQuestTrackerRow:onDestroy()
    removeEvent(self.highlightEvent)
    -- the row below may become the first one
    local parent = self:getParent()
    if parent then
        scheduleEvent(function()
            if not parent:isDestroyed() then
                for _, row in ipairs(parent:getChildren()) do
                    if row.refreshSeparator then
                        row:refreshSeparator()
                    end
                end
            end
        end, 1)
    end
end

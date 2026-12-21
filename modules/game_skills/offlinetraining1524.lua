-- Offline Training Dialog, opened by the server packet 0x1B (onMultiOfflineTrainingDialog).
-- The 0x74 answer does not carry the Skill enum: it carries the client's own
-- EOfflineTrainingSkillType (1 sword, 2 axe, 3 club, 4 distance, 5 magic, 6 fist).
skillController.OfflineTrainingSkillType = {
    Sword = 1,
    Axe = 2,
    Club = 3,
    Distance = 4,
    Magic = 5,
    Fist = 6
}

local offlineTrainingDefs = {{
    valueId = 'magicValue',
    barId = 'magicBar',
    getLevel = function(p)
        return p:getMagicLevel()
    end,
    getBaseLevel = function(p)
        return p:getBaseMagicLevel()
    end,
    getPercent = function(p)
        return p:getMagicLevelPercent()
    end
}, {
    valueId = 'fistValue',
    barId = 'fistBar',
    getLevel = function(p)
        return p:getSkillLevel(Skill.Fist)
    end,
    getBaseLevel = function(p)
        return p:getSkillBaseLevel(Skill.Fist)
    end,
    getPercent = function(p)
        return p:getSkillLevelPercent(Skill.Fist)
    end
}, {
    valueId = 'clubValue',
    barId = 'clubBar',
    getLevel = function(p)
        return p:getSkillLevel(Skill.Club)
    end,
    getBaseLevel = function(p)
        return p:getSkillBaseLevel(Skill.Club)
    end,
    getPercent = function(p)
        return p:getSkillLevelPercent(Skill.Club)
    end
}, {
    valueId = 'swordValue',
    barId = 'swordBar',
    getLevel = function(p)
        return p:getSkillLevel(Skill.Sword)
    end,
    getBaseLevel = function(p)
        return p:getSkillBaseLevel(Skill.Sword)
    end,
    getPercent = function(p)
        return p:getSkillLevelPercent(Skill.Sword)
    end
}, {
    valueId = 'axeValue',
    barId = 'axeBar',
    getLevel = function(p)
        return p:getSkillLevel(Skill.Axe)
    end,
    getBaseLevel = function(p)
        return p:getSkillBaseLevel(Skill.Axe)
    end,
    getPercent = function(p)
        return p:getSkillLevelPercent(Skill.Axe)
    end
}, {
    valueId = 'distanceValue',
    barId = 'distanceBar',
    getLevel = function(p)
        return p:getSkillLevel(Skill.Distance)
    end,
    getBaseLevel = function(p)
        return p:getSkillBaseLevel(Skill.Distance)
    end,
    getPercent = function(p)
        return p:getSkillLevelPercent(Skill.Distance)
    end
}}

local function refresh()
    skillController:refreshOfflineTrainingDialog()
end

-- The dialog belongs to the statue or bed next to the player: walking away closes it.
-- ASSUMED(15.40): no official source says when the client closes it; the server only accepts
-- the choice next to the statue or bed.
local function closeOnWalk(player, newPos, oldPos)
    local origin = skillController.offlineTrainingOrigin
    if not origin or not player:isLocalPlayer() or not newPos then
        return
    end
    if newPos.x ~= origin.x or newPos.y ~= origin.y or newPos.z ~= origin.z then
        skillController:hideOfflineTrainingDialog()
    end
end

skillController.closeOfflineTrainingOnWalk = closeOnWalk

local offlineTrainingEvents = {
    onMagicLevelChange = refresh,
    onBaseMagicLevelChange = refresh,
    onSkillChange = refresh,
    onBaseSkillChange = refresh,
    onPositionChange = closeOnWalk
}

local function clampPercent(percent)
    percent = math.floor(tonumber(percent) or 0)
    return math.max(0, math.min(100, percent))
end

local function applyBaseState(widget, value, baseValue)
    if not widget then
        return
    end

    if baseValue <= 0 or value < 0 then
        widget:setColor('#bbbbbb')
        widget:removeTooltip()
        return
    end

    if value > baseValue then
        widget:setColor('#008b00')
        widget:setTooltip(baseValue .. ' +' .. (value - baseValue))
    elseif value < baseValue then
        widget:setColor('#b22222')
        widget:setTooltip(baseValue .. ' ' .. (value - baseValue))
    else
        widget:setColor('#bbbbbb')
        widget:removeTooltip()
    end
end

function skillController:cacheOfflineTrainingWidgets()
    local modal = self.offlineTrainingModal
    if not modal or not modal.ui then
        return
    end

    local cache = {}
    for i, def in ipairs(offlineTrainingDefs) do
        cache[i] = {
            value = modal.ui:querySelector('#' .. def.valueId),
            bar = modal.ui:querySelector('#' .. def.barId)
        }
    end
    self.offlineTrainingWidgetCache = cache
end

function skillController:bindOfflineTrainingEvents()
    if self.offlineTrainingEventsConnected then
        return
    end

    connect(LocalPlayer, offlineTrainingEvents)
    self.offlineTrainingEventsConnected = true
end

function skillController:unbindOfflineTrainingEvents()
    if not self.offlineTrainingEventsConnected then
        return
    end

    disconnect(LocalPlayer, offlineTrainingEvents)
    self.offlineTrainingEventsConnected = false
end

function skillController:refreshOfflineTrainingDialog()
    local modal = self.offlineTrainingModal
    local cache = self.offlineTrainingWidgetCache
    local player = g_game.getLocalPlayer()
    if not modal or not modal.ui or not cache or not player then
        return
    end

    for i, def in ipairs(offlineTrainingDefs) do
        local entry = cache[i]
        local level = def.getLevel(player) or 0
        local baseLevel = def.getBaseLevel(player) or 0
        local percent = clampPercent(def.getPercent(player))

        if entry.value then
            entry.value:setText(tostring(level))
            applyBaseState(entry.value, level, baseLevel)
        end
        if entry.bar then
            entry.bar:setPercent(percent)
            entry.bar:setTooltip(tr('You have %s percent to go', 100 - percent))
        end
    end
end

function skillController:showOfflineTrainingDialog()
    local modal = self.offlineTrainingModal
    if modal and modal.ui and not modal.ui:isDestroyed() then
        self:refreshOfflineTrainingDialog()
        return
    end

    self.offlineTrainingModal = self:openModal('offlinetraining1524.html', {
        mode = 'html'
    })
    if self.offlineTrainingModal and self.offlineTrainingModal.ui then
        connect(self.offlineTrainingModal.ui, {
            onDestroy = function()
                self:onOfflineTrainingModalDestroy()
            end
        })
    end

    self:bindOfflineTrainingEvents()
    self:cacheOfflineTrainingWidgets()
    self:refreshOfflineTrainingDialog()
    self:fitOfflineTrainingDialog()
    local player = g_game.getLocalPlayer()
    local position = player and player.getPosition and player:getPosition()
    self.offlineTrainingOrigin = position and { x = position.x, y = position.y, z = position.z } or nil
end

-- From the end of the explanation to the bottom of the dialog, in its CSS layout: 10 of gap,
-- the skills, the separator and Cancel (223), then 35 down to the border.
local BELOW_TEXT = 258

-- The explanation wraps to several lines (4 in Portuguese) but the label is laid out one line
-- high: it takes the height of the wrapped text and the window ends BELOW_TEXT under it. The
-- height follows the label each time the layout resizes it (in game the first passes run
-- before the dialog is laid out). The skills start 10 below the text (marginUnrelated of
-- MultiOfflineTrainingDialog.qml).
function skillController:fitOfflineTrainingDialog()
    local modal = self.offlineTrainingModal
    local ui = modal and modal.ui
    if not ui then
        return
    end

    ui:setText(tr('Offline Training'))
    local label = ui:recursiveGetChildById('offlineDescription')
    if not label then
        return
    end

    local function fit()
        if ui:isDestroyed() or label:isDestroyed() or label:getY() <= ui:getY() then
            return
        end
        local height = label:getY() - ui:getY() + label:getHeight() + BELOW_TEXT
        if height ~= ui:getHeight() then
            ui:setHeight(height)
        end
    end
    label:setTextWrap(true)
    label:setTextAutoResize(true)
    label.onGeometryChange = fit
    addEvent(fit)
end

function skillController:hideOfflineTrainingDialog()
    local modal = self.offlineTrainingModal
    if not modal then
        return
    end

    self.offlineTrainingModal = nil
    self.offlineTrainingWidgetCache = nil
    self.offlineTrainingOrigin = nil
    self:unbindOfflineTrainingEvents()
    self:closeModal(modal)
end

function skillController:onOfflineTrainingModalDestroy()
    local modal = self.offlineTrainingModal
    if modal then
        self:closeModal(modal)
        modal.htmlId = nil
        modal.ui = nil
    end

    self.offlineTrainingModal = nil
    self.offlineTrainingWidgetCache = nil
    self.offlineTrainingOrigin = nil
    self:unbindOfflineTrainingEvents()
end

function onMultiOfflineTrainingDialog()
    skillController:showOfflineTrainingDialog()
end

function skillController:sendStartOfflineTraining(skillType)
    g_game.sendStartOfflineTraining(skillType)
    self:hideOfflineTrainingDialog()
end

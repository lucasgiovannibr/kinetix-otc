-- Auto-Insert New Spells (client.exe 15.40, FUN_1405ce4f0): a newly learnt spell that is on no action bar goes to the
-- first free button, flying to it from the game window, and stays highlighted until the mouse passes over it.

-- the first bar of each side, then the second, then the third (table at 14248ac40; 1-3 bottom, 4-6 left, 7-9 right)
local BAR_ORDER = { 1, 4, 7, 2, 5, 8, 3, 6, 9 }

-- ActionBarButton.qml: flyAnim, fadeIn, scaleInAnim and popAnim
local TICK = 16
local FLY_TIME, FADE_TIME = 625, 300
local POP_UP_TIME, POP_DOWN_TIME = 100, 160
local SCALE = 1.3
local ARC_HEIGHT = 120
local BACK_OVERSHOOT = 1.70158

local unlocked = nil -- last 0x2E, in the order of the server; nil until the first one
local seen = {}      -- [spell id] = true: usable at some moment of this session, not new anymore
local flights = {}   -- [button] = { widget, event }

local function inOutQuad(t)
    return t < 0.5 and 2 * t * t or 1 - (2 - 2 * t) ^ 2 / 2
end

local function outQuad(t)
    return t * (2 - t)
end

local function outBack(t)
    t = t - 1
    return t * t * ((BACK_OVERSHOOT + 1) * t + BACK_OVERSHOOT) + 1
end

local function isOnAnyBar(spellId)
    local function casts(text)
        local spell = text and Spells.getSpellDataByParamWords(text:lower())
        return spell and spell.id == spellId
    end
    for _, mapping in pairs(ApiJson.getMappings()) do
        local action = mapping.actionsetting
        if action then
            if casts(action.chatText) then
                return true
            end
            for _, slot in pairs(type(action.multiActions) == 'table' and action.multiActions or {}) do
                if casts(slot.chatText) then
                    return true
                end
            end
        end
    end
    return false
end

-- only buttons on the screen: hidden bars, locked bars and the buttons scrolled away do not count
local function findFreeButton()
    for _, barId in ipairs(BAR_ORDER) do
        local bar = actionBars[barId]
        if bar and bar:isVisible() and not ApiJson.isBarLocked(barId) then
            for index, button in ipairs(bar.tabBar:getChildren()) do
                local mapping = button:isVisible() and button.item and (ApiJson.getMapping(barId, index) or {})
                if mapping and table.empty(mapping.actionsetting or {}) then
                    return button, barId, index
                end
            end
        end
    end
end

function clearNewSpellHighlight(button)
    if button.newSpell then
        button.newSpell:destroy()
        button.newSpell = nil
    end
end

local function highlightNewSpell(button)
    clearNewSpellHighlight(button)
    button.newSpell = g_ui.createWidget('NewSpellHighlight', button)
    button.item.onHoverChange = function(self, hovered)
        if hovered then
            clearNewSpellHighlight(button)
            self.onHoverChange = nil
        end
    end
end

local function endFlight(button)
    local flight = flights[button]
    if not flight then
        return
    end
    flights[button] = nil
    removeEvent(flight.event)
    flight.widget:destroy()
    if not button:isDestroyed() then
        button.item:setVisible(true)
    end
end

function endSpellFlights()
    for button in pairs(flights) do
        endFlight(button)
    end
end

local function startFlight(button, spell, highlighted)
    local map = modules.game_interface.getMapPanel()
    local size = button:getWidth()
    local from = { x = map:getX() + map:getWidth() / 2, y = map:getY() + map:getHeight() * 0.9 }
    local to = { x = button:getX() + size / 2, y = button:getY() + size / 2 }
    local control = { x = (from.x + to.x) / 2, y = math.min(from.y, to.y) - ARC_HEIGHT }

    local widget = g_ui.createWidget('FlyingSpell', gameRootPanel)
    widget.icon:setImageSource(SpelllistSettings['Default'].iconFile)
    widget.icon:setImageClip(Spells.getImageClip(spell.clientId, 'Default'))

    local function place(center, scale)
        local side = math.floor(size * scale + 0.5)
        widget:setSize({ width = side, height = side })
        widget:setPosition({ x = math.floor(center.x - side / 2 + 0.5), y = math.floor(center.y - side / 2 + 0.5) })
    end

    -- the slot stays empty meanwhile
    button.item:setVisible(false)
    local start, landed = g_clock.millis(), false
    local function update()
        if button:isDestroyed() or not button:isVisible() then
            endFlight(button)
            return
        end
        local elapsed = g_clock.millis() - start
        if elapsed < FLY_TIME then
            local time = elapsed / FLY_TIME
            local t = inOutQuad(time)
            place({
                x = (1 - t) ^ 2 * from.x + 2 * (1 - t) * t * control.x + t * t * to.x,
                y = (1 - t) ^ 2 * from.y + 2 * (1 - t) * t * control.y + t * t * to.y
            }, SCALE + (1 - SCALE) * outQuad(time))
            widget:setOpacity(math.min(1, elapsed / FADE_TIME))
            return
        end
        if not landed then
            landed = true
            widget:setOpacity(1)
            if highlighted then
                highlightNewSpell(button)
            end
        end
        elapsed = elapsed - FLY_TIME
        if elapsed < POP_UP_TIME then
            place(to, 1 + (SCALE - 1) * outQuad(elapsed / POP_UP_TIME))
        elseif elapsed < POP_UP_TIME + POP_DOWN_TIME then
            place(to, SCALE + (1 - SCALE) * outBack((elapsed - POP_UP_TIME) / POP_DOWN_TIME))
        else
            endFlight(button)
        end
    end
    flights[button] = { widget = widget, event = cycleEvent(update, TICK) }
    update()
end

local function insertNewSpell(spell)
    if isOnAnyBar(spell.id) then
        return false
    end
    local button, barId, buttonId = findFreeButton()
    if not button then
        return false
    end
    ApiJson.createOrUpdateText(barId, buttonId, spell.words, true)
    updateButton(button)
    -- a premium spell is only highlighted for a premium account
    startFlight(button, spell, not spell.premium or g_game.getLocalPlayer():isPremium())
    return true
end

-- The official server sends in 0x2E only the spells just learnt. Canary sends the whole list, without looking at the
-- level, after the login and at every change: what is new is the difference, and a spell only counts from its level on.
local function checkNewSpells(level, silent)
    if not unlocked then
        return
    end
    local inserted = false
    for _, id in ipairs(unlocked) do
        local spell = not seen[id] and Spells.getSpellDataById(id)
        if spell and spell.level <= level then
            seen[id] = true
            if not silent and modules.client_options.getOption('autoInsertSpells') then
                inserted = insertNewSpell(spell) or inserted
            end
        end
    end
    if inserted then
        ApiJson.saveData()
    end
end

function onAutoInsertUnlockedSpells(spellIds)
    local localPlayer = g_game.getLocalPlayer()
    if not localPlayer then
        return
    end
    -- the spells the character already had are not new
    local silent = not unlocked or not isLoaded
    unlocked = spellIds
    checkNewSpells(localPlayer:getLevel(), silent)
end

function onAutoInsertLevelChange(_, level)
    checkNewSpells(level, not isLoaded)
end

function resetAutoInsertSpells()
    endSpellFlights()
    unlocked = nil
    seen = {}
end

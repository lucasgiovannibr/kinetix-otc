-- Melee attack animation (official option "Show Melee Attack Animation").
-- See docs/funcionalidades/animacao-de-ataque/analise.md

-- Official effects of the 15.40 appearances, one per weapon kind
local EFFECT = { sword = 304, club = 305, axe = 306, fistTwoHanded = 307, fistDual = 308, fistBare = 309 }

-- Item categories returned by getWeaponType()
local AXE, CLUB, DISTANCE, SWORD, WAND, FIST = 17, 18, 19, 20, 21, 27

local MIN_INTERVAL = 1500
local lastSwing = 0

-- Returns the effect id for what the player holds, or nil when it is not a melee attack
function getAttackEffect(player)
    local left = player:getInventoryItem(InventorySlotLeft)
    local right = player:getInventoryItem(InventorySlotRight)
    local leftType = left and left:getWeaponType() or 0
    local rightType = right and right:getWeaponType() or 0

    for _, kind in ipairs({ leftType, rightType }) do
        if kind == DISTANCE or kind == WAND then
            return nil
        end
    end

    local weapon, kind = left, leftType
    if kind == 0 then
        weapon, kind = right, rightType
    end

    if kind == SWORD then
        return EFFECT.sword
    elseif kind == CLUB then
        return EFFECT.club
    elseif kind == AXE then
        return EFFECT.axe
    elseif kind == FIST then
        -- every fist weapon takes both hands; the appearance flag dual_wielding splits the two kinds
        local thingType = g_things.getThingType(weapon:getId(), ThingCategoryItem)
        return thingType:isDualWielding() and EFFECT.fistDual or EFFECT.fistTwoHanded
    end
    return EFFECT.fistBare
end

-- Draws the swing on the target when it is next to the player
function playAttackAnimation(target)
    local player = g_game.getLocalPlayer()
    if not player or not target or not modules.client_options.getOption('showAttackAnimation') then
        return false
    end

    local from, to = player:getPosition(), target:getPosition()
    if not from or not to or from.z ~= to.z then
        return false
    end

    local dx, dy = to.x - from.x, to.y - from.y
    if math.max(math.abs(dx), math.abs(dy)) ~= 1 then
        return false
    end

    local id = getAttackEffect(player)
    if not id then
        return false
    end

    local effect = Effect.create()
    effect:setId(id)
    effect:setPatternDirection(dx, dy)
    g_map.addThing(effect, to, -1)
    return true
end

-- ASSUMED(15.40): the official trigger is not confirmed. The swing is shown when the server reports
-- damage dealt to the attacked creature; misses show nothing and a spell on an adjacent target also counts.
local function onDamageDealt(_, message)
    local target = g_game.getAttackingCreature()
    if not target or not message:find('due to your', 1, true) then
        return
    end

    if not message:lower():find(target:getName():lower(), 1, true) then
        return
    end

    local now = g_clock.millis()
    if now - lastSwing < MIN_INTERVAL then
        return
    end

    if playAttackAnimation(target) then
        lastSwing = now
    end
end

function init()
    registerMessageMode(MessageModes.DamageDealed, onDamageDealt)
end

function terminate()
    unregisterMessageMode(MessageModes.DamageDealed, onDamageDealt)
end

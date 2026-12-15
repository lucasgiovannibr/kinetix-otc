-- Melee attack animation (official option "Show Melee Attack Animation").
-- See docs/funcionalidades/animacao-de-ataque/analise.md

-- 0x93 type 3 says who was hit and with what: client.exe 15.40 (FUN_1406e3940) draws the swing on the creature, turned
-- away from the own character. Canary never sends it, so without it the swing is worked out from the damage message.

-- Official effects of the 15.40 appearances, one per weapon kind
local EFFECT = { sword = 304, club = 305, axe = 306, fistTwoHanded = 307, fistDual = 308, fistBare = 309 }

-- Byte of the 0x93 type 3; any other value shows nothing
local SWING = { EFFECT.sword, EFFECT.club, EFFECT.axe, EFFECT.fistBare, EFFECT.fistTwoHanded, EFFECT.fistDual }

-- Item categories returned by getWeaponType()
local AXE, CLUB, DISTANCE, SWORD, WAND, FIST = 17, 18, 19, 20, 21, 27

local MIN_INTERVAL = 1500
local lastSwing = 0
local serverSwings = false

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

function addSwing(id, position, dx, dy)
    local effect = Effect.create()
    effect:setId(id)
    effect:setPatternDirection(dx, dy)
    g_map.addThing(effect, position, -1)
end

-- 0x93 type 3
function onMeleeSwing(creature, weapon)
    serverSwings = true
    local player = g_game.getLocalPlayer()
    local id = SWING[weapon]
    if not id or not player or not modules.client_options.getOption('showAttackAnimation') then
        return
    end
    local from, to = player:getPosition(), creature:getPosition()
    if from and to then
        addSwing(id, to, to.x - from.x, to.y - from.y)
    end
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

    addSwing(id, to, dx, dy)
    return true
end

-- Only while the server has not sent a 0x93 type 3: the swing is shown when it reports damage dealt to the attacked
-- creature; misses show nothing and a spell on an adjacent target also counts.
local function onDamageDealt(_, message)
    if serverSwings then
        return
    end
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

local function onGameStart()
    serverSwings = false
end

function init()
    connect(g_game, { onMeleeSwing = onMeleeSwing, onGameStart = onGameStart })
    registerMessageMode(MessageModes.DamageDealed, onDamageDealt)
end

function terminate()
    disconnect(g_game, { onMeleeSwing = onMeleeSwing, onGameStart = onGameStart })
    unregisterMessageMode(MessageModes.DamageDealed, onDamageDealt)
end

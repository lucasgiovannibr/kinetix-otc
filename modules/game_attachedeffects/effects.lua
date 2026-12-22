--[[
    register(id, name, thingId, thingType, config)
    config = {
        speed, disableWalkAnimation, shader, drawOnUI, opacity
        duration, loop, transform, hideOwner, followOwner, size{width, height}
        sheet{directions, layers} (image with 4 columns: north, east, south, west; and/or 2 rows: behind, in front),
        icon (shown in the lists: the path of a picture or, of the image itself, {x, y, width, height}),
        offset{x, y, onTop}, dirOffset[dir]{x, y, onTop},
        light { color, intensity}, drawOrder(only for tiles),
        bounce{minHeight, height, speed},
        pulse{minHeight, height, speed},
        fade{start, end, speed}

        onAttach, onDetach
    }
]]
--
AttachedEffectManager.register(1, 'Spoke Lighting', 12, ThingCategoryEffect, {
    speed = 0.5,
    onAttach = function(effect, owner)
        print('onAttach: ', effect:getId(), owner:getName())
    end,
    onDetach = function(effect, oldOwner)
        print('onDetach: ', effect:getId(), oldOwner:getName())
    end
})

-- Use the paperdoll system instead of attachedEffect for this kind of attachment, it’s more consistent.
AttachedEffectManager.register(2, 'Bat Wings', 307, ThingCategoryCreature, {
    speed = 5,
    disableWalkAnimation = true,
    shader = 'Outfit - Rainbow',
    followOwner = true,
    dirOffset = {
        [North] = { 0, -10, true },
        [East] = { 5, -5 },
        [South] = { -5, 0 },
        [West] = { -10, -5, true }
    }
})

AttachedEffectManager.register(3, 'Angel Light', 50, ThingCategoryEffect, {
    opacity = 0.5,
    drawOnUI = false
})

AttachedEffectManager.register(4, 'Four Angel Light', 0, 0, {
    onAttach = function(effect, owner)
        local angelLight = g_attachedEffects.getById(3)
        local angelLight1 = angelLight:clone()
        local angelLight2 = angelLight:clone()
        local angelLight3 = angelLight:clone()
        local angelLight4 = angelLight:clone()

        angelLight1:setOffset(-50, 50, true)
        angelLight2:setOffset(50, 50, true)
        angelLight3:setOffset(50, -50, true)
        angelLight4:setOffset(-50, -50, true)

        effect:attachEffect(angelLight1)
        effect:attachEffect(angelLight2)
        effect:attachEffect(angelLight3)
        effect:attachEffect(angelLight4)
    end
})

AttachedEffectManager.register(5, 'Transform', 40, ThingCategoryCreature, {
    transform = true,
    duration = 5000,
    onAttach = function(effect, owner)
        local e = Effect.create()
        e:setId(7)
        owner:getTile():addThing(e)
    end,
    onDetach = function(effect, oldOwner)
        local e = Effect.create()
        e:setId(50)
        oldOwner:getTile():addThing(e)
    end
})

AttachedEffectManager.register(6, 'Lake Monster', 34, ThingCategoryEffect, {
    hideOwner = true,
    duration = 1500,
    -- loop = 1,
    onDetach = function(effect, oldOwner)
        local e = Effect.create()
        e:setId(54)
        oldOwner:getTile():addThing(e)
    end
})

AttachedEffectManager.register(7, 'Pentagram Aura', '/images/game/effects/pentagram', ThingExternalTexture, {
    size = { 128, 128 },
    offset = { 50, 45 }
})

AttachedEffectManager.register(8, 'Ki', '/images/game/effects/ki', ThingExternalTexture, {
    size = { 140, 110 },
    offset = { 60, 75, true },
    pulse = { 0, 50, 3000 },
    --fade = { 0, 100, 1000 },
})

AttachedEffectManager.register(9, 'Thunder', '/images/game/effects/thunder', ThingExternalTexture, {
    loop = 1,
    offset = { 215, 230 }
})

AttachedEffectManager.register(10, 'Dynamic Effect', 0, 0, {
    duration = 500,
    onAttach = function(effect, owner)
        local spriteSize = g_gameConfig.getSpriteSize()
        local length = 3

        local missile = AttachedEffect.create(38, ThingCategoryMissile)
        missile:setDuration(effect:getDuration())
        missile:setDirection(5)
        missile:setOffset(spriteSize * length, 0)
        missile:setBounce(0, 15, 1000)
        missile:move(Position.translated(owner:getPosition(), -length, 0), owner:getPosition())
        effect:attachEffect(missile)

        missile = AttachedEffect.create(38, ThingCategoryMissile)
        missile:setDuration(effect:getDuration())
        missile:setDirection(3)
        missile:setOffset(-(spriteSize * length), 0)
        missile:setBounce(0, 15, 1000)
        missile:move(Position.translated(owner:getPosition(), length, 0), owner:getPosition())

        effect:attachEffect(missile)
    end,
    onDetach = function(effect, oldOwner)
        local e = Effect.create()
        e:setId(50)
        oldOwner:getTile():addThing(e)
    end
})

AttachedEffectManager.register(11, 'Bat', 307, ThingCategoryCreature, {
    speed = 0.5,
    offset = { 0, 0 },
    bounce = { 20, 20, 2000 }
})

-- The "Astral" set, drawn by tools/gen_astral_set.py (the shader of the set is 'Outfit - Starlight', in game_shaders).
-- The offsets put the ground under the creature, in each image, over the feet of the outfits.
AttachedEffectManager.register(12, 'Astral Wings', '/images/game/effects/astral-wings', ThingExternalTexture, {
    sheet = { directions = true, layers = true },
    icon = { 268, 2, 104, 104 },
    offset = { 68, 73 },
    followOwner = true
})

AttachedEffectManager.register(13, 'Astral Circle', '/images/game/effects/astral-aura', ThingExternalTexture, {
    offset = { 27, 25 },
    light = { color = 59, intensity = 3 }
})

AttachedEffectManager.register(14, 'Astral Orbit', '/images/game/effects/astral-orbit', ThingExternalTexture, {
    sheet = { layers = true },
    icon = '/images/game/effects/astral-orbit-icon',
    offset = { 42, 41 },
    followOwner = true
})

-- The medieval set, drawn by tools/gen_vocation_set.py: dragon wings and, for each vocation, an aura and an effect
-- (the shader of the set is 'Outfit - Embers', in game_shaders).
for id, wings in pairs({ [15] = { 'Dragon Wings', 'dragon-wings' }, [16] = { 'Frost Dragon Wings', 'frost-dragon-wings' } }) do
    AttachedEffectManager.register(id, wings[1], '/images/game/effects/' .. wings[2], ThingExternalTexture, {
        sheet = { directions = true, layers = true },
        icon = { 300, 30, 64, 64 },
        offset = { 68, 73 },
        followOwner = true
    })
end

for id, piece in pairs({
    -- auras: on the ground, under the wings
    [17] = { 'Ring of Fire', 'fire-ring', light = { color = 198, intensity = 3 } },
    [18] = { 'Crown of Thorns', 'thorn-ring', light = { color = 24, intensity = 2 } },
    [19] = { 'Chains of War', 'chain-ring' },
    [20] = { 'Holy Sun', 'holy-sun', light = { color = 206, intensity = 3 } },
    -- effects: they turn around the body
    [21] = { 'Fireballs', 'fireballs', follow = true, light = { color = 198, intensity = 2 } },
    [22] = { 'Ice Shards', 'ice-shards', follow = true },
    [23] = { 'Dancing Weapons', 'weapons', follow = true },
    [24] = { 'Holy Arrows', 'holy-arrows', follow = true }
}) do
    local image = '/images/game/effects/' .. piece[2]
    AttachedEffectManager.register(id, piece[1], image, ThingExternalTexture, {
        sheet = { layers = true },
        icon = image .. '-icon',
        offset = { 42, 41 },
        followOwner = piece.follow,
        light = piece.light
    })
end

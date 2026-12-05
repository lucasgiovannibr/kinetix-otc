-- Aiming of the spells in the 15.40 (Winter Update 2026).
--
-- Every spell cast ends with an aim option in the TALK (g_game.talkAimed). The values are the enum
-- ESpellCastOptionalTargetType of the official client: 0 None, 1 Crosshair, 2 AtMousePosition, 3 AtTargetOrSelf,
-- 4 OnYourself. Options 1 and 2 carry the aimed position. The option is chosen per action button in the "Assign Spell"
-- window (Target Options) and saved with the button.
--   * "direction" spells (waves, beams and sweeps; key aimattarget of the official spells.json): facing direction (0,
--     default), cursor position (2) or target (3).
--   * "position" spells (crossHairTarget of the official spells.json): crosshair (1, default), cursor position (2),
--     target, or the caster without one (3), or the caster (4).
-- Source: spells.json and AssignSpellActionDialog.qml inside client.exe 15.40 (copies in
-- PARSE-CLIENT/dados-protocolo/recursos-exe-1540); option texts from client.en.qm. Not checked against captured traffic.
-- A spell typed in the chat (or cast by an old hotkey) uses the default option of the spell: a crosshair spell opens the
-- crosshair (observed by the user in the official game, 2026-12-05).
-- Clients before 15.40 have no option in the TALK: the position of the "position" spells goes by extended opcode 228
-- (data/scripts/creaturescripts/others/spell_aim.lua of Canary).
--
-- Every cast passes through g_game.talk (action bar, hotkeys and console); the action bar calls castSpell with the
-- option of the button and everything else uses the default of the spell.

local AIM_OPCODE = 228 -- clients before 15.40

AimOption = { Facing = 0, Crosshair = 1, Cursor = 2, Target = 3, Self = 4 }

local KIND_DIRECTION = 'direction'
local KIND_POSITION = 'position'

-- words of the spells that can be aimed
local AIMED_SPELLS = {
    -- waves, beams and sweeps (the 17 spells with aimattarget in the official spells.json)
    ['exevo vis hur'] = { name = 'Energy Wave', kind = KIND_DIRECTION },
    ['exevo flam hur'] = { name = 'Fire Wave', kind = KIND_DIRECTION },
    ['exevo vis lux'] = { name = 'Energy Beam', kind = KIND_DIRECTION },
    ['exevo gran vis lux'] = { name = 'Great Energy Beam', kind = KIND_DIRECTION },
    ['exevo gran flam hur'] = { name = 'Great Fire Wave', kind = KIND_DIRECTION },
    ['exevo max mort'] = { name = 'Great Death Beam', kind = KIND_DIRECTION },
    ['exevo infir flam hur'] = { name = 'Scorch', kind = KIND_DIRECTION },
    ['exevo gran frigo hur'] = { name = 'Strong Ice Wave', kind = KIND_DIRECTION },
    ['exevo tera hur'] = { name = 'Terra Wave', kind = KIND_DIRECTION },
    ['exevo frigo hur'] = { name = 'Ice Wave', kind = KIND_DIRECTION },
    ['exevo infir frigo hur'] = { name = 'Chill Out', kind = KIND_DIRECTION },
    ['exori min'] = { name = 'Front Sweep', kind = KIND_DIRECTION },
    ['exori infir min'] = { name = 'Lesser Front Sweep', kind = KIND_DIRECTION },
    ['exori mas res'] = { name = 'Balanced Brawl', kind = KIND_DIRECTION },
    ['exori mas pug'] = { name = 'Flurry of Blows', kind = KIND_DIRECTION },
    ['exori gran mas pug'] = { name = 'Greater Flurry of Blows', kind = KIND_DIRECTION },
    ['exori mas nia'] = { name = 'Sweeping Takedown', kind = KIND_DIRECTION },
    -- spells that take a position (the 5 spells with crossHairTarget in the official spells.json)
    ['exevo mort ora'] = { name = 'Death Echo', kind = KIND_POSITION },
    ['exevo tempo mas san'] = { name = 'Divine Grenade', kind = KIND_POSITION },
    ['exori mas amp pug'] = { name = 'Thousand Fist Blows', kind = KIND_POSITION },
    ['exori dir san'] = { name = 'Divine Barrage', kind = KIND_POSITION },
    ['exori dir moe'] = { name = 'Ethereal Barrage', kind = KIND_POSITION },
}

local OPTIONS = {
    [KIND_DIRECTION] = {
        { value = AimOption.Facing, text = 'Cast in facing direction' },
        { value = AimOption.Cursor, text = 'Cast towards cursor position' },
        { value = AimOption.Target, text = 'Cast towards target' },
    },
    [KIND_POSITION] = {
        { value = AimOption.Crosshair, text = 'Cast with crosshair' },
        { value = AimOption.Cursor, text = 'Cast at cursor position' },
        { value = AimOption.Target, text = 'Cast at target' },
        { value = AimOption.Self, text = 'Cast on yourself' },
    },
}

local originalTalk
local waiting = false

local function normalize(text)
    if type(text) ~= 'string' then
        return ''
    end
    return (text:lower():gsub('^%s+', ''):gsub('%s+$', ''))
end

local function hasAimInTalk()
    return g_game.getClientVersion() >= 1540
end

-- Spells with aim options: returns { name, kind } or nil.
function getAimedSpell(words)
    return AIMED_SPELLS[normalize(words)]
end

-- Target Options of a spell for the "Assign Spell" window: a list of { value, text }, or nil when it has none.
function getAimOptions(words)
    local info = getAimedSpell(words)
    if not info then
        return nil
    end
    -- before 15.40 the TALK has no aim option: only the position goes to the server (opcode 228), so the wave and
    -- beam spells have nothing to choose
    if info.kind == KIND_DIRECTION and not hasAimInTalk() then
        return nil
    end
    return OPTIONS[info.kind]
end

-- Option used when the button has none saved (chat, hotkeys, old buttons): facing for waves and beams and crosshair
-- for the spells that take a position.
function getDefaultAimOption(words)
    local info = getAimedSpell(words)
    if not info then
        return nil
    end
    if info.kind == KIND_DIRECTION then
        return AimOption.Facing
    end
    return AimOption.Crosshair
end

-- true when the option is one of the options of that spell
function isValidAimOption(words, option)
    local options = getAimOptions(words)
    if not options then
        return false
    end
    for _, o in ipairs(options) do
        if o.value == option then
            return true
        end
    end
    return false
end

local function sendCast(words, option, position)
    local player = g_game.getLocalPlayer()
    if hasAimInTalk() then
        g_game.talkAimed(words, option, position or (player and player:getPosition()) or { x = 0, y = 0, z = 0 })
        return
    end
    -- before 15.40: the position goes by extended opcode right before the words (position spells only)
    local protocol = g_game.getProtocolGame()
    if protocol and position and getAimedSpell(words) and getAimedSpell(words).kind == KIND_POSITION then
        protocol:sendExtendedOpcode(AIM_OPCODE, string.format('%d,%d,%d,%s', position.x, position.y, position.z, words))
    end
    originalTalk(words)
end

-- Casts the spell with an aim option (nil uses the default of the spell).
function castSpell(text, option)
    local words = normalize(text)
    local info = AIMED_SPELLS[words]
    if not info or not g_game.isOnline() then
        return originalTalk(text)
    end

    local player = g_game.getLocalPlayer()
    if option == nil or not isValidAimOption(words, option) then
        option = getDefaultAimOption(words)
    end

    if option == AimOption.Crosshair then
        -- the next click on the map chooses the position, any other click cancels
        if waiting then
            return
        end
        waiting = true
        modules.game_interface.startSpellAim(function(position)
            waiting = false
            if position then
                sendCast(words, AimOption.Crosshair, position)
            end
        end)
    elseif option == AimOption.Cursor then
        local mapPanel = modules.game_interface.getMapPanel()
        local tile = mapPanel and mapPanel:getTile(g_window.getMousePosition())
        if not tile then
            -- as the official client: with no tile under the cursor nothing is cast
            return
        end
        sendCast(words, AimOption.Cursor, tile:getPosition())
    elseif option == AimOption.Target then
        local target = g_game.getAttackingCreature()
        if info.kind == KIND_POSITION then
            -- the position spells aim at the feet of the target (or of the player without one)
            sendCast(words, AimOption.Target, (target or player):getPosition())
        else
            sendCast(words, AimOption.Target)
        end
    elseif option == AimOption.Self then
        sendCast(words, AimOption.Self, player and player:getPosition())
    else
        sendCast(words, AimOption.Facing)
    end
end

local function aimedTalk(text)
    castSpell(text, nil)
end

function init()
    originalTalk = g_game.talk
    g_game.talk = aimedTalk
end

function terminate()
    if originalTalk then
        g_game.talk = originalTalk
    end
end

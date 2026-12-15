-- Special conditions of the character: the 36 entries of the HUD options page, in the official order.
-- Order, default visibility, texts and icons come from the 15.40 client (FUN_1401fb7b0, FUN_1405b6520, client.en.qm).
-- See docs/funcionalidades/hud/analise.md.
--
-- Each entry is active by one of:
--   bits   bits of 0xA2, the first active one gives the icon of the group
--   skull  skull of the own character
--   field  field of the state table given to getEntry
-- text: short text of the icon; description: text of the options list. Both are translated only when shown.
SpecialConditions = {}

local SHEETS = {
    flags = '/images/game/states/player-state-flags',
    client = '/images/game/states/player-state-flags-client',
    ['rotten-blood'] = '/images/game/states/player-state-flags-rotten-blood',
    playerkiller = '/images/game/states/player-state-playerkiller-flags',
    guildwar = '/images/game/states/player-state-guildwar-flag'
}
local ICON_SIZE = 9
local TOOLTIP_COLUMNS = 70

local HEX_EFFECTS = { 'reduces received healing', 'reduces damage output', 'reduces maximum hit points' }
local HEX_TEXTS = {
    [16] = 'You are suffering from a lesser hex (%s)',
    [17] = 'You are suffering from an intense hex (%s)',
    [18] = 'You are suffering from a greater hex (%s)'
}

local function hexText(bit)
    local effects = {}
    for i = bit - 15, 1, -1 do
        effects[#effects + 1] = tr(HEX_EFFECTS[i])
    end
    return tr(HEX_TEXTS[bit], table.concat(effects, ', '))
end

local GOSHNAR_PENALTIES = {
    { '%s%% chance that a creature teleports near you', '10' },
    { '%s%% chance that a new creature spawns near you if you hit another creature', '0.5' },
    { 'received damage increased by %s%%', '15' },
    { '%s%% chance that a creature will fully heal itself instead of dying', '10' },
    { 'loss of %s%% of your hit points and your mana every %s seconds', '10', '10' }
}

local function goshnarText(bit)
    local count = bit - 20
    local lines = {
        count == 1 and tr("If you are in Goshnar's lairs, you are suffering from the following penalty:") or
            tr("If you are in Goshnar's lairs, you are suffering from %s penalties:", count)
    }
    for i = 1, count do
        local penalty = GOSHNAR_PENALTIES[i]
        lines[#lines + 1] = '- ' .. tr(penalty[1], penalty[2], penalty[3])
    end
    return table.concat(lines, '\n')
end

-- levels 1 to 4 add one penalty each; 5 is the final taint alone and 6 to 9 repeat the four, stronger (FUN_1405b4e40)
local function bakragoreText(level)
    local final = level >= 5
    local count = final and level - 5 or level
    local lines = { tr("Since you are in Bakragore's lairs, you are suffering from the following penalties:") }
    if final then
        lines[#lines + 1] = '- ' ..
            tr('Due to the influence of Bakragore, all penalties are increased, but in return, the loot is improved.')
    end
    local penalties = {
        function() return tr('%s%% chance that a melee foe will switch positions with a nearby character.', final and '9' or '6') end,
        function()
            return tr('%s%% chance that an even more powerful foe will rise from the corpse of a killed monster.',
                final and '9.375' or '6.25')
        end,
        function() return tr('Monsters gain additional abilities.') end,
        function() return tr('Total damage taken by characters is increased by %s%%.', final and '21' or '14') end
    }
    for i = 1, math.min(count, #penalties) do
        lines[#lines + 1] = '- ' .. penalties[i]()
    end
    return table.concat(lines, '\n')
end

-- the reward wall knows which bonuses the account has
local function restingAreaText()
    local rewardWall = modules.game_rewardwall
    return rewardWall and rewardWall.getRestingAreaText and rewardWall.getRestingAreaText() or tr('Resting Area')
end

SpecialConditions.list = {
    {
        id = 'condition_anniversary', name = "Anniversary Calendar", sheet = 'flags', frame = 30,
        bits = { 30 }, visibleHud = true,
        text = "Anniversary Calendar Reward Active",
        description = "A character with this condition benefits from a temporary bonus effect claimed in the Anniversary Calendar. Claiming another temporary bonus replaces any active bonus."
    },
    {
        id = 'condition_poisoned', name = "Poisoned", sheet = 'flags', frame = 0,
        bits = { 0 }, visibleHud = true,
        text = "You are poisoned",
        description = "This condition of the earth damage type can be caused by spells or certain monsters. The total damage dealt by poisons can vary greatly, but any poisoning can be easily removed by using the \"Cure Poison\" spell or the \"Cure Poison Rune\"."
    },
    {
        id = 'condition_burning', name = "Burning", sheet = 'flags', frame = 1,
        bits = { 1 }, visibleHud = true,
        text = "You are burning",
        description = "This is a harmful effect of the fire damage type that causes your character to lose hit points over an extended period of time. Until it ends, a searing flame will appear on your character at regular intervals. The damage dealt by the fire depends on its source. Druids have the magical ability to cure any burning."
    },
    {
        id = 'condition_electrified', name = "Electrified", sheet = 'flags', frame = 2,
        bits = { 2 }, visibleHud = true,
        text = "You are electrified",
        description = "Electrified is a condition of the energy damage type that causes prolonged hit point loss, similar to the burning condition caused by fire. A flash of electrical energy will appear on your character at regular intervals, dealing damage each time it occurs. As with burning, only druids have the power to end this unpleasant condition using the \"Cure Electrification\" spell."
    },
    {
        id = 'condition_Bleeding', name = "Bleeding", sheet = 'flags', frame = 15,
        bits = { 15 }, visibleHud = true,
        text = "You are bleeding",
        description = "Sometimes, creatures inflict heavy wounds on your character that bleed for a certain period of time. While losing blood, your character becomes increasingly weak and loses health points over time. Those who know the \"Cure Bleeding\" spell are fortunate, as they can instantly force the gaping wound to close."
    },
    {
        id = 'condition_Agony', name = "Agony", sheet = 'flags', frame = 27,
        bits = { 27 }, visibleHud = true,
        text = "You are in agony",
        description = "If a character is afflicted with agony, they will continuously take damage over time. There is no way to cure, block or resist this effect - the only option is to endure it until it fades."
    },
    {
        id = 'condition_powerless', name = "Powerless", sheet = 'flags', frame = 28,
        bits = { 28 }, visibleHud = true,
        text = "You are powerless",
        description = "If a character is affected by Powerless, they are unable to cast attack spells or use offensive runes."
    },
    {
        id = 'condition_Rooted', name = "Rooted", sheet = 'flags', frame = 19,
        bits = { 19 }, visibleHud = true,
        text = "You are rooted",
        description = "If a monster casts this powerful spell on your character, your character will be unable to move for a few seconds. This effect cannot be removed."
    },
    {
        id = 'condition_Feared', name = "Feared", sheet = 'flags', frame = 20,
        bits = { 20 }, visibleHud = true,
        text = "You are feared",
        description = "Feared is a condition that certain monsters can cast on you. If you are feared, you temporarily lose control of your character. During this time, your character will run away from the creature that caused the fear. In addition, you cannot cast spells or use any items."
    },
    {
        id = 'condition_drunk', name = "Drunk", sheet = 'flags', frame = 3,
        bits = { 3 }, visibleHud = true,
        text = "You are drunk",
        description = "Taverns in Tibia are popular gathering places where many adventurers enjoy relaxing after their wearisome travels with a pint of cool beer. However, Tibian beer is quite strong, so don't be surprised if your character has trouble walking in a straight line for a while."
    },
    {
        id = 'condition_NewManaShield', name = "Magic Shield", sheet = 'flags', frame = 26,
        bits = { 26, 4 }, visibleHud = true,
        text = "You are protected by a magic shield",
        description = "Another positive spell effect, magic shields protect characters from losing hit points while active by reducing their mana instead. However, if a character's mana is reduced to zero, any further damage will be deducted from their hit points as usual."
    },
    {
        id = 'condition_mentored', name = "Monk's Virtue bonus", sheet = 'flags', frame = 29,
        bits = { 29 }, visibleHud = true,
        text = "You are empowered by the Monk's Virtue",
        description = "A Monk's active Virtue empowers each vocation with a unique bonus that strengthens its primary role - such as healer, damage dealer, tank, or spellcaster - when fighting together in a party. A monk only receives the respective vocation effect while serene."
    },
    {
        id = 'condition_slowed', name = "Slowed", sheet = 'flags', frame = 5,
        bits = { 5 }, visibleHud = true,
        text = "You are paralysed",
        description = "Some creatures or spells may slow your character down. Until the effect ends or is dispelled by healing magic, your character will move much more slowly than usual. However, all other actions - such as casting spells - can still be performed normally."
    },
    {
        id = 'condition_haste', name = "Haste", sheet = 'flags', frame = 6,
        bits = { 6 }, visibleHud = true,
        text = "You are hasted",
        description = "This condition is the direct opposite of the \"Slow\" effect. While it is active, your character will move significantly faster, although other effects - such as hit point regeneration or attack rate - will remain unaffected. Needless to say, this is a desirable condition. Characters can be hasted by spells or special magical items."
    },
    {
        id = 'condition_logout_block', name = "Logout Block", sheet = 'flags', frame = 7,
        bits = { 7 }, hiddenBy = 13, visibleHud = false,
        text = "You may not log out during a fight",
        description = "Characters affected by a logout block cannot log out safely. It occurs when engaging in or being affected by combat actions like attacking, casting offensive spells, or taking damage. The block lasts 60 seconds from the last violent act. Killing another player extends the block to 15 minutes. Wait until the icon disappears before logging out to avoid leaving your character vulnerable."
    },
    {
        id = 'condition_drowning', name = "Drowning", sheet = 'flags', frame = 8,
        bits = { 8 }, visibleHud = true,
        text = "You are drowning",
        description = "Tibia features a special underwater area. Since no one can survive without fresh air, characters will take damage if they walk underwater without the proper equipment. The only way to survive is to leave the water quickly or equip a life-saving diving helmet."
    },
    {
        id = 'condition_freezing', name = "Freezing", sheet = 'flags', frame = 9,
        bits = { 9 }, visibleHud = true,
        text = "You are freezing",
        description = "This condition of the ice damage type is caused by the freezing breath of certain monsters. It causes your character to lose hit points at regular intervals over an extended period. There is no medicine to cure it, but if you're near a priest, you can ask them to heal you."
    },
    {
        id = 'condition_dazzled', name = "Dazzled", sheet = 'flags', frame = 10,
        bits = { 10 }, visibleHud = true,
        text = "You are dazzled",
        description = "If your character is marked as dazzled, a holy light has just struck with pitiless force. Similar to being electrified, your character will lose a decreasing amount of hit points a few times. This condition, caused by the holy damage type, has no remedy - your only options are to wait it out or seek healing from a nearby priest."
    },
    {
        id = 'condition_cursed', name = "Cursed", sheet = 'flags', frame = 11,
        bits = { 11 }, visibleHud = true,
        text = "You are cursed",
        description = "Have your health potions and healing spells ready whenever a creature curses you. If your character is affected by this special condition of the death damage type, a black cloud will literally hang over their head. For a considerable time, they will lose an increasing amount of hit points at regular intervals. Only paladins, as masters of holy magic, are able to cure a character of a curse."
    },
    {
        id = 'condition_strengthened', name = "Strengthened", sheet = 'flags', frame = 12,
        bits = { 12 }, visibleHud = false,
        text = "You are strengthened",
        description = "This condition is caused by various spells. Whenever such a spell is cast, one or more of the character's skills are temporarily increased. This condition is commonly found in parties where characters, depending on their vocation, can raise the magic level, hit point regeneration, weapon skills or shielding of party members."
    },
    {
        id = 'condition_RedSwords', name = "Protection Zone Block", sheet = 'flags', frame = 13,
        bits = { 13 }, visibleHud = false,
        text = "You may not logout or enter a protection zone",
        description = "A protection zone block is always accompanied by a logout block. If your character attacks another character first, they will not only be unable to log out but also unable to enter any protection zones. However, there is no protection zone block when you attack a member of your own party."
    },
    {
        id = 'condition_Pigeon', name = "In Protection Zone", sheet = 'flags', frame = 14,
        bits = { 14 }, visibleHud = false,
        text = "You are within a protection zone",
        description = "Whenever characters are standing in a protection zone, they cannot perform any aggressive actions. At the same time, they are safe there, as creatures and other characters cannot attack them."
    },
    {
        id = 'condition_restingarea', name = "Resting Area", sheet = 'client', frame = 0,
        field = 'resting', visibleHud = false,
        text = restingAreaText,
        description = "Certain protection areas, such as houses, temples, or depots, are also considered resting areas. When a character is in a resting area, one of these small symbols will be active. Just like in a protection zone, characters cannot perform any aggressive actions. In addition, they are safe from attacks by creatures or other characters.\n\nCharacters who have reached at least daily reward streak 2 will benefit from a resting bonus, such as mana or hit point regeneration, while in a resting area."
    },
    {
        id = 'condition_LesserHex', name = "Lesser Hex", sheet = 'flags', frame = 16,
        bits = { 16 }, visibleHud = true,
        text = hexText,
        description = "A character affected by a lesser hex receives reduced healing. This makes it harder to recover hit points from spells, potions, or other sources."
    },
    {
        id = 'condition_IntenseHex', name = "Intense Hex", sheet = 'flags', frame = 17,
        bits = { 17 }, visibleHud = true,
        text = hexText,
        description = "An intense hex reduces the healing a character receives and also lowers the damage they deal. This weakens both survivability and combat performance."
    },
    {
        id = 'condition_GreaterHex', name = "Greater Hex", sheet = 'flags', frame = 18,
        bits = { 18 }, visibleHud = true,
        text = hexText,
        description = "A greater hex significantly weakens a character by reducing their maximum hit points, in addition to lowering healing received and damage dealt, as with the lesser and intense hexes."
    },
    {
        id = 'condition_curse', name = "Goshnar's Taint", sheet = 'flags', frame = 25,
        bits = { 25, 24, 23, 22, 21 }, visibleHud = false,
        text = goshnarText,
        description = "Depending on how many bosses a character has defeated in Goshnar's Lair, they will suffer from one to five penalties:\n- There is a chance that a monster will teleport near you.\n- There is a small chance that a new creature will spawn near you when you hit another creature.\n- You receive increased damage.\n- There is a moderate chance that a creature will fully heal itself instead of dying.\n- You lose 10%% of your hit points and mana every 5 seconds."
    },
    {
        id = 'condition_taints', name = "Bakragore's Taint", sheet = 'rotten-blood', frame = 8,
        field = 'taint', visibleHud = false,
        text = bakragoreText,
        description = "Depending on how many taints a character has in Bakragore's lairs, they will suffer from up to four penalties:\n- Certain melee creatures may switch places with nearby characters.\n- Upon death, a monster may spawn a stronger foe from its corpse.\n- Monsters gain additional abilities.\n- Characters take increased damage from all sources.\n\nA fifth taint can be gained by defeating Bakragore, granting enhanced experience and loot without penalties and enabling essence drops from his progeny.\n\nTaint level is based on the party member with the fewest taints. To gain a taint, a character must match this minimum, not yet have the boss's taint and deal damage during the fight. Each taint also improves loot and experience."
    },
    {
        id = 'skullyellow', name = "Yellow Skull", sheet = 'playerkiller', frame = 0,
        skull = 1, visibleHud = true,
        text = "You may be attacked by other players",
        description = "This skull is somewhat special because it is not visible to all players on the screen. You will only see it if your character was attacked or damaged by another character while your own character was marked with a skull. This indicates your right to defend yourself, even while being marked.\nKilling a character with a yellow skull does not count as a \"unjustified\" kill, just like any other kill of a marked character. Similar to a white skull, a yellow skull remains active as long as the logout block is in effect. If the character continues to perform offensive actions while marked with a yellow skull, the duration of the skull, the logout block and the connected protection zone block will be extended."
    },
    {
        id = 'skullgreen', name = "Party Mode", sheet = 'playerkiller', frame = 1,
        skull = 2, visibleHud = true,
        text = "You are a member of a party",
        description = "While in a party, your character cannot accidentally harm party members with any attacks, such as area spells. Party members can also benefit from shared experience and access to certain party-exclusive spells."
    },
    {
        id = 'skullwhite', name = "White Skull", sheet = 'playerkiller', frame = 2,
        skull = 3, visibleHud = true,
        text = "You have attacked an unmarked player",
        description = "A character marked with a white skull has recently attacked or killed an unmarked character. This mark is visible to all players and remains active as long as the logout block is in effect. If the character continues to perform offensive actions while marked, the duration of the white skull, the logout block and the protection zone block will be extended."
    },
    {
        id = 'skullred', name = "Red Skull", sheet = 'playerkiller', frame = 3,
        skull = 4, visibleHud = true,
        text = "You have killed too many unmarked players",
        description = "A red skull marks a character who has killed or assisted in killing too many unmarked players. While marked, the character will drop all items upon death, even with blessings or an Amulet of Loss. The red skull lasts 30 days and resets if further unjustified kills occur during this time."
    },
    {
        id = 'skullblack', name = "Black Skull", sheet = 'playerkiller', frame = 4,
        skull = 5, visibleHud = true,
        text = "You have excessively killed unmarked players",
        description = "A character with a black skull has committed too many unjustified kills while already marked with a red skull. While marked, the character drops all items upon death, cannot attack unmarked characters and cannot use the expert mode Red Fist. They receive full damage in PvP and will revive with only 40 hit points and 0 mana. The black skull lasts 45 days and is reset if the character continues to gain unjustified points during this time."
    },
    {
        id = 'skullorange', name = "Orange Skull", sheet = 'playerkiller', frame = 5,
        skull = 6, visibleHud = true,
        text = "You may suffer revenge from your former victim",
        description = "An orange skull is only visible to the character who was killed unjustified and to the killer. It appears when your character has been killed unjustified by another player and lasts for 7 days. If you kill a character marked with an orange skull, the kill does not count as unjustified. However, attacking them still results in a yellow skull and a protection zone block. The orange skull disappears either after 7 days or once you have taken revenge for each unjustified kill received within that time."
    },
    {
        id = 'emblem', name = "In Guild War", sheet = 'guildwar', frame = 0,
        field = 'guildWar', visibleHud = false,
        text = "You are involved in a guild war",
        description = "If your character is part of an active guild war, they will receive a protection zone block when attacking enemies. Kills against the same enemy count up to five times within 24 hours. Characters not involved in the war cannot heal or buff your character if they were recently damaged by a member of the opposing guild."
    },
    {
        id = 'condition_hungry', name = "Hungry", sheet = 'client', frame = 1,
        field = 'hungry', visibleHud = false,
        text = "You are hungry",
        description = "Characters who are hungry regenerate hit points and mana more slowly. To fill your character's stomach, look for something edible, such as an apple, bread, or ham. There are plenty of things in Tibia that your character can eat. Check out stores, search bushes, bake your own bread or cake, or defeat creatures to find some delicacies."
    }
}

local byId = {}
for _, condition in ipairs(SpecialConditions.list) do
    byId[condition.id] = condition
end

function SpecialConditions.get(id)
    return byId[id]
end

local function hasBit(states, bit)
    return Player.isStateActive(states, 2 ^ bit)
end

-- state: { states = 0xA2 bits, taint = level 0-9, skull, guildWar, resting, hungry }
-- returns the icon frame and the value given to the text, or nil when the condition is not active
function SpecialConditions.getActive(condition, state)
    if condition.hiddenBy and hasBit(state.states, condition.hiddenBy) then
        return nil
    end
    if condition.bits then
        for _, bit in ipairs(condition.bits) do
            if hasBit(state.states, bit) then
                return bit, bit
            end
        end
        return nil
    end
    if condition.skull then
        return state.skull == condition.skull and condition.frame or nil
    end
    local value = state[condition.field]
    if condition.field == 'taint' then
        -- one icon per level
        return value and value >= 1 and value <= 9 and value - 1 or nil, value
    end
    return value and condition.frame or nil
end

-- breaks the long texts in lines: the tooltip box grows with the text
local function wrap(text)
    local lines = {}
    for paragraph in (text .. '\n'):gmatch('(.-)\n') do
        local line = ''
        for word in paragraph:gmatch('%S+') do
            if line ~= '' and #line + 1 + #word > TOOLTIP_COLUMNS then
                lines[#lines + 1] = line
                line = word
            else
                line = line == '' and word or line .. ' ' .. word
            end
        end
        lines[#lines + 1] = line
    end
    return table.concat(lines, '\n')
end

function SpecialConditions.getName(condition)
    return tr(condition.name)
end

function SpecialConditions.getText(condition, value)
    if type(condition.text) == 'function' then
        return wrap(condition.text(value))
    end
    return wrap(tr(condition.text))
end

function SpecialConditions.getDescription(condition)
    return wrap(tr(condition.description))
end

function SpecialConditions.applyIcon(widget, condition, frame)
    widget:setImageSource(SHEETS[condition.sheet])
    widget:setImageClip(string.format('%d 0 %d %d', (frame or condition.frame) * ICON_SIZE, ICON_SIZE, ICON_SIZE))
end

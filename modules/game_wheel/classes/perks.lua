-- Conviction perks of the 15.40 Wheel of Destiny: the augmented spells and the special perks of each
-- vocation, as shown by the official Wheel of Destiny planner. The slices of an augmented spell come
-- in pairs: spell_1 in 6 and 21, spell_2 in 8 and 29, spell_3 in 11 and 26, spell_4 in 13 and 24,
-- spell_5 in 16 and 31. The first effect needs one of the two slices filled, the second needs both.
GemPerks = {}

-- spells[vocation][n] = { name, short name, first effect, second effect }
GemPerks.SPELLS = {
    [KNIGHT] = {
        { 'Front Sweep', '+40% Base Damage', 'Expanded Shape' },
        { 'Shield Slam', 'Adds 15% life leech to this spell', '-25% damage from the next hostile auto attack' },
        { 'Groundshaker', '-2s Cooldown', '+12.5% Base Damage' },
        { 'Intense Wound Cleansing', '+125% Base Healing', '-60s Cooldown' },
        { 'Fierce Berserk', '-30 Mana Cost', '+10% Base Damage' }
    },
    [PALADIN] = {
        { 'Ethereal Barrage', 'Adds 10% life leech to this spell', 'Adds 10% critical hit chance for this spell.' },
        { 'Strong Ethereal Spear', '-2s Cooldown', '+380% Base Damage' },
        { 'Divine Dazzle', 'Jumps to +2 additional targets', 'Duration increased; -8s Cooldown' },
        { 'Divine Barrage', '+8% Base Damage', '+12% Base Damage' },
        { 'Divine Caldera', '-20 Mana Cost', '+10% Base Damage' }
    },
    [SORCERER] = {
        { 'Focus Spells', "+5% Base Damage for Hell's Core and Rage of the Skies",
            "-4s Cooldown; Focus secondary group cooldown -4s for Hell's Core and Rage of the Skies" },
        { 'Special Spells', '-4s Cooldown for Lightning, Strong Energy Strike and Strong Flame Strike',
            '+50% Base Damage for Lightning, Strong Energy Strike and Strong Flame Strike' },
        { 'Death Echo', '-2s Cooldown', '+12% Base Damage' },
        { 'Energy Wave', 'Affected area enlarged', '+10% Base Damage' },
        { 'Great Fire Wave', 'Adds 15% critical extra damage for this spell.', '+5% Base Damage' }
    },
    [DRUID] = {
        { 'Forked Spells', '-2s Cooldown for Forked Thorns and Forked Glacier',
            'Jumps to +1 additional target for Forked Thorns and Forked Glacier' },
        { 'Mass Healing', '+4% Base Healing', 'Affected area enlarged' },
        { 'Heal Friend', '+4% Base Healing', '+6% Base Healing' },
        { 'Terra Wave', '+6.5% Base Damage', 'Adds 10% life leech to this spell' },
        { 'Strong Ice Wave', '+6% Base Damage', 'Expanded Shape' }
    },
    [MONK] = {
        { 'Chained Penance', 'Jumps to +1 additional target', '+18% Base Damage' },
        { 'Mass Spirit Mend', '+8% Base Healing', '-4s Cooldown' },
        { 'Mystic Repulse', '-4s Cooldown', '+60% Base Damage' },
        { 'Flurry of Blows', 'Range increased by 1', '+15% Base Damage' },
        { 'Thousand Fist Blows', 'Adds 40% critical extra damage for this spell.', '-4s Cooldown' }
    }
}

-- specials[vocation][1] is in slice 1 (200 points), specials[vocation][2] in slice 36
GemPerks.SPECIALS = {
    [KNIGHT] = {
        { 'Battle Instinct', 'Gain +6 shielding and +1 sword / axe / club fighting when 5 creatures are on adjacent squares. For each additional creature, up to a maximum of 8, you get +6 shielding and +1 sword / axe / club fighting more.' },
        { 'Battle Healing', 'Healing Spells have 10% increased healing. This bonus is doubled when wearing a shield.' }
    },
    [PALADIN] = {
        { 'Positional Tactics', 'Gain +3 distance fighting while no monster is within 1 squares. Otherwise gain +3 holy magic level and +3 healing magic level.' },
        { 'Ballistic Mastery', 'The critical extra damage for attacks with a crossbow is increased by 10%. While wielding a bow your attacks and spells have +4% physical and holy pierce.' }
    },
    [SORCERER] = {
        { 'Runic Mastery', 'If you use a rune, you have a 25% chance of increasing your magic level by 10%, or by 20% if you use a rune that can be created by your vocation.' },
        { 'Focus Mastery', 'Increases the damage of your next damage spell by 35% within 12 seconds after casting a focus spell. Reduces the primary cooldown by 2 seconds.' }
    },
    [DRUID] = {
        { 'Healing Link', "If you heal someone with Nature's Embrace or Heal Friend, you also heal yourself for 25% of the applied healing." },
        { 'Runic Mastery', 'If you use a rune, you have a 25% chance of increasing your magic level by 10%, or by 20% if you use a rune that can be created by your vocation.' }
    },
    [MONK] = {
        { 'Guiding Presence', 'Gain an aura that shares your mantra with members of your group and increases your passive party bonuses by 33%.' },
        { 'Sanctuary', 'Your damage and healing with attacks, spells and runes is increased by 10% when hitting adjacent targets. Additionaly consuming Harmony creates a field lasting 5 seconds, increasing your damage and healing done by 2% for each Harmony consumed.' }
    }
}

local ACTIVE = '#C0C0C0'
local INACTIVE = '#707070'
local TOOLTIP = '#3F3F3F'

-- the global setStringColor is replaced by other modules: the colored text is built here
local function addColored(t, text, color)
    table.insert(t, text)
    table.insert(t, color)
end

-- { text, color, ... } as the "{text, color}" string of UIWidget:setColoredText
function coloredPerkText(parts)
    local out = {}
    for i = 1, #parts, 2 do
        table.insert(out, '{' .. parts[i] .. ', ' .. parts[i + 1] .. '}')
    end
    return table.concat(out)
end

-- tooltip of a perk: plain text or colored parts (g_tooltip.parseColoreDisplay reads "[color=#rrggbb]text[/color]")
-- every text of the panels and tooltips goes through here when it is drawn: the tables stay in English, which is also
-- the key the lists are grouped by. Their plain "%" signs are escaped, because tr() formats the text
function wheelText(text)
    if type(text) ~= 'string' or not text:find('%a%a') then
        return text
    end
    local indent, spell = text:match('^(%s*)Aug%. (.+)$')
    if spell then
        return indent .. tr('Aug. %s', spell)
    end
    local name
    indent, name = text:match('^(  )(%u.*)$') -- resistances under "Resistances:"
    if name then
        return indent .. tr(name)
    end
    return tr((text:gsub('%%', '%%%%')))
end

function setPerkTooltip(widget, tooltip)
    if type(tooltip) ~= 'table' then
        widget:parseColoreDisplayToolTip(nil)
        widget:setTooltip(wheelText(tooltip))
        return
    end
    local out = {}
    for i = 1, #tooltip, 2 do
        local color = tooltip[i + 1] == 'white' and '#ffffff' or tooltip[i + 1]
        table.insert(out, '[color=' .. color .. ']' .. (tooltip.translated and tooltip[i] or wheelText(tooltip[i])) .. '[/color]')
    end
    widget:setTooltip(nil)
    widget:parseColoreDisplayToolTip(table.concat(out))
end

-- icon-augmentation1/2 (active and inactive) of the official client: glyphs of the "Verdana Bold-11px-wheel" fonts
local AUGMENT_ICONS = { { on = '\185', off = '\178' }, { on = '\186', off = '\179' } }

local function wrap(text, width)
    local lines, line = {}, ''
    for word in text:gmatch('%S+') do
        if #line > 0 and #line + #word + 1 > width then
            table.insert(lines, line)
            line = word
        else
            line = #line > 0 and (line .. ' ' .. word) or word
        end
    end
    if #line > 0 then
        table.insert(lines, line)
    end
    return table.concat(lines, '\n')
end

local function spellNumber(conviction)
    return tonumber(conviction:match('^spell_(%d)$'))
end

local function specialNumber(conviction)
    return tonumber(conviction:match('^special_(%d)$'))
end

local function unlocked(attribute, both)
    if both then
        return WheelOfDestiny.isLitFull(attribute[1]) and WheelOfDestiny.isLitFull(attribute[2])
    end
    return WheelOfDestiny.isLitFull(attribute[1]) or WheelOfDestiny.isLitFull(attribute[2])
end

-- the text of an augmented spell: its name, then the effect of each stage (I and II)
local function spellText(index, forTooltip)
    local bonus = WheelBonus[index - 1]
    local spell = GemPerks.SPELLS[WheelOfDestiny.vocationId][spellNumber(bonus.conviction)]
    local attribute = WheelConsts[bonus.conviction]
    local filled = WheelOfDestiny.pointInvested[index] >= bonus.maxPoints
    local t = {}
    addColored(t, tr('Augmented %s', spell[1]) .. '\n', forTooltip and TOOLTIP or (filled and ACTIVE or INACTIVE))
    for stage = 1, 2 do
        local on = unlocked(attribute, stage == 2)
        local color = forTooltip and (on and 'white' or TOOLTIP) or (on and ACTIVE or INACTIVE)
        if forTooltip then -- the tooltip font has no such glyphs
            addColored(t, stage == 1 and 'I' or 'II', color)
        else -- white: the icon keeps its own colours
            addColored(t, AUGMENT_ICONS[stage][on and 'on' or 'off'], '#ffffff')
        end
        addColored(t, ': ' .. (forTooltip and wrap(wheelText(spell[stage + 1]), 60) or wheelText(spell[stage + 1])) .. (stage == 1 and '\n' or ''), color)
    end
    return t
end

local function specialText(index)
    local special = GemPerks.SPECIALS[WheelOfDestiny.vocationId][specialNumber(WheelBonus[index - 1].conviction)]
    return special[1] .. '\n' .. wrap(wheelText(special[2]), 31)
end

local function masteryText(index)
    local name = getPassiveInfo(WheelBonus[index - 1].domain):match('^[^\n]+')
    -- one paragraph: the Selection panel wraps it (the fixed line breaks did not fit its width)
    return '+' .. GemVessels.MASTERY_POINTS .. ' Revelation Mastery ' .. name .. '\n' ..
        (tr(GemVessels.MASTERY_TEXT):gsub('\n', ' '))
end

-- called once, after every class file was loaded
function GemPerks.install()
    local convictionBonus = getConvictionBonus
    getConvictionBonus = function(index, fullMessage)
        local conviction = WheelBonus[index - 1].conviction
        if spellNumber(conviction) then
            return spellText(index, false)
        elseif specialNumber(conviction) then
            return specialText(index)
        elseif conviction == 'mastery' then
            return masteryText(index)
        end
        return convictionBonus(index, fullMessage)
    end

    local convictionTooltip = getConvictionBonusTooltip
    getConvictionBonusTooltip = function(index)
        local conviction = WheelBonus[index - 1].conviction
        if spellNumber(conviction) then
            return spellText(index, true)
        elseif specialNumber(conviction) then
            return specialText(index)
        elseif conviction == 'mastery' then
            return masteryText(index)
        end
        return convictionTooltip(index)
    end

    local convictionPerks = getConvictionPerks
    getConvictionPerks = function()
        local perks = convictionPerks()
        local vocation = WheelOfDestiny.vocationId
        for n = 1, 5 do
            perks[WheelConvictionOrder['spell_' .. n]] = nil
        end
        for n = 1, 4 do
            perks[WheelConvictionOrder['special_' .. n]] = nil
        end

        for id, bonus in pairs(WheelBonus) do
            local index = id + 1
            local filled = WheelOfDestiny.isLit(index) and WheelOfDestiny.pointInvested[index] == bonus.maxPoints
            local spell = spellNumber(bonus.conviction)
            local special = specialNumber(bonus.conviction)
            if filled and spell then
                local key = WheelConvictionOrder[bonus.conviction]
                local entry = perks[key] or { perk = 'Aug. ' .. GemPerks.SPELLS[vocation][spell][1], points = 0 }
                entry.points = entry.points + 1
                entry.stringPoint = entry.points == 1 and 'I' or 'II'
                entry.tooltip = spellText(index, true)
                perks[key] = entry
            elseif filled and special and special <= 2 then
                local text = GemPerks.SPECIALS[vocation][special]
                perks[WheelConvictionOrder[bonus.conviction]] = { perk = text[1], tooltip = wrap(wheelText(text[2]), 40) }
            end
        end
        return perks
    end
end

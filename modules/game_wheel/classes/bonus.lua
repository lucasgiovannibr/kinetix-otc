-- official text (client.en.qm 15.40): level points, points from mods, maximum from mods, bonus points
WheelPointTooltip = "From level 51 onwards, you receive one promotion point with each level, of which you currently have %s.\n\nFor each fully enhanced mod, you receive another promotion point. This currently gives you %s out of a maximum of %s points.\n\nCertain rare items, special game accomplishments, and rewards in the Hunting Task Shop can also earn you bonus promotion points, of which you currently have %s"

-- the parts that follow the header, as SkillWheelPage.qml adds them (client.en.qm 15.40,
-- skill_wheel_skill_promotion_points_bonus_*_tooltip and _hunting_task_shop_tooltip; <br> and &nbsp; as plain text)
WheelPointShrinesTooltip = "\n- You were rewarded 10 bonus promotion points for earning the achievement \"Path of Insight\"."
WheelPointItemsTooltip = "\n- You have received bonus promotion points by using the following items:\n%s"
WheelPointItemTooltip = "   - %s (%s points)"
WheelPointHuntingTaskTooltip = "\n- You purchased %s bonus promotion point(s) in the Hunting Task Shop."

ConvictionTooltip = "The Conviction Perk is unlocked when the maximum number of\npromotion points for this slice has been assigned.\n\nMost Conviction Perks can be found more than once within the\nWheel of Destiny. When they are unlocked, their effect adds up."
-- the slices that augment a spell explain bonus I and II instead
AugmentationTooltip = "The Conviction Perk is unlocked when the maximum number of\npromotion points for this slice has been assigned.\n\nThere are always two identical Augmentations within the\nWheel of Destiny. Regardless of the order of unlocking, bonus I\nwill always be available before bonus II."

-- colored text as { text, color, text, color, ... }: coloredPerkText and setPerkTooltip (perks.lua) draw it. Local,
-- because the global of this name (gamelib/util.lua) does nothing and left these texts empty
local function setStringColor(t, text, color)
	table.insert(t, text)
	table.insert(t, color)
end

WheelConsts = {
	["lifemana"] = {
		["life"] = {
			[1] = 3, -- Knight
			[2] = 2, -- Paladin
			[3] = 1, -- Sorcerer
			[4] = 1, -- Druid
			[5] = 2, -- Monk
		},
		["mana"] = {
			[1] = 1, -- Knight
			[2] = 3, -- Paladin
			[3] = 6, -- Sorcerer
			[4] = 6, -- Druid
			[5] = 2, -- Monk
		},
	},
	["special_1"] = {
		[1] = {"Battle Instinct", "Gain +6 shielding and +1 sword/axe/club fighting when 5\ncreatures are on adjacent squares.\nFor each additional creature, up to a maximum of 8, you get +6\nshielding and +1 sword/axe/club fighting more."},
		[2] = {"Positional Tatic", "Gain +3 distance fighting while no monster is within 1 squares.\nOtherwise gain +3 holy magic level and +3 healing magic level."},
		[3] = {"Runic Mastery", "If you use a rune, you have a 25% chance of increasing your magic\nlevel by 10%, or by 20% if you use a rune that can be created by\nyour vocation."},
		[4] = {"Healing Link", "If you heal someone with Nature's Embrace or Heal Friend, you\nalso heal yourself for 25% of the applied healing."},
		[5] = {"Guiding Presence", "Gain an aura that shares your mantra with members of your group."},
	},
	["special_2"] = {
		[1] = {"Battle Healing", "Healing spells have 10% increased healing.\nThis bonus is doubled when wearing a shield."},
		[2] = {"Ballistic Mastery", "The critical extra damage for attacks with a crossbow is increased\nby 10%. While wielding a bow your attacks and spells have +4% physical\nand holy pierce."},
		[3] = {"Focus Mastery", "Increases the damage of your next damage spell by 35% within 12\nseconds after casting a focus spell."},
		[4] = {"Runic Mastery", "If you use a rune, you have a 25% chance of increasing your magic\nlevel by 10%, or by 20% if you use a rune that can be created by\nyour vocation."},
		[5] = {"Sanctuary", "Consuming Harmony creates a field lasting 5 seconds, increasing your damage and healing done by 2% for each Harmony consumed."},
	},
	["mitigation"] = 0.075,
	["manaleech"] = 0.25,
	["lifeleech"] = 0.75,
	["health"] = {
		[1] = 3, -- Knight
		[2] = 2, -- Paladin
		[3] = 1, -- Sorcerer
		[4] = 1, -- Druid
		[5] = 2, -- Monk
	},
	["mana"] = {
		[1] = 1, -- Knight
		[2] = 3, -- Paladin
		[3] = 6, -- Sorcerer
		[4] = 6, -- Druid
		[5] = 2, -- Monk
	},
	["skill"] = 1,
	["spell_1"] = {6, 21},
	["spell_2"] = {8, 29},
	["capacity"] = {
		[1] = 5, -- Knight
		[2] = 4, -- Paladin
		[3] = 2, -- Sorcerer
		[4] = 2, -- Druid
		[5] = 5, -- Monk
	},
	["spell_3"] = {11, 26},
	["spell_4"] = {13, 24},
	["spell_5"] = {16, 31},
}

WheelBonus = {
	[0] = {maxPoints = 200, domain = 1, dedication = "lifemana", conviction = "special_1"},
	[1] = {maxPoints = 150, domain = 1, dedication = "mitigation", conviction = "manaleech"},
	[2] = {maxPoints = 100, domain = 1, dedication = "health", conviction = "lifeleech"},
	[3] = {maxPoints = 100, domain = 2, dedication = "mana", conviction = "skill"},
	[4] = {maxPoints = 150, domain = 2, dedication = "health", conviction = "vessel"},
	[5] = {maxPoints = 200, domain = 2, dedication = "lifemana", conviction = "spell_1"},
	[6] = {maxPoints = 150, domain = 1, dedication = "mitigation", conviction = "vessel"},
	[7] = {maxPoints = 100, domain = 1, dedication = "health", conviction = "spell_2"},
	[8] = {maxPoints = 75, domain = 1, dedication = "mana", conviction = "mastery"},
	[9] = {maxPoints = 75, domain = 2, dedication = "capacity", conviction = "vessel"},
	[10] = {maxPoints = 100, domain = 2, dedication = "mana", conviction = "spell_3"},
	[11] = {maxPoints = 150, domain = 2, dedication = "health", conviction = "manaleech"},
	[12] = {maxPoints = 100, domain = 1, dedication = "health", conviction = "spell_4"},
	[13] = {maxPoints = 75, domain = 1, dedication = "mana", conviction = "skill"},
	[14] = {maxPoints = 50, domain = 1, dedication = "capacity", conviction = "vessel"},
	[15] = {maxPoints = 50, domain = 2, dedication = "mitigation", conviction = "spell_5"},
	[16] = {maxPoints = 75, domain = 2, dedication = "capacity", conviction = "mastery"},
	[17] = {maxPoints = 100, domain = 2, dedication = "mana", conviction = "lifeleech"},
	[18] = {maxPoints = 100, domain = 3, dedication = "mitigation", conviction = "manaleech"},
	[19] = {maxPoints = 75, domain = 3, dedication = "health", conviction = "mastery"},
	[20] = {maxPoints = 50, domain = 3, dedication = "mana", conviction = "spell_1"},
	[21] = {maxPoints = 50, domain = 4, dedication = "health", conviction = "vessel"},
	[22] = {maxPoints = 75, domain = 4, dedication = "mitigation", conviction = "skill"},
	[23] = {maxPoints = 100, domain = 4, dedication = "capacity", conviction = "spell_4"},
	[24] = {maxPoints = 150, domain = 3, dedication = "capacity", conviction = "lifeleech"},
	[25] = {maxPoints = 100, domain = 3, dedication = "mitigation", conviction = "spell_3"},
	[26] = {maxPoints = 75, domain = 3, dedication = "health", conviction = "vessel"},
	[27] = {maxPoints = 75, domain = 4, dedication = "mitigation", conviction = "mastery"},
	[28] = {maxPoints = 100, domain = 4, dedication = "capacity", conviction = "spell_2"},
	[29] = {maxPoints = 150, domain = 4, dedication = "mana", conviction = "vessel"},
	[30] = {maxPoints = 200, domain = 3, dedication = "lifemana", conviction = "spell_5"},
	[31] = {maxPoints = 150, domain = 3, dedication = "capacity", conviction = "vessel"},
	[32] = {maxPoints = 100, domain = 3, dedication = "mitigation", conviction = "skill"},
	[33] = {maxPoints = 100, domain = 4, dedication = "capacity", conviction = "manaleech"},
	[34] = {maxPoints = 150, domain = 4, dedication = "mana", conviction = "lifeleech"},
	[35] = {maxPoints = 200, domain = 4, dedication = "lifemana", conviction = "special_2"},
}


local function firstSpellIsUnlocked(attribute)
  return WheelOfDestiny.isLitFull(attribute[1]) or WheelOfDestiny.isLitFull(attribute[2])
end
local function secondSpellIsUnlocked(attribute)
  return WheelOfDestiny.isLitFull(attribute[1]) and WheelOfDestiny.isLitFull(attribute[2])
end

function getDedicationBonus(index)
	local bonus = WheelBonus[index - 1]
	local vocation = WheelOfDestiny.vocationId
	local points = WheelOfDestiny.pointInvested[index]
	if not vocation or vocation == 0 then
		return
	end

	local attribute = WheelConsts[bonus.dedication]
	local vocationAttribute = 0
	if type(attribute) == "table" then
		vocationAttribute = attribute[vocation] or 0
	end

	if bonus.dedication ==  "capacity" then
		return tr("+%d Capacity", points * vocationAttribute)
	elseif bonus.dedication ==  "mana" then
		return tr("+%d Mana", points * vocationAttribute)
	elseif bonus.dedication ==  "health" then
		return tr("+%d Hit Points", points * vocationAttribute)
	elseif bonus.dedication ==  "mitigation" then
		return tr("%.2f%% Mitigation Multiplier", points * attribute)
	elseif bonus.dedication ==  "lifemana" then
		return tr("+%d Hit Points\n+%d Mana", points * attribute["life"][vocation], points * attribute["mana"][vocation])
	end

	return ""
end

function getDedicationTooltip(index)
	local bonus = WheelBonus[index - 1]
	local vocation = WheelOfDestiny.vocationId
	local points = WheelOfDestiny.pointInvested[index]
	if not vocation or vocation == 0 then
		return ""
	end

	local attribute = WheelConsts[bonus.dedication]
	local vocationAttribute = 0
	if type(attribute) == "table" then
		vocationAttribute = attribute[vocation] or 0
	end

	if bonus.dedication == "capacity" then
		return tr("Per promotion point:\n+%d Capacity", vocationAttribute)
	elseif bonus.dedication == "mana" then
		return tr("Per promotion point:\n+%d Mana", vocationAttribute)
	elseif bonus.dedication == "health" then
		return tr("Per promotion point:\n+%d Hit Points", vocationAttribute)
	elseif bonus.dedication == "mitigation" then
		return tr("Increases your mitigation multiplicatively.\n\n%.2f%% Mitigation Multiplier", attribute)
	elseif bonus.dedication == "lifemana" then
		return tr("Per promotion point:\n+%d Hit Points\n+%d Mana", attribute["life"][vocation], attribute["mana"][vocation])
	end
	return ""
end

function getConvictionBonusTooltip(index)
	local bonus = WheelBonus[index - 1]
	local vocation = WheelOfDestiny.vocationId
	local points = WheelOfDestiny.pointInvested[index]

	local attribute = WheelConsts[bonus.conviction]

	if bonus.conviction == "vessel" then
		return tr(GemVessels.VESSEL_TEXT)
	elseif bonus.conviction == "mastery" then
		return tr(GemVessels.MASTERY_TEXT)
	elseif bonus.conviction == "special_1" then
		if vocation == KNIGHT then
			return "Gain +6 shielding and +1 sword/axe/club fighting when 5\ncreatures are on adjacent squares.\nFor each additional creature, up to a maximum of 8, you get +6\nshielding and +1 sword/axe/club fighting more."
		elseif vocation == PALADIN then
			return "Gain +3 distance fighting while no monster is within 1 squares.\nOtherwise gain +3 holy magic level and +3 healing magic level."
		elseif vocation == SORCERER then
			return "If you use a rune, you have a 25% chance of increasing your magic\nlevel by 10%, or by 20% if you use a rune that can be created by\nyour vocation."
		elseif vocation == DRUID then
			return "If you heal someone with Nature's Embrace or Heal Friend, you\nalso heal yourself for 10% of the applied healing."
		elseif vocation == MONK then
			return "Gain an aura that shares your\nmantra with members of your group."
		end
	elseif bonus.conviction == "special_2" then
		if vocation == KNIGHT then
			return "For each creature challenged, you will heal yourself for a small\namount. This amount scales with your shielding skill. Heals for\ndouble the amount if you have less than 60% of your hit points and\ntriple the amount if you have less than 30% of your hit points."
		elseif vocation == PALADIN then
			return "The critical extra damage for attacks with a crossbow is increased\nby 10%. While wielding a bow your attacks and spells treat the\ntargets physical and holy sensitivity as being 2% higher."
		elseif vocation == SORCERER then
			return "Increases the damage of your next damage spell by 35% within 12\nseconds after casting a focus spell."
		elseif vocation == DRUID then
			return "If you use a rune, you have a 25% chance of increasing your magic\nlevel by 10%, or by 20% if you use a rune that can be created by\nyour vocation."
		elseif vocation == MONK then
			return "Consuming Harmony creates a field lasting 5 seconds, increasing\nyour damage and healing done by 2% for each Harmony\nconsumed."
		end
	elseif bonus.conviction == "spell_1" then
		if vocation == KNIGHT then
			return ""
		elseif vocation == PALADIN then
			local t = {}
			  if not firstSpellIsUnlocked(attribute) then
				  setStringColor(t, "�", "white")
			  else
				  setStringColor(t, "�", "white")
			  end
			  setStringColor(t, " Enables the casting of support spells while active and Focus secondary group cooldown -8s\n", "#707070")
			if not secondSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, " -6s Cooldown; distance skill bonus increased by +5%", "#707070")
			return t
		end
	end
	return ""
end

function getConvictionBonus(index, fullMessage)
	local bonus = WheelBonus[index - 1]
	local vocation = WheelOfDestiny.vocationId
	local points = WheelOfDestiny.pointInvested[index]

	local attribute = WheelConsts[bonus.conviction]

	if bonus.conviction == "vessel" then
		return tr(GemVessels.VESSEL_TEXT)
	elseif bonus.conviction == "mastery" then
		return tr(GemVessels.MASTERY_TEXT)
	elseif bonus.conviction == "skill" then
		if vocation == KNIGHT then
			return tr("+%d Weapon Skill Boost\nApplies to sword, axe and club\nfighting", attribute)
		elseif vocation == PALADIN then
			return tr("+%d Distance Skill Boost", attribute)
		elseif vocation == SORCERER or vocation == DRUID then
			return tr("+%d Magic Skill Boost", attribute)
		elseif vocation == MONK then
			return tr("+%d Fist Fighting Skill Boost", attribute)
		end
	elseif bonus.conviction == "lifeleech" then
		return tr("+%.2f%% Life Leech", attribute)
	elseif bonus.conviction == "manaleech" then
		return tr("+%.2f%% Mana Leech", attribute)
	elseif bonus.conviction == "spell_1" then
		if vocation == KNIGHT then
			local t = {}
			setStringColor(t, "Augmented Front Sweep\n", (points >= bonus.maxPoints and "#C0C0C0" or "#707070"))
			if not firstSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": Adds 5% life leech to this\nspell\n", (firstSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			if not secondSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": +14% Base Damage", (secondSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			return t
		elseif vocation == PALADIN then
			local t = {}
			setStringColor(t, "Augmented Sharpshooter\n", (points >= bonus.maxPoints and "#C0C0C0" or "#707070"))
			if not firstSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": Enables the casting of\nsupport spells while activ...\n", (firstSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			if not secondSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": -6s Cooldown; distance\nskill bonus increased by ...", (secondSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			return t
		elseif vocation == SORCERER then
			local t = {}
			setStringColor(t, "Augmented Focus Spells\n", (points >= bonus.maxPoints and "#C0C0C0" or "#707070"))
			if not firstSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": +8% Base Damage for Hell's\nCore and Rage of the Skies\n", (firstSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			if not secondSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": -4s Cooldown; Focus\nsecondary group cooldow...", (secondSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			return t
		elseif vocation == DRUID then
			local t = {}
			setStringColor(t, "Augmented Strong Ice Wave\n", (points >= bonus.maxPoints and "#C0C0C0" or "#707070"))
			if not firstSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": Adds 3% mana leech to\nthis spell\n", (firstSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			if not secondSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": +8% Base Damage", (secondSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			return t
		elseif vocation == MONK then
			local t = {}
			setStringColor(t, "Aug. Chained Penance\n", (points >= bonus.maxPoints and "#C0C0C0" or "#707070"))
			if not firstSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": Jumps to +1 additional\ntarget\n", (firstSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			if not secondSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": +18% Base Damage", (secondSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			return t
		end
	elseif bonus.conviction == "spell_2" then
		if vocation == KNIGHT then
			local t = {}
			setStringColor(t, "Augmented Groundshaker\n", (points >= bonus.maxPoints and "#C0C0C0" or "#707070"))
			if not firstSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": +12.5% Base Damage\n", (firstSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			if not secondSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": -2s Cooldown", (secondSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			return t
		elseif vocation == PALADIN then
			local t = {}
			setStringColor(t, "Aug. Strong Ethereal Spear\n", (points >= bonus.maxPoints and "#C0C0C0" or "#707070"))
			if not firstSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": -2s Cooldown\n", (firstSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			if not secondSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": +380% Base Damage", (secondSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			return t
		elseif vocation == SORCERER then
			local t = {}
			setStringColor(t, "Augmented Magic Shield\n", (points >= bonus.maxPoints and "#C0C0C0" or "#707070"))
			if not firstSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": Enhanced effect\n", (firstSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			if not secondSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": -6s Cooldown", (secondSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			return t
		elseif vocation == DRUID then
			local t = {}
			setStringColor(t, "Augmented Mass Healing\n", (points >= bonus.maxPoints and "#C0C0C0" or "#707070"))
			if not firstSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": +5% Base Healing\n", (firstSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			if not secondSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": Affected area enlarged", (secondSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			return t
		elseif vocation == MONK then
			local t = {}
			setStringColor(t, "Augmented Mass Spirit Mend\n", (points >= bonus.maxPoints and "#C0C0C0" or "#707070"))
			if not firstSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": +8% Base Healing\n", (firstSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			if not secondSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": Affected area enlarged", (secondSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			return t
		end
	elseif bonus.conviction == "spell_3" then
		if vocation == KNIGHT then
			local t = {}
			setStringColor(t, "Aug. Chivalrous Challenge\n", (points >= bonus.maxPoints and "#C0C0C0" or "#707070"))
			if not firstSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": -20 Mana Cost\n", (firstSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			if not secondSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": Jumps to +1 additional\ntarget", (secondSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			return t
		elseif vocation == PALADIN then
			local t = {}
			setStringColor(t, "Augmented Divine Dazzle\n", (points >= bonus.maxPoints and "#C0C0C0" or "#707070"))
			if not firstSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": Jumps to +1 additional\ntarget\n", (firstSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			if not secondSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": Duration increased; -4s\nCooldown", (secondSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			return t
		elseif vocation == SORCERER then
			local t = {}
			setStringColor(t, "Augmented Sap Strength\n", (points >= bonus.maxPoints and "#C0C0C0" or "#707070"))
			if not firstSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": Affected area enlarged\n", (firstSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			if not secondSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": Damage reduction\nincreased", (secondSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			return t
		elseif vocation == DRUID then
			local t = {}
			setStringColor(t, "Augmented Nature's Embrace\n", (points >= bonus.maxPoints and "#C0C0C0" or "#707070"))
			if not firstSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": +11% Base Healing\n", (firstSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			if not secondSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": -10s Cooldown", (secondSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			return t
		elseif vocation == MONK then
			local t = {}
			setStringColor(t, "Augmented Mystic Repulse\n", (points >= bonus.maxPoints and "#C0C0C0" or "#707070"))
			if not firstSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": -4s Cooldown\n", (firstSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			if not secondSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": +40% Base Damage", (secondSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			return t
		end
	elseif bonus.conviction == "spell_4" then
		if vocation == KNIGHT then
			local t = {}
			setStringColor(t, "Aug. Intense Wound Cleansing\n", (points >= bonus.maxPoints and "#C0C0C0" or "#707070"))
			if not firstSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": +125% Base Healing\n", (firstSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			if not secondSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": -300s Cooldown", (secondSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			return t
		elseif vocation == PALADIN then
			local t = {}
			setStringColor(t, "Augmented Swift Foot\n", (points >= bonus.maxPoints and "#C0C0C0" or "#707070"))
			if not firstSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": Focus secondary group\ncooldown -8s. Attacks an...\n", (firstSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			if not secondSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": -6s Cooldown and the\ndamage dealt is no longe...", (secondSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			return t
		elseif vocation == SORCERER then
			local t = {}
			setStringColor(t, "Augmented Energy Wave\n", (points >= bonus.maxPoints and "#C0C0C0" or "#707070"))
			if not firstSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": +5% Base Damage\n", (firstSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			if not secondSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": Affected area enlarged", (secondSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			return t
		elseif vocation == DRUID then
			local t = {}
			setStringColor(t, "Augmented Terra Wave\n", (points >= bonus.maxPoints and "#C0C0C0" or "#707070"))
			if not firstSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": +5% Base Damage\n", (firstSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			if not secondSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": Adds 5% life leech to this\nspell", (secondSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			return t
		elseif vocation == MONK then
			local t = {}
			setStringColor(t, "Augmented Flurry of Blows\n", (points >= bonus.maxPoints and "#C0C0C0" or "#707070"))
			if not firstSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": Adds 5% life leech to this\n spell\n", (firstSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			if not secondSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": +15% Base Damage", (secondSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			return t
		end
	elseif bonus.conviction == "spell_5" then
		if vocation == KNIGHT then
			local t = {}
			setStringColor(t, "Augmented Fierce Berserk\n", (points >= bonus.maxPoints and "#C0C0C0" or "#707070"))
			if not firstSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": -30 Mana Cost\n", (firstSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			if not secondSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": +10% Base Damage", (secondSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			return t
		elseif vocation == PALADIN then
			local t = {}
			setStringColor(t, "Augmented Divine Caldera\n", (points >= bonus.maxPoints and "#C0C0C0" or "#707070"))
			if not firstSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": -20 Mana Cost\n", (firstSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			if not secondSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": +8.5% Base Damage", (secondSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			return t
		elseif vocation == SORCERER then
			local t = {}
			setStringColor(t, "Augmented Great Fire Wave\n", (points >= bonus.maxPoints and "#C0C0C0" or "#707070"))
			if not firstSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": Adds 15% critical extra\ndamage for this spell and...\n", (firstSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			if not secondSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": +5% Base Damage", (secondSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			return t
		elseif vocation == DRUID then
			local t = {}
			setStringColor(t, "Augmented Forked Spells\n", (points >= bonus.maxPoints and "#C0C0C0" or "#707070"))
			return t
		elseif vocation == MONK then
			local t = {}
			setStringColor(t, "Aug. Sweeping Takedown\n", (points >= bonus.maxPoints and "#C0C0C0" or "#707070"))
			if not firstSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": Adds 3% mana leech to\nthis spell\n", (firstSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			if not secondSpellIsUnlocked(attribute) then
				setStringColor(t, "�", "white")
			else
				setStringColor(t, "�", "white")
			end
			setStringColor(t, ": Adds 25% critical extra \ndamage for this spell and ...", (secondSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			return t
		end
	elseif bonus.conviction == "special_1" then
		if vocation == KNIGHT then
			if not fullMessage then
				return "Battle Instinct\nGain +6 shielding and +1\nsword/axe/club fighting when\n5 creatures are on adjacent\nsquares..."
			else
				return "Battle Instinct\nGain +6 shielding and +1\nsword/axe/club fighting when\n5 creatures are on adjacent\nsquares.\nFor each additional creature,\nup to a maximum of 8, you get\n+6 shielding and +1 sword/\naxe/club fighting more."
			end
		elseif vocation == PALADIN then
			if not fullMessage then
				return "Positional Tactics\nGain +3 distance fighting\nwhile no monster is within 1\nsquares. Otherwise gain +3\nholy magic level and +3 hea..."
			else
				return "Positional Tactics\nGain +3 distance fighting\nwhile no monster is within 1\nsquares. Otherwise gain +3\nholy magic level and +3\nhealing magic level."
			end
		elseif vocation == SORCERER then
			if not fullMessage then
				return "Runic Mastery\nIf you use a rune, you have a\n25% chance of increasing\nyour magic level by 10%, or\nby 20% if you use a rune th..."
			else
				return "Runic Mastery\nIf you use a rune, you have a\n25% chance of increasing\nyour magic level by 10%, or\nby 20% if you use a rune that\ncan be created by your\nvocation."
			end
		elseif vocation == DRUID then
			if not fullMessage then
				return "Healing Link\nIf you heal someone with\nNature's Embrace or Heal\nFriend, you also heal yourself\nfor 25% of the applied heali..."
			else
				return "Healing Link\nIf you heal someone with\nNature's Embrace or Heal\nFriend, you also heal yourself\nfor 25% of the applied\nhealing."
			end
		elseif vocation == MONK then
			if not fullMessage then
				return "Guiding Presence\nGain an aura that shares your\nmantra with members of your\ngroup."
			else
				return "Guiding Presence\nGain an aura that shares your\nmantra with members of your\ngroup."
			end
		end
	elseif bonus.conviction == "special_2" then
		if vocation == KNIGHT then
			if not fullMessage then
				return "Battle Healing\nHealing spells have 10% increased\nhealing. This bonus is\ndoubled when wearing a shield."
			else
				return "Battle Healing\nHealing spells have 10% increased\nhealing. This bonus is\ndoubled when wearing a shield."
			end
		elseif vocation == PALADIN then
			if not fullMessage then
				return "Ballistic Mastery\nThe critical extra damage for\nattacks with a crossbow is\nincreased by 10%.\nWhile wielding a bow your\nattacks and spells have +4%\nphysical and holy pierce."
			else
				return "Ballistic Mastery\nThe critical extra damage for\nattacks with a crossbow is\nincreased by 10%.\nWhile wielding a bow your\nattacks and spells have +4%\nphysical and holy pierce."
			end
		elseif vocation == SORCERER then
			return "Focus Mastery\nIncreases the damage of your\nnext damage spell by 35%\nwithin 12 seconds after\ncasting a focus spell."
		elseif vocation == DRUID then
			if not fullMessage then
				return "Runic Mastery\nIf you use a rune, you have a\n25% chance of increasing\nyour magic level by 10%, or\nby 20% if you use a rune th..."
			else
				return "Runic Mastery\nIf you use a rune, you have a\n25% chance of increasing\nyour magic level by 10%, or\nby 20% if you use a rune that\ncan be created by your\nvocation."
			end
		elseif vocation == MONK then
			if not fullMessage then
				return "Sanctuary\nConsuming Harmony creates\na field lasting 5 seconds,\nincreasing damage and..."
			else
				return "Sanctuary\nConsuming Harmony creates\na field lasting 5 seconds,\nincreasing your damage and\nhealing done by 2% for each\nHarmony consumed."
			end
		end
	end
	return ""
end

WheelConvictionOrder = {
	["special_1"] = 1,
	["special_2"] = 2,
	["special_3"] = 3,
	["special_4"] = 4,
	["skill"] = 5,
	["lifeleech"] = 6,
	["manaleech"] = 7,
	["spell_1"] = 8,
	["spell_2"] = 9,
	["spell_3"] = 10,
	["spell_4"] = 11,
	["spell_5"] = 12,
	["vessel"] = 17,
	["mastery"] = 18,
}

function getConvictionPerks()
	local convictions = {}

	local vocation = WheelOfDestiny.vocationId
	local order = WheelConvictionOrder

	for id, bonus in pairs(WheelBonus) do
	  repeat
	  local index = id + 1
	  if not WheelOfDestiny.isLit(index) then
		break
	  end
  
	  local t = order[bonus.conviction] or table.size(order) + 1
	  local attribute = WheelConsts[bonus.conviction]
	  local pointsInvested = WheelOfDestiny.pointInvested[index] or 0	
  
	  if pointsInvested ~= bonus.maxPoints then
		  break
	  end
  
	  if bonus.conviction ==  "special_1" then
		  convictions[t] = {perk = attribute[vocation][1], tooltip = attribute[vocation][2]}
	  elseif bonus.conviction ==  "special_2" then
		  convictions[t] = {perk = attribute[vocation][1], tooltip = attribute[vocation][2]}
	  elseif bonus.conviction ==  "special_3" then
		  if vocation == MONK then
			  convictions[t] = {perk = attribute[vocation][1], tooltip = attribute[vocation][2]}
		  end
	  elseif bonus.conviction ==  "special_4" then
		  if vocation == MONK then
			  convictions[t] = {perk = attribute[vocation][1], tooltip = attribute[vocation][2]}
		  end
	  elseif bonus.conviction ==  "manaleech" then
		if not convictions[t] then
		  convictions[t] = {perk = "Mana Leech", points = 0, stringPoint = ""}
		end
		convictions[t].points = convictions[t].points + attribute
		convictions[t].stringPoint = string.format("+%.2f%%", convictions[t].points)
	  elseif bonus.conviction ==  "lifeleech" then
		if not convictions[t] then
		  convictions[t] = {perk = "Life Leech", points = 0, stringPoint = ""}
		end
		convictions[t].points = convictions[t].points + attribute
		convictions[t].stringPoint = string.format("+%.2f%%", convictions[t].points)
	  elseif bonus.conviction == "vessel" then
		if not convictions[t] then
		  convictions[t] = {perk = tr('Gem Vessel'), points = 0, tooltip = tr(GemVessels.VESSEL_TEXT)}
		end
		convictions[t].points = convictions[t].points + 1
		convictions[t].stringPoint = "+" .. convictions[t].points
	  elseif bonus.conviction ==  "skill" then
		if not convictions[t] then
		  convictions[t] = {perk = "", points = 0, stringPoint = ""}
		end
		if vocation == KNIGHT then
		  convictions[t].perk = "Weapon Skill Boost"
		  convictions[t].points = convictions[t].points + attribute
		  convictions[t].stringPoint = string.format("+%d", convictions[t].points)
		  convictions[t].tooltip = "Applies to sword, axe and club fighting"
		elseif vocation == PALADIN then
		  convictions[t].perk = "Distance Skill Boost"
		  convictions[t].points = convictions[t].points + attribute
		  convictions[t].stringPoint = string.format("+%d", convictions[t].points)
		elseif vocation == SORCERER or vocation == DRUID then
		  convictions[t].perk = "Magic Skill Boost"
		  convictions[t].points = convictions[t].points + attribute
		  convictions[t].stringPoint = string.format("+%.2f%%", convictions[t].points)
		elseif vocation == MONK then
		  convictions[t].perk = "Fist Fighting Skill Boost"
		  convictions[t].points = convictions[t].points + attribute
		  convictions[t].stringPoint = string.format("+%d", convictions[t].points)
		 end
	  elseif bonus.conviction ==  "spell_1" then
		  if vocation == KNIGHT then
			  if not convictions[t] then
				  convictions[t] = {perk = "Aug. Front Sweep", points = 0, stringPoint = ""}
			  end
			  convictions[t].points = convictions[t].points + 1
			  if convictions[t].points == 1 then
				  convictions[t].stringPoint = "I"
			  else
				  convictions[t].stringPoint = "II"
			  end
			  local message = {}
			  if not firstSpellIsUnlocked(attribute) then
				  setStringColor(message, "�", "white")
			  else
				  setStringColor(message, "�", "white")
			  end
			  setStringColor(message, "Adds 5% life leech to this spell\n", "#3F3F3F")
			  if not secondSpellIsUnlocked(attribute) then
				  setStringColor(message, "�", "white")
			  else
				  setStringColor(message, "�", "white")
			  end
			  setStringColor(message, "+8% Base Damage", "#3f3f3f")
			  convictions[t].tooltip = message
		  elseif vocation == PALADIN then
			  if not convictions[t] then
				  convictions[t] = {perk = "Aug. Sharpshooter", points = 0, stringPoint = ""}
			  end
			  convictions[t].points = convictions[t].points + 1
			  if convictions[t].points == 1 then
				  convictions[t].stringPoint = "I"
			  else
				  convictions[t].stringPoint = "II"
			  end
			  local message = {}
			  if not firstSpellIsUnlocked(attribute) then
				  setStringColor(message, "�", "white")
			  else
				  setStringColor(message, "�", "white")
			  end
			  setStringColor(message, "Enables the casting of support spells while active and Focus\nsecondary group cooldown -8s\n", "#3F3F3F")
			  if not secondSpellIsUnlocked(attribute) then
				  setStringColor(message, "�", "white")
			  else
				  setStringColor(message, "�", "white")
			  end
			  setStringColor(message, "-6s Cooldown; distance skill bonus increased by +5%", "#3F3F3F")
			  convictions[t].tooltip = message
		  elseif vocation == SORCERER then
			  if not convictions[t] then
				  convictions[t] = {perk = "Aug. Focus Spells", points = 0, stringPoint = ""}
			  end
			  convictions[t].points = convictions[t].points + 1
			  if convictions[t].points == 1 then
				  convictions[t].stringPoint = "I"
			  else
				  convictions[t].stringPoint = "II"
			  end
			  local message = {}
			  if not firstSpellIsUnlocked(attribute) then
				  setStringColor(message, "�", "white")
			  else
				  setStringColor(message, "�", "white")
			  end
			  setStringColor(message, "+8% Base Damage for Hell's Core and Rage of the Skies\n", "#3F3F3F")
			  if not secondSpellIsUnlocked(attribute) then
				  setStringColor(message, "�", "white")
			  else
				  setStringColor(message, "�", "white")
			  end
			  setStringColor(message, "-4s Cooldown; Focus secondary group cooldown -4s for Hell's\nCore and Rage of the Skies", "#3F3F3F")
			  convictions[t].tooltip = message
		  elseif vocation == DRUID then
			  if not convictions[t] then
				  convictions[t] = {perk = "Aug. Strong Ice Wave", points = 0, stringPoint = ""}
			  end
			  convictions[t].points = convictions[t].points + 1
			  if convictions[t].points == 1 then
				  convictions[t].stringPoint = "I"
			  else
				  convictions[t].stringPoint = "II"
			  end
			  local message = {}
			  if not firstSpellIsUnlocked(attribute) then
				  setStringColor(message, "�", "white")
			  else
				  setStringColor(message, "�", "white")
			  end
			  setStringColor(message, "Adds 3% mana leech to this spell\n", "#3F3F3F")
			  if not secondSpellIsUnlocked(attribute) then
				  setStringColor(message, "�", "white")
			  else
				  setStringColor(message, "�", "white")
			  end
			  setStringColor(message, "+8% Base Damage", "#3F3F3F")
			  convictions[t].tooltip = message
		  elseif vocation == MONK then
			  if not convictions[t] then
				  convictions[t] = {perk = "Aug. Chained Penance", points = 0, stringPoint = ""}
			  end
			  convictions[t].points = convictions[t].points + 1
			  if convictions[t].points == 1 then
				  convictions[t].stringPoint = "I"
			  else
				  convictions[t].stringPoint = "II"
			  end
			  local message = {}
			  if not firstSpellIsUnlocked(attribute) then
				  setStringColor(message, "�", "white")
			  else
				  setStringColor(message, "�", "white")
			  end
			  setStringColor(message, "Adds 3% mana leech to this spell\n", "#3F3F3F")
			  if not secondSpellIsUnlocked(attribute) then
				  setStringColor(message, "�", "white")
			  else
				  setStringColor(message, "�", "white")
			  end
			  setStringColor(message, "Adds 25% critical extra damage", "#3F3F3F")
			  convictions[t].tooltip = message
		  end
	  elseif bonus.conviction ==  "spell_2" then
		  if vocation == KNIGHT then
			  if not convictions[t] then
				  convictions[t] = {perk = "Aug. Groundshaker", points = 0, stringPoint = ""}
			  end
			  convictions[t].points = convictions[t].points + 1
			  if convictions[t].points == 1 then
				  convictions[t].stringPoint = "I"
			  else
				  convictions[t].stringPoint = "II"
			  end
			  local message = {}
			  if not firstSpellIsUnlocked(attribute) then
				  setStringColor(message, "�", "white")
			  else
				  setStringColor(message, "�", "white")
			  end
			  setStringColor(message, "+12.5% Base Damage\n", "#3F3F3F")
			  if not secondSpellIsUnlocked(attribute) then
				  setStringColor(message, "�", "white")
			  else
				  setStringColor(message, "�", "white")
			  end
			  setStringColor(message, "-2s Cooldown", "#3F3F3F")
			  convictions[t].tooltip = message
		  elseif vocation == PALADIN then
			  if not convictions[t] then
				  convictions[t] = {perk = "Aug. Strong Ethereal Spear", points = 0, stringPoint = ""}
			  end
			  convictions[t].points = convictions[t].points + 1
			  if convictions[t].points == 1 then
				  convictions[t].stringPoint = "I"
			  else
				  convictions[t].stringPoint = "II"
			  end
			  local message = {}
			  if not firstSpellIsUnlocked(attribute) then
				  setStringColor(message, "�", "white")
			  else
				  setStringColor(message, "�", "white")
			  end
			  setStringColor(message, "-2s Cooldown\n", "#3F3F3F")
			  if not secondSpellIsUnlocked(attribute) then
				  setStringColor(message, "�", "white")
			  else
				  setStringColor(message, "�", "white")
			  end
			  setStringColor(message, "+8% Base Damage", "#3F3F3F")
			  convictions[t].tooltip = message
		  elseif vocation == SORCERER then
			  if not convictions[t] then
				  convictions[t] = {perk = "Aug. Magic Shield", points = 0, stringPoint = ""}
			  end
			  convictions[t].points = convictions[t].points + 1
			  if convictions[t].points == 1 then
				  convictions[t].stringPoint = "I"
			  else
				  convictions[t].stringPoint = "II"
			  end
			  local message = {}
			  if not firstSpellIsUnlocked(attribute) then
				  setStringColor(message, "�", "white")
			  else
				  setStringColor(message, "�", "white")
			  end
			  setStringColor(message, "Enhanced effect\n", "#3F3F3F")
			  if not secondSpellIsUnlocked(attribute) then
				  setStringColor(message, "�", "white")
			  else
				  setStringColor(message, "�", "white")
			  end
			  setStringColor(message, "-6s Cooldown", "#3F3F3F")
			  convictions[t].tooltip = message
		  elseif vocation == DRUID then
			  if not convictions[t] then
				  convictions[t] = {perk = "Aug. Mass Healing", points = 0, stringPoint = ""}
			  end
			  convictions[t].points = convictions[t].points + 1
			  if convictions[t].points == 1 then
				  convictions[t].stringPoint = "I"
			  else
				  convictions[t].stringPoint = "II"
			  end
			  local message = {}
			  if not firstSpellIsUnlocked(attribute) then
				  setStringColor(message, "�", "white")
			  else
				  setStringColor(message, "�", "white")
			  end
			  setStringColor(message, "+5% Base Healing\n", "#3F3F3F")
			  if not secondSpellIsUnlocked(attribute) then
				  setStringColor(message, "�", "white")
			  else
				  setStringColor(message, "�", "white")
			  end
			  setStringColor(message, "Affected area enlarged", "#3F3F3F")
			  convictions[t].tooltip = message
		  elseif vocation == MONK then
			  if not convictions[t] then
				  convictions[t] = {perk = "Aug. Mass Spirit Mend", points = 0, stringPoint = ""}
			  end
			  convictions[t].points = convictions[t].points + 1
			  if convictions[t].points == 1 then
				  convictions[t].stringPoint = "I"
			  else
				  convictions[t].stringPoint = "II"
			  end
			  local message = {}
			  if not firstSpellIsUnlocked(attribute) then
				  setStringColor(message, "�", "white")
			  else
				  setStringColor(message, "�", "white")
			  end
			  setStringColor(message, "+8% Base Healing\n", "#3F3F3F")
			  if not secondSpellIsUnlocked(attribute) then
				  setStringColor(message, "�", "white")
			  else
				  setStringColor(message, "�", "white")
			  end
			  setStringColor(message, "Affected area enlarged", "#3F3F3F")
			  convictions[t].tooltip = message
		  end
	  elseif bonus.conviction == "spell_3" then
		  if vocation == KNIGHT then
			  if not convictions[t] then
				  convictions[t] = {perk = "Aug. Chivalrous Cha...", points = 0, stringPoint = ""}
			  end
			  convictions[t].points = convictions[t].points + 1
			  if convictions[t].points == 1 then
				  convictions[t].stringPoint = "I"
			  else
				  convictions[t].stringPoint = "II"
			  end
			  local message = {}
			  if not firstSpellIsUnlocked(attribute) then
				  setStringColor(message, "�", "white")
			  else
				  setStringColor(message, "�", "white")
			  end
			  setStringColor(message, "-20 Mana Cost\n", "#3F3F3F")
			  if not secondSpellIsUnlocked(attribute) then
				  setStringColor(message, "�", "white")
			  else
				  setStringColor(message, "�", "white")
			  end
			  setStringColor(message, "Jumps to +1 additional target", "#3F3F3F")
			  convictions[t].tooltip = message
		  elseif vocation == PALADIN then
			  if not convictions[t] then
				  convictions[t] = {perk = "Aug. Divine Dazzle", points = 0, stringPoint = ""}
			  end
			  convictions[t].points = convictions[t].points + 1
			  if convictions[t].points == 1 then
				  convictions[t].stringPoint = "I"
			  else
				  convictions[t].stringPoint = "II"
			  end
			  local message = {}
			  if not firstSpellIsUnlocked(attribute) then
				  setStringColor(message, "�", "white")
			  else
				  setStringColor(message, "�", "white")
			  end
			  setStringColor(message, "Jumps to +1 additional target\n", "#3F3F3F")
			  if not secondSpellIsUnlocked(attribute) then
				  setStringColor(message, "�", "white")
			  else
				  setStringColor(message, "�", "white")
			  end
			  setStringColor(message, "Duration increased; -4s Cooldown", "#3F3F3F")
			  convictions[t].tooltip = message
		  elseif vocation == SORCERER then
			  if not convictions[t] then
				  convictions[t] = {perk = "Aug. Sap Strength", points = 0, stringPoint = ""}
			  end
			  convictions[t].points = convictions[t].points + 1
			  if convictions[t].points == 1 then
				  convictions[t].stringPoint = "I"
			  else
				  convictions[t].stringPoint = "II"
			  end
			  local message = {}
			  if not firstSpellIsUnlocked(attribute) then
				  setStringColor(message, "�", "white")
			  else
				  setStringColor(message, "�", "white")
			  end
			  setStringColor(message, "Affected area enlarged\n", "#3F3F3F")
			  if not secondSpellIsUnlocked(attribute) then
				  setStringColor(message, "�", "white")
			  else
				  setStringColor(message, "�", "white")
			  end
			  setStringColor(message, "Damage reduction increased", "#3F3F3F")
			  convictions[t].tooltip = message
		  elseif vocation == DRUID then
			  if not convictions[t] then
				  convictions[t] = {perk = "Aug. Nature's Embrace", points = 0, stringPoint = ""}
			  end
			  convictions[t].points = convictions[t].points + 1
			  if convictions[t].points == 1 then
				  convictions[t].stringPoint = "I"
			  else
				  convictions[t].stringPoint = "II"
			  end
			  local message = {}
			  if not firstSpellIsUnlocked(attribute) then
				  setStringColor(message, "�", "white")
			  else
				  setStringColor(message, "�", "white")
			  end
			  setStringColor(message, "+11% Base Healing\n", "#3F3F3F")
			  setStringColor(message, ": -10s Cooldown", (secondSpellIsUnlocked(attribute) and "#C0C0C0" or "#707070"))
			convictions[t].tooltip = message
		elseif vocation == MONK then
			if not convictions[t] then
				convictions[t] = {perk = "Aug. Mystic Repulse", points = 0, stringPoint = ""}
			end
			convictions[t].points = convictions[t].points + 1
			if convictions[t].points == 1 then
				convictions[t].stringPoint = "I"
			else
				convictions[t].stringPoint = "II"
			end
			local message = {}
			if not firstSpellIsUnlocked(attribute) then
				setStringColor(message, "�", "white")
			else
				setStringColor(message, "�", "white")
			end
			setStringColor(message, "-4s Cooldown\n", "#3F3F3F")
			if not secondSpellIsUnlocked(attribute) then
				setStringColor(message, "�", "white")
			else
				setStringColor(message, "�", "white")
			end
			setStringColor(message, "+40% Base Damage", "#3F3F3F")
			convictions[t].tooltip = message
		end
	elseif bonus.conviction == "spell_4" then
		if vocation == KNIGHT then
			if not convictions[t] then
				convictions[t] = {perk = "Aug. Intense Wound C...", points = 0, stringPoint = ""}
			end
			convictions[t].points = convictions[t].points + 1
			if convictions[t].points == 1 then
				convictions[t].stringPoint = "I"
			else
				convictions[t].stringPoint = "II"
			end
			local message = {}
			if not firstSpellIsUnlocked(attribute) then
				setStringColor(message, "�", "white")
			else
				setStringColor(message, "�", "white")
			end
			setStringColor(message, "+10% Base Healing\n", "#3F3F3F")
			if not secondSpellIsUnlocked(attribute) then
				setStringColor(message, "�", "white")
			else
				setStringColor(message, "�", "white")
			end
			setStringColor(message, "-300s Cooldown", "#3F3F3F")
			convictions[t].tooltip = message
		elseif vocation == PALADIN then
			if not convictions[t] then
				convictions[t] = {perk = "Aug. Swift Foot", points = 0, stringPoint = ""}
			end
			convictions[t].points = convictions[t].points + 1
			if convictions[t].points == 1 then
				convictions[t].stringPoint = "I"
			else
				convictions[t].stringPoint = "II"
			end
			local message = {}
			if not firstSpellIsUnlocked(attribute) then
				setStringColor(message, "�", "white")
			else
				setStringColor(message, "�", "white")
			end
			setStringColor(message, "Focus secondary group cooldown -8s. Attacks and spells are\nenabled but dealt damage is reduced by 50%.\n", "#3F3F3F")
			if not secondSpellIsUnlocked(attribute) then
				setStringColor(message, "�", "white")
			else
				setStringColor(message, "�", "white")
			end
			setStringColor(message, "-6s Cooldown and the damage dealt is no longer reduced.", "#3F3F3F")
			convictions[t].tooltip = message
		elseif vocation == SORCERER then
			if not convictions[t] then
				convictions[t] = {perk = "Aug. Energy Wave", points = 0, stringPoint = ""}
			end
			convictions[t].points = convictions[t].points + 1
			if convictions[t].points == 1 then
				convictions[t].stringPoint = "I"
			else
				convictions[t].stringPoint = "II"
			end
			local message = {}
			if not firstSpellIsUnlocked(attribute) then
				setStringColor(message, "�", "white")
			else
				setStringColor(message, "�", "white")
			end
			setStringColor(message, "+5% Base Damage\n", "#3F3F3F")
			if not secondSpellIsUnlocked(attribute) then
				setStringColor(message, "�", "white")
			else
				setStringColor(message, "�", "white")
			end
			setStringColor(message, "Affected area enlarged", "#3F3F3F")
			convictions[t].tooltip = message
		elseif vocation == DRUID then
			if not convictions[t] then
				convictions[t] = {perk = "Aug. Terra Wave", points = 0, stringPoint = ""}
			end
			convictions[t].points = convictions[t].points + 1
			if convictions[t].points == 1 then
				convictions[t].stringPoint = "I"
			else
				convictions[t].stringPoint = "II"
			end
			local message = {}
			if not firstSpellIsUnlocked(attribute) then
				setStringColor(message, "�", "white")
			else
				setStringColor(message, "�", "white")
			end
			setStringColor(message, "+5% Base Damage\n", "#3F3F3F")
			if not secondSpellIsUnlocked(attribute) then
				setStringColor(message, "�", "white")
			else
				setStringColor(message, "�", "white")
			end
			setStringColor(message, "Adds 5% life leech to this spell", "#3F3F3F")
			convictions[t].tooltip = message
		elseif vocation == MONK then
			if not convictions[t] then
				convictions[t] = {perk = "Aug. Flurry of Blows", points = 0, stringPoint = ""}
			end
			convictions[t].points = convictions[t].points + 1
			if convictions[t].points == 1 then
				convictions[t].stringPoint = "I"
			else
				convictions[t].stringPoint = "II"
			end
			local message = {}
			if not firstSpellIsUnlocked(attribute) then
				setStringColor(message, "�", "white")
			else
				setStringColor(message, "�", "white")
			end
			setStringColor(message, "Adds 5% life leech to this spell", "#3F3F3F")
			if not secondSpellIsUnlocked(attribute) then
				setStringColor(message, "�", "white")
			else
				setStringColor(message, "�", "white")
			end
			setStringColor(message, "+15% Base Damage", "#3F3F3F")
			convictions[t].tooltip = message
		end
	elseif bonus.conviction == "spell_5" then
		if vocation == KNIGHT then
			if not convictions[t] then
				convictions[t] = {perk = "Aug. Fierce Berserk", points = 0, stringPoint = ""}
			end
			convictions[t].points = convictions[t].points + 1
			if convictions[t].points == 1 then
				convictions[t].stringPoint = "I"
			else
				convictions[t].stringPoint = "II"
			end
			local message = {}
			if not firstSpellIsUnlocked(attribute) then
				setStringColor(message, "�", "white")
			else
				setStringColor(message, "�", "white")
			end
			setStringColor(message, "-30 Mana Cost\n", "#3F3F3F")
			if not secondSpellIsUnlocked(attribute) then
				setStringColor(message, "�", "white")
			else
				setStringColor(message, "�", "white")
			end
			setStringColor(message, "+10% Base Damage", "#3F3F3F")
			convictions[t].tooltip = message
		elseif vocation == PALADIN then
			if not convictions[t] then
				convictions[t] = {perk = "Aug. Divine Caldera", points = 0, stringPoint = ""}
			end
			convictions[t].points = convictions[t].points + 1
			if convictions[t].points == 1 then
				convictions[t].stringPoint = "I"
			else
				convictions[t].stringPoint = "II"
			end
			local message = {}
			if not firstSpellIsUnlocked(attribute) then
				setStringColor(message, "�", "white")
			else
				setStringColor(message, "�", "white")
			end
			setStringColor(message, "-20 Mana Cost\n", "#3F3F3F")
			if not secondSpellIsUnlocked(attribute) then
				setStringColor(message, "�", "white")
			else
				setStringColor(message, "�", "white")
			end
			setStringColor(message, "+8.5% Base Damage", "#3F3F3F")
			convictions[t].tooltip = message
		elseif vocation == SORCERER then
			if not convictions[t] then
				convictions[t] = {perk = "Aug. Great Fire Wave", points = 0, stringPoint = ""}
			end
			convictions[t].points = convictions[t].points + 1
			if convictions[t].points == 1 then
				convictions[t].stringPoint = "I"
			else
				convictions[t].stringPoint = "II"
			end
			local message = {}
			if not firstSpellIsUnlocked(attribute) then
				setStringColor(message, "�", "white")
			else
				setStringColor(message, "�", "white")
			end
			setStringColor(message, "Adds 15% critical extra damage for this spell and grants a 10%\nchance (non-cumulative) for a critical hit.\n", "#3F3F3F")
			if not secondSpellIsUnlocked(attribute) then
				setStringColor(message, "�", "white")
			else
				setStringColor(message, "�", "white")
			end
			setStringColor(message, "+5% Base Damage", "#3F3F3F")
			convictions[t].tooltip = message
		elseif vocation == DRUID then
			if not convictions[t] then
				convictions[t] = {perk = "Aug. Forked Spells", points = 0, stringPoint = ""}
			end
			convictions[t].points = convictions[t].points + 1
			if convictions[t].points == 1 then
				convictions[t].stringPoint = "I"
			else
				convictions[t].stringPoint = "II"
			end
			local message = {}
			setStringColor(message, "Augmented Forked Spells", "#3F3F3F")
			convictions[t].tooltip = message
		elseif vocation == MONK then
			if not convictions[t] then
				convictions[t] = {perk = "Aug. Sweeping Takedown", points = 0, stringPoint = ""}
			end
			convictions[t].points = convictions[t].points + 1
			if convictions[t].points == 1 then
				convictions[t].stringPoint = "I"
			else
				convictions[t].stringPoint = "II"
			end
			local message = {}
			if not firstSpellIsUnlocked(attribute) then
				setStringColor(message, "�", "white")
			else
				setStringColor(message, "�", "white")
			end
			setStringColor(message, "Adds 3% mana leech to this spell\n", "#3F3F3F")
			if not secondSpellIsUnlocked(attribute) then
				setStringColor(message, "�", "white")
			else
				setStringColor(message, "�", "white")
			end
			setStringColor(message, "Adds 25% critical extra damage for this spell and grants a 10% chance (non-cumulative) for a critical hit.", "#3F3F3F")
			convictions[t].tooltip = message
		end
    end

	  until true
  end

  return convictions
end

-- Revelation Perks: texts and values of each stage as client.exe 15.40 builds them. A value is the same in every stage
-- (string) or one per stage (list of three).
local AVATAR = {
	short = "Transforms you into a powerful form that reduces damage taken and increases damage dealt.",
	text = "This spell transforms yourself into a powerful avatar for %s seconds.\nWhile in this form, you benefit from %s damage reduction and all your attacks are critical hits with %s critical extra damage.\n\nCooldown: %s minutes",
	values = {"15", {"5%", "10%", "15%"}, {"5%", "10%", "15%"}, {"120", "90", "60"}}
}

local function avatar(name)
	return {name = name, short = AVATAR.short, text = AVATAR.text, values = AVATAR.values}
end

local GIFT_OF_LIFE = {"20%", "25%", "30%"}

-- by domain, then by vocation (1 Knight, 2 Paladin, 3 Sorcerer, 4 Druid, 5 Monk)
local REVELATION_PERKS = {
	[1] = {
		name = "Gift of Life",
		short = "Allows you to survive an otherwise fatal blow.",
		text = "If an attack (except with agony damage) were to kill you but the overkill damage amounts to less than %s of your maximum hit points, you will heal yourself for %s of your maximum hit points. Only after that is the damage applied.\nIn addition, all your spell cooldowns are reduced by %s seconds, and %s of your maximum mana is restored.\n\nCooldown: %s\nThe cooldown is only reduced while the character has a battle sign.",
		values = {GIFT_OF_LIFE, GIFT_OF_LIFE, "60", GIFT_OF_LIFE, {"30h", "20h", "10h"}}
	},
	[2] = {
		[1] = {
			name = "Executioner's Throw",
			short = "Throwing attack that deals massive damage to enemies with low hit points.",
			text = "This spell throws your weapon on your target and jumps on %s nearby enemies. Deals %s additional damage to targets with less than %s of their hit points.\nCooldown: %s seconds",
			values = {{"2", "3", "4"}, {"100%", "125%", "150%"}, "30%", {"18", "14", "10"}}
		},
		[2] = {
			name = "Divine Grenade",
			short = "Deploy a powerful delayed effect that deals holy damage.",
			text = "This spell plants a marker at the feet of your target that explodes after 3 seconds, dealing holy damage. +16%% base damage per additional stage.\n\nCooldown: %s seconds",
			values = {{"26", "20", "14"}}
		},
		[3] = {
			name = "Beam Mastery",
			short = "Boosts all of your beam spells.",
			text = "Your beams now also hit tiles adjacent to the main beam, dealing %s of the initial damage.\nIn addition, for each target hit by a beam spell, the cooldown of all other spells is reduced by %s sec (up to a maximum of %s sec) and the damage of beam spells is increased by %s (up to a maximum of %s).",
			values = {{"25%", "40%", "70%"}, "1", "3", {"10%", "12%", "14%"}, {"30%", "36%", "42%"}}
		},
		[4] = {
			name = "Blessing of the Grove",
			short = "Allows your healing spells to achieve critical hits and increases your healing if the target's missing hit points is below certain thresholds.",
			text = "Your healing spells can achieve critical hits.\nAdditionally, your healing is increased by %s against targets below 60%% hit points. This effect is doubled against targets below 30%% hit points.",
			values = {{"5%", "7.5%", "10%"}}
		},
		[5] = {
			name = "Spiritual Outburst",
			short = "A powerful spell that consumes Harmony to release a massive chain attack.",
			text = "This spell consumes your Harmony. Releases a massive attack chaining to 7 additional enemies. When used with full Harmony, repeats after 1 second for %s of its original damage.\nCooldown: %s seconds.",
			values = {{"37.5%", "50%", "62.5%"}, {"24", "20", "16"}}
		}
	},
	[3] = {
		[1] = {
			name = "Combat Mastery",
			short = "Improve your combat prowess based on the equipment you use.",
			text = "Take less damage the lower your life is (1%% reduced damage taken per %s missing hp). This bonus is doubled while wielding a shield.\nDeal more damage the lower your targets life is (1%% increased damage per %s missing hp). This bonus is doubled while wielding a two-handed weapon.",
			values = {{"14%", "12%", "10%"}, {"14%", "12%", "10%"}}
		},
		[2] = {
			name = "Divine Empowerment",
			short = "This support spell creates a field that increases your dealt damage.",
			text = "This support spell creates a field of holy energy around your feet for 5 seconds. As long as you stand in this field, your dealt damage increases by %s.\n\nCooldown: %s seconds",
			values = {{"8%", "10%", "12%"}, {"32", "28", "24"}}
		},
		[3] = {
			name = "Lord of Destruction",
			short = "Improve damage, critical hit chance and critical damage for spells with the damage type of your elemental stance.",
			text = "Grants %s more fire damage for Master of Flames, %s more critical hit chance for Master of Thunder and %s more critical damage for Master of Decay.",
			values = {{"2.00%", "3.00%", "4.00%"}, {"2.00%", "3.00%", "4.00%"}, {"15.00%", "25.50%", "30.00%"}}
		},
		[4] = {
			name = "Twin Bursts",
			short = "Powerful ring spell that deals ice or earth damage that is enhanced against targets with high hit points.",
			text = "Decide wisely whether you want to cast ice or earth damage in a small area around you, as these two ring spells share the same cooldown. Both spells deal %s additional damage to targets with more than %s of their hit points.\nCooldown: %s seconds",
			values = {{"20%", "40%", "60%"}, "60%", {"22", "18", "14"}}
		},
		[5] = {
			name = "Ascetic",
			short = "Improve all spenders and allows mantra to improve the damage of your attacks.",
			text = "Increases the Harmony base bonus by %s and your autoattacks deal additional damage equal to %s of your mantra.",
			values = {{"1%", "2%", "3%"}, {"100%", "200%", "300%"}}
		}
	},
	[4] = {
		[1] = avatar("Avatar of Steel"),
		[2] = avatar("Avatar of Light"),
		[3] = avatar("Avatar of Storm"),
		[4] = avatar("Avatar of Nature"),
		[5] = avatar("Avatar of Balance")
	}
}

local REVELATION_TOOLTIP_WIDTH = 58 -- characters: below the width where the tooltip breaks lines by itself

-- the spaces where a line would pass the width become line breaks: the length, and so the colored ranges, stay the same
local function breakLines(text, width)
	local out, lineStart, lastSpace = {}, 1, nil
	for i = 1, #text do
		local char = text:sub(i, i)
		out[i] = char
		if char == "\n" then
			lineStart, lastSpace = i + 1, nil
		else
			if char == " " then
				lastSpace = i
			end
			if i - lineStart >= width and lastSpace then
				out[lastSpace] = "\n"
				lineStart, lastSpace = lastSpace + 1, nil
			end
		end
	end
	return table.concat(out)
end

-- detailed text, already in the language of the client, as colored parts: the value of the current stage is white
local function revelationTooltip(perk, stage)
	local plain, ranges = "", {}
	local marks = {}
	for i = 1, #perk.values do
		marks[i] = "\1" .. i .. "\2"
	end
	local text, position = tr(perk.text, unpack(marks)), 1
	while true do
		local first, last, index = text:find("\1(%d+)\2", position)
		plain = plain .. text:sub(position, (first or 0) - 1)
		if not first then
			break
		end
		local value = perk.values[tonumber(index)]
		for i, stageValue in ipairs(type(value) == "table" and value or {value}) do
			if i > 1 then
				plain = plain .. "/"
			end
			if type(value) == "table" and i == stage then
				ranges[#ranges + 1] = {#plain + 1, #plain + #stageValue}
			end
			plain = plain .. stageValue
		end
		position = last + 1
	end

	plain = breakLines(plain, REVELATION_TOOLTIP_WIDTH)
	local message, from = {translated = true}, 1
	for _, range in ipairs(ranges) do
		setStringColor(message, plain:sub(from, range[1] - 1), "#3F3F3F")
		setStringColor(message, plain:sub(range[1], range[2]), "#ffffff")
		from = range[2] + 1
	end
	if from <= #plain then
		setStringColor(message, plain:sub(from), "#3F3F3F")
	end
	return message
end

-- name and short text of the Revelation Perk of a domain (the label wraps it), and its detailed text for setPerkTooltip
function getPassiveInfo(domain)
	local perks = REVELATION_PERKS[domain]
	local perk = perks and (perks.name and perks or perks[WheelOfDestiny.vocationId])
	if not perk then
		return "", ""
	end
	local passive = WheelOfDestiny.passivePoints[domain] + (WheelOfDestiny.extraPassivePoints[domain] or 0)
	local stage = passive >= 1000 and 3 or passive >= 500 and 2 or passive >= 250 and 1 or 0
	return perk.name .. "\n" .. tr(perk.short), revelationTooltip(perk, stage)
end

function getBonusValueUpgrade(currentBonusID, gemID, supreme, firstBonus)
	local gem = GemAtelier.getGemDataById(gemID)
	if not gem then
		return 0
	end

	local slot = 0
	if gem.lesserBonus == currentBonusID then
		slot = 0
	elseif gem.regularBonus == currentBonusID then
		slot = 1
	elseif gem.supremeBonus == currentBonusID then
		slot = 2
	end

	local effectiveLevel = GemAtelier.getEffectiveLevel(gem, currentBonusID, supreme, slot)
	local modInfo = Workshop.getDataByBonus(currentBonusID, supreme)
	local bonus = Workshop.getBonusValue(modInfo, effectiveLevel, firstBonus)
	return bonus
end

function getValueByVocation(bonusType, steps)
	local step = bonusStep[WheelOfDestiny.vocationId]
	local bonus = 0

	if bonusType == "mana" then
		bonus = steps * step.mana
	elseif bonusType == "life" then
		bonus = steps * step.life
	elseif bonusType == "capacity" then
		bonus = steps * step.capacity
	end

	return bonus
end

function getVesselBonus()
	local bonuses = {}
	local defenses = {}
	local momentum = 0

	local function findBonusByText(text)
		for i, b in ipairs(bonuses) do
			if b.text == text then
				return b, i
			end
		end
		return nil
	end

	local function findDefenseByText(text)
		for i, b in ipairs(defenses) do
			if b.text == text then
				return b, i
			end
		end
		return nil
	end

	for _, k in pairs(WheelOfDestiny.equipedGemBonuses) do
		repeat
		if k.bonusID == -1 then
			break
		end

		local bonus = k.supreme and SupremeGemDescription[k.bonusID] or RegularGemDescription[k.bonusID]
		local firstString, secondString
		local skipIndex = bonus.text:find("\n")

		if skipIndex then
			firstString = bonus.text:sub(1, skipIndex - 1)
			secondString = bonus.text:sub(skipIndex + 1)
		else
			firstString = bonus.text
		end

		if not k.supreme then
			if firstString then
				-- Solo bonus
				if firstString:find("Mitigation") then
					local number = getBonusValueUpgrade(k.bonusID, k.gemID, k.supreme, true)
					local existingBonus = findBonusByText("Mitigation Mult.")
					if existingBonus then
						existingBonus.value = existingBonus.value + tonumber(number)
					else
						bonuses[#bonuses + 1] = {bonusType = bonus.type1, text = "Mitigation Mult.", value = number, tooltip = bonus.tooltip}
					end
					break
				end

				local number = getBonusValueUpgrade(k.bonusID, k.gemID, k.supreme, true)
				local message = firstString:match("@%s*(.+)")
				if bonus.type1 == "defense" then
					number = getBonusValueUpgrade(k.bonusID, k.gemID, k.supreme, true)
					message = firstString:gsub("^%+%s*%% ", "")
				end

				local existingBonus = findBonusByText(message)
				if bonus.type1 == "defense" then
					existingBonus = findDefenseByText(message)
				end

				if existingBonus then
					existingBonus.value = existingBonus.value + tonumber(number)
				else
					if bonus.type1 == "defense" then
						defenses[#defenses + 1] = {bonusType = bonus.type1, text = message, value = number}
					else
						bonuses[#bonuses + 1] = {bonusType = bonus.type1, text = message, value = "+" .. number}
					end
				end
			end

			if secondString then
				local number = getBonusValueUpgrade(k.bonusID, k.gemID, k.supreme, false)
				local message = secondString:match("@%s*(.+)")
				if bonus.type2 == "defense" then
					if bonus.bonus2 and bonus.bonus2 == -1 then
						number, message = secondString:match("([-]?%d+%.?%d*)%% (.+)")
					else
						number = getBonusValueUpgrade(k.bonusID, k.gemID, k.supreme, false)
						message = secondString:gsub("^%+%s*%% ", "")
					end
				end

				local existingBonus = findBonusByText(message)
				if bonus.type2 == "defense" then
					existingBonus = findDefenseByText(message)
				end

				if existingBonus then
					existingBonus.value = existingBonus.value + tonumber(number)
				else
					if bonus.type2 == "defense" then
						defenses[#defenses + 1] = {bonusType = bonus.type2, text = message, value = number}
					else
						bonuses[#bonuses + 1] = {bonusType = bonus.type2, text = message, value = "+" .. number}
					end
				end
			end
		else
			if bonus.text:find("RM") then
				local number = getBonusValueUpgrade(k.bonusID, k.gemID, k.supreme, true)
				local existingBonus = findBonusByText(short_text(bonus.text, 17))
				if existingBonus then
					existingBonus.value = existingBonus.value + tonumber(number)
				else
					bonuses[#bonuses + 1] = {bonusType = "revelation", text = short_text(bonus.text, 17), value = number, tooltip = bonus.tooltip}
				end
			elseif not bonus.text:find("\n") then
				local number, message = firstString:match("([-]?%d+%.?%d*)%% (.+)")
				local existingBonus = findBonusByText(message)
				if existingBonus then
					existingBonus.value = existingBonus.value + tonumber(number)
				else
					bonuses[#bonuses + 1] = {bonusType = "special", text = message, value = number}
				end
			elseif bonus.text:find("Aug.") then
				local bonusName = firstString
				local number = getBonusValueUpgrade(k.bonusID, k.gemID, k.supreme, true)
				local tooltip = bonus.tooltip
				bonusName = bonusName:gsub("Aug. ", "")
				-- the grades of a cooldown mod give Momentum: 0.33%, 0.66% and 1%
				local mod = Workshop.getDataByBonus(k.bonusID, true)
				if mod and mod.type == "cooldown" then
					local grade = GemAtelier.getEffectiveLevel(nil, k.bonusID, true)
					momentum = momentum + (grade == 3 and math.round(mod.baseII * 3) or mod.baseII * grade)
				end
				local existingBonus = findBonusByText(bonusName)

				if existingBonus then
					if tonumber(existingBonus.value) then
						existingBonus.value = existingBonus.value + tonumber(number)
					end
					if string.find(tooltip, "%%") then
						existingBonus.tooltip = tr(tooltip, existingBonus.value)
					end
				else
					if string.find(tooltip, "%%") then
						tooltip = tr(tooltip, number)
					end
					-- a cooldown augment has no percent: show the "-2s" of its own text
					local seconds = secondString and secondString:match("^([+-]%d+s) Cooldown")
					bonuses[#bonuses + 1] = {bonusType = "augment", text = bonusName, value = seconds or number, tooltip = tooltip}
				end
			end
		end

		until true
	end

	if momentum > 0 then
		table.insert(bonuses, {bonusType = "momentum", text = "Momentum", value = tonumber(string.format("%.2f", momentum)),
			tooltip = tr("Increasing the mod grade of cooldown augmentations does not further reduce the cooldown of spells, but adds a chance to gain Momentum that is additive to other chances of gaining Momentum.")})
	end

	if #defenses > 0 then
		bonuses[#bonuses + 1] = {bonusType = "defense", text = ("Resistances:"), value = -1}
	end

	for _, v in pairs(defenses) do
		repeat
		if v.value == 0 then
			break
		end

		local valueString = tonumber(v.value) > 0 and "+" .. v.value or v.value
		bonuses[#bonuses + 1] = {bonusType = v.bonusType, text = ("  " .. v.text:gsub(" Resistance", "")), value = (valueString .. "%")}
		until true
	end

	-- Revelation Mastery perks
	for _, mastery in ipairs(GemVessels.filledMasteries()) do
		local name = getPassiveInfo(mastery):match("^[^\n]+")
		table.insert(bonuses, {bonusType = "revelation", text = "RM " .. name, value = "+" .. GemVessels.MASTERY_POINTS,
			tooltip = tr("The Revelation Mastery bonus counts towards the promotion points\ndistributed in the domain of the corresponding Revelation Perk.")})
	end

	-- Damage and healing
	local DHcount = GemAtelier:getDamageAndHealing()

	if DHcount > 0 then
		table.insert(bonuses, 1, {bonusType = "damagehealing", text = "Damage and Healing", value = "+" .. DHcount,
			tooltip = tr("Each filled Gem Vessel perk grants +1 damage and healing.")})
	end
	return bonuses
end
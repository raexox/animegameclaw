--!strict

local MachineConfig = require(script.Parent:WaitForChild("MachineConfig"))

export type RarityId = "Common" | "Rare" | "Epic" | "Legendary" | "Mythic"

export type RarityConfig = {
	Id: RarityId,
	DisplayName: string,
	Order: number,
	BaseWeight: number,
	Color: Color3,
	IncomeMultiplier: number,
}

export type FigureDefinition = {
	Id: string,
	DisplayName: string,
	PoolId: MachineConfig.PoolId,
	SubRosterId: string?,
	Rarity: RarityId,
	BaseIncomePerSec: number,
	SellValue: number,
	ModelId: string,
	AccentColor: Color3,
	AuraStyle: string,
}

export type OddsEntry = {
	Figure: FigureDefinition,
	Weight: number,
	Chance: number, -- 0..1
}

local FigureConfig = {}

FigureConfig.RarityOrder = { "Common", "Rare", "Epic", "Legendary", "Mythic" } :: { RarityId }

FigureConfig.Rarities = {
	Common = {
		Id = "Common",
		DisplayName = "Common",
		Order = 1,
		BaseWeight = 55,
		Color = Color3.fromRGB(190, 200, 214),
		IncomeMultiplier = 1.0,
	},
	Rare = {
		Id = "Rare",
		DisplayName = "Rare",
		Order = 2,
		BaseWeight = 26,
		Color = Color3.fromRGB(72, 168, 255),
		IncomeMultiplier = 2.2,
	},
	Epic = {
		Id = "Epic",
		DisplayName = "Epic",
		Order = 3,
		BaseWeight = 12,
		Color = Color3.fromRGB(182, 92, 255),
		IncomeMultiplier = 5.0,
	},
	Legendary = {
		Id = "Legendary",
		DisplayName = "Legendary",
		Order = 4,
		BaseWeight = 5.5,
		Color = Color3.fromRGB(255, 198, 52),
		IncomeMultiplier = 12.0,
	},
	Mythic = {
		Id = "Mythic",
		DisplayName = "Mythic",
		Order = 5,
		BaseWeight = 1.5,
		Color = Color3.fromRGB(255, 78, 166),
		IncomeMultiplier = 28.0,
	},
} :: { [RarityId]: RarityConfig }

local function makeFigure(
	id: string,
	displayName: string,
	poolId: MachineConfig.PoolId,
	subRosterId: string?,
	rarity: RarityId,
	baseIncome: number,
	accentColor: Color3,
	auraStyle: string
): FigureDefinition
	return {
		Id = id,
		DisplayName = displayName,
		PoolId = poolId,
		SubRosterId = subRosterId,
		Rarity = rarity,
		BaseIncomePerSec = baseIncome,
		SellValue = math.floor(baseIncome * 12),
		ModelId = "PlaceholderRig_" .. id,
		AccentColor = accentColor,
		AuraStyle = auraStyle,
	}
end

-- Original parody/DMCA-safe anime-inspired roster
local Roster: { FigureDefinition } = {
	-- SingleAnime: DragonBall ("Star Sphere Saga")
	makeFigure(
		"db_kai_kid",
		"Spiky Boy",
		"SingleAnime",
		"DragonBall",
		"Common",
		5,
		Color3.fromRGB(255, 148, 38),
		"Spark"
	),
	makeFigure(
		"db_bald_monk",
		"Solar Monk",
		"SingleAnime",
		"DragonBall",
		"Common",
		6,
		Color3.fromRGB(255, 178, 72),
		"Spark"
	),
	makeFigure(
		"db_green_sage",
		"Jade Namek",
		"SingleAnime",
		"DragonBall",
		"Rare",
		12,
		Color3.fromRGB(82, 212, 118),
		"Glow"
	),
	makeFigure(
		"db_royal_prince",
		"Crown Saiyan",
		"SingleAnime",
		"DragonBall",
		"Epic",
		28,
		Color3.fromRGB(64, 132, 255),
		"Flame"
	),
	makeFigure(
		"db_golden_tyrant",
		"Emperor Chill",
		"SingleAnime",
		"DragonBall",
		"Legendary",
		68,
		Color3.fromRGB(196, 108, 255),
		"Bolt"
	),
	makeFigure(
		"db_ultra_ray",
		"Silver Apex",
		"SingleAnime",
		"DragonBall",
		"Mythic",
		160,
		Color3.fromRGB(220, 240, 255),
		"Starlight"
	),

	-- SingleAnime: Naruto ("Leaf Shinobi")
	makeFigure(
		"nr_ramen_fox",
		"Orange Foxboy",
		"SingleAnime",
		"Naruto",
		"Common",
		6,
		Color3.fromRGB(255, 128, 36),
		"Spark"
	),
	makeFigure(
		"nr_petal_medic",
		"Blossom Healer",
		"SingleAnime",
		"Naruto",
		"Common",
		7,
		Color3.fromRGB(255, 138, 182),
		"Spark"
	),
	makeFigure(
		"nr_copy_sensei",
		"Mask Sensei",
		"SingleAnime",
		"Naruto",
		"Rare",
		15,
		Color3.fromRGB(168, 188, 212),
		"Glow"
	),
	makeFigure(
		"nr_storm_crow",
		"Eclipse Rival",
		"SingleAnime",
		"Naruto",
		"Epic",
		34,
		Color3.fromRGB(118, 86, 214),
		"Flame"
	),
	makeFigure(
		"nr_sage_toad",
		"Toad Master",
		"SingleAnime",
		"Naruto",
		"Legendary",
		78,
		Color3.fromRGB(255, 76, 76),
		"Bolt"
	),
	makeFigure(
		"nr_sun_brawler",
		"Nine-Tail Sage",
		"SingleAnime",
		"Naruto",
		"Mythic",
		185,
		Color3.fromRGB(255, 204, 58),
		"Starlight"
	),

	-- SingleAnime: OnePiece ("Pirates")
	makeFigure(
		"op_straw_cap",
		"Rubber Captain",
		"SingleAnime",
		"OnePiece",
		"Common",
		4,
		Color3.fromRGB(245, 72, 72),
		"Spark"
	),
	makeFigure(
		"op_star_chef",
		"Kick Chef",
		"SingleAnime",
		"OnePiece",
		"Common",
		5,
		Color3.fromRGB(255, 212, 74),
		"Spark"
	),
	makeFigure(
		"op_tri_blade",
		"Three-Blade Ronin",
		"SingleAnime",
		"OnePiece",
		"Rare",
		10,
		Color3.fromRGB(64, 198, 114),
		"Glow"
	),
	makeFigure(
		"op_weather_nav",
		"Tempest Navigator",
		"SingleAnime",
		"OnePiece",
		"Epic",
		24,
		Color3.fromRGB(255, 148, 56),
		"Flame"
	),
	makeFigure(
		"op_red_corsair",
		"Scarlet Admiral",
		"SingleAnime",
		"OnePiece",
		"Legendary",
		58,
		Color3.fromRGB(228, 48, 86),
		"Bolt"
	),
	makeFigure(
		"op_sun_drummer",
		"Cloud Gear Hero",
		"SingleAnime",
		"OnePiece",
		"Mythic",
		140,
		Color3.fromRGB(245, 245, 255),
		"Starlight"
	),

	-- SingleAnime: FairyTail ("Mystic Guild")
	makeFigure(
		"ft_ember_mage",
		"Cinder Scarf",
		"SingleAnime",
		"FairyTail",
		"Common",
		7,
		Color3.fromRGB(255, 102, 138),
		"Spark"
	),
	makeFigure(
		"ft_frost_sculpt",
		"Ice Carver",
		"SingleAnime",
		"FairyTail",
		"Common",
		8,
		Color3.fromRGB(98, 206, 255),
		"Spark"
	),
	makeFigure(
		"ft_star_summoner",
		"Zodiac Keeper",
		"SingleAnime",
		"FairyTail",
		"Rare",
		17,
		Color3.fromRGB(255, 224, 96),
		"Glow"
	),
	makeFigure(
		"ft_armor_valkyrie",
		"Crimson Knight",
		"SingleAnime",
		"FairyTail",
		"Epic",
		38,
		Color3.fromRGB(226, 62, 78),
		"Flame"
	),
	makeFigure(
		"ft_iron_brawler",
		"Steel Roarer",
		"SingleAnime",
		"FairyTail",
		"Legendary",
		88,
		Color3.fromRGB(162, 174, 194),
		"Bolt"
	),
	makeFigure(
		"ft_sky_empress",
		"Starlight Guildmaster",
		"SingleAnime",
		"FairyTail",
		"Mythic",
		210,
		Color3.fromRGB(255, 128, 232),
		"Starlight"
	),

	-- OldGen
	makeFigure(
		"og_spirit_punk",
		"Spirit Delinquent",
		"OldGen",
		nil,
		"Common",
		8,
		Color3.fromRGB(58, 196, 118),
		"Spark"
	),
	makeFigure("og_card_tamer", "Deck Champion", "OldGen", nil, "Common", 9, Color3.fromRGB(255, 198, 72), "Spark"),
	makeFigure("og_alchem_kid", "Brass Alchemist", "OldGen", nil, "Rare", 19, Color3.fromRGB(238, 78, 78), "Glow"),
	makeFigure("og_mecha_pilot", "Cobalt Pilot", "OldGen", nil, "Epic", 42, Color3.fromRGB(82, 152, 255), "Flame"),
	makeFigure(
		"og_blade_wanderer",
		"Scarred Ronin",
		"OldGen",
		nil,
		"Legendary",
		96,
		Color3.fromRGB(255, 112, 86),
		"Bolt"
	),
	makeFigure(
		"og_comet_brawler",
		"Fist of Stars",
		"OldGen",
		nil,
		"Mythic",
		230,
		Color3.fromRGB(186, 124, 255),
		"Starlight"
	),

	-- BigThree
	makeFigure("bt_soul_striker", "Hollow Blade", "BigThree", nil, "Common", 10, Color3.fromRGB(255, 138, 48), "Spark"),
	makeFigure("bt_tide_scout", "Anchor Kid", "BigThree", nil, "Common", 11, Color3.fromRGB(64, 178, 255), "Spark"),
	makeFigure("bt_wind_ninja", "Gale Runner", "BigThree", nil, "Rare", 24, Color3.fromRGB(92, 224, 178), "Glow"),
	makeFigure("bt_moon_reaper", "Lunar Captain", "BigThree", nil, "Epic", 54, Color3.fromRGB(122, 168, 255), "Flame"),
	makeFigure(
		"bt_ocean_emperor",
		"Wave Monarch",
		"BigThree",
		nil,
		"Legendary",
		120,
		Color3.fromRGB(255, 198, 62),
		"Bolt"
	),
	makeFigure(
		"bt_eclipse_titan",
		"Solar Reaper",
		"BigThree",
		nil,
		"Mythic",
		290,
		Color3.fromRGB(255, 92, 172),
		"Starlight"
	),

	-- Isekai
	makeFigure("is_blob_noble", "Gel Sovereign", "Isekai", nil, "Common", 12, Color3.fromRGB(92, 206, 255), "Spark"),
	makeFigure("is_boom_witch", "Boom Apprentice", "Isekai", nil, "Common", 13, Color3.fromRGB(255, 98, 86), "Spark"),
	makeFigure("is_shield_hero", "Bastion Knight", "Isekai", nil, "Rare", 29, Color3.fromRGB(86, 214, 138), "Glow"),
	makeFigure("is_shadow_mage", "Night Strategist", "Isekai", nil, "Epic", 66, Color3.fromRGB(152, 86, 255), "Flame"),
	makeFigure("is_bone_lord", "Overlord Lich", "Isekai", nil, "Legendary", 150, Color3.fromRGB(218, 86, 255), "Bolt"),
	makeFigure("is_time_saint", "Chrono Saint", "Isekai", nil, "Mythic", 360, Color3.fromRGB(255, 232, 128), "Starlight"),
}

FigureConfig.All = Roster
FigureConfig.ById = {} :: { [string]: FigureDefinition }

for _, fig in Roster do
	FigureConfig.ById[fig.Id] = fig
end

function FigureConfig.GetById(figureId: string): FigureDefinition?
	return FigureConfig.ById[figureId]
end

function FigureConfig.GetRoster(poolId: MachineConfig.PoolId, subRosterId: string?): { FigureDefinition }
	local list: { FigureDefinition } = {}
	for _, fig in Roster do
		if fig.PoolId == poolId then
			if subRosterId then
				if fig.SubRosterId == subRosterId then
					table.insert(list, fig)
				end
			elseif fig.SubRosterId == nil then
				table.insert(list, fig)
			end
		end
	end
	return list
end

-- Single source of truth for BOTH server RNG rolls and client odds disclosure UI.
-- Luck multiplier boosts higher rarities while keeping exact normalized odds summing to 100%.
function FigureConfig.GetOddsTable(
	poolId: MachineConfig.PoolId,
	subRosterId: string?,
	variantId: MachineConfig.VariantId,
	extraLuckMultiplier: number?
): { OddsEntry }
	local roster = FigureConfig.GetRoster(poolId, subRosterId)
	local variant = MachineConfig.Variants[variantId]
	local luck = (if variant then variant.LuckMultiplier else 1.0) * (extraLuckMultiplier or 1.0)

	local entries: { OddsEntry } = {}
	local totalWeight = 0

	for _, fig in roster do
		local rarityInfo = FigureConfig.Rarities[fig.Rarity]
		local orderBoost = math.max(0, rarityInfo.Order - 1)
		-- Higher rarity scales up smoothly with luck
		local weight = rarityInfo.BaseWeight * (luck ^ (orderBoost * 0.55))
		totalWeight += weight
		table.insert(entries, {
			Figure = fig,
			Weight = weight,
			Chance = 0,
		})
	end

	if totalWeight > 0 then
		for _, entry in entries do
			entry.Chance = entry.Weight / totalWeight
		end
	end

	return entries
end

-- Chance per figure rarity for one machine, commonest first
function FigureConfig.GetRarityOdds(
	poolId: MachineConfig.PoolId,
	subRosterId: string?,
	variantId: MachineConfig.VariantId
): { { Rarity: RarityConfig, Chance: number } }
	local byRarity: { [string]: number } = {}
	for _, entry in FigureConfig.GetOddsTable(poolId, subRosterId, variantId, 1.0) do
		byRarity[entry.Figure.Rarity] = (byRarity[entry.Figure.Rarity] or 0) + entry.Chance
	end
	local list = {}
	for _, rarityId in FigureConfig.RarityOrder do
		if byRarity[rarityId] then
			table.insert(list, { Rarity = FigureConfig.Rarities[rarityId], Chance = byRarity[rarityId] })
		end
	end
	return list
end

return FigureConfig

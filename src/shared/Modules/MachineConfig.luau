--!strict

export type PoolId = "OldGen" | "BigThree" | "Isekai" | "SingleAnime"
export type VariantId =
	"Normal"
	| "Gold"
	| "Diamond"
	| "Tide"
	| "Curse"
	| "Cowling"
	| "Menacing"
	| "Armored"
	| "Hollow"
	| "Super"
	| "Spark"
	| "Maou"
	| "Rikudou"
	| "Conqueror"
	| "Umbra"
	| "Omnipotent"

export type VariantConfig = {
	Id: VariantId,
	DisplayName: string,
	Order: number,
	RollWeight: number,
	CostMultiplier: number,
	BoxCount: number,
	LuckMultiplier: number,
	IncomeMultiplier: number,
	RefillTokens: number,
	VoltageBias: number,
	PrimaryColor: Color3,
	AccentColor: Color3,
}

export type SubRosterConfig = {
	Id: string,
	DisplayName: string,
	BaseConstructCost: number,
	AccentColor: Color3,
	CustomCost: { [VariantId]: number }?,
}

export type PoolConfig = {
	Id: PoolId,
	DisplayName: string,
	Order: number,
	BaseConstructCost: number,
	AccentColor: Color3,
	SubRosters: { SubRosterConfig }?,
	CustomCost: { [VariantId]: number }?,
}

local MachineConfig = {}

MachineConfig.VariantOrder = {} :: { VariantId }
MachineConfig.Variants = {} :: { [VariantId]: VariantConfig }
local totalVariantWeight = 0

type Balance = {
	Weight: number,
	Crates: number,
	Income: number,
	Cost: number,
	Luck: number?,
	Refill: number?,
	Voltage: number?,
}

local function addVariant(id: VariantId, balance: Balance, primary: string, accent: string)
	table.insert(MachineConfig.VariantOrder, id)
	totalVariantWeight += balance.Weight
	MachineConfig.Variants[id] = {
		Id = id,
		DisplayName = id,
		Order = #MachineConfig.VariantOrder,
		RollWeight = balance.Weight,
		BoxCount = balance.Crates,
		IncomeMultiplier = balance.Income,
		CostMultiplier = balance.Cost,
		-- Tide and above keep the previous maximum luck, refill price and claw difficulty.
		LuckMultiplier = balance.Luck or 4,
		RefillTokens = balance.Refill or 8,
		VoltageBias = balance.Voltage or -2,
		PrimaryColor = Color3.fromHex(primary),
		AccentColor = Color3.fromHex(accent),
	}
end

-- Commonest first. Weights total 10,000 across every roster. The last two values tint trim and aura.
addVariant(
	"Normal",
	{ Weight = 2948, Crates = 12, Income = 1, Cost = 1, Luck = 1, Refill = 2, Voltage = 0 },
	"#F0F4FA",
	"#52A5FF"
)
addVariant(
	"Gold",
	{ Weight = 2700, Crates = 10, Income = 1.3, Cost = 5.2, Luck = 1.5, Refill = 3, Voltage = -1 },
	"#FFD646",
	"#FFA214"
)
addVariant(
	"Diamond",
	{ Weight = 1900, Crates = 8, Income = 1.6, Cost = 13, Luck = 2.4, Refill = 5 },
	"#73E8FF",
	"#30AFFF"
)
addVariant("Tide", { Weight = 700, Crates = 6, Income = 2, Cost = 32 }, "#299CFF", "#68FFF1")
addVariant("Curse", { Weight = 500, Crates = 6, Income = 5, Cost = 48 }, "#536AFF", "#78C9FF")
addVariant("Cowling", { Weight = 400, Crates = 6, Income = 8, Cost = 64 }, "#31E596", "#9CFFDD")
addVariant("Menacing", { Weight = 300, Crates = 6, Income = 11, Cost = 80 }, "#B464F9", "#FA81FF")
addVariant("Armored", { Weight = 225, Crates = 5, Income = 14, Cost = 100 }, "#8994A8", "#E4EDFF")
addVariant("Hollow", { Weight = 140, Crates = 5, Income = 17, Cost = 128 }, "#FFF2DD", "#FF7154")
addVariant("Super", { Weight = 80, Crates = 5, Income = 20, Cost = 160 }, "#FFF54E", "#FFF8B6")
addVariant("Spark", { Weight = 50, Crates = 5, Income = 25, Cost = 200 }, "#FF505D", "#FFAE7C")
addVariant("Maou", { Weight = 28, Crates = 4, Income = 35, Cost = 256 }, "#D479FF", "#90ECFF")
addVariant("Rikudou", { Weight = 16, Crates = 4, Income = 40, Cost = 320 }, "#FF902F", "#FFE89C")
addVariant("Conqueror", { Weight = 9, Crates = 4, Income = 50, Cost = 400 }, "#FF3275", "#FF99BD")
addVariant("Umbra", { Weight = 3, Crates = 4, Income = 70, Cost = 560 }, "#886DDE", "#C7BCFF")
addVariant("Omnipotent", { Weight = 1, Crates = 3, Income = 100, Cost = 800 }, "#FFFBC0", "#95FFFA")

function MachineConfig.GetVariantChance(id: VariantId): number
	return MachineConfig.Variants[id].RollWeight / totalVariantWeight
end

-- Match chances for extra chests decrease as special variants become rarer.
local extraMatchPercent: { [VariantId]: number } = {
	Tide = 30, Curse = 27, Cowling = 24, Menacing = 21, Armored = 18, Hollow = 15,
	Super = 12, Spark = 10, Maou = 8, Rikudou = 6, Conqueror = 4, Umbra = 2, Omnipotent = 1,
}

function MachineConfig.GetExtraChestOdds(id: VariantId): { [VariantId]: number }
	if id == "Normal" then
		return { Normal = 100 }
	elseif id == "Gold" then
		return { Normal = 20, Gold = 80 }
	elseif id == "Diamond" then
		return { Normal = 25, Gold = 10, Diamond = 65 }
	end
	local match = extraMatchPercent[id]
	local rest = 100 - match
	return { Normal = rest * 0.60, Gold = rest * 0.25, Diamond = rest * 0.15, [id] = match }
end

-- Called by the server once per fresh load. Respawns reuse the remaining list.
function MachineConfig.RollStock(id: VariantId, count: number, rng: Random): { VariantId }
	local stock: { VariantId } = {}
	if count <= 0 then
		return stock
	end
	local guaranteed = rng:NextInteger(1, count)
	local odds = MachineConfig.GetExtraChestOdds(id)
	for i = 1, count do
		local prize = id
		if i ~= guaranteed then
			local roll = rng:NextInteger(1, 10000)
			for _, candidate in MachineConfig.VariantOrder do
				roll -= math.round((odds[candidate] or 0) * 100)
				if roll <= 0 then
					prize = candidate
					break
				end
			end
		end
		stock[i] = prize
	end
	return stock
end

function MachineConfig.GetRefillCost(id: VariantId, paidRefills: number?): number
	local count = math.clamp(math.floor(paidRefills or 0), 0, 30)
	return MachineConfig.Variants[id].RefillTokens * 2 ^ count
end

MachineConfig.PoolOrder = { "SingleAnime", "OldGen", "BigThree", "Isekai" } :: { PoolId }

MachineConfig.Pools = {
	SingleAnime = {
		Id = "SingleAnime",
		DisplayName = "Single Anime",
		Order = 1,
		BaseConstructCost = 100,
		AccentColor = Color3.fromRGB(255, 138, 43),
		SubRosters = {
			{
				Id = "DragonBall",
				DisplayName = "Star Sphere Saga",
				BaseConstructCost = 120,
				AccentColor = Color3.fromRGB(255, 152, 34),
			},
			{
				Id = "Naruto",
				DisplayName = "Leaf Shinobi",
				BaseConstructCost = 140,
				AccentColor = Color3.fromRGB(255, 114, 52),
			},
			{
				Id = "OnePiece",
				DisplayName = "Pirates",
				BaseConstructCost = 100, -- Baseline anchor: Normal = $100
				AccentColor = Color3.fromRGB(235, 68, 76),
			},
			{
				Id = "FairyTail",
				DisplayName = "Mystic Guild",
				BaseConstructCost = 160,
				AccentColor = Color3.fromRGB(255, 94, 168),
			},
		},
	},
	OldGen = {
		Id = "OldGen",
		DisplayName = "Old Gen Classics",
		Order = 2,
		BaseConstructCost = 180,
		AccentColor = Color3.fromRGB(255, 98, 98),
	},
	BigThree = {
		Id = "BigThree",
		DisplayName = "Titan Trio",
		Order = 3,
		BaseConstructCost = 240,
		AccentColor = Color3.fromRGB(66, 178, 255),
	},
	Isekai = {
		Id = "Isekai",
		DisplayName = "Another World",
		Order = 4,
		BaseConstructCost = 300,
		AccentColor = Color3.fromRGB(162, 102, 255),
	},
} :: { [PoolId]: PoolConfig }

export type RosterUnlock = {
	PoolId: PoolId,
	SubRosterId: string?,
	RollWeight: number,
}

-- ROSTER PROGRESSION: edit this list to change what players start with and what each roster upgrade unlocks.
-- The first entry is the starting roster. Every purchase at the plot's roster upgrade button unlocks the next entry.
-- RollWeight = how often an unlocked roster comes up when rolling (higher = more often).
MachineConfig.RosterProgression = {
	{ PoolId = "SingleAnime", SubRosterId = "OnePiece", RollWeight = 40 },
	{ PoolId = "SingleAnime", SubRosterId = "DragonBall", RollWeight = 34 },
	{ PoolId = "SingleAnime", SubRosterId = "Naruto", RollWeight = 28 },
	{ PoolId = "SingleAnime", SubRosterId = "FairyTail", RollWeight = 23 },
	{ PoolId = "OldGen", RollWeight = 18 },
	{ PoolId = "BigThree", RollWeight = 14 },
	{ PoolId = "Isekai", RollWeight = 10 },
} :: { RosterUnlock }

-- Cash price of a roster upgrade: base * multiplier ^ (upgrades already bought)
MachineConfig.RosterUpgradeBaseCost = 1000
MachineConfig.RosterUpgradeCostMultiplier = 4

MachineConfig.StarterMachine = {
	PoolId = MachineConfig.RosterProgression[1].PoolId,
	SubRosterId = MachineConfig.RosterProgression[1].SubRosterId,
	VariantId = "Normal" :: VariantId,
}

-- The roster the next upgrade unlocks and its price; nil when every roster is unlocked
function MachineConfig.GetNextRosterUpgrade(rosterLevel: number): (RosterUnlock?, number)
	local cost = MachineConfig.RosterUpgradeBaseCost
		* MachineConfig.RosterUpgradeCostMultiplier ^ math.max(0, rosterLevel - 1)
	return MachineConfig.RosterProgression[rosterLevel + 1], math.floor(cost)
end

function MachineConfig.GetSubRoster(poolId: PoolId, subRosterId: string?): SubRosterConfig?
	local pool = MachineConfig.Pools[poolId]
	if not pool or not pool.SubRosters or not subRosterId then
		return nil
	end
	for _, sub in pool.SubRosters do
		if sub.Id == subRosterId then
			return sub
		end
	end
	return nil
end

function MachineConfig.GetMachineKey(poolId: PoolId, subRosterId: string?): string
	if subRosterId and subRosterId ~= "" then
		return poolId .. ":" .. subRosterId
	end
	return poolId
end

function MachineConfig.GetMachineDisplayName(poolId: PoolId, subRosterId: string?, variantId: VariantId?): string
	local pool = MachineConfig.Pools[poolId]
	local baseName = if pool then pool.DisplayName else tostring(poolId)
	local sub = MachineConfig.GetSubRoster(poolId, subRosterId)
	if sub then
		baseName = sub.DisplayName
	end
	if variantId then
		local variant = MachineConfig.Variants[variantId]
		if variant then
			return variant.DisplayName .. " " .. baseName
		end
	end
	return baseName
end

function MachineConfig.GetConstructCost(poolId: PoolId, subRosterId: string?, variantId: VariantId): number
	local pool = MachineConfig.Pools[poolId]
	local variant = MachineConfig.Variants[variantId]
	if not pool or not variant then
		return 100
	end

	local sub = MachineConfig.GetSubRoster(poolId, subRosterId)
	if sub and sub.CustomCost and sub.CustomCost[variantId] then
		return sub.CustomCost[variantId]
	end
	if pool.CustomCost and pool.CustomCost[variantId] then
		return pool.CustomCost[variantId]
	end

	local baseCost = if sub then sub.BaseConstructCost else pool.BaseConstructCost
	return math.floor((baseCost * variant.CostMultiplier) + 0.5)
end

function MachineConfig.GetAccentColor(poolId: PoolId, subRosterId: string?): Color3
	local sub = MachineConfig.GetSubRoster(poolId, subRosterId)
	if sub then
		return sub.AccentColor
	end
	local pool = MachineConfig.Pools[poolId]
	if pool then
		return pool.AccentColor
	end
	return Color3.fromRGB(255, 160, 60)
end

function MachineConfig.IsValidMachine(poolId: string, subRosterId: string?, variantId: string): boolean
	local pool = (MachineConfig.Pools :: { [string]: PoolConfig })[poolId]
	local variant = (MachineConfig.Variants :: { [string]: VariantConfig })[variantId]
	if not pool or not variant then
		return false
	end
	if pool.SubRosters then
		if not subRosterId then
			return false
		end
		return MachineConfig.GetSubRoster(pool.Id, subRosterId) ~= nil
	end
	return subRosterId == nil or subRosterId == ""
end

export type RosterGroup = {
	PoolId: PoolId,
	SubRosterId: string?,
	Name: string,
	Accent: Color3,
}

-- Every roster the Index and Machines windows list: sub-rosters expanded, in pool order
function MachineConfig.GetRosterGroups(): { RosterGroup }
	local groups: { RosterGroup } = {}
	for _, poolId in MachineConfig.PoolOrder do
		local pool = MachineConfig.Pools[poolId]
		if pool then
			if pool.SubRosters and #pool.SubRosters > 0 then
				for _, sub in pool.SubRosters do
					table.insert(groups, {
						PoolId = pool.Id,
						SubRosterId = sub.Id,
						Name = sub.DisplayName,
						Accent = sub.AccentColor,
					})
				end
			else
				table.insert(groups, {
					PoolId = pool.Id,
					SubRosterId = nil,
					Name = pool.DisplayName,
					Accent = pool.AccentColor,
				})
			end
		end
	end
	return groups
end

function MachineConfig.NormalizeVariantId(variantId: string?): VariantId
	if variantId and (MachineConfig.Variants :: { [string]: VariantConfig })[variantId] then
		return variantId :: VariantId
	end
	return "Normal"
end

function MachineConfig.GetVariantIncomeMultiplier(variantId: string?): number
	return MachineConfig.Variants[MachineConfig.NormalizeVariantId(variantId)].IncomeMultiplier
end

function MachineConfig.GetFigureIncome(baseIncomePerSec: number, variantId: string?): number
	return math.floor((baseIncomePerSec * MachineConfig.GetVariantIncomeMultiplier(variantId)) + 0.5)
end

function MachineConfig.GetFigureSellValue(baseSellValue: number, variantId: string?): number
	return math.floor((baseSellValue * MachineConfig.GetVariantIncomeMultiplier(variantId)) + 0.5)
end

-- Variants above 50x income have one spare try. Others have two.
function MachineConfig.GetBaseTries(variantId: VariantId): number
	local variant = MachineConfig.Variants[variantId] or MachineConfig.Variants.Normal
	return variant.BoxCount + (if variant.IncomeMultiplier > 50 then 1 else 2)
end

return MachineConfig

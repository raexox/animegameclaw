--!strict

export type PoolId = "OldGen" | "BigThree" | "Isekai" | "SingleAnime"
export type TierId = "Normal" | "Gold" | "Diamond" | "Cosmic"

export type TierConfig = {
	Id: TierId,
	DisplayName: string,
	Order: number,
	RollWeight: number,
	CostMultiplier: number,
	BoxCount: number,
	ClawTries: number,
	LuckMultiplier: number,
	IncomeAuraMultiplier: number,
	PrimaryColor: Color3,
	AccentColor: Color3,
}

export type SubRosterConfig = {
	Id: string,
	DisplayName: string,
	BaseConstructCost: number,
	AccentColor: Color3,
	CustomCost: { [TierId]: number }?,
}

export type PoolConfig = {
	Id: PoolId,
	DisplayName: string,
	Order: number,
	BaseConstructCost: number,
	AccentColor: Color3,
	SubRosters: { SubRosterConfig }?,
	CustomCost: { [TierId]: number }?,
}

export type MachineRef = {
	PoolId: PoolId,
	SubRosterId: string?,
	TierId: TierId,
}

local MachineConfig = {}

MachineConfig.TierOrder = { "Normal", "Gold", "Diamond", "Cosmic" } :: { TierId }

MachineConfig.Tiers = {
	Normal = {
		Id = "Normal",
		DisplayName = "Normal",
		Order = 1,
		RollWeight = 62,
		CostMultiplier = 1.0,
		BoxCount = 6,
		ClawTries = 9, -- Always >2 tries over max boxes (6 + 3)
		LuckMultiplier = 1.0,
		IncomeAuraMultiplier = 1.0,
		PrimaryColor = Color3.fromRGB(240, 244, 250),
		AccentColor = Color3.fromRGB(82, 165, 255),
	},
	Gold = {
		Id = "Gold",
		DisplayName = "Gold",
		Order = 2,
		RollWeight = 24,
		CostMultiplier = 2.6,
		BoxCount = 8,
		ClawTries = 11, -- Always >2 tries over max boxes (8 + 3)
		LuckMultiplier = 1.5,
		IncomeAuraMultiplier = 1.5,
		PrimaryColor = Color3.fromRGB(255, 214, 70),
		AccentColor = Color3.fromRGB(255, 162, 20),
	},
	Diamond = {
		Id = "Diamond",
		DisplayName = "Diamond",
		Order = 3,
		RollWeight = 11,
		CostMultiplier = 6.5,
		BoxCount = 10,
		ClawTries = 13, -- Always >2 tries over max boxes (10 + 3)
		LuckMultiplier = 2.4,
		IncomeAuraMultiplier = 2.5,
		PrimaryColor = Color3.fromRGB(115, 232, 255),
		AccentColor = Color3.fromRGB(48, 175, 255),
	},
	Cosmic = {
		Id = "Cosmic",
		DisplayName = "Cosmic",
		Order = 4,
		RollWeight = 3,
		CostMultiplier = 16.0,
		BoxCount = 12,
		ClawTries = 15, -- Always >2 tries over max boxes (12 + 3)
		LuckMultiplier = 4.0,
		IncomeAuraMultiplier = 4.5,
		PrimaryColor = Color3.fromRGB(168, 92, 255),
		AccentColor = Color3.fromRGB(255, 92, 198),
	},
} :: { [TierId]: TierConfig }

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
	TierId = "Normal" :: TierId,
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

function MachineConfig.GetMachineDisplayName(poolId: PoolId, subRosterId: string?, tierId: TierId?): string
	local pool = MachineConfig.Pools[poolId]
	local baseName = if pool then pool.DisplayName else tostring(poolId)
	local sub = MachineConfig.GetSubRoster(poolId, subRosterId)
	if sub then
		baseName = sub.DisplayName
	end
	if tierId then
		local tier = MachineConfig.Tiers[tierId]
		if tier then
			return tier.DisplayName .. " " .. baseName
		end
	end
	return baseName
end

function MachineConfig.GetConstructCost(poolId: PoolId, subRosterId: string?, tierId: TierId): number
	local pool = MachineConfig.Pools[poolId]
	local tier = MachineConfig.Tiers[tierId]
	if not pool or not tier then
		return 100
	end

	local sub = MachineConfig.GetSubRoster(poolId, subRosterId)
	if sub and sub.CustomCost and sub.CustomCost[tierId] then
		return sub.CustomCost[tierId]
	end
	if pool.CustomCost and pool.CustomCost[tierId] then
		return pool.CustomCost[tierId]
	end

	local baseCost = if sub then sub.BaseConstructCost else pool.BaseConstructCost
	return math.floor((baseCost * tier.CostMultiplier) + 0.5)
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

function MachineConfig.IsValidMachine(poolId: string, subRosterId: string?, tierId: string): boolean
	local pool = (MachineConfig.Pools :: { [string]: PoolConfig })[poolId]
	local tier = (MachineConfig.Tiers :: { [string]: TierConfig })[tierId]
	if not pool or not tier then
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

function MachineConfig.NormalizeTierId(tierId: string?): TierId
	if tierId and (MachineConfig.Tiers :: { [string]: TierConfig })[tierId] then
		return tierId :: TierId
	end
	return "Normal"
end

function MachineConfig.GetTierIncomeMultiplier(tierId: string?): number
	local tier = MachineConfig.Tiers[MachineConfig.NormalizeTierId(tierId)]
	return if tier then tier.IncomeAuraMultiplier else 1.0
end

function MachineConfig.GetFigureIncome(baseIncomePerSec: number, tierId: string?): number
	return math.floor((baseIncomePerSec * MachineConfig.GetTierIncomeMultiplier(tierId)) + 0.5)
end

function MachineConfig.GetFigureSellValue(baseSellValue: number, tierId: string?): number
	return math.floor((baseSellValue * MachineConfig.GetTierIncomeMultiplier(tierId)) + 0.5)
end

-- Minimum tries guaranteed on any machine: strictly more than 2 over max BoxCount (i.e. BoxCount + 3)
function MachineConfig.GetBaseTries(tierId: TierId): number
	local tier = MachineConfig.Tiers[tierId] or MachineConfig.Tiers.Normal
	return math.max(tier.ClawTries, tier.BoxCount + 3)
end

return MachineConfig

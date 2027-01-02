--!strict

export type PassIds = {
	DoubleCash: number,
	LuckyClaw: number,
	AutoDrop: number,
	InstantReroll: number,
}

export type TokenPack = {
	Id: string,
	ProductId: number,
	Tokens: number,
	Label: string,
}

export type UpgradeKey = "WalkSpeed" | "Income" | "ExpandBase" | "BonusTryChance" | "BonusTryAmount" | "FigureCap"

export type UpgradeDef = {
	Key: UpgradeKey,
	Name: string,
	Description: string,
	BaseCost: number,
	CostMultiplier: number,
	MaxLevel: number,
	PerLevel: number, -- WalkSpeed: studs/s, Income: fraction, ExpandBase: display pads
}

export type PlaytimeReward = {
	Minutes: number,
	Cash: number,
	Tokens: number,
}

local GameConfig = {
	GameName = "Clawanime",
	Version = "0.1.0",
	DataSchemaVersion = 6,

	-- Server / Plaza layout
	MaxPlots = 8,
	CasesPerFloor = 12, -- pads on the plot template; floor 1 has them all, ExpandBase adds the rest one by one
	InventoryLimit = 250,

	-- Economy baselines
	StartingCash = 0,
	StartingTokens = 5,
	OfflineMaxSeconds = 24 * 60 * 60,
	OfflineDoubleTokenCost = 5,
	SkipAllTokenCost = 1, -- temporary price per batch during testing

	-- Ten seconds of starting income for level 2, then +16% per step.
	BaseFigureCap = 25,
	FigureIncomePerLevel = 0.35,
	FigureCostGrowth = 1.16,

	-- Index: tokens for each figure discovered for the first time
	IndexDiscoverTokens = 2,

	-- Expansion ratios after floor two, in floor order. Repeat the last
	-- ratio until a future update adds another floor-specific rate.
	ExpansionGrowth = { 2.1, 2.2 },

	-- Upgrades menu (cost = BaseCost * CostMultiplier ^ level for fixed rates)
	BaseWalkSpeed = 16,
	Upgrades = {
		{
			Key = "WalkSpeed",
			Name = "Walk Speed",
			Description = "+2 walk speed",
			BaseCost = 150,
			CostMultiplier = 1.9,
			MaxLevel = 10,
			PerLevel = 2,
		},
		{
			Key = "Income",
			Name = "Cash Boost",
			Description = "+10% cash from figures",
			BaseCost = 300,
			CostMultiplier = 2.2,
			MaxLevel = 10,
			PerLevel = 0.1,
		},
		{
			Key = "ExpandBase",
			Name = "Expand Base",
			Description = "+1 display pad. Full floors start a new one",
			BaseCost = 500,
			CostMultiplier = 2,
			MaxLevel = 108, -- 9 extra floors of 12; every floor is ~130 parts, so check performance before raising
			PerLevel = 1,
		},
		{
			Key = "BonusTryChance",
			Name = "Extra Try Chance",
			Description = "+1% chance for a machine to spawn with bonus tries (MVP: 0%)",
			BaseCost = 3_000_000,
			CostMultiplier = 1.55,
			MaxLevel = 15,
			PerLevel = 1,
		},
		{
			Key = "BonusTryAmount",
			Name = "Extra Try Amount",
			Description = "+1 spontaneous bonus try when Extra Try triggers (MVP: +0)",
			BaseCost = 3_000_000,
			CostMultiplier = 3.2,
			MaxLevel = 10,
			PerLevel = 1,
		},
		{
			Key = "FigureCap",
			Name = "Figure Level Cap",
			Description = "+5 max levels for every figure, up to 50",
			BaseCost = 10_000_000,
			CostMultiplier = 3,
			MaxLevel = 5,
			PerLevel = 5,
		},
	} :: { UpgradeDef },

	-- Rewards menu: unlocked by playtime, reset every 24 h (UTC day)
	PlaytimeRewards = {
		{ Minutes = 5, Cash = 250, Tokens = 0 },
		{ Minutes = 10, Cash = 0, Tokens = 3 },
		{ Minutes = 20, Cash = 1000, Tokens = 0 },
		{ Minutes = 30, Cash = 0, Tokens = 6 },
		{ Minutes = 45, Cash = 4000, Tokens = 0 },
		{ Minutes = 60, Cash = 0, Tokens = 10 },
		{ Minutes = 90, Cash = 12000, Tokens = 0 },
		{ Minutes = 120, Cash = 0, Tokens = 20 },
	} :: { PlaytimeReward },

	-- Recovery restores remaining stock, tries and refill history.
	-- Costs tokens while testing; meant to become a Robux developer product.
	RecoverTokenCost = 5,

	-- DataStore & Session Locking
	DataStoreName = "Clawanime_PlayerData_v1",
	LeaseSeconds = 180,
	AutosaveIntervalSeconds = 60,
	BindToCloseTimeoutSeconds = 20,
	MaxDataRetries = 4,
	RetryBaseDelaySeconds = 0.6,

	-- Claw machine difficulty & physics (voltage is hidden server-side)
	Claw = {
		BoxAreaHalfX = 3.8,
		BoxAreaHalfZ = 2.5,
		ChuteLocalX = 3.8, -- Front-left corner towards player (camera faces +Z from -Z)
		ChuteLocalZ = -2.5,
		BedY = 4.25,
		ChuteHeight = 0.78,
		ChuteOuterWidth = 2.48,
		DepositSeconds = 0.36,
		BounceDepositSeconds = 0.5,
		ChuteExclusionRadius = 1.65,
		GrabRadius = 1.15, -- Tight center-hitbox grab radius
		GoodGrabRadius = 0.16, -- studs from center, keeps the original voltage odds
		PerfectGrabRadius = 0.04, -- guaranteed hold
		OrdinarySlipMultiplier = 1.30,
		CrowdedDistance = 2.4, -- center-to-center distance in studs
		CrowdedVoltagePenalty = 2,
		PrizeZoneScale = 0.85,
		HitboxSize = 0.55,
		SwayMaxOffsetStuds = 1.25,
		SwayAffectsHitbox = true,
		ReturnCarryDuration = 0.85,
		DropWindowMultiplier = 1.15, -- Max random drop time slightly exceeds return duration
		SlipTellLeadSeconds = 0.2,
		ChuteDepositHalfSize = 1.55, -- guaranteed deposit if a slipped box collides with the chute rim (1.24 + margin)
		ChuteBounceRadius = 1.85,
		ChuteBounceChance = 0.3,
		PityMissThreshold = 3,
		PityVoltageBonus = 4,
		StrongClawSlipMultiplier = 0.5,
		VoltageMin = 1,
		VoltageMax = 20,
		VoltageRef = 13, -- Most probable voltage (MVP baseline)
		DropChanceAtMax = 0.1, -- 10% drop at voltage 20
		DropChanceAtRef = 0.3, -- 30% drop at voltage 13
	},

	-- Rate limiting defaults (requests per window)
	DefaultRateLimitWindow = 1.0,
	DefaultRateLimitMax = 6,

	-- Monetization placeholders (0 = disabled / Studio test-safe)
	GamePasses = {
		DoubleCash = 0,
		LuckyClaw = 0,
		AutoDrop = 0,
		InstantReroll = 0,
	} :: PassIds,

	TokenPacks = {
		{ Id = "TokensSmall", ProductId = 0, Tokens = 15, Label = "15 Tokens" },
		{ Id = "TokensMedium", ProductId = 0, Tokens = 50, Label = "50 Tokens" },
		{ Id = "TokensLarge", ProductId = 0, Tokens = 140, Label = "140 Tokens" },
		{ Id = "TokensMega", ProductId = 0, Tokens = 320, Label = "320 Tokens" },
	} :: { TokenPack },
}

-- Count individual carried items, including every copy in a stack.
function GameConfig.GetCarriedItemCount(data: { [string]: any }): number
	local placed: { [string]: boolean } = {}
	for _, floor in data.PlacedFigures or {} do
		for _, id in floor do placed[id] = true end
	end
	local count = 0
	for id in data.Inventory or {} do
		if not placed[id] then count += 1 end
	end
	return count
end

function GameConfig.GetFigureUpgradeCost(baseIncome: number, variantMultiplier: number, level: number): number
	return math.ceil(baseIncome * variantMultiplier * 10 * GameConfig.FigureCostGrowth ^ (level - 1))
end

function GameConfig.GetFigureLevelIncomeMultiplier(level: number): number
	return 1 + (level - 1) * GameConfig.FigureIncomePerLevel
end

function GameConfig.GetUpgrade(key: string): UpgradeDef?
	for _, def in GameConfig.Upgrades do
		if def.Key == key then
			return def
		end
	end
	return nil
end

function GameConfig.GetUpgradeCost(def: UpgradeDef, level: number): number
	if def.Key == "ExpandBase" then
		-- The first pad is the base price. Each following pad uses the
		-- destination floor's ratio, preserving all earlier prices.
		local width = GameConfig.CasesPerFloor
		local price = def.BaseCost * def.CostMultiplier ^ math.min(level, width - 1)
		local remaining = level - (width - 1)
		local rates = GameConfig.ExpansionGrowth
		local index = 1
		while remaining > 0 do
			local steps = math.min(remaining, width)
			price *= rates[math.min(index, #rates)] ^ steps
			remaining -= steps
			index += 1
		end
		return math.floor(price)
	end
	return math.floor(def.BaseCost * def.CostMultiplier ^ level)
end

-- Player data -> upgrade level (missing table on old profiles reads as 0)
function GameConfig.GetUpgradeLevel(data: { [string]: any }, key: UpgradeKey): number
	local upgrades = data.Upgrades
	return if type(upgrades) == "table" then tonumber(upgrades[key]) or 0 else 0
end

function GameConfig.GetUpgradeMaxLevel(data: { [string]: any }, def: UpgradeDef): number
	if def.Key == "ExpandBase" then
		local extra = math.max(0, math.floor(tonumber(data.ExtraFloors) or 0))
		return math.max(GameConfig.GetUpgradeLevel(data, "ExpandBase"), (2 + extra) * GameConfig.CasesPerFloor)
	end
	return def.MaxLevel
end

function GameConfig.GetFigureCap(data: { [string]: any }): number
	local def = assert(GameConfig.GetUpgrade("FigureCap"))
	local ranks = math.clamp(math.floor(GameConfig.GetUpgradeLevel(data, def.Key)), 0, def.MaxLevel)
	return GameConfig.BaseFigureCap + ranks * def.PerLevel
end

-- Display pads: a full first floor, plus one per ExpandBase level. A floor exists once it has a pad.
function GameConfig.GetPadCount(data: { [string]: any }): number
	return GameConfig.CasesPerFloor + GameConfig.GetUpgradeLevel(data, "ExpandBase")
end

function GameConfig.GetFloorCount(data: { [string]: any }): number
	return math.ceil(GameConfig.GetPadCount(data) / GameConfig.CasesPerFloor)
end

function GameConfig.GetPadsOnFloor(data: { [string]: any }, floor: number): number
	return math.clamp(
		GameConfig.GetPadCount(data) - (floor - 1) * GameConfig.CasesPerFloor,
		0,
		GameConfig.CasesPerFloor
	)
end

function GameConfig.GetWalkSpeed(data: { [string]: any }): number
	local def = GameConfig.GetUpgrade("WalkSpeed") :: UpgradeDef
	return GameConfig.BaseWalkSpeed + GameConfig.GetUpgradeLevel(data, "WalkSpeed") * def.PerLevel
end

function GameConfig.GetBonusTryChancePercent(data: { [string]: any }): number
	local def = GameConfig.GetUpgrade("BonusTryChance") :: UpgradeDef
	return math.min(def.MaxLevel, GameConfig.GetUpgradeLevel(data, "BonusTryChance")) * def.PerLevel
end

function GameConfig.GetBonusTryAmount(data: { [string]: any }): number
	local def = GameConfig.GetUpgrade("BonusTryAmount") :: UpgradeDef
	return math.min(def.MaxLevel, GameConfig.GetUpgradeLevel(data, "BonusTryAmount")) * def.PerLevel
end

function GameConfig.GetSlipChance(baseChance: number, strongClaw: boolean): number
	return math.clamp(baseChance, 0, 1) * (if strongClaw then GameConfig.Claw.StrongClawSlipMultiplier else 1)
end

function GameConfig.GetIncomeMultiplier(data: { [string]: any }, offline: boolean?): number
	local def = GameConfig.GetUpgrade("Income") :: UpgradeDef
	local potion = if not offline and (data.CashPotionSeconds or 0) > 0 then 2 else 1
	local pass = if data.DoubleCash then 2 else 1
	return (1 + GameConfig.GetUpgradeLevel(data, "Income") * def.PerLevel) * potion * pass
end

function GameConfig.GetFigureBaseIncome(baseIncome: number, variantMultiplier: number, level: number): number
	return baseIncome * variantMultiplier * GameConfig.GetFigureLevelIncomeMultiplier(level)
end

function GameConfig.GetBoostedFigureIncome(baseIncome: number, variantMultiplier: number, level: number, data: { [string]: any }): number
	return GameConfig.GetFigureBaseIncome(baseIncome, variantMultiplier, level) * GameConfig.GetIncomeMultiplier(data)
end

-- Playtime rewards reset on this key (UTC day number)
function GameConfig.GetPlaytimeDay(): number
	return math.floor(os.time() / 86400)
end

return GameConfig

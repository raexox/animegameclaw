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

local GameConfig = {
	GameName = "Clawanime",
	Version = "0.1.0",
	DataSchemaVersion = 1,

	-- Server / Plaza layout
	MaxPlots = 8,
	PlotsPerRow = 4,
	PlotSpacingX = 56,
	PlotSpacingZ = 84,
	PlotWidth = 44,
	PlotDepth = 48,
	FloorHeight = 16,
	CasesPerFloor = 6,

	-- Economy baselines
	StartingCash = 0,
	StartingTokens = 5,
	StartingFloors = 1,
	StartingBuiltCasesOnFloor1 = 1, -- Case 1 pre-built for anti-soft-lock tutorial

	-- Floor & Display Case scaling
	BaseFloorCost = 250,
	FloorCostMultiplier = 2.8,

	BaseCaseBuildCost = 25,
	CaseBuildFloorMultiplier = 3.0,
	CaseBuildSlotMultiplier = 1.45,

	BaseCaseUpgradeCost = 40,
	CaseUpgradeLevelMultiplier = 1.65,
	CaseUpgradeIncomePerLevel = 0.35, -- +35% income per level above 1
	MaxCaseLevel = 10,

	-- Elevator
	ElevatorUnlockCost = 150,

	-- Refill (Tokens)
	BaseRefillTokenCost = 2,
	TierRefillTokenMultiplier = {
		Normal = 1,
		Gold = 1.5,
		Diamond = 2.5,
		Cosmic = 4,
	} :: { [string]: number },

	-- DataStore & Session Locking
	DataStoreName = "Clawanime_PlayerData_v1",
	LeaseSeconds = 180,
	AutosaveIntervalSeconds = 60,
	BindToCloseTimeoutSeconds = 20,
	MaxDataRetries = 4,
	RetryBaseDelaySeconds = 0.6,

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

function GameConfig.GetFloorCost(currentFloors: number): number
	local exponent = math.max(0, currentFloors - 1)
	return math.floor(GameConfig.BaseFloorCost * (GameConfig.FloorCostMultiplier ^ exponent))
end

function GameConfig.GetDisplayCaseBuildCost(floorNumber: number, caseIndex: number): number
	if floorNumber == 1 and caseIndex <= GameConfig.StartingBuiltCasesOnFloor1 then
		return 0
	end
	local floorFactor = GameConfig.CaseBuildFloorMultiplier ^ math.max(0, floorNumber - 1)
	local slotFactor = GameConfig.CaseBuildSlotMultiplier ^ math.max(0, caseIndex - 1)
	return math.floor(GameConfig.BaseCaseBuildCost * floorFactor * slotFactor)
end

function GameConfig.GetDisplayCaseUpgradeCost(floorNumber: number, caseIndex: number, currentLevel: number): number
	local floorFactor = 1 + (math.max(0, floorNumber - 1) * 0.65)
	local slotFactor = 1 + (math.max(0, caseIndex - 1) * 0.12)
	local levelFactor = GameConfig.CaseUpgradeLevelMultiplier ^ math.max(0, currentLevel - 1)
	return math.floor(GameConfig.BaseCaseUpgradeCost * floorFactor * slotFactor * levelFactor)
end

function GameConfig.GetCaseLevelIncomeMultiplier(level: number): number
	local clamped = math.max(1, level)
	return 1 + ((clamped - 1) * GameConfig.CaseUpgradeIncomePerLevel)
end

function GameConfig.GetRefillTokenCost(tierId: string): number
	local mult = GameConfig.TierRefillTokenMultiplier[tierId] or 1
	return math.max(1, math.ceil(GameConfig.BaseRefillTokenCost * mult))
end

return GameConfig

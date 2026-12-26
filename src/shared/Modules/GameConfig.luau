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

export type UpgradeKey = "WalkSpeed" | "Income" | "ExpandBase" | "BonusTryChance" | "BonusTryAmount"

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
	DataSchemaVersion = 2,

	-- Server / Plaza layout
	MaxPlots = 8,
	CasesPerFloor = 12, -- pads on the plot template; floor 1 has them all, ExpandBase adds the rest one by one

	-- Economy baselines
	StartingCash = 0,
	StartingTokens = 5,
	SkipAllTokenCost = 1, -- temporary price per batch during testing

	-- Display case scaling
	BaseCaseUpgradeCost = 40,
	CaseUpgradeLevelMultiplier = 1.65,
	CaseUpgradeIncomePerLevel = 0.35, -- +35% income per level above 1
	MaxCaseLevel = 10,

	-- Index: tokens for each figure discovered for the first time
	IndexDiscoverTokens = 2,

	-- Upgrades menu (cost = BaseCost * CostMultiplier ^ level)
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
			CostMultiplier = 1.3,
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

	-- Roster recover button: rebuilds the previous machine, fully stocked, for no cash.
	-- Costs tokens while testing; meant to become a Robux developer product.
	RecoverTokenCost = 5,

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

	-- Claw machine difficulty & physics (voltage is hidden server-side)
	Claw = {
		BoxAreaHalfX = 3.8,
		BoxAreaHalfZ = 2.5,
		ChuteLocalX = 3.8, -- Front-left corner towards player (camera faces +Z from -Z)
		ChuteLocalZ = -2.5,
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
		LuckyClawVoltageBonus = 3,
		VoltageMin = 1,
		VoltageMax = 20,
		VoltageRef = 13, -- Most probable voltage (MVP baseline)
		DropChanceAtMax = 0.1, -- 10% drop at voltage 20
		DropChanceAtRef = 0.3, -- 30% drop at voltage 13
		TierVoltageBias = {
			Normal = 0,
			Gold = -1,
			Diamond = -2,
			Cosmic = -2,
		} :: { [string]: number },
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

function GameConfig.GetUpgrade(key: string): UpgradeDef?
	for _, def in GameConfig.Upgrades do
		if def.Key == key then
			return def
		end
	end
	return nil
end

function GameConfig.GetUpgradeCost(def: UpgradeDef, level: number): number
	return math.floor(def.BaseCost * def.CostMultiplier ^ level)
end

-- Player data -> upgrade level (missing table on old profiles reads as 0)
function GameConfig.GetUpgradeLevel(data: { [string]: any }, key: UpgradeKey): number
	local upgrades = data.Upgrades
	return if type(upgrades) == "table" then tonumber(upgrades[key]) or 0 else 0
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

function GameConfig.GetIncomeMultiplier(data: { [string]: any }): number
	local def = GameConfig.GetUpgrade("Income") :: UpgradeDef
	return 1 + GameConfig.GetUpgradeLevel(data, "Income") * def.PerLevel
end

-- Playtime rewards reset on this key (UTC day number)
function GameConfig.GetPlaytimeDay(): number
	return math.floor(os.time() / 86400)
end

function GameConfig.GetRefillTokenCost(tierId: string): number
	local mult = GameConfig.TierRefillTokenMultiplier[tierId] or 1
	return math.max(1, math.ceil(GameConfig.BaseRefillTokenCost * mult))
end

return GameConfig

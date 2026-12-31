--!strict
-- Staged catalog. These entries are previews, never purchase prompts.
-- Keep event times in Unix seconds. Omit EndsAt for a permanent bundle.
local MachineConfig = require(script.Parent.MachineConfig)
local FigureConfig = require(script.Parent.FigureConfig)

export type Reward = {
	Cash: number?,
	Tokens: number?,
	FigureId: string?,
	VariantId: MachineConfig.VariantId?,
	Blueprints: number?,
	PotionSeconds: number?,
	SkipSeconds: number?,
}

export type Offer = {
	Title: string,
	Description: string,
	Icon: string,
	StartsAt: number?,
	EndsAt: number?,
	Reward: Reward,
}

local Shop = {
	BlueprintLuck = 1000,
	SkipMultiplier = 5.5,
	-- Add offers here. A figure's exact FigureId and VariantId belong in Reward.
	-- A bundle can combine a figure with currencies and consumables.
	Limited = {} :: { Offer },
	Figures = {} :: { Offer },
	Bundles = {} :: { Offer },
	CashPacks = { 10000, 100000, 1000000 },
	Blueprint = { Blueprints = 1 } :: Reward,
	TimeSkip = { SkipSeconds = 300 } :: Reward,
	CashPotion = { PotionSeconds = 300 } :: Reward,
}

function Shop.IsActive(offer: Offer, now: number): boolean
	return (not offer.StartsAt or now >= offer.StartsAt) and (not offer.EndsAt or now < offer.EndsAt)
end

function Shop.FigureLabel(reward: Reward): string?
	local figure = reward.FigureId and FigureConfig.GetById(reward.FigureId)
	local variant = MachineConfig.Variants[reward.VariantId or "Normal"]
	if not figure or not variant then return nil end
	return variant.DisplayName .. " " .. figure.DisplayName
end

function Shop.SkipCash(income: number, seconds: number): number
	return math.floor(math.max(0, income) * seconds * Shop.SkipMultiplier + 0.5)
end

return Shop

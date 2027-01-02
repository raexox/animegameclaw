--!strict
-- Use developer product IDs from this experience. Zero or missing = preview.
-- Never reuse a product ID for a different reward. Retain expired offers for retries.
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
	ExtraFloors: number?,
}

export type Offer = {
	ProductId: number?,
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
	CashPacks = {
		{ ProductId = 0, Cash = 10000 },
		{ ProductId = 0, Cash = 100000 },
		{ ProductId = 0, Cash = 1000000 },
	},
	CashPotionProductId = 0,
	TimeSkipProductId = 0,
	BlueprintProductId = 0,
	ExtraFloorProductId = 3758624745,
	ExtraFloor = { ExtraFloors = 1 } :: Reward,
	Blueprint = { Blueprints = 1 } :: Reward,
	TimeSkip = { SkipSeconds = 300 } :: Reward,
	CashPotion = { PotionSeconds = 300 } :: Reward,
}

export type Product = { Title: string, Reward: Reward, Offer: Offer? }

function Shop.HasRandomBenefit(reward: Reward): boolean
	return reward.Tokens ~= nil or reward.Blueprints ~= nil
end

local function validReward(reward: Reward): boolean
	local hasReward = false
	if reward.FigureId then
		if not FigureConfig.GetById(reward.FigureId) or not MachineConfig.Variants[reward.VariantId or "Normal"] then
			return false
		end
		hasReward = true
	end
	for _, value in { reward.Cash, reward.Tokens, reward.Blueprints, reward.PotionSeconds, reward.SkipSeconds, reward.ExtraFloors } do
		if value <= 0 or value % 1 ~= 0 then return false end
		hasReward = true
	end
	return hasReward
end

-- Both the buttons and receipt handler resolve the same product IDs.
-- Omit ambiguous IDs from sale instead of delivering the wrong item.
function Shop.Products(tokenPacks: { { ProductId: number, Tokens: number, Label: string } })
	local products: { [number]: Product } = {}
	local seen: { [number]: boolean } = {}
	local function add(id: number?, title: string, reward: Reward, offer: Offer?)
		if not id or id == 0 then return end
		if id < 0 or id % 1 ~= 0 or seen[id] then
			warn("[Shop] Invalid or duplicate product ID", id, title)
			products[id] = nil
			return
		end
		seen[id] = true
		if not validReward(reward) then
			warn("[Shop] Missing or invalid reward", title)
			return
		end
		products[id] = { Title = title, Reward = reward, Offer = offer }
	end
	for _, pack in tokenPacks do add(pack.ProductId, pack.Label, { Tokens = pack.Tokens }) end
	for _, pack in Shop.CashPacks do add(pack.ProductId, "$" .. pack.Cash, { Cash = pack.Cash }) end
	add(Shop.CashPotionProductId, "2× Cash Potion", Shop.CashPotion)
	add(Shop.TimeSkipProductId, "Time Skip", Shop.TimeSkip)
	add(Shop.BlueprintProductId, "Classified Blueprint", Shop.Blueprint)
	add(Shop.ExtraFloorProductId, "+1 Max Floor", Shop.ExtraFloor)
	for _, section in { Shop.Limited, Shop.Figures, Shop.Bundles } do
		for _, offer in section do add(offer.ProductId, offer.Title, offer.Reward, offer) end
	end
	return products
end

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

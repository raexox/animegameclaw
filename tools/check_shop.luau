-- Run in Studio's Edit command bar. No player profiles, purchases or remote calls.
local modules = game.ReplicatedStorage.Shared.Modules:Clone()
local odds = require(modules.HologramOdds)
local shop = require(modules.ShopConfig)
local machine = require(modules.MachineConfig)
local gameConfig = require(modules.GameConfig)
local rng = Random.new(17)

for level = 1, #machine.RosterProgression do
	local normal, variants = odds.Get(level, false)
	local boosted, lucky = odds.Get(level, true)
	if level > 1 then assert(boosted[level] > normal[level]) end
	assert(lucky[#lucky] > variants[#variants])
	for i, id in machine.VariantOrder do
		assert(math.abs(variants[i] - machine.GetVariantChance(id)) < 1e-10)
	end
	for _, boost in { false, true } do
		local machines, chances = odds.Get(level, boost)
		local total = 0
		for i, p in machines do
			assert((p == 0) == (i > level))
			for _, q in chances do total += p * q end
		end
		assert(math.abs(total - 1) < 1e-10)
		for _ = 1, 300 do
			local roster, variant = odds.Roll(level, boost, rng)
			assert(table.find(machine.RosterProgression, roster) <= level and machine.Variants[variant])
		end
	end
end

local services = game.ServerScriptService.Server:Clone().Services
local service = require(services.ShopService)
local showroom = require(services.ShowroomService)
local data = {
	Inventory = {}, PlacedFigures = { ["1"] = {} }, Upgrades = {}, Cash = 0, Tokens = 0,
	TotalCashEarned = 0, DiscoveredFigures = {}, Blueprints = 0, CashPotionSeconds = 0,
}
assert(service.Grant(data, { FigureId = "db_kai_kid", VariantId = "Gold" }))
local id, item = next(data.Inventory)
assert(item.VariantId == "Gold")
data.PlacedFigures["1"]["1"] = id
assert(service.Grant(data, shop.CashPotion))
assert(data.CashPotionSeconds == 300)
assert(gameConfig.GetIncomeMultiplier(data) == 2 and gameConfig.GetIncomeMultiplier(data, true) == 1)
assert(service.Grant(data, shop.Blueprint) and data.Blueprints == 1)
data.Inventory.crate = { Unopened = true, FigureId = "db_kai_kid" }
data.Inventory.carried = { Unopened = true, FigureId = "db_kai_kid" }
data.PlacedFigures["1"]["2"] = "crate"
local rate = showroom.ComputeIncomePerSec(data)
assert(rate > 0 and service.Grant(data, shop.TimeSkip))
assert(not data.Inventory.crate.Unopened and data.Inventory.carried.Unopened)
assert(data.Cash == shop.SkipCash(rate, 300))
assert(shop.SkipCash(8.19e12, 300) == 13.5135e15)

-- Use isolated catalog and player tables. No Roblox checkout or data store calls.
local monetization = require(services.MonetizationService)
data.ProcessedReceipts = {}
data.PaidTokens, data.PaidBlueprints, data.PendingPurchases = 0, 0, {}
local before = data.Cash
local reward = { Cash = 100, Tokens = 5, PotionSeconds = 300, Blueprints = 1 }
local function saved() return true end
assert(not monetization.Fulfill(data, "unknown", nil, saved))
assert(not monetization.Fulfill(data, "retry", reward, function() return false end))
assert(data.ProcessedReceipts.retry and data.Cash == before + 100)
assert(monetization.Fulfill(data, "retry", reward, saved))
assert(monetization.Fulfill(data, "retry", nil, saved))
assert(data.Cash == before + 100 and data.PaidTokens == 5 and data.PaidBlueprints == 1)
assert(data.CashPotionSeconds == 600)
assert(monetization.Fulfill(data, "second", reward, function()
	assert(monetization.Fulfill(data, "second", reward, saved))
	return true
end))
assert(data.Cash == before + 200 and data.CashPotionSeconds == 900)
data.DoubleCash = true
assert(gameConfig.GetIncomeMultiplier(data) == 4 and gameConfig.GetIncomeMultiplier(data, true) == 2)
local offline = require(modules.OfflineEarnings)
data.LastSavedAt = 100
offline.Apply(data, 130, true)
assert(data.DoubleCash == nil and data.PendingOffline.Amount > 0)
for i = 1, gameConfig.InventoryLimit do data.Inventory["full" .. i] = {} end
local figure = { FigureId = "db_kai_kid", VariantId = "Gold" }
assert(not service.Grant(data, figure))
assert(monetization.Fulfill(data, "figure", figure, saved))
assert(monetization.Fulfill(data, "figure", figure, saved))
assert(#data.PendingPurchases == 1 and data.PendingPurchases[1].VariantId == "Gold")
-- The following are local table keys only, never passed to MarketplaceService.
shop.CashPotionProductId = 1
shop.TimeSkipProductId = 2
shop.CashPacks[1].ProductId = 3
shop.BlueprintProductId = 4
shop.Limited = {{ ProductId = 5, Title = "Expired", Reward = figure, EndsAt = 10 }}
local catalog = shop.Products({{ ProductId = 6, Tokens = 15, Label = "Tokens" }})
assert(catalog[1].Reward == shop.CashPotion and catalog[2].Reward == shop.TimeSkip)
assert(catalog[3].Reward.Cash == 10000 and catalog[4].Reward.Blueprints == 1)
assert(not shop.IsActive(catalog[5].Offer, 20) and catalog[5].Reward == figure)
assert(catalog[6].Reward.Tokens == 15)
services.Parent:Destroy()
modules:Destroy()
print("Shop odds, rewards, income, receipt retries and catalog passed")

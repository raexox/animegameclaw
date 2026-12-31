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
services.Parent:Destroy()
modules:Destroy()
print("Shop odds, rewards, time skip and cash potion passed")

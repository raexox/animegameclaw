-- Paste into Studio's command bar (Edit mode). Clone to pick up the latest Rojo edits on each run.
local M = game.ReplicatedStorage.Shared.Modules:Clone()
local G, C = require(M.GameConfig), require(M.MachineConfig)
local F, Crates = require(M.FigureConfig), require(M.CrateConfig)
M:Destroy()

for _, case in { { 0, 12, 1, 0 }, { 1, 13, 2, 1 }, { 12, 24, 2, 12 }, { 13, 25, 3, 12 }, { 108, 120, 10, 12 } } do
	local data = { Upgrades = { ExpandBase = case[1] } } :: any
	assert(G.GetPadCount(data) == case[2], "pads at ExpandBase " .. case[1])
	assert(G.GetFloorCount(data) == case[3], "floors at ExpandBase " .. case[1])
	assert(G.GetPadsOnFloor(data, 1) == 12, "floor 1 is always full")
	assert(G.GetPadsOnFloor(data, 2) == case[4], "floor 2 pads at ExpandBase " .. case[1])
end

assert(C.RosterProgression[1].SubRosterId == "OnePiece" and C.RosterProgression[2].SubRosterId == "DragonBall")
local last = 0
for level = 1, #C.RosterProgression do
	local nextRoster, cost = C.GetNextRosterUpgrade(level)
	assert((nextRoster ~= nil) == (level < #C.RosterProgression), "roster list end")
	if nextRoster then
		assert(cost > last, "each roster costs more than the last")
		last = cost
	end
end

local order = "Normal Gold Diamond Tide Curse Cowling Menacing Armored Hollow Super Spark"
	.. " Maou Rikudou Conqueror Umbra Omnipotent"
assert(table.concat(C.VariantOrder, " ") == order, "wrong variant order")
assert(not C.IsValidMachine("Isekai", nil, "Cosmic") and C.StarterMachine.VariantId == "Normal")
local sum, lastChance, lastIncome, lastCount = 0, math.huge, 0, math.huge
local rng = Random.new(737)
for rank, id in C.VariantOrder do
	local variant, chance = C.Variants[id], C.GetVariantChance(id)
	assert(variant.Order == rank and variant.DisplayName == id, id)
	assert(chance > 0 and chance < lastChance, id .. " roll chance")
	assert(variant.BoxCount >= 3 and variant.BoxCount <= lastCount, id .. " crates")
	assert(C.GetBaseTries(id) == variant.BoxCount + (if variant.IncomeMultiplier > 50 then 1 else 2), id .. " tries")
	local income = C.GetVariantIncomeMultiplier(id)
	assert(income > lastIncome, id .. " income")
	sum, lastChance, lastIncome, lastCount = sum + chance, chance, income, variant.BoxCount

	local odds = C.GetExtraChestOdds(id)
	local extraTotal = 0
	for prize, probability in odds do
		assert(prize == "Normal" or prize == "Gold" or prize == "Diamond" or prize == id, id .. " extra prize")
		extraTotal += probability
	end
	assert(math.abs(extraTotal - 100) < 1e-9 and odds.Normal > 0)
	if id == "Normal" then
		assert(odds.Normal == 100 and odds.Gold == nil and odds.Diamond == nil)
	elseif id == "Gold" then
		assert(odds.Gold > 0 and odds.Diamond == nil, "Gold machines cannot spawn Diamond chests")
	else
		assert(odds.Gold > 0 and odds.Diamond > 0)
	end
	assert(#C.RollStock(id, 0, rng) == 0, "empty machine must remain empty")
	for _ = 1, 100 do
		local stock = C.RollStock(id, variant.BoxCount, rng)
		assert(#stock == variant.BoxCount and table.find(stock, id), id .. " guaranteed prize")
		for _, prize in stock do
			assert(odds[prize] ~= nil, id .. " rolled an invalid prize")
		end
	end
	assert(C.GetRefillCost(id, nil) == variant.RefillTokens and C.GetRefillCost(id, 3) == variant.RefillTokens * 8)

	for _, roster in C.RosterProgression do
		local pool, sub = roster.PoolId, roster.SubRosterId
		assert(C.IsValidMachine(pool, sub, id))
		local crate = Crates.Get({ PoolId = pool, SubRosterId = sub, VariantId = id, Unopened = true })
		assert(crate and crate.VariantId == id and crate.SellValue > 0, id .. " crate")
		local total = 0
		for _, entry in F.GetOddsTable(pool, sub, id) do
			assert(entry.Chance > 0, "unreachable figure " .. entry.Figure.Id)
			total += entry.Chance
			local base = entry.Figure.BaseIncomePerSec
			assert(C.GetFigureIncome(base, id) == math.floor(base * income + 0.5), entry.Figure.Id)
		end
		assert(math.abs(total - 1) < 1e-9, id .. " figure odds")
	end
end
assert(math.abs(sum - 1) < 1e-9, "variant chances must sum to 100%")
print("progression OK", #C.VariantOrder, "variants across", #C.RosterProgression, "rosters")

--!strict
-- The shop and server use the same two independent probability distributions.
local Machine = require(script.Parent.MachineConfig)
local Shop = require(script.Parent.ShopConfig)

local Odds = {}

-- Scale the rarest weight by luck relative to the commonest. Intermediate
-- ranks interpolate geometrically. Locked rosters never enter the denominator.
local function distribution(weights: { number }, unlocked: number, luck: number): { number }
	local total = 0
	for i, weight in weights do
		local rank = (i - 1) / math.max(1, #weights - 1)
		weights[i] = if i <= unlocked then weight * luck ^ rank else 0
		total += weights[i]
	end
	for i, value in weights do
		weights[i] = value / total
	end
	return weights
end

function Odds.Get(level: number, boosted: boolean): ({ number }, { number })
	local luck = if boosted then Shop.BlueprintLuck else 1
	local machines, variants = {}, {}
	for i, roster in Machine.RosterProgression do
		machines[i] = roster.RollWeight
	end
	for i, id in Machine.VariantOrder do
		variants[i] = Machine.Variants[id].RollWeight
	end
	return distribution(machines, math.max(1, level), luck), distribution(variants, #variants, luck)
end

local function pick(chances: { number }, roll: number): number
	local last = 1
	for i, chance in chances do
		if chance > 0 then
			last = i
			roll -= chance
			if roll <= 0 then return i end
		end
	end
	return last
end

function Odds.Roll(level: number, boosted: boolean, rng: Random): (Machine.RosterUnlock, Machine.VariantId)
	local rosters, variants = Odds.Get(level, boosted)
	return Machine.RosterProgression[pick(rosters, rng:NextNumber())],
		Machine.VariantOrder[pick(variants, rng:NextNumber())]
end

return Odds

--!strict
local MachineConfig = require(script.Parent:WaitForChild("MachineConfig"))
local FigureConfig = require(script.Parent:WaitForChild("FigureConfig"))

export type Crate = {
	Key: string,
	PoolId: MachineConfig.PoolId,
	SubRosterId: string?,
	VariantId: MachineConfig.VariantId,
	RosterName: string,
	Name: string,
	SellValue: number,
}

export type Stack = { Crate: Crate, Id: string, Count: number, Placed: boolean }
local definitions: { [string]: Crate } = {}
local CrateConfig = {}

function CrateConfig.Get(item: any): Crate?
	if not item.Unopened then
		return nil
	end
	-- Old saves may only specify the figure. Its rarity never affects the crate price.
	local legacy = if item.FigureId then FigureConfig.GetById(item.FigureId) else nil
	local pool = item.PoolId or (legacy and legacy.PoolId)
	if not pool then
		return nil
	end
	local sub = item.SubRosterId or (legacy and legacy.SubRosterId)
	local variantId = MachineConfig.NormalizeVariantId(item.VariantId)
	local key = MachineConfig.GetMachineKey(pool, sub) .. ":" .. variantId
	if not definitions[key] then
		-- Keep the expected sell payout of the roster without revealing a particular pull.
		local odds = FigureConfig.GetOddsTable(pool, sub, variantId)
		if #odds == 0 then
			return nil
		end
		local value = 0
		for _, entry in odds do
			value += entry.Chance * MachineConfig.GetFigureSellValue(entry.Figure.SellValue, variantId)
		end
		definitions[key] = {
			Key = key,
			PoolId = pool,
			SubRosterId = sub,
			VariantId = variantId,
			RosterName = MachineConfig.GetMachineDisplayName(pool, sub),
			Name = MachineConfig.GetMachineDisplayName(pool, sub, variantId) .. " Crate",
			SellValue = math.floor(value + 0.5),
		}
	end
	return definitions[key]
end

-- Keep individual IDs for placement and sales. A stack always acts on one copy.
function CrateConfig.Stacks(data: any, pending: { [string]: boolean }?): { [string]: Stack }
	local placed: { [string]: boolean } = {}
	for _, floor in data.PlacedFigures do
		for _, id in floor do
			placed[id] = true
		end
	end
	local stacks: { [string]: Stack } = {}
	for id, item in data.Inventory do
		local crate = CrateConfig.Get(item)
		if crate and not (pending and pending[id]) then
			local key = if placed[id] then "placed:" .. id else crate.Key
			local stack = stacks[key]
			if stack then
				stack.Count += 1
				local first = data.Inventory[stack.Id]
				local a, b = item.ObtainedAt or 0, first.ObtainedAt or 0
				if a < b or (a == b and id < stack.Id) then
					stack.Id = id
				end
			else
				stacks[key] = { Crate = crate, Id = id, Count = 1, Placed = placed[id] == true }
			end
		end
	end
	return stacks
end

return CrateConfig

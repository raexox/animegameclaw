--!strict
local GameConfig = require(script.Parent.GameConfig)
local MachineConfig = require(script.Parent.MachineConfig)
local FigureConfig = require(script.Parent.FigureConfig)

local Offline = {}

function Offline.Calculate(data: any, now: number): (number, number)
	local last = tonumber(data.LastSavedAt)
	if not last or last ~= last or last == math.huge or last == -math.huge then return 0, 0 end
	local seconds = math.clamp(math.floor(now - last), 0, GameConfig.OfflineMaxSeconds)
	local total = 0
	if type(data.PlacedFigures) ~= "table" or type(data.Inventory) ~= "table" then return 0, seconds end
	for _, floor in data.PlacedFigures do
		if type(floor) ~= "table" then continue end
		for _, id in floor do
			local item = data.Inventory[id]
			if type(item) ~= "table" or item.Unopened or type(item.FigureId) ~= "string" then continue end
			local fig = FigureConfig.GetById(item.FigureId)
			if fig then
				local level = math.clamp(math.floor(tonumber(item.Level) or 1), 1, 50)
				total += GameConfig.GetFigureBaseIncome(fig.BaseIncomePerSec, MachineConfig.GetVariantIncomeMultiplier(item.VariantId), level)
			end
		end
	end
	local rate = math.floor(total * GameConfig.GetIncomeMultiplier(data, true) + 0.5)
	return math.max(0, rate * seconds), seconds
end

function Offline.Apply(data: any, now: number, ownsDoubleCash: boolean?)
	data.DoubleCash = ownsDoubleCash
	local amount, seconds = Offline.Calculate(data, now)
	data.DoubleCash = nil
	if amount > 0 then
		local prior = if type(data.PendingOffline) == "table" then data.PendingOffline else {}
		data.PendingOffline = {
			Amount = (tonumber(prior.Amount) or 0) + amount,
			Seconds = (tonumber(prior.Seconds) or 0) + seconds,
			Credited = tonumber(prior.Credited) or 0,
		}
	end
	data.LastSavedAt = now
end

return Offline

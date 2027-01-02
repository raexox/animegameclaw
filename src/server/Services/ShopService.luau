--!strict
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = require(ReplicatedStorage.Shared)
local Shop = require(ReplicatedStorage.Shared.Modules.ShopConfig)
local Data = require(script.Parent.DataService)
local Remote = require(script.Parent.RemoteService)
local Showroom = require(script.Parent.ShowroomService)
local Names = Shared.Remotes.FunctionNames

local ShopService = {}

-- Server only. Keys are uppercase. No public launch codes have been issued.
local Codes: { [string]: { Reward: Shop.Reward, EndsAt: number? } } = {
	-- EXAMPLE = { Reward = Shop.CashPotion },
}

-- Applies a server-selected reward without yielding. The caller records the
-- redemption before pushing state. No remote accepts a reward or a price.
function ShopService.Grant(data: Data.PlayerData, reward: Shop.Reward, paid: boolean?): (boolean, string)
	local figureId = reward.FigureId
	if figureId then
		if not Shop.FigureLabel(reward) then return false, "Figure unavailable." end
		local full = Shared.GameConfig.GetCarriedItemCount(data) >= Shared.GameConfig.InventoryLimit
		if full and not paid then
			return false, "Free up space in your backpack first."
		end
		local id = HttpService:GenerateGUID(false)
		local item: Data.InventoryItem = {
			InstanceId = id, FigureId = figureId, VariantId = reward.VariantId or "Normal",
			Level = 1, ObtainedAt = os.time(),
		}
		if full then
			table.insert(data.PendingPurchases, item)
		else
			data.Inventory[id] = item
		end
		data.DiscoveredFigures[figureId] = true
	end

	local cash = reward.Cash or 0
	if reward.SkipSeconds then
		cash += Shop.SkipCash(Showroom.ComputeIncomePerSec(data), reward.SkipSeconds)
		Showroom.FinishWaitingCrates(data)
	end
	data.Cash += cash
	data.TotalCashEarned += cash
	data.Tokens += reward.Tokens or 0
	data.Blueprints += reward.Blueprints or 0
	if paid then
		data.PaidTokens += reward.Tokens or 0
		data.PaidBlueprints += reward.Blueprints or 0
	end
	data.CashPotionSeconds += reward.PotionSeconds or 0
	data.ExtraFloors = (data.ExtraFloors or 0) + (reward.ExtraFloors or 0)
	return true, "Reward claimed!"
end

local function redeem(player: Player, raw: any)
	if type(raw) ~= "string" or #raw > 40 or not raw:match("^[%w_%-]+$") then
		return { Ok = false, Error = "Enter a valid code." }
	end
	local data = Data.GetData(player)
	if not data then return { Ok = false, Error = "Please try again." } end
	local key = string.upper(raw)
	local code = Codes[key]
	if not code or (code.EndsAt and os.time() >= code.EndsAt) then
		return { Ok = false, Error = "Invalid or expired code." }
	end
	if data.RedeemedCodes[key] then return { Ok = false, Error = "Already redeemed." } end
	local ok, message = ShopService.Grant(data, code.Reward)
	if not ok then return { Ok = false, Error = message } end
	data.RedeemedCodes[key] = true
	Showroom.PushState(player, data)
	return { Ok = true, Message = message }
end

function ShopService.Start()
	Remote.OnFunction(Names.RedeemCode, redeem, 3, 3)
	Remote.OnFunction(Names.ArmBlueprint, function(player: Player)
		local data = Data.GetData(player)
		if not data or data.Blueprints < 1 or data.BlueprintArmed then
			return { Ok = false, Error = "No available blueprints." }
		end
		if data.Blueprints <= data.PaidBlueprints and player:GetAttribute("PaidRandomAllowed") ~= true then
			return { Ok = false, Error = "Paid blueprints are unavailable for this account." }
		end
		data.BlueprintArmed = true
		Showroom.PushState(player, data)
		return { Ok = true }
	end, 1, 2)
end

return ShopService

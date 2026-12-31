--!strict
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = require(ReplicatedStorage.Shared)
local GameConfig = Shared.GameConfig
local Shop = require(ReplicatedStorage.Shared.Modules.ShopConfig)
local Data = require(script.Parent.DataService)
local Remote = require(script.Parent.RemoteService)
local Showroom = require(script.Parent.ShowroomService)
local ShopService = require(script.Parent.ShopService)
local PassAccess = require(script.Parent.PassAccess)

local MonetizationService = {}
local products: { [number]: Shop.Product } = {}
local started = false
local active: { [Player]: { [string]: boolean } } = {}

local function checkProduct(player: Player, id: any)
	local data = Data.GetData(player)
	local product = if Shared.Remotes.isFiniteNumber(id) then products[id] else nil
	if not product or not data or not Data.CanProcessPurchases(player) then
		return { Ok = false, Error = "Shop unavailable. Please try again." }
	end
	if product.Offer and not Shop.IsActive(product.Offer, workspace:GetServerTimeNow()) then
		return { Ok = false, Error = "This offer has ended." }
	end
	local reward = product.Reward
	if Shop.HasRandomBenefit(reward) and player:GetAttribute("PaidRandomAllowed") ~= true then
		return { Ok = false, Error = "Unavailable for this account." }
	end
	if reward.FigureId and GameConfig.GetCarriedItemCount(data) >= GameConfig.InventoryLimit then
		return { Ok = false, Error = "Free a backpack slot first." }
	end
	if id == Shop.TimeSkipProductId and Showroom.ComputeIncomePerSec(data) <= 0 then
		return { Ok = false, Error = "Display a figure to earn cash first." }
	end
	return { Ok = true }
end

function MonetizationService.OwnsPass(player: Player, key: string): boolean
	local passes = active[player]
	return passes ~= nil and passes[key] == true
end

local function refreshPass(player: Player, key: string, id: number)
	local passes = active[player]
	if not passes or id <= 0 then return end
	local access, owned = PassAccess.Check(player, id)
	local data = Data.GetData(player)
	if access == nil or not data or passes ~= active[player] then return end
	passes[key] = access
	player:SetAttribute("Owns" .. key, owned)
	if key == "DoubleCash" and (data.DoubleCash == true) ~= access then
		data.DoubleCash = access
		Showroom.PushState(player, data)
	end
end

-- The receipt ID and grant live in the same session-locked profile snapshot.
-- A failed write can have committed. Keep the marker, and retry saving it
-- without granting again. Concurrent retries also have to wait for a save.
function MonetizationService.Fulfill(data: Data.PlayerData, purchaseId: string, reward: Shop.Reward?, save: () -> boolean): boolean
	if not data.ProcessedReceipts[purchaseId] then
		if not reward or not ShopService.Grant(data, reward, true) then return false end
		data.ProcessedReceipts[purchaseId] = true
	end
	return save()
end

local function processReceipt(receipt: { [string]: any }): Enum.ProductPurchaseDecision
	local retry = Enum.ProductPurchaseDecision.NotProcessedYet
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if not player then return retry end
	-- Roblox can deliver a pending purchase before the join load finishes.
	while player.Parent == Players and not Data.IsLoaded(player) do task.wait(.2) end
	local data = Data.GetData(player)
	if not data or not Data.CanProcessPurchases(player) then return retry end
	local id = tostring(receipt.PurchaseId)
	local product = products[receipt.ProductId]
	local fresh = not data.ProcessedReceipts[id]
	if fresh and not product then
		warn("[Shop] Unmapped product, receipt pending", receipt.ProductId)
		return retry
	end
	local saved = MonetizationService.Fulfill(data, id, if product then product.Reward else nil, function()
		Data.MarkDirty(player)
		return Data.SaveNow(player)
	end)
	if not saved then return retry end
	if fresh and product and Data.GetData(player) == data then
		Showroom.PushState(player, data)
		local message = "Received " .. product.Title .. "!"
		if product.Reward.FigureId and #data.PendingPurchases > 0 then
			message ..= " Free a backpack slot to collect your figure."
		end
		Remote.FireClient(Shared.Remotes.EventNames.Toast, player, message, Color3.fromRGB(168, 92, 255))
	end
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

function MonetizationService.Start()
	if started then return end
	started = true
	products = Shop.Products(GameConfig.TokenPacks)
	MarketplaceService.ProcessReceipt = processReceipt
	Remote.OnFunction(Shared.Remotes.FunctionNames.CheckShopProduct, checkProduct, 2, 3)
	Data.OnProfileLoaded(function(player, data)
		active[player] = {}
		local checkPolicy = data.PaidTokens > 0 or data.PaidBlueprints > 0
		for _, product in products do
			if Shop.HasRandomBenefit(product.Reward) then
				checkPolicy = true
				break
			end
		end
		if checkPolicy then
			task.spawn(function()
				local ok, policy = pcall(function() return PolicyService:GetPolicyInfoForPlayerAsync(player) end)
				player:SetAttribute("PaidRandomAllowed", ok and policy.ArePaidRandomItemsRestricted == false)
			end)
		end
		-- Recheck trials and ownership changes without yielding in the claw loop.
		while active[player] do
			local configured = false
			for key, id in GameConfig.GamePasses :: { [string]: number } do
				if id > 0 then
					configured = true
					refreshPass(player, key, id)
				end
			end
			if not configured then break end
			task.wait(60)
		end
	end)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if not purchased then return end
		for key, id in GameConfig.GamePasses :: { [string]: number } do
			if id > 0 and id == passId then refreshPass(player, key, id) end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		active[player] = nil
	end)
end

return MonetizationService

--!strict

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local Format = Shared.Format
local GameConfig = Shared.GameConfig
local Remotes = Shared.Remotes

local Services = script.Parent
local DataService = require(Services:WaitForChild("DataService"))
local RemoteService = require(Services:WaitForChild("RemoteService"))

export type PassKey = "DoubleCash" | "LuckyClaw" | "AutoDrop" | "InstantReroll"

local MonetizationService = {}

local PassCache: { [Player]: { [PassKey]: boolean } } = {}
local TokenPackByProductId: { [number]: GameConfig.TokenPack } = {}
local Started = false

local function indexTokenPacks()
	table.clear(TokenPackByProductId)
	for _, pack in GameConfig.TokenPacks do
		if pack.ProductId > 0 then
			TokenPackByProductId[pack.ProductId] = pack
		end
	end
end

local function syncTokensLeaderstat(player: Player, data: DataService.PlayerData)
	local leaderstats = player:FindFirstChild("leaderstats")
	if not leaderstats then
		return
	end
	local tokens = leaderstats:FindFirstChild("Tokens") :: IntValue?
	if tokens then
		tokens.Value = math.floor(data.Tokens)
	end
end

function MonetizationService.OwnsPass(player: Player, passKey: PassKey): boolean
	local cached = PassCache[player]
	if cached and cached[passKey] ~= nil then
		return cached[passKey]
	end

	local passId = GameConfig.GamePasses[passKey]
	if not passId or passId <= 0 then
		return false
	end

	local ok, owns = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passId)
	end)
	local result = ok and owns == true
	if not cached then
		cached = {}
		PassCache[player] = cached
	end
	cached[passKey] = result
	return result
end

local function processReceipt(receiptInfo: { [string]: any }): Enum.ProductPurchaseDecision
	local playerId = receiptInfo.PlayerId :: number
	local productId = receiptInfo.ProductId :: number
	local purchaseId = tostring(receiptInfo.PurchaseId)

	local player = Players:GetPlayerByUserId(playerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local data = DataService.GetData(player)
	if not data then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	-- Idempotency check: never grant the same receipt twice
	if data.ProcessedReceipts[purchaseId] then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	local pack = TokenPackByProductId[productId]
	if not pack then
		warn("[MonetizationService] Unknown ProductId in ProcessReceipt:", productId)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	-- Grant synchronously, mark receipt processed, and persist before returning PurchaseGranted
	data.Tokens += pack.Tokens
	data.ProcessedReceipts[purchaseId] = true
	DataService.MarkDirty(player)

	local saved = DataService.SaveNow(player)
	if not saved then
		-- Roll back so retry can grant safely
		data.Tokens -= pack.Tokens
		data.ProcessedReceipts[purchaseId] = nil
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	syncTokensLeaderstat(player, data)
	RemoteService.FireClient(Remotes.EventNames.StateUpdated, player, data)
	RemoteService.FireClient(
		Remotes.EventNames.Toast,
		player,
		("Received %s!"):format(Format.Tokens(pack.Tokens)),
		Color3.fromRGB(168, 92, 255)
	)
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

function MonetizationService.Start()
	if Started then
		return
	end
	Started = true

	indexTokenPacks()

	-- Single authoritative ProcessReceipt handler
	MarketplaceService.ProcessReceipt = processReceipt

	-- Refresh cache on live GamePass purchase completion
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, wasPurchased)
		if not wasPurchased then
			return
		end
		for key, configuredId in GameConfig.GamePasses :: { [string]: number } do
			if configuredId > 0 and configuredId == passId then
				if not PassCache[player] then
					PassCache[player] = {}
				end
				PassCache[player][key :: PassKey] = true
			end
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		PassCache[player] = nil
	end)
end

return MonetizationService

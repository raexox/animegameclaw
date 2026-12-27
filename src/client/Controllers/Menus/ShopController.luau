--!strict
-- Shop logic: lists GameConfig.GamePasses and GameConfig.TokenPacks, reads Robux prices, prompts purchases.
-- An id of 0 shows SOON. Layout lives in Views/ShopView; receipts are granted by MonetizationService.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local GameConfig = Shared.GameConfig
local UI = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FwjelaaUI")
local Controller = require(UI:WaitForChild("FwjelaaUIController"))
local C = require(UI:WaitForChild("FwjelaaUIComponents"))
local ShopView = require(script.Parent.Parent.Parent:WaitForChild("Views"):WaitForChild("Menus"):WaitForChild("ShopView"))

local ShopController = {}

local WINDOW = "Shop"

-- Order and copy for the passes in GameConfig.GamePasses
local PASSES = {
	{ Key = "DoubleCash", Name = "2x Cash", Description = "Double cash from your figures", Icon = "cash" },
	{ Key = "LuckyClaw", Name = "Lucky Claw", Description = "Stronger claw grabs", Icon = "claw" },
	{ Key = "AutoDrop", Name = "Auto Drop", Description = "The claw drops for you", Icon = "boost" },
	{ Key = "InstantReroll", Name = "Instant Reroll", Description = "Skip the machine reroll wait", Icon = "rebirth" },
}

local Started = false

local function markOwned(button: C.Button)
	button.setRole("done")
	button.setIcon("check")
	button.setText("OWNED")
	button.setEnabled(false)
end

local function setPrice(button: C.Button, id: number, infoType: Enum.InfoType, onBuy: () -> ())
	if id <= 0 then
		button.setRole("locked")
		button.setIcon(nil)
		button.setText("SOON")
		button.setEnabled(false)
		return
	end
	button.setCallback(onBuy)
	task.spawn(function()
		local ok, info = pcall(function()
			return MarketplaceService:GetProductInfo(id, infoType)
		end)
		if ok and type(info) == "table" and type(info.PriceInRobux) == "number" then
			button.setText(tostring(info.PriceInRobux))
		else
			button.setText("BUY")
		end
	end)
end

function ShopController.Start()
	if Started then
		return
	end
	Started = true
	local player = Players.LocalPlayer
	local view = ShopView.build(WINDOW)
	local passButtons: { [number]: C.Button } = {}

	for i, pass in PASSES do
		local id = (GameConfig.GamePasses :: any)[pass.Key] or 0
		local button = ShopView.row(view.Passes, i, pass.Icon, pass.Name, pass.Description)
		setPrice(button, id, Enum.InfoType.GamePass, function()
			MarketplaceService:PromptGamePassPurchase(player, id)
		end)
		if id > 0 then
			passButtons[id] = button
			task.spawn(function()
				local ok, owns = pcall(function()
					return MarketplaceService:UserOwnsGamePassAsync(player.UserId, id)
				end)
				if ok and owns then
					markOwned(button)
				end
			end)
		end
	end

	for i, pack in GameConfig.TokenPacks do
		local button = ShopView.row(view.Tokens, i, "token", pack.Label, "Spend tokens to refill your claw machine")
		setPrice(button, pack.ProductId, Enum.InfoType.Product, function()
			MarketplaceService:PromptProductPurchase(player, pack.ProductId)
		end)
	end

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(who, passId, purchased)
		local button = passButtons[passId]
		if who == player and purchased and button then
			markOwned(button)
		end
	end)

	Controller.register(view.Window)
end

return ShopController

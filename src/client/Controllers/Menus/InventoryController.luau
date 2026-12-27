--!strict
-- Inventory logic: item counts per category (tokens for now). Layout lives in Views/InventoryView.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local Format = Shared.Format
local UI = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FwjelaaUI")
local Controller = require(UI:WaitForChild("FwjelaaUIController"))
local InventoryView = require(script.Parent.Parent.Parent:WaitForChild("Views"):WaitForChild("Menus"):WaitForChild("InventoryView"))

local InventoryController = {}

local View: InventoryView.Refs? = nil

function InventoryController.UpdateState(data: { [string]: any })
	if View then
		View.Tokens.Text = "x" .. Format.Number(tonumber(data.Tokens) or 0)
	end
end

function InventoryController.Start()
	if View then
		return
	end
	View = InventoryView.build("Inventory")
	Controller.register((View :: InventoryView.Refs).Window)
end

return InventoryController

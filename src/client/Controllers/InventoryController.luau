--!strict
-- "My Figures" logic: sorts the inventory rarest first and gives each card one action
-- (PLACE in place mode, otherwise SELL; placed figures show PLACED). Layout lives in Views/InventoryView.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local FigureConfig = Shared.FigureConfig
local Format = Shared.Format
local Remotes = Shared.Remotes
local UI = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FwjelaaUI")
local Theme = require(UI:WaitForChild("FwjelaaUITheme"))
local C = require(UI:WaitForChild("FwjelaaUIComponents"))
local Controller = require(UI:WaitForChild("FwjelaaUIController"))
local InventoryView = require(script.Parent.Parent:WaitForChild("Views"):WaitForChild("InventoryView"))

local InventoryController = {}

local WINDOW = "Inventory"
local View: InventoryView.Refs? = nil
local LatestData: { [string]: any }? = nil
local OnToast: ((text: string, color: Color3?) -> ())? = nil
local OnPlaceRequested: ((instanceId: string) -> ())? = nil

function InventoryController.SetOnToast(cb: (text: string, color: Color3?) -> ())
	OnToast = cb
end

function InventoryController.SetOnPlaceRequested(cb: (instanceId: string) -> ())
	OnPlaceRequested = cb
end

local function toast(text: string, ok: boolean)
	if OnToast then
		OnToast(text, if ok then Theme.Roles.go.bottom else Theme.Roles.danger.bottom)
	end
end

local function isInstancePlaced(data: { [string]: any }, instanceId: string): boolean
	local placed = data.PlacedFigures
	if type(placed) ~= "table" then
		return false
	end
	for _, floorMap in placed do
		if type(floorMap) == "table" then
			for _, id in floorMap do
				if id == instanceId then
					return true
				end
			end
		end
	end
	return false
end

local function wireAction(button: C.Button, instanceId: string, fig: FigureConfig.FigureDefinition, placed: boolean)
	if placed then
		button.setRole("done")
		button.setText("PLACED")
		button.setIcon("check")
		button.setEnabled(false)
	elseif OnPlaceRequested then
		button.setRole("go")
		button.setText("PLACE")
		button.setCallback(function()
			if OnPlaceRequested then
				OnPlaceRequested(instanceId)
			end
		end)
	else
		local sellText = "SELL " .. Format.Cash(fig.SellValue)
		button.setText(sellText)
		button.setCallback(function()
			button.setEnabled(false)
			button.setText("...")
			local sellRemote = Remotes.GetFolder():WaitForChild(Remotes.FunctionNames.SellFigure) :: RemoteFunction
			local ok, res = pcall(function()
				return sellRemote:InvokeServer(instanceId)
			end)
			if ok and type(res) == "table" and res.Ok then
				toast(res.Message or "Sold figure!", true)
			else
				toast(if ok and type(res) == "table" and res.Error then res.Error else "Sell failed.", false)
				button.setEnabled(true)
				button.setText(sellText)
			end
		end)
	end
end

function InventoryController.Refresh()
	local view, data = View, LatestData
	if not view or not data then
		return
	end
	for _, child in view.Grid:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end

	local items: { { InstanceId: string, Fig: FigureConfig.FigureDefinition } } = {}
	for instanceId, entry in data.Inventory or {} do
		if type(entry) == "table" and type(entry.FigureId) == "string" then
			local fig = FigureConfig.GetById(entry.FigureId)
			if fig then
				table.insert(items, { InstanceId = tostring(instanceId), Fig = fig })
			end
		end
	end
	table.sort(items, function(a, b)
		local rA = FigureConfig.Rarities[a.Fig.Rarity].Order
		local rB = FigureConfig.Rarities[b.Fig.Rarity].Order
		if rA ~= rB then
			return rA > rB
		end
		return a.Fig.DisplayName < b.Fig.DisplayName
	end)

	view.Window.setTitle(("My Figures (%d)"):format(#items))
	view.Empty.Visible = #items == 0
	for idx, item in items do
		local button = InventoryView.card(view.Grid, idx, item.Fig)
		wireAction(button, item.InstanceId, item.Fig, isInstancePlaced(data, item.InstanceId))
	end
end

function InventoryController.UpdateState(data: { [string]: any })
	LatestData = data
	if Controller.isOpen(WINDOW) then
		InventoryController.Refresh()
	end
end

function InventoryController.Toggle()
	Controller.toggle(WINDOW)
end

function InventoryController.SetVisible(visible: boolean)
	if visible then
		Controller.open(WINDOW)
	elseif Controller.isOpen(WINDOW) then
		Controller.close(WINDOW)
	end
end

function InventoryController.Start()
	if View then
		return
	end
	Controller.start()
	local view = InventoryView.build(WINDOW)
	View = view
	Controller.register(view.Window)
	Controller.onChanged(function(name: string, isOpen: boolean)
		if name == WINDOW and isOpen then
			InventoryController.Refresh()
		end
	end)
end

return InventoryController

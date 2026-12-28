--!strict
-- "My Figures" logic: sorts the inventory rarest first and gives each card one action
-- (PLACE in place mode, otherwise SELL; placed figures show PLACED). Layout lives in Views/FiguresView.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local FigureConfig = Shared.FigureConfig
local Format = Shared.Format
local MachineConfig = Shared.MachineConfig
local Remotes = Shared.Remotes
local UI = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FwjelaaUI")
local Theme = require(UI:WaitForChild("FwjelaaUITheme"))
local C = require(UI:WaitForChild("FwjelaaUIComponents"))
local Controller = require(UI:WaitForChild("FwjelaaUIController"))
local FiguresView = require(script.Parent.Parent:WaitForChild("Views"):WaitForChild("FiguresView"))

local FiguresController = {}

local WINDOW = "Figures"
local View: FiguresView.Refs? = nil
local LatestData: { [string]: any }? = nil
local OnToast: ((text: string, color: Color3?) -> ())? = nil
local OnPlaceRequested: ((instanceId: string) -> ())? = nil

function FiguresController.SetOnToast(cb: (text: string, color: Color3?) -> ())
	OnToast = cb
end

function FiguresController.SetOnPlaceRequested(cb: (instanceId: string) -> ())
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

local function wireAction(button: C.Button, instanceId: string, sellValue: number, placed: boolean)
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
		local sellText = "SELL " .. Format.Cash(sellValue)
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

function FiguresController.Refresh()
	local view, data = View, LatestData
	if not view or not data then
		return
	end
	for _, child in view.Grid:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end

	local items: { { InstanceId: string, Fig: FigureConfig.FigureDefinition, VariantId: MachineConfig.VariantId, Level: number } } = {}
	for instanceId, entry in data.Inventory or {} do
		if type(entry) == "table" and not entry.Unopened and type(entry.FigureId) == "string" then
			local fig = FigureConfig.GetById(entry.FigureId)
			if fig then
				table.insert(items, {
					InstanceId = tostring(instanceId),
					Fig = fig,
					Level = entry.Level or 1,
					VariantId = MachineConfig.NormalizeVariantId(entry.VariantId),
				})
			end
		end
	end
	table.sort(items, function(a, b)
		local rA = FigureConfig.Rarities[a.Fig.Rarity].Order
		local rB = FigureConfig.Rarities[b.Fig.Rarity].Order
		if rA ~= rB then
			return rA > rB
		end
		local rankA = MachineConfig.Variants[a.VariantId].Order
		local rankB = MachineConfig.Variants[b.VariantId].Order
		if rankA ~= rankB then
			return rankA > rankB
		end
		return a.Fig.DisplayName < b.Fig.DisplayName
	end)

	local count = #items
	local order = 0
	for _, stack in Shared.CrateConfig.Stacks(data) do
		count += stack.Count
		order += 1
		local button = FiguresView.crateCard(view.Grid, order, stack)
		wireAction(button, stack.Id, stack.Crate.SellValue, stack.Placed)
	end
	view.Window.setTitle(("My Figures (%d)"):format(count))
	view.Empty.Visible = count == 0
	for idx, item in items do
		local button = FiguresView.card(view.Grid, order + idx, item.Fig, item.VariantId, item.Level, data)
		wireAction(
			button,
			item.InstanceId,
			MachineConfig.GetFigureSellValue(item.Fig.SellValue, item.VariantId),
			isInstancePlaced(data, item.InstanceId)
		)
	end
end

function FiguresController.UpdateState(data: { [string]: any })
	LatestData = data
	if Controller.isOpen(WINDOW) then
		FiguresController.Refresh()
	end
end

function FiguresController.Toggle()
	Controller.toggle(WINDOW)
end

function FiguresController.SetVisible(visible: boolean)
	if visible then
		Controller.open(WINDOW)
	elseif Controller.isOpen(WINDOW) then
		Controller.close(WINDOW)
	end
end

function FiguresController.Start()
	if View then
		return
	end
	Controller.start()
	local view = FiguresView.build(WINDOW)
	View = view
	Controller.register(view.Window)
	Controller.onChanged(function(name: string, isOpen: boolean)
		if name == WINDOW and isOpen then
			FiguresController.Refresh()
		end
	end)
	-- Opened from the FiguresPrompt on the player's plot ATM (until the Sell NPC exists)
	local localPlayer = Players.LocalPlayer
	ProximityPromptService.PromptTriggered:Connect(function(prompt, player)
		if
			player == localPlayer
			and prompt.Name == "FiguresPrompt"
			and prompt:GetAttribute("OwnerUserId") == localPlayer.UserId
		then
			Controller.open(WINDOW)
		end
	end)
end

return FiguresController

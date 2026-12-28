--!strict
-- Showroom logic: handles the plot's prompts (display pads, ATM, elevator) and fills the
-- Display Case and Elevator windows. Layout lives in Views/ShowroomView.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local FigureConfig = Shared.FigureConfig
local Format = Shared.Format
local GameConfig = Shared.GameConfig
local MachineConfig = Shared.MachineConfig
local Remotes = Shared.Remotes
local UI = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FwjelaaUI")
local C = require(UI:WaitForChild("FwjelaaUIComponents"))
local Theme = require(UI:WaitForChild("FwjelaaUITheme"))
local Controller = require(UI:WaitForChild("FwjelaaUIController"))
local ShowroomLabels = require(script.Parent.Parent:WaitForChild("Views"):WaitForChild("ShowroomLabels"))
local ShowroomView = require(script.Parent.Parent:WaitForChild("Views"):WaitForChild("ShowroomView"))
local HudController = require(script.Parent:WaitForChild("HudController"))

local ShowroomController = {}

local CASE = "DisplayCase"
local ELEVATOR = "Elevator"
local LocalPlayer = Players.LocalPlayer
local LatestData: { [string]: any }? = nil
local OnToast: ((text: string, color: Color3?) -> ())? = nil
local Case: ShowroomView.CaseRefs? = nil
local Elevator: ShowroomView.ElevatorRefs? = nil
local ActiveFloor = 1
local ActiveCase = 1
local withdrawing = false

local function heldItem(): Tool?
	local char = LocalPlayer.Character
	local held = if char then char:FindFirstChildOfClass("Tool") else nil
	return if held and (held:GetAttribute("IsFigureBox") or held:GetAttribute("IsDisplayCase")) then held else nil
end

local function placedAt(floorNumber: number, caseIndex: number): string?
	local floor = LatestData and LatestData.PlacedFigures[tostring(floorNumber)]
	return floor and floor[tostring(caseIndex)]
end

local function watchPad(item: Instance)
	if not item:IsA("ProximityPrompt") or item.Name ~= "DisplayPadPrompt" then return end
	local prompt = item
	local manage: ProximityPrompt? = nil
	local function update()
		local state = prompt:GetAttribute("PadState")
		local owned = prompt:GetAttribute("OwnerUserId") == LocalPlayer.UserId
		local occupied = owned and state == "Occupied"
		prompt.Enabled = owned and (state == "Occupied" or state == "Empty")
		prompt.UIOffset = if occupied then Vector2.new(0, -40) else Vector2.zero
		if occupied and not manage then
			local secondary = prompt:Clone()
			secondary.Name = "ManageCasePrompt"
			secondary.KeyboardKeyCode = Enum.KeyCode.F
			secondary.GamepadKeyCode = Enum.KeyCode.ButtonY
			secondary.ActionText = "Manage Case"
			secondary.ObjectText = ""
			secondary.UIOffset = Vector2.new(0, 40)
			secondary.Parent = prompt.Parent
			manage = secondary
		elseif not occupied and manage then
			manage:Destroy()
			manage = nil
		end
	end
	prompt:GetAttributeChangedSignal("OwnerUserId"):Connect(update)
	prompt:GetAttributeChangedSignal("PadState"):Connect(update)
	prompt.Destroying:Connect(function()
		if manage then manage:Destroy() end
	end)
	update()
end

function ShowroomController.SetOnToast(cb: (text: string, color: Color3?) -> ())
	OnToast = cb
end

local function toast(msg: string, ok: boolean)
	if OnToast then
		OnToast(msg, if ok then Theme.Roles.go.bottom else Theme.Roles.danger.bottom)
	end
end

-- Invokes a server function and toasts the reply. Returns true on success.
local function call(name: string, fallbackOk: string, fallbackErr: string, ...: any): boolean
	local remote = Remotes.GetFolder():WaitForChild(name) :: RemoteFunction
	local args = table.pack(...)
	local ok, res = pcall(function()
		return remote:InvokeServer(table.unpack(args, 1, args.n))
	end)
	if ok and type(res) == "table" and res.Ok then
		toast(res.Message or fallbackOk, true)
		return true
	end
	toast(if ok and type(res) == "table" and res.Error then res.Error else fallbackErr, false)
	return false
end

local function isPlacedAnywhere(data: { [string]: any }, instanceId: string): boolean
	for _, floorMap in (if type(data.PlacedFigures) == "table" then data.PlacedFigures else {}) do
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

local function refreshCase()
	local view, data = Case, LatestData
	if not view or not data or not Controller.isOpen(CASE) then
		return
	end
	local floorKey, caseKey = tostring(ActiveFloor), tostring(ActiveCase)
	local placedMap = (data.PlacedFigures and data.PlacedFigures[floorKey]) or {}
	local inv = data.Inventory or {}
	local placedId = placedMap[caseKey]

	view.Window.setTitle(("Case #%d \u{2022} Floor %d"):format(ActiveCase, ActiveFloor))


	local placedEntry = placedId and inv[placedId]
	local opening = placedEntry and Shared.CrateConfig.Get(placedEntry)
	local placedFig = if placedEntry and not opening then FigureConfig.GetById(placedEntry.FigureId) else nil
	local level = if placedEntry then placedEntry.Level or 1 else 1
	local cap = GameConfig.GetFigureCap(data)
	view.Level.Text = if placedFig then ("Lv %d/%d"):format(level, cap) else ""
	view.Upgrade.root.Visible = placedFig ~= nil
	if opening then
		view.Name.Text = opening.Name
		view.Income.Text = "Opening..."
	elseif placedFig then
		local variantId = MachineConfig.NormalizeVariantId(placedEntry.VariantId)
		local variantPrefix = if variantId ~= "Normal" then MachineConfig.Variants[variantId].DisplayName .. " " else ""
		local rate = math.floor(
			GameConfig.GetBoostedFigureIncome(placedFig.BaseIncomePerSec, MachineConfig.GetVariantIncomeMultiplier(variantId), level, data)
				+ 0.5
		)
		view.Name.Text = variantPrefix .. placedFig.DisplayName
		view.Income.Text = "Earning " .. Format.CashPerSec(rate)
	else
		view.Name.Text = "Empty Case"
		view.Income.Text = "Place a figure below to start earning."
	end
	view.Remove.root.Visible = placedFig ~= nil

	if not placedFig or level >= cap then
		view.Upgrade.setRole("done")
		view.Upgrade.setIcon("check")
		view.Upgrade.setText(if cap < 50 then "RAISE CAP IN UPGRADES" else "MAX LEVEL")
		view.Upgrade.setEnabled(false)
	else
		local cost = GameConfig.GetFigureUpgradeCost(placedFig.BaseIncomePerSec, MachineConfig.GetVariantIncomeMultiplier(placedEntry.VariantId), level)
		view.Upgrade.setRole("go")
		view.Upgrade.setIcon("boost")
		view.Upgrade.setText("UPGRADE " .. Format.Cash(cost))
		view.Upgrade.setEnabled(true)
	end

	for _, child in view.Picker:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local spare: { { Id: string, Fig: FigureConfig.FigureDefinition, VariantId: MachineConfig.VariantId, Level: number } } = {}
	for instId, entry in inv do
		local id = tostring(instId)
		if
			type(entry) == "table"
			and not entry.Unopened
			and type(entry.FigureId) == "string"
			and not isPlacedAnywhere(data, id)
		then
			local fig = FigureConfig.GetById(entry.FigureId)
			if fig then
				table.insert(spare, {
					Id = id,
					Fig = fig,
					Level = entry.Level or 1,
					VariantId = MachineConfig.NormalizeVariantId(entry.VariantId),
				})
			end
		end
	end
	table.sort(spare, function(a, b)
		local rA, rB = FigureConfig.Rarities[a.Fig.Rarity].Order, FigureConfig.Rarities[b.Fig.Rarity].Order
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
	local function wirePlace(button: C.Button, id: string, first: boolean)
		if first and not placedFig then
			button.setRole("go")
		end
		button.setEnabled(not opening)
		button.setCallback(function()
			button.setEnabled(false)
			if
				not call(
					Remotes.FunctionNames.PlaceFigure,
					"Placed!",
					"Could not place item.",
					ActiveFloor,
					ActiveCase,
					id,
					placedId
				)
			then
				button.setEnabled(true)
			end
		end)
	end
	local order = 0
	for _, stack in Shared.CrateConfig.Stacks(data) do
		if not stack.Placed then
			order += 1
			wirePlace(ShowroomView.crateRow(view.Picker, order, stack), stack.Id, order == 1)
		end
	end
	view.Empty.Visible = #spare == 0 and order == 0
	for i, item in spare do
		local button = ShowroomView.pickerRow(view.Picker, order + i, item.Fig, item.VariantId, item.Level, data)
		wirePlace(button, item.Id, order + i == 1)
	end
end

-- Slides one elevator's doors open for a moment, on this client only
local function slideDoors(elevator: Instance)
	local doors: { BasePart } = {}
	for _, d in elevator:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "elevator_door" then
			table.insert(doors, d)
		end
	end
	if #doors ~= 2 or elevator:GetAttribute("DoorsMoving") then
		return
	end
	elevator:SetAttribute("DoorsMoving", true)
	local apart = doors[2].Position - doors[1].Position
	local info = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut, 0, true, 1.2)
	for i, door in doors do
		local offset = apart * (if i == 1 then -0.85 else 0.85)
		TweenService:Create(door, info, { Position = door.Position + offset }):Play()
	end
	task.delay(2.4, function()
		elevator:SetAttribute("DoorsMoving", nil)
	end)
end

local function openElevator()
	local view, data = Elevator, LatestData
	if not view or not data then
		return
	end
	for _, child in view.Floors:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local floors = GameConfig.GetFloorCount(data)
	for f = floors, 1, -1 do
		ShowroomView.floorButton(view.Floors, floors - f + 1, f).setCallback(function()
			Controller.close(ELEVATOR)
			local useElev = Remotes.GetFolder():WaitForChild(Remotes.FunctionNames.UseElevator) :: RemoteFunction
			local ok, res = pcall(function()
				return useElev:InvokeServer(f)
			end)
			if not ok or type(res) ~= "table" or not res.Ok then
				toast(if ok and type(res) == "table" and res.Error then res.Error else "Elevator error.", false)
			end
		end)
	end
	Controller.open(ELEVATOR)
end

function ShowroomController.UpdateState(data: { [string]: any })
	LatestData = data
	refreshCase()
end

function ShowroomController.Start()
	if Case then
		return
	end
	Controller.start()
	ShowroomLabels.start()
	local case = ShowroomView.buildCase(CASE)
	Case = case
	Elevator = ShowroomView.buildElevator(ELEVATOR)
	Controller.register(case.Window)
	Controller.register((Elevator :: ShowroomView.ElevatorRefs).Window)
	Controller.onChanged(function(name: string, isOpen: boolean)
		if name == CASE and isOpen then
			refreshCase()
		end
	end)

	case.Remove.setCallback(function()
		local id = placedAt(ActiveFloor, ActiveCase)
		if id and call(Remotes.FunctionNames.RemoveFigure, "Case picked up!", "Pickup failed.", ActiveFloor, ActiveCase, id) then
			Controller.close(CASE)
		end
	end)
	case.Upgrade.setCallback(function()
		local id = placedAt(ActiveFloor, ActiveCase)
		if id then
			call(Remotes.FunctionNames.UpgradeDisplayCase, "Upgraded!", "Upgrade failed.", ActiveFloor, ActiveCase, id)
		end
	end)

	workspace.DescendantAdded:Connect(watchPad)
	local plots = workspace:FindFirstChild("Plots")
	if plots then
		for _, item in plots:GetDescendants() do watchPad(item) end
	end

	ProximityPromptService.PromptTriggered:Connect(function(prompt, player)
		if player ~= LocalPlayer then
			return
		end
		-- Any player can extract THEIR OWN money from any player's ATM
		if prompt.Name == "AtmPrompt" then
			if withdrawing then return end
			withdrawing = true
			local screen = prompt.Parent
			HudController.HoldCashUpdates()
			local ok, result = Remotes.Invoke(Remotes.FunctionNames.WithdrawBank)
			HudController.ReleaseCashUpdates(if ok and screen and screen:IsA("BasePart") then screen else nil)
			withdrawing = false
			if not ok then
				toast(if result and result.Error then tostring(result.Error) else "Withdrawal failed. Try again.", false)
			end
			return
		end
		if prompt:GetAttribute("OwnerUserId") ~= LocalPlayer.UserId then
			return
		end
		local f, c = prompt:GetAttribute("FloorNumber"), prompt:GetAttribute("CaseIndex")
		if prompt.Name == "ManageCasePrompt" or prompt.Name == "DisplayPadPrompt" then
			local floorNum = tonumber(f) or 1
			local caseIdx = tonumber(c) or 1
			if prompt.Name == "DisplayPadPrompt" then
				local state = prompt:GetAttribute("PadState")
				if state == "Occupied" then
					local id = placedAt(floorNum, caseIdx)
					if id then
						call(Remotes.FunctionNames.RemoveFigure, "Case picked up!", "Pickup failed.", floorNum, caseIdx, id)
					end
					return
				end
				if state ~= "Empty" then return end
				local held = heldItem()
				if held then
					call(Remotes.FunctionNames.PlaceFigure, "Placed!", "Could not place item.",
						floorNum, caseIdx, held:GetAttribute("InstanceId"))
					return
				end
			end
			ActiveFloor = floorNum
			ActiveCase = caseIdx
			if Controller.isOpen(CASE) then
				refreshCase()
			else
				Controller.open(CASE)
			end
		elseif prompt.Name == "ElevatorPrompt" then
			local elevator = prompt:FindFirstAncestor("elevator")
			if elevator then
				slideDoors(elevator)
			end
			if LatestData and GameConfig.GetFloorCount(LatestData) > 1 then
				openElevator()
			else
				toast("Buy Expand Base in Upgrades to open Floor 2!", false)
			end
		end
	end)
end

return ShowroomController

--!strict

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local FigureConfig = Shared.FigureConfig
local Format = Shared.Format
local GameConfig = Shared.GameConfig
local Remotes = Shared.Remotes

local ShowroomController = {}

local LocalPlayer = Players.LocalPlayer
local LatestData: { [string]: any }? = nil
local OnToast: ((text: string, color: Color3?) -> ())? = nil

local ActiveFloor = 1
local ActiveCase = 1

local CaseModal: Frame? = nil
local CaseTitleLbl: TextLabel? = nil
local CaseStatusLbl: TextLabel? = nil
local RemoveBtn: TextButton? = nil
local UpgradeBtn: TextButton? = nil
local PickerScroll: ScrollingFrame? = nil

local ElevModal: Frame? = nil
local ElevList: ScrollingFrame? = nil
local Started = false

local function addCorner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function addStroke(parent: Instance, color: Color3, thickness: number)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
end

function ShowroomController.SetOnToast(cb: (text: string, color: Color3?) -> ())
	OnToast = cb
end

local function toast(msg: string, color: Color3?)
	if OnToast then
		OnToast(msg, color)
	end
end

local function isInstancePlacedAnywhere(data: { [string]: any }, instanceId: string): boolean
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

local function refreshCaseModal()
	if not CaseModal or not CaseModal.Visible or not LatestData then
		return
	end
	if not CaseTitleLbl or not CaseStatusLbl or not RemoveBtn or not UpgradeBtn or not PickerScroll then
		return
	end

	local floorKey = tostring(ActiveFloor)
	local caseKey = tostring(ActiveCase)
	local placedMap = (LatestData.PlacedFigures and LatestData.PlacedFigures[floorKey]) or {}
	local levelMap = (LatestData.CaseLevels and LatestData.CaseLevels[floorKey]) or {}
	local level = math.max(1, tonumber(levelMap[caseKey]) or 1)
	local placedId = placedMap[caseKey]
	local inv = LatestData.Inventory or {}

	CaseTitleLbl.Text = ("FLOOR %d • CASE #%d • LV.%d"):format(ActiveFloor, ActiveCase, level)

	if placedId and inv[placedId] then
		local fig = FigureConfig.GetById(inv[placedId].FigureId)
		if fig then
			local mult = GameConfig.GetCaseLevelIncomeMultiplier(level)
			local rate = math.floor(fig.BaseIncomePerSec * mult + 0.5)
			CaseStatusLbl.Text = ("Placed: %s (%s)"):format(fig.DisplayName, Format.CashPerSec(rate))
		else
			CaseStatusLbl.Text = "Placed: Unknown Figure"
		end
		RemoveBtn.Visible = true
	else
		CaseStatusLbl.Text = "Empty Case — pick a figure below to place!"
		RemoveBtn.Visible = false
	end

	if level >= GameConfig.MaxCaseLevel then
		UpgradeBtn.Text = "MAX LEVEL"
		UpgradeBtn.BackgroundColor3 = Color3.fromRGB(128, 140, 162)
		UpgradeBtn.Active = false
	else
		local cost = GameConfig.GetDisplayCaseUpgradeCost(ActiveFloor, ActiveCase, level)
		UpgradeBtn.Text = ("UPGRADE Lv.%d (%s)"):format(level + 1, Format.Cash(cost))
		UpgradeBtn.BackgroundColor3 = Color3.fromRGB(255, 174, 42)
		UpgradeBtn.Active = true
	end

	-- Populate unplaced figures picker
	for _, child in PickerScroll:GetChildren() do
		if child:IsA("TextButton") or child:IsA("TextLabel") then
			child:Destroy()
		end
	end

	local placeRemote = Remotes.GetFolder():WaitForChild(Remotes.FunctionNames.PlaceFigure) :: RemoteFunction
	local unplacedCount = 0

	local sorted: { { InstanceId: string, Fig: FigureConfig.FigureDefinition } } = {}
	for instId, entry in inv do
		if
			type(entry) == "table"
			and type(entry.FigureId) == "string"
			and not isInstancePlacedAnywhere(LatestData, tostring(instId))
		then
			local fig = FigureConfig.GetById(entry.FigureId)
			if fig then
				table.insert(sorted, { InstanceId = tostring(instId), Fig = fig })
			end
		end
	end

	table.sort(sorted, function(a, b)
		local rA = FigureConfig.Rarities[a.Fig.Rarity].Order
		local rB = FigureConfig.Rarities[b.Fig.Rarity].Order
		if rA ~= rB then
			return rA > rB
		end
		return a.Fig.DisplayName < b.Fig.DisplayName
	end)

	for i, item in sorted do
		unplacedCount += 1
		local rarity = FigureConfig.Rarities[item.Fig.Rarity]
		local btn = Instance.new("TextButton")
		btn.LayoutOrder = i
		btn.Size = UDim2.new(1, -10, 0, 44)
		btn.BackgroundColor3 = Color3.fromRGB(246, 249, 255)
		btn.Font = Enum.Font.FredokaOne
		btn.Text = ("  [%s] %s  •  %s"):format(
			rarity.DisplayName:upper(),
			item.Fig.DisplayName,
			Format.CashPerSec(item.Fig.BaseIncomePerSec)
		)
		btn.TextColor3 = Color3.fromRGB(36, 46, 68)
		btn.TextSize = 14
		btn.TextXAlignment = Enum.TextXAlignment.Left
		btn.Parent = PickerScroll
		addCorner(btn, 10)
		addStroke(btn, rarity.Color, 2.5)

		btn.MouseButton1Click:Connect(function()
			btn.Active = false
			local ok, res = pcall(function()
				return placeRemote:InvokeServer(ActiveFloor, ActiveCase, item.InstanceId)
			end)
			if ok and type(res) == "table" and res.Ok then
				toast(res.Message or "Placed figure!", Color3.fromRGB(58, 198, 112))
			else
				toast(
					if ok and type(res) == "table" and res.Error then res.Error else "Could not place figure.",
					Color3.fromRGB(228, 72, 72)
				)
				btn.Active = true
			end
		end)
	end

	if unplacedCount == 0 then
		local empty = Instance.new("TextLabel")
		empty.Size = UDim2.new(1, -10, 0, 48)
		empty.BackgroundTransparency = 1
		empty.Font = Enum.Font.FredokaOne
		empty.Text = "No spare figures in inventory. Grab more from the claw!"
		empty.TextColor3 = Color3.fromRGB(108, 120, 146)
		empty.TextSize = 14
		empty.TextWrapped = true
		empty.Parent = PickerScroll
	end
end

local function openElevatorModal()
	if not ElevModal or not ElevList or not LatestData then
		return
	end
	for _, child in ElevList:GetChildren() do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end

	local floors = math.max(1, tonumber(LatestData.FloorsUnlocked) or 1)
	local useElev = Remotes.GetFolder():WaitForChild(Remotes.FunctionNames.UseElevator) :: RemoteFunction

	for f = floors, 1, -1 do
		local btn = Instance.new("TextButton")
		btn.LayoutOrder = floors - f + 1
		btn.Size = UDim2.new(1, -10, 0, 44)
		btn.BackgroundColor3 = Color3.fromRGB(64, 178, 255)
		btn.Font = Enum.Font.FredokaOne
		btn.Text = "FLOOR " .. tostring(f)
		btn.TextColor3 = Color3.new(1, 1, 1)
		btn.TextSize = 18
		btn.Parent = ElevList
		addCorner(btn, 10)

		btn.MouseButton1Click:Connect(function()
			ElevModal.Visible = false
			local ok, res = pcall(function()
				return useElev:InvokeServer(f)
			end)
			if not ok or type(res) ~= "table" or not res.Ok then
				toast(
					if ok and type(res) == "table" and res.Error then res.Error else "Elevator error.",
					Color3.fromRGB(228, 72, 72)
				)
			end
		end)
	end

	ElevModal.Visible = true
end

function ShowroomController.CloseAll()
	if CaseModal then
		CaseModal.Visible = false
	end
	if ElevModal then
		ElevModal.Visible = false
	end
end

function ShowroomController.UpdateState(data: { [string]: any })
	LatestData = data
	refreshCaseModal()
end

function ShowroomController.Start()
	if Started then
		return
	end
	Started = true

	local playerGui = LocalPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "ClawanimeShowroomUI"
	gui.DisplayOrder = 26
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui

	-- Display Case Manager Modal
	local modal = Instance.new("Frame")
	modal.Name = "CaseModal"
	modal.AnchorPoint = Vector2.new(0.5, 0.5)
	modal.Position = UDim2.fromScale(0.5, 0.5)
	modal.Size = UDim2.fromOffset(440, 380)
	modal.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	modal.Visible = false
	modal.Parent = gui
	addCorner(modal, 18)
	addStroke(modal, Color3.fromRGB(48, 62, 92), 4)
	CaseModal = modal

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -70, 0, 38)
	title.Position = UDim2.fromOffset(16, 12)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.FredokaOne
	title.Text = "FLOOR 1 • CASE #1"
	title.TextColor3 = Color3.fromRGB(36, 46, 68)
	title.TextSize = 20
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = modal
	CaseTitleLbl = title

	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.fromOffset(44, 44)
	closeBtn.AnchorPoint = Vector2.new(1, 0)
	closeBtn.Position = UDim2.new(1, -10, 0, 10)
	closeBtn.BackgroundColor3 = Color3.fromRGB(238, 78, 86)
	closeBtn.Font = Enum.Font.FredokaOne
	closeBtn.Text = "X"
	closeBtn.TextColor3 = Color3.new(1, 1, 1)
	closeBtn.TextSize = 18
	closeBtn.Parent = modal
	addCorner(closeBtn, 12)
	closeBtn.MouseButton1Click:Connect(function()
		modal.Visible = false
	end)

	local status = Instance.new("TextLabel")
	status.Size = UDim2.new(1, -32, 0, 26)
	status.Position = UDim2.fromOffset(16, 52)
	status.BackgroundTransparency = 1
	status.Font = Enum.Font.FredokaOne
	status.Text = "Empty Case"
	status.TextColor3 = Color3.fromRGB(82, 98, 128)
	status.TextSize = 15
	status.TextXAlignment = Enum.TextXAlignment.Left
	status.Parent = modal
	CaseStatusLbl = status

	local removeBtn = Instance.new("TextButton")
	removeBtn.Size = UDim2.fromOffset(156, 44)
	removeBtn.Position = UDim2.fromOffset(16, 86)
	removeBtn.BackgroundColor3 = Color3.fromRGB(235, 82, 82)
	removeBtn.Font = Enum.Font.FredokaOne
	removeBtn.Text = "REMOVE FIGURE"
	removeBtn.TextColor3 = Color3.new(1, 1, 1)
	removeBtn.TextSize = 14
	removeBtn.Visible = false
	removeBtn.Parent = modal
	addCorner(removeBtn, 10)
	RemoveBtn = removeBtn

	local upgradeBtn = Instance.new("TextButton")
	upgradeBtn.Size = UDim2.fromOffset(238, 44)
	upgradeBtn.AnchorPoint = Vector2.new(1, 0)
	upgradeBtn.Position = UDim2.new(1, -16, 0, 86)
	upgradeBtn.BackgroundColor3 = Color3.fromRGB(255, 174, 42)
	upgradeBtn.Font = Enum.Font.FredokaOne
	upgradeBtn.Text = "UPGRADE Lv.2 ($40)"
	upgradeBtn.TextColor3 = Color3.new(1, 1, 1)
	upgradeBtn.TextSize = 14
	upgradeBtn.Parent = modal
	addCorner(upgradeBtn, 10)
	UpgradeBtn = upgradeBtn

	local picker = Instance.new("ScrollingFrame")
	picker.Position = UDim2.fromOffset(16, 144)
	picker.Size = UDim2.new(1, -32, 1, -160)
	picker.BackgroundColor3 = Color3.fromRGB(236, 242, 252)
	picker.BorderSizePixel = 0
	picker.ScrollBarThickness = 8
	picker.AutomaticCanvasSize = Enum.AutomaticSize.Y
	picker.CanvasSize = UDim2.fromOffset(0, 0)
	picker.Parent = modal
	addCorner(picker, 12)
	PickerScroll = picker

	local pickerPad = Instance.new("UIPadding")
	pickerPad.PaddingLeft = UDim.new(0, 8)
	pickerPad.PaddingRight = UDim.new(0, 8)
	pickerPad.PaddingTop = UDim.new(0, 8)
	pickerPad.PaddingBottom = UDim.new(0, 8)
	pickerPad.Parent = picker

	local pickerList = Instance.new("UIListLayout")
	pickerList.Padding = UDim.new(0, 6)
	pickerList.SortOrder = Enum.SortOrder.LayoutOrder
	pickerList.Parent = picker

	-- Wire Remove & Upgrade
	local removeRemote = Remotes.GetFolder():WaitForChild(Remotes.FunctionNames.RemoveFigure) :: RemoteFunction
	local upgradeRemote = Remotes.GetFolder():WaitForChild(Remotes.FunctionNames.UpgradeDisplayCase) :: RemoteFunction
	local buyCaseRemote = Remotes.GetFolder():WaitForChild(Remotes.FunctionNames.BuyDisplayCase) :: RemoteFunction
	local buyFloorRemote = Remotes.GetFolder():WaitForChild(Remotes.FunctionNames.BuyFloor) :: RemoteFunction
	local buyElevRemote = Remotes.GetFolder():WaitForChild(Remotes.FunctionNames.BuyElevator) :: RemoteFunction
	local withdrawRemote = Remotes.GetFolder():WaitForChild(Remotes.FunctionNames.WithdrawBank) :: RemoteFunction

	removeBtn.MouseButton1Click:Connect(function()
		local ok, res = pcall(function()
			return removeRemote:InvokeServer(ActiveFloor, ActiveCase)
		end)
		if ok and type(res) == "table" and res.Ok then
			toast(res.Message or "Removed!", Color3.fromRGB(82, 168, 255))
		else
			toast(
				if ok and type(res) == "table" and res.Error then res.Error else "Remove failed.",
				Color3.fromRGB(228, 72, 72)
			)
		end
	end)

	upgradeBtn.MouseButton1Click:Connect(function()
		local ok, res = pcall(function()
			return upgradeRemote:InvokeServer(ActiveFloor, ActiveCase)
		end)
		if ok and type(res) == "table" and res.Ok then
			toast(res.Message or "Upgraded!", Color3.fromRGB(255, 174, 42))
		else
			toast(
				if ok and type(res) == "table" and res.Error then res.Error else "Upgrade failed.",
				Color3.fromRGB(228, 72, 72)
			)
		end
	end)

	-- Elevator Floor Selector Modal
	local elevModal = Instance.new("Frame")
	elevModal.Name = "ElevatorModal"
	elevModal.AnchorPoint = Vector2.new(0.5, 0.5)
	elevModal.Position = UDim2.fromScale(0.5, 0.5)
	elevModal.Size = UDim2.fromOffset(260, 260)
	elevModal.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	elevModal.Visible = false
	elevModal.Parent = gui
	addCorner(elevModal, 18)
	addStroke(elevModal, Color3.fromRGB(64, 178, 255), 4)
	ElevModal = elevModal

	local eTitle = Instance.new("TextLabel")
	eTitle.Size = UDim2.new(1, -60, 0, 38)
	eTitle.Position = UDim2.fromOffset(16, 10)
	eTitle.BackgroundTransparency = 1
	eTitle.Font = Enum.Font.FredokaOne
	eTitle.Text = "ELEVATOR"
	eTitle.TextColor3 = Color3.fromRGB(36, 46, 68)
	eTitle.TextSize = 20
	eTitle.TextXAlignment = Enum.TextXAlignment.Left
	eTitle.Parent = elevModal

	local eClose = Instance.new("TextButton")
	eClose.Size = UDim2.fromOffset(40, 40)
	eClose.AnchorPoint = Vector2.new(1, 0)
	eClose.Position = UDim2.new(1, -10, 0, 8)
	eClose.BackgroundColor3 = Color3.fromRGB(238, 78, 86)
	eClose.Font = Enum.Font.FredokaOne
	eClose.Text = "X"
	eClose.TextColor3 = Color3.new(1, 1, 1)
	eClose.TextSize = 18
	eClose.Parent = elevModal
	addCorner(eClose, 10)
	eClose.MouseButton1Click:Connect(function()
		elevModal.Visible = false
	end)

	local eList = Instance.new("ScrollingFrame")
	eList.Position = UDim2.fromOffset(14, 58)
	eList.Size = UDim2.new(1, -28, 1, -72)
	eList.BackgroundTransparency = 1
	eList.BorderSizePixel = 0
	eList.AutomaticCanvasSize = Enum.AutomaticSize.Y
	eList.CanvasSize = UDim2.fromOffset(0, 0)
	eList.Parent = elevModal
	ElevList = eList

	local eLayout = Instance.new("UIListLayout")
	eLayout.Padding = UDim.new(0, 8)
	eLayout.SortOrder = Enum.SortOrder.LayoutOrder
	eLayout.Parent = eList

	-- Handle showroom ProximityPrompts on the player's own plot
	ProximityPromptService.PromptTriggered:Connect(function(prompt, player)
		if player ~= LocalPlayer then
			return
		end
		if prompt:GetAttribute("OwnerUserId") ~= LocalPlayer.UserId then
			return
		end

		if prompt.Name == "BuyCasePrompt" then
			local f = prompt:GetAttribute("FloorNumber")
			local c = prompt:GetAttribute("CaseIndex")
			local ok, res = pcall(function()
				return buyCaseRemote:InvokeServer(f, c)
			end)
			if ok and type(res) == "table" and res.Ok then
				toast(res.Message or "Case built!", Color3.fromRGB(58, 198, 112))
			else
				toast(
					if ok and type(res) == "table" and res.Error then res.Error else "Could not build case.",
					Color3.fromRGB(228, 72, 72)
				)
			end
		elseif prompt.Name == "ManageCasePrompt" then
			ActiveFloor = tonumber(prompt:GetAttribute("FloorNumber")) or 1
			ActiveCase = tonumber(prompt:GetAttribute("CaseIndex")) or 1
			ShowroomController.CloseAll()
			modal.Visible = true
			refreshCaseModal()
		elseif prompt.Name == "FloorPrompt" then
			local ok, res = pcall(function()
				return buyFloorRemote:InvokeServer()
			end)
			if ok and type(res) == "table" and res.Ok then
				toast(res.Message or "New floor unlocked!", Color3.fromRGB(58, 198, 112))
			else
				toast(
					if ok and type(res) == "table" and res.Error then res.Error else "Could not buy floor.",
					Color3.fromRGB(228, 72, 72)
				)
			end
		elseif prompt.Name == "AtmPrompt" then
			local ok, res = pcall(function()
				return withdrawRemote:InvokeServer()
			end)
			if ok and type(res) == "table" and res.Ok then
				toast(res.Message or "Withdrew cash!", Color3.fromRGB(58, 198, 112))
			else
				toast(
					if ok and type(res) == "table" and res.Error then res.Error else "ATM is empty.",
					Color3.fromRGB(228, 128, 42)
				)
			end
		elseif prompt.Name == "ElevatorPrompt" then
			if LatestData and LatestData.ElevatorUnlocked then
				ShowroomController.CloseAll()
				openElevatorModal()
			else
				local ok, res = pcall(function()
					return buyElevRemote:InvokeServer()
				end)
				if ok and type(res) == "table" and res.Ok then
					toast(res.Message or "Elevator unlocked!", Color3.fromRGB(64, 178, 255))
				else
					toast(
						if ok and type(res) == "table" and res.Error then res.Error else "Could not unlock elevator.",
						Color3.fromRGB(228, 72, 72)
					)
				end
			end
		end
	end)
end

return ShowroomController

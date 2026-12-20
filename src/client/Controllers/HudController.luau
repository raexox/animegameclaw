--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local Format = Shared.Format

local HudController = {}

local LocalPlayer = Players.LocalPlayer
local CashLabel: TextLabel? = nil
local IncomeLabel: TextLabel? = nil
local BankLabel: TextLabel? = nil
local TokensLabel: TextLabel? = nil
local ToastLabel: TextLabel? = nil
local ToastToken = 0

local OnClawClicked: (() -> ())? = nil
local OnInventoryClicked: (() -> ())? = nil
local OnIndexClicked: (() -> ())? = nil
local BottomBar: Frame? = nil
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

local function makeStatPill(
	parent: Instance,
	name: string,
	color: Color3,
	initialText: string,
	order: number
): TextLabel
	local pill = Instance.new("Frame")
	pill.Name = name
	pill.LayoutOrder = order
	pill.Size = UDim2.fromOffset(124, 40)
	pill.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	pill.Parent = parent
	addCorner(pill, 14)
	addStroke(pill, color, 3)

	local dot = Instance.new("Frame")
	dot.Name = "AccentDot"
	dot.Size = UDim2.fromOffset(16, 16)
	dot.AnchorPoint = Vector2.new(0, 0.5)
	dot.Position = UDim2.new(0, 12, 0.5, 0)
	dot.BackgroundColor3 = color
	dot.Parent = pill
	addCorner(dot, 8)

	local label = Instance.new("TextLabel")
	label.Name = "Value"
	label.Size = UDim2.new(1, -40, 1, -8)
	label.Position = UDim2.fromOffset(34, 4)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.Text = initialText
	label.TextColor3 = Color3.fromRGB(36, 46, 68)
	label.TextSize = 18
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextScaled = true
	label.Parent = pill

	local constraint = Instance.new("UITextSizeConstraint")
	constraint.MinTextSize = 12
	constraint.MaxTextSize = 20
	constraint.Parent = label

	return label
end

local function makeActionButton(parent: Instance, name: string, text: string, bg: Color3, order: number): TextButton
	local btn = Instance.new("TextButton")
	btn.Name = name
	btn.LayoutOrder = order
	btn.Size = UDim2.fromOffset(132, 48)
	btn.BackgroundColor3 = bg
	btn.Font = Enum.Font.FredokaOne
	btn.Text = text
	btn.TextColor3 = Color3.new(1, 1, 1)
	btn.TextSize = 18
	btn.AutoButtonColor = true
	btn.Parent = parent
	addCorner(btn, 14)
	addStroke(btn, Color3.fromRGB(28, 36, 56), 3)
	return btn
end

function HudController.SetOnClawClicked(cb: () -> ())
	OnClawClicked = cb
end

function HudController.SetOnInventoryClicked(cb: () -> ())
	OnInventoryClicked = cb
end

function HudController.SetOnIndexClicked(cb: () -> ())
	OnIndexClicked = cb
end

function HudController.SetBottomVisible(visible: boolean)
	if BottomBar then
		BottomBar.Visible = visible
	end
end

function HudController.ShowToast(text: string, color: Color3?)
	if not ToastLabel then
		return
	end
	ToastToken += 1
	local myToken = ToastToken
	local label = ToastLabel
	label.Text = text
	label.BackgroundColor3 = color or Color3.fromRGB(38, 48, 72)
	label.Visible = true
	label.BackgroundTransparency = 0.08
	label.TextTransparency = 0

	task.delay(2.4, function()
		if ToastToken ~= myToken or not label.Parent then
			return
		end
		local tween = TweenService:Create(
			label,
			TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ BackgroundTransparency = 1, TextTransparency = 1 }
		)
		tween:Play()
		tween.Completed:Connect(function()
			if ToastToken == myToken and label.Parent then
				label.Visible = false
			end
		end)
	end)
end

function HudController.UpdateState(data: { [string]: any }, incomePerSec: number?)
	if CashLabel then
		CashLabel.Text = Format.Cash(tonumber(data.Cash) or 0)
	end
	if IncomeLabel then
		IncomeLabel.Text = Format.CashPerSec(incomePerSec or 0)
	end
	if BankLabel then
		BankLabel.Text = "ATM " .. Format.Cash(math.floor(tonumber(data.BankCash) or 0))
	end
	if TokensLabel then
		TokensLabel.Text = Format.Number(tonumber(data.Tokens) or 0) .. " TKN"
	end
end

function HudController.Start()
	if Started then
		return
	end
	Started = true

	local playerGui = LocalPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "ClawanimeHUD"
	gui.DisplayOrder = 10
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui

	-- Top-left stat pills (below Roblox top bar safe area)
	local topBar = Instance.new("Frame")
	topBar.Name = "TopStats"
	topBar.Position = UDim2.fromOffset(18, 14)
	topBar.Size = UDim2.fromOffset(560, 46)
	topBar.BackgroundTransparency = 1
	topBar.Parent = gui

	local topLayout = Instance.new("UIListLayout")
	topLayout.FillDirection = Enum.FillDirection.Horizontal
	topLayout.Padding = UDim.new(0, 8)
	topLayout.SortOrder = Enum.SortOrder.LayoutOrder
	topLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	topLayout.Parent = topBar

	CashLabel = makeStatPill(topBar, "CashPill", Color3.fromRGB(58, 198, 112), "$0", 1)
	IncomeLabel = makeStatPill(topBar, "IncomePill", Color3.fromRGB(255, 178, 42), "$0/s", 2)
	BankLabel = makeStatPill(topBar, "BankPill", Color3.fromRGB(48, 178, 255), "ATM $0", 3)
	TokensLabel = makeStatPill(topBar, "TokensPill", Color3.fromRGB(168, 92, 255), "0 TKN", 4)

	-- Toast banner (top-center)
	local toast = Instance.new("TextLabel")
	toast.Name = "ToastBanner"
	toast.AnchorPoint = Vector2.new(0.5, 0)
	toast.Position = UDim2.new(0.5, 0, 0, 68)
	toast.Size = UDim2.fromOffset(340, 44)
	toast.BackgroundColor3 = Color3.fromRGB(38, 48, 72)
	toast.BackgroundTransparency = 0.08
	toast.Font = Enum.Font.FredokaOne
	toast.Text = ""
	toast.TextColor3 = Color3.new(1, 1, 1)
	toast.TextSize = 16
	toast.TextWrapped = true
	toast.Visible = false
	toast.Parent = gui
	addCorner(toast, 12)
	ToastLabel = toast

	-- Bottom-center quick action buttons
	local bottomBar = Instance.new("Frame")
	bottomBar.Name = "BottomActions"
	bottomBar.AnchorPoint = Vector2.new(0.5, 1)
	bottomBar.Position = UDim2.new(0.5, 0, 1, -14)
	bottomBar.Size = UDim2.fromOffset(430, 52)
	bottomBar.BackgroundTransparency = 1
	bottomBar.Parent = gui
	BottomBar = bottomBar

	local bottomLayout = Instance.new("UIListLayout")
	bottomLayout.FillDirection = Enum.FillDirection.Horizontal
	bottomLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	bottomLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	bottomLayout.Padding = UDim.new(0, 10)
	bottomLayout.SortOrder = Enum.SortOrder.LayoutOrder
	bottomLayout.Parent = bottomBar

	local clawBtn = makeActionButton(bottomBar, "PlayClawBtn", "PLAY CLAW", Color3.fromRGB(255, 132, 42), 1)
	clawBtn.MouseButton1Click:Connect(function()
		if OnClawClicked then
			OnClawClicked()
		end
	end)

	local invBtn = makeActionButton(bottomBar, "InventoryBtn", "INVENTORY", Color3.fromRGB(64, 168, 255), 2)
	invBtn.MouseButton1Click:Connect(function()
		if OnInventoryClicked then
			OnInventoryClicked()
		end
	end)

	local idxBtn = makeActionButton(bottomBar, "IndexBtn", "MACHINES", Color3.fromRGB(168, 92, 255), 3)
	idxBtn.MouseButton1Click:Connect(function()
		if OnIndexClicked then
			OnIndexClicked()
		end
	end)
end

return HudController

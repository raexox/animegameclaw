--!strict
-- HUD layout (fwjelaa UI kit, "Ink and Candy"): stat chips top-left, toast top-centre, PLAY CLAW bottom-centre.
-- Layout only: HudController fills the values and wires the actions.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UI = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FwjelaaUI")
local Theme = require(UI:WaitForChild("FwjelaaUITheme"))
local Icons = require(UI:WaitForChild("FwjelaaUIIcons"))
local C = require(UI:WaitForChild("FwjelaaUIComponents"))

local P = Theme.Palette

export type Refs = {
	Gui: ScreenGui,
	Cash: TextLabel,
	Income: TextLabel,
	Bank: TextLabel,
	Tokens: TextLabel,
	Toast: Frame,
	ToastScale: UIScale,
	ToastLabel: TextLabel,
	ToastBar: Frame,
	BottomBar: Frame,
	TopStats: Frame,
	PlayButton: C.Button,
}

local HudView = {}

-- Dusk chip with an ink outline, a coloured icon badge hanging off the left, and an outlined number
local function chip(parent: Instance, name: string, icon: string, accent: Color3, order: number): TextLabel
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.LayoutOrder = order
	frame.Size = UDim2.fromOffset(116, 40)
	frame.BackgroundColor3 = P.dusk
	frame.Parent = parent
	C.corner(frame, UDim.new(1, 0))
	C.outline(frame, 3)

	local band = Instance.new("Frame")
	band.Name = "Accent"
	band.Size = UDim2.new(1, 0, 0, 4)
	band.Position = UDim2.new(0, 0, 1, -7)
	band.BackgroundColor3 = accent
	band.BackgroundTransparency = 0.35
	band.BorderSizePixel = 0
	band.Parent = frame
	C.corner(band, UDim.new(1, 0))

	local badge = Icons.make(icon, UDim2.fromOffset(40, 40))
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.Position = UDim2.fromScale(0, 0.5) + UDim2.fromOffset(4, 0)
	badge.ZIndex = 3
	badge.Parent = frame

	return C.Text("small", "", {
		name = "Value",
		size = UDim2.new(1, -36, 1, -8),
		position = UDim2.fromOffset(28, 3),
		align = Enum.TextXAlignment.Left,
		scaled = true,
		parent = frame,
	})
end

function HudView.build(): Refs
	local gui = Instance.new("ScreenGui")
	gui.Name = "ClawanimeHUD"
	gui.DisplayOrder = 10
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.SafeAreaCompatibility = Enum.SafeAreaCompatibility.None
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	-- Stat chips, top-left under the Roblox top bar
	local topBar = Instance.new("Frame")
	topBar.Name = "TopStats"
	topBar.Position = UDim2.fromOffset(34, 14)
	topBar.Size = UDim2.fromOffset(600, 44)
	topBar.BackgroundTransparency = 1
	topBar.Parent = gui
	C.list(topBar, Enum.FillDirection.Horizontal, 20, Enum.HorizontalAlignment.Left)

	-- Toast: own layer above the menus and their dimmer, so feedback is never greyed out
	local toastLayer = Instance.new("ScreenGui")
	toastLayer.Name = "ClawanimeToast"
	toastLayer.DisplayOrder = 100
	toastLayer.ResetOnSpawn = false
	toastLayer.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	toastLayer.SafeAreaCompatibility = Enum.SafeAreaCompatibility.None
	toastLayer.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	-- Toast: dusk pill with a coloured status bar on the left
	local toast = Instance.new("Frame")
	toast.Name = "Toast"
	toast.AnchorPoint = Vector2.new(0.5, 0)
	toast.Position = UDim2.new(0.5, 0, 0, 70)
	toast.Size = UDim2.fromOffset(380, 50)
	toast.BackgroundColor3 = P.dusk
	toast.Visible = false
	toast.Parent = toastLayer
	C.corner(toast, UDim.new(0, 16))
	C.outline(toast, 3)
	local toastScale = Instance.new("UIScale")
	toastScale.Parent = toast
	local bar = Instance.new("Frame")
	bar.Name = "Status"
	bar.Size = UDim2.new(0, 8, 1, -16)
	bar.Position = UDim2.fromOffset(10, 8)
	bar.BorderSizePixel = 0
	bar.Parent = toast
	C.corner(bar, UDim.new(1, 0))

	-- The one focal action
	local bottomBar = Instance.new("Frame")
	bottomBar.Name = "BottomActions"
	bottomBar.AnchorPoint = Vector2.new(0.5, 1)
	bottomBar.Position = UDim2.new(0.5, 0, 1, -16)
	bottomBar.Size = UDim2.fromOffset(260, 70)
	bottomBar.BackgroundTransparency = 1
	bottomBar.Parent = gui

	local refs: Refs = {
		Gui = gui,
		Cash = chip(topBar, "CashChip", "cash", Color3.fromHex("#38C46A"), 1),
		Income = chip(topBar, "IncomeChip", "boost", Color3.fromHex("#3D93F0"), 2),
		Bank = chip(topBar, "BankChip", "coin", Color3.fromHex("#FFC21F"), 3),
		Tokens = chip(topBar, "TokensChip", "gem", Color3.fromHex("#4FD8FF"), 4),
		Toast = toast,
		ToastScale = toastScale,
		ToastLabel = C.Text("small", "", {
			size = UDim2.new(1, -40, 1, -10),
			position = UDim2.fromOffset(26, 5),
			wrap = true,
			parent = toast,
		}),
		ToastBar = bar,
		BottomBar = bottomBar,
		TopStats = topBar,
		PlayButton = C.Button({
			name = "PlayClaw",
			text = "PLAY CLAW",
			role = "go",
			icon = "star",
			size = UDim2.fromOffset(260, 66),
			parent = bottomBar,
		}),
	}
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return refs
end

return HudView

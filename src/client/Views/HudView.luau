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

-- Vibrant neon-icon stat readout (big glowing icon + bold outlined number)
local function statRow(parent: Instance, name: string, icon: string, accent: Color3, order: number): TextLabel
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.LayoutOrder = order
	frame.Size = UDim2.fromOffset(240, 48)
	frame.BackgroundTransparency = 1
	frame.Parent = parent

	local badge = Icons.make(icon, UDim2.fromOffset(48, 48))
	badge.AnchorPoint = Vector2.new(0, 0.5)
	badge.Position = UDim2.fromScale(0, 0.5)
	badge.ZIndex = 3
	badge.Parent = frame

	local label = C.Text("display", "", {
		name = "Value",
		size = UDim2.new(1, -56, 1, 0),
		position = UDim2.fromOffset(54, 0),
		align = Enum.TextXAlignment.Left,
		scaled = true,
		parent = frame,
	})
	label.TextColor3 = accent:Lerp(P.white, 0.5)
	return label
end

function HudView.build(): Refs
	local gui = Instance.new("ScreenGui")
	gui.Name = "ClawanimeHUD"
	gui.DisplayOrder = 10
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.SafeAreaCompatibility = Enum.SafeAreaCompatibility.None
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	-- Bold vertical stat readout stack, bottom-left
	local statsStack = Instance.new("Frame")
	statsStack.Name = "TopStats"
	statsStack.AnchorPoint = Vector2.new(0, 1)
	statsStack.Position = UDim2.new(0, 20, 1, -18)
	statsStack.Size = UDim2.fromOffset(250, 208)
	statsStack.BackgroundTransparency = 1
	statsStack.Parent = gui
	C.list(statsStack, Enum.FillDirection.Vertical, 5, Enum.HorizontalAlignment.Left)

	-- Toast: own layer above the menus and their dimmer, so feedback is never greyed out
	local toastLayer = Instance.new("ScreenGui")
	toastLayer.Name = "ClawanimeToast"
	toastLayer.DisplayOrder = 100
	toastLayer.ResetOnSpawn = false
	toastLayer.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	toastLayer.SafeAreaCompatibility = Enum.SafeAreaCompatibility.None
	toastLayer.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	toastLayer.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	-- Toast: vibrant dark-glass neon-rimmed pill with glowing status bar
	local toast = Instance.new("Frame")
	toast.Name = "Toast"
	toast.AnchorPoint = Vector2.new(0.5, 0)
	toast.Position = UDim2.new(0.5, 0, 0, 72)
	toast.Size = UDim2.fromOffset(420, 58)
	toast.BackgroundColor3 = P.dusk:Lerp(Color3.fromHex("#1F2A56"), 0.35)
	toast.BackgroundTransparency = 0
	toast.Visible = false
	toast.Parent = toastLayer
	C.corner(toast, UDim.new(0, 18))
	local toastStroke = Instance.new("UIStroke")
	toastStroke.Color = Color3.fromHex("#4CE8FF")
	toastStroke.Thickness = 3.5
	toastStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	toastStroke.Parent = toast
	local toastScale = Instance.new("UIScale")
	toastScale.Parent = toast
	local bar = Instance.new("Frame")
	bar.Name = "Status"
	bar.Size = UDim2.new(0, 10, 1, -16)
	bar.Position = UDim2.fromOffset(12, 8)
	bar.ZIndex = 4
	bar.BorderSizePixel = 0
	bar.Parent = toast
	C.corner(bar, UDim.new(1, 0))

	-- Focal bottom-center action: vibrant neon-mint arcade button with glow halo + clipped halftone
	local bottomBar = Instance.new("Frame")
	bottomBar.Name = "BottomActions"
	bottomBar.AnchorPoint = Vector2.new(0.5, 1)
	bottomBar.Position = UDim2.new(0.5, 0, 1, -18)
	bottomBar.Size = UDim2.fromOffset(310, 82)
	bottomBar.BackgroundTransparency = 1
	bottomBar.Parent = gui

	local playButton = C.NeonButton({
		name = "PlayClaw",
		text = "PLAY CLAW",
		icon = "claw",
		depth = 4,
		size = UDim2.fromOffset(310, 80),
		parent = bottomBar,
	}, Color3.fromHex("#3DFFA2"), 4)

	local refs: Refs = {
		Gui = gui,
		Cash = statRow(statsStack, "CashChip", "cash", Color3.fromHex("#38F28A"), 4),
		Bank = statRow(statsStack, "BankChip", "bank", Color3.fromHex("#FFB833"), 3),
		Tokens = statRow(statsStack, "TokensChip", "token", Color3.fromHex("#4CE8FF"), 2),
		Income = statRow(statsStack, "IncomeChip", "income", Color3.fromHex("#FFCC33"), 1),
		Toast = toast,
		ToastScale = toastScale,
		ToastLabel = C.Text("button", "", {
			size = UDim2.new(1, -46, 1, -10),
			position = UDim2.fromOffset(30, 5),
			zIndex = 4,
			wrap = true,
			parent = toast,
		}),
		ToastBar = bar,
		BottomBar = bottomBar,
		TopStats = statsStack,
		PlayButton = playButton,
	}
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return refs
end

return HudView

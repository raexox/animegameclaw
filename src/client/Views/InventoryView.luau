--!strict
-- "Inventory" window layout: Trait Token item card (matching Reference Image 8: dark amber-bordered square
-- card with "Trait Token" title, crystal shard icon, and "xN" badge bottom-right) plus upcoming item categories.
-- Layout only: InventoryController fills the counts.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UI = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FwjelaaUI")
local Theme = require(UI:WaitForChild("FwjelaaUITheme"))
local C = require(UI:WaitForChild("FwjelaaUIComponents"))
local Icons = require(UI:WaitForChild("FwjelaaUIIcons"))

export type Refs = {
	Window: C.Window,
	Tokens: TextLabel,
}

local InventoryView = {}

local function section(window: C.Window, order: number, title: string, height: number?): Frame
	C.SectionHeader(title, "daily", order * 2, window.body)
	local card = C.Card({
		size = UDim2.new(1, 0, 0, height or 72),
		layout = "none",
		layoutOrder = order * 2 + 1,
		parent = window.body,
	})
	return card.content
end

local function empty(parent: Instance, text: string)
	C.Text("body", text, {
		color = Theme.Palette.textLow,
		size = UDim2.fromScale(1, 1),
		scaled = true,
		parent = parent,
	})
end

function InventoryView.build(name: string): Refs
	local window = C.Window({ name = name, title = "Inventory", theme = "daily", icon = "inventory" })

	-- Items grid with Trait Token card styled after Reference Image 8
	C.SectionHeader("Items", "shop", 1, window.body)
	local grid = Instance.new("Frame")
	grid.Name = "ItemsGrid"
	grid.BackgroundTransparency = 1
	grid.Size = UDim2.fromScale(1, 0)
	grid.AutomaticSize = Enum.AutomaticSize.Y
	grid.LayoutOrder = 2
	grid.Parent = window.body
	C.list(grid, Enum.FillDirection.Horizontal, 14, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top)

	local tokenCard = Instance.new("Frame")
	tokenCard.Name = "TraitTokenCard"
	tokenCard.Size = UDim2.fromOffset(146, 156)
	tokenCard.BackgroundColor3 = Color3.new(1, 1, 1)
	tokenCard.BorderSizePixel = 0
	tokenCard.Parent = grid
	C.corner(tokenCard, UDim.new(0, 14))
	local outerStroke = C.outline(tokenCard, 3, Color3.fromHex("#090814"))
	outerStroke.Name = "OuterOutline"
	local cardGrad = Instance.new("UIGradient")
	cardGrad.Rotation = 90
	cardGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromHex("#131521")),
		ColorSequenceKeypoint.new(0.55, Color3.fromHex("#251B14")),
		ColorSequenceKeypoint.new(1, Color3.fromHex("#5C3712")),
	})
	cardGrad.Parent = tokenCard

	-- Amber/gold inner border
	local innerRim = Instance.new("Frame")
	innerRim.Name = "GoldRim"
	innerRim.AnchorPoint = Vector2.new(0.5, 0.5)
	innerRim.Position = UDim2.fromScale(0.5, 0.5)
	innerRim.Size = UDim2.new(1, -5, 1, -5)
	innerRim.BackgroundTransparency = 1
	innerRim.Parent = tokenCard
	C.corner(innerRim, UDim.new(0, 12))
	C.outline(innerRim, 2.2, Color3.fromHex("#F5A623"))

	-- Title at top: "Trait Token"
	C.Text("small", "Trait Token", {
		name = "ItemTitle",
		size = UDim2.new(1, -12, 0, 26),
		position = UDim2.new(0.5, 0, 0, 8),
		anchor = Vector2.new(0.5, 0),
		scaled = true,
		zIndex = 3,
		parent = tokenCard,
	})

	-- Crystal icon centered
	local icon = Icons.make("token", UDim2.fromOffset(88, 88))
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.56)
	icon.ZIndex = 2
	icon.Parent = tokenCard

	-- Bottom-right stack count: "x4"
	local tokens = C.Text("number", "x0", {
		name = "Count",
		size = UDim2.new(1, -16, 0, 28),
		position = UDim2.new(1, -10, 1, -6),
		anchor = Vector2.new(1, 1),
		align = Enum.TextXAlignment.Right,
		scaled = true,
		zIndex = 4,
		parent = tokenCard,
	})

	for i, title in { "Potions", "Auras", "Titles", "Plot Styles" } do
		empty(section(window, i + 1, title), "Nothing here yet. Coming soon!")
	end
	return { Window = window, Tokens = tokens }
end

return InventoryView

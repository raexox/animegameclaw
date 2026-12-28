--!strict
-- "My Figures" window layout (fwjelaa UI kit, theme daily / Bubblegum). Layout only: FiguresController
-- fills the grid and decides each card's action.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local FigureConfig = Shared.FigureConfig
local CrateConfig = Shared.CrateConfig
local Format = Shared.Format
local MachineConfig = Shared.MachineConfig
local UI = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FwjelaaUI")
local Theme = require(UI:WaitForChild("FwjelaaUITheme"))
local C = require(UI:WaitForChild("FwjelaaUIComponents"))

export type Refs = {
	Window: C.Window,
	Grid: Frame,
	Empty: TextLabel,
}

local CARD = Vector2.new(200, 214)

local FiguresView = {}

function FiguresView.build(name: string): Refs
	local window = C.Window({ name = name, title = "My Figures", theme = "daily", icon = "star" })

	local empty = C.Text("body", "No figures yet! Win a capsule from your claw machine.", {
		color = Theme.Palette.textMid,
		size = UDim2.new(1, 0, 0, 60),
		wrap = true,
		layoutOrder = 1,
		parent = window.body,
	})

	local grid = Instance.new("Frame")
	grid.Name = "Grid"
	grid.BackgroundTransparency = 1
	grid.Size = UDim2.fromScale(1, 0)
	grid.AutomaticSize = Enum.AutomaticSize.Y
	grid.LayoutOrder = 2
	grid.Parent = window.body
	C.Grid(grid, CARD, Theme.Space.md)

	return { Window = window, Grid = grid, Empty = empty }
end

-- Rarity pill in the rarity's own colour, always with its name (never colour alone). Shared by every view.
function FiguresView.rarityPill(rarityId: FigureConfig.RarityId, props: C.PillProps?): Frame
	local rarity = FigureConfig.Rarities[rarityId]
	local pill = C.Pill(rarity.DisplayName:upper(), props)
	local border = pill:FindFirstChildOfClass("UIStroke")
	if border then
		border.Color = rarity.Color
	end
	return pill
end

-- One figure card: rarity pill (colour + name, never colour alone), name, income, and an action button
-- the controller configures. Returns the button.
function FiguresView.card(
	parent: Instance,
	order: number,
	fig: FigureConfig.FigureDefinition,
	variantIdRaw: string?,
	level: number,
	data: { [string]: any }
): C.Button
	local rarity = FigureConfig.Rarities[fig.Rarity]
	local variantId = MachineConfig.NormalizeVariantId(variantIdRaw)
	local variant = MachineConfig.Variants[variantId]
	local variantPrefix = if variantId ~= "Normal" then variant.DisplayName .. " " else ""
	local income = Shared.GameConfig.GetBoostedFigureIncome(fig.BaseIncomePerSec, MachineConfig.GetVariantIncomeMultiplier(variantId), level, data)
	local card = C.Card({
		name = "Card_" .. order,
		size = UDim2.fromOffset(CARD.X, CARD.Y),
		featured = rarity.Order >= 4 or variantId ~= "Normal",
		layoutOrder = order,
		parent = parent,
	})
	FiguresView.rarityPill(fig.Rarity, { layoutOrder = 1, parent = card.content })
	C.Text("title", variantPrefix .. fig.DisplayName, {
		color = if variantId ~= "Normal" then variant.PrimaryColor else nil,
		size = UDim2.new(1, 0, 0, 56),
		wrap = true,
		layoutOrder = 2,
		parent = card.content,
	})
	C.Text("small", ("Lv %d | %s"):format(level, Format.CashPerSec(income)), {
		scaled = true,
		color = Theme.Roles.go.top,
		size = UDim2.new(1, 0, 0, 22),
		layoutOrder = 3,
		parent = card.content,
	})
	return C.Button({
		text = "",
		role = "neutral",
		size = UDim2.fromOffset(172, 48),
		layoutOrder = 4,
		parent = card.content,
	})
end

function FiguresView.crateCard(parent: Instance, order: number, stack: CrateConfig.Stack): C.Button
	local crate = stack.Crate
	local variant = MachineConfig.Variants[crate.VariantId]
	local card = C.Card({
		name = "Crate_" .. order,
		size = UDim2.fromOffset(CARD.X, CARD.Y),
		featured = crate.VariantId ~= "Normal",
		layoutOrder = order,
		parent = parent,
	})
	C.Pill(variant.DisplayName:upper(), { layoutOrder = 1, parent = card.content })
	C.Text("title", crate.RosterName .. " Crate", {
		color = variant.PrimaryColor,
		size = UDim2.new(1, 0, 0, 56),
		wrap = true,
		layoutOrder = 2,
		parent = card.content,
	})
	C.Text("small", if stack.Placed then "Opening..." else "x" .. stack.Count, {
		size = UDim2.new(1, 0, 0, 22),
		layoutOrder = 3,
		parent = card.content,
	})
	return C.Button({
		text = "",
		role = "neutral",
		size = UDim2.fromOffset(172, 48),
		layoutOrder = 4,
		parent = card.content,
	})
end

return FiguresView

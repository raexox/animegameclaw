--!strict
-- "Index" window layout (fwjelaa UI kit, theme rebirth / Neon Violet): one section per roster with a tile
-- for every figure in it, found or not. Layout only: IndexController rebuilds the sections from player data.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local FigureConfig = Shared.FigureConfig
local UI = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FwjelaaUI")
local Theme = require(UI:WaitForChild("FwjelaaUITheme"))
local C = require(UI:WaitForChild("FwjelaaUIComponents"))
local FiguresView = require(script.Parent.Parent:WaitForChild("FiguresView"))

export type Refs = {
	Window: C.Window,
	Summary: TextLabel,
	Rosters: Frame,
}

local TILE = Vector2.new(150, 112)

local IndexView = {}

function IndexView.build(name: string, hint: string): Refs
	local window = C.Window({ name = name, title = "Index", theme = "rebirth", icon = "index", tall = true })
	local summary = C.Text("title", "", {
		size = UDim2.new(1, 0, 0, 32),
		scaled = true,
		layoutOrder = 1,
		parent = window.body,
	})
	C.Text("body", hint, {
		color = Theme.Palette.textMid,
		size = UDim2.new(1, 0, 0, 24),
		scaled = true,
		layoutOrder = 2,
		parent = window.body,
	})
	local rosters = Instance.new("Frame")
	rosters.Name = "Rosters"
	rosters.BackgroundTransparency = 1
	rosters.Size = UDim2.fromScale(1, 0)
	rosters.AutomaticSize = Enum.AutomaticSize.Y
	rosters.LayoutOrder = 3
	rosters.Parent = window.body
	C.list(rosters, Enum.FillDirection.Vertical, Theme.Space.sm)
	return { Window = window, Summary = summary, Rosters = rosters }
end

-- Section header + grid for one roster; returns the grid to put tiles in
function IndexView.roster(parent: Instance, order: number, title: string): Frame
	C.SectionHeader(title, "rebirth", order * 2, parent)
	local grid = Instance.new("Frame")
	grid.Name = "Grid_" .. order
	grid.BackgroundTransparency = 1
	grid.Size = UDim2.fromScale(1, 0)
	grid.AutomaticSize = Enum.AutomaticSize.Y
	grid.LayoutOrder = order * 2 + 1
	grid.Parent = parent
	C.Grid(grid, TILE, Theme.Space.sm)
	return grid
end

-- A found figure shows its rarity and name; an unfound one stays a dark "???" tile
function IndexView.tile(parent: Instance, order: number, fig: FigureConfig.FigureDefinition, found: boolean)
	local card = C.Card({
		name = "Fig_" .. fig.Id,
		size = UDim2.fromOffset(TILE.X, TILE.Y),
		featured = found and FigureConfig.Rarities[fig.Rarity].Order >= 4,
		layoutOrder = order,
		parent = parent,
	})
	if found then
		FiguresView.rarityPill(fig.Rarity, { layoutOrder = 1, parent = card.content })
		C.Text("small", fig.DisplayName, {
			size = UDim2.new(1, 0, 0, 44),
			wrap = true,
			layoutOrder = 2,
			parent = card.content,
		})
	else
		card.root.BackgroundTransparency = 0.5
		C.Text("display", "???", {
			color = Theme.Palette.textLow,
			size = UDim2.fromScale(1, 1),
			scaled = true,
			parent = card.content,
		})
	end
end

return IndexView

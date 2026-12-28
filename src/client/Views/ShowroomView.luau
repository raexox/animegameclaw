--!strict
-- Showroom windows (fwjelaa UI kit): Display Case (theme shop / Tangerine) and Elevator (theme settings / Denim).
-- Layout only: ShowroomController fills them and wires the buttons.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local FigureConfig = Shared.FigureConfig
local CrateConfig = Shared.CrateConfig
local Format = Shared.Format
local MachineConfig = Shared.MachineConfig
local UI = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FwjelaaUI")
local Theme = require(UI:WaitForChild("FwjelaaUITheme"))
local C = require(UI:WaitForChild("FwjelaaUIComponents"))
local FiguresView = require(script.Parent:WaitForChild("FiguresView"))

export type CaseRefs = {
	Window: C.Window,
	Level: TextLabel,
	Name: TextLabel,
	Income: TextLabel,
	Remove: C.Button,
	Upgrade: C.Button,
	Picker: Frame,
	Empty: TextLabel,
}

export type ElevatorRefs = {
	Window: C.Window,
	Floors: Frame,
}

local ShowroomView = {}

function ShowroomView.buildCase(name: string): CaseRefs
	local window = C.Window({
		name = name,
		title = "Display Case",
		theme = "shop",
		icon = "star",
		size = Vector2.new(620, 540),
	})

	-- What's in the case now, its level, and the case actions
	local card = C.Card({ size = UDim2.new(1, 0, 0, 168), featured = true, layout = "none", layoutOrder = 1 })
	card.root.Parent = window.body
	local levelPill = C.Pill("LV.1", { role = "premium", parent = card.content })
	local name_ = C.Text("title", "", {
		size = UDim2.new(1, -96, 0, 30),
		position = UDim2.fromOffset(92, 0),
		align = Enum.TextXAlignment.Left,
		scaled = true,
		parent = card.content,
	})
	local income = C.Text("body", "", {
		color = Theme.Palette.textMid,
		size = UDim2.new(1, 0, 0, 24),
		position = UDim2.fromOffset(0, 40),
		align = Enum.TextXAlignment.Left,
		scaled = true,
		parent = card.content,
	})
	local remove = C.Button({
		text = "PICK UP",
		role = "danger",
		size = UDim2.new(0.32, -5, 0, 56),
		anchor = Vector2.new(0, 1),
		position = UDim2.fromScale(0, 1),
		parent = card.content,
	})
	local upgrade = C.Button({
		text = "UPGRADE",
		role = "go",
		icon = "boost",
		size = UDim2.new(0.68, -5, 0, 56),
		anchor = Vector2.new(1, 1),
		position = UDim2.fromScale(1, 1),
		parent = card.content,
	})
	window.defaultSelection = upgrade.hit

	C.SectionHeader("Place a Figure", "shop", 2, window.body)
	local empty = C.Text("body", "No spare figures. Win more from your claw machine!", {
		color = Theme.Palette.textMid,
		size = UDim2.new(1, 0, 0, 48),
		wrap = true,
		layoutOrder = 3,
		parent = window.body,
	})
	local picker = Instance.new("Frame")
	picker.Name = "Picker"
	picker.BackgroundTransparency = 1
	picker.Size = UDim2.fromScale(1, 0)
	picker.AutomaticSize = Enum.AutomaticSize.Y
	picker.LayoutOrder = 4
	picker.Parent = window.body
	C.list(picker, Enum.FillDirection.Vertical, Theme.Space.sm)

	return {
		Window = window,
		Level = levelPill:FindFirstChildOfClass("TextLabel") :: TextLabel,
		Name = name_,
		Income = income,
		Remove = remove,
		Upgrade = upgrade,
		Picker = picker,
		Empty = empty,
	}
end

-- One spare figure: rarity pill, name, income, PLACE button (returned for the controller to wire)
function ShowroomView.pickerRow(
	parent: Instance,
	order: number,
	fig: FigureConfig.FigureDefinition,
	variantIdRaw: string?,
	level: number,
	data: { [string]: any }
): C.Button
	local variantId = MachineConfig.NormalizeVariantId(variantIdRaw)
	local variant = MachineConfig.Variants[variantId]
	local variantPrefix = if variantId ~= "Normal" then variant.DisplayName .. " " else ""
	local income = Shared.GameConfig.GetBoostedFigureIncome(fig.BaseIncomePerSec, MachineConfig.GetVariantIncomeMultiplier(variantId), level, data)
	local card = C.Card({
		name = "Pick_" .. order,
		size = UDim2.new(1, 0, 0, 84),
		layout = "none",
		layoutOrder = order,
		parent = parent,
	})
	FiguresView.rarityPill(fig.Rarity, { parent = card.content })
	C.Text("title", variantPrefix .. fig.DisplayName, {
		color = if variantId ~= "Normal" then variant.PrimaryColor else nil,
		size = UDim2.new(1, -330, 0, 28),
		position = UDim2.fromOffset(0, 32),
		align = Enum.TextXAlignment.Left,
		scaled = true,
		parent = card.content,
	})
	C.Text("small", ("Lv %d | %s"):format(level, Format.CashPerSec(income)), {
		scaled = true,
		color = Theme.Roles.go.top,
		size = UDim2.fromOffset(150, 28),
		anchor = Vector2.new(1, 0.5),
		position = UDim2.new(1, -170, 0.5, 0),
		align = Enum.TextXAlignment.Right,
		parent = card.content,
	})
	return C.Button({
		text = "PLACE",
		role = "neutral",
		icon = "plus",
		size = UDim2.fromOffset(156, 52),
		anchor = Vector2.new(1, 0.5),
		position = UDim2.fromScale(1, 0.5),
		parent = card.content,
	})
end

function ShowroomView.crateRow(parent: Instance, order: number, stack: CrateConfig.Stack): C.Button
	local crate = stack.Crate
	local card = C.Card({
		name = "Crate_" .. order,
		size = UDim2.new(1, 0, 0, 84),
		layout = "none",
		layoutOrder = order,
		parent = parent,
	})
	C.Text("title", crate.Name .. " x" .. stack.Count, {
		color = MachineConfig.Variants[crate.VariantId].PrimaryColor,
		size = UDim2.new(1, -172, 0, 36),
		anchor = Vector2.new(0, 0.5),
		position = UDim2.fromScale(0, 0.5),
		align = Enum.TextXAlignment.Left,
		scaled = true,
		parent = card.content,
	})
	return C.Button({
		text = "PLACE",
		role = "neutral",
		icon = "plus",
		size = UDim2.fromOffset(156, 52),
		anchor = Vector2.new(1, 0.5),
		position = UDim2.fromScale(1, 0.5),
		parent = card.content,
	})
end

function ShowroomView.buildElevator(name: string): ElevatorRefs
	local window = C.Window({
		name = name,
		title = "Elevator",
		theme = "settings",
		icon = "boost",
		size = Vector2.new(400, 460),
	})
	C.Text("body", "Pick a floor to ride to.", {
		color = Theme.Palette.textMid,
		size = UDim2.new(1, 0, 0, 28),
		layoutOrder = 1,
		parent = window.body,
	})
	local floors = Instance.new("Frame")
	floors.Name = "Floors"
	floors.BackgroundTransparency = 1
	floors.Size = UDim2.fromScale(1, 0)
	floors.AutomaticSize = Enum.AutomaticSize.Y
	floors.LayoutOrder = 2
	floors.Parent = window.body
	C.list(floors, Enum.FillDirection.Vertical, Theme.Space.sm)
	return { Window = window, Floors = floors }
end

function ShowroomView.floorButton(parent: Instance, order: number, floor: number): C.Button
	return C.Button({
		name = "Floor_" .. floor,
		text = "FLOOR " .. floor,
		role = "info",
		size = UDim2.new(1, -8, 0, 56),
		layoutOrder = order,
		parent = parent,
	})
end

return ShowroomView

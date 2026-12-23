--!strict
-- "Inventory" window layout (fwjelaa UI kit, theme daily): one section per item category (tokens now; potions,
-- auras, titles and plot styles later). Figures live in the Index and the "My Figures" window on the plot ATM.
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

local function section(window: C.Window, order: number, title: string): Frame
	C.SectionHeader(title, "daily", order * 2, window.body)
	local card =
		C.Card({ size = UDim2.new(1, 0, 0, 72), layout = "none", layoutOrder = order * 2 + 1, parent = window.body })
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

	local tokenBox = section(window, 1, "Tokens")
	local icon = Icons.make("token", UDim2.fromOffset(48, 48))
	icon.AnchorPoint = Vector2.new(0, 0.5)
	icon.Position = UDim2.fromScale(0, 0.5)
	icon.Parent = tokenBox
	local tokens = C.Text("number", "0", {
		size = UDim2.new(1, -60, 1, 0),
		position = UDim2.fromOffset(60, 0),
		align = Enum.TextXAlignment.Left,
		scaled = true,
		parent = tokenBox,
	})

	for i, title in { "Potions", "Auras", "Titles", "Plot Styles" } do
		empty(section(window, i + 1, title), "Nothing here yet. Coming soon!")
	end
	return { Window = window, Tokens = tokens }
end

return InventoryView

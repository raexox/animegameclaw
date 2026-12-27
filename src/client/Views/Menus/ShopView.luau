--!strict
-- "Shop" window layout (fwjelaa UI kit, theme shop / Neon Amber): game passes, then Robux token packs.
-- Layout only: ShopController adds the rows, fills prices and wires purchases.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UI = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FwjelaaUI")
local Theme = require(UI:WaitForChild("FwjelaaUITheme"))
local C = require(UI:WaitForChild("FwjelaaUIComponents"))
local Icons = require(UI:WaitForChild("FwjelaaUIIcons"))

export type Refs = {
	Window: C.Window,
	Passes: Frame,
	Tokens: Frame,
}

local ShopView = {}

local function section(window: C.Window, title: string, order: number): Frame
	C.SectionHeader(title, "shop", order, window.body)
	local holder = Instance.new("Frame")
	holder.Name = title
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromScale(1, 0)
	holder.AutomaticSize = Enum.AutomaticSize.Y
	holder.LayoutOrder = order + 1
	holder.Parent = window.body
	C.list(holder, Enum.FillDirection.Vertical, Theme.Space.sm)
	return holder
end

function ShopView.build(name: string): Refs
	local window = C.Window({ name = name, title = "Shop", theme = "shop", icon = "shop", tall = true })
	return {
		Window = window,
		Passes = section(window, "Game Passes", 1),
		Tokens = section(window, "Tokens", 3),
	}
end

-- One product row: icon, name, description, Robux price button (the controller sets price and callback)
function ShopView.row(parent: Instance, order: number, icon: string, title: string, description: string): C.Button
	local card = C.Card({ size = UDim2.new(1, 0, 0, 84), layout = "none", layoutOrder = order, parent = parent })
	local art = Icons.make(icon, UDim2.fromOffset(56, 56))
	art.AnchorPoint = Vector2.new(0, 0.5)
	art.Position = UDim2.fromScale(0, 0.5)
	art.Parent = card.content
	C.Text("title", title, {
		size = UDim2.new(1, -250, 0, 30),
		position = UDim2.fromOffset(68, 0),
		align = Enum.TextXAlignment.Left,
		scaled = true,
		parent = card.content,
	})
	C.Text("body", description, {
		color = Theme.Palette.textMid,
		size = UDim2.new(1, -250, 0, 24),
		position = UDim2.fromOffset(68, 32),
		align = Enum.TextXAlignment.Left,
		scaled = true,
		parent = card.content,
	})
	return C.Button({
		text = "...",
		role = "premium",
		icon = "robux",
		textStyle = "number",
		size = UDim2.fromOffset(160, 52),
		anchor = Vector2.new(1, 0.5),
		position = UDim2.fromScale(1, 0.5),
		parent = card.content,
	})
end

return ShopView

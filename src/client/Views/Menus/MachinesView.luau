--!strict
-- "Machines" window layout (fwjelaa UI kit, theme rebirth / Orchid): machine card with REROLL and BUILD,
-- then roster mastery rows. Layout only: IndexController fills text and wires the buttons.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UI = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FwjelaaUI")
local Theme = require(UI:WaitForChild("FwjelaaUITheme"))
local C = require(UI:WaitForChild("FwjelaaUIComponents"))

export type Refs = {
	Window: C.Window,
	Title: TextLabel,
	Variant: TextLabel,
	Stats: TextLabel,
	Extras: TextLabel,
	Odds: TextLabel,
	Reroll: C.Button,
	Build: C.Button,
	Rosters: Frame,
}

local MachinesView = {}

function MachinesView.build(name: string): Refs
	local window = C.Window({ name = name, title = "Machines", theme = "rebirth", icon = "crown" })
	C.SectionHeader("Your Machine", "rebirth", 1, window.body)

	local card = C.Card({ size = UDim2.new(1, 0, 0, 252), featured = true, layoutOrder = 2, parent = window.body })
	local title =
		C.Text("title", "", { size = UDim2.new(1, 0, 0, 32), scaled = true, layoutOrder = 1, parent = card.content })
	local variant =
		C.Text("body", "", { size = UDim2.new(1, 0, 0, 20), scaled = true, layoutOrder = 2, parent = card.content })
	local stats = C.Text("body", "", {
		color = Theme.Palette.textMid,
		size = UDim2.new(1, 0, 0, 24),
		scaled = true,
		layoutOrder = 3,
		parent = card.content,
	})
	local extras = C.Text("caption", "", {
		color = Theme.Palette.textMid,
		size = UDim2.new(1, 0, 0, 20),
		scaled = true,
		layoutOrder = 4,
		parent = card.content,
	})
	local odds = C.Text("caption", "", {
		color = Theme.Palette.textLow,
		size = UDim2.new(1, 0, 0, 20),
		scaled = true,
		layoutOrder = 5,
		parent = card.content,
	})
	local row = C.Row({ height = 60, layoutOrder = 6, parent = card.content })
	local reroll = C.Button({
		text = "REROLL",
		role = "info",
		icon = "rebirth",
		size = UDim2.fromOffset(230, 56),
		parent = row,
	})
	local build = C.Button({ text = "REROLL FIRST", role = "locked", size = UDim2.fromOffset(230, 56), parent = row })
	window.defaultSelection = build.hit

	C.SectionHeader("Roster Mastery", "rebirth", 3, window.body)
	local rosters = Instance.new("Frame")
	rosters.Name = "Rosters"
	rosters.BackgroundTransparency = 1
	rosters.Size = UDim2.fromScale(1, 0)
	rosters.AutomaticSize = Enum.AutomaticSize.Y
	rosters.LayoutOrder = 4
	rosters.Parent = window.body
	C.list(rosters, Enum.FillDirection.Vertical, Theme.Space.sm)

	return {
		Window = window,
		Title = title,
		Variant = variant,
		Stats = stats,
		Extras = extras,
		Odds = odds,
		Reroll = reroll,
		Build = build,
		Rosters = rosters,
	}
end

-- One roster row: accent stripe, name (star when mastered), progress bar, and a button the controller wires.
function MachinesView.rosterRow(
	parent: Instance,
	order: number,
	name: string,
	accent: Color3,
	unlocked: number,
	total: number,
	mastered: boolean
): C.Button
	local card = C.Card({
		name = "Roster_" .. order,
		size = UDim2.new(1, 0, 0, 92),
		featured = mastered,
		layout = "none",
		layoutOrder = order,
		parent = parent,
	})
	local stripe = Instance.new("Frame")
	stripe.Size = UDim2.fromOffset(10, 52)
	stripe.Position = UDim2.fromOffset(0, 8)
	stripe.BackgroundColor3 = accent
	stripe.Parent = card.content
	C.corner(stripe, UDim.new(1, 0))
	C.Text("title", name .. (if mastered then "  \u{2605}" else ""), {
		size = UDim2.new(1, -230, 0, 30),
		position = UDim2.fromOffset(20, 0),
		align = Enum.TextXAlignment.Left,
		scaled = true,
		parent = card.content,
	})
	local bar = C.ProgressBar({
		value = if total > 0 then unlocked / total else 0,
		role = if mastered then "premium" else "info",
		text = ("%d / %d figures"):format(unlocked, total),
		size = UDim2.new(1, -230, 0, 28),
		parent = card.content,
	})
	bar.root.Position = UDim2.fromOffset(20, 38)
	return C.Button({
		text = "",
		role = "neutral",
		size = UDim2.fromOffset(196, 52),
		anchor = Vector2.new(1, 0.5),
		position = UDim2.fromScale(1, 0.5),
		parent = card.content,
	})
end

return MachinesView

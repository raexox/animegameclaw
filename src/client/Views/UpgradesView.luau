--!strict
-- "Upgrades" window layout (fwjelaa UI kit, theme settings / Arcade Blue): one row per GameConfig.Upgrades entry
-- with its level bar and a cash buy button. Layout only: UpgradesController fills and wires the rows.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UI = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FwjelaaUI")
local Theme = require(UI:WaitForChild("FwjelaaUITheme"))
local C = require(UI:WaitForChild("FwjelaaUIComponents"))

export type Row = {
	Level: C.ProgressBar,
	Buy: C.Button,
}

export type Refs = {
	Window: C.Window,
	Rows: { [string]: Row },
}

local UpgradesView = {}

function UpgradesView.build(name: string, defs: { { Key: string, Name: string, Description: string } }): Refs
	local window = C.Window({ name = name, title = "Upgrades", theme = "settings", icon = "upgrades" })
	local rows: { [string]: Row } = {}
	for i, def in defs do
		local card = C.Card({ size = UDim2.new(1, 0, 0, 104), layout = "none", layoutOrder = i, parent = window.body })
		C.Text("title", def.Name, {
			size = UDim2.new(1, -230, 0, 30),
			align = Enum.TextXAlignment.Left,
			scaled = true,
			parent = card.content,
		})
		C.Text("body", def.Description, {
			color = Theme.Palette.textMid,
			size = UDim2.new(1, -230, 0, 22),
			position = UDim2.fromOffset(0, 32),
			align = Enum.TextXAlignment.Left,
			scaled = true,
			parent = card.content,
		})
		local level = C.ProgressBar({ role = "info", size = UDim2.new(1, -230, 0, 24), parent = card.content })
		level.root.Position = UDim2.fromOffset(0, 60)
		local buy = C.Button({
			text = "",
			role = "go",
			icon = "cash_button",
			size = UDim2.fromOffset(200, 56),
			anchor = Vector2.new(1, 0.5),
			position = UDim2.fromScale(1, 0.5),
			parent = card.content,
		})
		rows[def.Key] = { Level = level, Buy = buy }
	end
	return { Window = window, Rows = rows }
end

return UpgradesView

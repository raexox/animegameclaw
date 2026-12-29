--!strict
-- "Settings" window layout (fwjelaa UI kit, theme settings): toggle rows. Layout only: SettingsController
-- passes each row's label and what flipping it does.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UI = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FwjelaaUI")
local C = require(UI:WaitForChild("FwjelaaUIComponents"))

export type RowSpec = {
	Label: string,
	Description: string,
	Icon: string,
	Value: boolean,
	OnChanged: (value: boolean) -> (),
}

local SettingsView = {}

function SettingsView.build(name: string, rows: { RowSpec }): (C.Window, { [string]: C.Toggle })
	local window = C.Window({
		name = name,
		title = "Settings",
		theme = "settings",
		icon = "settings",
		size = Vector2.new(620, 420),
	})
	local toggles: { [string]: C.Toggle } = {}
	for i, row in rows do
		local control = C.SettingRow({
			label = row.Label,
			description = row.Description,
			icon = row.Icon,
			value = row.Value,
			layoutOrder = i,
			parent = window.body,
			onChanged = row.OnChanged,
		})
		toggles[row.Label] = control.toggle
	end
	return window, toggles
end

return SettingsView

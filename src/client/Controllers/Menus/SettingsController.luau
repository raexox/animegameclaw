--!strict
-- Settings logic: client-side preferences. Layout lives in Views/SettingsView.
-- ponytail: not saved between sessions; persist through DataService when there are enough settings to matter.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UI = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FwjelaaUI")
local Controller = require(UI:WaitForChild("FwjelaaUIController"))
local SettingsView = require(script.Parent.Parent.Parent:WaitForChild("Views"):WaitForChild("Menus"):WaitForChild("SettingsView"))

local SettingsController = {}

local Started = false

function SettingsController.Start()
	if Started then
		return
	end
	Started = true
	local window = SettingsView.build("Settings", {
		{
			Label = "Reduced Motion",
			Description = "Calmer menu and button animations",
			Icon = "motion",
			Value = false,
			OnChanged = function(on: boolean)
				Controller.setReducedMotion(if on then true else nil)
			end,
		},
		{
			Label = "Smaller GUI",
			Description = "Draw menus smaller",
			Icon = "scale",
			Value = false,
			OnChanged = function(on: boolean)
				Controller.setPlayerScale(if on then Controller.SMALL_PLAYER_SCALE else Controller.DEFAULT_PLAYER_SCALE)
			end,
		},
	})
	Controller.register(window)
end

return SettingsController

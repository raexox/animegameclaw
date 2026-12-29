--!strict
-- Settings logic: client-side preferences. Layout lives in Views/SettingsView.
-- ponytail: not saved between sessions; persist through DataService when there are enough settings to matter.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UI = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FwjelaaUI")
local Controller = require(UI:WaitForChild("FwjelaaUIController"))
local SettingsView = require(script.Parent.Parent.Parent:WaitForChild("Views"):WaitForChild("Menus"):WaitForChild("SettingsView"))

local SettingsController = {}

local Started = false
local C = require(UI:WaitForChild("FwjelaaUIComponents"))
local stackToggle: C.Toggle? = nil
local stackChangePending = false
local BackpackController = require(script.Parent.Parent:WaitForChild("BackpackController"))

function SettingsController.UpdateState(data: { [string]: any })
	if stackToggle then stackToggle.set(data.StackItems ~= false, true) end
end

function SettingsController.Start()
	if Started then
		return
	end
	Started = true
	local window, toggles = SettingsView.build("Settings", {
		{
			Label = "Stack Items",
			Description = "Combine identical crates and display cases",
			Icon = "inventory",
			Value = true,
			OnChanged = function(on: boolean)
				if stackChangePending then
					if stackToggle then stackToggle.set(not on, true) end
					return
				end
				stackChangePending = true
				local ok = BackpackController.SetStacking(on)
				if not ok and stackToggle then stackToggle.set(not on, true) end
				stackChangePending = false
			end,
		},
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
	stackToggle = toggles["Stack Items"]
	Controller.register(window)
end

return SettingsController

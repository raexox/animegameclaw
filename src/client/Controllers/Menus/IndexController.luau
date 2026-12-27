--!strict
-- Index logic: every roster and the figures in it, found ones revealed. Each first find pays
-- GameConfig.IndexDiscoverTokens (granted by ClawService). Layout lives in Views/IndexView.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local FigureConfig = Shared.FigureConfig
local GameConfig = Shared.GameConfig
local MachineConfig = Shared.MachineConfig
local UI = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FwjelaaUI")
local Controller = require(UI:WaitForChild("FwjelaaUIController"))
local IndexView = require(script.Parent.Parent.Parent:WaitForChild("Views"):WaitForChild("Menus"):WaitForChild("IndexView"))

local IndexController = {}

local WINDOW = "Index"
local View: IndexView.Refs? = nil
local LatestData: { [string]: any }? = nil

function IndexController.Refresh()
	local view, data = View, LatestData
	if not view or not data then
		return
	end
	for _, child in view.Rosters:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local discovered = if type(data.DiscoveredFigures) == "table" then data.DiscoveredFigures else {}
	local foundAll, totalAll = 0, 0
	for i, grp in MachineConfig.GetRosterGroups() do
		local roster = FigureConfig.GetRoster(grp.PoolId, grp.SubRosterId)
		local found = 0
		for _, fig in roster do
			if discovered[fig.Id] then
				found += 1
			end
		end
		foundAll += found
		totalAll += #roster
		local grid = IndexView.roster(view.Rosters, i, ("%s  %d/%d"):format(grp.Name, found, #roster))
		for j, fig in roster do
			IndexView.tile(grid, j, fig, discovered[fig.Id] == true)
		end
	end
	view.Summary.Text = ("%d / %d figures found"):format(foundAll, totalAll)
end

local function countFound(data: { [string]: any }): number
	local n = 0
	for _ in (if type(data.DiscoveredFigures) == "table" then data.DiscoveredFigures else {}) do
		n += 1
	end
	return n
end

-- State arrives every second (income); only rebuild when a new figure was found
function IndexController.UpdateState(data: { [string]: any })
	local changed = LatestData == nil or countFound(LatestData) ~= countFound(data)
	LatestData = data
	if changed and Controller.isOpen(WINDOW) then
		IndexController.Refresh()
	end
end

function IndexController.Start()
	if View then
		return
	end
	local view =
		IndexView.build(WINDOW, ("Every new figure you find pays %d Tokens!"):format(GameConfig.IndexDiscoverTokens))
	View = view
	Controller.register(view.Window)
	Controller.onChanged(function(name: string, isOpen: boolean)
		if name == WINDOW and isOpen then
			IndexController.Refresh()
		end
	end)
end

return IndexController

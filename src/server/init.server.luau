--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local Remotes = Shared.Remotes

local Services = script:WaitForChild("Services")
local ArtKit = require(script:WaitForChild("World"):WaitForChild("ArtKit"))
local RemoteService = require(Services:WaitForChild("RemoteService"))
local DataService = require(Services:WaitForChild("DataService"))
local PlotService = require(Services:WaitForChild("PlotService"))
local ClawService = require(Services:WaitForChild("ClawService"))
local ShowroomService = require(Services:WaitForChild("ShowroomService"))
local MonetizationService = require(Services:WaitForChild("MonetizationService"))
local LeaderboardService = require(Services:WaitForChild("LeaderboardService"))

local function syncLeaderstats(player: Player, data: DataService.PlayerData)
	local leaderstats = player:FindFirstChild("leaderstats")
	if not leaderstats then
		local folder = Instance.new("Folder")
		folder.Name = "leaderstats"
		folder.Parent = player
		leaderstats = folder
	end

	local cash = leaderstats:FindFirstChild("Cash") :: IntValue?
	if not cash then
		local v = Instance.new("IntValue")
		v.Name = "Cash"
		v.Parent = leaderstats
		cash = v
	end
	cash.Value = math.floor(data.Cash)

	local tokens = leaderstats:FindFirstChild("Tokens") :: IntValue?
	if not tokens then
		local v = Instance.new("IntValue")
		v.Name = "Tokens"
		v.Parent = leaderstats
		tokens = v
	end
	tokens.Value = math.floor(data.Tokens)
end

local function bootstrap()
	-- 1. Create remotes first so clients never infinite-yield
	RemoteService.Start()

	-- 2. Load the Blender art kit by asset id, then build the plaza and 8 plot shells from it
	ArtKit.Load()
	PlotService.Start()
	ClawService.Start()
	ShowroomService.Start()
	MonetizationService.Start()
	LeaderboardService.Start()

	-- 3. Wire profile lifecycle hooks
	DataService.OnProfileLoaded(function(player: Player, data: DataService.PlayerData)
		syncLeaderstats(player, data)
		local plot = PlotService.AssignPlot(player, data)
		if plot then
			ClawService.RespawnBoxes(player)
			RemoteService.FireClient(Remotes.EventNames.PlotAssigned, player, plot.Index)
		end
		RemoteService.FireClient(
			Remotes.EventNames.StateUpdated,
			player,
			data,
			ShowroomService.ComputeIncomePerSec(data)
		)
	end)

	DataService.OnProfileReleasing(function(player: Player)
		PlotService.ReleasePlot(player)
	end)

	-- 4. Phase 1 initial state handshake remote (rate-limited)
	RemoteService.OnFunction(Remotes.FunctionNames.GetInitialState, function(player: Player)
		local data = DataService.GetData(player)
		if not data then
			return {
				Ok = false,
				Error = "Profile not loaded yet.",
			}
		end
		local plot = PlotService.GetPlayerPlot(player)
		return {
			Ok = true,
			Data = data,
			IncomePerSec = ShowroomService.ComputeIncomePerSec(data),
			PlotIndex = if plot then plot.Index else nil,
		}
	end, 1.0, 4)

	-- 5. Start DataService last so all OnProfileLoaded listeners are registered
	DataService.Start()

	print(("[%s] Server MVP (Phases 1-5) ready (v%s)"):format(Shared.GameConfig.GameName, Shared.GameConfig.Version))
end

bootstrap()

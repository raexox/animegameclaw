--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local Remotes = Shared.Remotes
local MachineConfig = Shared.MachineConfig

local Services = script:WaitForChild("Services")
local ArtKit = require(script:WaitForChild("World"):WaitForChild("ArtKit"))
local RemoteService = require(Services:WaitForChild("RemoteService"))
local DataService = require(Services:WaitForChild("DataService"))
local PlotService = require(Services:WaitForChild("PlotService"))
local ClawService = require(Services:WaitForChild("ClawService"))
local ShowroomService = require(Services:WaitForChild("ShowroomService"))
local MonetizationService = require(Services:WaitForChild("MonetizationService"))
local LeaderboardService = require(Services:WaitForChild("LeaderboardService"))
local ProgressionService = require(Services:WaitForChild("ProgressionService"))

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
	ProgressionService.Start()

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

	-- 5. Studio-only Debug Menu handler (never registered on live servers)
	if RunService:IsStudio() then
		RemoteService.OnFunction(
			Remotes.FunctionNames.DebugAction,
			function(player: Player, actionRaw: any, valRaw: any)
				if not RunService:IsStudio() then
					return { Ok = false, Error = "Studio only." }
				end
				if type(actionRaw) ~= "string" then
					return { Ok = false, Error = "Invalid debug action." }
				end
				local data = DataService.GetData(player)
				if not data then
					return { Ok = false, Error = "Profile not loaded." }
				end

				local n = if type(valRaw) == "number" and valRaw == valRaw then math.floor(valRaw) else 0
				local msg = "Applied."

				if actionRaw == "SetCash" then
					data.Cash = math.max(0, n)
					msg = ("Cash set to %d"):format(data.Cash)
				elseif actionRaw == "SetCashAdd" then
					data.Cash = math.max(0, data.Cash + n)
					msg = ("Cash is now %d"):format(data.Cash)
				elseif actionRaw == "SetBank" then
					data.BankCash = math.max(0, n)
					msg = ("Bank set to %d"):format(data.BankCash)
				elseif actionRaw == "SetBankAdd" then
					data.BankCash = math.max(0, data.BankCash + n)
					msg = ("Bank is now %d"):format(data.BankCash)
				elseif actionRaw == "SetTokens" then
					data.Tokens = math.max(0, n)
					msg = ("Tokens set to %d"):format(data.Tokens)
				elseif actionRaw == "SetTokensAdd" then
					data.Tokens = math.max(0, data.Tokens + n)
					msg = ("Tokens is now %d"):format(data.Tokens)
				elseif actionRaw == "SetTries" then
					data.CurrentMachine.TriesRemaining = math.max(0, n)
					msg = ("Tries set to %d"):format(data.CurrentMachine.TriesRemaining)
				elseif actionRaw == "SetTriesAdd" then
					data.CurrentMachine.TriesRemaining = math.max(0, data.CurrentMachine.TriesRemaining + n)
					msg = ("Tries is now %d"):format(data.CurrentMachine.TriesRemaining)
				elseif actionRaw == "RefillBoxes" then
					local tier = MachineConfig.Tiers[data.CurrentMachine.TierId] or MachineConfig.Tiers.Normal
					data.CurrentMachine.BoxesRemaining = tier.BoxCount
					data.CurrentMachine.TriesRemaining = tier.ClawTries
					ClawService.RespawnBoxes(player)
					msg = ("Refilled (%d boxes, %d tries)"):format(tier.BoxCount, tier.ClawTries)
				elseif actionRaw == "ResetTutorial" then
					data.TutorialGrabCompleted = false
					msg = "Tutorial grab reset!"
				elseif actionRaw == "AddFloor" then
					data.FloorsUnlocked = math.max(1, (data.FloorsUnlocked or 1) + 1)
					msg = ("Floors unlocked: %d"):format(data.FloorsUnlocked)
				elseif actionRaw == "UnlockElevator" then
					data.ElevatorUnlocked = true
					msg = "Elevator unlocked!"
				elseif actionRaw == "ResetData" then
					local fresh = DataService.ResetProfile(player)
					if not fresh then
						return { Ok = false, Error = "Failed to reset profile." }
					end
					data = fresh
					local plot = PlotService.GetPlayerPlot(player)
					if plot then
						PlotService.ReleasePlot(player)
						PlotService.AssignPlot(player, data)
						ClawService.RespawnBoxes(player)
					end
					msg = "All player data reset!"
				else
					return { Ok = false, Error = "Unknown debug action: " .. actionRaw }
				end

				local plot = PlotService.GetPlayerPlot(player)
				if plot then
					PlotService.UpdateAtmDisplay(plot, data.BankCash)
				end
				DataService.MarkDirty(player)
				syncLeaderstats(player, data)
				RemoteService.FireClient(
					Remotes.EventNames.StateUpdated,
					player,
					data,
					ShowroomService.ComputeIncomePerSec(data)
				)
				return { Ok = true, Message = msg }
			end,
			1.0,
			20
		)
	end

	-- 6. Start DataService last so all OnProfileLoaded listeners are registered
	DataService.Start()

	print(("[%s] Server MVP (Phases 1-5) ready (v%s)"):format(Shared.GameConfig.GameName, Shared.GameConfig.Version))
end

bootstrap()

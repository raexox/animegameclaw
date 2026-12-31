--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local Remotes = Shared.Remotes
local GameConfig = Shared.GameConfig
local MachineConfig = Shared.MachineConfig

local Services = script:WaitForChild("Services")
local ArtKit = require(script:WaitForChild("World"):WaitForChild("ArtKit"))
local RemoteService = require(Services:WaitForChild("RemoteService"))
local DataService = require(Services:WaitForChild("DataService"))
local PlotService = require(Services:WaitForChild("PlotService"))
local ClawService = require(Services:WaitForChild("ClawService"))
local ShowroomService = require(Services:WaitForChild("ShowroomService"))
local BoxToolService = require(Services:WaitForChild("BoxToolService"))
local MonetizationService = require(Services:WaitForChild("MonetizationService"))
local ShopService = require(Services:WaitForChild("ShopService"))
local LeaderboardService = require(Services:WaitForChild("LeaderboardService"))
local ProgressionService = require(Services:WaitForChild("ProgressionService"))

local function bootstrap()
	-- 1. Create remotes first so clients never infinite-yield
	RemoteService.Start()

	-- 2. Art kit and map are saved in the place; players get a plot as they join, before their data loads
	ArtKit.Load()
	PlotService.Start()
	ClawService.Start()
	ShowroomService.Start()
	BoxToolService.Start()
	MonetizationService.Start()
	ShopService.Start()
	LeaderboardService.Start()
	ProgressionService.Start()

	-- 3. Fill the player's plot in as soon as their data has loaded
	DataService.OnProfileLoaded(function(player: Player, data: DataService.PlayerData)
		local plot = PlotService.GetPlayerPlot(player)
		if plot then
			local machine = data.CurrentMachine
			PlotService.UpdateMachineShell(plot, machine.PoolId, machine.SubRosterId, machine.VariantId)
			ClawService.RespawnBoxes(player)
			RemoteService.FireClient(Remotes.EventNames.PlotAssigned, player, plot.Index)
		end
		ShowroomService.PushState(player, data)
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

				if actionRaw == "ForceVariant" then
					return ClawService.DebugForceVariant(player, data, valRaw)
				elseif actionRaw == "SetCash" then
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
					local variant = MachineConfig.Variants[data.CurrentMachine.VariantId] or MachineConfig.Variants.Normal
					data.CurrentMachine.BoxesRemaining = variant.BoxCount
					data.CurrentMachine.BoxVariants = nil
					data.CurrentMachine.BoxPoses = nil
					local baseTries = MachineConfig.GetBaseTries(data.CurrentMachine.VariantId)
					data.CurrentMachine.TriesRemaining = baseTries
					data.CurrentMachine.MaxTries = baseTries
					ClawService.RespawnBoxes(player)
					msg = ("Refilled (%d boxes, %d tries)"):format(variant.BoxCount, baseTries)
				elseif actionRaw == "ResetTutorial" then
					data.TutorialGrabCompleted = false
					msg = "Tutorial grab reset!"
				elseif actionRaw == "AddFloor" or actionRaw == "AddPad" then
					local def = GameConfig.GetUpgrade("ExpandBase") :: GameConfig.UpgradeDef
					local add = if actionRaw == "AddPad" then 1 else GameConfig.CasesPerFloor
					data.Upgrades.ExpandBase =
						math.min(def.MaxLevel, GameConfig.GetUpgradeLevel(data, "ExpandBase") + add)
					msg = ("%d pads on %d floors"):format(GameConfig.GetPadCount(data), GameConfig.GetFloorCount(data))
				elseif actionRaw == "ResetData" then
					local fresh = DataService.ResetProfile(player)
					if not fresh then
						return { Ok = false, Error = "Failed to reset profile." }
					end
					data = fresh
					local plot = PlotService.GetPlayerPlot(player)
					if plot then
						local machine = data.CurrentMachine
						PlotService.UpdateMachineShell(plot, machine.PoolId, machine.SubRosterId, machine.VariantId)
						ClawService.RespawnBoxes(player)
					end
					msg = "All player data reset!"
				else
					return { Ok = false, Error = "Unknown debug action: " .. actionRaw }
				end

				ShowroomService.PushState(player, data)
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

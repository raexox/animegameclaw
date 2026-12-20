--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local FigureConfig = Shared.FigureConfig
local Format = Shared.Format
local GameConfig = Shared.GameConfig
local Remotes = Shared.Remotes

local Services = script.Parent
local DataService = require(Services:WaitForChild("DataService"))
local PlotService = require(Services:WaitForChild("PlotService"))
local RemoteService = require(Services:WaitForChild("RemoteService"))

local ShowroomService = {}

local Started = false

local function ensureFloorTables(data: DataService.PlayerData, floorKey: string)
	if not data.BuiltCases[floorKey] then
		data.BuiltCases[floorKey] = {}
	end
	if not data.PlacedFigures[floorKey] then
		data.PlacedFigures[floorKey] = {}
	end
	if not data.CaseLevels[floorKey] then
		data.CaseLevels[floorKey] = {}
	end
end

local function syncLeaderstats(player: Player, data: DataService.PlayerData)
	local leaderstats = player:FindFirstChild("leaderstats")
	if not leaderstats then
		return
	end
	local cash = leaderstats:FindFirstChild("Cash") :: IntValue?
	if cash then
		cash.Value = math.floor(data.Cash)
	end
	local tokens = leaderstats:FindFirstChild("Tokens") :: IntValue?
	if tokens then
		tokens.Value = math.floor(data.Tokens)
	end
end

function ShowroomService.ComputeIncomePerSec(data: DataService.PlayerData): number
	local total = 0
	for floorKey, floorPlaced in data.PlacedFigures do
		local floorLevels = data.CaseLevels[floorKey] or {}
		for caseKey, instanceId in floorPlaced do
			local item = data.Inventory[instanceId]
			if item then
				local fig = FigureConfig.GetById(item.FigureId)
				if fig then
					local level = math.max(1, floorLevels[caseKey] or 1)
					local mult = GameConfig.GetCaseLevelIncomeMultiplier(level)
					total += fig.BaseIncomePerSec * mult
				end
			end
		end
	end
	return math.floor(total * GameConfig.GetIncomeMultiplier(data) + 0.5)
end

function ShowroomService.PushState(player: Player, data: DataService.PlayerData)
	DataService.MarkDirty(player)
	syncLeaderstats(player, data)
	local income = ShowroomService.ComputeIncomePerSec(data)
	RemoteService.FireClient(Remotes.EventNames.StateUpdated, player, data, income)
end

function ShowroomService.RebuildPlot(player: Player, data: DataService.PlayerData)
	local plot = PlotService.GetPlayerPlot(player)
	if not plot then
		return
	end
	PlotService.RebuildShowroom(
		plot,
		data.BuiltCases,
		data.FloorsUnlocked,
		data.PlacedFigures,
		data.CaseLevels,
		data.Inventory,
		data.ElevatorUnlocked,
		player.UserId,
		GameConfig.GetCasesPerFloor(data)
	)
end

local pushState = ShowroomService.PushState
local rebuildPlotShowroom = ShowroomService.RebuildPlot

local function countBuiltCasesOnFloor(data: DataService.PlayerData, floorNumber: number): number
	local floorBuilt = data.BuiltCases[tostring(floorNumber)]
	if not floorBuilt then
		return 0
	end
	local count = 0
	for caseIdx = 1, GameConfig.GetCasesPerFloor(data) do
		if floorBuilt[tostring(caseIdx)] == true then
			count += 1
		end
	end
	return count
end

local function handleBuyDisplayCase(player: Player, floorRaw: any, caseRaw: any)
	local data = DataService.GetData(player)
	if not data then
		return { Ok = false, Error = "Data not loaded." }
	end
	if not Remotes.isPositiveInt(floorRaw, data.FloorsUnlocked) then
		return { Ok = false, Error = "Invalid floor number." }
	end
	if not Remotes.isPositiveInt(caseRaw, GameConfig.GetCasesPerFloor(data)) then
		return { Ok = false, Error = "Invalid display case slot." }
	end

	local floorNum = floorRaw :: number
	local caseIdx = caseRaw :: number
	local floorKey = tostring(floorNum)
	local caseKey = tostring(caseIdx)
	ensureFloorTables(data, floorKey)

	if data.BuiltCases[floorKey][caseKey] then
		return { Ok = false, Error = "This display case is already built." }
	end

	local cost = GameConfig.GetDisplayCaseBuildCost(floorNum, caseIdx)
	if data.Cash < cost then
		return {
			Ok = false,
			Error = ("Need %s to build this case!"):format(Format.Cash(cost)),
		}
	end

	data.Cash -= cost
	data.BuiltCases[floorKey][caseKey] = true
	data.CaseLevels[floorKey][caseKey] = 1

	rebuildPlotShowroom(player, data)
	pushState(player, data)

	return {
		Ok = true,
		Message = ("Built Display Case #%d (Floor %d)!"):format(caseIdx, floorNum),
	}
end

local function handlePlaceFigure(player: Player, floorRaw: any, caseRaw: any, instanceIdRaw: any)
	local data = DataService.GetData(player)
	if not data then
		return { Ok = false, Error = "Data not loaded." }
	end
	if not Remotes.isPositiveInt(floorRaw, data.FloorsUnlocked) then
		return { Ok = false, Error = "Invalid floor number." }
	end
	if not Remotes.isPositiveInt(caseRaw, GameConfig.GetCasesPerFloor(data)) then
		return { Ok = false, Error = "Invalid display case slot." }
	end
	if not Remotes.isNonEmptyString(instanceIdRaw, 64) then
		return { Ok = false, Error = "Invalid figure ID." }
	end

	local floorNum = floorRaw :: number
	local caseIdx = caseRaw :: number
	local instanceId = instanceIdRaw :: string
	local floorKey = tostring(floorNum)
	local caseKey = tostring(caseIdx)
	ensureFloorTables(data, floorKey)

	if not data.BuiltCases[floorKey][caseKey] then
		return { Ok = false, Error = "Build this display case first!" }
	end

	local item = data.Inventory[instanceId]
	if not item then
		return { Ok = false, Error = "You don't own this figure." }
	end

	-- Remove from any other case if currently placed elsewhere
	for fKey, floorPlaced in data.PlacedFigures do
		for cKey, placedId in floorPlaced do
			if placedId == instanceId then
				floorPlaced[cKey] = nil
				if fKey == floorKey and cKey == caseKey then
					break
				end
			end
		end
	end

	data.PlacedFigures[floorKey][caseKey] = instanceId
	local fig = FigureConfig.GetById(item.FigureId)

	rebuildPlotShowroom(player, data)
	pushState(player, data)

	return {
		Ok = true,
		Message = if fig then ("Placed %s in Case #%d!"):format(fig.DisplayName, caseIdx) else "Figure placed!",
	}
end

local function handleRemoveFigure(player: Player, floorRaw: any, caseRaw: any)
	local data = DataService.GetData(player)
	if not data then
		return { Ok = false, Error = "Data not loaded." }
	end
	if not Remotes.isPositiveInt(floorRaw, data.FloorsUnlocked) then
		return { Ok = false, Error = "Invalid floor number." }
	end
	if not Remotes.isPositiveInt(caseRaw, GameConfig.GetCasesPerFloor(data)) then
		return { Ok = false, Error = "Invalid display case slot." }
	end

	local floorKey = tostring(floorRaw :: number)
	local caseKey = tostring(caseRaw :: number)
	ensureFloorTables(data, floorKey)

	if not data.PlacedFigures[floorKey][caseKey] then
		return { Ok = false, Error = "This display case is already empty." }
	end

	data.PlacedFigures[floorKey][caseKey] = nil
	rebuildPlotShowroom(player, data)
	pushState(player, data)

	return {
		Ok = true,
		Message = "Returned figure to inventory.",
	}
end

local function handleUpgradeDisplayCase(player: Player, floorRaw: any, caseRaw: any)
	local data = DataService.GetData(player)
	if not data then
		return { Ok = false, Error = "Data not loaded." }
	end
	if not Remotes.isPositiveInt(floorRaw, data.FloorsUnlocked) then
		return { Ok = false, Error = "Invalid floor number." }
	end
	if not Remotes.isPositiveInt(caseRaw, GameConfig.GetCasesPerFloor(data)) then
		return { Ok = false, Error = "Invalid display case slot." }
	end

	local floorNum = floorRaw :: number
	local caseIdx = caseRaw :: number
	local floorKey = tostring(floorNum)
	local caseKey = tostring(caseIdx)
	ensureFloorTables(data, floorKey)

	if not data.BuiltCases[floorKey][caseKey] then
		return { Ok = false, Error = "Build this display case first!" }
	end

	local currentLevel = math.max(1, data.CaseLevels[floorKey][caseKey] or 1)
	if currentLevel >= GameConfig.MaxCaseLevel then
		return { Ok = false, Error = "This display case is already MAX level!" }
	end

	local cost = GameConfig.GetDisplayCaseUpgradeCost(floorNum, caseIdx, currentLevel)
	if data.Cash < cost then
		return {
			Ok = false,
			Error = ("Need %s to upgrade!"):format(Format.Cash(cost)),
		}
	end

	data.Cash -= cost
	data.CaseLevels[floorKey][caseKey] = currentLevel + 1

	rebuildPlotShowroom(player, data)
	pushState(player, data)

	return {
		Ok = true,
		NewLevel = currentLevel + 1,
		Message = ("Upgraded Case #%d to Lv.%d!"):format(caseIdx, currentLevel + 1),
	}
end

local function handleBuyFloor(player: Player)
	local data = DataService.GetData(player)
	if not data then
		return { Ok = false, Error = "Data not loaded." }
	end

	local topFloor = data.FloorsUnlocked
	if countBuiltCasesOnFloor(data, topFloor) < GameConfig.GetCasesPerFloor(data) then
		return {
			Ok = false,
			Error = ("Build all %d cases on Floor %d first!"):format(GameConfig.GetCasesPerFloor(data), topFloor),
		}
	end

	local cost = GameConfig.GetFloorCost(topFloor)
	if data.Cash < cost then
		return {
			Ok = false,
			Error = ("Need %s for Floor %d!"):format(Format.Cash(cost), topFloor + 1),
		}
	end

	data.Cash -= cost
	data.FloorsUnlocked = topFloor + 1
	ensureFloorTables(data, tostring(data.FloorsUnlocked))

	rebuildPlotShowroom(player, data)
	pushState(player, data)

	return {
		Ok = true,
		NewFloor = data.FloorsUnlocked,
		Message = ("Unlocked Floor %d! Climb the ladder!"):format(data.FloorsUnlocked),
	}
end

local function handleBuyElevator(player: Player)
	local data = DataService.GetData(player)
	if not data then
		return { Ok = false, Error = "Data not loaded." }
	end
	if data.ElevatorUnlocked then
		return { Ok = false, Error = "Elevator is already unlocked!" }
	end

	local cost = GameConfig.ElevatorUnlockCost
	if data.Cash < cost then
		return {
			Ok = false,
			Error = ("Need %s to unlock the Elevator!"):format(Format.Cash(cost)),
		}
	end

	data.Cash -= cost
	data.ElevatorUnlocked = true

	rebuildPlotShowroom(player, data)
	pushState(player, data)

	return {
		Ok = true,
		Message = "Elevator unlocked! Instant travel to any floor!",
	}
end

local function handleUseElevator(player: Player, targetFloorRaw: any)
	local data = DataService.GetData(player)
	local plot = PlotService.GetPlayerPlot(player)
	if not data or not plot then
		return { Ok = false, Error = "Plot not ready." }
	end
	if not data.ElevatorUnlocked then
		return { Ok = false, Error = "Unlock the Elevator first!" }
	end
	if not Remotes.isPositiveInt(targetFloorRaw, data.FloorsUnlocked) then
		return { Ok = false, Error = "Floor not unlocked." }
	end

	local targetFloor = targetFloorRaw :: number
	local char = player.Character
	if not char then
		return { Ok = false, Error = "Character not found." }
	end

	local floorY = (targetFloor - 1) * GameConfig.FloorHeight
	local landingCF = plot.Origin * CFrame.new(13.5, 4.5 + floorY, 19.5)
	char:PivotTo(landingCF)

	return {
		Ok = true,
		Floor = targetFloor,
	}
end

local function handleWithdrawBank(player: Player)
	local data = DataService.GetData(player)
	local plot = PlotService.GetPlayerPlot(player)
	if not data or not plot then
		return { Ok = false, Error = "Plot not ready." }
	end

	local amount = math.floor(data.BankCash or 0)
	if amount <= 0 then
		return { Ok = false, Error = "No cash waiting in your ATM yet!" }
	end

	data.BankCash -= amount
	data.Cash += amount
	data.TotalCashEarned += amount

	PlotService.UpdateAtmDisplay(plot, data.BankCash)
	pushState(player, data)

	return {
		Ok = true,
		Withdrawn = amount,
		Message = ("Withdrew %s from your ATM!"):format(Format.Cash(amount)),
	}
end

function ShowroomService.Start()
	if Started then
		return
	end
	Started = true

	RemoteService.OnFunction(Remotes.FunctionNames.BuyDisplayCase, handleBuyDisplayCase, 0.5, 6)
	RemoteService.OnFunction(Remotes.FunctionNames.PlaceFigure, handlePlaceFigure, 0.5, 6)
	RemoteService.OnFunction(Remotes.FunctionNames.RemoveFigure, handleRemoveFigure, 0.5, 6)
	RemoteService.OnFunction(Remotes.FunctionNames.UpgradeDisplayCase, handleUpgradeDisplayCase, 0.5, 6)
	RemoteService.OnFunction(Remotes.FunctionNames.BuyFloor, handleBuyFloor, 1.0, 3)
	RemoteService.OnFunction(Remotes.FunctionNames.BuyElevator, handleBuyElevator, 1.0, 3)
	RemoteService.OnFunction(Remotes.FunctionNames.UseElevator, handleUseElevator, 0.5, 5)
	RemoteService.OnFunction(Remotes.FunctionNames.WithdrawBank, handleWithdrawBank, 0.5, 5)

	-- Auto-deposit passive Cash/sec into the player's Plot ATM Bank Account
	task.spawn(function()
		while true do
			task.wait(1.0)
			for _, player in Players:GetPlayers() do
				local data = DataService.GetData(player)
				if data then
					local income = ShowroomService.ComputeIncomePerSec(data)
					if income > 0 then
						data.BankCash = (data.BankCash or 0) + income
						local plot = PlotService.GetPlayerPlot(player)
						if plot then
							PlotService.UpdateAtmDisplay(plot, data.BankCash)
						end
						DataService.MarkDirty(player)
						RemoteService.FireClient(Remotes.EventNames.StateUpdated, player, data, income)
					end
				end
			end
		end
	end)
end

return ShowroomService

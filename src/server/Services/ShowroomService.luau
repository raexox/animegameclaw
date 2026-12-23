--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local BoxRevealConfig = Shared.BoxRevealConfig
local FigureConfig = Shared.FigureConfig
local Format = Shared.Format
local GameConfig = Shared.GameConfig
local MachineConfig = Shared.MachineConfig
local Remotes = Shared.Remotes

local Services = script.Parent
local DataService = require(Services:WaitForChild("DataService"))
local PlotService = require(Services:WaitForChild("PlotService"))
local RemoteService = require(Services:WaitForChild("RemoteService"))

local ShowroomService = {}

local Started = false
local StatePushedCallbacks: { (player: Player, data: DataService.PlayerData) -> () } = {}

function ShowroomService.OnStatePushed(cb: (player: Player, data: DataService.PlayerData) -> ())
	table.insert(StatePushedCallbacks, cb)
end

local function ensureFloorTables(data: DataService.PlayerData, floorKey: string)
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
		leaderstats = Instance.new("Folder")
		leaderstats.Name = "leaderstats"
		for _, name in { "Cash", "Tokens" } do
			local value = Instance.new("IntValue")
			value.Name = name
			value.Parent = leaderstats
		end
		leaderstats.Parent = player
	end
	(leaderstats:FindFirstChild("Cash") :: IntValue).Value = math.floor(data.Cash);
	(leaderstats:FindFirstChild("Tokens") :: IntValue).Value = math.floor(data.Tokens)
end

function ShowroomService.ComputeIncomePerSec(data: DataService.PlayerData): number
	local total = 0
	for floorKey, floorPlaced in data.PlacedFigures do
		local floorLevels = data.CaseLevels[floorKey] or {}
		for caseKey, instanceId in floorPlaced do
			local item = data.Inventory[instanceId]
			if item and item.Unopened ~= true then
				local fig = FigureConfig.GetById(item.FigureId)
				if fig then
					local level = math.max(1, floorLevels[caseKey] or 1)
					local mult = GameConfig.GetCaseLevelIncomeMultiplier(level)
					local tierMult = MachineConfig.GetTierIncomeMultiplier(item.TierId)
					total += fig.BaseIncomePerSec * tierMult * mult
				end
			end
		end
	end
	return math.floor(total * GameConfig.GetIncomeMultiplier(data) + 0.5)
end

-- Call after every change to a player's data: saves it soon, and updates their leaderstats, plot and client.
function ShowroomService.PushState(player: Player, data: DataService.PlayerData)
	DataService.MarkDirty(player)
	syncLeaderstats(player, data)
	local income = ShowroomService.ComputeIncomePerSec(data)
	local plot = PlotService.GetPlayerPlot(player)
	if plot then
		PlotService.Sync(plot, data, income)
	end
	RemoteService.FireClient(Remotes.EventNames.StateUpdated, player, data, income)
	for _, cb in StatePushedCallbacks do
		cb(player, data)
	end
end

local pushState = ShowroomService.PushState

-- A pad the player has opened: floor 1 is complete from the start, ExpandBase opens the rest
local function isOpenPad(data: DataService.PlayerData, floorRaw: any, caseRaw: any): boolean
	return Remotes.isPositiveInt(floorRaw, GameConfig.GetFloorCount(data))
		and Remotes.isPositiveInt(caseRaw, GameConfig.GetPadsOnFloor(data, floorRaw))
end

local function handlePlaceFigure(player: Player, floorRaw: any, caseRaw: any, instanceIdRaw: any)
	local data = DataService.GetData(player)
	if not data then
		return { Ok = false, Error = "Data not loaded." }
	end
	if not isOpenPad(data, floorRaw, caseRaw) then
		return { Ok = false, Error = "Invalid display pad." }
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
	local wasUnopened = item.Unopened == true

	pushState(player, data)

	if wasUnopened and fig then
		local plot = PlotService.GetPlayerPlot(player)
		local timing = BoxRevealConfig.Timing
		local totalWait = timing.OpenDelaySeconds + timing.ShakeDuration + timing.JumpDuration
		if plot then
			RemoteService.FireAllClients(Remotes.EventNames.BoxRevealFx, {
				PlotIndex = plot.Index,
				FloorNumber = floorNum,
				CaseIndex = caseIdx,
				FigureId = fig.Id,
				PoolId = item.PoolId or fig.PoolId,
				SubRosterId = item.SubRosterId or fig.SubRosterId,
				TierId = MachineConfig.NormalizeTierId(item.TierId),
				Level = math.max(1, data.CaseLevels[floorKey][caseKey] or 1),
				OpenDelay = timing.OpenDelaySeconds,
				ShakeDuration = timing.ShakeDuration,
				JumpDuration = timing.JumpDuration,
				CaseRevealDuration = timing.CaseRevealDuration,
			})
		end
		task.delay(totalWait, function()
			if not player.Parent then
				return
			end
			local liveData = DataService.GetData(player)
			if not liveData then
				return
			end
			local liveItem = liveData.Inventory[instanceId]
			if liveItem and liveItem.Unopened == true then
				liveItem.Unopened = nil
				pushState(player, liveData)
			end
		end)
		return {
			Ok = true,
			Message = ("Box placed on Case #%d! Opening soon..."):format(caseIdx),
		}
	end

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
	if not isOpenPad(data, floorRaw, caseRaw) then
		return { Ok = false, Error = "Invalid display pad." }
	end

	local floorKey = tostring(floorRaw :: number)
	local caseKey = tostring(caseRaw :: number)
	ensureFloorTables(data, floorKey)

	if not data.PlacedFigures[floorKey][caseKey] then
		return { Ok = false, Error = "This display case is already empty." }
	end

	data.PlacedFigures[floorKey][caseKey] = nil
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
	if not isOpenPad(data, floorRaw, caseRaw) then
		return { Ok = false, Error = "Invalid display pad." }
	end

	local floorNum = floorRaw :: number
	local caseIdx = caseRaw :: number
	local floorKey = tostring(floorNum)
	local caseKey = tostring(caseIdx)
	ensureFloorTables(data, floorKey)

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

	pushState(player, data)

	return {
		Ok = true,
		NewLevel = currentLevel + 1,
		Message = ("Upgraded Case #%d to Lv.%d!"):format(caseIdx, currentLevel + 1),
	}
end

local function handleUseElevator(player: Player, targetFloorRaw: any)
	local data = DataService.GetData(player)
	local plot = PlotService.GetPlayerPlot(player)
	if not data or not plot then
		return { Ok = false, Error = "Plot not ready." }
	end
	if not Remotes.isPositiveInt(targetFloorRaw, GameConfig.GetFloorCount(data)) then
		return { Ok = false, Error = "Floor not unlocked." }
	end

	local targetFloor = targetFloorRaw :: number
	local char = player.Character
	if not char then
		return { Ok = false, Error = "Character not found." }
	end

	char:PivotTo(PlotService.GetElevatorCFrame(plot, targetFloor))

	return {
		Ok = true,
		Floor = targetFloor,
	}
end

local function handleWithdrawBank(player: Player)
	local data = DataService.GetData(player)
	if not data then
		return { Ok = false, Error = "Data not loaded." }
	end

	local amount = math.floor(data.BankCash or 0)
	if amount <= 0 then
		return { Ok = false, Error = "No cash waiting in your ATM yet!" }
	end

	data.BankCash -= amount
	data.Cash += amount
	data.TotalCashEarned += amount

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

	RemoteService.OnFunction(Remotes.FunctionNames.PlaceFigure, handlePlaceFigure, 0.5, 6)
	RemoteService.OnFunction(Remotes.FunctionNames.RemoveFigure, handleRemoveFigure, 0.5, 6)
	RemoteService.OnFunction(Remotes.FunctionNames.UpgradeDisplayCase, handleUpgradeDisplayCase, 0.5, 6)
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
						pushState(player, data)
					end
				end
			end
		end
	end)
end

return ShowroomService

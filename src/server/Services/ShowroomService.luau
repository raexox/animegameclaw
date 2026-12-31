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
	for _, floorPlaced in data.PlacedFigures do
		for _, instanceId in floorPlaced do
			local item = data.Inventory[instanceId]
			if item and item.FigureId and item.Unopened ~= true then
				local fig = FigureConfig.GetById(item.FigureId)
				if fig then
					local level = item.Level or 1
					local variantMult = MachineConfig.GetVariantIncomeMultiplier(item.VariantId)
					total += GameConfig.GetFigureBaseIncome(fig.BaseIncomePerSec, variantMult, level)
				end
			end
		end
	end
	return math.floor(total * GameConfig.GetIncomeMultiplier(data) + 0.5)
end

-- Call after every change to a player's data: saves it soon, and updates their leaderstats, plot and client.
function ShowroomService.PushState(player: Player, data: DataService.PlayerData)
	-- A paid figure can arrive after the last backpack slot was filled.
	while #data.PendingPurchases > 0 and GameConfig.GetCarriedItemCount(data) < GameConfig.InventoryLimit do
		local item = table.remove(data.PendingPurchases, 1) :: DataService.InventoryItem
		data.Inventory[item.InstanceId] = item
	end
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

local function canReachPad(player: Player, floorNumber: number, caseIndex: number): boolean
	local plot = PlotService.GetPlayerPlot(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not plot or plot.Owner ~= player or not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
		return false
	end
	local floor = plot.Floors[floorNumber]
	local pad = floor and floor.Pads[caseIndex]
	local prompt = pad and pad.Prompt
	local screen = prompt and prompt.Parent
	return prompt ~= nil and screen ~= nil and screen:IsA("BasePart")
		and (root.Position - screen.Position).Magnitude <= prompt.MaxActivationDistance
end

-- Sort once at full precision. A crate in the middle of its reveal keeps its pad.
local function handleEquipBest(player: Player)
	local data = DataService.GetData(player)
	local plot = PlotService.GetPlayerPlot(player)
	if not data or not plot or plot.Owner ~= player then
		return { Ok = false, Error = "Your plot is not ready yet." }
	end
	local ranked: { { id: string, rate: number } } = {}
	for id, item in data.Inventory do
		if item.Unopened or not item.FigureId then continue end
		local fig = FigureConfig.GetById(item.FigureId)
		if fig then
			local rate = GameConfig.GetBoostedFigureIncome(
				fig.BaseIncomePerSec, MachineConfig.GetVariantIncomeMultiplier(item.VariantId), item.Level or 1, data
			)
			table.insert(ranked, { id = id, rate = rate })
		end
	end
	table.sort(ranked, function(a, b)
		if a.rate == b.rate then return a.id < b.id end
		return a.rate > b.rate
	end)
	local nextIndex = 1
	local changed = false
	for floorNumber = 1, GameConfig.GetFloorCount(data) do
		local floorKey = tostring(floorNumber)
		ensureFloorTables(data, floorKey)
		local placed = data.PlacedFigures[floorKey]
		for slot = 1, GameConfig.GetPadsOnFloor(data, floorNumber) do
			local key = tostring(slot)
			local current = data.Inventory[placed[key] or ""]
			if current and current.Unopened then continue end
			local best = ranked[nextIndex]
			local id = if best then best.id else nil
			if placed[key] ~= id then
				placed[key] = id
				changed = true
			end
			if best then nextIndex += 1 end
		end
	end
	if changed then pushState(player, data) end
	return { Ok = true, Placed = nextIndex - 1 }
end

local crateRandom = Random.new()

local function startOpening(item: DataService.InventoryItem): FigureConfig.FigureDefinition?
	-- Honor the result on older crates and never roll twice on a reconnect.
	if item.FigureId then
		return FigureConfig.GetById(item.FigureId)
	end
	local crate = Shared.CrateConfig.Get(item)
	if not crate then
		return nil
	end
	local odds = FigureConfig.GetOddsTable(crate.PoolId, crate.SubRosterId, crate.VariantId)
	local pick = crateRandom:NextNumber()
	for i, entry in odds do
		pick -= entry.Chance
		if pick <= 0 or i == #odds then
			item.FigureId = entry.Figure.Id
			return entry.Figure
		end
	end
	return nil
end

local function finishOpening(data: DataService.PlayerData, item: DataService.InventoryItem)
	local id = item.FigureId
	if not item.Unopened or not id then
		return
	end
	item.Unopened = nil
	item.Level = item.Level or 1
	if not data.DiscoveredFigures[id] then
		data.DiscoveredFigures[id] = true
		data.Tokens += GameConfig.IndexDiscoverTokens
	end
end

local function scheduleOpening(player: Player, item: DataService.InventoryItem)
	local timing = BoxRevealConfig.Timing
	task.delay(timing.OpenDelaySeconds + timing.ShakeDuration + timing.JumpDuration, function()
		local data = DataService.GetData(player)
		if data and data.Inventory[item.InstanceId] == item and item.Unopened then
			finishOpening(data, item)
			pushState(player, data)
		end
	end)
end

local function handlePlaceFigure(player: Player, floorRaw: any, caseRaw: any, instanceIdRaw: any, expectedId: any)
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
	if not canReachPad(player, floorNum, caseIdx) then
		return { Ok = false, Error = "Move closer to your display." }
	end
	local instanceId = instanceIdRaw :: string
	local floorKey = tostring(floorNum)
	local caseKey = tostring(caseIdx)
	ensureFloorTables(data, floorKey)

	local item = data.Inventory[instanceId]
	if not item then
		return { Ok = false, Error = "You don't own this figure." }
	end

	if data.PlacedFigures[floorKey][caseKey] ~= expectedId then
		return { Ok = false, Error = "The item on this pad changed." }
	end
	local occupying = data.Inventory[data.PlacedFigures[floorKey][caseKey] or ""]
	if occupying and occupying.Unopened then
		return { Ok = false, Error = "This crate is still opening." }
	end
	for _, floor in data.PlacedFigures do
		for _, id in floor do
			if id == instanceId then
				return { Ok = false, Error = "That item is already on display." }
			end
		end
	end
	local fig = if item.Unopened then startOpening(item) else FigureConfig.GetById(item.FigureId or "")
	if not fig then
		return { Ok = false, Error = "Unknown crate or figure." }
	end

	data.PlacedFigures[floorKey][caseKey] = instanceId

	pushState(player, data)

	if item.Unopened then
		local plot = PlotService.GetPlayerPlot(player)
		local timing = BoxRevealConfig.Timing
		if plot then
			RemoteService.FireAllClients(Remotes.EventNames.BoxRevealFx, {
				PlotIndex = plot.Index,
				FloorNumber = floorNum,
				CaseIndex = caseIdx,
				FigureId = fig.Id,
				PoolId = item.PoolId or fig.PoolId,
				SubRosterId = item.SubRosterId or fig.SubRosterId,
				VariantId = MachineConfig.NormalizeVariantId(item.VariantId),
				Level = item.Level or 1,
				OpenDelay = timing.OpenDelaySeconds,
				ShakeDuration = timing.ShakeDuration,
				JumpDuration = timing.JumpDuration,
				CaseRevealDuration = timing.CaseRevealDuration,
			})
		end
		scheduleOpening(player, item)
		return {
			Ok = true,
			Message = ("Crate placed on Case #%d! Opening soon..."):format(caseIdx),
		}
	end

	return {
		Ok = true,
		Message = ("Placed %s in Case #%d!"):format(fig.DisplayName, caseIdx),
	}
end

local function waitingCrates(data: DataService.PlayerData): { DataService.InventoryItem }
	local waiting = {}
	for floor = 1, GameConfig.GetFloorCount(data) do
		local placed = data.PlacedFigures[tostring(floor)]
		if placed then
			for slot = 1, GameConfig.GetPadsOnFloor(data, floor) do
				local id = placed[tostring(slot)]
				local item = id and data.Inventory[id]
				if item and item.Unopened and item.FigureId then
					table.insert(waiting, item)
				end
			end
		end
	end
	return waiting
end

-- Batch with the rest of a shop reward. Existing delayed reveals check Unopened.
function ShowroomService.FinishWaitingCrates(data: DataService.PlayerData)
	for _, item in waitingCrates(data) do
		finishOpening(data, item)
	end
end

local function handleSkipAll(player: Player)
	local data = DataService.GetData(player)
	local plot = PlotService.GetPlayerPlot(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if
		not data
		or not plot
		or plot.Owner ~= player
		or not root
		or not root:IsA("BasePart")
		or not humanoid
		or humanoid.Health <= 0
	then
		return { Ok = false, Error = "Visit your own plot to skip crates." }
	end
	local prompt = plot.Prompts.SkipAll
	local screen = prompt.Parent
	if
		not prompt.Enabled
		or not screen
		or not screen:IsA("BasePart")
		or (root.Position - screen.Position).Magnitude > prompt.MaxActivationDistance
	then
		return { Ok = false, Error = "Move closer to your Skip All button." }
	end

	local waiting = waitingCrates(data)
	if #waiting == 0 then
		return { Ok = false, Error = "No crates are waiting on your displays." }
	end
	local cost = GameConfig.SkipAllTokenCost
	if data.Tokens < cost then
		return { Ok = false, Error = "Not enough tokens to skip crates." }
	end
	data.Tokens -= cost
	data.PaidTokens = math.max(0, data.PaidTokens - cost)
	for _, item in waiting do
		finishOpening(data, item)
	end
	pushState(player, data)
	return { Ok = true, Message = ("Skipped %d crate%s!"):format(#waiting, if #waiting == 1 then "" else "s") }
end

local resolvingOffline: { [Player]: boolean } = {}
local function handleOffline(player: Player, choice: any)
	local data = DataService.GetData(player)
	if not data or resolvingOffline[player] then return { Ok = false, Error = "Please try again." } end
	local pending = data.PendingOffline
	if not pending or type(pending.Amount) ~= "number" or pending.Amount <= 0 then
		return { Ok = false, Error = "No offline earnings to claim." }
	end
	if choice ~= "collect" and choice ~= "double" then return { Ok = false, Error = "Invalid choice." } end
	local cost = if choice == "double" then GameConfig.OfflineDoubleTokenCost else 0
	if data.Tokens < cost then return { Ok = false, Error = "Not enough tokens." } end
	local credited = math.clamp(tonumber(pending.Credited) or 0, 0, pending.Amount)
	local grant = pending.Amount - credited + (if choice == "double" then pending.Amount else 0)
	resolvingOffline[player] = true
	data.PendingOffline = nil
	local paidSpent = math.min(data.PaidTokens, cost)
	data.PaidTokens -= paidSpent
	data.Tokens -= cost
	data.Cash += grant
	data.TotalCashEarned += grant
	DataService.MarkDirty(player)
	local saved = DataService.SaveNow(player)
	if not saved then
		data.PendingOffline = pending
		data.PaidTokens += paidSpent
		data.Tokens += cost
		data.Cash -= grant
		data.TotalCashEarned -= grant
		DataService.MarkDirty(player)
	end
	resolvingOffline[player] = nil
	pushState(player, data)
	return if saved then { Ok = true } else { Ok = false, Error = "Could not save your choice. Please retry." }
end

local function handleRemoveFigure(player: Player, floorRaw: any, caseRaw: any, expectedId: any)
	local data = DataService.GetData(player)
	if not data then
		return { Ok = false, Error = "Data not loaded." }
	end
	if not isOpenPad(data, floorRaw, caseRaw) then
		return { Ok = false, Error = "Invalid display pad." }
	end

	if not canReachPad(player, floorRaw, caseRaw) then
		return { Ok = false, Error = "Move closer to your display." }
	end
	local floor = data.PlacedFigures[tostring(floorRaw)]
	local key = tostring(caseRaw)
	local id = floor and floor[key]
	local item = id and data.Inventory[id]
	if not item or not item.FigureId or id ~= expectedId then
		return { Ok = false, Error = "This display case changed." }
	end
	if item.Unopened then
		return { Ok = false, Error = "This crate is still opening." }
	end
	if GameConfig.GetCarriedItemCount(data) >= GameConfig.InventoryLimit then
		return { Ok = false, Error = "Storage is full (250 items). Place or sell items first." }
	end
	floor[key] = nil
	pushState(player, data)

	return {
		Ok = true,
		Message = "Case picked up!",
	}
end

local function handleUpgradeDisplayCase(player: Player, floorRaw: any, caseRaw: any, expectedId: any)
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

	local id = data.PlacedFigures[floorKey][caseKey]
	local item = id and data.Inventory[id]
	if not item or item.Unopened or id ~= expectedId then
		return { Ok = false, Error = "Select a displayed figure first." }
	end
	local fig = FigureConfig.GetById(item.FigureId or "")
	if not fig then
		return { Ok = false, Error = "Unknown figure." }
	end
	local currentLevel = item.Level or 1
	if currentLevel >= GameConfig.GetFigureCap(data) then
		return { Ok = false, Error = "Figure level cap reached." }
	end
	local cost = GameConfig.GetFigureUpgradeCost(
		fig.BaseIncomePerSec, MachineConfig.GetVariantIncomeMultiplier(item.VariantId), currentLevel
	)
	if data.Cash < cost then
		return {
			Ok = false,
			Error = ("Need %s to upgrade!"):format(Format.Cash(cost)),
		}
	end

	data.Cash -= cost
	item.Level = currentLevel + 1

	pushState(player, data)

	return {
		Ok = true,
		NewLevel = currentLevel + 1,
		Message = ("Upgraded %s to Lv.%d!"):format(fig.DisplayName, currentLevel + 1),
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
	}
end

function ShowroomService.Start()
	if Started then
		return
	end
	Started = true

	-- Recreate timers for crates that were on a pad when the player left.
	DataService.OnProfileLoaded(function(player, data)
		for _, floor in data.PlacedFigures do
			for _, id in floor do
				local item = data.Inventory[id]
				if item and item.Unopened and startOpening(item) then
					scheduleOpening(player, item)
				end
			end
		end
	end)

	RemoteService.OnFunction(Remotes.FunctionNames.SkipAll, handleSkipAll, 0.5, 1)
	RemoteService.OnFunction(Remotes.FunctionNames.ResolveOfflineEarnings, handleOffline, 1, 2)
	RemoteService.OnFunction(Remotes.FunctionNames.PlaceFigure, handlePlaceFigure, 0.5, 6)
	RemoteService.OnFunction(Remotes.FunctionNames.EquipBest, handleEquipBest, 1, 2)
	RemoteService.OnFunction(Remotes.FunctionNames.SetItemStacking, function(player: Player, enabled: any)
		if type(enabled) ~= "boolean" then return { Ok = false, Error = "Invalid setting." } end
		local data = DataService.GetData(player)
		if not data then return { Ok = false, Error = "Data not loaded." } end
		if data.StackItems ~= enabled then
			data.StackItems = enabled
			pushState(player, data)
		end
		local count = 0
		for _, container in { player:FindFirstChildOfClass("Backpack"), player.Character } do
			if container then
				for _, tool in container:GetChildren() do
					if tool:IsA("Tool") and (tool:GetAttribute("IsFigureBox") or tool:GetAttribute("IsDisplayCase")) then
						count += 1
					end
				end
			end
		end
		return { Ok = true, ToolCount = count }
	end, 1, 3)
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
					-- One dose lasts 300 online income ticks. Pause while offline.
					local activePotion = data.CashPotionSeconds > 0
					if activePotion then data.CashPotionSeconds -= 1 end
					if income > 0 then
						data.BankCash = (data.BankCash or 0) + income
					end
					if income > 0 or activePotion then
						pushState(player, data)
					end
				end
			end
		end
	end)
end

return ShowroomService

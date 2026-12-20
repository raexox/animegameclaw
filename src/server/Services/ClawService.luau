--!strict

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local FigureConfig = Shared.FigureConfig
local Format = Shared.Format
local GameConfig = Shared.GameConfig
local MachineConfig = Shared.MachineConfig
local Remotes = Shared.Remotes

local Services = script.Parent
local DataService = require(Services:WaitForChild("DataService"))
local PlotService = require(Services:WaitForChild("PlotService"))
local RemoteService = require(Services:WaitForChild("RemoteService"))

type SpawnedBox = {
	Id: string,
	LocalX: number,
	LocalZ: number,
	Part: BasePart,
}

local ClawService = {}

local BOX_AREA_HALF_X = 3.8
local BOX_AREA_HALF_Z = 2.5
local GRAB_RADIUS = 2.45
local BOX_SIZE = Vector3.new(1.55, 1.55, 1.55)
local CABINET_FLOOR_Y = 4.95
local DROP_COOLDOWN = 2.2

local SpawnedBoxes: { [Player]: { SpawnedBox } } = {}
local BusyPlayers: { [Player]: number } = {}
local Started = false

local rng = Random.new()

local function getCabinetBaseCF(plot: PlotService.PlotRecord): CFrame
	return plot.Origin * CFrame.new(0, 0.5, -13)
end

local function isFigurePlaced(data: DataService.PlayerData, instanceId: string): boolean
	for _, floorMap in data.PlacedFigures do
		for _, placedId in floorMap do
			if placedId == instanceId then
				return true
			end
		end
	end
	return false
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

local function makeBoxPart(
	parent: Instance,
	boxId: string,
	worldCF: CFrame,
	accentColor: Color3,
	tierColor: Color3
): Part
	local part = Instance.new("Part")
	part.Name = boxId
	part.Anchored = true
	part.CanCollide = false
	part.Size = BOX_SIZE
	part.CFrame = worldCF
	part.Color = accentColor
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part:SetAttribute("BoxId", boxId)
	part.Parent = parent

	-- Cross ribbon stripe on top
	local ribbonX = Instance.new("Part")
	ribbonX.Name = "RibbonX"
	ribbonX.Anchored = true
	ribbonX.CanCollide = false
	ribbonX.Size = Vector3.new(BOX_SIZE.X + 0.08, BOX_SIZE.Y + 0.08, 0.28)
	ribbonX.CFrame = worldCF
	ribbonX.Color = tierColor
	ribbonX.Material = Enum.Material.Neon
	ribbonX.Parent = part

	local ribbonZ = Instance.new("Part")
	ribbonZ.Name = "RibbonZ"
	ribbonZ.Anchored = true
	ribbonZ.CanCollide = false
	ribbonZ.Size = Vector3.new(0.28, BOX_SIZE.Y + 0.08, BOX_SIZE.Z + 0.08)
	ribbonZ.CFrame = worldCF
	ribbonZ.Color = tierColor
	ribbonZ.Material = Enum.Material.Neon
	ribbonZ.Parent = part

	return part
end

local function ensureClawVisuals(plot: PlotService.PlotRecord, player: Player)
	local baseCF = getCabinetBaseCF(plot)

	-- Ensure gantry/claw visual rig exists inside cabinet
	if not plot.ClawFolder:FindFirstChild("ClawRig") then
		local rig = Instance.new("Model")
		rig.Name = "ClawRig"
		rig.Parent = plot.ClawFolder

		local rail = Instance.new("Part")
		rail.Name = "XRail"
		rail.Anchored = true
		rail.CanCollide = false
		rail.Size = Vector3.new(10.4, 0.35, 0.45)
		rail.CFrame = baseCF * CFrame.new(0, 11.4, 0)
		rail.Color = Color3.fromRGB(235, 240, 248)
		rail.Material = Enum.Material.Metal
		rail.Parent = rig

		local carriage = Instance.new("Part")
		carriage.Name = "Carriage"
		carriage.Anchored = true
		carriage.CanCollide = false
		carriage.Size = Vector3.new(1.3, 0.65, 1.3)
		carriage.CFrame = baseCF * CFrame.new(0, 11.0, 0)
		carriage.Color = Color3.fromRGB(64, 178, 255)
		carriage.Material = Enum.Material.SmoothPlastic
		carriage.Parent = rig

		local cable = Instance.new("Part")
		cable.Name = "Cable"
		cable.Anchored = true
		cable.CanCollide = false
		cable.Size = Vector3.new(0.18, 1.2, 0.18)
		cable.CFrame = baseCF * CFrame.new(0, 10.1, 0)
		cable.Color = Color3.fromRGB(80, 90, 110)
		cable.Material = Enum.Material.Metal
		cable.Parent = rig

		local head = Instance.new("Part")
		head.Name = "ClawHead"
		head.Anchored = true
		head.CanCollide = false
		head.Size = Vector3.new(1.5, 0.9, 1.5)
		head.CFrame = baseCF * CFrame.new(0, 9.25, 0)
		head.Color = Color3.fromRGB(255, 212, 74)
		head.Material = Enum.Material.SmoothPlastic
		head.Parent = rig
	end

	-- Ensure ProximityPrompt on control deck
	local deck = plot.ClawFolder:FindFirstChild("ControlDeck")
	if deck and deck:IsA("BasePart") then
		local existingPrompt = deck:FindFirstChild("ClawPrompt") :: ProximityPrompt?
		if not existingPrompt then
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name = "ClawPrompt"
			prompt.ActionText = "Play Claw"
			prompt.ObjectText = "Claw Machine"
			prompt.KeyboardKeyCode = Enum.KeyCode.E
			prompt.HoldDuration = 0
			prompt.MaxActivationDistance = 11
			prompt.RequiresLineOfSight = false
			prompt:SetAttribute("OwnerUserId", player.UserId)
			prompt.Parent = deck
		else
			existingPrompt:SetAttribute("OwnerUserId", player.UserId)
		end
	end
end

function ClawService.RespawnBoxes(player: Player)
	local plot = PlotService.GetPlayerPlot(player)
	local data = DataService.GetData(player)
	if not plot or not data then
		return
	end

	ensureClawVisuals(plot, player)

	local existingFolder = plot.ClawFolder:FindFirstChild("Boxes")
	if existingFolder then
		existingFolder:Destroy()
	end

	local boxesFolder = Instance.new("Folder")
	boxesFolder.Name = "Boxes"
	boxesFolder.Parent = plot.ClawFolder

	local machine = data.CurrentMachine
	local accent = MachineConfig.GetAccentColor(machine.PoolId, machine.SubRosterId)
	local tier = MachineConfig.Tiers[machine.TierId] or MachineConfig.Tiers.Normal
	local baseCF = getCabinetBaseCF(plot)

	local list: { SpawnedBox } = {}
	local count = math.max(0, math.floor(machine.BoxesRemaining))

	for i = 1, count do
		local localX = 0
		local localZ = 0
		-- Try to space boxes cleanly so they read nicely inside the glass
		for _ = 1, 18 do
			local candX = rng:NextNumber(-BOX_AREA_HALF_X, BOX_AREA_HALF_X)
			local candZ = rng:NextNumber(-BOX_AREA_HALF_Z, BOX_AREA_HALF_Z)
			local ok = true
			for _, other in list do
				local dx = candX - other.LocalX
				local dz = candZ - other.LocalZ
				if (dx * dx) + (dz * dz) < (1.85 * 1.85) then
					ok = false
					break
				end
			end
			localX = candX
			localZ = candZ
			if ok then
				break
			end
		end

		local yaw = rng:NextNumber(-0.45, 0.45)
		local worldCF = baseCF * CFrame.new(localX, CABINET_FLOOR_Y, localZ) * CFrame.Angles(0, yaw, 0)
		local boxId = "Box_" .. tostring(i) .. "_" .. HttpService:GenerateGUID(false):sub(1, 6)
		local part = makeBoxPart(boxesFolder, boxId, worldCF, accent, tier.PrimaryColor)
		table.insert(list, {
			Id = boxId,
			LocalX = localX,
			LocalZ = localZ,
			Part = part,
		})
	end

	SpawnedBoxes[player] = list
end

local function rollFigureFromMachine(machine: DataService.MachineState): FigureConfig.FigureDefinition
	local odds = FigureConfig.GetOddsTable(machine.PoolId, machine.SubRosterId, machine.TierId, 1.0)
	local r = rng:NextNumber(0, 1)
	local cumulative = 0
	for _, entry in odds do
		cumulative += entry.Chance
		if r <= cumulative then
			return entry.Figure
		end
	end
	return odds[#odds].Figure
end

local function handleDropClaw(player: Player, normXRaw: any, normZRaw: any)
	if not Remotes.isNumberInRange(normXRaw, -1, 1) or not Remotes.isNumberInRange(normZRaw, -1, 1) then
		return { Ok = false, Error = "Invalid aim coordinates." }
	end

	local data = DataService.GetData(player)
	local plot = PlotService.GetPlayerPlot(player)
	if not data or not plot then
		return { Ok = false, Error = "Plot not ready." }
	end

	local now = os.clock()
	local busyUntil = BusyPlayers[player]
	if busyUntil and now < busyUntil then
		return { Ok = false, Error = "Claw is already moving!" }
	end

	local machine = data.CurrentMachine
	if machine.TriesRemaining <= 0 then
		return { Ok = false, Error = "Out of tries! Refill or reroll a new machine." }
	end
	if machine.BoxesRemaining <= 0 then
		return { Ok = false, Error = "No boxes left! Refill or reroll a new machine." }
	end

	local boxes = SpawnedBoxes[player]
	if not boxes or #boxes == 0 then
		ClawService.RespawnBoxes(player)
		boxes = SpawnedBoxes[player] or {}
	end
	if #boxes == 0 then
		return { Ok = false, Error = "No boxes available." }
	end

	BusyPlayers[player] = now + DROP_COOLDOWN

	local normX = normXRaw :: number
	local normZ = normZRaw :: number
	local targetX = normX * BOX_AREA_HALF_X
	local targetZ = normZ * BOX_AREA_HALF_Z

	-- Find closest box in X/Z plane
	local closestIdx: number? = nil
	local closestDistSq = math.huge
	for i, box in boxes do
		local dx = targetX - box.LocalX
		local dz = targetZ - box.LocalZ
		local dSq = (dx * dx) + (dz * dz)
		if dSq < closestDistSq then
			closestDistSq = dSq
			closestIdx = i
		end
	end

	local wasTutorial = not data.TutorialGrabCompleted
	local hit = false
	local grabbedBox: SpawnedBox? = nil

	if closestIdx then
		local dist = math.sqrt(closestDistSq)
		if wasTutorial or dist <= GRAB_RADIUS then
			hit = true
			grabbedBox = boxes[closestIdx]
			-- For guaranteed first grab, snap claw visually onto the grabbed box
			if wasTutorial and grabbedBox then
				targetX = grabbedBox.LocalX
				targetZ = grabbedBox.LocalZ
			end
		end
	end

	machine.TriesRemaining = math.max(0, machine.TriesRemaining - 1)
	if wasTutorial then
		data.TutorialGrabCompleted = true
	end

	local awardedFigure: FigureConfig.FigureDefinition? = nil
	local newInstanceId: string? = nil
	local isNewDiscovery = false
	local grabbedBoxId: string? = nil

	if hit and grabbedBox and closestIdx then
		machine.BoxesRemaining = math.max(0, machine.BoxesRemaining - 1)
		grabbedBoxId = grabbedBox.Id
		table.remove(boxes, closestIdx)
		-- Remove box visually after short delay so client can animate lifting it
		local boxPart = grabbedBox.Part
		task.delay(1.65, function()
			if boxPart and boxPart.Parent then
				boxPart:Destroy()
			end
		end)

		local rolled = rollFigureFromMachine(machine)
		awardedFigure = rolled
		local instanceId = "fig_" .. HttpService:GenerateGUID(false):sub(1, 10)
		newInstanceId = instanceId
		data.Inventory[instanceId] = {
			InstanceId = instanceId,
			FigureId = rolled.Id,
			ObtainedAt = os.time(),
		}
		if not data.DiscoveredFigures[rolled.Id] then
			data.DiscoveredFigures[rolled.Id] = true
			isNewDiscovery = true
		end
	end

	DataService.MarkDirty(player)
	syncLeaderstats(player, data)
	RemoteService.FireClient(Remotes.EventNames.StateUpdated, player, data)

	return {
		Ok = true,
		Hit = hit,
		WasTutorial = wasTutorial,
		TargetLocalX = targetX,
		TargetLocalZ = targetZ,
		GrabbedBoxId = grabbedBoxId,
		FigureId = if awardedFigure then awardedFigure.Id else nil,
		InstanceId = newInstanceId,
		IsNewDiscovery = isNewDiscovery,
		BoxesRemaining = machine.BoxesRemaining,
		TriesRemaining = machine.TriesRemaining,
	}
end

local function handleRefillMachine(player: Player)
	local data = DataService.GetData(player)
	if not data then
		return { Ok = false, Error = "Data not loaded." }
	end

	local machine = data.CurrentMachine
	local cost = GameConfig.GetRefillTokenCost(machine.TierId)
	if data.Tokens < cost then
		return {
			Ok = false,
			Error = ("Need %d Tokens to refill (you have %d)."):format(cost, data.Tokens),
		}
	end

	local tier = MachineConfig.Tiers[machine.TierId] or MachineConfig.Tiers.Normal
	data.Tokens -= cost
	machine.BoxesRemaining = tier.BoxCount
	machine.TriesRemaining = tier.ClawTries

	ClawService.RespawnBoxes(player)
	DataService.MarkDirty(player)
	syncLeaderstats(player, data)
	RemoteService.FireClient(Remotes.EventNames.StateUpdated, player, data)

	return {
		Ok = true,
		TokensSpent = cost,
		BoxesRemaining = machine.BoxesRemaining,
		TriesRemaining = machine.TriesRemaining,
	}
end

local function handleSellFigure(player: Player, instanceIdRaw: any)
	if not Remotes.isNonEmptyString(instanceIdRaw, 64) then
		return { Ok = false, Error = "Invalid figure ID." }
	end
	local instanceId = instanceIdRaw :: string

	local data = DataService.GetData(player)
	if not data then
		return { Ok = false, Error = "Data not loaded." }
	end

	local item = data.Inventory[instanceId]
	if not item then
		return { Ok = false, Error = "Figure not found in inventory." }
	end

	if isFigurePlaced(data, instanceId) then
		return { Ok = false, Error = "Remove this figure from its display case before selling." }
	end

	local fig = FigureConfig.GetById(item.FigureId)
	if not fig then
		return { Ok = false, Error = "Unknown figure definition." }
	end

	data.Inventory[instanceId] = nil
	data.Cash += fig.SellValue
	data.TotalCashEarned += fig.SellValue

	DataService.MarkDirty(player)
	syncLeaderstats(player, data)
	RemoteService.FireClient(Remotes.EventNames.StateUpdated, player, data)

	return {
		Ok = true,
		SoldFor = fig.SellValue,
		DisplayName = fig.DisplayName,
		NewCash = data.Cash,
		Message = ("Sold %s for %s!"):format(fig.DisplayName, Format.Cash(fig.SellValue)),
	}
end

local function weightedPick<T>(items: { T }, getWeight: (item: T) -> number): T
	local total = 0
	for _, item in items do
		total += math.max(0, getWeight(item))
	end
	local roll = rng:NextNumber(0, total)
	local sum = 0
	for _, item in items do
		sum += math.max(0, getWeight(item))
		if roll <= sum then
			return item
		end
	end
	return items[#items]
end

local function isMasteryUnlocked(
	data: DataService.PlayerData,
	poolId: MachineConfig.PoolId,
	subRosterId: string?
): boolean
	local roster = FigureConfig.GetRoster(poolId, subRosterId)
	if #roster == 0 then
		return false
	end
	for _, fig in roster do
		if not data.DiscoveredFigures[fig.Id] then
			return false
		end
	end
	return true
end

local function applyMachineSwap(
	player: Player,
	data: DataService.PlayerData,
	poolId: MachineConfig.PoolId,
	subRosterId: string?,
	tierId: MachineConfig.TierId,
	instant: boolean
)
	local tier = MachineConfig.Tiers[tierId] or MachineConfig.Tiers.Normal
	data.CurrentMachine = {
		PoolId = poolId,
		SubRosterId = subRosterId,
		TierId = tierId,
		BoxesRemaining = tier.BoxCount,
		TriesRemaining = tier.ClawTries,
	}
	data.PendingRoll = nil

	local plot = PlotService.GetPlayerPlot(player)
	if plot then
		RemoteService.FireAllClients(
			Remotes.EventNames.ConstructionFx,
			plot.Index,
			poolId,
			subRosterId,
			tierId,
			instant
		)
		local swapDelay = if instant then 0 else 1.8
		if swapDelay > 0 then
			BusyPlayers[player] = os.clock() + 3.6
			task.delay(swapDelay, function()
				if player.Parent and PlotService.GetPlayerPlot(player) == plot then
					PlotService.UpdateMachineShell(plot, poolId, subRosterId, tierId)
					ClawService.RespawnBoxes(player)
				end
			end)
		else
			PlotService.UpdateMachineShell(plot, poolId, subRosterId, tierId)
			ClawService.RespawnBoxes(player)
		end
	end

	DataService.MarkDirty(player)
	syncLeaderstats(player, data)
	RemoteService.FireClient(Remotes.EventNames.StateUpdated, player, data)
end

local function handleRerollMachine(player: Player)
	local data = DataService.GetData(player)
	if not data then
		return { Ok = false, Error = "Data not loaded." }
	end

	-- Weighted pool roll
	local pools: { MachineConfig.PoolConfig } = {}
	for _, poolId in MachineConfig.PoolOrder do
		local p = MachineConfig.Pools[poolId]
		if p then
			table.insert(pools, p)
		end
	end
	local pickedPool = weightedPick(pools, function(p)
		return p.RollWeight
	end)

	local pickedSubId: string? = nil
	if pickedPool.SubRosters and #pickedPool.SubRosters > 0 then
		local pickedSub = weightedPick(pickedPool.SubRosters, function(s)
			return s.RollWeight
		end)
		pickedSubId = pickedSub.Id
	end

	-- Weighted tier roll
	local tiers: { MachineConfig.TierConfig } = {}
	for _, tierId in MachineConfig.TierOrder do
		local t = MachineConfig.Tiers[tierId]
		if t then
			table.insert(tiers, t)
		end
	end
	local pickedTier = weightedPick(tiers, function(t)
		return t.RollWeight
	end)

	local constructCost = MachineConfig.GetConstructCost(pickedPool.Id, pickedSubId, pickedTier.Id)
	data.PendingRoll = {
		PoolId = pickedPool.Id,
		SubRosterId = pickedSubId,
		TierId = pickedTier.Id,
		ConstructCost = constructCost,
	}

	DataService.MarkDirty(player)
	RemoteService.FireClient(Remotes.EventNames.StateUpdated, player, data)

	return {
		Ok = true,
		PendingRoll = data.PendingRoll,
		DisplayName = MachineConfig.GetMachineDisplayName(pickedPool.Id, pickedSubId, pickedTier.Id),
		Message = ("Rolled %s (%s to build)!"):format(
			MachineConfig.GetMachineDisplayName(pickedPool.Id, pickedSubId, pickedTier.Id),
			Format.Cash(constructCost)
		),
	}
end

local function handleConstructMachine(player: Player)
	local data = DataService.GetData(player)
	if not data then
		return { Ok = false, Error = "Data not loaded." }
	end
	local pending = data.PendingRoll
	if not pending then
		return { Ok = false, Error = "Reroll a machine first!" }
	end
	if data.Cash < pending.ConstructCost then
		return {
			Ok = false,
			Error = ("Need %s to construct this machine!"):format(Format.Cash(pending.ConstructCost)),
		}
	end

	data.Cash -= pending.ConstructCost
	local name = MachineConfig.GetMachineDisplayName(pending.PoolId, pending.SubRosterId, pending.TierId)
	applyMachineSwap(player, data, pending.PoolId, pending.SubRosterId, pending.TierId, false)

	return {
		Ok = true,
		Message = ("Construction crew installing %s!"):format(name),
	}
end

local function handleDirectSelectMachine(player: Player, poolIdRaw: any, subRosterIdRaw: any)
	if not Remotes.isNonEmptyString(poolIdRaw, 32) or not Remotes.isOptionalString(subRosterIdRaw, 32) then
		return { Ok = false, Error = "Invalid machine selection." }
	end
	local poolId = poolIdRaw :: MachineConfig.PoolId
	local subRosterId: string? = if subRosterIdRaw == "" then nil else subRosterIdRaw :: string?

	if not MachineConfig.IsValidMachine(poolId, subRosterId, "Normal") then
		return { Ok = false, Error = "Unknown machine roster." }
	end

	local data = DataService.GetData(player)
	if not data then
		return { Ok = false, Error = "Data not loaded." }
	end

	if not isMasteryUnlocked(data, poolId, subRosterId) then
		return { Ok = false, Error = "Unlock 100% of this roster first to direct-select!" }
	end

	local cost = MachineConfig.GetConstructCost(poolId, subRosterId, "Normal")
	if data.Cash < cost then
		return {
			Ok = false,
			Error = ("Need %s to construct this Normal machine!"):format(Format.Cash(cost)),
		}
	end

	data.Cash -= cost
	local name = MachineConfig.GetMachineDisplayName(poolId, subRosterId, "Normal")
	applyMachineSwap(player, data, poolId, subRosterId, "Normal", false)

	return {
		Ok = true,
		Message = ("Installing %s (Mastery Select)!"):format(name),
	}
end

function ClawService.Start()
	if Started then
		return
	end
	Started = true

	RemoteService.OnFunction(Remotes.FunctionNames.DropClaw, handleDropClaw, 1.0, 2)
	RemoteService.OnFunction(Remotes.FunctionNames.RefillMachine, handleRefillMachine, 1.0, 3)
	RemoteService.OnFunction(Remotes.FunctionNames.SellFigure, handleSellFigure, 0.5, 5)
	RemoteService.OnFunction(Remotes.FunctionNames.RerollMachine, handleRerollMachine, 0.5, 4)
	RemoteService.OnFunction(Remotes.FunctionNames.ConstructMachine, handleConstructMachine, 1.0, 2)
	RemoteService.OnFunction(Remotes.FunctionNames.DirectSelectMachine, handleDirectSelectMachine, 1.0, 2)

	Players.PlayerRemoving:Connect(function(player: Player)
		SpawnedBoxes[player] = nil
		BusyPlayers[player] = nil
	end)
end

return ClawService

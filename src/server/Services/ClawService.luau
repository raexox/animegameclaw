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
local MonetizationService = require(Services:WaitForChild("MonetizationService"))
local PlotService = require(Services:WaitForChild("PlotService"))
local RemoteService = require(Services:WaitForChild("RemoteService"))
local World = Services.Parent:WaitForChild("World")
local ArtKit = require(World:WaitForChild("ArtKit"))
local BuildKit = require(World:WaitForChild("BuildKit"))

type SpawnedBox = {
	Id: string,
	LocalX: number,
	LocalZ: number,
	Part: BasePart,
}

local ClawService = {}

local ClawCfg = GameConfig.Claw
local BOX_AREA_HALF_X = ClawCfg.BoxAreaHalfX
local BOX_AREA_HALF_Z = ClawCfg.BoxAreaHalfZ
local CHUTE_LOCAL_X = ClawCfg.ChuteLocalX
local CHUTE_LOCAL_Z = ClawCfg.ChuteLocalZ
local GRAB_RADIUS = ClawCfg.GrabRadius
local BOX_SIZE = Vector3.new(1.55, 1.55, 1.55)
local CABINET_FLOOR_Y = 4.95

local SpawnedBoxes: { [Player]: { SpawnedBox } } = {}
local BusyPlayers: { [Player]: number } = {}
local MissStreak: { [Player]: number } = {}
local ActiveDropToken: { [Player]: number } = {}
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

-- Prize capsule from the Blender kit: white bottom half is the BoxId part, tinted top half is its child.
-- Both halves pivot on the capsule centre, so the client moves them with PivotTo.
local function makeBoxPart(parent: Instance, boxId: string, worldCF: CFrame, accentColor: Color3): BasePart
	local part: BasePart = ArtKit.Place("Capsule_Bottom", parent, worldCF, { Name = boxId })
		or BuildKit.ball(parent, boxId, BOX_SIZE.X, worldCF, accentColor, { Collide = false })
	part:SetAttribute("BoxId", boxId)
	ArtKit.Place("Capsule_Top", part, worldCF, { Color = accentColor })
	return part
end

local function ensureClawVisuals(plot: PlotService.PlotRecord, player: Player)
	local baseCF = getCabinetBaseCF(plot)

	-- Ensure gantry/claw visual rig exists inside cabinet
	if not plot.ClawFolder:FindFirstChild("ClawRig") then
		local rig = Instance.new("Model")
		rig.Name = "ClawRig"
		rig.Parent = plot.ClawFolder

		local railCF = baseCF * CFrame.new(0, 11.4, 0)
		if not ArtKit.Place("Claw_Bridge", rig, railCF, { Name = "XRail", Shadow = false }) then
			local rail = Instance.new("Part")
			rail.Name = "XRail"
			rail.Anchored = true
			rail.CanCollide = false
			rail.Size = Vector3.new(10.4, 0.35, 0.45)
			rail.CFrame = railCF
			rail.Color = BuildKit.Palette.Dusk
			rail.Material = Enum.Material.SmoothPlastic
			rail.Parent = rig
		end

		local carriageCF = baseCF * CFrame.new(0, 11.0, 0)
		if not ArtKit.Place("Claw_Carriage", rig, carriageCF, { Name = "Carriage" }) then
			local carriage = Instance.new("Part")
			carriage.Name = "Carriage"
			carriage.Anchored = true
			carriage.CanCollide = false
			carriage.Size = Vector3.new(1.3, 0.65, 1.3)
			carriage.CFrame = carriageCF
			carriage.Color = BuildKit.Palette.Gold
			carriage.Material = Enum.Material.SmoothPlastic
			carriage.Parent = rig
		end

		local cable = Instance.new("Part")
		cable.Name = "Cable"
		cable.Anchored = true
		cable.CanCollide = false
		cable.CastShadow = false
		cable.Size = Vector3.new(0.13, 1.8, 0.13)
		cable.CFrame = baseCF * CFrame.new(0, 9.5, 0)
		cable.Color = Color3.fromRGB(40, 36, 64)
		cable.Material = Enum.Material.Metal
		cable.Parent = rig

		local headCF = baseCF * CFrame.new(0, 7.85, 0)
		local headInst: Instance
		-- Animated claw: hub + three hinged prongs (the client opens and closes them)
		local placedHub: MeshPart? = nil
		if ArtKit.Has("Claw_Prong") then
			placedHub = ArtKit.Place("Claw_Hub", rig, headCF, { Name = "ClawHead" })
		end
		local placedHead = placedHub or ArtKit.Place("Claw_Head", rig, headCF, { Name = "ClawHead" })
		if placedHub then
			for k = 1, 3 do
				local yaw = CFrame.Angles(0, (k - 1) * math.pi * 2 / 3, 0)
				ArtKit.Place("Claw_Prong", rig, headCF * yaw * CFrame.new(0, -0.1, -0.45), { Name = "Prong" .. k })
			end
		end
		if placedHead then
			headInst = placedHead
		else
			headInst = BuildKit.part(
				rig,
				"ClawHead",
				Vector3.new(1.5, 0.9, 1.5),
				headCF,
				BuildKit.Palette.Gold,
				{ Collide = false }
			)
		end

		-- Small invisible center hitbox part matching the server grab radius visually
		if not headInst:FindFirstChild("GrabHitbox") then
			local hbSize = ClawCfg.HitboxSize
			local hitbox = Instance.new("Part")
			hitbox.Name = "GrabHitbox"
			hitbox.Anchored = true
			hitbox.CanCollide = false
			hitbox.CanTouch = false
			hitbox.CanQuery = false
			hitbox.Transparency = 1
			hitbox.Size = Vector3.new(hbSize, hbSize, hbSize)
			hitbox.CFrame = headCF * CFrame.new(0, -0.55, 0)
			hitbox.Parent = headInst
		end
	end

	-- Ensure visible glowing deposit funnel/chute marker in the front-left corner towards the player
	if not plot.ClawFolder:FindFirstChild("DepositChute") then
		local chuteCF = baseCF * CFrame.new(CHUTE_LOCAL_X, CABINET_FLOOR_Y - 0.55, CHUTE_LOCAL_Z)
		local chute = BuildKit.part(
			plot.ClawFolder,
			"DepositChute",
			Vector3.new(2.2, 0.35, 2.2),
			chuteCF,
			Color3.fromRGB(16, 18, 30),
			{ Collide = false }
		)
		local rim = BuildKit.part(
			chute,
			"ChuteRim",
			Vector3.new(2.48, 0.22, 2.48),
			chuteCF * CFrame.new(0, 0.14, 0),
			BuildKit.Palette.Gold,
			{ Collide = false }
		)
		rim.Material = Enum.Material.Neon
		rim.Transparency = 0.28

		local innerWell = BuildKit.part(
			chute,
			"ChuteWell",
			Vector3.new(1.85, 0.16, 1.85),
			chuteCF * CFrame.new(0, 0.2, 0),
			Color3.fromRGB(6, 7, 16),
			{ Collide = false }
		)
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Top
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 36
		gui.LightInfluence = 0
		gui.Parent = innerWell
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.FredokaOne
		lbl.Text = "PRIZE"
		lbl.TextColor3 = BuildKit.Palette.Gold
		lbl.TextScaled = true
		lbl.Parent = gui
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
		-- Machines window (reroll / build / roster select) lives on the cabinet, not the HUD
		local machinePrompt = deck:FindFirstChild("MachinePrompt") :: ProximityPrompt?
		if not machinePrompt then
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name = "MachinePrompt"
			prompt.ActionText = "Change Machine"
			prompt.ObjectText = "Reroll / Build"
			prompt.KeyboardKeyCode = Enum.KeyCode.F
			prompt.GamepadKeyCode = Enum.KeyCode.ButtonY
			prompt.HoldDuration = 0
			prompt.MaxActivationDistance = 11
			prompt.RequiresLineOfSight = false
			prompt.Parent = deck
			machinePrompt = prompt
		end
		(machinePrompt :: ProximityPrompt):SetAttribute("OwnerUserId", player.UserId)
	end
end

function ClawService.RespawnBoxes(player: Player)
	local plot = PlotService.GetPlayerPlot(player)
	local data = DataService.GetData(player)
	if not plot or not data then
		return
	end

	ActiveDropToken[player] = (ActiveDropToken[player] or 0) + 1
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
	local baseCF = getCabinetBaseCF(plot)

	local list: { SpawnedBox } = {}
	local count = math.max(0, math.floor(machine.BoxesRemaining))
	local chuteExclSq = ClawCfg.ChuteExclusionRadius * ClawCfg.ChuteExclusionRadius

	for i = 1, count do
		local localX = 0
		local localZ = 0
		-- Try to space boxes cleanly inside the glass and away from the deposit chute corner
		for _ = 1, 24 do
			local candX = rng:NextNumber(-BOX_AREA_HALF_X, BOX_AREA_HALF_X)
			local candZ = rng:NextNumber(-BOX_AREA_HALF_Z, BOX_AREA_HALF_Z)
			local cdx = candX - CHUTE_LOCAL_X
			local cdz = candZ - CHUTE_LOCAL_Z
			if (cdx * cdx) + (cdz * cdz) < chuteExclSq then
				continue
			end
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

		-- Capsules rest at a slight tumble so the pile reads as loose prizes
		local worldCF = baseCF
			* CFrame.new(localX, CABINET_FLOOR_Y, localZ)
			* CFrame.Angles(rng:NextNumber(-0.35, 0.35), rng:NextNumber(0, math.pi * 2), rng:NextNumber(-0.35, 0.35))
		local boxId = "Box_" .. tostring(i) .. "_" .. HttpService:GenerateGUID(false):sub(1, 6)
		local part = makeBoxPart(boxesFolder, boxId, worldCF, accent)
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

local function rollHiddenVoltage(player: Player, tierId: string): number
	local vMin = ClawCfg.VoltageMin
	local vMax = ClawCfg.VoltageMax
	local peak = ClawCfg.VoltageRef + (ClawCfg.TierVoltageBias[tierId] or 0)

	if MonetizationService.OwnsPass(player, "LuckyClaw") then
		peak += ClawCfg.LuckyClawVoltageBonus
	end

	if (MissStreak[player] or 0) >= ClawCfg.PityMissThreshold then
		peak += ClawCfg.PityVoltageBonus
	end

	peak = math.clamp(peak, vMin, vMax)

	-- Weighted triangular roll peaking at `peak` (default 13) while keeping 1..20 all possible
	local weights: { number } = {}
	local total = 0
	for v = vMin, vMax do
		local w = math.max(1, 20 - math.abs(v - peak) * 1.4)
		weights[v] = w
		total += w
	end

	local r = rng:NextNumber(0, total)
	local cumulative = 0
	for v = vMin, vMax do
		cumulative += weights[v]
		if r <= cumulative then
			return v
		end
	end
	return peak
end

local function computeVoltageDropChance(voltage: number): number
	-- Linear slope from (VoltageRef=13, 0.30) to (VoltageMax=20, 0.10)
	local refSpan = math.max(1, ClawCfg.VoltageMax - ClawCfg.VoltageRef)
	local slope = (ClawCfg.DropChanceAtRef - ClawCfg.DropChanceAtMax) / refSpan
	local chance = ClawCfg.DropChanceAtMax + ((ClawCfg.VoltageMax - voltage) * slope)
	return math.clamp(chance, 0.05, 0.9)
end

local function handleDropClaw(player: Player, normXRaw: any, normZRaw: any, swayOffsetXRaw: any, swayOffsetZRaw: any)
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

	local wasTutorial = not data.TutorialGrabCompleted
	local machine = data.CurrentMachine
	if not wasTutorial and machine.TriesRemaining <= 0 then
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

	local maxSway = ClawCfg.SwayMaxOffsetStuds
	local swayX = 0
	local swayZ = 0
	if ClawCfg.SwayAffectsHitbox then
		if Remotes.isNumberInRange(swayOffsetXRaw, -maxSway, maxSway) then
			swayX = swayOffsetXRaw :: number
		end
		if Remotes.isNumberInRange(swayOffsetZRaw, -maxSway, maxSway) then
			swayZ = swayOffsetZRaw :: number
		end
	end

	local normX = normXRaw :: number
	local normZ = normZRaw :: number
	local aimLocalX = normX * BOX_AREA_HALF_X
	local aimLocalZ = normZ * BOX_AREA_HALF_Z
	local targetX = math.clamp(aimLocalX + swayX, -BOX_AREA_HALF_X, BOX_AREA_HALF_X)
	local targetZ = math.clamp(aimLocalZ + swayZ, -BOX_AREA_HALF_Z, BOX_AREA_HALF_Z)

	-- Find closest box in X/Z plane using the tight center hitbox (no tutorial snap/teleport)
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

	local hit = false
	local grabbedBox: SpawnedBox? = nil
	if closestIdx and math.sqrt(closestDistSq) <= GRAB_RADIUS then
		hit = true
		grabbedBox = boxes[closestIdx]
	end

	-- Tutorial drops never consume tries; tries begin counting after the first confirmed grab
	if not wasTutorial then
		machine.TriesRemaining = math.max(0, machine.TriesRemaining - 1)
	end

	local dropToken = (ActiveDropToken[player] or 0) + 1
	ActiveDropToken[player] = dropToken

	local dxChute = CHUTE_LOCAL_X - targetX
	local dzChute = CHUTE_LOCAL_Z - targetZ
	local distToChute = math.sqrt((dxChute * dxChute) + (dzChute * dzChute))
	local maxDist = math.sqrt(((BOX_AREA_HALF_X * 2) ^ 2) + ((BOX_AREA_HALF_Z * 2) ^ 2))
	local returnDuration = math.clamp(ClawCfg.ReturnCarryDuration * (0.5 + 0.65 * (distToChute / maxDist)), 0.45, 1.15)

	-- Reserve cooldown covering glide + drop + grab + lift + return + settle
	local animCooldown = if hit then (1.75 + returnDuration + 0.35) else 1.65
	BusyPlayers[player] = now + animCooldown

	local slippedEarly = false
	local chuteBounceWin = false
	local slipFraction: number? = nil
	local landLocalX: number? = nil
	local landLocalZ: number? = nil

	-- Hidden claw voltage roll (tutorial grab is guaranteed to hold once grabbed)
	if hit and not wasTutorial then
		local voltage = rollHiddenVoltage(player, machine.TierId)
		local dropChance = computeVoltageDropChance(voltage)
		if rng:NextNumber(0, 1) < dropChance then
			local maxDropWindow = returnDuration * ClawCfg.DropWindowMultiplier
			local dropAtTime = rng:NextNumber(0.08, maxDropWindow)
			-- If the random release time is after deposit, forget the drop attempt
			if dropAtTime <= returnDuration then
				local frac = math.clamp(dropAtTime / returnDuration, 0.08, 0.96)
				local lx = math.clamp(targetX + dxChute * frac, -BOX_AREA_HALF_X, BOX_AREA_HALF_X)
				local lz = math.clamp(targetZ + dzChute * frac, -BOX_AREA_HALF_Z, BOX_AREA_HALF_Z)
				slipFraction = frac
				landLocalX = lx
				landLocalZ = lz

				local cdx = lx - CHUTE_LOCAL_X
				local cdz = lz - CHUTE_LOCAL_Z
				if
					math.sqrt((cdx * cdx) + (cdz * cdz)) <= ClawCfg.ChuteBounceRadius
					and rng:NextNumber(0, 1) < ClawCfg.ChuteBounceChance
				then
					chuteBounceWin = true
				else
					slippedEarly = true
				end
			end
		end
	end

	local awardedFigure: FigureConfig.FigureDefinition? = nil
	local newInstanceId: string? = nil
	local isNewDiscovery = false
	local grabbedBoxId: string? = nil
	local baseCF = getCabinetBaseCF(plot)

	if hit and grabbedBox and closestIdx then
		grabbedBoxId = grabbedBox.Id
		local boxPart = grabbedBox.Part

		if slippedEarly and landLocalX and landLocalZ then
			-- Dropped mid-return: keep box in machine at its exact landing position
			MissStreak[player] = (MissStreak[player] or 0) + 1
			grabbedBox.LocalX = landLocalX
			grabbedBox.LocalZ = landLocalZ
			local settleDelay = 1.43 + (returnDuration * (slipFraction or 0.5)) + 0.35
			local targetCF = baseCF
				* CFrame.new(landLocalX, CABINET_FLOOR_Y, landLocalZ)
				* CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, math.pi * 2), rng:NextNumber(-0.3, 0.3))
			task.delay(settleDelay, function()
				if ActiveDropToken[player] ~= dropToken then
					return
				end
				if boxPart and boxPart.Parent then
					boxPart:PivotTo(targetCF)
					for _, child in boxPart:GetChildren() do
						if child:IsA("BasePart") then
							child:PivotTo(targetCF)
						end
					end
				end
			end)
		else
			-- Successful grab & deposit (including tutorial or lucky chute bounce)
			MissStreak[player] = 0
			if wasTutorial then
				data.TutorialGrabCompleted = true
			end
			machine.BoxesRemaining = math.max(0, machine.BoxesRemaining - 1)
			table.remove(boxes, closestIdx)
			local destroyDelay = 1.43 + returnDuration + 0.45
			task.delay(destroyDelay, function()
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
				data.Tokens += GameConfig.IndexDiscoverTokens -- Index reward for a first find
				isNewDiscovery = true
			end
		end
	else
		MissStreak[player] = (MissStreak[player] or 0) + 1
	end

	DataService.MarkDirty(player)
	syncLeaderstats(player, data)
	RemoteService.FireClient(Remotes.EventNames.StateUpdated, player, data)

	-- Note: hidden voltage and drop chance are intentionally omitted from the response
	return {
		Ok = true,
		Hit = hit,
		SlippedEarly = slippedEarly,
		ChuteBounceWin = chuteBounceWin,
		WasTutorial = wasTutorial,
		TargetLocalX = targetX,
		TargetLocalZ = targetZ,
		GrabbedBoxId = grabbedBoxId,
		ReturnDuration = returnDuration,
		SlipFraction = slipFraction,
		LandLocalX = landLocalX,
		LandLocalZ = landLocalZ,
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
		MissStreak[player] = nil
		ActiveDropToken[player] = nil
	end)
end

return ClawService

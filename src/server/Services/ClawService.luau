--!strict

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local ArtConfig = Shared.ArtConfig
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
local ShowroomService = require(Services:WaitForChild("ShowroomService"))
local BoxToolService = require(Services:WaitForChild("BoxToolService"))
local World = Services.Parent:WaitForChild("World")
local ArtKit = require(World:WaitForChild("ArtKit"))
local BuildKit = require(World:WaitForChild("BuildKit"))
local PrizeFall = require(World:WaitForChild("PrizeFall"))

type SpawnedBox = {
	Id: string,
	LocalX: number,
	LocalY: number,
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
local BED_Y = 4.25 -- top of the prize bed
local CAPSULE_REST_Y = CABINET_FLOOR_Y - BED_Y
local CAPSULE_HEIGHT = 1.55
local PRIZE_SPACING = 1.95 -- centre to centre, so solid crates don't clip into each other

local SpawnedBoxes: { [Player]: { SpawnedBox } } = {}
local BusyPlayers: { [Player]: number } = {}
local MissStreak: { [Player]: number } = {}
local ActiveDropToken: { [Player]: number } = {}
local ActiveClawSessions: { [Player]: { Root: BasePart, Died: RBXScriptConnection } } = {}
local Started = false

local rng = Random.new()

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

-- Themed crate art for this machine, or nil when it uses capsules (no art yet, or it failed to load)
local function getCrateArt(subRosterId: string?): ArtConfig.RosterArt?
	local art = ArtConfig.GetRosterArt(subRosterId)
	return if art and ArtKit.Has(art.Crate) then art else nil
end

-- Resting pose of a prize: capsules tumble loosely, crates stand upright facing the player
local function getRestCF(baseCF: CFrame, localX: number, localZ: number, art: ArtConfig.RosterArt?): CFrame
	if art then
		return baseCF
			* CFrame.new(localX, BED_Y + art.CrateRestY, localZ)
			* CFrame.Angles(0, rng:NextNumber(-0.25, 0.25), 0)
	end
	return baseCF
		* CFrame.new(localX, CABINET_FLOOR_Y, localZ)
		* CFrame.Angles(rng:NextNumber(-0.35, 0.35), rng:NextNumber(0, math.pi * 2), rng:NextNumber(-0.35, 0.35))
end

-- Distance from a bed spot to the nearest other prize; -1 when the spot is inside the chute corner
local function getClearance(x: number, z: number, list: { SpawnedBox }, skip: SpawnedBox?, isCrate: boolean): number
	local chuteExcl = ClawCfg.ChuteExclusionRadius + (if isCrate then 0.45 else 0) -- crates clear the chute box
	if math.sqrt((x - CHUTE_LOCAL_X) ^ 2 + (z - CHUTE_LOCAL_Z) ^ 2) < chuteExcl then
		return -1
	end
	local nearest = math.huge
	for _, other in list do
		if other ~= skip then
			nearest = math.min(nearest, math.sqrt((x - other.LocalX) ^ 2 + (z - other.LocalZ) ^ 2))
		end
	end
	return nearest
end

local function updateStackAccess(boxes: { SpawnedBox }, width: number, bed: number)
	local highest = bed
	for _, box in boxes do
		highest = math.max(highest, box.LocalY)
		local covered = false
		for _, other in boxes do
			if other.LocalY > box.LocalY + 0.01
				and math.abs(box.LocalX - other.LocalX) < width
				and math.abs(box.LocalZ - other.LocalZ) < width then
				covered = true
				break
			end
		end
		box.Part:SetAttribute("Covered", covered)
	end
	local folder = boxes[1] and boxes[1].Part.Parent
	if folder then
		folder:SetAttribute("StackHeight", highest - bed)
	end
end

-- Prize from the Blender kit. The BoxId part is the crate, or the white capsule bottom with the tinted top
-- as its child. All pieces share one pivot, so the client moves them with PivotTo.
local function makeBoxPart(
	parent: Instance,
	boxId: string,
	worldCF: CFrame,
	accentColor: Color3,
	art: ArtConfig.RosterArt?,
	tierId: MachineConfig.TierId
): BasePart
	local crate = if art then ArtKit.PlaceCrate(art.Crate, tierId, parent, worldCF, { Name = boxId }, 8) else nil
	if art and crate then
		crate:SetAttribute("BoxId", boxId)
		return crate
	end
	local part: BasePart = ArtKit.Place("Capsule_Bottom", parent, worldCF, { Name = boxId })
		or BuildKit.ball(parent, boxId, BOX_SIZE.X, worldCF, accentColor, { Collide = false })
	part:SetAttribute("BoxId", boxId)
	local top = ArtKit.Place("Capsule_Top", part, worldCF, { Color = accentColor })
	ArtKit.ApplyCrateTier(part, tierId, 8)
	if top and tierId ~= "Normal" then
		local tier = MachineConfig.Tiers[MachineConfig.NormalizeTierId(tierId)]
		top.Color = tier.PrimaryColor
		top.Material = Enum.Material.Metal
		top.Reflectance = 0.25
	end
	return part
end

local function ensureClawVisuals(plot: PlotService.PlotRecord, player: Player, prizeHeight: number)
	local baseCF = plot.MachineCF

	-- Ensure gantry/claw visual rig exists inside cabinet
	if not plot.ClawFolder:FindFirstChild("ClawRig") then
		local rig = Instance.new("Model")
		rig.Name = "ClawRig"
		rig.Parent = plot.ClawFolder

		local extraH = tonumber(plot.ClawFolder:GetAttribute("ClawHeightOffset")) or 0
		local railCF = baseCF * CFrame.new(0, 11.4 + extraH, 0)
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

		local carriageCF = baseCF * CFrame.new(0, 11.0 + extraH, 0)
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

		local baseIdleY = BED_Y + prizeHeight + 2.05 + extraH * 0.72
		local idleRopeLen = math.max(0.25, (11.0 + extraH) - (baseIdleY + 0.45))
		local headCF = baseCF * CFrame.new(0, baseIdleY + idleRopeLen * 0.10, 0) -- rope shortened 10% (as ClawController)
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
			Vector3.new(2.2 * ClawCfg.PrizeZoneScale, 0.35, 2.2 * ClawCfg.PrizeZoneScale),
			chuteCF,
			Color3.fromRGB(16, 18, 30),
			{ Collide = false }
		)
		local rim = BuildKit.part(
			chute,
			"ChuteRim",
			Vector3.new(2.48 * ClawCfg.PrizeZoneScale, 0.22, 2.48 * ClawCfg.PrizeZoneScale),
			chuteCF * CFrame.new(0, 0.14, 0),
			BuildKit.Palette.Gold,
			{ Collide = false }
		)
		rim.Material = Enum.Material.Neon
		rim.Transparency = 0.28

		local innerWell = BuildKit.part(
			chute,
			"ChuteWell",
			Vector3.new(1.85 * ClawCfg.PrizeZoneScale, 0.16, 1.85 * ClawCfg.PrizeZoneScale),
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
			prompt.UIOffset = Vector2.new(0, -40)
			prompt:SetAttribute("OwnerUserId", player.UserId)
			prompt.Parent = deck
		else
			existingPrompt.UIOffset = Vector2.new(0, -40)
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
			prompt.UIOffset = Vector2.new(0, 40)
			prompt.Parent = deck
			machinePrompt = prompt
		end
		local mp = machinePrompt :: ProximityPrompt
		mp.UIOffset = Vector2.new(0, 40)
		mp:SetAttribute("OwnerUserId", player.UserId)
	end
end

function ClawService.RespawnBoxes(player: Player)
	local plot = PlotService.GetPlayerPlot(player)
	local data = DataService.GetData(player)
	if not plot or not data then
		return
	end

	ActiveDropToken[player] = (ActiveDropToken[player] or 0) + 1
	local art = getCrateArt(data.CurrentMachine.SubRosterId)
	local prizeHeight = if art then art.CrateHeight else CAPSULE_HEIGHT
	ensureClawVisuals(plot, player, prizeHeight)

	local existingFolder = plot.ClawFolder:FindFirstChild("Boxes")
	if existingFolder then
		existingFolder:Destroy()
	end

	local boxesFolder = Instance.new("Folder")
	boxesFolder.Name = "Boxes"

	local machine = data.CurrentMachine
	-- The client sizes the claw's drop, lift and carry heights from these
	boxesFolder:SetAttribute("PrizeHeight", prizeHeight)
	boxesFolder:SetAttribute("PrizeRestY", if art then art.CrateRestY else CAPSULE_REST_Y)
	boxesFolder.Parent = plot.ClawFolder
	local accent = MachineConfig.GetAccentColor(machine.PoolId, machine.SubRosterId)
	local baseCF = plot.MachineCF

	local list: { SpawnedBox } = {}
	local count = math.max(0, math.floor(machine.BoxesRemaining))

	for i = 1, count do
		local localX = 0
		local localZ = 0
		local roomiest = -1
		-- Space boxes cleanly inside the glass and away from the deposit chute corner. A crowded machine
		-- settles for the roomiest spot found.
		for _ = 1, 60 do
			local candX = rng:NextNumber(-BOX_AREA_HALF_X, BOX_AREA_HALF_X)
			local candZ = rng:NextNumber(-BOX_AREA_HALF_Z, BOX_AREA_HALF_Z)
			local nearest = getClearance(candX, candZ, list, nil, art ~= nil)
			if nearest > roomiest then
				roomiest, localX, localZ = nearest, candX, candZ
			end
			if nearest >= PRIZE_SPACING then
				break
			end
		end

		local worldCF = getRestCF(baseCF, localX, localZ, art)
		local boxId = "Box_" .. tostring(i) .. "_" .. HttpService:GenerateGUID(false):sub(1, 6)
		local part = makeBoxPart(boxesFolder, boxId, worldCF, accent, art, machine.TierId)
		table.insert(list, {
			Id = boxId,
			LocalX = localX,
			LocalY = BED_Y + (if art then art.CrateRestY else CAPSULE_REST_Y),
			LocalZ = localZ,
			Part = part,
		})
	end

	SpawnedBoxes[player] = list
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

local function gradeGrab(distanceSq: number): string
	if distanceSq <= ClawCfg.PerfectGrabRadius ^ 2 then
		return "Perfect"
	elseif distanceSq <= ClawCfg.GoodGrabRadius ^ 2 then
		return "Good"
	end
	return "Ordinary"
end

local function isCrowded(target: SpawnedBox, boxes: { SpawnedBox }): boolean
	for _, other in boxes do
		if
			other ~= target
			and (target.LocalX - other.LocalX) ^ 2 + (target.LocalZ - other.LocalZ) ^ 2 <= ClawCfg.CrowdedDistance ^ 2
		then
			return true
		end
	end
	return false
end

local function computeVoltageDropChance(voltage: number, quality: string?): number
	-- Linear slope from (VoltageRef=13, 0.30) to (VoltageMax=20, 0.10)
	local refSpan = math.max(1, ClawCfg.VoltageMax - ClawCfg.VoltageRef)
	local slope = (ClawCfg.DropChanceAtRef - ClawCfg.DropChanceAtMax) / refSpan
	local chance = ClawCfg.DropChanceAtMax + ((ClawCfg.VoltageMax - voltage) * slope)
	local multiplier = if quality == "Ordinary" then ClawCfg.OrdinarySlipMultiplier else 1
	return math.clamp(chance * multiplier, 0.05, 0.9)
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
		if box.Part:GetAttribute("Covered") then
			continue
		end
		local dx = targetX - box.LocalX
		local dz = targetZ - box.LocalZ
		local dSq = (dx * dx) + (dz * dz)
		if dSq < closestDistSq then
			closestDistSq = dSq
			closestIdx = i
		end
	end

	local hit = false
	local grabQuality: string? = nil
	local grabbedBox: SpawnedBox? = nil
	if closestIdx and math.sqrt(closestDistSq) <= GRAB_RADIUS then
		hit = true
		grabbedBox = boxes[closestIdx]
		-- Grade the visible dots before rail clamping. A crate's mesh center can
		-- differ from its hanging pivot, even when it is resting on the bed.
		local center = plot.MachineCF:PointToObjectSpace(grabbedBox.Part.Position)
		local dx = aimLocalX + swayX - center.X
		local dz = aimLocalZ + swayZ - center.Z
		grabQuality = gradeGrab(dx * dx + dz * dz)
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
	local fallPath: PrizeFall.Path? = nil

	-- Guaranteed holds bypass both the slip roll and the chute bounce.
	if hit and not wasTutorial and grabQuality ~= "Perfect" then
		local voltage = rollHiddenVoltage(player, machine.TierId)
		if grabbedBox and isCrowded(grabbedBox, boxes) then
			voltage -= ClawCfg.CrowdedVoltagePenalty
		end
		local forcedSlip = voltage < 1
		local dropChance = if forcedSlip then 1 else computeVoltageDropChance(voltage, grabQuality)
		if forcedSlip or rng:NextNumber(0, 1) < dropChance then
			local maxDropWindow = returnDuration * (if forcedSlip then 1 else ClawCfg.DropWindowMultiplier)
			local dropAtTime = rng:NextNumber(0.08, maxDropWindow)
			-- If the random release time is after deposit, forget the drop attempt
			if dropAtTime <= returnDuration then
				local frac = math.clamp(dropAtTime / returnDuration, 0.08, 0.96)
				-- Keep the rolled distance and chute odds. Invert the carriage's
				-- smoothstep so the prongs actually reach this point at release.
				local lx = targetX + dxChute * frac
				local lz = targetZ + dzChute * frac
				slipFraction = 0.5 - math.sin(math.asin(1 - 2 * frac) / 3)
				landLocalX = lx
				landLocalZ = lz

				local cdx = lx - CHUTE_LOCAL_X
				local cdz = lz - CHUTE_LOCAL_Z
				local depositHalf = ClawCfg.ChuteDepositHalfSize * ClawCfg.PrizeZoneScale
				-- Guaranteed deposit if the slipped box/crate collides with the deposit point
				if
					(math.abs(cdx) <= depositHalf and math.abs(cdz) <= depositHalf)
					or (
						math.sqrt((cdx * cdx) + (cdz * cdz)) <= ClawCfg.ChuteBounceRadius * ClawCfg.PrizeZoneScale
						and rng:NextNumber(0, 1) < ClawCfg.ChuteBounceChance
					)
				then
					chuteBounceWin = true
				else
					slippedEarly = true
				end
			end
		end
	end

	local newInstanceId: string? = nil
	local depositRevealDelay: number? = nil
	local grabbedBoxId: string? = nil
	local baseCF = plot.MachineCF

	if hit and grabbedBox and closestIdx then
		grabbedBoxId = grabbedBox.Id
		local boxPart = grabbedBox.Part
		local art = getCrateArt(machine.SubRosterId)
		local bed = BED_Y + (if art then art.CrateRestY else CAPSULE_REST_Y)
		local height = if art then art.CrateHeight else CAPSULE_HEIGHT
		local width = if art then math.max(boxPart.Size.X, boxPart.Size.Z) else BOX_SIZE.X

		if slippedEarly and landLocalX and landLocalZ and slipFraction then
			MissStreak[player] = (MissStreak[player] or 0) + 1
			local others = {}
			local highest = bed
			for _, other in boxes do
				if other ~= grabbedBox then
					table.insert(others, Vector3.new(other.LocalX, other.LocalY, other.LocalZ))
					highest = math.max(highest, other.LocalY)
				end
			end
			local releaseY = math.max(highest + height + 0.55, grabbedBox.LocalY + 0.55)
			local speed = 6 * slipFraction * (1 - slipFraction) / returnDuration
			local drift = Vector3.new(dxChute, 0, dzChute) * math.min(speed * 0.3, 3.6 / math.max(distToChute, 0.01))
			local path = PrizeFall.simulate(
				Vector3.new(landLocalX, releaseY, landLocalZ), drift - Vector3.yAxis * 2,
				bed, height, width, others, BOX_AREA_HALF_X, BOX_AREA_HALF_Z,
				ClawCfg.ChuteDepositHalfSize * ClawCfg.PrizeZoneScale
			)
			fallPath = path
			local landed = path.Points[#path.Points]
			grabbedBox.LocalX, grabbedBox.LocalY, grabbedBox.LocalZ = landed.X, landed.Y, landed.Z
			local settleDelay = 1.45 + returnDuration * slipFraction + (#path.Points - 1) * path.Step
			BusyPlayers[player] = math.max(now + animCooldown, now + settleDelay)
			local targetCF = baseCF * CFrame.new(landed)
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
					updateStackAccess(boxes, width, bed)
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
			updateStackAccess(boxes, width, bed)
			local destroyDelay = 1.43 + returnDuration + 0.45
			depositRevealDelay = 1.43 + returnDuration + (if chuteBounceWin then 0.46 else 0.28)
			task.delay(destroyDelay, function()
				if boxPart and boxPart.Parent then
					boxPart:Destroy()
				end
			end)

			local instanceId = "fig_" .. HttpService:GenerateGUID(false):sub(1, 10)
			newInstanceId = instanceId
			data.Inventory[instanceId] = {
				InstanceId = instanceId,
				ObtainedAt = os.time(),
				Unopened = true,
				PoolId = machine.PoolId,
				SubRosterId = machine.SubRosterId,
				TierId = machine.TierId,
			}
		end
	else
		MissStreak[player] = (MissStreak[player] or 0) + 1
	end

	if newInstanceId and depositRevealDelay then
		BoxToolService.DelayTool(player, newInstanceId, depositRevealDelay)
	end
	ShowroomService.PushState(player, data)

	-- Note: hidden voltage and drop chance are intentionally omitted from the response
	return {
		Ok = true,
		Hit = hit,
		GrabQuality = grabQuality,
		SlippedEarly = slippedEarly,
		ChuteBounceWin = chuteBounceWin,
		WasTutorial = wasTutorial,
		TargetLocalX = targetX,
		TargetLocalZ = targetZ,
		GrabbedBoxId = grabbedBoxId,
		ReturnDuration = returnDuration,
		SlipFraction = slipFraction,
		FallPath = fallPath,
		LandLocalX = landLocalX,
		LandLocalZ = landLocalZ,
		PoolId = machine.PoolId,
		SubRosterId = machine.SubRosterId,
		InstanceId = newInstanceId,
		TierId = machine.TierId,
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
	local startTries = MachineConfig.GetBaseTries(machine.TierId)
	local chancePct = GameConfig.GetBonusTryChancePercent(data)
	local bonusAmt = GameConfig.GetBonusTryAmount(data)
	if chancePct > 0 and bonusAmt > 0 and rng:NextNumber(0, 100) < chancePct then
		startTries += bonusAmt
	end
	data.Tokens -= cost
	machine.BoxesRemaining = tier.BoxCount
	machine.TriesRemaining = startTries
	machine.MaxTries = startTries

	ClawService.RespawnBoxes(player)
	ShowroomService.PushState(player, data)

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

	local crate = Shared.CrateConfig.Get(item)
	local fig = if item.FigureId then FigureConfig.GetById(item.FigureId) else nil
	local sellValue, displayName
	if crate then
		sellValue, displayName = crate.SellValue, crate.Name
	elseif fig and not item.Unopened then
		local tierId = MachineConfig.NormalizeTierId(item.TierId)
		local tierPrefix = if tierId ~= "Normal" then MachineConfig.Tiers[tierId].DisplayName .. " " else ""
		sellValue = MachineConfig.GetFigureSellValue(fig.SellValue, tierId)
		displayName = tierPrefix .. fig.DisplayName
	else
		return { Ok = false, Error = "Unknown inventory item." }
	end
	data.Inventory[instanceId] = nil
	data.Cash += sellValue
	data.TotalCashEarned += sellValue

	ShowroomService.PushState(player, data)

	return {
		Ok = true,
		SoldFor = sellValue,
		DisplayName = displayName,
		NewCash = data.Cash,
		Message = ("Sold %s for %s!"):format(displayName, Format.Cash(sellValue)),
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
	-- The machine being replaced is the one the roster recover button can bring back
	data.PreviousMachine = {
		PoolId = data.CurrentMachine.PoolId,
		SubRosterId = data.CurrentMachine.SubRosterId,
		TierId = data.CurrentMachine.TierId,
	}
	local startTries = MachineConfig.GetBaseTries(tierId)
	local chancePct = GameConfig.GetBonusTryChancePercent(data)
	local bonusAmt = GameConfig.GetBonusTryAmount(data)
	if chancePct > 0 and bonusAmt > 0 and rng:NextNumber(0, 100) < chancePct then
		startTries += bonusAmt
	end
	data.CurrentMachine = {
		PoolId = poolId,
		SubRosterId = subRosterId,
		TierId = tierId,
		BoxesRemaining = tier.BoxCount,
		TriesRemaining = startTries,
		MaxTries = startTries,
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

	ShowroomService.PushState(player, data)
end

local function handleRerollMachine(player: Player)
	local data = DataService.GetData(player)
	if not data then
		return { Ok = false, Error = "Data not loaded." }
	end

	-- Weighted roll over the rosters unlocked so far
	local unlocked = table.move(MachineConfig.RosterProgression, 1, data.RosterLevel, 1, {})
	local picked = weightedPick(unlocked, function(r)
		return r.RollWeight
	end)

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

	local constructCost = MachineConfig.GetConstructCost(picked.PoolId, picked.SubRosterId, pickedTier.Id)
	data.PendingRoll = {
		PoolId = picked.PoolId,
		SubRosterId = picked.SubRosterId,
		TierId = pickedTier.Id,
		ConstructCost = constructCost,
	}

	ShowroomService.PushState(player, data)

	return {
		Ok = true,
		PendingRoll = data.PendingRoll,
		DisplayName = MachineConfig.GetMachineDisplayName(picked.PoolId, picked.SubRosterId, pickedTier.Id),
		Message = ("Rolled %s (%s to build)!"):format(
			MachineConfig.GetMachineDisplayName(picked.PoolId, picked.SubRosterId, pickedTier.Id),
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

-- Rebuilds the machine that was replaced last, fully stocked. Costs tokens for now (see GameConfig.RecoverTokenCost).
local function handleRecoverMachine(player: Player)
	local data = DataService.GetData(player)
	if not data then
		return { Ok = false, Error = "Data not loaded." }
	end
	local previous = data.PreviousMachine
	if not previous or not MachineConfig.IsValidMachine(previous.PoolId, previous.SubRosterId, previous.TierId) then
		return { Ok = false, Error = "No previous machine to recover yet!" }
	end
	local cost = GameConfig.RecoverTokenCost
	if data.Tokens < cost then
		return { Ok = false, Error = ("Need %d Tokens to recover (you have %d)."):format(cost, data.Tokens) }
	end

	data.Tokens -= cost
	local pending = data.PendingRoll -- recovering is not building: keep the rolled hologram
	applyMachineSwap(player, data, previous.PoolId, previous.SubRosterId, previous.TierId, false)
	data.PendingRoll = pending
	ShowroomService.PushState(player, data)

	return {
		Ok = true,
		Message = ("Recovering %s!"):format(
			MachineConfig.GetMachineDisplayName(previous.PoolId, previous.SubRosterId, previous.TierId)
		),
	}
end

local function handleUpgradeRoster(player: Player)
	local data = DataService.GetData(player)
	if not data then
		return { Ok = false, Error = "Data not loaded." }
	end
	local nextRoster, cost = MachineConfig.GetNextRosterUpgrade(data.RosterLevel)
	if not nextRoster then
		return { Ok = false, Error = "Every roster is unlocked!" }
	end
	local name = MachineConfig.GetMachineDisplayName(nextRoster.PoolId, nextRoster.SubRosterId)
	if data.Cash < cost then
		return { Ok = false, Error = ("Need %s to unlock %s!"):format(Format.Cash(cost), name) }
	end

	data.Cash -= cost
	data.RosterLevel += 1
	ShowroomService.PushState(player, data)
	return { Ok = true, Message = ("Unlocked the %s roster! Roll to find it."):format(name) }
end

local function releaseClawPlayer(player: Player)
	local session = ActiveClawSessions[player]
	if not session then
		return
	end
	ActiveClawSessions[player] = nil
	session.Died:Disconnect()
	if session.Root.Parent then
		session.Root.Anchored = false
	end
end

local function handleSetClawMode(player: Player, enabled: any, ...: any)
	if type(enabled) ~= "boolean" or select("#", ...) ~= 0 then
		return { Ok = false, Error = "Invalid claw mode request." }
	end
	if not enabled then
		releaseClawPlayer(player)
		return { Ok = true }
	end

	local plot = PlotService.GetPlayerPlot(player)
	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	local deck = if plot then plot.ClawFolder:FindFirstChild("ControlDeck") else nil
	local prompt = if deck then deck:FindFirstChild("ClawPrompt") else nil
	if not plot or not char or not hum or hum.Health <= 0 or not root or not root:IsA("BasePart") then
		return { Ok = false, Error = "Your character or machine is unavailable." }
	end
	if
		not deck
		or not deck:IsA("BasePart")
		or not prompt
		or not prompt:IsA("ProximityPrompt")
		or not prompt.Enabled
		or prompt:GetAttribute("OwnerUserId") ~= player.UserId
	then
		return { Ok = false, Error = "Your machine is unavailable." }
	end
	local distance = (root.Position - deck.Position).Magnitude
	if not Remotes.isFiniteNumber(distance) or distance > prompt.MaxActivationDistance + 2 then
		return { Ok = false, Error = "Walk up to your claw machine first!" }
	end
	local active = ActiveClawSessions[player]
	if active and active.Root == root then
		return { Ok = true }
	end
	releaseClawPlayer(player)
	if root.Anchored then
		return { Ok = false, Error = "Your character is busy." }
	end

	-- Place and immobilize on the server so every client sees the player in front of the cabinet.
	char:PivotTo(plot.MachineCF * CFrame.new(0, 3, -9.5) * CFrame.Angles(0, math.pi, 0))
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	root.Anchored = true
	ActiveClawSessions[player] = {
		Root = root,
		Died = hum.Died:Connect(function()
			releaseClawPlayer(player)
		end),
	}
	return { Ok = true }
end

function ClawService.Start()
	if Started then
		return
	end
	Started = true

	RemoteService.OnFunction(Remotes.FunctionNames.SetClawMode, handleSetClawMode, 1.0, 8)
	RemoteService.OnFunction(Remotes.FunctionNames.DropClaw, handleDropClaw, 1.0, 2)
	RemoteService.OnFunction(Remotes.FunctionNames.RefillMachine, handleRefillMachine, 1.0, 3)
	RemoteService.OnFunction(Remotes.FunctionNames.SellFigure, handleSellFigure, 0.5, 5)
	RemoteService.OnFunction(Remotes.FunctionNames.RerollMachine, handleRerollMachine, 0.5, 4)
	RemoteService.OnFunction(Remotes.FunctionNames.ConstructMachine, handleConstructMachine, 1.0, 2)
	RemoteService.OnFunction(Remotes.FunctionNames.DirectSelectMachine, handleDirectSelectMachine, 1.0, 2)
	RemoteService.OnFunction(Remotes.FunctionNames.RecoverMachine, handleRecoverMachine, 1.0, 1)
	RemoteService.OnFunction(Remotes.FunctionNames.UpgradeRoster, handleUpgradeRoster, 0.5, 2)

	Players.PlayerRemoving:Connect(function(player: Player)
		releaseClawPlayer(player)
		SpawnedBoxes[player] = nil
		BusyPlayers[player] = nil
		MissStreak[player] = nil
		ActiveDropToken[player] = nil
	end)
	local function watchCharacter(player: Player)
		player.CharacterRemoving:Connect(function()
			releaseClawPlayer(player)
		end)
	end
	Players.PlayerAdded:Connect(watchCharacter)
	for _, player in Players:GetPlayers() do
		watchCharacter(player)
	end
end

return ClawService

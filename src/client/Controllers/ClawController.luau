--!strict

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local FigureConfig = Shared.FigureConfig
local Format = Shared.Format
local GameConfig = Shared.GameConfig
local MachineConfig = Shared.MachineConfig
local Remotes = Shared.Remotes
local UI = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FwjelaaUI")
local Theme = require(UI:WaitForChild("FwjelaaUITheme"))
local ClawView = require(script.Parent.Parent:WaitForChild("Views"):WaitForChild("ClawView"))
local SoundJuiceController = require(script.Parent:WaitForChild("SoundJuiceController"))

local ClawController = {}

local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera

local ClawCfg = GameConfig.Claw
local BOX_AREA_HALF_X = ClawCfg.BoxAreaHalfX
local BOX_AREA_HALF_Z = ClawCfg.BoxAreaHalfZ
local CHUTE_LOCAL_X = ClawCfg.ChuteLocalX
local CHUTE_LOCAL_Z = ClawCfg.ChuteLocalZ
local CABINET_FLOOR_Y = 4.95
local TOP_Y = 11.0
local IDLE_HEAD_Y = 9.25

local AssignedPlotIndex: number? = nil
local LatestData: { [string]: any }? = nil
local InClawMode = false
local IsDropping = false
local AimX = 0 -- -1..1
local AimZ = 0 -- -1..1

-- Damped 2D pendulum sway state
local SwayAngleX = 0
local SwayAngleZ = 0
local SwayVelX = 0
local SwayVelZ = 0
local PrevCarriageVelX = 0
local PrevCarriageVelZ = 0

local HoldLeft = false
local HoldRight = false
local HoldUp = false
local HoldDown = false

local View: ClawView.Refs? = nil
local BaseCameraCF: CFrame? = nil
local AimFolder: Folder? = nil
local AimBeam: Part? = nil
local AimReticle: Part? = nil
local ChuteBeacon: Part? = nil
local LastSlipSparkAt = 0

local OnToast: ((text: string, color: Color3?) -> ())? = nil
local OnModeChanged: ((inClawMode: boolean) -> ())? = nil

local COLOR_LOCK = Color3.fromHex("#3DFFA2")
local COLOR_AIM = Color3.fromHex("#4CE8FF")
local COLOR_GOLD = Color3.fromHex("#FFCC33")
local COLOR_SLIP = Color3.fromHex("#FF6B8A")

function ClawController.SetOnToast(cb: (text: string, color: Color3?) -> ())
	OnToast = cb
end

function ClawController.SetOnModeChanged(cb: (inClawMode: boolean) -> ())
	OnModeChanged = cb
end

function ClawController.SetPlotIndex(index: number?)
	AssignedPlotIndex = index
end

local function getPlotModel(): Model?
	if not AssignedPlotIndex then
		return nil
	end
	local plots = Workspace:FindFirstChild("Plots")
	if not plots then
		return nil
	end
	local m = plots:FindFirstChild("Plot_" .. tostring(AssignedPlotIndex))
	if m and m:IsA("Model") then
		return m
	end
	return nil
end

local function getCabinetBaseCF(plot: Model): CFrame?
	local basePad = plot:FindFirstChild("BasePad")
	if not basePad or not basePad:IsA("BasePart") then
		return nil
	end
	-- BasePad sits at origin * CFrame.new(0, 0.25, 0)
	local origin = basePad.CFrame * CFrame.new(0, -0.25, 0)
	return origin * CFrame.new(0, 0.5, -13)
end

-- Hub height at the bottom of the drop: puts a resting capsule (centre y 4.95) between the prongs
local CAPSULE_HANG = 1.25
local DROP_BOTTOM_Y = 4.95 + CAPSULE_HANG

local function getSwayOffset(cableLen: number, angX: number, angZ: number): (number, number)
	local maxOff = ClawCfg.SwayMaxOffsetStuds
	local ox = math.clamp(math.sin(angX) * cableLen, -maxOff, maxOff)
	local oz = math.clamp(math.sin(angZ) * cableLen, -maxOff, maxOff)
	return ox, oz
end

local function stepPendulum(dt: number, accelX: number, accelZ: number, stiffness: number?, damping: number?)
	local k = stiffness or 24
	local c = damping or 5.5
	local clampedDt = math.min(dt, 0.05)

	-- Acceleration kicks the pendulum opposite the carriage direction
	local forceX = (-accelX * 0.032) - (k * SwayAngleX) - (c * SwayVelX)
	local forceZ = (-accelZ * 0.032) - (k * SwayAngleZ) - (c * SwayVelZ)

	SwayVelX += forceX * clampedDt
	SwayVelZ += forceZ * clampedDt
	SwayAngleX = math.clamp(SwayAngleX + (SwayVelX * clampedDt), -0.45, 0.45)
	SwayAngleZ = math.clamp(SwayAngleZ + (SwayVelZ * clampedDt), -0.45, 0.45)

	-- Snap tiny residual oscillations to dead-zero so stationary drops go perfectly straight
	if math.abs(accelX) < 0.01 and math.abs(SwayAngleX) < 0.002 and math.abs(SwayVelX) < 0.01 then
		SwayAngleX = 0
		SwayVelX = 0
	end
	if math.abs(accelZ) < 0.01 and math.abs(SwayAngleZ) < 0.002 and math.abs(SwayVelZ) < 0.01 then
		SwayAngleZ = 0
		SwayVelZ = 0
	end
end

local function destroyAimVisuals()
	if AimFolder then
		AimFolder:Destroy()
		AimFolder = nil
	end
	AimBeam = nil
	AimReticle = nil
	ChuteBeacon = nil
end

local function ensureAimVisuals(plot: Model)
	if AimFolder and AimFolder.Parent then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "ClawAimVisuals"
	folder.Parent = Workspace
	AimFolder = folder

	local beam = Instance.new("Part")
	beam.Name = "AimBeam"
	beam.Anchored = true
	beam.CanCollide = false
	beam.CanQuery = false
	beam.CanTouch = false
	beam.Material = Enum.Material.Neon
	beam.Color = COLOR_AIM
	beam.Transparency = 0.62
	beam.Size = Vector3.new(0.08, 3.5, 0.08)
	beam.Parent = folder
	AimBeam = beam

	local reticle = Instance.new("Part")
	reticle.Name = "AimReticle"
	reticle.Shape = Enum.PartType.Cylinder
	reticle.Anchored = true
	reticle.CanCollide = false
	reticle.CanQuery = false
	reticle.CanTouch = false
	reticle.Material = Enum.Material.Neon
	reticle.Color = COLOR_AIM
	reticle.Transparency = 0.32
	reticle.Size = Vector3.new(0.06, ClawCfg.GrabRadius * 1.9, ClawCfg.GrabRadius * 1.9)
	reticle.Parent = folder
	AimReticle = reticle

	local beacon = Instance.new("Part")
	beacon.Name = "ChuteBeacon"
	beacon.Shape = Enum.PartType.Cylinder
	beacon.Anchored = true
	beacon.CanCollide = false
	beacon.CanQuery = false
	beacon.CanTouch = false
	beacon.Material = Enum.Material.Neon
	beacon.Color = COLOR_GOLD
	beacon.Transparency = 0.45
	beacon.Size = Vector3.new(0.07, 2.5, 2.5)
	beacon.Parent = folder
	ChuteBeacon = beacon

	local _ = plot
end

local function isHeadOverAnyBox(plot: Model, baseCF: CFrame, headX: number, headZ: number): boolean
	local clawFolder = plot:FindFirstChild("ClawMachine")
	local boxesFolder = if clawFolder then clawFolder:FindFirstChild("Boxes") else nil
	if not boxesFolder then
		return false
	end
	local headWorld = baseCF * CFrame.new(headX, CABINET_FLOOR_Y, headZ)
	local radiusSq = ClawCfg.GrabRadius * ClawCfg.GrabRadius
	for _, child in boxesFolder:GetChildren() do
		if child:IsA("BasePart") then
			local dx = headWorld.Position.X - child.Position.X
			local dz = headWorld.Position.Z - child.Position.Z
			if (dx * dx) + (dz * dz) <= radiusSq then
				return true
			end
		end
	end
	return false
end

local function updateAimVisuals(
	plot: Model,
	baseCF: CFrame,
	headX: number,
	headZ: number,
	headY: number,
	visible: boolean
)
	ensureAimVisuals(plot)
	local beam = AimBeam
	local reticle = AimReticle
	local beacon = ChuteBeacon
	if beam then
		beam.Transparency = if visible then 0.65 else 1
		if visible then
			local topY = headY - 0.55
			local floorY = CABINET_FLOOR_Y - 0.45
			local len = math.max(0.2, topY - floorY)
			beam.Size = Vector3.new(0.09, len, 0.09)
			beam.CFrame = baseCF * CFrame.new(headX, floorY + len * 0.5, headZ)
		end
	end
	if reticle then
		reticle.Transparency = if visible then 0.3 else 1
		if visible then
			local locked = isHeadOverAnyBox(plot, baseCF, headX, headZ)
			local pulse = 1 + math.sin(os.clock() * (if locked then 10 else 4)) * (if locked then 0.08 else 0.03)
			local diam = ClawCfg.GrabRadius * 1.9 * pulse
			reticle.Color = if locked then COLOR_LOCK else COLOR_AIM
			reticle.Size = Vector3.new(0.06, diam, diam)
			reticle.CFrame = baseCF
				* CFrame.new(headX, CABINET_FLOOR_Y - 0.44, headZ)
				* CFrame.Angles(0, 0, math.rad(90))
			if beam then
				beam.Color = if locked then COLOR_LOCK else COLOR_AIM
			end
		end
	end
	if beacon then
		beacon.Transparency = 0.38 + math.sin(os.clock() * 4.2) * 0.2
		local d = 2.45 + math.sin(os.clock() * 4.2) * 0.18
		beacon.Size = Vector3.new(0.07, d, d)
		beacon.CFrame = baseCF
			* CFrame.new(CHUTE_LOCAL_X, CABINET_FLOOR_Y - 0.32, CHUTE_LOCAL_Z)
			* CFrame.Angles(0, 0, math.rad(90))
	end
end

local function moveBoxPivot(part: BasePart, cf: CFrame)
	part:PivotTo(cf)
	for _, child in part:GetChildren() do
		if child:IsA("BasePart") then
			child:PivotTo(cf)
		end
	end
end

local function updateClawRigVisual(
	carriageX: number,
	carriageZ: number,
	headY: number,
	swayAngX: number?,
	swayAngZ: number?
): (number, number)
	local plot = getPlotModel()
	if not plot then
		return carriageX, carriageZ
	end
	local baseCF = getCabinetBaseCF(plot)
	local clawFolder = plot:FindFirstChild("ClawMachine")
	local rig = if clawFolder then clawFolder:FindFirstChild("ClawRig") else nil
	if not baseCF or not rig then
		return carriageX, carriageZ
	end

	local angX = swayAngX or 0
	local angZ = swayAngZ or 0
	local cableLen = math.max(0.25, TOP_Y - (headY + 0.45))
	local ox, oz = getSwayOffset(cableLen, angX, angZ)
	local headX = carriageX + ox
	local headZ = carriageZ + oz

	local rail = rig:FindFirstChild("XRail") :: BasePart?
	local carriage = rig:FindFirstChild("Carriage") :: BasePart?
	local cable = rig:FindFirstChild("Cable") :: BasePart?
	local head = rig:FindFirstChild("ClawHead") :: BasePart?

	if rail then
		rail.CFrame = baseCF * CFrame.new(0, 11.4, carriageZ)
	end
	if carriage then
		carriage.CFrame = baseCF * CFrame.new(carriageX, TOP_Y, carriageZ)
	end
	if head then
		-- PivotTo: the mesh head's pivot is its hub, tilted lightly with pendulum sway
		local headCF = baseCF * CFrame.new(headX, headY, headZ) * CFrame.Angles(angZ * 0.85, 0, -angX * 0.85)
		head:PivotTo(headCF)
		local hitbox = head:FindFirstChild("GrabHitbox") :: BasePart?
		if hitbox then
			hitbox.CFrame = headCF * CFrame.new(0, -0.55, 0)
		end
	end
	if cable then
		local topPos = (baseCF * CFrame.new(carriageX, TOP_Y, carriageZ)).Position
		local botPos = (baseCF * CFrame.new(headX, headY + 0.45, headZ)).Position
		local span = topPos - botPos
		local len = math.max(0.25, span.Magnitude)
		local mid = (topPos + botPos) * 0.5
		local up = if len > 0.001 then span.Unit else Vector3.yAxis
		local right = up:Cross(Vector3.zAxis)
		if right.Magnitude < 0.001 then
			right = up:Cross(Vector3.xAxis)
		end
		right = right.Unit
		local back = right:Cross(up).Unit
		cable.Size = Vector3.new(0.18, len, 0.18)
		cable.CFrame = CFrame.fromMatrix(mid, right, up, back)
	end

	return headX, headZ
end

local function refreshClawHud()
	local view, data = View, LatestData
	if not view or not data or type(data.CurrentMachine) ~= "table" then
		return
	end
	local machine = data.CurrentMachine
	view.MachineName.Text = MachineConfig.GetMachineDisplayName(machine.PoolId, machine.SubRosterId, machine.TierId)
	view.Capsules.Text = ("%d CAPSULES"):format(tonumber(machine.BoxesRemaining) or 0)
	view.Tries.Text = ("%d TRIES"):format(tonumber(machine.TriesRemaining) or 0)
	view.Tutorial.Visible = data.TutorialGrabCompleted ~= true
	view.Refill.setText(("REFILL %d"):format(GameConfig.GetRefillTokenCost(machine.TierId)))
end

function ClawController.UpdateState(data: { [string]: any })
	LatestData = data
	refreshClawHud()
end

local function hideReveal()
	if View then
		View.Reveal.Visible = false
	end
end

local function showReveal(fig: FigureConfig.FigureDefinition, isNew: boolean)
	local view = View
	if not view then
		return
	end
	ClawView.setRarity(view, fig.Rarity)
	view.RevealName.Text = fig.DisplayName
	view.RevealIncome.Text = Format.CashPerSec(fig.BaseIncomePerSec)
		.. "  \u{2022}  Sell "
		.. Format.Cash(fig.SellValue)
	view.RevealNew.Visible = isNew
	view.Reveal.Visible = true
	if not Theme.isReducedMotion() then
		view.RevealScale.Scale = 0.6
		TweenService:Create(view.RevealScale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Scale = 1,
		}):Play()
	end
	if view.RevealRays.loop then
		view.RevealRays.loop:Play()
	end
end

local function setCharacterFrozen(frozen: boolean)
	local char = LocalPlayer.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if not char or not hum then
		return
	end
	hum.WalkSpeed = if frozen then 0 else 16
	hum.JumpPower = if frozen then 0 else 50
	-- Hide the avatar locally so hats and accessories never poke into the cabinet shot
	for _, part in char:GetDescendants() do
		if part:IsA("BasePart") then
			part.LocalTransparencyModifier = if frozen then 1 else 0
		end
	end
end

function ClawController.EnterClawMode()
	if InClawMode then
		return
	end
	local plot = getPlotModel()
	if not plot then
		if OnToast then
			OnToast("Your plot is still loading!", Theme.Roles.premium.bottom)
		end
		return
	end
	local baseCF = getCabinetBaseCF(plot)
	if not baseCF then
		return
	end

	InClawMode = true
	AimX = 0
	AimZ = 0
	SwayAngleX = 0
	SwayAngleZ = 0
	SwayVelX = 0
	SwayVelZ = 0
	PrevCarriageVelX = 0
	PrevCarriageVelZ = 0
	HoldLeft = false
	HoldRight = false
	HoldUp = false
	HoldDown = false

	setCharacterFrozen(true)
	ProximityPromptService.Enabled = false
	if OnModeChanged then
		OnModeChanged(true)
	end
	refreshClawHud()
	if View then
		View.Gui.Enabled = true
	end

	-- Hide plot sign arch locally while aiming so nothing ever obstructs the glass window
	for _, childName in { "SignBoard", "SignPostLeft", "SignPostRight" } do
		local p = plot:FindFirstChild(childName)
		if p and p:IsA("BasePart") then
			p.LocalTransparencyModifier = 1
			local labelGui = p:FindFirstChildOfClass("SurfaceGui")
			if labelGui then
				labelGui.Enabled = false
			end
		end
	end

	Camera.CameraType = Enum.CameraType.Scriptable
	-- Frame the glass cabinet cleanly from right in front of the window
	local camPos = baseCF * CFrame.new(0, 8.8, -11.2)
	local lookAt = baseCF * CFrame.new(0, 6.6, 0)
	local targetCF = CFrame.lookAt(camPos.Position, lookAt.Position)
	BaseCameraCF = targetCF
	TweenService:Create(Camera, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = targetCF,
	}):Play()
	ensureAimVisuals(plot)
end

function ClawController.ExitClawMode()
	if not InClawMode then
		return
	end
	InClawMode = false
	HoldLeft = false
	HoldRight = false
	HoldUp = false
	HoldDown = false

	local plot = getPlotModel()
	if plot then
		for _, childName in { "SignBoard", "SignPostLeft", "SignPostRight" } do
			local p = plot:FindFirstChild(childName)
			if p and p:IsA("BasePart") then
				p.LocalTransparencyModifier = 0
				local labelGui = p:FindFirstChildOfClass("SurfaceGui")
				if labelGui then
					labelGui.Enabled = true
				end
			end
		end
	end

	setCharacterFrozen(false)
	destroyAimVisuals()
	BaseCameraCF = nil
	ProximityPromptService.Enabled = true
	if OnModeChanged then
		OnModeChanged(false)
	end
	if View then
		View.Gui.Enabled = false
	end
	hideReveal()
	Camera.CameraType = Enum.CameraType.Custom
	Camera.FieldOfView = 70
end

function ClawController.ToggleClawMode()
	if InClawMode then
		ClawController.ExitClawMode()
	else
		ClawController.EnterClawMode()
	end
end

local function animateBoxFall(
	part: BasePart,
	baseCF: CFrame,
	startX: number,
	startY: number,
	startZ: number,
	landX: number,
	landY: number,
	landZ: number
)
	task.spawn(function()
		local dur = 0.32
		local t0 = os.clock()
		while os.clock() - t0 < dur do
			if not part.Parent then
				return
			end
			local a = math.clamp((os.clock() - t0) / dur, 0, 1)
			local gravityA = a * a
			local x = startX + (landX - startX) * a
			local y = startY + (landY - startY) * gravityA
			local z = startZ + (landZ - startZ) * a
			local spin = a * 2.2
			moveBoxPivot(part, baseCF * CFrame.new(x, y, z) * CFrame.Angles(spin * 0.4, spin, spin * 0.3))
			RunService.RenderStepped:Wait()
		end
		if part.Parent then
			moveBoxPivot(part, baseCF * CFrame.new(landX, landY, landZ))
		end
	end)
end

local function animateClawDrop(
	targetX: number,
	targetZ: number,
	grabbedBoxId: string?,
	returnDuration: number,
	slippedEarly: boolean,
	chuteBounceWin: boolean,
	slipFraction: number?,
	landLocalX: number?,
	landLocalZ: number?
)
	local plot = getPlotModel()
	local baseCF = if plot then getCabinetBaseCF(plot) else nil
	local clawFolder = if plot then plot:FindFirstChild("ClawMachine") else nil
	local boxesFolder = if clawFolder then clawFolder:FindFirstChild("Boxes") else nil
	local grabbedPart: BasePart? = if boxesFolder and grabbedBoxId
		then boxesFolder:FindFirstChild(grabbedBoxId) :: BasePart?
		else nil

	local startCarriageX = AimX * BOX_AREA_HALF_X
	local startCarriageZ = AimZ * BOX_AREA_HALF_Z
	local dropAngX = SwayAngleX
	local dropAngZ = SwayAngleZ

	-- 1. Brief horizontal settle toward drop spot
	local glideDur = 0.25
	local t0 = os.clock()
	while os.clock() - t0 < glideDur do
		local a = math.clamp((os.clock() - t0) / glideDur, 0, 1)
		local cx = startCarriageX + (targetX - startCarriageX) * a
		local cz = startCarriageZ + (targetZ - startCarriageZ) * a
		local angScale = 1 - a
		local hx, hz = updateClawRigVisual(cx, cz, IDLE_HEAD_Y, dropAngX * angScale, dropAngZ * angScale)
		if plot and baseCF then
			updateAimVisuals(plot, baseCF, hx, hz, IDLE_HEAD_Y, true)
		end
		RunService.RenderStepped:Wait()
	end

	-- Hide aim beam while dropping for clean action framing
	if plot and baseCF then
		updateAimVisuals(plot, baseCF, targetX, targetZ, IDLE_HEAD_Y, false)
	end

	-- 2. Drop down (locked to exact targetX/Z so center hitbox matches server)
	local downDur = 0.45
	t0 = os.clock()
	while os.clock() - t0 < downDur do
		local a = math.clamp((os.clock() - t0) / downDur, 0, 1)
		local y = IDLE_HEAD_Y + (DROP_BOTTOM_Y - IDLE_HEAD_Y) * a
		updateClawRigVisual(targetX, targetZ, y, 0, 0)
		RunService.RenderStepped:Wait()
	end

	-- Impact feedback at bottom of drop: juicy grab ring + sparks OR soft miss puff
	if baseCF then
		local grabWorldPos = (baseCF * CFrame.new(targetX, CABINET_FLOOR_Y - 0.1, targetZ)).Position
		if grabbedPart then
			SoundJuiceController.SpawnRing(grabWorldPos, COLOR_LOCK, 0.8, 3.2, 0.36)
			SoundJuiceController.SpawnBurst(grabWorldPos + Vector3.new(0, 0.5, 0), COLOR_GOLD, 10, 1.8, 0.24, 0.42, 1.6)
			SoundJuiceController.ClawFovPulse(-3.5, 0.08, 0.25)
			if BaseCameraCF then
				SoundJuiceController.ClawCameraShake(BaseCameraCF, 0.09, 0.16)
			end
		else
			SoundJuiceController.SpawnRing(grabWorldPos, COLOR_AIM, 0.5, 2.0, 0.28)
			SoundJuiceController.SpawnBurst(grabWorldPos, Color3.fromRGB(220, 232, 255), 5, 1.1, 0.18, 0.28, 0.7)
		end
	end

	-- Small grab pause for tension
	task.wait(if grabbedPart then 0.22 else 0.18)

	-- 3. Lift back up (carrying box if hit!)
	local upDur = 0.55
	t0 = os.clock()
	while os.clock() - t0 < upDur do
		local elapsed = os.clock() - t0
		local a = math.clamp(elapsed / upDur, 0, 1)
		local y = DROP_BOTTOM_Y + (IDLE_HEAD_Y - DROP_BOTTOM_Y) * a
		local liftSway = if grabbedPart then math.sin(elapsed * 14) * 0.035 * (1 - a) else 0
		local hx, hz = updateClawRigVisual(targetX, targetZ, y, liftSway, 0)
		if grabbedPart and grabbedPart.Parent and baseCF then
			moveBoxPivot(grabbedPart, baseCF * CFrame.new(hx, y - CAPSULE_HANG, hz))
		end
		RunService.RenderStepped:Wait()
	end

	-- 4. If we grabbed a prize, carry it toward the front-left deposit funnel
	if grabbedPart then
		local released = false
		local slipFrac = slipFraction or 1.0
		local tellLeadFrac = if returnDuration > 0
			then math.clamp(ClawCfg.SlipTellLeadSeconds / returnDuration, 0.05, 0.25)
			else 0.15

		t0 = os.clock()
		local lastX, lastZ = targetX, targetZ
		while os.clock() - t0 < returnDuration do
			local elapsed = os.clock() - t0
			local a = math.clamp(elapsed / returnDuration, 0, 1)
			local cx = targetX + (CHUTE_LOCAL_X - targetX) * a
			local cz = targetZ + (CHUTE_LOCAL_Z - targetZ) * a

			-- Cosmetic return sway + subtle slip tell right before an early release
			local swayX = math.sin(elapsed * 10) * 0.055 * (1 - a * 0.4)
			local swayZ = math.cos(elapsed * 8) * 0.035 * (1 - a * 0.4)
			if (slippedEarly or chuteBounceWin) and not released and a >= (slipFrac - tellLeadFrac) then
				swayX += math.sin(elapsed * 42) * 0.09
				if baseCF and os.clock() - LastSlipSparkAt > 0.06 then
					LastSlipSparkAt = os.clock()
					local tellPos = (baseCF * CFrame.new(cx, IDLE_HEAD_Y - 0.5, cz)).Position
					SoundJuiceController.SpawnBurst(tellPos, COLOR_SLIP, 3, 0.7, 0.14, 0.22, 0.4)
				end
			end

			local hx, hz = updateClawRigVisual(cx, cz, IDLE_HEAD_Y, swayX, swayZ)
			if plot and baseCF then
				updateAimVisuals(plot, baseCF, hx, hz, IDLE_HEAD_Y, false)
			end
			lastX, lastZ = cx, cz

			if not released then
				if (slippedEarly or chuteBounceWin) and a >= slipFrac then
					released = true
					if grabbedPart.Parent and baseCF then
						local dropStartY = IDLE_HEAD_Y - CAPSULE_HANG
						if chuteBounceWin then
							-- Lucky bounce tumbles right into the deposit funnel with gold celebration!
							local chutePos = (baseCF * CFrame.new(CHUTE_LOCAL_X, CABINET_FLOOR_Y, CHUTE_LOCAL_Z)).Position
							SoundJuiceController.SpawnRing(chutePos, COLOR_GOLD, 0.9, 4.2, 0.48)
							SoundJuiceController.SpawnBurst(
								chutePos + Vector3.new(0, 0.4, 0),
								COLOR_GOLD,
								16,
								2.8,
								0.26,
								0.58,
								3.0
							)
							SoundJuiceController.ClawFovPulse(-5, 0.09, 0.28)
							if BaseCameraCF then
								SoundJuiceController.ClawCameraShake(BaseCameraCF, 0.18, 0.24)
							end
							animateBoxFall(
								grabbedPart,
								baseCF,
								hx,
								dropStartY,
								hz,
								CHUTE_LOCAL_X,
								CABINET_FLOOR_Y - 1.6,
								CHUTE_LOCAL_Z
							)
						else
							-- Slipped early: drop and stay exactly where it lands inside the cabinet
							local lx = landLocalX or hx
							local lz = landLocalZ or hz
							local landPos = (baseCF * CFrame.new(lx, CABINET_FLOOR_Y - 0.1, lz)).Position
							task.delay(0.3, function()
								SoundJuiceController.SpawnRing(landPos, COLOR_SLIP, 0.7, 2.6, 0.34)
								SoundJuiceController.SpawnBurst(landPos, COLOR_SLIP, 8, 1.5, 0.2, 0.36, 1.1)
								if BaseCameraCF then
									SoundJuiceController.ClawCameraShake(BaseCameraCF, 0.14, 0.2)
								end
							end)
							animateBoxFall(grabbedPart, baseCF, hx, dropStartY, hz, lx, CABINET_FLOOR_Y, lz)
						end
					end
				elseif grabbedPart.Parent and baseCF then
					moveBoxPivot(grabbedPart, baseCF * CFrame.new(hx, IDLE_HEAD_Y - CAPSULE_HANG, hz))
				end
			end

			RunService.RenderStepped:Wait()
		end

		-- Arrived at chute: drop normally if still held
		if not released and grabbedPart.Parent and baseCF then
			local chutePos = (baseCF * CFrame.new(CHUTE_LOCAL_X, CABINET_FLOOR_Y, CHUTE_LOCAL_Z)).Position
			SoundJuiceController.SpawnRing(chutePos, COLOR_LOCK, 0.8, 3.8, 0.45)
			SoundJuiceController.SpawnBurst(chutePos + Vector3.new(0, 0.4, 0), COLOR_LOCK, 14, 2.4, 0.24, 0.52, 2.6)
			SoundJuiceController.ClawFovPulse(-4, 0.08, 0.26)
			animateBoxFall(
				grabbedPart,
				baseCF,
				CHUTE_LOCAL_X,
				IDLE_HEAD_Y - CAPSULE_HANG,
				CHUTE_LOCAL_Z,
				CHUTE_LOCAL_X,
				CABINET_FLOOR_Y - 1.6,
				CHUTE_LOCAL_Z
			)
		end

		SwayAngleX = 0
		SwayAngleZ = 0
		SwayVelX = 0
		SwayVelZ = 0
		AimX = math.clamp(lastX / BOX_AREA_HALF_X, -1, 1)
		AimZ = math.clamp(lastZ / BOX_AREA_HALF_Z, -1, 1)
	else
		SwayAngleX = 0
		SwayAngleZ = 0
		SwayVelX = 0
		SwayVelZ = 0
		AimX = math.clamp(targetX / BOX_AREA_HALF_X, -1, 1)
		AimZ = math.clamp(targetZ / BOX_AREA_HALF_Z, -1, 1)
	end
end

local function triggerDrop()
	if not InClawMode or IsDropping then
		return
	end
	if View and View.Reveal.Visible then
		hideReveal()
		return
	end

	IsDropping = true
	if View then
		SoundJuiceController.PopScale(View.Drop.root)
	end
	local cableLen = math.max(0.25, TOP_Y - (IDLE_HEAD_Y + 0.45))
	local swayOffX, swayOffZ = getSwayOffset(cableLen, SwayAngleX, SwayAngleZ)

	local dropRemote = Remotes.GetFolder():WaitForChild(Remotes.FunctionNames.DropClaw) :: RemoteFunction
	local ok, res = pcall(function()
		return dropRemote:InvokeServer(AimX, AimZ, swayOffX, swayOffZ)
	end)

	if not ok or type(res) ~= "table" or not res.Ok then
		local errMsg = if ok and type(res) == "table" and res.Error then res.Error else "Could not drop claw."
		if OnToast then
			OnToast(errMsg, Theme.Roles.danger.bottom)
		end
		IsDropping = false
		return
	end

	local slippedEarly = res.SlippedEarly == true
	local chuteBounceWin = res.ChuteBounceWin == true

	animateClawDrop(
		tonumber(res.TargetLocalX) or (AimX * BOX_AREA_HALF_X),
		tonumber(res.TargetLocalZ) or (AimZ * BOX_AREA_HALF_Z),
		res.GrabbedBoxId,
		tonumber(res.ReturnDuration) or ClawCfg.ReturnCarryDuration,
		slippedEarly,
		chuteBounceWin,
		tonumber(res.SlipFraction),
		tonumber(res.LandLocalX),
		tonumber(res.LandLocalZ)
	)

	if res.Hit and not slippedEarly and res.FigureId then
		local fig = FigureConfig.GetById(tostring(res.FigureId))
		if fig then
			if chuteBounceWin and OnToast then
				OnToast("Lucky bounce into the chute!", Theme.Roles.go.bottom)
			end
			showReveal(fig, res.IsNewDiscovery == true)
		end
	elseif slippedEarly then
		if OnToast then
			OnToast("Oh! It slipped loose!", Theme.Roles.danger.bottom)
		end
	else
		if OnToast then
			OnToast("Missed! Aim closer to a box!", Theme.Roles.premium.bottom)
		end
	end

	IsDropping = false
end

local function triggerRefill()
	if IsDropping then
		return
	end
	local refillRemote = Remotes.GetFolder():WaitForChild(Remotes.FunctionNames.RefillMachine) :: RemoteFunction
	local ok, res = pcall(function()
		return refillRemote:InvokeServer()
	end)
	if ok and type(res) == "table" and res.Ok then
		if OnToast then
			OnToast("Machine refilled!", Theme.Roles.go.bottom)
		end
	else
		local errMsg = if ok and type(res) == "table" and res.Error then res.Error else "Refill failed."
		if OnToast then
			OnToast(errMsg, Theme.Roles.danger.bottom)
		end
	end
end

-- Hold-to-move on a d-pad slab (mouse and touch)
local function bindHold(hit: GuiObject, set: (held: boolean) -> ())
	local function isPress(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
	end
	hit.InputBegan:Connect(function(input)
		if isPress(input) then
			set(true)
		end
	end)
	hit.InputEnded:Connect(function(input)
		if isPress(input) then
			set(false)
		end
	end)
end

function ClawController.Start()
	if View then
		return
	end
	local view = ClawView.build()
	View = view
	view.Exit.setCallback(ClawController.ExitClawMode)
	view.Refill.setCallback(triggerRefill)
	view.Drop.setCallback(function()
		task.spawn(triggerDrop)
	end)
	view.RevealOk.setCallback(hideReveal)
	view.Reveal.Activated:Connect(hideReveal)
	bindHold(view.Up.hit, function(h)
		HoldUp = h
	end)
	bindHold(view.Down.hit, function(h)
		HoldDown = h
	end)
	bindHold(view.Left.hit, function(h)
		HoldLeft = h
	end)
	bindHold(view.Right.hit, function(h)
		HoldRight = h
	end)

	-- ProximityPrompt trigger on the player's own claw machine
	ProximityPromptService.PromptTriggered:Connect(function(prompt, player)
		if player ~= LocalPlayer or prompt.Name ~= "ClawPrompt" then
			return
		end
		local ownerId = prompt:GetAttribute("OwnerUserId")
		if ownerId == LocalPlayer.UserId then
			ClawController.EnterClawMode()
		end
	end)

	-- Keyboard drop shortcut
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or not InClawMode then
			return
		end
		if input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.E then
			triggerDrop()
		elseif input.KeyCode == Enum.KeyCode.Escape then
			ClawController.ExitClawMode()
		end
	end)

	-- Smooth X/Z aim loop
	RunService.RenderStepped:Connect(function(dt: number)
		if not InClawMode or IsDropping then
			return
		end
		local moveX = 0
		local moveZ = 0
		if HoldLeft or UserInputService:IsKeyDown(Enum.KeyCode.A) or UserInputService:IsKeyDown(Enum.KeyCode.Left) then
			moveX += 1 -- Camera faces +Z from -Z, so screen-left is +X in cabinet space
		end
		if
			HoldRight
			or UserInputService:IsKeyDown(Enum.KeyCode.D)
			or UserInputService:IsKeyDown(Enum.KeyCode.Right)
		then
			moveX -= 1 -- Screen-right is -X in cabinet space
		end
		if HoldUp or UserInputService:IsKeyDown(Enum.KeyCode.W) or UserInputService:IsKeyDown(Enum.KeyCode.Up) then
			moveZ += 1
		end
		if HoldDown or UserInputService:IsKeyDown(Enum.KeyCode.S) or UserInputService:IsKeyDown(Enum.KeyCode.Down) then
			moveZ -= 1
		end

		local speed = 1.65
		local prevX = AimX
		local prevZ = AimZ
		if moveX ~= 0 or moveZ ~= 0 then
			AimX = math.clamp(AimX + (moveX * speed * dt), -1, 1)
			AimZ = math.clamp(AimZ + (moveZ * speed * dt), -1, 1)
		end
		local safeDt = math.max(dt, 1 / 240)
		local velX = ((AimX - prevX) * BOX_AREA_HALF_X) / safeDt
		local velZ = ((AimZ - prevZ) * BOX_AREA_HALF_Z) / safeDt
		local accelX = math.clamp((velX - PrevCarriageVelX) / safeDt, -120, 120)
		local accelZ = math.clamp((velZ - PrevCarriageVelZ) / safeDt, -120, 120)
		PrevCarriageVelX = velX
		PrevCarriageVelZ = velZ

		stepPendulum(dt, accelX, accelZ)
		local hx, hz =
			updateClawRigVisual(AimX * BOX_AREA_HALF_X, AimZ * BOX_AREA_HALF_Z, IDLE_HEAD_Y, SwayAngleX, SwayAngleZ)
		local plot = getPlotModel()
		local baseCF = if plot then getCabinetBaseCF(plot) else nil
		if plot and baseCF then
			updateAimVisuals(plot, baseCF, hx, hz, IDLE_HEAD_Y, true)
		end
	end)
end

return ClawController

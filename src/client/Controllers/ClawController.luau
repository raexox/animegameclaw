--!strict

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local ArtConfig = Shared.ArtConfig
local FigureConfig = Shared.FigureConfig
local Format = Shared.Format
local GameConfig = Shared.GameConfig
local MachineConfig = Shared.MachineConfig
local Remotes = Shared.Remotes
local UI = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FwjelaaUI")
local Theme = require(UI:WaitForChild("FwjelaaUITheme"))
local ClawView = require(script.Parent.Parent:WaitForChild("Views"):WaitForChild("ClawView"))
local PurchaseDetails = require(script.Parent.Parent.Views.PurchaseDetails)
local SoundJuiceController = require(script.Parent:WaitForChild("Effects"):WaitForChild("SoundJuiceController"))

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

local AssignedPlotIndex: number? = nil
local LatestData: { [string]: any }? = nil
local InClawMode = false
local AutoClaw = false
local AutoClawRun = 0
local ModeTransition = false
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

-- Smooth arcade joystick visual tilt (radians, in cabinet space)
local JoyTiltX = 0
local JoyTiltZ = 0
local JOY_MAX_TILT = math.rad(28)

local function updateJoystickVisual(plot: Model?, inputX: number, inputZ: number, dt: number)
	local clawFolder = if plot then plot:FindFirstChild("ClawMachine") else nil
	local joy = if clawFolder then clawFolder:FindFirstChild("Joystick") else nil
	if not joy then
		return
	end
	local baseCF = joy:GetAttribute("BaseCF") :: CFrame?
	if not baseCF then
		return
	end
	local targetTiltX = math.clamp(inputX, -1, 1) * JOY_MAX_TILT
	local targetTiltZ = math.clamp(inputZ, -1, 1) * JOY_MAX_TILT
	local blend = math.min(1, dt * 18)
	JoyTiltX += (targetTiltX - JoyTiltX) * blend
	JoyTiltZ += (targetTiltZ - JoyTiltZ) * blend

	-- Rotate around the socket base: +Z leans away (+Z), +X leans screen-left (+X)
	local pivotCF = baseCF * CFrame.Angles(JoyTiltZ, 0, -JoyTiltX)
	if joy:IsA("BasePart") then
		joy:PivotTo(pivotCF)
	end
end

local function animateDropButtonPress(plot: Model?)
	local clawFolder = if plot then plot:FindFirstChild("ClawMachine") else nil
	local btn = if clawFolder then clawFolder:FindFirstChild("DropButton") else nil
	if not btn or not btn:IsA("BasePart") then
		return
	end
	local baseCF = btn:GetAttribute("BaseCF") :: CFrame?
	if not baseCF then
		return
	end
	local origColor = btn:GetAttribute("OrigColor") :: Color3?
	if not origColor then
		origColor = btn.Color
		btn:SetAttribute("OrigColor", origColor)
	end
	-- Slight downward press + split-second red flash (no dramatic size change)
	local pressedCF = baseCF * CFrame.new(0, -0.09, 0)
	local flashColor = Color3.fromRGB(255, 62, 72)
	btn.Color = flashColor
	TweenService:Create(btn, TweenInfo.new(0.07, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = pressedCF,
	}):Play()
	task.delay(0.18, function()
		if btn.Parent then
			TweenService:Create(btn, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = baseCF,
				Color = origColor,
			}):Play()
		end
	end)
end

local View: ClawView.Refs? = nil
local BaseCameraCF: CFrame? = nil
local AimFolder: Folder? = nil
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
	return plot:GetAttribute("MachineCF") :: CFrame?
end

-- Claw heights (hub y in cabinet space) follow the prize in the machine: capsules are short, crates are tall.
-- The server publishes PrizeHeight and PrizeRestY (prize pivot above the bed) on the Boxes folder.
local BED_Y = ClawCfg.BedY
local CAPSULE_HEIGHT = 1.55
local CAPSULE_REST_Y = 0.7
local PRIZE_HANG = 1.25 -- prize pivot below the hub when gripped

local function getPrizeAttr(name: string, default: number): number
	local plot = getPlotModel()
	local clawFolder = if plot then plot:FindFirstChild("ClawMachine") else nil
	local boxes = if clawFolder then clawFolder:FindFirstChild("Boxes") else nil
	return if boxes then (tonumber(boxes:GetAttribute(name)) or default) else default
end

local function getHeightOffset(): number
	local plot = getPlotModel()
	local clawFolder = if plot then plot:FindFirstChild("ClawMachine") else nil
	return if clawFolder then (tonumber(clawFolder:GetAttribute("ClawHeightOffset")) or 0) else 0
end

local function getTopY(): number
	return TOP_Y + getHeightOffset()
end

-- Aiming: prong tips clear the tops of the prizes; rope shortened by 10% so the claw sits higher
local function getIdleHeadY(): number
	local baseIdle = BED_Y + getPrizeAttr("PrizeHeight", CAPSULE_HEIGHT) + 2.05 + getHeightOffset() * 0.72
	local ropeLen = math.max(0.25, getTopY() - (baseIdle + 0.45))
	return math.min(getTopY() - 0.7, baseIdle + ropeLen * 0.10 + getPrizeAttr("StackHeight", 0))
end

-- Carrying: the held prize's base clears the tops of the others
local function getCarryHeadY(): number
	return BED_Y
		+ getPrizeAttr("PrizeHeight", CAPSULE_HEIGHT)
		+ 0.1
		+ getPrizeAttr("PrizeRestY", CAPSULE_REST_Y)
		+ PRIZE_HANG
end

local HeadY = getIdleHeadY()

local function getSwayOffset(cableLen: number, angX: number, angZ: number): (number, number)
	local maxOff = ClawCfg.SwayMaxOffsetStuds
	local ox = math.clamp(math.sin(angX) * cableLen, -maxOff, maxOff)
	local oz = math.clamp(math.sin(angZ) * cableLen, -maxOff, maxOff)
	return ox, oz
end

local function stepPendulum(
	dt: number,
	accelX: number,
	accelZ: number,
	stiffness: number?,
	damping: number?,
	velX: number?,
	velZ: number?
)
	local L = math.max(0.5, getTopY() - (getIdleHeadY() + 0.45))
	local k = stiffness or (32 / L)
	local c = damping or 1.45
	local clampedDt = math.min(dt, 0.05)
	local vx = velX or 0
	local vz = velZ or 0
	local h = clampedDt * 0.5

	-- True nonlinear pendulum: -(g/L)*sin(θ) - (a/L)*cos(θ) - c*ω, with light drag while cruising
	for _ = 1, 2 do
		local forceX = (-k * math.sin(SwayAngleX))
			- ((accelX / L) * math.cos(SwayAngleX) * 0.72)
			- (vx * 0.16)
			- (c * SwayVelX)
		local forceZ = (-k * math.sin(SwayAngleZ))
			- ((accelZ / L) * math.cos(SwayAngleZ) * 0.72)
			- (vz * 0.2)
			- (c * SwayVelZ)

		SwayVelX += forceX * h
		SwayVelZ += forceZ * h
		SwayAngleX = math.clamp(SwayAngleX + (SwayVelX * h), -0.5, 0.5)
		SwayAngleZ = math.clamp(SwayAngleZ + (SwayVelZ * h), -0.5, 0.5)
	end

	-- Snap tiny residual oscillations to dead-zero so stationary drops go perfectly straight
	if
		math.abs(accelX) < 0.01
		and math.abs(vx) < 0.01
		and math.abs(SwayAngleX) < 0.002
		and math.abs(SwayVelX) < 0.01
	then
		SwayAngleX = 0
		SwayVelX = 0
	end
	if
		math.abs(accelZ) < 0.01
		and math.abs(vz) < 0.01
		and math.abs(SwayAngleZ) < 0.002
		and math.abs(SwayVelZ) < 0.01
	then
		SwayAngleZ = 0
		SwayVelZ = 0
	end
end

-- Prong hinge pose: CFrame.Angles(spread, 0, 0) about each hinge; positive opens the claw outward
local SPREAD_IDLE = math.rad(8)
local SPREAD_OPEN = math.rad(46)
local SPREAD_GRIP = math.rad(13)
local SPREAD_SHUT = math.rad(-7)
local PRONG_K = 320
local PRONG_C = 20
local ProngAngle = SPREAD_IDLE
local ProngVel = 0
local ProngTarget = SPREAD_IDLE
local ProngJitter = 0

local function stepProngs(dt: number)
	local h = math.min(dt, 1 / 30) * 0.5
	for _ = 1, 2 do
		local accel = PRONG_K * ((ProngTarget + ProngJitter) - ProngAngle) - PRONG_C * ProngVel
		ProngVel += accel * h
		ProngAngle += ProngVel * h
	end
end

-- One render frame of an animation phase (also advances the prong spring)
local function frame(): number
	local dt = RunService.RenderStepped:Wait()
	stepProngs(dt)
	return dt
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function easeOutCubic(t: number): number
	return 1 - (1 - t) ^ 3
end

local function easeInQuad(t: number): number
	return t * t
end

local function easeInOutCubic(t: number): number
	return if t < 0.5 then 4 * t * t * t else 1 - ((-2 * t + 2) ^ 3) / 2
end

local function smoothstep(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Runs fn(a, dt, elapsed) every frame for `duration` seconds, a = 0..1
local function runPhase(duration: number, fn: (a: number, dt: number, elapsed: number) -> ())
	local t0 = os.clock()
	while true do
		local dt = frame()
		local elapsed = os.clock() - t0
		local a = math.clamp(elapsed / duration, 0, 1)
		fn(a, dt, elapsed)
		if a >= 1 then
			return
		end
	end
end

-- Aim visuals: flat SurfaceGui decals on the prize bed + neon guide beads (all local to this client)
type AimVisuals = {
	Shadow: Part,
	ShadowDisc: Frame,
	Reticle: Part,
	Ring: Frame,
	RingStroke: UIStroke,
	Dot: Frame,
	Ticks: { Frame },
	Guide: { Part },
	Light: SpotLight?,
}

local Aim: AimVisuals? = nil
local LockBlend = 0
local WasLocked = false
local LastAimClock = os.clock()
local GUIDE_DOTS = 9
local RING_R = ClawCfg.GrabRadius * 0.95
local RETICLE_SIZE = RING_R * 2 + 1.2
local SHADOW_SIZE = 2.4
local PX = 60 -- decal pixels per stud (MakeFloorDecal)

local function destroyAimVisuals()
	if AimFolder then
		AimFolder:Destroy()
		AimFolder = nil
	end
	if Aim and Aim.Light then
		Aim.Light:Destroy()
	end
	Aim = nil
	LockBlend = 0
	WasLocked = false
end

local function ensureAimVisuals(plot: Model)
	if AimFolder and AimFolder.Parent and Aim then
		return
	end
	destroyAimVisuals()
	local folder = Instance.new("Folder")
	folder.Name = "ClawAimVisuals"
	folder.Parent = Workspace
	AimFolder = folder

	local shadow, shadowGui = SoundJuiceController.MakeFloorDecal("AimShadow", SHADOW_SIZE, folder)
	shadowGui.Brightness = 1
	local shadowDisc = SoundJuiceController.Circle(shadowGui, 0.6, Color3.new(0, 0, 0), 0.6, 0)

	local reticle, reticleGui = SoundJuiceController.MakeFloorDecal("AimReticle", RETICLE_SIZE, folder)
	local ring, ringStroke = SoundJuiceController.Circle(reticleGui, RING_R * 2 / RETICLE_SIZE, COLOR_AIM, 1, 5)
	if ringStroke then
		ringStroke.Transparency = 0.25
	end
	local dot = SoundJuiceController.Circle(reticleGui, 0.16 / RETICLE_SIZE, COLOR_AIM, 0, 0)
	dot.BackgroundTransparency = 0.25
	local ticks = {}
	for i = 1, 4 do
		local t = Instance.new("Frame")
		t.Name = "Tick" .. i
		t.AnchorPoint = Vector2.new(0.5, 0.5)
		t.Size = UDim2.fromScale(0.09 / RETICLE_SIZE, 0.34 / RETICLE_SIZE)
		t.BackgroundColor3 = COLOR_AIM
		t.BackgroundTransparency = 0.25
		t.BorderSizePixel = 0
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.5, 0)
		c.Parent = t
		t.Parent = reticleGui
		ticks[i] = t
	end

	local guide = {}
	for i = 1, GUIDE_DOTS do
		local g = Instance.new("Part")
		g.Name = "Guide" .. i
		g.Shape = Enum.PartType.Ball
		g.Anchored = true
		g.CanCollide = false
		g.CanQuery = false
		g.CanTouch = false
		g.CastShadow = false
		g.Material = Enum.Material.Neon
		g.Color = COLOR_AIM
		g.Size = Vector3.new(0.12, 0.12, 0.12)
		g.Parent = folder
		guide[i] = g
	end

	-- Soft downlight from the claw so the drop spot reads in the dark cabinet
	local light: SpotLight? = nil
	local clawFolder = plot:FindFirstChild("ClawMachine")
	local rig = if clawFolder then clawFolder:FindFirstChild("ClawRig") else nil
	local head = if rig then rig:FindFirstChild("ClawHead") else nil
	if head and head:IsA("BasePart") then
		local l = Instance.new("SpotLight")
		l.Name = "ClawDownlight"
		l.Face = Enum.NormalId.Bottom
		l.Angle = 55
		l.Range = 9
		l.Brightness = 2.2
		l.Color = COLOR_AIM
		l.Shadows = false
		l.Parent = head
		light = l
	end

	Aim = {
		Shadow = shadow,
		ShadowDisc = shadowDisc,
		Reticle = reticle,
		Ring = ring,
		RingStroke = ringStroke :: UIStroke,
		Dot = dot,
		Ticks = ticks,
		Guide = guide,
		Light = light,
	}
end

local function getAimTarget(plot: Model, baseCF: CFrame, headX: number, headZ: number): (boolean, number)
	local clawFolder = plot:FindFirstChild("ClawMachine")
	local boxesFolder = if clawFolder then clawFolder:FindFirstChild("Boxes") else nil
	if not boxesFolder then
		return false, 0
	end
	local targetX = math.clamp(headX, -BOX_AREA_HALF_X, BOX_AREA_HALF_X)
	local targetZ = math.clamp(headZ, -BOX_AREA_HALF_Z, BOX_AREA_HALF_Z)
	local radiusSq = ClawCfg.GrabRadius * ClawCfg.GrabRadius
	local nearest: BasePart? = nil
	for _, child in boxesFolder:GetChildren() do
		if child:IsA("BasePart") and not child:GetAttribute("Covered") then
			local localPos = baseCF:PointToObjectSpace(child:GetPivot().Position)
			local dx, dz = targetX - localPos.X, targetZ - localPos.Z
			local distanceSq = dx * dx + dz * dz
			if distanceSq <= radiusSq then
				nearest = child
				radiusSq = distanceSq
			end
		end
	end
	if not nearest then
		return false, 0
	end
	local parts = {}
	for _, child in boxesFolder:GetChildren() do
		if child:IsA("BasePart") then table.insert(parts, child) end
	end
	return true, Shared.Crowding.Penalty(nearest, parts, baseCF, targetX, targetZ, ClawCfg.CrowdedDistance)
end

local function setClawLightColor(color: Color3)
	if Aim and Aim.Light then
		Aim.Light.Color = color
	end
end

local HIDDEN_CF = CFrame.new(0, -500, 0)

-- mode "aim": full reticle + drop guide; "drop": floor shadow only; "hidden": no floor effects
local function updateAimVisuals(plot: Model, baseCF: CFrame, headX: number, headZ: number, headY: number, mode: string)
	ensureAimVisuals(plot)
	local aim = Aim
	if not aim then
		return
	end
	local now = os.clock()
	local dt = math.clamp(now - LastAimClock, 0, 0.1)
	LastAimClock = now

	-- Decals sit just above the prize bed (bed top is local y 4.25)
	local floorY = CABINET_FLOOR_Y - 0.66
	local showAim = mode == "aim"
	local locked, penalty = false, 0
	if showAim then
		locked, penalty = getAimTarget(plot, baseCF, headX, headZ)
	end
	if View then
		View.Crowded.Visible = penalty > 0
		View.Crowded.Text = ("CROWDED  •  -%d VOLTAGE"):format(penalty)
	end
	if locked and not WasLocked then
		SoundJuiceController.SpawnRing(
			(baseCF * CFrame.new(headX, floorY + 0.03, headZ)).Position,
			COLOR_LOCK,
			1.2,
			2.9,
			0.3
		)
	end
	WasLocked = locked
	LockBlend += ((if locked then 1 else 0) - LockBlend) * math.min(1, dt * 14)
	local color = COLOR_AIM:Lerp(if penalty > 0 then COLOR_GOLD else COLOR_LOCK, LockBlend)

	-- Shadow grows smaller and darker as the claw nears the bed
	local height = math.max(0, headY - CABINET_FLOOR_Y)
	if mode == "hidden" then
		aim.Shadow.CFrame = HIDDEN_CF
	else
		aim.Shadow.CFrame = baseCF * CFrame.new(headX, floorY, headZ)
		local d = math.clamp((1.1 + height * 0.2) / SHADOW_SIZE, 0.2, 1)
		aim.ShadowDisc.Size = UDim2.fromScale(d, d)
		local shadowTransparency = 0.45 + math.clamp(height / 4.3, 0, 1) * 0.3
		aim.ShadowDisc.BackgroundTransparency = 1 - (1 - shadowTransparency) * 0.75
	end

	if showAim then
		aim.Reticle.CFrame = baseCF * CFrame.new(headX, floorY + 0.02, headZ)
		local pulse = 1 + math.sin(now * (if locked then 12 else 3.5)) * (if locked then 0.05 else 0.025)
		local r = RING_R * (1 - LockBlend * 0.12) * pulse
		aim.Ring.Size = UDim2.fromScale(r * 2 / RETICLE_SIZE, r * 2 / RETICLE_SIZE)
		aim.RingStroke.Color = color
		aim.RingStroke.Thickness = (0.08 + LockBlend * 0.05) * PX
		aim.Dot.BackgroundColor3 = color
		local spinA = now * (if locked then 0 else 0.9) + LockBlend * math.rad(45)
		for i, t in aim.Ticks do
			local a = spinA + (i - 1) * math.pi * 0.5
			local rr = (RING_R + 0.3 - LockBlend * 0.48) / RETICLE_SIZE
			t.Position = UDim2.fromScale(0.5 + math.cos(a) * rr, 0.5 + math.sin(a) * rr)
			t.Rotation = math.deg(a) - 90
			t.BackgroundColor3 = color
		end
	else
		aim.Reticle.CFrame = HIDDEN_CF
	end

	-- Scrolling bead line from under the claw down to the bed
	local topY = headY - 1.7
	local len = math.max(0, topY - floorY)
	for i, g in aim.Guide do
		if showAim and len > 0.3 then
			local frac = ((i - 1) / GUIDE_DOTS + now * 0.9) % 1
			g.Color = color
			g.Transparency = 1 - (1 - (0.35 + frac * 0.55)) * 0.75
			g.CFrame = baseCF * CFrame.new(headX, topY - frac * len, headZ)
		else
			g.CFrame = HIDDEN_CF
		end
	end

	if aim.Light and showAim then
		aim.Light.Color = color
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

local function getRig(): Instance?
	local plot = getPlotModel()
	local clawFolder = if plot then plot:FindFirstChild("ClawMachine") else nil
	return if clawFolder then clawFolder:FindFirstChild("ClawRig") else nil
end

local HINGE_PITCH = math.pi * 2 / 3

-- Poses the whole rig. Returns the swayed head X/Z and the head CFrame (for carrying a capsule).
local function updateClawRigVisual(
	carriageX: number,
	carriageZ: number,
	headY: number,
	swayAngX: number?,
	swayAngZ: number?,
	spin: number?
): (number, number, CFrame?)
	local plot = getPlotModel()
	if not plot then
		return carriageX, carriageZ, nil
	end
	local baseCF = getCabinetBaseCF(plot)
	local rig = getRig()
	if not baseCF or not rig then
		return carriageX, carriageZ, nil
	end

	local angX = swayAngX or 0
	local angZ = swayAngZ or 0
	local topY = getTopY()
	local cableLen = math.max(0.25, topY - (headY + 0.45))
	local ox, oz = getSwayOffset(cableLen, angX, angZ)
	local headX = carriageX + ox
	local headZ = carriageZ + oz

	local rail = rig:FindFirstChild("XRail") :: BasePart?
	local carriage = rig:FindFirstChild("Carriage") :: BasePart?
	local cable = rig:FindFirstChild("Cable") :: BasePart?
	local head = rig:FindFirstChild("ClawHead") :: BasePart?
	local hasProngs = rig:FindFirstChild("Prong1") ~= nil

	if rail then
		rail:PivotTo(baseCF * CFrame.new(0, 11.4 + getHeightOffset(), carriageZ))
	end
	if carriage then
		carriage:PivotTo(baseCF * CFrame.new(carriageX, topY, carriageZ))
	end
	-- True pendulum arc: raising head slightly by L*(1 - cos(tilt)) keeps the cable length constant
	local tiltMag = math.min(0.55, math.sqrt(angX * angX + angZ * angZ))
	local arcLift = cableLen * (1 - math.cos(tiltMag))
	-- Head hangs collinearly from the cable (dot with cableUp = 1.0)
	local headCF = baseCF
		* CFrame.new(headX, headY + arcLift, headZ)
		* CFrame.Angles(-angZ, 0, angX)
		* CFrame.Angles(0, spin or 0, 0)
	if head then
		head:PivotTo(headCF)
		local hitbox = head:FindFirstChild("GrabHitbox") :: BasePart?
		if hitbox then
			hitbox.CFrame = headCF * CFrame.new(0, -0.55, 0)
		end
	end
	if hasProngs then
		for k = 1, 3 do
			local prong = rig:FindFirstChild("Prong" .. k) :: BasePart?
			if prong then
				prong:PivotTo(
					headCF
						* CFrame.Angles(0, (k - 1) * HINGE_PITCH, 0)
						* CFrame.new(0, -0.1, -0.45)
						* CFrame.Angles(ProngAngle, 0, 0)
				)
			end
		end
	end
	if cable then
		local topPos = (baseCF * CFrame.new(carriageX, topY - (if hasProngs then 0.6 else 0), carriageZ)).Position
		local botPos = (headCF * CFrame.new(0, if hasProngs then 0.78 else 0.45, 0)).Position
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
		cable.Size = Vector3.new(cable.Size.X, len, cable.Size.Z)
		cable.CFrame = CFrame.fromMatrix(mid, right, up, back)
	end

	return headX, headZ, headCF
end

local function refreshClawHud()
	local view, data = View, LatestData
	if not view or not data or type(data.CurrentMachine) ~= "table" then
		return
	end
	local machine = data.CurrentMachine
	view.MachineName.Text = MachineConfig.GetMachineDisplayName(machine.PoolId, machine.SubRosterId, machine.VariantId)
	local noun = if ArtConfig.GetRosterArt(machine.SubRosterId) then "CRATES" else "CAPSULES"
	view.Capsules.Text = ("%d %s"):format(tonumber(machine.BoxesRemaining) or 0, noun)
	view.Tries.Text = ("%d TRIES"):format(tonumber(machine.TriesRemaining) or 0)
	view.Tutorial.Visible = data.TutorialGrabCompleted ~= true
	view.Refill.setText(("REFILL • %d Tokens"):format(MachineConfig.GetRefillCost(machine.VariantId, machine.RefillCount)))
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

local function _showReveal(fig: FigureConfig.FigureDefinition, isNew: boolean, variantIdRaw: string?)
	local view = View
	if not view then
		return
	end
	local variantId = MachineConfig.NormalizeVariantId(variantIdRaw)
	local variantPrefix = if variantId ~= "Normal" then MachineConfig.Variants[variantId].DisplayName .. " " else ""
	local income = GameConfig.GetBoostedFigureIncome(fig.BaseIncomePerSec, MachineConfig.GetVariantIncomeMultiplier(variantId), 1, LatestData or {})
	local sellValue = MachineConfig.GetFigureSellValue(fig.SellValue, variantId)
	ClawView.setRarity(view, fig.Rarity)
	view.RevealName.Text = variantPrefix .. fig.DisplayName
	view.RevealIncome.Text = Format.CashPerSec(income) .. "  \u{2022}  Sell " .. Format.Cash(sellValue)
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

local SavedJumpHeight: number? = nil
local SavedJumpPower: number? = nil
local PlayerControls: any = nil

local function getPlayerControls(): any
	if PlayerControls then
		return PlayerControls
	end
	local ps = LocalPlayer:FindFirstChild("PlayerScripts")
	local pm = if ps then ps:FindFirstChild("PlayerModule") else nil
	if pm then
		local ok, mod = pcall(require, pm)
		if ok and mod and mod.GetControls then
			PlayerControls = mod:GetControls()
		end
	end
	return PlayerControls
end

local function setLocalCharacterHidden(hidden: boolean)
	local char = LocalPlayer.Character
	if not char then
		return
	end
	local target = if hidden then 1 else 0
	for _, part in char:GetDescendants() do
		if part:IsA("BasePart") and part.LocalTransparencyModifier ~= target then
			part.LocalTransparencyModifier = target
		end
	end
end

local function setCharacterFrozen(frozen: boolean)
	local char = LocalPlayer.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if not char or not hum then
		return
	end
	if frozen then
		if SavedJumpHeight == nil then
			SavedJumpHeight = hum.JumpHeight
		end
		if SavedJumpPower == nil then
			SavedJumpPower = hum.JumpPower
		end
		hum.WalkSpeed = 0
		hum.JumpPower = 0
		hum.JumpHeight = 0
		local controls = getPlayerControls()
		if controls and controls.Disable then
			controls:Disable()
		end
	else
		hum.WalkSpeed = tonumber(LocalPlayer:GetAttribute("WalkSpeed")) or 16 -- set by ProgressionService
		hum.JumpPower = SavedJumpPower or 50
		hum.JumpHeight = SavedJumpHeight or 7.2
		SavedJumpHeight = nil
		SavedJumpPower = nil
		local controls = getPlayerControls()
		if controls and controls.Enable then
			controls:Enable()
		end
	end
	-- Hide the avatar locally only so hats and accessories never poke into the cabinet shot, while other players still see them
	setLocalCharacterHidden(frozen)
end

-- Glass material hides every transparent part, decal and particle behind it, which would swallow all the
-- claw FX. While playing, the panes become clear plastic locally (same transparency); restored on exit.
local function setCabinetGlassClear(plot: Model, clear: boolean)
	local cabinet = plot:FindFirstChild("ClawMachine")
	if not cabinet then
		return
	end
	for _, pane in cabinet:GetChildren() do
		if pane:IsA("BasePart") and pane.Name:sub(1, 5) == "Glass" then
			pane.Material = Enum.Material.SmoothPlastic
			pane.Reflectance = if clear then 0 else 0.22
		end
	end
end

function ClawController.EnterClawMode()
	if InClawMode or ModeTransition then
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
	local char = LocalPlayer.Character
	ModeTransition = true
	local ok, result = Remotes.Invoke(Remotes.FunctionNames.SetClawMode, true)
	ModeTransition = false
	if not ok then
		if OnToast then
			OnToast((result and result.Error) or "Could not enter the claw machine.", Theme.Roles.danger.top)
		end
		return
	end
	if LocalPlayer.Character ~= char then
		Remotes.Invoke(Remotes.FunctionNames.SetClawMode, false)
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

	-- The server has placed the character; controls and transparency are local.
	setCharacterFrozen(true)
	ProximityPromptService.Enabled = false
	if OnModeChanged then
		OnModeChanged(true)
	end
	refreshClawHud()
	if View then
		View.Gui.Enabled = true
	end

	setCabinetGlassClear(plot, true)

	Camera.CameraType = Enum.CameraType.Scriptable
	-- Frame the glass cabinet cleanly from right in front of the window
	local camPos = baseCF * CFrame.new(0, 8.8, -11.2)
	local lookAt = baseCF * CFrame.new(0, 6.6, 0)
	local targetCF = CFrame.lookAt(camPos.Position, lookAt.Position)
	BaseCameraCF = targetCF
	TweenService:Create(Camera, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = targetCF,
	}):Play()
	ProngAngle, ProngVel, ProngTarget, ProngJitter = SPREAD_IDLE, 0, SPREAD_IDLE, 0
	HeadY = getIdleHeadY()
	ensureAimVisuals(plot)
end

function ClawController.ExitClawMode()
	if not InClawMode or ModeTransition then
		return
	end
	ModeTransition = true
	local ok = Remotes.Invoke(Remotes.FunctionNames.SetClawMode, false)
	ModeTransition = false
	if not ok then
		if OnToast then
			OnToast("Could not leave the claw machine. Try again.", Theme.Roles.danger.top)
		end
		return
	end
	InClawMode = false
	AutoClaw = false
	AutoClawRun += 1
	if View then View.Auto.setText("AUTO: OFF") end
	HoldLeft = false
	HoldRight = false
	HoldUp = false
	HoldDown = false

	local plot = getPlotModel()
	if plot then
		updateJoystickVisual(plot, 0, 0, 1)
		setCabinetGlassClear(plot, false)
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

local function collectBoxParts(part: BasePart): { BasePart }
	local list = { part }
	for _, child in part:GetChildren() do
		if child:IsA("BasePart") then
			table.insert(list, child)
		end
	end
	return list
end

-- Winning prizes stay upright through the narrow opening. A lucky catch
-- glances off the lip first, then follows the same vertical drop into shadow.
local function depositPrize(part: BasePart, baseCF: CFrame, fromCF: CFrame, rimHit: Vector3?, reduced: boolean)
	local start = baseCF:ToObjectSpace(fromCF)
	local mouth = Vector3.new(CHUTE_LOCAL_X, BED_Y + ClawCfg.ChuteHeight, CHUTE_LOCAL_Z)
	local top = getPrizeAttr("PrizeHeight", CAPSULE_HEIGHT) - getPrizeAttr("PrizeRestY", CAPSULE_REST_Y)
	local finish = Vector3.new(mouth.X, BED_Y - top - 0.08, mouth.Z)
	local duration = if rimHit then ClawCfg.BounceDepositSeconds else ClawCfg.DepositSeconds
	local began = os.clock()
	local bounced = false
	while part.Parent do
		local t = math.min((os.clock() - began) / duration, 1)
		local pos: Vector3
		local tilt = 0
		if rimHit and t < 0.38 then
			local a = t / 0.38
			pos = start.Position:Lerp(rimHit, a * a)
			tilt = a * 0.12
		elseif rimHit then
			if not bounced then
				bounced = true
				SoundJuiceController.SpawnBurst(baseCF:PointToWorldSpace(rimHit), COLOR_GOLD, 5, 1.1, 0.14, 0.24, 1)
			end
			local a = (t - 0.38) / 0.62
			local across = rimHit:Lerp(finish, easeOutCubic(math.min(1, a / 0.55)))
			local y = lerp(rimHit.Y, finish.Y, a) + 4 * 1.12 * a * (1 - a)
			pos = Vector3.new(across.X, y, across.Z)
			tilt = 0.12 * (1 - a) * math.cos(a * math.pi * 2)
		else
			pos = start.Position:Lerp(finish, t * t)
		end
		local rotation = start.Rotation:Lerp(CFrame.identity, math.min(1, t * 3))
		if not reduced then rotation *= CFrame.Angles(0, 0, tilt) end
		moveBoxPivot(part, baseCF * CFrame.new(pos) * rotation)
		if t >= 1 then break end
		RunService.RenderStepped:Wait()
	end
	if not part.Parent then return end
	for _, piece in collectBoxParts(part) do
		piece.LocalTransparencyModifier = 1
	end
	for _, child in part:GetDescendants() do
		if child:IsA("ParticleEmitter") then
			child.Enabled = false
			child:Clear()
		end
	end
	local color = if rimHit then COLOR_GOLD else COLOR_LOCK
	SoundJuiceController.SpawnBurst(baseCF:PointToWorldSpace(mouth), color, 8, 1.35, 0.16, 0.32, 1.7)
	if not reduced then SoundJuiceController.ClawFovPulse(-3, 0.08, 0.26) end
end

type FallPath = { Points: { Vector3 }, Step: number, Impact: number }

local function playSlip(part: BasePart, baseCF: CFrame, path: FallPath, startTime: number, reduced: boolean)
	local points = path.Points
	local impacted = false
	while part.Parent do
		local sample = math.min(1 + (os.clock() - startTime) / path.Step, #points)
		local i = math.floor(sample)
		local pos = points[i]:Lerp(points[math.min(i + 1, #points)], sample - i)
		local tilt = CFrame.identity
		if not reduced then
			local lean = 0.08 * (1 - smoothstep((sample - 1) / math.max(1, path.Impact - 1)))
			-- Tip over a lid edge in the direction of travel, then settle flat.
			local before = points[math.max(1, i - 3)]
			local after = points[math.min(#points, i + 3)]
			local roll = smoothstep((sample - path.Impact) / 4) * smoothstep((#points - sample) / 6)
			tilt = CFrame.Angles(lean + (after.Z - before.Z) * roll * 0.5, 0, (before.X - after.X) * roll * 0.5)
		end
		moveBoxPivot(part, baseCF * CFrame.new(pos) * tilt)
		if not impacted and sample >= path.Impact then
			impacted = true
			local impact = baseCF:PointToWorldSpace(points[path.Impact])
			SoundJuiceController.SpawnRing(impact, COLOR_SLIP, 0.7, 2.8, 0.36)
			SoundJuiceController.SpawnBurst(impact, COLOR_SLIP, 8, 1.5, 0.2, 0.36, 1.1)
			if BaseCameraCF then
				SoundJuiceController.ClawCameraShake(BaseCameraCF, 0.14, 0.2)
			end
		end
		if sample >= #points then
			break
		end
		RunService.RenderStepped:Wait()
	end
end

-- Wobble of a carried capsule (it hangs loosely in the prongs)
local function capsuleWobble(t: number, amount: number): CFrame
	return CFrame.Angles(math.sin(t * 17) * amount, 0, math.cos(t * 13) * amount * 0.8)
end

local function animateClawDrop(
	targetX: number,
	targetZ: number,
	grabbedBoxId: string?,
	grabQuality: string?,
	returnDuration: number,
	slippedEarly: boolean,
	chuteBounceWin: boolean,
	slipFraction: number?,
	landLocalX: number?,
	landLocalZ: number?,
	fallPath: FallPath?
)
	local plot = getPlotModel()
	local baseCF = if plot then getCabinetBaseCF(plot) else nil
	local clawFolder = if plot then plot:FindFirstChild("ClawMachine") else nil
	local boxesFolder = if clawFolder then clawFolder:FindFirstChild("Boxes") else nil
	local grabbedPart: BasePart? = if boxesFolder and grabbedBoxId
		then boxesFolder:FindFirstChild(grabbedBoxId) :: BasePart?
		else nil
	local reduced = Theme.isReducedMotion()

	local function aimVis(hx: number, hz: number, y: number, mode: string)
		if plot and baseCF then
			updateAimVisuals(plot, baseCF, hx, hz, y, mode)
		end
	end

	local restY = BED_Y + getPrizeAttr("PrizeRestY", CAPSULE_REST_Y) -- pivot height of a prize on the bed
	-- Reaches for a tall prize's top, or all the way down when there is nothing to grab
	local pickupY = if grabbedPart and baseCF
		then baseCF:PointToObjectSpace(grabbedPart:GetPivot().Position).Y
		else CABINET_FLOOR_Y
	local dropY = pickupY + PRIZE_HANG
	local idleY = getIdleHeadY()
	local carryY = if fallPath then fallPath.Points[1].Y + PRIZE_HANG + 0.32
		elseif grabbedPart then math.max(idleY, getCarryHeadY(), dropY + 0.45) else idleY

	local startHeadY = HeadY
	local startCarriageX = AimX * BOX_AREA_HALF_X
	local startCarriageZ = AimZ * BOX_AREA_HALF_Z
	local dropAngX = SwayAngleX
	local dropAngZ = SwayAngleZ

	-- Timeline before the carry: glide 0.25, drop 0.5, grip 0.2, lift 0.5

	-- 1. Glide: ease onto the exact drop spot while the sway bleeds off and the claw opens wide
	ProngTarget = SPREAD_OPEN
	runPhase(0.25, function(a)
		local e = easeOutCubic(a)
		local y = lerp(startHeadY, idleY, e)
		local hx, hz = updateClawRigVisual(
			lerp(startCarriageX, targetX, e),
			lerp(startCarriageZ, targetZ, e),
			y,
			dropAngX * (1 - e),
			dropAngZ * (1 - e)
		)
		aimVis(hx, hz, y, "aim")
	end)

	-- 2. Drop: small wind-up lift, then accelerate down with a slight twist (X/Z locked to the server target)
	local WIND = 0.18
	runPhase(0.5, function(a)
		local y
		if a < 0.2 then
			y = idleY + WIND * easeOutCubic(a / 0.2)
		else
			local b = (a - 0.2) / 0.8
			y = lerp(idleY + WIND, dropY, easeInQuad(b))
		end
		local spin = if reduced then 0 else math.rad(10) * math.sin(a * math.pi * 2) * (1 - a)
		updateClawRigVisual(targetX, targetZ, y, 0, 0, spin)
		aimVis(targetX, targetZ, y, "drop")
	end)

	-- Impact feedback: claw bites the capsule (or snaps shut on nothing)
	if OnToast then
		if grabQuality == "Perfect" then
			OnToast("Perfect Grab!", COLOR_GOLD)
		elseif grabQuality == "Good" then
			OnToast("Good Grab!", COLOR_LOCK)
		end
	end
	local carryCF: CFrame? = nil
	if baseCF then
		local grabWorldPos = (baseCF * CFrame.new(targetX, pickupY - 0.1, targetZ)).Position
		if grabbedPart then
			ProngTarget = SPREAD_GRIP
			setClawLightColor(COLOR_LOCK)
			SoundJuiceController.SpawnRing(grabWorldPos, COLOR_LOCK, 0.8, 3.4, 0.4)
			SoundJuiceController.SpawnBurst(grabWorldPos + Vector3.new(0, 0.5, 0), COLOR_GOLD, 10, 1.8, 0.24, 0.42, 1.6)
			SoundJuiceController.FlashParts(collectBoxParts(grabbedPart), Color3.new(1, 1, 1), 0.3)
			SoundJuiceController.ClawFovPulse(-3.5, 0.08, 0.25)
			if BaseCameraCF then
				SoundJuiceController.ClawCameraShake(BaseCameraCF, 0.09, 0.16)
			end
		else
			ProngTarget = SPREAD_SHUT
			SoundJuiceController.SpawnRing(grabWorldPos, COLOR_AIM, 0.5, 2.0, 0.3)
			SoundJuiceController.SpawnBurst(grabWorldPos, Color3.fromRGB(220, 232, 255), 5, 1.1, 0.18, 0.28, 0.7)
		end
	end

	-- 3. Grip: the claw sags onto the bed and the capsule is pulled upright into the prongs
	local capsuleFrom = if grabbedPart then grabbedPart:GetPivot() else nil
	runPhase(0.2, function(a)
		local y = dropY - 0.12 * math.sin(math.min(1, a / 0.6) * math.pi)
		local _, _, headCF = updateClawRigVisual(targetX, targetZ, y, 0, 0)
		if grabbedPart and capsuleFrom and headCF and grabbedPart.Parent then
			local hang = headCF * CFrame.new(0, -PRIZE_HANG, 0)
			moveBoxPivot(grabbedPart, capsuleFrom:Lerp(hang, easeOutCubic(math.clamp((a - 0.3) / 0.7, 0, 1))))
		end
		aimVis(targetX, targetZ, y, "drop")
	end)

	-- 4. Lift: the motor strains under a prize (small dip), an empty claw just rises and relaxes open
	runPhase(0.5, function(a, _, elapsed)
		local y
		if grabbedPart then
			local dip = if a < 0.2 then -0.08 * math.sin((a / 0.2) * math.pi) else 0
			y = lerp(dropY, carryY, easeInOutCubic(a)) + dip
		else
			y = lerp(dropY, carryY, easeInOutCubic(a))
			if a > 0.35 then
				ProngTarget = SPREAD_IDLE
			end
		end
		local liftSway = if grabbedPart and not reduced then math.sin(elapsed * 14) * 0.035 * (1 - a) else 0
		local hx, hz, headCF = updateClawRigVisual(targetX, targetZ, y, liftSway, 0)
		if grabbedPart and grabbedPart.Parent and headCF then
			carryCF = headCF * CFrame.new(0, -PRIZE_HANG, 0) * capsuleWobble(elapsed, 0.05 * (1 - a))
			moveBoxPivot(grabbedPart, carryCF)
		end
		aimVis(hx, hz, y, "drop")
	end)

	-- 5. Carry the prize to the front-left chute. The carriage eases in and out and the head swings
	--    like a pendulum from that real acceleration. Release timing stays linear in time (server timeline).
	if grabbedPart and baseCF then
		local released = false
		local fallEnds = 0
		local slipFrac = slipFraction or 1.0
		local tellLeadFrac = if returnDuration > 0
			then math.clamp(ClawCfg.SlipTellLeadSeconds / returnDuration, 0.05, 0.25)
			else 0.15
		SwayAngleX, SwayAngleZ, SwayVelX, SwayVelZ = 0, 0, 0, 0
		local prevX, prevZ = targetX, targetZ
		local prevVX, prevVZ = 0, 0
		local lastX, lastZ = targetX, targetZ
		local deposit: thread? = nil

		runPhase(returnDuration, function(a, dt, elapsed)
			local e = smoothstep(a)
			local cx = lerp(targetX, CHUTE_LOCAL_X, e)
			local cz = lerp(targetZ, CHUTE_LOCAL_Z, e)
			local sdt = math.max(dt, 1 / 240)
			local vx, vz = (cx - prevX) / sdt, (cz - prevZ) / sdt
			local ax = math.clamp((vx - prevVX) / sdt, -150, 150)
			local az = math.clamp((vz - prevVZ) / sdt, -150, 150)
			prevX, prevZ, prevVX, prevVZ = cx, cz, vx, vz
			if not reduced then
				stepPendulum(dt, ax * 1.1, az * 1.1, nil, 1.8, vx * 0.5, vz * 0.5)
			end
			-- Sway fades to zero at the chute so the next aim starts dead-still (same as before)
			local fade = 1 - smoothstep((a - 0.8) / 0.2)
			-- At release the hub and prize must meet the simulated path.
			if fallPath then
				fade *= smoothstep(math.abs(a - slipFrac) / tellLeadFrac) * (if a < slipFrac then 0.25 else 1)
			end
			local swX, swZ = SwayAngleX * fade, SwayAngleZ * fade

			local telling = (slippedEarly or chuteBounceWin) and not released and a >= (slipFrac - tellLeadFrac)
			if telling then
				-- A failed grip loosens smoothly instead of shaking the prize.
				if chuteBounceWin then
					ProngJitter = math.sin(elapsed * 55) * 0.09
					swX += if reduced then 0 else math.sin(elapsed * 42) * 0.06
				end
				setClawLightColor(COLOR_SLIP)
				if os.clock() - LastSlipSparkAt > 0.06 then
					LastSlipSparkAt = os.clock()
					local tellPos = (baseCF * CFrame.new(cx, carryY - 0.6, cz)).Position
					SoundJuiceController.SpawnBurst(tellPos, COLOR_SLIP, 3, 0.7, 0.14, 0.22, 0.4)
				end
			end

			local hx, hz, headCF = updateClawRigVisual(cx, cz, carryY, swX, swZ)
			aimVis(hx, hz, carryY, "drop")
			lastX, lastZ = cx, cz

			if released or not grabbedPart.Parent or not headCF then
				return
			end
			local progress = if slippedEarly
				then smoothstep(math.clamp((a - (slipFrac - tellLeadFrac)) / tellLeadFrac, 0, 1))
				else 0
			local holdCF = headCF * CFrame.new(0, -PRIZE_HANG, 0) * capsuleWobble(elapsed, 0.04 * (1 - progress))
			if slippedEarly then
				ProngTarget = lerp(SPREAD_GRIP, SPREAD_OPEN, progress * 0.78)
				holdCF *= CFrame.new(0, -0.32 * progress, 0) * CFrame.Angles(
					if reduced then 0 else 0.08 * progress,
					0,
					0
				)
			end
			if (slippedEarly or chuteBounceWin) and a >= slipFrac then
				released = true
				ProngJitter = 0
				ProngTarget = SPREAD_OPEN
				if chuteBounceWin then
					local rimHit = Vector3.new(landLocalX or hx, restY + ClawCfg.ChuteHeight, landLocalZ or hz)
					deposit = task.spawn(depositPrize, grabbedPart, baseCF, holdCF, rimHit, reduced)
				elseif fallPath then
					local startTime = os.clock() - math.max(0, elapsed - slipFrac * returnDuration)
					fallEnds = startTime + (#fallPath.Points - 1) * fallPath.Step
					task.spawn(playSlip, grabbedPart, baseCF, fallPath, startTime, reduced)
				end
			else
				carryCF = holdCF
				moveBoxPivot(grabbedPart, holdCF)
			end
		end)

		-- Arrived at the chute still holding: claw opens and the prize drops in
		if not released and grabbedPart.Parent then
			ProngTarget = SPREAD_OPEN
			deposit = task.spawn(depositPrize, grabbedPart, baseCF, carryCF or grabbedPart:GetPivot(), nil, reduced)
		end

		ProngJitter = 0
		SwayAngleX, SwayAngleZ, SwayVelX, SwayVelZ = 0, 0, 0, 0
		AimX = math.clamp(lastX / BOX_AREA_HALF_X, -1, 1)
		AimZ = math.clamp(lastZ / BOX_AREA_HALF_Z, -1, 1)
		while deposit and coroutine.status(deposit) ~= "dead" and grabbedPart.Parent do
			frame()
			updateClawRigVisual(lastX, lastZ, carryY, 0, 0)
		end
		while os.clock() < fallEnds and grabbedPart.Parent do
			RunService.RenderStepped:Wait()
		end
		task.delay(0.35, function()
			if not IsDropping then
				ProngTarget = SPREAD_IDLE
			end
		end)
	else
		ProngTarget = SPREAD_IDLE
		SwayAngleX, SwayAngleZ, SwayVelX, SwayVelZ = 0, 0, 0, 0
		AimX = math.clamp(targetX / BOX_AREA_HALF_X, -1, 1)
		AimZ = math.clamp(targetZ / BOX_AREA_HALF_Z, -1, 1)
	end
	PrevCarriageVelX = 0
	PrevCarriageVelZ = 0
	HeadY = carryY -- the aim loop eases back down to idle
	setClawLightColor(COLOR_AIM)
end

local function triggerDrop(automatic: boolean?): boolean
	if not InClawMode or IsDropping then
		return false
	end
	if View and View.Reveal.Visible then
		hideReveal()
		if not automatic then return false end
	end

	IsDropping = true
	HoldLeft, HoldRight, HoldUp, HoldDown = false, false, false, false
	animateDropButtonPress(getPlotModel())
	if View then
		SoundJuiceController.PopScale(View.Drop.root)
	end
	local cableLen = math.max(0.25, getTopY() - (HeadY + 0.45))
	local swayOffX, swayOffZ = getSwayOffset(cableLen, SwayAngleX, SwayAngleZ)

	local dropRemote = Remotes.GetFolder():WaitForChild(Remotes.FunctionNames.DropClaw) :: RemoteFunction
	local ok, res = pcall(function()
		return dropRemote:InvokeServer(AimX, AimZ, swayOffX, swayOffZ, automatic == true)
	end)

	if not ok or type(res) ~= "table" or not res.Ok then
		local errMsg = if ok and type(res) == "table" and res.Error then res.Error else "Could not drop claw."
		if OnToast then
			OnToast(errMsg, Theme.Roles.danger.bottom)
		end
		IsDropping = false
		return false
	end

	local slippedEarly = res.SlippedEarly == true
	local chuteBounceWin = res.ChuteBounceWin == true

	animateClawDrop(
		tonumber(res.TargetLocalX) or (AimX * BOX_AREA_HALF_X),
		tonumber(res.TargetLocalZ) or (AimZ * BOX_AREA_HALF_Z),
		res.GrabbedBoxId,
		res.GrabQuality,
		tonumber(res.ReturnDuration) or ClawCfg.ReturnCarryDuration,
		slippedEarly,
		chuteBounceWin,
		tonumber(res.SlipFraction),
		tonumber(res.LandLocalX),
		tonumber(res.LandLocalZ),
		res.FallPath
	)

	if res.Hit and not slippedEarly and res.InstanceId then
		local variantId = MachineConfig.NormalizeVariantId(res.VariantId)
		local name = MachineConfig.GetMachineDisplayName(res.PoolId, res.SubRosterId, variantId)
		local msg = if chuteBounceWin
			then ("Lucky bounce! %s Crate added to hotbar!"):format(name)
			else ("%s Crate added to hotbar! Place it on a display slot."):format(name)
		if OnToast then
			OnToast(msg, MachineConfig.Variants[variantId].PrimaryColor)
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
	return true
end

local function confirmRefill(displayedCost: number)
	if not InClawMode or IsDropping then return end
	local ok, res = Remotes.Invoke(Remotes.FunctionNames.RefillMachine, displayedCost)
	if OnToast then
		if ok then
			OnToast("Machine refilled!", Theme.Roles.go.bottom)
		else
			OnToast((res and res.Error) or "Refill failed.", Theme.Roles.danger.bottom)
		end
	end
end

local function triggerRefill()
	local machine = LatestData and LatestData.CurrentMachine
	if IsDropping or not machine then
		return
	end
	local displayedCost = MachineConfig.GetRefillCost(machine.VariantId, machine.RefillCount)
	local data = LatestData
	if data and ((data.PaidTokens or 0) > 0 or LocalPlayer:GetAttribute("PaidRandomAllowed") == true) then
		PurchaseDetails.Show("Refill odds", PurchaseDetails.Rows(data, true, false), displayedCost .. " Tokens", function()
			local now = LatestData and LatestData.CurrentMachine
			if now and now.PoolId == machine.PoolId and now.SubRosterId == machine.SubRosterId and now.VariantId == machine.VariantId then
				confirmRefill(displayedCost)
			end
		end)
	else
		confirmRefill(displayedCost)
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
	local function updateAutoVisibility()
		local hasPass = game.Players.LocalPlayer:GetAttribute("OwnsAutoDrop") == true
		view.Auto.root.Visible = hasPass
		if not hasPass then AutoClaw = false view.Auto.setText("AUTO: OFF") end
	end
	game.Players.LocalPlayer:GetAttributeChangedSignal("OwnsAutoDrop"):Connect(updateAutoVisibility)
	updateAutoVisibility()
	view.Auto.setCallback(function()
		AutoClaw = not AutoClaw
		AutoClawRun += 1
		local run = AutoClawRun
		view.Auto.setText(if AutoClaw then "AUTO: ON" else "AUTO: OFF")
		if AutoClaw then
			task.spawn(function()
				while AutoClaw and InClawMode and run == AutoClawRun do
					if not IsDropping then
						if not triggerDrop(true) then
							if run == AutoClawRun then AutoClaw = false end
							break
						end
					end
					task.wait(0.4)
				end
				if run == AutoClawRun then view.Auto.setText("AUTO: OFF") end
			end)
		end
	end)
	view.Drop.setCallback(function()
		task.spawn(triggerDrop)
	end)
	view.RevealOk.setCallback(hideReveal)
	view.Reveal.Activated:Connect(hideReveal)
	LocalPlayer.CharacterRemoving:Connect(ClawController.ExitClawMode)
	bindHold(view.Up.hit, function(h)
		HoldUp = h and not IsDropping
	end)
	bindHold(view.Down.hit, function(h)
		HoldDown = h and not IsDropping
	end)
	bindHold(view.Left.hit, function(h)
		HoldLeft = h and not IsDropping
	end)
	bindHold(view.Right.hit, function(h)
		HoldRight = h and not IsDropping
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
		if not InClawMode then
			return
		end
		-- Keep the local player hidden only to themselves throughout claw mode (including during drops)
		setLocalCharacterHidden(true)
		if IsDropping then
			updateJoystickVisual(getPlotModel(), 0, 0, dt)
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
		local accelX = math.clamp((velX - PrevCarriageVelX) / safeDt, -180, 180)
		local accelZ = math.clamp((velZ - PrevCarriageVelZ) / safeDt, -180, 180)
		PrevCarriageVelX = velX
		PrevCarriageVelZ = velZ

		stepPendulum(dt, accelX, accelZ, nil, nil, velX, velZ)
		-- Idle life: prongs breathe and flare a little while the carriage is moving
		local carriageSpeed = math.sqrt(velX * velX + velZ * velZ)
		ProngTarget = SPREAD_IDLE
			+ math.min(math.rad(9), carriageSpeed * 0.012)
			+ math.sin(os.clock() * 2.4) * math.rad(2)
		stepProngs(dt)
		HeadY += (getIdleHeadY() - HeadY) * math.min(1, dt * 8)
		local hx, hz =
			updateClawRigVisual(AimX * BOX_AREA_HALF_X, AimZ * BOX_AREA_HALF_Z, HeadY, SwayAngleX, SwayAngleZ)
		local plot = getPlotModel()
		local baseCF = if plot then getCabinetBaseCF(plot) else nil
		if plot and baseCF then
			updateAimVisuals(plot, baseCF, hx, hz, HeadY, "aim")
			updateJoystickVisual(plot, moveX, moveZ, dt)
		end
	end)
end

return ClawController

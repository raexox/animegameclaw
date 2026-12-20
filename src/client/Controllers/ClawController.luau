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

local ClawController = {}

local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera

local BOX_AREA_HALF_X = 3.8
local BOX_AREA_HALF_Z = 2.5

local AssignedPlotIndex: number? = nil
local LatestData: { [string]: any }? = nil
local InClawMode = false
local IsDropping = false
local AimX = 0 -- -1..1
local AimZ = 0 -- -1..1

local HoldLeft = false
local HoldRight = false
local HoldUp = false
local HoldDown = false

local View: ClawView.Refs? = nil

local OnToast: ((text: string, color: Color3?) -> ())? = nil
local OnModeChanged: ((inClawMode: boolean) -> ())? = nil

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

local function updateClawRigVisual(localX: number, localZ: number, headY: number)
	local plot = getPlotModel()
	if not plot then
		return
	end
	local baseCF = getCabinetBaseCF(plot)
	local clawFolder = plot:FindFirstChild("ClawMachine")
	local rig = if clawFolder then clawFolder:FindFirstChild("ClawRig") else nil
	if not baseCF or not rig then
		return
	end

	local rail = rig:FindFirstChild("XRail") :: BasePart?
	local carriage = rig:FindFirstChild("Carriage") :: BasePart?
	local cable = rig:FindFirstChild("Cable") :: BasePart?
	local head = rig:FindFirstChild("ClawHead") :: BasePart?

	if rail then
		rail.CFrame = baseCF * CFrame.new(0, 11.4, localZ)
	end
	if carriage then
		carriage.CFrame = baseCF * CFrame.new(localX, 11.0, localZ)
	end
	if head then
		-- PivotTo: the mesh head's pivot is its hub, not its bbox centre
		head:PivotTo(baseCF * CFrame.new(localX, headY, localZ))
	end
	if cable then
		local topY = 11.0
		local bottomY = headY + 0.45
		local len = math.max(0.25, topY - bottomY)
		cable.Size = Vector3.new(0.18, len, 0.18)
		cable.CFrame = baseCF * CFrame.new(localX, bottomY + (len / 2), localZ)
	end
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
	TweenService:Create(Camera, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = targetCF,
	}):Play()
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
	ProximityPromptService.Enabled = true
	if OnModeChanged then
		OnModeChanged(false)
	end
	if View then
		View.Gui.Enabled = false
	end
	hideReveal()
	Camera.CameraType = Enum.CameraType.Custom
end

function ClawController.ToggleClawMode()
	if InClawMode then
		ClawController.ExitClawMode()
	else
		ClawController.EnterClawMode()
	end
end

local function animateClawDrop(targetX: number, targetZ: number, grabbedBoxId: string?)
	local plot = getPlotModel()
	local baseCF = if plot then getCabinetBaseCF(plot) else nil
	local clawFolder = if plot then plot:FindFirstChild("ClawMachine") else nil
	local boxesFolder = if clawFolder then clawFolder:FindFirstChild("Boxes") else nil
	local grabbedPart: BasePart? = if boxesFolder and grabbedBoxId
		then boxesFolder:FindFirstChild(grabbedBoxId) :: BasePart?
		else nil

	-- 1. Glide horizontally to target
	local startX = AimX * BOX_AREA_HALF_X
	local startZ = AimZ * BOX_AREA_HALF_Z
	local glideDur = 0.25
	local t0 = os.clock()
	while os.clock() - t0 < glideDur do
		local a = math.clamp((os.clock() - t0) / glideDur, 0, 1)
		local cx = startX + (targetX - startX) * a
		local cz = startZ + (targetZ - startZ) * a
		updateClawRigVisual(cx, cz, 9.25)
		RunService.RenderStepped:Wait()
	end

	-- 2. Drop straight down
	local downDur = 0.45
	t0 = os.clock()
	while os.clock() - t0 < downDur do
		local a = math.clamp((os.clock() - t0) / downDur, 0, 1)
		local y = 9.25 + (DROP_BOTTOM_Y - 9.25) * a
		updateClawRigVisual(targetX, targetZ, y)
		RunService.RenderStepped:Wait()
	end

	task.wait(0.18)

	-- 3. Lift back up (carrying box if hit!)
	local upDur = 0.55
	t0 = os.clock()
	while os.clock() - t0 < upDur do
		local a = math.clamp((os.clock() - t0) / upDur, 0, 1)
		local y = DROP_BOTTOM_Y + (9.25 - DROP_BOTTOM_Y) * a
		updateClawRigVisual(targetX, targetZ, y)
		if grabbedPart and grabbedPart.Parent and baseCF then
			-- Capsule centre sits between the prongs; both halves pivot on that centre
			local boxCF = baseCF * CFrame.new(targetX, y - CAPSULE_HANG, targetZ)
			grabbedPart:PivotTo(boxCF)
			for _, child in grabbedPart:GetChildren() do
				if child:IsA("BasePart") then
					child:PivotTo(boxCF)
				end
			end
		end
		RunService.RenderStepped:Wait()
	end

	AimX = math.clamp(targetX / BOX_AREA_HALF_X, -1, 1)
	AimZ = math.clamp(targetZ / BOX_AREA_HALF_Z, -1, 1)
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
	local dropRemote = Remotes.GetFolder():WaitForChild(Remotes.FunctionNames.DropClaw) :: RemoteFunction
	local ok, res = pcall(function()
		return dropRemote:InvokeServer(AimX, AimZ)
	end)

	if not ok or type(res) ~= "table" or not res.Ok then
		local errMsg = if ok and type(res) == "table" and res.Error then res.Error else "Could not drop claw."
		if OnToast then
			OnToast(errMsg, Theme.Roles.danger.bottom)
		end
		IsDropping = false
		return
	end

	animateClawDrop(
		tonumber(res.TargetLocalX) or (AimX * BOX_AREA_HALF_X),
		tonumber(res.TargetLocalZ) or (AimZ * BOX_AREA_HALF_Z),
		res.GrabbedBoxId
	)

	if res.Hit and res.FigureId then
		local fig = FigureConfig.GetById(tostring(res.FigureId))
		if fig then
			showReveal(fig, res.IsNewDiscovery == true)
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

		if moveX ~= 0 or moveZ ~= 0 then
			local speed = 1.65
			AimX = math.clamp(AimX + (moveX * speed * dt), -1, 1)
			AimZ = math.clamp(AimZ + (moveZ * speed * dt), -1, 1)
		end
		updateClawRigVisual(AimX * BOX_AREA_HALF_X, AimZ * BOX_AREA_HALF_Z, 9.25)
	end)
end

return ClawController

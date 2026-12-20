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

local ClawGui: ScreenGui? = nil
local InfoLabel: TextLabel? = nil
local TutorialBadge: TextLabel? = nil
local RefillBtn: TextButton? = nil
local RevealOverlay: Frame? = nil
local RevealRarityLbl: TextLabel? = nil
local RevealNameLbl: TextLabel? = nil
local RevealIncomeLbl: TextLabel? = nil
local RevealNewBadge: TextLabel? = nil
local RevealStroke: UIStroke? = nil

local OnToast: ((text: string, color: Color3?) -> ())? = nil
local OnModeChanged: ((inClawMode: boolean) -> ())? = nil
local Started = false

local function addCorner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function addStroke(parent: Instance, color: Color3, thickness: number): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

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
		head.CFrame = baseCF * CFrame.new(localX, headY, localZ)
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
	if not InfoLabel or not TutorialBadge or not RefillBtn or not LatestData then
		return
	end
	local machine = LatestData.CurrentMachine
	if type(machine) ~= "table" then
		return
	end
	local name = MachineConfig.GetMachineDisplayName(machine.PoolId, machine.SubRosterId, machine.TierId)
	local boxes = tonumber(machine.BoxesRemaining) or 0
	local tries = tonumber(machine.TriesRemaining) or 0
	InfoLabel.Text = ("%s  |  Boxes: %d  |  Tries: %d"):format(name, boxes, tries)

	TutorialBadge.Visible = LatestData.TutorialGrabCompleted ~= true

	local refillCost = GameConfig.GetRefillTokenCost(machine.TierId)
	RefillBtn.Text = ("REFILL (%d TKN)"):format(refillCost)
end

function ClawController.UpdateState(data: { [string]: any })
	LatestData = data
	refreshClawHud()
end

local function showReveal(fig: FigureConfig.FigureDefinition, isNew: boolean)
	if not RevealOverlay or not RevealRarityLbl or not RevealNameLbl or not RevealIncomeLbl or not RevealNewBadge then
		return
	end
	local rarity = FigureConfig.Rarities[fig.Rarity]
	RevealRarityLbl.Text = rarity.DisplayName:upper()
	RevealRarityLbl.BackgroundColor3 = rarity.Color
	RevealNameLbl.Text = fig.DisplayName
	RevealIncomeLbl.Text = Format.CashPerSec(fig.BaseIncomePerSec) .. "  •  Sell: " .. Format.Cash(fig.SellValue)
	RevealNewBadge.Visible = isNew
	if RevealStroke then
		RevealStroke.Color = rarity.Color
	end
	RevealOverlay.Visible = true
end

local function setCharacterFrozen(frozen: boolean)
	local char = LocalPlayer.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if not hum then
		return
	end
	if frozen then
		hum.WalkSpeed = 0
		hum.JumpPower = 0
	else
		hum.WalkSpeed = 16
		hum.JumpPower = 50
	end
end

function ClawController.EnterClawMode()
	if InClawMode then
		return
	end
	local plot = getPlotModel()
	if not plot then
		if OnToast then
			OnToast("Your plot is still loading!", Color3.fromRGB(228, 128, 42))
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
	if ClawGui then
		ClawGui.Enabled = true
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
	if ClawGui then
		ClawGui.Enabled = false
	end
	if RevealOverlay then
		RevealOverlay.Visible = false
	end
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
		local y = 9.25 + (5.85 - 9.25) * a
		updateClawRigVisual(targetX, targetZ, y)
		RunService.RenderStepped:Wait()
	end

	task.wait(0.18)

	-- 3. Lift back up (carrying box if hit!)
	local upDur = 0.55
	t0 = os.clock()
	while os.clock() - t0 < upDur do
		local a = math.clamp((os.clock() - t0) / upDur, 0, 1)
		local y = 5.85 + (9.25 - 5.85) * a
		updateClawRigVisual(targetX, targetZ, y)
		if grabbedPart and grabbedPart.Parent and baseCF then
			local boxCF = baseCF * CFrame.new(targetX, y - 0.9, targetZ)
			grabbedPart.CFrame = boxCF
			for _, child in grabbedPart:GetChildren() do
				if child:IsA("BasePart") then
					child.CFrame = boxCF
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
	if RevealOverlay and RevealOverlay.Visible then
		RevealOverlay.Visible = false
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
			OnToast(errMsg, Color3.fromRGB(228, 72, 72))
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
			OnToast("Missed! Aim closer to a box!", Color3.fromRGB(238, 138, 42))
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
			OnToast("Machine refilled!", Color3.fromRGB(58, 198, 112))
		end
	else
		local errMsg = if ok and type(res) == "table" and res.Error then res.Error else "Refill failed."
		if OnToast then
			OnToast(errMsg, Color3.fromRGB(228, 72, 72))
		end
	end
end

local function makePadButton(
	parent: Instance,
	text: string,
	pos: UDim2,
	onHoldChange: (held: boolean) -> ()
): TextButton
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.fromOffset(52, 52)
	btn.Position = pos
	btn.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	btn.Font = Enum.Font.FredokaOne
	btn.Text = text
	btn.TextColor3 = Color3.fromRGB(36, 46, 68)
	btn.TextSize = 22
	btn.Parent = parent
	addCorner(btn, 14)
	addStroke(btn, Color3.fromRGB(48, 62, 92), 3)

	btn.InputBegan:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			onHoldChange(true)
		end
	end)
	btn.InputEnded:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			onHoldChange(false)
		end
	end)
	return btn
end

function ClawController.Start()
	if Started then
		return
	end
	Started = true

	local playerGui = LocalPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "ClawanimeClawUI"
	gui.DisplayOrder = 20
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.Enabled = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui
	ClawGui = gui

	-- Top info bar
	local topBar = Instance.new("Frame")
	topBar.AnchorPoint = Vector2.new(0.5, 0)
	topBar.Position = UDim2.new(0.5, 0, 0, 12)
	topBar.Size = UDim2.fromOffset(360, 44)
	topBar.BackgroundColor3 = Color3.fromRGB(34, 44, 68)
	topBar.Parent = gui
	addCorner(topBar, 14)
	addStroke(topBar, Color3.fromRGB(255, 204, 64), 3)

	local infoLbl = Instance.new("TextLabel")
	infoLbl.Size = UDim2.new(1, -20, 1, 0)
	infoLbl.Position = UDim2.fromOffset(10, 0)
	infoLbl.BackgroundTransparency = 1
	infoLbl.Font = Enum.Font.FredokaOne
	infoLbl.Text = "Loading..."
	infoLbl.TextColor3 = Color3.new(1, 1, 1)
	infoLbl.TextSize = 17
	infoLbl.TextScaled = true
	infoLbl.Parent = topBar
	local infoCon = Instance.new("UITextSizeConstraint")
	infoCon.MinTextSize = 12
	infoCon.MaxTextSize = 18
	infoCon.Parent = infoLbl
	InfoLabel = infoLbl

	local tutBadge = Instance.new("TextLabel")
	tutBadge.AnchorPoint = Vector2.new(0.5, 0)
	tutBadge.Position = UDim2.new(0.5, 0, 0, 70)
	tutBadge.Size = UDim2.fromOffset(250, 32)
	tutBadge.BackgroundColor3 = Color3.fromRGB(58, 198, 112)
	tutBadge.Font = Enum.Font.FredokaOne
	tutBadge.Text = "FIRST GRAB GUARANTEED!"
	tutBadge.TextColor3 = Color3.new(1, 1, 1)
	tutBadge.TextSize = 14
	tutBadge.Visible = false
	tutBadge.Parent = gui
	addCorner(tutBadge, 10)
	TutorialBadge = tutBadge

	-- Exit button (top-right, safe margin)
	local exitBtn = Instance.new("TextButton")
	exitBtn.Size = UDim2.fromOffset(88, 44)
	exitBtn.AnchorPoint = Vector2.new(1, 0)
	exitBtn.Position = UDim2.new(1, -24, 0, 12)
	exitBtn.BackgroundColor3 = Color3.fromRGB(238, 78, 86)
	exitBtn.Font = Enum.Font.FredokaOne
	exitBtn.Text = "EXIT"
	exitBtn.TextColor3 = Color3.new(1, 1, 1)
	exitBtn.TextSize = 18
	exitBtn.Parent = gui
	addCorner(exitBtn, 14)
	addStroke(exitBtn, Color3.fromRGB(28, 36, 56), 3)
	exitBtn.MouseButton1Click:Connect(function()
		ClawController.ExitClawMode()
	end)

	-- Refill button (top-right below exit, safe margin)
	local refillBtn = Instance.new("TextButton")
	refillBtn.Size = UDim2.fromOffset(142, 44)
	refillBtn.AnchorPoint = Vector2.new(1, 0)
	refillBtn.Position = UDim2.new(1, -24, 0, 64)
	refillBtn.BackgroundColor3 = Color3.fromRGB(168, 92, 255)
	refillBtn.Font = Enum.Font.FredokaOne
	refillBtn.Text = "REFILL (2 TKN)"
	refillBtn.TextColor3 = Color3.new(1, 1, 1)
	refillBtn.TextSize = 15
	refillBtn.Parent = gui
	addCorner(refillBtn, 14)
	addStroke(refillBtn, Color3.fromRGB(28, 36, 56), 3)
	refillBtn.MouseButton1Click:Connect(triggerRefill)
	RefillBtn = refillBtn

	-- On-screen D-Pad (bottom-left, safe margin)
	local dpad = Instance.new("Frame")
	dpad.Name = "DPad"
	dpad.AnchorPoint = Vector2.new(0, 1)
	dpad.Position = UDim2.new(0, 24, 1, -24)
	dpad.Size = UDim2.fromOffset(168, 168)
	dpad.BackgroundTransparency = 1
	dpad.Parent = gui

	makePadButton(dpad, "▲", UDim2.fromOffset(58, 0), function(h)
		HoldUp = h
	end)
	makePadButton(dpad, "▼", UDim2.fromOffset(58, 112), function(h)
		HoldDown = h
	end)
	makePadButton(dpad, "◀", UDim2.fromOffset(0, 56), function(h)
		HoldLeft = h
	end)
	makePadButton(dpad, "▶", UDim2.fromOffset(116, 56), function(h)
		HoldRight = h
	end)

	-- Big DROP button (bottom-right, safe margin)
	local dropBtn = Instance.new("TextButton")
	dropBtn.Name = "DropBtn"
	dropBtn.AnchorPoint = Vector2.new(1, 1)
	dropBtn.Position = UDim2.new(1, -24, 1, -24)
	dropBtn.Size = UDim2.fromOffset(128, 78)
	dropBtn.BackgroundColor3 = Color3.fromRGB(255, 132, 42)
	dropBtn.Font = Enum.Font.FredokaOne
	dropBtn.Text = "DROP!"
	dropBtn.TextColor3 = Color3.new(1, 1, 1)
	dropBtn.TextSize = 26
	dropBtn.Parent = gui
	addCorner(dropBtn, 18)
	addStroke(dropBtn, Color3.fromRGB(28, 36, 56), 4)
	dropBtn.MouseButton1Click:Connect(triggerDrop)

	-- Reveal overlay card
	local revealOverlay = Instance.new("Frame")
	revealOverlay.Name = "RevealOverlay"
	revealOverlay.AnchorPoint = Vector2.new(0.5, 0.5)
	revealOverlay.Position = UDim2.fromScale(0.5, 0.5)
	revealOverlay.Size = UDim2.fromOffset(320, 220)
	revealOverlay.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	revealOverlay.Visible = false
	revealOverlay.ZIndex = 10
	revealOverlay.Parent = gui
	addCorner(revealOverlay, 20)
	RevealStroke = addStroke(revealOverlay, Color3.fromRGB(255, 198, 52), 5)
	RevealOverlay = revealOverlay

	local revRarity = Instance.new("TextLabel")
	revRarity.Size = UDim2.fromOffset(140, 28)
	revRarity.AnchorPoint = Vector2.new(0.5, 0)
	revRarity.Position = UDim2.new(0.5, 0, 0, 18)
	revRarity.BackgroundColor3 = Color3.fromRGB(72, 168, 255)
	revRarity.Font = Enum.Font.FredokaOne
	revRarity.Text = "RARE"
	revRarity.TextColor3 = Color3.new(1, 1, 1)
	revRarity.TextSize = 14
	revRarity.ZIndex = 11
	revRarity.Parent = revealOverlay
	addCorner(revRarity, 8)
	RevealRarityLbl = revRarity

	local newBadge = Instance.new("TextLabel")
	newBadge.Size = UDim2.fromOffset(66, 26)
	newBadge.Position = UDim2.fromOffset(14, 18)
	newBadge.BackgroundColor3 = Color3.fromRGB(255, 86, 168)
	newBadge.Font = Enum.Font.FredokaOne
	newBadge.Text = "NEW!"
	newBadge.TextColor3 = Color3.new(1, 1, 1)
	newBadge.TextSize = 13
	newBadge.Visible = false
	newBadge.ZIndex = 11
	newBadge.Parent = revealOverlay
	addCorner(newBadge, 8)
	RevealNewBadge = newBadge

	local revName = Instance.new("TextLabel")
	revName.Size = UDim2.new(1, -24, 0, 48)
	revName.Position = UDim2.fromOffset(12, 62)
	revName.BackgroundTransparency = 1
	revName.Font = Enum.Font.FredokaOne
	revName.Text = "Spiky Boy"
	revName.TextColor3 = Color3.fromRGB(36, 46, 68)
	revName.TextSize = 26
	revName.TextWrapped = true
	revName.ZIndex = 11
	revName.Parent = revealOverlay
	RevealNameLbl = revName

	local revInc = Instance.new("TextLabel")
	revInc.Size = UDim2.new(1, -24, 0, 28)
	revInc.Position = UDim2.fromOffset(12, 114)
	revInc.BackgroundTransparency = 1
	revInc.Font = Enum.Font.FredokaOne
	revInc.Text = "$4/s"
	revInc.TextColor3 = Color3.fromRGB(48, 168, 92)
	revInc.TextSize = 16
	revInc.ZIndex = 11
	revInc.Parent = revealOverlay
	RevealIncomeLbl = revInc

	local okBtn = Instance.new("TextButton")
	okBtn.Size = UDim2.fromOffset(140, 44)
	okBtn.AnchorPoint = Vector2.new(0.5, 1)
	okBtn.Position = UDim2.new(0.5, 0, 1, -18)
	okBtn.BackgroundColor3 = Color3.fromRGB(58, 198, 112)
	okBtn.Font = Enum.Font.FredokaOne
	okBtn.Text = "AWESOME!"
	okBtn.TextColor3 = Color3.new(1, 1, 1)
	okBtn.TextSize = 18
	okBtn.ZIndex = 11
	okBtn.Parent = revealOverlay
	addCorner(okBtn, 12)
	okBtn.MouseButton1Click:Connect(function()
		revealOverlay.Visible = false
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

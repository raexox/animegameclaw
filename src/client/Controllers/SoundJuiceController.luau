--!strict

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local UI = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FwjelaaUI")
local Theme = require(UI:WaitForChild("FwjelaaUITheme"))

local SoundJuiceController = {}

local Started = false
local FxFolder: Folder? = nil
local ActiveShakeToken = 0

local function getFxFolder(): Folder
	if FxFolder and FxFolder.Parent then
		return FxFolder
	end
	local f = Instance.new("Folder")
	f.Name = "ClawJuiceFX"
	f.Parent = Workspace
	FxFolder = f
	return f
end

-- Subtle micro-camera punch for juicy button/grab feedback (works on normal cameras)
function SoundJuiceController.CameraPunch(intensity: number?)
	if Theme.isReducedMotion() then
		return
	end
	local cam = Workspace.CurrentCamera
	if not cam or cam.CameraType == Enum.CameraType.Scriptable then
		return
	end
	local strength = intensity or 0.35
	local orig = cam.FieldOfView
	local punch = TweenService:Create(cam, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		FieldOfView = math.min(82, orig + strength * 6),
	})
	punch:Play()
	punch.Completed:Connect(function()
		TweenService:Create(cam, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			FieldOfView = orig,
		}):Play()
	end)
end

-- Short comfort-capped FOV zoom pulse (safe on scriptable claw camera)
function SoundJuiceController.ClawFovPulse(fovDelta: number, inTime: number?, outTime: number?)
	if Theme.isReducedMotion() then
		return
	end
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local baseFov = 70
	local targetFov = math.clamp(baseFov + fovDelta, 58, 82)
	local tIn =
		TweenService:Create(cam, TweenInfo.new(inTime or 0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			FieldOfView = targetFov,
		})
	tIn:Play()
	tIn.Completed:Connect(function()
		TweenService:Create(cam, TweenInfo.new(outTime or 0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			FieldOfView = baseFov,
		}):Play()
	end)
end

-- Short damped micro-shake offset around a base CFrame (respects Reduced Motion)
function SoundJuiceController.ClawCameraShake(baseCF: CFrame, intensity: number, duration: number)
	if Theme.isReducedMotion() then
		return
	end
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	ActiveShakeToken += 1
	local myToken = ActiveShakeToken
	local clampedInt = math.clamp(intensity, 0.02, 0.35)
	local dur = math.clamp(duration, 0.08, 0.45)

	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < dur do
			if ActiveShakeToken ~= myToken or cam.CameraType ~= Enum.CameraType.Scriptable then
				return
			end
			local a = 1 - math.clamp((os.clock() - t0) / dur, 0, 1)
			local mag = clampedInt * a * a
			local ox = (math.random() - 0.5) * 2 * mag
			local oy = (math.random() - 0.5) * 2 * mag
			cam.CFrame = baseCF * CFrame.new(ox, oy, 0)
			RunService.RenderStepped:Wait()
		end
		if ActiveShakeToken == myToken and cam.CameraType == Enum.CameraType.Scriptable then
			cam.CFrame = baseCF
		end
	end)
end

-- Invisible anchored anchor for particles, cleaned up after `life` seconds
local function fxAnchor(position: Vector3, life: number): Part
	local anchor = Instance.new("Part")
	anchor.Name = "JuiceAnchor"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.05, 0.05, 0.05)
	anchor.CFrame = CFrame.new(position)
	anchor.Parent = getFxFolder()
	Debris:AddItem(anchor, life)
	return anchor
end

-- Flat glowing "decal" lying on a surface: an invisible square part with a SurfaceGui on its top face.
-- Draw on it with Circle(); the part's CFrame places it (centre of the square).
function SoundJuiceController.MakeFloorDecal(name: string, sizeStuds: number, parent: Instance): (Part, SurfaceGui)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(sizeStuds, 0.05, sizeStuds)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 60
	gui.LightInfluence = 0
	gui.Brightness = 1.6
	gui.Parent = part
	part.Parent = parent
	return part, gui
end

-- Round frame centred in its parent: filled (fillTransparency < 1) and/or outlined (strokePx > 0)
function SoundJuiceController.Circle(
	parent: Instance,
	scale: number,
	color: Color3,
	fillTransparency: number,
	strokePx: number
): (Frame, UIStroke?)
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = UDim2.fromScale(scale, scale)
	f.BackgroundColor3 = color
	f.BackgroundTransparency = fillTransparency
	f.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = f
	local stroke: UIStroke? = nil
	if strokePx > 0 then
		local st = Instance.new("UIStroke")
		st.Color = color
		st.Thickness = strokePx
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		st.Parent = f
		stroke = st
	end
	f.Parent = parent
	return f, stroke
end

-- Expanding hollow neon ring on a cabinet floor or chute (plus a thinner trailing echo ring)
function SoundJuiceController.SpawnRing(
	position: Vector3,
	color: Color3,
	startDiameter: number,
	endDiameter: number,
	duration: number
)
	local size = endDiameter + 0.6
	local part, gui = SoundJuiceController.MakeFloorDecal("JuiceRing", size, getFxFolder())
	part.CFrame = CFrame.new(position)
	Debris:AddItem(part, duration + 0.1)
	local function ring(px: number, delay: number, transparency: number)
		local f, stroke = SoundJuiceController.Circle(gui, startDiameter / size, color, 1, px)
		if not stroke then
			return
		end
		stroke.Transparency = transparency
		local info = TweenInfo.new(duration - delay, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, 0, false, delay)
		TweenService:Create(f, info, { Size = UDim2.fromScale(endDiameter / size, endDiameter / size) }):Play()
		TweenService:Create(stroke, info, { Transparency = 1, Thickness = px * 0.3 }):Play()
	end
	ring(14, 0, 0)
	ring(5, duration * 0.18, 0.3)
end

-- Glowing spark burst (particles, auto-cleaned). partSize is the spark size, spread how far they fly.
function SoundJuiceController.SpawnBurst(
	position: Vector3,
	color: Color3,
	count: number,
	spread: number,
	partSize: number,
	duration: number,
	upwardBias: number?
)
	local anchor = fxAnchor(position, duration * 1.3 + 0.2)
	local att = Instance.new("Attachment")
	att.Parent = anchor
	local up = upwardBias or 1.4
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	emitter.LightEmission = 1
	emitter.LightInfluence = 0
	emitter.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.6), color)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, partSize * 2.6),
		NumberSequenceKeypoint.new(0.35, partSize * 2.0),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.7, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Lifetime = NumberRange.new(duration * 0.7, duration * 1.3)
	emitter.Speed = NumberRange.new(spread * 2.2, spread * 4.2)
	emitter.SpreadAngle = Vector2.new(75, 75)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Acceleration = Vector3.new(0, -9 * math.max(0.4, 2.2 - up * 0.5), 0)
	emitter.Drag = 5
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-240, 240)
	emitter.Parent = att
	emitter:Emit(math.max(1, math.floor(count * 1.6)))
end

-- Brief glow flash over parts (Highlight per part so child halves flash too)
function SoundJuiceController.FlashParts(parts: { BasePart }, color: Color3, duration: number)
	for _, part in parts do
		if part.Parent then
			local h = Instance.new("Highlight")
			h.Adornee = part
			h.DepthMode = Enum.HighlightDepthMode.Occluded
			h.FillColor = color
			h.OutlineColor = color
			h.FillTransparency = 0.15
			h.OutlineTransparency = 0
			h.Parent = getFxFolder()
			TweenService:Create(h, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				FillTransparency = 1,
				OutlineTransparency = 1,
			}):Play()
			Debris:AddItem(h, duration + 0.05)
		end
	end
end

-- Bouncy pop helper for UI frames/buttons
function SoundJuiceController.PopScale(guiObj: GuiObject)
	if Theme.isReducedMotion() then
		return
	end
	local existing = guiObj:FindFirstChildOfClass("UIScale")
	if not existing then
		local s = Instance.new("UIScale")
		s.Parent = guiObj
		existing = s
	end
	existing.Scale = 0.92
	TweenService:Create(existing, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Scale = 1,
	}):Play()
end

function SoundJuiceController.Start()
	if Started then
		return
	end
	Started = true
end

return SoundJuiceController

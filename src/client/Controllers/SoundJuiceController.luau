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

-- Expanding flat neon ring on a cabinet floor or chute
function SoundJuiceController.SpawnRing(
	position: Vector3,
	color: Color3,
	startDiameter: number,
	endDiameter: number,
	duration: number
)
	local ring = Instance.new("Part")
	ring.Name = "JuiceRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.Material = Enum.Material.Neon
	ring.Color = color
	ring.Transparency = 0.2
	ring.Size = Vector3.new(0.08, startDiameter, startDiameter)
	ring.CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = getFxFolder()

	TweenService:Create(ring, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.04, endDiameter, endDiameter),
		Transparency = 1,
	}):Play()
	Debris:AddItem(ring, duration + 0.08)
end

-- Neon spark / confetti burst in 3D space (auto-cleaned via Debris)
function SoundJuiceController.SpawnBurst(
	position: Vector3,
	color: Color3,
	count: number,
	spread: number,
	partSize: number,
	duration: number,
	upwardBias: number?
)
	local folder = getFxFolder()
	local up = upwardBias or 1.4
	for i = 1, count do
		local angle = ((i - 1) / math.max(1, count)) * math.pi * 2 + (math.random() - 0.5) * 0.4
		local dist = spread * (0.45 + math.random() * 0.65)
		local p = Instance.new("Part")
		p.Name = "JuiceSpark"
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Material = Enum.Material.Neon
		p.Color = if i % 3 == 0 then color:Lerp(Color3.new(1, 1, 1), 0.55) else color
		p.Size = Vector3.new(partSize, partSize, partSize)
		p.CFrame = CFrame.new(position) * CFrame.Angles(math.random() * 3, math.random() * 3, 0)
		p.Parent = folder

		local endPos = position
			+ Vector3.new(math.cos(angle) * dist, up * (0.5 + math.random() * 1.1), math.sin(angle) * dist)
		TweenService:Create(p, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = CFrame.new(endPos) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6),
			Size = Vector3.new(partSize * 0.15, partSize * 0.15, partSize * 0.15),
			Transparency = 1,
		}):Play()
		Debris:AddItem(p, duration + 0.08)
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

--!strict

local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local SoundJuiceController = {}

local Started = false

-- Subtle micro-camera punch for juicy button/grab feedback
function SoundJuiceController.CameraPunch(intensity: number?)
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

-- Bouncy pop helper for UI frames/buttons
function SoundJuiceController.PopScale(guiObj: GuiObject)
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

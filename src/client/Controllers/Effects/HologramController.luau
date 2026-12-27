--!strict
-- Slowly spins and bobs the machine previews above every plot's holo_spawn (models tagged "Hologram", placed by the
-- server at their BaseCF).

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local HologramController = {}

local SPIN = 0.7 -- radians per second
local BOB = 0.35 -- studs up and down
local RANGE = 200 -- previews further than this from the camera stay still
local GROW_TIME = 0.45
local INTRO_TIME = 0.75
local START_SCALE = 0.2
local EXTRA_BOB = 0.35

type Entrance = { started: number, fullScale: number?, growing: boolean }
local entrances: { [Model]: Entrance } = {}

function HologramController.Start()
	CollectionService:GetInstanceAddedSignal("Hologram"):Connect(function(instance: Instance)
		if instance:IsA("Model") then
			entrances[instance] = { started = os.clock(), fullScale = nil, growing = false }
		end
	end)
	CollectionService:GetInstanceRemovedSignal("Hologram"):Connect(function(instance: Instance)
		if instance:IsA("Model") then
			entrances[instance] = nil
		end
	end)
	RunService.PreRender:Connect(function()
		local now = os.clock()
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		local eye = camera.CFrame.Position
		for _, model in CollectionService:GetTagged("Hologram") do
			local base = model:GetAttribute("BaseCF")
			if typeof(base) == "CFrame" and model:IsA("Model") then
				local entrance = entrances[model]
				local inRange = (base.Position - eye).Magnitude < RANGE
				local elapsed = if entrance then now - entrance.started else INTRO_TIME
				if entrance and entrance.growing and (not inRange or elapsed >= GROW_TIME) then
					model:ScaleTo(entrance.fullScale :: number)
					entrance.growing = false
				end
				if inRange then
					if entrance and elapsed < GROW_TIME and model:FindFirstChildWhichIsA("BasePart", true) then
						local fullScale = entrance.fullScale or model:GetScale()
						entrance.fullScale = fullScale
						entrance.growing = true
						local progress = math.clamp(elapsed / GROW_TIME, 0, 1)
						local eased = 1 - (1 - progress) ^ 3
						model:ScaleTo(fullScale * (START_SCALE + (1 - START_SCALE) * eased))
					end
					local introFade = math.max(0, 1 - elapsed / INTRO_TIME)
					local bounce = math.sin(elapsed * 14) * EXTRA_BOB * introFade * introFade
					local offset = CFrame.new(0, math.sin(now * 1.6) * BOB + bounce, 0)
						* CFrame.Angles(0, now * SPIN, 0)
					model:PivotTo(base * offset)
				end
				if entrance and elapsed >= INTRO_TIME then
					entrances[model] = nil
				end
			end
		end
	end)
end

return HologramController

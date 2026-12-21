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

function HologramController.Start()
	RunService.PreRender:Connect(function()
		local now = os.clock()
		local offset = CFrame.new(0, math.sin(now * 1.6) * BOB, 0) * CFrame.Angles(0, now * SPIN, 0)
		local eye = (Workspace.CurrentCamera :: Camera).CFrame.Position
		for _, model in CollectionService:GetTagged("Hologram") do
			local base = model:GetAttribute("BaseCF")
			if typeof(base) == "CFrame" and model:IsA("Model") and (base.Position - eye).Magnitude < RANGE then
				model:PivotTo(base * offset)
			end
		end
	end)
end

return HologramController

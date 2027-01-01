--!strict
-- Move the provided arrow particle along each conveyor locally.
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Circuit = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("MarketCircuit"))
local Controller = {}

function Controller.Start()
	local source = ReplicatedStorage:WaitForChild("VFX"):WaitForChild("ConveyorArrow", 20)
	local plaza = workspace:WaitForChild("Plaza", 20)
	local paths = plaza and plaza:WaitForChild("Conveyors", 20)
	if not source or not source:IsA("ParticleEmitter") or not paths then return end
	local routes = {}
	local ringBelts: {[Instance]: Instance} = {}
	local visuals = Instance.new("Folder")
	visuals.Name = "LocalConveyorArrows"
	visuals.Parent = workspace
	local function setup(item: Instance)
		if not item:IsA("BasePart") then return end
		if item.Name == "Chevron" then
			item.LocalTransparencyModifier = 1
			return
		end
		if item.Name ~= "Belt" or item:GetAttribute("Drift") ~= 0 then return end
		local speed = item:GetAttribute("TravelSpeed")
		if typeof(speed) ~= "number" then return end
		-- Streamed pieces share one set of arrows for the whole circuit.
		local parent = item.Parent
		if not parent then return end
		local isRing = parent.Name == "MarketCircuit"
		local route = if isRing then parent else item
		if isRing then
			ringBelts[item] = parent
		end
		if routes[route] then return end
		-- Only the two open lanes need margins at their ends.
		local inbound = not isRing and item.CFrame.LookVector.Z < 0
		local arrowSize = if isRing then 7 else math.min(7, item.Size.Z * 0.55)
		-- The cyan lane ends flush against the gold rail. Reserve the full
		-- glowing footprint and fade before wrapping back to the street.
		local margin = if inbound then arrowSize + 0.75 else arrowSize / 2 + 0.2
		local travelLength = if isRing then Circuit.Length else math.max(0.1, item.Size.Z - 2 * margin)
		local count = math.max(1, math.floor(travelLength / 25))
		local step = travelLength / count
		local color = if isRing then Color3.fromRGB(255,189,66)
			elseif inbound then Color3.fromRGB(90,246,235)
			else Color3.fromRGB(255,117,168)
		local elevation = Vector3.new(0, item.Position.Y + 0.42, 0)
		local origin = item.CFrame * CFrame.new(0, 0.42, travelLength/2)
		local function frameAt(distance: number, particle: ParticleEmitter): CFrame
			if isRing then return Circuit.frame(distance) + elevation end
			local along = distance % travelLength
			if inbound then
				local remaining = math.min(along, travelLength - along)
				local fade = math.clamp(1 - remaining / arrowSize, 0, 1)
				if particle.LocalTransparencyModifier ~= fade then
					particle.LocalTransparencyModifier = fade
				end
			end
			return origin * CFrame.new(0, 0, -along)
		end
		local hosts: {{part: BasePart, particle: ParticleEmitter}} = {}
		routes[route] = {hosts = hosts, frameAt = frameAt, speed = speed, step = step}
		local now = workspace:GetServerTimeNow()
		for i = 1, count do
			local offset = (i-1) * step
			local host = Instance.new("Part")
			host.Name = "ArrowEmitter"
			host.Size = Vector3.new(0.05,0.05,0.05)
			host.Anchored = true
			host.CanCollide = false
			host.CanTouch = false
			host.CanQuery = false
			host.Transparency = 1
			local particle = source:Clone()
			host.CFrame = frameAt(offset + now * speed, particle)
			host.Parent = visuals
			particle.Color = ColorSequence.new(color)
			particle.Size = NumberSequence.new(arrowSize)
			particle.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
			particle.EmissionDirection = Enum.NormalId.Top
			particle.Speed = NumberRange.new(0.001)
			particle.Rotation = NumberRange.new(90)
			particle.RotSpeed = NumberRange.new(0)
			particle.SpreadAngle = Vector2.zero
			particle.Acceleration = Vector3.zero
			particle.Drag = 0
			particle.VelocityInheritance = 0
			particle.LockedToPart = true
			particle.Lifetime = NumberRange.new(0.45)
			particle.Rate = 6
			particle.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0,1), NumberSequenceKeypoint.new(0.15,0.05),
				NumberSequenceKeypoint.new(0.8,0.05), NumberSequenceKeypoint.new(1,1),
			})
			particle.LightInfluence = 0
			particle.LightEmission = 0.6
			particle.Enabled = true
			particle.Parent = host
			table.insert(hosts, {part = host, particle = particle})
		end
	end
	for _, item in paths:GetDescendants() do setup(item) end
	paths.DescendantAdded:Connect(setup)
	paths.DescendantRemoving:Connect(function(item)
		local ring = ringBelts[item]
		if ring then
			ringBelts[item] = nil
			if next(ringBelts) then return end
		end
		local route = ring or item
		local motion = routes[route]
		if not motion then return end
		for _, host in motion.hosts do host.part:Destroy() end
		routes[route] = nil
	end)
	RunService.PreRender:Connect(function()
		local now = workspace:GetServerTimeNow()
		for _, motion in routes do
			local distance = now * motion.speed
			for i, host in motion.hosts do
				host.part.CFrame = motion.frameAt(distance + (i-1) * motion.step, host.particle)
			end
		end
	end)
end

return Controller

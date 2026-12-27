--!strict
-- Poses are absolute in pad space so rocking, jumping and hinging never
-- accumulate offsets, even when several openings run at different frame rates.
local CrateOpening = {}

local function ease(a: number): number
	a = math.clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

local function glow(parent: Instance, name: string, color: Color3, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Size = size
	part.Transparency = 1
	part.Parent = parent
	return part
end

function CrateOpening.bind(model: Model, slot: CFrame, color: Color3, reduced: boolean)
	model.WorldPivot = slot
	local bounds, size = model:GetBoundingBox()
	local center = slot:PointToObjectSpace(bounds.Position)
	local half = size * 0.5
	local lid = model:FindFirstChild("BoxLid") or model:FindFirstChild("BoxTop")
	local joint = model:FindFirstChild("LidHinge", true)
	local hinge = if joint and joint:IsA("Attachment") then slot:ToObjectSpace(joint.WorldCFrame)
		else CFrame.new(0, half.Y, half.Z)
	local pieces: { [BasePart]: CFrame } = {}
	local moving: { [BasePart]: boolean } = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			pieces[part] = slot:ToObjectSpace(part.CFrame)
			moving[part] = lid ~= nil and (part == lid or part:IsDescendantOf(lid))
		end
	end
	local white = color:Lerp(Color3.new(1, 1, 1), 0.72)
	local opening = CFrame.new(0, hinge.Y, 0)
	local lining = Vector3.new(size.X * 0.75, 0.08, size.Z * 0.79)
	local inside = if joint then glow(model, "ChestLight", color, lining) else nil
	local underside = if joint then glow(model, "LidLight", Color3.fromRGB(75, 28, 18), lining) else nil
	if underside then
		underside.Material = Enum.Material.Wood
	end
	local orb = glow(model, "PrizeLight", white, Vector3.one)
	orb.Shape = Enum.PartType.Ball
	local tail = glow(model, "PrizeTrail", color, Vector3.one)
	tail.Shape = Enum.PartType.Cylinder
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 9
	light.Brightness = 0
	light.Parent = orb

	local function pose(frame: CFrame, angle: number, fade: number)
		local swung = frame * hinge * CFrame.Angles(angle, 0, 0) * hinge:Inverse()
		for part, offset in pieces do
			part.CFrame = (if moving[part] then swung else frame) * offset
			part.LocalTransparencyModifier = fade
		end
		if inside and underside then
			inside.CFrame = frame * opening * CFrame.new(0, -0.06, 0)
			underside.CFrame = swung * opening * CFrame.new(0, 0.11, 0)
			inside.Transparency = math.max(fade, 1 - ease(angle * 2), 0.32)
			underside.Transparency = math.max(fade, 1 - ease(angle * 2))
		end
	end

	local function rock(a: number, cycles: number, degrees: number)
		-- Speed up each swing by 25% without moving the three burst starts or the jump.
		local phase = (math.clamp(a, 0, 1) * cycles) % 1
		local burst = math.clamp(phase * 1.25 / 0.84, 0, 1)
		local wave = 1.3 * math.sin(burst * math.pi * 2) * math.sin(burst * math.pi)
		local angle = if reduced then 0 else math.rad(degrees) * wave
		-- Rotate around the downhill edge. The opposite corners rise off the pad.
		local edge = CFrame.new(center.X - math.sign(angle) * half.X, center.Y - half.Y, center.Z)
		pose(slot * edge * CFrame.Angles(0, 0, angle) * edge:Inverse(), 0, 0)
	end

	local function jump(a: number, cfg: { [string]: number }): Vector3
		local lift = math.min(a / cfg.Release, 1)
		-- Launch briskly, then slow smoothly into the peak as the lid opens.
		local arc = 1 - (1 - lift) ^ 3
		local turn = ease((lift - 0.2) / 0.8)
		local flight = math.clamp((a - cfg.Release) / (cfg.Impact - cfg.Release), 0, 1)
		local height = cfg.Height * (if reduced then 0.6 else 1)
		local setback = cfg.Setback * (if reduced then 0.5 else 1)
		local apex = Vector3.new(0, half.Y + height, setback)
		local pitch = -(math.pi - math.atan2(setback, apex.Y)) * turn
		-- Swing the hinge out to one side so the lid doesn't hide the opening
		-- from the player standing in front of the display.
		local rotation = CFrame.Angles(pitch, 0, 0) * CFrame.Angles(0, math.rad(110) * turn, 0)
		local clearance = half.X * math.abs(rotation.XVector.Y) + half.Y * math.abs(rotation.YVector.Y)
			+ half.Z * math.abs(rotation.ZVector.Y)
		local y = math.max(clearance, half.Y + height * arc - 1.6 * flight ^ 2)
		local position = Vector3.new(0, y, setback * ease(lift))
		local frame = slot * CFrame.new(position) * rotation * CFrame.new(-center)
		local open = ease((lift - 0.63) / 0.37)
		local angle = math.rad(cfg.LidAngleDeg) * (open + 0.06 * math.sin(math.pi * flight * 2) * (1 - flight))
		local fade = ease((flight - 0.24) / 0.55)
		pose(frame, angle, fade)

		-- Launch the light from the mouth at its apex. Its destination stays
		-- fixed even as the spent shell falls away.
		local origin = slot:PointToWorldSpace(apex * (1 - (hinge.Y - center.Y) / apex.Magnitude))
		local target = slot:PointToWorldSpace(Vector3.new(0, 0.16, 0))
		local t = flight * (0.48 + 0.52 * flight)
		local tip = if a < cfg.Release then (frame * opening).Position else origin:Lerp(target, t)
		local radius = 0.62 * open * (1 - ease((flight - 0.84) / 0.16))
		orb.Size = Vector3.one * math.max(0.02, radius * 2)
		orb.Position = tip
		orb.Transparency = if radius > 0 then 1 - open else 1
		light.Brightness = 2.5 * radius
		local length = math.min(t * (origin - target).Magnitude, 2.8) * (1 - ease((flight - 0.78) / 0.22))
		tail.Size = Vector3.new(math.max(0.02, length), 0.36, 0.36)
		tail.CFrame = CFrame.lookAt(tip, tip + (target - origin)) * CFrame.new(0, 0, length / 2) * CFrame.Angles(0, math.pi / 2, 0)
		tail.Transparency = if length > 0.05 then 0.32 else 1
		return tip
	end

	return rock, jump
end

return CrateOpening

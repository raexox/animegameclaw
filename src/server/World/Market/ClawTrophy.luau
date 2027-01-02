--!strict
-- Static centerpiece of the market pagoda. All heights are relative to its steps.
local Kit = require(script.Parent.Kit)
local BuildKit = require(script.Parent.Parent.BuildKit)
local ArtKit = require(script.Parent.Parent.ArtKit)
local C = Kit.C
local cf, rot, v = CFrame.new, CFrame.Angles, Vector3.new
local brass = Color3.fromRGB(255, 173, 43)
local edge = Color3.fromRGB(255, 222, 133)
local steel = Color3.fromRGB(154, 175, 204)
local enamel = Color3.fromRGB(47, 49, 79)
local quarter = math.pi / 2
local Trophy = {}

local function drum(parent: Instance, name: string, frame: CFrame, h: number, d: number, color: Color3, glow: boolean?)
	return BuildKit.cylinder(parent, name, h, d, frame, color, {
		Collide = false, Shadow = false,
		Material = if glow then Enum.Material.Neon else Enum.Material.SmoothPlastic,
	})
end

local function winch(trophy: Model, base: CFrame)
	local hub = Kit.model(trophy, "Winch")
	local function ring(name: string, y: number, height: number, diameter: number, color: Color3, glow: boolean?)
		return drum(hub, name, base * cf(0, y, 0), height, diameter, color, glow)
	end
	ring("CeilingMount", 27.25, 0.85, 6.6, enamel)
	ring("Retainer", 26.8, 0.32, 5.4, brass)
	ring("Piston", 25.9, 1.9, 2.8, steel)
	ring("Seal", 26.35, 0.52, 3.6, C.Ink)
	ring("PowerBand", 26.05, 0.2, 3.4, C.Cyan, true)
	ring("Crown", 25.35, 0.66, 5.3, brass)
	ring("UpperLip", 24.86, 0.46, 7.35, edge)
	ring("Shell", 23.55, 2.3, 8.1, brass)
	ring("Bumper", 23.6, 1.45, 8.25, enamel)
	ring("LightBand", 23.6, 0.26, 8.32, C.Cyan, true)
	ring("LowerLip", 22.42, 0.28, 8.45, edge)
	ring("Gearbox", 21.83, 1, 7.7, C.Ink)
	ring("Socket", 21.1, 0.6, 5.7, brass)
	local lamp = ring("Downlight", 20.77, 0.25, 4.7, C.Pearl, true)
	local light = Instance.new("PointLight")
	light.Range = 22
	light.Brightness = 1.65
	light.Color = Color3.fromRGB(255, 232, 202)
	light.Parent = lamp
	for i = 0, 3 do
		local face = base * rot(0, i * quarter, 0) * cf(0, 23.6, 4.08)
		local badge = face * rot(0, 0, quarter / 2)
		Kit.block(hub, "Crest", v(1.82,1.82,0.38), badge, edge)
		Kit.block(hub, "Inset", v(1.4,1.4,0.25), badge * cf(0,0,0.24), C.Red)
		Kit.block(hub, "Jewel", v(0.78,0.78,0.22), badge * cf(0,0,0.41), C.Gold, "Glow")
	end
end

-- Each arm folds down the diagonal of the crate, leaving the artwork clear.
-- Local X is the hinge axis, +Z points out from the center of the winch.
local function prong(trophy: Model, base: CFrame, index: number)
	local arm = Kit.model(trophy, "Prong" .. index)
	local frame = base * rot(0, (index - 0.5) * quarter, 0)
	local function bar(name: string, a: Vector3, b: Vector3, depth: number, width: number, color: Color3, glow: boolean?)
		local pose = frame * CFrame.lookAt((a+b)/2, b, Vector3.xAxis)
		-- Terminate the decorative strips inside the hinge instead of flush with the arm.
		local inset = if name=="Inlay" or name=="Edge" then 0.1 else 0
		Kit.block(arm, name, v(depth,width,(b-a).Magnitude-inset), pose, color, if glow then "Glow" else nil)
	end
	local function hinge(at: Vector3, diameter: number)
		local pin = frame * cf(at) * rot(0,0,-quarter)
		drum(arm, "Knuckle", pin, 2.38, diameter, enamel)
		drum(arm, "Bushing", pin, 2.54, diameter * 0.76, edge)
		drum(arm, "Axle", pin, 2.68, diameter * 0.52, C.Red)
		drum(arm, "Pin", pin, 2.78, diameter * 0.26, edge)
	end
	local shoulder = v(0,21.8,3.72)
	local elbow = v(0,18.25,7.92)
	local wrist = v(0,9.25,7.96)
	local heel = v(0,6.82,6.77)
	bar("UpperArm", shoulder, elbow, 1.65, 2.16, brass)
	bar("Inlay", shoulder, elbow, 0.65, 2.21, edge)
	bar("Ram", shoulder + v(0,-0.92,-0.34), elbow + v(0,-1.5,-0.4), 0.56, 0.78, steel)
	bar("Forearm", elbow, wrist, 1.68, 1.94, brass)
	bar("Edge", elbow, wrist, 0.68, 2.02, edge)
	bar("Channel", v(0,16.9,8.76), v(0,10.6,8.79), 0.25, 1.15, enamel)
	bar("Charge", v(0,16.4,8.9), v(0,13.2,8.92), 0.1, 0.47, C.Cyan, true)
	bar("Jaw", wrist, heel, 1.35, 2.04, brass)
	bar("Hook", heel + v(0,0,0.32), v(0,6.82,4.85), 1.04, 1.94, edge)
	Kit.block(arm, "Grip", v(1.9,0.3,1.72), frame * cf(0,7.25,5.62), C.Ink)
	hinge(shoulder, 2.45)
	hinge(elbow, 2.68)
	hinge(wrist, 2.15)
end

function Trophy.build(pagoda: Model, base: CFrame): Model
	local trophy = Instance.new("Model")
	trophy.Name = "GoldenClaw"
	winch(trophy, base)
	for i = 1, 4 do prong(trophy, base, i) end
	-- The front of the chest faces the street. Its pivot is above the mesh center.
	local prize = Kit.model(trophy, "PiratePrize")
	ArtKit.PlaceCrate("PirateCrateBody", "Normal", prize, base * cf(0,12.65,0) * rot(0,math.pi,0), {Scale = 7.5})
	trophy.Parent = pagoda
	return trophy
end

return Trophy

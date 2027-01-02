--!strict
local Kit = require(script.Parent.Kit)
local Circuit = require(game:GetService("ReplicatedStorage").Shared.Modules.MarketCircuit)
local C, block = Kit.C, Kit.block
local cf, rot, v = CFrame.new, CFrame.Angles, Vector3.new
local Transit = {}
local HALF_WIDTH = 7
local STEPS = 6
local QUARTER = math.pi/2

-- The outer strips guide an idle rider back onto the circuit after a transfer
-- or a bend. The flat middle has no lateral force. Markings never collide.
local function belt(parent: Instance, frame: CFrame, length: number, speed: number, tint: Color3, bend: number?)
	local extra = if bend then 2*HALF_WIDTH*math.tan(QUARTER/(2*STEPS)) else 0
	-- The three physical strips overlap in turns. Cover them with one visual
	-- surface per segment, staggering adjacent seams without changing collision.
	local lift = if bend then 0.014*(1+bend%2) else 0
	local function strip(x: number, width: number, drift: number)
		local surface = block(parent,"Belt",v(width,0.38,length+extra),frame*cf(x,0.56,0),C.Ink,"studchess",true)
		surface.CustomPhysicalProperties = PhysicalProperties.new(1, 1.65, 0, 100, 100)
		surface:SetAttribute("TravelSpeed",speed)
		surface:SetAttribute("Drift",drift)
		if bend then surface.Transparency = 1 end
	end
	if parent.Name == "MarketCircuit" then
		strip(0,6,0)
		strip(-5,4,5)
		strip(5,4,-5)
	else
		strip(0,2*HALF_WIDTH,0)
	end
	if bend then
		block(parent,"BendCover",v(2*HALF_WIDTH,0.24,length+extra),frame*cf(0,0.63+lift,0),C.Ink,"studchess")
	end
	for _,s in {-1,1} do
		local railLength = if bend then length - s*extra else length
		block(parent,"Guide",v(0.48,0.08,railLength+0.1),frame*cf(s*(HALF_WIDTH-0.3),0.77+lift,0),tint,"Glow")
	end
	local marks = math.max(1,math.round(length/11))
	for i=1,marks do
		local z = ((i-0.5)/marks-0.5)*length
		for _,s in {-1,1} do
			block(parent,"Chevron",v(4.7,0.07,1.1),frame*cf(s*1.9,0.81+lift+s*0.01,z)*rot(0,-s*0.52,0),tint,"Glow")
		end
	end
end

function Transit.build(root: Instance)
	local paths = Kit.group(root, "Conveyors")
	local avenue = Kit.group(paths, "ArcadeStreet")
	-- The northbound lane feeds directly onto the south edge of the circuit.
	-- Leave the return lane a walk-on entrance so riders can stay on the loop.
	belt(avenue,cf(-11,0,295),576,36,C.Cyan)
	belt(avenue,cf(11,0,298.5)*rot(0,math.pi,0),569,36,C.Pink)
	local ring = Kit.group(paths,"MarketCircuit")
	local segmentLength = 2 * Circuit.Radius * math.tan(QUARTER / (2 * STEPS))
	for i=0,3 do
		local start = i * Circuit.Side
		belt(ring, Circuit.frame(start + Circuit.Straight / 2), Circuit.Straight, 28, C.Gold)
		for j=1,STEPS do
			local midpoint = start + Circuit.Straight + (j - 0.5) * Circuit.Arc / STEPS
			belt(ring, Circuit.frame(midpoint), segmentLength, 28, C.Gold, j)
		end
	end
end

-- Anchored belts keep their position. Velocity is set after the baked map
-- enters Workspace so it also works after saving and reopening the place.
function Transit.start(root: Instance)
	local paths = root:FindFirstChild("Conveyors")
	if not paths then return end
	for _,part in paths:GetDescendants() do
		if part:IsA("BasePart") then
			local speed = part:GetAttribute("TravelSpeed")
			if typeof(speed) == "number" then
				local drift = part:GetAttribute("Drift") or 0
				part.AssemblyLinearVelocity = part.CFrame.LookVector * speed + part.CFrame.RightVector * drift
			end
		end
	end
end

return Transit

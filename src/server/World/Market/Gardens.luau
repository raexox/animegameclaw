--!strict
local Kit = require(script.Parent.Kit)
local C, block = Kit.C, Kit.block
local cf, rot, v, rgb = CFrame.new, CFrame.Angles, Vector3.new, Color3.fromRGB
local Gardens = {}

-- Reuse the place's single-mesh trees in the distance. Hero trees have studded
-- layered crowns and forked trunks, with collisions only on the main trunk.
function Gardens.prop(parent: Instance, name: string, pivot: CFrame, scale: number)
	local kit = game.ReplicatedStorage:FindFirstChild("ArtKit")
	local source = kit and kit:FindFirstChild("Pz_" .. name, true)
	if not source or not source:IsA("MeshPart") then return end
	local mesh = source:Clone()
	mesh.Size *= scale
	mesh.PivotOffset = cf(source.PivotOffset.Position * scale) * source.PivotOffset.Rotation
	mesh:PivotTo(pivot)
	mesh.Anchored = true
	mesh.CanCollide = false
	mesh.CanQuery = false
	mesh.CanTouch = false
	mesh.Parent = parent
end

function Gardens.sakura(parent: Instance, base: CFrame, scale: number)
	local m = Kit.model(parent, "FloweringCherry")
	local function piece(name: string, size: Vector3, frame: CFrame, color: Color3, solid: boolean?)
		block(m, name, size * scale, base * cf(frame.Position * scale) * frame.Rotation, color, "studchessbigger", solid)
	end
	piece("Trunk", v(2.4, 9, 2.6), cf(0, 4.2, 0) * rot(0, 0, 0.09), C.Wood, true)
	for i = 0, 4 do
		local turn = rot(0, i * 2.4, 0)
		local rise = i % 3
		piece("Fork", v(1.4, 8, 1.4), turn * cf(2.2, 8 + rise, 0) * rot(0, 0, -0.82), C.Wood)
		local top = turn * cf(5, 11.4 + rise, 0) * rot(0, 0.24, 0.07)
		piece("Petals", v(8, 3.8, 7), top, if i%2 == 0 then C.Pink else rgb(239, 108, 163))
		piece("Blossoms", v(7, 2.8, 6), top * cf(-0.4, 2.2, 0.3), C.Blossom)
	end
	piece("Crown", v(11, 4, 10), cf(0, 15, 0), C.Blossom)
	piece("Crown", v(8, 2.6, 7), cf(-0.8, 17, 0) * rot(0, 0.42, 0), rgb(255, 203, 217))
end

function Gardens.bed(parent: Instance, base: CFrame, scale: number)
	local m = Kit.model(parent, "SakuraPlanter")
	block(m, "Stone", v(14, 1.5, 14), base * cf(0, 0.75, 0), C.Slate, "stud", true)
	block(m, "Lip", v(14.4, 0.4, 14.4), base * cf(0, 1.55, 0), C.Pearl, "stud")
	block(m, "Lawn", v(13, 0.8, 13), base * cf(0, 1.9, 0), C.Leaf, "studchessbigger", true)
	Gardens.sakura(m, base * cf(0, 2.2, 0), scale)
	for i=0,3 do
		local edge = base * rot(0, i * math.pi/2, 0)
		block(m, "Hedge", v(5, 2, 4), edge * cf(-3.7, 2.7, 3.7), C.Moss, "stud")
		block(m, "Azalea", v(3.4, 1, 2.6), edge * cf(-4.2, 3.8, 4), if i%2==0 then C.Pink else C.Pearl, "stud")
	end
end

local function cedar(parent: Instance, base: CFrame, size: number)
	block(parent, "Cedar", v(2, 9, 2)*size, base * cf(0, 4*size, 0), C.Wood, "studchessbigger")
	for i=1,3 do
		local w = 15 - 3*i
		block(parent, "Needles", v(w, 6, w)*size, base * cf(0,(4*i+5)*size,0) * rot(0,i*0.35,0),
			C.Moss:Lerp(C.Leaf, (i-1)*0.37), "studchessfloor")
	end
end

-- Local -Z faces down into the valley. Barriers overlap behind the first ledge,
-- independent of the random silhouettes or the gaps between individual summits.
local function ridge(parent: Instance, base: CFrame, length: number, rng: Random)
	local wall = block(parent, "MountainBoundary", v(length+12, 800, 5), base * cf(0, 390, 0), C.Ink, nil, true)
	wall.Transparency = 1
	wall.CastShadow = false
	local count = math.ceil(length/62)
	for i=0,count do
		local x = (i/count-0.5)*length
		local peak = base * cf(x, 0, rng:NextNumber(65, 92)) * rot(0, rng:NextNumber(-0.5,0.5), 0)
		local h = rng:NextNumber(104, 226)
		local rock = rgb(89, 99, 145):Lerp(rgb(143, 139, 174), rng:NextNumber())
		-- Intersect tilted slabs at the summit for a faceted, asymmetric silhouette.
		block(parent,"Ridge",v(135,95,104),peak*cf(0,35,0),rock,"studchessfloor")
		for facet=0,2 do
			local tip = peak * cf(facet*12, h*(1-facet*0.16), -facet*17)
				* rot(0, facet*0.72, 0.61 + 0.16*math.sin(i+facet))
			local width = h*0.64
			block(parent,"Granite",v(width,width,58),tip * cf(-width/2,-width/2,0),
				rock:Lerp(C.Slate,facet*0.16),"studchessfloor")
			if facet==0 and h>165 then
				block(parent,"Snow",v(32,32,59),tip * cf(-15,-15,0), C.Pearl,"studchessfloor")
			end
		end
		local ledge = base * cf(x,0,-6) * rot(0,rng:NextNumber(-0.3,0.3),0)
		local rise = rng:NextNumber(30,70)
		for t=0,1 do
			local y = rise/(1+2*t)
			local lip = ledge * cf(0,0,-33*t)
			block(parent, "Escarpment", v(85, y+5, 56), lip * cf(0,y/2-2.5,0), rgb(88, 94, 120), "studchessfloor", true)
			block(parent, "Moss", v(87,3,58), lip * cf(0,y,0), C.Moss:Lerp(C.Leaf, rng:NextNumber()), "studchessfloor", true)
			cedar(parent, lip * cf(-19, y+1, -9), rng:NextNumber(0.85,2))
			Gardens.prop(parent, "SakuraB", lip * cf(11, y+1, -7), rng:NextNumber(1,2.35))
		end
		if i%3==0 then
			Gardens.prop(parent, "Cloud", base * cf(x, h*0.64, -45), rng:NextNumber(1.3,2.6))
		end
	end
end

local function bridge(parent: Instance, base: CFrame)
	local m = Kit.model(parent,"MoonBridge")
	for i=-5,5 do
		local frame = base * cf(i*6, 6-0.21*i*i, 0) * rot(0,0,math.atan(-0.07*i))
		block(m,"Planks",v(6.5,1,13),frame,C.Red,"stud",true)
		for _,s in {-1,1} do
			block(m,"Handrail",v(6.6,0.6,0.7),frame * cf(0,3.8,s*6),C.Red,"stud",true)
			block(m,"Post",v(0.7,4.8,0.7),frame * cf(0,1.8,s*6),C.Wood,"stud",true)
			block(m,"Finial",v(1,0.65,1),frame * cf(0,4.4,s*6),C.Gold)
		end
	end
end

local function falls(parent: Instance, base: CFrame, rng: Random)
	local m = Kit.model(parent,"JadeFalls")
	for i=-3,3 do
		local h = if i==0 then 72 else rng:NextNumber(36,92)
		local summit = base * cf(i*22,0,math.abs(i)*5)
		block(m,"Outcrop",v(28,h+3,44),summit * cf(0,h/2-1.5,0),C.Slate,"studchessfloor",true)
		block(m,"Grass",v(29,2,45),summit * cf(0,h,0),C.Leaf,"studchessfloor",true)
		if i~=0 then Gardens.prop(m,"Sakura",summit * cf(0,h+1,-6),1.55) end
	end
	for i=-3,3 do
		block(m,"Cascade",v(3.5,74,5),base * cf(i*3.4,36,-23+math.abs(i)*0.22),
			if i%2==0 then rgb(127,225,252) else C.Water,"studchessbigger")
	end
	for i=0,5 do
		local pool = base * cf(4*math.sin(i),0,-40-i*22)
		local width = 94 - 10*i
		block(m,"Pool",v(width,0.45,34),pool * cf(0,0.05+i*0.018,0),C.Water,"studchessfloor",true)
		for _,s in {-1,1} do
			local edge = pool * cf(s*width/2,0,0)
			block(m,"RiverRock",v(10,7,15),edge * rot(0,i,0.26),C.Slate,"studchessbigger",true)
			block(m,"Ripples",v(rng:NextNumber(4,14),0.08,0.65),pool * cf(s*width/4,0.4,rng:NextNumber(-12,12)),C.Pearl)
		end
	end
	for i=-5,5 do
		block(m,"Mist",v(6, rng:NextNumber(2,8),7),base * cf(3*i,1,-28+rng:NextNumber(-4,1)) * rot(0,i,0.38),C.Pearl,"studchessbigger")
	end
	bridge(m,base * cf(0,0,-128))
end

function Gardens.valley(root: Instance)
	local land = Kit.group(root,"Valley")
	local rng = Random.new(8401)
	-- The two hand-placed green decks remain untouched. This continuous floor
	-- extends under their edges and catches every transition to the gardens.
	block(land,"Meadow",v(740,6,1300),cf(0,-3.08,70),rgb(69,161,84),"studchessfloor",true)
	local peaks = Kit.group(land,"MountainRange")
	for _,s in {-1,1} do
		ridge(peaks,cf(350*s,0,70)*rot(0,s*math.pi/2,0),1260,rng)
		ridge(peaks,cf(0,0,70+s*630)*rot(0,if s==1 then 0 else math.pi,0),700,rng)
	end
	falls(land,cf(0,0,-480)*rot(0,math.pi,0),rng)
	local forest = Kit.group(land,"Forest")
	for _,s in {-1,1} do
		for i=0,7 do
			local grove = cf(s*(23+i*26),0,599+9*math.sin(i*2))
			Gardens.prop(forest,"Sakura",grove,2.1+0.5*math.sin(i))
			cedar(forest,grove*cf(10,0,14),1.35)
		end
		for i=1,68 do
			local z = rng:NextNumber(-475,560)
			local x = rng:NextNumber(if z>105 then 218 else 195, 288)
			local base = cf(x*s,0,z)*rot(0,rng:NextNumber(0,6.28),0)
			if i%3==0 then
				cedar(forest,base,rng:NextNumber(0.8,2.1))
			else
				Gardens.prop(forest,"Sakura",base,rng:NextNumber(1.1,2.6))
			end
			if i%4==0 then
				block(forest,"Boulder",v(16,12,17),base*cf(9,0,8)*rot(0,0.3,0.4),C.Slate,"studchessfloor",true)
			end
		end
		for i=1,22 do
			local x,z = s*rng:NextNumber(87,200), rng:NextNumber(-470,-290)
			local base = cf(x,0,z) * rot(0,i,0)
			if i%4==0 then Gardens.sakura(forest,base,1.5) else cedar(forest,base,rng:NextNumber(1,2)) end
		end
	end
end

return Gardens

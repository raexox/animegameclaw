--!strict
local Kit = require(script.Parent.Kit)
local BuildKit = require(script.Parent.Parent.BuildKit)
local C, block = Kit.C, Kit.block
local cf, rot, v, rgb = CFrame.new, CFrame.Angles, Vector3.new, Color3.fromRGB
local Gardens = {}
local grass = rgb(69,161,84)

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

-- Keep the artist's orientation even for individual MeshParts with rotated pivots.
function Gardens.place(parent: Instance, name: string, base: CFrame, height: number, petals: boolean?): Model
	local library = workspace:FindFirstChild("mesh_grab")
	local source = library and library:FindFirstChild(name)
	assert(source and not name:lower():match("_reference$"), "Missing scenery source: " .. name)
	local m = Instance.new("Model")
	m.Name = if name == "MeshPart" then "Pebbles" else name
	source:Clone().Parent = m
	for _, p in m:GetDescendants() do
		if p:IsA("LuaSourceContainer") or p:IsA("JointInstance") or p:IsA("WeldConstraint") then
			p:Destroy()
		elseif p:IsA("BasePart") then
			p.Anchored = true
			p.CanCollide = name == "bigrock" or name == "medium rock"
			p.CanTouch = false
			p.CanQuery = p.CanCollide
			if name=="Japanese Sakura Stone Toro Lantern" and p:IsA("Part") then
				-- Recess the paper behind the grille and bring its cross rails forward.
				if p.Name=="Light" then
					p.Size *= v(0.92,1,0.92)
				elseif p.Name=="Part" and p.Size.Y<0.2 then
					p.Size += v(0.064,if p.Size.Z>0.8 then 0.026 else 0,0)
				end
			end
			if name == "Cherry Blossom M" and p.Name == "flower particles" and not petals then
				p:Destroy()
			end
		elseif p:IsA("ParticleEmitter") and petals then
			p.Rate = 1
		end
	end
	m.WorldPivot = CFrame.identity
	local bounds, size = m:GetBoundingBox()
	m.WorldPivot = cf(bounds.Position - v(0,size.Y/2,0))
	m:ScaleTo(height / size.Y)
	m:PivotTo(base)
	m.Parent = parent
	return m
end

local place = Gardens.place
function Gardens.sakura(parent: Instance, base: CFrame, scale: number)
	place(parent,"Cherry Blossom M",base * rot(0,base.X*0.7+base.Z,0),21*scale,scale==1.54)
end

function Gardens.bed(parent: Instance, base: CFrame, scale: number)
	local m = Kit.model(parent, "SakuraPlanter")
	block(m, "Stone", v(14, 1.5, 14), base * cf(0, 0.75, 0), C.Slate, "stud", true)
	block(m, "Lip", v(14.4, 0.4, 14.4), base * cf(0, 1.55, 0), C.Pearl, "stud")
	block(m, "Lawn", v(13, 0.8, 13), base * cf(0, 1.9, 0), grass, "studchessbigger", true)
	Gardens.sakura(m,base*cf(0,2.2,0),scale)
	for i=0,3 do
		local corner = base * rot(0,i*math.pi/2,0) * cf(-4,2.24,4)
		place(m,if i%2==0 then "White Flower Bush" else "Fern",corner,if i%2==0 then 3.4 else 2)
		place(m,"Flower",corner*cf(2,0,0),1.5)
	end
end

local function lilies(m: Instance, at: CFrame)
	place(m,"Lilypad",at,0.12)
	place(m,"Lilypad",at*cf(3,0,-2)*rot(0,2,0),0.08)
	place(m,"pond flowers",at*cf(1,-2,0),3.6)
end

function Gardens.lamp(parent: Instance, base: CFrame)
	local lamp = place(parent,"Japanese Sakura Stone Toro Lantern",base,9)
	lamp.Name = "AvenueToro"
	local glow = rgb(255,180,120)
	for _,p in lamp:GetDescendants() do
		if p:IsA("PointLight") then
			p.Color, p.Brightness, p.Range = glow, 1.15, 9
		elseif p:IsA("BasePart") and p.Name=="Light" then
			p.Color = glow
		end
	end
	local foot = block(lamp,"Footing",v(2.5,1.5,2.5),base*cf(0,0.75,0),C.Slate,nil,true)
	foot.Transparency = 1
	foot.CastShadow = false
end

-- Local -Z faces out from the garden.
function Gardens.bench(parent: Instance, base: CFrame)
	local bench = Kit.model(parent,"GardenBench")
	local bronze, brass = rgb(66,52,66), rgb(222,163,83)
	local function piece(name: string, size: Vector3, at: CFrame, color: Color3, round: boolean?)
		local p = block(bench,name,size,base*at,color) :: Part
		p.Material = Enum.Material.SmoothPlastic
		if round then p.Shape = Enum.PartType.Cylinder end
	end
	local function board(at: CFrame, length: number, color: Color3)
		local span = length-0.54
		piece("Cedar",v(span,0.17,0.54),at,color)
		for _,s in {-1,1} do
			piece("Bullnose",v(0.14,0.54,0.54),at*cf(s*span/2,0,0)*rot(0,0,math.pi/2),color,true)
		end
	end
	for i=-2,2 do
		board(cf(0,1.9+0.03*i*i,i*0.62),10-0.085*i*i,rgb(173+6*(i%2),88+5*(i%2),53))
	end
	local back = cf(0,2.1,1.28)*rot(0.21,0,0)
	for i=1,3 do
		board(back*cf(0,0.62*i,0)*rot(-math.pi/2,0,0),9.3+i*0.18,rgb(184,97,58))
	end
	for _,s in {-1,1} do
		local x = 3.55*s
		piece("Saddle",v(0.32,0.25,2.98),cf(x,1.73,0),bronze)
		piece("Spine",v(0.23,2.65,0.22),back*cf(x,0.77,0.18),bronze)
		for _,d in {-1,1} do
			piece("Leg",v(0.29,1.75,0.26),cf(x,0.84,d*1.01)*rot(-d*0.29,0,0),bronze)
			piece("Ferrule",v(0.33,0.14,0.34),cf(x,0.07,d*1.24),brass)
		end
		for _,y in {0.62,1.86} do
			piece("Pin",v(0.05,0.13,0.13),back*cf(x,y,-0.095)*rot(0,math.pi/2,0),brass,true)
		end
	end
	Kit.textureArchitecture(bench,"bench")
end

function Gardens.basin(m: Instance, garden: CFrame)
	-- Keep the lilies at their original waterline above a shallow tiled bed.
	block(m,"BasinBed",v(45,0.28,45),garden*cf(0,0.14,0),rgb(64,111,127),"studchessbigger",true)
	for i=0,3 do
		local edge = garden*rot(0,i*math.pi/2,0)
		block(m,"GardenWall",v(47,1.46,2),edge*cf(1,0.73,23.5),C.Slate,"stud",true)
		block(m,"Coping",v(47,0.2,2),edge*cf(1,1.56,23.5),rgb(155,161,183),"stud",true)
		block(m,"Shelf",v(43.5,0.54,1.5),edge*cf(0.75,0.55,21.75),rgb(113,158,155),"studchessbigger",true)
	end
	local water = block(m,"Pond",v(45,0.08,45),garden*cf(0,1.45,0),rgb(55,208,232))
	water.Transparency = 0.57
	water.CastShadow = false
end

function Gardens.pond(parent: Instance, garden: CFrame)
	local m = Kit.model(parent,"MirrorGarden")
	Gardens.basin(m,garden)
	block(m,"Island",v(25,2.12,25),garden*cf(1,1.34,1)*rot(0,0.32,0),grass,"studchessbigger",true)
	Gardens.sakura(m,garden*cf(1,2.4,1),1.54)
	place(m,"Japanese Sakura Stone Toro Lantern",garden*cf(-8,2.4,7),6)
	for j=0,3 do
		local edge = garden*rot(0,j*math.pi/2,0)
		lilies(m,edge*cf(4,1.5,19))
		place(m,"White Flower Bush",edge*cf(5,2.2,7),4)
		place(m,"Fern",edge*cf(1,2.3,10),2.5)
	end
end

local function rockBuilder(parent: Instance)
	local source = workspace.mesh_grab.bigrock :: MeshPart
	return function(name: string, at: CFrame, width: number, height: number, depth: number, tint: Color3)
		local p = source:Clone()
		p.Name = name
		p.Size = v(width,height,depth)
		p.CFrame = at * cf(0,height/2,0)
		p.Color = tint
		p.Anchored = true
		p.CanCollide = name == "Outcrop" or name == "Talus"
		p.CanTouch = false
		p.CanQuery = p.CanCollide
		p.Parent = parent
	end
end

-- Separate seed so reshaping the skyline never moves the terraces or forest.
local function ridgeline(parent: Instance, base: CFrame, length: number)
	local crag = rockBuilder(parent)
	local rng = Random.new(19371 + base.X*3 + base.Z)
	local function roll(lo: number, hi: number): number
		return rng:NextNumber(lo,hi)
	end
	-- Broad shoulders behind the spires. Tilt across the ridge, away from the paths.
	local spans = math.ceil(length/62)
	for i=0,spans do
		local x = (i/spans-0.5)*length + roll(-9,9)
		local foot = base*cf(x,-18,roll(64,82))*rot(0,0,roll(-0.18,0.18))*rot(0,roll(-0.28,0.28),0)
		local stone = rgb(89,99,134):Lerp(rgb(125,135,165),roll(0,1))
		crag("Shoulder",foot,roll(142,202),roll(134,196),roll(88,116),stone)
	end
	-- Run the distant layer past both ends so diagonal views see a continuous saddle.
	local extent = length/2+200
	local steps = math.ceil(2*extent/70)
	local phase = roll(0,2*math.pi)
	for i=0,steps do
		local x = (2*i/steps-1)*extent + roll(-8,8)
		local foot = base*cf(x,-24,roll(176,220))*rot(0,0,roll(-0.12,0.12))*rot(0,roll(-0.42,0.42),0)
		local height = 268 + 26*math.sin(x/94+phase) + roll(-12,29)
		local stone = rgb(109,122,157):Lerp(rgb(149,159,189),roll(0,1))
		local width,depth = roll(238,308),roll(150,197)
		crag("HighRidge",foot,width,height,depth,stone)
		-- Snow follows the tilt of the tallest distant peaks, above the inner summits.
		if foot.Y + foot.UpVector.Y*height > 255 then
			crag("Snow",foot*cf(0,height*0.55,0),width*0.79,height*0.49,depth*0.79,rgb(224,233,250))
		end
	end
end

-- Local -Z faces into the valley. The rock silhouettes are decorative,
-- independent of the four overlapping perimeter walls.
local function ridge(parent: Instance, base: CFrame, length: number, rng: Random)
	local wall = block(parent, "MountainBoundary", v(length+12, 800, 5), base * cf(0, 390, 0), C.Ink, nil, true)
	wall.Transparency = 1
	wall.CastShadow = false
	ridgeline(parent,base,length)
	local crag = rockBuilder(parent)
	local detail = Random.new(7821 + base.X*2 + base.Z)
	local function roll(low: number, high: number): number
		return detail:NextNumber(low,high)
	end
	local count = math.ceil(length/62)
	for i=0,count do
		local x = (i/count-0.5)*length
		local peak = base * cf(x, 0, rng:NextNumber(65,92)) * rot(0,rng:NextNumber(-0.5,0.5),0)
		local h = rng:NextNumber(104,226)
		local rock = rgb(91,101,137):Lerp(rgb(136,143,174),rng:NextNumber())
		local crest = peak*cf(0,-14,32)*rot(0,roll(-2,2),roll(-0.12,0.12))
		local width,depth = roll(138,202),roll(122,164)
		local height = h+25
		crag("Summit",crest,width,height,depth,rock)
		for j=-1,1 do
			local spur = base*cf(x+j*24,-10,roll(10,36))*rot(0,roll(-3,3),roll(-0.14,0.14))
			crag("Buttress",spur,roll(48,100),h*roll(0.49,0.86),roll(43,73),rock:Lerp(C.Slate,roll(0.04,0.48)))
		end
		local ledge = base*cf(x,0,-6)*rot(0,rng:NextNumber(-0.3,0.3),0)
		local rise = rng:NextNumber(30,70)
		for t=0,1 do
			local y = rise/(1+2*t)
			local lip = ledge * cf(0,0,-33*t)
			local stone = rgb(85,95,119):Lerp(rock,roll(0.15,0.68))
			block(parent,"Escarpment",v(85,y+5,56),lip*cf(0,y/2-2.5,0),stone,"studchessfloor",true)
			block(parent,"Moss",v(87,3,58),lip*cf(0,y,0),C.Moss:Lerp(C.Leaf,rng:NextNumber()),"studchessfloor",true)
			-- Irregular buttresses soften the long straight edges of the walkable terraces.
			for side=-1,1 do
				local edge = lip*cf(side*22+roll(-6,6),-4,roll(-32,-28))*rot(0,roll(-3,3),0)
				crag("Outcrop",edge,roll(33,49),y*roll(1.02,1.36)+6,roll(18,29),stone:Lerp(rgb(158,162,170),roll(0.1,0.75)))
			end
			place(parent,"Realistic Tree",lip*cf(-19,y+0.8,-9),rng:NextNumber(21,45))
			if (i+t)%3==0 then
				Gardens.sakura(parent,lip*cf(11,y+1,-7),rng:NextNumber(1,1.8))
			elseif detail:NextNumber()<0.55 then
				place(parent,"Realistic Tree",lip*cf(roll(-7,13),y+0.8,-12),roll(13,24))
			end
			local fringe = lip*cf(roll(-15,15),y+1.1,-26)
			place(parent,"Fern",fringe*rot(0,i,0),roll(4,7))
			if t==1 then
				local foot = lip*cf(roll(-18,18),-1,-34)*rot(0,roll(-3,3),0)
				crag("Talus",foot,roll(21,32),roll(8,16),roll(16,25),rgb(139,145,158))
				place(parent,"Fern",foot*cf(6,0.8,6),roll(3,6))
				if i%2==0 then place(parent,"White Flower Bush",foot*cf(-8,0.8,5),5) end
			end
		end
		if i%2==0 then
			place(parent,"bigrock",ledge*cf(0,-12,-49),rng:NextNumber(40,72))
		end
	end
end

function Gardens.bridge(parent: Instance, base: CFrame)
	local m = Kit.model(parent,"MoonBridge")
	local lacquer = rgb(163,39,43)
	local wood = rgb(68,35,42)
	local gilt = rgb(231,163,75)
	local function height(x: number): number
		return 6 - 0.0058333333*x*x
	end
	local function span(name: string, a: Vector3, b: Vector3, width: number, thickness: number, color: Color3, solid: boolean?, finish: string?)
		local mid = (a+b)/2
		local angle = math.atan2(b.Y-a.Y,b.X-a.X)
		block(m,name,v((b-a).Magnitude+0.035,thickness,width),base*cf(mid)*rot(0,0,angle),color,finish,solid)
	end
	for i=-10,9 do
		local x1,x2 = i*3,(i+1)*3
		local y1,y2 = height(x1),height(x2)
		span("Deck",v(x1,y1,0),v(x2,y2,0),12.4,0.82,wood,true)
		for _,s in {-1,1} do
			span("Fascia",v(x1,y1-0.23,s*6.22),v(x2,y2-0.23,s*6.22),0.35,1.08,lacquer,false,"stud")
			span("UpperRail",v(x1,y1+3.85,s*6),v(x2,y2+3.85,s*6),0.7,0.55,lacquer,true,"studcross")
			span("RailGold",v(x1,y1+4.16,s*6),v(x2,y2+4.16,s*6),0.38,0.08,gilt)
			span("LowerRail",v(x1,y1+1.25,s*6),v(x2,y2+1.25,s*6),0.32,0.28,lacquer)
		end
		-- Narrow warm planks sit just above the structural deck.
		span("DeckSurface",v(x1,y1+0.44,0),v(x2,y2+0.44,0),11.45,0.08,rgb(143,72,60),false,"studchessbigger")
	end
	for i=-10,10 do
		local x=i*3
		local y=height(x)
		for _,s in {-1,1} do
			local at=base*cf(x,y,s*6)
			local major=i%2==0
			block(m,"Post",v(if major then 0.72 else 0.27,if major then 4.35 else 2.5,if major then 0.72 else 0.27),at*cf(0,if major then 2.05 else 2.45,0),if major then lacquer else wood,if major then "stud" else nil)
			if major then
				block(m,"PostCollar",v(0.88,0.18,0.88),at*cf(0,3.96,0),gilt)
				BuildKit.ball(m,"PostCap",0.66,at*cf(0,4.38,0),gilt,{Collide=false})
			end
		end
	end
end

local widths = {105,92,74,58,49,44,43}
local function poolCenter(i: number): Vector3
	return v(5*math.sin(i*1.3),0,-434+i*18)
end

function Gardens.shore(parent: Instance)
	local bank = Kit.model(parent,"Shoreline")
	local rng = Random.new(9146)
	local points: {Vector3} = {}
	local rim: {Vector3} = {}
	-- Keep only the outer arcs of the overlapping pools, skipping the cliff.
	for k,width in widths do
		local center = poolCenter(k-1)
		local steps = math.ceil(math.pi*width)
		for j=0,steps-1 do
			local angle = j*2*math.pi/steps
			local p = center + v(math.cos(angle),0,math.sin(angle))*width/2
			if p.Z < -436 then continue end
			local covered = false
			for other,d in widths do
				if other~=k and (poolCenter(other-1)-p).Magnitude < d/2 then
					covered = true
					break
				end
			end
			if covered then continue end
			table.insert(rim,p)
			for _,previous in points do
				if (previous-p).Magnitude < 6 then
					covered = true
					break
				end
			end
			if covered then continue end
			table.insert(points,p)
			local underBridge = math.abs(p.Z+352)<11
			local h = if underBridge then 2.9 else rng:NextNumber(3.2,4.8)
			local depth = if underBridge then 2.05 else h*rng:NextNumber(0.36,0.56)
			if math.abs(p.Z+378)<9 then h,depth = 2.7,2.55 end
			local extension = math.max(0,2.55-depth)
			h += extension
			depth += extension
			place(bank,"medium rock",cf(p-v(0,depth,0))*rot(0,rng:NextNumber(0,2*math.pi),0),h)
		end
	end
	-- Fill the wider gaps at arc transitions with low stones.
	for _,p in rim do
		local nearest = math.huge
		for _,q in points do nearest = math.min(nearest,(p-q).Magnitude) end
		if nearest>3.15 then
			table.insert(points,p)
			place(bank,"medium rock",cf(p-v(0,if math.abs(p.Z+378)<9 then 3.2 else 2.3,0))*rot(0,rng:NextNumber(0,2*math.pi),0),3.35)
		end
	end
	Gardens.bridge(parent,cf(0,0,-352))
end

-- A horizontal slice through the union of the pool circles. Shrinking each
-- radius gives the submerged shelves the same rounded ends as the shore.
local function slice(z: number, inset: number): (number, number)
	local left, right = math.huge, -math.huge
	for k,width in widths do
		local c = poolCenter(k-1)
		local radius = width/2-inset
		local dz = z-c.Z
		if math.abs(dz)<radius then
			local dx = math.sqrt(radius*radius-dz*dz)
			left = math.min(left,c.X-dx)
			right = math.max(right,c.X+dx)
		end
	end
	return left,right
end

function Gardens.lagoon(parent: Instance)
	local m = Kit.model(parent,"Lagoon")
	local bed = Kit.model(m,"Basin")
	local water = Kit.model(m,"Water")
	local scatter = Random.new(273)
	local function slab(name: string, x1: number, x2: number, z1: number, z2: number, top: number, color: Color3)
		if x2<=x1 then return end
		local p = block(bed,name,v(x2-x1,top+6,z2-z1),cf((x1+x2)/2,(top-6)/2,(z1+z2)/2),color,"studchessfloor",true)
		p.CastShadow = false
	end
	local function sheet(name: string, x: number, y: number, z: number, w: number, length: number, color: Color3, alpha: number)
		local p = block(water,name,v(w,0.05,length),cf(x,y,z),color)
		p.Transparency = alpha
		p.CanQuery = false
	end
	-- Continuous lower sheets disappear inside the solid bank. No stacked
	-- circles, and no collision above the actual walkable bed.
	sheet("Aqua",0,-0.48,-395,116,186,rgb(34,171,208),0.83)
	sheet("Teal",0,-1.34,-395,116,186,rgb(12,119,173),0.76)
	sheet("DeepBlue",0,-2.22,-395,116,186,rgb(12,72,123),0.67)
	slab("Grass",-430,430,-670,-486,-0.08,grass)
	slab("Grass",-430,430,-304,810,-0.08,grass)
	for _,s in {-1,1} do
		slab("Grass",if s<0 then -430 else 60,if s<0 then -60 else 430,-486,-304,-0.08,grass)
	end
	local shelves = {
		{inset=3, top=-0.75, color=rgb(160,165,137)},
		{inset=6, top=-1.55, color=rgb(127,149,133)},
		{inset=10, top=-2.35, color=rgb(99,128,130)},
	}
	for z=-485,-305,2 do
		local l,r = slice(z,0)
		if l>=r then
			slab("Grass",-60,60,z-1,z+1,-0.08,grass)
			continue
		end
		slab("Grass",-60,l,z-1,z+1,-0.08,grass)
		slab("Grass",r,60,z-1,z+1,-0.08,grass)
		sheet("Surface",(l+r)/2,0.32,z,r-l,2,rgb(55,208,232),0.72)
		for _,level in shelves do
			local a,b = slice(z,level.inset)
			if a>=b then
				slab("Shelf",l,r,z-1,z+1,level.top,level.color)
				l=r
				break
			end
			slab("Shelf",l,a,z-1,z+1,level.top,level.color)
			slab("Shelf",b,r,z-1,z+1,level.top,level.color)
			l,r=a,b
		end
		slab("Riverbed",l,r,z-1,z+1,-3.15,rgb(78,104,112))
		if l<r and z%6==1 then
			local x = scatter:NextNumber(l,r)
			place(m,"MeshPart",cf(x,-3.16,z)*rot(0,scatter:NextNumber(0,6.28),0),0.42)
		end
	end
end

-- Preserve the uncut artist deck for editing. Its footprint is now covered
-- by the continuous grass above, except for the recessed pool.
function Gardens.prepareDeck()
	local decks = workspace:FindFirstChild("newmainplaza")
	if not decks then return end
	for _,p in decks:GetChildren() do
		if p:IsA("BasePart") and p.Name=="WalkableDeck" then
			if p.Position.Z<0 and p.Size.X>600 and p.Size.Z>640 then
				local backup = Kit.group(game:GetService("ServerStorage"),"OriginalPlazaGround")
				p.Parent = backup
			else
				-- Extend the artist's grass deck toward the last plot row.
				if p.Position.Z > 0 and p.Size.Z ~= 481 then
					local extra = 481-p.Size.Z
					p.Size += v(0,0,extra)
					p.CFrame *= cf(0,0,extra/2)
				end
				p.Color = grass
				p.Material = Enum.Material.Plastic
				p.MaterialVariant = "studchessfloor"
			end
		end
	end
end

local function falls(parent: Instance, rng: Random)
	local m = Kit.model(parent,"JadeFalls")
	local waterfall = place(m,"Waterfall",cf(0,0,-450)*rot(0,math.pi,0),68)
	local plunge = waterfall:FindFirstChild("Plunge",true) :: BasePart
	waterfall:PivotTo(waterfall:GetPivot() + (v(0,0.6,-433)-plunge.Position))
	local source = waterfall:FindFirstChild("Source",true) :: BasePart
	local lip = cf(source.Position)
	block(m,"Cliff",v(49,70,36),lip*cf(0,-35.4,-18),rgb(90,98,116),"studchessfloor",true)
	block(m,"Headwater",v(36,1,28),lip*cf(0,-0.45,-13),rgb(65,206,242))
	for _,s in {-1,1} do
		-- Wrap the spring on three sides without crossing the falling sheet.
		place(m,"bigrock",lip*cf(s*11,-15,-39)*rot(0,s*0.6,0),30)
		place(m,"bigrock",lip*cf(s*28,-21,-13)*rot(0,s*1.2,0),33)
		place(m,"medium rock",lip*cf(s*22,-2,-5)*rot(0,1.5,0),4)
		place(m,"Fern",lip*cf(s*19,-0.5,-11),5)
		place(m,"White Flower Bush",lip*cf(s*16,-0.5,-19),5)
		for i=0,3 do
			local h = ({85,76,56,31})[i+1] + rng:NextNumber(-5,6)
			local at = lip*cf(s*({22,54,68,79})[i+1],-source.Position.Y-4,({-50,-23,1,31})[i+1])
			place(m,"bigrock",at*rot(0,i*s,0),h)
		end
		Gardens.sakura(m,cf(67*s,-0.5,-401),2.1)
		place(m,"Japanese Sakura Stone Toro Lantern",cf(s*37,-0.1,-361),7)
	end
	Gardens.lagoon(m)
	for i=0,6 do
		local width = widths[i+1]
		local pool = cf(poolCenter(i))
		for _,s in {-1,1} do
			local edge = pool * cf(s*width/2,0,0)
			if i<4 or i==6 then
				place(m,"Fern",edge*cf(6*s,0,5),3.5)
			end
			if i%2==0 then lilies(m,edge*cf(-10*s,0.41,5)) end
		end
	end
	-- Scalloped whitewater with smaller flecks drifting downstream.
	local ripples = Random.new(496)
	for i=1,54 do
		local x = ripples:NextNumber(-20,20)
		local z = if i<=24 then -434+math.sin(i)*3 else ripples:NextNumber(-424,-374)
		local d = if i<=24 then ripples:NextNumber(4,10) else ripples:NextNumber(0.5,3)
		local foam = block(m,"Whitewater",v(0.08,d,d),cf(x,0.39+i*0.001,z)*rot(0,0,math.pi/2),
			if i%3==0 then rgb(250,255,255) else rgb(145,242,255))
		foam.Shape = Enum.PartType.Cylinder
	end
	for _,s in {-1,1} do
		for i=0,3 do
			local bank = cf(s*(51-i*4),-0.1,-398+i*12)
			place(m,"White Flower Bush",bank,4+i%2)
			place(m,"Fern",bank*cf(-3*s,0,3),3)
			place(m,"Flower",bank*cf(-2*s,0,4),2)
		end
	end
	Gardens.shore(m)
end

local function grove(parent: Instance, at: CFrame, index: number, rng: Random)
	local m = Kit.model(parent,"Grove")
	local function nearby(min: number, max: number): CFrame
		return at*rot(0,rng:NextNumber(0,2*math.pi),0)*cf(0,-0.2,rng:NextNumber(min,max))
	end
	place(m,"Realistic Tree",at*cf(0,-0.6,0),rng:NextNumber(32,56))
	if index%3==0 then
		Gardens.sakura(m,nearby(16,23),rng:NextNumber(1.2,2))
	else
		place(m,"Realistic Tree",nearby(12,19),rng:NextNumber(18,32))
	end
	if index%7==0 then place(m,"stud tree",nearby(10,19),18) end
	if index%4==0 then
		place(m,"bigrock",nearby(12,17)*cf(0,-4,0),rng:NextNumber(14,29))
	elseif index%2==0 then
		place(m,"medium rock",nearby(7,15)*cf(0,-1,0),5)
	end
	place(m,"MeshPart",nearby(4,10)*cf(0,0.14,0),0.56)
	place(m,"White Flower Bush",nearby(4,11),rng:NextNumber(3,6))
	for _=1,3 do
		local spot = nearby(5,16)
		place(m,"Fern",spot,rng:NextNumber(2,4))
		place(m,"Flower",spot*cf(2,0,1),rng:NextNumber(1.4,2.5))
	end
	if index%5==0 then
		local spot = nearby(4,7)
		place(m,"Mushroom",spot,2.3)
		place(m,"Mushroom",spot*cf(1.4,0,1),1.4)
	end
end

-- Independent meadow patches. Keep the plot rows, plaza, falls and paths clear.
function Gardens.meadowPatches(land: Instance): Folder
	local group = Kit.group(land,"MeadowPatches")
	local rng = Random.new(7326)
	local occupied: {Vector3} = {}
	for _,groveModel in land.Forest:GetChildren() do
		for _,item in groveModel:GetChildren() do
			if item:IsA("Model") and (item.Name:find("Tree") or item.Name=="Cherry Blossom M"
				or item.Name=="stud tree" or item.Name=="bigrock") then
				local pos = item:GetPivot().Position
				table.insert(occupied,v(pos.X,0,pos.Z))
			end
		end
	end
	local treeCount = #occupied
	local function open(p: Vector3): boolean
		local x,z = math.abs(p.X),p.Z
		if z>584 then
			if x<50 and z<604 then return false end
		elseif z>109 then
			if x<218 then return false end
		elseif z>35 then
			if x<55 then return false end
		elseif z>-265 then
			if x<179 then return false end
		elseif z>-520 and x<105 then
			return false
		end
		for i,q in occupied do
			if (p-q).Magnitude < (if i<=treeCount then 17 else 26) then return false end
		end
		return true
	end

	for _=1,1800 do
		local p = v(rng:NextNumber(-324,324),0,rng:NextNumber(-559,695))
		if not open(p) then continue end
		table.insert(occupied,p)
		local patch = Kit.model(group,"Patch")
		local base = cf(p)*rot(0,rng:NextNumber(0,2*math.pi),0)
		local kind = rng:NextInteger(1,5)
		if kind<=2 then
			place(patch,"White Flower Bush",base*cf(0,-0.26,0),rng:NextNumber(2.6,4.5))
			if kind==1 then place(patch,"Fern",base*cf(2.6,-0.2,1),2.1) end
		elseif kind==3 then
			local rocks = place(patch,"medium rock",base*cf(0,-0.95,0),rng:NextNumber(1.9,2.9))
			for _,part in rocks:GetDescendants() do
				if part:IsA("BasePart") then
					part.CanCollide = false
					part.CanQuery = false
				end
			end
			place(patch,"Fern",base*cf(3,-0.2,2),2.4)
		elseif kind==4 then
			place(patch,"MeshPart",base*cf(0,-0.13,0),rng:NextNumber(0.36,0.58))
			place(patch,"Fern",base*cf(-1,-0.23,0),rng:NextNumber(2,3.5))
		end
		local count = if kind==5 then rng:NextInteger(3,6) else rng:NextInteger(0,2)
		for j=1,count do
			local spot = base*cf(j*1.6-1,-0.18,rng:NextNumber(1.8,4.8))*rot(0,rng:NextNumber(0,6.28),0)
			place(patch,"Flower",spot,rng:NextNumber(1.3,2.6))
		end
		if #occupied-treeCount>=260 then break end
	end
	return group
end

function Gardens.valley(root: Instance)
	local land = Kit.group(root,"Valley")
	local rng = Random.new(8401)
	local halfX, halfZ = 410,720
	local peaks = Kit.group(land,"MountainRange")
	for _,s in {-1,1} do
		ridge(peaks,cf(halfX*s,0,70)*rot(0,s*math.pi/2,0),2*halfZ,rng)
		ridge(peaks,cf(0,0,70+s*halfZ)*rot(0,if s==1 then 0 else math.pi,0),2*halfX,rng)
	end
	falls(land,rng)
	local forest = Kit.group(land,"Forest")
	for _,s in {-1,1} do
		-- Stagger clusters across two bands, leaving breaks along the foothills.
		for i=0,25 do
			local z = -503+i*44+rng:NextNumber(-12,12)
			local x = rng:NextNumber(242,277)
			grove(forest,cf(s*x,0,z)*rot(0,i,0),i,rng)
			if i%4~=1 then grove(forest,cf(s*rng:NextNumber(300,326),0,z+18),i+1,rng) end
		end
		for i=0,6 do
			local x = s*(22+i*42)
			grove(forest,cf(x,0,rng:NextNumber(620,677)),i,rng)
			grove(forest,cf(x,0,rng:NextNumber(-555,-529)),i+2,rng)
		end
		for i=0,5 do
			local at = cf(s*rng:NextNumber(187,207),0,-243+i*59+rng:NextNumber(-8,8))
			grove(forest,at,i+1,rng)
		end
		for i=0,3 do
			local bank = cf(s*rng:NextNumber(68,97),0,-370+i*31)
			grove(forest,bank,i+1,rng)
		end
		for i=0,4 do
			grove(forest,cf(s*rng:NextNumber(127,185),0,-467+i*42),i,rng)
		end
	end
	Gardens.meadowPatches(land)
end

return Gardens

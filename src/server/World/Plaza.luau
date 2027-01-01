--!strict
-- Bake only the market in Studio with require(game.ServerScriptService.Server.World.Plaza).Build().
-- The authored green decks, templates and eight player lots stay separate and editable.
local Market = script.Parent.Market
local Kit = require(Market.Kit)
local Gardens = require(Market.Gardens)
local Festival = require(Market.Festival)
local Transit = require(Market.Transit)
local C, block = Kit.C, Kit.block
local cf, rot, v = CFrame.new, CFrame.Angles, Vector3.new
local Plaza = {}

function Plaza.GetPlotOrigin(index: number): CFrame
	local side = if index%2 == 1 then 1 else -1
	local row = math.floor((index-1)/2)
	return cf(side*120,0,181+row*110) * rot(0,side*math.pi/2,0)
end

local function lamp(parent: Instance, base: CFrame)
	block(parent,"Plinth",v(2.5,1.5,2.5),base*cf(0,0.75,0),C.Slate,"stud",true)
	block(parent,"Post",v(0.85,8,0.85),base*cf(0,4,0),C.Ink,"stud")
	Kit.lantern(parent,base*cf(0,9,0),Color3.fromRGB(255,176,105))
	block(parent,"Shade",v(3.2,0.6,3.2),base*cf(0,10.5,0),C.Tile,"stud")
	block(parent,"Cap",v(1.8,0.7,1.8),base*cf(0,11,0),C.Red,"stud")
end

local function avenue(root: Instance)
	local street = Kit.group(root,"ArcadeStreet")
	block(street,"Avenue",v(80,0.48,552),cf(0,0.24,298),C.Lilac,"studchessbigger",true)
	for _,s in {-1,1} do
		block(street,"Sidewalk",v(20,0.08,540),cf(s*29,0.5,304),C.Paver,"stud")
		block(street,"Inlay",v(0.5,0.12,540),cf(s*20,0.51,304),C.Slate,"stud")
		block(street,"Trim",v(0.44,0.12,540),cf(s*38,0.51,304),C.Gold,"stud")
		for i=0,4 do
			local z = 126+i*110
			local at = cf(s*29,0.54,z)
			Gardens.bed(street,at,1.08)
			for _,dz in {-10,10} do lamp(street,at*cf(0,0,dz)) end
			if i<4 then
				for _,dz in {20,94} do
					block(street,"PlotEntry",v(19,0.09,7),cf(s*29.5,0.56,z+dz),C.Slate,"studchess")
					block(street,"Wayline",v(19,0.06,0.34),cf(s*29.5,0.63,z+dz),C.Gold,"Glow")
				end
			end
		end
		for z=175,535,110 do
			local sign = cf(0,0.5,z) * rot(0,if s==1 then math.pi else 0,0)
			if s==1 then block(street,"SignPost",v(0.75,8,0.75),sign*cf(0,4,0),C.Slate,"stud") end
			Kit.sign(street,sign*cf(0,8,-0.5),7.5,2.5,if s==1 then "MARKET" else "PLOTS",if s==1 then C.Cyan else C.Pink)
		end
	end
end

local function court(root: Instance)
	local square = Kit.group(root,"MarketPaths")
	block(square,"MainCourt",v(328,0.48,274),cf(0,0.24,-115),C.Lilac,"studchessbigger",true)
	block(square,"Center",v(174,0.06,174),cf(0,0.5,-96),C.Paver,"stud",false)
	for i=0,3 do
		local axis = cf(0,0,-96)*rot(0,i*math.pi/2,0)
		block(square,"Approach",v(24,0.1,63),axis*cf(0,0.55,56),C.Slate,"studchessbigger")
		for _,s in {-1,1} do
			block(square,"Brass",v(0.55,0.1,63),axis*cf(11*s,0.61,56),C.Gold,"stud")
			lamp(square,axis*cf(s*16,0.53,70))
		end
		local garden = axis*cf(47,0.53,47)
		block(square,"GardenWall",v(49,1.25,49),garden*cf(0,0.62,0),C.Slate,"stud",true)
		block(square,"Pond",v(46,0.45,46),garden*cf(0,1.28,0),C.Water,"studchessbigger",true)
		block(square,"Island",v(28,1.6,28),garden*cf(1,1.6,1)*rot(0,0.32,0),C.Moss,"studchessbigger",true)
		Gardens.sakura(square,garden*cf(1,2.4,1),1.54)
		for j=0,3 do
			local edge = garden*rot(0,j*math.pi/2,0)
			block(square,"LilyPad",v(4,0.24,4),edge*cf(5,1.6,19)*rot(0,0.37,0),C.Leaf,"stud")
			block(square,"Lily",v(2,0.75,2),edge*cf(5,2,19),C.Blossom,"stud")
			block(square,"Stone",v(6,3,5),edge*cf(-15,1.7,16)*rot(0,0.3,0.22),C.Slate,"stud")
		end
		Gardens.prop(square,"Bench",garden*cf(0,0,29)*rot(0,math.pi,0),1.5)
		Gardens.prop(square,"Bench",garden*cf(29,0,0)*rot(0,-math.pi/2,0),1.5)
	end
	for _,s in {-1,1} do
		block(square,"Arcade",v(55,0.08,210),cf(s*132,0.5,-96),C.Paver,"stud")
		for _,z in {3,-63,-129,-195} do
			Gardens.bed(square,cf(s*134,0.54,z),1.32)
			lamp(square,cf(s*116,0.54,z))
		end
		for _,z in {-229,-207} do
			Gardens.bed(square,cf(s*100,0.48,z),1.1)
		end
		-- Garden wings flank the entrance without blocking the plots.
		for j=1,5 do
			local base = cf(s*(44+24*j),0,if j%2==0 then 57 else 86)
			Gardens.sakura(square,base*rot(0,j,0),1.2+j*0.15)
			Gardens.prop(square,"FlowerBed",base*cf(0,0,7),1.1)
		end
		for z=-330,-260,14 do
			block(square,"SteppingStone",v(11,0.54,10),cf(s*(39+math.sin(z)*3),0.12,z),C.Lilac,"studchessbigger",true)
		end
		for z=-320,-256,32 do lamp(square,cf(s*51,0,z)) end
	end
end

function Plaza.Build(_gameName: string?): Folder
	local root = Instance.new("Folder")
	root.Name = "Plaza"
	Gardens.valley(root)
	avenue(root)
	court(root)
	Festival.build(root)
	Transit.build(root)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "PlazaSpawn"
	spawn.Size = v(10,0.3,10)
	spawn.CFrame = cf(0,0.65,-23)
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.CanTouch = false
	spawn.CanQuery = false
	spawn.Parent = root
	-- Swap only after all builders finish successfully.
	local old = workspace:FindFirstChild("Plaza")
	if old then old:Destroy() end
	root.Parent = workspace
	return root
end

function Plaza.Start(root: Instance)
	Transit.start(root)
end

return Plaza

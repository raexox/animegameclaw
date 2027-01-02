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
	return cf(side*120,0,181+row*121) * rot(0,side*math.pi/2,0)
end

local lamp = Gardens.lamp

function Plaza.marketBorder(parent: Instance)
	local border = Kit.group(parent,"MarketBorder")
	local edge = Color3.fromRGB(114,119,145)
	local inner = Color3.fromRGB(185,184,198)
	-- Flat stone bands frame the court without blocking the shops or paths.
	for _,s in {-1,1} do
		block(border,"SideBorder",v(4.4,0.08,264),cf(s*161,0.53,-115),edge,"studchessbigger")
		block(border,"SideInset",v(1.35,0.06,263.6),cf(s*161,0.61,-115),inner,"stud")
		for z=-235,5,20 do
			block(border,"SideJoint",v(4.2,0.05,0.32),cf(s*161,0.66,z),C.Slate)
		end
		-- Separate bands leave the middle of each entrance open.
		for _,z in {-250,20} do
			block(border,"EndBorder",v(142,0.08,3.8),cf(s*91,0.53,z),edge,"studchessbigger")
			block(border,"EndInset",v(141.8,0.06,1.15),cf(s*91,0.61,z),inner,"stud")
		end
	end
end

-- These offsets follow the two illuminated path edges on each mirrored plot.
local function plotPaths(parent: Instance)
	local paths = Kit.group(parent, "PlotConnections")
	for _, side in {-1, 1} do
		for row = 0, 3 do
			local center = 181 + row * 121
			local offsets = if side == 1 then {-35.746, 40.986} else {-40.986, 35.746}
			for _, offset in offsets do
				local z = center + offset
				block(paths, "PlotEntry", v(20.5, 0.14, 4.32), cf(side * 30.2, 0.61, z),
					Color3.fromRGB(91, 93, 105), "stud")
				for _, edge in {-1, 1} do
					block(paths, "Wayline", v(20.5, 0.06, 0.16), cf(side * 30.2, 0.71, z + edge * 2.08),
						Color3.fromRGB(255, 176, 0), "Glow")
				end
			end
		end
	end
end

function Plaza.RefreshPlotPaths(root: Instance)
	local street = root:FindFirstChild("ArcadeStreet")
	assert(street, "ArcadeStreet is missing")
	for _, child in street:GetChildren() do
		if child.Name == "PlotEntry" or child.Name == "Wayline" or child.Name == "PlotConnections" then
			child:Destroy()
		end
	end
	plotPaths(street)
end

function Plaza.avenue(root: Instance)
	local street = Kit.group(root,"ArcadeStreet")
	block(street,"Avenue",v(80,0.48,585),cf(0,0.24,314.5),C.Lilac,"studchessbigger",true)
	for _,s in {-1,1} do
		block(street,"Sidewalk",v(20,0.08,572.96),cf(s*29,0.5,320.5),C.Paver,"stud")
		block(street,"Inlay",v(0.5,0.12,572.9),cf(s*20,0.51,320.5),C.Slate,"stud")
		block(street,"Trim",v(0.44,0.12,572.9),cf(s*38,0.51,320.5),C.Slate,"stud")
		for i=0,4 do
			-- Center each planter between adjacent plot rows, including the ends.
			local z = 181 + (i-0.5)*121
			local at = cf(s*29,0.54,z)
			Gardens.bed(street,at,1.08)
			for _,dz in {-10,10} do lamp(street,at*cf(0,0,dz)) end
		end
	end
	plotPaths(street)
end

function Plaza.court(root: Instance)
	local square = Kit.group(root,"MarketPaths")
	local planter = Gardens.place(square,"Flower Bush Plants incased",cf(0,0.48,-248),3.2)
	-- Fit the planter's short ends and floor inside its full-length side rails.
	for _,p in planter:GetDescendants() do
		if not p:IsA("Part") or p.Transparency==1 or p.Name~="Part" then continue end
		if p.Size.X<0.4 and p.Size.Z>3 then
			p.Size = v(p.Size.X,p.Size.Y,2.689)
		elseif p.Size.Y<0.4 and p.Size.X>14 then
			p.Size = v(14.19,p.Size.Y,2.689)
		end
	end
	block(square,"MainCourt",v(328,0.48,274),cf(0,0.24,-115),C.Lilac,"studchessbigger",true)
	Plaza.marketBorder(square)
	block(square,"Center",v(174,0.06,174),cf(0,0.5,-96),C.Paver,"stud",false)
	for i=0,3 do
		local axis = cf(0,0,-96)*rot(0,i*math.pi/2,0)
		block(square,"Approach",v(24,0.1,63),axis*cf(0,0.55,56),C.Slate,"studchessbigger")
		for _,s in {-1,1} do
			block(square,"Brass",v(0.55,0.1,62.9),axis*cf(11*s,0.61,56),C.Gold,"stud")
			lamp(square,axis*cf(s*16,0.53,70))
		end
		local garden = axis*cf(47,0.53,47)
		Gardens.pond(square,garden)
		Gardens.bench(square,garden*cf(0,0,29)*rot(0,math.pi,0))
		Gardens.bench(square,garden*cf(29,0,0)*rot(0,-math.pi/2,0))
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
			Gardens.place(square,"White Flower Bush",base*cf(0,-0.2,7),4.5)
			Gardens.place(square,"Fern",base*cf(4,-0.1,6),3)
		end
		for z=-330,-260,14 do
			block(square,"SteppingStone",v(11,0.54,10),cf(s*(39+math.sin(z)*3),0.12,z),C.Lilac,"studchessbigger",true)
		end
		for z=-320,-256,32 do
			Gardens.place(square,"Japanese Sakura Stone Toro Lantern",cf(s*51,-0.1,z),7)
		end
	end
end

function Plaza.Build(_gameName: string?): Folder
	local root = Instance.new("Folder")
	root.Name = "Plaza"
	Gardens.valley(root)
	Plaza.avenue(root)
	Plaza.court(root)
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
	Gardens.prepareDeck()
	local old = workspace:FindFirstChild("Plaza")
	if old then old:Destroy() end
	root.Parent = workspace
	return root
end

function Plaza.Start(root: Instance)
	Transit.start(root)
end

return Plaza

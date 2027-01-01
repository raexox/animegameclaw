--!strict
local Kit = require(script.Parent.Kit)
local Gardens = require(script.Parent.Gardens)
local BuildKit = require(script.Parent.Parent.BuildKit)
local C, block = Kit.C, Kit.block
local cf, rot, v, rgb = CFrame.new, CFrame.Angles, Vector3.new, Color3.fromRGB
local Festival = {}
local quarter = math.pi/2

local function roof(m: Instance, base: CFrame, width: number, depth: number, color: Color3)
	block(m,"Rafters",v(width-2,1.3,depth-2),base,C.Wood,"stud")
	block(m,"Fascia",v(width,0.55,depth),base*cf(0,0.7,0),C.Gold,"stud")
	for i=0,3 do
		block(m,"RoofTiles",v(width-i*3,1.2,depth-i*3),base*cf(0,1.5+1.06*i,0),
			if i==0 then C.Ink else color:Lerp(C.Ink,0.12*i),"stud")
	end
	for _,s in {-1,1} do
		for _,t in {-1,1} do
			local tip = base*cf(s*(width/2-2.35),2.2,t*(depth/2-1.6))*rot(0,0,0.31*s)
			block(m,"Wing",v(7,1.3,3.2),tip,C.Tile,"stud")
			block(m,"Tip",v(1.1,1.55,3.45),tip*cf(s*3,0,0),C.Gold,"stud")
		end
	end
end

local function torii(parent: Instance, base: CFrame)
	local m = Kit.model(parent,"MarketGate")
	for _,s in {-1,1} do
		local post = base * cf(s*25,0,0)
		block(m,"Foot",v(5,4,5),post*cf(0,2,0),C.Ink,"stud",true)
		block(m,"Pillar",v(3.1,30,3.1),post*cf(0,15,0),C.Red,"stud",true)
		for _,y in {4,23,29} do
			block(m,"Brass",v(3.6,0.85,3.6),post*cf(0,y,0),C.Gold,"stud")
		end
		local wing = base*cf(29*s,32,0)*rot(0,0,s*0.19)
		block(m,"Eave",v(12,2.1,5.4),wing,C.Ink,"stud")
		block(m,"Gilding",v(1.4,2.2,5.5),wing*cf(5.5*s,0,0),C.Gold)
		for i=0,2 do
			local at = base*cf(s*(20-i*4),21.5-i*0.9,0)
			block(m,"Cord",v(0.17,4+i*1.8,0.17),at,C.Wood)
			Kit.lantern(m,at*cf(0,-1.8,0),if i%2==0 then C.Gold else C.Pink)
		end
	end
	block(m,"Crossbar",v(59,2,2.2),base*cf(0,24,0),C.Red,"stud")
	block(m,"Lintel",v(61,2.3,4.2),base*cf(0,29,0),C.Red,"stud")
	block(m,"Coping",v(49,2.15,5.4),base*cf(0,30.95,0),C.Ink,"stud")
	Kit.sign(m,base*cf(0,26.7,1.6)*rot(0,math.pi,0),32,5.3,"SAKURA MARKET",C.Gold)
	Kit.sign(m,base*cf(0,26.7,-1.6),32,5.3,"ARCADE STREET",C.Cyan)
end

local function keeper(m: Instance, base: CFrame, accent: Color3)
	-- A small festival cat with a happi coat, bib, gold bell and raised paw.
	local cat = Kit.model(m,"LuckyCat")
	block(cat,"Coat",v(3.7,3.8,2.6),base*cf(0,1.9,0),accent,"stud")
	block(cat,"Face",v(4.1,3.3,3),base*cf(0,5,0),C.Pearl)
	block(cat,"Collar",v(3.9,0.5,2.9),base*cf(0,3.25,0),C.Red)
	block(cat,"Bell",v(0.8,0.8,0.6),base*cf(0,2.96,-1.55)*rot(0,0,0.78),C.Gold)
	block(cat,"Nose",v(0.5,0.35,0.15),base*cf(0,4.72,-1.56),C.Pink)
	block(cat,"Paw",v(1.2,1.8,1.2),base*cf(2.36,4,-0.4)*rot(0,0,-0.19),C.Pearl)
	for _,s in {-1,1} do
		block(cat,"Ear",v(1.43,1.43,1),base*cf(1.3*s,6.54,0)*rot(0,0,0.78),C.Pearl)
		block(cat,"InnerEar",v(0.83,0.83,0.1),base*cf(1.3*s,6.58,-0.54)*rot(0,0,0.78),C.Pink)
		block(cat,"Eye",v(0.42,0.72,0.15),base*cf(0.85*s,5.2,-1.56),C.Ink)
		block(cat,"Blush",v(0.64,0.25,0.12),base*cf(1.38*s,4.65,-1.56),C.Blossom)
	end
end

local function wares(m: Instance, base: CFrame, name: string, color: Color3)
	for _,s in {-1,1} do
		for j=0,2 do
			local pack = base*cf((6.6+j*2.7)*s,5.3,-9)
			if name == "Seller" then
				for level=1,j+1 do
					BuildKit.cylinder(m,"Coin",0.45,2.42,pack*cf(0,level*0.51-0.24,0),C.Gold,{Collide=false})
				end
			elseif name == "Upgrades" then
				local h = 1.4+j
				block(m,"PowerCell",v(2,h,1.8),pack*cf(0,h/2,0),color,"stud")
				block(m,"Cap",v(2.1,0.23,1.9),pack*cf(0,h,0),C.Pearl,"Glow")
			else
				block(m,"Parcel",v(2.4,2,2),pack*cf(0,1,0),color,"stud")
				block(m,"Ribbon",v(0.5,2.12,2.12),pack*cf(0,1,0),C.Pearl)
			end
		end
	end
end

local function shop(parent: Instance, base: CFrame, name: string, color: Color3, menu: string?)
	local m = Kit.model(parent,name)
	block(m,"Foundation",v(39,0.8,28),base*cf(0,0.4,0),C.Slate,"studchessbigger",true)
	block(m,"Floor",v(35,1,22),base*cf(0,1,0),C.Wood,"stud",true)
	block(m,"Screen",v(32,13.5,1),base*cf(0,8,9),C.Ink,"studchessbigger",true)
	for _,s in {-1,1} do
		for _,z in {-9,9} do
			local foot = base * cf(16*s,0,z)
			block(m,"Column",v(1.6,15,1.6),foot*cf(0,8,0),C.Red,"stud",true)
			block(m,"Socket",v(2.2,2.3,2.2),foot*cf(0,2.4,0),C.Gold,"stud")
		end
		block(m,"Side",v(1,11,17),base*cf(16*s,7,0),C.Wood,"studchess",true)
		block(m,"Shoji",v(9,8,0.4),base*cf(9*s,8,8.4),C.Pearl,"studcross")
		for j=-1,1 do
			block(m,"Lattice",v(0.38,8,0.5),base*cf(9*s+j*2.5,8,8),C.Wood)
		end
		block(m,"Shelf",v(11,0.6,3),base*cf(9*s,6.2,6.5),color,"stud")
		Kit.lantern(m,base*cf(14*s,12.9,-11.6),color)
		Gardens.prop(m,if s==1 then "Vending" else "Gashapon",base*cf(21*s,0,-7),1.27)
	end
	local counter = block(m,"Counter",v(31,3.9,4),base*cf(0,3,-9),C.Wood,"stud",true)
	block(m,"Trim",v(31,0.32,4.2),base*cf(0,4.1,-9),color,"Glow")
	block(m,"Countertop",v(32,0.6,4.6),base*cf(0,5,-9),C.Ink,"stud")
	for i=-3,3 do
		block(m,"Noren",v(4.2,3.3,0.42),base*cf(i*4.4,13,-10),
			if i%2==0 then color else color:Lerp(C.Ink,0.38),"stud")
		block(m,"Crest",v(1.25,1.25,0.15),base*cf(i*4.4,13,-10.28)*rot(0,0,math.pi/4),C.Pearl)
	end
	roof(m,base*cf(0,15.55,0),40,26,color:Lerp(C.Tile,0.63))
	Kit.sign(m,base*cf(0,17.5,-13.5),26,5.3,string.upper(name),color)
	if menu then
		keeper(m,base*cf(0,3.15,-5),color)
		wares(m,base,name,color)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "MarketPrompt"
		prompt.ActionText = if name=="Seller" then "View & Sell" else "Open"
		prompt.ObjectText = name
		prompt.MaxActivationDistance = 13
		prompt.RequiresLineOfSight = false
		prompt:SetAttribute("Menu",menu)
		prompt.Parent = counter
	else
		block(m,"Shutter",v(30,7,0.6),base*cf(0,8.6,-8),C.Slate,"studchessbigger",true)
		Kit.sign(m,base*cf(0,8.2,-9),19,3.6,"COMING SOON",C.Pearl)
	end
	return m
end

local function pagoda(parent: Instance, base: CFrame)
	local m = Kit.model(parent,"GoldenClawPagoda")
	for i=1,3 do
		local d = 54-i*4
		block(m,"Step",v(d,0.95,d),base*cf(0,i-0.5,0),if i==2 then C.Lilac else C.Slate,"stud",true)
	end
	for story=0,3 do
		local y = 3 + (if story==0 then 0 else 31+(story-1)*16)
		local h = if story==0 then 25 else 11
		local w = 36-story*6
		local floor = base*cf(0,y,0)
		if story>0 then
			block(m,"LanternRoom",v(w,h,w),floor*cf(0,h/2,0),rgb(191,131,82),"Glow")
		end
		for i=0,3 do
			local face = floor*rot(0,i*quarter,0)*cf(0,0,-w/2)
			block(m,"Post",v(2.8,h,2.8),face*cf(w/2,h/2,0),C.Red,"stud",story==0)
			for _,dy in {1,h-1} do
				block(m,"Collar",v(3.2,1,3.2),face*cf(w/2,dy,0),C.Gold,"stud")
			end
			if story>0 then
				for j=-2,2 do
					block(m,"Lattice",v(0.65,h,0.65),face*cf(j*w/6,h/2,-0.2),C.Wood)
				end
				block(m,"Lattice",v(w,0.65,0.65),face*cf(0,h/2,-0.2),C.Wood)
				block(m,"Balcony",v(w+6,2,w*0.1),face*cf(0,1,-1),C.Red,"stud")
			end
			Kit.lantern(m,face*cf(w/2+2,h-2,-2),if story%2==1 then C.Pink else C.Gold)
		end
		roof(m,floor*cf(0,h,0),w+13,w+13,C.Tile)
	end
	-- Hang a giant claw trophy over a two-tone capsule inside the open ground floor.
	local cable = block(m,"Cable",v(0.9,6,0.9),base*cf(0,25,0),C.Ink)
	local light = Instance.new("PointLight")
	light.Range = 26
	light.Brightness = 2.5
	light.Color = C.Pearl
	light.Parent = cable
	local kit = game.ReplicatedStorage:FindFirstChild("ArtKit")
	for _,spec in {{"Claw_Head",24,5.7,C.Gold},{"Capsule_Top",10.25,6.5,C.Pink},{"Capsule_Bottom",10.25,6.5,C.Pearl}} do
		local mesh = kit and kit:FindFirstChild(spec[1] :: string,true)
		if mesh and mesh:IsA("MeshPart") then
			local copy = mesh:Clone()
			local scale = spec[3] :: number
			copy.Size *= scale
			copy.PivotOffset = cf(mesh.PivotOffset.Position*scale)*mesh.PivotOffset.Rotation
			copy:PivotTo(base*cf(0,spec[2] :: number,0))
			copy.Color = spec[4] :: Color3
			copy.Anchored = true
			copy.CanCollide = false
			copy.Parent = m
		end
	end
	BuildKit.cylinder(m,"Dais",2,18,base*cf(0,4,0),C.Ink)
	BuildKit.cylinder(m,"LightRing",0.25,17,base*cf(0,5,0),C.Cyan,{Material=Enum.Material.Neon,Collide=false})
	BuildKit.cylinder(m,"Spire",17,1.5,base*cf(0,90,0),C.Gold,{Collide=false})
	for i=1,4 do
		BuildKit.cylinder(m,"SpireRing",0.85,10-1.7*i,base*cf(0,82+3*i,0),C.Gold,{Collide=false})
	end
	BuildKit.ball(m,"Finial",4.6,base*cf(0,99,0),C.Gold,{Collide=false,Material=Enum.Material.Neon})
end

local function lanternRow(parent: Instance, side: number)
	local m = Kit.model(parent,"FestivalLights")
	local function point(i: number)
		return v(side*111, 31 - 4*math.sin(math.pi*(i%8)/8), 3-i*8.25)
	end
	for i=0,24 do
		local p = point(i)
		if i%8 == 0 then
			block(m,"Mast",v(0.9,32,0.9),cf(p.X,16,p.Z),C.Red,"stud",true)
			block(m,"Crown",v(1.5,1.5,1.5),cf(p.X,32,p.Z),C.Gold,"stud")
		else
			Kit.lantern(m,cf(p-v(0,1.4,0)),if i%2==0 then C.Pink else rgb(239,158,77))
		end
		if i>0 then
			local a = point(i-1)
			block(m,"Cord",v(0.16,0.16,(a-p).Magnitude),CFrame.lookAt((a+p)/2,p),C.Ink)
		end
	end
end

local function board(parent: Instance, base: CFrame, title: string, color: Color3)
	local m = Kit.model(parent,"Leaderboard_"..title:gsub("%s+",""))
	block(m,"Frame",v(27,24,2),base*cf(0,12,0),C.Slate,"stud",true)
	local face = block(m,"Board",v(25,17,0.4),base*cf(0,10,-1.1),C.Ink)
	BuildKit.surfaceText(face,Enum.NormalId.Front,"No rankings yet!",{PixelsPerStud=16,StrokeThickness=1})
	Kit.sign(m,base*cf(0,21.5,-1.3),25,4,title,color)
	block(m,"Canopy",v(30,1.3,5),base*cf(0,24.8,0),C.Tile,"stud")
end

function Festival.build(root: Instance)
	local stalls = Kit.group(root,"Shops")
	local square = Kit.group(root,"FestivalSquare")
	torii(square,cf(0,0.4,103))
	pagoda(square,cf(0,0.4,-96))
	lanternRow(square,-1)
	lanternRow(square,1)
	shop(stalls,cf(-134,0.4,-30)*rot(0,-quarter,0),"Shop",C.Gold,"Shop")
	local seller = shop(stalls,cf(134,0.4,-30)*rot(0,quarter,0),"Seller",C.Pink,"Figures")
	local arrival = block(seller,"Arrival",v(1,1,1),cf(116,0.6,-30)*rot(0,-quarter,0),C.Ink)
	arrival.Transparency = 1
	shop(stalls,cf(-134,0.4,-96)*rot(0,-quarter,0),"Upgrades",C.Cyan,"Upgrades")
	shop(stalls,cf(134,0.4,-96)*rot(0,quarter,0),"Merchant",rgb(129,246,149),nil)
	shop(stalls,cf(-134,0.4,-162)*rot(0,-quarter,0),"Ranker",rgb(197,134,255),nil)
	shop(stalls,cf(134,0.4,-162)*rot(0,quarter,0),"Traits",rgb(255,125,87),nil)
	for i,title in {"TOP CASH","TOTAL FIGURES","INCOME / SEC","HIGHEST FLOOR"} do
		local x = (i-2.5)*34 + (if i<=2 then -14 else 14)
		board(root,cf(x,0.4,-230)*rot(0,math.pi,0),title,if i%2==0 then C.Pink else C.Cyan)
	end
end

return Festival

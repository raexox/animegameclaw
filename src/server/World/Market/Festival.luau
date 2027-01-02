--!strict
local Kit = require(script.Parent.Kit)
local Gardens = require(script.Parent.Gardens)
local ClawTrophy = require(script.Parent.ClawTrophy)
local BuildKit = require(script.Parent.Parent.BuildKit)
local C, block = Kit.C, Kit.block
local cf, rot, v, rgb = CFrame.new, CFrame.Angles, Vector3.new, Color3.fromRGB
local Festival = {}
local quarter = math.pi/2

local A = require(script.Parent.Architecture)
local gilt = rgb(231,163,75)

function Festival.torii(parent: Instance, base: CFrame)
	local m = Kit.model(parent,"MarketGate")
	for _,s in {-1,1} do
		local post = base * cf(s*25,0,0)
		block(m,"Foot",v(5,4,5),post*cf(0,2,0),C.Ink,"stud",true)
		block(m,"Pillar",v(3.1,29.8,3.1),post*cf(0,15.1,0),C.Red,"stud",true)
		for _,y in {4,23,29} do
			block(m,"Brass",v(3.6,0.85,3.6),post*cf(0,y,0),C.Gold,"stud")
		end
		for i=0,2 do
			local at = base*cf(s*(20-i*4),23,0)
			block(m,"Cord",v(0.17,2+i,0.17),at*cf(0,-1-i/2,0),C.Wood)
			Gardens.place(m,"japanese lantern",at*cf(0,-5-i,0),3)
		end
	end
	block(m,"Crossbar",v(60,2,2.2),base*cf(0,24,0),C.Red,"stud")
	-- Follow a shallow parabola with a stepped vermilion fascia.
	for i=-4,4 do
		local at = base*cf(i*8,30+i*i*0.13,0)*rot(0,0,math.atan(0.0325*i))
		local taper = math.abs(i)*0.04
		block(m,"Lintel",v(8.23,2.3,4.2-taper),at,C.Red,"stud")
		block(m,"Fascia",v(8.3,0.65,5-taper),at*cf(0,1,0),rgb(248,79,60))
		block(m,"Coping",v(8.38,1.95,5.8-taper),at*cf(0,2.2,0),C.Ink,"stud")
	end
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
	local wood = rgb(119,64,48)
	local cedar = rgb(169,91,55)
	local dark = rgb(64,38,46)
	block(m,"Foundation",v(39,0.8,28),base*cf(0,0.4,0),C.Slate,"studchessbigger",true)
	block(m,"Floor",v(35,1,22.4),base*cf(0,1,0),wood,"stud",true)
	block(m,"Screen",v(32,13.5,0.85),base*cf(0,8,9),dark,nil,true)
	block(m,"Ceiling",v(35.4,0.8,20.8),base*cf(0,15.45,0),wood)
	block(m,"Attic",v(34.6,1.8,19.8),base*cf(0,16.65,0),dark)
	for _,s in {-1,1} do
		for _,z in {-9,9} do
			local foot = base*cf(16*s,0,z)
			A.round(m,"Column",foot*cf(0,8.2,0),15.1,1.45,C.Red,true)
			A.round(m,"Socket",foot*cf(0,2.25,0),1.8,1.91,dark)
			for _,y in {3.18,13.9} do A.round(m,"Brass",foot*cf(0,y,0),0.27,1.87,gilt) end
			block(m,"Corbel",v(3.65,0.82,2.64),foot*cf(0,14.66,0),cedar)
			block(m,"Bracket",v(2.52,0.76,4.65),foot*cf(0,15.23,0),C.Red)
		end
		local side = base*cf(16*s,0,0)*rot(0,-s*quarter,0)
		block(m,"Side",v(17,12.62,0.8),side*cf(0,7.7,0),wood,nil,true)
		block(m,"Window",v(14,6,0.3),side*cf(0,9,-0.46),rgb(246,186,124))
		for j=-4,4 do block(m,"ScreenBar",v(0.26,6.5,0.33),side*cf(j*1.72,9,-0.7),dark) end
		for j=-1,1 do block(m,"Sill",v(14.6,0.25,0.47),side*cf(0,9+j*3,-0.76),dark) end
		block(m,"Shoji",v(10,9,0.34),base*cf(8*s,8.7,8.48),rgb(226,149,88),"Glow")
		for j=-3,3 do block(m,"Lattice",v(0.28,9.2,0.42),base*cf(8*s+j*1.56,8.7,8.21),dark) end
		for j=-1,1 do block(m,"Transom",v(10.3,0.28,0.51),base*cf(8*s,8.7+j*3.1,8.14),wood) end
		block(m,"LanternArm",v(0.52,0.48,3.96),base*cf(15.4*s,15.18,-11.2),dark)
		A.lantern(m,base*cf(15.4*s,15,-12.8),1.58,color:Lerp(rgb(255,178,105),0.32))
	end
	local counter = block(m,"Counter",v(31,3.9,4),base*cf(0,3,-9),dark,nil,true)
	for j=-9,9 do
		block(m,"Slat",v(1.48,2.65,0.22),base*cf(j*1.59,2.93,-11.08),if j%2==0 then cedar else wood)
	end
	block(m,"Trim",v(31,0.16,0.22),base*cf(0,4.43,-11.19),color,"Glow")
	block(m,"Countertop",v(32,0.6,4.8),base*cf(0,5,-9),dark)
	block(m,"Inlay",v(31.8,0.12,0.17),base*cf(0,5,-11.43),gilt)
	for i=-2,2 do
		local at = base*cf(i*5.14,13.42+0.15*math.abs(i),-10.74)
		block(m,"Noren",v(4.98,3.8,0.21),at,color:Lerp(C.Ink,0.47))
		block(m,"Hem",v(4.92,0.13,0.05),at*cf(0,-1.58,-0.12),gilt)
		local motif = at*cf(0,-0.44,-0.13)*rot(0,0,quarter/2)
		block(m,"Crest",v(1.05,1.05,0.09),motif,C.Pearl)
		block(m,"Center",v(0.61,0.61,0.09),motif*cf(0,0,-0.08),color)
	end
	A.roof(m,base*cf(0,16.8,0),21,14,11,1.35,8.5,color:Lerp(C.Tile,0.84))
	local sign = base*cf(0,16.95,-14.85)
	Kit.sign(m,sign,21,4.2,string.upper(name),color)
	for _,s in {-1,1} do
		block(m,"Endcap",v(0.54,4.99,0.93),sign*cf(10.87*s,0,0),gilt)
		block(m,"SignBracket",v(0.46,0.52,5.8),sign*cf(9*s,-0.56,3),dark)
	end
	if menu then
		block(m,"KeeperStand",v(5,1.7,3.7),base*cf(0,2.32,-5),wood)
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
		block(m,"Shutter",v(30,7.1,0.6),base*cf(0,8.6,-8),C.Slate,"studchessbigger",true)
		Kit.sign(m,base*cf(0,8.2,-9.2),19,3.6,"COMING SOON",C.Pearl)
	end
	Kit.textureArchitecture(m,"shop")
	return m
end

local function shrineCrown(parent: Instance, at: CFrame)
	local source = game:GetService("ServerStorage"):FindFirstChild("Dragon Ball")
	if not source or not source:IsA("Part") then
		BuildKit.ball(parent,"Finial",4.6,at,C.Gold,{Collide=false,Material=Enum.Material.Neon})
		return
	end
	local ball = source:Clone()
	ball.Anchored = true
	ball.CanCollide = false
	ball.CanTouch = false
	ball.CanQuery = false
	ball.Size = v(4.6,4.6,4.6)
	-- Tilt the seven stars toward the plaza entrance.
	ball.CFrame = at*source.CFrame.Rotation*rot(math.rad(-26),0,0)

	local rim = Instance.new("Highlight")
	rim.Name = "GoldRim"
	rim.FillTransparency = 1
	rim.FillColor = C.Gold
	rim.OutlineColor = C.Gold
	rim.OutlineTransparency = 0
	rim.DepthMode = Enum.HighlightDepthMode.Occluded
	rim.Parent = ball

	-- The sphere hides the center of this luminous disc from every angle.
	local halo = Instance.new("BillboardGui")
	halo.Name = "GoldHalo"
	halo.Size = UDim2.fromScale(4.98,4.98)
	halo.MaxDistance = 650
	halo.AlwaysOnTop = false
	halo.LightInfluence = 0
	halo.Brightness = 5
	local disc = Instance.new("Frame")
	disc.Size = UDim2.fromScale(1,1)
	disc.BackgroundColor3 = C.Gold
	disc.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5,0)
	corner.Parent = disc
	disc.Parent = halo
	halo.Parent = ball
	ball.Parent = parent
end

local function pagoda(parent: Instance, base: CFrame)
	local m = Kit.model(parent,"GoldenClawPagoda")
	for i=1,3 do
		local d = 54-i*4
		block(m,"Step",v(d,0.95,d),base*cf(0,i-0.5,0),if i==2 then C.Lilac else C.Slate,"stud",true)
	end
	local wood = rgb(94,42,43)
	local jade = rgb(41,137,140)
	local function column(at: CFrame, h: number, d: number, solid: boolean)
		A.round(m,"Pillar",at*cf(0,h/2+0.1,0),h-0.2,d,C.Red,solid)
		A.round(m,"Plinth",at*cf(0,1.12,0),2.24,d*1.4,C.Tile)
		A.round(m,"Enamel",at*cf(0,2.42,0),0.41,d*1.23,jade)
		for _,y in {0.4,2.74,h-2.3} do A.round(m,"Band",at*cf(0,y,0),0.28,d*1.31,gilt) end
		block(m,"Bracket",v(d*1.7,1.02,d*1.7),at*cf(0,h-1.65,0),wood)
		for j=0,1 do
			block(m,"Corbel",v(d*2.95,0.83,d*1.37),at*rot(0,j*quarter,0)*cf(0,h-0.91+j*0.62,0),C.Red)
		end
	end
	local function gallery(y: number, radius: number)
		local deck = base*cf(0,y,0)
		block(m,"Veranda",v(radius*2+1,1.12,radius*2+1),deck,wood)
		block(m,"GoldLeaf",v(radius*2+1.35,0.23,radius*2+1.35),deck*cf(0,-0.32,0),gilt)
		for i=0,3 do
			local side = deck*rot(0,i*quarter,0)*cf(0,0,-radius)
			for j=-2,1 do
				local at = side*cf(j*radius/2,0,0)
				block(m,"Baluster",v(0.64,4.32,0.64),at*cf(0,2.61,0),C.Red)
				A.round(m,"Knot",at*cf(0,4.92,0),0.42,0.83,gilt)
				local inset = at*cf(radius/4,2.64,0)
				for _,s in {-1,1} do
					block(m,"Fret",v(1.82,0.21,1.82),inset*cf(s*1.44,0,0)*rot(quarter,quarter/2,0),jade)
				end
			end
			for _,h in {1.23,3.98} do block(m,"Rail",v(radius*2-0.58,0.38,0.51),side*cf(0,h,0),C.Red) end
		end
	end
	for _,s in {-1,1} do
		for _,t in {-1,1} do
			column(base*cf(s*17,3,t*17),25.2,2.84,true)
			column(base*cf(s*12,39.48,t*12),15.8,2.05,false)
		end
	end
	for _,level in {{28,29,17,10},{55,23.6,10.6,9.3},{75,17.8,2,11.6}} do
		local y,span,top,rise=level[1],level[2],level[3],level[4]
		local deck = base*cf(0,y,0)
		local radius = if y==28 then 17 elseif y==55 then 12 else 9
		block(m,"Soffit",v(radius*2+3.5,1.5,radius*2+3.5),deck,wood,"stud")
		block(m,"Drum",v(radius*2,2.6,radius*2),deck*cf(0,1.9,0),wood)
		for i=0,3 do
			local edge = deck*rot(0,i*quarter,0)*cf(0,0,-radius)
			block(m,"Transom",v(radius*2-2,1.16,1.14),edge*cf(0,-1.13,0),C.Red)
			block(m,"Stringer",v(radius*2-2.4,0.25,1.25),edge*cf(0,-1.65,0),gilt)
			local reach = span-radius-2.7
			block(m,"LanternArm",v(0.68,0.62,reach+0.6),edge*cf(radius,-0.78,-reach/2),wood)
			A.lantern(m,edge*cf(radius,-1,-reach),if y==28 then 1.64 else 1.24,if y==55 then C.Pink else rgb(255,158,81))
		end
		A.roof(m,deck*cf(0,1,0),span,span,top,top,rise,rgb(53,66,108))
	end
	gallery(39,18.5)
	local room = base*cf(0,70,0)
	block(m,"LanternRoom",v(17.85,9.56,17.85),room,rgb(203,107,53),"Glow")
	for i=0,3 do
		local face = room*rot(0,i*quarter,0)*cf(0,0,-9)
		column(face*cf(9,-5,0),10,1.44,false)
		for j=-3,3 do block(m,"Lattice",v(0.36,9.5,0.4),face*cf(j*2.22,0,0),wood) end
		for _,s in {-1,1} do block(m,"Frame",v(16.8,0.39,0.54),face*cf(0,s*2.61,0),wood) end
	end
	ClawTrophy.build(m, base)
	BuildKit.cylinder(m,"Dais",2,18,base*cf(0,4,0),C.Ink)
	BuildKit.cylinder(m,"LightRing",0.25,17,base*cf(0,5,0),C.Cyan,{Material=Enum.Material.Neon,Collide=false})
	BuildKit.cylinder(m,"Spire",12,1.5,base*cf(0,93,0),C.Gold,{Collide=false})
	for i=1,4 do
		BuildKit.cylinder(m,"SpireRing",0.85,7-1.12*i,base*cf(0,87+2.16*i,0),C.Gold,{Collide=false})
	end
	shrineCrown(m,base*cf(0,99,0))
	Kit.textureArchitecture(m,"shrine")
end

local function lanternRow(parent: Instance, side: number)
	local m = Kit.model(parent,"FestivalLights")
	local function point(i: number)
		return v(side*111,33.6-4.6*math.sin(math.pi*(i%8)/8),3-i*8.25)
	end
	for i=0,24 do
		local p = point(i)
		if i%8==0 then
			local foot = cf(p.X,0.54,p.Z)
			A.round(m,"Mast",foot*cf(0,16.8,0),33.2,1.07,C.Red,true)
			A.round(m,"Stone",foot*cf(0,0.41,0),0.82,2.64,C.Slate)
			A.round(m,"Socket",foot*cf(0,2.05,0),2.74,1.72,C.Tile)
			for _,h in {1.04,3.46,30.8,32.88} do A.round(m,"Band",foot*cf(0,h,0),0.26,1.85,gilt) end
			block(m,"Tie",v(1.34,0.68,5.9),foot*cf(0,32.34,0),rgb(104,48,42))
			for _,s in {-1,1} do
				A.beam(m,"Brace",foot,v(0,30.45,0),v(0,32.24,2.27*s),0.4,0.46,C.Red)
				block(m,"Gilt",v(1.46,0.76,0.38),foot*cf(0,32.34,2.83*s),gilt)
			end
			A.round(m,"Cap",foot*cf(0,33.62,0),0.56,2.06,C.Tile)
			BuildKit.ball(m,"Finial",1.13,foot*cf(0,34.35,0),gilt,{Collide=false})
		else
			A.lantern(m,cf(p)*rot(0,quarter,0),1.19,if i%2==0 then C.Pink else rgb(255,164,78))
		end
		if i>0 then A.beam(m,"Cord",CFrame.identity,point(i-1),p,0.14,0.14,C.Ink) end
	end
	Kit.textureArchitecture(m,"lights")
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
	Festival.torii(square,cf(0,0.4,103))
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

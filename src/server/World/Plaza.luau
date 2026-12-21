--!strict
-- Waterfront arcade district: the plaza, and the arcade street of player plots leading off its +Z side.
-- The four leaderboard models keep the names and Board/SurfaceGui/Label contract used at runtime.
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local ArtKit = require(script.Parent:WaitForChild("ArtKit"))
local BuildKit = require(script.Parent:WaitForChild("BuildKit"))
local Plaza = {}

local EDGE = 122
-- Arcade street: two rows of plots facing each other
local STREET_HALF_WIDTH = 210
local STREET_LENGTH = 448
local AVENUE_WIDTH = 56
local PLOT_X = 120 -- plot centre from the middle of the street
local PLOT_SPACING = 110 -- plots are 102 wide
local FIRST_PLOT_Z = EDGE + 59
local C = {
	Stone = Color3.fromRGB(195, 186, 190),
	Paving = Color3.fromRGB(242, 230, 214),
	Joint = Color3.fromRGB(213, 198, 182),
	Border = Color3.fromRGB(172, 160, 155),
	Slate = Color3.fromRGB(53, 61, 80),
	Dark = Color3.fromRGB(34, 41, 59),
	Cream = Color3.fromRGB(255, 244, 226),
	Rose = Color3.fromRGB(216, 104, 145),
	Blush = Color3.fromRGB(244, 194, 204),
	Gold = Color3.fromRGB(235, 182, 91),
	Green = Color3.fromRGB(112, 157, 119),
	Leaf = Color3.fromRGB(78, 128, 102),
	Water = Color3.fromRGB(73, 153, 173),
	Pool = Color3.fromRGB(109, 194, 196),
}

-- Odd plots on one side of the street, even on the other, -Z facing the street
function Plaza.GetPlotOrigin(index: number): CFrame
	local side = if index % 2 == 1 then 1 else -1
	local row = math.floor((index - 1) / 2)
	return CFrame.new(side * PLOT_X, 0, FIRST_PLOT_Z + row * PLOT_SPACING) * CFrame.Angles(0, side * math.pi / 2, 0)
end

local function folder(parent: Instance, name: string): Folder
	local result = Instance.new("Folder")
	result.Name = name
	result.Parent = parent
	return result
end

local function model(parent: Instance, name: string): Model
	local result = Instance.new("Model")
	result.Name = name
	result.Parent = parent
	return result
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3): BasePart
	return BuildKit.part(parent, name, size, cf, color)
end

local function trim(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3): BasePart
	return BuildKit.deco(parent, name, size, cf, color)
end

local function sign(
	parent: Instance,
	name: string,
	cf: CFrame,
	width: number,
	height: number,
	title: string,
	color: Color3,
	both: boolean?
)
	local panel = trim(parent, name, Vector3.new(width, height, 0.48), cf, C.Dark)
	BuildKit.surfaceText(panel, Enum.NormalId.Front, title, { Color = color, PixelsPerStud = 30, StrokeThickness = 1 })
	if both then
		BuildKit.surfaceText(
			panel,
			Enum.NormalId.Back,
			title,
			{ Color = color, PixelsPerStud = 30, StrokeThickness = 1 }
		)
	end
	return panel
end

local function facing(pos: Vector3, target: Vector3): CFrame
	return CFrame.lookAt(pos, Vector3.new(target.X, pos.Y, target.Z))
end

local function applyLighting()
	Lighting.ClockTime = 14.2
	Lighting.GeographicLatitude = 30
	Lighting.Brightness = 2.3
	Lighting.Ambient = Color3.fromRGB(118, 112, 130)
	Lighting.OutdoorAmbient = Color3.fromRGB(151, 148, 161)
	Lighting.ColorShift_Top = Color3.fromRGB(24, 15, 7)
	Lighting.ColorShift_Bottom = Color3.new()
	Lighting.EnvironmentDiffuseScale = 0.35
	Lighting.EnvironmentSpecularScale = 0.1
	Lighting.ExposureCompensation = 0.05
	Lighting.GlobalShadows = true

	local function ensure(className: string): Instance
		local existing = Lighting:FindFirstChildOfClass(className)
		if existing then
			return existing
		end
		local inst = Instance.new(className)
		inst.Parent = Lighting
		return inst
	end

	local atmosphere = ensure("Atmosphere") :: Atmosphere
	atmosphere.Density = 0.26
	atmosphere.Offset = 0.12
	atmosphere.Color = Color3.fromRGB(222, 232, 255)
	atmosphere.Decay = Color3.fromRGB(141, 163, 201)
	atmosphere.Glare = 0
	atmosphere.Haze = 0.8

	local bloom = ensure("BloomEffect") :: BloomEffect
	bloom.Intensity = 0.22
	bloom.Size = 22
	bloom.Threshold = 1.6
	local grade = ensure("ColorCorrectionEffect") :: ColorCorrectionEffect
	grade.Brightness = 0.01
	grade.Contrast = 0.06
	grade.Saturation = 0.02
	grade.TintColor = Color3.fromRGB(255, 248, 245)
	for _, effect in Lighting:GetChildren() do
		if effect:IsA("SunRaysEffect") or effect:IsA("DepthOfFieldEffect") then
			effect.Enabled = false
		end
	end
end

-- Stone railing along cf's X axis, water on its +Z side
local function railing(parent: Instance, cf: CFrame, length: number)
	part(parent, "Parapet", Vector3.new(length, 1.2, 1.8), cf * CFrame.new(0, 0.6, 0), C.Slate)
	part(parent, "Rail", Vector3.new(length, 0.65, 0.9), cf * CFrame.new(0, 3.2, 0), C.Slate)
	local half = math.floor(length / 32) * 16
	for x = -half, half, 16 do
		part(parent, "StonePier", Vector3.new(1.4, 3.7, 1.5), cf * CFrame.new(x, 1.85, 0), C.Slate)
		trim(parent, "PierCap", Vector3.new(1.8, 0.4, 1.9), cf * CFrame.new(x, 3.65, 0), C.Gold)
	end
	-- Concealed boundary prevents accidental falls out of the waterfront.
	local barrier = BuildKit.part(
		parent,
		"WaterfrontBoundary",
		Vector3.new(length + 4, 26, 1),
		cf * CFrame.new(0, 13, 1.4),
		C.Dark,
		{ Transparency = 1, Shadow = false }
	)
	barrier.CanTouch = false
end

local function promenade(parent: Instance)
	-- Layered seawall and boardwalk, with a continuous walkable deck at y=0.
	local land = folder(parent, "01_Waterfront")
	BuildKit.deco(land, "Sea", Vector3.new(4096, 1, 4096), CFrame.new(0, -12, 0), C.Water, { Reflectance = 0.04 })
	BuildKit.roundedBox(
		land,
		"TidalShelf",
		Vector3.new(256, 2, 256),
		CFrame.new(0, -11.2, 0),
		Color3.fromRGB(135, 199, 201),
		13,
		{ Collide = false, Shadow = false }
	)
	BuildKit.roundedBox(
		land,
		"StoneFoundation",
		Vector3.new(248, 10, 248),
		CFrame.new(0, -6.5, 0),
		C.Slate,
		10,
		{ Collide = false }
	)
	BuildKit.roundedBox(
		land,
		"SeawallCap",
		Vector3.new(246, 2, 246),
		CFrame.new(0, -1.15, 0),
		C.Border,
		9,
		{ Collide = false }
	)
	part(land, "WalkableDeck", Vector3.new(EDGE * 2, 0.6, EDGE * 2), CFrame.new(0, -0.3, 0), C.Stone)
	local perimeter = folder(land, "BoardwalkRailing")
	for i = 1, 3 do -- the +Z side opens onto the arcade street (BuildStreet)
		railing(perimeter, CFrame.Angles(0, math.pi / 2 * i, 0) * CFrame.new(0, 0, EDGE - 2.2), 240)
	end
end

local function buildStreets(parent: Instance)
	local streets = folder(parent, "02_ArcadeStreets")
	part(streets, "CentralSquare", Vector3.new(124, 0.28, 124), CFrame.new(0, 0.14, 0), C.Stone)
	-- Large paving modules and a framed border create a readable pedestrian-only plaza.
	for v = -48, 48, 12 do
		trim(streets, "PavingJoint", Vector3.new(0.13, 0.035, 120), CFrame.new(v, 0.3, 0), C.Border)
		trim(streets, "PavingJoint", Vector3.new(120, 0.035, 0.13), CFrame.new(0, 0.3, v), C.Border)
	end
	BuildKit.cylinder(
		streets,
		"PlazaInlayRim",
		0.045,
		57,
		CFrame.new(0, 0.35, 0),
		C.Gold,
		{ Collide = false, Shadow = false }
	)
	BuildKit.cylinder(
		streets,
		"PlazaInlay",
		0.045,
		54,
		CFrame.new(0, 0.38, 0),
		C.Paving,
		{ Collide = false, Shadow = false }
	)
	for i = 0, 3 do
		local cf = CFrame.Angles(0, i * math.pi / 2, 0)
		-- Four promenades stand out from the darker plaza tiles and guide players to the arcades.
		trim(streets, "Avenue", Vector3.new(24, 0.06, 31), cf * CFrame.new(0, 0.35, 40.6), C.Paving)
		for _, side in { -1, 1 } do
			trim(streets, "AvenueInlay", Vector3.new(0.65, 0.05, 31), cf * CFrame.new(side * 11.15, 0.39, 40.6), C.Rose)
			trim(streets, "AvenueInlay", Vector3.new(0.22, 0.05, 31), cf * CFrame.new(side * 10.2, 0.39, 40.6), C.Gold)
		end
		for distance = 30, 50, 10 do
			trim(streets, "AvenueTile", Vector3.new(20, 0.04, 0.16), cf * CFrame.new(0, 0.39, distance), C.Joint)
		end
		trim(streets, "BorderBand", Vector3.new(124, 0.07, 1.5), cf * CFrame.new(0, 0.32, 61), C.Border)
		-- A wide, unified frontage apron connects both lots to the plaza.
		part(streets, "ArcadeApron", Vector3.new(104, 0.3, 12), cf * CFrame.new(0, 0.15, 59), C.Paving)
		for _, x in { -28, 28 } do
			trim(streets, "EntryInlay", Vector3.new(13, 0.06, 1.3), cf * CFrame.new(x, 0.34, 59.5), C.Gold)
			trim(streets, "EntryInlay", Vector3.new(13, 0.06, 0.35), cf * CFrame.new(x, 0.34, 57.6), C.Border)
		end
		-- The corner walkway wraps around the garden beds and links adjoining streets.
		trim(streets, "Crosswalk", Vector3.new(105, 0.055, 7.5), cf * CFrame.new(0, 0.35, 50.5), C.Paving)
		-- Continuous route around the outside of the lots.
		part(streets, "OuterWalk", Vector3.new(234, 0.23, 9), cf * CFrame.new(0, 0.115, 115), C.Paving)
		trim(streets, "OuterWalkEdge", Vector3.new(234, 0.07, 0.6), cf * CFrame.new(0, 0.26, 110.7), C.Border)
	end
end

local function lamp(parent: Instance, cf: CFrame)
	local m = model(parent, "ArcadeLantern")
	BuildKit.cylinder(m, "Foot", 0.6, 2.2, cf * CFrame.new(0, 0.3, 0), C.Slate)
	BuildKit.cylinder(m, "Post", 8.6, 0.55, cf * CFrame.new(0, 4.6, 0), C.Slate)
	trim(m, "GoldCollar", Vector3.new(1, 0.4, 1), cf * CFrame.new(0, 7.3, 0), C.Gold)
	trim(m, "LanternBody", Vector3.new(1.75, 2.2, 1.75), cf * CFrame.new(0, 8.6, 0), C.Cream)
	for _, x in { -0.81, 0.81 } do
		for _, z in { -0.81, 0.81 } do
			trim(m, "LanternFrame", Vector3.new(0.13, 2.2, 0.13), cf * CFrame.new(x, 8.6, z), C.Slate)
		end
	end
	trim(m, "Top", Vector3.new(2.2, 0.55, 2.2), cf * CFrame.new(0, 9.95, 0), C.Slate)
	trim(m, "Bottom", Vector3.new(2, 0.35, 2), cf * CFrame.new(0, 7.4, 0), C.Slate)
end

local function plantBed(parent: Instance, cf: CFrame, width: number, depth: number, accent: Color3)
	local planter = model(parent, "RaisedPlanter")
	BuildKit.roundedBox(
		planter,
		"PlanterShell",
		Vector3.new(width, 1.9, depth),
		cf * CFrame.new(0, 0.95, 0),
		C.Slate,
		1.35
	)
	BuildKit.roundedBox(
		planter,
		"PlanterLip",
		Vector3.new(width + 0.3, 0.3, depth + 0.3),
		cf * CFrame.new(0, 1.85, 0),
		accent,
		1.5,
		{ Collide = false }
	)
	BuildKit.roundedBox(
		planter,
		"PlantingSurface",
		Vector3.new(width - 0.8, 0.16, depth - 0.8),
		cf * CFrame.new(0, 2.04, 0),
		C.Green,
		1.0,
		{ Collide = false }
	)
	return planter
end

local function tree(parent: Instance, cf: CFrame, variant: number, scale: number)
	ArtKit.Place(if variant == 1 then "Pz_Sakura" else "Pz_SakuraB", parent, cf, { Scale = scale })
end

local function shrubs(parent: Instance, cf: CFrame, rng: Random)
	for i = -1, 1 do
		local d = rng:NextNumber(1.8, 2.8)
		BuildKit.ball(
			parent,
			"RoundedShrub",
			d,
			cf * CFrame.new(i * 1.55, d * 0.36, rng:NextNumber(-0.3, 0.3)),
			if i == 0 then C.Green else C.Leaf,
			{ Collide = false, Shadow = false }
		)
	end
end

local function bench(parent: Instance, cf: CFrame)
	local m = model(parent, "PromenadeBench")
	for _, x in { -2.2, 2.2 } do
		part(m, "Leg", Vector3.new(0.65, 1.5, 1.5), cf * CFrame.new(x, 0.75, 0), C.Slate)
	end
	part(m, "Seat", Vector3.new(6.2, 0.45, 2), cf * CFrame.new(0, 1.7, 0), C.Gold)
	part(m, "Back", Vector3.new(6.2, 1.4, 0.38), cf * CFrame.new(0, 2.4, 0.9), C.Gold)
end

local function buildLandmark(parent: Instance, gameName: string)
	local hero = model(parent, "03_ClawMonument")
	hero.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	-- A broad circular plinth with a four-sided arcade marquee, open enough to frame the claw.
	BuildKit.cylinder(hero, "OuterMedallion", 0.33, 43, CFrame.new(0, 0.445, 0), C.Slate)
	BuildKit.cylinder(hero, "RoseInlay", 0.12, 40, CFrame.new(0, 0.67, 0), C.Rose)
	BuildKit.cylinder(hero, "InnerMedallion", 0.14, 37.5, CFrame.new(0, 0.79, 0), C.Cream)
	BuildKit.cylinder(hero, "CapsulePedestal", 2.2, 15, CFrame.new(0, 1.96, 0), C.Slate)
	BuildKit.cylinder(hero, "PedestalTrim", 0.5, 15.8, CFrame.new(0, 3.26, 0), C.Gold)
	BuildKit.cylinder(hero, "CapsuleDisplay", 0.6, 13.5, CFrame.new(0, 3.81, 0), C.Blush)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local cf = CFrame.new(sx * 13.7, 0, sz * 13.7)
			BuildKit.cylinder(hero, "ColumnBase", 2.5, 4.6, cf * CFrame.new(0, 1.8, 0), C.Slate)
			BuildKit.cylinder(hero, "Column", 26, 2.2, cf * CFrame.new(0, 15, 0), C.Cream)
			BuildKit.cylinder(hero, "ColumnBand", 0.75, 2.7, cf * CFrame.new(0, 4, 0), C.Gold)
			BuildKit.cylinder(hero, "Capital", 1.1, 3.5, cf * CFrame.new(0, 27.9, 0), C.Gold)
		end
	end
	BuildKit.roundedBox(
		hero,
		"MarqueeBottom",
		Vector3.new(33, 2, 33),
		CFrame.new(0, 29, 0),
		C.Slate,
		3,
		{ Collide = false }
	)
	BuildKit.roundedBox(
		hero,
		"MarqueeBody",
		Vector3.new(34, 4, 34),
		CFrame.new(0, 31.3, 0),
		C.Rose,
		3,
		{ Collide = false }
	)
	BuildKit.roundedBox(
		hero,
		"RoofLip",
		Vector3.new(35.2, 1.2, 35.2),
		CFrame.new(0, 33.8, 0),
		C.Cream,
		3.2,
		{ Collide = false }
	)
	BuildKit.roundedBox(
		hero,
		"RoofCap",
		Vector3.new(30, 1.2, 30),
		CFrame.new(0, 35, 0),
		C.Slate,
		3,
		{ Collide = false }
	)
	local soffit = BuildKit.cylinder(
		hero,
		"IlluminatedSoffit",
		0.24,
		20,
		CFrame.new(0, 27.9, 0),
		C.Cream,
		{ Collide = false, Shadow = false, Material = Enum.Material.Neon }
	)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 223, 194)
	light.Brightness = 1.5
	light.Range = 24
	light.Shadows = false
	light.Parent = soffit
	BuildKit.cylinder(hero, "Cable", 7, 0.8, CFrame.new(0, 25.2, 0), C.Gold, { Collide = false })
	ArtKit.Place("Claw_Head", hero, CFrame.new(0, 21.8, 0), { Scale = 10, Color = C.Gold })
	ArtKit.Place("Capsule_Top", hero, CFrame.new(0, 12.5, 0), { Scale = 10, Color = C.Rose })
	ArtKit.Place("Capsule_Bottom", hero, CFrame.new(0, 12.5, 0), { Scale = 10 })
	-- A second capsule above the canopy makes the silhouette recognizable from all eight lots.
	BuildKit.cylinder(hero, "CrownBase", 1.3, 11, CFrame.new(0, 36.3, 0), C.Gold, { Collide = false })
	ArtKit.Place("Capsule_Top", hero, CFrame.new(0, 41.8, 0), { Scale = 6.5, Color = C.Rose })
	ArtKit.Place("Capsule_Bottom", hero, CFrame.new(0, 41.8, 0), { Scale = 6.5 })
	for i = 0, 3 do
		local cf = CFrame.Angles(0, i * math.pi / 2, 0)
		sign(hero, "ClawanimeMarquee", cf * CFrame.new(0, 31.3, -17.22), 27, 3.8, gameName:upper(), C.Cream)
		trim(hero, "MarqueeAccent", Vector3.new(25, 0.28, 0.34), cf * CFrame.new(0, 33.1, -17.48), C.Gold)
		for _, x in { -14.8, 14.8 } do
			BuildKit.ball(
				hero,
				"MarqueeBulb",
				1.25,
				cf * CFrame.new(x, 31.3, -17.2),
				C.Gold,
				{ Collide = false, Shadow = false }
			)
		end
	end
end

local function buildCentralGardens(parent: Instance)
	local gardens = folder(parent, "04_CentralGardens")
	local rng = Random.new(39)
	for i = 0, 3 do
		local cf = CFrame.Angles(0, math.pi / 2 * i, 0) * CFrame.new(34, 0.28, 34)
		BuildKit.roundedBox(
			gardens,
			"GardenIsland",
			Vector3.new(28, 0.12, 23),
			cf * CFrame.new(0, 0.06, 0),
			C.Green:Lerp(C.Stone, 0.27),
			3,
			{ Collide = false, Shadow = false }
		)
		local garden = plantBed(gardens, cf, 18, 12, C.Blush)
		tree(
			garden,
			cf * CFrame.new(-2, 2.12, 0) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0),
			1 + i % 2,
			1.10 + i * 0.055
		)
		shrubs(garden, cf * CFrame.new(5, 2.12, -2), rng)
		shrubs(garden, cf * CFrame.new(4, 2.12, 3), rng)
		bench(gardens, cf * CFrame.new(0, 0, -8.2))
		lamp(gardens, cf * CFrame.new(-11, 0, -5.5))
		lamp(gardens, cf * CFrame.new(11, 0, 5.5))
	end
end

local function buildLeaderboard(parent: Instance, title: string, accent: Color3, cf: CFrame)
	local boardModel = model(parent, "Leaderboard_" .. title:gsub("%s+", ""))
	BuildKit.roundedBox(boardModel, "CabinetBase", Vector3.new(16, 1.1, 4), cf * CFrame.new(0, 0.55, 0), C.Slate, 0.6)
	part(boardModel, "Cabinet", Vector3.new(15.4, 16.9, 1.35), cf * CFrame.new(0, 9.42, 0), C.Slate)
	local panel = part(boardModel, "Board", Vector3.new(13.8, 13.0, 0.12), cf * CFrame.new(0, 8.3, -0.75), C.Dark)
	BuildKit.surfaceText(panel, Enum.NormalId.Front, "Loading...", { PixelsPerStud = 28, StrokeThickness = 1 })
	local heading = trim(boardModel, "Header", Vector3.new(14.5, 3.1, 0.3), cf * CFrame.new(0, 16.45, -0.8), accent)
	BuildKit.surfaceText(
		heading,
		Enum.NormalId.Front,
		title,
		{ Color = C.Dark, PixelsPerStud = 30, StrokeThickness = 0 }
	)
	for _, x in { -7.4, 7.4 } do
		trim(boardModel, "BrassEdge", Vector3.new(0.3, 16.6, 0.35), cf * CFrame.new(x, 9.3, -0.8), C.Gold)
	end
end

local function districtTitle(parent: Instance, cf: CFrame, title: string, accent: Color3)
	local m = model(parent, title)
	for _, x in { -8.5, 8.5 } do
		part(m, "SignPost", Vector3.new(0.75, 8.5, 0.75), cf * CFrame.new(x, 4.25, 0), C.Slate)
		trim(m, "PostCap", Vector3.new(1.2, 0.45, 1.2), cf * CFrame.new(x, 8.7, 0), accent)
	end
	sign(m, "DistrictSign", cf * CFrame.new(0, 7.25, 0), 18.8, 2.9, title, accent, true)
end

local function cornerFloor(parent: Instance, name: string, x: number, z: number, accent: Color3): Folder
	local court = folder(parent, name)
	local cf = CFrame.new(x, 0, z)
	part(court, "CourtyardPaving", Vector3.new(54, 0.32, 54), cf * CFrame.new(0, 0.16, 0), accent:Lerp(C.Paving, 0.62))
	for v = -18, 18, 9 do
		trim(court, "CourtyardJoint", Vector3.new(0.12, 0.03, 51), cf * CFrame.new(v, 0.34, 0), C.Paving)
		trim(court, "CourtyardJoint", Vector3.new(51, 0.03, 0.12), cf * CFrame.new(0, 0.34, v), C.Paving)
	end
	for _, side in { -1, 1 } do
		trim(court, "CourtyardBand", Vector3.new(54, 0.06, 0.9), cf * CFrame.new(0, 0.35, side * 26.4), accent)
		trim(court, "CourtyardBand", Vector3.new(0.9, 0.06, 54), cf * CFrame.new(side * 26.4, 0.35, 0), accent)
	end
	-- The diagonal opening connects the plaza to the outer promenade.
	local direction = Vector3.new(x, 0, z).Unit
	local entrance = Vector3.new(x, 0.28, z) - direction * 34
	districtTitle(court, facing(entrance, Vector3.zero), name, accent)
	return court
end

local function kiosk(parent: Instance, cf: CFrame, title: string, accent: Color3, vending: boolean)
	local m = model(parent, title)
	BuildKit.roundedBox(m, "Platform", Vector3.new(26, 0.45, 12.5), cf * CFrame.new(0, 0.225, 0), C.Slate, 1.5)
	part(m, "BackWall", Vector3.new(25, 11.5, 1), cf * CFrame.new(0, 6, 5.5), C.Cream)
	trim(m, "BackWallAccent", Vector3.new(24.6, 3.3, 0.15), cf * CFrame.new(0, 7.7, 4.92), accent:Lerp(C.Cream, 0.62))
	trim(m, "WallSkirting", Vector3.new(24.6, 0.55, 0.2), cf * CFrame.new(0, 0.8, 4.9), C.Gold)
	for _, x in { -12, 12 } do
		part(m, "Support", Vector3.new(1.2, 11.5, 1.2), cf * CFrame.new(x, 6, -4.8), C.Slate)
		trim(m, "SupportBand", Vector3.new(1.4, 0.35, 1.4), cf * CFrame.new(x, 9.4, -4.8), C.Gold)
	end
	BuildKit.roundedBox(
		m,
		"Canopy",
		Vector3.new(28, 1.3, 14),
		cf * CFrame.new(0, 12.15, 0),
		accent,
		1.5,
		{ Collide = false }
	)
	BuildKit.roundedBox(
		m,
		"CanopyTrim",
		Vector3.new(29, 0.5, 15),
		cf * CFrame.new(0, 12.95, 0),
		C.Slate,
		1.6,
		{ Collide = false }
	)
	for index = -4, 4 do
		trim(
			m,
			"AwningStripe",
			Vector3.new(2, 0.6, 1),
			cf * CFrame.new(index * 2.8, 11.8, -7),
			if index % 2 == 0 then C.Cream else accent
		)
	end
	sign(m, "KioskSign", cf * CFrame.new(0, 14.5, -5.6), 22, 2.8, title, C.Cream)
	for i = -1, 1 do
		ArtKit.Place(
			if vending then "Pz_Vending" else "Pz_Gashapon",
			m,
			cf * CFrame.new(i * 7.1, 0.45, 1.4),
			{ Collide = true, Scale = 1.16, Color = if i == 0 then accent else C.Cream }
		)
	end
end

local function buildCourtyards(parent: Instance)
	local courts = folder(parent, "05_DestinationCourtyards")
	local rng = Random.new(71)
	local rankings = cornerFloor(courts, "HALL OF FAME", 86, -86, C.Gold)
	local cf = CFrame.new(86, 0.28, -86)
	-- Two adjacent rows form an open L: all four rankings share the same destination.
	local boards = {
		{ "TOP CASH", C.Gold, Vector3.new(76, 0.28, -105), math.pi },
		{ "TOTAL FIGURES", C.Blush, Vector3.new(94, 0.28, -105), math.pi },
		{ "INCOME / SEC", Color3.fromRGB(129, 210, 184), Vector3.new(105, 0.28, -77), math.pi / 2 },
		{ "HIGHEST FLOOR", Color3.fromRGB(190, 183, 245), Vector3.new(105, 0.28, -95), math.pi / 2 },
	}
	for _, def in boards do
		buildLeaderboard(
			parent,
			def[1] :: string,
			def[2] :: Color3,
			CFrame.new(def[3] :: Vector3) * CFrame.Angles(0, def[4] :: number, 0)
		)
	end
	local trophy = model(rankings, "TrophyMedallion")
	BuildKit.cylinder(trophy, "Base", 0.6, 12, cf * CFrame.new(0, 0.3, 0), C.Gold)
	BuildKit.cylinder(trophy, "Podium", 0.5, 9.5, cf * CFrame.new(0, 0.85, 0), C.Slate)
	ArtKit.Place("Capsule_Top", trophy, cf * CFrame.new(0, 4.5, 0), { Scale = 4, Color = C.Gold })
	ArtKit.Place("Capsule_Bottom", trophy, cf * CFrame.new(0, 4.5, 0), { Scale = 4 })
	bench(rankings, CFrame.new(69, 0.28, -87) * CFrame.Angles(0, -math.pi / 2, 0))
	lamp(rankings, CFrame.new(69, 0.28, -103))
	lamp(rankings, CFrame.new(103, 0.28, -65))

	local sakura = cornerFloor(courts, "SAKURA GARDEN", -86, -86, C.Blush)
	local poolCF = CFrame.new(-86, 0.28, -86)
	BuildKit.roundedBox(sakura, "PoolRim", Vector3.new(27, 1.4, 22), poolCF * CFrame.new(0, 0.7, 0), C.Slate, 3.6)
	BuildKit.roundedBox(
		sakura,
		"WaterSurface",
		Vector3.new(24.8, 0.12, 19.8),
		poolCF * CFrame.new(0, 1.47, 0),
		C.Pool,
		3.3,
		{ Collide = false, Shadow = false, Reflectance = 0.08 }
	)
	-- Small fountain bowl and layered water rings add a distinct gathering point to the garden.
	local fountain = model(sakura, "SakuraFountain")
	for _, diameter in { 15, 11 } do
		BuildKit.cylinder(
			fountain,
			"Ripple",
			0.035,
			diameter,
			poolCF * CFrame.new(0, 1.55 + (15 - diameter) * 0.012, 0),
			Color3.fromRGB(175, 225, 222),
			{ Collide = false, Shadow = false }
		)
		BuildKit.cylinder(
			fountain,
			"RippleInterior",
			0.035,
			diameter - 0.32,
			poolCF * CFrame.new(0, 1.58 + (15 - diameter) * 0.012, 0),
			C.Pool,
			{ Collide = false, Shadow = false }
		)
	end
	BuildKit.cylinder(fountain, "StoneBase", 0.65, 8.2, poolCF * CFrame.new(0, 1.85, 0), C.Cream)
	BuildKit.cylinder(fountain, "Column", 3.4, 2.7, poolCF * CFrame.new(0, 3.8, 0), C.Slate)
	BuildKit.cylinder(fountain, "FountainBowl", 0.6, 7.3, poolCF * CFrame.new(0, 5.65, 0), C.Cream)
	BuildKit.cylinder(
		fountain,
		"BowlWater",
		0.16,
		6.3,
		poolCF * CFrame.new(0, 6.03, 0),
		C.Pool,
		{ Collide = false, Shadow = false }
	)
	BuildKit.cylinder(fountain, "FountainSpire", 1.6, 1.5, poolCF * CFrame.new(0, 6.85, 0), C.Gold)
	BuildKit.ball(
		fountain,
		"WaterOrb",
		1.6,
		poolCF * CFrame.new(0, 8.08, 0),
		C.Pool,
		{ Collide = false, Reflectance = 0.1 }
	)
	for _, pos in { Vector3.new(-9, 1.64, 4), Vector3.new(8, 1.64, -5), Vector3.new(10, 1.64, 3) } do
		local pad = poolCF * CFrame.new(pos)
		BuildKit.cylinder(fountain, "LilyPad", 0.14, 2.8, pad, C.Leaf, { Collide = false, Shadow = false })
		for petal = 0, 4 do
			local a = petal * math.pi * 2 / 5
			BuildKit.ball(
				fountain,
				"SakuraPetal",
				0.7,
				pad * CFrame.new(math.cos(a) * 0.44, 0.29, math.sin(a) * 0.44),
				C.Blush,
				{ Collide = false, Shadow = false }
			)
		end
		BuildKit.ball(
			fountain,
			"FlowerCenter",
			0.45,
			pad * CFrame.new(0, 0.45, 0),
			C.Gold,
			{ Collide = false, Shadow = false }
		)
	end
	for _, pos in { Vector3.new(-102, 0.28, -101), Vector3.new(-70, 0.28, -103), Vector3.new(-104, 0.28, -70) } do
		local bedCF = CFrame.new(pos)
		local bed = plantBed(sakura, bedCF, 12, 10, C.Blush)
		tree(
			bed,
			bedCF * CFrame.new(0, 2.1, 0) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0),
			1 + rng:NextInteger(0, 1),
			rng:NextNumber(0.95, 1.22)
		)
		shrubs(bed, bedCF * CFrame.new(0, 2.1, 3), rng)
	end
	bench(sakura, CFrame.new(-86, 0.28, -72) * CFrame.Angles(0, math.pi, 0))
	bench(sakura, CFrame.new(-86, 0.28, -101))
	lamp(sakura, CFrame.new(-69, 0.28, -75))

	local capsules = cornerFloor(courts, "CAPSULE CORNER", -86, 86, C.Blush)
	kiosk(capsules, CFrame.new(-86, 0.28, 102), "CAPSULE CLUB", C.Rose, false)
	local snack = cornerFloor(courts, "SNACK TERRACE", 86, 86, Color3.fromRGB(139, 191, 173))
	kiosk(snack, CFrame.new(86, 0.28, 102), "ARCADE CAFE", Color3.fromRGB(88, 149, 142), true)
	for _, def in { { capsules, -86, C.Blush }, { snack, 86, Color3.fromRGB(139, 191, 173) } } do
		local court = def[1] :: Folder
		local x = def[2] :: number
		local accent = def[3] :: Color3
		for _, side in { -1, 1 } do
			local bedCF = CFrame.new(x + side * 18, 0.28, 83)
			local bed = plantBed(court, bedCF, 10, 13, accent)
			tree(
				bed,
				bedCF * CFrame.new(0, 2.1, 1) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0),
				if side == 1 then 1 else 2,
				0.8
			)
			shrubs(bed, bedCF * CFrame.new(0, 2.1, -3.5), rng)
			bench(court, CFrame.new(x + side * 9, 0.28, 86) * CFrame.Angles(0, side * math.pi / 2, 0))
		end
		lamp(court, CFrame.new(x - 21, 0.28, 96))
		lamp(court, CFrame.new(x + 21, 0.28, 69))
	end
end

local function buildStreetDetails(parent: Instance)
	local details = folder(parent, "06_StreetFurniture")
	local rng = Random.new(17)
	for i = 0, 3 do
		local cf = CFrame.Angles(0, i * math.pi / 2, 0)
		local bedCF = cf * CFrame.new(0, 0.3, 81)
		local bed = plantBed(details, bedCF, 8, 19, C.Blush)
		tree(bed, bedCF * CFrame.new(0, 2.1, 0) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), 1 + i % 2, 0.82)
		shrubs(bed, bedCF * CFrame.new(0, 2.1, 6), rng)
		shrubs(bed, bedCF * CFrame.new(0, 2.1, -6), rng)
		lamp(details, cf * CFrame.new(0, 0.3, 60))
		if i > 0 then -- keep the way to the arcade street clear
			bench(details, cf * CFrame.new(0, 0.3, 106))
		end
		for _, x in { -54, 54 } do
			lamp(details, cf * CFrame.new(x, 0.3, 78))
		end
	end
	local wayfinding =
		sign(details, "ArcadeDirectory", CFrame.new(0, 5.3, 53), 13, 2.8, "TO THE ARCADES", C.Cream, true)
	for _, x in { -5.6, 5.6 } do
		part(
			details,
			"DirectoryPost",
			Vector3.new(0.55, 6.8, 0.55),
			wayfinding.CFrame * CFrame.new(x, -1.9, 0),
			C.Slate
		)
	end
end

-- The street of player plots off the plaza's +Z side. Separate from Build so it can be added to a saved plaza.
function Plaza.BuildStreet(plaza: Instance)
	local old = plaza:FindFirstChild("07_ArcadeStreet")
	if old then
		old:Destroy()
	end
	local street = folder(plaza, "07_ArcadeStreet")
	local midZ = EDGE + STREET_LENGTH / 2
	local endZ = EDGE + STREET_LENGTH
	local width = STREET_HALF_WIDTH * 2
	trim(street, "StoneFoundation", Vector3.new(width + 4, 10, STREET_LENGTH), CFrame.new(0, -6.5, midZ + 2), C.Slate)
	trim(street, "SeawallCap", Vector3.new(width + 2, 1, STREET_LENGTH), CFrame.new(0, -0.9, midZ + 1), C.Border)
	part(street, "WalkableDeck", Vector3.new(width, 0.6, STREET_LENGTH), CFrame.new(0, -0.3, midZ), C.Stone)

	part(street, "Avenue", Vector3.new(AVENUE_WIDTH, 0.28, STREET_LENGTH), CFrame.new(0, 0.14, midZ), C.Paving)
	for z = EDGE + 11, endZ - 11, 11 do
		trim(street, "AvenueJoint", Vector3.new(AVENUE_WIDTH - 6, 0.03, 0.16), CFrame.new(0, 0.295, z), C.Joint)
	end
	for _, side in { -1, 1 } do
		local edge = side * (AVENUE_WIDTH / 2 - 1.4)
		trim(street, "AvenueInlay", Vector3.new(0.8, 0.05, STREET_LENGTH), CFrame.new(edge, 0.3, midZ), C.Rose)
		trim(street, "AvenueInlay", Vector3.new(0.3, 0.05, STREET_LENGTH), CFrame.new(edge - side, 0.3, midZ), C.Gold)
	end

	local rails = folder(street, "BoardwalkRailing")
	local opening = AVENUE_WIDTH / 2 + 4
	local wingLength = EDGE - 2 - opening
	local flankLength = STREET_HALF_WIDTH - EDGE
	for _, side in { -1, 1 } do
		railing(rails, CFrame.new(side * (opening + wingLength / 2), 0, EDGE - 2.2), wingLength)
		railing(
			rails,
			CFrame.new(side * (EDGE + flankLength / 2), 0, EDGE + 2.2) * CFrame.Angles(0, math.pi, 0),
			flankLength
		)
		railing(
			rails,
			CFrame.new(side * (STREET_HALF_WIDTH - 2.2), 0, midZ) * CFrame.Angles(0, side * math.pi / 2, 0),
			STREET_LENGTH - 4
		)
	end
	railing(rails, CFrame.new(0, 0, endZ - 2.2), width - 4)

	-- Entrance gate over the opening in the plaza wall
	local gate = model(street, "ArcadeGate")
	for _, side in { -1, 1 } do
		local post = CFrame.new(side * (opening - 1.5), 0, EDGE)
		part(gate, "GateFoot", Vector3.new(4.6, 2.4, 4.6), post * CFrame.new(0, 1.2, 0), C.Slate)
		part(gate, "GatePost", Vector3.new(2.6, 20, 2.6), post * CFrame.new(0, 10, 0), C.Cream)
		trim(gate, "GateBand", Vector3.new(3.2, 0.8, 3.2), post * CFrame.new(0, 3.4, 0), C.Gold)
	end
	trim(gate, "GateBeam", Vector3.new(opening * 2 + 3, 1.4, 3.4), CFrame.new(0, 20.6, EDGE), C.Rose)
	sign(gate, "GateSign", CFrame.new(0, 17.4, EDGE), opening * 2 - 8, 4.6, "ARCADE STREET", C.Cream, true)

	local rng = Random.new(23)
	for row = 0, 4 do
		local z = FIRST_PLOT_Z + (row - 0.5) * PLOT_SPACING
		if row > 0 and row < 4 then
			local bedCF = CFrame.new(0, 0.28, z)
			local bed = plantBed(street, bedCF, 8, 19, C.Blush)
			tree(bed, bedCF * CFrame.new(0, 2.1, 0), 1 + row % 2, 0.82)
			shrubs(bed, bedCF * CFrame.new(0, 2.1, 6), rng)
			shrubs(bed, bedCF * CFrame.new(0, 2.1, -6), rng)
			for _, side in { -1, 1 } do
				bench(street, CFrame.new(side * 7, 0.28, z) * CFrame.Angles(0, -side * math.pi / 2, 0))
			end
		end
		for _, side in { -1, 1 } do
			lamp(street, CFrame.new(side * 31, 0, math.clamp(z, EDGE + 10, endZ - 6)))
		end
	end
end

function Plaza.Build(gameName: string): Folder
	local existing = Workspace:FindFirstChild("Plaza")
	if existing then
		existing:Destroy()
	end
	local baseplate = Workspace:FindFirstChild("Baseplate")
	if baseplate and baseplate:IsA("BasePart") then
		baseplate:Destroy()
	end
	applyLighting()
	local result = Instance.new("Folder")
	result.Name = "Plaza"
	promenade(result)
	buildStreets(result)
	buildLandmark(result, gameName)
	buildCentralGardens(result)
	buildCourtyards(result)
	buildStreetDetails(result)
	Plaza.BuildStreet(result)

	local spawn = Workspace:FindFirstChildOfClass("SpawnLocation") or Instance.new("SpawnLocation")
	spawn.Name = "PlazaSpawn"
	spawn.Size = Vector3.new(12, 0.3, 12)
	spawn.CFrame = CFrame.lookAt(Vector3.new(0, 0.45, 39), Vector3.new(0, 0.45, 0))
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.CanTouch = false
	spawn.CanQuery = false
	local decal = spawn:FindFirstChildOfClass("Decal")
	if decal then
		decal:Destroy()
	end
	spawn.Parent = result
	result.Parent = Workspace
	return result
end

return Plaza

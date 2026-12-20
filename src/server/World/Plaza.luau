--!strict
-- Places the plaza ("Sakura Arcade Street") from the Blender art kit (art/blender/plaza.py), applies the
-- lighting recipe, and adds invisible box colliders for walkable floors (mesh floors make players snag).
-- Contract kept for LeaderboardService: Plaza/Leaderboard_<TITLE>/Board/SurfaceGui/Label.

local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local ArtKit = require(script.Parent:WaitForChild("ArtKit"))
local BuildKit = require(script.Parent:WaitForChild("BuildKit"))

local P = BuildKit.Palette

local Plaza = {}

local ISLAND_X = 312
local ISLAND_Z = 184
local WALK_HALF_Z = 17
local GATE_X = 142

-- "Bright cartoon" recipe (vault: Stylized Lighting Recipes 3.1): high outdoor ambient so shadows never go
-- dark, warm top shift, specular 0 so plastic stays flat, bloom threshold above 1 so white parts don't glow.
local function applyLighting()
	Lighting.ClockTime = 13.5
	Lighting.GeographicLatitude = 35
	Lighting.Brightness = 2.5
	Lighting.Ambient = Color3.fromRGB(110, 110, 125)
	Lighting.OutdoorAmbient = Color3.fromRGB(150, 150, 160)
	Lighting.ColorShift_Top = Color3.fromRGB(255, 240, 215)
	Lighting.ColorShift_Bottom = Color3.fromRGB(0, 0, 0)
	Lighting.EnvironmentDiffuseScale = 0.3
	Lighting.EnvironmentSpecularScale = 0
	Lighting.ExposureCompensation = 0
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
	atmosphere.Density = 0.25
	atmosphere.Offset = 0.1
	atmosphere.Color = Color3.fromRGB(200, 225, 255)
	atmosphere.Decay = Color3.fromRGB(120, 160, 210)
	atmosphere.Glare = 0
	atmosphere.Haze = 0.5

	local bloom = ensure("BloomEffect") :: BloomEffect
	bloom.Intensity = 0.5
	bloom.Size = 24
	bloom.Threshold = 1.2

	local grade = ensure("ColorCorrectionEffect") :: ColorCorrectionEffect
	grade.Brightness = 0.02
	grade.Contrast = 0.08
	grade.Saturation = 0.15
	grade.TintColor = Color3.new(1, 1, 1)

	-- The sun is rarely in frame and depth of field blurs the plots: keep both off
	local rays = Lighting:FindFirstChildOfClass("SunRaysEffect")
	if rays then
		rays.Enabled = false
	end
	local dof = Lighting:FindFirstChildOfClass("DepthOfFieldEffect")
	if dof then
		dof.Enabled = false
	end
end

local function collider(parent: Instance, name: string, size: Vector3, cf: CFrame, shape: Enum.PartType?)
	local p = BuildKit.part(parent, name, size, cf, P.Grass, { Transparency = 1, Shape = shape })
	p.CastShadow = false
	return p
end

local function buildLeaderboard(folder: Instance, title: string, accent: Color3, cf: CFrame)
	local model = Instance.new("Model")
	model.Name = "Leaderboard_" .. title:gsub("%s+", "")
	ArtKit.Place("Pz_Leaderboard", model, cf, { Collide = true })
	local board = BuildKit.part(model, "Board", Vector3.new(12, 13.4, 0.2), cf * CFrame.new(0, 9.2, -0.55), P.Dusk)
	BuildKit.surfaceText(board, Enum.NormalId.Front, "Loading...", { PixelsPerStud = 26, StrokeThickness = 2 })
	local header = BuildKit.part(model, "Header", Vector3.new(13.6, 2.8, 1.0), cf * CFrame.new(0, 17.6, 0), accent)
	BuildKit.surfaceText(header, Enum.NormalId.Front, title, { PixelsPerStud = 30 })
	BuildKit.surfaceText(header, Enum.NormalId.Back, title, { PixelsPerStud = 30 })
	model.Parent = folder
end

local function buildGate(folder: Instance, x: number, title: string)
	local model = Instance.new("Model")
	model.Name = "Gate"
	local cf = CFrame.new(x, 0, 0) * CFrame.Angles(0, math.rad(90), 0)
	ArtKit.Place("Pz_Gate", model, cf)
	for _, side in { -1, 1 } do
		collider(model, "PillarCollider", Vector3.new(3.2, 22, 3.2), cf * CFrame.new(side * 15.5, 11, 0))
		local sign = BuildKit.part(
			model,
			"Sign",
			Vector3.new(22, 5, 0.2),
			cf * CFrame.new(0, 21.8, side * 0.45),
			P.Dusk,
			{ Collide = false }
		)
		BuildKit.surfaceText(
			sign,
			if side < 0 then Enum.NormalId.Front else Enum.NormalId.Back,
			title,
			{ Color = P.Gold, PixelsPerStud = 30 }
		)
	end
	model.Parent = folder
end

local function buildLandmark(folder: Instance)
	local model = Instance.new("Model")
	model.Name = "GiantClawGantry"
	ArtKit.Place("Pz_Gantry", model, CFrame.new())
	for _, side in { -1, 1 } do
		collider(model, "PillarCollider", Vector3.new(4, 46, 4), CFrame.new(0, 23, side * 14.5))
	end
	local clawCF = CFrame.new(0, 27, 0)
	ArtKit.Place("Claw_Head", model, clawCF, { Scale = 5 })
	ArtKit.Place("Capsule_Top", model, clawCF * CFrame.new(0, -4.6, 0), { Scale = 5, Color = P.Sakura })
	ArtKit.Place("Capsule_Bottom", model, clawCF * CFrame.new(0, -4.6, 0), { Scale = 5 })
	model.Parent = folder
end

local function prop(folder: Instance, name: string, cf: CFrame, opts: ArtKit.PlaceOpts?)
	ArtKit.Place(name, folder, cf, opts)
end

local function tree(folder: Instance, pos: Vector3, variant: number, yaw: number)
	local cf = CFrame.new(pos) * CFrame.Angles(0, yaw, 0)
	prop(folder, if variant == 1 then "Pz_Sakura" else "Pz_SakuraB", cf)
	collider(folder, "TrunkCollider", Vector3.new(1.6, 8, 1.6), cf * CFrame.new(0, 4, 0))
end

local function buildDressing(folder: Instance, plotSpacingX: number, plotsPerRow: number, plotZ: number)
	local dress = Instance.new("Folder")
	dress.Name = "Dressing"
	local halfSpan = (plotsPerRow - 1) * plotSpacingX / 2
	local rng = Random.new(5)

	-- Sakura trees in every gap between plots (front and back), lanterns along the curbs
	for _, zs in { -1, 1 } do
		for c = 0, plotsPerRow - 2 do
			local gx = -halfSpan + plotSpacingX * (c + 0.5)
			tree(dress, Vector3.new(gx, 0, zs * (plotZ - 8)), 1, rng:NextNumber(0, math.pi * 2))
			tree(dress, Vector3.new(gx, 0, zs * (plotZ + 20)), 2, rng:NextNumber(0, math.pi * 2))
			if math.abs(gx) > 1 then
				local face = if zs < 0 then 0 else math.pi
				prop(dress, "Pz_Lantern", CFrame.new(gx, 0.4, zs * (WALK_HALF_Z + 2.5)) * CFrame.Angles(0, face, 0), {
					Collide = true,
				})
			end
		end
		for _, xs in { -1, 1 } do
			local face = if zs < 0 then 0 else math.pi
			prop(
				dress,
				"Pz_Lantern",
				CFrame.new(xs * (halfSpan + 30), 0.4, zs * (WALK_HALF_Z + 2.5)) * CFrame.Angles(0, face, 0),
				{ Collide = true }
			)
			tree(dress, Vector3.new(xs * (halfSpan + 42), 0, zs * (plotZ + 24)), 1, rng:NextNumber(0, math.pi * 2))
			tree(dress, Vector3.new(xs * (halfSpan + 26), 0, zs * (plotZ + 30)), 2, rng:NextNumber(0, math.pi * 2))
		end
	end

	-- Story groups beyond the end plots. West-north: gashapon alley; east-south: snack corner.
	local gx = -(halfSpan + 36)
	for i, color in { BuildKit.PlotColors[8], BuildKit.PlotColors[3], BuildKit.PlotColors[2] } do
		prop(dress, "Pz_Gashapon", CFrame.new(gx - 8 + i * 4.2, 0, -(WALK_HALF_Z + 8)) * CFrame.Angles(0, math.pi, 0), {
			Color = color,
			Collide = true,
		})
	end
	prop(
		dress,
		"Pz_Bench",
		CFrame.new(gx + 10, 0, -(WALK_HALF_Z + 8)) * CFrame.Angles(0, math.pi, 0),
		{ Collide = true }
	)
	local ex = halfSpan + 36
	prop(
		dress,
		"Pz_Vending",
		CFrame.new(ex - 6, 0, WALK_HALF_Z + 8),
		{ Color = BuildKit.PlotColors[4], Collide = true }
	)
	prop(
		dress,
		"Pz_Vending",
		CFrame.new(ex - 1, 0, WALK_HALF_Z + 8),
		{ Color = BuildKit.PlotColors[5], Collide = true }
	)
	prop(dress, "Pz_Bench", CFrame.new(ex + 8, 0, WALK_HALF_Z + 8), { Collide = true })
	prop(dress, "Pz_FlowerBed", CFrame.new(-(halfSpan + 36), 0, WALK_HALF_Z + 14), { Collide = true })
	prop(dress, "Pz_FlowerBed", CFrame.new(halfSpan + 36, 0, -(WALK_HALF_Z + 14)), { Collide = true })

	-- Hedge ring along the rim, open at both gates
	local hx = ISLAND_X / 2 - 6
	local hz = ISLAND_Z / 2 - 6
	local x = -hx + 10
	while x <= hx - 10 do
		for _, zs in { -1, 1 } do
			prop(dress, "Pz_Hedge", CFrame.new(x, 0, zs * hz), { Collide = true })
		end
		x += 20
	end
	for _, xs in { -1, 1 } do
		for _, zs in { -1, 1 } do
			local z = WALK_HALF_Z + 14
			while z <= hz - 10 do
				prop(dress, "Pz_Hedge", CFrame.new(xs * hx, 0, zs * z) * CFrame.Angles(0, math.pi / 2, 0), {
					Collide = true,
				})
				z += 20
			end
		end
	end

	-- Clouds ring the island
	for i = 1, 10 do
		local a = (i / 10) * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
		local dist = rng:NextNumber(260, 380)
		prop(
			dress,
			"Pz_Cloud",
			CFrame.new(math.cos(a) * dist, rng:NextNumber(55, 95), math.sin(a) * dist) * CFrame.Angles(0, -a, 0),
			{ Scale = rng:NextNumber(1, 1.8), Shadow = false }
		)
	end

	dress.Parent = folder
end

function Plaza.Build(gameName: string, plotSpacingX: number, plotsPerRow: number, plotZ: number): Folder
	local existing = Workspace:FindFirstChild("Plaza")
	if existing then
		existing:Destroy()
	end
	-- Studio's default baseplate would cover the island
	local baseplate = Workspace:FindFirstChild("Baseplate")
	if baseplate and baseplate:IsA("BasePart") then
		baseplate:Destroy()
	end

	applyLighting()

	local folder = Instance.new("Folder")
	folder.Name = "Plaza"

	-- Ground meshes and the sea
	for _, name in { "Pz_IslandTop", "Pz_IslandCliff", "Pz_Foam", "Pz_Walkway" } do
		ArtKit.Place(name, folder, CFrame.new(), if name == "Pz_Foam" then { Shadow = false } else nil)
	end
	BuildKit.part(folder, "Sea", Vector3.new(4096, 1, 4096), CFrame.new(0, -20, 0), P.Water, {
		Reflectance = 0.05,
	})
	collider(folder, "GroundCollider", Vector3.new(ISLAND_X, 4, ISLAND_Z), CFrame.new(0, -2, 0))
	collider(folder, "WalkwayCollider", Vector3.new(ISLAND_X - 8, 0.4, WALK_HALF_Z * 2 + 2.8), CFrame.new(0, 0.2, 0))

	buildLandmark(folder)
	buildGate(folder, -GATE_X, gameName:upper())
	buildGate(folder, GATE_X, gameName:upper())

	local boards = {
		{ Title = "TOP CASH", Color = BuildKit.PlotColors[6], X = -118, Z = -10 },
		{ Title = "TOTAL FIGURES", Color = BuildKit.PlotColors[5], X = -118, Z = 10 },
		{ Title = "INCOME / SEC", Color = BuildKit.PlotColors[1], X = 118, Z = -10 },
		{ Title = "HIGHEST FLOOR", Color = BuildKit.PlotColors[3], X = 118, Z = 10 },
	}
	for _, def in boards do
		-- The board's front (-Z) faces the street centre
		local yaw = if def.X < 0 then math.rad(-90) else math.rad(90)
		buildLeaderboard(folder, def.Title, def.Color, CFrame.new(def.X, 0.4, def.Z) * CFrame.Angles(0, yaw, 0))
	end

	buildDressing(folder, plotSpacingX, plotsPerRow, plotZ)

	-- Spawn on the hub, under the landmark (invisible: the hub star art marks it)
	local spawn = Workspace:FindFirstChildOfClass("SpawnLocation")
	if not spawn then
		local newSpawn = Instance.new("SpawnLocation")
		newSpawn.Name = "PlazaSpawn"
		newSpawn.Anchored = true
		newSpawn.Neutral = true
		spawn = newSpawn
	end
	local s = spawn :: SpawnLocation
	s.Size = Vector3.new(10, 0.4, 10)
	s.CFrame = CFrame.new(0, 0.5, 0)
	s.Transparency = 1
	s.CanCollide = false
	local decal = s:FindFirstChildOfClass("Decal")
	if decal then
		decal:Destroy()
	end
	s.Parent = folder

	folder.Parent = Workspace
	return folder
end

return Plaza

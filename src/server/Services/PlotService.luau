--!strict

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local FigureConfig = Shared.FigureConfig
local Format = Shared.Format
local GameConfig = Shared.GameConfig
local MachineConfig = Shared.MachineConfig

export type PlotRecord = {
	Index: number,
	Owner: Player?,
	Model: Model,
	Origin: CFrame,
	SignLabel: TextLabel,
	AtmScreenLabel: TextLabel,
	AtmPrompt: ProximityPrompt,
	ClawFolder: Folder,
	ShowroomFolder: Folder,
	MachinePad: BasePart,
}

local PlotService = {}

local Plots: { PlotRecord } = {}
local PlayerPlotMap: { [Player]: PlotRecord } = {}
local PlazaFolder: Folder? = nil
local PlotsFolder: Folder? = nil
local Started = false

local PALETTE = {
	PlazaFloor = Color3.fromRGB(238, 241, 248),
	PlazaTrim = Color3.fromRGB(84, 178, 255),
	PlazaGrass = Color3.fromRGB(108, 206, 118),
	Pathway = Color3.fromRGB(255, 248, 232),
	PlotBase = Color3.fromRGB(252, 252, 255),
	PlotBorderUnclaimed = Color3.fromRGB(168, 178, 198),
	PlotBorderClaimed = Color3.fromRGB(72, 196, 255),
	ShowroomFloor = Color3.fromRGB(246, 248, 252),
	ShowroomWall = Color3.fromRGB(232, 238, 250),
	BuiltPedestal = Color3.fromRGB(255, 255, 255),
	BuiltTrim = Color3.fromRGB(82, 188, 255),
	UnbuiltPad = Color3.fromRGB(205, 214, 230),
	UnbuiltTrim = Color3.fromRGB(255, 196, 72),
}

local function makePart(props: {
	Name: string,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Material: Enum.Material?,
	Transparency: number?,
	CanCollide: boolean?,
	Parent: Instance,
	Shape: Enum.PartType?,
}): Part
	local part = Instance.new("Part")
	part.Name = props.Name
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Size = props.Size
	part.CFrame = props.CFrame
	part.Color = props.Color
	part.Material = props.Material or Enum.Material.SmoothPlastic
	part.Transparency = props.Transparency or 0
	part.CanCollide = if props.CanCollide ~= nil then props.CanCollide else true
	if props.Shape then
		part.Shape = props.Shape
	end
	part.Parent = props.Parent
	return part
end

local function makeSurfaceText(
	parent: BasePart,
	face: Enum.NormalId,
	text: string,
	textColor: Color3,
	bgColor: Color3?
): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Name = "LabelGui"
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 36
	gui.LightInfluence = 0.15
	gui.Parent = parent

	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = if bgColor then 0 else 1
	label.BackgroundColor3 = bgColor or Color3.new(1, 1, 1)
	label.Text = text
	label.TextColor3 = textColor
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.Parent = gui

	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.06, 0)
	pad.PaddingRight = UDim.new(0.06, 0)
	pad.PaddingTop = UDim.new(0.08, 0)
	pad.PaddingBottom = UDim.new(0.08, 0)
	pad.Parent = label

	return label
end

-- Stylized sunny cartoon lighting recipe (warm sun, cool ambient, bloom threshold > 1.2)
local function applyCartoonLighting()
	Lighting.ClockTime = 13.5
	Lighting.Brightness = 2.6
	Lighting.ColorShift_Top = Color3.fromRGB(255, 240, 214)
	Lighting.Ambient = Color3.fromRGB(118, 134, 162)
	Lighting.OutdoorAmbient = Color3.fromRGB(128, 152, 188)
	Lighting.EnvironmentDiffuseScale = 0.65
	Lighting.EnvironmentSpecularScale = 0.5
	Lighting.GlobalShadows = true

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmosphere then
		atmosphere = Instance.new("Atmosphere")
		atmosphere.Parent = Lighting
	end
	atmosphere.Density = 0.22
	atmosphere.Offset = 0.15
	atmosphere.Color = Color3.fromRGB(186, 224, 255)
	atmosphere.Decay = Color3.fromRGB(120, 176, 238)
	atmosphere.Glare = 0.15
	atmosphere.Haze = 0.4

	local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
	if not bloom then
		bloom = Instance.new("BloomEffect")
		bloom.Parent = Lighting
	end
	bloom.Intensity = 0.35
	bloom.Size = 20
	bloom.Threshold = 1.4
end

local function buildLeaderboardPedestal(parent: Instance, title: string, accent: Color3, cf: CFrame)
	local model = Instance.new("Model")
	model.Name = "Leaderboard_" .. title:gsub("%s+", "")
	model.Parent = parent

	makePart({
		Name = "Base",
		Size = Vector3.new(10, 1.5, 4),
		CFrame = cf * CFrame.new(0, 0.75, 0),
		Color = Color3.fromRGB(245, 248, 255),
		Parent = model,
	})

	local board = makePart({
		Name = "Board",
		Size = Vector3.new(9, 10, 1.2),
		CFrame = cf * CFrame.new(0, 6.5, 0),
		Color = Color3.fromRGB(36, 44, 68),
		Parent = model,
	})

	local header = makePart({
		Name = "Header",
		Size = Vector3.new(9.4, 2, 1.6),
		CFrame = cf * CFrame.new(0, 12.2, 0),
		Color = accent,
		Parent = model,
	})

	makeSurfaceText(header, Enum.NormalId.Front, title, Color3.new(1, 1, 1))
	makeSurfaceText(header, Enum.NormalId.Back, title, Color3.new(1, 1, 1))
	makeSurfaceText(board, Enum.NormalId.Front, "Rankings Loading...\n(Phase 5)", Color3.fromRGB(215, 228, 255))
end

local function buildPlaza()
	local existing = Workspace:FindFirstChild("Plaza")
	if existing then
		existing:Destroy()
	end

	local folder = Instance.new("Folder")
	folder.Name = "Plaza"
	folder.Parent = Workspace
	PlazaFolder = folder

	-- Main lush grass ground
	makePart({
		Name = "GrassGround",
		Size = Vector3.new(420, 2, 320),
		CFrame = CFrame.new(0, -1.2, 0),
		Color = PALETTE.PlazaGrass,
		Parent = folder,
	})

	-- Central walkway between the two rows of 4 plots
	makePart({
		Name = "CentralWalkway",
		Size = Vector3.new(250, 0.4, 34),
		CFrame = CFrame.new(0, 0.05, 0),
		Color = PALETTE.Pathway,
		Parent = folder,
	})

	makePart({
		Name = "WalkwayTrimNorth",
		Size = Vector3.new(250, 0.5, 1.2),
		CFrame = CFrame.new(0, 0.08, -17.4),
		Color = PALETTE.PlazaTrim,
		Parent = folder,
	})
	makePart({
		Name = "WalkwayTrimSouth",
		Size = Vector3.new(250, 0.5, 1.2),
		CFrame = CFrame.new(0, 0.08, 17.4),
		Color = PALETTE.PlazaTrim,
		Parent = folder,
	})

	-- Central circular plaza hub
	makePart({
		Name = "HubCircle",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.6, 28, 28),
		CFrame = CFrame.new(0, 0.15, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.PlazaFloor,
		Parent = folder,
	})

	-- Spawn location at hub
	local spawn = Workspace:FindFirstChildOfClass("SpawnLocation")
	if not spawn then
		local newSpawn = Instance.new("SpawnLocation")
		newSpawn.Name = "PlazaSpawn"
		newSpawn.Anchored = true
		newSpawn.Neutral = true
		newSpawn.Size = Vector3.new(10, 0.6, 10)
		newSpawn.CFrame = CFrame.new(0, 0.55, 0)
		newSpawn.Color = PALETTE.PlazaTrim
		newSpawn.Material = Enum.Material.SmoothPlastic
		newSpawn.TopSurface = Enum.SurfaceType.Smooth
		newSpawn.Parent = folder
		spawn = newSpawn
	else
		spawn.CFrame = CFrame.new(0, 0.55, 0)
	end

	-- 4 Global Leaderboard pedestals at the west end of the plaza walkway
	local boardDefs = {
		{ Title = "TOP CASH", Color = Color3.fromRGB(58, 198, 112), Offset = Vector3.new(-118, 0, -10) },
		{ Title = "TOTAL FIGURES", Color = Color3.fromRGB(72, 168, 255), Offset = Vector3.new(-118, 0, 10) },
		{ Title = "INCOME / SEC", Color = Color3.fromRGB(255, 174, 42), Offset = Vector3.new(118, 0, -10) },
		{ Title = "HIGHEST FLOOR", Color = Color3.fromRGB(178, 92, 255), Offset = Vector3.new(118, 0, 10) },
	}
	for i, def in boardDefs do
		local rotY = if i <= 2 then math.rad(-90) else math.rad(90)
		buildLeaderboardPedestal(folder, def.Title, def.Color, CFrame.new(def.Offset) * CFrame.Angles(0, rotY, 0))
	end
end

local function buildClawCabinetShell(
	clawFolder: Folder,
	origin: CFrame,
	poolId: MachineConfig.PoolId,
	subRosterId: string?,
	tierId: MachineConfig.TierId
)
	clawFolder:ClearAllChildren()

	local tier = MachineConfig.Tiers[tierId] or MachineConfig.Tiers.Normal
	local accent = MachineConfig.GetAccentColor(poolId, subRosterId)
	local baseCF = origin * CFrame.new(0, 0.5, -13)

	-- Cabinet base
	makePart({
		Name = "CabinetBase",
		Size = Vector3.new(12, 4.2, 9),
		CFrame = baseCF * CFrame.new(0, 2.1, 0),
		Color = accent,
		Parent = clawFolder,
	})

	-- Control deck
	makePart({
		Name = "ControlDeck",
		Size = Vector3.new(12, 1.2, 2.5),
		CFrame = baseCF * CFrame.new(0, 3.6, -5.2),
		Color = Color3.fromRGB(255, 255, 255),
		Parent = clawFolder,
	})

	-- Corner pillars
	local pillarOffsets = {
		Vector3.new(-5.6, 8.2, -4.1),
		Vector3.new(5.6, 8.2, -4.1),
		Vector3.new(-5.6, 8.2, 4.1),
		Vector3.new(5.6, 8.2, 4.1),
	}
	for i, offset in pillarOffsets do
		makePart({
			Name = "Pillar_" .. i,
			Size = Vector3.new(0.8, 8.2, 0.8),
			CFrame = baseCF * CFrame.new(offset),
			Color = tier.PrimaryColor,
			Parent = clawFolder,
		})
	end

	-- Clear glass walls
	makePart({
		Name = "GlassFront",
		Size = Vector3.new(10.8, 7.6, 0.25),
		CFrame = baseCF * CFrame.new(0, 8.0, -4.1),
		Color = Color3.fromRGB(210, 240, 255),
		Material = Enum.Material.Glass,
		Transparency = 0.72,
		CanCollide = false,
		Parent = clawFolder,
	})
	makePart({
		Name = "GlassBack",
		Size = Vector3.new(10.8, 7.6, 0.25),
		CFrame = baseCF * CFrame.new(0, 8.0, 4.1),
		Color = Color3.fromRGB(210, 240, 255),
		Material = Enum.Material.Glass,
		Transparency = 0.72,
		CanCollide = false,
		Parent = clawFolder,
	})
	makePart({
		Name = "GlassLeft",
		Size = Vector3.new(0.25, 7.6, 7.8),
		CFrame = baseCF * CFrame.new(-5.6, 8.0, 0),
		Color = Color3.fromRGB(210, 240, 255),
		Material = Enum.Material.Glass,
		Transparency = 0.72,
		CanCollide = false,
		Parent = clawFolder,
	})
	makePart({
		Name = "GlassRight",
		Size = Vector3.new(0.25, 7.6, 7.8),
		CFrame = baseCF * CFrame.new(5.6, 8.0, 0),
		Color = Color3.fromRGB(210, 240, 255),
		Material = Enum.Material.Glass,
		Transparency = 0.72,
		CanCollide = false,
		Parent = clawFolder,
	})

	-- Marquee roof
	local marquee = makePart({
		Name = "Marquee",
		Size = Vector3.new(12.8, 2.4, 9.6),
		CFrame = baseCF * CFrame.new(0, 13.0, 0),
		Color = tier.AccentColor,
		Parent = clawFolder,
	})
	local title = MachineConfig.GetMachineDisplayName(poolId, subRosterId, tierId)
	makeSurfaceText(marquee, Enum.NormalId.Front, title, Color3.new(1, 1, 1))
	makeSurfaceText(marquee, Enum.NormalId.Back, title, Color3.new(1, 1, 1))
end

local function getCaseTrimColor(level: number): Color3
	if level >= 10 then
		return Color3.fromRGB(168, 92, 255)
	elseif level >= 7 then
		return Color3.fromRGB(82, 224, 255)
	elseif level >= 4 then
		return Color3.fromRGB(255, 198, 52)
	elseif level >= 2 then
		return Color3.fromRGB(64, 204, 128)
	end
	return PALETTE.BuiltTrim
end

local function makePrompt(
	parent: BasePart,
	name: string,
	actionText: string,
	objectText: string,
	ownerUserId: number?,
	attrs: { [string]: any }?
): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = name
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	if ownerUserId then
		prompt:SetAttribute("OwnerUserId", ownerUserId)
	end
	if attrs then
		for k, v in attrs do
			prompt:SetAttribute(k, v)
		end
	end
	prompt.Parent = parent
	return prompt
end

local function buildFigurePreview(slotModel: Model, slotCF: CFrame, fig: FigureConfig.FigureDefinition, level: number)
	local rarity = FigureConfig.Rarities[fig.Rarity]
	local figModel = Instance.new("Model")
	figModel.Name = "FigurePreview"
	figModel.Parent = slotModel

	-- Glowing rarity base ring
	makePart({
		Name = "BaseRing",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.25, 3.2, 3.2),
		CFrame = slotCF * CFrame.new(0, 3.55, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = rarity.Color,
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = figModel,
	})

	-- Stylized anime figurine body (placeholder until custom Blender/UGC rigs are dropped in)
	local torso = makePart({
		Name = "Torso",
		Size = Vector3.new(1.5, 1.8, 0.9),
		CFrame = slotCF * CFrame.new(0, 4.9, 0),
		Color = fig.AccentColor,
		CanCollide = false,
		Parent = figModel,
	})

	makePart({
		Name = "Head",
		Size = Vector3.new(1.25, 1.25, 1.25),
		CFrame = slotCF * CFrame.new(0, 6.45, 0),
		Color = Color3.fromRGB(255, 224, 196),
		CanCollide = false,
		Parent = figModel,
	})

	-- Stylized spiky hair crown
	makePart({
		Name = "Hair",
		Size = Vector3.new(1.45, 0.65, 1.45),
		CFrame = slotCF * CFrame.new(0, 7.1, 0),
		Color = fig.AccentColor,
		CanCollide = false,
		Parent = figModel,
	})

	-- Left / Right arms
	makePart({
		Name = "ArmL",
		Size = Vector3.new(0.48, 1.5, 0.48),
		CFrame = slotCF * CFrame.new(-1.05, 4.9, 0) * CFrame.Angles(0, 0, math.rad(14)),
		Color = fig.AccentColor,
		CanCollide = false,
		Parent = figModel,
	})
	makePart({
		Name = "ArmR",
		Size = Vector3.new(0.48, 1.5, 0.48),
		CFrame = slotCF * CFrame.new(1.05, 4.9, 0) * CFrame.Angles(0, 0, math.rad(-14)),
		Color = fig.AccentColor,
		CanCollide = false,
		Parent = figModel,
	})

	-- Soft aura light scaling with rarity & case level
	local light = Instance.new("PointLight")
	light.Color = rarity.Color
	light.Brightness = math.min(2.2, 0.6 + (rarity.Order * 0.2) + (level * 0.08))
	light.Range = 8
	light.Parent = torso
end

local function buildCaseSlot(
	floorFolder: Folder,
	floorOrigin: CFrame,
	floorNumber: number,
	caseIndex: number,
	isBuilt: boolean,
	placedFig: FigureConfig.FigureDefinition?,
	level: number,
	ownerUserId: number?
)
	local col = if caseIndex <= 3 then -1 else 1
	local row = ((caseIndex - 1) % 3) -- 0, 1, 2
	local x = col * 11
	local z = -5 + (row * 7.5)
	local slotCF = floorOrigin * CFrame.new(x, 0, z)

	local slotModel = Instance.new("Model")
	slotModel.Name = ("Case_%d_%d"):format(floorNumber, caseIndex)
	slotModel:SetAttribute("FloorNumber", floorNumber)
	slotModel:SetAttribute("CaseIndex", caseIndex)
	slotModel:SetAttribute("IsBuilt", isBuilt)
	slotModel:SetAttribute("CaseLevel", level)
	slotModel.Parent = floorFolder

	if isBuilt then
		local trimColor = getCaseTrimColor(level)
		local pedestal = makePart({
			Name = "Pedestal",
			Size = Vector3.new(5.4, 3.2, 5.4),
			CFrame = slotCF * CFrame.new(0, 1.6, 0),
			Color = PALETTE.BuiltPedestal,
			Parent = slotModel,
		})
		makePart({
			Name = "Trim",
			Size = Vector3.new(5.8, 0.5, 5.8),
			CFrame = slotCF * CFrame.new(0, 3.2, 0),
			Color = trimColor,
			Parent = slotModel,
		})
		makePart({
			Name = "GlassCover",
			Size = Vector3.new(4.8, 5.4, 4.8),
			CFrame = slotCF * CFrame.new(0, 6.1, 0),
			Color = Color3.fromRGB(214, 244, 255),
			Material = Enum.Material.Glass,
			Transparency = 0.78,
			CanCollide = false,
			Parent = slotModel,
		})
		local cap = makePart({
			Name = "Cap",
			Size = Vector3.new(5.2, 0.4, 5.2),
			CFrame = slotCF * CFrame.new(0, 9.0, 0),
			Color = trimColor,
			Parent = slotModel,
		})

		if placedFig then
			buildFigurePreview(slotModel, slotCF, placedFig, level)
			local rate = math.floor(placedFig.BaseIncomePerSec * GameConfig.GetCaseLevelIncomeMultiplier(level) + 0.5)
			makeSurfaceText(
				cap,
				Enum.NormalId.Top,
				("%s\nLv.%d • %s"):format(placedFig.DisplayName, level, Format.CashPerSec(rate)),
				Color3.new(1, 1, 1)
			)
			if ownerUserId then
				makePrompt(
					pedestal,
					"ManageCasePrompt",
					"Manage Case",
					placedFig.DisplayName .. " (Lv." .. level .. ")",
					ownerUserId,
					{
						FloorNumber = floorNumber,
						CaseIndex = caseIndex,
					}
				)
			end
		else
			makeSurfaceText(cap, Enum.NormalId.Top, "OPEN\nLv." .. tostring(level), Color3.new(1, 1, 1))
			if ownerUserId then
				makePrompt(
					pedestal,
					"ManageCasePrompt",
					"Place Figure",
					"Display Case #" .. tostring(caseIndex),
					ownerUserId,
					{
						FloorNumber = floorNumber,
						CaseIndex = caseIndex,
					}
				)
			end
		end
	else
		local pad = makePart({
			Name = "UnbuiltPad",
			Size = Vector3.new(5.4, 0.6, 5.4),
			CFrame = slotCF * CFrame.new(0, 0.3, 0),
			Color = PALETTE.UnbuiltPad,
			Parent = slotModel,
		})
		makePart({
			Name = "Trim",
			Size = Vector3.new(5.8, 0.3, 5.8),
			CFrame = slotCF * CFrame.new(0, 0.15, 0),
			Color = PALETTE.UnbuiltTrim,
			Parent = slotModel,
		})
		local cost = GameConfig.GetDisplayCaseBuildCost(floorNumber, caseIndex)
		makeSurfaceText(pad, Enum.NormalId.Top, "BUY\n" .. Format.Cash(cost), Color3.fromRGB(54, 62, 82))
		if ownerUserId then
			makePrompt(
				pad,
				"BuyCasePrompt",
				"Build " .. Format.Cash(cost),
				"Display Case #" .. tostring(caseIndex),
				ownerUserId,
				{
					FloorNumber = floorNumber,
					CaseIndex = caseIndex,
				}
			)
		end
	end
end

function PlotService.RebuildShowroom(
	plot: PlotRecord,
	builtCases: { [string]: { [string]: boolean } },
	floorsUnlocked: number,
	placedFigures: { [string]: { [string]: string } }?,
	caseLevels: { [string]: { [string]: number } }?,
	inventory: { [string]: { FigureId: string } }?,
	elevatorUnlocked: boolean?,
	ownerUserId: number?
)
	plot.ShowroomFolder:ClearAllChildren()

	local totalFloors = math.max(1, floorsUnlocked)
	local baseOffset = CFrame.new(0, 0.5, 9)

	for floorNum = 1, totalFloors do
		local floorFolder = Instance.new("Folder")
		floorFolder.Name = "Floor_" .. tostring(floorNum)
		floorFolder.Parent = plot.ShowroomFolder

		local floorY = (floorNum - 1) * GameConfig.FloorHeight
		local floorOrigin = plot.Origin * baseOffset * CFrame.new(0, floorY, 0)

		-- Floor slab
		makePart({
			Name = "Slab",
			Size = Vector3.new(34, 0.8, 26),
			CFrame = floorOrigin * CFrame.new(0, -0.4, 2.5),
			Color = PALETTE.ShowroomFloor,
			Parent = floorFolder,
		})

		-- Back accent wall
		makePart({
			Name = "BackWall",
			Size = Vector3.new(34, GameConfig.FloorHeight - 0.8, 1),
			CFrame = floorOrigin * CFrame.new(0, (GameConfig.FloorHeight - 0.8) / 2, 15),
			Color = PALETTE.ShowroomWall,
			Parent = floorFolder,
		})

		local floorKey = tostring(floorNum)
		local floorBuilt = builtCases[floorKey] or {}
		local floorPlaced = if placedFigures then placedFigures[floorKey] or {} else {}
		local floorLevels = if caseLevels then caseLevels[floorKey] or {} else {}
		local builtCount = 0

		for caseIdx = 1, GameConfig.CasesPerFloor do
			local caseKey = tostring(caseIdx)
			local isBuilt = floorBuilt[caseKey] == true
			if isBuilt then
				builtCount += 1
			end

			local placedFig: FigureConfig.FigureDefinition? = nil
			local placedId = floorPlaced[caseKey]
			if placedId and inventory and inventory[placedId] then
				placedFig = FigureConfig.GetById(inventory[placedId].FigureId)
			end
			local level = math.max(1, floorLevels[caseKey] or 1)
			buildCaseSlot(floorFolder, floorOrigin, floorNum, caseIdx, isBuilt, placedFig, level, ownerUserId)
		end

		-- Free Ladder on left wall when multi-story (connects upward to next floor)
		if floorNum < totalFloors then
			local ladder = Instance.new("TrussPart")
			ladder.Name = "FreeLadder_" .. tostring(floorNum)
			ladder.Anchored = true
			ladder.Size = Vector3.new(2, GameConfig.FloorHeight, 2)
			ladder.CFrame = floorOrigin * CFrame.new(-15.6, GameConfig.FloorHeight / 2, -6)
			ladder.Color = Color3.fromRGB(255, 198, 64)
			ladder.Parent = floorFolder
		end

		-- Elevator door on right back corner
		local elevColor = if elevatorUnlocked then Color3.fromRGB(64, 178, 255) else Color3.fromRGB(132, 142, 162)
		local elevDoor = makePart({
			Name = "ElevatorDoor_" .. tostring(floorNum),
			Size = Vector3.new(5.2, 8.5, 1.2),
			CFrame = floorOrigin * CFrame.new(13.5, 4.25, 13.8),
			Color = elevColor,
			Parent = floorFolder,
		})
		if elevatorUnlocked then
			makeSurfaceText(
				elevDoor,
				Enum.NormalId.Front,
				"ELEVATOR\nFLOOR " .. tostring(floorNum),
				Color3.new(1, 1, 1)
			)
			if ownerUserId then
				makePrompt(elevDoor, "ElevatorPrompt", "Use Elevator", "Floor " .. tostring(floorNum), ownerUserId, {
					FloorNumber = floorNum,
				})
			end
		else
			makeSurfaceText(
				elevDoor,
				Enum.NormalId.Front,
				"ELEVATOR\nLOCKED\n" .. Format.Cash(GameConfig.ElevatorUnlockCost),
				Color3.new(1, 1, 1)
			)
			if ownerUserId then
				makePrompt(
					elevDoor,
					"ElevatorPrompt",
					"Unlock " .. Format.Cash(GameConfig.ElevatorUnlockCost),
					"Cash Elevator",
					ownerUserId,
					{
						FloorNumber = floorNum,
					}
				)
			end
		end

		-- Next floor expansion sign at back center of top floor once all 6 cases on this floor are built
		if floorNum == totalFloors and builtCount >= GameConfig.CasesPerFloor and ownerUserId then
			local nextCost = GameConfig.GetFloorCost(totalFloors)
			local floorSign = makePart({
				Name = "BuyFloorPad",
				Size = Vector3.new(8.5, 4.2, 1.2),
				CFrame = floorOrigin * CFrame.new(0, 3.2, 13.8),
				Color = Color3.fromRGB(58, 198, 112),
				Parent = floorFolder,
			})
			makeSurfaceText(
				floorSign,
				Enum.NormalId.Front,
				("BUY FLOOR %d\n%s"):format(totalFloors + 1, Format.Cash(nextCost)),
				Color3.new(1, 1, 1)
			)
			makePrompt(
				floorSign,
				"FloorPrompt",
				"Buy Floor " .. tostring(totalFloors + 1) .. " (" .. Format.Cash(nextCost) .. ")",
				"Floor Expansion",
				ownerUserId
			)
		end
	end
end

local function createPlot(parent: Folder, index: number, origin: CFrame): PlotRecord
	local model = Instance.new("Model")
	model.Name = "Plot_" .. tostring(index)
	model:SetAttribute("PlotIndex", index)
	model.Parent = parent

	-- Ground pad & border
	makePart({
		Name = "BasePad",
		Size = Vector3.new(GameConfig.PlotWidth, 0.5, GameConfig.PlotDepth),
		CFrame = origin * CFrame.new(0, 0.25, 0),
		Color = PALETTE.PlotBase,
		Parent = model,
	})

	local border = makePart({
		Name = "FrontBorder",
		Size = Vector3.new(GameConfig.PlotWidth + 1.2, 0.6, 1.2),
		CFrame = origin * CFrame.new(0, 0.25, -GameConfig.PlotDepth / 2),
		Color = PALETTE.PlotBorderUnclaimed,
		Parent = model,
	})

	-- Front sign arch (raised & positioned cleanly so it never blocks the claw camera)
	makePart({
		Name = "SignPostLeft",
		Size = Vector3.new(0.8, 16, 0.8),
		CFrame = origin * CFrame.new(-10.5, 8, -22.5),
		Color = Color3.fromRGB(255, 255, 255),
		Parent = model,
	})
	makePart({
		Name = "SignPostRight",
		Size = Vector3.new(0.8, 16, 0.8),
		CFrame = origin * CFrame.new(10.5, 8, -22.5),
		Color = Color3.fromRGB(255, 255, 255),
		Parent = model,
	})
	local signBoard = makePart({
		Name = "SignBoard",
		Size = Vector3.new(22, 3.2, 1.0),
		CFrame = origin * CFrame.new(0, 16.5, -22.5),
		Color = PALETTE.PlotBorderClaimed,
		Parent = model,
	})
	if not model:GetAttribute("OwnerUserId") then
		signBoard.Color = PALETTE.PlotBorderUnclaimed
	end
	local signLabel = makeSurfaceText(signBoard, Enum.NormalId.Front, "OPEN PLOT " .. index, Color3.new(1, 1, 1))
	makeSurfaceText(signBoard, Enum.NormalId.Back, "PLOT " .. index, Color3.new(1, 1, 1))

	local machinePad = makePart({
		Name = "MachinePad",
		Size = Vector3.new(14, 0.3, 11),
		CFrame = origin * CFrame.new(0, 0.6, -13),
		Color = Color3.fromRGB(228, 236, 250),
		Parent = model,
	})

	-- Stylized Plot ATM Kiosk (passive income bank account withdrawal)
	local atmModel = Instance.new("Model")
	atmModel.Name = "PlotATM"
	atmModel.Parent = model

	local atmCF = origin * CFrame.new(-13.5, 0.5, -13)
	local atmBody = makePart({
		Name = "Body",
		Size = Vector3.new(4.2, 7.6, 3.0),
		CFrame = atmCF * CFrame.new(0, 3.8, 0),
		Color = Color3.fromRGB(58, 198, 112),
		Parent = atmModel,
	})
	makePart({
		Name = "TrimTop",
		Size = Vector3.new(4.6, 1.0, 3.4),
		CFrame = atmCF * CFrame.new(0, 7.9, 0),
		Color = Color3.fromRGB(36, 46, 68),
		Parent = atmModel,
	})
	local atmScreen = makePart({
		Name = "Screen",
		Size = Vector3.new(3.4, 2.8, 0.3),
		CFrame = atmCF * CFrame.new(0, 5.1, -1.48),
		Color = Color3.fromRGB(28, 42, 62),
		Parent = atmModel,
	})
	local atmScreenLabel =
		makeSurfaceText(atmScreen, Enum.NormalId.Front, "ATM BANK\n$0", Color3.fromRGB(118, 255, 168))
	makeSurfaceText(atmBody, Enum.NormalId.Back, "ATM", Color3.new(1, 1, 1))
	local atmPrompt = makePrompt(atmBody, "AtmPrompt", "Withdraw Cash", "Plot ATM", nil)

	local clawFolder = Instance.new("Folder")
	clawFolder.Name = "ClawMachine"
	clawFolder.Parent = model

	local showroomFolder = Instance.new("Folder")
	showroomFolder.Name = "Showroom"
	showroomFolder.Parent = model

	local record: PlotRecord = {
		Index = index,
		Owner = nil,
		Model = model,
		Origin = origin,
		SignLabel = signLabel,
		AtmScreenLabel = atmScreenLabel,
		AtmPrompt = atmPrompt,
		ClawFolder = clawFolder,
		ShowroomFolder = showroomFolder,
		MachinePad = machinePad,
	}

	-- Populate default preview visuals so the plaza looks alive immediately
	buildClawCabinetShell(
		clawFolder,
		origin,
		MachineConfig.StarterMachine.PoolId,
		MachineConfig.StarterMachine.SubRosterId,
		MachineConfig.StarterMachine.TierId
	)
	PlotService.RebuildShowroom(record, { ["1"] = { ["1"] = true } }, 1)

	border:SetAttribute("Role", "PlotBorder")
	return record
end

function PlotService.UpdateAtmDisplay(plot: PlotRecord, bankCash: number)
	plot.AtmScreenLabel.Text = "ATM BANK\n" .. Format.Cash(math.floor(bankCash))
	plot.AtmPrompt.ActionText = if bankCash >= 1
		then "Withdraw " .. Format.Cash(math.floor(bankCash))
		else "ATM (Empty)"
end

function PlotService.UpdateMachineShell(
	plot: PlotRecord,
	poolId: MachineConfig.PoolId,
	subRosterId: string?,
	tierId: MachineConfig.TierId
)
	buildClawCabinetShell(plot.ClawFolder, plot.Origin, poolId, subRosterId, tierId)
end

function PlotService.GetPlayerPlot(player: Player): PlotRecord?
	return PlayerPlotMap[player]
end

function PlotService.GetSpawnCFrame(plot: PlotRecord): CFrame
	return plot.Origin * CFrame.new(0, 4, -20.5)
end

function PlotService.AssignPlot(
	player: Player,
	data: {
		BuiltCases: { [string]: { [string]: boolean } },
		FloorsUnlocked: number,
		PlacedFigures: { [string]: { [string]: string } }?,
		CaseLevels: { [string]: { [string]: number } }?,
		Inventory: { [string]: { FigureId: string } }?,
		ElevatorUnlocked: boolean?,
		BankCash: number?,
		CurrentMachine: { PoolId: MachineConfig.PoolId, SubRosterId: string?, TierId: MachineConfig.TierId },
	}
): PlotRecord?
	local existing = PlayerPlotMap[player]
	if existing then
		return existing
	end

	for _, plot in Plots do
		if plot.Owner == nil then
			plot.Owner = player
			PlayerPlotMap[player] = plot
			plot.Model:SetAttribute("OwnerUserId", player.UserId)
			plot.SignLabel.Text = player.DisplayName .. "'s Arcade"
			plot.AtmPrompt:SetAttribute("OwnerUserId", player.UserId)
			PlotService.UpdateAtmDisplay(plot, data.BankCash or 0)

			local signBoard = plot.Model:FindFirstChild("SignBoard")
			if signBoard and signBoard:IsA("BasePart") then
				signBoard.Color = PALETTE.PlotBorderClaimed
			end
			local border = plot.Model:FindFirstChild("FrontBorder")
			if border and border:IsA("BasePart") then
				border.Color = PALETTE.PlotBorderClaimed
			end

			PlotService.UpdateMachineShell(
				plot,
				data.CurrentMachine.PoolId,
				data.CurrentMachine.SubRosterId,
				data.CurrentMachine.TierId
			)
			PlotService.RebuildShowroom(
				plot,
				data.BuiltCases,
				data.FloorsUnlocked,
				data.PlacedFigures,
				data.CaseLevels,
				data.Inventory,
				data.ElevatorUnlocked,
				player.UserId
			)

			-- Move player's character onto their front walkway if already spawned
			local char = player.Character
			if char then
				char:PivotTo(PlotService.GetSpawnCFrame(plot))
			end
			return plot
		end
	end

	warn("[PlotService] No available plot for", player.Name)
	return nil
end

function PlotService.ReleasePlot(player: Player)
	local plot = PlayerPlotMap[player]
	if not plot then
		return
	end
	PlayerPlotMap[player] = nil
	plot.Owner = nil
	plot.Model:SetAttribute("OwnerUserId", nil)
	plot.SignLabel.Text = "OPEN PLOT " .. plot.Index
	plot.AtmPrompt:SetAttribute("OwnerUserId", nil)
	PlotService.UpdateAtmDisplay(plot, 0)

	local signBoard = plot.Model:FindFirstChild("SignBoard")
	if signBoard and signBoard:IsA("BasePart") then
		signBoard.Color = PALETTE.PlotBorderUnclaimed
	end
	local border = plot.Model:FindFirstChild("FrontBorder")
	if border and border:IsA("BasePart") then
		border.Color = PALETTE.PlotBorderUnclaimed
	end

	buildClawCabinetShell(
		plot.ClawFolder,
		plot.Origin,
		MachineConfig.StarterMachine.PoolId,
		MachineConfig.StarterMachine.SubRosterId,
		MachineConfig.StarterMachine.TierId
	)
	PlotService.RebuildShowroom(plot, { ["1"] = { ["1"] = true } }, 1)
end

function PlotService.Start()
	if Started then
		return
	end
	Started = true

	applyCartoonLighting()
	buildPlaza()

	local existingPlots = Workspace:FindFirstChild("Plots")
	if existingPlots then
		existingPlots:Destroy()
	end
	local plotsFolder = Instance.new("Folder")
	plotsFolder.Name = "Plots"
	plotsFolder.Parent = Workspace
	PlotsFolder = plotsFolder

	-- Arrange 8 plots in 2 symmetric rows of 4 facing the central walkway
	local halfSpan = (GameConfig.PlotsPerRow - 1) * GameConfig.PlotSpacingX / 2
	local plotIndex = 1
	for row = 0, 1 do
		local z = if row == 0 then -GameConfig.PlotSpacingZ / 2 else GameConfig.PlotSpacingZ / 2
		local facingAngle = if row == 0 then math.rad(180) else 0
		for col = 0, GameConfig.PlotsPerRow - 1 do
			if plotIndex > GameConfig.MaxPlots then
				break
			end
			local x = (col * GameConfig.PlotSpacingX) - halfSpan
			local origin = CFrame.new(x, 0, z) * CFrame.Angles(0, facingAngle, 0)
			table.insert(Plots, createPlot(plotsFolder, plotIndex, origin))
			plotIndex += 1
		end
	end

	-- Respawn players onto their assigned plot
	Players.PlayerAdded:Connect(function(player: Player)
		player.CharacterAdded:Connect(function(char: Model)
			local plot = PlayerPlotMap[player]
			if plot then
				task.defer(function()
					if char.Parent then
						char:PivotTo(PlotService.GetSpawnCFrame(plot))
					end
				end)
			end
		end)
	end)
end

function PlotService.GetPlazaFolder(): Folder?
	return PlazaFolder
end

function PlotService.GetPlotsFolder(): Folder?
	return PlotsFolder
end

return PlotService

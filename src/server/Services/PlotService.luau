--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local FigureConfig = Shared.FigureConfig
local Format = Shared.Format
local GameConfig = Shared.GameConfig
local MachineConfig = Shared.MachineConfig

local World = script.Parent.Parent:WaitForChild("World")
local ArtKit = require(World:WaitForChild("ArtKit"))
local BuildKit = require(World:WaitForChild("BuildKit"))
local Plaza = require(World:WaitForChild("Plaza"))

export type PlotRecord = {
	Index: number,
	Owner: Player?,
	Model: Model,
	Origin: CFrame,
	Color: Color3,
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

	-- Blender art (art/blender/cabinet.py): body = pool colour, frame = tier primary, marquee = tier accent
	ArtKit.Place("Cab_Body", clawFolder, baseCF, { Color = accent })
	ArtKit.Place("Cab_Frame", clawFolder, baseCF, { Color = tier.PrimaryColor })
	ArtKit.Place("Cab_Marquee", clawFolder, baseCF, { Color = tier.AccentColor })
	ArtKit.Place("Cab_Details", clawFolder, baseCF)

	-- Invisible colliders; ControlDeck also hosts the ClawPrompt (ClawService)
	makePart({
		Name = "CabinetBase",
		Size = Vector3.new(12, 4.2, 9),
		CFrame = baseCF * CFrame.new(0, 2.1, 0),
		Color = accent,
		Transparency = 1,
		Parent = clawFolder,
	})
	makePart({
		Name = "ControlDeck",
		Size = Vector3.new(12, 1.2, 2.5),
		CFrame = baseCF * CFrame.new(0, 3.6, -5.2),
		Color = accent,
		Transparency = 1,
		Parent = clawFolder,
	})

	-- Glass stays a Part so it can be real see-through glass
	local glass = Color3.fromRGB(214, 244, 255)
	for _, g in
		{
			{ "GlassFront", Vector3.new(10.8, 7.6, 0.2), Vector3.new(0, 8.0, -4.1) },
			{ "GlassBack", Vector3.new(10.8, 7.6, 0.2), Vector3.new(0, 8.0, 4.1) },
			{ "GlassLeft", Vector3.new(0.2, 7.6, 7.8), Vector3.new(-5.6, 8.0, 0) },
			{ "GlassRight", Vector3.new(0.2, 7.6, 7.8), Vector3.new(5.6, 8.0, 0) },
		}
	do
		local pane = makePart({
			Name = g[1],
			Size = g[2],
			CFrame = baseCF * CFrame.new(g[3]),
			Color = glass,
			Material = Enum.Material.Glass,
			Transparency = 0.8,
			CanCollide = false,
			Parent = clawFolder,
		})
		pane.CastShadow = false
	end

	-- Marquee sign sits in the recess modelled into Cab_Details
	local sign = makePart({
		Name = "MarqueeSign",
		Size = Vector3.new(9.6, 1.7, 0.1),
		CFrame = baseCF * CFrame.new(0, 13, -4.86),
		Color = BuildKit.Palette.Ink,
		CanCollide = false,
		Parent = clawFolder,
	})
	BuildKit.surfaceText(
		sign,
		Enum.NormalId.Front,
		MachineConfig.GetMachineDisplayName(poolId, subRosterId, tierId):upper(),
		{ Color = tier.AccentColor, PixelsPerStud = 40 }
	)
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
	return Color3.fromRGB(82, 188, 255)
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

	-- Finished chibi art stands on the case trim; stand tinted by rarity, outfit by the figure accent
	local art = Shared.ArtConfig.Figures[fig.Id]
	if art and ArtKit.Has("Fig_Chibi") then
		local figCF = slotCF * CFrame.new(0, 3.4, 0)
		ArtKit.Place("Fig_Stand", figModel, figCF, { Color = rarity.Color })
		local body = ArtKit.Place("Fig_Chibi", figModel, figCF)
		ArtKit.Place("Fig_ChibiOutfit", figModel, figCF, { Color = fig.AccentColor })
		ArtKit.Place("Fig_ChibiHair", figModel, figCF, { Color = art.Hair })
		local glow = Instance.new("PointLight")
		glow.Color = rarity.Color
		glow.Brightness = math.min(2.2, 0.6 + (rarity.Order * 0.2) + (level * 0.08))
		glow.Range = 8
		glow.Parent = body
		return
	end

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

-- Floating label for cases and pads: readable from the walkway, unlike text on a horizontal top face
local function billboard(adornee: BasePart, text: string, offsetY: number, color: Color3?): TextLabel
	local gui = Instance.new("BillboardGui")
	gui.Name = "LabelGui"
	gui.Size = UDim2.fromScale(6, 1.6)
	gui.StudsOffset = Vector3.new(0, offsetY, 0)
	gui.MaxDistance = 60
	gui.LightInfluence = 0
	gui.Adornee = adornee
	gui.Parent = adornee
	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = color or Color3.new(1, 1, 1)
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Color = BuildKit.Palette.Ink
	stroke.Thickness = 2.5
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Parent = label
	return label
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
	-- Cases 1-3 left column, 4-6 right, 7-9 (Expand Base upgrades) down the middle
	local col = if caseIndex <= 3 then -1 elseif caseIndex <= 6 then 1 else 0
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

	local caseAttrs = { FloorNumber = floorNumber, CaseIndex = caseIndex }

	if isBuilt then
		ArtKit.Place("Case_Base", slotModel, slotCF)
		ArtKit.Place("Case_Trim", slotModel, slotCF, { Color = getCaseTrimColor(level) })
		local glass = ArtKit.Place("Case_Glass", slotModel, slotCF, { Material = Enum.Material.Glass, Shadow = false })
		if glass then
			glass.Transparency = 0.75
		end
		-- Invisible collider that also hosts the prompt and the label
		local pedestal = makePart({
			Name = "Pedestal",
			Size = Vector3.new(5.2, 9.6, 5.2),
			CFrame = slotCF * CFrame.new(0, 4.8, 0),
			Color = Color3.new(1, 1, 1),
			Transparency = 1,
			Parent = slotModel,
		})

		if placedFig then
			buildFigurePreview(slotModel, slotCF, placedFig, level)
			local rate = math.floor(placedFig.BaseIncomePerSec * GameConfig.GetCaseLevelIncomeMultiplier(level) + 0.5)
			billboard(
				pedestal,
				("%s\nLv.%d • %s"):format(placedFig.DisplayName, level, Format.CashPerSec(rate)),
				6.2,
				FigureConfig.Rarities[placedFig.Rarity].Color
			)
			if ownerUserId then
				makePrompt(
					pedestal,
					"ManageCasePrompt",
					"Manage Case",
					placedFig.DisplayName .. " (Lv." .. level .. ")",
					ownerUserId,
					caseAttrs
				)
			end
		else
			billboard(pedestal, "EMPTY\nLv." .. tostring(level), 6.2)
			if ownerUserId then
				makePrompt(
					pedestal,
					"ManageCasePrompt",
					"Place Figure",
					"Display Case #" .. caseIndex,
					ownerUserId,
					caseAttrs
				)
			end
		end
	else
		ArtKit.Place("Case_Pad", slotModel, slotCF)
		local pad = makePart({
			Name = "UnbuiltPad",
			Size = Vector3.new(5.4, 0.6, 5.4),
			CFrame = slotCF * CFrame.new(0, 0.3, 0),
			Color = Color3.new(1, 1, 1),
			Transparency = 1,
			Parent = slotModel,
		})
		local cost = GameConfig.GetDisplayCaseBuildCost(floorNumber, caseIndex)
		billboard(pad, "BUILD\n" .. Format.Cash(cost), 2.6, BuildKit.Palette.Gold)
		if ownerUserId then
			makePrompt(
				pad,
				"BuyCasePrompt",
				"Build " .. Format.Cash(cost),
				"Display Case #" .. tostring(caseIndex),
				ownerUserId,
				caseAttrs
			)
		end
	end
end

local WALL_H = 15.2 -- matches art/blender/plot.py H

-- Invisible box colliders for one showroom floor (the floor mesh itself never collides)
local function floorColliders(folder: Folder, floorOrigin: CFrame, withHatch: boolean)
	local function box(name: string, size: Vector3, pos: Vector3)
		makePart({
			Name = name,
			Size = size,
			CFrame = floorOrigin * CFrame.new(pos),
			Color = Color3.new(1, 1, 1),
			Transparency = 1,
			Parent = folder,
		})
	end
	if withHatch then
		-- Leave a 3x3 hole over the ladder below (ladder at x -15.7, z -6)
		box("Slab", Vector3.new(31, 0.8, 26), Vector3.new(1.5, -0.4, 2.5))
		box("SlabHatchFront", Vector3.new(3, 0.8, 3.0), Vector3.new(-15.5, -0.4, -9))
		box("SlabHatchBack", Vector3.new(3, 0.8, 20), Vector3.new(-15.5, -0.4, 5.5))
		local hatch = makePart({
			Name = "LadderHatch",
			Size = Vector3.new(2.8, 0.06, 2.8),
			CFrame = floorOrigin * CFrame.new(-15.5, 0.04, -6),
			Color = BuildKit.Palette.Ink,
			CanCollide = false,
			Parent = folder,
		})
		hatch.CastShadow = false
	else
		box("Slab", Vector3.new(34, 0.8, 26), Vector3.new(0, -0.4, 2.5))
	end
	box("BackWall", Vector3.new(34, WALL_H, 1), Vector3.new(0, WALL_H / 2, 15))
	box("WallLeft", Vector3.new(1, WALL_H, 26), Vector3.new(-16.5, WALL_H / 2, 2.5))
	box("WallRight", Vector3.new(1, WALL_H, 26), Vector3.new(16.5, WALL_H / 2, 2.5))
end

function PlotService.RebuildShowroom(
	plot: PlotRecord,
	builtCases: { [string]: { [string]: boolean } },
	floorsUnlocked: number,
	placedFigures: { [string]: { [string]: string } }?,
	caseLevels: { [string]: { [string]: number } }?,
	inventory: { [string]: { FigureId: string } }?,
	elevatorUnlocked: boolean?,
	ownerUserId: number?,
	casesPerFloor: number?
)
	plot.ShowroomFolder:ClearAllChildren()
	local caseCount = casesPerFloor or GameConfig.CasesPerFloor

	local totalFloors = math.max(1, floorsUnlocked)
	local baseOffset = CFrame.new(0, 0.5, 9)

	for floorNum = 1, totalFloors do
		local floorFolder = Instance.new("Folder")
		floorFolder.Name = "Floor_" .. tostring(floorNum)
		floorFolder.Parent = plot.ShowroomFolder

		local floorY = (floorNum - 1) * GameConfig.FloorHeight
		local floorOrigin = plot.Origin * baseOffset * CFrame.new(0, floorY, 0)

		ArtKit.Place("Show_Floor", floorFolder, floorOrigin)
		ArtKit.Place("Show_Accent", floorFolder, floorOrigin, { Color = plot.Color })
		floorColliders(floorFolder, floorOrigin, floorNum > 1)

		local floorKey = tostring(floorNum)
		local floorBuilt = builtCases[floorKey] or {}
		local floorPlaced = if placedFigures then placedFigures[floorKey] or {} else {}
		local floorLevels = if caseLevels then caseLevels[floorKey] or {} else {}
		local builtCount = 0

		for caseIdx = 1, caseCount do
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

		-- Free ladder up the left wall into the hatch of the floor above
		if floorNum < totalFloors then
			local ladderCF = floorOrigin * CFrame.new(-15.7, 0, -6) * CFrame.Angles(0, math.rad(90), 0)
			ArtKit.Place("Ladder", floorFolder, ladderCF)
			local truss = Instance.new("TrussPart")
			truss.Name = "FreeLadder_" .. tostring(floorNum)
			truss.Anchored = true
			truss.Size = Vector3.new(2, GameConfig.FloorHeight, 2)
			truss.CFrame = floorOrigin * CFrame.new(-15, GameConfig.FloorHeight / 2, -6)
			truss.Transparency = 1
			truss.Parent = floorFolder
		end

		-- Elevator in the right back corner: mesh door, invisible prompt host, sign above
		local elevCF = floorOrigin * CFrame.new(13.5, 0, 13.8)
		ArtKit.Place("Elev_Door", floorFolder, elevCF)
		local elevDoor = makePart({
			Name = "ElevatorDoor_" .. tostring(floorNum),
			Size = Vector3.new(5.2, 8.5, 1.2),
			CFrame = elevCF * CFrame.new(0, 4.25, 0),
			Color = Color3.new(1, 1, 1),
			Transparency = 1,
			Parent = floorFolder,
		})
		local elevSign = makePart({
			Name = "ElevatorSign",
			Size = Vector3.new(5.6, 1.8, 0.1),
			CFrame = elevCF * CFrame.new(0, 10.2, -0.3),
			Color = BuildKit.Palette.Ink,
			CanCollide = false,
			Parent = floorFolder,
		})
		if elevatorUnlocked then
			BuildKit.surfaceText(
				elevSign,
				Enum.NormalId.Front,
				"ELEVATOR • " .. floorNum,
				{ Color = BuildKit.Palette.Gold }
			)
			if ownerUserId then
				makePrompt(elevDoor, "ElevatorPrompt", "Use Elevator", "Floor " .. floorNum, ownerUserId, {
					FloorNumber = floorNum,
				})
			end
		else
			BuildKit.surfaceText(
				elevSign,
				Enum.NormalId.Front,
				"LOCKED " .. Format.Cash(GameConfig.ElevatorUnlockCost),
				{ Color = Color3.fromRGB(176, 169, 221) }
			)
			if ownerUserId then
				makePrompt(
					elevDoor,
					"ElevatorPrompt",
					"Unlock " .. Format.Cash(GameConfig.ElevatorUnlockCost),
					"Cash Elevator",
					ownerUserId,
					{ FloorNumber = floorNum }
				)
			end
		end

		-- Next floor expansion sign on the back wall once all 6 cases on the top floor are built
		if floorNum == totalFloors and builtCount >= caseCount and ownerUserId then
			local nextCost = GameConfig.GetFloorCost(totalFloors)
			local floorSign = makePart({
				Name = "BuyFloorPad",
				Size = Vector3.new(8.5, 4.2, 0.6),
				CFrame = floorOrigin * CFrame.new(0, 3.2, 14.2),
				Color = Color3.fromRGB(37, 199, 115),
				Parent = floorFolder,
			})
			BuildKit.surfaceText(
				floorSign,
				Enum.NormalId.Front,
				("BUY FLOOR %d\n%s"):format(totalFloors + 1, Format.Cash(nextCost))
			)
			makePrompt(
				floorSign,
				"FloorPrompt",
				"Buy Floor " .. tostring(totalFloors + 1) .. " (" .. Format.Cash(nextCost) .. ")",
				"Floor Expansion",
				ownerUserId
			)
		end

		-- Roof and name billboard sit on the top floor; the SignBoard part moves up with it
		if floorNum == totalFloors then
			ArtKit.Place("Show_Roof", floorFolder, floorOrigin)
			ArtKit.Place("Show_RoofTint", floorFolder, floorOrigin, { Color = plot.Color })
			local signBoard = plot.Model:FindFirstChild("SignBoard")
			if signBoard and signBoard:IsA("BasePart") then
				signBoard.CFrame = floorOrigin * CFrame.new(0, WALL_H + 7, -7.5)
			end
		end
	end
end

local function createPlot(parent: Folder, index: number, origin: CFrame): PlotRecord
	local model = Instance.new("Model")
	model.Name = "Plot_" .. tostring(index)
	model:SetAttribute("PlotIndex", index)
	local plotColor = BuildKit.PlotColors[(index - 1) % #BuildKit.PlotColors + 1]
	-- Saved on the model so the server can adopt the placed plot at runtime (see adoptPlot)
	model:SetAttribute("Origin", origin)
	model:SetAttribute("PlotColor", plotColor)
	model.Parent = parent

	-- Lot art: paving + machine pad, curb in the plot colour
	ArtKit.Place("Plot_Lot", model, origin)
	ArtKit.Place("Plot_LotTrim", model, origin, { Color = plotColor })

	-- BasePad is the walkable collider; ClawController and ConstructionFx derive the plot frame from it
	makePart({
		Name = "BasePad",
		Size = Vector3.new(GameConfig.PlotWidth, 0.5, GameConfig.PlotDepth),
		CFrame = origin * CFrame.new(0, 0.25, 0),
		Color = Color3.new(1, 1, 1),
		Transparency = 1,
		Parent = model,
	})

	-- Owner name: sits in the roof billboard frame (RebuildShowroom moves it to the top floor)
	local signBoard = makePart({
		Name = "SignBoard",
		Size = Vector3.new(21.6, 4.8, 0.1),
		CFrame = origin * CFrame.new(0, 23, 1.5),
		Color = BuildKit.Palette.Ink,
		CanCollide = false,
		Parent = model,
	})
	local signLabel = BuildKit.surfaceText(signBoard, Enum.NormalId.Front, "OPEN PLOT " .. index, {
		Color = plotColor,
		PixelsPerStud = 24,
		StrokeThickness = 4,
	})

	local machinePad = makePart({
		Name = "MachinePad",
		Size = Vector3.new(14, 0.3, 11),
		CFrame = origin * CFrame.new(0, 0.65, -13),
		Color = Color3.new(1, 1, 1),
		Transparency = 1,
		Parent = model,
	})

	-- Plot ATM kiosk (passive income bank withdrawal)
	local atmModel = Instance.new("Model")
	atmModel.Name = "PlotATM"
	atmModel.Parent = model

	local atmCF = origin * CFrame.new(-13.5, 0.5, -13)
	ArtKit.Place("Atm_Body", atmModel, atmCF)
	local atmBody = makePart({
		Name = "Body",
		Size = Vector3.new(4.2, 7.6, 3.0),
		CFrame = atmCF * CFrame.new(0, 3.8, 0),
		Color = Color3.new(1, 1, 1),
		Transparency = 1,
		Parent = atmModel,
	})
	local atmScreen = makePart({
		Name = "Screen",
		Size = Vector3.new(3.3, 2.6, 0.1),
		CFrame = atmCF * CFrame.new(0, 5.1, -1.7),
		Color = BuildKit.Palette.Ink,
		CanCollide = false,
		Parent = atmModel,
	})
	local atmScreenLabel = BuildKit.surfaceText(atmScreen, Enum.NormalId.Front, "ATM BANK\n$0", {
		Color = Color3.fromRGB(123, 245, 166),
		StrokeThickness = 2,
	})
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
		Color = plotColor,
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

	return record
end

-- Builds a record from a plot saved in the place (made by BuildMap), finding its parts by name
local function adoptPlot(model: Model): PlotRecord?
	local index = model:GetAttribute("PlotIndex")
	local origin = model:GetAttribute("Origin")
	local color = model:GetAttribute("PlotColor")
	local sign = model:FindFirstChild("SignBoard")
	local atm = model:FindFirstChild("PlotATM")
	local signLabel = sign and sign:FindFirstChild("Label", true)
	local screen = atm and atm:FindFirstChild("Screen")
	local screenLabel = screen and screen:FindFirstChild("Label", true)
	local body = atm and atm:FindFirstChild("Body")
	local prompt = body and body:FindFirstChild("AtmPrompt")
	local claw = model:FindFirstChild("ClawMachine")
	local showroom = model:FindFirstChild("Showroom")
	local pad = model:FindFirstChild("MachinePad")
	if
		type(index) ~= "number"
		or typeof(origin) ~= "CFrame"
		or typeof(color) ~= "Color3"
		or not (signLabel and signLabel:IsA("TextLabel"))
		or not (screenLabel and screenLabel:IsA("TextLabel"))
		or not (prompt and prompt:IsA("ProximityPrompt"))
		or not (claw and claw:IsA("Folder"))
		or not (showroom and showroom:IsA("Folder"))
		or not (pad and pad:IsA("BasePart"))
	then
		warn("[PlotService] " .. model:GetFullName() .. " is missing parts; rebuild the map (see BuildMap)")
		return nil
	end
	return {
		Index = index,
		Owner = nil,
		Model = model,
		Origin = origin,
		Color = color,
		SignLabel = signLabel,
		AtmScreenLabel = screenLabel,
		AtmPrompt = prompt,
		ClawFolder = claw,
		ShowroomFolder = showroom,
		MachinePad = pad,
	}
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
		Upgrades: { [string]: number }?,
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
			-- My Figures (view / sell) sits on the ATM too; added at runtime so the saved map needs no rebuild
			local atmBody = plot.AtmPrompt.Parent :: BasePart
			local figuresPrompt = atmBody:FindFirstChild("FiguresPrompt") :: ProximityPrompt?
			if not figuresPrompt then
				local prompt = makePrompt(atmBody, "FiguresPrompt", "My Figures", "View & Sell", nil)
				prompt.KeyboardKeyCode = Enum.KeyCode.F
				prompt.GamepadKeyCode = Enum.KeyCode.ButtonY
				figuresPrompt = prompt
			end
			(figuresPrompt :: ProximityPrompt):SetAttribute("OwnerUserId", player.UserId)
			PlotService.UpdateAtmDisplay(plot, data.BankCash or 0)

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
				player.UserId,
				GameConfig.GetCasesPerFloor(data)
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
	local figuresPrompt = (plot.AtmPrompt.Parent :: Instance):FindFirstChild("FiguresPrompt")
	if figuresPrompt then
		figuresPrompt:SetAttribute("OwnerUserId", nil)
	end
	PlotService.UpdateAtmDisplay(plot, 0)

	buildClawCabinetShell(
		plot.ClawFolder,
		plot.Origin,
		MachineConfig.StarterMachine.PoolId,
		MachineConfig.StarterMachine.SubRosterId,
		MachineConfig.StarterMachine.TierId
	)
	PlotService.RebuildShowroom(plot, { ["1"] = { ["1"] = true } }, 1)
end

-- EDIT-TIME ONLY. Builds the static map (plaza + 8 plot lots with their default preview) into Workspace,
-- replacing any existing one. The map is saved in the place; the server never builds it. To rebuild after
-- changing the art or layout, run in Studio's command bar (Edit mode), then save the place:
--   local S = game.ServerScriptService.Server.Services
--   require(S.Parent.World.ArtKit).Load(); require(S.PlotService).BuildMap()
--   game.ReplicatedStorage.ArtKit:Destroy()
function PlotService.BuildMap()
	Plaza.Build(GameConfig.GameName, GameConfig.PlotSpacingX, GameConfig.PlotsPerRow, GameConfig.PlotSpacingZ / 2)

	local existingPlots = Workspace:FindFirstChild("Plots")
	if existingPlots then
		existingPlots:Destroy()
	end
	local plotsFolder = Instance.new("Folder")
	plotsFolder.Name = "Plots"

	-- 8 plots in 2 symmetric rows of 4 facing the central walkway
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
			createPlot(plotsFolder, plotIndex, CFrame.new(x, 0, z) * CFrame.Angles(0, facingAngle, 0))
			plotIndex += 1
		end
	end
	plotsFolder.Parent = Workspace
end

-- Runtime: adopts the map saved in the place (Workspace.Plaza and Workspace.Plots)
function PlotService.Start()
	if Started then
		return
	end
	Started = true

	local plaza = Workspace:FindFirstChild("Plaza")
	PlazaFolder = if plaza and plaza:IsA("Folder") then plaza else nil
	local plotsFolder = Workspace:FindFirstChild("Plots")
	if not PlazaFolder or not (plotsFolder and plotsFolder:IsA("Folder")) then
		warn("[PlotService] The map is missing from Workspace (Plaza / Plots). Rebuild it with PlotService.BuildMap.")
	end
	if plotsFolder and plotsFolder:IsA("Folder") then
		PlotsFolder = plotsFolder
		for _, model in plotsFolder:GetChildren() do
			local record = if model:IsA("Model") then adoptPlot(model) else nil
			if record then
				table.insert(Plots, record)
			end
		end
		table.sort(Plots, function(a, b)
			return a.Index < b.Index
		end)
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

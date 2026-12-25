--!strict
-- Player plots. The look comes from the template built by hand in Studio (Workspace.testplaza): BuildMap copies it
-- 8 times into Workspace.Plots at edit time, and this service finds its parts BY NAME (every part ending in
-- _screen, _button, _spawn or _door has a job) and fills them from the owner's data in PlotService.Sync.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local Workspace = game:GetService("Workspace")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local FigureConfig = Shared.FigureConfig
local Format = Shared.Format
local GameConfig = Shared.GameConfig
local MachineConfig = Shared.MachineConfig
local ArtConfig = Shared.ArtConfig

local DataService = require(script.Parent:WaitForChild("DataService"))
local World = script.Parent.Parent:WaitForChild("World")
local ArtKit = require(World:WaitForChild("ArtKit"))
local BuildKit = require(World:WaitForChild("BuildKit"))
local Plaza = require(World:WaitForChild("Plaza"))

type Pad = {
	SlotCF: CFrame, -- top centre of the pad, -Z facing its button
	Label: TextLabel,
	Prompt: ProximityPrompt,
	Content: Model?,
	Key: string?, -- what Content shows; nil = never filled
}

type Floor = {
	Model: Model?, -- nil for floor 1, which is part of the plot itself
	Pads: { Pad },
}

type Labels = {
	Owner: TextLabel,
	OwnerStats: TextLabel,
	OwnerIcon: ImageLabel,
	MachineName: TextLabel,
	MachineInfo: TextLabel,
	MachineMiddle: TextLabel,
	MachineOdds: TextLabel,
	Atm: TextLabel,
	RosterUpgrade: TextLabel,
	Recover: TextLabel,
	Holo: TextLabel,
}

type Prompts = {
	Atm: ProximityPrompt,
	RosterUpgrade: ProximityPrompt,
	Recover: ProximityPrompt,
	Build: ProximityPrompt,
}

export type PlotRecord = {
	Index: number,
	Owner: Player?,
	Model: Model,
	Origin: CFrame, -- ground level, plot centre, -Z facing the street
	MachineCF: CFrame, -- machine base on the machine_spawn pad, -Z facing the player
	HoloSpawn: BasePart,
	HoloKey: string?,
	ClawFolder: Folder,
	HoloFolder: Folder,
	ShowroomFolder: Folder,
	Floors: { Floor },
	Labels: Labels,
	Prompts: Prompts,
}

local PlotService = {}

local TEMPLATE_NAME = "testplaza"
local CASE_SCALE = 1.35 -- the case art is smaller than the template's 14 x 16 pads
local HOLO_SCALE = 0.36
local HOLO_ALPHA = 0.4

local Plots: { PlotRecord } = {}
local PlayerPlotMap: { [Player]: PlotRecord } = {}
local FloorTemplate: Model? = nil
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

-- The cabinet on the machine_spawn pad; also shrunk into the hologram preview
local function buildClawCabinetShell(
	container: Instance,
	baseCF: CFrame,
	poolId: MachineConfig.PoolId,
	subRosterId: string?,
	tierId: MachineConfig.TierId
)
	container:ClearAllChildren()

	local tier = MachineConfig.Tiers[tierId] or MachineConfig.Tiers.Normal
	local accent = MachineConfig.GetAccentColor(poolId, subRosterId)

	local art = ArtConfig.GetRosterArt(subRosterId)
	local themed = art ~= nil and ArtKit.Has(art.Cabinet[1])
	local extraH = if art and themed and art.ExtraHeight then art.ExtraHeight else 0
	container:SetAttribute("ClawHeightOffset", extraH)
	if art and themed then
		-- Themed cabinet (e.g. art/blender/onepiece.py): painted wood, iron tinted by tier
		for _, name in art.Cabinet do
			ArtKit.Place(name, container, baseCF)
		end
		ArtKit.Place(art.Iron, container, baseCF, {
			Color = if tier.Id == "Normal" then art.IronColor else tier.PrimaryColor,
		})
		ArtKit.Place(art.ChuteBox, container, baseCF, { Transparency = 0.8, Shadow = false })
		if art.Joystick and art.JoystickLocalPos then
			local joyCF = baseCF * CFrame.new(art.JoystickLocalPos)
			local joy = ArtKit.Place(art.Joystick, container, joyCF, { Name = "Joystick" })
			if joy then
				joy:SetAttribute("BaseCF", joyCF)
			end
		end
		if art.DropButton and art.DropButtonLocalPos then
			local btnCF = baseCF * CFrame.new(art.DropButtonLocalPos)
			local btn = ArtKit.Place(art.DropButton, container, btnCF, { Name = "DropButton", Scale = 0.96 })
			if btn then
				btn:SetAttribute("BaseCF", btnCF)
			end
		end
		-- Warm light under the modelled ceiling lamp
		local lamp = makePart({
			Name = "LampLight",
			Size = Vector3.new(1, 0.1, 1),
			CFrame = baseCF * CFrame.new(0, 11.7 + extraH, 0),
			Color = Color3.new(1, 1, 1),
			Transparency = 1,
			CanCollide = false,
			Parent = container,
		})
		local light = Instance.new("SpotLight")
		light.Face = Enum.NormalId.Bottom
		light.Angle = 120
		light.Range = 11
		light.Brightness = 1.2
		light.Color = Color3.fromRGB(255, 226, 170)
		light.Parent = lamp
	else
		-- Blender art (art/blender/cabinet.py): body = pool colour, frame = tier primary, marquee = tier accent
		ArtKit.Place("Cab_Body", container, baseCF, { Color = accent })
		ArtKit.Place("Cab_Frame", container, baseCF, { Color = tier.PrimaryColor })
		ArtKit.Place("Cab_Marquee", container, baseCF, { Color = tier.AccentColor })
		ArtKit.Place("Cab_Details", container, baseCF)
	end

	-- Invisible colliders; ControlDeck also hosts the ClawPrompt (ClawService)
	makePart({
		Name = "CabinetBase",
		Size = Vector3.new(12, 4.2, 9),
		CFrame = baseCF * CFrame.new(0, 2.1, 0),
		Color = accent,
		Transparency = 1,
		Parent = container,
	})
	makePart({
		Name = "ControlDeck",
		Size = Vector3.new(12, 1.2, 2.5),
		CFrame = baseCF * CFrame.new(0, 3.6, -5.2),
		Color = accent,
		Transparency = 1,
		Parent = container,
	})

	-- Clear glossy panes use SmoothPlastic instead of Glass so SurfaceGui/BillboardGui text (like MachineInfo)
	-- and particles behind the glass are never hidden by Roblox's Glass culling.
	local glass = Color3.fromRGB(214, 244, 255)
	local glassH = 7.6 + extraH
	local glassY = 8.0 + extraH * 0.5
	for _, g in
		{
			{ "GlassFront", Vector3.new(10.8, glassH, 0.2), Vector3.new(0, glassY, -4.1) },
			{ "GlassBack", Vector3.new(10.8, glassH, 0.2), Vector3.new(0, glassY, 4.1) },
			{ "GlassLeft", Vector3.new(0.2, glassH, 7.8), Vector3.new(-5.6, glassY, 0) },
			{ "GlassRight", Vector3.new(0.2, glassH, 7.8), Vector3.new(5.6, glassY, 0) },
		}
	do
		local pane = makePart({
			Name = g[1],
			Size = g[2],
			CFrame = baseCF * CFrame.new(g[3]),
			Color = glass,
			Material = Enum.Material.SmoothPlastic,
			Transparency = 0.82,
			CanCollide = false,
			Parent = container,
		})
		pane.Reflectance = 0.22
		pane.CastShadow = false
	end

	if themed then
		return -- the carved marquee replaces the name sign
	end

	-- Marquee sign sits in the recess modelled into Cab_Details
	local sign = makePart({
		Name = "MarqueeSign",
		Size = Vector3.new(9.6, 1.7, 0.1),
		CFrame = baseCF * CFrame.new(0, 13, -4.86),
		Color = BuildKit.Palette.Ink,
		CanCollide = false,
		Parent = container,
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
	plot: Model,
	parent: BasePart,
	name: string,
	actionText: string,
	objectText: string,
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
	local ownerUserId = plot:GetAttribute("OwnerUserId")
	prompt:SetAttribute("OwnerUserId", ownerUserId)
	prompt.Enabled = ownerUserId ~= nil
	if attrs then
		for k, v in attrs do
			prompt:SetAttribute(k, v)
		end
	end
	prompt.Parent = parent
	return prompt
end

local function hex(color: Color3, text: string): string
	return ('<font color="#%s">%s</font>'):format(color:ToHex(), text)
end

local CASE_FIGURE_Y = 3.4 -- the standard case's trim, where figures stand

local function buildFigurePreview(
	slotModel: Model,
	slotCF: CFrame,
	fig: FigureConfig.FigureDefinition,
	level: number,
	tierId: MachineConfig.TierId
)
	local rarity = FigureConfig.Rarities[fig.Rarity]
	local tier = MachineConfig.Tiers[tierId] or MachineConfig.Tiers.Normal
	local figModel = Instance.new("Model")
	figModel.Name = "FigurePreview"
	figModel.Parent = slotModel

	-- Finished chibi art stands on the case trim; stand tinted by rarity, outfit by the figure accent
	local art = Shared.ArtConfig.Figures[fig.Id]
	if art and ArtKit.Has("Fig_Chibi") then
		local figCF = slotCF * CFrame.new(0, CASE_FIGURE_Y, 0)
		ArtKit.Place("Fig_Stand", figModel, figCF, { Color = rarity.Color })
		local body = ArtKit.Place("Fig_Chibi", figModel, figCF)
		ArtKit.Place("Fig_ChibiOutfit", figModel, figCF, { Color = fig.AccentColor })
		ArtKit.Place("Fig_ChibiHair", figModel, figCF, { Color = art.Hair })
		if body then
			ArtKit.ApplyTierAura(body, tierId, 14)
		end
		local glow = Instance.new("PointLight")
		glow.Color = if tierId ~= "Normal" then tier.PrimaryColor else rarity.Color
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

	-- Soft aura light scaling with rarity & case level (and placeholder particle aura for non-Normal tiers)
	local light = Instance.new("PointLight")
	light.Color = if tierId ~= "Normal" then tier.PrimaryColor else rarity.Color
	light.Brightness = math.min(2.2, 0.6 + (rarity.Order * 0.2) + (level * 0.08))
	light.Range = 8
	light.Parent = torso
	ArtKit.ApplyTierAura(torso, tierId, 14)
end

-- Floating label (rich text): readable from the walkway, unlike text on a horizontal top face
local function billboard(adornee: BasePart, text: string, offsetY: number, color: Color3?): TextLabel
	local gui = Instance.new("BillboardGui")
	gui.Name = "LabelGui"
	gui.Size = UDim2.fromScale(7, 0.95 * #text:split("\n"))
	-- Despite its name this offset turns with the adornee, and some of the template's buttons lie on their side
	gui.StudsOffsetWorldSpace = adornee.CFrame:VectorToObjectSpace(Vector3.new(0, offsetY, 0))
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
	label.RichText = true
	label.Font = Enum.Font.FredokaOne
	label.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Color = BuildKit.Palette.Ink
	stroke.Thickness = 2.5
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Parent = label
	return label
end

-- Glass case and figure standing on a pad
local function buildCase(
	slotCF: CFrame,
	figure: FigureConfig.FigureDefinition,
	level: number,
	tierId: MachineConfig.TierId
): Model
	local model = Instance.new("Model")
	model.Name = "Case"
	local tier = MachineConfig.Tiers[tierId] or MachineConfig.Tiers.Normal
	-- A figure whose anime has its own art gets that anime's case; metal bits match the figure's tier
	local art = ArtConfig.GetRosterArt(figure.SubRosterId)
	local figureCF = slotCF
	if art and ArtKit.Place(art.Case, model, slotCF) then
		local ironColor = if tierId ~= "Normal"
			then tier.PrimaryColor
			elseif level >= 2 then getCaseTrimColor(level)
			else art.IronColor
		local iron = ArtKit.Place(art.CaseIron, model, slotCF, {
			Color = ironColor,
			Material = if tierId ~= "Normal" then Enum.Material.Metal else nil,
		})
		if iron and tierId ~= "Normal" then
			iron.Reflectance = 0.25
		end
		ArtKit.Place(art.CaseGlass, model, slotCF, { Transparency = 0.85, Shadow = false })
		figureCF = slotCF * CFrame.new(0, art.CaseFigureY - CASE_FIGURE_Y, 0)
	else
		ArtKit.Place("Case_Base", model, slotCF)
		local trimColor = if tierId ~= "Normal" then tier.PrimaryColor else getCaseTrimColor(level)
		local trim = ArtKit.Place("Case_Trim", model, slotCF, {
			Color = trimColor,
			Material = if tierId ~= "Normal" then Enum.Material.Metal else nil,
		})
		if trim and tierId ~= "Normal" then
			trim.Reflectance = 0.25
		end
		local caseGlass = ArtKit.Place("Case_Glass", model, slotCF, {
			Material = Enum.Material.SmoothPlastic,
			Transparency = 0.78,
			Shadow = false,
		})
		if caseGlass then
			caseGlass.Reflectance = 0.18
		end
	end
	-- Invisible collider that also hosts the label (non-collidable so spawning/scaling never crushes players)
	local collider = makePart({
		Name = "Pedestal",
		Size = Vector3.new(5.2, 9.6, 5.2),
		CFrame = slotCF * CFrame.new(0, 4.8, 0),
		Color = Color3.new(1, 1, 1),
		Transparency = 1,
		CanCollide = false,
		Parent = model,
	})
	buildFigurePreview(model, figureCF, figure, level, tierId)
	model.WorldPivot = slotCF
	model:ScaleTo(CASE_SCALE)

	local rarity = FigureConfig.Rarities[figure.Rarity]
	local rate = math.floor(
		figure.BaseIncomePerSec
				* MachineConfig.GetTierIncomeMultiplier(tierId)
				* GameConfig.GetCaseLevelIncomeMultiplier(level)
			+ 0.5
	)
	local titleLine = if tierId ~= "Normal"
		then ("%s %s"):format(tier.DisplayName, figure.DisplayName)
		else figure.DisplayName
	billboard(
		collider,
		("%s\nLv.%d • %s"):format(titleLine, level, Format.CashPerSec(rate)),
		CASE_SCALE * 4.8 + 1.6,
		if tierId ~= "Normal" then tier.PrimaryColor else rarity.Color
	)
	return model
end

local function buildClosedBoxOnPad(
	slotCF: CFrame,
	figure: FigureConfig.FigureDefinition,
	tierId: MachineConfig.TierId
): Model
	local model = Instance.new("Model")
	model.Name = "UnopenedBox"
	local art = ArtConfig.GetRosterArt(figure.SubRosterId)
	local boxCF = slotCF * CFrame.new(0, 1.35, 0)
	local placed: BasePart? = nil
	local boxTop: BasePart? = nil
	local usedTieredCrate = false
	if art and ArtKit.Has(art.Crate) then
		placed = ArtKit.PlaceCrate(art.Crate, tierId, model, boxCF, { Name = "BoxBody" }, 10)
		usedTieredCrate = placed ~= nil
	end
	if not placed then
		local accent = MachineConfig.GetAccentColor(figure.PoolId, figure.SubRosterId)
		local cap = ArtKit.Place("Capsule_Bottom", model, boxCF, { Name = "BoxBody" })
		if cap then
			placed = cap
			boxTop = ArtKit.Place("Capsule_Top", model, boxCF, { Name = "BoxTop", Color = accent })
		else
			local rarity = FigureConfig.Rarities[figure.Rarity]
			placed = makePart({
				Name = "BoxBody",
				Size = Vector3.new(2.2, 2.2, 2.2),
				CFrame = boxCF,
				Color = if rarity then rarity.Color else accent,
				CanCollide = false,
				Parent = model,
			})
		end
	end
	if placed and not usedTieredCrate then
		ArtKit.ApplyCrateTier(placed, tierId, 10)
	end
	if boxTop and tierId ~= "Normal" then
		local tier = MachineConfig.Tiers[tierId] or MachineConfig.Tiers.Normal
		boxTop.Color = tier.PrimaryColor
		boxTop.Material = Enum.Material.Metal
		boxTop.Reflectance = 0.25
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
		end
	end
	model.WorldPivot = slotCF
	model:ScaleTo(1.45)
	return model
end

local function fillPad(
	plot: PlotRecord,
	pad: Pad,
	figure: FigureConfig.FigureDefinition?,
	level: number,
	unopened: boolean?,
	floorNumber: number?,
	caseIndex: number?,
	tierIdRaw: string?
)
	local tierId = MachineConfig.NormalizeTierId(tierIdRaw)
	local stateTag = if unopened then "box" else "open"
	local key = if figure then ("%s|%d|%s|%s"):format(figure.Id, level, stateTag, tierId) else "empty|" .. level
	if pad.Key == key then
		return
	end
	pad.Key = key
	if pad.Content then
		pad.Content:Destroy()
		pad.Content = nil
	end
	if figure then
		local content = if unopened
			then buildClosedBoxOnPad(pad.SlotCF, figure, tierId)
			else buildCase(pad.SlotCF, figure, level, tierId)
		content:SetAttribute("FloorNumber", floorNumber or 1)
		content:SetAttribute("CaseIndex", caseIndex or 1)
		content:SetAttribute("IsUnopenedBox", unopened == true)
		content:SetAttribute("TierId", tierId)
		content:SetAttribute("SlotCF", pad.SlotCF)
		content:SetAttribute("FullScale", if unopened then 1.45 else CASE_SCALE)
		content.Parent = plot.ShowroomFolder
		pad.Content = content
		if unopened then
			pad.Label.Text = "OPENING..."
			pad.Prompt.ActionText = "Opening..."
			pad.Prompt.ObjectText = "Unboxing Box"
		else
			local tierPrefix = if tierId ~= "Normal" then MachineConfig.Tiers[tierId].DisplayName .. " " else ""
			pad.Label.Text = "MANAGE\nLv." .. level
			pad.Prompt.ActionText = "Manage Case"
			pad.Prompt.ObjectText = ("%s%s (Lv.%d)"):format(tierPrefix, figure.DisplayName, level)
		end
	else
		pad.Label.Text = if level > 1 then "PLACE\nLv." .. level else "PLACE\nFIGURE"
		pad.Prompt.ActionText = "Place Figure"
		pad.Prompt.ObjectText = "Empty Display"
	end
end

-- Turns a template display_case part into a working pad: text and prompt on its displaycase_button
local function setupPad(plotModel: Model, part: BasePart, floorNumber: number, caseIndex: number): Pad
	local button: BasePart = part
	for _, d in part:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "displaycase_button" and d.Material == Enum.Material.Neon then
			button = d
		end
	end
	-- The button stands on the pad's +Z side and tilts up towards the walkway
	local screen = BuildKit.screen(button, part.CFrame.ZVector + Vector3.yAxis * 0.3)
	local label = BuildKit.surfaceText(screen, Enum.NormalId.Front, "", { StrokeThickness = 4, PixelsPerStud = 60 })
	return {
		SlotCF = part.CFrame * CFrame.new(0, part.Size.Y / 2, 0) * CFrame.Angles(0, math.pi, 0),
		Label = label,
		Prompt = makePrompt(plotModel, screen, "ManageCasePrompt", "Place Figure", "Empty Display", {
			FloorNumber = floorNumber,
			CaseIndex = caseIndex,
		}),
		Content = nil,
		Key = nil,
	}
end

local function getPadParts(root: Instance): { BasePart }
	local parts: { BasePart } = {}
	for _, d in root:GetDescendants() do
		local index = d:GetAttribute("CaseIndex")
		if d.Name == "display_case" and d:IsA("BasePart") and type(index) == "number" then
			parts[index] = d
		end
	end
	return parts
end

local function setupElevator(plotModel: Model, root: Instance, floorNumber: number)
	local button = root:FindFirstChild("elevator_button", true)
	if button and button:IsA("BasePart") then
		makePrompt(plotModel, button, "ElevatorPrompt", "Use Elevator", "Floor " .. floorNumber, {
			FloorNumber = floorNumber,
		})
	end
end

-- UPPER FLOORS: every floor above the first is a copy of the template's display area only (deck, walkways, pads and
-- elevator) on support beams, with a ladder up from the floor below. Made once in plot space, then cloned.

local DECK_THICKNESS = 2
local BEAM_X = 42.5 -- in the strip between the outer walkway and the edge
local BEAM_Z = { -37, -3, 31.5, 66 } -- between the pads, clear of their buttons
local LADDER_X = 14.5 -- beside the elevator, swapping sides every floor
local LADDER_Z = 70

-- A part's CFrame relative to origin, and its bounding box corners in that space
local function localBounds(part: BasePart, origin: CFrame): (CFrame, Vector3, Vector3)
	local cf = origin:ToObjectSpace(part.CFrame)
	local r, u, l = cf.XVector, cf.YVector, cf.ZVector
	local s = part.Size / 2
	local half = Vector3.new(
		math.abs(r.X) * s.X + math.abs(u.X) * s.Y + math.abs(l.X) * s.Z,
		math.abs(r.Y) * s.X + math.abs(u.Y) * s.Y + math.abs(l.Y) * s.Z,
		math.abs(r.Z) * s.X + math.abs(u.Z) * s.Y + math.abs(l.Z) * s.Z
	)
	return cf, cf.Position - half, cf.Position + half
end

-- The display deck: the highest of the big "plotbase" plates
local function findDeck(model: Model, origin: CFrame): BasePart?
	local best: BasePart? = nil
	local bestTop = -math.huge
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "plotbase" and math.min(d.Size.X, d.Size.Z) > 50 then
			local _, _, max = localBounds(d, origin)
			if max.Y > bestTop then
				best, bestTop = d, max.Y
			end
		end
	end
	return best
end

local function cloneLocal<T>(source: T & Instance, origin: CFrame): T & Instance
	local clone = source:Clone()
	local pieces = clone:GetDescendants()
	table.insert(pieces, clone)
	for _, piece in pieces do
		if piece:IsA("BasePart") then
			piece.CFrame = origin:ToObjectSpace(piece.CFrame)
		end
	end
	return clone
end

local function buildFloorTemplate(plotModel: Model, origin: CFrame): Model?
	local deck = findDeck(plotModel, origin)
	local elevator = plotModel:FindFirstChild("elevator", true)
	if not deck or not elevator then
		return nil
	end
	local floor = Instance.new("Model")
	floor.Name = "Floor"
	floor.WorldPivot = CFrame.identity
	local _, deckMin, deckMax = localBounds(deck, origin)

	for _, d in plotModel:GetDescendants() do
		if d:IsA("BasePart") and (d.Name == "plotbase" or d.Name == "path" or d.Name == "pathlight") then
			local cf, min, max = localBounds(d, origin)
			-- Only what lies in the display area; the short pieces at its front edge lead to the ATM
			if min.Z >= deckMin.Z - 1.8 and max.Z > deckMin.Z + 11 then
				local clone = d:Clone()
				local thickness = math.min(d.Size.Y, DECK_THICKNESS)
				clone.Size = Vector3.new(d.Size.X, thickness, d.Size.Z)
				clone.CFrame = cf * CFrame.new(0, (d.Size.Y - thickness) / 2, 0)
				if d == deck then
					clone.Name = "Deck"
				end
				clone.Parent = floor
			end
		end
	end

	for caseIndex, part in getPadParts(plotModel) do
		local clone = cloneLocal(part, origin)
		-- Upper floors fill up from the elevator end, where players arrive
		clone:SetAttribute("CaseIndex", GameConfig.CasesPerFloor + 1 - caseIndex)
		clone.Parent = floor
	end
	cloneLocal(elevator, origin).Parent = floor

	-- Beams in the style of the big screen's pillars: grey studs, purple foot and head, lime collar
	local top = deckMax.Y - DECK_THICKNESS
	local bottom = deckMax.Y - GameConfig.FloorHeight - 0.6
	local function beamPiece(x: number, z: number, y0: number, y1: number, width: number, color: string, stud: string)
		makePart({
			Name = "support_beam",
			Size = Vector3.new(width, y1 - y0, width + 1),
			CFrame = CFrame.new(x, (y0 + y1) / 2, z),
			Color = Color3.fromHex(color),
			Material = Enum.Material.Plastic,
			Parent = floor,
		}).MaterialVariant =
			stud
	end
	for _, x in { -BEAM_X, BEAM_X } do
		for _, z in BEAM_Z do
			beamPiece(x, z, bottom, top, 1.5, "f8f8f8", "studcross")
			beamPiece(x, z, bottom, bottom + 2.6, 2, "7656a5", "stud")
			beamPiece(x, z, top - 2.2, top - 1.4, 1.8, "d5ff72", "stud")
			beamPiece(x, z, top - 1.4, top, 2, "7656a5", "stud")
		end
	end
	-- The deck shades the floor below it
	for _, z in { -20, 14, 48 } do
		local lamp = makePart({
			Name = "ceiling_light",
			Size = Vector3.new(10, 0.3, 1.2),
			CFrame = CFrame.new(0, top - 0.15, z),
			Color = Color3.fromRGB(255, 236, 205),
			Material = Enum.Material.Neon,
			CanCollide = false,
			Parent = floor,
		})
		local light = Instance.new("PointLight")
		light.Range = 48
		light.Brightness = 1.3
		light.Color = lamp.Color
		light.Parent = lamp
	end
	return floor
end

local function buildFloor(plot: PlotRecord, floorNumber: number, padCount: number): Floor?
	local template = FloorTemplate
	if not template then
		return nil
	end
	local model = template:Clone()
	model.Name = "Floor_" .. floorNumber

	-- Cut a hatch in the deck for the ladder coming up from the floor below
	local side = if floorNumber % 2 == 0 then -1 else 1
	local deck = model:FindFirstChild("Deck") :: BasePart
	local _, min, max = localBounds(deck, CFrame.identity)
	local ladderX = side * LADDER_X
	-- Open in front and at the sides for the climber's body; closed behind, where they step off
	local hatchX0, hatchX1 = ladderX - 4, ladderX + 4
	local hatchZ0, hatchZ1 = LADDER_Z - 5, LADDER_Z + 1
	local rotation = deck.CFrame.Rotation
	for _, r in
		{
			{ min.X, max.X, min.Z, hatchZ0 },
			{ min.X, max.X, hatchZ1, max.Z },
			{ min.X, hatchX0, hatchZ0, hatchZ1 },
			{ hatchX1, max.X, hatchZ0, hatchZ1 },
		}
	do
		local piece = deck:Clone()
		local size = rotation:VectorToObjectSpace(Vector3.new(r[2] - r[1], max.Y - min.Y, r[4] - r[3]))
		piece.Size = Vector3.new(math.abs(size.X), math.abs(size.Y), math.abs(size.Z))
		piece.CFrame = CFrame.new((r[1] + r[2]) / 2, (min.Y + max.Y) / 2, (r[3] + r[4]) / 2) * rotation
		piece.Parent = model
	end
	deck:Destroy()

	-- Truss heights come in steps of 2, so the foot sinks into the deck below
	local height = math.ceil(GameConfig.FloorHeight / 2) * 2
	local ladder = Instance.new("TrussPart")
	ladder.Name = "Ladder"
	ladder.Anchored = true
	ladder.Size = Vector3.new(2, height, 2)
	ladder.CFrame = CFrame.new(ladderX, max.Y - height / 2, LADDER_Z)
	ladder.Color = Color3.fromHex("d5ff72")
	ladder.Parent = model

	model:PivotTo(plot.Origin * CFrame.new(0, (floorNumber - 1) * GameConfig.FloorHeight, 0))

	local pads: { Pad } = {}
	for caseIndex, part in getPadParts(model) do
		if caseIndex <= padCount then
			pads[caseIndex] = setupPad(plot.Model, part, floorNumber, caseIndex)
		else
			part:Destroy()
		end
	end
	setupElevator(plot.Model, model, floorNumber)
	model.Parent = plot.ShowroomFolder
	return { Model = model, Pads = pads }
end

local function removeFloor(plot: PlotRecord, floorNumber: number)
	local floor = plot.Floors[floorNumber]
	if not floor then
		return
	end
	for _, pad in floor.Pads do
		if pad.Content then
			pad.Content:Destroy()
		end
	end
	if floor.Model then
		floor.Model:Destroy()
	end
	plot.Floors[floorNumber] = nil
end

-- Small see-through copy of the rolled machine above holo_spawn. HologramController spins and bobs it.
local function setHologram(plot: PlotRecord, pending: DataService.PendingRoll?)
	local key = if pending
		then ("%s|%s|%s"):format(pending.PoolId, pending.SubRosterId or "", pending.TierId)
		else "none"
	if plot.HoloKey == key then
		return
	end
	plot.HoloKey = key
	plot.HoloFolder:ClearAllChildren()
	plot.Prompts.Build.Enabled = pending ~= nil
	if not pending then
		plot.Labels.Holo.Text = ""
		return
	end

	local model = Instance.new("Model")
	model.Name = "Hologram"
	buildClawCabinetShell(model, CFrame.identity, pending.PoolId, pending.SubRosterId, pending.TierId)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.CastShadow = false
			d.Transparency = math.max(d.Transparency, HOLO_ALPHA)
			if d.Material == Enum.Material.Glass then
				d.Material = Enum.Material.SmoothPlastic -- Glass would hide the see-through parts behind it
			end
		elseif d:IsA("Light") then
			d:Destroy()
		end
	end
	local centre = model:GetBoundingBox()
	model.WorldPivot = CFrame.new(centre.Position)
	model:ScaleTo(HOLO_SCALE)
	local base = CFrame.new(plot.HoloSpawn.Position + Vector3.yAxis * 2.2) * plot.MachineCF.Rotation
	model:PivotTo(base)
	model:SetAttribute("BaseCF", base)
	model:AddTag("Hologram")
	model.Parent = plot.HoloFolder

	local tier = MachineConfig.Tiers[pending.TierId]
	local cost = Format.Cash(pending.ConstructCost)
	plot.Labels.Holo.Text = table.concat({
		hex(tier.AccentColor, tier.DisplayName:upper()),
		MachineConfig.GetMachineDisplayName(pending.PoolId, pending.SubRosterId),
		hex(Color3.fromRGB(123, 245, 166), cost),
	}, "\n")
	plot.Prompts.Build.ActionText = "Build for " .. cost
	plot.Prompts.Build.ObjectText =
		MachineConfig.GetMachineDisplayName(pending.PoolId, pending.SubRosterId, pending.TierId)
end

-- Fit the authored rows to the physical sign without splitting words or odds across lines.
local function setFittedScreenText(label: TextLabel, text: string)
	if label.Text == text and not label.TextScaled then
		return
	end
	local gui = label.Parent :: SurfaceGui
	local screen = gui.Parent :: BasePart
	local pad = label:FindFirstChildOfClass("UIPadding") :: UIPadding
	local canvas = Vector2.new(screen.Size.X, screen.Size.Y) * gui.PixelsPerStud
	local width = canvas.X * label.Size.X.Scale * (1 - pad.PaddingLeft.Scale - pad.PaddingRight.Scale)
	local height = canvas.Y * label.Size.Y.Scale * (1 - pad.PaddingTop.Scale - pad.PaddingBottom.Scale)
	local plainText = if label.RichText then text:gsub("<[^>]+>", "") else text
	local bounds = TextService:GetTextSize(plainText, 100, label.Font, Vector2.new(100000, 100000))
	local fit = math.min(width / math.max(1, bounds.X), height / math.max(1, bounds.Y * label.LineHeight))
	label.TextScaled = false
	label.TextWrapped = false
	label.TextSize = math.clamp(math.floor(97 * fit), 1, 100)
	label.Text = text
end

local function setMachineScreens(plot: PlotRecord, machine: DataService.MachineState)
	local tier = MachineConfig.Tiers[machine.TierId] or MachineConfig.Tiers.Normal
	local rosterName = MachineConfig.GetMachineDisplayName(machine.PoolId, machine.SubRosterId)
	local rosterColor = MachineConfig.GetAccentColor(machine.PoolId, machine.SubRosterId)
	local odds: { string } = { "Chances" }
	for _, entry in FigureConfig.GetRarityOdds(machine.PoolId, machine.SubRosterId, machine.TierId) do
		table.insert(odds, hex(entry.Rarity.Color, entry.Rarity.DisplayName .. " " .. Format.Odds(entry.Chance)))
	end
	setFittedScreenText(
		plot.Labels.MachineName,
		hex(tier.AccentColor, tier.DisplayName:upper()) .. " " .. hex(rosterColor, rosterName:upper())
	)
	setFittedScreenText(
		plot.Labels.MachineInfo,
		table.concat({
			"Prizes",
			("%d/%d"):format(machine.BoxesRemaining, tier.BoxCount),
			"Tries",
			("%d/%d"):format(machine.TriesRemaining, machine.MaxTries or MachineConfig.GetBaseTries(machine.TierId)),
		}, "\n")
	)
	setFittedScreenText(
		plot.Labels.MachineMiddle,
		table.concat({
			hex(tier.AccentColor, tier.DisplayName),
			hex(rosterColor, (rosterName:gsub(" (%S+)$", "\n%1"))),
		}, "\n")
	)
	setFittedScreenText(plot.Labels.MachineOdds, table.concat(odds, "\n"))
end

local function setRosterButtons(plot: PlotRecord, data: DataService.PlayerData)
	local nextRoster, cost = MachineConfig.GetNextRosterUpgrade(data.RosterLevel)
	if nextRoster then
		local name = MachineConfig.GetMachineDisplayName(nextRoster.PoolId, nextRoster.SubRosterId)
		plot.Labels.RosterUpgrade.Text = ("UPGRADE ROSTER\n%s\n%s"):format(name, Format.Cash(cost))
		plot.Prompts.RosterUpgrade.ActionText = "Unlock for " .. Format.Cash(cost)
		plot.Prompts.RosterUpgrade.ObjectText = name
	else
		plot.Labels.RosterUpgrade.Text = "UPGRADE ROSTER\nALL UNLOCKED"
	end
	plot.Prompts.RosterUpgrade.Enabled = nextRoster ~= nil

	local previous = data.PreviousMachine
	if previous then
		local name = MachineConfig.GetMachineDisplayName(previous.PoolId, previous.SubRosterId, previous.TierId)
		plot.Labels.Recover.Text = ("RECOVER MACHINE\n%s\n%d Tokens"):format(name, GameConfig.RecoverTokenCost)
		plot.Prompts.Recover.ActionText = ("Recover for %d Tokens"):format(GameConfig.RecoverTokenCost)
		plot.Prompts.Recover.ObjectText = name
	else
		plot.Labels.Recover.Text = "RECOVER MACHINE\nNo previous machine"
	end
	plot.Prompts.Recover.Enabled = previous ~= nil
end

-- Makes the whole plot match the player's data. Safe to call after any change: only what differs is rebuilt.
-- The installed machine is separate (UpdateMachineShell), because its swap waits for the construction effect.
function PlotService.Sync(plot: PlotRecord, data: DataService.PlayerData, incomePerSec: number)
	local floorCount = GameConfig.GetFloorCount(data)
	for floorNumber = #plot.Floors, floorCount + 1, -1 do
		removeFloor(plot, floorNumber)
	end
	for floorNumber = 1, floorCount do
		local padCount = GameConfig.GetPadsOnFloor(data, floorNumber)
		local floor: Floor? = plot.Floors[floorNumber]
		if floorNumber > 1 and (not floor or #floor.Pads ~= padCount) then
			removeFloor(plot, floorNumber)
			floor = buildFloor(plot, floorNumber, padCount)
			if floor then
				plot.Floors[floorNumber] = floor
			end
		end
		if not floor then
			break
		end
		local placed = data.PlacedFigures[tostring(floorNumber)] or {}
		local levels = data.CaseLevels[tostring(floorNumber)] or {}
		for caseIndex, pad in floor.Pads do
			local item = data.Inventory[placed[tostring(caseIndex)] or ""]
			fillPad(
				plot,
				pad,
				if item then FigureConfig.GetById(item.FigureId) else nil,
				math.max(1, levels[tostring(caseIndex)] or 1),
				if item then item.Unopened == true else false,
				floorNumber,
				caseIndex,
				if item then item.TierId else nil
			)
		end
	end

	setHologram(plot, data.PendingRoll)
	setMachineScreens(plot, data.CurrentMachine)
	setRosterButtons(plot, data)

	local bank = math.floor(data.BankCash)
	plot.Labels.Atm.Text = "BANK\n" .. Format.Cash(bank)
	plot.Prompts.Atm.ActionText = if bank >= 1 then "Withdraw " .. Format.Cash(bank) else "ATM (Empty)"

	local owner = plot.Owner
	if owner then
		plot.Labels.Owner.Text = owner.DisplayName .. "'s Arcade"
		plot.Labels.OwnerStats.Text = ("%s\n%d Floor%s"):format(
			Format.CashPerSec(incomePerSec),
			floorCount,
			if floorCount == 1 then "" else "s"
		)
	end
end

function PlotService.UpdateMachineShell(
	plot: PlotRecord,
	poolId: MachineConfig.PoolId,
	subRosterId: string?,
	tierId: MachineConfig.TierId
)
	buildClawCabinetShell(plot.ClawFolder, plot.MachineCF, poolId, subRosterId, tierId)
end

-- Back to the template with zero progression
local function clearPlot(plot: PlotRecord)
	for floorNumber = #plot.Floors, 2, -1 do
		removeFloor(plot, floorNumber)
	end
	for _, pad in plot.Floors[1].Pads do
		fillPad(plot, pad, nil, 1)
	end
	plot.ClawFolder:ClearAllChildren()
	setHologram(plot, nil)
	plot.Labels.Owner.Text = "OPEN PLOT " .. plot.Index
	plot.Labels.OwnerStats.Text = ""
	plot.Labels.OwnerIcon.Image = ""
	setFittedScreenText(plot.Labels.MachineName, "CLAW MACHINE")
	plot.Labels.MachineName.TextColor3 = Color3.new(1, 1, 1)
	plot.Labels.MachineInfo.Text = ""
	plot.Labels.MachineMiddle.Text = ""
	plot.Labels.MachineOdds.Text = ""
	plot.Labels.Atm.Text = "BANK\n$0"
	plot.Labels.RosterUpgrade.Text = "UPGRADE ROSTER"
	plot.Labels.Recover.Text = "RECOVER MACHINE"
end

local function setOwner(plot: PlotRecord, player: Player?)
	local userId = if player then player.UserId else nil
	plot.Owner = player
	plot.Model:SetAttribute("OwnerUserId", userId)
	for _, d in plot.Model:GetDescendants() do
		if d:IsA("ProximityPrompt") then
			d:SetAttribute("OwnerUserId", userId)
			d.Enabled = userId ~= nil
		elseif d:IsA("ClickDetector") then
			d:SetAttribute("OwnerUserId", userId)
		end
	end
	plot.Prompts.Build.Enabled = false -- until there is a rolled machine to build
	if player then
		plot.Labels.Owner.Text = player.DisplayName .. "'s Arcade"
		plot.Labels.OwnerStats.Text = ""
		plot.Labels.OwnerIcon.Image = ("rbxthumb://type=AvatarHeadShot&id=%d&w=420&h=420"):format(player.UserId)
	end
end

-- Finds the template's named parts in a plot saved in the place and adds the screens and prompts to them
local function adoptPlot(model: Model): PlotRecord?
	local index = model:GetAttribute("PlotIndex")
	local origin = model:GetAttribute("Origin")
	local machineCF = model:GetAttribute("MachineCF")
	local padParts = getPadParts(model)
	if
		type(index) ~= "number"
		or typeof(origin) ~= "CFrame"
		or typeof(machineCF) ~= "CFrame"
		or #padParts ~= GameConfig.CasesPerFloor
	then
		warn(("[PlotService] %s is not a finished plot; rebuild the map (see BuildMap)"):format(model.Name))
		return nil
	end
	local parts: { [string]: BasePart } = {}
	for _, name in
		{
			"top_screen",
			"ownerdisplay_screen",
			"namedisplay_screen",
			"machineinfo_screen",
			"atm_screenbutton",
			"roll_button",
			"rosterupgrade_button",
			"rosterrecover_button",
			"holo_spawn",
		}
	do
		local part = model:FindFirstChild(name, true)
		if part and part:IsA("BasePart") then
			parts[name] = part
		else
			warn(("[PlotService] %s has no part named %s; rebuild the map (see BuildMap)"):format(model.Name, name))
			return nil
		end
	end

	local function newFolder(name: string): Folder
		local folder = Instance.new("Folder")
		folder.Name = name
		folder.Parent = model
		return folder
	end
	local inward, outward, up = origin.ZVector, -origin.ZVector, Vector3.yAxis
	local function screenText(name: string, dir: Vector3, opts: BuildKit.TextOpts): (TextLabel, BasePart)
		local screen = BuildKit.screen(parts[name], dir)
		local label = BuildKit.surfaceText(screen, Enum.NormalId.Front, "", opts)
		label.RichText = true
		return label, screen
	end

	-- Street side: owner's name, avatar, income per second, and floor count.
	local ownerLabel = screenText("top_screen", outward, { PixelsPerStud = 30, StrokeThickness = 5 })
	ownerLabel.RichText = false -- holds a player's display name
	local ownerNamePadding = ownerLabel:FindFirstChildOfClass("UIPadding")
	if ownerNamePadding then
		ownerNamePadding.PaddingLeft = UDim.new(0.03, 0)
		ownerNamePadding.PaddingRight = UDim.new(0.03, 0)
		ownerNamePadding.PaddingTop = UDim.new(0.06, 0)
		ownerNamePadding.PaddingBottom = UDim.new(0.06, 0)
	end

	local ownerStatsLabel = screenText("ownerdisplay_screen", outward, { PixelsPerStud = 30, StrokeThickness = 6 })
	ownerStatsLabel.AnchorPoint = Vector2.new(1, 0.5)
	ownerStatsLabel.Position = UDim2.fromScale(0.98, 0.5)
	-- Reserve a gap after the avatar and reduce the scaled text by about 16–18%.
	ownerStatsLabel.Size = UDim2.fromScale(0.47, 0.72)
	local statsPadding = ownerStatsLabel:FindFirstChildOfClass("UIPadding")
	if statsPadding then
		statsPadding.PaddingLeft = UDim.new(0.02, 0)
		statsPadding.PaddingRight = UDim.new(0.02, 0)
		statsPadding.PaddingTop = UDim.new(0.02, 0)
		statsPadding.PaddingBottom = UDim.new(0.02, 0)
	end
	local icon = Instance.new("ImageLabel")
	icon.Name = "Icon"
	icon.BackgroundTransparency = 1
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.24, 0.5)
	icon.Size = UDim2.fromScale(0.84, 0.84)
	icon.SizeConstraint = Enum.SizeConstraint.RelativeYY
	icon.Parent = ownerStatsLabel.Parent

	local nameLabel = screenText("namedisplay_screen", inward, { PixelsPerStud = 30, StrokeThickness = 4 })
	local namePadding = nameLabel:FindFirstChildOfClass("UIPadding")
	if namePadding then
		namePadding.PaddingBottom = UDim.new(0.34, 0) -- the crossbeam covers the bottom of this screen
	end
	-- Three columns matching the reference layout: Prizes/Tries (left), Tier/Roster (middle), Chances (right)
	local infoLabel = screenText("machineinfo_screen", inward, { PixelsPerStud = 40, StrokeThickness = 3 })
	infoLabel.AnchorPoint = Vector2.new(0, 0)
	infoLabel.Position = UDim2.fromScale(0.05, 0)
	infoLabel.Size = UDim2.fromScale(0.25, 1)
	infoLabel.TextYAlignment = Enum.TextYAlignment.Top
	local infoPadding = infoLabel:FindFirstChildOfClass("UIPadding")
	if infoPadding then
		infoPadding.PaddingLeft = UDim.new(0.04, 0)
		infoPadding.PaddingRight = UDim.new(0.04, 0)
		infoPadding.PaddingTop = UDim.new(0.06, 0)
		infoPadding.PaddingBottom = UDim.new(0.06, 0)
	end
	local middleLabel = infoLabel:Clone()
	middleLabel.Name = "MiddleLabel"
	middleLabel.AnchorPoint = Vector2.new(0.5, 0)
	middleLabel.Position = UDim2.fromScale(0.48, 0)
	middleLabel.Size = UDim2.fromScale(0.32, 1)
	middleLabel.TextYAlignment = Enum.TextYAlignment.Center
	middleLabel.Parent = infoLabel.Parent
	local oddsLabel = infoLabel:Clone()
	oddsLabel.Name = "OddsLabel"
	oddsLabel.AnchorPoint = Vector2.new(1, 0)
	oddsLabel.Position = UDim2.fromScale(0.95, 0)
	oddsLabel.Size = UDim2.fromScale(0.30, 1)
	oddsLabel.LineHeight = 1.5
	oddsLabel.Parent = infoLabel.Parent
	local atmLabel, atmScreen =
		screenText("atm_screenbutton", outward + up * 0.3, { PixelsPerStud = 120, StrokeThickness = 4 })
	local rollLabel, rollScreen =
		screenText("roll_button", inward + up * 0.5, { PixelsPerStud = 80, StrokeThickness = 6 })
	rollLabel.Text = "ROLL"

	local atmPrompt = makePrompt(model, atmScreen, "AtmPrompt", "Withdraw Cash", "ATM")
	atmPrompt.UIOffset = Vector2.new(0, -40)
	local figuresPrompt = makePrompt(model, atmScreen, "FiguresPrompt", "My Figures", "View & Sell")
	figuresPrompt.KeyboardKeyCode = Enum.KeyCode.F
	figuresPrompt.GamepadKeyCode = Enum.KeyCode.ButtonY
	figuresPrompt.UIOffset = Vector2.new(0, 40)
	-- Roll button is clickable only (no E ProximityPrompt)
	local function addRollClick(target: BasePart)
		local cd = Instance.new("ClickDetector")
		cd.Name = "RollClick"
		cd.MaxActivationDistance = 14
		cd:SetAttribute("OwnerUserId", model:GetAttribute("OwnerUserId"))
		cd.Parent = target
	end
	addRollClick(rollScreen)
	addRollClick(parts.roll_button)
	local upgradePrompt = makePrompt(model, parts.rosterupgrade_button, "RosterUpgradePrompt", "Unlock", "Roster")
	upgradePrompt.HoldDuration = 0.4
	local recoverPrompt = makePrompt(model, parts.rosterrecover_button, "RecoverPrompt", "Recover", "Machine")
	recoverPrompt.HoldDuration = 0.4
	local buildPrompt = makePrompt(model, parts.holo_spawn, "BuildPrompt", "Build", "Machine")

	local pads: { Pad } = {}
	for caseIndex, part in padParts do
		pads[caseIndex] = setupPad(model, part, 1, caseIndex)
	end
	setupElevator(model, model, 1)

	return {
		Index = index,
		Owner = nil,
		Model = model,
		Origin = origin,
		MachineCF = machineCF,
		HoloSpawn = parts.holo_spawn,
		HoloKey = nil,
		ClawFolder = newFolder("ClawMachine"),
		HoloFolder = newFolder("HologramPreview"),
		ShowroomFolder = newFolder("Showroom"),
		Floors = { { Model = nil, Pads = pads } },
		Labels = {
			Owner = ownerLabel,
			OwnerStats = ownerStatsLabel,
			OwnerIcon = icon,
			MachineName = nameLabel,
			MachineInfo = infoLabel,
			MachineMiddle = middleLabel,
			MachineOdds = oddsLabel,
			Atm = atmLabel,
			RosterUpgrade = billboard(parts.rosterupgrade_button, "\n\n", 3.4, Color3.fromRGB(150, 236, 255)),
			Recover = billboard(parts.rosterrecover_button, "\n\n", 3.4, BuildKit.Palette.Gold),
			Holo = billboard(parts.holo_spawn, "\n\n", 7),
		},
		Prompts = {
			Atm = atmPrompt,
			RosterUpgrade = upgradePrompt,
			Recover = recoverPrompt,
			Build = buildPrompt,
		},
	}
end

function PlotService.GetPlayerPlot(player: Player): PlotRecord?
	return PlayerPlotMap[player]
end

-- On the walkway, looking at the machine
function PlotService.GetSpawnCFrame(plot: PlotRecord): CFrame
	return plot.MachineCF * CFrame.new(0, 3, -18.5) * CFrame.Angles(0, math.pi, 0)
end

-- In front of a floor's elevator doors, looking out over the displays
function PlotService.GetElevatorCFrame(plot: PlotRecord, floorNumber: number): CFrame
	return plot.Origin * CFrame.new(0, 5 + (floorNumber - 1) * GameConfig.FloorHeight, 57)
end

-- Gives the player a plot the moment they join. Their data fills it in (Sync) as soon as it has loaded.
local function claimPlot(player: Player)
	if PlayerPlotMap[player] then
		return
	end
	for _, plot in Plots do
		if not plot.Owner then
			PlayerPlotMap[player] = plot
			setOwner(plot, player)
			plot.Model:AddPersistentPlayer(player) -- never streams out for its owner

			local function goHome(char: Model)
				-- Deferred: the engine moves a new character to its spawn after CharacterAdded
				task.defer(function()
					if char.Parent and PlayerPlotMap[player] == plot then
						char:PivotTo(PlotService.GetSpawnCFrame(plot))
					end
				end)
			end
			player.CharacterAdded:Connect(goHome)
			if player.Character then
				goHome(player.Character)
			end
			return
		end
	end
	warn("[PlotService] No available plot for", player.Name)
end

local function releasePlot(player: Player)
	local plot = PlayerPlotMap[player]
	if not plot then
		return
	end
	PlayerPlotMap[player] = nil
	plot.Model:RemovePersistentPlayer(player)
	setOwner(plot, nil)
	clearPlot(plot)
end

-- EDIT-TIME ONLY. Copies the hand-built template (Workspace.testplaza) onto every lot of the arcade street. The map is
-- saved in the place, so nothing has to load when a server starts. Run it again after changing the template. In
-- Studio's command bar (Edit mode), then save the place:
--   local S = game.ServerScriptService.Server.Services
--   require(S.Parent.World.ArtKit).Load(); require(S.PlotService).BuildMap()
-- After uploading new art use ArtKit.Refresh() instead of Load(). BuildMap(true) also rebuilds the plaza.
function PlotService.BuildMap(rebuildPlaza: boolean?)
	local template = Workspace:FindFirstChild(TEMPLATE_NAME)
	local basePlot = if template then template:FindFirstChild("base plot") else nil
	local roller = if template then template:FindFirstChild("roll_machine") else nil
	local ground = if template then template:FindFirstChild("newbaseplate") else nil
	assert(basePlot and roller and ground and ground:IsA("BasePart"), "Workspace.testplaza is missing or incomplete")

	if rebuildPlaza or not Workspace:FindFirstChild("Plaza") then
		Plaza.Build(GameConfig.GameName)
	end

	local master = Instance.new("Model")
	basePlot:Clone().Parent = master
	roller:Clone().Parent = master
	-- The template's front (big screen) faces world -X; its widest plate is its footprint
	local widest: BasePart = ground
	local widestArea = 0
	local pads: { BasePart } = {}
	for _, d in master:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			if d.Name == "plotbase" and d.Size.X * d.Size.Z > widestArea then
				widest, widestArea = d, d.Size.X * d.Size.Z
			elseif d.Name == "display_case" then
				table.insert(pads, d)
			end
		end
	end
	local groundY = ground.Position.Y + ground.Size.Y / 2
	local origin = CFrame.lookAlong(Vector3.new(widest.Position.X, groundY, widest.Position.Z), -Vector3.xAxis)
	master.WorldPivot = origin

	-- Number the pads in pairs from the front of the plot to the elevator
	table.sort(pads, function(a, b)
		local pa, pb = origin:PointToObjectSpace(a.Position), origin:PointToObjectSpace(b.Position)
		if math.abs(pa.Z - pb.Z) > 2 then
			return pa.Z < pb.Z
		end
		return pa.X < pb.X
	end)
	for i, pad in pads do
		pad:SetAttribute("CaseIndex", i)
	end

	local machinePad = master:FindFirstChild("machine_spawn", true) :: BasePart
	local padTop = origin:PointToObjectSpace(machinePad.Position + Vector3.yAxis * machinePad.Size.Y / 2)
	local machineOffset = CFrame.new(padTop) * CFrame.Angles(0, math.pi, 0)

	local existingPlots = Workspace:FindFirstChild("Plots")
	if existingPlots then
		existingPlots:Destroy()
	end
	local plotsFolder = Instance.new("Folder")
	plotsFolder.Name = "Plots"
	for index = 1, GameConfig.MaxPlots do
		local plotOrigin = Plaza.GetPlotOrigin(index)
		local plot = master:Clone()
		plot.Name = "Plot_" .. index
		plot.ModelStreamingMode = Enum.ModelStreamingMode.PersistentPerPlayer
		plot:PivotTo(plotOrigin)
		plot:SetAttribute("PlotIndex", index)
		plot:SetAttribute("Origin", plotOrigin)
		plot:SetAttribute("MachineCF", plotOrigin * machineOffset) -- the client reads this too
		plot.Parent = plotsFolder
	end
	plotsFolder.Parent = Workspace
end

-- Runtime: adopts the map saved in the place (Workspace.Plaza and Workspace.Plots) and hands out plots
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
			if model:IsA("Model") then
				local origin = model:GetAttribute("Origin")
				if not FloorTemplate and typeof(origin) == "CFrame" then
					FloorTemplate = buildFloorTemplate(model, origin) -- before adoptPlot adds screens and prompts
				end
				local record = adoptPlot(model)
				if record then
					setOwner(record, nil)
					clearPlot(record)
					table.insert(Plots, record)
				end
			end
		end
		table.sort(Plots, function(a, b)
			return a.Index < b.Index
		end)
	end

	Players.PlayerAdded:Connect(claimPlot)
	Players.PlayerRemoving:Connect(releasePlot)
	for _, player in Players:GetPlayers() do
		claimPlot(player)
	end
end

function PlotService.GetPlazaFolder(): Folder?
	return PlazaFolder
end

function PlotService.GetPlotsFolder(): Folder?
	return PlotsFolder
end

return PlotService

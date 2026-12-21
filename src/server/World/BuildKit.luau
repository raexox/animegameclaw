--!strict
-- Shared part-building helpers and the art-direction palette ("Sakura Arcade Street").
-- See art/ART_DIRECTION.md. Every world builder uses these so the look stays consistent.

local BuildKit = {}

BuildKit.Palette = {
	Ink = Color3.fromRGB(22, 15, 43),
	Dusk = Color3.fromRGB(45, 40, 82),
	DuskHi = Color3.fromRGB(74, 67, 122),
	White = Color3.fromRGB(255, 252, 247),

	Grass = Color3.fromRGB(98, 204, 86),
	GrassDark = Color3.fromRGB(74, 178, 70),
	Earth = Color3.fromRGB(204, 112, 60),
	EarthDark = Color3.fromRGB(178, 94, 50),
	Water = Color3.fromRGB(76, 192, 242),

	Paver = Color3.fromRGB(255, 243, 222),
	PaverAlt = Color3.fromRGB(246, 226, 198),
	Lilac = Color3.fromRGB(196, 178, 255),
	Curb = Color3.fromRGB(235, 216, 255),

	Sakura = Color3.fromRGB(255, 170, 208),
	SakuraLight = Color3.fromRGB(255, 212, 232),
	Trunk = Color3.fromRGB(122, 78, 62),
	Leaf = Color3.fromRGB(84, 188, 92),

	Gold = Color3.fromRGB(255, 210, 74),
	GoldDark = Color3.fromRGB(232, 158, 32),
	Glass = Color3.fromRGB(214, 244, 255),
	Steel = Color3.fromRGB(226, 230, 242),
}

export type PartOpts = {
	Material: Enum.Material?,
	Transparency: number?,
	Collide: boolean?,
	Shape: Enum.PartType?,
	Shadow: boolean?,
	Class: string?, -- "WedgePart" | "CornerWedgePart" | "TrussPart"
	Reflectance: number?,
}

function BuildKit.part(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	opts: PartOpts?
): BasePart
	local o: PartOpts = opts or {}
	local part = Instance.new(o.Class or "Part") :: BasePart
	part.Name = name
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if o.Shape and part:IsA("Part") then
		part.Shape = o.Shape
	end
	part.Size = size
	part.CFrame = cf
	part.Color = color
	part.Material = o.Material or Enum.Material.SmoothPlastic
	part.Transparency = o.Transparency or 0
	part.Reflectance = o.Reflectance or 0
	local collide = if o.Collide ~= nil then o.Collide else true
	part.CanCollide = collide
	if not collide then
		part.CanTouch = false
		part.CanQuery = false
	end
	if o.Shadow == false then
		part.CastShadow = false
	end
	part.Parent = parent
	return part
end

-- Decorative (non-colliding, no shadow) shorthand
function BuildKit.deco(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	opts: PartOpts?
): BasePart
	local o: PartOpts = opts or {}
	return BuildKit.part(parent, name, size, cf, color, {
		Material = o.Material,
		Transparency = o.Transparency,
		Collide = false,
		Shape = o.Shape,
		Shadow = if o.Shadow ~= nil then o.Shadow else false,
		Class = o.Class,
		Reflectance = o.Reflectance,
	})
end

-- Upright cylinder (Roblox cylinders run along X, so rotate onto Y)
function BuildKit.cylinder(
	parent: Instance,
	name: string,
	height: number,
	diameter: number,
	cf: CFrame,
	color: Color3,
	opts: PartOpts?
): BasePart
	local o: PartOpts = table.clone(opts or {}) :: PartOpts
	o.Shape = Enum.PartType.Cylinder
	return BuildKit.part(
		parent,
		name,
		Vector3.new(height, diameter, diameter),
		cf * CFrame.Angles(0, 0, math.rad(90)),
		color,
		o
	)
end

function BuildKit.ball(
	parent: Instance,
	name: string,
	diameter: number,
	cf: CFrame,
	color: Color3,
	opts: PartOpts?
): BasePart
	local o: PartOpts = table.clone(opts or {}) :: PartOpts
	o.Shape = Enum.PartType.Ball
	return BuildKit.part(parent, name, Vector3.new(diameter, diameter, diameter), cf, color, o)
end

-- Box with rounded vertical edges: a core box plus two slimmer boxes and four corner cylinders.
function BuildKit.roundedBox(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	radius: number,
	opts: PartOpts?
): Model
	local model = Instance.new("Model")
	model.Name = name
	local r = math.min(radius, size.X / 2, size.Z / 2)
	BuildKit.part(model, "CoreX", Vector3.new(size.X - r * 2, size.Y, size.Z), cf, color, opts)
	BuildKit.part(model, "CoreZ", Vector3.new(size.X, size.Y, size.Z - r * 2), cf, color, opts)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			BuildKit.cylinder(
				model,
				"Corner",
				size.Y,
				r * 2,
				cf * CFrame.new(sx * (size.X / 2 - r), 0, sz * (size.Z / 2 - r)),
				color,
				opts
			)
		end
	end
	model.Parent = parent
	return model
end

export type TextOpts = {
	Color: Color3?,
	Background: Color3?,
	Stroke: Color3?,
	StrokeThickness: number?,
	PixelsPerStud: number?,
	Font: Enum.Font?,
	Light: number?,
}

-- Fredoka One label with an ink stroke on one face of a part (house style for signs)
function BuildKit.surfaceText(parent: BasePart, face: Enum.NormalId, text: string, opts: TextOpts?): TextLabel
	local o: TextOpts = opts or {}
	local gui = Instance.new("SurfaceGui")
	gui.Name = "LabelGui"
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = o.PixelsPerStud or 40
	gui.LightInfluence = o.Light or 0
	gui.MaxDistance = 220
	gui.Parent = parent

	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = if o.Background then 0 else 1
	label.BackgroundColor3 = o.Background or Color3.new(1, 1, 1)
	label.Text = text
	label.TextColor3 = o.Color or Color3.new(1, 1, 1)
	label.TextScaled = true
	label.Font = o.Font or Enum.Font.FredokaOne
	label.Parent = gui

	local stroke = Instance.new("UIStroke")
	stroke.Color = o.Stroke or BuildKit.Palette.Ink
	stroke.Thickness = o.StrokeThickness or 3
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Parent = label

	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.06, 0)
	pad.PaddingRight = UDim.new(0.06, 0)
	pad.PaddingTop = UDim.new(0.1, 0)
	pad.PaddingBottom = UDim.new(0.1, 0)
	pad.Parent = label

	return label
end

-- Invisible panel flush on the face of `part` that looks most towards `dir`. Its Front face shows upright text
-- whatever way the part itself was turned or tilted.
function BuildKit.screen(part: BasePart, dir: Vector3): BasePart
	local axes = { part.CFrame.XVector, part.CFrame.YVector, part.CFrame.ZVector }
	local sizes = { part.Size.X, part.Size.Y, part.Size.Z }
	local normal, depth, best = axes[1], sizes[1], -1
	for i, axis in axes do
		local along = axis:Dot(dir)
		if math.abs(along) > best then
			best = math.abs(along)
			normal = if along >= 0 then axis else -axis
			depth = sizes[i]
		end
	end
	local cf = CFrame.lookAlong(part.Position + normal * (depth / 2 + 0.04), normal, Vector3.yAxis)
	local function extent(along: Vector3): number
		local total = 0
		for i, axis in axes do
			total += math.abs(axis:Dot(along)) * sizes[i]
		end
		return total
	end
	return BuildKit.part(
		part,
		"Screen",
		Vector3.new(extent(cf.XVector), extent(cf.YVector), 0.05),
		cf,
		Color3.new(1, 1, 1),
		{ Collide = false, Transparency = 1, Shadow = false }
	)
end

function BuildKit.lighten(c: Color3, amount: number): Color3
	return c:Lerp(Color3.new(1, 1, 1), amount)
end

function BuildKit.darken(c: Color3, amount: number): Color3
	return c:Lerp(Color3.new(0, 0, 0), amount)
end

return BuildKit

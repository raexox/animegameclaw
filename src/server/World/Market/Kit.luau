--!strict
-- Local coordinates for the market. Buildings face local -Z and sit on y = 0.
local BuildKit = require(script.Parent.Parent.BuildKit)
local Kit = {}
local rgb = Color3.fromRGB
Kit.C = {
	Ink = rgb(29, 26, 51), Slate = rgb(68, 69, 102), Tile = rgb(51, 64, 100),
	Lilac = rgb(178, 175, 213), Paver = rgb(210, 207, 230), Pearl = rgb(251, 242, 224),
	Pink = rgb(255, 117, 168), Blossom = rgb(255, 172, 201), Gold = rgb(255, 189, 66),
	Cyan = rgb(90, 246, 235), Red = rgb(209, 58, 54), Wood = rgb(107, 55, 64),
	Leaf = rgb(79, 178, 102), Moss = rgb(56, 135, 94), Water = rgb(58, 193, 213),
}

function Kit.group(parent: Instance, name: string): Folder
	local group = Instance.new("Folder")
	group.Name = name
	group.Parent = parent
	return group
end

function Kit.model(parent: Instance, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

-- Apply different brick patterns to the main surfaces and structural details.
local brickFinishes = {
	shop = {Screen="studchess",Side="stud",Ceiling="studchessbigger",Attic="stud",
		Counter="studchess",Countertop="stud",Slat="studcross",Column="stud",
		Corbel="studcross",Bracket="stud",Slate="studchessbigger",Fascia="stud",
		Hip="stud",Wing="stud"},
	shrine = {Pillar="stud",Plinth="studchess",Bracket="stud",Corbel="studcross",
		Veranda="studchessbigger",Baluster="stud",Rail="studcross",Drum="studchess",
		Transom="stud",Slate="studchessbigger",Fascia="stud",Hip="stud",Wing="stud"},
	lights = {Mast="stud",Stone="studchessbigger",Socket="studchess",Tie="studcross",Cap="stud"},
	bench = {Cedar="studchessbigger",Saddle="studcross",Spine="stud",Leg="stud"},
}

function Kit.textureArchitecture(root: Instance, style: string)
	local finishes = brickFinishes[style]
	assert(finishes, "Unknown architectural texture style")
	for _,part in root:GetDescendants() do
		if (part:IsA("Part") or part:IsA("WedgePart")) and finishes[part.Name] then
			if part.Material == Enum.Material.Plastic or part.Material == Enum.Material.SmoothPlastic then
				part.Material = Enum.Material.Plastic
				part.MaterialVariant = finishes[part.Name]
			end
		end
	end
end

-- Thin trim is visual only. A stud finish uses the same MaterialService variants as testplaza.
function Kit.block(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, finish: string?, solid: boolean?): BasePart
	local p = BuildKit.part(parent, name, size, cf, color, {
		Material = if finish == "Glow" then Enum.Material.Neon else Enum.Material.Plastic,
		Collide = solid == true,
		Shadow = size.Y > 0.6 and finish ~= "Glow",
	})
	if finish and finish ~= "Glow" then p.MaterialVariant = finish end
	p.CanTouch = false
	return p
end

function Kit.sign(parent: Instance, cf: CFrame, width: number, height: number, title: string, color: Color3)
	Kit.block(parent, "Enamel", Vector3.new(width + 0.65, height + 0.65, 0.6), cf, color, "stud")
	local face = Kit.block(parent, "Sign", Vector3.new(width, height, 0.55), cf * CFrame.new(0, 0, -0.15), Kit.C.Ink)
	local label = BuildKit.surfaceText(face, Enum.NormalId.Front, title, {Color = color, PixelsPerStud = 16, StrokeThickness = 2})
	local gui = label.Parent :: SurfaceGui
	gui.MaxDistance = 360
end

function Kit.lantern(parent: Instance, cf: CFrame, color: Color3)
	Kit.block(parent, "Paper", Vector3.new(1.7, 2.3, 1.7), cf, color, "Glow")
	for _, s in {-1, 1} do
		Kit.block(parent, "Lacquer", Vector3.new(1.85, 0.26, 1.85), cf * CFrame.new(0, 1.2*s, 0), Kit.C.Ink)
	end
end

return Kit

--!strict
-- Loads the uploaded Blender art (ArtConfig.Assets) at server start into ReplicatedStorage.ArtKit as clean
-- MeshPart templates, so world builders can clone them. Nothing here depends on the saved Studio place.
--
-- Measured on import: a MeshPart's local frame is Blender (-x, z, y), so the Blender front (-Y) is already
-- local -Z; PivotOffset = the Blender origin relative to the mesh's bbox centre. After that,
-- ArtKit.Place(name, parent, cf) puts the Blender origin on cf with the model's front facing cf's -Z.

local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local ArtConfig = Shared.ArtConfig

local ArtKit = {}

local Templates: { [string]: MeshPart } = {}
local Folder: Folder? = nil

local function loadAsset(asset: ArtConfig.ArtAsset, folder: Folder)
	local model: Instance? = nil
	for attempt = 1, 3 do
		local ok, result = pcall(InsertService.LoadAsset, InsertService, asset.AssetId)
		if ok then
			model = result
			break
		end
		warn(
			("[ArtKit] LoadAsset %s (%d) failed (try %d): %s"):format(
				asset.Name,
				asset.AssetId,
				attempt,
				tostring(result)
			)
		)
		task.wait(attempt)
	end
	if not model then
		return
	end
	for _, d in model:GetDescendants() do
		local centre = asset.Centres[d.Name]
		if d:IsA("MeshPart") and centre then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.Color = Color3.new(1, 1, 1)
			d.Material = Enum.Material.SmoothPlastic
			d.CFrame = CFrame.new()
			d.PivotOffset = CFrame.new(centre[1], -centre[3], -centre[2])
			d.Parent = folder
			Templates[d.Name] = d
		end
	end
	model:Destroy()
end

function ArtKit.Load()
	if Folder then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "ArtKit"
	Folder = folder
	for _, asset in ArtConfig.Assets do
		loadAsset(asset, folder)
	end
	folder.Parent = ReplicatedStorage
end

function ArtKit.Has(name: string): boolean
	return Templates[name] ~= nil
end

export type PlaceOpts = {
	Color: Color3?,
	Collide: boolean?,
	Shadow: boolean?,
	Scale: number?,
	Name: string?,
	Material: Enum.Material?,
}

-- Clone a template, put its Blender origin on cf. Returns nil when the art is missing (callers fall back).
function ArtKit.Place(name: string, parent: Instance, cf: CFrame, opts: PlaceOpts?): MeshPart?
	local template = Templates[name]
	if not template then
		return nil
	end
	local o: PlaceOpts = opts or {}
	local part = template:Clone()
	if o.Scale and o.Scale ~= 1 then
		part.Size *= o.Scale
		part.PivotOffset = part.PivotOffset.Rotation + part.PivotOffset.Position * o.Scale
	end
	if o.Color then
		part.Color = o.Color
	end
	if o.Material then
		part.Material = o.Material
	end
	if o.Collide then
		part.CanCollide = true
		part.CanQuery = true
	end
	if o.Shadow == false then
		part.CastShadow = false
	end
	if o.Name then
		part.Name = o.Name
	end
	part:PivotTo(cf)
	part.Parent = parent
	return part
end

return ArtKit

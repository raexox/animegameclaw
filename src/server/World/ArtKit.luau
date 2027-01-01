--!strict
-- Clean MeshPart templates of the uploaded Blender art (ArtConfig.Assets) in ReplicatedStorage.ArtKit, for world
-- builders to clone. The folder is saved in the place so servers start without waiting on asset downloads;
-- anything missing from it is loaded by id. After re-uploading art, run ArtKit.Refresh() in Edit mode and save.
--
-- Measured on import: a MeshPart's local frame is Blender (-x, z, y), so the Blender front (-Y) is already
-- local -Z; PivotOffset = the Blender origin relative to the mesh's bbox centre. After that,
-- ArtKit.Place(name, parent, cf) puts the Blender origin on cf with the model's front facing cf's -Z.

local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local ArtConfig = Shared.ArtConfig
local MachineConfig = Shared.MachineConfig

local ArtKit = {}

local Templates: { [string]: MeshPart } = {}
local Folder: Folder? = nil

local categories = {
	Pz = "Plaza", Plot = "Plots", Show = "Plots", Atm = "Plots", Elev = "Plots", Ladder = "Plots",
	Fig = "Figures", Case = "DisplayCases", Capsule = "Crates", Cab = "Machines", Claw = "Claw",
}

local function meshFolder(root: Folder, name: string): Folder
	local prefix = name:match("^([^_]+)") or name
	local category = categories[prefix] or "Other"
	local pirate = prefix == "Op" or name:match("^Pirate") ~= nil
	if pirate then
		category = if name:find("Case") or name:find("Showcase") then "DisplayCases"
			elseif name:find("Chest") or name:find("Crate") then "Crates"
			else "Machines"
	end
	local parent = root
	for _, key in (if pirate then { "Rosters", "Pirates", category } else { category }) do
		local child = parent:FindFirstChild(key)
		if not child then
			child = Instance.new("Folder")
			child.Name = key
			child.Parent = parent
		end
		assert(child:IsA("Folder"))
		parent = child
	end
	return parent
end

-- Migrate older flat place files without moving hand-organized subfolders.
function ArtKit.Organize(root: Folder)
	for _, part in root:GetChildren() do
		if part:IsA("MeshPart") then
			part.Parent = meshFolder(root, part.Name)
		end
	end
end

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
			d.Parent = meshFolder(folder, d.Name)
			Templates[d.Name] = d
		end
	end
	model:Destroy()
end

function ArtKit.Load()
	if Folder then
		return
	end
	local saved = ReplicatedStorage:FindFirstChild("ArtKit")
	local folder: Folder = if saved and saved:IsA("Folder") then saved else Instance.new("Folder")
	folder.Name = "ArtKit"
	Folder = folder
	ArtKit.Organize(folder)
	for _, part in folder:GetDescendants() do
		if part:IsA("MeshPart") then
			Templates[part.Name] = part
		end
	end

	local pending = 0
	for _, asset in ArtConfig.Assets do
		if asset.AssetId <= 0 then
			continue
		end
		local complete = true
		for name in asset.Centres do
			complete = complete and Templates[name] ~= nil
		end
		if not complete then
			pending += 1
			task.spawn(function()
				loadAsset(asset, folder)
				pending -= 1
			end)
		end
	end
	while pending > 0 do
		task.wait()
	end
	-- The replacement image is baked for the existing pirate cabinet body's UVs.
	local pirateBody = Templates.Op_CabBody
	if pirateBody then
		pirateBody.TextureID = "rbxassetid://103628199965800"
	end
	-- Keep a single shared body and release obsolete variant-specific templates.
	for _, name in { "Op_Crate", "Op_Crate_Gold", "Op_Crate_Diamond", "Op_Crate_Cosmic" } do
		local old = Templates[name]
		if old then
			Templates[name] = nil
			old:Destroy()
		end
	end
	-- Only the original UV layout uses the old sheet. Keep the embedded
	-- material on replacements, including the two pieces used for opening.
	local legacyCrateMeshes = {
		PirateCrateBody = "rbxassetid://83159826181365",
		PirateChestBaseBody = "rbxassetid://127339992991075",
		PirateChestLidBody = "rbxassetid://137706345126705",
	}
	for name, meshId in legacyCrateMeshes do
		local template = Templates[name]
		if template and template.MeshId == meshId then
			template.TextureID = "rbxassetid://94847131987472"
		end
	end
	folder.Parent = ReplicatedStorage
end

-- EDIT-TIME ONLY: download every asset again, to be saved with the place
function ArtKit.Refresh()
	local saved = ReplicatedStorage:FindFirstChild("ArtKit")
	if saved then
		saved:Destroy()
	end
	Folder = nil
	table.clear(Templates)
	ArtKit.Load()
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
	Transparency: number?,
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
	if o.Transparency then
		part.Transparency = o.Transparency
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

-- Simple placeholder ParticleEmitter aura for non-Normal machine variants (replace/tune VFX freely).
function ArtKit.ApplyVariantAura(target: BasePart, variantId: string?, rate: number?): ParticleEmitter?
	local existing = target:FindFirstChild("VariantAura")
	if existing then
		existing:Destroy()
	end
	local normalized = MachineConfig.NormalizeVariantId(variantId)
	if normalized == "Normal" then
		return nil
	end
	local variant = MachineConfig.Variants[normalized]
	local att = Instance.new("Attachment")
	att.Name = "VariantAura"
	att.Parent = target

	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "VariantAuraParticles"
	emitter.Color = ColorSequence.new(variant.PrimaryColor, variant.AccentColor)
	emitter.LightEmission = 0.65
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(0.5, 0.45),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Lifetime = NumberRange.new(0.65, 1.15)
	emitter.Rate = rate or 14
	emitter.Speed = NumberRange.new(0.6, 1.6)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Acceleration = Vector3.new(0, 1.8, 0)
	emitter.LockedToPart = true
	emitter.Parent = att
	return emitter
end

-- Tints an untextured crate or capsule part to match its machine variant and attaches a placeholder variant aura.
-- Textured crates keep their body colors and receive the aura independently.
function ArtKit.ApplyCrateVariant(part: BasePart, variantId: string?, rate: number?)
	local normalized = MachineConfig.NormalizeVariantId(variantId)
	part:SetAttribute("VariantId", normalized)
	if normalized == "Normal" then
		return
	end
	local variant = MachineConfig.Variants[normalized]
	if not (part:IsA("MeshPart") and part.TextureID ~= "") then
		part.Color = variant.PrimaryColor
		part.Material = Enum.Material.Metal
		part.Reflectance = 0.25
	end
	ArtKit.ApplyVariantAura(part, normalized, rate or 8)
end

-- The textured body stays shared across variants. A separately tinted trim uses the same pivot.
function ArtKit.PlaceCrate(
	baseCrateName: string,
	variantId: string?,
	parent: Instance,
	cf: CFrame,
	opts: PlaceOpts?,
	auraRate: number?
): MeshPart?
	local normalized = MachineConfig.NormalizeVariantId(variantId)
	local part = ArtKit.Place(baseCrateName, parent, cf, opts)
	if part then
		ArtKit.ApplyCrateVariant(part, normalized, auraRate or 8)
		local config = ArtConfig.CrateTrims[baseCrateName]
		if config then
			local variant = MachineConfig.Variants[normalized] or MachineConfig.Variants.Normal
			local color = if normalized == "Normal" then config.NormalColor else variant.PrimaryColor
			local trim = ArtKit.Place(config.Mesh, part, cf, {
				Name = "VariantTrim",
				Color = color,
				Scale = if opts then opts.Scale else nil,
				Material = Enum.Material.Metal,
			})
			if trim then
				trim.Massless = true
				trim.Reflectance = if normalized == "Normal" then 0 else 0.25
				if parent:IsA("Tool") then
					trim.Anchored = false
					local weld = Instance.new("WeldConstraint")
					weld.Part0 = part
					weld.Part1 = trim
					weld.Parent = trim
				end
			end
		end
	end
	return part
end

-- Only display pads need the hinged version. The claw and held item keep
-- their two-piece mesh, and all three forms share the same texture.
function ArtKit.PlaceDisplayCrate(name: string, variantId: MachineConfig.VariantId, model: Model, cf: CFrame): MeshPart?
	if name ~= "PirateCrateBody" or not (Templates.PirateChestBaseBody and Templates.PirateChestLidBody
		and Templates.PirateChestBaseTrim and Templates.PirateChestLidTrim) then
		return ArtKit.PlaceCrate(name, variantId, model, cf, { Name = "BoxBody" }, 10)
	end
	local body = ArtKit.Place("PirateChestBaseBody", model, cf, { Name = "BoxBody" })
	if not body then
		return nil
	end
	ArtKit.ApplyVariantAura(body, variantId, 10)
	local lid = Instance.new("Model")
	lid.Name = "BoxLid"
	ArtKit.Place("PirateChestLidBody", lid, cf)
	local color = if variantId == "Normal"
		then ArtConfig.CrateTrims[name].NormalColor
		else MachineConfig.Variants[variantId].PrimaryColor
	for _, parent in { model, lid } do
		local trim = ArtKit.Place(if parent == lid then "PirateChestLidTrim" else "PirateChestBaseTrim", parent, cf, {
			Name = "VariantTrim",
			Color = color,
			Material = Enum.Material.Metal,
		})
		if trim and variantId ~= "Normal" then
			trim.Reflectance = 0.25
		end
	end
	local hinge = Instance.new("Attachment")
	hinge.Name = "LidHinge"
	hinge.CFrame = body.PivotOffset * CFrame.new(0, 0.176, 0.61)
	hinge.Parent = body
	lid.Parent = model
	return body
end

return ArtKit

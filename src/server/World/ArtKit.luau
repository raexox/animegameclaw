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
	local saved = ReplicatedStorage:FindFirstChild("ArtKit")
	local folder: Folder = if saved and saved:IsA("Folder") then saved else Instance.new("Folder")
	folder.Name = "ArtKit"
	Folder = folder
	for _, part in folder:GetChildren() do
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
	-- Keep a single shared body and release obsolete tier-specific templates.
	for _, name in { "Op_Crate", "Op_Crate_Gold", "Op_Crate_Diamond", "Op_Crate_Cosmic" } do
		local old = Templates[name]
		if old then
			Templates[name] = nil
			old:Destroy()
		end
	end
	for _, name in { "PirateCrateBody", "PirateChestBaseBody", "PirateChestLidBody" } do
		if Templates[name] then
			Templates[name].TextureID = "rbxassetid://94847131987472"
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

-- Simple placeholder ParticleEmitter aura for non-Normal machine tiers (replace/tune VFX freely).
function ArtKit.ApplyTierAura(target: BasePart, tierId: string?, rate: number?): ParticleEmitter?
	local existing = target:FindFirstChild("TierAura")
	if existing then
		existing:Destroy()
	end
	local normalized = MachineConfig.NormalizeTierId(tierId)
	if normalized == "Normal" then
		return nil
	end
	local tier = MachineConfig.Tiers[normalized]
	local att = Instance.new("Attachment")
	att.Name = "TierAura"
	att.Parent = target

	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "TierAuraParticles"
	emitter.Color = ColorSequence.new(tier.PrimaryColor, tier.AccentColor)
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

-- Tints an untextured crate or capsule part to match its machine tier and attaches a placeholder tier aura.
-- Textured crates keep their body colors and receive the aura independently.
function ArtKit.ApplyCrateTier(part: BasePart, tierId: string?, rate: number?)
	local normalized = MachineConfig.NormalizeTierId(tierId)
	part:SetAttribute("TierId", normalized)
	if normalized == "Normal" then
		return
	end
	local tier = MachineConfig.Tiers[normalized]
	if not (part:IsA("MeshPart") and part.TextureID ~= "") then
		part.Color = tier.PrimaryColor
		part.Material = Enum.Material.Metal
		part.Reflectance = 0.25
	end
	ArtKit.ApplyTierAura(part, normalized, rate or 8)
end

-- The textured body stays shared across tiers. A separately tinted trim uses the same pivot.
function ArtKit.PlaceCrate(
	baseCrateName: string,
	tierId: string?,
	parent: Instance,
	cf: CFrame,
	opts: PlaceOpts?,
	auraRate: number?
): MeshPart?
	local normalized = MachineConfig.NormalizeTierId(tierId)
	local part = ArtKit.Place(baseCrateName, parent, cf, opts)
	if part then
		ArtKit.ApplyCrateTier(part, normalized, auraRate or 8)
		local config = ArtConfig.CrateTrims[baseCrateName]
		if config then
			local tier = MachineConfig.Tiers[normalized] or MachineConfig.Tiers.Normal
			local color = if normalized == "Normal" then config.NormalColor else tier.PrimaryColor
			local trim = ArtKit.Place(config.Mesh, part, cf, {
				Name = "TierTrim",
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
function ArtKit.PlaceDisplayCrate(name: string, tierId: MachineConfig.TierId, model: Model, cf: CFrame): MeshPart?
	if name ~= "PirateCrateBody" or not (Templates.PirateChestBaseBody and Templates.PirateChestLidBody
		and Templates.PirateChestBaseTrim and Templates.PirateChestLidTrim) then
		return ArtKit.PlaceCrate(name, tierId, model, cf, { Name = "BoxBody" }, 10)
	end
	local body = ArtKit.Place("PirateChestBaseBody", model, cf, { Name = "BoxBody" })
	if not body then
		return nil
	end
	ArtKit.ApplyTierAura(body, tierId, 10)
	local lid = Instance.new("Model")
	lid.Name = "BoxLid"
	ArtKit.Place("PirateChestLidBody", lid, cf)
	local color = if tierId == "Normal" then ArtConfig.CrateTrims[name].NormalColor else MachineConfig.Tiers[tierId].PrimaryColor
	for _, parent in { model, lid } do
		local trim = ArtKit.Place(if parent == lid then "PirateChestLidTrim" else "PirateChestBaseTrim", parent, cf, {
			Name = "TierTrim",
			Color = color,
			Material = Enum.Material.Metal,
		})
		if trim and tierId ~= "Normal" then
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

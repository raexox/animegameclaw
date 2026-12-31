--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Shared = ReplicatedStorage.Shared
local C = require(Shared.FwjelaaUI.FwjelaaUIComponents)
local Icons = require(Shared.FwjelaaUI.FwjelaaUIIcons)
local Theme = require(Shared.FwjelaaUI.FwjelaaUITheme)
local Figures = require(Shared.Modules.FigureConfig)
local ArtConfig = require(Shared.Modules.ArtConfig)

local Art = {}
local hex = Color3.fromHex
local white = Color3.new(1, 1, 1)

local function frame(parent: Instance, name: string, size: UDim2): Frame
	local root = Instance.new("Frame")
	root.Name = name
	root.Size = size
	root.BackgroundTransparency = 1
	root.Parent = parent
	return root
end

Art.frame = frame

function Art.fill(object: GuiObject, top: Color3, bottom: Color3, radius: number): UIGradient
	object.BackgroundTransparency = 0
	object.BackgroundColor3 = white
	C.corner(object, UDim.new(0, radius))
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Color = ColorSequence.new(top, bottom)
	gradient.Parent = object
	return gradient
end

function Art.gloss(object: GuiObject, radius: number, strength: number)
	local light = frame(object, "Gloss", UDim2.fromScale(1, 1))
	light.ZIndex = 2
	local g = Art.fill(light, white, white, radius)
	local point = NumberSequenceKeypoint.new
	g.Transparency = NumberSequence.new({
		point(0, 1-strength), point(.45, 1-strength*.4), point(1, 1),
	})
end

function Art.sweep(object: GuiObject, radius: number): UIGradient
	local light = frame(object, "Sweep", UDim2.fromScale(1, 1))
	light.ZIndex = 7
	local g = Art.fill(light, white, white, radius)
	g.Rotation = 23
	g.Offset = Vector2.new(-1.4, 0)
	local point = NumberSequenceKeypoint.new
	g.Transparency = NumberSequence.new({
		point(0, 1), point(.33, 1), point(.46, .84), point(.495, .62),
		point(.53, .86), point(.63, 1), point(1, 1),
	})
	return g
end

function Art.spark(parent: GuiObject, x: number, y: number, size: number, eightPoint: boolean?)
	local glint = frame(parent, "Spark", UDim2.fromOffset(size, size))
	glint.AnchorPoint = Vector2.new(.5,.5)
	glint.Position = UDim2.fromScale(x,y)
	glint.ZIndex = 9
	local image = Instance.new("ImageLabel")
	image.Name = "StarImage"
	image.BackgroundTransparency = 1
	image.AnchorPoint = Vector2.new(.5, .5)
	image.Position = if eightPoint then UDim2.fromScale(.5, .48) else UDim2.fromScale(.56, .40)
	image.Size = if eightPoint then UDim2.fromScale(2.2, 1.75) else UDim2.fromScale(2, 2)
	image.Image = if eightPoint then "rbxassetid://116422749840594" else "rbxassetid://130378599314196"
	image.ScaleType = Enum.ScaleType.Fit
	image.Parent = glint
	return glint
end

-- The thin highlight travels within the rounded surface. No moving mask or tiled texture.
function Art.hover(surface: GuiObject, image: GuiObject, stroke: UIStroke, radius: number, focus: GuiButton?)
	local scale = Instance.new("UIScale")
	scale.Parent = image
	local sweep = Art.sweep(surface, radius)
	local color, angle = stroke.Color, image.Rotation
	local function change(on: boolean)
		TweenService:Create(stroke, TweenInfo.new(.16), { Color = if on then white else color }):Play()
		local bounce = on and not Theme.isReducedMotion()
		local pop = TweenInfo.new(.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		TweenService:Create(scale, pop, { Scale = if bounce then 1.1 else 1 }):Play()
		TweenService:Create(image, pop, { Rotation = if bounce then angle + 7 else angle }):Play()
		if bounce then
			sweep.Offset = Vector2.new(-1.4, 0)
			TweenService:Create(sweep, TweenInfo.new(.68, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ Offset = Vector2.new(1.4, 0) }):Play()
		end
	end
	surface.MouseEnter:Connect(function() change(true) end)
	surface.MouseLeave:Connect(function() change(false) end)
	if focus then
		focus.SelectionGained:Connect(function() change(true) end)
		focus.SelectionLost:Connect(function() change(false) end)
	end
end

-- Reuse the meshes and pivot offsets from the plot. Future figures without
-- art fall back to the offer's own icon.
local function modelPreview(parent: GuiObject, figureId: string?, tint: Color3): boolean
	local kit = ReplicatedStorage:FindFirstChild("ArtKit")
	if not kit then return false end
	local figure = if figureId then Figures.GetById(figureId) else nil
	local art = if figureId then ArtConfig.Figures[figureId] else nil
	if figureId and (not figure or not art) then return false end
	local model = Instance.new("Model")
	local function mesh(name: string, color: Color3?)
		local source = kit:FindFirstChild(name, true)
		if source and source:IsA("MeshPart") then
			local part = source:Clone()
			part:PivotTo(CFrame.identity)
			part.Anchored = true
			if color then part.Color = color end
			part.Parent = model
		end
	end
	if figure and art then
		mesh("Fig_Chibi")
		mesh("Fig_ChibiHair", art.Hair)
		mesh("Fig_ChibiOutfit", figure.AccentColor)
		mesh("Fig_Stand", tint)
	else
		mesh("PirateCrateBody")
		mesh("PirateCrateTrim", tint)
	end
	if #model:GetChildren() == 0 then model:Destroy() return false end
	local view = Instance.new("ViewportFrame")
	view.Name = "Preview"
	view.Size = UDim2.fromScale(1, 1)
	view.BackgroundTransparency = 1
	view.Ambient = hex("#DDD9FF")
	view.LightColor = hex("#FFF1D3")
	view.LightDirection = Vector3.new(-.5, -1, 1)
	view.Parent = parent
	model.Parent = view
	local camera = Instance.new("Camera")
	local box, size = model:GetBoundingBox()
	camera.FieldOfView = 32
	local direction = if figure then Vector3.new(.32, .16, -1) else Vector3.new(.54, .4, -1)
	local distance = if figure then size.Y * 1.82 else size.X * 2.42
	camera.CFrame = CFrame.lookAt(box.Position + direction.Unit * distance, box.Position)
	camera.Parent = view
	view.CurrentCamera = camera
	return true
end

-- Source canvas and visible bounds in pixels, measured before Roblox resizes the PNGs.
local function iconArt(image: string, w: number, h: number, x: number, y: number, width: number, height: number)
	return {
		image = image,
		aspect = width / height,
		center = Vector2.new((x + width / 2) / w, (y + height / 2) / h),
		size = UDim2.fromScale(w / width, h / height),
	}
end

local shopIcons = {
	Limited = iconArt("rbxassetid://97942105737640", 1029, 960, 250, 195, 674, 668),
	Figures = iconArt("rbxassetid://83454194251134", 864, 1140, 240, 161, 398, 814),
	Bundles = iconArt("rbxassetid://123307641048247", 1065, 928, 278, 244, 568, 537),
	Passes = iconArt("rbxassetid://97795669729631", 1034, 960, 202, 228, 615, 481),
	Tokens = iconArt(assert(Icons.get("token")), 256, 256, 70, 16, 115, 223),
	Cash = iconArt(assert(Icons.get("cash")), 256, 256, 21, 52, 215, 152),
	Blueprints = iconArt("rbxassetid://82690773319929", 1024, 1024, 108, 112, 808, 817),
	Skip = iconArt("rbxassetid://125066972883340", 1024, 971, 106, 96, 861, 821),
	Potions = iconArt("rbxassetid://78170715952074", 978, 1024, 110, 120, 754, 754),
	Codes = iconArt("rbxassetid://71986411353430", 1141, 864, 141, 264, 773, 432),
}

-- Resolve the catalog's icon names here so tabs, pack contents and offers use the same art.
local catalogIcons: { [string]: string } = {
	calendar = "Limited", star = "Figures", gift = "Bundles", crown = "Passes",
	token = "Tokens", cash = "Cash", plan = "Blueprints", rebirth = "Skip",
	potion = "Potions", codes = "Codes",
}

function Art.shopIcon(parent: GuiObject, key: string, size: UDim2, position: UDim2): GuiObject
	local spec = shopIcons[catalogIcons[key] or key]
	if not spec then
		local icon = Icons.make(key, size)
		icon.AnchorPoint = Vector2.new(.5, .5)
		icon.Position = position
		icon.ZIndex = 3
		icon.Parent = parent
		return icon
	end
	local badge = frame(parent, "Icon", size)
	badge.AnchorPoint = Vector2.new(.5, .5)
	badge.Position = position
	badge.ZIndex = 3
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.AspectRatio = spec.aspect
	ratio.Parent = badge

	-- Only transparent margins extend beyond the badge, so hover pivots around the artwork.
	local drawing = Instance.new("ImageLabel")
	drawing.Name = "Art"
	drawing.BackgroundTransparency = 1
	drawing.AnchorPoint = spec.center
	drawing.Position = UDim2.fromScale(.5, .5)
	drawing.Size = spec.size
	drawing.Image = spec.image
	drawing.Parent = badge
	return badge
end

function Art.showcase(parent: Frame, key: string, tint: Color3, figureId: string?, copies: number)
	local stage = frame(parent, "Showcase", UDim2.new())
	stage.AnchorPoint = Vector2.new(.5, .5)
	stage.ZIndex = 3
	local rays = C.Sunburst({ parent = stage, size = UDim2.fromScale(1.3, 1.3), rays = 14, spin = false,
		color = tint, transparency = .46 })
	local hero = frame(stage, "Prize", UDim2.fromScale(1, 1))
	hero.AnchorPoint = Vector2.new(.5, .5)
	hero.Position = UDim2.fromScale(.5, .5)
	hero.ZIndex = 3
	if not ((figureId or key == "chest") and modelPreview(hero, figureId, tint)) then
		for i = 1, copies do
			local offset = i - (copies+1)/2
			local fraction = if copies == 1 then .76 else .57
			local object = Art.shopIcon(hero, if key == "chest" then "gift" else key,
				UDim2.fromScale(fraction, fraction), UDim2.fromScale(.5 + offset * .23, if offset ~= 0 then .46 else .5))
			object.Rotation = offset * 19
			object.ZIndex = if offset == 0 then 4 else 3
		end
	end
	local star = Art.spark(stage, .17, .27, 32)
	local secondStar = Art.spark(stage, .84, .64, 22, true)
	return stage, hero, rays.spinner, star, secondStar
end

return Art

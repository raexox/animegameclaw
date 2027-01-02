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

-- Animate the artwork without moving its layout slot or changing the hit target.
function Art.hover(surface: GuiObject, image: GuiObject, focus: GuiButton?, growth: number?, lift: number?)
	local scale = Instance.new("UIScale")
	scale.Parent = image
	local position = image.Position
	local hovering, selected = false, false
	local scaleTween: Tween? = nil
	local positionTween: Tween? = nil
	local function change()
		if scaleTween then scaleTween:Cancel() end
		if positionTween then positionTween:Cancel() end
		local bounce = (hovering or selected) and not Theme.isReducedMotion()
		local pop = TweenInfo.new(.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		scaleTween = TweenService:Create(scale, pop, { Scale = if bounce then growth or 1.10 else 1 })
		positionTween = TweenService:Create(image, pop, {
			Position = if bounce then position + UDim2.fromOffset(0, -(lift or 5)) else position,
		})
		scaleTween:Play()
		positionTween:Play()
	end
	surface.MouseEnter:Connect(function() hovering = true change() end)
	surface.MouseLeave:Connect(function() hovering = false change() end)
	if focus then
		focus.SelectionGained:Connect(function() selected = true change() end)
		focus.SelectionLost:Connect(function() selected = false change() end)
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
	StrongClaw = iconArt("rbxassetid://81022263500798", 1024, 1024, 162, 54, 700, 919),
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

-- Center the tab on the main symbol. The attached clock and discount tag sit off-axis.
local tabCenters: { [string]: Vector2 } = {
	Limited = Vector2.new(474 / 1029, 527 / 960),
	Bundles = Vector2.new(504.5 / 1065, 463 / 928),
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
	ratio.AspectType = Enum.AspectType.FitWithinMaxSize
	ratio.Parent = badge

	-- Keep the artwork's focal point fixed as the badge grows on hover.
	local drawing = Instance.new("ImageLabel")
	drawing.Name = "Art"
	drawing.BackgroundTransparency = 1
	drawing.AnchorPoint = tabCenters[key] or spec.center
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
	return stage, hero, rays.spinner
end

return Art

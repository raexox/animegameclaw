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
local ink = hex("#09071C")

local function frame(parent: Instance, name: string, size: UDim2): Frame
	local root = Instance.new("Frame")
	root.Name = name
	root.Size = size
	root.BackgroundTransparency = 1
	root.Parent = parent
	return root
end

local function potion(size: number): Frame
	local bottle = Instance.new("Frame")
	bottle.Name = "Potion"
	bottle.BackgroundTransparency = 1
	bottle.Size = UDim2.fromOffset(size, size)
	local function part(name: string, x: number, y: number, w: number, h: number, radius: number, color: string)
		local piece = frame(bottle, name, UDim2.fromScale(w, h))
		piece.Position = UDim2.fromScale(x, y)
		piece.BackgroundColor3 = Color3.fromHex(color)
		piece.BackgroundTransparency = 0
		C.corner(piece, UDim.new(radius, 0))
	end
	part("Glass", .12, .23, .76, .76, .5, "#142143")
	part("Neck", .30, .04, .40, .32, .2, "#142143")
	part("Cork", .37, .03, .26, .15, .18, "#FFBE67")
	part("Inner", .18, .29, .64, .64, .5, "#B1E9FF")
	part("Rim", .31, .19, .38, .12, .4, "#EFFCFF")
	part("Liquid", .22, .42, .56, .46, .5, "#DE286C")
	part("Surface", .23, .42, .54, .19, .5, "#FF86BB")
	part("Glint", .27, .38, .11, .17, .5, "#FFFFFF")
	return bottle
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
		point(0, 1-strength), point(.09, 1-strength*.5), point(.46, 1-strength*.32),
		point(.47, 1), point(.9, 1), point(1, 1-strength*.4),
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

function Art.spark(parent: GuiObject, x: number, y: number, size: number)
	local glint = frame(parent, "Spark", UDim2.fromOffset(size, size))
	glint.AnchorPoint = Vector2.new(.5,.5)
	glint.Position = UDim2.fromScale(x,y)
	glint.ZIndex = 9
	for _, angle in {0,90,45} do
		local shape = frame(glint, "Flare", if angle == 45 then UDim2.fromScale(.31,.31) else UDim2.fromScale(.10,1))
		shape.AnchorPoint = Vector2.new(.5,.5)
		shape.Position = UDim2.fromScale(.5,.5)
		shape.Rotation = angle
		shape.BorderSizePixel = 0
		shape.BackgroundTransparency = 0
		shape.BackgroundColor3 = white
		if angle ~= 45 then
			local fade = Instance.new("UIGradient")
			fade.Rotation = 90
			fade.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0,1), NumberSequenceKeypoint.new(.4,0),
				NumberSequenceKeypoint.new(.6,0), NumberSequenceKeypoint.new(1,1),
			})
			fade.Parent = shape
		end
	end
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

local function blueprint(size: number): Frame
	local art = Instance.new("Frame")
	art.Name = "Blueprint"
	art.BackgroundTransparency = 1
	art.Size = UDim2.fromOffset(size, size)
	local paper = frame(art, "Plan", UDim2.fromScale(.71, .85))
	paper.Position = UDim2.fromScale(.14, .08)
	Art.fill(paper, hex("#17CCFF"), hex("#2026AD"), 5)
	C.outline(paper, 3, ink)
	for i = 1, 5 do
		for _, vertical in { true, false } do
			local line = frame(paper, "Grid", if vertical then UDim2.new(0, 1, 1, 0) else UDim2.new(1, 0, 0, 1))
			line.Position = if vertical then UDim2.fromScale(i/6, 0) else UDim2.fromScale(0, i/6)
			line.BackgroundTransparency = .7
			line.BackgroundColor3 = white
		end
	end
	local claw = Icons.make("claw", UDim2.fromScale(.86, .86))
	claw.AnchorPoint = Vector2.new(.5, .5)
	claw.Position = UDim2.fromScale(.5, .5)
	claw.Parent = paper
	for _, y in { .04, .84 } do
		local roll = frame(art, "Roll", UDim2.fromScale(.87, .14))
		roll.Position = UDim2.fromScale(.06, y)
		Art.fill(roll, white, hex("#5AB1FF"), 12)
		C.outline(roll, 2, ink)
	end
	return art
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

function Art.icon(parent: GuiObject, key: string, size: number, x: number, y: number): GuiObject
	local art = if key == "potion" then potion(size) elseif key == "plan" then blueprint(size)
		else Icons.make(key, UDim2.fromOffset(size, size))
	if key == "potion" or key == "plan" then
		Instance.new("UIAspectRatioConstraint", art)
	end
	art.AnchorPoint = Vector2.new(.5, .5)
	art.Position = UDim2.fromScale(x, y)
	art.ZIndex = 3
	art.Parent = parent
	return art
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
			local object = Art.icon(hero, if key == "chest" then "gift" else key, 100,
				.5 + offset * .23, if copies > 1 and offset ~= 0 then .46 else .5)
			local fraction = if copies == 1 then .76 else .57
			object.Size = UDim2.fromScale(fraction, fraction)
			object.Rotation = if copies == 1 then -10 else offset * 19
			object.ZIndex = if offset == 0 then 4 else 3
		end
	end
	local star = Art.spark(stage, .17, .27, 32)
	Art.spark(stage, .84, .64, 22)
	return stage, hero, rays.spinner, star
end

return Art

--!strict
-- The hotbar and expanded backpack share a slot design and use the actual held meshes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MachineConfig = require(ReplicatedStorage:WaitForChild("Shared")).MachineConfig

local View = {}
local WHITE = Color3.new(1, 1, 1)
local INK = Color3.fromRGB(10, 12, 16)
local PANEL = Color3.fromRGB(26, 29, 34)
local FACE = Color3.fromRGB(22, 25, 29)
local GAP = 5
local HEADER = 41
local PAD = 6
local TOP = 42

local function round(obj: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = obj
end

local function outline(obj: GuiObject, thickness: number, color: Color3): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.Parent = obj
	return stroke
end

local function frame(parent: Instance, name: string, alpha: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BorderSizePixel = 0
	f.BackgroundColor3 = PANEL
	f.BackgroundTransparency = alpha
	f.Parent = parent
	return f
end

local function button(parent: Instance, name: string): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.AutoButtonColor = false
	b.BackgroundColor3 = FACE
	b.BackgroundTransparency = 0.26
	b.BorderSizePixel = 0
	b.Text = ""
	b.Font = Enum.Font.GothamBold
	b.TextSize = 15
	b.TextColor3 = WHITE
	round(b, 8)
	b.Parent = parent
	return b
end

local function label(parent: Instance, name: string, size: number): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.GothamBold
	l.Text = ""
	l.TextColor3 = WHITE
	l.TextSize = size
	l.ZIndex = 3
	outline(l, 1.5, INK)
	l.Parent = parent
	return l
end

local FILTER_ICONS = {
	["All Items"] = { image = "rbxassetid://106421959968363", scale = 1.5, offsetX = 0.04 },
	["Display Cases"] = { image = "rbxassetid://129561593742752", scale = 1.1, offsetX = 0 },
	["Crates"] = { image = "rbxassetid://80338480833038", scale = 1.7, offsetX = 0.04 },
	["Storage"] = { image = "rbxassetid://110681133054258", scale = 1.2, offsetX = 0 },
}

local function filterIcon(parent: GuiButton, name: string)
	local spec = FILTER_ICONS[name]
	local background = frame(parent, "IconBackground", 1)
	background.Size = UDim2.fromScale(0.8, 0.8)
	background.Position = UDim2.fromScale(0.1, 0.1)
	background.ClipsDescendants = true
	round(background, 5)
	local image = Instance.new("ImageLabel")
	image.Name = "Icon"
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.Position = UDim2.fromScale(0.5 + spec.offsetX, 0.5)
	image.Size = UDim2.fromScale(spec.scale, spec.scale)
	image.BackgroundTransparency = 1
	image.Image = spec.image
	image.ScaleType = Enum.ScaleType.Fit
	image.Parent = background
end

-- A static, tightly framed preview. Copy only visual geometry, in the handle's local
-- coordinates, so switching between the hand and Backpack never turns the thumbnail.
local function preview(parent: GuiButton, tool: Tool): ViewportFrame?
	local handle = tool:FindFirstChild("Handle")
	if not handle or not handle:IsA("BasePart") then return nil end
	local world = Instance.new("Model")
	for _, source in tool:GetDescendants() do
		if not source:IsA("BasePart") or source.Transparency >= 1 or not source.Archivable then continue end
		local part = source:Clone()
		for _, child in part:GetChildren() do
			if not (child:IsA("SurfaceAppearance") or child:IsA("DataModelMesh") or child:IsA("Decal")) then
				child:Destroy()
			end
		end
		part.Anchored = true
		part.LocalTransparencyModifier = 0
		part.CFrame = handle.CFrame:ToObjectSpace(source.CFrame)
		part.Parent = world
	end
	if not world:FindFirstChildWhichIsA("BasePart") then
		world:Destroy()
		return nil
	end
	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "Model"
	viewport.BackgroundTransparency = 1
	viewport.Size = UDim2.fromScale(1, 0.81)
	viewport.Position = UDim2.fromScale(0, 0.185)
	viewport.Ambient = Color3.fromRGB(190, 193, 202)
	viewport.LightColor = Color3.fromRGB(255, 249, 238)
	local isCase = tool:GetAttribute("IsDisplayCase")
	local direction = if isCase then Vector3.new(-0.26, 0.1, -1) else Vector3.new(-0.5, 0.34, -1)
	viewport.LightDirection = (-direction + Vector3.new(0.45, -1, 0)).Unit
	local camera = Instance.new("Camera")
	camera.FieldOfView = 28
	local center = world:GetBoundingBox().Position
	local view = CFrame.lookAt(center, center - direction)
	local tangent = math.tan(math.rad(camera.FieldOfView / 2))
	local distance = 0
	for _, part in world:GetChildren() do
		if not part:IsA("BasePart") then continue end
		local half = part.Size * 0.5
		local localCF = view:ToObjectSpace(part.CFrame)
		for x = -1, 1, 2 do
			for y = -1, 1, 2 do
				for z = -1, 1, 2 do
					local v = localCF * Vector3.new(half.X * x, half.Y * y, half.Z * z)
					distance = math.max(distance, v.Z + math.max(math.abs(v.X) * 0.81, math.abs(v.Y)) / tangent)
				end
			end
		end
	end
	camera.CFrame = view * CFrame.new(0, 0, distance * 1.015)
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	world.Parent = viewport
	viewport.Parent = parent
	return viewport
end

function View.build(playerGui: PlayerGui)
	local gui = Instance.new("ScreenGui")
	gui.Name = "ClawanimeBackpack"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 19
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.SafeAreaCompatibility = Enum.SafeAreaCompatibility.None
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local dismiss = frame(gui, "Dismiss", 1)
	dismiss.Size = UDim2.fromScale(1, 1)
	dismiss.InputSink = Enum.InputSink.All
	dismiss.Visible = false
	local panel = frame(gui, "Inventory", 0.24)
	panel.Visible = false
	panel.Active = true
	panel.ZIndex = 2
	round(panel, 9)
	local storage = label(panel, "Storage", 15)
	storage.TextXAlignment = Enum.TextXAlignment.Left
	storage.Position = UDim2.fromOffset(13, 0)
	storage.Size = UDim2.new(0.5, -14, 0, HEADER)
	storage.TextScaled = true
	local storageTextSize = Instance.new("UITextSizeConstraint")
	storageTextSize.MaxTextSize = 15
	storageTextSize.Parent = storage
	local search = Instance.new("TextBox")
	search.Name = "Search"
	search.ClearTextOnFocus = false
	search.PlaceholderText = "Search"
	search.PlaceholderColor3 = Color3.fromRGB(184, 188, 195)
	search.Text = ""
	search.TextXAlignment = Enum.TextXAlignment.Left
	search.TextColor3 = WHITE
	search.Font = Enum.Font.GothamMedium
	search.TextSize = 14
	search.AnchorPoint = Vector2.new(1, 0)
	search.Position = UDim2.new(1, -PAD, 0, 5)
	search.BackgroundColor3 = INK
	search.BackgroundTransparency = 0.33
	search.ClipsDescendants = true
	round(search, 5)
	outline(search, 1, WHITE).Transparency = 0.76
	local inset = Instance.new("UIPadding")
	inset.PaddingLeft = UDim.new(0, 9)
	inset.PaddingRight = UDim.new(0, 7)
	inset.Parent = search
	search.Parent = panel
	local best = button(panel, "EquipBest")
	best.Text = "Equip Best"
	best.AutoButtonColor = true
	best.AnchorPoint = Vector2.new(1, 0)
	best.Position = UDim2.new(1, 0, 0, -TOP)
	best.Size = UDim2.fromOffset(112, TOP - GAP)
	outline(best, 1.25, INK)
	local grid = Instance.new("ScrollingFrame")
	grid.Name = "Items"
	grid.BackgroundTransparency = 1
	grid.BorderSizePixel = 0
	grid.Position = UDim2.fromOffset(0, HEADER - 4)
	grid.Size = UDim2.new(1, 0, 1, -HEADER + 4)
	grid.CanvasSize = UDim2.new()
	grid.ScrollBarThickness = 3
	grid.ScrollBarImageColor3 = WHITE
	grid.ScrollingDirection = Enum.ScrollingDirection.Y
	grid.Parent = panel
	local empty = label(panel, "Empty", 14)
	empty.Size = UDim2.new(1, -20, 1, -HEADER)
	empty.Position = UDim2.fromOffset(10, HEADER)
	empty.TextWrapped = true
	empty.TextColor3 = Color3.fromRGB(222, 228, 237)
	local bar = frame(gui, "Hotbar", 1)
	bar.ZIndex = 3
	local toggle = button(gui, "Backpack")
	toggle.ZIndex = 3
	toggle.BackgroundColor3 = PANEL
	toggle.BackgroundTransparency = 0.24
	filterIcon(toggle, "Storage")
	local tabs: {TextButton} = {}
	for _, name in { "All Items", "Display Cases", "Crates" } do
		local tab = button(panel, name)
		tab.BackgroundColor3 = PANEL
		tab.BackgroundTransparency = 0.24
		filterIcon(tab, name)
		local stroke = outline(tab, 3, WHITE)
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		table.insert(tabs, tab)
	end
	local tip = label(gui, "Tooltip", 14)
	tip.Visible = false
	tip.ZIndex = 8
	tip.BackgroundColor3 = INK
	tip.BackgroundTransparency = 0.08
	tip.AnchorPoint = Vector2.new(0.5, 1)
	tip.AutomaticSize = Enum.AutomaticSize.X
	tip.Size = UDim2.fromOffset(0, 32)
	round(tip, 7)
	local tipPad = Instance.new("UIPadding")
	tipPad.PaddingLeft = UDim.new(0, 11)
	tipPad.PaddingRight = UDim.new(0, 11)
	tipPad.Parent = tip
	gui.Parent = playerGui
	local hud = playerGui:FindFirstChild("ClawanimeHUD")
	local wallet = hud and hud:FindFirstChild("Wallet")
	local money = wallet and wallet:FindFirstChild("Money")
	return {
		Gui = gui, Panel = panel, Dismiss = dismiss, Grid = grid, Bar = bar, Toggle = toggle,
		Search = search, Storage = storage, Empty = empty, Best = best, Tabs = tabs, Tip = tip,
		Money = if money and money:IsA("GuiObject") then money else nil,
	}
end

export type Refs = typeof(View.build(nil :: any))

function View.showTip(refs: Refs, target: GuiObject, name: string)
	local tip = refs.Tip
	tip.Text = name
	tip.Visible = true
	local at = target.AbsolutePosition - refs.Gui.AbsolutePosition
	local margin = math.min(refs.Gui.AbsoluteSize.X / 2, tip.AbsoluteSize.X / 2 + 6)
	local x = math.clamp(at.X + target.AbsoluteSize.X / 2, margin, refs.Gui.AbsoluteSize.X - margin)
	local y = if at.Y < 40 then at.Y + target.AbsoluteSize.Y + 38 else at.Y - 6
	tip.Position = UDim2.fromOffset(x, y)
end

-- Grid cells only allocate a camera and geometry while they are in view.
function View.cell(parent: Instance, tool: Tool)
	local root = button(parent, "Slot")
	local stroke = outline(root, 3.5, WHITE)
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Enabled = false
	local title = label(root, "Variant", 11)
	local key = label(root, "Number", 14)
	local count = label(root, "Count", 14)
	local variant = MachineConfig.Variants[MachineConfig.NormalizeVariantId(tool:GetAttribute("VariantId"))]
	if tool:GetAttribute("IsFigureBox") or tool:GetAttribute("IsDisplayCase") then
		title.Text = variant.DisplayName
		title.TextColor3 = variant.PrimaryColor
	end
	title.TextScaled = true
	local constraint = Instance.new("UITextSizeConstraint")
	constraint.MaxTextSize = 14
	constraint.Parent = title
	key.TextXAlignment = Enum.TextXAlignment.Left
	key.Position = UDim2.fromOffset(4, 4)
	key.Size = UDim2.fromScale(0.3, 0.26)
	count.TextXAlignment = Enum.TextXAlignment.Right
	count.Position = UDim2.new(0, -4, 0.74, -1)
	count.Size = UDim2.fromScale(1, 0.26)
	return {
		Root = root, Tool = tool, Stroke = stroke, Key = key, Title = title, Count = count,
		Model = nil :: ViewportFrame?, Hovered = false,
	}
end

export type Cell = typeof(View.cell(nil :: any, nil :: any))

function View.highlight(cell: Cell)
	local selected = cell.Tool.Parent == game:GetService("Players").LocalPlayer.Character
	cell.Stroke.Enabled = selected or cell.Hovered
	cell.Stroke.Thickness = if selected then 3.5 else 1.5
	cell.Stroke.Transparency = if selected then 0 else 0.32
	cell.Root.ZIndex = if selected then 2 else 1
end

function View.paint(cell: Cell, size: number, index: number?, open: boolean, visible: boolean)
	local tool = cell.Tool
	cell.Root.Size = UDim2.fromOffset(size, size)
	cell.Root.BackgroundTransparency = if open then 0.11 else 0.29
	cell.Key.Text = if index then tostring(index % 10) else ""
	local fontSize = math.clamp(math.round(size * 0.22), 12, 18)
	cell.Key.TextSize = fontSize
	cell.Count.TextSize = fontSize
	local count = tool:GetAttribute("Count") or 1
	cell.Count.Text = if tool:GetAttribute("IsFigureBox") or count > 1 then "x" .. tostring(count) else ""
	local offset = if index then fontSize - 2 else 1
	cell.Title.Position = UDim2.fromOffset(offset, 0)
	cell.Title.Size = UDim2.new(1, -offset - 2, 0.205, 0)
	View.highlight(cell)
	if visible and not cell.Model then
		cell.Model = preview(cell.Root, tool)
		if not cell.Model and not tool:GetAttribute("VariantId") then
			cell.Title.Text = tool.Name
			cell.Title.Position = UDim2.fromScale(0.04, 0.3)
			cell.Title.Size = UDim2.fromScale(0.92, 0.5)
		end
	elseif not visible and cell.Model then
		cell.Model:Destroy()
		cell.Model = nil
	end
end

function View.layout(refs: Refs, count: number, touch: boolean)
	local area = refs.Gui.AbsoluteSize
	local w, h = math.max(260, area.X), math.max(180, area.Y)
	local gap = GAP
	local size = math.clamp(math.floor(math.min(w / 17, h / 11)), 48, 78)
	local step = size + gap
	local toggleSize = math.floor(size * 0.8)
	-- In portrait, keep the whole row above the wallet, thumbstick and jump target.
	local narrow = w < 600 and h >= 370
	local money = refs.Money
	local left = 12
	if not narrow and money then left = math.ceil(money.AbsolutePosition.X + money.AbsoluteSize.X) + 12 end
	local right = w - (if touch and not narrow then 106 else 12) - toggleSize - 9
	local capacity = math.clamp(math.floor((right - left + gap) / step), 1, 10)
	local width = math.max(0, math.min(count, capacity) * step - gap)
	local bottom = if narrow then math.min(112, math.max(14, h - 270)) elseif touch then 14 else 9
	local center = math.floor(w / 2)
	local barCenter = if narrow and count > 0 then center - math.ceil((toggleSize + 9) / 2) else center
	local y = h - bottom - size
	refs.Bar.Size = UDim2.fromOffset(width, size)
	local start = math.clamp(barCenter - math.floor(width / 2), left, math.max(left, right - width))
	refs.Bar.Position = UDim2.fromOffset(start, y)
	refs.Toggle.Size = UDim2.fromOffset(toggleSize, toggleSize)
	local toggleX = if count > 0 then start + width + 9 else center - math.floor(toggleSize / 2)
	refs.Toggle.Position = UDim2.fromOffset(toggleX, y + math.floor((size - toggleSize) / 2))
	local columns = math.clamp(math.floor((w - 28) / step) - 1, 2, 10)
	local panelWidth = columns * step - gap + PAD * 2
	local panelHeight = math.min(HEADER + 4 * step + math.floor(size * 0.33), y - TOP - 13)
	local x = math.max(size + gap + 10, center - math.floor(panelWidth / 2))
	refs.Panel.Size = UDim2.fromOffset(panelWidth, panelHeight)
	refs.Panel.Position = UDim2.fromOffset(x, y - panelHeight - 7)
	refs.Search.Size = UDim2.fromOffset(math.floor(math.min(220, panelWidth * 0.47)), HEADER - 10)
	refs.Storage.TextSize = if panelWidth < 260 then 12 else 15
	local tabSize = math.min(size, math.floor((panelHeight - gap * 2) / 3))
	for i, tab in refs.Tabs do
		tab.Position = UDim2.fromOffset(-tabSize - 7, (i - 1) * (tabSize + gap))
		tab.Size = UDim2.fromOffset(tabSize, tabSize)
	end
	return { Size = size, Step = step, Capacity = capacity, Columns = columns, Pad = PAD }
end

function View.emptySlots(refs: Refs, layout: typeof(View.layout(nil :: any, 0, false)), assigned: number, open: boolean, items: { Tool | boolean })
	for i = 1, 10 do
		local name = "EmptySlot" .. i
		local slot = refs.Bar:FindFirstChild(name) :: Frame?
		if not open or (i <= assigned and items[i] ~= false) or i > layout.Capacity then
			if slot then slot.Visible = false end
			continue
		end
		if not slot then
			slot = frame(refs.Bar, name, 0.48)
			round(slot, 8)
			local number = label(slot, "Number", 13)
			number.Text = tostring(i % 10)
			number.TextTransparency = 0.35
			number.Size = UDim2.fromOffset(18, 22)
		end
		slot.Size = UDim2.fromOffset(layout.Size, layout.Size)
		slot:SetAttribute("ShortcutIndex", i)
		slot.Position = UDim2.fromOffset((i - 1) * layout.Step, 0)
		slot.Visible = true
	end
end

return View

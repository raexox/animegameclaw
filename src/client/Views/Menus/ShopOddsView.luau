--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Machine = require(Shared.Modules.MachineConfig)
local Art = require(Shared.Modules.ArtConfig)
local Odds = require(Shared.Modules.HologramOdds)
local C = require(Shared.FwjelaaUI.FwjelaaUIComponents)
local Icons = require(Shared.FwjelaaUI.FwjelaaUIIcons)

local OddsView = {}

local function percent(chance: number): string
	if chance == 0 then return "0.00%" end
	if chance < 0.0001 then return string.format("%.3g%%", chance * 100) end
	return string.format("%.2f%%", chance * 100)
end

-- Assemble the same cabinet meshes used on the plot, at their saved pivots.
local function cabinet(view: ViewportFrame, roster: Machine.RosterUnlock, accent: Color3)
	local kit = ReplicatedStorage:FindFirstChild("ArtKit")
	if not kit then return end
	local themed = Art.GetRosterArt(roster.SubRosterId)
	local folder = if themed then kit:FindFirstChild("Machines", true) else kit:FindFirstChild("Machines")
	if themed then
		local rosters = kit:FindFirstChild("Rosters")
		local pirates = rosters and rosters:FindFirstChild("Pirates")
		folder = pirates and pirates:FindFirstChild("Machines")
	end
	if not folder then return end
	local model = Instance.new("Model")
	model.Name = "Machine"
	local names = if themed then { themed.Cabinet[1], themed.Cabinet[2], themed.Iron }
		else { "Cab_Body", "Cab_Frame", "Cab_Marquee", "Cab_Details" }
	for _, name in names do
		local source = folder:FindFirstChild(name)
		if source and source:IsA("BasePart") then
			local part = source:Clone()
			part.Anchored = true
			part:PivotTo(CFrame.new())
			if name == "Cab_Body" then part.Color = accent end
			if themed and name == themed.Iron then part.Color = themed.IronColor end
			part.Parent = model
		end
	end
	if #model:GetChildren() == 0 then model:Destroy() return end
	model.Parent = view
	local bounds, size = model:GetBoundingBox()
	local target = bounds.Position
	local distance = math.max(size.X, size.Y, size.Z) * 1.45
	local camera = Instance.new("Camera")
	camera.FieldOfView = 40
	camera.CFrame = CFrame.lookAt(target + Vector3.new(distance * 0.28, distance * 0.10, -distance), target)
	camera.Parent = view
	view.CurrentCamera = camera
end

function OddsView.build(parent: Frame, back: () -> ())
	local root = Instance.new("Frame")
	root.Name = "BlueprintOdds"
	root.BackgroundTransparency = 1
	root.Visible = false
	root.ZIndex = 6
	root.Position = UDim2.fromScale(0.09, 0.21)
	root.Size = UDim2.fromScale(0.82, 0.69)
	root.Parent = parent

	local function close()
		root.Visible = false
		back()
	end
	C.Button({ text = "Back", role = "info", size = UDim2.new(0.22, -4, 0, 48),
		position = UDim2.fromOffset(4, 0), parent = root, onActivated = close })
	C.Text("title", "1,000× Luck  •  Machine Odds", {
		position = UDim2.fromScale(0.24, 0), size = UDim2.new(0.75, 0, 0, 46), scaled = true, parent = root,
	})
	local list = Instance.new("ScrollingFrame")
	list.Name = "Chances"
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Position = UDim2.fromOffset(0, 58)
	list.Size = UDim2.new(1, 0, 1, -58)
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.ScrollBarThickness = 5
	list.VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar
	C.pad(list, 5)
	local grid = C.Grid(list, Vector2.new(180, 200), 10)
	list.Parent = root

	local function resize()
		local width = list.AbsoluteWindowSize.X
		local window = parent.Parent
		local scale = if window and window:IsA("GuiObject") then parent.AbsoluteSize.X / math.max(window.Size.X.Offset, 1) else 1
		if width <= 0 or scale <= 0 then return end
		local usable = width / scale - 12
		local columns = if usable < 420 then 2 elseif usable < 700 then 3 else 4
		local cell = math.max(80, math.floor((usable - (columns - 1) * 10) / columns))
		grid.CellSize = UDim2.fromOffset(cell, math.floor(cell * 1.15))
	end
	list:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(resize)
	root:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	local currentLevel = 0
	local function show(level: number)
		root.Visible = true
		if currentLevel == level then return end
		currentLevel = level
		for _, child in list:GetChildren() do
			if child:IsA("GuiObject") then child:Destroy() end
		end
		local boosted = Odds.Get(level, true)
		for i, roster in Machine.RosterProgression do
			local tint = Machine.GetAccentColor(roster.PoolId, roster.SubRosterId)
			local card = Instance.new("Frame")
			card.Name = Machine.GetMachineDisplayName(roster.PoolId, roster.SubRosterId)
			card.LayoutOrder = i
			card.BackgroundColor3 = Color3.fromHex("#101832")
			C.corner(card, UDim.new(0, 12))
			local border = C.outline(card, 3, tint)
			local borderGradient = Instance.new("UIGradient")
			borderGradient.Rotation = 45
			borderGradient.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(160, 185, 255))
			borderGradient.Parent = border
			local gradient = Instance.new("UIGradient")
			gradient.Color = ColorSequence.new(tint:Lerp(Color3.new(0, 0, 0), 0.88), tint:Lerp(Color3.new(0, 0, 0), 0.55))
			gradient.Rotation = 90
			gradient.Parent = card
			card.Parent = list
			local view = Instance.new("ViewportFrame")
			view.Name = "MachinePreview"
			view.Size = UDim2.fromScale(1, 1)
			view.BackgroundTransparency = 1
			view.Ambient = Color3.fromRGB(185, 185, 185)
			view.LightColor = Color3.new(1, 1, 1)
			view.LightDirection = Vector3.new(-1, -1, -1)
			view.Parent = card
			cabinet(view, roster, tint)
			if not view.CurrentCamera then
				local fallback = Icons.make("machines", UDim2.fromScale(0.6, 0.6))
				fallback.AnchorPoint = Vector2.new(0.5, 0.5)
				fallback.Position = UDim2.fromScale(0.5, 0.5)
				fallback.Parent = card
			end
			C.Text("title", "Chance: " .. percent(boosted[i]), {
				size = UDim2.new(1, -12, 0.19, 0), position = UDim2.fromOffset(6, 5),
				scaled = true, zIndex = 4, parent = card,
			})
			C.Text("title", card.Name, {
				size = UDim2.new(1, -12, 0.22, 0), position = UDim2.new(0, 6, 0.77, 0),
				color = tint:Lerp(Color3.new(1, 1, 1), 0.38), scaled = true, zIndex = 4, parent = card,
			})
		end
		resize()
		list.CanvasPosition = Vector2.zero
	end
	return { Root = root, Show = show, List = list, Close = close }
end

return OddsView

--!strict
-- HUD layout (fwjelaa UI kit, neon arcade):
--   left middle   Shop (wide), Inventory / Index, Rewards / Upgrades
--   bottom left   cash (big) + tokens, reserved event-currency space, friends boost + weather
--   top middle    Sell, HOME (centre, bigger), Plaza
--   top right     small Roblox-style Settings / Profile / Calendar
--   bottom centre PLAY CLAW, toast on its own layer
-- Layout only: HudController fills the values and wires the actions.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UI = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FwjelaaUI")
local Theme = require(UI:WaitForChild("FwjelaaUITheme"))
local Icons = require(UI:WaitForChild("FwjelaaUIIcons"))
local C = require(UI:WaitForChild("FwjelaaUIComponents"))

local P = Theme.Palette

export type Refs = {
	Gui: ScreenGui,
	Clusters: { GuiObject }, -- hidden together in claw mode
	-- left menu
	Shop: C.Button,
	Inventory: C.HudButton,
	Index: C.HudButton,
	Rewards: C.HudButton,
	Upgrades: C.HudButton,
	-- bottom left
	Cash: TextLabel,
	CashPop: UIScale,
	Income: TextLabel,
	Tokens: TextLabel,
	EventSlot: Frame, -- empty on purpose: seasonal currency goes here
	FriendsBoost: TextLabel,
	Weather: Frame, -- hidden until weather events exist
	-- top middle
	Sell: C.Button,
	Home: C.Button,
	Plaza: C.Button,
	-- top right
	Settings: TextButton,
	Profile: TextButton,
	Calendar: TextButton,
	-- bottom centre / toast
	BottomBar: Frame,
	PlayButton: C.Button,
	Toast: Frame,
	ToastScale: UIScale,
	ToastLabel: TextLabel,
	ToastBar: Frame,
}

local HudView = {}

local GAP = 10
local SQUARE = Theme.Size.hudButton + 28 -- C.HudButton's own size

local function cluster(gui: ScreenGui, name: string, anchor: Vector2, position: UDim2, size: UDim2): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AnchorPoint = anchor
	frame.Position = position
	frame.Size = size
	frame.BackgroundTransparency = 1
	frame.Parent = gui
	return frame
end

-- White shape for the Roblox-style buttons (positions in 0..1 of a 24 px glyph box)
local function shape(parent: Instance, x: number, y: number, w: number, h: number, radius: number?, filled: boolean?)
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(x, y)
	f.Size = UDim2.fromScale(w, h)
	f.BackgroundColor3 = P.white
	f.BackgroundTransparency = if filled == false then 1 else 0
	f.BorderSizePixel = 0
	f.Parent = parent
	if radius then
		C.corner(f, UDim.new(radius, 0))
	end
	if filled == false then
		local stroke = Instance.new("UIStroke")
		stroke.Color = P.white
		stroke.Thickness = 2.5
		stroke.Parent = f
	end
	return f
end

local GLYPHS: { [string]: (box: Frame) -> () } = {
	Settings = function(box)
		for i = 0, 3 do -- four bars through the centre make the eight gear teeth
			shape(box, 0.5, 0.5, 0.22, 0.95, 0.3).Rotation = i * 45
		end
		shape(box, 0.5, 0.5, 0.7, 0.7, 0.5)
		local hole = shape(box, 0.5, 0.5, 0.3, 0.3, 0.5)
		hole.BackgroundColor3 = Color3.fromRGB(18, 18, 21)
	end,
	Profile = function(box)
		shape(box, 0.5, 0.28, 0.42, 0.42, 0.5)
		shape(box, 0.5, 0.86, 0.8, 0.42, 0.45)
	end,
	Calendar = function(box)
		shape(box, 0.5, 0.56, 0.84, 0.72, 0.15, false)
		shape(box, 0.5, 0.33, 0.84, 0.16)
		shape(box, 0.3, 0.14, 0.1, 0.22, 0.5)
		shape(box, 0.7, 0.14, 0.1, 0.22, 0.5)
		for i = 0, 2 do
			shape(box, 0.27 + i * 0.23, 0.68, 0.13, 0.13, 0.3)
		end
	end,
}

-- Small Roblox-style square: translucent dark grey, white drawn icon, soft corners
local function coreButton(parent: Instance, name: string, order: number): TextButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.LayoutOrder = order
	button.Size = UDim2.fromOffset(44, 44)
	button.AutoButtonColor = true
	button.BackgroundColor3 = Color3.fromRGB(18, 18, 21)
	button.BackgroundTransparency = 0.3
	button.Text = ""
	button.Parent = parent
	C.corner(button, UDim.new(0, 10))
	local box = Instance.new("Frame")
	box.Name = "Glyph"
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Position = UDim2.fromScale(0.5, 0.5)
	box.Size = UDim2.fromOffset(24, 24)
	box.BackgroundTransparency = 1
	box.Parent = button
	GLYPHS[name](box)
	return button
end

-- Icon + outlined number on one line, growing to the right
local function amountRow(parent: Instance, name: string, icon: string, iconPx: number, style: string, order: number)
	local row = Instance.new("Frame")
	row.Name = name
	row.LayoutOrder = order
	row.BackgroundTransparency = 1
	row.Size = UDim2.fromOffset(0, iconPx)
	row.AutomaticSize = Enum.AutomaticSize.X
	row.Parent = parent
	C.list(row, Enum.FillDirection.Horizontal, 6, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)

	local badge = Icons.make(icon, UDim2.fromOffset(iconPx, iconPx))
	badge.LayoutOrder = 1
	badge.Parent = row

	local label = C.Text(style :: any, "0", { name = "Value", parent = row })
	label.LayoutOrder = 2
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromOffset(0, iconPx)
	label.TextXAlignment = Enum.TextXAlignment.Left
	return row, label
end

function HudView.build(): Refs
	local gui = Instance.new("ScreenGui")
	gui.Name = "ClawanimeHUD"
	gui.DisplayOrder = 10
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.SafeAreaCompatibility = Enum.SafeAreaCompatibility.None
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	-- LEFT MIDDLE: Shop spans both columns, then two rows of square launchers
	local gridW = SQUARE * 2 + GAP
	local left = cluster(
		gui,
		"LeftMenu",
		Vector2.new(0, 0.5),
		UDim2.new(0, 16, 0.5, 0),
		UDim2.fromOffset(gridW, 76 + SQUARE * 2 + GAP * 2)
	)
	local shop = C.NeonButton({
		name = "Shop",
		text = "Shop",
		icon = "shop",
		depth = 4,
		size = UDim2.fromOffset(gridW, 76),
		parent = left,
	}, Theme.Menus.shop.top, 4)
	local function square(label: string, icon: string, theme: Theme.ThemeName, row: number, col: number): C.HudButton
		local b = C.HudButton({ label = label, icon = icon, theme = theme, parent = left })
		b.root.Position = UDim2.fromOffset((col - 1) * (SQUARE + GAP), 76 + GAP + (row - 1) * (SQUARE + GAP))
		return b
	end
	local inventory = square("Inventory", "inventory", "daily", 1, 1)
	local index = square("Index", "index", "rebirth", 1, 2)
	local rewards = square("Rewards", "gift", "codes", 2, 1)
	local upgrades = square("Upgrades", "upgrades", "settings", 2, 2)

	-- BOTTOM LEFT: stacked bottom-up (cash, event space, friends boost + weather)
	local bottomLeft = cluster(gui, "Wallet", Vector2.new(0, 1), UDim2.new(0, 16, 1, -14), UDim2.fromOffset(420, 0))
	bottomLeft.AutomaticSize = Enum.AutomaticSize.Y
	C.list(bottomLeft, Enum.FillDirection.Vertical, 4, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Bottom)

	local boostRow = Instance.new("Frame")
	boostRow.Name = "Boosts"
	boostRow.LayoutOrder = 1
	boostRow.BackgroundTransparency = 1
	boostRow.Size = UDim2.fromOffset(0, 34)
	boostRow.AutomaticSize = Enum.AutomaticSize.X
	boostRow.Parent = bottomLeft
	C.list(boostRow, Enum.FillDirection.Horizontal, 10, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	local friends = Instance.new("Frame")
	friends.Name = "FriendsBoost"
	friends.LayoutOrder = 1
	friends.BackgroundTransparency = 1
	friends.Size = UDim2.fromOffset(0, 34)
	friends.AutomaticSize = Enum.AutomaticSize.X
	friends.Parent = boostRow
	C.list(friends, Enum.FillDirection.Horizontal, 6, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	local friendsIcon = Icons.make("friends", UDim2.fromOffset(32, 32))
	friendsIcon.LayoutOrder = 1
	friendsIcon.Parent = friends
	local friendsLabel = C.Text("small", "+0%", {
		name = "Value",
		parent = friends,
	})
	friendsLabel.LayoutOrder = 2
	friendsLabel.AutomaticSize = Enum.AutomaticSize.X
	friendsLabel.Size = UDim2.fromOffset(0, 28)
	friendsLabel.TextSize = 20
	friendsLabel.TextXAlignment = Enum.TextXAlignment.Left
	friendsLabel.TextColor3 = Color3.fromHex("#FFE27A")
	local weather = Instance.new("Frame")
	weather.Name = "Weather"
	weather.LayoutOrder = 2
	weather.BackgroundTransparency = 1
	weather.Size = UDim2.fromOffset(52, 52)
	weather.Visible = false
	weather.Parent = boostRow
	Icons.make("weather", UDim2.fromScale(1, 1)).Parent = weather

	local eventSlot = Instance.new("Frame")
	eventSlot.Name = "EventCurrency"
	eventSlot.LayoutOrder = 2
	eventSlot.BackgroundTransparency = 1
	eventSlot.Size = UDim2.fromOffset(220, 46)
	eventSlot.Visible = false -- unhide when seasonal event currency is active
	eventSlot.Parent = bottomLeft

	local moneyRow = Instance.new("Frame")
	moneyRow.Name = "Money"
	moneyRow.LayoutOrder = 3
	moneyRow.BackgroundTransparency = 1
	moneyRow.Size = UDim2.fromOffset(0, 72)
	moneyRow.AutomaticSize = Enum.AutomaticSize.X
	moneyRow.Parent = bottomLeft
	C.list(moneyRow, Enum.FillDirection.Horizontal, 14, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Bottom)
	local cashRow, cash = amountRow(moneyRow, "Cash", "cash", 72, "display", 1)
	cash.TextSize = 64
	cash.TextColor3 = Color3.fromHex("#7CFFB2")
	local cashPop = Instance.new("UIScale")
	cashPop.Parent = cashRow
	local tokenRow, tokens = amountRow(moneyRow, "Tokens", "token", 36, "number", 2)
	tokens.TextColor3 = Color3.fromHex("#9CF2FF")
	tokenRow.Size = UDim2.fromOffset(0, 40)
	local income = C.Text("small", "", { name = "Income", parent = bottomLeft })
	income.LayoutOrder = 4
	income.AutomaticSize = Enum.AutomaticSize.X
	income.Size = UDim2.fromOffset(0, 20)
	income.TextXAlignment = Enum.TextXAlignment.Left
	income.TextColor3 = Color3.fromHex("#FFE27A")

	-- TOP MIDDLE: Sell | HOME | Plaza, Home centred and larger
	local top = cluster(gui, "Travel", Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 6), UDim2.fromOffset(640, 80))
	C.list(top, Enum.FillDirection.Horizontal, 12, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	local sell = C.NeonButton({
		name = "Sell",
		text = "Sell",
		icon = "sell",
		depth = 4,
		layoutOrder = 1,
		size = UDim2.fromOffset(186, 64),
		parent = top,
	}, Color3.fromHex("#FF4D6D"), 3.5)
	local home = C.NeonButton({
		name = "Home",
		text = "Home",
		icon = "home",
		depth = 5,
		layoutOrder = 2,
		size = UDim2.fromOffset(224, 78),
		parent = top,
	}, Color3.fromHex("#E266FF"), 4)
	local plaza = C.NeonButton({
		name = "Plaza",
		text = "Plaza",
		icon = "plaza",
		depth = 4,
		layoutOrder = 3,
		size = UDim2.fromOffset(186, 64),
		parent = top,
	}, Color3.fromHex("#FFCC33"), 3.5)

	-- TOP RIGHT: small grey/white buttons
	local topRight = cluster(gui, "System", Vector2.new(1, 0), UDim2.new(1, -12, 0, 8), UDim2.fromOffset(160, 44))
	C.list(topRight, Enum.FillDirection.Horizontal, 8, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Top)
	local calendar = coreButton(topRight, "Calendar", 1)
	local profile = coreButton(topRight, "Profile", 2)
	local settings = coreButton(topRight, "Settings", 3)

	-- BOTTOM CENTRE: PLAY CLAW
	local bottomBar =
		cluster(gui, "BottomActions", Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -18), UDim2.fromOffset(310, 82))
	local playButton = C.NeonButton({
		name = "PlayClaw",
		text = "PLAY CLAW",
		icon = "claw",
		depth = 4,
		size = UDim2.fromOffset(310, 80),
		parent = bottomBar,
	}, Color3.fromHex("#3DFFA2"), 4)

	-- Toast: own layer above the menus and their dimmer, so feedback is never greyed out
	local toastLayer = Instance.new("ScreenGui")
	toastLayer.Name = "ClawanimeToast"
	toastLayer.DisplayOrder = 100
	toastLayer.ResetOnSpawn = false
	toastLayer.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	toastLayer.SafeAreaCompatibility = Enum.SafeAreaCompatibility.None
	toastLayer.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	toastLayer.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local toast = Instance.new("Frame")
	toast.Name = "Toast"
	toast.AnchorPoint = Vector2.new(0.5, 0)
	toast.Position = UDim2.new(0.5, 0, 0, 104) -- below the Sell / Home / Plaza row
	toast.Size = UDim2.fromOffset(420, 58)
	toast.BackgroundColor3 = P.dusk:Lerp(Color3.fromHex("#1F2A56"), 0.35)
	toast.Visible = false
	toast.Parent = toastLayer
	C.corner(toast, UDim.new(0, 18))
	local toastStroke = Instance.new("UIStroke")
	toastStroke.Color = Color3.fromHex("#4CE8FF")
	toastStroke.Thickness = 3.5
	toastStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	toastStroke.Parent = toast
	local toastScale = Instance.new("UIScale")
	toastScale.Parent = toast
	local bar = Instance.new("Frame")
	bar.Name = "Status"
	bar.Size = UDim2.new(0, 10, 1, -16)
	bar.Position = UDim2.fromOffset(12, 8)
	bar.ZIndex = 4
	bar.BorderSizePixel = 0
	bar.Parent = toast
	C.corner(bar, UDim.new(1, 0))

	-- One scale for every cluster from the safe area: height sets it, width caps it so the top row
	-- (Sell / Home / Plaza between the corners) and the bottom row (wallet beside PLAY CLAW) never collide
	local clusters: { GuiObject } = { left, bottomLeft, top, topRight, bottomBar }
	local scales: { UIScale } = {}
	for _, frame in clusters do
		local s = Instance.new("UIScale")
		s.Parent = frame
		table.insert(scales, s)
	end
	local function rescale()
		local size = gui.AbsoluteSize
		if size.Y <= 0 then
			return
		end
		local s = math.clamp(math.min(size.Y / 1000, size.X / 1250), 0.5, 1.15)
		for _, scale in scales do
			scale.Scale = s
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale)

	local refs: Refs = {
		Gui = gui,
		Clusters = clusters,
		Shop = shop,
		Inventory = inventory,
		Index = index,
		Rewards = rewards,
		Upgrades = upgrades,
		Cash = cash,
		CashPop = cashPop,
		Income = income,
		Tokens = tokens,
		EventSlot = eventSlot,
		FriendsBoost = friendsLabel,
		Weather = weather,
		Sell = sell,
		Home = home,
		Plaza = plaza,
		Settings = settings,
		Profile = profile,
		Calendar = calendar,
		BottomBar = bottomBar,
		PlayButton = playButton,
		Toast = toast,
		ToastScale = toastScale,
		ToastLabel = C.Text("button", "", {
			size = UDim2.new(1, -46, 1, -10),
			position = UDim2.fromOffset(30, 5),
			zIndex = 4,
			wrap = true,
			parent = toast,
		}),
		ToastBar = bar,
	}
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	rescale()
	return refs
end

return HudView

--!strict
-- HUD layout (fwjelaa UI kit, neon arcade):
--   left middle   Shop (wide), Inventory / Index, Rewards / Upgrades
--   bottom left   cash (big) + tokens, reserved event-currency space, friends boost + weather
--   top middle    Sell, HOME (centre, bigger), Plaza
--   top right     small Roblox-style Settings / Profile / Calendar
--   toast on its own layer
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
	-- toast
	Toast: Frame,
	ToastTemplate: TextLabel,
}

local HudView = {}

local TweenService = game:GetService("TweenService")

local GAP = 18.4 -- 15% more space between the five left menu buttons
local SQUARE = Theme.Size.hudButton + 28 -- 102 px (~10% larger)
local SHOP_H = 84 -- ~10% larger than 76

local function tiltIconOnHover(button: C.Button, iconName: string, rotateImage: boolean?)
	local icon = button.face:FindFirstChild("Icon_" .. iconName, true)
	if not icon or not icon:IsA("GuiObject") then
		return
	end
	local image = if rotateImage then icon:FindFirstChild("Art") else nil
	local target = if image and image:IsA("GuiObject") then image else icon
	local activeTween: Tween? = nil
	local function setTilt(active: boolean)
		if activeTween then
			activeTween:Cancel()
		end
		local rotation = if active
				and button.isEnabled()
				and not Theme.isReducedMotion()
			then (if rotateImage then 10 else 8)
			else 0
		activeTween =
			TweenService:Create(target, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Rotation = rotation,
			})
		activeTween:Play()
	end
	button.hit.MouseEnter:Connect(function()
		setTilt(true)
	end)
	button.hit.MouseLeave:Connect(function()
		setTilt(false)
	end)
	button.hit.SelectionGained:Connect(function()
		setTilt(true)
	end)
	button.hit.SelectionLost:Connect(function()
		setTilt(false)
	end)
end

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

-- Circular top-right system button: translucent dark circle, crisp icon (calendar PNG or drawn glyph),
-- faint background brightening on hover, and a small tooltip text box underneath when hovered.
local function coreButton(parent: Instance, name: string, order: number): TextButton
	local slot = Instance.new("Frame")
	slot.Name = name .. "_Slot"
	slot.LayoutOrder = order
	slot.Size = UDim2.fromOffset(48, 48)
	slot.BackgroundTransparency = 1
	slot.Parent = parent

	local restBg = Color3.fromRGB(18, 18, 24)
	local hoverBg = Color3.fromRGB(58, 62, 82)
	local button = Instance.new("TextButton")
	button.Name = name
	button.Size = UDim2.fromScale(1, 1)
	button.AutoButtonColor = false
	button.BackgroundColor3 = restBg
	button.BackgroundTransparency = 0.28
	button.Text = ""
	button.Parent = slot
	C.corner(button, UDim.new(0.5, 0))
	local rim = Instance.new("UIStroke")
	rim.Color = Color3.fromRGB(255, 255, 255)
	rim.Transparency = 0.78
	rim.Thickness = 1.5
	rim.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	rim.Parent = button

	if name == "Calendar" and Icons.has("calendar") then
		local icon = Icons.make("calendar", UDim2.fromOffset(30, 30))
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.5)
		icon.ZIndex = 3
		icon.Parent = button
	else
		local box = Instance.new("Frame")
		box.Name = "Glyph"
		box.AnchorPoint = Vector2.new(0.5, 0.5)
		box.Position = UDim2.fromScale(0.5, 0.5)
		box.Size = UDim2.fromOffset(24, 24)
		box.BackgroundTransparency = 1
		box.Parent = button
		GLYPHS[name](box)
	end

	-- Hover tooltip text box underneath the circular button
	local tooltip = Instance.new("Frame")
	tooltip.Name = "Tooltip"
	tooltip.AnchorPoint = Vector2.new(0.5, 0)
	tooltip.Position = UDim2.new(0.5, 0, 1, 6)
	tooltip.Size = UDim2.fromOffset(0, 24)
	tooltip.AutomaticSize = Enum.AutomaticSize.X
	tooltip.BackgroundColor3 = Color3.fromRGB(16, 18, 28)
	tooltip.BackgroundTransparency = 0.14
	tooltip.Visible = false
	tooltip.ZIndex = 20
	tooltip.Parent = slot
	C.corner(tooltip, UDim.new(0, 7))
	C.pad(tooltip, 0, 9, 0, 9)
	local tipStroke = Instance.new("UIStroke")
	tipStroke.Color = Color3.fromRGB(190, 210, 255)
	tipStroke.Transparency = 0.55
	tipStroke.Thickness = 1.2
	tipStroke.Parent = tooltip
	local tipLabel = C.Text("caption", name, {
		name = "Label",
		size = UDim2.fromScale(0, 1),
		color = P.white,
		zIndex = 21,
		parent = tooltip,
	})
	tipLabel.AutomaticSize = Enum.AutomaticSize.X
	tipLabel.TextTruncate = Enum.TextTruncate.None

	button.MouseEnter:Connect(function()
		tooltip.Visible = true
		TweenService:Create(button, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			BackgroundColor3 = hoverBg,
			BackgroundTransparency = 0.14,
		}):Play()
		TweenService:Create(rim, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Transparency = 0.4,
		}):Play()
	end)
	button.MouseLeave:Connect(function()
		tooltip.Visible = false
		TweenService:Create(button, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			BackgroundColor3 = restBg,
			BackgroundTransparency = 0.28,
		}):Play()
		TweenService:Create(rim, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Transparency = 0.78,
		}):Play()
	end)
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
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "ClawanimeHUD"
	gui.DisplayOrder = 10
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.SafeAreaCompatibility = Enum.SafeAreaCompatibility.None
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	-- LEFT MIDDLE: Shop spans both columns, then two rows of square launchers (~10% larger, evenly spaced)
	local gridW = SQUARE * 2 + GAP
	local left = cluster(
		gui,
		"LeftMenu",
		Vector2.new(0, 0.5),
		UDim2.new(0, 18, 0.5, 0),
		UDim2.fromOffset(gridW, SHOP_H + SQUARE * 2 + GAP * 2)
	)
	local shop = C.NeonButton({
		name = "Shop",
		text = "Shop",
		icon = "shop",
		depth = 4,
		size = UDim2.fromOffset(gridW, SHOP_H),
		parent = left,
	}, Theme.Menus.shop.top, 3)
	tiltIconOnHover(shop, "shop", true)
	local function square(label: string, icon: string, theme: Theme.ThemeName, row: number, col: number): C.HudButton
		local b = C.HudButton({ label = label, icon = icon, theme = theme, parent = left })
		local iconObject = b.button.face:FindFirstChild("Icon_" .. icon)
		if iconObject and iconObject:IsA("GuiObject") then
			iconObject.Position = if icon == "index" then UDim2.new(0.5, 7, 0.39, 0) else UDim2.new(0.5, 0, 0.39, 2)
		end
		tiltIconOnHover(b.button, icon)
		b.root.Position = UDim2.fromOffset((col - 1) * (SQUARE + GAP), SHOP_H + GAP + (row - 1) * (SQUARE + GAP))
		return b
	end
	local inventory = square("Inventory", "inventory", "daily", 1, 1)
	local index = square("Index", "index", "rebirth", 1, 2)
	local rewards = square("Rewards", "gift", "codes", 2, 1)
	local upgrades = square("Upgrades", "upgrades", "settings", 2, 2)

	-- BOTTOM LEFT: stacked bottom-up (cash, event space, friends boost + weather; tokens moved into Inventory!)
	local bottomLeft = cluster(gui, "Wallet", Vector2.new(0, 1), UDim2.new(0, 18, 1, -14), UDim2.fromOffset(420, 0))
	bottomLeft.AutomaticSize = Enum.AutomaticSize.Y
	C.list(bottomLeft, Enum.FillDirection.Vertical, 4, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Bottom)

	local boostRow = Instance.new("Frame")
	boostRow.Name = "Boosts"
	boostRow.LayoutOrder = 1
	boostRow.BackgroundTransparency = 1
	boostRow.Size = UDim2.fromOffset(0, 56)
	boostRow.AutomaticSize = Enum.AutomaticSize.X
	boostRow.Parent = bottomLeft
	C.list(boostRow, Enum.FillDirection.Horizontal, 10, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	local friends = Instance.new("Frame")
	friends.Name = "FriendsBoost"
	friends.LayoutOrder = 1
	friends.BackgroundTransparency = 1
	friends.Size = UDim2.fromOffset(0, 56)
	friends.AutomaticSize = Enum.AutomaticSize.X
	friends.Parent = boostRow
	C.list(friends, Enum.FillDirection.Horizontal, 8, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	local friendsIcon = Icons.make("friends", UDim2.fromOffset(54, 54))
	friendsIcon.LayoutOrder = 1
	friendsIcon.Parent = friends
	local friendsLabel = C.Text("small", "+0%", {
		name = "Value",
		parent = friends,
	})
	friendsLabel.LayoutOrder = 2
	friendsLabel.AutomaticSize = Enum.AutomaticSize.X
	friendsLabel.Size = UDim2.fromOffset(0, 32)
	friendsLabel.TextSize = 22
	friendsLabel.TextXAlignment = Enum.TextXAlignment.Left
	friendsLabel.TextColor3 = Color3.fromHex("#FFE03A")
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
	moneyRow.Size = UDim2.fromOffset(0, 74)
	moneyRow.AutomaticSize = Enum.AutomaticSize.X
	moneyRow.Parent = bottomLeft
	C.list(moneyRow, Enum.FillDirection.Horizontal, 14, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Bottom)
	local cashRow, cash = amountRow(moneyRow, "Cash", "cash", 74, "display", 1)
	local cashIcon = cashRow:FindFirstChild("Icon_cash")
	local cashArt = cashIcon and cashIcon:FindFirstChild("Art")
	if cashArt and cashArt:IsA("ImageLabel") then
		cashArt.ZIndex = 2
		for _, offset in
			{
				Vector2.new(-2, 0),
				Vector2.new(2, 0),
				Vector2.new(0, -2),
				Vector2.new(0, 2),
				Vector2.new(-2, -2),
				Vector2.new(2, -2),
				Vector2.new(-2, 2),
				Vector2.new(2, 2),
			}
		do
			local border = cashArt:Clone()
			border.Name = "CashOutline"
			border.Position = UDim2.new(0.5, offset.X, 0.5, offset.Y)
			border.ImageColor3 = P.ink
			border.ZIndex = 1
			border.Parent = cashIcon
		end
	end
	cash.TextSize = 64
	cash.TextColor3 = Color3.fromHex("#7CFFB2")
	cash.TextTransparency = 0.15
	local cashStroke = cash:FindFirstChildOfClass("UIStroke")
	if cashStroke then
		cashStroke.Thickness = 4.4
		cashStroke.Transparency = 0.1
	end
	local cashPop = Instance.new("UIScale")
	cashPop.Parent = cashRow
	local income = C.Text("small", "", { name = "Income", parent = bottomLeft })
	income.LayoutOrder = 4
	income.AutomaticSize = Enum.AutomaticSize.X
	income.Size = UDim2.fromOffset(0, 20)
	income.Visible = false -- reserved for a future unlock
	income.TextXAlignment = Enum.TextXAlignment.Left
	income.TextColor3 = Color3.fromHex("#FFE27A")

	-- TOP MIDDLE: Seller | Arcade (centre, bigger) | Market (~10% larger)
	local top = cluster(gui, "Travel", Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 6), UDim2.fromOffset(720, 88))
	C.list(top, Enum.FillDirection.Horizontal, 16, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	local sell = C.NeonButton({
		name = "Seller",
		text = "Seller",
		icon = "sell",
		depth = 4,
		layoutOrder = 1,
		size = UDim2.fromOffset(204, 70),
		parent = top,
	}, Color3.fromHex("#FF4D6D"), 3)
	local home = C.NeonButton({
		name = "Arcade",
		text = "Arcade",
		icon = "home",
		depth = 5,
		layoutOrder = 2,
		size = UDim2.fromOffset(246, 84),
		parent = top,
	}, Color3.fromHex("#E266FF"), 3.5)
	local plaza = C.NeonButton({
		name = "Market",
		text = "Market",
		icon = "plaza",
		depth = 4,
		layoutOrder = 3,
		size = UDim2.fromOffset(204, 70),
		parent = top,
	}, Color3.fromHex("#FFCC33"), 3)

	-- TOP RIGHT: circular dark buttons with hover tooltips
	local topRight = cluster(gui, "System", Vector2.new(1, 0), UDim2.new(1, -14, 0, 8), UDim2.fromOffset(180, 50))
	C.list(topRight, Enum.FillDirection.Horizontal, 10, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Top)
	local calendar = coreButton(topRight, "Calendar", 1)
	local profile = coreButton(topRight, "Profile", 2)
	local settings = coreButton(topRight, "Settings", 3)

	-- Toast: own layer above the menus and their dimmer, so feedback is never greyed out
	local toastLayer = Instance.new("ScreenGui")
	toastLayer.Name = "ClawanimeToast"
	toastLayer.DisplayOrder = 100
	toastLayer.ResetOnSpawn = false
	toastLayer.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	toastLayer.SafeAreaCompatibility = Enum.SafeAreaCompatibility.None
	toastLayer.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	toastLayer.Parent = playerGui
	local toast = Instance.new("Frame")
	toast.Name = "Toast"
	toast.AnchorPoint = Vector2.new(1, 0)
	toast.Position = UDim2.new(1, -12, 0, 76)
	toast.Size = UDim2.fromOffset(300, 180)
	local toastSize = Instance.new("UISizeConstraint")
	toastSize.MaxSize = Vector2.new(420, 180)
	toastSize.Parent = toast
	toast.BackgroundTransparency = 1
	toast.ClipsDescendants = false -- messages fade before reaching the edge of the virtual stack
	toast.Parent = toastLayer
	local toastTemplate = C.Text("button", "", {
		name = "ToastTemplate",
		anchor = Vector2.new(0.5, 0),
		size = UDim2.new(1, -12, 0, 56),
		scaled = true,
		zIndex = 4,
		parent = toast,
	})
	toastTemplate.TextWrapped = true
	toastTemplate.BackgroundColor3 = Color3.fromRGB(17, 22, 39)
	toastTemplate.BackgroundTransparency = 1
	local toastCorner = Instance.new("UICorner")
	toastCorner.CornerRadius = UDim.new(0, 12)
	toastCorner.Parent = toastTemplate
	local textLimit = toastTemplate:FindFirstChildOfClass("UITextSizeConstraint")
	if textLimit then
		textLimit.MaxTextSize = 27
		textLimit.MinTextSize = 8
	end
	local toastPadding = Instance.new("UIPadding")
	toastPadding.PaddingLeft = UDim.new(0, 44)
	toastPadding.PaddingRight = UDim.new(0, 10)
	toastPadding.PaddingTop = UDim.new(0, 5)
	toastPadding.PaddingBottom = UDim.new(0, 5)
	toastPadding.Parent = toastTemplate
	local toastIcon = C.Text("button", "!", {
		name = "NoticeIcon",
		anchor = Vector2.new(0, 0.5),
		position = UDim2.new(0, -38, 0.5, 0),
		size = UDim2.fromOffset(26, 26),
		scaled = true,
		zIndex = 5,
		parent = toastTemplate,
	})
	toastIcon.BackgroundColor3 = Color3.fromRGB(238, 38, 60)
	toastIcon.TextColor3 = Theme.Palette.white
	local circle = Instance.new("UICorner")
	circle.CornerRadius = UDim.new(0.5, 0)
	circle.Parent = toastIcon
	toastTemplate.Visible = false

	-- Grow the HUD together, capped by the space between the top row and wallet.
	local clusters: { GuiObject } = { left, bottomLeft, top, topRight }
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
		local base = math.clamp(math.min(size.Y / 1000, size.X / 1250), 0.5, 1.15)
		local walletHeight = (56 + 74 + 4 + (if income.Visible then 24 else 0) + (if eventSlot.Visible then 50 else 0))
			* 1.15
		local leftHeight = SHOP_H + SQUARE * 2 + GAP * 2
		local widthFit = (size.X - 48) / (720 + 2 * 190)
		local heightFit = (size.Y - 44) / (88 + leftHeight + walletHeight)
		local s = math.max(0.01, math.min(base * 1.15, widthFit, heightFit))
		for _, scale in scales do
			scale.Scale = if scale.Parent == bottomLeft then s * 1.15 else s
		end
		local topEdge = 6 + 88 * s + 10
		local bottomEdge = size.Y - 14 - walletHeight * s - 10
		local halfLeftHeight = leftHeight * s / 2
		local center = math.clamp(size.Y / 2, topEdge + halfLeftHeight, bottomEdge - halfLeftHeight)
		left.Position = UDim2.fromOffset(18, center)
		-- Use the space between the navigation and the top-right system buttons.
		local toastRight = 14 + 180 * s + 12
		local rightGap = size.X / 2 - 360 * s - toastRight - 12
		local toastWidth = math.clamp(rightGap, 0, 420)
		local toastTop = 6
		if top.Visible and toastWidth < 180 then
			-- Narrow screens do not have enough room beside the navigation.
			toastRight = 12
			toastWidth = math.min(300, size.X * 0.45)
			toastTop = topEdge + 6
		end
		local clawGui = playerGui:FindFirstChild("ClawanimeClawUI")
		local tutorial = if clawGui then clawGui:FindFirstChild("ClawTutorial") else nil
		if not top.Visible then
			-- Mirror the claw action button sizing so the stack ends just left of Exit and Refill.
			local actionScale = math.clamp((size.X - 56 - 200) / (186 * 2), 0.1, 1)
			toastRight = 16 + math.ceil(186 * actionScale) + 12
			local titleRight = size.X / 2 + math.min(470, size.X - toastRight * 2) / 2
			local available = size.X - toastRight - titleRight - 12
			-- Leave extra clearance from Exit and Refill without crossing the title.
			local shift = math.clamp(available - 160, 0, 40)
			toastRight += shift
			toastWidth = math.min(400, math.max(0, available - shift))
			toastTop = 12
			if toastWidth < 160 then
				-- On small screens the title and actions leave too little room at the top.
				toastRight = 12 + math.min(40, size.X * 0.04)
				toastWidth = math.min(360, size.X * 0.48)
				toastTop = 12 + math.ceil(69 * actionScale) * 2 + 24
				if tutorial and tutorial:IsA("GuiObject") and tutorial.Visible then
					toastTop = math.max(toastTop, tutorial.Position.Y.Offset + tutorial.Size.Y.Offset + 4)
				end
			end
		end
		toast.Size = UDim2.fromOffset(math.max(1, toastWidth), 180)
		toast.Position = UDim2.new(1, -toastRight, 0, toastTop)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale)
	top:GetPropertyChangedSignal("Visible"):Connect(rescale)
	eventSlot:GetPropertyChangedSignal("Visible"):Connect(rescale)
	income:GetPropertyChangedSignal("Visible"):Connect(rescale)
	local function watchClawGui(child: Instance)
		if child.Name ~= "ClawanimeClawUI" then
			return
		end
		local tutorial = child:FindFirstChild("ClawTutorial")
		if tutorial and tutorial:IsA("GuiObject") then
			tutorial:GetPropertyChangedSignal("Visible"):Connect(rescale)
		end
		rescale()
	end
	playerGui.ChildAdded:Connect(watchClawGui)
	local clawGui = playerGui:FindFirstChild("ClawanimeClawUI")
	if clawGui then
		watchClawGui(clawGui)
	end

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
		EventSlot = eventSlot,
		FriendsBoost = friendsLabel,
		Weather = weather,
		Sell = sell,
		Home = home,
		Plaza = plaza,
		Settings = settings,
		Profile = profile,
		Calendar = calendar,
		Toast = toast,
		ToastTemplate = toastTemplate,
	}
	gui.Parent = playerGui
	rescale()
	return refs
end

return HudView

--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UI = ReplicatedStorage.Shared.FwjelaaUI
local C = require(UI.FwjelaaUIComponents)
local Theme = require(UI.FwjelaaUITheme)
local Art = require(script.Parent.ShopArt)
local frame = Art.frame
local hex = Color3.fromHex
local white = Color3.new(1,1,1)
local ink = hex("#08071B")
local OddsView = require(script.Parent.ShopOddsView)

local ShopView = {}

local function borderGradient(stroke: UIStroke)
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 45
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
		ColorSequenceKeypoint.new(.42, Color3.fromRGB(175, 205, 255)),
		ColorSequenceKeypoint.new(.72, Color3.fromRGB(255, 255, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(155, 165, 225)),
	})
	gradient.Parent = stroke
end

local sections = {
	{ "Limited", "Limited Time", "calendar", "#FF506F" },
	{ "Figures", "Figures", "star", "#FE78BD" },
	{ "Bundles", "Bundles", "gift", "#B28AFF" },
	{ "Passes", "Game Passes", "crown", "#FFD657" },
	{ "Tokens", "Tokens", "token", "#56DBFF" },
	{ "Cash", "Cash", "cash", "#58E9A5" },
	{ "Blueprints", "Blueprints", "plan", "#5BB5FF" },
	{ "Skip", "Time Skip", "rebirth", "#B88CFF" },
	{ "Potions", "Potions", "potion", "#FF769A" },
	{ "Codes", "Codes", "index", "#FFCE53" },
}


local function decorate(window: C.Window)
	local panel = window.panel
	local background = panel:FindFirstChild("BackgroundArt") :: ImageLabel
	background.Visible = true
	Art.fill(panel, hex("#24204C"), hex("#0F0D25"), 27)
	C.outline(panel, 6, ink)
	local edge = frame(panel, "Rim", UDim2.new(1,-6,1,-6))
	edge.Position = UDim2.fromOffset(3,3)
	C.corner(edge, UDim.new(0,25))
	local stroke = C.outline(edge, 4, white)
	local border = Instance.new("UIGradient")
	border.Color = ColorSequence.new(hex("#42DFFF"), hex("#CC76FF"))
	border.Rotation = 28
	border.Parent = stroke

	local bar = frame(panel, "Masthead", UDim2.new(1,-12,0,68))
	bar.Position = UDim2.fromOffset(6,6)
	Art.fill(bar, hex("#2866C0"), hex("#29206C"), 20)
	Art.gloss(bar, 20, .21)
	local ribbon = window.header
	ribbon.Position = UDim2.fromOffset(12, 6)
	ribbon.AnchorPoint = Vector2.zero
	ribbon.Size = UDim2.new(.37, 0, 0, 69)
	Art.fill(ribbon, hex("#FFE647"), hex("#FF851B"), 20)
	C.outline(ribbon, 4, ink)
	-- Staggered dots shrink toward the title. Keep them circular at any aspect ratio.
	for _, side in {-1,1} do
		for row = 1,4 do
			for col = 0,5 do
				local diameter = 7-col
				local dot = frame(ribbon,"Dot",UDim2.fromOffset(diameter,diameter))
				dot.AnchorPoint = Vector2.new(.5,.5)
				dot.Position = UDim2.fromScale(.5 + side*(.44-col*.043-row%2*.02),row*.21-.025)
				dot.BackgroundColor3 = hex("#AC420B")
				dot.BackgroundTransparency = .58+col*.065
				C.corner(dot, UDim.new(1,0))
			end
		end
	end
	Art.gloss(ribbon, 20, .42)
	local title = ribbon:FindFirstChild("Title",true) :: TextLabel
	local limit = title:FindFirstChildOfClass("UITextSizeConstraint")
	if limit then limit.MaxTextSize = 46 end
	local sweep = Art.sweep(ribbon, 20)
	local sweepFrame = sweep.Parent :: Frame
	sweepFrame.ZIndex = 16
	local sparkle = Art.spark(ribbon, .09, .18, 52)
	sparkle.ZIndex = 17
	Art.spark(ribbon, .91, .7, 22).ZIndex = 17
	if not Theme.isReducedMotion() then
		window.addLoop(TweenService:Create(sweep, TweenInfo.new(1.3, Enum.EasingStyle.Sine,
			Enum.EasingDirection.InOut, -1, false, 2.5), {Offset = Vector2.new(1.4,0)}))
		window.addLoop(TweenService:Create(sparkle, TweenInfo.new(1.25, Enum.EasingStyle.Sine,
			Enum.EasingDirection.InOut, -1, true), {Rotation = 40, Size = UDim2.fromOffset(24,24)}))
	end
	local balances = frame(bar,"Balances",UDim2.new(.59,-80,1,0))
	balances.Position = UDim2.fromScale(.40,0)
	balances.ZIndex = 4
	local function balance(key: string, x: number, color: Color3)
		local holder = frame(balances,key,UDim2.new(.5,-10,0,43))
		holder.Position = UDim2.new(x,0,.5,-21)
		Art.fill(holder, hex("#0F102A"),hex("#211B42"),21)
		C.outline(holder, 2, color)
		Art.icon(holder,key,36,.13,.5)
		return C.Text("button","", {size=UDim2.fromScale(.70,.92),position=UDim2.fromScale(.245,.04),
			color=color, scaled=true,parent=holder})
	end
	local cash = balance("cash",0,hex("#6BFFAB"))
	local tokens = balance("token",.5,hex("#FFDB66"))
	window.closeButton.root.Position = UDim2.new(1,-41,0,40)
	return balances, cash, tokens
end

local function rewardStrip(card: Frame, rewards: {{string}})
	local strip = frame(card,"Contents", UDim2.new())
	strip.ZIndex = 4
	local colors = {"#FFCF45","#58F1B1","#5AD6FF","#FF75AB","#BA86FF","#FFE698"}
	for i, reward in rewards do
		local tint = hex(colors[i])
		local slot = frame(strip,reward[2],UDim2.new(1/#rewards,-9,1,0))
		slot.Position = UDim2.new((i-1)/#rewards,4,0,0)
		Art.fill(slot, hex("#111029"),tint:Lerp(ink,.70),12)
		local stroke = C.outline(slot,2,tint)
		borderGradient(stroke)
		local icon = Art.icon(slot,reward[1],60,.5,.48)
		icon.Size = UDim2.fromScale(.7,.58)
		C.Text("small",reward[2],{size=UDim2.new(1,-5,.23,0),position=UDim2.fromOffset(2,0),scaled=true,zIndex=4,parent=slot})
		C.Text("small",reward[3],{size=UDim2.new(1,-5,.26,0),position=UDim2.new(0,2,.73,0),
			color=tint,scaled=true,zIndex=4,parent=slot})
		Art.hover(slot,icon,stroke,12)
	end
	return strip
end

function ShopView.build(name: string)
	local window = C.Window({ name = name, title = "Shop", theme = "shop", size = Vector2.new(1080, 715), bodyGap = 14 })
	local balances, cash, tokens = decorate(window)
	local body = window.body :: ScrollingFrame
	local rail = Instance.new("ScrollingFrame")
	rail.Name = "Categories"
	rail.BackgroundTransparency = 1
	rail.BorderSizePixel = 0
	rail.ScrollingDirection = Enum.ScrollingDirection.X
	rail.ScrollBarThickness = 3
	rail.ScrollBarImageColor3 = Color3.fromHex("#93D9FF")
	rail.Position = UDim2.fromOffset(14, 82)
	rail.ZIndex = 5
	rail.Parent = window.panel

	local holders: { [string]: Frame } = {}
	local colors: { [string]: Color3 } = {}
	local tabs: { TextButton } = {}
	local outlines: { UIStroke } = {}
	local cards: { [string]: { Frame } } = {}
	local resizeCard: { [Frame]: (boolean) -> () } = {}
	local effects: { [Frame]: { rays: Frame, star: Frame, phase: number } } = {}
	-- One clock, only while the shop is visible. Off-screen cards stay still.
	local running = false
	local function animate()
		if running or not window.root.Visible or not body.Visible then return end
		running = true
		task.spawn(function()
			while window.root.Visible and body.Visible and window.root.Parent do
				local reduced = Theme.isReducedMotion()
				local now = os.clock()
				for card, fx in effects do
					local top = card.AbsolutePosition.Y-body.AbsolutePosition.Y
					if top < body.AbsoluteSize.Y and top+card.AbsoluteSize.Y > 0 then
						local phase = now + fx.phase
						fx.rays.Rotation = if reduced then 0 else (phase * 8) % 360
						local size = if reduced then 26 else 25 + 11*math.sin(phase*3)
						fx.star.Size = UDim2.fromOffset(size,size)
						fx.star.Rotation = if reduced then 0 else 12*math.cos(phase*3)
					end
				end
				task.wait(if reduced then .5 else 1/30)
			end
			running = false
		end)
	end
	window.root:GetPropertyChangedSignal("Visible"):Connect(animate)
	body:GetPropertyChangedSignal("Visible"):Connect(animate)
	local active = 0
	local motion: Tween? = nil
	local function highlight(index: number)
		if active == index then return end
		active = index
		for i, tab in tabs do
			local selected = i == index
			tab.BackgroundColor3 = if selected then hex("#FFAE23") else colors[sections[i][1]]:Lerp(ink,.77)
			outlines[i].Color = if selected then hex("#FFF5BB") else colors[sections[i][1]]
		end
		local tab = tabs[index]
		local x = rail.CanvasPosition.X
		local left = tab.AbsolutePosition.X - rail.AbsolutePosition.X
		local right = left + tab.AbsoluteSize.X - rail.AbsoluteWindowSize.X
		if left < 0 or right > 0 then
			rail.CanvasPosition = Vector2.new(math.max(0, x + (if left < 0 then left - 5 else right + 5)), 0)
		end
	end

	local function jump(index: number)
		local holder = holders[sections[index][1]]
		if motion then motion:Cancel() end
		body:ResetScrollVelocity()
		local y = if index == 1 then 0 else body.CanvasPosition.Y + holder.AbsolutePosition.Y - body.AbsolutePosition.Y - 6
		local target = math.clamp(y, 0, math.max(0, body.AbsoluteCanvasSize.Y - body.AbsoluteWindowSize.Y))
		local tween = TweenService:Create(body, TweenInfo.new(if Theme.isReducedMotion() then 0 else 0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ CanvasPosition = Vector2.new(0, target) })
		motion = tween
		highlight(index)
		tween.Completed:Once(function()
			if motion == tween then motion = nil end
		end)
		tween:Play()
	end


	for i, spec in sections do
		local key, title, art = spec[1], spec[2], spec[3]
		local holder = frame(body, key, UDim2.new(1, -10, 0, 0))
		holder.LayoutOrder = i
		holders[key] = holder
		colors[key] = hex(spec[4])
		cards[key] = {}
		local section = C.Text("display", if key == "Blueprints" then "Classified Blueprints" else title, {
			size = UDim2.new(1,-16,0,43),position=UDim2.fromOffset(8,0),scaled=true,parent=holder,
		})
		section.Name = "Heading"
		local tab = Instance.new("TextButton")
		tab.Name = key
		tab.Text = ""
		tab.AutoButtonColor = false
		tab.Parent = rail
		C.corner(tab, UDim.new(0, 13))
		outlines[i] = C.outline(tab, 2)
		borderGradient(outlines[i])
		Art.gloss(tab,13,.27)
		local badge = Art.icon(tab,art,28,.5,.30)
		C.Text("small", title, { scaled = true, position = UDim2.fromOffset(3, 33),
			size = UDim2.new(1, -6, 0, 23), zIndex=4,parent = tab })
		local function pop(on: boolean)
			if Theme.isReducedMotion() then return end
			local size = if on then 33 else 28
			TweenService:Create(badge,TweenInfo.new(.22,Enum.EasingStyle.Back, Enum.EasingDirection.Out),
				{Rotation=if on then -12 else 0, Size=UDim2.fromOffset(size,size)}):Play()
		end
		tab.MouseEnter:Connect(function() pop(true) end)
		tab.MouseLeave:Connect(function() pop(false) end)
		tab.Activated:Connect(function()
			C.playSound("click")
			jump(i)
		end)
		tabs[i] = tab
	end
	window.defaultSelection = tabs[1]

	body:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		if motion or not body.Visible or not window.root.Visible then return end
		local index = 1
		for i, spec in sections do
			if holders[spec[1]].AbsolutePosition.Y <= body.AbsolutePosition.Y + 14 then index = i end
		end
		if body.CanvasPosition.Y + body.AbsoluteWindowSize.Y >= body.AbsoluteCanvasSize.Y - 2 then
			index = #sections
		end
		highlight(index)
	end)
	body.InputBegan:Connect(function(input)
		if motion and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) then
			motion:Cancel()
		end
	end)


	local function layout()
		local width = window.root.Size.X.Offset
		local compact = width < 690
		local short = window.root.Size.Y.Offset < 500
		balances.Visible = width >= 660
		window.header.Size = UDim2.new(if balances.Visible then .37 else .60,0,0,if short then 54 else 69)
		local navY = if short then 65 else 82
		local navHeight = if short then 53 else 70
		rail.Position = UDim2.fromOffset(14, navY)
		rail.Size = UDim2.new(1,-28,0,navHeight)
		local stride = math.max(101,(width-28)/#sections)
		rail.CanvasSize = UDim2.fromOffset(stride * #sections, 0)
		for i, tab in tabs do
			tab.Size = UDim2.fromOffset(stride-9,navHeight-12)
			tab.Position = UDim2.fromOffset(4+(i-1)*stride,4)
			local caption = tab:FindFirstChild("Text") :: TextLabel
			caption.Position = UDim2.fromOffset(3,if short then 11 else 33)
			for _,child in tab:GetChildren() do
				if child:IsA("Frame") and child.Name ~= "Gloss" then child.Visible = not short end
			end
		end
		local y = navY+navHeight
		body.Position = UDim2.fromOffset(10,y)
		body.Size = UDim2.new(1,-20,1,-y-11)
		for key, items in cards do
			if key == "Codes" then continue end
			local grid = key == "Passes" or key == "Cash" or key == "Tokens" or key == "Figures"
			local count = 1
			if grid then
				local maxColumns = if width >= 965 and key ~= "Figures" then 4 elseif width >= 715 then 3 elseif width >= 410 then 2 else 1
				count = math.min(#items,maxColumns)
			end
			local pack = key == "Limited" or key == "Bundles"
			local rowHeight = if grid then 296 elseif pack then (if compact then 310 else 242) else (if compact then 209 else 178)
			local top = 53
			for i, item in items do
				local col = (i-1) % count
				item.Position = UDim2.new(col/count, 8, 0, top + math.floor((i-1)/count) * rowHeight)
				item.Size = UDim2.new(1/count, -16, 0, rowHeight-18)
				resizeCard[item](compact)
			end
			holders[key].Size = UDim2.new(1, -10, 0, top + math.ceil(#items/count) * rowHeight - 12)
		end
	end
	window.root:GetPropertyChangedSignal("Size"):Connect(layout)

	local function clearFeatured(key: string)
		for _, item in cards[key] do
			resizeCard[item] = nil
			effects[item] = nil
			item:Destroy()
		end
		table.clear(cards[key])
	end


	local function add(key: string, art: string, title: string, description: string, rewards: {{string}}?, figureId: string?, accent: Color3?)
		local holder = holders[key]
		local items = cards[key]
		local grid = key == "Passes" or key == "Cash" or key == "Tokens" or key == "Figures"
		local pack = key == "Limited" or key == "Bundles"
		local tint = accent or colors[key]
		if key == "Passes" then tint = hex(({"#55FFA4","#FF72D6","#56B6FF","#FFDF55"})[#items+1] or "#96BDFF") end
		local card = frame(holder, title, UDim2.new())
		card.ClipsDescendants = true
		table.insert(items, card)
		local g = Art.fill(card, hex("#171332"), tint:Lerp(ink, if grid then .75 else .46), 20)
		g.Rotation = if grid then 270 else 76
		C.outline(card,6,ink)
		local rim = frame(card,"CardRim",UDim2.new(1,-6,1,-6))
		rim.Position = UDim2.fromOffset(3,3)
		rim.ZIndex = 9
		C.corner(rim,UDim.new(0,17))
		local border = C.outline(rim,3,tint)
		borderGradient(border)
		Art.gloss(card,20,.15)
		local copies = if key == "Cash" or key == "Tokens" then math.min(#items,3) else 1
		local stage, hero, rays, star = Art.showcase(card,art,tint,figureId,copies)
		effects[card] = { rays=rays, star=star, phase=#items*1.3 + holder.LayoutOrder }
		local heading = C.Text(if grid then "number" else "display", title, {
			name="Title",scaled=true,color=white,zIndex=4,parent=card,
		})
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = 90
		gradient.Color = ColorSequence.new(tint:Lerp(white,.78),tint)
		gradient.Parent = heading
		local desc = C.Text("small", description, {name="Description",scaled=true,zIndex=4,parent=card})
		desc.TextWrapped = true
		local limit = heading:FindFirstChildOfClass("UITextSizeConstraint")
		if limit then limit.MaxTextSize = if grid then 34 else 44 end
		local descLimit = desc:FindFirstChildOfClass("UITextSizeConstraint")
		if descLimit then descLimit.MaxTextSize = 22 end
		local strip = if rewards and #rewards>0 then rewardStrip(card,rewards) else nil
		local function action(text: string, buttonName: string)
			return C.Button({ name=buttonName, text=text, role="info", textStyle="button", depth=5,
				size=UDim2.fromOffset(174,52), anchor=Vector2.new(.5,.5),zIndex=5,parent=card })
		end
		local buy = action("SOON","Offer")
		buy.setEnabled(false)
		buy.setSwatch({top=tint:Lerp(white,.21), bottom=tint:Lerp(ink,.47),shade=tint:Lerp(ink,.69),text=white,textStroke=ink})
		local info = if key=="Blueprints" then action("ⓘ  Odds", "Odds") else nil
		Art.hover(card,hero,border,20,buy.hit)
		resizeCard[card] = function(compact: boolean)
			if grid then
				stage.Size = UDim2.fromOffset(150,150)
				stage.Position = UDim2.new(.5,0,0,75)
				heading.Position = UDim2.fromOffset(7,137)
				heading.Size = UDim2.new(1,-14,0,36)
				desc.Position = UDim2.fromOffset(8,172)
				desc.Size = UDim2.new(1,-16,0,39)
				buy.root.Size = UDim2.new(1,-26,0,48)
				buy.root.Position = UDim2.new(.5,0,1,-36)
				return
			end
			local size = if compact then 90 elseif pack then 204 else 150
			stage.Size = UDim2.fromOffset(size,size)
			stage.Position = if compact then UDim2.fromOffset(50,56) else UDim2.fromScale(.13,.5)
			local left = if compact then UDim.new(0,101) else UDim.new(.25,0)
			local span = if compact then UDim.new(1,-113) else UDim.new(.51,-6)
			local labelY = if compact then 12 elseif strip then 128 else 41
			heading.Position = UDim2.new(left,UDim.new(0,labelY))
			heading.Size = UDim2.new(span,UDim.new(0,if compact then 40 else 43))
			desc.Position = UDim2.new(left,UDim.new(0,labelY+43))
			desc.Size = UDim2.new(span,UDim.new(0,if compact then 54 else 39))
			if strip then
				strip.Size = if compact then UDim2.new(1,-18,0,99) else UDim2.new(.51,0,0,101)
				strip.Position = if compact then UDim2.fromOffset(9,119) else UDim2.new(.25,0,0,18)
			end
			if compact then
				buy.root.Size = UDim2.new(if info then .5 else 1,if info then -19 else -26,0,48)
				buy.root.Position = UDim2.new(if info then .75 else .5,if info then -3 else 0,1,-36)
				if info then
					info.root.Position = UDim2.new(.25,3,1,-36)
					info.root.Size = buy.root.Size
				end
			else
				buy.root.Size = UDim2.new(.20,0,0,54)
				buy.root.Position = UDim2.new(.875,0,.5,if info then 32 else 0)
				if info then
					info.root.Size = buy.root.Size
					info.root.Position = UDim2.new(.875,0,.5,-32)
				end
			end
		end
		return { Buy=buy, Info=info, Description=desc }
	end

	local codes = holders.Codes
	codes.Size = UDim2.new(1, -6, 0, 149)
	local input = C.TextInput({ name = "Code", placeholder = "Enter a code", maxLength = 40,
		size = UDim2.new(0.72, -12, 0, 84), parent = codes })
	input.root.Position = UDim2.fromOffset(0, 54)
	local redeem = C.Button({ text = "Redeem", role = "go", size = UDim2.new(0.28, 0, 0, 56),
		position = UDim2.new(0.72, 0, 0, 54), parent = codes })

	local odds = OddsView.build(window.panel, function()
		body.Visible = true
		rail.Visible = true
	end)
	odds.Root.Position = UDim2.fromOffset(20,90)
	odds.Root.Size = UDim2.new(1,-40,1,-110)
	local function openOdds(level: number)
		if motion then motion:Cancel() end
		body.Visible = false
		rail.Visible = false
		odds.List.CanvasPosition = Vector2.zero
		odds.Show(level)
	end

	return { Window = window, Cash = cash, Tokens = tokens, Add = add, Input = input, Redeem = redeem, Layout = layout,
		OpenOdds = openOdds, Odds = odds, Highlight = highlight, ClearFeatured = clearFeatured }
end

return ShopView

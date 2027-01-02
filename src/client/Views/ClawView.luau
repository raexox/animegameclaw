--!strict
-- Claw-mode screen (fwjelaa UI kit): machine plate top-centre, EXIT/REFILL top-right, d-pad bottom-left,
-- DROP bottom-right (the one green action), and the prize reveal. Layout only: ClawController drives it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local FigureConfig = Shared.FigureConfig
local UI = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FwjelaaUI")
local Theme = require(UI:WaitForChild("FwjelaaUITheme"))
local C = require(UI:WaitForChild("FwjelaaUIComponents"))
local FiguresView = require(script.Parent:WaitForChild("FiguresView"))

local P = Theme.Palette

export type Refs = {
	Gui: ScreenGui,
	MachineName: TextLabel,
	Capsules: TextLabel,
	Tries: TextLabel,
	Tutorial: Frame,
	Crowded: TextLabel,
	Exit: C.Button,
	Refill: C.Button,
	Auto: C.Button,
	Up: C.Button,
	Down: C.Button,
	Left: C.Button,
	Right: C.Button,
	Drop: C.Button,
	Reveal: Frame,
	RevealCard: C.Card,
	RevealScale: UIScale,
	RevealRays: C.Sunburst,
	RevealPillSlot: Frame,
	RevealNew: Frame,
	RevealName: TextLabel,
	RevealIncome: TextLabel,
	RevealOk: C.Button,
}

local ClawView = {}

local function addDoubleBorder(frame: Frame, radius: UDim, horizontalPadding: number?)
	local outer = frame:FindFirstChildOfClass("UIStroke")
	if not outer then
		return
	end
	local accent = outer.Color
	outer.Color = P.ink
	outer.Thickness = 4
	local rim = Instance.new("Frame")
	rim.Name = "InnerRim"
	rim.BackgroundTransparency = 1
	rim.AnchorPoint = Vector2.new(0.5, 0.5)
	rim.Position = UDim2.fromScale(0.5, 0.5)
	-- Pill padding also affects child frames, so extend the rim back across it.
	rim.Size = UDim2.new(1, (horizontalPadding or 0) - 6, 1, -6)
	rim.ZIndex = frame.ZIndex + 1
	C.corner(rim, radius)
	C.outline(rim, 2, accent)
	rim.Parent = frame
	C.addHalftone(rim, accent, radius, 0.74, rim.ZIndex)
	local label = frame:FindFirstChildOfClass("TextLabel")
	if label then
		label.ZIndex = rim.ZIndex + 1
	end
end

local function pillLabel(pill: Frame): TextLabel
	return pill:FindFirstChildOfClass("TextLabel") :: TextLabel
end

local function compactPill(pill: Frame, width: number)
	pill.AutomaticSize = Enum.AutomaticSize.None
	pill.Size = UDim2.fromOffset(width, 28)
	local label = pillLabel(pill)
	label.AutomaticSize = Enum.AutomaticSize.None
	label.Size = UDim2.fromScale(1, 1)
	label.TextScaled = true
end

local function padButton(parent: Instance, glyph: string, x: number, y: number): C.Button
	return C.NeonButton({
		text = glyph,
		textStyle = "title",
		size = UDim2.fromOffset(68, 68),
		position = UDim2.fromOffset(x, y),
		depth = 3,
		parent = parent,
	}, Color3.fromHex("#7CA6FF"), 3.5)
end

function ClawView.build(): Refs
	local gui = Instance.new("ScreenGui")
	gui.Name = "ClawanimeClawUI"
	gui.DisplayOrder = 20
	gui.Enabled = false
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.SafeAreaCompatibility = Enum.SafeAreaCompatibility.None
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	-- Machine title plate
	local plate = Instance.new("Frame")
	plate.Name = "MachinePlate"
	plate.AnchorPoint = Vector2.new(0.5, 0)
	plate.Position = UDim2.new(0.5, 0, 0, 12)
	plate.Size = UDim2.new(1, -372, 0, 54) -- clears EXIT/REFILL on both sides
	plate.BackgroundColor3 = P.dusk
	plate.BackgroundTransparency = 0
	plate.Parent = gui
	local plateMax = Instance.new("UISizeConstraint")
	plateMax.MaxSize = Vector2.new(470, 54)
	plateMax.Parent = plate
	C.corner(plate, UDim.new(0, 16))
	C.outline(plate, 3.5, P.gold)
	addDoubleBorder(plate, UDim.new(0, 13))
	local machineName = C.Text("title", "", {
		size = UDim2.new(1, -24, 1, -10),
		position = UDim2.fromOffset(12, 5),
		zIndex = 4,
		scaled = true,
		parent = plate,
	})

	local counts = Instance.new("Frame")
	counts.Name = "Counts"
	counts.AnchorPoint = Vector2.new(0.5, 0)
	counts.Position = UDim2.new(0.5, 0, 0, 80)
	counts.Size = UDim2.new(1, -372, 0, 30)
	counts.BackgroundTransparency = 1
	counts.Parent = gui
	C.list(counts, Enum.FillDirection.Horizontal, 12)
	local capsules = C.Pill("", { role = "info", layoutOrder = 1, parent = counts })
	local tries = C.Pill("", { role = "premium", layoutOrder = 2, parent = counts })
	compactPill(capsules, 112)
	compactPill(tries, 100)
	addDoubleBorder(capsules, Theme.Radius.pill, 24)
	addDoubleBorder(tries, Theme.Radius.pill, 24)
	local tutorial = C.Pill("\u{2605} FIRST GRAB GUARANTEED!", {
		role = "go",
		anchor = Vector2.new(0.5, 0),
		position = UDim2.new(0.5, 0, 0, 122),
		parent = gui,
	})
	tutorial.Name = "ClawTutorial"
	compactPill(tutorial, 280)
	addDoubleBorder(tutorial, Theme.Radius.pill, 24)
	local crowded = C.Text("body", "CROWDED  •  -2 VOLTAGE", {
		anchor = Vector2.new(0.5, 0),
		position = UDim2.new(0.5, 0, 0, 114),
		size = UDim2.fromOffset(250, 30),
		color = Color3.fromRGB(255, 200, 90),
		scaled = true,
		parent = gui,
	})
	crowded.Visible = false
	local function positionCrowded()
		crowded.Position = UDim2.new(0.5, 0, 0, if tutorial.Visible then 155 else 114)
	end
	tutorial:GetPropertyChangedSignal("Visible"):Connect(positionCrowded)
	positionCrowded()

	-- Top-right actions: vibrant neon-rimmed glass buttons with halftones
	local exit = C.NeonButton({
		name = "Exit",
		text = "EXIT",
		icon = "close",
		size = UDim2.fromOffset(186, 69),
		depth = 3,
		anchor = Vector2.new(1, 0),
		position = UDim2.new(1, -16, 0, 12),
		parent = gui,
	}, Color3.fromHex("#FF5478"), 3.5)
	local refill = C.NeonButton({
		name = "Refill",
		text = "REFILL",
		icon = "token",
		size = UDim2.fromOffset(186, 69),
		depth = 3,
		anchor = Vector2.new(1, 0),
		position = UDim2.new(1, -16, 0, 93),
		parent = gui,
	}, Color3.fromHex("#4CE8FF"), 3.5)
	local auto = C.NeonButton({
		name = "AutoClaw", text = "AUTO: OFF",
		size = UDim2.fromOffset(186, 69), depth = 3,
		anchor = Vector2.new(1, 0), position = UDim2.new(1, -16, 0, 174),
		parent = gui,
	}, Color3.fromHex("#8BFF88"), 3.5)
	local exitScale = Instance.new("UIScale")
	exitScale.Parent = exit.root
	local refillScale = Instance.new("UIScale")
	refillScale.Parent = refill.root
	local autoScale = Instance.new("UIScale")
	autoScale.Parent = auto.root
	local function fitTopActions()
		local width = gui.AbsoluteSize.X
		if width <= 0 then
			return
		end
		-- Preserve a central lane for the title and status badges on narrow screens.
		local scale = math.clamp((width - 56 - 200) / (186 * 2), 0.1, 1)
		exitScale.Scale = scale
		refillScale.Scale = scale
		autoScale.Scale = scale
		refill.root.Position = UDim2.new(1, -16, 0, 12 + math.ceil(69 * scale) + 12)
		auto.root.Position = UDim2.new(1, -16, 0, 12 + 2 * (math.ceil(69 * scale) + 12))
		local sideSpace = math.ceil(16 + 186 * scale + 12)
		plate.Size = UDim2.new(1, -sideSpace * 2, 0, 54)
		counts.Size = UDim2.new(1, -sideSpace * 2, 0, 30)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitTopActions)

	-- D-pad
	local dpad = Instance.new("Frame")
	dpad.Name = "DPad"
	dpad.AnchorPoint = Vector2.new(0, 1)
	dpad.Position = UDim2.new(0, 16, 1, -16)
	dpad.Size = UDim2.fromOffset(212, 212)
	dpad.BackgroundTransparency = 1
	dpad.Parent = gui
	local hub = Instance.new("Frame")
	hub.Size = UDim2.fromOffset(60, 60)
	hub.Position = UDim2.fromOffset(76, 76)
	hub.BackgroundColor3 = P.duskSunken
	hub.BackgroundTransparency = 0
	hub.Parent = dpad
	C.corner(hub, UDim.new(1, 0))
	C.outline(hub, 3, Color3.fromHex("#7CA6FF"))

	-- Drop button
	local drop = C.NeonButton({
		name = "Drop",
		text = "DROP!",
		textStyle = "display",
		icon = "claw",
		size = UDim2.fromOffset(248, 102),
		depth = 4,
		anchor = Vector2.new(1, 1),
		position = UDim2.new(1, -16, 1, -16),
		parent = gui,
	}, Color3.fromHex("#3DFFA2"), 4)

	-- Prize reveal: dimmer that swallows input, sunburst, featured card
	local reveal = Instance.new("TextButton")
	reveal.Name = "Reveal"
	reveal.Text = ""
	reveal.AutoButtonColor = false
	reveal.Size = UDim2.fromScale(1, 1)
	reveal.BackgroundColor3 = P.ink
	reveal.BackgroundTransparency = 0.35
	reveal.Visible = false
	reveal.ZIndex = 10
	reveal.Parent = gui
	local rays = C.Sunburst({ size = UDim2.fromOffset(620, 620), parent = reveal })
	local card = C.Card({ name = "PrizeCard", size = UDim2.fromOffset(380, 300), featured = true, layout = "none" })
	card.root.AnchorPoint = Vector2.new(0.5, 0.5)
	card.root.Position = UDim2.fromScale(0.5, 0.5)
	card.root.Parent = reveal
	local revealScale = Instance.new("UIScale")
	revealScale.Parent = card.root
	local pillSlot = Instance.new("Frame")
	pillSlot.Name = "RarityPill"
	pillSlot.BackgroundTransparency = 1
	pillSlot.AnchorPoint = Vector2.new(0.5, 0)
	pillSlot.Position = UDim2.new(0.5, 0, 0, 6)
	pillSlot.Size = UDim2.new(1, 0, 0, 30)
	pillSlot.Parent = card.content
	C.list(pillSlot, Enum.FillDirection.Horizontal, Theme.Space.sm)
	local new = C.Pill("NEW!", { role = "danger", rotation = -8, position = UDim2.fromOffset(-24, -26) })
	new.Parent = card.root
	new.ZIndex = 5
	local revealName = C.Text("display", "", {
		size = UDim2.new(1, 0, 0, 84),
		position = UDim2.fromOffset(0, 46),
		wrap = true,
		parent = card.content,
	})
	local revealIncome = C.Text("small", "", {
		color = Theme.Roles.go.top,
		size = UDim2.new(1, 0, 0, 26),
		position = UDim2.fromOffset(0, 136),
		parent = card.content,
	})
	local ok = C.NeonButton({
		text = "AWESOME!",
		icon = "check",
		size = UDim2.fromOffset(240, 60),
		depth = 3,
		anchor = Vector2.new(0.5, 1),
		position = UDim2.fromScale(0.5, 1),
		parent = card.content,
	}, Color3.fromHex("#3DFFA2"), 3.5)

	local refs: Refs = {
		Gui = gui,
		MachineName = machineName,
		Capsules = pillLabel(capsules),
		Tries = pillLabel(tries),
		Tutorial = tutorial,
		Crowded = crowded,
		Exit = exit,
		Refill = refill,
		Auto = auto,
		Up = padButton(dpad, "\u{25B2}", 72, 0),
		Down = padButton(dpad, "\u{25BC}", 72, 144),
		Left = padButton(dpad, "\u{25C0}", 0, 72),
		Right = padButton(dpad, "\u{25B6}", 144, 72),
		Drop = drop,
		Reveal = reveal,
		RevealCard = card,
		RevealScale = revealScale,
		RevealRays = rays,
		RevealPillSlot = pillSlot,
		RevealNew = new,
		RevealName = revealName,
		RevealIncome = revealIncome,
		RevealOk = ok,
	}
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	fitTopActions()
	return refs
end

-- Recolours the reveal for a rarity: pill in the rarity colour (with its name) and rays to match
function ClawView.setRarity(refs: Refs, rarityId: FigureConfig.RarityId)
	for _, child in refs.RevealPillSlot:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	FiguresView.rarityPill(rarityId, { parent = refs.RevealPillSlot })
	local color = FigureConfig.Rarities[rarityId].Color
	for _, ray in refs.RevealRays.spinner:GetChildren() do
		if ray:IsA("Frame") then
			ray.BackgroundColor3 = color
		end
	end
end

return ClawView

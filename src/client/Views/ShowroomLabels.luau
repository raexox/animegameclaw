--!strict
-- Render locally so each player can disable the glint independently.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local MachineConfig = require(Shared).MachineConfig
local UI = Shared:WaitForChild("FwjelaaUI")
local Icons = require(UI:WaitForChild("FwjelaaUIIcons"))
local Theme = require(UI:WaitForChild("FwjelaaUITheme"))
local Gradients = require(script.Parent:WaitForChild("ShowroomGradients"))

local Labels = {}
local white = Color3.new(1, 1, 1)
-- The whole label has a fixed footprint in the world. Layout units below are
-- fractions of a row, including the border and the space for the cash icon.
local ROW_STUDS = 1.023
local CASE_LABEL_SCALE = 1.08
local CRATE_LABEL_SCALE = 0.88
local FONT_HEIGHT = 0.91
local OUTLINE_RATIO = 0.135
local ICON_GAP = 0.21
local ROOF_GAP_STUDS = 0.4
type Motion = { tweens: { Tween }, bands: { UIGradient }, sweeps: { UIGradient }, playing: boolean }
local active: { [BillboardGui]: Motion } = {}
local roofs: { [BillboardGui]: Vector2 } = {}

-- The near edge projects above the roof centre when looking up, the far edge when looking down.
local function positionCases()
	local camera = workspace.CurrentCamera
	if not camera then return end
	local eye = camera.CFrame.Position
	for gui, half in roofs do
		local part = gui.Adornee
		if not gui.Enabled or not part or not part:IsA("BasePart") then continue end
		local center = part.Position + gui.StudsOffsetWorldSpace
		if (center - eye).Magnitude > gui.MaxDistance then continue end
		local anchor = camera:WorldToViewportPoint(center)
		if anchor.Z <= 0 or anchor.Y < 0 then continue end
		local right = part.CFrame.RightVector * half.X
		local forward = part.CFrame.LookVector * half.Y
		local top = anchor.Y
		for x = -1, 1, 2 do
			for z = -1, 1, 2 do
				local corner = camera:WorldToViewportPoint(center + right * x + forward * z)
				if corner.Z > 0 then top = math.min(top, corner.Y) end
			end
		end
		local height = gui.AbsoluteSize.Y
		if height <= 0 then continue end
		local lift = (anchor.Y - math.max(top, 0)) / height
		local offset = Vector2.new(0, 0.5 + lift + ROOF_GAP_STUDS / gui.Size.Y.Scale)
		if gui.SizeOffset ~= offset then gui.SizeOffset = offset end
	end
end

local function addCashIcon(label: TextLabel)
	-- Reserve one line-height on the left, then tuck the icon against the actual text.
	local icon = Icons.make("cash", UDim2.fromScale(1, 0.94))
	icon.AnchorPoint = Vector2.new(1, 0.5)
	icon.Parent = label
	local function align()
		local size = label.AbsoluteSize
		if size.X > 0 then
			icon.Position = UDim2.fromScale(0.5 - (label.TextBounds.X / 2 + size.Y * ICON_GAP) / size.X, 0.5)
		end
	end
	label:GetPropertyChangedSignal("TextBounds"):Connect(align)
	label:GetPropertyChangedSignal("AbsoluteSize"):Connect(align)
	align()
end

local function render(gui: BillboardGui): Motion
	local tweens: { Tween } = {}
	local bands: { UIGradient } = {}
	local sweeps: { UIGradient } = {}
	local variant = MachineConfig.Variants[MachineConfig.NormalizeVariantId(gui:GetAttribute("VariantId"))]
	local roster = gui:GetAttribute("Roster")
	local figure = gui:GetAttribute("Figure")
	local money = gui:GetAttribute("Money")
	local count = 1 + (if roster then 1 else 0) + (if figure then 2 else 0) + (if money then 1 else 0)
	local stack = Instance.new("Frame")
	stack.Name = "Rows"
	stack.Archivable = false -- A local reveal clone gets its own layout and listeners.
	stack.BackgroundTransparency = 1
	stack.Size = UDim2.fromScale(1, 1)
	-- Measure once at a common reference size so long names get more width,
	-- while every line uses the same height at every camera distance.
	local width = 0
	local function measure(text: string, inset: number): number
		local bounds = TextService:GetTextSize(text, 100, Enum.Font.FredokaOne, Vector2.new(10000, 1000))
		width = math.max(width, bounds.X / 100 + inset)
		return bounds.X / 100
	end
	local cashInset = 0.94 + ICON_GAP
	local variantWidth = measure(variant.DisplayName, 0)
	local rosterWidth = if roster then measure(roster, 0) else 0
	if figure then
		measure(figure, 0)
		measure("Level " .. tostring(gui:GetAttribute("Level")), 0)
	end
	if money then measure(money, cashInset) end
	width += 0.6
	local index = 0
	local function row(name: string, text: string, first: Color3, last: Color3, style: Gradients.Style?): TextLabel
		local inset = if name == "Money" then cashInset / width else 0
		local label = Instance.new("TextLabel")
		label.Name = name
		label.Position = UDim2.fromScale(inset, (index + (1 - FONT_HEIGHT) / 2) / count)
		label.Size = UDim2.fromScale(1 - inset, FONT_HEIGHT / count)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.FredokaOne
		label.Text = text
		label.TextColor3 = white
		label.TextScaled = true
		local stroke = Instance.new("UIStroke")
		stroke.Color = Color3.new(0, 0, 0)
		stroke.StrokeSizingMode = Enum.StrokeSizingMode.ScaledSize
		stroke.Thickness = OUTLINE_RATIO
		stroke.LineJoinMode = Enum.LineJoinMode.Round
		stroke.Parent = label
		local color = Instance.new("UIGradient")
		color.Rotation = if style then style.Angle else 90
		color.Color = if style then style.Colors else ColorSequence.new(first, last)
		if style then
			-- One tile per word. Roblox fits the rotated gradient to the first
			-- edge it meets, so compensate for the long, shallow text rectangle.
			local wordWidth = if name == "Variant" then variantWidth else rosterWidth
			local fraction = (wordWidth + 0.6) / width
			label.Position = UDim2.fromScale((1 - fraction) / 2, label.Position.Y.Scale)
			label.Size = UDim2.fromScale(fraction, FONT_HEIGHT / count)
			color.TileMode = Enum.GradientTileMode.Repeat
			local angle = math.rad(style.Angle)
			local cosine = math.cos(angle)
			local aspect = (wordWidth + 0.6) / FONT_HEIGHT
			color.Scale = math.max(cosine * cosine, aspect * math.abs(cosine * math.sin(angle)))
			local travel = Vector2.new(math.sign(cosine), 0)
			local timing = TweenInfo.new(style.Seconds, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1, false)
			table.insert(bands, color)
			table.insert(tweens, TweenService:Create(color, timing, { Offset = travel }))
		end
		color.Parent = label
		label.Parent = stack
		index += 1
		return label
	end

	local title = row("Variant", variant.DisplayName, variant.AccentColor, variant.PrimaryColor, Gradients.Variants[variant.Id])
	local glintRows: { [string]: TextLabel } = { Variant = title }
	if roster then
		local accent = gui:GetAttribute("RosterColor") :: Color3
		glintRows.Roster = row("Roster", roster, accent, Color3.fromRGB(255, 232, 141), Gradients.Rosters[roster])
	end
	if figure then
		row("Figure", figure, white, Color3.fromRGB(212, 229, 255))
		row("Level", "Level " .. tostring(gui:GetAttribute("Level")), white, Color3.fromRGB(225, 230, 245))
	end
	if money then
		addCashIcon(row("Money", money, Color3.fromRGB(117, 255, 185), Color3.fromRGB(21, 233, 121)))
	end

	-- Each overlay uses the original glyphs as a mask, keeping the outline readable.
	for name, styles in Gradients.Glints do
		local label = glintRows[name]
		if not label then continue end
		for _, style in styles do
			local shine = label:Clone()
			shine.Name = "Glint"
			shine:ClearAllChildren()
			shine.TextColor3 = style.Color
			shine.ZIndex = label.ZIndex + 1
			local sweep = Instance.new("UIGradient")
			sweep.Rotation = style.Angle
			local halfWidth = math.clamp(style.Width, 0.001, 0.499)
			sweep.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.5 - halfWidth, 1),
				NumberSequenceKeypoint.new(0.5, math.clamp(style.Transparency, 0, 1)),
				NumberSequenceKeypoint.new(0.5 + halfWidth, 1),
				NumberSequenceKeypoint.new(1, 1),
			})
			sweep.Offset = Vector2.new(-1, 0)
			sweep.Parent = shine
			shine.Parent = stack
			table.insert(sweeps, sweep)
			local timing = TweenInfo.new(style.Seconds, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1, false, style.Delay)
			table.insert(tweens, TweenService:Create(sweep, timing, { Offset = Vector2.new(1, 0) }))
		end
	end
	local scale = if figure then CASE_LABEL_SCALE elseif gui.Name == "HologramLabel" then 1 else CRATE_LABEL_SCALE
	local rowStuds = ROW_STUDS * scale
	gui.Size = UDim2.fromScale(width * rowStuds, count * rowStuds)
	gui.SizeOffset = Vector2.new(0, 0.5)
	stack.Parent = gui
	return { tweens = tweens, bands = bands, sweeps = sweeps, playing = false }
end

function Labels.start()
	local function attach(item: Instance)
		if item:IsA("BillboardGui") and not active[item] then
			active[item] = render(item)
			local size = item:GetAttribute("RoofSize")
			if size then roofs[item] = size / 2 end
		end
	end
	CollectionService:GetInstanceAddedSignal("ShowroomLabel"):Connect(attach)
	CollectionService:GetInstanceRemovedSignal("ShowroomLabel"):Connect(function(item)
		if item:IsA("BillboardGui") then
			local motion = active[item]
			if motion then
				for _, tween in motion.tweens do tween:Destroy() end
			end
			active[item] = nil
			roofs[item] = nil
			local rows = item:FindFirstChild("Rows")
			if rows then rows:Destroy() end
		end
	end)
	for _, item in CollectionService:GetTagged("ShowroomLabel") do
		attach(item)
	end
	RunService.PreRender:Connect(positionCases)
	task.spawn(function()
		while task.wait(0.25) do
			local camera = workspace.CurrentCamera
			if not camera then continue end
			local reduced = Theme.isReducedMotion()
			for gui, motion in active do
				local part = gui.Adornee
				local visible = false
				if not reduced and gui.Enabled and part and part:IsA("BasePart") and part:IsDescendantOf(workspace) then
					local center = part.Position + gui.StudsOffsetWorldSpace
					if (camera.CFrame.Position - center).Magnitude <= gui.MaxDistance then
						local _, onScreen = camera:WorldToViewportPoint(center)
						visible = onScreen
					end
				end
				if visible ~= motion.playing then
					motion.playing = visible
					for _, tween in motion.tweens do
						if visible then tween:Play() else tween:Cancel() end
					end
					if not visible then
						for _, band in motion.bands do band.Offset = Vector2.zero end
						for _, sweep in motion.sweeps do sweep.Offset = Vector2.new(-1, 0) end
					end
				end
			end
		end
	end)
end

return Labels

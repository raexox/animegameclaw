--!strict
-- Studio-only Debug Menu toggled with P. Never initializes or binds outside Studio.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local Remotes = Shared.Remotes
local MachineConfig = Shared.MachineConfig
local UI = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FwjelaaUI")
local Theme = require(UI:WaitForChild("FwjelaaUITheme"))
local C = require(UI:WaitForChild("FwjelaaUIComponents"))

local P = Theme.Palette
local ACCENT = Color3.fromHex("#FFCC33")
local DANGER = Color3.fromHex("#FF5478")
local MINT = Color3.fromHex("#3DFFA2")
local CYAN = Color3.fromHex("#4CE8FF")

local DebugController = {}

local Panel: Frame? = nil
local StatusLabel: TextLabel? = nil
local Started = false

local function setStatus(text: string, color: Color3?)
	if StatusLabel then
		StatusLabel.Text = text
		StatusLabel.TextColor3 = color or P.textMid
	end
end

local function sendDebugAction(action: string, value: any?)
	if not RunService:IsStudio() then
		return
	end
	local folder = Remotes.GetFolder()
	local fn = folder:FindFirstChild(Remotes.FunctionNames.DebugAction) :: RemoteFunction?
	if not fn then
		setStatus("Debug remote unavailable.", DANGER)
		return
	end
	local ok, res = pcall(function()
		return fn:InvokeServer(action, value)
	end)
	if ok and type(res) == "table" and res.Ok then
		setStatus(tostring(res.Message or "Applied!"), MINT)
	else
		local errMsg = if ok and type(res) == "table" and res.Error then res.Error else "Debug action failed."
		setStatus(tostring(errMsg), DANGER)
	end
end

local function makeRow(parent: Instance, order: number, height: number): Frame
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, height)
	row.LayoutOrder = order
	row.Parent = parent
	C.list(row, Enum.FillDirection.Horizontal, 6, Enum.HorizontalAlignment.Left)
	return row
end

local function makeInputRow(
	parent: Instance,
	order: number,
	labelText: string,
	placeholder: string,
	action: string,
	accent: Color3,
	quickAdds: { { Label: string, Delta: number } }
)
	local row = makeRow(parent, order, 36)

	local lbl = C.Text("small", labelText, {
		size = UDim2.fromOffset(78, 32),
		align = Enum.TextXAlignment.Left,
		scaled = true,
		zIndex = 4,
		parent = row,
	})
	lbl.LayoutOrder = 1

	local box = Instance.new("TextBox")
	box.Size = UDim2.fromOffset(102, 32)
	box.BackgroundColor3 = P.duskSunken
	box.Text = ""
	box.PlaceholderText = placeholder
	box.PlaceholderColor3 = P.textLow
	box.TextColor3 = P.white
	box.FontFace = Theme.Fonts.body
	box.TextSize = 15
	box.ClearTextOnFocus = false
	box.LayoutOrder = 2
	box.ZIndex = 4
	C.corner(box, UDim.new(0, 8))
	C.outline(box, 2, accent)
	box.Parent = row

	C.NeonButton({
		text = "SET",
		textStyle = "small",
		size = UDim2.fromOffset(56, 32),
		depth = 2,
		layoutOrder = 3,
		parent = row,
		onActivated = function()
			local n = tonumber(box.Text)
			if n then
				sendDebugAction(action, math.max(0, math.floor(n)))
			else
				setStatus("Enter a valid number.", DANGER)
			end
		end,
	}, accent, 2.5)

	for i, qa in quickAdds do
		C.NeonButton({
			text = qa.Label,
			textStyle = "small",
			size = UDim2.fromOffset(58, 32),
			depth = 2,
			layoutOrder = 3 + i,
			parent = row,
			onActivated = function()
				sendDebugAction(action .. "Add", qa.Delta)
			end,
		}, accent, 2)
	end
end

local function buildGui()
	local gui = Instance.new("ScreenGui")
	gui.Name = "ClawanimeDebugUI"
	gui.DisplayOrder = 120
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.SafeAreaCompatibility = Enum.SafeAreaCompatibility.None
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local panel = Instance.new("Frame")
	panel.Name = "DebugPanel"
	panel.AnchorPoint = Vector2.new(1, 0.5)
	panel.Position = UDim2.new(1, -18, 0.5, 0)
	panel.Size = UDim2.fromOffset(400, 496)
	panel.BackgroundColor3 = P.dusk
	panel.BackgroundTransparency = 0
	panel.Visible = false
	panel.Parent = gui
	C.corner(panel, UDim.new(0, 18))
	C.outline(panel, 3.5, ACCENT)
	local scale = Instance.new("UIScale")
	scale.Parent = panel
	local function fitPanel()
		local size = gui.AbsoluteSize
		scale.Scale = math.clamp(math.min((size.X - 30) / 400, (size.Y - 24) / 496), 0.1, 1)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitPanel)

	-- Header bar
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, -16, 0, 46)
	header.Position = UDim2.fromOffset(8, 8)
	header.BackgroundColor3 = ACCENT:Lerp(P.ink, 0.82)
	header.BackgroundTransparency = 0
	header.ZIndex = 2
	header.Parent = panel
	C.corner(header, UDim.new(0, 12))
	C.outline(header, 2.5, ACCENT)
	C.addHalftone(header, ACCENT, UDim.new(0, 12), 0.78, 1)

	local title = C.Text("title", "DEBUG MENU (STUDIO)", {
		size = UDim2.new(1, -60, 1, 0),
		position = UDim2.fromOffset(14, 0),
		align = Enum.TextXAlignment.Left,
		scaled = true,
		zIndex = 4,
		parent = header,
	})

	C.NeonButton({
		text = "X",
		textStyle = "small",
		size = UDim2.fromOffset(36, 36),
		depth = 2,
		anchor = Vector2.new(1, 0.5),
		position = UDim2.new(1, -6, 0.5, 0),
		zIndex = 5,
		parent = header,
		onActivated = function()
			panel.Visible = false
		end,
	}, DANGER, 2.5)

	-- Body
	local body = Instance.new("Frame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.Position = UDim2.fromOffset(14, 64)
	body.Size = UDim2.new(1, -28, 1, -104)
	body.ZIndex = 3
	body.Parent = panel
	C.list(body, Enum.FillDirection.Vertical, 10, Enum.HorizontalAlignment.Left)

	makeInputRow(body, 1, "Cash", "e.g. 5000", "SetCash", MINT, {
		{ Label = "+1K", Delta = 1000 },
		{ Label = "+10K", Delta = 10000 },
	})
	makeInputRow(body, 2, "Bank", "e.g. 2000", "SetBank", ACCENT, {
		{ Label = "+1K", Delta = 1000 },
		{ Label = "ZERO", Delta = -999999999 },
	})
	makeInputRow(body, 3, "Tokens", "e.g. 50", "SetTokens", CYAN, {
		{ Label = "+10", Delta = 10 },
		{ Label = "+50", Delta = 50 },
	})
	makeInputRow(body, 4, "Tries", "e.g. 8", "SetTries", Color3.fromHex("#C88BFF"), {
		{ Label = "+5", Delta = 5 },
		{ Label = "ZERO", Delta = -999 },
	})

	local utilRow1 = makeRow(body, 5, 40)
	C.NeonButton({
		text = "REFILL BOXES",
		textStyle = "small",
		size = UDim2.fromOffset(182, 38),
		depth = 2,
		layoutOrder = 1,
		parent = utilRow1,
		onActivated = function()
			sendDebugAction("RefillBoxes")
		end,
	}, CYAN, 2.5)
	C.NeonButton({
		text = "RESET TUTORIAL",
		textStyle = "small",
		size = UDim2.fromOffset(182, 38),
		depth = 2,
		layoutOrder = 2,
		parent = utilRow1,
		onActivated = function()
			sendDebugAction("ResetTutorial")
		end,
	}, ACCENT, 2.5)

	local utilRow2 = makeRow(body, 6, 40)
	C.NeonButton({
		text = "+1 FLOOR",
		textStyle = "small",
		size = UDim2.fromOffset(182, 38),
		depth = 2,
		layoutOrder = 1,
		parent = utilRow2,
		onActivated = function()
			sendDebugAction("AddFloor")
		end,
	}, Color3.fromHex("#C88BFF"), 2.5)
	C.NeonButton({
		text = "+1 PAD",
		textStyle = "small",
		size = UDim2.fromOffset(182, 38),
		depth = 2,
		layoutOrder = 2,
		parent = utilRow2,
		onActivated = function()
			sendDebugAction("AddPad")
		end,
	}, MINT, 2.5)

	local picker = Instance.new("Frame")
	picker.Name = "VariantPicker"
	picker.BackgroundTransparency = 1
	picker.Position = body.Position
	picker.Size = body.Size
	picker.Visible = false
	picker.Parent = panel
	local function showPicker(open: boolean)
		body.Visible = not open
		picker.Visible = open
		title.Text = if open then "FORCE VARIANT" else "DEBUG MENU (STUDIO)"
		setStatus(if open then "Same roster  •  Fresh crates and tries" else "Press P to toggle  •  Studio only")
	end
	panel:GetPropertyChangedSignal("Visible"):Connect(function()
		if not panel.Visible then showPicker(false) end
	end)
	C.NeonButton({
		name = "ForceVariant",
		text = "FORCE VARIANT",
		textStyle = "small",
		size = UDim2.fromOffset(370, 38),
		depth = 2,
		layoutOrder = 7,
		parent = body,
		onActivated = function() showPicker(true) end,
	}, Color3.fromHex("#C88BFF"), 2.5)

	local grid = Instance.new("ScrollingFrame")
	grid.Name = "Variants"
	grid.Size = UDim2.new(1, 0, 1, -48)
	grid.BackgroundTransparency = 1
	grid.BorderSizePixel = 0
	grid.ScrollBarThickness = 4
	grid.CanvasSize = UDim2.new()
	grid.AutomaticCanvasSize = Enum.AutomaticSize.Y
	grid.Parent = picker
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 5)
	padding.PaddingLeft = UDim.new(0, 5)
	padding.PaddingBottom = UDim.new(0, 6)
	padding.Parent = grid
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(174, 34)
	layout.CellPadding = UDim2.fromOffset(10, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid
	local rebuilding = false
	for i, id in MachineConfig.VariantOrder do
		local variant = MachineConfig.Variants[id]
		C.NeonButton({
			name = id,
			text = variant.DisplayName,
			textStyle = "small",
			size = layout.CellSize,
			layoutOrder = i,
			depth = 2,
			parent = grid,
			onActivated = function()
				if rebuilding then return end
				rebuilding = true
				sendDebugAction("ForceVariant", id)
				rebuilding = false
			end,
		}, variant.PrimaryColor, 2)
	end
	C.NeonButton({
		text = "BACK",
		textStyle = "small",
		size = UDim2.fromOffset(370, 36),
		position = UDim2.new(0, 0, 1, -38),
		depth = 2,
		parent = picker,
		onActivated = function() showPicker(false) end,
	}, CYAN, 2)

	local resetRow = makeRow(body, 8, 46)
	C.NeonButton({
		text = "RESET ALL PLAYER DATA",
		textStyle = "small",
		size = UDim2.fromOffset(370, 44),
		depth = 3,
		layoutOrder = 1,
		parent = resetRow,
		onActivated = function()
			sendDebugAction("ResetData")
		end,
	}, DANGER, 3)

	StatusLabel = C.Text("caption", "Press P to toggle  •  Studio only", {
		size = UDim2.new(1, -28, 0, 24),
		position = UDim2.new(0, 14, 1, -30),
		align = Enum.TextXAlignment.Center,
		color = P.textLow,
		zIndex = 4,
		parent = panel,
	})

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	fitPanel()
	Panel = panel
end

function DebugController.Toggle()
	if not RunService:IsStudio() or not Panel then
		return
	end
	Panel.Visible = not Panel.Visible
end

function DebugController.Start()
	if Started or not RunService:IsStudio() then
		return
	end
	Started = true
	buildGui()

	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.P then
			DebugController.Toggle()
		end
	end)
end

return DebugController

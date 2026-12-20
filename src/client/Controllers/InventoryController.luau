--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local FigureConfig = Shared.FigureConfig
local Format = Shared.Format
local Remotes = Shared.Remotes

local InventoryController = {}

local LocalPlayer = Players.LocalPlayer
local Gui: ScreenGui? = nil
local Panel: Frame? = nil
local GridFrame: ScrollingFrame? = nil
local CountLabel: TextLabel? = nil
local EmptyLabel: TextLabel? = nil

local LatestData: { [string]: any }? = nil
local OnToast: ((text: string, color: Color3?) -> ())? = nil
local OnPlaceRequested: ((instanceId: string) -> ())? = nil
local Started = false

local function addCorner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function addStroke(parent: Instance, color: Color3, thickness: number)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
end

function InventoryController.SetOnToast(cb: (text: string, color: Color3?) -> ())
	OnToast = cb
end

function InventoryController.SetOnPlaceRequested(cb: (instanceId: string) -> ())
	OnPlaceRequested = cb
end

local function isInstancePlaced(data: { [string]: any }, instanceId: string): boolean
	local placed = data.PlacedFigures
	if type(placed) ~= "table" then
		return false
	end
	for _, floorMap in placed do
		if type(floorMap) == "table" then
			for _, id in floorMap do
				if id == instanceId then
					return true
				end
			end
		end
	end
	return false
end

function InventoryController.Refresh()
	if not GridFrame or not CountLabel or not EmptyLabel or not LatestData then
		return
	end

	for _, child in GridFrame:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end

	local inv = LatestData.Inventory or {}
	local items: { { InstanceId: string, FigureId: string, Fig: FigureConfig.FigureDefinition } } = {}
	for instanceId, entry in inv do
		if type(entry) == "table" and type(entry.FigureId) == "string" then
			local fig = FigureConfig.GetById(entry.FigureId)
			if fig then
				table.insert(items, {
					InstanceId = tostring(instanceId),
					FigureId = entry.FigureId,
					Fig = fig,
				})
			end
		end
	end

	-- Sort highest rarity first, then display name
	table.sort(items, function(a, b)
		local rA = FigureConfig.Rarities[a.Fig.Rarity].Order
		local rB = FigureConfig.Rarities[b.Fig.Rarity].Order
		if rA ~= rB then
			return rA > rB
		end
		return a.Fig.DisplayName < b.Fig.DisplayName
	end)

	CountLabel.Text = ("Figures: %d"):format(#items)
	EmptyLabel.Visible = #items == 0

	local sellRemote = Remotes.GetFolder():WaitForChild(Remotes.FunctionNames.SellFigure) :: RemoteFunction

	for idx, item in items do
		local fig = item.Fig
		local rarity = FigureConfig.Rarities[fig.Rarity]
		local placed = isInstancePlaced(LatestData, item.InstanceId)

		local card = Instance.new("Frame")
		card.Name = "Card_" .. item.InstanceId
		card.LayoutOrder = idx
		card.BackgroundColor3 = Color3.fromRGB(248, 250, 255)
		card.Parent = GridFrame
		addCorner(card, 12)
		addStroke(card, rarity.Color, 3)

		local badge = Instance.new("TextLabel")
		badge.Size = UDim2.new(1, -12, 0, 20)
		badge.Position = UDim2.fromOffset(6, 6)
		badge.BackgroundColor3 = rarity.Color
		badge.Font = Enum.Font.FredokaOne
		badge.Text = rarity.DisplayName:upper()
		badge.TextColor3 = Color3.new(1, 1, 1)
		badge.TextSize = 12
		badge.Parent = card
		addCorner(badge, 6)

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Size = UDim2.new(1, -12, 0, 34)
		nameLbl.Position = UDim2.fromOffset(6, 30)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = Enum.Font.FredokaOne
		nameLbl.Text = fig.DisplayName
		nameLbl.TextColor3 = Color3.fromRGB(36, 46, 68)
		nameLbl.TextSize = 14
		nameLbl.TextWrapped = true
		nameLbl.Parent = card

		local incLbl = Instance.new("TextLabel")
		incLbl.Size = UDim2.new(1, -12, 0, 20)
		incLbl.Position = UDim2.fromOffset(6, 66)
		incLbl.BackgroundTransparency = 1
		incLbl.Font = Enum.Font.FredokaOne
		incLbl.Text = Format.CashPerSec(fig.BaseIncomePerSec)
		incLbl.TextColor3 = Color3.fromRGB(48, 168, 92)
		incLbl.TextSize = 13
		incLbl.Parent = card

		local actionBtn = Instance.new("TextButton")
		actionBtn.Size = UDim2.new(1, -16, 0, 34)
		actionBtn.AnchorPoint = Vector2.new(0.5, 1)
		actionBtn.Position = UDim2.new(0.5, 0, 1, -8)
		actionBtn.Font = Enum.Font.FredokaOne
		actionBtn.TextSize = 12
		actionBtn.TextColor3 = Color3.new(1, 1, 1)
		actionBtn.Parent = card
		addCorner(actionBtn, 8)

		if placed then
			actionBtn.BackgroundColor3 = Color3.fromRGB(128, 140, 162)
			actionBtn.Text = "PLACED"
			actionBtn.Active = false
		elseif OnPlaceRequested then
			actionBtn.BackgroundColor3 = Color3.fromRGB(64, 168, 255)
			actionBtn.Text = "PLACE"
			actionBtn.MouseButton1Click:Connect(function()
				if OnPlaceRequested then
					OnPlaceRequested(item.InstanceId)
				end
			end)
		else
			actionBtn.BackgroundColor3 = Color3.fromRGB(235, 82, 82)
			actionBtn.Text = "SELL " .. Format.Cash(fig.SellValue)
			actionBtn.MouseButton1Click:Connect(function()
				actionBtn.Active = false
				actionBtn.Text = "..."
				local ok, res = pcall(function()
					return sellRemote:InvokeServer(item.InstanceId)
				end)
				if ok and type(res) == "table" and res.Ok then
					if OnToast then
						OnToast(res.Message or "Sold figure!", Color3.fromRGB(58, 198, 112))
					end
				else
					local errText = if ok and type(res) == "table" and res.Error then res.Error else "Sell failed."
					if OnToast then
						OnToast(errText, Color3.fromRGB(228, 72, 72))
					end
					actionBtn.Active = true
					actionBtn.Text = "SELL " .. Format.Cash(fig.SellValue)
				end
			end)
		end
	end
end

function InventoryController.UpdateState(data: { [string]: any })
	LatestData = data
	if Panel and Panel.Visible then
		InventoryController.Refresh()
	end
end

function InventoryController.Toggle()
	if not Panel then
		return
	end
	Panel.Visible = not Panel.Visible
	if Panel.Visible then
		InventoryController.Refresh()
	end
end

function InventoryController.SetVisible(visible: boolean)
	if not Panel then
		return
	end
	Panel.Visible = visible
	if visible then
		InventoryController.Refresh()
	end
end

function InventoryController.Start()
	if Started then
		return
	end
	Started = true

	local playerGui = LocalPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "ClawanimeInventory"
	gui.DisplayOrder = 25
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui
	Gui = gui

	local panel = Instance.new("Frame")
	panel.Name = "InventoryPanel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.84, 0.72)
	panel.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	panel.Visible = false
	panel.Parent = gui
	addCorner(panel, 18)
	addStroke(panel, Color3.fromRGB(48, 62, 92), 4)
	Panel = panel

	local sizeConstraint = Instance.new("UISizeConstraint")
	sizeConstraint.MaxSize = Vector2.new(680, 460)
	sizeConstraint.MinSize = Vector2.new(300, 260)
	sizeConstraint.Parent = panel

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -160, 0, 44)
	title.Position = UDim2.fromOffset(18, 10)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.FredokaOne
	title.Text = "MY FIGURES"
	title.TextColor3 = Color3.fromRGB(36, 46, 68)
	title.TextSize = 24
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = panel

	local countLbl = Instance.new("TextLabel")
	countLbl.Size = UDim2.fromOffset(110, 32)
	countLbl.AnchorPoint = Vector2.new(1, 0)
	countLbl.Position = UDim2.new(1, -66, 0, 16)
	countLbl.BackgroundTransparency = 1
	countLbl.Font = Enum.Font.FredokaOne
	countLbl.Text = "Figures: 0"
	countLbl.TextColor3 = Color3.fromRGB(92, 108, 138)
	countLbl.TextSize = 15
	countLbl.TextXAlignment = Enum.TextXAlignment.Right
	countLbl.Parent = panel
	CountLabel = countLbl

	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.fromOffset(44, 44)
	closeBtn.AnchorPoint = Vector2.new(1, 0)
	closeBtn.Position = UDim2.new(1, -12, 0, 10)
	closeBtn.BackgroundColor3 = Color3.fromRGB(238, 78, 86)
	closeBtn.Font = Enum.Font.FredokaOne
	closeBtn.Text = "X"
	closeBtn.TextColor3 = Color3.new(1, 1, 1)
	closeBtn.TextSize = 20
	closeBtn.Parent = panel
	addCorner(closeBtn, 12)
	closeBtn.MouseButton1Click:Connect(function()
		InventoryController.SetVisible(false)
	end)

	local gridScroll = Instance.new("ScrollingFrame")
	gridScroll.Name = "FigureGrid"
	gridScroll.Position = UDim2.fromOffset(14, 64)
	gridScroll.Size = UDim2.new(1, -28, 1, -78)
	gridScroll.BackgroundColor3 = Color3.fromRGB(236, 242, 252)
	gridScroll.ScrollBarThickness = 8
	gridScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	gridScroll.CanvasSize = UDim2.fromOffset(0, 0)
	gridScroll.BorderSizePixel = 0
	gridScroll.Parent = panel
	addCorner(gridScroll, 12)
	GridFrame = gridScroll

	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.PaddingTop = UDim.new(0, 10)
	pad.PaddingBottom = UDim.new(0, 10)
	pad.Parent = gridScroll

	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellSize = UDim2.fromOffset(132, 134)
	gridLayout.CellPadding = UDim2.fromOffset(10, 10)
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.Parent = gridScroll

	local emptyLbl = Instance.new("TextLabel")
	emptyLbl.Size = UDim2.new(1, -40, 0, 60)
	emptyLbl.AnchorPoint = Vector2.new(0.5, 0.5)
	emptyLbl.Position = UDim2.fromScale(0.5, 0.5)
	emptyLbl.BackgroundTransparency = 1
	emptyLbl.Font = Enum.Font.FredokaOne
	emptyLbl.Text = "No figures yet! Grab a box from your Claw Machine!"
	emptyLbl.TextColor3 = Color3.fromRGB(98, 112, 138)
	emptyLbl.TextSize = 18
	emptyLbl.TextWrapped = true
	emptyLbl.Visible = true
	emptyLbl.Parent = panel
	EmptyLabel = emptyLbl

	-- Keep reference valid
	if Gui then
		Gui.Enabled = true
	end
end

return InventoryController

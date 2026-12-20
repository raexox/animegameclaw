--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local FigureConfig = Shared.FigureConfig
local Format = Shared.Format
local MachineConfig = Shared.MachineConfig
local Remotes = Shared.Remotes

local IndexController = {}

local LocalPlayer = Players.LocalPlayer
local Panel: Frame? = nil
local RerollInfoLbl: TextLabel? = nil
local RerollStatsLbl: TextLabel? = nil
local OddsLbl: TextLabel? = nil
local ConstructBtn: TextButton? = nil
local ListScroll: ScrollingFrame? = nil

local LatestData: { [string]: any }? = nil
local OnToast: ((text: string, color: Color3?) -> ())? = nil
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

function IndexController.SetOnToast(cb: (text: string, color: Color3?) -> ())
	OnToast = cb
end

local function toast(msg: string, color: Color3?)
	if OnToast then
		OnToast(msg, color)
	end
end

type RosterGroup = {
	PoolId: MachineConfig.PoolId,
	SubRosterId: string?,
	Name: string,
	Accent: Color3,
}

local function getAllRosterGroups(): { RosterGroup }
	local groups: { RosterGroup } = {}
	for _, poolId in MachineConfig.PoolOrder do
		local pool = MachineConfig.Pools[poolId]
		if pool then
			if pool.SubRosters and #pool.SubRosters > 0 then
				for _, sub in pool.SubRosters do
					table.insert(groups, {
						PoolId = pool.Id,
						SubRosterId = sub.Id,
						Name = sub.DisplayName,
						Accent = sub.AccentColor,
					})
				end
			else
				table.insert(groups, {
					PoolId = pool.Id,
					SubRosterId = nil,
					Name = pool.DisplayName,
					Accent = pool.AccentColor,
				})
			end
		end
	end
	return groups
end

local function formatOddsSummary(
	poolId: MachineConfig.PoolId,
	subRosterId: string?,
	tierId: MachineConfig.TierId
): string
	local odds = FigureConfig.GetOddsTable(poolId, subRosterId, tierId, 1.0)
	local byRarity: { [string]: number } = {}
	for _, entry in odds do
		byRarity[entry.Figure.Rarity] = (byRarity[entry.Figure.Rarity] or 0) + entry.Chance
	end
	local parts: { string } = {}
	for _, rId in FigureConfig.RarityOrder do
		local c = byRarity[rId]
		if c and c > 0 then
			table.insert(parts, ("%s %s"):format(rId:sub(1, 3):upper(), Format.Odds(c)))
		end
	end
	return "Odds: " .. table.concat(parts, "  •  ")
end

function IndexController.Refresh()
	if not Panel or not Panel.Visible or not LatestData then
		return
	end
	if not RerollInfoLbl or not RerollStatsLbl or not OddsLbl or not ConstructBtn or not ListScroll then
		return
	end

	-- Top preview card: show PendingRoll if present, otherwise CurrentMachine
	local pending = LatestData.PendingRoll
	local preview = if type(pending) == "table" then pending else LatestData.CurrentMachine
	if type(preview) == "table" then
		local poolId = preview.PoolId :: MachineConfig.PoolId
		local subId: string? = preview.SubRosterId
		local tierId = preview.TierId :: MachineConfig.TierId
		local tier = MachineConfig.Tiers[tierId] or MachineConfig.Tiers.Normal
		local display = MachineConfig.GetMachineDisplayName(poolId, subId, tierId)

		if type(pending) == "table" then
			local cost = tonumber(pending.ConstructCost) or MachineConfig.GetConstructCost(poolId, subId, tierId)
			RerollInfoLbl.Text = "PREVIEW: " .. display
			RerollStatsLbl.Text = ("Boxes: %d  •  Tries: %d  •  Luck: %.1fx  •  Build: %s"):format(
				tier.BoxCount,
				tier.ClawTries,
				tier.LuckMultiplier,
				Format.Cash(cost)
			)
			ConstructBtn.Text = "BUILD " .. Format.Cash(cost)
			ConstructBtn.BackgroundColor3 = Color3.fromRGB(58, 198, 112)
			ConstructBtn.Active = true
		else
			RerollInfoLbl.Text = "CURRENT: " .. display
			RerollStatsLbl.Text = ("Boxes: %d/%d  •  Tries: %d/%d  •  Luck: %.1fx"):format(
				tonumber(preview.BoxesRemaining) or tier.BoxCount,
				tier.BoxCount,
				tonumber(preview.TriesRemaining) or tier.ClawTries,
				tier.ClawTries,
				tier.LuckMultiplier
			)
			ConstructBtn.Text = "REROLL FIRST"
			ConstructBtn.BackgroundColor3 = Color3.fromRGB(132, 142, 162)
			ConstructBtn.Active = false
		end
		OddsLbl.Text = formatOddsSummary(poolId, subId, tierId)
	end

	-- Roster checklist + 100% mastery direct select (Normal only)
	for _, child in ListScroll:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end

	local discovered = LatestData.DiscoveredFigures or {}
	local directRemote = Remotes.GetFolder():WaitForChild(Remotes.FunctionNames.DirectSelectMachine) :: RemoteFunction

	for idx, grp in getAllRosterGroups() do
		local roster = FigureConfig.GetRoster(grp.PoolId, grp.SubRosterId)
		local total = #roster
		local unlocked = 0
		for _, fig in roster do
			if discovered[fig.Id] then
				unlocked += 1
			end
		end
		local mastered = total > 0 and unlocked >= total
		local normalCost = MachineConfig.GetConstructCost(grp.PoolId, grp.SubRosterId, "Normal")

		local row = Instance.new("Frame")
		row.LayoutOrder = idx
		row.Size = UDim2.new(1, -10, 0, 58)
		row.BackgroundColor3 = Color3.fromRGB(248, 250, 255)
		row.Parent = ListScroll
		addCorner(row, 10)
		addStroke(row, if mastered then Color3.fromRGB(255, 198, 52) else grp.Accent, 2.5)

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Size = UDim2.new(1, -170, 0, 24)
		nameLbl.Position = UDim2.fromOffset(12, 6)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = Enum.Font.FredokaOne
		nameLbl.Text = grp.Name .. (if mastered then "  ★ MASTERED" else "")
		nameLbl.TextColor3 = Color3.fromRGB(36, 46, 68)
		nameLbl.TextSize = 15
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.Parent = row

		local progLbl = Instance.new("TextLabel")
		progLbl.Size = UDim2.new(1, -170, 0, 20)
		progLbl.Position = UDim2.fromOffset(12, 30)
		progLbl.BackgroundTransparency = 1
		progLbl.Font = Enum.Font.FredokaOne
		progLbl.Text = ("%d / %d figures  •  Normal Build: %s"):format(unlocked, total, Format.Cash(normalCost))
		progLbl.TextColor3 = Color3.fromRGB(92, 108, 138)
		progLbl.TextSize = 12
		progLbl.TextXAlignment = Enum.TextXAlignment.Left
		progLbl.Parent = row

		local selectBtn = Instance.new("TextButton")
		selectBtn.Size = UDim2.fromOffset(146, 40)
		selectBtn.AnchorPoint = Vector2.new(1, 0.5)
		selectBtn.Position = UDim2.new(1, -10, 0.5, 0)
		selectBtn.Font = Enum.Font.FredokaOne
		selectBtn.TextSize = 13
		selectBtn.TextColor3 = Color3.new(1, 1, 1)
		selectBtn.Parent = row
		addCorner(selectBtn, 8)

		if mastered then
			selectBtn.BackgroundColor3 = Color3.fromRGB(58, 198, 112)
			selectBtn.Text = "SELECT " .. Format.Cash(normalCost)
			selectBtn.MouseButton1Click:Connect(function()
				selectBtn.Active = false
				local ok, res = pcall(function()
					return directRemote:InvokeServer(grp.PoolId, grp.SubRosterId)
				end)
				if ok and type(res) == "table" and res.Ok then
					toast(res.Message or "Installing machine!", Color3.fromRGB(58, 198, 112))
					IndexController.SetVisible(false)
				else
					toast(
						if ok and type(res) == "table" and res.Error then res.Error else "Selection failed.",
						Color3.fromRGB(228, 72, 72)
					)
					selectBtn.Active = true
				end
			end)
		else
			selectBtn.BackgroundColor3 = Color3.fromRGB(168, 178, 198)
			selectBtn.Text = "LOCKED (" .. tostring(unlocked) .. "/" .. tostring(total) .. ")"
			selectBtn.Active = false
		end
	end
end

function IndexController.UpdateState(data: { [string]: any })
	LatestData = data
	if Panel and Panel.Visible then
		IndexController.Refresh()
	end
end

function IndexController.Toggle()
	if not Panel then
		return
	end
	Panel.Visible = not Panel.Visible
	if Panel.Visible then
		IndexController.Refresh()
	end
end

function IndexController.SetVisible(visible: boolean)
	if not Panel then
		return
	end
	Panel.Visible = visible
	if visible then
		IndexController.Refresh()
	end
end

function IndexController.Start()
	if Started then
		return
	end
	Started = true

	local playerGui = LocalPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "ClawanimeIndexUI"
	gui.DisplayOrder = 27
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui

	local panel = Instance.new("Frame")
	panel.Name = "IndexPanel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.86, 0.78)
	panel.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	panel.Visible = false
	panel.Parent = gui
	addCorner(panel, 18)
	addStroke(panel, Color3.fromRGB(48, 62, 92), 4)
	Panel = panel

	local sizeCon = Instance.new("UISizeConstraint")
	sizeCon.MaxSize = Vector2.new(680, 500)
	sizeCon.MinSize = Vector2.new(320, 300)
	sizeCon.Parent = panel

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -80, 0, 40)
	title.Position = UDim2.fromOffset(18, 10)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.FredokaOne
	title.Text = "MACHINES & INDEX"
	title.TextColor3 = Color3.fromRGB(36, 46, 68)
	title.TextSize = 23
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = panel

	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.fromOffset(44, 44)
	closeBtn.AnchorPoint = Vector2.new(1, 0)
	closeBtn.Position = UDim2.new(1, -12, 0, 10)
	closeBtn.BackgroundColor3 = Color3.fromRGB(238, 78, 86)
	closeBtn.Font = Enum.Font.FredokaOne
	closeBtn.Text = "X"
	closeBtn.TextColor3 = Color3.new(1, 1, 1)
	closeBtn.TextSize = 18
	closeBtn.Parent = panel
	addCorner(closeBtn, 12)
	closeBtn.MouseButton1Click:Connect(function()
		IndexController.SetVisible(false)
	end)

	-- Reroll / Construct card
	local card = Instance.new("Frame")
	card.Position = UDim2.fromOffset(16, 58)
	card.Size = UDim2.new(1, -32, 0, 134)
	card.BackgroundColor3 = Color3.fromRGB(238, 244, 255)
	card.Parent = panel
	addCorner(card, 14)
	addStroke(card, Color3.fromRGB(72, 168, 255), 3)

	local rInfo = Instance.new("TextLabel")
	rInfo.Size = UDim2.new(1, -24, 0, 28)
	rInfo.Position = UDim2.fromOffset(12, 8)
	rInfo.BackgroundTransparency = 1
	rInfo.Font = Enum.Font.FredokaOne
	rInfo.Text = "CURRENT: Normal Star Sphere Saga"
	rInfo.TextColor3 = Color3.fromRGB(36, 46, 68)
	rInfo.TextSize = 18
	rInfo.TextXAlignment = Enum.TextXAlignment.Left
	rInfo.Parent = card
	RerollInfoLbl = rInfo

	local rStats = Instance.new("TextLabel")
	rStats.Size = UDim2.new(1, -24, 0, 22)
	rStats.Position = UDim2.fromOffset(12, 36)
	rStats.BackgroundTransparency = 1
	rStats.Font = Enum.Font.FredokaOne
	rStats.Text = ""
	rStats.TextColor3 = Color3.fromRGB(76, 92, 124)
	rStats.TextSize = 13
	rStats.TextXAlignment = Enum.TextXAlignment.Left
	rStats.Parent = card
	RerollStatsLbl = rStats

	local oLbl = Instance.new("TextLabel")
	oLbl.Size = UDim2.new(1, -24, 0, 20)
	oLbl.Position = UDim2.fromOffset(12, 58)
	oLbl.BackgroundTransparency = 1
	oLbl.Font = Enum.Font.FredokaOne
	oLbl.Text = "Odds: ..."
	oLbl.TextColor3 = Color3.fromRGB(122, 68, 198)
	oLbl.TextSize = 12
	oLbl.TextXAlignment = Enum.TextXAlignment.Left
	oLbl.TextTruncate = Enum.TextTruncate.AtEnd
	oLbl.Parent = card
	OddsLbl = oLbl

	local rerollBtn = Instance.new("TextButton")
	rerollBtn.Size = UDim2.new(0.47, 0, 0, 40)
	rerollBtn.Position = UDim2.fromOffset(12, 84)
	rerollBtn.BackgroundColor3 = Color3.fromRGB(64, 168, 255)
	rerollBtn.Font = Enum.Font.FredokaOne
	rerollBtn.Text = "FREE REROLL"
	rerollBtn.TextColor3 = Color3.new(1, 1, 1)
	rerollBtn.TextSize = 16
	rerollBtn.Parent = card
	addCorner(rerollBtn, 10)

	local constructBtn = Instance.new("TextButton")
	constructBtn.Size = UDim2.new(0.47, 0, 0, 40)
	constructBtn.AnchorPoint = Vector2.new(1, 0)
	constructBtn.Position = UDim2.new(1, -12, 0, 84)
	constructBtn.BackgroundColor3 = Color3.fromRGB(132, 142, 162)
	constructBtn.Font = Enum.Font.FredokaOne
	constructBtn.Text = "REROLL FIRST"
	constructBtn.TextColor3 = Color3.new(1, 1, 1)
	constructBtn.TextSize = 16
	constructBtn.Parent = card
	addCorner(constructBtn, 10)
	ConstructBtn = constructBtn

	local rerollRemote = Remotes.GetFolder():WaitForChild(Remotes.FunctionNames.RerollMachine) :: RemoteFunction
	local constructRemote = Remotes.GetFolder():WaitForChild(Remotes.FunctionNames.ConstructMachine) :: RemoteFunction

	rerollBtn.MouseButton1Click:Connect(function()
		local ok, res = pcall(function()
			return rerollRemote:InvokeServer()
		end)
		if ok and type(res) == "table" and res.Ok then
			toast(res.Message or "Rerolled machine!", Color3.fromRGB(64, 168, 255))
		else
			toast(
				if ok and type(res) == "table" and res.Error then res.Error else "Reroll failed.",
				Color3.fromRGB(228, 72, 72)
			)
		end
	end)

	constructBtn.MouseButton1Click:Connect(function()
		if not constructBtn.Active then
			return
		end
		local ok, res = pcall(function()
			return constructRemote:InvokeServer()
		end)
		if ok and type(res) == "table" and res.Ok then
			toast(res.Message or "Construction crew arriving!", Color3.fromRGB(58, 198, 112))
			IndexController.SetVisible(false)
		else
			toast(
				if ok and type(res) == "table" and res.Error then res.Error else "Cannot construct yet.",
				Color3.fromRGB(228, 72, 72)
			)
		end
	end)

	-- Roster Mastery list
	local list = Instance.new("ScrollingFrame")
	list.Position = UDim2.fromOffset(16, 204)
	list.Size = UDim2.new(1, -32, 1, -220)
	list.BackgroundColor3 = Color3.fromRGB(236, 242, 252)
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 8
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.fromOffset(0, 0)
	list.Parent = panel
	addCorner(list, 12)
	ListScroll = list

	local lPad = Instance.new("UIPadding")
	lPad.PaddingLeft = UDim.new(0, 8)
	lPad.PaddingRight = UDim.new(0, 8)
	lPad.PaddingTop = UDim.new(0, 8)
	lPad.PaddingBottom = UDim.new(0, 8)
	lPad.Parent = list

	local lLayout = Instance.new("UIListLayout")
	lLayout.Padding = UDim.new(0, 8)
	lLayout.SortOrder = Enum.SortOrder.LayoutOrder
	lLayout.Parent = list
end

return IndexController

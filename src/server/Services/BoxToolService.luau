--!strict
-- Syncs unopened, unplaced figure boxes in a player's inventory into Roblox Tools on their hotbar/Backpack.
-- Holding a box tool shows just the box/crate model with a BillboardGui above it displaying:
--   1. Rarity  2. Roster  3. Cost/Value

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local ArtConfig = Shared.ArtConfig
local BoxRevealConfig = Shared.BoxRevealConfig
local FigureConfig = Shared.FigureConfig
local Format = Shared.Format
local MachineConfig = Shared.MachineConfig

local DataService = require(script.Parent:WaitForChild("DataService"))
local ShowroomService = require(script.Parent:WaitForChild("ShowroomService"))
local ArtKit = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("ArtKit"))

local BoxToolService = {}
local Started = false
local PendingToolIds: { [string]: boolean } = {} -- hides won box from hotbar until it finishes falling into the chute

function BoxToolService.DelayTool(player: Player, instanceId: string, delaySeconds: number)
	PendingToolIds[instanceId] = true
	task.delay(math.max(0, delaySeconds), function()
		PendingToolIds[instanceId] = nil
		if not player.Parent then
			return
		end
		local liveData = DataService.GetData(player)
		if liveData then
			BoxToolService.SyncPlayer(player, liveData)
			BoxToolService.EquipBox(player, instanceId)
		end
	end)
end

local function isPlaced(data: DataService.PlayerData, instanceId: string): boolean
	for _, floorMap in data.PlacedFigures do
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

local function makeBillboard(
	handle: BasePart,
	rarityName: string,
	rarityColor: Color3,
	rosterName: string,
	costText: string,
	tierId: MachineConfig.TierId
)
	local cfg = BoxRevealConfig.Tool
	local lines: { string } = {}
	if tierId ~= "Normal" then
		local tier = MachineConfig.Tiers[tierId]
		table.insert(lines, ('<font color="#%s">%s</font>'):format(tier.PrimaryColor:ToHex(), tier.DisplayName:upper()))
	end
	if cfg.ShowRarity then
		table.insert(lines, ('<font color="#%s">%s</font>'):format(rarityColor:ToHex(), rarityName:upper()))
	end
	if cfg.ShowRoster then
		table.insert(lines, rosterName)
	end
	if cfg.ShowCost then
		table.insert(lines, ('<font color="#7BF5A6">%s</font>'):format(costText))
	end
	if #lines == 0 then
		return
	end

	local gui = Instance.new("BillboardGui")
	gui.Name = "BoxInfoBillboard"
	gui.Adornee = handle
	gui.Size = UDim2.fromScale(cfg.BillboardWidth, cfg.BillboardHeight)
	gui.StudsOffset = Vector3.new(0, cfg.BillboardOffsetY, 0)
	gui.MaxDistance = 45
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false
	gui.Parent = handle

	local label = Instance.new("TextLabel")
	label.Name = "InfoLabel"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.RichText = true
	label.Text = table.concat(lines, "\n")
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextScaled = true
	label.Parent = gui

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(16, 18, 30)
	stroke.Thickness = 2.5
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Parent = label
end

local function weldTo(handle: BasePart, part: BasePart)
	part.Anchored = false
	part.CanCollide = false
	part.Massless = true
	part.CFrame = handle.CFrame
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = part
	weld.Parent = part
end

local function buildBoxTool(item: DataService.InventoryItem, fig: FigureConfig.FigureDefinition): Tool
	local rarity = FigureConfig.Rarities[fig.Rarity]
	local poolId = (item.PoolId or fig.PoolId) :: MachineConfig.PoolId
	local subRosterId = item.SubRosterId or fig.SubRosterId
	local tierId = MachineConfig.NormalizeTierId(item.TierId)
	local tier = MachineConfig.Tiers[tierId]
	local tierPrefix = if tierId ~= "Normal" then tier.DisplayName .. " " else ""
	local rosterName = MachineConfig.GetMachineDisplayName(poolId, subRosterId)
	local accent = MachineConfig.GetAccentColor(poolId, subRosterId)
	local sellValue = MachineConfig.GetFigureSellValue(fig.SellValue, tierId)
	local costText = Format.Cash(sellValue)
	local scale = BoxRevealConfig.Tool.ToolScale

	local tool = Instance.new("Tool")
	tool.Name = ("%s%s %s Box"):format(tierPrefix, rarity.DisplayName, rosterName)
	tool.ToolTip = ("%s%s • %s • %s"):format(tierPrefix, rarity.DisplayName, rosterName, costText)
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool.Grip = BoxRevealConfig.Tool.GripOffset
	tool:SetAttribute("IsFigureBox", true)
	tool:SetAttribute("InstanceId", item.InstanceId)
	tool:SetAttribute("FigureId", fig.Id)
	tool:SetAttribute("PoolId", poolId)
	tool:SetAttribute("SubRosterId", subRosterId or "")
	tool:SetAttribute("TierId", tierId)
	tool:SetAttribute("Rarity", fig.Rarity)
	tool:SetAttribute("RosterName", rosterName)
	tool:SetAttribute("BoxCost", sellValue)

	local art = ArtConfig.GetRosterArt(subRosterId)
	local handle: BasePart? = nil
	local boxTop: BasePart? = nil
	local usedTieredCrate = false
	if art and ArtKit.Has(art.Crate) then
		handle = ArtKit.PlaceCrate(art.Crate, tierId, tool, CFrame.identity, { Name = "Handle", Scale = scale }, 8)
		usedTieredCrate = handle ~= nil
	end
	if not handle then
		local cap = ArtKit.Place("Capsule_Bottom", tool, CFrame.identity, { Name = "Handle" })
		if cap then
			handle = cap
			local top = ArtKit.Place("Capsule_Top", tool, CFrame.identity, { Name = "BoxTop", Color = accent })
			if top then
				boxTop = top
				if scale ~= 1.0 then
					top.Size *= scale
				end
				weldTo(cap, top)
			end
		else
			local part = Instance.new("Part")
			part.Name = "Handle"
			part.Size = BoxRevealConfig.Tool.FallbackBoxSize * scale
			part.Color = rarity.Color
			part.Material = Enum.Material.SmoothPlastic
			part.Parent = tool
			handle = part
		end
	end

	local h = handle :: BasePart
	if h.Name ~= "Handle" then
		h.Name = "Handle"
	end
	if art and not usedTieredCrate and scale ~= 1.0 then
		h.Size *= scale
	end
	if usedTieredCrate then
		-- The grip is in Handle space: the chest's rear face meets the palm.
		tool.Grip = CFrame.new(0, -0.08, h.Size.Z / 2 + 0.03)
	end
	h.Anchored = false
	h.CanCollide = false
	h.Massless = true
	if not usedTieredCrate then
		ArtKit.ApplyCrateTier(h, tierId, 8)
	end
	if boxTop and tierId ~= "Normal" then
		boxTop.Color = tier.PrimaryColor
		boxTop.Material = Enum.Material.Metal
		boxTop.Reflectance = 0.25
	end
	makeBillboard(h, rarity.DisplayName, rarity.Color, rosterName, costText, tierId)

	return tool
end

function BoxToolService.SyncPlayer(player: Player, data: DataService.PlayerData)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack then
		return
	end
	local char = player.Character

	-- Collect existing box tools across Backpack and Character
	local existing: { [string]: Tool } = {}
	for _, container in { backpack, char } do
		if container then
			for _, child in container:GetChildren() do
				if child:IsA("Tool") and child:GetAttribute("IsFigureBox") == true then
					local instId = child:GetAttribute("InstanceId")
					if type(instId) == "string" then
						existing[instId] = child
					end
				end
			end
		end
	end

	local wanted: { [string]: boolean } = {}
	for instId, item in data.Inventory do
		if
			type(item) == "table"
			and item.Unopened == true
			and not isPlaced(data, instId)
			and not PendingToolIds[instId]
		then
			local fig = FigureConfig.GetById(item.FigureId)
			if fig then
				wanted[instId] = true
				if not existing[instId] then
					local tool = buildBoxTool(item, fig)
					tool.Parent = backpack
				end
			end
		end
	end

	for instId, tool in existing do
		if not wanted[instId] then
			tool:Destroy()
		end
	end
end

function BoxToolService.EquipBox(player: Player, instanceId: string)
	if not BoxRevealConfig.Tool.AutoEquipOnWin then
		return
	end
	local backpack = player:FindFirstChildOfClass("Backpack")
	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if not backpack or not hum then
		return
	end
	for _, child in backpack:GetChildren() do
		if child:IsA("Tool") and child:GetAttribute("InstanceId") == instanceId then
			hum:EquipTool(child)
			return
		end
	end
end

function BoxToolService.Start()
	if Started then
		return
	end
	Started = true

	ShowroomService.OnStatePushed(function(player: Player, data: DataService.PlayerData)
		BoxToolService.SyncPlayer(player, data)
	end)

	local function hookPlayer(player: Player)
		player.CharacterAdded:Connect(function()
			task.defer(function()
				local data = DataService.GetData(player)
				if data then
					BoxToolService.SyncPlayer(player, data)
				end
			end)
		end)
	end
	Players.PlayerAdded:Connect(hookPlayer)
	for _, p in Players:GetPlayers() do
		hookPlayer(p)
	end
end

return BoxToolService

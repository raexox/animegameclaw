--!strict
-- Mirror unplaced items into the Roblox Backpack. Crates stack, upgraded cases keep their own IDs.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local ArtConfig = Shared.ArtConfig
local BoxRevealConfig = Shared.BoxRevealConfig
local CrateConfig = Shared.CrateConfig
local FigureConfig = Shared.FigureConfig
local Format = Shared.Format
local MachineConfig = Shared.MachineConfig

local DataService = require(script.Parent:WaitForChild("DataService"))
local PlotService = require(script.Parent:WaitForChild("PlotService"))
local RemoteService = require(script.Parent:WaitForChild("RemoteService"))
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

local function makeBillboard(handle: BasePart, crate: CrateConfig.Crate, costText: string)
	local cfg = BoxRevealConfig.Tool
	local gui = Instance.new("BillboardGui")
	gui.Name = "BoxInfoBillboard"
	gui.Adornee = handle
	gui.StudsOffset = Vector3.new(0, cfg.BillboardOffsetY, 0)
	gui.MaxDistance = 45
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false
	gui:SetAttribute("VariantId", crate.VariantId)
	if cfg.ShowRoster then
		gui:SetAttribute("Roster", crate.RosterName)
		gui:SetAttribute("RosterColor", MachineConfig.GetAccentColor(crate.PoolId, crate.SubRosterId))
	end
	if cfg.ShowCost then
		gui:SetAttribute("Money", "Sell " .. costText)
	end
	gui:AddTag("ShowroomLabel")
	gui.Parent = handle
end

local function weldTo(handle: BasePart, part: BasePart)
	part.Anchored = false
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = part
	weld.Parent = part
end

local function buildBoxTool(crate: CrateConfig.Crate): Tool
	local poolId, subRosterId, variantId = crate.PoolId, crate.SubRosterId, crate.VariantId
	local variant = MachineConfig.Variants[variantId]
	local rosterName = crate.RosterName
	local accent = MachineConfig.GetAccentColor(poolId, subRosterId)
	local sellValue = crate.SellValue
	local costText = Format.Cash(sellValue)
	local scale = BoxRevealConfig.Tool.ToolScale

	local tool = Instance.new("Tool")
	tool.ToolTip = ("%s | Sell %s"):format(crate.Name, costText)
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool.Grip = BoxRevealConfig.Tool.GripOffset
	tool:SetAttribute("IsFigureBox", true)
	tool:SetAttribute("CrateKey", crate.Key)
	tool:SetAttribute("PoolId", poolId)
	tool:SetAttribute("SubRosterId", subRosterId or "")
	tool:SetAttribute("VariantId", variantId)
	tool:SetAttribute("RosterName", rosterName)
	tool:SetAttribute("BoxCost", sellValue)
	tool:SetAttribute("SellValue", sellValue)

	local art = ArtConfig.GetRosterArt(subRosterId)
	local handle: BasePart? = nil
	local boxTop: BasePart? = nil
	local usedVariantCrate = false
	if art and ArtKit.Has(art.Crate) then
		handle = ArtKit.PlaceCrate(art.Crate, variantId, tool, CFrame.identity, { Name = "Handle", Scale = scale }, 8)
		usedVariantCrate = handle ~= nil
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
				top.CFrame = cap.CFrame
				weldTo(cap, top)
			end
		else
			local part = Instance.new("Part")
			part.Name = "Handle"
			part.Size = BoxRevealConfig.Tool.FallbackBoxSize * scale
			part.Color = accent
			part.Material = Enum.Material.SmoothPlastic
			part.Parent = tool
			handle = part
		end
	end

	local h = handle :: BasePart
	if h.Name ~= "Handle" then
		h.Name = "Handle"
	end
	if art and not usedVariantCrate and scale ~= 1.0 then
		h.Size *= scale
	end
	if usedVariantCrate then
		-- The grip is in Handle space: the chest's rear face meets the palm.
		tool.Grip = CFrame.new(0, -0.08, h.Size.Z / 2 + 0.03)
	end
	h.Anchored = false
	h.CanCollide = false
	h.Massless = true
	if not usedVariantCrate then
		ArtKit.ApplyCrateVariant(h, variantId, 8)
	end
	if boxTop and variantId ~= "Normal" then
		boxTop.Color = variant.PrimaryColor
		boxTop.Material = Enum.Material.Metal
		boxTop.Reflectance = 0.25
	end
	makeBillboard(h, crate, costText)

	return tool
end

local function buildCaseTool(item: DataService.InventoryItem, figure: FigureConfig.FigureDefinition): Tool
	local level = item.Level or 1
	local variantId = MachineConfig.NormalizeVariantId(item.VariantId)
	local prefix = if variantId == "Normal" then "" else MachineConfig.Variants[variantId].DisplayName .. " "
	local tool = Instance.new("Tool")
	tool.Name = prefix .. figure.DisplayName .. " Case"
	tool.ToolTip = ("%s  •  Lv. %d"):format(tool.Name, level)
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool:SetAttribute("IsDisplayCase", true)
	tool:SetAttribute("InstanceId", item.InstanceId)
	tool:SetAttribute("FigureId", figure.Id)
	tool:SetAttribute("VariantId", variantId)
	tool:SetAttribute("Level", level)
	tool:SetAttribute("SellValue", MachineConfig.GetFigureSellValue(figure.SellValue, variantId))
	tool:SetAttribute("RosterName", MachineConfig.GetMachineDisplayName(figure.PoolId, figure.SubRosterId))

	local model = PlotService.BuildCaseModel(CFrame.identity, figure, level, variantId)
	model:ScaleTo(2.8 / model:GetExtentsSize().Y)
	local center, size = model:GetBoundingBox()
	model:PivotTo(CFrame.new(-center.Position) * model:GetPivot())
	model.Parent = tool
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.one * 0.2
	handle.Transparency = 1
	handle.CanCollide = false
	handle.CanTouch = false
	handle.CanQuery = false
	handle.Massless = true
	handle.Parent = tool
	tool.Grip = CFrame.new(0, -0.2, size.Z / 2 + 0.05)
	for _, child in model:GetDescendants() do
		if child:IsA("BasePart") then
			weldTo(handle, child)
		elseif child:IsA("Light") or child:IsA("ParticleEmitter") then
			child:Destroy()
		end
	end
	return tool
end

function BoxToolService.SyncPlayer(player: Player, data: DataService.PlayerData)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack then
		return
	end
	local char = player.Character

	local placed: { [string]: boolean } = {}
	for _, floor in data.PlacedFigures do
		for _, id in floor do
			placed[id] = true
		end
	end
	type Group = {
		Id: string, Item: DataService.InventoryItem, Count: number,
		Crate: CrateConfig.Crate?, Figure: FigureConfig.FigureDefinition?,
		ItemKey: string,
	}
	local groups: { [string]: Group } = {}
	for id, item in data.Inventory do
		if placed[id] or PendingToolIds[id] then continue end
		local crate = CrateConfig.Get(item)
		local figure = if not item.Unopened and item.FigureId then FigureConfig.GetById(item.FigureId) else nil
		if not crate and not figure then continue end
		local itemKey = if crate then "crate:" .. crate.Key
			else ("case:%s:%s:%d"):format((figure :: FigureConfig.FigureDefinition).Id,
				MachineConfig.NormalizeVariantId(item.VariantId), item.Level or 1)
		local key: string
		if data.StackItems == false then
			key = "item:" .. id
		else
			key = itemKey
		end
		local group = groups[key]
		if not group then
			groups[key] = { Id = id, Item = item, Count = 1, Crate = crate, Figure = figure, ItemKey = itemKey }
		else
			group.Count += 1
			if (item.ObtainedAt or 0) < (group.Item.ObtainedAt or 0)
				or ((item.ObtainedAt or 0) == (group.Item.ObtainedAt or 0) and id < group.Id) then
				group.Id, group.Item = id, item
			end
		end
	end
	local function updateTool(tool: Tool, key: string, group: Group)
		tool:SetAttribute("StackKey", key)
		tool:SetAttribute("ItemKey", group.ItemKey)
		tool:SetAttribute("Stacked", data.StackItems ~= false)
		tool:SetAttribute("InstanceId", group.Id)
		tool:SetAttribute("Count", group.Count)
		if group.Crate then
			tool.Name = group.Crate.Name .. (if group.Count > 1 then " x" .. group.Count else "")
		end
	end
	for _, container in { backpack, char } do
		if container then
			for _, child in container:GetChildren() do
				if child:IsA("Tool") and (child:GetAttribute("IsFigureBox") or child:GetAttribute("IsDisplayCase")) then
					local key = child:GetAttribute("StackKey")
					local group = key and groups[key]
					if group then
						updateTool(child, key, group)
						groups[key] = nil
					else
						child:Destroy()
					end
				end
			end
		end
	end
	for key, group in groups do
		local tool = if group.Crate then buildBoxTool(group.Crate)
			elseif group.Figure then buildCaseTool(group.Item, group.Figure) else nil
		if tool then
			updateTool(tool, key, group)
			tool.Parent = backpack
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
	local data = DataService.GetData(player)
	local item = data and data.Inventory[instanceId]
	local crate = item and CrateConfig.Get(item)
	if not crate then
		return
	end
	for _, child in backpack:GetChildren() do
		if child:IsA("Tool") and child:GetAttribute("CrateKey") == crate.Key then
			hum:EquipTool(child)
			return
		end
	end
end

local function toggleTool(player: Player, tool: any)
	if typeof(tool) ~= "Instance" or not tool:IsA("Tool") then return end
	local backpack = player:FindFirstChildOfClass("Backpack")
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not backpack or not char or not hum or hum.Health <= 0 then return end
	if tool.Parent == char then
		hum:UnequipTools()
	elseif tool.Parent == backpack then
		-- Only a server-created Tool in this player's current Backpack is eligible.
		if tool:GetAttribute("IsDisplayCase") or tool:GetAttribute("IsFigureBox") then
			local data = DataService.GetData(player)
			local id = tool:GetAttribute("InstanceId")
			if not data or not data.Inventory[id] then return end
			for _, placed in data.PlacedFigures do
				for _, placedId in placed do
					if placedId == id then return end
				end
			end
		end
		hum:EquipTool(tool)
	end
end

function BoxToolService.Start()
	if Started then
		return
	end
	Started = true
	RemoteService.OnEvent(Shared.Remotes.EventNames.EquipTool, toggleTool, 0.5, 8)

	ShowroomService.OnStatePushed(function(player: Player, data: DataService.PlayerData)
		BoxToolService.SyncPlayer(player, data)
	end)

	local function hookPlayer(player: Player)
		local function refresh()
			task.defer(function()
				local data = DataService.GetData(player)
				if data then
					BoxToolService.SyncPlayer(player, data)
				end
			end)
		end
		player.CharacterAdded:Connect(refresh)
		player.ChildAdded:Connect(function(child)
			if child:IsA("Backpack") then refresh() end
		end)
		if player.Character then refresh() end
	end
	Players.PlayerAdded:Connect(hookPlayer)
	for _, p in Players:GetPlayers() do
		hookPlayer(p)
	end
end

return BoxToolService

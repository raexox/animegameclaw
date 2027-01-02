--!strict
-- Upgrades menu (walk speed, cash boost, expand base), playtime Rewards and arcade travel.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local Format = Shared.Format
local GameConfig = Shared.GameConfig
local Remotes = Shared.Remotes

local Services = script.Parent
local DataService = require(Services:WaitForChild("DataService"))
local PlotService = require(Services:WaitForChild("PlotService"))
local RemoteService = require(Services:WaitForChild("RemoteService"))
local ShowroomService = require(Services:WaitForChild("ShowroomService"))

local ProgressionService = {}

local Started = false

-- Old or malformed profiles: make sure the tables exist and the day is current
local function playtimeOf(data: DataService.PlayerData)
	local pt = data.Playtime
	if type(pt) ~= "table" or type(pt.Claimed) ~= "table" then
		pt = { Day = 0, Seconds = 0, Claimed = {} }
		data.Playtime = pt
	end
	local today = GameConfig.GetPlaytimeDay()
	if pt.Day ~= today then
		pt.Day = today
		pt.Seconds = 0
		pt.Claimed = {}
	end
	return pt
end

local function applyWalkSpeed(player: Player, data: DataService.PlayerData)
	local speed = GameConfig.GetWalkSpeed(data)
	player:SetAttribute("WalkSpeed", speed)
	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if hum and hum.WalkSpeed > 0 then -- 0 = frozen in claw mode; the client restores from the attribute
		hum.WalkSpeed = speed
	end
end

local function handleBuyUpgrade(player: Player, keyRaw: any)
	local data = DataService.GetData(player)
	if not data then
		return { Ok = false, Error = "Data not loaded." }
	end
	local def = if Remotes.isNonEmptyString(keyRaw, 32) then GameConfig.GetUpgrade(keyRaw) else nil
	if not def then
		return { Ok = false, Error = "Unknown upgrade." }
	end
	if type(data.Upgrades) ~= "table" then
		data.Upgrades = {}
	end
	local level = GameConfig.GetUpgradeLevel(data, def.Key)
	if level >= GameConfig.GetUpgradeMaxLevel(data, def) then
		return { Ok = false, Error = def.Name .. " is maxed!" }
	end
	local cost = GameConfig.GetUpgradeCost(def, level)
	if data.Cash < cost then
		return { Ok = false, Error = ("Need %s!"):format(Format.Cash(cost)) }
	end

	data.Cash -= cost
	data.Upgrades[def.Key] = level + 1

	if def.Key == "WalkSpeed" then
		applyWalkSpeed(player, data)
	end
	ShowroomService.PushState(player, data)
	if def.Key == "ExpandBase" then
		local floor = GameConfig.GetFloorCount(data)
		return {
			Ok = true,
			Message = if GameConfig.GetPadsOnFloor(data, floor) == 1
				then ("Floor %d is open!"):format(floor)
				else ("New display pad on Floor %d!"):format(floor),
		}
	end
	return { Ok = true, Message = ("%s upgraded to Lv %d!"):format(def.Name, level + 1) }
end

local function handleClaimPlaytimeReward(player: Player, indexRaw: any)
	local data = DataService.GetData(player)
	if not data then
		return { Ok = false, Error = "Data not loaded." }
	end
	if not Remotes.isPositiveInt(indexRaw, #GameConfig.PlaytimeRewards) then
		return { Ok = false, Error = "Unknown reward." }
	end
	local index = indexRaw :: number
	local reward = GameConfig.PlaytimeRewards[index]
	local pt = playtimeOf(data)
	local key = tostring(index)
	if pt.Claimed[key] then
		return { Ok = false, Error = "Already claimed today." }
	end
	if pt.Seconds < reward.Minutes * 60 then
		return { Ok = false, Error = "Keep playing to unlock this one!" }
	end

	pt.Claimed[key] = true
	data.Cash += reward.Cash
	data.TotalCashEarned += reward.Cash
	data.Tokens += reward.Tokens
	ShowroomService.PushState(player, data)
	local parts = {}
	if reward.Cash > 0 then
		table.insert(parts, Format.Cash(reward.Cash))
	end
	if reward.Tokens > 0 then
		table.insert(parts, Format.Tokens(reward.Tokens))
	end
	return { Ok = true, Message = "Claimed " .. table.concat(parts, " + ") .. "!" }
end

local function handleTeleportHome(player: Player)
	local plot = PlotService.GetPlayerPlot(player)
	local char = player.Character
	if not plot or not char then
		return { Ok = false, Error = "No plot yet." }
	end
	char:PivotTo(PlotService.GetSpawnCFrame(plot))
	return { Ok = true }
end

local function handleTeleportPlaza(player: Player, destination: any, ...: any)
	if select("#", ...) ~= 0 or (destination ~= nil and destination ~= "Seller") then
		return { Ok = false, Error = "Invalid travel request." }
	end
	local plaza = PlotService.GetPlazaFolder()
	local spawn = if plaza then plaza:FindFirstChildOfClass("SpawnLocation") else nil
	local target: BasePart? = spawn
	if destination == "Seller" then
		local shops = plaza and plaza:FindFirstChild("Shops")
		local seller = shops and shops:FindFirstChild("Seller")
		local arrival = seller and seller:FindFirstChild("Arrival")
		target = if arrival and arrival:IsA("BasePart") then arrival else nil
	end
	local char = player.Character
	local humanoid = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if not target or not char or not humanoid or humanoid.Health <= 0 then
		return { Ok = false, Error = "Plaza travel is unavailable right now." }
	end
	local arrival = target.CFrame * CFrame.new(0, 3.5, 0)
	char:PivotTo(arrival)
	return { Ok = true, Arrival = arrival }
end

function ProgressionService.Start()
	if Started then
		return
	end
	Started = true

	RemoteService.OnFunction(Remotes.FunctionNames.BuyUpgrade, handleBuyUpgrade, 0.5, 6)
	RemoteService.OnFunction(Remotes.FunctionNames.ClaimPlaytimeReward, handleClaimPlaytimeReward, 0.5, 6)
	RemoteService.OnFunction(Remotes.FunctionNames.TeleportHome, handleTeleportHome, 2.0, 2)
	RemoteService.OnFunction(Remotes.FunctionNames.TeleportPlaza, handleTeleportPlaza, 2.0, 2)

	DataService.OnProfileLoaded(function(player: Player, data: DataService.PlayerData)
		playtimeOf(data)
		applyWalkSpeed(player, data)
	end)

	local function hookCharacter(player: Player)
		player.CharacterAdded:Connect(function()
			local data = DataService.GetData(player)
			if data then
				task.defer(applyWalkSpeed, player, data)
			end
		end)
	end
	Players.PlayerAdded:Connect(hookCharacter)
	for _, player in Players:GetPlayers() do
		hookCharacter(player)
	end

	-- Count playtime once a second. Clients tick their own display between state pushes.
	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in Players:GetPlayers() do
				local data = DataService.GetData(player)
				if data then
					local pt = playtimeOf(data)
					pt.Seconds += 1
					DataService.MarkDirty(player)
				end
			end
		end
	end)
end

return ProgressionService

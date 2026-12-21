--!strict

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local Format = Shared.Format
local GameConfig = Shared.GameConfig

local Services = script.Parent
local DataService = require(Services:WaitForChild("DataService"))
local PlotService = require(Services:WaitForChild("PlotService"))
local ShowroomService = require(Services:WaitForChild("ShowroomService"))

type BoardDef = {
	ModelName: string,
	StoreName: string,
	GetValue: (data: DataService.PlayerData) -> number,
	FormatValue: (val: number) -> string,
}

local BOARDS: { BoardDef } = {
	{
		ModelName = "Leaderboard_TOPCASH",
		StoreName = "Clawanime_LB_Cash_v1",
		GetValue = function(data)
			return math.floor(data.TotalCashEarned or data.Cash or 0)
		end,
		FormatValue = Format.Cash,
	},
	{
		ModelName = "Leaderboard_TOTALFIGURES",
		StoreName = "Clawanime_LB_Figures_v1",
		GetValue = function(data)
			local count = 0
			for _ in data.DiscoveredFigures do
				count += 1
			end
			return count
		end,
		FormatValue = function(v)
			return tostring(math.floor(v)) .. " figs"
		end,
	},
	{
		ModelName = "Leaderboard_INCOME/SEC",
		StoreName = "Clawanime_LB_Income_v1",
		GetValue = function(data)
			return ShowroomService.ComputeIncomePerSec(data)
		end,
		FormatValue = Format.CashPerSec,
	},
	{
		ModelName = "Leaderboard_HIGHESTFLOOR",
		StoreName = "Clawanime_LB_Floor_v1",
		GetValue = function(data)
			return GameConfig.GetFloorCount(data)
		end,
		FormatValue = function(v)
			return "Floor " .. tostring(math.floor(v))
		end,
	},
}

local LeaderboardService = {}

local OrderedStores: { [string]: OrderedDataStore } = {}
local UseGlobalStores = false
local Started = false

local function setBoardText(modelName: string, text: string)
	local plaza = PlotService.GetPlazaFolder()
	if not plaza then
		return
	end
	local model = plaza:FindFirstChild(modelName)
	local board = if model then model:FindFirstChild("Board") else nil
	local gui = if board then board:FindFirstChildOfClass("SurfaceGui") else nil
	local label = if gui then gui:FindFirstChild("Label") :: TextLabel? else nil
	if label then
		label.Text = text
	end
end

local function refreshBoards()
	-- Build live in-server rankings (also serves as fallback when OrderedDataStore is unavailable)
	for _, def in BOARDS do
		local entries: { { Name: string, Value: number } } = {}

		if UseGlobalStores and OrderedStores[def.StoreName] then
			local store = OrderedStores[def.StoreName]
			for _, player in Players:GetPlayers() do
				local data = DataService.GetData(player)
				if data then
					local val = math.max(0, math.floor(def.GetValue(data)))
					pcall(function()
						store:SetAsync(tostring(player.UserId), val)
					end)
				end
			end

			local ok, pages = pcall(function()
				return store:GetSortedAsync(false, 8)
			end)
			if ok and pages then
				local pageOk, top = pcall(function()
					return pages:GetCurrentPage()
				end)
				if pageOk and top then
					for _, row in top do
						local userId = tonumber(row.key)
						local name = "Player"
						if userId then
							local p = Players:GetPlayerByUserId(userId)
							if p then
								name = p.DisplayName
							else
								local nameOk, fetched = pcall(function()
									return Players:GetNameFromUserIdAsync(userId)
								end)
								if nameOk and fetched then
									name = fetched
								end
							end
						end
						table.insert(entries, { Name = name, Value = tonumber(row.value) or 0 })
					end
				end
			end
		end

		if #entries == 0 then
			for _, player in Players:GetPlayers() do
				local data = DataService.GetData(player)
				if data then
					table.insert(entries, {
						Name = player.DisplayName,
						Value = def.GetValue(data),
					})
				end
			end
			table.sort(entries, function(a, b)
				return a.Value > b.Value
			end)
		end

		local lines: { string } = {}
		for i = 1, math.min(6, #entries) do
			table.insert(lines, ("%d. %s — %s"):format(i, entries[i].Name, def.FormatValue(entries[i].Value)))
		end
		if #lines == 0 then
			table.insert(lines, "No rankings yet!\nPlay to claim #1!")
		end
		setBoardText(def.ModelName, table.concat(lines, "\n"))
	end
end

function LeaderboardService.Start()
	if Started then
		return
	end
	Started = true

	if not (RunService:IsStudio() and game.GameId == 0) then
		local ok = true
		for _, def in BOARDS do
			local storeOk, store = pcall(function()
				return DataStoreService:GetOrderedDataStore(def.StoreName)
			end)
			if storeOk and store then
				OrderedStores[def.StoreName] = store
			else
				ok = false
			end
		end
		UseGlobalStores = ok
	end

	task.spawn(function()
		task.wait(3)
		while true do
			refreshBoards()
			task.wait(30)
		end
	end)
end

return LeaderboardService

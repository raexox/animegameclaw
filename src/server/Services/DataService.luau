--!strict

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local GameConfig = Shared.GameConfig
local MachineConfig = Shared.MachineConfig

export type InventoryItem = {
	InstanceId: string,
	FigureId: string,
	ObtainedAt: number,
}

export type MachineState = {
	PoolId: MachineConfig.PoolId,
	SubRosterId: string?,
	TierId: MachineConfig.TierId,
	BoxesRemaining: number,
	TriesRemaining: number,
}

export type PendingRoll = {
	PoolId: MachineConfig.PoolId,
	SubRosterId: string?,
	TierId: MachineConfig.TierId,
	ConstructCost: number,
}

export type PlayerData = {
	Version: number,
	Cash: number,
	BankCash: number,
	Tokens: number,
	TotalCashEarned: number,
	TutorialGrabCompleted: boolean,
	Inventory: { [string]: InventoryItem },
	BuiltCases: { [string]: { [string]: boolean } },
	PlacedFigures: { [string]: { [string]: string } },
	CaseLevels: { [string]: { [string]: number } },
	FloorsUnlocked: number,
	ElevatorUnlocked: boolean,
	PendingRoll: PendingRoll?,
	CurrentMachine: MachineState,
	DiscoveredFigures: { [string]: boolean },
	ProcessedReceipts: { [string]: boolean },
	LastSavedAt: number,
}

type SessionLock = {
	JobId: string,
	Token: string,
	ExpiresAt: number,
}

type StoredEnvelope = {
	Data: PlayerData,
	SessionLock: SessionLock?,
}

type ActiveProfile = {
	UserId: number,
	Key: string,
	Token: string,
	Data: PlayerData,
	Dirty: boolean,
	LostLock: boolean,
	IsMock: boolean,
}

local DataService = {}

local Profiles: { [Player]: ActiveProfile } = {}
local LoadedCallbacks: { (player: Player, data: PlayerData) -> () } = {}
local ReleasingCallbacks: { (player: Player, data: PlayerData) -> () } = {}

local DataStore: GlobalDataStore? = nil
local UseMockStore = false
local MockStorage: { [string]: StoredEnvelope } = {}
local Started = false
local ShuttingDown = false

local function cloneTable<T>(tbl: T): T
	if type(tbl) ~= "table" then
		return tbl
	end
	local copy: { [any]: any } = {}
	for k, v in tbl :: any do
		copy[k] = cloneTable(v)
	end
	return (copy :: any) :: T
end

local function createDefaultData(): PlayerData
	local starter = MachineConfig.StarterMachine
	local normalTier = MachineConfig.Tiers[starter.TierId]

	local builtFloor1: { [string]: boolean } = {}
	for caseIdx = 1, GameConfig.StartingBuiltCasesOnFloor1 do
		builtFloor1[tostring(caseIdx)] = true
	end

	return {
		Version = GameConfig.DataSchemaVersion,
		Cash = GameConfig.StartingCash,
		BankCash = 0,
		Tokens = GameConfig.StartingTokens,
		TotalCashEarned = 0,
		TutorialGrabCompleted = false,
		Inventory = {},
		BuiltCases = {
			["1"] = builtFloor1,
		},
		PlacedFigures = {
			["1"] = {},
		},
		CaseLevels = {
			["1"] = {},
		},
		FloorsUnlocked = GameConfig.StartingFloors,
		ElevatorUnlocked = false,
		PendingRoll = nil,
		CurrentMachine = {
			PoolId = starter.PoolId,
			SubRosterId = starter.SubRosterId,
			TierId = starter.TierId,
			BoxesRemaining = normalTier.BoxCount,
			TriesRemaining = normalTier.ClawTries,
		},
		DiscoveredFigures = {},
		ProcessedReceipts = {},
		LastSavedAt = os.time(),
	}
end

-- Add future migration steps here without modifying previously released steps.
local Migrations: { [number]: (data: any) -> () } = {
	-- Example:
	-- [2] = function(data) data.NewField = data.NewField or 0 end,
}

local function reconcileAndMigrate(raw: any): PlayerData
	local defaults = createDefaultData()
	if type(raw) ~= "table" then
		return defaults
	end

	local data: any = cloneTable(raw)
	local currentVersion = if type(data.Version) == "number" then data.Version else 1

	while currentVersion < GameConfig.DataSchemaVersion do
		local nextVersion = currentVersion + 1
		local step = Migrations[nextVersion]
		if step then
			step(data)
		end
		currentVersion = nextVersion
	end
	data.Version = GameConfig.DataSchemaVersion

	-- Shallow/structured fill for missing keys so schema additions stay safe
	for key, defaultVal in defaults :: any do
		if data[key] == nil then
			data[key] = cloneTable(defaultVal)
		end
	end

	-- Validate CurrentMachine integrity
	if
		type(data.CurrentMachine) ~= "table"
		or not MachineConfig.IsValidMachine(
			tostring(data.CurrentMachine.PoolId or ""),
			data.CurrentMachine.SubRosterId,
			tostring(data.CurrentMachine.TierId or "")
		)
	then
		data.CurrentMachine = cloneTable(defaults.CurrentMachine)
	end

	if type(data.FloorsUnlocked) ~= "number" or data.FloorsUnlocked < 1 then
		data.FloorsUnlocked = 1
	end

	return data :: PlayerData
end

local function initDataStore()
	if RunService:IsStudio() and game.GameId == 0 then
		warn("[DataService] Unpublished local Studio place (GameId == 0); using in-memory mock store.")
		UseMockStore = true
		return
	end
	local ok, store = pcall(function()
		return DataStoreService:GetDataStore(GameConfig.DataStoreName)
	end)
	if ok and store then
		DataStore = store
		UseMockStore = false
	else
		warn("[DataService] DataStore unavailable; using in-memory mock store for this session:", store)
		UseMockStore = true
	end
end

local function getPlayerKey(userId: number): string
	return "player_" .. tostring(userId)
end

local function isApiAccessDenied(err: any): boolean
	local msg = string.lower(tostring(err))
	return string.find(msg, "studioaccesstoapisnotallowed", 1, true) ~= nil
		or string.find(msg, "publish", 1, true) ~= nil
		or string.find(msg, "not allowed", 1, true) ~= nil
		or string.find(msg, "cannot access", 1, true) ~= nil
		or string.find(msg, "502", 1, true) ~= nil
		or string.find(msg, "503", 1, true) ~= nil
		or string.find(msg, "403", 1, true) ~= nil
end

local function acquireProfile(player: Player): (boolean, ActiveProfile?, string?)
	local userId = player.UserId
	local key = getPlayerKey(userId)
	local token = HttpService:GenerateGUID(false)
	local jobId = if game.JobId ~= "" then game.JobId else "studio_local"

	if UseMockStore or not DataStore then
		local now = os.time()
		local existing = MockStorage[key]
		local data = if existing then reconcileAndMigrate(existing.Data) else createDefaultData()
		MockStorage[key] = {
			Data = cloneTable(data),
			SessionLock = {
				JobId = jobId,
				Token = token,
				ExpiresAt = now + GameConfig.LeaseSeconds,
			},
		}
		return true,
			{
				UserId = userId,
				Key = key,
				Token = token,
				Data = data,
				Dirty = false,
				LostLock = false,
				IsMock = true,
			},
			nil
	end

	local store = DataStore :: GlobalDataStore
	for attempt = 1, GameConfig.MaxDataRetries do
		local blockedByLock = false
		local loadedData: PlayerData? = nil
		local now = os.time()

		local ok, err = pcall(function()
			store:UpdateAsync(key, function(oldValue: any): any
				local envelope: StoredEnvelope? = if type(oldValue) == "table"
						and type(oldValue.Data) == "table"
					then oldValue :: StoredEnvelope
					else nil

				if envelope and envelope.SessionLock then
					local lock = envelope.SessionLock
					if lock.Token ~= token and lock.ExpiresAt > now then
						blockedByLock = true
						return nil -- Abort write; another active server owns the lease
					end
				end

				local data = if envelope then reconcileAndMigrate(envelope.Data) else createDefaultData()
				data.LastSavedAt = now
				loadedData = data

				return {
					Data = data,
					SessionLock = {
						JobId = jobId,
						Token = token,
						ExpiresAt = now + GameConfig.LeaseSeconds,
					},
				} :: StoredEnvelope
			end)
		end)

		if ok and loadedData and not blockedByLock then
			return true,
				{
					UserId = userId,
					Key = key,
					Token = token,
					Data = cloneTable(loadedData),
					Dirty = false,
					LostLock = false,
					IsMock = false,
				},
				nil
		end

		if not ok and RunService:IsStudio() and isApiAccessDenied(err) then
			warn("[DataService] Studio API Services disabled; falling back to mock store for", player.Name)
			UseMockStore = true
			return acquireProfile(player)
		end

		if blockedByLock then
			if attempt < GameConfig.MaxDataRetries then
				task.wait(GameConfig.RetryBaseDelaySeconds * (2 ^ (attempt - 1)))
			else
				return false, nil, "Session locked on another server. Please try rejoining in a moment."
			end
		elseif attempt < GameConfig.MaxDataRetries then
			warn(("[DataService] Load attempt %d failed for %s: %s"):format(attempt, player.Name, tostring(err)))
			task.wait(GameConfig.RetryBaseDelaySeconds * (2 ^ (attempt - 1)))
		else
			return false, nil, "Could not load your saved data right now. Please rejoin."
		end
	end

	return false, nil, "Could not load your saved data right now."
end

local function writeProfile(profile: ActiveProfile, releaseLock: boolean): boolean
	if profile.LostLock then
		return false
	end

	local now = os.time()
	local snapshot = cloneTable(profile.Data)
	snapshot.LastSavedAt = now
	local jobId = if game.JobId ~= "" then game.JobId else "studio_local"

	if profile.IsMock or UseMockStore or not DataStore then
		MockStorage[profile.Key] = {
			Data = snapshot,
			SessionLock = if releaseLock
				then nil
				else {
					JobId = jobId,
					Token = profile.Token,
					ExpiresAt = now + GameConfig.LeaseSeconds,
				},
		}
		profile.Dirty = false
		return true
	end

	local store = DataStore :: GlobalDataStore
	for attempt = 1, GameConfig.MaxDataRetries do
		local lostOwnership = false
		local ok, err = pcall(function()
			store:UpdateAsync(profile.Key, function(oldValue: any): any
				if type(oldValue) == "table" and oldValue.SessionLock then
					local lock = oldValue.SessionLock :: SessionLock
					if lock.Token ~= profile.Token then
						lostOwnership = true
						return nil -- Fence: stop writing because we lost the lease
					end
				end

				return {
					Data = snapshot,
					SessionLock = if releaseLock
						then nil
						else {
							JobId = jobId,
							Token = profile.Token,
							ExpiresAt = now + GameConfig.LeaseSeconds,
						},
				} :: StoredEnvelope
			end)
		end)

		if lostOwnership then
			profile.LostLock = true
			warn(("[DataService] Session lock lost for UserId %d; halting writes."):format(profile.UserId))
			return false
		end

		if ok then
			profile.Dirty = false
			return true
		end

		if attempt < GameConfig.MaxDataRetries then
			warn(
				("[DataService] Save attempt %d failed for UserId %d: %s"):format(
					attempt,
					profile.UserId,
					tostring(err)
				)
			)
			task.wait(GameConfig.RetryBaseDelaySeconds * (2 ^ (attempt - 1)))
		end
	end

	return false
end

function DataService.GetData(player: Player): PlayerData?
	local profile = Profiles[player]
	if not profile then
		return nil
	end
	return profile.Data
end

function DataService.IsLoaded(player: Player): boolean
	return Profiles[player] ~= nil
end

function DataService.MarkDirty(player: Player)
	local profile = Profiles[player]
	if profile then
		profile.Dirty = true
	end
end

function DataService.SaveNow(player: Player): boolean
	local profile = Profiles[player]
	if not profile then
		return false
	end
	return writeProfile(profile, false)
end

function DataService.OnProfileLoaded(callback: (player: Player, data: PlayerData) -> ())
	table.insert(LoadedCallbacks, callback)
end

function DataService.OnProfileReleasing(callback: (player: Player, data: PlayerData) -> ())
	table.insert(ReleasingCallbacks, callback)
end

local function handlePlayerAdded(player: Player)
	local ok, profile, errMsg = acquireProfile(player)
	if not ok or not profile then
		warn(("[DataService] Failed to load profile for %s: %s"):format(player.Name, tostring(errMsg)))
		if player.Parent then
			player:Kick(errMsg or "Data load failed. Please rejoin.")
		end
		return
	end

	-- If player left while loading, immediately release their lock without saving unplayed state
	if not player.Parent then
		writeProfile(profile, true)
		return
	end

	Profiles[player] = profile

	for _, cb in LoadedCallbacks do
		task.spawn(cb, player, profile.Data)
	end
end

local function handlePlayerRemoving(player: Player)
	local profile = Profiles[player]
	if not profile then
		return
	end

	for _, cb in ReleasingCallbacks do
		local ok, err = pcall(cb, player, profile.Data)
		if not ok then
			warn("[DataService] Releasing callback error:", err)
		end
	end

	writeProfile(profile, true)
	Profiles[player] = nil
end

function DataService.Start()
	if Started then
		return
	end
	Started = true

	initDataStore()

	Players.PlayerAdded:Connect(handlePlayerAdded)
	Players.PlayerRemoving:Connect(handlePlayerRemoving)

	for _, player in Players:GetPlayers() do
		task.spawn(handlePlayerAdded, player)
	end

	-- Staggered autosave loop (interval < lease length)
	task.spawn(function()
		while not ShuttingDown do
			task.wait(GameConfig.AutosaveIntervalSeconds)
			for _, profile in Profiles do
				if not profile.LostLock then
					task.spawn(function()
						writeProfile(profile, false)
					end)
				end
			end
		end
	end)

	-- Parallel BindToClose with bounded deadline
	game:BindToClose(function()
		ShuttingDown = true
		if RunService:IsStudio() and UseMockStore then
			return
		end

		local remaining = 0
		local doneEvent = Instance.new("BindableEvent")

		for player, profile in Profiles do
			remaining += 1
			task.spawn(function()
				for _, cb in ReleasingCallbacks do
					pcall(cb, player, profile.Data)
				end
				writeProfile(profile, true)
				remaining -= 1
				if remaining <= 0 then
					doneEvent:Fire()
				end
			end)
		end

		if remaining > 0 then
			local timedOut = false
			task.delay(GameConfig.BindToCloseTimeoutSeconds, function()
				if remaining > 0 then
					timedOut = true
					doneEvent:Fire()
				end
			end)
			doneEvent.Event:Wait()
			if timedOut then
				warn("[DataService] BindToClose timed out with", remaining, "profiles remaining.")
			end
		end
		doneEvent:Destroy()
	end)
end

return DataService

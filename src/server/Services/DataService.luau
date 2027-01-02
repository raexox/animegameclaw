--!strict

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local OfflineEarnings = require(ReplicatedStorage.Shared.Modules.OfflineEarnings)
local PassAccess = require(script.Parent.PassAccess)
local GameConfig = Shared.GameConfig
local MachineConfig = Shared.MachineConfig

export type InventoryItem = {
	InstanceId: string,
	Level: number?,
	FigureId: string?, -- assigned once when opening starts, or already set on legacy crates
	ObtainedAt: number,
	Unopened: boolean?, -- true while still boxed in hotbar/on pad before reveal finishes
	PoolId: MachineConfig.PoolId?,
	SubRosterId: string?,
	VariantId: MachineConfig.VariantId?, -- individual chest variant (nil = "Normal")
}

export type MachineState = {
	PoolId: MachineConfig.PoolId,
	SubRosterId: string?,
	VariantId: MachineConfig.VariantId,
	BoxesRemaining: number,
	BoxVariants: { MachineConfig.VariantId }?, -- initialized at first spawn for older machines
	BoxPoses: { { number } }?, -- cabinet-relative crate pivots, aligned with BoxVariants
	RefillCount: number?,
	TriesRemaining: number,
	MaxTries: number?, -- base tries + any spontaneous bonus tries rolled on spawn
}

export type PendingRoll = {
	Boosted: boolean?,
	PoolId: MachineConfig.PoolId,
	SubRosterId: string?,
	VariantId: MachineConfig.VariantId,
	ConstructCost: number,
}

export type PlayerData = {
	Version: number,
	Cash: number,
	BankCash: number,
	Tokens: number,
	PaidTokens: number,
	PaidBlueprints: number,
	TotalCashEarned: number,
	TutorialGrabCompleted: boolean,
	StackItems: boolean,
	Blueprints: number,
	BlueprintArmed: boolean,
	CashPotionSeconds: number,
	DoubleCash: boolean?, -- session only, checked against Roblox
	RedeemedCodes: { [string]: boolean },
	Inventory: { [string]: InventoryItem },
	PendingPurchases: { InventoryItem },
	PlacedFigures: { [string]: { [string]: string } },
	PendingRoll: PendingRoll?,
	CurrentMachine: MachineState,
	PreviousMachine: MachineState?,
	RosterLevel: number, -- how many MachineConfig.RosterProgression entries are unlocked
	DiscoveredFigures: { [string]: boolean },
	ProcessedReceipts: { [string]: boolean },
	Upgrades: { [string]: number },
	ExtraFloors: number,
	Playtime: { Day: number, Seconds: number, Claimed: { [string]: boolean } },
	LastSavedAt: number,
	PendingOffline: { Amount: number, Seconds: number, Credited: number? }?,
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
	Released: boolean,
	LastLeaseRenewAt: number,
	NextAutosaveAt: number,
}

local MAX_DATA_BYTES = 4_000_000
local WARN_DATA_BYTES = 3_000_000

local DataService = {}

local Profiles: { [Player]: ActiveProfile } = {}
local LoadedCallbacks: { (player: Player, data: PlayerData) -> () } = {}
local ReleasingCallbacks: { (player: Player, data: PlayerData) -> () } = {}

local DataStore: GlobalDataStore? = nil
local UseMockStore = false
local MockStorage: { [string]: StoredEnvelope } = {}
local Started = false
local ShuttingDown = false
local InFlightLeaveSaves = 0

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
	local normalVariant = MachineConfig.Variants[starter.VariantId]

	return {
		Version = GameConfig.DataSchemaVersion,
		Cash = GameConfig.StartingCash,
		BankCash = 0,
		Tokens = GameConfig.StartingTokens,
		PaidTokens = 0,
		PaidBlueprints = 0,
		TotalCashEarned = 0,
		TutorialGrabCompleted = false,
		StackItems = true,
		Blueprints = 0,
		BlueprintArmed = false,
		CashPotionSeconds = 0,
		RedeemedCodes = {},
		Inventory = {},
		PlacedFigures = {
			["1"] = {},
		},
		PendingRoll = nil,
		CurrentMachine = {
			PoolId = starter.PoolId,
			SubRosterId = starter.SubRosterId,
			VariantId = starter.VariantId,
			BoxesRemaining = normalVariant.BoxCount,
			TriesRemaining = MachineConfig.GetBaseTries(starter.VariantId),
			MaxTries = MachineConfig.GetBaseTries(starter.VariantId),
		},
		RosterLevel = 1,
		DiscoveredFigures = {},
		ProcessedReceipts = {},
		PendingPurchases = {},
		Upgrades = { WalkSpeed = 0, Income = 0, ExpandBase = 0, BonusTryChance = 0, BonusTryAmount = 0, FigureCap = 0 },
		ExtraFloors = 0,
		Playtime = { Day = 0, Seconds = 0, Claimed = {} },
		LastSavedAt = os.time(),
	}
end

-- Add future migration steps here without modifying previously released steps.
local Migrations: { [number]: (data: any) -> () } = {
	-- 12 pads per floor, opened by ExpandBase alone (was: cases built and floors bought separately, max 9 a floor).
	-- Grants enough ExpandBase levels to keep every case the player had above floor 1.
	[2] = function(data)
		local upgrades = if type(data.Upgrades) == "table" then data.Upgrades else {}
		local level = tonumber(upgrades.ExpandBase) or 0
		for floorKey, built in if type(data.BuiltCases) == "table" then data.BuiltCases else {} do
			local floor = tonumber(floorKey) or 1
			for caseKey, isBuilt in built do
				if isBuilt then
					level = math.max(level, (floor - 2) * 12 + (tonumber(caseKey) or 0))
				end
			end
		end
		upgrades.ExpandBase = level
		data.Upgrades = upgrades
		data.BuiltCases = nil
		data.FloorsUnlocked = nil
		data.ElevatorUnlocked = nil
	end,
	-- Keep stock, bonus tries, quoted build costs and individual item IDs intact.
	[3] = function(data)
		local function migrateVariant(record: any)
			if type(record) ~= "table" or record.TierId == nil then
				return
			end
			local id = record.VariantId or record.TierId
			record.VariantId = if id == "Cosmic" then "Tide" else id
			record.TierId = nil
		end

		migrateVariant(data.CurrentMachine)
		migrateVariant(data.PreviousMachine)
		migrateVariant(data.PendingRoll)
		if type(data.Inventory) == "table" then
			for _, item in data.Inventory do
				migrateVariant(item)
			end
		end
	end,
	-- Older recoveries stored only a machine ID and promised one full load.
	[4] = function(data)
		local previous = data.PreviousMachine
		if type(previous) == "table" and previous.BoxesRemaining == nil then
			local variant = MachineConfig.Variants[previous.VariantId]
			if variant then
				previous.BoxesRemaining = variant.BoxCount
				previous.TriesRemaining = MachineConfig.GetBaseTries(variant.Id)
				previous.MaxTries = previous.TriesRemaining
			else
				data.PreviousMachine = nil
			end
		end
	end,
	[5] = function(data)
		-- Transfer paid levels once. Refund empty slots at their original prices.
		local refund = 0
		for floor, slots in data.CaseLevels or {} do
			local placed = (data.PlacedFigures or {})[floor] or {}
			for slot, raw in slots do
				local level = math.clamp(math.floor(tonumber(raw) or 1), 1, 10)
				local item = (data.Inventory or {})[placed[slot] or ""]
				if item then
					item.Level = math.max(item.Level or 1, level)
				else
					local floorFactor = 1 + ((tonumber(floor) or 1) - 1) * 0.65
					local slotFactor = 1 + ((tonumber(slot) or 1) - 1) * 0.12
					for i = 1, level - 1 do
						refund += math.floor(40 * floorFactor * slotFactor * 1.65 ^ (i - 1))
					end
				end
			end
		end
		data.Cash = (tonumber(data.Cash) or 0) + refund
		data.CaseLevels = nil
	end,
	-- Older offline rewards were credited on join even when their popup remained open.
	[6] = function(data)
		local pending = data.PendingOffline
		if type(pending) == "table" and pending.Credited == nil then
			pending.Credited = tonumber(pending.Amount) or 0
		end
	end,
}

local function sanitizeNumber(value: any, fallback: number, minVal: number?): number
	if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return fallback
	end
	if minVal ~= nil and value < minVal then
		return minVal
	end
	return value
end

local function sanitizePlayerData(data: PlayerData)
	data.ExtraFloors = math.floor(sanitizeNumber(data.ExtraFloors, 0, 0))
	data.DoubleCash = nil
	if type(data.StackItems) ~= "boolean" then data.StackItems = true end
	data.Blueprints = math.floor(sanitizeNumber(data.Blueprints, 0, 0))
	data.BlueprintArmed = data.BlueprintArmed == true and data.Blueprints > 0
	data.CashPotionSeconds = math.floor(sanitizeNumber(data.CashPotionSeconds, 0, 0))
	if type(data.RedeemedCodes) ~= "table" then data.RedeemedCodes = {} end
	data.Cash = sanitizeNumber(data.Cash, GameConfig.StartingCash, 0)
	data.BankCash = sanitizeNumber(data.BankCash, 0, 0)
	data.Tokens = math.floor(sanitizeNumber(data.Tokens, GameConfig.StartingTokens, 0))
	data.PaidTokens = math.min(data.Tokens, math.floor(sanitizeNumber(data.PaidTokens, 0, 0)))
	data.PaidBlueprints = math.min(data.Blueprints, math.floor(sanitizeNumber(data.PaidBlueprints, 0, 0)))
	data.TotalCashEarned = sanitizeNumber(data.TotalCashEarned, 0, 0)
	data.RosterLevel = math.min(math.floor(sanitizeNumber(data.RosterLevel, 1, 1)), #MachineConfig.RosterProgression)
	data.LastSavedAt = math.floor(sanitizeNumber(data.LastSavedAt, os.time(), 0))
end

local function getAutosaveInterval(): number
	local maxSafe = math.max(10, math.floor(GameConfig.LeaseSeconds / 3))
	return math.min(GameConfig.AutosaveIntervalSeconds, maxSafe)
end

local function getRetryDelay(attempt: number): number
	local base = GameConfig.RetryBaseDelaySeconds * (2 ^ (attempt - 1))
	local jitter = 0.85 + (math.random() * 0.3)
	return base * jitter
end

local function mergeUserIds(keyInfo: DataStoreKeyInfo?, userId: number): { number }
	local result: { number } = {}
	local seen: { [number]: boolean } = {}
	if keyInfo then
		for _, id in keyInfo:GetUserIds() do
			if type(id) == "number" and not seen[id] then
				seen[id] = true
				table.insert(result, id)
			end
		end
	end
	if not seen[userId] then
		table.insert(result, userId)
	end
	return result
end

local function reconcileAndMigrate(raw: any): (PlayerData?, string?)
	local defaults = createDefaultData()
	if type(raw) ~= "table" then
		return defaults, nil
	end

	local data: any = cloneTable(raw)
	local currentVersion = if type(data.Version) == "number" then data.Version else 1

	-- Refuse to load profiles written by a newer server version to avoid destroying fields
	if currentVersion > GameConfig.DataSchemaVersion then
		return nil, "future_schema"
	end

	while currentVersion < GameConfig.DataSchemaVersion do
		local nextVersion = currentVersion + 1
		local step = Migrations[nextVersion]
		if step then
			step(data)
		end
		currentVersion = nextVersion
	end
	data.Version = GameConfig.DataSchemaVersion

	-- Preserve any floors earned before the three-floor default was introduced.
	if data.ExtraFloors == nil then
		local level = if type(data.Upgrades) == "table" then tonumber(data.Upgrades.ExpandBase) or 0 else 0
		data.ExtraFloors = math.max(0, math.ceil(level / GameConfig.CasesPerFloor) - 2)
	end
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
			tostring(data.CurrentMachine.VariantId or "")
		)
	then
		data.CurrentMachine = cloneTable(defaults.CurrentMachine)
	end

	sanitizePlayerData(data :: PlayerData)

	return data :: PlayerData, nil
end

local function initDataStore()
	if RunService:IsStudio() and game.GameId == 0 then
		warn("[DataService] Unpublished local Studio place (GameId == 0); using in-memory mock store.")
		UseMockStore = true
		return
	end
	local storeName = if RunService:IsStudio() then GameConfig.DataStoreName .. "_Studio" else GameConfig.DataStoreName
	local ok, store = pcall(function()
		return DataStoreService:GetDataStore(storeName)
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

local function isPermanentError(err: any): boolean
	local msg = string.lower(tostring(err))
	return string.find(msg, "invalid key", 1, true) ~= nil
		or string.find(msg, "key name is too long", 1, true) ~= nil
		or string.find(msg, "cannot store", 1, true) ~= nil
		or string.find(msg, "utf-8", 1, true) ~= nil
end

local function acquireProfile(player: Player): (boolean, ActiveProfile?, string?)
	-- Resolve access before entering the non-yielding store transform.
	local doubleCash = PassAccess.OwnsDoubleCash(player)
	local userId = player.UserId
	local key = getPlayerKey(userId)
	local token = HttpService:GenerateGUID(false)
	local jobId = if game.JobId ~= "" then game.JobId else "studio_local"
	local interval = getAutosaveInterval()
	local stagger = math.max(10, math.floor(interval * (0.5 + math.random() * 0.5)))

	if UseMockStore or not DataStore then
		local now = os.time()
		local existing = MockStorage[key]
		local data: PlayerData?
		local migrateErr: string?
		if existing then
			data, migrateErr = reconcileAndMigrate(existing.Data)
		else
			data, migrateErr = createDefaultData(), nil
		end
		if not data then
			return false,
				nil,
				if migrateErr == "future_schema"
					then "Your save uses a newer game version. Please rejoin an updated server."
					else "Could not load your saved data right now. Please rejoin."
		end
		OfflineEarnings.Apply(data, now, doubleCash)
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
				Released = false,
				LastLeaseRenewAt = now,
				NextAutosaveAt = now + stagger,
			},
			nil
	end

	local store = DataStore :: GlobalDataStore
	for attempt = 1, GameConfig.MaxDataRetries do
		local blockedByLock = false
		local futureSchema = false
		local loadedData: PlayerData? = nil
		local now = os.time()

		local ok, err = pcall(function()
			store:UpdateAsync(key, function(oldValue: any, keyInfo: DataStoreKeyInfo?): any
				blockedByLock = false
				futureSchema = false
				loadedData = nil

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

				local data: PlayerData?
				local migrateErr: string?
				if envelope then
					data, migrateErr = reconcileAndMigrate(envelope.Data)
				else
					data, migrateErr = createDefaultData(), nil
				end

				if not data then
					if migrateErr == "future_schema" then
						futureSchema = true
					end
					return nil
				end

				OfflineEarnings.Apply(data, now, doubleCash)
				loadedData = data

				local userIds = mergeUserIds(keyInfo, userId)
				local metadata = if keyInfo then keyInfo:GetMetadata() else {}

				return {
					Data = data,
					SessionLock = {
						JobId = jobId,
						Token = token,
						ExpiresAt = now + GameConfig.LeaseSeconds,
					},
				} :: StoredEnvelope,
					userIds,
					metadata
			end)
		end)

		if futureSchema then
			return false, nil, "Your save uses a newer game version. Please rejoin an updated server."
		end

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
					Released = false,
					LastLeaseRenewAt = now,
					NextAutosaveAt = now + stagger,
				},
				nil
		end

		if not ok and RunService:IsStudio() and isApiAccessDenied(err) then
			warn("[DataService] Studio API Services disabled; falling back to mock store for", player.Name)
			UseMockStore = true
			return acquireProfile(player)
		end

		if not ok and isPermanentError(err) then
			warn(("[DataService] Permanent load error for %s: %s"):format(player.Name, tostring(err)))
			return false, nil, "Could not load your saved data right now. Please rejoin."
		end

		if blockedByLock then
			if attempt < GameConfig.MaxDataRetries then
				task.wait(getRetryDelay(attempt))
			else
				return false, nil, "Session locked on another server. Please try rejoining in a moment."
			end
		elseif attempt < GameConfig.MaxDataRetries then
			warn(("[DataService] Load attempt %d failed for %s: %s"):format(attempt, player.Name, tostring(err)))
			task.wait(getRetryDelay(attempt))
		else
			return false, nil, "Could not load your saved data right now. Please rejoin."
		end
	end

	return false, nil, "Could not load your saved data right now."
end

local function writeProfileUnlocked(profile: ActiveProfile, releaseLock: boolean): boolean
	if profile.LostLock then
		return false
	end

	local snapshot = cloneTable(profile.Data)
	sanitizePlayerData(snapshot)
	local jobId = if game.JobId ~= "" then game.JobId else "studio_local"

	local encodeOk, encoded = pcall(function()
		return HttpService:JSONEncode(snapshot)
	end)
	if encodeOk and type(encoded) == "string" then
		local size = #encoded
		if size > MAX_DATA_BYTES then
			warn(
				("[DataService] Profile for UserId %d exceeds safe size (%d bytes); aborting save."):format(
					profile.UserId,
					size
				)
			)
			return false
		elseif size > WARN_DATA_BYTES then
			warn(("[DataService] Profile for UserId %d is large (%d bytes)."):format(profile.UserId, size))
		end
	end

	if profile.IsMock or UseMockStore or not DataStore then
		local now = os.time()
		snapshot.LastSavedAt = now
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
		profile.LastLeaseRenewAt = now
		profile.NextAutosaveAt = now + getAutosaveInterval()
		return true
	end

	local store = DataStore :: GlobalDataStore
	for attempt = 1, GameConfig.MaxDataRetries do
		local lostOwnership = false
		local now = os.time()
		snapshot.LastSavedAt = now

		local ok, err = pcall(function()
			store:UpdateAsync(profile.Key, function(oldValue: any, keyInfo: DataStoreKeyInfo?): any
				lostOwnership = false

				if type(oldValue) == "table" and oldValue.SessionLock then
					local lock = oldValue.SessionLock :: SessionLock
					if lock.Token ~= profile.Token then
						lostOwnership = true
						return nil -- Fence: stop writing because we lost the lease
					end
				end

				local userIds = mergeUserIds(keyInfo, profile.UserId)
				local metadata = if keyInfo then keyInfo:GetMetadata() else {}

				return {
					Data = snapshot,
					SessionLock = if releaseLock
						then nil
						else {
							JobId = jobId,
							Token = profile.Token,
							ExpiresAt = now + GameConfig.LeaseSeconds,
						},
				} :: StoredEnvelope,
					userIds,
					metadata
			end)
		end)

		if lostOwnership then
			profile.LostLock = true
			warn(("[DataService] Session lock lost for UserId %d; halting writes."):format(profile.UserId))
			return false
		end

		if ok then
			profile.Dirty = false
			profile.LastLeaseRenewAt = now
			profile.NextAutosaveAt = now + getAutosaveInterval()
			return true
		end

		if isPermanentError(err) then
			warn(("[DataService] Permanent save error for UserId %d: %s"):format(profile.UserId, tostring(err)))
			return false
		end

		if attempt < GameConfig.MaxDataRetries then
			warn(
				("[DataService] Save attempt %d failed for UserId %d: %s"):format(
					attempt,
					profile.UserId,
					tostring(err)
				)
			)
			task.wait(getRetryDelay(attempt))
		end
	end

	return false
end

-- Serialize snapshots for a profile so an older autosave cannot overwrite a
-- completed claim or a later leave save.
local writing: { [ActiveProfile]: boolean } = {}
local revisions: { [ActiveProfile]: number } = {}
local function writeProfile(profile: ActiveProfile, releaseLock: boolean): boolean
	while writing[profile] do task.wait() end
	if profile.Released and not releaseLock then return false end
	writing[profile] = true
	local revision = revisions[profile] or 0
	local ok, result = pcall(writeProfileUnlocked, profile, releaseLock)
	if (revisions[profile] or 0) ~= revision then profile.Dirty = true end
	writing[profile] = nil
	if releaseLock then revisions[profile] = nil end
	if not ok then warn("[DataService] Save error:", result) return false end
	return result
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

function DataService.CanProcessPurchases(player: Player): boolean
	local profile = Profiles[player]
	return profile ~= nil and not profile.Released and not profile.LostLock and not ShuttingDown
		and (RunService:IsStudio() or (not profile.IsMock and not UseMockStore and DataStore ~= nil))
end

function DataService.MarkDirty(player: Player)
	local profile = Profiles[player]
	if profile then
		profile.Dirty = true
		revisions[profile] = (revisions[profile] or 0) + 1
	end
end

function DataService.SaveNow(player: Player): boolean
	local profile = Profiles[player]
	if not profile then
		return false
	end
	return writeProfile(profile, false)
end

-- Studio-only helper: resets an active profile back to fresh defaults
function DataService.ResetProfile(player: Player): PlayerData?
	if not RunService:IsStudio() then
		return nil
	end
	local profile = Profiles[player]
	if not profile then
		return nil
	end
	profile.Data = createDefaultData()
	profile.Dirty = true
	writeProfile(profile, false)
	return profile.Data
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
	if not profile or profile.Released then
		return
	end
	profile.Released = true
	Profiles[player] = nil
	InFlightLeaveSaves += 1

	for _, cb in ReleasingCallbacks do
		local ok, err = pcall(cb, player, profile.Data)
		if not ok then
			warn("[DataService] Releasing callback error:", err)
		end
	end

	writeProfile(profile, true)
	InFlightLeaveSaves -= 1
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

	-- Staggered, dirty-gated autosave loop (renews lease before expiry even if clean)
	task.spawn(function()
		local leaseRenewInterval = math.max(10, math.floor(GameConfig.LeaseSeconds / 3))
		while not ShuttingDown do
			task.wait(5)
			local now = os.time()
			for _, profile in Profiles do
				if not profile.LostLock and not profile.Released and now >= profile.NextAutosaveAt then
					local needsSave = profile.Dirty or (now - profile.LastLeaseRenewAt >= leaseRenewInterval)
					if needsSave then
						-- Push deadline out immediately so the next tick won't spawn a duplicate write
						profile.NextAutosaveAt = now + getAutosaveInterval()
						task.spawn(function()
							writeProfile(profile, false)
						end)
					else
						profile.NextAutosaveAt = now + getAutosaveInterval()
					end
				end
			end
		end
	end)

	-- Parallel BindToClose with bounded deadline (also waits for in-flight leave saves)
	game:BindToClose(function()
		ShuttingDown = true
		if RunService:IsStudio() and UseMockStore then
			return
		end

		local remaining = 0
		local doneEvent = Instance.new("BindableEvent")
		local toSave: { { Player: Player, Profile: ActiveProfile } } = {}

		for player, profile in Profiles do
			if not profile.Released then
				profile.Released = true
				Profiles[player] = nil
				table.insert(toSave, { Player = player, Profile = profile })
			end
		end

		for _, entry in toSave do
			remaining += 1
			task.spawn(function()
				for _, cb in ReleasingCallbacks do
					pcall(cb, entry.Player, entry.Profile.Data)
				end
				writeProfile(entry.Profile, true)
				remaining -= 1
				if remaining <= 0 and InFlightLeaveSaves <= 0 then
					doneEvent:Fire()
				end
			end)
		end

		if remaining > 0 or InFlightLeaveSaves > 0 then
			local timedOut = false
			local deadline = os.clock() + GameConfig.BindToCloseTimeoutSeconds
			task.spawn(function()
				while (remaining > 0 or InFlightLeaveSaves > 0) and os.clock() < deadline do
					task.wait(0.1)
				end
				if remaining > 0 or InFlightLeaveSaves > 0 then
					timedOut = true
				end
				doneEvent:Fire()
			end)
			doneEvent.Event:Wait()
			if timedOut then
				warn(
					("[DataService] BindToClose timed out with %d active and %d leave saves remaining."):format(
						remaining,
						InFlightLeaveSaves
					)
				)
			end
		end
		doneEvent:Destroy()
	end)
end

return DataService

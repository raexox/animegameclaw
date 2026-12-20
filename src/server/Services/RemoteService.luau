--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local GameConfig = Shared.GameConfig
local Remotes = Shared.Remotes

type Bucket = {
	Count: number,
	ResetAt: number,
}

local RemoteService = {}

local Folder: Folder? = nil
local Events: { [string]: RemoteEvent } = {}
local Functions: { [string]: RemoteFunction } = {}
local RateBuckets: { [Player]: { [string]: Bucket } } = {}
local Started = false

local function checkRateLimit(player: Player, remoteName: string, windowSeconds: number, maxRequests: number): boolean
	local now = os.clock()
	local perPlayer = RateBuckets[player]
	if not perPlayer then
		perPlayer = {}
		RateBuckets[player] = perPlayer
	end

	local bucket = perPlayer[remoteName]
	if not bucket or now >= bucket.ResetAt then
		perPlayer[remoteName] = {
			Count = 1,
			ResetAt = now + windowSeconds,
		}
		return true
	end

	if bucket.Count >= maxRequests then
		return false
	end

	bucket.Count += 1
	return true
end

function RemoteService.Start()
	if Started then
		return
	end
	Started = true

	local existing = ReplicatedStorage:FindFirstChild(Remotes.FolderName)
	local folder: Folder
	if existing and existing:IsA("Folder") then
		folder = existing
	else
		folder = Instance.new("Folder")
		folder.Name = Remotes.FolderName
		folder.Parent = ReplicatedStorage
	end
	Folder = folder

	for _, eventName in Remotes.EventNames do
		local ev = folder:FindFirstChild(eventName)
		if not ev or not ev:IsA("RemoteEvent") then
			local created = Instance.new("RemoteEvent")
			created.Name = eventName
			created.Parent = folder
			ev = created
		end
		Events[eventName] = ev :: RemoteEvent
	end

	for _, fnName in Remotes.FunctionNames do
		local fn = folder:FindFirstChild(fnName)
		if not fn or not fn:IsA("RemoteFunction") then
			local created = Instance.new("RemoteFunction")
			created.Name = fnName
			created.Parent = folder
			fn = created
		end
		Functions[fnName] = fn :: RemoteFunction
	end

	Players.PlayerRemoving:Connect(function(player: Player)
		RateBuckets[player] = nil
	end)
end

function RemoteService.GetEvent(name: string): RemoteEvent
	local ev = Events[name]
	assert(ev, "[RemoteService] Unknown RemoteEvent: " .. name)
	return ev
end

function RemoteService.GetFunction(name: string): RemoteFunction
	local fn = Functions[name]
	assert(fn, "[RemoteService] Unknown RemoteFunction: " .. name)
	return fn
end

function RemoteService.FireClient(eventName: string, player: Player, ...: any)
	local ev = Events[eventName]
	if ev then
		ev:FireClient(player, ...)
	end
end

function RemoteService.FireAllClients(eventName: string, ...: any)
	local ev = Events[eventName]
	if ev then
		ev:FireAllClients(...)
	end
end

-- Rate-limit first, then pcall-wrapped handler. Never trusts raw client input.
function RemoteService.OnFunction(
	name: string,
	handler: (player: Player, ...any) -> any,
	windowSeconds: number?,
	maxRequests: number?
)
	local fn = RemoteService.GetFunction(name)
	local win = windowSeconds or GameConfig.DefaultRateLimitWindow
	local maxReq = maxRequests or GameConfig.DefaultRateLimitMax

	fn.OnServerInvoke = function(player: Player, ...: any): any
		if not checkRateLimit(player, name, win, maxReq) then
			return {
				Ok = false,
				Error = "Too many requests. Slow down!",
			}
		end

		local ok, result = pcall(handler, player, ...)
		if not ok then
			warn(("[RemoteService] Handler error in %s for %s: %s"):format(name, player.Name, tostring(result)))
			return {
				Ok = false,
				Error = "Server error.",
			}
		end
		return result
	end
end

function RemoteService.OnEvent(
	name: string,
	handler: (player: Player, ...any) -> (),
	windowSeconds: number?,
	maxRequests: number?
)
	local ev = RemoteService.GetEvent(name)
	local win = windowSeconds or GameConfig.DefaultRateLimitWindow
	local maxReq = maxRequests or GameConfig.DefaultRateLimitMax

	ev.OnServerEvent:Connect(function(player: Player, ...: any)
		if not checkRateLimit(player, name, win, maxReq) then
			return
		end

		local ok, err = pcall(handler, player, ...)
		if not ok then
			warn(("[RemoteService] Event error in %s for %s: %s"):format(name, player.Name, tostring(err)))
		end
	end)
end

function RemoteService.GetFolder(): Folder?
	return Folder
end

return RemoteService

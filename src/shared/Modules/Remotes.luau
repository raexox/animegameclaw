--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = {}

Remotes.FolderName = "Remotes"

Remotes.EventNames = {
	StateUpdated = "StateUpdated",
	Toast = "Toast",
	ClawResult = "ClawResult",
	ConstructionFx = "ConstructionFx",
	PlotAssigned = "PlotAssigned",
	BoxRevealFx = "BoxRevealFx",
	EquipTool = "EquipTool",
}

Remotes.FunctionNames = {
	GetInitialState = "GetInitialState",
	SetClawMode = "SetClawMode",
	DropClaw = "DropClaw",
	RefillMachine = "RefillMachine",
	RerollMachine = "RerollMachine",
	ArmBlueprint = "ArmBlueprint",
	CheckShopProduct = "CheckShopProduct",
	RedeemCode = "RedeemCode",
	ConstructMachine = "ConstructMachine",
	DirectSelectMachine = "DirectSelectMachine",
	RecoverMachine = "RecoverMachine",
	UpgradeRoster = "UpgradeRoster",
	PlaceFigure = "PlaceFigure",
	EquipBest = "EquipBest",
	SetItemStacking = "SetItemStacking",
	SkipAll = "SkipAll",
	RemoveFigure = "RemoveFigure",
	UpgradeDisplayCase = "UpgradeDisplayCase",
	UseElevator = "UseElevator",
	SellFigure = "SellFigure",
	WithdrawBank = "WithdrawBank",
	ResolveOfflineEarnings = "ResolveOfflineEarnings",
	BuyUpgrade = "BuyUpgrade",
	ClaimPlaytimeReward = "ClaimPlaytimeReward",
	TeleportHome = "TeleportHome",
	TeleportPlaza = "TeleportPlaza",
	DebugAction = "DebugAction",
}

function Remotes.GetFolder(): Folder
	local existing = ReplicatedStorage:FindFirstChild(Remotes.FolderName)
	if existing and existing:IsA("Folder") then
		return existing
	end
	return ReplicatedStorage:WaitForChild(Remotes.FolderName) :: Folder
end

-- Client: call a RemoteFunction that answers { Ok, Message?, Error? }. Returns (ok, result table or nil).
function Remotes.Invoke(name: string, ...: any): (boolean, any)
	local remote = Remotes.GetFolder():WaitForChild(name) :: RemoteFunction
	local args = table.pack(...)
	local ok, res = pcall(function()
		return remote:InvokeServer(table.unpack(args, 1, args.n))
	end)
	if ok and type(res) == "table" and res.Ok then
		return true, res
	end
	return false, if ok and type(res) == "table" then res else nil
end

-- Runtime validation helpers (never trust client arguments)
function Remotes.isFiniteNumber(value: unknown): boolean
	if typeof(value) ~= "number" then
		return false
	end
	local n = value :: number
	return n == n and n ~= math.huge and n ~= -math.huge
end

function Remotes.isNumberInRange(value: unknown, minVal: number, maxVal: number): boolean
	if not Remotes.isFiniteNumber(value) then
		return false
	end
	local n = value :: number
	return n >= minVal and n <= maxVal
end

function Remotes.isPositiveInt(value: unknown, maxVal: number?): boolean
	if not Remotes.isFiniteNumber(value) then
		return false
	end
	local n = value :: number
	if n < 1 or math.floor(n) ~= n then
		return false
	end
	if maxVal and n > maxVal then
		return false
	end
	return true
end

function Remotes.isNonEmptyString(value: unknown, maxLength: number?): boolean
	if typeof(value) ~= "string" then
		return false
	end
	local s = value :: string
	local len = #s
	if len == 0 then
		return false
	end
	if maxLength and len > maxLength then
		return false
	end
	return true
end

function Remotes.isOptionalString(value: unknown, maxLength: number?): boolean
	if value == nil then
		return true
	end
	if typeof(value) ~= "string" then
		return false
	end
	local s = value :: string
	if maxLength and #s > maxLength then
		return false
	end
	return true
end

return Remotes

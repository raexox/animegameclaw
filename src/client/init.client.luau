--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ContentProvider = game:GetService("ContentProvider")

-- Start warming the small set of crate meshes and their textures as soon as
-- they replicate. Keep this off the startup path so gameplay never waits.
task.spawn(function()
	local artKit = ReplicatedStorage:WaitForChild("ArtKit")
	local function preloadCrate(instance: Instance)
		if not instance:IsA("MeshPart") or not instance.Name:find("Crate", 1, true) then
			return
		end
		task.spawn(function()
			local ok, err = pcall(function()
				ContentProvider:PreloadAsync({ instance })
			end)
			if not ok then
				warn("[Crate preload] " .. tostring(err))
			end
		end)
	end
	artKit.ChildAdded:Connect(preloadCrate)
	for _, instance in artKit:GetChildren() do
		preloadCrate(instance)
	end
end)

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local Remotes = Shared.Remotes
local UIController =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FwjelaaUI"):WaitForChild("FwjelaaUIController"))

local Controllers = script:WaitForChild("Controllers")
local HudController = require(Controllers:WaitForChild("HudController"))
local FiguresController = require(Controllers:WaitForChild("FiguresController"))
local MachinesController = require(Controllers:WaitForChild("MachinesController"))
local InventoryController = require(Controllers:WaitForChild("InventoryController"))
local ShopController = require(Controllers:WaitForChild("ShopController"))
local RewardsController = require(Controllers:WaitForChild("RewardsController"))
local UpgradesController = require(Controllers:WaitForChild("UpgradesController"))
local SettingsController = require(Controllers:WaitForChild("SettingsController"))
local ClawController = require(Controllers:WaitForChild("ClawController"))
local ShowroomController = require(Controllers:WaitForChild("ShowroomController"))
local ConstructionFxController = require(Controllers:WaitForChild("ConstructionFxController"))
local HologramController = require(Controllers:WaitForChild("HologramController"))
local MoneyFlowController = require(Controllers:WaitForChild("MoneyFlowController"))
local IndexController = require(Controllers:WaitForChild("IndexController"))
local SoundJuiceController = require(Controllers:WaitForChild("SoundJuiceController"))
local BoxRevealController = require(Controllers:WaitForChild("BoxRevealController"))
local DebugController = require(Controllers:WaitForChild("DebugController"))

local LastIncomePerSec = 0

local function applyState(data: { [string]: any }, incomePerSec: number?)
	if incomePerSec ~= nil then
		LastIncomePerSec = incomePerSec
	end
	HudController.UpdateState(data, LastIncomePerSec)
	FiguresController.UpdateState(data)
	ClawController.UpdateState(data)
	ShowroomController.UpdateState(data)
	MachinesController.UpdateState(data)
	IndexController.UpdateState(data)
	InventoryController.UpdateState(data)
	RewardsController.UpdateState(data)
	UpgradesController.UpdateState(data)
end

local function bootstrap()
	-- Start UI controllers
	HudController.Start()
	FiguresController.Start()
	ClawController.Start()
	ShowroomController.Start()
	ConstructionFxController.Start()
	HologramController.Start()
	task.spawn(MoneyFlowController.Start)
	MachinesController.Start()
	IndexController.Start()
	InventoryController.Start()
	ShopController.Start()
	RewardsController.Start(HudController.ShowToast, HudController.SetRewardsBadge)
	UpgradesController.Start(HudController.ShowToast)
	SettingsController.Start()
	SoundJuiceController.Start()
	BoxRevealController.Start()
	if RunService:IsStudio() then
		DebugController.Start()
	end

	-- Wire controller callbacks
	-- Any kit window opening leaves claw mode
	UIController.onChanged(function(_name: string, isOpen: boolean)
		if isOpen then
			ClawController.ExitClawMode()
		end
	end)
	FiguresController.SetOnToast(HudController.ShowToast)
	ClawController.SetOnToast(HudController.ShowToast)
	ShowroomController.SetOnToast(HudController.ShowToast)
	MachinesController.SetOnToast(HudController.ShowToast)
	ClawController.SetOnModeChanged(function(inClawMode: boolean)
		HudController.SetBottomVisible(not inClawMode)
	end)

	local folder = Remotes.GetFolder()
	local getInitialState = folder:WaitForChild(Remotes.FunctionNames.GetInitialState) :: RemoteFunction
	local stateUpdated = folder:WaitForChild(Remotes.EventNames.StateUpdated) :: RemoteEvent
	local plotAssigned = folder:WaitForChild(Remotes.EventNames.PlotAssigned) :: RemoteEvent
	local toastEvent = folder:WaitForChild(Remotes.EventNames.Toast) :: RemoteEvent

	plotAssigned.OnClientEvent:Connect(function(plotIndex: number)
		ClawController.SetPlotIndex(plotIndex)
		print(("[%s] Assigned to Plot %d"):format(Shared.GameConfig.GameName, plotIndex))
	end)

	stateUpdated.OnClientEvent:Connect(function(data: { [string]: any }, incomePerSec: number?)
		if type(data) == "table" then
			applyState(data, incomePerSec)
		end
	end)

	toastEvent.OnClientEvent:Connect(function(text: string, color: Color3?)
		HudController.ShowToast(text, color)
	end)

	-- Fetch initial state handshake
	task.spawn(function()
		for _ = 1, 10 do
			local ok, result = pcall(function()
				return getInitialState:InvokeServer()
			end)
			if ok and type(result) == "table" and result.Ok then
				if result.PlotIndex then
					ClawController.SetPlotIndex(result.PlotIndex)
				end
				applyState(result.Data, tonumber(result.IncomePerSec) or 0)
				local machine = result.Data.CurrentMachine
				print(
					("[%s] Client MVP (Phases 1-5) ready! Plot=%s | Cash=%s | Tokens=%d | Machine=%s"):format(
						Shared.GameConfig.GameName,
						tostring(result.PlotIndex),
						Shared.Format.Cash(result.Data.Cash),
						result.Data.Tokens,
						Shared.MachineConfig.GetMachineDisplayName(machine.PoolId, machine.SubRosterId, machine.TierId)
					)
				)
				return
			end
			task.wait(0.5)
		end
		warn(("[%s] Timed out waiting for initial state from server."):format(Shared.GameConfig.GameName))
	end)
end

bootstrap()

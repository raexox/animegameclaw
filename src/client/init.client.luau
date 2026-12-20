--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local Remotes = Shared.Remotes
local UIController =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FwjelaaUI"):WaitForChild("FwjelaaUIController"))

local Controllers = script:WaitForChild("Controllers")
local HudController = require(Controllers:WaitForChild("HudController"))
local InventoryController = require(Controllers:WaitForChild("InventoryController"))
local ClawController = require(Controllers:WaitForChild("ClawController"))
local ShowroomController = require(Controllers:WaitForChild("ShowroomController"))
local ConstructionFxController = require(Controllers:WaitForChild("ConstructionFxController"))
local IndexController = require(Controllers:WaitForChild("IndexController"))
local SoundJuiceController = require(Controllers:WaitForChild("SoundJuiceController"))
local DebugController = require(Controllers:WaitForChild("DebugController"))

local LastIncomePerSec = 0

local function applyState(data: { [string]: any }, incomePerSec: number?)
	if incomePerSec ~= nil then
		LastIncomePerSec = incomePerSec
	end
	HudController.UpdateState(data, LastIncomePerSec)
	InventoryController.UpdateState(data)
	ClawController.UpdateState(data)
	ShowroomController.UpdateState(data)
	IndexController.UpdateState(data)
end

local function bootstrap()
	-- Start UI controllers
	HudController.Start()
	InventoryController.Start()
	ClawController.Start()
	ShowroomController.Start()
	ConstructionFxController.Start()
	IndexController.Start()
	SoundJuiceController.Start()
	if RunService:IsStudio() then
		DebugController.Start()
	end

	-- Wire controller callbacks
	HudController.SetOnClawClicked(ClawController.ToggleClawMode)
	HudController.AddLauncher("Inventory", "Figures", "figures", "daily", 1)
	HudController.AddLauncher("Machines", "Machines", "machines", "rebirth", 2)
	-- Any kit window opening leaves claw mode
	UIController.onChanged(function(_name: string, isOpen: boolean)
		if isOpen then
			ClawController.ExitClawMode()
		end
	end)
	InventoryController.SetOnToast(HudController.ShowToast)
	ClawController.SetOnToast(HudController.ShowToast)
	ShowroomController.SetOnToast(HudController.ShowToast)
	IndexController.SetOnToast(HudController.ShowToast)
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

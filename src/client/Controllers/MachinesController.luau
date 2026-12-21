--!strict
-- "Machines" logic: shows the installed or previewed machine, reroll/build (BUILD is the one green action),
-- and roster mastery selects. Opened from the MachinePrompt on the player's cabinet. Layout lives in Views/MachinesView.
-- Also handles the plot's own machine buttons: roll, build the hologram, upgrade roster, recover machine.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local FigureConfig = Shared.FigureConfig
local Format = Shared.Format
local MachineConfig = Shared.MachineConfig
local Remotes = Shared.Remotes
local UI = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FwjelaaUI")
local Theme = require(UI:WaitForChild("FwjelaaUITheme"))
local Controller = require(UI:WaitForChild("FwjelaaUIController"))
local MachinesView = require(script.Parent.Parent:WaitForChild("Views"):WaitForChild("MachinesView"))

local MachinesController = {}

local WINDOW = "Machines"
local View: MachinesView.Refs? = nil

-- Plot prompt name -> the server function it calls
local PLOT_BUTTONS = {
	BuildPrompt = Remotes.FunctionNames.ConstructMachine,
	RosterUpgradePrompt = Remotes.FunctionNames.UpgradeRoster,
	RecoverPrompt = Remotes.FunctionNames.RecoverMachine,
}

local LatestData: { [string]: any }? = nil
local OnToast: ((text: string, color: Color3?) -> ())? = nil

function MachinesController.SetOnToast(cb: (text: string, color: Color3?) -> ())
	OnToast = cb
end

local function toast(msg: string, ok: boolean)
	if OnToast then
		OnToast(msg, if ok then Theme.Roles.go.bottom else Theme.Roles.danger.bottom)
	end
end

local invoke = Remotes.Invoke

local function formatOddsSummary(
	poolId: MachineConfig.PoolId,
	subRosterId: string?,
	tierId: MachineConfig.TierId
): string
	local parts: { string } = {}
	for _, entry in FigureConfig.GetRarityOdds(poolId, subRosterId, tierId) do
		table.insert(parts, ("%s %s"):format(entry.Rarity.DisplayName:sub(1, 3):upper(), Format.Odds(entry.Chance)))
	end
	return "Odds: " .. table.concat(parts, "  •  ")
end

local function buildRosterRow(
	parent: Instance,
	order: number,
	grp: MachineConfig.RosterGroup,
	discovered: { [string]: any }
)
	local roster = FigureConfig.GetRoster(grp.PoolId, grp.SubRosterId)
	local total = #roster
	local unlocked = 0
	for _, fig in roster do
		if discovered[fig.Id] then
			unlocked += 1
		end
	end
	local mastered = total > 0 and unlocked >= total
	local normalCost = MachineConfig.GetConstructCost(grp.PoolId, grp.SubRosterId, "Normal")

	local button = MachinesView.rosterRow(parent, order, grp.Name, grp.Accent, unlocked, total, mastered)
	if mastered then
		button.setText("SELECT " .. Format.Cash(normalCost))
		button.setCallback(function()
			button.setEnabled(false)
			local ok, res = invoke(Remotes.FunctionNames.DirectSelectMachine, grp.PoolId, grp.SubRosterId)
			if ok then
				toast(res.Message or "Installing machine!", true)
				Controller.close(WINDOW)
			else
				toast(res and res.Error or "Selection failed.", false)
				button.setEnabled(true)
			end
		end)
	else
		button.setRole("locked")
		button.setIcon("lock")
		button.setText(("LOCKED %d/%d"):format(unlocked, total))
		button.setEnabled(false)
	end
end

function MachinesController.Refresh()
	local data, view = LatestData, View
	if not data or not view then
		return
	end
	local title, stats, odds, build, list = view.Title, view.Stats, view.Odds, view.Build, view.Rosters

	-- Machine card: PendingRoll preview if present, otherwise the installed machine
	local pending = data.PendingRoll
	local preview = if type(pending) == "table" then pending else data.CurrentMachine
	if type(preview) == "table" then
		local poolId = preview.PoolId :: MachineConfig.PoolId
		local subId: string? = preview.SubRosterId
		local tierId = preview.TierId :: MachineConfig.TierId
		local tier = MachineConfig.Tiers[tierId] or MachineConfig.Tiers.Normal
		local display = MachineConfig.GetMachineDisplayName(poolId, subId, tierId)
		local noun = if Shared.ArtConfig.GetRosterArt(subId) then "Crates" else "Capsules"

		if type(pending) == "table" then
			local cost = tonumber(pending.ConstructCost) or MachineConfig.GetConstructCost(poolId, subId, tierId)
			title.Text = "PREVIEW: " .. display
			local baseTries = MachineConfig.GetBaseTries(tierId)
			stats.Text = ("%s %d  •  Tries %d  •  Luck %.1fx"):format(
				noun,
				tier.BoxCount,
				baseTries,
				tier.LuckMultiplier
			)
			build.setRole("go")
			build.setIcon(nil)
			build.setText("BUILD " .. Format.Cash(cost))
			build.setEnabled(true)
		else
			title.Text = display
			local maxTries = tonumber(preview.MaxTries) or MachineConfig.GetBaseTries(tierId)
			stats.Text = ("%s %d/%d  •  Tries %d/%d  •  Luck %.1fx"):format(
				noun,
				tonumber(preview.BoxesRemaining) or tier.BoxCount,
				tier.BoxCount,
				tonumber(preview.TriesRemaining) or maxTries,
				maxTries,
				tier.LuckMultiplier
			)
			build.setRole("locked")
			build.setIcon("lock")
			build.setText("REROLL FIRST")
			build.setEnabled(false)
		end
		odds.Text = formatOddsSummary(poolId, subId, tierId)
	end

	for _, child in list:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local discovered = data.DiscoveredFigures or {}
	for idx, grp in MachineConfig.GetRosterGroups() do
		buildRosterRow(list, idx, grp, discovered)
	end
end

function MachinesController.UpdateState(data: { [string]: any })
	LatestData = data
	if Controller.isOpen(WINDOW) then
		MachinesController.Refresh()
	end
end

function MachinesController.Toggle()
	Controller.toggle(WINDOW)
end

function MachinesController.SetVisible(visible: boolean)
	if visible then
		Controller.open(WINDOW)
	elseif Controller.isOpen(WINDOW) then
		Controller.close(WINDOW)
	end
end

function MachinesController.Start()
	if View then
		return
	end
	Controller.start()
	local view = MachinesView.build(WINDOW)
	View = view

	view.Reroll.setCallback(function()
		local ok, res = invoke(Remotes.FunctionNames.RerollMachine)
		if ok then
			toast(res.Message or "Rerolled machine!", true)
		else
			toast(res and res.Error or "Reroll failed.", false)
		end
	end)
	view.Build.setCallback(function()
		local ok, res = invoke(Remotes.FunctionNames.ConstructMachine)
		if ok then
			toast(res.Message or "Construction crew arriving!", true)
			Controller.close(WINDOW)
		else
			toast(res and res.Error or "Cannot construct yet.", false)
		end
	end)

	Controller.register(view.Window)
	Controller.onChanged(function(name: string, isOpen: boolean)
		if name == WINDOW and isOpen then
			MachinesController.Refresh()
		end
	end)

	local localPlayer = Players.LocalPlayer
	ProximityPromptService.PromptTriggered:Connect(function(prompt, player)
		if player ~= localPlayer or prompt:GetAttribute("OwnerUserId") ~= localPlayer.UserId then
			return
		end
		if prompt.Name == "MachinePrompt" then
			Controller.open(WINDOW)
		elseif PLOT_BUTTONS[prompt.Name] then
			local ok, res = invoke(PLOT_BUTTONS[prompt.Name])
			toast(if ok then res.Message else (res and res.Error or "That didn't work. Try again!"), ok)
		end
	end)

	-- Roll button is clickable only (ClickDetector "RollClick", no E press)
	local function hookRollClick(inst: Instance)
		if inst:IsA("ClickDetector") and inst.Name == "RollClick" then
			inst.MouseClick:Connect(function(player)
				if player ~= localPlayer or inst:GetAttribute("OwnerUserId") ~= localPlayer.UserId then
					return
				end
				local ok, res = invoke(Remotes.FunctionNames.RerollMachine)
				toast(if ok then res.Message else (res and res.Error or "That didn't work. Try again!"), ok)
			end)
		end
	end
	local plots = game:GetService("Workspace"):FindFirstChild("Plots")
	if plots then
		for _, d in plots:GetDescendants() do
			hookRollClick(d)
		end
		plots.DescendantAdded:Connect(hookRollClick)
	end
end

return MachinesController

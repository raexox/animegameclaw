--!strict
-- "Machines" logic: shows the installed or previewed machine, reroll/build (BUILD is the one green action),
-- and roster mastery selects. Opened from the MachinePrompt on the player's cabinet. Layout lives in Views/MachinesView.
-- Also handles the plot's own machine buttons: roll, build the hologram, upgrade roster, recover machine.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local FigureConfig = Shared.FigureConfig
local Format = Shared.Format
local MachineConfig = Shared.MachineConfig
local HologramOdds = require(ReplicatedStorage.Shared.Modules.HologramOdds)
local Remotes = Shared.Remotes
local UI = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FwjelaaUI")
local Theme = require(UI:WaitForChild("FwjelaaUITheme"))
local Controller = require(UI:WaitForChild("FwjelaaUIController"))
local MachinesView = require(script.Parent.Parent.Parent:WaitForChild("Views"):WaitForChild("Menus"):WaitForChild("MachinesView"))

local MachinesController = {}

local WINDOW = "Machines"
local View: MachinesView.Refs? = nil

-- Plot prompt name -> the server function it calls
local PLOT_BUTTONS = {
	SkipAllPrompt = Remotes.FunctionNames.SkipAll,
	BuildPrompt = Remotes.FunctionNames.ConstructMachine,
	RosterUpgradePrompt = Remotes.FunctionNames.UpgradeRoster,
	RecoverPrompt = Remotes.FunctionNames.RecoverMachine,
}

type PressState = { Origin: CFrame, Generation: number, Tween: Tween? }
local pressedParts: { [BasePart]: PressState } = setmetatable({}, { __mode = "k" }) :: any

local function animatePurchaseButton(button: BasePart)
	local offset = if button.Name == "rosterupgrade_button" or button.Name == "rosterrecover_button"
		then Vector3.new(0, -0.3, 0)
		else -button.CFrame.XVector * (if button.CFrame.XVector.Y >= 0 then 0.14 else -0.14)
	if button.Name == "roll_button" then
		offset *= 2
	end
	local parts = { button }
	for _, child in button:GetChildren() do
		if child:IsA("BasePart") and child.Name == "Screen" then
			table.insert(parts, child)
		end
	end
	for _, part in parts do
		local state = pressedParts[part]
		if not state then
			state = { Origin = part.CFrame, Generation = 0, Tween = nil }
			pressedParts[part] = state
		end
		state.Generation += 1
		local generation = state.Generation
		if state.Tween then
			state.Tween:Cancel()
		end
		local down = TweenService:Create(part, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = state.Origin + offset,
		})
		state.Tween = down
		down:Play()
		task.delay(0.11, function()
			if part.Parent and state.Generation == generation then
				local up =
					TweenService:Create(part, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
						CFrame = state.Origin,
					})
				state.Tween = up
				up:Play()
				up.Completed:Connect(function(playback)
					if playback == Enum.PlaybackState.Completed and state.Generation == generation then
						pressedParts[part] = nil
					end
				end)
			end
		end)
	end
end

local function animatePromptButton(prompt: ProximityPrompt)
	if prompt.Name == "RosterUpgradePrompt" or prompt.Name == "RecoverPrompt" then
		local part = prompt.Parent
		if part and part:IsA("BasePart") then
			animatePurchaseButton(part)
		end
	elseif prompt.Name == "SkipAllPrompt" then
		local screen = prompt.Parent
		local button = screen and screen.Parent
		if button and button:IsA("BasePart") and button.Name == "skipall_button" then
			animatePurchaseButton(button)
		end
	end
end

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
	variantId: MachineConfig.VariantId
): string
	local parts: { string } = {}
	for _, entry in FigureConfig.GetRarityOdds(poolId, subRosterId, variantId) do
		table.insert(parts, ("%s %s"):format(entry.Rarity.DisplayName:sub(1, 3):upper(), Format.Odds(entry.Chance)))
	end
	return variantId .. " figure odds  " .. table.concat(parts, "  •  ")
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
	view.Reroll.setText(if data.BlueprintArmed then "ROLL 1,000×" else "REROLL")

	-- Machine card: PendingRoll preview if present, otherwise the installed machine
	local pending = data.PendingRoll
	local preview = if type(pending) == "table" then pending else data.CurrentMachine
	if type(preview) == "table" then
		local poolId = preview.PoolId :: MachineConfig.PoolId
		local subId: string? = preview.SubRosterId
		local variantId = MachineConfig.NormalizeVariantId(preview.VariantId)
		local variant = MachineConfig.Variants[variantId]
		local display = MachineConfig.GetMachineDisplayName(poolId, subId, variantId)
		local noun = if Shared.ArtConfig.GetRosterArt(subId) then "Crates" else "Capsules"

		view.Variant.TextColor3 = variant.PrimaryColor
		local boosted = type(pending) == "table" and pending.Boosted == true
		local _, chances = HologramOdds.Get(data.RosterLevel, boosted)
		view.Variant.Text = ("%s %g%%  •  1 guaranteed %s per load  •  %gx income"):format(
			if boosted then "Boosted roll" else "Roll",
			chances[variant.Order] * 100,
			variant.DisplayName,
			variant.IncomeMultiplier
		)
		local extraOdds = MachineConfig.GetExtraChestOdds(variantId)
		local extras = {}
		for _, id in MachineConfig.VariantOrder do
			if extraOdds[id] then
				table.insert(extras, ("%s %g%%"):format(id, extraOdds[id]))
			end
		end
		view.Extras.Text = "Extra prizes  " .. table.concat(extras, "  •  ")
		if type(pending) == "table" then
			local cost = tonumber(pending.ConstructCost) or MachineConfig.GetConstructCost(poolId, subId, variantId)
			title.Text = "PREVIEW: " .. display
			local baseTries = MachineConfig.GetBaseTries(variantId)
			stats.Text = ("%s %d  •  Tries %d  •  %s luck %.1fx"):format(
				noun,
				variant.BoxCount,
				baseTries,
				variant.DisplayName,
				variant.LuckMultiplier
			)
			build.setRole("go")
			build.setIcon(nil)
			build.setText("BUILD " .. Format.Cash(cost))
			build.setEnabled(true)
		else
			title.Text = display
			local maxTries = tonumber(preview.MaxTries) or MachineConfig.GetBaseTries(variantId)
			stats.Text = ("%s %d/%d  •  Tries %d/%d  •  %s luck %.1fx"):format(
				noun,
				tonumber(preview.BoxesRemaining) or variant.BoxCount,
				variant.BoxCount,
				tonumber(preview.TriesRemaining) or maxTries,
				maxTries,
				variant.DisplayName,
				variant.LuckMultiplier
			)
			build.setRole("locked")
			build.setIcon("lock")
			build.setText("REROLL FIRST")
			build.setEnabled(false)
		end
		odds.Text = formatOddsSummary(poolId, subId, variantId)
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
			animatePromptButton(prompt)
			local ok, res = invoke(PLOT_BUTTONS[prompt.Name])
			toast(if ok then res.Message else (res and res.Error or "That didn't work. Try again!"), ok)
		end
	end)

	-- The physical buttons can also be clicked directly.
	local function hookPlotClick(inst: Instance)
		if inst:IsA("ClickDetector") and (inst.Name == "RollClick" or inst.Name == "SkipAllClick") then
			inst.MouseClick:Connect(function(player)
				if player ~= localPlayer or inst:GetAttribute("OwnerUserId") ~= localPlayer.UserId then
					return
				end
				local part = inst.Parent
				if part and part:IsA("BasePart") then
					local button = if part.Name == "Screen" then part.Parent else part
					if button and button:IsA("BasePart") then
						animatePurchaseButton(button)
					end
				end
				local ok, res = invoke(
					if inst.Name == "SkipAllClick"
						then Remotes.FunctionNames.SkipAll
						else Remotes.FunctionNames.RerollMachine
				)
				toast(if ok then res.Message else (res and res.Error or "That didn't work. Try again!"), ok)
			end)
		end
	end
	local plots = game:GetService("Workspace"):FindFirstChild("Plots")
	if plots then
		for _, d in plots:GetDescendants() do
			hookPlotClick(d)
		end
		plots.DescendantAdded:Connect(hookPlotClick)
	end
end

return MachinesController

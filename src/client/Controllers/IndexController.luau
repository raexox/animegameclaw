--!strict
-- "Machines" logic: shows the installed or previewed machine, reroll/build (BUILD is the one green action),
-- and roster mastery selects. Layout lives in Views/MachinesView.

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

local IndexController = {}

local WINDOW = "Machines"
local View: MachinesView.Refs? = nil

local LatestData: { [string]: any }? = nil
local OnToast: ((text: string, color: Color3?) -> ())? = nil

function IndexController.SetOnToast(cb: (text: string, color: Color3?) -> ())
	OnToast = cb
end

local function toast(msg: string, ok: boolean)
	if OnToast then
		OnToast(msg, if ok then Theme.Roles.go.bottom else Theme.Roles.danger.bottom)
	end
end

local function invoke(name: string, ...: any): (boolean, any)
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

type RosterGroup = {
	PoolId: MachineConfig.PoolId,
	SubRosterId: string?,
	Name: string,
	Accent: Color3,
}

local function getAllRosterGroups(): { RosterGroup }
	local groups: { RosterGroup } = {}
	for _, poolId in MachineConfig.PoolOrder do
		local pool = MachineConfig.Pools[poolId]
		if pool then
			if pool.SubRosters and #pool.SubRosters > 0 then
				for _, sub in pool.SubRosters do
					table.insert(groups, {
						PoolId = pool.Id,
						SubRosterId = sub.Id,
						Name = sub.DisplayName,
						Accent = sub.AccentColor,
					})
				end
			else
				table.insert(groups, {
					PoolId = pool.Id,
					SubRosterId = nil,
					Name = pool.DisplayName,
					Accent = pool.AccentColor,
				})
			end
		end
	end
	return groups
end

local function formatOddsSummary(
	poolId: MachineConfig.PoolId,
	subRosterId: string?,
	tierId: MachineConfig.TierId
): string
	local odds = FigureConfig.GetOddsTable(poolId, subRosterId, tierId, 1.0)
	local byRarity: { [string]: number } = {}
	for _, entry in odds do
		byRarity[entry.Figure.Rarity] = (byRarity[entry.Figure.Rarity] or 0) + entry.Chance
	end
	local parts: { string } = {}
	for _, rId in FigureConfig.RarityOrder do
		local c = byRarity[rId]
		if c and c > 0 then
			table.insert(parts, ("%s %s"):format(rId:sub(1, 3):upper(), Format.Odds(c)))
		end
	end
	return "Odds: " .. table.concat(parts, "  •  ")
end

local function buildRosterRow(parent: Instance, order: number, grp: RosterGroup, discovered: { [string]: any })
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

function IndexController.Refresh()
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

		if type(pending) == "table" then
			local cost = tonumber(pending.ConstructCost) or MachineConfig.GetConstructCost(poolId, subId, tierId)
			title.Text = "PREVIEW: " .. display
			stats.Text = ("Capsules %d  •  Tries %d  •  Luck %.1fx"):format(
				tier.BoxCount,
				tier.ClawTries,
				tier.LuckMultiplier
			)
			build.setRole("go")
			build.setIcon(nil)
			build.setText("BUILD " .. Format.Cash(cost))
			build.setEnabled(true)
		else
			title.Text = display
			stats.Text = ("Capsules %d/%d  •  Tries %d/%d  •  Luck %.1fx"):format(
				tonumber(preview.BoxesRemaining) or tier.BoxCount,
				tier.BoxCount,
				tonumber(preview.TriesRemaining) or tier.ClawTries,
				tier.ClawTries,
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
	for idx, grp in getAllRosterGroups() do
		buildRosterRow(list, idx, grp, discovered)
	end
end

function IndexController.UpdateState(data: { [string]: any })
	LatestData = data
	if Controller.isOpen(WINDOW) then
		IndexController.Refresh()
	end
end

function IndexController.Toggle()
	Controller.toggle(WINDOW)
end

function IndexController.SetVisible(visible: boolean)
	if visible then
		Controller.open(WINDOW)
	elseif Controller.isOpen(WINDOW) then
		Controller.close(WINDOW)
	end
end

function IndexController.Start()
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
			IndexController.Refresh()
		end
	end)
end

return IndexController

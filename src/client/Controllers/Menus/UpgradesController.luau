--!strict
-- Upgrades logic: walk speed, cash boost, expand base (+1 display pad). Costs and caps come from
-- GameConfig.Upgrades; ProgressionService validates and applies. Layout lives in Views/UpgradesView.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local Format = Shared.Format
local GameConfig = Shared.GameConfig
local Remotes = Shared.Remotes
local UI = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FwjelaaUI")
local Theme = require(UI:WaitForChild("FwjelaaUITheme"))
local Controller = require(UI:WaitForChild("FwjelaaUIController"))
local UpgradesView = require(script.Parent.Parent.Parent:WaitForChild("Views"):WaitForChild("Menus"):WaitForChild("UpgradesView"))

local UpgradesController = {}

local WINDOW = "Upgrades"
local View: UpgradesView.Refs? = nil
local Busy = false

function UpgradesController.UpdateState(data: { [string]: any })
	local view = View
	if not view then
		return
	end
	local cash = tonumber(data.Cash) or 0
	for _, def in GameConfig.Upgrades do
		local row = view.Rows[def.Key]
		local level = GameConfig.GetUpgradeLevel(data, def.Key)
		local maxLevel = GameConfig.GetUpgradeMaxLevel(data, def)
		row.Level.setValue(level / maxLevel)
		if def.Key == "FigureCap" then
			row.Level.setText(("Cap %d / 50"):format(GameConfig.GetFigureCap(data)))
		elseif def.Key == "BonusTryChance" then
			row.Level.setText(("Lv %d / %d • %d%%"):format(level, def.MaxLevel, level * def.PerLevel))
		elseif def.Key == "BonusTryAmount" then
			row.Level.setText(("Lv %d / %d • +%d"):format(level, def.MaxLevel, level * def.PerLevel))
		else
			row.Level.setText(("Lv %d / %d"):format(level, maxLevel))
		end
		if level >= maxLevel then
			row.Buy.setRole("done")
			row.Buy.setIcon("check")
			row.Buy.setText("MAX")
			row.Buy.setEnabled(false)
		else
			local cost = GameConfig.GetUpgradeCost(def, level)
			row.Buy.setRole(if cash >= cost then "go" else "locked")
			row.Buy.setIcon("cash_button")
			row.Buy.setText(Format.Cash(cost))
			row.Buy.setEnabled(not Busy)
		end
	end
end

function UpgradesController.Start(onToast: (text: string, color: Color3?) -> ())
	if View then
		return
	end
	local view = UpgradesView.build(WINDOW, GameConfig.Upgrades)
	View = view
	for _, def in GameConfig.Upgrades do
		view.Rows[def.Key].Buy.setCallback(function()
			if Busy then
				return
			end
			Busy = true
			local ok, res = Remotes.Invoke(Remotes.FunctionNames.BuyUpgrade, def.Key)
			Busy = false
			onToast(
				if ok then res.Message else (res and res.Error or "Upgrade failed."),
				if ok then Theme.Roles.go.bottom else Theme.Roles.danger.bottom
			)
		end)
	end
	Controller.register(view.Window)
end

return UpgradesController

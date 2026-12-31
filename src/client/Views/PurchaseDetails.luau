--!strict
-- Paid odds are separate from the shop's quick machine preview.
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").Shared
local Machine = require(Shared.Modules.MachineConfig)
local Figure = require(Shared.Modules.FigureConfig)
local Odds = require(Shared.Modules.HologramOdds)
local Config = require(Shared.Modules.GameConfig)
local C = require(Shared.FwjelaaUI.FwjelaaUIComponents)

local Details = {}
local current: ScreenGui? = nil

local function percent(p: number): string
	return if p == 0 then "0.00%" else ("%.6g%%"):format(p * 100)
end

function Details.Rows(data: any, tokens: boolean, blueprint: boolean): { string }
	local rows = { "Percentages are rounded and may not total exactly 100%." }
	if blueprint then
		table.insert(rows, "1,000× luck changes the weights of your next roll. Each row shows the final chance of that machine and variant.")
		local machines, variants = Odds.Get(data.RosterLevel, true)
		for index, roster in Machine.RosterProgression do
			local name = Machine.GetMachineDisplayName(roster.PoolId, roster.SubRosterId)
			table.insert(rows, name .. "   •   " .. percent(machines[index]))
			if machines[index] > 0 then
				for i, id in Machine.VariantOrder do
					table.insert(rows, Machine.Variants[id].DisplayName .. "   " .. percent(machines[index] * variants[i]))
				end
			end
		end
	end
	if tokens then
		local m = data.CurrentMachine
		local id = m.VariantId
		local variant = Machine.Variants[id]
		local name = Machine.GetMachineDisplayName(m.PoolId, m.SubRosterId, id)
		table.insert(rows, name .. " refill   •   1 guaranteed " .. variant.DisplayName .. " crate and " .. (variant.BoxCount - 1) .. " extra crates.")
		table.insert(rows, "Each extra crate rolls separately. Figure chances apply when you catch and open that crate. A grab can miss.")
		local bonus = Config.GetBonusTryAmount(data)
		if bonus > 0 then
			table.insert(rows, ("+%d bonus tries   %g%%"):format(bonus, Config.GetBonusTryChancePercent(data)))
		end
		local extra = Machine.GetExtraChestOdds(id)
		for _, key in Machine.VariantOrder do
			if not extra[key] and key ~= id then continue end
			table.insert(rows, Machine.Variants[key].DisplayName .. "   •   " .. percent((extra[key] or 0) / 100) .. " per extra crate")
			for _, entry in Figure.GetOddsTable(m.PoolId, m.SubRosterId, key) do
				table.insert(rows, entry.Figure.DisplayName .. "   " .. percent(entry.Chance))
			end
		end
	end
	return rows
end

function Details.Close()
	if current then current:Destroy() current = nil end
end

function Details.Show(title: string, rows: { string }, action: string, confirm: () -> ())
	Details.Close()
	local gui = Instance.new("ScreenGui")
	gui.Name = "PurchaseDetails"
	gui.DisplayOrder = 200
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ResetOnSpawn = false
	current = gui
	local shade = Instance.new("TextButton")
	shade.Text = ""
	shade.AutoButtonColor = false
	shade.Size = UDim2.fromScale(1, 1)
	shade.BackgroundColor3 = Color3.fromRGB(6, 6, 25)
	shade.BackgroundTransparency = .25
	shade.Parent = gui
	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(.5, .5)
	panel.Position = UDim2.fromScale(.5, .5)
	panel.Size = UDim2.fromScale(.9, .9)
	panel.BackgroundColor3 = Color3.fromRGB(27, 24, 59)
	panel.Parent = gui
	local cap = Instance.new("UISizeConstraint")
	cap.MaxSize = Vector2.new(610, 560)
	cap.Parent = panel
	C.corner(panel, UDim.new(0, 18))
	C.outline(panel, 3, Color3.fromRGB(99, 197, 255))
	C.Text("title", title, { scaled = true, size = UDim2.new(1,-32,0,42), position = UDim2.fromOffset(16,6), parent = panel })
	local list = Instance.new("ScrollingFrame")
	list.Position = UDim2.fromOffset(14, 54)
	list.Size = UDim2.new(1, -28, 1, -124)
	list.BackgroundTransparency = 1
	list.ScrollBarThickness = 5
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 7)
	layout.Parent = list
	for i, text in rows do
		local label = C.Text("body", text, { size = UDim2.new(1,-12,0,0), autoY = true, parent = list })
		label.LayoutOrder = i
		if text:find("•") then label.TextColor3 = Color3.fromRGB(255, 211, 92) end
	end
	C.Button({ text = "Cancel", role = "info", size = UDim2.new(.4,-18,0,44),
		position = UDim2.new(0,12,1,-58), parent = panel, onActivated = Details.Close })
	C.Button({ text = action, role = "go", size = UDim2.new(.6,-18,0,44),
		position = UDim2.new(.4,6,1,-58), parent = panel, onActivated = function()
			if current ~= gui then return end
			Details.Close()
			confirm()
		end })
	gui.Parent = Players.LocalPlayer.PlayerGui
end

return Details

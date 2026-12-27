--!strict
-- "Rewards" window layout (fwjelaa UI kit, theme codes / Electric Cyan): playtime summary, then one reward card
-- per GameConfig.PlaytimeRewards entry. Layout only: RewardsController sets states, timers and claims.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UI = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FwjelaaUI")
local Theme = require(UI:WaitForChild("FwjelaaUITheme"))
local C = require(UI:WaitForChild("FwjelaaUIComponents"))

export type Slot = {
	Card: C.RewardCard,
	Timer: TextLabel, -- the card's title line: countdown, READY! or DONE
}

export type Refs = {
	Window: C.Window,
	Summary: TextLabel,
	Slots: { Slot },
}

export type SlotSpec = { Amount: string, Icon: string, Featured: boolean }

local RewardsView = {}

function RewardsView.build(name: string, specs: { SlotSpec }, onClaim: (index: number) -> ()): Refs
	local window = C.Window({ name = name, title = "Rewards", theme = "codes", icon = "gift" })
	local summary = C.Text("body", "", {
		color = Theme.Palette.textMid,
		size = UDim2.new(1, 0, 0, 26),
		scaled = true,
		layoutOrder = 1,
		parent = window.body,
	})
	local grid = Instance.new("Frame")
	grid.Name = "Grid"
	grid.BackgroundTransparency = 1
	grid.Size = UDim2.fromScale(1, 0)
	grid.AutomaticSize = Enum.AutomaticSize.Y
	grid.LayoutOrder = 2
	grid.Parent = window.body
	C.Grid(grid, Vector2.new(156, 196), Theme.Space.md)

	local slots: { Slot } = {}
	for i, spec in specs do
		local card = C.RewardCard({
			title = "",
			amount = spec.Amount,
			icon = spec.Icon,
			featured = spec.Featured,
			tag = "BIG",
			state = "locked",
			layoutOrder = i,
			window = window,
			parent = grid,
			onActivated = function(state)
				if state == "claim" then
					onClaim(i)
				end
			end,
		})
		table.insert(slots, { Card = card, Timer = card.root:FindFirstChild("Day", true) :: TextLabel })
	end
	return { Window = window, Summary = summary, Slots = slots }
end

return RewardsView

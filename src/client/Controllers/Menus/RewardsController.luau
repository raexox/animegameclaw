--!strict
-- Rewards logic: playtime rewards that unlock as you play and reset each UTC day. The server counts playtime
-- and validates claims (ProgressionService); this ticks the countdown locally between state pushes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local Format = Shared.Format
local GameConfig = Shared.GameConfig
local Remotes = Shared.Remotes
local UI = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FwjelaaUI")
local Theme = require(UI:WaitForChild("FwjelaaUITheme"))
local Controller = require(UI:WaitForChild("FwjelaaUIController"))
local RewardsView = require(script.Parent.Parent.Parent:WaitForChild("Views"):WaitForChild("Menus"):WaitForChild("RewardsView"))

local RewardsController = {}

local WINDOW = "Rewards"
local View: RewardsView.Refs? = nil
local Seconds = 0 -- playtime today, as last pushed by the server
local SecondsAt = os.clock()
local Claimed: { [string]: boolean } = {}
local Claiming = false
local OnToast: ((text: string, color: Color3?) -> ())? = nil
local OnBadge: ((visible: boolean) -> ())? = nil

local function clock(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	local h, m, s = seconds // 3600, (seconds % 3600) // 60, seconds % 60
	return if h > 0 then ("%d:%02d:%02d"):format(h, m, s) else ("%d:%02d"):format(m, s)
end

-- setState restarts the claim glow, so only call it on a real change
local function setState(slot: RewardsView.Slot, state: any)
	if slot.Card.button.getState() ~= state then
		slot.Card.setState(state)
	end
end

local function refresh()
	local view = View
	if not view then
		return
	end
	local played = Seconds + (os.clock() - SecondsAt)
	local anyReady = false
	for i, reward in GameConfig.PlaytimeRewards do
		local slot = view.Slots[i]
		local left = reward.Minutes * 60 - played
		if Claimed[tostring(i)] then
			setState(slot, "claimed")
			slot.Timer.Text = "DONE"
		elseif left <= 0 then
			setState(slot, if Claiming then "pending" else "claim")
			slot.Timer.Text = "READY!"
			anyReady = true
		else
			setState(slot, "locked")
			slot.Timer.Text = if left >= 3600
				then ("%dh%02dm"):format(left // 3600, (left % 3600) // 60)
				else clock(left)
		end
	end
	local resetIn = 86400 - (os.time() % 86400)
	view.Summary.Text = ("Played today: %s   •   Resets in %s"):format(clock(played), clock(resetIn))
	if OnBadge then
		OnBadge(anyReady)
	end
end

function RewardsController.UpdateState(data: { [string]: any })
	local pt = data.Playtime
	if type(pt) ~= "table" then
		return
	end
	if pt.Day == GameConfig.GetPlaytimeDay() then
		Seconds = tonumber(pt.Seconds) or 0
		Claimed = if type(pt.Claimed) == "table" then pt.Claimed else {}
	else -- server rolls the day on its next tick
		Seconds, Claimed = 0, {}
	end
	SecondsAt = os.clock()
	refresh()
end

local function claim(index: number)
	if Claiming then
		return
	end
	Claiming = true
	refresh()
	local ok, res = Remotes.Invoke(Remotes.FunctionNames.ClaimPlaytimeReward, index)
	Claiming = false
	if OnToast then
		OnToast(
			if ok then res.Message else (res and res.Error or "Claim failed."),
			if ok then Theme.Roles.go.bottom else Theme.Roles.danger.bottom
		)
	end
	refresh()
end

function RewardsController.Start(onToast: (text: string, color: Color3?) -> (), onBadge: (visible: boolean) -> ())
	if View then
		return
	end
	OnToast, OnBadge = onToast, onBadge
	local specs: { RewardsView.SlotSpec } = {}
	for i, reward in GameConfig.PlaytimeRewards do
		local isCash = reward.Cash > 0
		table.insert(specs, {
			Amount = if isCash then Format.Cash(reward.Cash) else "x" .. reward.Tokens,
			Icon = if isCash then "cash" else "token",
			Featured = i == #GameConfig.PlaytimeRewards,
		})
	end
	local view = RewardsView.build(WINDOW, specs, claim)
	View = view
	Controller.register(view.Window)

	-- Countdown + HUD badge, once a second
	task.spawn(function()
		while true do
			refresh()
			task.wait(1)
		end
	end)
end

return RewardsController

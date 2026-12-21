--!strict
-- HUD logic: fills cash / tokens / income, plays toasts, wires the left menu, travel buttons, system buttons
-- and PLAY CLAW. Layout lives in Views/HudView.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local Format = Shared.Format
local Remotes = Shared.Remotes
local UI = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FwjelaaUI")
local Theme = require(UI:WaitForChild("FwjelaaUITheme"))
local Controller = require(UI:WaitForChild("FwjelaaUIController"))
local HudView = require(script.Parent.Parent:WaitForChild("Views"):WaitForChild("HudView"))

local HudController = {}

local View: HudView.Refs? = nil
local ToastToken = 0
local OnClawClicked: (() -> ())? = nil
local LastCash: number? = nil

function HudController.SetOnClawClicked(cb: () -> ())
	OnClawClicked = cb
end

-- Claw mode hides the whole HUD so nothing covers the cabinet
function HudController.SetBottomVisible(visible: boolean)
	if View then
		for _, frame in View.Clusters do
			frame.Visible = visible
		end
	end
end

function HudController.SetRewardsBadge(visible: boolean)
	if View then
		View.Rewards.setBadge(visible)
	end
end

function HudController.ShowToast(text: string, color: Color3?)
	local view = View
	if not view then
		return
	end
	ToastToken += 1
	local myToken = ToastToken
	view.ToastLabel.Text = text
	view.ToastBar.BackgroundColor3 = color or Theme.Palette.gold
	view.Toast.Visible = true
	if not Theme.isReducedMotion() then
		view.ToastScale.Scale = 0.86
		TweenService:Create(view.ToastScale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Scale = 1,
		}):Play()
	end

	task.delay(2.4, function()
		if ToastToken ~= myToken then
			return
		end
		local tween = TweenService:Create(
			view.ToastScale,
			TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ Scale = 0 }
		)
		tween:Play()
		tween.Completed:Connect(function()
			if ToastToken == myToken then
				view.Toast.Visible = false
				view.ToastScale.Scale = 1
			end
		end)
	end)
end

-- Cash "pops" when it goes up
local function popCash(view: HudView.Refs)
	if Theme.isReducedMotion() then
		return
	end
	view.CashPop.Scale = 1.12
	TweenService:Create(view.CashPop, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Scale = 1,
	}):Play()
end

function HudController.UpdateState(data: { [string]: any }, incomePerSec: number?)
	local view = View
	if not view then
		return
	end
	local cash = tonumber(data.Cash) or 0
	if LastCash and cash > LastCash then
		popCash(view)
	end
	LastCash = cash
	view.Cash.Text = Format.Cash(cash)
	view.Tokens.Text = Format.Number(tonumber(data.Tokens) or 0)
	view.Income.Text = if (incomePerSec or 0) > 0 then "+" .. Format.CashPerSec(incomePerSec :: number) else ""
end

function HudController.Start()
	if View then
		return
	end
	Controller.start()
	local view = HudView.build()
	View = view

	local function soon(what: string)
		return function()
			HudController.ShowToast(what .. " is coming soon!", Theme.Roles.info.bottom)
		end
	end
	local function opens(window: string)
		return function()
			Controller.toggle(window)
		end
	end

	-- Left menu
	view.Shop.setCallback(opens("Shop"))
	view.Inventory.button.setCallback(opens("Inventory"))
	view.Index.button.setCallback(opens("Index"))
	view.Rewards.button.setCallback(opens("Rewards"))
	view.Upgrades.button.setCallback(opens("Upgrades"))

	-- Travel
	view.Sell.setCallback(soon("The Sell shop"))
	view.Plaza.setCallback(function()
		Controller.closeAll()
		local ok, res = Remotes.Invoke(Remotes.FunctionNames.TeleportPlaza)
		if not ok then
			HudController.ShowToast(res and res.Error or "Could not travel to the plaza.", Theme.Roles.danger.bottom)
		end
	end)
	view.Home.setCallback(function()
		Controller.closeAll()
		local ok, res = Remotes.Invoke(Remotes.FunctionNames.TeleportHome)
		if not ok then
			HudController.ShowToast(res and res.Error or "Could not go home.", Theme.Roles.danger.bottom)
		end
	end)

	-- System
	view.Settings.Activated:Connect(opens("Settings"))
	view.Profile.Activated:Connect(soon("Your profile"))
	view.Calendar.Activated:Connect(soon("The daily streak calendar"))

	view.PlayButton.setCallback(function()
		Controller.closeAll()
		if OnClawClicked then
			OnClawClicked()
		end
	end)
end

return HudController

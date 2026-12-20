--!strict
-- HUD logic: fills the stat chips, plays toasts, wires PLAY CLAW and the menu launchers.
-- Layout lives in Views/HudView.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local Format = Shared.Format
local UI = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FwjelaaUI")
local Theme = require(UI:WaitForChild("FwjelaaUITheme"))
local Controller = require(UI:WaitForChild("FwjelaaUIController"))
local HudView = require(script.Parent.Parent:WaitForChild("Views"):WaitForChild("HudView"))

local HudController = {}

local View: HudView.Refs? = nil
local ToastToken = 0
local OnClawClicked: (() -> ())? = nil
local Launchers: { Frame } = {}

function HudController.SetOnClawClicked(cb: () -> ())
	OnClawClicked = cb
end

-- Claw mode hides the HUD (stats, play slab, launchers) so nothing covers the cabinet
function HudController.SetBottomVisible(visible: boolean)
	if View then
		View.BottomBar.Visible = visible
		View.TopStats.Visible = visible
	end
	for _, root in Launchers do
		root.Visible = visible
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

function HudController.UpdateState(data: { [string]: any }, incomePerSec: number?)
	local view = View
	if not view then
		return
	end
	view.Cash.Text = Format.Cash(tonumber(data.Cash) or 0)
	view.Income.Text = Format.CashPerSec(incomePerSec or 0)
	view.Bank.Text = Format.Cash(math.floor(tonumber(data.BankCash) or 0))
	view.Tokens.Text = Format.Number(tonumber(data.Tokens) or 0)
end

-- Launchers toggle kit windows registered by InventoryController ("Inventory") and IndexController ("Machines")
function HudController.AddLauncher(window: string, label: string, icon: string, theme: Theme.ThemeName, order: number)
	local hud =
		Controller.addHudButton({ window = window, label = label, icon = icon, theme = theme, layoutOrder = order })
	table.insert(Launchers, hud.root)
end

function HudController.Start()
	if View then
		return
	end
	Controller.start()
	local view = HudView.build()
	View = view
	view.PlayButton.setCallback(function()
		Controller.closeAll()
		if OnClawClicked then
			OnClawClicked()
		end
	end)
end

return HudController

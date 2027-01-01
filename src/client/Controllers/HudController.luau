--!strict
-- HUD logic: fills cash / tokens / income, plays toasts, wires the left menu, travel buttons and system buttons.
-- Layout lives in Views/HudView.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local TweenService = game:GetService("TweenService")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local Format = Shared.Format
local Remotes = Shared.Remotes
local UI = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FwjelaaUI")
local Theme = require(UI:WaitForChild("FwjelaaUITheme"))
local Controller = require(UI:WaitForChild("FwjelaaUIController"))
local HudView = require(script.Parent.Parent:WaitForChild("Views"):WaitForChild("HudView"))
local CashFlight = require(script.Parent:WaitForChild("Effects"):WaitForChild("CashFlight"))

local HudController = {}

local View: HudView.Refs? = nil
local LastCash: number? = nil
local cashHolds = 0
local queuedCash: number? = nil
local TOAST_LIMIT = 3
local TOAST_ROW_HEIGHT = 60
local TOAST_LIFETIME = 2.4
type ToastEntry = {
	label: TextLabel,
	tween: Tween?,
	textFade: Tween?,
	strokeFade: Tween?,
	iconFade: Tween?,
	iconStrokeFade: Tween?,
	backgroundFade: Tween?,
	active: boolean,
}
local toasts: { ToastEntry } = {}
local hudVisible = true

local function moveToast(entry: ToastEntry, y: number, bounce: boolean)
	if entry.tween then
		entry.tween:Cancel()
		entry.tween = nil
	end
	local position = UDim2.new(0.5, 0, 0, y)
	if Theme.isReducedMotion() then
		entry.label.Position = position
		return
	end
	local tween = TweenService:Create(
		entry.label,
		TweenInfo.new(
			if bounce then 0.34 else 0.24,
			if bounce then Enum.EasingStyle.Back else Enum.EasingStyle.Quad,
			if entry.active then Enum.EasingDirection.Out else Enum.EasingDirection.In
		),
		{ Position = position }
	)
	entry.tween = tween
	tween:Play()
end

local function fadeToast(entry: ToastEntry, hide: boolean)
	if entry.textFade then
		entry.textFade:Cancel()
	end
	if entry.strokeFade then
		entry.strokeFade:Cancel()
	end
	if entry.iconFade then
		entry.iconFade:Cancel()
	end
	if entry.iconStrokeFade then
		entry.iconStrokeFade:Cancel()
	end
	if entry.backgroundFade then
		entry.backgroundFade:Cancel()
	end
	local transparency = if hide then 1 else 0
	local stroke = entry.label:FindFirstChildOfClass("UIStroke")
	local icon = entry.label:FindFirstChild("NoticeIcon") :: TextLabel?
	local iconStroke = if icon then icon:FindFirstChildOfClass("UIStroke") else nil
	if Theme.isReducedMotion() then
		entry.label.TextTransparency = transparency
		entry.label.BackgroundTransparency = if hide then 1 else 0.22
		if stroke then
			stroke.Transparency = transparency
		end
		if icon then
			icon.TextTransparency = transparency
			icon.BackgroundTransparency = transparency
		end
		if iconStroke then
			iconStroke.Transparency = transparency
		end
		return
	end
	local info = TweenInfo.new(if hide then 0.24 else 0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	entry.textFade = TweenService:Create(entry.label, info, { TextTransparency = transparency })
	entry.textFade:Play()
	entry.backgroundFade = TweenService:Create(entry.label, info, { BackgroundTransparency = if hide then 1 else 0.22 })
	entry.backgroundFade:Play()
	if stroke then
		entry.strokeFade = TweenService:Create(stroke, info, { Transparency = transparency })
		entry.strokeFade:Play()
	end
	if icon then
		entry.iconFade = TweenService:Create(icon, info, {
			TextTransparency = transparency,
			BackgroundTransparency = transparency,
		})
		entry.iconFade:Play()
	end
	if iconStroke then
		entry.iconStrokeFade = TweenService:Create(iconStroke, info, { Transparency = transparency })
		entry.iconStrokeFade:Play()
	end
end

local function layoutToasts(incoming: ToastEntry?)
	for i, entry in toasts do
		local row = if hudVisible then TOAST_LIMIT - #toasts + i - 1 else i - 1
		local y = row * TOAST_ROW_HEIGHT
		if entry == incoming then
			entry.label.Position = UDim2.new(0.5, 0, 0, y + 18)
		end
		moveToast(entry, y, entry == incoming)
	end
end

local function removeToast(entry: ToastEntry)
	if not entry.active then
		return
	end
	entry.active = false
	local index = table.find(toasts, entry)
	if index then
		table.remove(toasts, index)
	end
	if Theme.isReducedMotion() then
		if entry.tween then
			entry.tween:Cancel()
		end
		entry.label:Destroy()
		layoutToasts(nil)
		return
	end
	fadeToast(entry, true)
	moveToast(entry, entry.label.Position.Y.Offset - 20, false)
	layoutToasts(nil)
	local tween = entry.tween
	if tween then
		tween.Completed:Once(function()
			entry.label:Destroy()
		end)
	end
end

-- Claw mode hides the whole HUD so nothing covers the cabinet
function HudController.SetBottomVisible(visible: boolean)
	hudVisible = visible
	if View then
		for _, frame in View.Clusters do
			frame.Visible = visible
		end
	end
	layoutToasts(nil)
end

function HudController.SetInteractive(enabled: boolean)
	if View then
		for _, frame in View.Clusters do
			frame.Interactable = enabled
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
	if #toasts >= TOAST_LIMIT then
		removeToast(toasts[1])
	end
	local label = view.ToastTemplate:Clone()
	label.Name = "Notification"
	label.Text = text
	label.TextColor3 = if color then color:Lerp(Theme.Palette.white, 0.65) else Theme.Palette.white
	label.TextTransparency = 1
	label.BackgroundTransparency = 1
	local icon = label:FindFirstChild("NoticeIcon") :: TextLabel?
	if icon then
		icon.BackgroundTransparency = 1
		icon.TextTransparency = 1
		local iconStroke = icon:FindFirstChildOfClass("UIStroke")
		if iconStroke then
			iconStroke.Transparency = 1
		end
	end
	local stroke = label:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Transparency = 1
	end
	label.Visible = true
	label.Parent = view.Toast
	local entry: ToastEntry = { label = label, tween = nil, textFade = nil, strokeFade = nil, active = true }
	table.insert(toasts, entry)
	layoutToasts(entry)
	fadeToast(entry, false)
	task.delay(TOAST_LIFETIME, function()
		removeToast(entry)
	end)
end

-- Cash "pops" when it goes up
local function popCash(view: HudView.Refs, duration: number?)
	if Theme.isReducedMotion() then
		return
	end
	view.CashPop.Scale = 1.12
	TweenService:Create(view.CashPop, TweenInfo.new(duration or 0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Scale = 1,
	}):Play()
end

function HudController.HoldCashUpdates()
	cashHolds += 1
end

local function flushCash(skipPop: boolean)
	cashHolds -= 1
	if cashHolds > 0 then return end
	local view = View
	local cash = queuedCash
	queuedCash = nil
	if view and cash then
		if not skipPop and LastCash and cash > LastCash then popCash(view) end
		LastCash = cash
		view.Cash.Text = Format.Cash(cash)
	end
end

function HudController.ReleaseCashUpdates(source: (Vector2 | BasePart)?)
	local view = View
	local released = false
	if source and view and hudVisible and view.Gui.Enabled and not Theme.isReducedMotion() then
		local row = view.Cash.Parent
		local target = if row then row:FindFirstChild("Icon_cash") else nil
		if target and target:IsA("GuiObject") and target.AbsoluteSize.X > 0 then
			CashFlight.play(view.Gui, target, source, function()
				if not released then
					released = true
					flushCash(true)
				end
				popCash(view, 0.14)
			end)
		end
	end
	-- A failed claim, hidden wallet or off-screen ATM has no flight to wait for.
	if not released then flushCash(false) end
end

function HudController.UpdateState(data: { [string]: any }, incomePerSec: number?)
	local view = View
	if not view then
		return
	end
	local cash = tonumber(data.Cash) or 0
	if cashHolds > 0 then
		queuedCash = cash
	else
		if LastCash and cash > LastCash then
			popCash(view)
		end
		LastCash = cash
		view.Cash.Text = Format.Cash(cash)
	end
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
	ProximityPromptService.PromptTriggered:Connect(function(prompt, player)
		if player ~= Players.LocalPlayer or prompt.Name ~= "MarketPrompt" then return end
		local menu = prompt:GetAttribute("Menu")
		if menu == "Shop" or menu == "Figures" or menu == "Upgrades" then
			Controller.open(menu)
		end
	end)
	local function travel(destination: string?)
		Controller.closeAll()
		local ok, res = Remotes.Invoke(Remotes.FunctionNames.TeleportPlaza, destination)
		if not ok then
			HudController.ShowToast(res and res.Error or "Could not travel to the plaza.", Theme.Roles.danger.bottom)
			return
		end
		-- Turn once on arrival so the counter prompt is in view even if the
		-- player was looking back down the street. Keep their zoom level.
		local camera = workspace.CurrentCamera
		if camera and camera.CameraType == Enum.CameraType.Custom and typeof(res.Arrival) == "CFrame" then
			local distance = (camera.CFrame.Position - camera.Focus.Position).Magnitude
			local focus = res.Arrival * CFrame.new(0, 1.5, 0)
			camera.CameraType = Enum.CameraType.Scriptable
			camera.Focus = focus
			camera.CFrame = focus * CFrame.Angles(math.rad(-16), 0, 0) * CFrame.new(0, 0, distance)
			camera.CameraType = Enum.CameraType.Custom
		end
	end
	view.Sell.setCallback(function() travel("Seller") end)
	view.Plaza.setCallback(function() travel(nil) end)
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
end

return HudController

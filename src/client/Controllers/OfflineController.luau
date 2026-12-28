--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local UI = ReplicatedStorage.Shared:WaitForChild("FwjelaaUI")
local C = require(UI:WaitForChild("FwjelaaUIComponents"))
local Theme = require(UI:WaitForChild("FwjelaaUITheme"))
local Icons = require(UI:WaitForChild("FwjelaaUIIcons"))
local HudController = require(script.Parent:WaitForChild("HudController"))
local Offline = {}
local panel: Frame? = nil
local amountLabel: TextLabel? = nil
local shown = false
local busy = false
local toast: ((string, Color3?) -> ())? = nil

function Offline.Start(onToast: (string, Color3?) -> ())
	toast = onToast
	local gui = Instance.new("ScreenGui")
	gui.Name = "OfflineEarnings"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 110
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local root = Instance.new("Frame")
	root.Name = "OfflinePanel"
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.46)
	root.Size = UDim2.fromOffset(440, 228)
	root.BackgroundColor3 = Theme.Palette.dusk
	root.Visible = false
	root.Parent = gui
	C.corner(root, UDim.new(0, 18))
	C.outline(root, 4, Color3.fromRGB(255, 203, 72))
	C.addHalftone(root, Color3.fromRGB(255, 203, 72), UDim.new(0, 18), 0.91, 1)
	local scale = Instance.new("UIScale")
	scale.Parent = root
	local function resize()
		local camera = workspace.CurrentCamera
		if camera then scale.Scale = math.min(1, math.max(0.48, (camera.ViewportSize.X - 24) / 440), math.max(0.48, (camera.ViewportSize.Y - 24) / 228)) end
	end
	resize()
	local camera = workspace.CurrentCamera
	if camera then camera:GetPropertyChangedSignal("ViewportSize"):Connect(resize) end
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		local nextCamera = workspace.CurrentCamera
		if nextCamera then nextCamera:GetPropertyChangedSignal("ViewportSize"):Connect(resize) end
		resize()
	end)
	C.Text("title", "WELCOME BACK!", { size = UDim2.new(1, -24, 0, 36), position = UDim2.fromOffset(12, 10), scaled = true, zIndex = 3, parent = root })
	amountLabel = C.Text("title", "", { size = UDim2.new(1, -24, 0, 36), position = UDim2.fromOffset(12, 54), color = Theme.Roles.go.top, scaled = true, zIndex = 3, parent = root })
	C.Text("small", ("Earn up to %d hours offline"):format(Shared.GameConfig.OfflineMaxSeconds / 3600), { size = UDim2.new(1, -24, 0, 24), position = UDim2.fromOffset(12, 92), scaled = true, zIndex = 3, parent = root })
	local function resolve(choice: string)
		if busy then return end
		busy = true
		HudController.HoldCashUpdates()
		local ok, result = Shared.Remotes.Invoke(Shared.Remotes.FunctionNames.ResolveOfflineEarnings, choice)
		if ok then
			local start = root.AbsolutePosition + root.AbsoluteSize / 2
			root.Visible = false
			HudController.ReleaseCashUpdates(start)
			if choice == "double" and toast then toast("Offline earnings doubled!", Theme.Roles.go.top) end
		else
			HudController.ReleaseCashUpdates()
			if toast then toast(if result and result.Error then tostring(result.Error) else "Could not save your choice. Try again.", Theme.Roles.danger.top) end
		end
		busy = false
	end
	C.NeonButton({ text = "COLLECT", textStyle = "small", size = UDim2.fromOffset(160, 48), position = UDim2.fromOffset(22, 137), depth = 2, zIndex = 3, parent = root, onActivated = function() resolve("collect") end }, Color3.fromRGB(81, 208, 255), 2)
	C.NeonButton({ text = "DOUBLE  " .. tostring(Shared.GameConfig.OfflineDoubleTokenCost) .. "  R$", textStyle = "small", icon = "token", size = UDim2.fromOffset(210, 48), position = UDim2.fromOffset(207, 137), depth = 2, zIndex = 3, parent = root, onActivated = function() resolve("double") end }, Color3.fromRGB(86, 255, 170), 2)
	local robux = Icons.make("robux", UDim2.fromOffset(18, 18))
	robux.Position = UDim2.fromOffset(258, 199)
	robux.ZIndex = 3
	robux.Parent = root
	C.Text("caption", "Robux option coming later", { size = UDim2.fromOffset(150, 20), position = UDim2.fromOffset(278, 198), scaled = true, zIndex = 3, parent = root })
	panel = root
end

function Offline.UpdateState(data: any)
	local pending = data.PendingOffline
	if panel and amountLabel and type(pending) == "table" and type(pending.Amount) == "number" and pending.Amount > 0 and not shown then
		shown = true
		amountLabel.Text = "YOU EARNED " .. Shared.Format.Cash(pending.Amount)
		panel.Visible = true
	end
end

return Offline

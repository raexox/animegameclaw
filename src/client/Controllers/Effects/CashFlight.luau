--!strict
-- Offline rewards start at a UI point. ATM rewards start at the display used by the player.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UI = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FwjelaaUI")
local Icons = require(UI:WaitForChild("FwjelaaUIIcons"))

local CashFlight = {}
local BENDS = { -0.36, 0.22, 0, 0.38 }
local SPACING = 0.16

local function project(screen: BasePart): Vector2?
	local camera = workspace.CurrentCamera
	if not camera or not screen:IsDescendantOf(workspace) then return nil end
	-- WorldToScreenPoint uses the same inset as the HUD's CoreUISafeInsets.
	local point, visible = camera:WorldToScreenPoint(screen.Position)
	if not visible or point.Z <= 0 then return nil end
	return Vector2.new(point.X, point.Y)
end

function CashFlight.play(gui: ScreenGui, target: GuiObject, source: Vector2 | BasePart, onArrival: () -> ())
	local start = if typeof(source) == "Vector2" then source else project(source)
	if not start then return end

	-- Use one duration for the burst so camera movement can't bunch up the impacts.
	local duration = 0.25
	if typeof(source) ~= "Vector2" then
		local distance = (target.AbsolutePosition + target.AbsoluteSize / 2 - start).Magnitude
		duration = math.clamp(0.5 * distance / math.max(gui.AbsoluteSize.Magnitude, 1), 0.18, 0.32)
	end

	local flying: { { icon: GuiObject, origin: Vector2, bend: number, launched: number } } = {}
	local elapsed, nextLaunch, index = 0, 0, 1
	while index <= #BENDS or #flying > 0 do
		if index <= #BENDS and elapsed >= nextLaunch then
			-- Track the screen until each icon leaves it, then let that icon fly independently.
			local origin = if typeof(source) == "Vector2"
				then source + Vector2.new((index - 2.5) * 14, 0)
				else project(source)
			if origin then
				local icon = Icons.make("cash", UDim2.fromOffset(74, 74))
				icon.AnchorPoint = Vector2.new(0.5, 0.5)
				icon.ZIndex = 10
				icon.Parent = gui
				table.insert(flying, { icon = icon, origin = origin, bend = BENDS[index], launched = elapsed })
			end
			index += 1
			nextLaunch = elapsed + SPACING
		end

		local destination = target.AbsolutePosition + target.AbsoluteSize / 2
		for i = #flying, 1, -1 do
			local flight = flying[i]
			local t = math.min((elapsed - flight.launched) / duration, 1) ^ 2
			if t >= 1 then
				flight.icon:Destroy()
				table.remove(flying, i)
				onArrival()
			else
				local delta = destination - flight.origin
				local bend = Vector2.new(-delta.Y, delta.X) * flight.bend
				local position = flight.origin + delta * t + bend * (2 * t * (1 - t))
				local size = 74 - 28 * t
				flight.icon.Position = UDim2.fromOffset(position.X, position.Y)
				flight.icon.Size = UDim2.fromOffset(size, size)
			end
		end
		elapsed += RunService.PreRender:Wait()
	end
end

return CashFlight

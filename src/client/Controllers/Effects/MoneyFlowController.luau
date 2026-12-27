--!strict
-- The same one-second pulse travels from a display's illuminated border through
-- the floor wiring, down the shared riser, and into the base of the ATM.
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local MoneyFlowController = {}
local SPEED = 42 -- studs per second
local LENGTH = 6
local TIP = 1.25
local GREEN = Color3.fromRGB(0, 238, 86)
local MINT = Color3.fromRGB(88, 255, 165)
local RANGE = 135

type Light = { center: Vector3, size: Vector3 }
type Cable = {
	point: Vector3,
	next: Cable?,
	distance: number,
	firstArrival: number,
	frame: CFrame,
	length: number,
	width: number,
	height: number,
}

type FloorRoute = { center: Vector3, lines: { Cable } }

local firstSeen: { [Instance]: number } = setmetatable({}, { __mode = "k" })

-- Build outwards from the ATM. Distance is measured back from the destination
-- so all incoming pulses meet at the same instant, even on unequal branches.
local function addCable(lines: { Cable }, downstream: Cable?, point: Vector3, width: number, height: number): Cable
	local delta = if downstream then point - downstream.point else Vector3.zero
	local length = delta.Magnitude
	if downstream and length < 0.02 then
		return downstream
	end
	local up = if math.abs(delta.Y) > length * 0.99 then Vector3.xAxis else Vector3.yAxis
	local line: Cable = {
		point = point,
		next = downstream,
		distance = if downstream then downstream.distance + length else 0,
		firstArrival = math.huge,
		frame = if downstream then CFrame.lookAt(downstream.point, point, up) else CFrame.new(point),
		length = length,
		width = width,
		height = height,
	}
	if downstream then
		table.insert(lines, line)
	end
	return line
end

local function activate(source: Cable, started: number)
	local arrival = math.ceil(started + source.distance / SPEED)
	local line: Cable? = source
	while line and line.firstArrival > arrival do
		line.firstArrival = arrival
		line = line.next
	end
end

-- Plot-local X crosses the walkway, Z follows the long center strip.
local function bounds(origin: CFrame, part: BasePart): Light
	local cf = origin:ToObjectSpace(part.CFrame)
	local size = part.Size
	return {
		center = cf.Position,
		size = cf.XVector:Abs() * size.X + cf.YVector:Abs() * size.Y + cf.ZVector:Abs() * size.Z,
	}
end

local function buildRoutes(plot: Model, now: number): { FloorRoute }
	local levels: { FloorRoute } = {}
	local origin = plot:GetAttribute("Origin")
	local showroom = plot:FindFirstChild("Showroom")
	local atm = plot:FindFirstChild("atm_screenbutton", true)
	if not showroom or typeof(origin) ~= "CFrame" or not atm or not atm:IsA("BasePart") then
		return levels
	end
	local floors: { [number]: Instance } = { plot }
	local cases: { [number]: { [number]: Instance } } = {}
	local highest = 0
	for _, child in showroom:GetChildren() do
		local number = tonumber(child.Name:match("^Floor_(%d+)$"))
		if number then
			floors[number] = child
		elseif child.Name == "Case" and child:GetAttribute("IsUnopenedBox") == false then
			local floor, index = child:GetAttribute("FloorNumber"), child:GetAttribute("CaseIndex")
			if floor and index then
				cases[floor] = cases[floor] or {}
				cases[floor][index] = child
				highest = math.max(highest, floor)
				firstSeen[child] = firstSeen[child] or now
			end
		end
	end

	local riser: Cable? = nil
	for floor = 1, highest do
		local root = floors[floor]
		if not root then
			break
		end
		local main: Light? = nil
		local pipe: Light? = nil
		local branches: { Light } = {}
		local borders: { Light } = {}
		local pads: { [number]: Light } = {}
		for _, part in root:GetDescendants() do
			if not part:IsA("BasePart") or (floor == 1 and part:IsDescendantOf(showroom)) then
				continue
			end
			if part.Name == "display_case" and part:GetAttribute("CaseIndex") then
				pads[part:GetAttribute("CaseIndex")] = bounds(origin, part)
			elseif part.Name == "pathlight_money" then
				local light = bounds(origin, part)
				local size = light.size
				if size.Y > math.max(size.X, size.Z) then
					pipe = light
				elseif size.X > 2 and size.Z > 2 then
					table.insert(borders, light)
				elseif size.X > 2 then
					table.insert(branches, light)
				elseif size.Z > 2 then
					main = light
				end
			end
		end
		-- A single unlocked row feeds straight into the riser without a center strip.
		if not main and pipe and #branches == 1 then
			local branch = branches[1]
			main = {
				center = Vector3.new(pipe.center.X, branch.center.Y, branch.center.Z),
				size = Vector3.new(branch.size.Z, branch.size.Y, branch.size.Z),
			}
		end
		if not main or #branches == 0 then
			break
		end
		table.sort(branches, function(a, b)
			return a.center.Z < b.center.Z
		end)
		local x = main.center.X
		local y = main.center.Y + main.size.Y / 2 + 0.02
		local function world(px: number, py: number, pz: number): Vector3
			return origin:PointToWorldSpace(Vector3.new(px, py, pz))
		end
		local lines: { Cable } = {}
		local width = main.size.X + 0.035
		if floor == 1 then
			local atmZ = origin:PointToObjectSpace(atm.Position).Z
			local finish = addCable(lines, nil, world(x, y, atmZ), width, 0.07)
			riser = addCable(lines, finish, world(x, y, branches[1].center.Z), width, 0.07)
		elseif pipe and riser then
			local diameter = math.min(pipe.size.X, pipe.size.Z) * 0.68
			-- The vertical tube is visible from the floor below.
			riser = addCable(levels[floor - 1].lines, riser, world(pipe.center.X, y, pipe.center.Z), diameter, diameter)
		else
			break
		end
		levels[floor] = { center = world(x, y, main.center.Z), lines = lines }
		local junction = riser :: Cable
		local taps: { Cable } = {}
		for i, branch in branches do
			junction = addCable(lines, junction, world(x, y, branch.center.Z), width, 0.07)
			taps[i] = junction
		end
		for index, case in cases[floor] or {} do
			local pad = pads[index]
			if not pad then
				continue
			end
			local border: Light? = nil
			for _, light in borders do
				if (light.center - pad.center).Magnitude < 1 then
					border = light
					break
				end
			end
			if not border then
				continue
			end
			local nearest = 1
			for i, branch in branches do
				if math.abs(branch.center.Z - pad.center.Z) < math.abs(branches[nearest].center.Z - pad.center.Z) then
					nearest = i
				end
			end
			local branch = branches[nearest]
			local z = branch.center.Z
			local side = math.sign(pad.center.X - x)
			local top = border.center.Y + border.size.Y / 2 + 0.015
			-- Follow the exposed edges of the neon slab under the display, not
			-- the solid pad on top of it. Both halves meet at the feeder.
			local function edge(axis: Vector3, sign: number): (number, number)
				local outer = (border.center + border.size * (sign / 2)):Dot(axis)
				local inner = (pad.center + pad.size * (sign / 2)):Dot(axis)
				return (outer + inner) / 2, math.abs(outer - inner) + 0.025
			end
			local front, frontWidth = edge(Vector3.xAxis, -side)
			local back, backWidth = edge(Vector3.xAxis, side)
			local feeder = addCable(lines, taps[nearest], world(front, y, z), branch.size.Z + 0.035, 0.07)
			local tap = addCable(lines, feeder, world(front, top, z), width, width)
			for _, sign in { -1, 1 } do
				local endZ, edgeWidth = edge(Vector3.zAxis, sign)
				local a = addCable(lines, tap, world(front, top, endZ), frontWidth, 0.06)
				local b = addCable(lines, a, world(back, top, endZ), edgeWidth, 0.06)
				local source = addCable(lines, b, world(back, top, pad.center.Z), backWidth, 0.06)
				activate(source, firstSeen[case])
			end
		end
	end
	return levels
end

-- Clip each bright streak at the bends. Its tail stays on the previous
-- segment while its leading edge travels onto the next one.
local pool: { Part } = {}
local used = 0
local function draw(line: Cable, start: number, finish: number, color: Color3)
	local a, b = math.max(start, 0), math.min(finish, line.length)
	if b - a < 0.01 then
		return
	end
	used += 1
	local part = pool[used]
	if not part then
		part = Instance.new("Part")
		part.Name = "IncomePulse"
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.CastShadow = false
		part.Material = Enum.Material.Neon
		pool[used] = part
	end
	part.Color = color
	part.Size = Vector3.new(line.width, line.height, b - a + 0.025)
	part.CFrame = line.frame * CFrame.new(0, 0, -(a + b) / 2)
	if not part.Parent then
		part.Parent = Workspace
	end
end

function MoneyFlowController.Start()
	local plots = Workspace:WaitForChild("Plots")
	local routes: { [Model]: { FloorRoute } } = {}
	local dirty: { [Model]: boolean } = {}
	local watchers: { [Model]: { RBXScriptConnection } } = {}
	local function watch(plot: Instance)
		if not plot:IsA("Model") or watchers[plot] then
			return
		end
		dirty[plot] = true
		-- Keep the owning plot even when a deferred removal fires after detachment.
		local function changed(item: Instance)
			if
				item.Name == "Case"
				or item.Name == "pathlight_money"
				or item.Name == "atm_screenbutton"
				or item.Name == "display_case"
			then
				dirty[plot] = true
			end
		end
		watchers[plot] = {
			plot.DescendantAdded:Connect(changed),
			plot.DescendantRemoving:Connect(function(item)
				firstSeen[item] = nil
				changed(item)
			end),
		}
	end
	plots.ChildAdded:Connect(watch)
	plots.ChildRemoved:Connect(function(plot)
		if plot:IsA("Model") and watchers[plot] then
			for _, connection in watchers[plot] do
				connection:Disconnect()
			end
			watchers[plot], routes[plot], dirty[plot] = nil, nil, nil
		end
	end)
	for _, plot in plots:GetChildren() do
		watch(plot)
	end

	RunService.PreRender:Connect(function()
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		local now = Workspace:GetServerTimeNow()
		for plot in dirty do
			routes[plot] = buildRoutes(plot, now)
		end
		table.clear(dirty)
		local previous = used
		used = 0
		local eye = camera.CFrame.Position
		for _, levels in routes do
			-- Cull whole floors, so a visible path never cuts off halfway down a cable.
			for i, level in levels do
				local above = levels[i + 1]
				if
					eye.Y < level.center.Y
					or (above and eye.Y >= above.center.Y)
					or (level.center - eye).Magnitude > RANGE
				then
					continue
				end
				for _, line in level.lines do
					if line.firstArrival == math.huge then
						continue
					end
					local near = line.distance - line.length
					local arrival = math.max(line.firstArrival, math.ceil(now + (near - LENGTH) / SPEED))
					local head = (arrival - now) * SPEED - near
					while head < line.length do
						draw(line, head, head + TIP, MINT)
						draw(line, head + TIP, head + LENGTH, GREEN)
						head += SPEED
					end
				end
			end
		end
		for i = used + 1, previous do
			pool[i].Parent = nil
		end
	end)
end

return MoneyFlowController

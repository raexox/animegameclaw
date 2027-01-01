--!strict
-- Centerline shared by the physical conveyor and its animated markings.
local Circuit = {}
local radius = 32
local halfStraight = 64
local quarter = math.pi / 2
local pivots = {}
for i = 0, 3 do
	pivots[i + 1] = CFrame.new(0, 0, -96) * CFrame.Angles(0, -i * quarter, 0)
end

Circuit.Radius = radius
Circuit.Straight = 2 * halfStraight
Circuit.Arc = radius * quarter
Circuit.Side = Circuit.Straight + Circuit.Arc
Circuit.Length = 4 * Circuit.Side

-- Distance starts at the east end of the south straight, heading west.
-- Both the position and heading meet at each straight/arc boundary.
function Circuit.frame(distance: number): CFrame
	local side = math.floor(distance / Circuit.Side) % 4
	local s = distance % Circuit.Side
	local angle = math.max(0, s - Circuit.Straight) / radius
	local x = halfStraight - math.min(s, Circuit.Straight) - radius * math.sin(angle)
	local z = halfStraight + radius * math.cos(angle)
	return pivots[side + 1] * CFrame.new(x, 0, z) * CFrame.Angles(0, quarter - angle, 0)
end

return Circuit

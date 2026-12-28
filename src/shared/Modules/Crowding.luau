--!strict
-- Both the aim indicator and the server use this same corner test.
local Crowding = {}

function Crowding.Penalty(target: BasePart, others: { BasePart }, cabinet: CFrame, x: number, z: number, distance: number): number
	local center = cabinet:PointToObjectSpace(target:GetPivot().Position)
	local right3 = cabinet:VectorToObjectSpace(target.CFrame.RightVector)
	local front3 = cabinet:VectorToObjectSpace(target.CFrame.LookVector)
	local right = Vector2.new(right3.X, right3.Z)
	local front = Vector2.new(front3.X, front3.Z)
	if right.Magnitude < 0.01 or front.Magnitude < 0.01 then return 2 end
	right, front = right.Unit, front.Unit
	local neighbors = {}
	for _, other in others do
		if other ~= target then
			local pos = cabinet:PointToObjectSpace(other:GetPivot().Position)
			local delta = Vector2.new(pos.X - center.X, pos.Z - center.Z)
			if delta.Magnitude <= distance then table.insert(neighbors, delta) end
		end
	end
	if #neighbors == 0 then return 0 end
	local aim = Vector2.new(x - center.X, z - center.Z)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local corner = (right * sx + front * sz) * 0.68
			if (aim - corner).Magnitude <= 0.26 then
				local open = true
				for _, delta in neighbors do
					if delta:Dot(corner) > 0 then open = false break end
				end
				if open then return 1 end
			end
		end
	end
	return 2
end

return Crowding

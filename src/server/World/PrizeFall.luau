--!strict
-- Simulate in cabinet space. The client plays these samples from the same
-- release point, so the server never has to pull a moving prize to a free slot.
local PrizeFall = {}
local DT = 1 / 60
local GRAVITY = 86
local EDGE_SPEED = 3.6

export type Path = {
	Points: { Vector3 },
	Step: number,
	Impact: number,
}

function PrizeFall.simulate(
	start: Vector3,
	velocity: Vector3,
	bed: number,
	height: number,
	width: number,
	others: { Vector3 },
	halfX: number,
	halfZ: number,
	rim: number,
	chute: Vector3,
	pivotAboveBase: number
): Path
	local points = { start }
	local x, y, z = start.X, start.Y, start.Z
	local vx, vy, vz = velocity.X, velocity.Y, velocity.Z
	local impact = 0
	-- All prizes in a cabinet have the same dimensions and pivot offset.
	-- Resolve side hits separately so a falling prize cannot climb a wall.
	for step = 1, 90 do
		local nx = math.clamp(x + vx * DT, -halfX, halfX)
		local nz = math.clamp(z + vz * DT, -halfZ, halfZ)
		-- A slipping crate is upright when settled. Treat the chute as a solid
		-- raised box and use the crate's half width when checking its footprint.
		local clearance = rim + width * 0.5 + 0.04
		local overlaps = math.abs(nx - chute.X) < clearance and math.abs(nz - chute.Z) < clearance
		local rimFloor = chute.Y + pivotAboveBase
		if overlaps and y < rimFloor - 0.001 then
			local wasOutsideX = math.abs(x - chute.X) >= clearance
			local wasOutsideZ = math.abs(z - chute.Z) >= clearance
			if wasOutsideX then nx, vx = x, 0 end
			if wasOutsideZ then nz, vz = z, 0 end
		end
		for _, p in others do
			if math.abs(y - p.Y) < height - 0.001 then
				if math.abs(nx - p.X) < width and math.abs(z - p.Z) < width then
					nx, vx = x, -vx * 0.18
				end
				if math.abs(nz - p.Z) < width and math.abs(nx - p.X) < width then
					nz, vz = z, -vz * 0.18
				end
			end
		end
		x, z = nx, nz
		local floor = bed
		local support: Vector3? = nil
		if math.abs(x - chute.X) < clearance and math.abs(z - chute.Z) < clearance and y >= rimFloor - 0.001 then
			floor = rimFloor
		end
		for _, p in others do
			local top = p.Y + height
			if top > floor and top <= y + 0.001 and math.abs(x - p.X) < width and math.abs(z - p.Z) < width then
				floor, support = top, p
			end
		end
		y += vy * DT - 0.5 * GRAVITY * DT * DT
		vy -= GRAVITY * DT
		local settled = false
		if y <= floor then
			y = floor
			if impact == 0 then
				impact = step + 1
			end
			vy = if vy < -6 then -vy * 0.16 else 0
			local incomingX, incomingZ = vx, vz
			vx *= 0.55
			vz *= 0.55
			-- A glancing hit slides off the lip. A supported center stays
			-- on top, including when two neighbouring lids bridge the gap.
			if support and vy == 0 then
				local dx, dz = x - support.X, z - support.Z
				local edge = math.max(math.abs(dx), math.abs(dz))
				if edge > width * 0.55 then
					local sx = if math.abs(dx) >= math.abs(dz) then math.sign(dx) else 0
					local sz = if sx == 0 then math.sign(dz) else 0
					local nextX, nextZ = x + sx * EDGE_SPEED * DT, z + sz * EDGE_SPEED * DT
					local free = math.abs(nextX) < halfX and math.abs(nextZ) < halfZ
					if math.abs(nextX - chute.X) < clearance and math.abs(nextZ - chute.Z) < clearance then
						free = false
					end
					for _, p in others do
						if p ~= support and p.Y >= support.Y
							and math.abs(nextX - p.X) < width and math.abs(nextZ - p.Z) < width then
							free = false
							break
						end
					end
					if free then
						local outward = math.max(0, sx * incomingX + sz * incomingZ)
						local speed = math.min(EDGE_SPEED, outward + GRAVITY * 0.5 * DT)
						vx, vz = sx * speed, sz * speed
					else
						vx, vz = 0, 0
					end
				end
			end
			settled = vy == 0 and vx * vx + vz * vz < 0.01
		end
		table.insert(points, Vector3.new(x, y, z))
		if settled then
			break
		end
	end
	return { Points = points, Step = DT, Impact = math.max(impact, 1) }
end

return PrizeFall

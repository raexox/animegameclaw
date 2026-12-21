-- Paste into Studio's command bar (Edit mode). Errors if the pad/floor or roster maths breaks.
local M = game.ReplicatedStorage.Shared.Modules
local G, C = require(M.GameConfig), require(M.MachineConfig)

for _, case in { { 0, 12, 1, 0 }, { 1, 13, 2, 1 }, { 12, 24, 2, 12 }, { 13, 25, 3, 12 }, { 108, 120, 10, 12 } } do
	local data = { Upgrades = { ExpandBase = case[1] } } :: any
	assert(G.GetPadCount(data) == case[2], "pads at ExpandBase " .. case[1])
	assert(G.GetFloorCount(data) == case[3], "floors at ExpandBase " .. case[1])
	assert(G.GetPadsOnFloor(data, 1) == 12, "floor 1 is always full")
	assert(G.GetPadsOnFloor(data, 2) == case[4], "floor 2 pads at ExpandBase " .. case[1])
end

assert(C.RosterProgression[1].SubRosterId == "OnePiece" and C.RosterProgression[2].SubRosterId == "DragonBall")
local last = 0
for level = 1, #C.RosterProgression do
	local nextRoster, cost = C.GetNextRosterUpgrade(level)
	assert((nextRoster ~= nil) == (level < #C.RosterProgression), "roster list end")
	if nextRoster then
		assert(cost > last, "each roster costs more than the last")
		last = cost
	end
end
print("progression OK")

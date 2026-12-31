--!strict
local MarketplaceService = game:GetService("MarketplaceService")
local GameConfig = require(game:GetService("ReplicatedStorage").Shared.Modules.GameConfig)

local PassAccess = {}

-- A trial may provide online access. Only an owned pass counts for offline income.
function PassAccess.Check(player: Player, id: number): (boolean?, boolean?)
	if id <= 0 then return false, false end
	local ok, info = pcall(function()
		return MarketplaceService:GetPassOwnershipAsync(player, id)
	end)
	if not ok then
		warn("[Shop] Could not check pass", id, info)
		return nil, nil
	end
	return info.Active == true, info.Owned == true
end

function PassAccess.OwnsDoubleCash(player: Player): boolean
	local _, owned = PassAccess.Check(player, GameConfig.GamePasses.DoubleCash)
	return owned == true
end

return PassAccess

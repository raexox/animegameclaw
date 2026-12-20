--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))

local function bootstrap()
	print(("[%s] Client started (v%s)"):format(Shared.Config.GameName, Shared.Config.Version))
end

bootstrap()

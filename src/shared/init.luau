--!strict

local Config = require(script:WaitForChild("Config"))
local Modules = script:WaitForChild("Modules")

local GameConfig = require(Modules:WaitForChild("GameConfig"))
local MachineConfig = require(Modules:WaitForChild("MachineConfig"))
local FigureConfig = require(Modules:WaitForChild("FigureConfig"))
local Remotes = require(Modules:WaitForChild("Remotes"))
local Format = require(Modules:WaitForChild("Format"))

local Shared = {
	Config = Config,
	GameConfig = GameConfig,
	MachineConfig = MachineConfig,
	FigureConfig = FigureConfig,
	Remotes = Remotes,
	Format = Format,
}

return Shared

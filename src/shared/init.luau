--!strict

local Config = require(script:WaitForChild("Config"))
local Modules = script:WaitForChild("Modules")

local GameConfig = require(Modules:WaitForChild("GameConfig"))
local MachineConfig = require(Modules:WaitForChild("MachineConfig"))
local FigureConfig = require(Modules:WaitForChild("FigureConfig"))
local CrateConfig = require(Modules:WaitForChild("CrateConfig"))
local Remotes = require(Modules:WaitForChild("Remotes"))
local Format = require(Modules:WaitForChild("Format"))
local ArtConfig = require(Modules:WaitForChild("ArtConfig"))
local BoxRevealConfig = require(Modules:WaitForChild("BoxRevealConfig"))
local Crowding = require(Modules:WaitForChild("Crowding"))

local Shared = {
	Config = Config,
	GameConfig = GameConfig,
	MachineConfig = MachineConfig,
	FigureConfig = FigureConfig,
	CrateConfig = CrateConfig,
	Remotes = Remotes,
	Format = Format,
	ArtConfig = ArtConfig,
	BoxRevealConfig = BoxRevealConfig,
	Crowding = Crowding,
}

return Shared

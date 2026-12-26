--!strict
-- Uploaded Blender art (art/blender/*.py -> art/export/*.glb -> Open Cloud Model assets).
-- The server loads each asset at startup (ArtKit) so the art never depends on what is saved in the Studio place.
-- Centres = each mesh's bounding-box centre in Blender coordinates (from art/export/<Name>.json); ArtKit uses
-- them to put every MeshPart's pivot back on the Blender origin.

export type ArtAsset = {
	Name: string,
	AssetId: number,
	Centres: { [string]: { number } },
}

local ArtConfig = {}

ArtConfig.Assets = {
	{
		Name = "CA_Machine",
		AssetId = 89667452219167,
		Centres = {
			Cab_Body = { 0.0, 0.0, 2.35 },
			Cab_Frame = { 0.0, 0.0, 8.025 },
			Cab_Marquee = { 0.0, 0.0, 13.425 },
			Cab_Details = { 0.0, -1.02, 8.7541 },
			Claw_Head = { 0.0, 0.2749, -0.4825 },
			Capsule_Top = { 0.0, 0.0, 0.3875 },
			Capsule_Bottom = { 0.0, 0.0, -0.3553 },
			Claw_Hub = { 0.0, 0.0, 0.281 },
			Claw_Prong = { 0.0, -0.3225, -0.7049 },
			Claw_Carriage = { 0.0, -0.0025, 0.05 },
			Claw_Bridge = { 0.0, 0.0, 0.2 },
		},
	},
	{
		Name = "CA_OnePieceMachine",
		AssetId = 128232574075537,
		Centres = {
			Op_CabBody = { 0.0, -0.7, 2.3 },
			Op_CabFrame = { 0.0, -0.5504, 10.3891 },
			Op_CabIron = { 0.0, -0.5706, 8.27 },
			Op_ChuteBox = { -3.8, -2.5, 4.75 },
			Op_Joystick = { 0.0, 0.0, 0.6001 }, -- relative to socket pivot (-3.3, -5.25, 4.05)
			Op_DropButton = { 0.0, 0.0, 0.0305 }, -- relative to bezel pivot (0.45, -5.25, 4.05)
		},
	},
	{
		Name = "CA_OnePieceCrate",
		AssetId = 75067281140644,
		Centres = {
			Op_Crate = { 0.0, -0.0249, -0.0724 },
		},
	},
	-- Dedicated Blender tier crates (art/blender/tier_crates.py -> art/export/CA_OnePieceCrate_<Tier>.glb).
	-- Paste the uploaded AssetId here after importing; until then ArtKit falls back to runtime tinting Op_Crate.
	{
		Name = "CA_OnePieceCrate_Gold",
		AssetId = 73552521543715,
		Centres = {
			Op_Crate_Gold = { 0.0, -0.0249, -0.0724 },
		},
	},
	{
		Name = "CA_OnePieceCrate_Diamond",
		AssetId = 80926246467074,
		Centres = {
			Op_Crate_Diamond = { 0.0, -0.0249, -0.0724 },
		},
	},
	{
		Name = "CA_OnePieceCrate_Cosmic",
		AssetId = 111809820825826,
		Centres = {
			Op_Crate_Cosmic = { 0.0, -0.0249, -0.0724 },
		},
	},
	{
		Name = "CA_PirateDisplay",
		AssetId = 98991359564897,
		Centres = {
			PirateDisplayBody = { 0.0, 0.0, 5.26875 },
			PirateDisplayTrim = { 0.0, 0.0, 5.25 },
			PirateDisplayGlass = { 0.0, -0.087, 4.76 },
			PirateDisplayLamp = { 0.0, 0.0, 8.735 },
		},
	},
	{
		Name = "CA_Plaza",
		AssetId = 135141421269648,
		Centres = {
			Pz_Bench = { 0.0, 0.1253, 1.7486 },
			Pz_Cloud = { 0.2394, -0.3281, -0.0372 },
			Pz_FlowerBed = { 0.0, 0.0, 0.975 },
			Pz_Foam = { 0.0, 0.0, -19.3 },
			Pz_Gantry = { 0.0, 0.0, 24.25 },
			Pz_Gashapon = { 0.0, -0.175, 3.375 },
			Pz_Gate = { 0.0, 0.0, 13.6372 },
			Pz_Hedge = { -0.0012, 0.0956, 1.7059 },
			Pz_IslandCliff = { -0.3515, -0.1484, -12.8684 },
			Pz_IslandTop = { 0.0, 0.0, -1.6 },
			Pz_Lantern = { 0.0, -1.075, 4.975 },
			Pz_Leaderboard = { 0.0, 0.0, 10.6951 },
			Pz_Sakura = { 0.5121, 0.5995, 7.5912 },
			Pz_SakuraB = { 0.3783, 0.4792, 6.3696 },
			Pz_Vending = { 0.0, -0.1923, 4.0 },
			Pz_Walkway = { 0.0, 0.0, 0.36 },
		},
	},
	{
		Name = "CA_Plot",
		AssetId = 83711350758185,
		Centres = {
			Plot_Lot = { 0.0, 0.0, 0.41 },
			Plot_LotTrim = { 0.0, -0.15, 1.25 },
			Show_Floor = { 0.0, 2.5, 7.2 },
			Show_Accent = { 0.0, 1.0664, 7.6 },
			Show_Roof = { 0.0, 2.5, 20.1 },
			Show_RoofTint = { 0.0, -6.9063, 22.2 },
			Atm_Body = { 0.0, -0.1541, 5.2 },
			Case_Base = { 0.0, 0.0, 1.5 },
			Case_Trim = { 0.0, 0.0, 6.475 },
			Case_Glass = { 0.0, 0.0, 6.1 },
			Case_Pad = { 0.0, 0.0, 0.3675 },
			Elev_Door = { 0.0, -0.1813, 4.5 },
			Ladder = { 0.0, 0.0, 8.0 },
		},
	},
	{
		Name = "CA_Figure",
		AssetId = 118822570138441,
		Centres = {
			Fig_Stand = { 0.0, 0.0, 0.1846 },
			Fig_Chibi = { 0.0, -0.0365, 2.225 },
			Fig_ChibiOutfit = { 0.0, 0.0, 1.78 },
			Fig_ChibiHair = { 0.0, 0.2009, 3.4493 },
		},
	},
} :: { ArtAsset }

export type RosterArt = {
	Cabinet: { string }, -- meshes with baked colour
	Iron: string, -- light-grey mesh tinted per tier
	IronColor: Color3, -- Normal tier; higher tiers use their own PrimaryColor
	ChuteBox: string, -- clear pane mesh around the prize chute
	Crate: string, -- the prize inside the claw machine
	CrateHeight: number, -- studs
	CrateRestY: number, -- crate pivot (claw hang point) above its base
	Case: string, -- showroom display case once one of this roster's figures is placed in it
	CaseIron: string, -- only the metal trim receives level and tier colours
	CaseIronColor: Color3?,
	CaseGlass: string,
	CaseLamp: string?,
	CaseFigureY: number, -- top of the case's pedestal, where the figure stands
	ExtraHeight: number?, -- extra vertical window/beam height above standard cabinet
	Joystick: string?, -- separate mesh pivoted at its socket base
	JoystickLocalPos: Vector3?, -- Roblox cabinet-local socket pivot
	DropButton: string?, -- separate mesh for animated press on drop
	DropButtonLocalPos: Vector3?, -- Roblox cabinet-local resting pivot
}

-- Machines with their own themed cabinet, prize crate and display case, by SubRosterId. Every other machine keeps the
-- tinted Cab_* cabinet and the capsules until its art lands.
ArtConfig.Rosters = {
	OnePiece = {
		Cabinet = { "Op_CabBody", "Op_CabFrame" },
		Iron = "Op_CabIron",
		IronColor = Color3.fromRGB(92, 130, 186),
		ChuteBox = "Op_ChuteBox",
		Crate = "Op_Crate",
		CrateHeight = 1.25,
		CrateRestY = 0.7,
		Case = "PirateDisplayBody",
		CaseIron = "PirateDisplayTrim",
		CaseIronColor = Color3.fromRGB(75, 94, 116),
		CaseGlass = "PirateDisplayGlass",
		CaseLamp = "PirateDisplayLamp",
		CaseFigureY = 1.94,
		ExtraHeight = 1.49, -- +20% taller window opening
		Joystick = "Op_Joystick",
		JoystickLocalPos = Vector3.new(3.3, 4.05, -5.25),
		DropButton = "Op_DropButton",
		DropButtonLocalPos = Vector3.new(-0.45, 4.05, -5.25),
	},
} :: { [string]: RosterArt }

function ArtConfig.GetRosterArt(subRosterId: string?): RosterArt?
	return if subRosterId then ArtConfig.Rosters[subRosterId] else nil
end

function ArtConfig.GetTierCrateName(baseCrateName: string, tierId: string?): string
	if tierId and tierId ~= "Normal" then
		return baseCrateName .. "_" .. tierId
	end
	return baseCrateName
end

-- Figures with finished Blender art (CA_Figure chibi kit). Every other figure keeps the placeholder until
-- its rig lands. Outfit uses the figure's AccentColor; Hair is set per figure.
ArtConfig.Figures = {
	db_kai_kid = { Hair = Color3.fromRGB(45, 36, 82) },
} :: { [string]: { Hair: Color3 } }

return ArtConfig

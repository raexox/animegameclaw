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

-- Figures with finished Blender art (CA_Figure chibi kit). Every other figure keeps the placeholder until
-- its rig lands. Outfit uses the figure's AccentColor; Hair is set per figure.
ArtConfig.Figures = {
	db_kai_kid = { Hair = Color3.fromRGB(45, 36, 82) },
} :: { [string]: { Hair: Color3 } }

return ArtConfig

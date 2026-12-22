--!strict
-- All box-tool, placement, reveal VFX animation, and sound settings live here so you can tweak them in one place.

export type SoundDef = {
	AssetId: string, -- paste a licensed "rbxassetid://<id>" string here ("" = silent/disabled)
	Volume: number,
	PlaybackSpeed: number,
}

local BoxRevealConfig = {
	-- Held box tool (deposited into Backpack / hotbar when you win a prize)
	Tool = {
		AutoEquipOnWin = false, -- true = immediately hold the box; false = put it in your hotbar/inventory
		ToolScale = 0.85, -- visual scale multiplier for the held box model
		ShowRarity = true,
		ShowRoster = true,
		ShowCost = true,
		BillboardOffsetY = 1.65, -- studs above the held box
		BillboardWidth = 3.8, -- studs
		BillboardHeight = 1.65, -- studs
		FallbackBoxSize = Vector3.new(1.5, 1.5, 1.5),
		GripOffset = CFrame.new(0, -0.68, 0.65), -- forward in front of the hand, sitting cleanly on top
	},

	-- Timing (seconds) for the display-slot unboxing sequence
	Timing = {
		OpenDelaySeconds = 2.5, -- wait time after placing the box before it starts shaking
		ShakeDuration = 1.5, -- shakey "trying to climb out" phase
		JumpDuration = 0.85, -- jump up, flip, spin open
		CaseRevealDuration = 0.9, -- tiny-to-full-size spinning ease-in of the display case
	},

	-- Shake motion (as if something is trying to climb out)
	Shake = {
		PositionIntensity = 0.22, -- studs jitter
		RotationIntensityDeg = 14, -- degrees wobble
		Frequency = 28, -- oscillations per second
		DustInterval = 0.16, -- seconds between small shake spark/dust puffs
		DustCount = 4,
	},

	-- Jump / flip / spin-open motion
	Jump = {
		Height = 4.2, -- apex height in studs above the display slot
		Flips = 2, -- full X-axis flips in the air
		Spins = 3, -- full Y-axis spins in the air
		OpenSpinBurstScale = 1.35, -- momentary scale pop right as the box bursts open
	},

	-- Display case spawn-in animation (tiny -> full size with spin ease-in)
	CaseReveal = {
		StartScale = 0.08, -- relative to normal case scale
		Spins = 2, -- full Y-axis rotations while growing
		EasingStyle = Enum.EasingStyle.Back,
		EasingDirection = Enum.EasingDirection.Out,
	},

	-- Sparkle / ring VFX
	Vfx = {
		UseRarityColor = true, -- tint sparkles & shockwave ring with the figure's rarity color
		DefaultColor = Color3.fromRGB(255, 224, 102),
		SparkleCount = 30,
		SparkleSize = 0.42,
		SparkleSpread = 4.8,
		SparkleDuration = 0.95,
		SecondaryBurstCount = 16,
		SecondaryBurstColor = Color3.fromRGB(255, 255, 255),
		RingStartDiameter = 1.2,
		RingEndDiameter = 7.4,
		RingDuration = 0.65,
	},

	-- Configurable Audio API sounds (paste your own verified Roblox "rbxassetid://<id>")
	Sounds = {
		Shake = { AssetId = "", Volume = 0.6, PlaybackSpeed = 1.0 } :: SoundDef,
		Jump = { AssetId = "", Volume = 0.75, PlaybackSpeed = 1.0 } :: SoundDef,
		OpenSparkle = { AssetId = "", Volume = 0.9, PlaybackSpeed = 1.0 } :: SoundDef,
		CaseSpawn = { AssetId = "", Volume = 0.8, PlaybackSpeed = 1.0 } :: SoundDef,
		RevealComplete = { AssetId = "", Volume = 0.85, PlaybackSpeed = 1.0 } :: SoundDef,
	},
}

return BoxRevealConfig

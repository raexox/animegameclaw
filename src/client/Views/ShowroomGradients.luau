--!strict
-- Edit the palette, angle in degrees and seconds per pass. The first color
-- repeats automatically at the end. Use angles near 0 for right or 180 for left.
export type Style = { Colors: ColorSequence, Angle: number, Seconds: number }

local function flow(palette: { string }, angle: number, seconds: number): Style
	local stops = {}
	for i, hex in palette do
		table.insert(stops, ColorSequenceKeypoint.new((i - 1) / #palette, Color3.fromHex(hex)))
	end
	table.insert(stops, ColorSequenceKeypoint.new(1, Color3.fromHex(palette[1])))
	return { Colors = ColorSequence.new(stops), Angle = angle, Seconds = seconds }
end

local function gradient(first: string, middle: string, last: string, angle: number, seconds: number): Style
	return flow({ first, middle, last }, angle, seconds)
end

local variants: { [string]: Style } = {
	Normal = gradient("#92B8D9", "#FFFFFF", "#C3E6FF", 8, 3.2),
	Gold = gradient("#FF912B", "#FFF6AC", "#FFC329", 15, 1.8),
	Diamond = gradient("#339DFF", "#E3FFFF", "#40F4FF", 145, 2.4),
	Tide = gradient("#1D72FF", "#57FFFF", "#418BFF", -25, 1.65),
	Curse = gradient("#4626D4", "#B497FF", "#5665FF", 195, 2.2),
	Cowling = gradient("#00DE91", "#D7FF98", "#1DFFF2", 30, 1.3),
	Menacing = flow({ "#792EFF", "#FF51BD", "#FFD1F8", "#A34BFF" }, -18, 2.75),
	Armored = flow({ "#516084", "#B8D4FF", "#FFFFFF", "#69F5FF", "#637BCD" }, 158, 3.1),
	Hollow = flow({ "#FFF4CF", "#FF663B", "#811B47", "#FF995E", "#FFFFFF" }, 215, 2.05),
	Super = flow({ "#FF8510", "#FFEC35", "#FFFFEA", "#61EEFF", "#FFEC35" }, -28, 1.5),
	Spark = flow({ "#FF174D", "#FF9626", "#FFF8BD", "#FB49FF", "#9825FF" }, 32, 1.25),
	Maou = flow({ "#7B39FF", "#FF57B9", "#FFE3FF", "#32FFE4", "#368AFF" }, 160, 2.55),
	Rikudou = flow({ "#FF6121", "#FFD43B", "#FFF9DE", "#BD6CFF", "#FF9F21" }, -34, 1.9),
	Conqueror = flow({ "#FF122D", "#FF6139", "#FFDEE3", "#FF2037", "#08020C", "#DC0343" }, 18, 1.65),
	Umbra = flow({ "#7031F8", "#170B42", "#A42AFF", "#F3ADFF", "#37FFFC", "#4620CA" }, 204, 2.35),
	Omnipotent = flow({ "#FF4E94", "#FFAD35", "#FFF974", "#3AFFBD", "#42DFFF", "#8870FF", "#FA70FF", "#FFFFFF" }, -12, 2.6),
}

-- Glints run left to right across each named row. Edit colors, timing and width here.
-- Width is the half-width of the bright band (between 0 and 0.5), and
-- Transparency ranges from 0 (bright) to 1 (invisible). Remove a row or layer to disable it.
local glints = {
	Variant = {
		{ Color = Color3.fromHex("#FFFFFF"), Seconds = 0.95, Delay = 0.65, Angle = 18, Width = 0.08, Transparency = 0.1 },
		{ Color = Color3.fromHex("#87EFFF"), Seconds = 1.3, Delay = 1.2, Angle = -16, Width = 0.06, Transparency = 0.22 },
	},
	Roster = {
		{ Color = Color3.fromHex("#FFE4A8"), Seconds = 1.2, Delay = 1.15, Angle = 15, Width = 0.07, Transparency = 0.22 },
		{ Color = Color3.fromHex("#FFFFFF"), Seconds = 1.0, Delay = 1.8, Angle = -14, Width = 0.05, Transparency = 0.18 },
	},
}

local rosters: { [string]: Style } = {
	["Pirates"] = gradient("#FF5650", "#FFDA79", "#FF8F38", -15, 2.35),
	["Star Sphere Saga"] = gradient("#FF792E", "#FFF780", "#FF4C2B", 150, 1.55),
	["Leaf Shinobi"] = gradient("#7AEB78", "#FFEE92", "#FF822A", 22, 2.65),
	["Mystic Guild"] = gradient("#FF60AF", "#F9CAFF", "#AD7FFF", 205, 1.75),
	["Old Gen Classics"] = gradient("#E38857", "#FFE9AC", "#FF8872", 16, 3.45),
	["Titan Trio"] = gradient("#438FFF", "#86FFF5", "#AD86FF", -30, 1.85),
	["Another World"] = gradient("#B177FF", "#FFABE0", "#6AF5EB", 175, 2.15),
	["Single Anime"] = gradient("#FFA348", "#FFF5CF", "#FF7070", 0, 2.7),
}

return { Variants = variants, Rosters = rosters, Glints = glints }

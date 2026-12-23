--!strict
--[[
	FwjelaaUITheme
	Design tokens for fwjelaa UI: palette, button roles, per-menu header themes,
	type scale, spacing, radii, strokes, sizes, motion and sound slots.

	Look: "Ink and Candy". Deep dusk-violet canvas, thick ink outlines, candy-coloured
	tactile slabs, soft diagonal candy bands, Fredoka One display type with ink strokes.

	Every other fwjelaa UI module reads from here. Change a value here, never inline.
	All sizes are DESIGN UNITS: pixels at a UIScale of 1. The controller scales them.

	License: fwjelaa. Free to use and modify in your games. Docs are CC BY 4.0.
]]

local GuiService = game:GetService("GuiService")

local Theme = {}

export type RoleName = "go" | "neutral" | "premium" | "danger" | "info" | "done" | "locked"
export type ThemeName = "shop" | "codes" | "rebirth" | "settings" | "daily" | "neutral"
export type TextStyleName = "display" | "title" | "button" | "number" | "small" | "body" | "caption"

-- A tactile surface: gradient face (top -> bottom), the darker "lip" under it,
-- and the text colour / outline that reads on it.
export type Swatch = {
	top: Color3,
	bottom: Color3,
	shade: Color3,
	text: Color3,
	textStroke: Color3?, -- nil = no outline on this surface
}

export type TextStyle = {
	font: Font,
	size: number,
	stroke: number, -- outline thickness in design px, 0 = none
}

local function hex(value: string): Color3
	return Color3.fromHex(value)
end

---------------------------------------------------------------------------
-- Palette (raw colours). Names describe the colour, not the use.
---------------------------------------------------------------------------
Theme.Palette = {
	ink = hex("#090814"), -- deep obsidian outlines and text strokes
	dusk = hex("#131226"), -- dark translucent arcade glass canvas
	duskRaised = hex("#1D1B38"), -- cards on the canvas
	duskRaisedHi = hex("#28254A"), -- top of a card's gradient
	duskSunken = hex("#0D0C1C"), -- recessed tracks and text fields
	line = hex("#3E3A6E"), -- subtle dividers on the canvas
	textHi = hex("#FFFFFF"), -- titles and primary text
	textMid = hex("#DCD8FA"), -- body text
	textLow = hex("#B3ADE0"), -- captions, placeholders
	positive = hex("#3DFFA2"), -- neon mint success messages
	negative = hex("#FF6B8A"), -- neon coral error messages
	backdrop = hex("#05040C"), -- modal dimmer
	white = hex("#FFFFFF"),
	gold = hex("#FFCC33"), -- neon amber-gold highlights
}

---------------------------------------------------------------------------
-- Button roles. Every interactive slab uses exactly one role.
-- Roles differ in LIGHTNESS and carry a glyph or word, never colour alone.
---------------------------------------------------------------------------
local ROLES: { [RoleName]: Swatch } = {
	go = { -- claim, buy, confirm, the one primary action on a screen
		top = hex("#5CFFB5"),
		bottom = hex("#1AD982"),
		shade = hex("#0E7A4B"),
		text = hex("#FFFFFF"),
		textStroke = hex("#090814"),
	},
	neutral = { -- secondary actions, tabs, back
		top = hex("#968CE8"),
		bottom = hex("#5E56B0"),
		shade = hex("#332D6B"),
		text = hex("#FFFFFF"),
		textStroke = hex("#090814"),
	},
	premium = { -- Robux, skip, paid boosts
		top = hex("#FFE066"),
		bottom = hex("#FFAA1D"),
		shade = hex("#9E5E00"),
		text = hex("#FFFFFF"),
		textStroke = hex("#090814"),
	},
	danger = { -- close, destructive, reset
		top = hex("#FF6B8A"),
		bottom = hex("#E82E5B"),
		shade = hex("#8F1435"),
		text = hex("#FFFFFF"),
		textStroke = hex("#090814"),
	},
	info = { -- help, header actions, links
		top = hex("#6EE8FF"),
		bottom = hex("#26B2E8"),
		shade = hex("#115D85"),
		text = hex("#FFFFFF"),
		textStroke = hex("#090814"),
	},
	done = { -- claimed, owned, equipped: pale, quiet, not interactive
		top = hex("#ECE9FA"),
		bottom = hex("#C4BEE0"),
		shade = hex("#827BA8"),
		text = hex("#2D2852"),
		textStroke = nil,
	},
	locked = { -- not yet available: darkest slab in the kit
		top = hex("#4F4980"),
		bottom = hex("#3A3466"),
		shade = hex("#221D42"),
		text = hex("#B3ACDB"),
		textStroke = nil,
	},
}
Theme.Roles = ROLES

---------------------------------------------------------------------------
-- Menu header themes. Each menu owns one colour identity; the body stays dusk
-- so every menu still reads as the same family.
---------------------------------------------------------------------------
local MENUS: { [ThemeName]: Swatch } = {
	shop = {
		top = hex("#FFCC33"),
		bottom = hex("#FF8E1F"),
		shade = hex("#A84D00"),
		text = hex("#FFFFFF"),
		textStroke = hex("#090814"),
	}, -- Neon Amber
	codes = {
		top = hex("#4CE8FF"),
		bottom = hex("#14B8E0"),
		shade = hex("#086882"),
		text = hex("#FFFFFF"),
		textStroke = hex("#090814"),
	}, -- Electric Cyan
	rebirth = {
		top = hex("#C88BFF"),
		bottom = hex("#9B4DFF"),
		shade = hex("#5820A8"),
		text = hex("#FFFFFF"),
		textStroke = hex("#090814"),
	}, -- Neon Violet
	settings = {
		top = hex("#6FA6FF"),
		bottom = hex("#3E70E8"),
		shade = hex("#1F3F99"),
		text = hex("#FFFFFF"),
		textStroke = hex("#090814"),
	}, -- Arcade Blue
	daily = {
		top = hex("#FF75BE"),
		bottom = hex("#F23892"),
		shade = hex("#991656"),
		text = hex("#FFFFFF"),
		textStroke = hex("#090814"),
	}, -- Neon Magenta
	neutral = {
		top = hex("#968CE8"),
		bottom = hex("#5E56B0"),
		shade = hex("#332D6B"),
		text = hex("#FFFFFF"),
		textStroke = hex("#090814"),
	}, -- Dusk Violet
}
Theme.Menus = MENUS

---------------------------------------------------------------------------
-- Typography. Two families only.
--   Display: Fredoka One (rounded, heavy, friendly; built in, so no download).
--   Body:    Builder Sans (Roblox's own UI face; wide language coverage).
-- Outline ratio: about 9 to 10 percent of the text size, round joins.
---------------------------------------------------------------------------
Theme.Fonts = {
	display = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Regular, Enum.FontStyle.Normal),
	body = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold, Enum.FontStyle.Normal),
	bodySemi = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.SemiBold, Enum.FontStyle.Normal),
}

local TEXT: { [TextStyleName]: TextStyle } = {
	display = { font = Theme.Fonts.display, size = 36, stroke = 3.5 }, -- window titles
	title = { font = Theme.Fonts.display, size = 26, stroke = 2.5 }, -- section headers, card titles
	button = { font = Theme.Fonts.display, size = 24, stroke = 2.5 }, -- button captions
	number = { font = Theme.Fonts.display, size = 30, stroke = 3 }, -- amounts, prices, multipliers
	small = { font = Theme.Fonts.display, size = 18, stroke = 2 }, -- pills, bar labels, day tags
	body = { font = Theme.Fonts.body, size = 18, stroke = 0 }, -- descriptions
	caption = { font = Theme.Fonts.bodySemi, size = 15, stroke = 0 }, -- hints, timers (never under 12 px drawn)
}
Theme.Text = TEXT

Theme.MinDrawnText = 12 -- hard floor in real pixels after scaling
Theme.MinTextSize = 15 -- design units; 15 x the 0.85 touch scale floor still draws about 12.7 px

---------------------------------------------------------------------------
-- Spacing (4-point steps), radii, stroke widths, component sizes
---------------------------------------------------------------------------
Theme.Space = { xs = 4, sm = 8, md = 12, lg = 16, xl = 24, xxl = 32 }

-- Nested radius rule: inner radius = outer radius - gap between them.
Theme.Radius = {
	panel = 22,
	header = 14, -- panel 22 minus the 8 px header inset
	card = 14,
	button = 12,
	input = 10,
	pill = UDim.new(0.5, 0), -- fully round ends
}

Theme.Stroke = {
	panel = 4,
	card = 3,
	button = 3,
	input = 2.5,
	focus = 3,
	divider = 2,
}

Theme.Size = {
	touchMin = 52, -- smallest tappable box in design units; drawn >= 44 px on phones
	touchDrawnMin = 44, -- real pixels; the controller never scales touch UI below this
	buttonH = 56,
	depth = 6, -- tactile lip under a slab
	depthSmall = 4,
	headerH = 72, -- header slab including its lip
	headerInset = 8,
	close = 52,
	iconSm = 28,
	iconMd = 48,
	iconLg = 72,
	toggleW = 84,
	toggleH = 40,
	progressH = 30,
	inputH = 56,
	window = Vector2.new(760, 520), -- default window, design units
	screenMargin = 16, -- gap kept between a window and the safe-area edge
	hudButton = 74, -- ~10% larger overhaul HUD launchers
}

---------------------------------------------------------------------------
-- Motion. All UI tweens take their numbers from here.
---------------------------------------------------------------------------
Theme.Motion = {
	openTime = 0.28,
	openFrom = 0.9, -- window scale when it starts to open
	openOffsetY = 68, -- slide up from below with a cartoonish bounce
	openStyle = Enum.EasingStyle.Back,
	openDirection = Enum.EasingDirection.Out,
	closeTime = 0.14,
	closeTo = 0.92,
	closeOffsetY = 36,
	closeStyle = Enum.EasingStyle.Quad,
	closeDirection = Enum.EasingDirection.In,
	dimTime = 0.18,
	dimTransparency = 0.45, -- backdrop at rest when a menu is open
	hoverScale = 1.05,
	hoverTilt = -5, -- smooth hover tilt (degrees)
	hoverTime = 0.14,
	pressScale = 0.95,
	pressTime = 0.06,
	releaseTime = 0.18,
	glistenTime = 0.42, -- diagonal shine sweep across button on hover/press
	fillTime = 0.35, -- progress bars
	toggleTime = 0.16,
	glowTime = 0.8, -- claimable glow breathing half-period
	nudgeTime = 0.6, -- tier arrow nudge half-period
	sunburstPeriod = 16, -- seconds per full turn
	staggerStep = 0.04,
	shakeStep = 0.04,
}

-- Optional sound slots. Empty = silent. Fill with YOUR uploaded audio ids,
-- as "rbxassetid://<your id>". Never ship ids you have not checked.
local SOUNDS: { [string]: string } = {
	click = "", -- PLACEHOLDER
	hover = "", -- PLACEHOLDER (keep very quiet, or leave empty)
	open = "", -- PLACEHOLDER
	close = "", -- PLACEHOLDER
	success = "", -- PLACEHOLDER
	error = "", -- PLACEHOLDER
}
Theme.Sounds = SOUNDS

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local reducedMotionOverride: boolean? = nil

-- Player setting wins; otherwise follow the platform's Reduced Motion setting.
function Theme.isReducedMotion(): boolean
	if reducedMotionOverride ~= nil then
		return reducedMotionOverride
	end
	local ok, value = pcall(function(): any
		return (GuiService :: any).ReducedMotionEnabled
	end)
	return ok and value == true
end

-- nil = follow the platform setting again.
function Theme.setReducedMotion(value: boolean?)
	reducedMotionOverride = value
end

function Theme.role(name: RoleName): Swatch
	return Theme.Roles[name] or Theme.Roles.neutral
end

function Theme.menu(name: ThemeName): Swatch
	return Theme.Menus[name] or Theme.Menus.neutral
end

-- Vertical face gradient (UIGradient.Rotation = 90 runs top to bottom).
function Theme.faceSequence(swatch: Swatch): ColorSequence
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, swatch.top),
		ColorSequenceKeypoint.new(0.45, swatch.top:Lerp(swatch.bottom, 0.55)),
		ColorSequenceKeypoint.new(1, swatch.bottom),
	})
end

-- 1234567 -> "1,234,567"
function Theme.formatComma(n: number): string
	local negative = n < 0
	local digits = tostring(math.floor(math.abs(n)))
	local out = digits:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if out:sub(1, 1) == "," then
		out = out:sub(2)
	end
	return if negative then "-" .. out else out
end

-- 1234567 -> "1.2M". Keeps trailing zeros of the integer part intact ("160M", not "16M").
local SUFFIXES = { "K", "M", "B", "T", "Qa", "Qi" }
function Theme.formatShort(n: number): string
	local value = math.abs(n)
	if value < 1000 then
		return tostring(math.floor(n))
	end
	local index = 0
	while value >= 1000 and index < #SUFFIXES do
		value /= 1000
		index += 1
	end
	local text: string
	if value >= 100 then
		text = string.format("%d", math.floor(value))
	else
		text = string.format("%.1f", math.floor(value * 10) / 10)
		if text:sub(-2) == ".0" then
			text = text:sub(1, -3)
		end
	end
	return (if n < 0 then "-" else "") .. text .. SUFFIXES[index]
end

return Theme

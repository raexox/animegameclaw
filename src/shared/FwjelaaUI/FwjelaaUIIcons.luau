--!strict
--[[
	FwjelaaUIIcons
	Icon registry for fwjelaa UI. It ships EMPTY on purpose: fwjelaa does not
	distribute icon art. Every icon has a drawn fallback (a coloured shape with a
	glyph), so every menu works and reads correctly before you add any art.

	HOW TO ADD YOUR OWN ICONS
	1. Make or license your icons (square PNG, 256 x 256 or 512 x 512, transparent
	   background, a 6 to 8 percent padding so outlines are not clipped).
	2. Upload them: Creator Hub > Development Items, or Studio's Asset Manager
	   (bulk import), or the 3D Importer for decals. Wait for moderation.
	3. Copy each image's asset id and paste it below as "rbxassetid://<id>",
	   replacing the empty string for that name. Use the IMAGE id, not the decal id
	   (in Studio, an ImageLabel set to the decal converts it and shows the image id).
	4. Or register at runtime: Icons.register("coin", "rbxassetid://<id>").

	Empty string = use the fallback. Do not paste ids you have not uploaded or checked.

	License: fwjelaa. Free to use and modify in your games.
]]

local Theme = require(script.Parent.FwjelaaUITheme)

local Icons = {}

export type Shape = "circle" | "square" | "diamond" | "none"
export type Fallback = {
	glyph: string, -- short text drawn on the shape; keep to 1 or 2 characters
	shape: Shape,
	color: Color3,
}

---------------------------------------------------------------------------
-- REGISTRY: name -> image asset. All placeholders. Fill with YOUR ids.
---------------------------------------------------------------------------
local ASSETS: { [string]: string } = {
	-- interface
	close = "rbxassetid://89970540562620", -- overhaul glossy red X button (ov_close.png)
	back = "", -- PLACEHOLDER
	info = "", -- PLACEHOLDER
	check = "rbxassetid://81544163969553", -- Clawanime art/icons/icon_check.png
	lock = "rbxassetid://113745859763462", -- Clawanime art/icons/icon_lock.png
	timer = "", -- PLACEHOLDER
	arrow_right = "", -- PLACEHOLDER
	plus = "rbxassetid://133801012429496", -- Clawanime art/icons/icon_plus.png
	-- menus (HUD launcher buttons)
	shop = "rbxassetid://88304716668671", -- overhaul line-art cart (ov_shop.png)
	codes = "", -- PLACEHOLDER
	rebirth = "rbxassetid://134498120856398", -- Clawanime art/icons/icon_rebirth.png
	settings = "", -- PLACEHOLDER
	daily = "", -- PLACEHOLDER
	calendar = "rbxassetid://84717184406325", -- overhaul calendar+clock (ov_calendar.png)
	-- currencies and rewards
	coin = "rbxassetid://109516746175513", -- Clawanime art/icons/icon_coin.png
	gem = "rbxassetid://134759037007841", -- Clawanime art/icons/icon_gem.png
	robux = "", -- PLACEHOLDER: use Roblox's official Robux icon per their brand guidelines
	cash = "rbxassetid://128592990192235", -- overhaul outlined green cash stack (ov_cash.png)
	cash_button = "rbxassetid://127349294035353", -- Clawanime art/icons/icon_cash.png (dark outline for green buttons)
	token = "rbxassetid://86138038404621", -- overhaul Trait Token crystal shard (ov_token.png)
	income = "rbxassetid://123839789733487", -- Clawanime art/icons/neon_income.png
	bank = "rbxassetid://87401938850849", -- Clawanime art/icons/neon_bank.png
	claw = "rbxassetid://127545749761136", -- Clawanime art/icons/neon_claw.png
	figures = "rbxassetid://98750934123573", -- Clawanime art/icons/neon_figures.png
	machines = "rbxassetid://114726984393527", -- Clawanime art/icons/neon_machines.png
	gift = "rbxassetid://100078841779302", -- overhaul hand+gift (ov_rewards.png)
	star = "rbxassetid://124459132881926", -- Clawanime art/icons/icon_star.png
	crown = "rbxassetid://78581375086580", -- Clawanime art/icons/icon_crown.png
	boost = "rbxassetid://118152426168128", -- Clawanime art/icons/icon_boost.png
	pet = "", -- PLACEHOLDER
	-- settings rows
	music = "", -- PLACEHOLDER
	sound = "", -- PLACEHOLDER
	motion = "", -- PLACEHOLDER
	eye = "", -- PLACEHOLDER
	scale = "", -- PLACEHOLDER
	-- decoration (optional art; procedural versions are drawn when empty)
	pattern = "", -- PLACEHOLDER: a seamless tile for the panel background (white on transparent)
	sunburst = "", -- PLACEHOLDER: a white ray burst (white on transparent), spun behind featured items
	halftone = "rbxassetid://125690905061546", -- overhaul bottom-fade halftone (ov_halftone_b.png)
	halftone_a = "rbxassetid://114879143636984", -- overhaul diagonal halftone (ov_halftone_a.png)
	halftone_b = "rbxassetid://125690905061546", -- overhaul bottom-fade halftone (ov_halftone_b.png)
	halftone_c = "rbxassetid://112441668241432", -- overhaul corner-bloom halftone (ov_halftone_c.png)
	halftone_d = "rbxassetid://121232319395082", -- overhaul vignette halftone (ov_halftone_d.png)
	-- HUD launcher & travel icons
	inventory = "rbxassetid://71217205614600", -- overhaul glowing backpack (ov_inventory.png)
	index = "rbxassetid://72285561349776", -- overhaul book+magnifier (ov_index.png)
	upgrades = "rbxassetid://110399042591519", -- overhaul gear+arrow (ov_upgrades.png)
	sell = "rbxassetid://100684640425776", -- overhaul Seller person+$ (ov_seller.png)
	home = "rbxassetid://109353923395463", -- overhaul Arcade claw machine (ov_arcade.png)
	plaza = "rbxassetid://102420641863165", -- overhaul Market stall (ov_market.png)
	friends = "rbxassetid://134027878105202", -- overhaul yellow high-five (ov_friends.png)
}
Icons.Assets = ASSETS

---------------------------------------------------------------------------
-- FALLBACKS: what is drawn while an icon has no asset. Glyphs stay ASCII or
-- very common symbols; if one renders as a box in your font, change it here.
---------------------------------------------------------------------------
local P = Theme.Palette
local R = Theme.Roles

local FALLBACKS: { [string]: Fallback } = {
	close = { glyph = "X", shape = "none", color = P.white },
	back = { glyph = "<", shape = "circle", color = R.neutral.bottom },
	info = { glyph = "?", shape = "circle", color = R.info.bottom },
	check = { glyph = "\u{2713}", shape = "circle", color = R.go.bottom },
	lock = { glyph = "L", shape = "square", color = R.locked.shade },
	timer = { glyph = "T", shape = "circle", color = R.neutral.bottom },
	arrow_right = { glyph = ">", shape = "circle", color = P.ink },
	plus = { glyph = "+", shape = "circle", color = R.go.bottom },
	shop = { glyph = "$", shape = "square", color = Theme.Menus.shop.bottom },
	codes = { glyph = "#", shape = "square", color = Theme.Menus.codes.bottom },
	rebirth = { glyph = "R", shape = "square", color = Theme.Menus.rebirth.bottom },
	settings = { glyph = "=", shape = "square", color = Theme.Menus.settings.bottom },
	daily = { glyph = "7", shape = "square", color = Theme.Menus.daily.bottom },
	coin = { glyph = "C", shape = "circle", color = Color3.fromHex("#FFC21F") },
	gem = { glyph = "", shape = "diamond", color = Color3.fromHex("#4FD8FF") },
	robux = { glyph = "R$", shape = "circle", color = Color3.fromHex("#1E9E5A") },
	cash = { glyph = "$", shape = "square", color = Color3.fromHex("#38F28A") },
	cash_button = { glyph = "$", shape = "square", color = Color3.fromHex("#38F28A") },
	token = { glyph = "T", shape = "circle", color = Color3.fromHex("#4CE8FF") },
	income = { glyph = "^", shape = "circle", color = Color3.fromHex("#FFCC33") },
	bank = { glyph = "B", shape = "square", color = Color3.fromHex("#FFB833") },
	claw = { glyph = "C", shape = "circle", color = Color3.fromHex("#3DFFA2") },
	figures = { glyph = "F", shape = "square", color = Color3.fromHex("#FF4DA6") },
	machines = { glyph = "M", shape = "square", color = Color3.fromHex("#B56BFF") },
	gift = { glyph = "G", shape = "square", color = Theme.Menus.daily.bottom },
	star = { glyph = "\u{2605}", shape = "none", color = P.gold },
	crown = { glyph = "W", shape = "diamond", color = P.gold },
	boost = { glyph = ">>", shape = "circle", color = R.info.bottom },
	pet = { glyph = "P", shape = "circle", color = Theme.Menus.rebirth.bottom },
	music = { glyph = "M", shape = "circle", color = Theme.Menus.settings.bottom },
	sound = { glyph = "S", shape = "circle", color = Theme.Menus.settings.bottom },
	motion = { glyph = "~", shape = "circle", color = Theme.Menus.settings.bottom },
	eye = { glyph = "o", shape = "circle", color = Theme.Menus.settings.bottom },
	scale = { glyph = "A", shape = "circle", color = Theme.Menus.settings.bottom },
	-- HUD overhaul (drawn until art is uploaded)
	inventory = { glyph = "B", shape = "square", color = Theme.Menus.daily.bottom },
	index = { glyph = "i", shape = "square", color = Theme.Menus.rebirth.bottom },
	upgrades = { glyph = "^", shape = "circle", color = Theme.Menus.settings.bottom },
	sell = { glyph = "$", shape = "diamond", color = Color3.fromHex("#FF4D6D") },
	home = { glyph = "H", shape = "square", color = Color3.fromHex("#E266FF") },
	plaza = { glyph = "P", shape = "square", color = Color3.fromHex("#FFB833") },
	friends = { glyph = "+", shape = "circle", color = Color3.fromHex("#FFC21F") },
	weather = { glyph = "~", shape = "circle", color = Color3.fromHex("#8FB8FF") },
}
Icons.Fallbacks = FALLBACKS

local DEFAULT_FALLBACK: Fallback = { glyph = "?", shape = "circle", color = R.neutral.bottom }

---------------------------------------------------------------------------
-- API
---------------------------------------------------------------------------
local warned: { [string]: boolean } = {}

local function normalise(asset: string | number): string?
	if typeof(asset) == "number" then
		return "rbxassetid://" .. tostring(math.floor(asset))
	end
	local text = asset :: string
	if text == "" then
		return nil
	end
	if text:match("^rbxassetid://%d+$") or text:match("^rbxasset://") or text:match("^rbxthumb://") then
		return text
	end
	if text:match("^%d+$") then
		return "rbxassetid://" .. text
	end
	return nil
end

-- Returns the asset string for a name, or nil when the fallback should be used.
function Icons.get(name: string): string?
	local raw = Icons.Assets[name]
	if raw == nil or raw == "" then
		return nil
	end
	local asset = normalise(raw)
	if asset == nil and not warned[name] then
		warned[name] = true
		warn(
			`[FwjelaaUI] Icon "{name}" has an invalid asset string "{raw}". Use "rbxassetid://<id>". Drawing fallback.`
		)
	end
	return asset
end

function Icons.has(name: string): boolean
	return Icons.get(name) ~= nil
end

function Icons.register(name: string, asset: string | number)
	local value = normalise(asset)
	if value == nil then
		warn(`[FwjelaaUI] Icons.register("{name}") ignored: not an asset id.`)
		return
	end
	Icons.Assets[name] = value
end

function Icons.registerMany(map: { [string]: string | number })
	for name, asset in map do
		Icons.register(name, asset)
	end
end

function Icons.fallback(name: string): Fallback
	return Icons.Fallbacks[name] or DEFAULT_FALLBACK
end

local HALFTONE_NAMES = { "halftone_a", "halftone_b", "halftone_c", "halftone_d" }
local halftoneRng = Random.new()

function Icons.randomHalftone(): string?
	local pick = HALFTONE_NAMES[halftoneRng:NextInteger(1, #HALFTONE_NAMES)]
	return Icons.get(pick)
end

-- Returns the icon image scale factor: overhaul PNGs already carry tight balanced padding.
local TIGHT_ICONS: { [string]: number } = {
	close = 1.0,
	shop = 1.02,
	inventory = 1.04,
	index = 1.02,
	gift = 1.04,
	upgrades = 1.04,
	sell = 1.02,
	home = 1.02,
	plaza = 1.02,
	friends = 1.0,
	cash = 1.08,
	token = 1.04,
	calendar = 1.0,
}

-- Builds the icon: an ImageLabel when an asset is registered, otherwise a drawn
-- fallback. Always square (UIAspectRatioConstraint), always non-interactive.
-- `tint` recolours a registered image (leave nil for full-colour icons).
function Icons.make(name: string, size: UDim2, tint: Color3?): GuiObject
	local asset = Icons.get(name)
	if asset then
		local box = Instance.new("Frame")
		box.Name = "Icon_" .. name
		box.Size = size
		box.BackgroundTransparency = 1
		local ratio = Instance.new("UIAspectRatioConstraint")
		ratio.AspectRatio = 1
		ratio.Parent = box
		local artScale = TIGHT_ICONS[name] or 1.25
		local image = Instance.new("ImageLabel")
		image.Name = "Art"
		image.AnchorPoint = Vector2.new(0.5, 0.5)
		image.Position = UDim2.fromScale(0.5, 0.5)
		image.Size = UDim2.fromScale(artScale, artScale)
		image.BackgroundTransparency = 1
		image.Image = asset
		image.ScaleType = Enum.ScaleType.Fit
		image.ImageColor3 = tint or Color3.new(1, 1, 1)
		image.Parent = box
		return box
	end

	local spec = Icons.fallback(name)
	local holder = Instance.new("Frame")
	holder.Name = "Icon_" .. name
	holder.Size = size
	holder.BackgroundTransparency = 1
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.AspectRatio = 1
	ratio.Parent = holder

	if spec.shape ~= "none" then
		local shape = Instance.new("Frame")
		shape.Name = "Shape"
		shape.AnchorPoint = Vector2.new(0.5, 0.5)
		shape.Position = UDim2.fromScale(0.5, 0.5)
		shape.BackgroundColor3 = spec.color
		shape.BorderSizePixel = 0
		local corner = Instance.new("UICorner")
		if spec.shape == "circle" then
			shape.Size = UDim2.fromScale(1, 1)
			corner.CornerRadius = UDim.new(0.5, 0)
		elseif spec.shape == "square" then
			shape.Size = UDim2.fromScale(0.9, 0.9)
			corner.CornerRadius = UDim.new(0.28, 0)
		else -- diamond: a rounded square turned 45 degrees, sized to stay inside the box
			shape.Size = UDim2.fromScale(0.68, 0.68)
			shape.Rotation = 45
			corner.CornerRadius = UDim.new(0.2, 0)
		end
		corner.Parent = shape
		local outline = Instance.new("UIStroke")
		outline.Color = P.ink
		outline.Thickness = 2.5
		outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		outline.LineJoinMode = Enum.LineJoinMode.Round
		outline.Parent = shape
		local shine = Instance.new("UIGradient")
		shine.Rotation = 90
		shine.Color = ColorSequence.new(spec.color:Lerp(Color3.new(1, 1, 1), 0.35), spec.color)
		shine.Parent = shape
		shape.Parent = holder
	end

	if spec.glyph ~= "" then
		local glyph = Instance.new("TextLabel")
		glyph.Name = "Glyph"
		glyph.AnchorPoint = Vector2.new(0.5, 0.5)
		glyph.Position = UDim2.fromScale(0.5, 0.5)
		glyph.Size = UDim2.fromScale(0.78, 0.78)
		glyph.BackgroundTransparency = 1
		glyph.FontFace = Theme.Fonts.display
		glyph.Text = spec.glyph
		glyph.TextColor3 = if spec.shape == "none" then spec.color else P.white
		glyph.TextScaled = true
		glyph.ZIndex = 2
		local limit = Instance.new("UITextSizeConstraint")
		limit.MinTextSize = 8
		limit.MaxTextSize = 64
		limit.Parent = glyph
		local glyphStroke = Instance.new("UIStroke")
		glyphStroke.Color = P.ink
		glyphStroke.Thickness = 2
		glyphStroke.LineJoinMode = Enum.LineJoinMode.Round
		glyphStroke.Parent = glyph
		glyph.Parent = holder
	end

	return holder
end

return Icons

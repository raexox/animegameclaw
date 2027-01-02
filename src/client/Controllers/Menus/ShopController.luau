--!strict
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = require(ReplicatedStorage.Shared)
local Shop = require(ReplicatedStorage.Shared.Modules.ShopConfig)
local GameConfig, Remotes = Shared.GameConfig, Shared.Remotes
local UI = ReplicatedStorage.Shared.FwjelaaUI
local Controller = require(UI.FwjelaaUIController)
local C = require(UI.FwjelaaUIComponents)
local ShopView = require(script.Parent.Parent.Parent.Views.Menus.ShopView)
local Details = require(script.Parent.Parent.Parent.Views.PurchaseDetails)

local ShopController = {}
local WINDOW = "Shop"
local PASSES = {
	{ Key = "DoubleCash", Name = "2x Cash", Description = "Double your figure income", Icon = "cash" },
	{ Key = "LuckyClaw", Name = "Strong Claw", Description = "Permanently reduces your slip chance by 50%", Icon = "StrongClaw" },
	{ Key = "AutoDrop", Name = "Automatic Claw", Description = "Plays the claw for you. Some good grabs, no perfect grabs.", Icon = "boost" },
	{ Key = "InstantReroll", Name = "Instant Reroll", Description = "Skip the reroll wait", Icon = "rebirth" },
}

local refresh: (({ [string]: any }, number) -> ())? = nil

local function loadPrice(button: C.Button, id: number, infoType: Enum.InfoType, ready: (string) -> ())
	if id <= 0 then return end
	task.spawn(function()
		local ok, info = pcall(function()
			return MarketplaceService:GetProductInfoAsync(id, infoType)
		end)
		if not button.root.Parent then return end
		if ok and type(info) == "table" and type(info.PriceInRobux) == "number" and info.IsForSale then
			ready(tostring(info.PriceInRobux))
		elseif not ok then
			warn("[Shop] Price lookup failed", id, info)
		end
	end)
end

-- Preview content for empty sections only. These cards have no purchase IDs.
local function previews(view: any, key: string)
	if key == "Figures" then
		for _, id in {"Gold", "Diamond", "Super"} do
			local variant = Shared.MachineConfig.Variants[id]
			view.Add(key,"star","Spiky Boy",variant.DisplayName .. "  •  Preview",nil,"db_kai_kid",variant.PrimaryColor)
		end
	elseif key == "Limited" then
		view.Add(key,"chest","Arcade Rush","Limited pack preview",{
			{"token","Tokens","×50"},{"cash","Cash","$10K"},{"potion","2× Cash","5 min"},{"plan","Blueprint","×1"},
		})
	else
		view.Add(key,"chest","Starter Pack","Bundle preview",{
			{"cash","Cash","$10K"},{"token","Tokens","×15"},{"potion","2× Cash","5 min"},
		})
	end
end

local function contents(reward: Shop.Reward): {{string}}
	local items = {}
	if reward.FigureId then table.insert(items,{"star","Figure","×1"}) end
	if reward.Cash then table.insert(items,{"cash","Cash",Shared.Format.Cash(reward.Cash)}) end
	if reward.Tokens then table.insert(items,{"token","Tokens","×"..reward.Tokens}) end
	if reward.Blueprints then table.insert(items,{"plan","Blueprint","×"..reward.Blueprints}) end
	if reward.PotionSeconds then table.insert(items,{"potion","2× Cash",reward.PotionSeconds/60 .. " min"}) end
	if reward.SkipSeconds then table.insert(items,{"rebirth","Time Skip",reward.SkipSeconds/60 .. " min"}) end
	return items
end

function ShopController.Start(toast: (string, Color3?) -> ())
	if refresh then return end
	local player = Players.LocalPlayer
	local view = ShopView.build(WINDOW)
	local products = Shop.Products(GameConfig.TokenPacks)
	local latest: { [string]: any }? = nil
	local function prompt(callback: () -> ())
		local ok, err = pcall(callback)
		if not ok then
			warn("[Shop] Prompt failed", err)
			toast("Could not open Roblox checkout. Try again.", nil)
		end
	end

	local function productButton(button: C.Button, id: number?, useBlueprint: (() -> ())?)
		local product = if id then products[id] else nil
		local price: string? = nil
		local function buy()
			local data = latest
			if not data or not product or not id or not price then return end
			local function checkout()
				if not button.root.Parent or not view.Window.root.Visible then return end
				local ok, res = Remotes.Invoke(Remotes.FunctionNames.CheckShopProduct, id)
				if not ok then toast((res and res.Error) or "Try again later.", nil) return end
				if button.root.Parent and view.Window.root.Visible then
					prompt(function() MarketplaceService:PromptProductPurchase(player, id) end)
				end
			end
			local reward = product.Reward
			if Shop.HasRandomBenefit(reward) then
				local rows = Details.Rows(data, reward.Tokens ~= nil, reward.Blueprints ~= nil)
				Details.Show(product.Title .. " • Odds", rows, "Continue • R$ " .. price, checkout)
			else
				checkout()
			end
		end
		local previous = ""
		local function render()
			local allowed = product and (not Shop.HasRandomBenefit(product.Reward) or player:GetAttribute("PaidRandomAllowed") == true)
			local count = if useBlueprint and latest then latest.Blueprints or 0 else 0
			local armed = useBlueprint and latest and latest.BlueprintArmed
			local text = if armed then "ARMED" elseif count > 0 then "Use ×" .. count
				elseif allowed and price then price else "SOON"
			if previous == text then return end
			previous = text
			button.setIcon(if text == price then "robux" else nil)
			button.setText(text)
			if text == price then button.setRole("premium")
			elseif useBlueprint then button.setRole(if armed then "done" elseif count > 0 then "go" else "locked") end
			button.setCallback(if count > 0 then useBlueprint else buy)
			button.setEnabled(not armed and (count > 0 or text == price))
		end
		if product and id then
			if Shop.HasRandomBenefit(product.Reward) then
				local connection = player:GetAttributeChangedSignal("PaidRandomAllowed"):Connect(render)
				button.root.Destroying:Once(function() connection:Disconnect() end)
			end
			loadPrice(button, id, Enum.InfoType.Product, function(value) price = value render() end)
		end
		render()
		return render
	end

	local nextChange = math.huge
	local function featured(key: string, offers: { Shop.Offer })
		view.ClearFeatured(key)
		local now = workspace:GetServerTimeNow()
		local count = 0
		for _, offer in offers do
			if offer.StartsAt and offer.StartsAt > now then nextChange = math.min(nextChange, offer.StartsAt) end
			if offer.EndsAt and offer.EndsAt > now then nextChange = math.min(nextChange, offer.EndsAt) end
			if not Shop.IsActive(offer, now) then continue end
			local figure = Shop.FigureLabel(offer.Reward)
			local detail = if figure then figure .. "  •  " .. offer.Description else offer.Description
			local variant = offer.Reward.VariantId and Shared.MachineConfig.Variants[offer.Reward.VariantId]
			local card = view.Add(key, offer.Icon, offer.Title, detail, if key=="Figures" then nil else contents(offer.Reward),
				offer.Reward.FigureId, if variant then variant.PrimaryColor else nil)
			productButton(card.Buy, offer.ProductId)
			count += 1
		end
		if count == 0 then previews(view,key) end
	end
	local function updateFeatured()
		nextChange = math.huge
		featured("Limited", Shop.Limited)
		featured("Figures", Shop.Figures)
		featured("Bundles", Shop.Bundles)
		view.Layout()
		if nextChange < math.huge then
			task.delay(math.max(1, nextChange - workspace:GetServerTimeNow()), updateFeatured)
		end
	end

	local extraFloor = view.Add("Passes", "rebirth", "+1 Max Floor", "Permanently unlock one more floor. Buy again for more.")
	productButton(extraFloor.Buy, Shop.ExtraFloorProductId)
	for _, pass in PASSES do
		local id = (GameConfig.GamePasses :: any)[pass.Key] or 0
		local button = view.Add("Passes", pass.Icon, pass.Name, pass.Description).Buy
		-- Don't sell a placeholder perk just because an ID was entered.
		if id <= 0 or (pass.Key ~= "DoubleCash" and pass.Key ~= "AutoDrop") then continue end
		local attribute = "Owns" .. pass.Key
		local price: string? = nil
		local function update()
			local owned = player:GetAttribute(attribute)
			if owned then
				button.setRole("done")
				button.setIcon("check")
				button.setText("OWNED")
			elseif price then
				button.setRole("premium")
				button.setIcon("robux")
				button.setText(price)
			end
			button.setEnabled(owned == false and price ~= nil)
		end
		button.setCallback(function()
			prompt(function() MarketplaceService:PromptGamePassPurchase(player, id) end)
		end)
		player:GetAttributeChangedSignal(attribute):Connect(update)
		loadPrice(button, id, Enum.InfoType.GamePass, function(value) price = value update() end)
		update()
	end

	for _, pack in GameConfig.TokenPacks do
		local button = view.Add("Tokens", "token", pack.Label, "Refill your claw machine").Buy
		productButton(button, pack.ProductId)
	end
	for _, pack in Shop.CashPacks do
		local card = view.Add("Cash", "cash", Shared.Format.Cash(pack.Cash), "Upgrade your plot")
		productButton(card.Buy, pack.ProductId)
	end

	local blueprint = view.Add("Blueprints", "plan", "1,000× Luck", "Boost your next hologram roll")
	local seconds = Shop.TimeSkip.SkipSeconds :: number
	local skip = view.Add("Skip", "rebirth", ("Time Skip  •  %d min"):format(seconds / 60), "")
	local potion = view.Add("Potions", "potion", "2× Cash Potion", "")
	productButton(skip.Buy, Shop.TimeSkipProductId)
	productButton(potion.Buy, Shop.CashPotionProductId)
	local level = 1
	local use = blueprint.Buy
	local info = blueprint.Info :: C.Button
	info.setCallback(function() view.OpenOdds(level) end)
	local updateBlueprint = productButton(use, Shop.BlueprintProductId, function()
		use.setEnabled(false)
		local ok, res = Remotes.Invoke(Remotes.FunctionNames.ArmBlueprint)
		if not ok then
			use.setEnabled(true)
			toast((res and res.Error) or "Try again later.", nil)
		end
	end)
	refresh = function(data, income)
		latest = data
		view.Cash.Text = Shared.Format.Cash(data.Cash or 0)
		view.Tokens.Text = Shared.Format.Tokens(data.Tokens or 0)
		level = data.RosterLevel or 1
		if view.Odds.Root.Visible then view.Odds.Show(level) end
		updateBlueprint()
		local payout = Shared.Format.Cash(Shop.SkipCash(income, seconds)):gsub("Qa$", "QD")
		skip.Description.Text = ("Open waiting crates now  •  +%s at %g× earnings"):format(payout, Shop.SkipMultiplier)
		local remaining = data.CashPotionSeconds or 0
		potion.Description.Text = if remaining > 0
			then ("Active  •  %d:%02d remaining"):format(math.floor(remaining/60), remaining%60)
			else ("Double figure income for %d minutes"):format((Shop.CashPotion.PotionSeconds :: number)/60)
	end

	local input, redeem = view.Input, view.Redeem
	local function submit()
		if not redeem.isEnabled() then return end
		local key = input.getText()
		if key == "" then input.setStatus("error", "Enter a code first.") return end
		redeem.setEnabled(false)
		local ok, res = Remotes.Invoke(Remotes.FunctionNames.RedeemCode, key)
		redeem.setEnabled(true)
		if ok then
			input.clear()
			input.setStatus("ok", res.Message)
		else
			input.setStatus("error", (res and res.Error) or "Try again later.")
			input.shake()
		end
	end
	redeem.setCallback(submit)
	input.box.FocusLost:Connect(function(enter) if enter then submit() end end)
	updateFeatured()
	view.Highlight(1)
	Controller.register(view.Window)
	Controller.onChanged(function(name, open)
		if name == WINDOW and not open then view.Odds.Close() Details.Close() end
	end)
end

function ShopController.UpdateState(data: { [string]: any }, income: number)
	if refresh then refresh(data, income) end
end

return ShopController

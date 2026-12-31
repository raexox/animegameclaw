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

local ShopController = {}
local WINDOW = "Shop"
local PASSES = {
	{ Key = "DoubleCash", Name = "2x Cash", Description = "Double your figure income", Icon = "cash" },
	{ Key = "LuckyClaw", Name = "Lucky Claw", Description = "Stronger claw grabs", Icon = "claw" },
	{ Key = "AutoDrop", Name = "Auto Drop", Description = "The claw drops for you", Icon = "boost" },
	{ Key = "InstantReroll", Name = "Instant Reroll", Description = "Skip the reroll wait", Icon = "rebirth" },
}

local refresh: (({ [string]: any }, number) -> ())? = nil

-- Existing passes and token packs retain their original purchase path.
-- Every new catalog card stays disabled, regardless of preview content.
local function markOwned(button: C.Button)
	button.setRole("done")
	button.setIcon("check")
	button.setText("OWNED")
	button.setEnabled(false)
end

local function setPrice(button: C.Button, id: number, infoType: Enum.InfoType, onBuy: () -> ())
	if id <= 0 then return end
	task.spawn(function()
		local ok, info = pcall(function()
			return MarketplaceService:GetProductInfoAsync(id, infoType)
		end)
		if ok and type(info) == "table" and type(info.PriceInRobux) == "number"
			and info.IsForSale and button.label.Text ~= "OWNED" then
			button.setRole("premium")
			button.setIcon("robux")
			button.setText(tostring(info.PriceInRobux))
			button.setCallback(onBuy)
			button.setEnabled(true)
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

function ShopController.Start()
	if refresh then return end
	local player = Players.LocalPlayer
	local view = ShopView.build(WINDOW)
	local passButtons: { [number]: C.Button } = {}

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
			view.Add(key, offer.Icon, offer.Title, detail, if key=="Figures" then nil else contents(offer.Reward),
				offer.Reward.FigureId, if variant then variant.PrimaryColor else nil)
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

	for _, pass in PASSES do
		local id = (GameConfig.GamePasses :: any)[pass.Key] or 0
		local button = view.Add("Passes", pass.Icon, pass.Name, pass.Description).Buy
		setPrice(button, id, Enum.InfoType.GamePass, function()
			MarketplaceService:PromptGamePassPurchase(player, id)
		end)
		if id > 0 then
			passButtons[id] = button
			task.spawn(function()
				local ok, owns = pcall(function()
					return MarketplaceService:UserOwnsGamePassAsync(player.UserId, id)
				end)
				if ok and owns then markOwned(button) end
			end)
		end
	end
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(who, passId, purchased)
		local button = passButtons[passId]
		if who == player and purchased and button then markOwned(button) end
	end)

	for _, pack in GameConfig.TokenPacks do
		local button = view.Add("Tokens", "token", pack.Label, "Refill your claw machine").Buy
		setPrice(button, pack.ProductId, Enum.InfoType.Product, function()
			MarketplaceService:PromptProductPurchase(player, pack.ProductId)
		end)
	end
	for _, amount in Shop.CashPacks do
		view.Add("Cash", "cash", Shared.Format.Cash(amount), "Upgrade your plot")
	end

	local blueprint = view.Add("Blueprints", "plan", "1,000× Luck", "Boost your next hologram roll")
	local seconds = Shop.TimeSkip.SkipSeconds :: number
	local skip = view.Add("Skip", "rebirth", ("Time Skip  •  %d min"):format(seconds / 60), "")
	local potion = view.Add("Potions", "potion", "2× Cash Potion", "")
	local level = 1
	local use = blueprint.Buy
	local info = blueprint.Info :: C.Button
	info.setCallback(function() view.OpenOdds(level) end)
	use.setCallback(function()
		use.setEnabled(false)
		local ok = Remotes.Invoke(Remotes.FunctionNames.ArmBlueprint)
		if not ok then use.setEnabled(true) end
	end)
	refresh = function(data, income)
		view.Cash.Text = Shared.Format.Cash(data.Cash or 0)
		view.Tokens.Text = Shared.Format.Tokens(data.Tokens or 0)
		level = data.RosterLevel or 1
		if view.Odds.Root.Visible then view.Odds.Show(level) end
		local count = data.Blueprints or 0
		local armed = data.BlueprintArmed == true
		use.setText(if armed then "ARMED" elseif count > 0 then "Use ×" .. count else "SOON")
		use.setRole(if armed then "done" elseif count > 0 then "go" else "locked")
		use.setEnabled(count > 0 and not armed)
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
		if name == WINDOW and not open then view.Odds.Close() end
	end)
end

function ShopController.UpdateState(data: { [string]: any }, income: number)
	if refresh then refresh(data, income) end
end

return ShopController

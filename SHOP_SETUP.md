# Claw an Anime shop setup

Start with **2× Cash** and **2× Cash Potion**. The first is a permanent pass. The second is a repeatable developer product. Prices come from Roblox for the current player.

## Create the first two listings

1. Open [Creator Dashboard](https://create.roblox.com/dashboard/creations), select **Claw an Anime**, then open **Monetization**. Confirm the experience ID is `10791097857`.
2. Under **Passes**, choose **Create pass**. Name it **2× Cash**. Suggested description — “Double the cash your displayed figures earn, including offline earnings.” Add your icon and category, then create the pass. Set its Robux price in **Sales**. Leave trials off for the first test.
3. Under **Developer Products**, choose **Create developer product**. Name it **2× Cash Potion (5 minutes)**. Suggested description — “Double figure income for five minutes of play. Extra doses add time.” Set its Robux price and save.
4. On each listing, use **⋯ → Copy Asset ID**. Copy the listing ID, not its thumbnail ID. Replace the corresponding zero in the table below. Keep external sales disabled until delivery has been tested.
5. Restart Play after Rojo syncs. The shop enables configured, on-sale items only when Roblox returns a price. Test cancellation and success in Studio, then rejoin and check the pass and the remaining potion duration. Publish the updated game before directing players to buy. Rojo sync alone does not update live servers.

## Where each ID goes

| Listing | File under `src/shared/Modules` | Field |
| --- | --- | --- |
| 2× Cash pass | [GameConfig.luau](src/shared/Modules/GameConfig.luau) | `GamePasses.DoubleCash` |
| 2× Cash Potion | [ShopConfig.luau](src/shared/Modules/ShopConfig.luau) | `CashPotionProductId` |
| 5-minute Time Skip | ShopConfig.luau | `TimeSkipProductId` |
| $10K, $100K, $1M | ShopConfig.luau | Each matching `CashPacks` entry's `ProductId` |
| 15, 50, 140, 320 tokens | GameConfig.luau | Each matching `TokenPacks` entry's `ProductId` |
| Classified Blueprint | ShopConfig.luau | `BlueprintProductId` |
| Limited, Figures, Bundles | ShopConfig.luau | Each offer's `ProductId` |

Keep IDs numeric and unique. A zero means preview only. Keep the mapping for past purchases even after taking an item off sale so Roblox can retry outstanding receipts. Change the price on Roblox. Give a different reward a new product ID.

## How rewards work

- The cash pass and potion multiply together for 4× online figure income. The potion pauses offline. The pass does not double cash packs.
- A time skip finishes waiting crates and credits 300 seconds of current income multiplied by 5.5. The shop requires positive figure income. The payout is calculated when the receipt arrives.
- Featured sections show examples while empty. Each configured entry is repeatable. The following example goes inside the `Bundles` table. Leave the ID at zero until the matching listing exists.

```luau
{
    ProductId = 0,
    Title = "Starter Pack",
    Description = "Cash and a five-minute boost",
    Icon = "chest",
    Reward = { Cash = 10000, PotionSeconds = 300 },
},
```

For a figure, use a valid `FigureId` and `VariantId` in `Reward`. Optional `StartsAt` and `EndsAt` are Unix timestamps. They control in-game display and checkout. Match the Roblox sale window as well. The server still honors paid receipts after the window closes.

## Before selling

- Leave **Strong Claw**, **Auto Drop** and **Instant Reroll** off sale. Strong Claw halves slip chance, but its paid random outcome disclosures and eligibility checks need to be completed before selling it. Auto Drop has no automation yet. Reroll already happens immediately.
- Before listing tokens, blueprints or packs containing either, review [paid random items](https://create.roblox.com/docs/production/monetization/paid-random-items), complete the experience questionnaire and test eligible and restricted accounts in Studio's Player Emulator. Check the odds before checkout and on refill. The game checks eligibility on the server and keeps earned currency usable separately. Keep external sales off for these listings.
- Run [the shop checks](tools/check_shop.luau) in Studio's Edit command bar to test reward math and receipt retries with isolated tables. These checks do not validate live Marketplace checkout.

Roblox references include [Passes](https://create.roblox.com/docs/production/monetization/passes) and [Developer Products](https://create.roblox.com/docs/production/monetization/developer-products). The project vault covers the underlying rules in **Game Passes**, **Developer Products and ProcessReceipt**, and **Roblox Policies Ratings and Compliance**.

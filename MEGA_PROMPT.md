# Clawanime — Game Build Mega Prompt

Copy and paste everything inside the prompt block below into your coding agent (Antigravity, Claude Code, Cursor, etc.) opened inside this repository (`animegameclaw` / `Clawanime`).

---

```markdown
You are building **Clawanime**, a Roblox tycoon-simulator game inside this existing Rojo 7.7.1 repository (`default.project.json`, `aftman.toml`, `stylua.toml`, `selene.toml`, `.luaurc`).

Before writing any code, query the local `fwjelaa` knowledge vault (`docs/_tools/vault.py`) as instructed in `AGENTS.md` for:
- DataStore session locking & safe autosaving (`BindToClose`, retries, migrations)
- Secure RemoteEvents/RemoteFunctions & rate limiting
- ProcessReceipt / GamePass monetization compliance (and paid-random-item odds disclosure rules for 2026)
- Responsive Roblox UI safe areas & mobile controls
- Stylized cartoon simulator worldbuilding / lighting / VFX / game feel

Follow strict Luau (`--!strict`), clean Rojo modularity, and pass `stylua --check src`, `selene src`, and `rojo build -o build/Clawanime.rbxlx` before finishing every phase.

---

## 1. Core Game Concept

Players own a personal plot in an **8-plot max shared arcade plaza** featuring:
- A **front claw machine** where they manually aim (X/Z) and drop the claw to grab anime-themed loot boxes.
- A **multi-story showroom** behind the claw machine containing **display cases** that hold unlocked figures and generate **auto-collected passive Cash/sec**.
- Players can walk into other players' showrooms to view their collections, plus check **global leaderboards** (Cash, Total Figures, Income/sec, Highest Floor).

**Visual Style:** Clean stylized cartoon simulator (bright sunny sky, bold chunky rounded UI, bouncy spring/tween animations, saturated colors, glossy display cases, glowing rarity auras).

---

## 2. Locked Design Decisions

### Claw Machine & Controls
- **Assisted X/Z aim + Drop** (keyboard `WASD`/arrows + `Space`/`E`, mobile touch joystick/buttons + big Drop button).
- **Server-validated grab & luck roll:** client sends aim position/drop intent; server validates plot ownership, machine state, remaining claw tries, rate limits, grab radius overlap with actual spawned boxes, and performs the RNG character roll server-side. Client plays snappy visual claw drop, wobble, grab, lift, and loot-box opening animation.
- **No time-based refill:** each spawned machine has a fixed number of **boxes** and **claw tries**. When out of tries or boxes, players can either:
  - Spend **Tokens** to **refill instantly** (restocks boxes & tries on the current machine), OR
  - **Reroll for free** to preview a new machine (pool/sub-roster + rarity tier + construction cost), and then **purchase its construction with Cash** to swap it in (with fresh boxes & tries).
- **Anti-Soft-Lock Tutorial Machine:** Every new player starts with a **Normal rarity Dragon Ball** (`SingleAnime` sub-roster) machine already constructed on their plot. Their **very first box grab is guaranteed to succeed** and guide them through placing the figure in a display case so they immediately generate passive Cash and can never soft-lock before affording their next machine.

### Machine Pools × Rarity Tiers
Data-driven config module (`src/shared/Modules/MachineConfig.luau`) with **4 pools × 4 tiers**:
- **Pools:**
  1. `OldGen`
  2. `BigThree`
  3. `Isekai`
  4. `SingleAnime` — contains **sub-rosters** that determine the specific anime (e.g., `DragonBall`, `FairyTail`, `OnePiece`, `Naruto`, easily extensible). Each sub-roster uses original parody/different character names (DMCA-safe) and its own roster & baseline cost.
- **Tiers (boost box count, claw tries, drop luck, figure income aura, and construction cost):**
  1. `Normal`
  2. `Gold`
  3. `Diamond`
  4. `Cosmic`
- **Free Reroll, Paid Construction:**
  - **Rerolling is FREE** and shows a preview of the rolled machine (pool/sub-roster, rarity tier, box count, tries, odds, and Cash construction cost).
  - **Constructing** the rolled machine costs Cash: `CustomCost` (optional per-machine override) OR `PoolOrSubRoster.BaseConstructCost * RarityTier.CostMultiplier`.
  - Baseline anchor: a **Normal rarity Dragon Ball** machine costs **`$100`**. Higher rarities scale fairly via `CostMultiplier` (built so adding more rarities later requires only config changes), and some pools/sub-rosters have higher baseline costs than others.
- **Direct Selection Mastery Unlock:** Unlocking **100%** (`unlockedUnique == totalUnique`) of a specific machine's (pool or sub-roster's) unique figure roster **permanently unlocks direct selection** of that machine — **Normal rarity only** (higher rarities remain roll-only). Direct selection still pays the Normal construction cost.

### Construction Crew Reroll Animation
- Purchasing construction for a rolled/selected machine plays a **3–4 second animated swap** visible to everyone in the plaza:
  1. Safety barriers pop up around the pad.
  2. Hard-hat NPC crew spawns with brief scaffold animation.
  3. Dust cloud burst as the old machine is removed.
  4. New machine crane-drops in with bounce, sound, tier aura burst, and confetti/sparkle if `Diamond` or `Cosmic`.
- Skippable via the `InstantReroll` GamePass.

### Anime Character Roster (DMCA-Safe)
- Use **original Roblox rigs with anime-inspired parody/different names** (no copyrighted character/IP names or ripped assets).
- Architect character definitions in `src/shared/Modules/FigureConfig.luau` with a `ModelId` / `AssetFolder` hook so custom Blender/UGC rigs dropped into `assets/` or `ServerStorage` can replace placeholder stylized rigs without changing any gameplay logic.
- Each figure has: `Id`, `DisplayName`, `PoolId`, `SubRosterId` (for `SingleAnime`), `Rarity` (`Common` / `Rare` / `Epic` / `Legendary` / `Mythic`), `BaseIncomePerSec`, `SellValue`, `ModelId`, `AccentColor`, and `AuraStyle`.

### Showroom, Display Cases, Floors, Ladder & Elevator
- Players **start with 1 floor** (Ground floor) with **6 display case slots** (start with 1 built or first slot cheap/affordable from the tutorial grab; remaining slots purchasable individually).
- **Floor Expansion Loop (Repeat Forever / Data-Driven):**
  - Buying a **floor expansion** adds a new **empty floor** containing 6 unbuilt display case slots (cost scales exponentially per floor: `BaseFloorCost * FloorCostMultiplier ^ (currentFloors - 1)`).
  - Players must **purchase each display case individually** to unlock/build it on that floor.
  - **Once all 6 display cases on the current top floor are built**, the next **empty floor** becomes available to purchase (and repeat).
- Vertical travel between unlocked floors:
  - **Free Ladder** connecting each floor (available immediately once Floor 2+ is bought).
  - **Cash-Locked Elevator** unlockable via a one-time Cash purchase (smooth fade/teleport or moving cab between floors with floor selector UI).
- **Display Case Interactions** (`ProximityPrompt` + clean contextual UI):
  - Place any owned figure into an empty case, swap figures, or remove back to inventory.
  - **Upgrade Case Level:** boosts that case's income multiplier, upgrades the case pedestal/glass visuals, and intensifies the figure's income aura.
- **Duplicates:** Keep and place **multiple copies** of the same figure in display cases. Players also have a manual **Sell** button in their inventory for Cash. Leave clean hooks for future Fuse / Index Bonus systems.

### Economy & Monetization
- **Dual Currency:**
  - **Cash** (auto-collected every second straight into the Cash/sec HUD from all placed figures; spent on **constructing rolled/selected machines**, buying individual display case slots, display case upgrades, floor expansions, and the elevator unlock; earned from passive income and selling figures).
  - **Tokens** (earned from milestones/daily rewards/rare drops or optional Dev Products; spent on instant claw box/try refills and future boosts/special machines).
- **Monetization Hooks (Config + Safe `ProcessReceipt` / `UserOwnsGamePassAsync`):**
  - GamePasses: `2x Cash`, `Lucky Claw`, `Auto-Drop`, `Instant Reroll` (use placeholder ID `0` in config with clean Studio test-mode guards so nothing errors before publishing).
  - Dev Products: Token packs (placeholder IDs `0` in config, idempotent receipt processing persisted in player DataStore).
  - **Odds Disclosure:** Display exact figure drop percentages on the machine info / reroll UI (required for 2026 Roblox paid-random-item compliance whenever Tokens/Robux can influence rolls).

---

## 3. Repository Architecture (Respect Rojo Layout)

Organize code into small, single-responsibility modules so two developers can edit separate files cleanly:

### `src/shared/Modules/`
- `GameConfig.luau` — max 8 plots, floor scaling math, display case build cost curve, case upgrade curve, refill costs, pass/product placeholder IDs
- `MachineConfig.luau` — 4 pools (`OldGen`, `BigThree`, `Isekai`, `SingleAnime` with sub-rosters like `DragonBall`, `FairyTail`, `OnePiece`, `Naruto`) × 4 tiers (`Normal`, `Gold`, `Diamond`, `Cosmic`), `BaseConstructCost`, `CostMultiplier`, optional `CustomCost`, box counts, tries, luck multipliers, income aura multipliers
- `FigureConfig.luau` — full original anime-inspired figure roster grouped by pool/sub-roster, rarity weights, income, sell values
- `Remotes.luau` — centralized RemoteEvent / RemoteFunction definitions & runtime type-validation helpers
- `Format.luau` — Cash/Tokens abbreviation (`1.2K`, `4.5M`, etc.), odds formatting

### `src/server/Services/`
- `DataService.luau` — session-locked DataStore saving (`UpdateAsync`), retries, schema versioning, autosave, `BindToClose`, graceful Studio mock fallback when API services are off
- `PlotService.luau` — assigns one of **8 max** plaza plots on join, builds Ground + purchased floors procedurally (with unbuilt vs built display case slots), wires free ladder & cash-locked elevator, cleans up on leave
- `ClawService.luau` — spawns loot boxes inside the player's machine, starts new players with the **Normal Dragon Ball** tutorial machine (guaranteed first box grab), validates aim/drop requests + rate limits, computes server-side grab + RNG roll, manages box/try counts, handles Token instant refills, handles **free reroll preview** and **paid Cash machine construction** + construction crew swap state
- `ShowroomService.luau` — manages purchasing/building individual display case slots (unlocking next empty floor purchase once all 6 on the top floor are built), place/swap/remove/upgrade requests, computes authoritative Cash/sec income, auto-collect loop, manual figure selling
- `MonetizationService.luau` — GamePass ownership caching + `ProcessReceipt` handler with idempotency ledger
- `LeaderboardService.luau` — in-server `leaderstats` + periodic `OrderedDataStore` global leaderboard updates
- `RemoteService.luau` — wires and rate-limits all client→server requests with strict argument validation & ownership checks

### `src/client/Controllers/`
- `HudController.luau` — chunky cartoon HUD (Cash, Cash/sec, Tokens, Floor button, Inventory button, Index/Machines button, Shop button, Auto-Drop toggle)
- `ClawController.luau` — camera focus on front claw machine, X/Z aim input (PC + mobile), Drop button, snappy visual claw drop/grab/lift/return, loot-box pop-open reveal animation
- `ConstructionFxController.luau` — plays the 3–4s barrier + hard-hat NPC crew + scaffold + dust burst + crane-drop swap animation (with instant snap for `Instant Reroll` pass)
- `ShowroomController.luau` — ProximityPrompt UI for placing/swapping/upgrading figures, floating income numbers, elevator floor picker UI
- `InventoryController.luau` — grid of owned figures with rarity borders, search/filter by pool, Equip/Place & Sell buttons
- `IndexController.luau` — per-pool/sub-roster figure collection checklist showing progress bar (`X / Y unlocked`), **100% mastery unlock badge**, and **Direct Machine Select (Normal rarity only)** button once 100% unlocked, plus drop odds table
- `SoundJuiceController.luau` — pooled sound/tween/particle/camera-punch helpers (safe placeholder sound IDs cleanly guarded)

---

## 4. Security & Persistence Non-Negotiables

1. **Server authority:** Never trust client-sent Cash, Tokens, rarity rolls, figure IDs, floor numbers, or upgrade prices. Validate every remote argument type, range, plot ownership, and rate limit.
2. **Never lose or dupe data:** Persist `Cash`, `Tokens`, `TutorialGrabCompleted`, `Inventory` (unique instance IDs), `BuiltCases` (`floor -> caseIndex -> true`), `PlacedFigures` (`floor -> caseIndex -> instanceId`), `CaseLevels`, `FloorsUnlocked`, `ElevatorUnlocked`, `PendingRoll` (`poolId`, `subRosterId?`, `tierId`, `constructCost`), `CurrentMachine` (`poolId`, `subRosterId?`, `tierId`, `boxesRemaining`, `triesRemaining`), `DiscoveredFigures` (`figureId -> true` for 100% mastery), and `ProcessedReceipts`.
3. **Never wipe Team Create objects:** Keep `$ignoreUnknownInstances: true` in `default.project.json` and build plot geometry in a dedicated runtime folder (e.g., `Workspace.Plots`).

---

## 5. Phased Implementation Plan

Build and verify **one phase at a time**, running `stylua src`, `selene src`, and `rojo build -o build/Clawanime.rbxlx` at the end of each phase:

1. **Phase 1 — Foundation & Data:** Config modules (`GameConfig`, `MachineConfig`, `FigureConfig`, `Remotes`, `Format`) + `DataService` + `RemoteService` + `PlotService` (arcade plaza + **8 max plots** + Ground floor with 6 display case slots + leaderboard pedestals).
2. **Phase 2 — Core Claw Loop:** `ClawService` + `ClawController` (Normal Dragon Ball starter machine with guaranteed first-grab tutorial, assisted X/Z aim, mobile controls, Drop, box spawning, tries/boxes tracking, Token instant refill, RNG reveal UI, Inventory with Sell).
3. **Phase 3 — Showroom & Progression:** `ShowroomService` + `ShowroomController` (purchase individual display cases, place/swap/remove/upgrade cases, auto-collected Cash/sec, buy next empty floor once all 6 cases on the top floor are built, free ladder, cash-locked elevator).
4. **Phase 4 — Free Rerolls, Paid Construction, Crew Animation & Mastery:** Free machine reroll preview + paid Cash construction (`BaseConstructCost * CostMultiplier` or `CustomCost`, Normal Dragon Ball = `$100`) + `ConstructionFxController` (3–4s NPC crew/scaffold/crane swap) + `IndexController` (**100%** roster unlock → direct **Normal rarity** selection + drop odds table).
5. **Phase 5 — Polish, Monetization & Social:** `MonetizationService` (GamePasses + Dev Products), `LeaderboardService` (`OrderedDataStore`), chunky cartoon UI polish, particles/auras/camera punch, mobile safe-area pass, and anti-exploit review.

Start with **Phase 1** only. Summarize what you built and how to test it in Studio when Phase 1 completes.
```

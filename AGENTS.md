# Roblox Agent Instructions (fwjelaa Vault)

This project includes the local `fwjelaa` Obsidian knowledge vault at `./docs`.
Use it as the primary reference for Roblox APIs, limits, defaults, security, DataStores, UI, VFX, animation, worldbuilding, economy, and debugging.

## How to Query the Vault

Always resolve `VAULT` to this project's `docs` folder (absolute path, e.g. `<repo-root>/docs`). Do **not** read whole notes or scan the entire `docs/` tree.

**Python launcher:** use `python` (or `python3` / `py` on Windows if `python` is not found).

```powershell
# 1. Search by task, API, or bug symptom (returns top 3 note TL;DRs, headings, and SYMPTOMS.md hits)
python "docs/_tools/vault.py" "<task or bug in plain words>"

# 2. List headings in a note
python "docs/_tools/vault.py" --sections "<note title>"

# 3. Read only the section you need
python "docs/_tools/vault.py" --read "<note title>" "<heading words>"
```

If Python is unavailable, grep `docs/INDEX_SLIM.md` (`title | path | tags`) and `docs/SYMPTOMS.md`.

## Rules

1. **Always look up** limits, quotas, defaults, prices, policies, dates, and anything changed/renamed in 2025-2026. Do not rely on memory for those.
2. **Accuracy over shortcuts:** A TL;DR is only a pointer. For player data, purchases/receipts, paid random items/policy, remotes/security, or anything shipping to live players, read the note's `Common mistakes` and `Checklist` sections plus the exact rules/numbers section. Never cite a number seen only in a TL;DR.
3. **Cite note titles and keep trust labels intact:** `Roblox docs` and `Measured` beat `Rule of thumb`; check `Unverified` before relying on it. For disputed facts, check `docs/Open Questions - Whole Vault.md`.
4. **Never invent APIs or asset IDs.** If the vault does not cover a topic, say so and verify against official Roblox docs.
5. **Do not edit files inside `docs/`.** The vault is read-only reference material.
6. **Keep `docs/` out of git** (it should stay in `.gitignore`).

## Topic -> Vault Sections

| Topic | Vault Section(s) | Recommended Skill |
| --- | --- | --- |
| Remotes, validation, rate limits | `03 Architecture and Networking`, `22 Anti-Exploit and Security` | `fwjelaa-secure-remotes`, `fwjelaa-anti-exploit-review` |
| DataStores, session locks, saving | `04 Data and Persistence` | `fwjelaa-datastore-safety` |
| Monetization, ProcessReceipt, passes | `04 Data and Persistence`, `11 Monetization Publishing and Live Ops` | `fwjelaa-monetization-compliance` |
| UI, safe areas, responsive layout | `05 UI and UX`, `21 fwjelaa UI Design System` | `fwjelaa-ui-builder`, `fwjelaa-ui` |
| VFX, particles, beams, game feel | `07 Lighting VFX and Audio`, `47 Game Feel and Juice` | `fwjelaa-vfx` |
| Animation, Animator, blending | `08 Animation` | `make-anim` |
| Worldbuilding, level design, lighting | `06 World Building and Art`, `33 Level Design` | `fwjelaa-worldbuilding`, `make-map` |
| Models, Blender, imports, scale | `14 3D Modeling`, `53-55`, `73 Kits and Models` | `fwjelaa-asset-import`, `fwjelaa-blender-modeling` |
| Economy, loops, genres, retention | `10 Game Design and Genres`, `48 Economy Design Deep Dive`, `59 Viral and Trend Game Teardowns` | `fwjelaa-trend-game` |
| Performance, leaks, frame budgets | `12 Performance Testing and Debugging` | `fwjelaa-performance-audit` |
| Debugging, desync, races | `23 Debugging Deep Dives` | `fwjelaa-debugging` |
| Custom gameplay systems end-to-end | `09 Gameplay Systems`, `24 Worked Builds`, `43 Genre Systems End to End` | `fwjelaa-system-builder`, `fwjelaa-systems` |
| Visual references & packs | `70 fwjelaa Packs`, `80 Reference Library` | `fwjelaa-assets` |

See `docs/ROUTER.md` for the full section map.

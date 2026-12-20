# Clawanime

Roblox project built with [Rojo](https://rojo.rs/) 7.7.1, managed with [Aftman](https://github.com/LPGhatguy/aftman), and paired with the local `fwjelaa` Obsidian knowledge vault in `docs/`.

## Quick Start

1. Install pinned tools (both developers run this once):
   ```powershell
   aftman install
   ```
2. Build a local place file:
   ```powershell
   rojo build -o build/Clawanime.rbxlx
   ```
3. Open `build/Clawanime.rbxlx` in Roblox Studio and start live sync (**Host only** for the shared place):
   ```powershell
   rojo serve
   ```
4. Connect the Rojo Studio plugin to `localhost:34872`.

## Two-Device Workflow

- **Host** runs `rojo serve` into Studio and runs `git pull --rebase` (or `.\tools\host-auto-pull.ps1`) to receive updates.
- **Remote Dev** edits/vibecodes locally and pushes to GitHub.
- Full details and conflict-prevention rules: see [COLLABORATION.md](COLLABORATION.md).

## Project Layout

- `src/server/` — Server code → `ServerScriptService.Server` (put features in `Services/`)
- `src/client/` — Client code → `StarterPlayer.StarterPlayerScripts.Client` (put features in `Controllers/`)
- `src/shared/` — Shared modules → `ReplicatedStorage.Shared` (put shared code in `Modules/`)
- `assets/server/` — Optional server-only `.rbxm` models → `ServerStorage.ServerAssets`
- `tools/host-auto-pull.ps1` — Optional safe auto-pull loop for the Rojo host
- `.github/workflows/ci.yml` — Runs StyLua, Selene, and Rojo build on push/PR
- `docs/` — Local `fwjelaa` Obsidian vault (gitignored, 334 MB — see `AGENTS.md` for agent lookup instructions)
- `default.project.json` — Rojo tree with `$ignoreUnknownInstances: true` so Studio/Team Create objects are never wiped
- `aftman.toml` — Pinned `rojo`, `wally`, `stylua`, `selene`, `luau-lsp`, `lune`

## Tooling Commands

```powershell
rojo sourcemap --include-non-scripts -o sourcemap.json
selene src
stylua --check src
stylua src   # auto-format
```

## Obsidian Vault

Open `docs/` as a vault in Obsidian (or use `python docs/_tools/vault.py "<query>"` from the terminal).
Because `docs/` is gitignored, each teammate attaches it locally from `fwjelaa-agent-kit` if they want the vault too.

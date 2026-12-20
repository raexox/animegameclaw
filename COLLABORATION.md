# Two-Person Live Coding Guide

This project is configured so two developers can work simultaneously without overwriting each other's code or wiping Studio/Team Create assets.

## Golden Rule

**Never point two `rojo serve` sessions at the exact same Roblox Studio Team Create place at the same time.** Rojo is one-way (`filesystem → Studio`), so two live sync servers connected to one place will continuously overwrite each other's scripts.

Pick one of the two safe workflows below depending on what you're doing:

---

## Option A: VS Code Live Share + Single Rojo Server (Best for True Simultaneous Live Coding)

Use this when both of you want to type in the codebase and see changes live in Studio at the same time.

1. **Host** opens the repo in VS Code and starts **Live Share** (`ms-vsliveshare.vsliveshare`, recommended in `.vscode/extensions.json`).
2. **Host** runs the **single** Rojo server:
   ```powershell
   rojo serve
   ```
3. **Guest** joins the Live Share session in VS Code. Guest does **not** run `rojo serve`.
4. Both developers edit files in real time (each ideally working in separate files under `src/server/Services/`, `src/client/Controllers/`, or `src/shared/Modules/`).
5. Every save auto-formats via StyLua (`stylua.toml`) and syncs immediately into Studio through the host's Rojo server.
6. When done, commit together from the host's repo (or pull onto your own branches).

---

## Option B: Git Feature Branches + Separate Local Rojo Ports (Best for Parallel Features)

Use this when each developer is building their own feature independently while also collaborating in Studio Team Create for map/UI work.

1. Each developer works on their own branch:
   ```powershell
   git checkout -b feat/your-feature
   ```
2. Each developer builds and tests against their own **local** place file (never the shared Team Create place):
   ```powershell
   rojo build -o build/Clawanime-dev.rbxlx
   rojo serve --port 34872   # Dev 2 can use --port 34873
   ```
3. Merge finished code to `main` via Pull Request (or fast-forward merge).
4. **One** developer syncs `main` into the shared Team Create place when publishing a milestone.

---

## Why This Repo Won't Break in Team Create

- **`$ignoreUnknownInstances: true`** is enabled across every service in `default.project.json`, so Rojo will **never delete** maps, models, lighting, UI, or objects built directly in Roblox Studio.
- **No hardcoded `Baseplate` or `Lighting` override** in `default.project.json`, so Studio environment changes are safe.
- **Consistent formatting & line endings** (`.editorconfig`, `.gitattributes`, `stylua.toml`, `selene.toml`, `.luaurc`) eliminate noisy CRLF/indentation merge conflicts across Windows and macOS.
- **Modular folders** (`Services/`, `Controllers/`, `Modules/`) keep each feature in its own file, avoiding merge conflicts in `init.server.luau` / `init.client.luau`.
- **Pinned toolchain** (`aftman.toml`) guarantees both developers run the exact same `rojo`, `wally`, `stylua`, `selene`, `luau-lsp`, and `lune` versions.

## Before You Push Checklist

```powershell
stylua --check src
selene src
rojo build -o build/Clawanime.rbxlx
```

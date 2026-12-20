# Two-Person Live Coding Guide (Rojo Host + Remote GitHub)

This project is set up for **two developers on different devices**:

- **Host (Rojo + Studio)** runs the **only** `rojo serve` session connected to Roblox Studio and pulls changes from GitHub.
- **Remote Dev (Local Codebase + GitHub)** edits/vibecodes locally, commits, and pushes to GitHub.

When the Host pulls, Rojo automatically syncs the updated files straight into Roblox Studio.

## Golden Rule

**Only the Host runs `rojo serve` against the shared Roblox Studio place.** Rojo is one-way (`filesystem → Studio`), so two `rojo serve` servers pointed at the same Team Create place will overwrite each other.

---

## Day-to-Day Workflow

### 1. Remote Dev (Editing & Pushing)
Work in your own local clone. Put new features in separate module files (`src/server/Services/`, `src/client/Controllers/`, `src/shared/Modules/`) so you don't collide with the Host's edits.

Before pushing, run the quick checks:
```powershell
stylua src
selene src
rojo build -o build/Clawanime.rbxlx
```

Then commit and push:
```powershell
git add -A
git commit -m "feat: describe change"
git push
```

> If you want to review changes before they hit Studio, push to a branch (e.g., `git push -u origin feat/my-feature`) and open a PR into `main`. Otherwise push directly to `main`.

### 2. Host (Rojo → Roblox Studio)
1. Start Rojo live sync once:
   ```powershell
   rojo serve
   ```
2. Connect the Rojo plugin in Roblox Studio to `localhost:34872`.
3. Whenever the Remote Dev pushes, pull the latest code:
   ```powershell
   git pull --rebase
   ```
   Rojo immediately detects the file changes and updates Roblox Studio.

### Optional: Hands-Free Auto-Pull (Host Only)
If the Host isn't editing code and just wants remote GitHub pushes to flow straight into Studio automatically, run:
```powershell
.\tools\host-auto-pull.ps1
```
This checks `origin/<current-branch>` every 10 seconds and runs `git pull --ff-only` **only when your local working tree is clean**. If you have local uncommitted edits or branches have diverged, it skips pulling and prints a warning instead of overwriting anything.

---

## Conflict Prevention (Especially with AI / Vibecoding)

- **Own separate files:** Keep each system in its own module under `Services/`, `Controllers/`, or `Modules/`. Avoid editing `init.server.luau` / `init.client.luau` at the same time unless wiring a new module.
- **Keep `docs/` local:** The `fwjelaa` Obsidian vault in `docs/` (334 MB) is gitignored so GitHub pushes stay fast and instant. Each developer keeps their own local copy.
- **CI checks on every push:** `.github/workflows/ci.yml` runs `stylua --check`, `selene`, and `rojo build` on GitHub so broken code gets flagged before the Host pulls.
- **Team Create safe:** Every service in `default.project.json` has `$ignoreUnknownInstances: true` and no hardcoded `Baseplate`/`Lighting` overrides, so Rojo will never wipe Studio-built maps, models, or UI.
- **Consistent formatting:** `.editorconfig`, `.gitattributes` (`eol=lf`), `stylua.toml`, `selene.toml`, `.luaurc`, and `aftman.toml` keep both devices producing identical diffs.

---

## If Both Developers Want to Test Independently

The Remote Dev can also run `rojo build -o build/Clawanime-local.rbxlx` and `rojo serve --port 34873` against a **separate local place file** (never the shared Team Create place) to test before pushing to GitHub.

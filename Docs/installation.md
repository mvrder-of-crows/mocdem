# Installation

MoC-DEM is distributed as a setup bundle containing `install.ps1`,
`startdev.ps1`, and the CLI source. Running `install.ps1` walks through
16 phases and leaves you with a fully working environment.

---

## Requirements

- Windows 10 or 11
- winget (Windows Package Manager) — detected automatically in Phase 0
- An internet connection for the initial tool downloads
- ~2 GB free disk space (more if you install LLM models)

---

## Running the installer

Open PowerShell (no admin required) and run:

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
.\install.ps1
```

By default the environment installs to `C:\MoC-DEM`. To install to a
different path, pass `-Root`:

```powershell
.\install.ps1 -Root D:\MyDev
```

The installer rewrites all internal paths automatically — the environment
is fully portable from any root.

---

## Install phases

| Phase | What happens |
|-------|-------------|
| 0     | winget detected |
| 0b    | `scaffold_versions.json` loaded; tool versions pinned |
| 1     | Non-default root detected; all paths rewritten in config.json |
| 2     | Environment variables set; `secrets/.gitignore` created; `Projects\VMs` created |
| 3     | UV downloaded and installed (pinned version) |
| 4     | Portable Python extracted; managed cpython installed via uv; DLLs added to PATH |
| 5     | Portable Git downloaded and installed |
| 6     | Git identity confirmed/set; credential storage chosen; SSH key generated |
| 7     | CLI `uv sync` — all packages installed |
| 8     | DevMCP project synced |
| 9     | VSCode — if not found in bundle, install instructions shown (warn only) |
| 10    | Claude Desktop — if not found, instructions shown (warn only) |
| 11    | `secrets/.env` template created |
| 12    | LLM — skipped if Ollama not in bundle; messaging shown |
| 13    | Elevated password — deferred if skipped; jail lock deferred message shown |
| 14    | Filesystem watcher registration attempted (admin skip acceptable) |
| 15    | Desktop shortcut prompt |
| 16    | Verifier runs all critical checks — "All critical checks passed" |

---

## Starting a session

After installation, use `startdev.ps1` to open a configured shell:

```powershell
.\startdev.ps1
```

Or double-click the desktop shortcut if you created one.

`startdev.ps1` does several things automatically:
- Sets all `MOC_DEM_*` environment variables for the session
- Adds tool directories to `PATH` (UV, Python, Git, Node if installed)
- Defines the `mcd` shell function for navigation
- Starts the filesystem watcher (updates `TREE.md` as files change)
- Syncs the Claude Desktop config (if Claude Desktop is installed)
- Runs `mocdem check` (preflight health check)
- Shows the startup banner with tool versions

### What the banner shows

```
MoC-DEM  v1.0.0   root: C:\MoC-DEM
UV 0.x.x | Python 3.12.13 | Git 2.x.x | Node 22.x.x
LLM: ollama / qwen2.5-coder:14b        <-- only if Ollama installed
```

---

## First-time checklist

After `startdev.ps1` launches successfully:

1. **`mocdem check`** — should show all checks passing (or expected WARNs for
   tools not yet installed — see [Check Codes](reference/check-codes.md))

2. **`mocdem status`** — confirms root, last check time, active projects

3. **`mocdem version`** — confirms the CLI version

4. **Set an elevated password** (recommended before any sensitive work):
   ```
   mocdem jail lock
   ```
   If no password is set, the jail lock wizard runs automatically and prompts
   you to set one.

5. **Install the LLM** (required for `mocdem learn`, `mocdem chat`):
   ```
   mocdem install llm
   mocdem llm pull qwen2.5-coder:7b
   ```

---

## Verifier

The installer's final phase runs an internal verifier that checks:

- All critical CLI source files are present
- config.json is valid
- All mandatory tool paths resolve

If "All critical checks passed" is shown, the environment is ready to use.

---

## Known limitations

- VSCode portable data mode (settings stored inside the MoC-DEM root) requires
  VSCode to be launched via `mocdem` or the startdev shell — launching it from
  the Start Menu will use the system-wide settings folder instead.
- Claude Desktop integration requires a manual restart of Claude Desktop after
  the first `startdev.ps1` run. See [Claude Desktop Integration](claude-desktop-integration.md).
- The filesystem watcher registration (Phase 14) may require admin privileges
  to register as a startup service. It still works if skipped — it just won't
  auto-start on login.

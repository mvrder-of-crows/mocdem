# Export & Snapshot

Commands for exporting the MoC-DEM environment to a distributable bundle, and
for capturing/restoring the manifest state as a snapshot.

---

## Export

`mocdem export` creates a zip (and optionally a self-extracting exe) that can
be used to bootstrap a fresh MoC-DEM environment on another machine.

### Default export (environment only — no tools, no projects)

```
mocdem export
```

Creates `Archives\MoC-DEM-all-<timestamp>.zip` containing:
- `config.json`
- `CLI\`
- `Projects\DevMCP\`
- `startdev.ps1`, `install.ps1`

Excluded automatically: `secrets\`, `Tools\UV\cache`, `Tools\Python\managed`,
`.venv`, `Logs`, `Temp`, `dist`, `build`.

### Scaffold export (minimal installer bundle)

```
mocdem export scaffold
```

Creates a minimal zip with only the scaffold projects (`DevMCP`, `_template`)
and no user projects or tools. This is what you'd share so someone else can
bootstrap their own environment.

### Scaffold export with self-extracting exe

```
mocdem export scaffold --exe
mocdem export scaffold --exe --out MyInstaller.exe
```

Produces both a `.zip` and a `.exe`. The `.exe` is a self-extracting Windows
installer that runs `install.ps1` on extraction.

### Custom output path

```
mocdem export --out C:\MyBackups\env.zip
```

### Include tools in export

```
mocdem export --with-tools                    # all tools (minus caches)
mocdem export --tools uv,git                  # selective: only UV and Git
mocdem export --with-tools --skip-tools vscode  # all tools except VSCode
```

LLM models (`Tools\LLM\models\`), UV cache, Python managed runtimes, and VM
images are always excluded regardless of flags (they are large and
machine-specific).

### Include projects in export

```
mocdem export --with-projects                 # all active projects
mocdem export --projects MyApp               # selective
mocdem export --with-projects --skip-projects TestNode  # all except TestNode
```

### Cross-platform installer (`--ape`)

```
mocdem export scaffold --ape
mocdem export scaffold --ape --out MyInstaller.com
```

Requires `mocdem jail unlock` first (elevated, interactive) — the export
aborts if `elevated.py` is ACL-locked. Re-lock afterward with
`mocdem jail lock`.

Produces a `.com` file: a single Actually Portable Executable (APE, via
`python.com`) that boots and installs identically on **Windows, Linux, and
macOS** — one archive, no per-platform builds. Rename to `.exe` on Windows if
preferred; on Linux/macOS, `chmod +x` and run directly.

**Per-platform launcher set (Step 35).** The `.com` embeds one universal
archive, but `install.py` resolves the real target platform once at
extraction time and writes **only** that platform's launcher files to disk —
nothing for another platform ever touches the extracted tree:

| Target platform | Launcher files written |
|---|---|
| Windows | `startdev.ps1`, `MoC-DEM.bat`, `watcher_start.bat` |
| Linux | `startdev.sh`, `MoC-DEM.desktop` |
| macOS | `startdev.sh`, `MoC-DEM.command` |

`MoC-DEM.desktop` and `MoC-DEM.command` are new artifacts introduced by Step
35 (closing BUG-116) — a double-click entry point for Linux/macOS matching
what `MoC-DEM.bat` already provided on Windows. If you've extracted a `.com`
built before Step 35, you won't have these; re-extract a current build to
get them. `mocdem check`'s W000 (winget) row is **omitted entirely** on
non-Windows targets — no PASS/WARN/N-A row, no trace in the table at all,
and `winget` is never invoked. winget is Windows-only infrastructure with
no equivalent concept on Linux/macOS, so any row for it — even "N/A" —
would misrepresent something that doesn't apply as something that was
checked and found absent.

See [Installation](../installation.md#linux--macos-ape-installer) for the
Linux/macOS install walkthrough.

### `--with-history` / `--continuity`

```
mocdem export scaffold --with-history
mocdem export scaffold --ape --with-history
```

`mocdem export scaffold` is a **clean fresh-install path by default**
(BUG-112): this host's own `Bugs.json`, `Logbook.md`, and `SESSION_BRIEF.md`
are excluded, since bugs marked "fixed" in them were only ever verified on
the original host, and `Logbook.md` alone can be several MB. Pass
`--with-history` (alias `--continuity`) to opt back into the old
continuity-snapshot behaviour — bundling those three files in — for a
handoff/backup to yourself rather than a distribution export meant for
someone else's machine. `mocdem handoff` (Step 32) and
`mocdem snapshot`/`restore` (Step 26) are untouched by this flag entirely;
continuity is their whole point regardless.

---

## Snapshot & Restore

`mocdem snapshot` captures the current manifest state (config, tool manifests,
project registrations) to a zip archive. It is lighter than a full export — it
captures state, not tool binaries.

### Take a snapshot

```
mocdem snapshot
mocdem snapshot --out Archives\my-snapshot.zip
```

The snapshot archive contains:
- `config.json`
- `Tools\manifests\**` (all tool and project-type manifests)
- `Projects\*\.mocdem` registration files
- `SESSION_BRIEF.md`, `Bugs.json`, current roadmap step files
- Last 200 lines of `Logbook.md` (informational only)

### Verify a snapshot (diff only, no restore)

```
mocdem restore --verify Archives\my-snapshot.zip
```

Shows which files differ between the snapshot and the current state. No
changes are made.

### Restore from a snapshot

```
mocdem restore Archives\my-snapshot.zip
mocdem restore Archives\my-snapshot.zip --force   # skip confirmation
```

Overwrites current config and manifests with the snapshot's versions.
Re-installs any tools whose manifests are present in the snapshot but whose
executables are missing.

**Note:** The restore only covers manifest-state — it does not restore tool
binaries, project source code, or LLM models. Use a full `mocdem export` for
a complete environment backup.

---

## Handoff

`mocdem handoff` generates a self-contained bundle for handing off work to a
new agent or collaborator.

```
mocdem handoff
mocdem handoff --format zip
mocdem handoff --format prompt
mocdem handoff --out C:\MoC-DEM\Temp\my-handoff
```

| Format | Output |
|--------|--------|
| `md` (default) | Directory with `handoff.md` + supporting files |
| `zip` | Same directory, archived to `.zip` |
| `prompt` | Condensed agent-ready text printed to stdout |

The bundle contains: `handoff.md` (structured state doc), `SESSION_BRIEF.md`,
the active step file, `bugs-open.json`, `git-status.txt`, `logbook-tail.md`.

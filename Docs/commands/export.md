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

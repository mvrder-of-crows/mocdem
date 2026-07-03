# Step 26 — Environment Snapshot + Restore

## Status
DONE

## Implementation notes (2026-07-01)
Built exactly to v1 scope (manifest-only, per the Recommendation below).

- `CLI/src/mocdem/snapshot.py` — new module: `snapshot()`, `verify()`,
  `restore()`, plus shared `_iter_snapshot_targets()` mapping every archived
  entry to its live destination path.
- `CLI/src/mocdem/cli.py` — registered `mocdem snapshot [--out]` and
  `mocdem restore <path> [--verify] [--force] [--no-install]`.
- Archive layout matches the spec exactly: `snapshot.json`,
  `config.json`, `tools/manifests/**` (flat tool manifests + nested
  `project-types/*.json` both fall under the same rglob), `projects/registry/**`
  (`.mocdem` files), `state/SESSION_BRIEF.md`, `state/Bugs.json`,
  `state/roadmap/*.md`, `state/logbook-tail.md` (last 200 lines, informational
  only — never diffed or restored, since Logbook.md is append-only and a
  stale tail would lose history rather than recover it).
- `restore()` maps each flat `tools/manifests/<name>.json` entry to a
  re-install call (`install_tool.run(name)`); `project-types/` manifests are
  excluded since they describe scaffolding, not an installable binary.
  Confirms once before any overwrite unless `--force`.
- `verify()` is read-only: sha256-compares each archived file against its
  live counterpart, reports UNCHANGED/CHANGED/MISSING. Never writes.

**Real bug found and fixed during live verification (not unit tests):**
roadmap step files were captured via `f.read_text()` + `zf.writestr()`,
which silently normalizes CRLF → LF on read. Every other entry uses
`zf.write()` (raw bytes). Unit tests with synthetic single-line files never
exercised this, but a live `mocdem snapshot` against the real CRLF-encoded
roadmap files followed by `mocdem restore --verify` showed all 33 roadmap
files as CHANGED despite zero real changes. Fixed by switching roadmap
capture to `zf.write()` for byte-for-byte consistency with the rest of the
archive. Re-verified live: 90/90 files UNCHANGED.

Verified: `CLI/tests/test_snapshot.py` (12 tests — snapshot creation,
verify unchanged/changed/missing/read-only, restore file-writing +
tool-name extraction + mocked install + overwrite confirmation + missing
snapshot handling). Full suite: 913 passed, 3 skipped, 0 failed. `ruff
check .`: all checks passed. Live: `mocdem snapshot` → 90 files captured;
`mocdem restore --verify` → 90/90 unchanged.

## Depends on
Step 19 (manifest platform resolver) — recommended. Steps 20–23 — useful but
not required. Can be built before the platform agnosticism steps if needed.

## What this step covers
A `mocdem snapshot` command that captures the full environment state into a
single portable archive, and a `mocdem restore` command that rebuilds or
verifies an environment from that archive. This makes the portability promise
concrete: you can move a MoC-DEM environment to a new machine, hand it to
another agent, or roll back to a known-good state.

## Scope decision (must confirm before building)
Two modes — pick one for v1:

**Manifest-only snapshot** (lightweight):
- Captures config.json, all tool manifests, project .mocdem files,
  SESSION_BRIEF.md, Bugs.json, roadmap step files, Logbook tail.
- Restore downloads and re-installs tools from scratch using saved manifests.
- Small archive (~KB). Requires internet on restore. Fast to create.

**Full binary snapshot** (heavy):
- Everything in manifest-only plus the actual tool binaries (Tools/ directory).
- Restore is fully offline — unzip and go.
- Large archive (GBs). Slow to create. Truly portable to air-gapped machines.

**Recommendation:** v1 = manifest-only. Add `--include-binaries` flag in v2.

## New commands
```
mocdem snapshot [--out <path>]       -- create snapshot archive
mocdem restore <snapshot_path>       -- rebuild from snapshot
mocdem restore --verify <snapshot>   -- diff current state vs snapshot (no changes)
```

## Snapshot archive format
A single `.zip` named `moc-dem-snapshot-<timestamp>.zip` containing:
```
snapshot.json          -- metadata: version, timestamp, os, root path at capture time
config.json            -- full config
tools/manifests/       -- all tool manifests (user + project-type)
projects/registry/     -- one .mocdem file per project (type + metadata)
state/SESSION_BRIEF.md
state/Bugs.json
state/roadmap/         -- all step files
state/logbook-tail.md  -- last 200 lines of Logbook.md
```

## Files to touch
- `CLI/src/mocdem/snapshot.py` — new module
- `CLI/src/mocdem/cli.py` — register `snapshot` and `restore` commands
- `CLI/src/mocdem/observer.py` — log snapshot/restore actions

## Implementation detail

### snapshot()
```python
import zipfile, json
from datetime import datetime
from pathlib import Path

def snapshot(cfg: dict, out: Path | None = None) -> Path:
    ts = datetime.now().strftime("%Y%m%dT%H%M%S")
    out = out or Path(cfg["paths"]["root"]) / "Archives" / f"moc-dem-snapshot-{ts}.zip"
    out.parent.mkdir(parents=True, exist_ok=True)

    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as zf:
        # metadata
        meta = {"version": "1.0", "timestamp": ts, "captured_root": cfg["paths"]["root"]}
        zf.writestr("snapshot.json", json.dumps(meta, indent=2))
        # config
        zf.write(Path(cfg["paths"]["root"]) / "config.json", "config.json")
        # tool manifests
        manifests_dir = Path(cfg["paths"]["tools"]) / "manifests"
        for f in manifests_dir.rglob("*.json"):
            zf.write(f, f"tools/manifests/{f.relative_to(manifests_dir)}")
        # project .mocdem files
        projects_dir = Path(cfg["paths"]["projects"])
        for f in projects_dir.rglob(".mocdem"):
            zf.write(f, f"projects/registry/{f.relative_to(projects_dir)}")
        # state files
        for rel in ("SESSION_BRIEF.md", "Bugs.json"):
            p = Path(cfg["paths"]["root"]) / rel
            if p.exists():
                zf.write(p, f"state/{rel}")
        # roadmap
        roadmap = Path(cfg["paths"]["root"]) / "Docs" / "development" / "roadmap"
        for f in roadmap.glob("*.md"):
            zf.write(f, f"state/roadmap/{f.name}")
        # logbook tail
        logbook = Path(cfg["paths"]["root"]) / "Logbook.md"
        if logbook.exists():
            lines = logbook.read_text(encoding="utf-8").splitlines()
            zf.writestr("state/logbook-tail.md", "\n".join(lines[-200:]))

    return out
```

### restore(snapshot_path, verify_only=False)
1. Unzip to a temp directory.
2. Read `snapshot.json` metadata.
3. If `verify_only`: diff each captured file against the current environment,
   report mismatches without making changes.
4. If restoring:
   - Copy config.json, manifests, .mocdem files into place.
   - Run `mocdem install <tool>` for each tool in the manifests (manifest-only mode).
   - Copy state files (SESSION_BRIEF.md, Bugs.json, roadmap step files).
   - Log the restore action.

### Safety
- `restore` never overwrites a file without the user confirming (prompt or
  `--force` flag).
- `restore --verify` is always read-only — safe to run at any time.

## Done criteria
- `mocdem snapshot` creates a valid `.zip` in `Archives/`.
- `mocdem restore --verify <snapshot>` diffs correctly against the current state.
- `mocdem restore <snapshot>` restores manifests and state files.
- Unit tests cover: snapshot creation (mock filesystem), verify diff (file present
  vs missing vs changed), and restore (mock install calls).
- `run_tests` + `run_ruff_check` pass.

# Step 32 — Agent Handoff Bundles

## Status
TODO

## Depends on
Step 30 (self-audit dashboard) — recommended (shares data sources).
No hard dependency — can be built any time after Step 5 (logbook/session).

## What this step covers
A `mocdem handoff` command that packages the current work state into a
self-contained handoff bundle: everything a fresh agent needs to pick up
exactly where the previous one left off, with no ambiguity and no archaeology.

Currently, agent handoffs are manual — a human reads SESSION_BRIEF.md, the
active step file, recent Logbook entries, and Bugs.json, then writes a
briefing prompt by hand. This command automates that entirely.

## New command
```
mocdem handoff                      -- write handoff bundle to Temp/handoff-<ts>/
mocdem handoff --out <path>         -- write to a specific directory
mocdem handoff --format md          -- single markdown file (default)
mocdem handoff --format zip         -- archive for sharing
mocdem handoff --format prompt      -- print a ready-to-paste agent prompt to stdout
```

## Bundle contents

### handoff.md (the core document)
```markdown
# MoC-DEM Agent Handoff — 2026-06-26T14:32:00

## Environment
Root: C:\MoC-DEM
Version: 1.0.0
Health: 26/26 checks passed (2 warnings — see below)

## Active Work
Step 16 — Model picker (TODO)
Step file: Docs\development\roadmap\step-16-model-picker.md

Open decision pending: does mid-chat model switch persist to config.json
or stay session-only? User has not confirmed. Default is session-only.

## Open Bugs (6)
MEDIUM: BUG-74 (install), BUG-79 (manifests), BUG-81 (git passthrough)
LOW:    BUG-70 (mcp_server), BUG-37 (llm), BUG-59 (chat flake)

## Warnings
W006: Go/Rust/npm env vars not set in shell
W011: mcp_server.py not ACL-locked (intentional — see SESSION_BRIEF)

## Recent Activity (last 10 Logbook entries)
[entries here]

## Changed Files (git status)
Projects\Playman\   — 3 uncommitted changes
Projects\OlympicArena\ — 1 uncommitted change

## Failing Tests
None (last run: 669 passed, 3 skipped — 2026-06-26)

## Known Blockers
- Step 16 cannot start until model-switch persistence decision is confirmed.

## Next Action
Start Step 16 (model picker). Read step-16-model-picker.md first.
Confirm model-switch persistence scope with user before writing any code.

## Agent Rules (mandatory)
[condensed version of SESSION_BRIEF agent rules]
```

### Included files
```
handoff-<ts>/
  handoff.md              -- the core document above
  SESSION_BRIEF.md        -- full current session brief
  step-16-model-picker.md -- the active step file (only the active one)
  bugs-open.json          -- open bugs only, extracted from Bugs.json
  git-status.txt          -- output of git status for each dirty project
  logbook-tail.md         -- last 50 Logbook entries
```

## Implementation

```python
# CLI/src/mocdem/handoff.py

def generate(cfg: dict, out_dir: Path | None = None, fmt: str = "md") -> Path:
    ts = datetime.now().strftime("%Y%m%dT%H%M%S")
    out = out_dir or Path(cfg["paths"]["temp"]) / f"handoff-{ts}"
    out.mkdir(parents=True, exist_ok=True)

    state = _collect_state(cfg)   # gathers all data sources
    _write_handoff_md(state, out / "handoff.md")
    _write_supporting_files(state, out)

    if fmt == "zip":
        import shutil
        shutil.make_archive(str(out), "zip", str(out))
        return out.with_suffix(".zip")

    return out

def _collect_state(cfg: dict) -> dict:
    return {
        "brief": _read_session_brief(cfg),
        "active_step": _read_active_step(cfg),
        "open_bugs": _read_open_bugs(cfg),
        "warnings": _run_check_warnings(cfg),
        "logbook_tail": _read_logbook_tail(cfg, n=50),
        "dirty_projects": _git_status_all(cfg),
        "last_test_run": _read_last_test_run(cfg),
    }
```

The `--format prompt` mode prints a condensed version of `handoff.md` formatted
as a system prompt for direct pasting into a new agent conversation. It includes
the three-line TL;DR at the top: environment root, active step, and next action.

## Files to touch
- `CLI/src/mocdem/handoff.py` — new module
- `CLI/src/mocdem/cli.py` — register `handoff` command
- `CLI/src/mocdem/observer.py` — log handoff generation
- `Projects/DevMCP/mcp_server.py` — add `generate_handoff` DevMCP tool so
  agents can trigger a handoff from the MCP layer. Staged-file workflow.

## Done criteria
- `mocdem handoff` produces a directory with all listed files.
- `mocdem handoff --format zip` produces a shareable archive.
- `mocdem handoff --format prompt` prints a clean agent prompt to stdout.
- The active step file is included (only the active one — not the full roadmap).
- Dirty project git status is included for each project with uncommitted changes.
- Unit tests cover `_collect_state()` (mocked sources) and `_write_handoff_md()`
  (assert required sections present).
- `run_tests` + `run_ruff_check` pass.

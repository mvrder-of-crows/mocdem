# Step 30 — Self-Audit Dashboard

## Status
TODO

## Depends on
Step 27 (contract test suite) — recommended. Steps 19–25 — not required,
but a cleaner environment makes the dashboard more meaningful.

## What this step covers
Extend `mocdem status` into a proper instrument panel — a pilot's at-a-glance
view of environment health. Currently `mocdem status` gives a basic snapshot.
After this step it presents a structured dashboard covering every dimension
an operator or agent needs before starting work.

## Dashboard sections

```
MoC-DEM Status Dashboard
=========================
  Active step      Step 16 — Model picker (TODO)
  Step file        Docs\development\roadmap\step-16-model-picker.md

  Open bugs        6 total
    CRITICAL         0
    MEDIUM           3  (BUG-74, BUG-79, BUG-81)
    LOW              3  (BUG-70, BUG-37, BUG-59)

  Lock state
    jail.json        LOCKED
    elevated.py      LOCKED
    mcp_server.py    UNLOCKED  ⚠ (W011 — known, intentional)

  Installed tools  13  (git, python, uv, node, go, rust, deno, godot,
                        qemu, sqlite, postgresql, racket, ollama)
  LLM status       ollama — NOT RUNNING  (run mocdem llm serve)

  Projects         9 active, 3 archived
    Dirty (uncommitted)   Playman, OlympicArena
    Missing devtools      Expotest

  Failing checks   W006 (env vars), W011 (mcp_server lock)

  Session brief    Last updated 2026-06-25 (1 day ago)
  Logbook          8.4 MB  (last entry: 3h ago)
```

## New checks to add

### Stale session brief warning
If `SESSION_BRIEF.md` last-modified time is > 24h and there are open bugs or
an active step, warn that the brief may be stale.

### Dirty projects
For each project under `Projects/`, run `git status --porcelain` (using the
jailed git binary). Report projects with uncommitted changes. Skip projects
with no git repo without warning.

### Missing devtools
Check each project for `SESSION_BRIEF.md`, `heartbeat.json`, and
`src/devtools/bugs/` presence. Flag missing ones.

### LLM status inline
Pull the existing `llm.status()` result into the dashboard as a single line
rather than requiring a separate `mocdem llm status` call.

## Implementation

Extend `CLI/src/mocdem/status.py` (or create it if the current `status`
command is inline in `cli.py`). The dashboard renderer is a function that
collects all sections, formats them in aligned columns using `rich.table` or
`rich.panel`, and prints to console.

Each section is a separate function so it can be tested independently and
so future sections can be added without touching the renderer.

```python
def _section_active_step(cfg) -> dict: ...
def _section_bugs(cfg) -> dict: ...
def _section_lock_state(cfg) -> dict: ...
def _section_tools(cfg) -> dict: ...
def _section_llm(cfg) -> dict: ...
def _section_projects(cfg) -> dict: ...
def _section_checks(cfg) -> dict: ...
def _section_brief_logbook(cfg) -> dict: ...

def render_dashboard(cfg) -> None:
    sections = [
        _section_active_step(cfg),
        _section_bugs(cfg),
        _section_lock_state(cfg),
        _section_tools(cfg),
        _section_llm(cfg),
        _section_projects(cfg),
        _section_checks(cfg),
        _section_brief_logbook(cfg),
    ]
    # render with rich
```

## Files to touch
- `CLI/src/mocdem/status.py` — create or significantly extend
- `CLI/src/mocdem/cli.py` — update `status` command to call `render_dashboard()`
- `Projects/DevMCP/mcp_server.py` — update `get_status` DevMCP tool to return
  the dashboard data as structured JSON (not just a text blob). Staged-file
  workflow.

## Done criteria
- `mocdem status` renders all eight sections cleanly.
- Dirty project detection works against real git repos in `Projects/`.
- Stale session brief warning fires correctly.
- Missing devtools detection covers SESSION_BRIEF.md, heartbeat.json,
  and src/devtools/bugs/.
- Each section function is unit-tested independently (mocked filesystem/git).
- `run_tests` + `run_ruff_check` pass.

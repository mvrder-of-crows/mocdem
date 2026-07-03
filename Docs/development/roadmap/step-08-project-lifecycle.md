# Step 08 — Project Lifecycle

## Status
DONE (partial — node scaffold wrong dir BUG-21, set-run/set-tool-cwd clear BUG-23/25, cwd double-nest BUG-24; see TEST_LOG)

## Depends on
Step 06 complete — python + node manifests exist.
Step 07 complete — Node installed.

## What this step covers
Creating, scanning, syncing, cleaning, and running projects. Both Python and
Node projects. Per-project run overrides and tool cwd overrides. Package
installation into projects.

## Test environment
C:\MoC-DEM\Archives\MoC-DEM-Test (booted via startdev.ps1)

## Commands / actions tested

### mocdem init (Python)
- [ ] mocdem init TestPy                  → Python project scaffolded in Projects\TestPy\
- [ ] Projects\TestPy\.mocdem exists with type=python
- [ ] Projects\TestPy\pyproject.toml exists
- [ ] mocdem status → TestPy listed as active project
- [ ] mocdem init TestPy                  → error: project already exists

### mocdem init (Node)
- [ ] mocdem init TestNode --type node    → Node project scaffolded in Projects\TestNode\
- [ ] Projects\TestNode\.mocdem exists with type=node
- [ ] Projects\TestNode\package.json exists

### mocdem create (alias)
- [ ] mocdem create python TestPy2        → same as init, Python project
- [ ] mocdem create next-app TestNext     → Next.js scaffolded (requires node manifest)
- [ ] Clean up TestPy2 and TestNext after confirming

### mocdem scan
- [ ] mocdem scan                         → scans all active projects
- [ ] mocdem scan TestPy                  → scans one project (positional)
- [ ] mocdem scan --in TestPy             → preferred targeting pattern
- [ ] Output shows any drift or missing files
- [ ] mocdem scan nonexistent             → clear error

### mocdem sync
- [ ] Delete TestPy\.venv manually
- [ ] mocdem sync TestPy                  → venv rebuilt
- [ ] mocdem sync --in TestPy --type python → force python sync
- [ ] mocdem sync                         → syncs all active projects
- [ ] mocdem sync --in TestNode --type node → npm install runs

### mocdem install (package into project)
- [ ] mocdem install requests --in TestPy      → uv add runs, requests in pyproject.toml
- [ ] mocdem install pytest --in TestPy        → added
- [ ] mocdem install axios --in TestNode       → npm install axios runs
- [ ] mocdem install nonexistent --in TestPy   → pip/uv error surfaced cleanly

### mocdem clean
- [ ] mocdem clean TestPy                 → .venv, __pycache__, dist, build removed
- [ ] mocdem clean --in TestNode          → node_modules, dist, build removed
- [ ] mocdem clean --all                  → all active projects cleaned
- [ ] mocdem sync after clean to restore venvs

### mocdem run
- [ ] Add a simple print("hello") to TestPy entry point
- [ ] mocdem run TestPy                   → runs entry point, output shown
- [ ] mocdem run --in TestPy              → preferred targeting pattern
- [ ] mocdem run TestNode                 → npm start (or node src/index.js)
- [ ] mocdem run nonexistent              → clear error

### mocdem set-run
- [ ] mocdem set-run TestPy "python -m pytest" → override set in .mocdem
- [ ] mocdem run TestPy                   → runs pytest instead of default entry
- [ ] mocdem set-run TestPy ""            → override cleared
- [ ] mocdem run TestPy                   → back to default entry point
- [ ] mocdem set-run TestPy "python main.py" --cwd src → cwd override set

### mocdem set-tool-cwd
- [ ] mocdem set-tool-cwd python subfolder --in TestPy → tool_cwd set in .mocdem
- [ ] mocdem set-tool-cwd python "" --in TestPy        → cleared

### mocdem verify project
- [ ] mocdem verify project TestPy        → health confirmed, [VERIFY] logged
- [ ] mocdem verify project TestNode      → health confirmed

## Done criteria
Python and Node projects init, scan, sync, clean, and run correctly.
Package installation works for both runtimes. Run overrides and tool cwd
overrides apply and clear cleanly. All targeting patterns (positional, --in)
work identically.

# Step 04 — Config & Environment

## Status
DONE (partial — load-env has 3 bugs, see TEST_LOG and SESSION_BRIEF)

## What this step covers
All config subcommands (show, get, set, validate, edit), env subcommands
(show, check), load-env, and the ignore system for suppressing check warnings.
None of these depend on LLM or manifests.

## Test environment
C:\MoC-DEM\Archives\MoC-DEM-Test (booted via startdev.ps1)

## Commands / actions tested

### mocdem config show
- [ ] Prints full config.json as formatted JSON
- [ ] All paths reflect test root (MoC-DEM-Test, not C:\MoC-DEM)

### mocdem config get
- [ ] mocdem config get paths.root         → C:\MoC-DEM\Archives\MoC-DEM-Test
- [ ] mocdem config get tools.uv.exe       → path to uv.exe
- [ ] mocdem config get tools.llm.framework → ollama
- [ ] mocdem config get meta.version       → 1.0.0
- [ ] mocdem config get nonexistent.key    → error message, exit 1

### mocdem config set
- [ ] mocdem config set learning.depth ADVANCED   → updated, confirmed via config get
- [ ] mocdem config set learning.enabled true      → bool coercion confirmed
- [ ] Attempt to set protected key (paths.root)    → rejected with clear message
- [ ] Reset: mocdem config set learning.depth INTERMEDIATE

### mocdem config validate
- [ ] Runs and prints pass/fail table
- [ ] All paths resolve → all PASS
- [ ] Introduce bad path manually in config.json → validate catches it → fix it back

### mocdem config edit
- [ ] Opens config.json in editor (notepad fallback)
- [ ] Reminder to run config validate shown after editor closes

### mocdem env show
- [ ] Lists all MOC_DEM_* env vars with current values
- [ ] UV_DATA_DIR, UV_CACHE_DIR, UV_PYTHON_INSTALL_DIR, TMP, TEMP all shown

### mocdem env check
- [ ] All required vars set → passes
- [ ] Reports any missing vars clearly

### mocdem load-env
- [ ] secrets/.env is empty template → runs without error
- [ ] Add KEY=VALUE to secrets/.env → run load-env → confirm var is in session
- [ ] Var is in-memory only (not persisted after session)
- [ ] Clean up: remove test entry from .env

### mocdem ignore
- [ ] mocdem ignore list          → empty (nothing ignored)
- [ ] mocdem ignore add W008      → W008 added
- [ ] mocdem ignore list          → W008 shown
- [ ] mocdem check                → W008 not shown in table
- [ ] mocdem check --all          → W008 shown with SKIP status
- [ ] mocdem ignore add W007 W010 → multiple added at once
- [ ] mocdem ignore remove W008   → W008 removed
- [ ] mocdem ignore list          → W007, W010 remain
- [ ] mocdem ignore clear         → list empty
- [ ] mocdem check                → all warnings visible again

## Done criteria
All config keys readable and settable. Protected keys blocked. Validate
catches bad paths. Env vars verified. load-env injects secrets correctly.
Ignore system suppresses and restores warnings accurately.

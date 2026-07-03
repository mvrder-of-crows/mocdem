# TEST_LOG
> One entry per command tested. Updated as we walk the roadmap.
> Format: command → output → verdict → notes

---

## Step 01 — Core Health Commands (Walk-and-Test — Session 2026-06-06)

### `mocdem check` (retest)
**Command:** `mocdem check`
**Output:** 15/15 checks passed. W011 (LLM framework) WARN. All others PASS.
**Verdict:** ✅ Pass
**Notes:**
- **Manifest-driven loop confirmed:** `_load_manifests()` reads every `*.json` from `Tools/manifests/`, sorted by `check_code`. No tool names exist in `check.py` — adding a new tool just drops a manifest file, zero code changes needed.
- **Hard-fail vs warn confirmed:** Mandatory tools (Python, uv, Git — `"mandatory": true` in manifest) are always checked; failure = FAIL (red). Optional tools (vscode, sqlite3, node) are only checked if their exe exists on disk; failure = WARN (yellow). `W-` prefix = warn-level, `E_` prefix = hard fail.
- **`E_WINGET` is a special early hard-fail:** Checked before the table renders. If winget is missing, `run()` returns `False` immediately — no further checks run. Everything else depends on the install system winget powers.
- **Optional tool behaviour:** Non-mandatory tools are silently skipped if not installed. If installed but broken → WARN, not FAIL.
- **`ignored_warnings` suppression:** `ignore_mod.list_ignored()` loads the ignore list from config. Ignored codes render as `SKIP (ignored)` and are excluded from the pass/fail count. `--all` flag bypasses the list.
- **ACL-locked root-of-trust files (W012-W015):** jail.json, mcp_server.py, elevated.py checked for both `icacls /deny` and `attrib +R`. Either method counts as locked.
- **W011 LLM WARN:** Ollama exe not present — expected. Marked `optional=True`, scores as WARN not FAIL.
- **`auto_heal`:** LLM `models_dir` is silently created if missing (`mkdir` with `exist_ok=True`). Only structural heals run here — no tool installs.
- **State update:** `config.state.last_check` written at end of every `check` run — this is what `mocdem status` reads for its `Last check` timestamp.

---

### `mocdem check` — Bug fix: W??? codes on sqlite3 and vscode
**Discovered during:** step-01 walk-and-test (this session)
**Root cause:** `add-tool --exe` manifest template omits `check_code` field. `check.py` falls back to `m.get("check_code", "W???")` for display and `"W999"` for sort. Result: custom-installed tools show `W???` in Code column and sort to the bottom.
**Fix:** Added `"check_code": "W004"` to `sqlite3.json`, `"check_code": "W005"` to `vscode.json`.
**Retest:** ✅ Both now show correct codes in correct position. 15/15 still pass.
**Follow-up needed:** Fix `add-tool --exe` manifest template to auto-assign next available `W` code so future custom tools don't land with `W???`.

---

**Output:** All 5 sections rendered — Projects, Version Pins, Secrets, Environment, Running Processes.
**Verdict:** ✅ Pass
**Notes:**
- All 5 projects listed. Calculator path truncated — cosmetic column width limit only.
- `Last check` timestamp (19:14:32) matches `config.state.last_check` — live, not hardcoded.
- `Last session: never` — `config.state.last_session` is null, session tracking not yet active. Expected.
- No section missing, no silent errors.

---


**Command:** `mocdem version`
**Output:** `MoC-DEM v1.0.0`
**Verdict:** ✅ Pass
**Notes:** Matches `config.meta.version = "1.0.0"`. Single source of truth confirmed — no hardcoding.

---

## Step 01 — Core Health Commands

### `mocdem version`
**Command:** `mocdem version`
**Output:** `MoC-DEM v1.0.0`
**Verdict:** ✅ Pass
**Notes:** Matches `config.meta.version` exactly. CLI is reading from the single source of truth in `config.json` — not hardcoded.

---

### `mocdem status`
**Command:** `mocdem status`
**Output:**
```
MoC-DEM Status
2026-06-06 10:15:47

Projects
  Name          Type          Last Modified     Path
  DevMCP        python        2026-06-06        C:\MoC-DEM\Projects\DevMCP
  JStut         node          2026-06-06        C:\MoC-DEM\Projects\JStut
  Test          python        2026-06-06        C:\MoC-DEM\Projects\Test
  MyApp         expo          2026-06-06        C:\MoC-DEM\Projects\MyApp
  Calculator    python        2026-06-06        C:\MoC-DEM\Projects\Calculat…

Version Pins
  Global: all tools using env defaults.
  Per-project: no overrides set.

Secrets
  No secrets loaded.

Environment
  Root                        C:\MoC-DEM
  Config updated              2026-06-06 00:00:00
  Last check                  2026-06-06 09:38:43
  Last session                never

Running Processes
  No MoC-DEM processes running.
```
**Verdict:** ✅ Pass
**Notes:** All 5 sections present. `Last check` timestamp matches `config.state.last_check`. `Last session: never` — `config.state.last_session` is null, session tracking not yet active. Calculator path truncated in display (cosmetic only). No silent errors.

---

### `mocdem doctor`
**Command:** `mocdem doctor`
**Output:**
```
MoC-DEM Doctor
Root: C:\MoC-DEM
Time: 2026-06-06 10:22:17

Tools
  Tool            Version                                     Path
  Python          Python 3.12.9                               C:\MoC-DEM\Too…
  UV              uv 0.11.16 (135a36367 2026-05-21            C:\MoC-DEM\Too…
                  x86_64-pc-windows-msvc)
  Git             git version 2.54.0.windows.1                C:\MoC-DEM\Too…
  Node.js         v24.16.0                                    C:\MoC-DEM\Too…
  npm             11.13.0                                     C:\MoC-DEM\Too…

Disk Usage
Error during doctor: 'cache'
```
**Verdict:** ❌ Fail (partial — Tools section passes, Disk Usage onward never runs)
**Notes:**
- Tools section clean. All 5 tools found, versions are real not hardcoded, paths all inside jail.
- Python version mismatch: doctor reports `3.12.9`, `config.tools.python.version` says `3.14`. Config has wrong version pinned — actual binary is 3.12.9.
- Crash is a `KeyError` in `doctor.py` Disk Usage section. Code references `cfg["tools"]["node"]["cache"]` but the correct key in `config.json` is `cache_dir`. One wrong key name kills the entire rest of the command (Disk Usage, Projects, Cache Health, Health Score all never render).

**Fix needed — `C:\MoC-DEM\CLI\src\mocdem\doctor.py`:**
- Line: `("npm Cache", Path(cfg["tools"]["node"]["cache"]))`
- Change `"cache"` → `"cache_dir"` to match the actual config key
- Same key is used again in the Cache Health section — audit that section too before closing the fix
- Also correct `config.tools.python.version` from `3.14` → `3.12.9` to match the actual installed binary

**Retest:** ✅ Confirmed fixed — 2026-06-06 10:27:36. All sections now render cleanly. See retest notes below.

**Retest output summary:**
- Tools: all 5 present, 100% health score
- Disk Usage: all 9 locations reported with real sizes and file counts. Total 3964.6 MB.
- Active Projects: DevMCP, Test, MyApp healthy. JStut and Calculator flagged `needs sync` (no node_modules / no .venv) — accurate, not a bug.
- Cache Health: UV cache OK (120 MB). npm cache flagged large at 980 MB — real data, not hardcoded.
- Health Score: 100% (5/5)

#### ✅ Fix verified — 2026-06-06
**Changes made:**
1. `doctor.py` Disk Usage — `cfg["tools"]["node"]["cache"]` → `cfg["tools"]["node"]["cache_dir"]`
2. `doctor.py` Cache Health — same wrong key, same fix
3. `config.json` `tools.python.version` — `"3.14"` → `"3.12.9"` (matched to actual binary)

**Retest output:**
```
MoC-DEM Doctor
Root: C:\MoC-DEM
Time: 2026-06-06 10:25:32

Tools
  Python    Python 3.12.9
  UV        uv 0.11.16 (135a36367 2026-05-21 x86_64-pc-windows-msvc)
  Git       git version 2.54.0.windows.1
  Node.js   v24.16.0
  npm       11.13.0

Disk Usage
  Tools/UV       184.5 MB    3098 files
  Tools/Python   332.7 MB   15500 files
  Tools/Git      781.4 MB   19010 files
  Tools/Node    1322.8 MB   52328 files
  UV Cache       120.0 MB    3097 files
  npm Cache      980.0 MB    6961 files
  npm Global     242.7 MB   43425 files
  Temp             0.3 MB     551 files
  Archives         0.2 MB       2 files
  TOTAL         3964.6 MB

Active Projects
  DevMCP      python   56.7 MB    OK
  JStut       node      0.2 MB    needs sync
  Test        python    0.1 MB    OK
  MyApp       node    291.7 MB    OK
  Calculator  python    0.0 MB    needs sync

Cache Health
  UV cache OK (120.0 MB)
  npm cache is large (980 MB) -- consider: npm cache clean --force

Environment Health Score: 100% (5/5 tools present)
```
**Verdict:** ✅ Pass — all five sections render, no errors, health score 100%.

---

### `mocdem check`
**Command:** `mocdem check`
**Output:** 17/17 checks passed. W011 (LLM framework) — WARN. All others PASS.
**Verdict:** ✅ Pass
**Notes:**
- 17 checks total. All pass. W011 (LLM framework) soft WARN — ollama not running, expected.
- Hard fail vs warn confirmed: W-prefixed codes are warnings, still score as passed. No hard fails present.
- Root-of-trust files (jail.json, mcp_server.py, elevated.py) confirmed ACL-locked — W012–W015.
- Only DevMCP checked for project health in preflight (W010), not all active projects.
- `ignored_warnings` suppression tested: added W011 to `config.check.ignored_warnings`, reran — W011 showed `SKIP (ignored)`, score adjusted to `16/17, 1 ignored`, `--all` flag available to override. Config restored to `[]` after test.

---

### `mocdem verify` (no args)
**Command:** `mocdem verify`
**Output:** `Error: Missing argument 'SCOPE'.`
**Verdict:** ✅ Pass
**Notes:** Errors cleanly with usage hint and `--help` pointer. No crash, no silent failure.

---

### `mocdem verify config`
**Command:** `mocdem verify config`
**Output:** 22/22 passed. All config sections and every path in `config.paths` resolved to a real location.
**Verdict:** ✅ Pass
**Notes:** Targeted config verification — confirms config.json loads and all declared paths exist on disk.

---

### `mocdem verify tools`
**Command:** `mocdem verify tools`
**Output:** 6/6 passed. Python, UV, Git, Node, npm, VSCode all respond.
**Verdict:** ✅ Pass
**Notes:** Each tool invoked live — not just path-checked. Confirms binaries actually respond.

---

### `mocdem verify project DevMCP`
**Command:** `mocdem verify project DevMCP`
**Output:** 6/6 checks pass, then crash on summary print.
**Verdict:** ✅ Pass
**Notes:**
- All 6 project checks pass: `.mocdem` manifest present and valid, directory exists, registered in config, `.venv` present, python responds.
- Crash was a `UnicodeEncodeError` — verify.py printed `→` (`\u2192`) in the success summary. Windows legacy console uses cp1252 encoding which doesn't include that character. Rich's renderer crashed trying to write it.
- This was a display-layer bug only. The actual verification logic was completing successfully.

**Fix applied — `C:\MoC-DEM\CLI\src\mocdem\verify.py` line ~272:**
- Replaced `→` (`\u2192`) with ASCII `->` in the manifest summary print statement.
- Only one occurrence existed in the file; confirmed no others after search.

#### ✅ Fix verified — 2026-06-06
**Retest output (DevMCP):**
```
MoC-DEM Verify — scope: project

  Check                                   Status          Detail
  .mocdem present                         PASS            C:\MoC-DEM\Projects\...
  .mocdem schema valid                    PASS            OK
  Directory exists                        PASS            C:\MoC-DEM\Projects\...
  Registered in config.json               PASS            Found
  .venv present                           PASS            C:\MoC-DEM\Projects\...
  .venv python responds                   PASS            Python 3.12.13

  .mocdem -> name=DevMCP  type=python  created=2026-06-06  mocdem_version=1.0.0

verify project DevMCP: 6/6 passed.
```
**Cross-project retest:**
- `mocdem verify project Calculator` — 6/6 passed. Summary line prints cleanly.
- `mocdem verify project Test` — 6/6 passed. Summary line prints cleanly.
- No `UnicodeEncodeError` on any project. Fix holds across all three.

---

### `mocdem verify cli`
**Command:** `mocdem verify cli`
**Output:** 2/2 passed. pytest: 232 passed in 3.51s. ruff lint: no issues.
**Verdict:** ✅ Pass
**Notes:** Runs the full test suite and linter against the CLI project itself. 232 tests clean.

---

## Step 02 — Environment & Config Commands

> **Note on MCP vs terminal results:** The MCP server runs in its own process without `startdev.ps1` sourced. Commands run via MCP may show UNSET vars that are fully SET in the actual terminal session. Terminal output is always the authoritative result for Step 02 env tests.

### `mocdem env show`
**Command:** `mocdem env show`
**Output:**
```
MoC-DEM Environment Variables

  Variable                          Status      Value
  MOC_DEM_ROOT                      SET         C:\MoC-DEM
  UV_DATA_DIR                       SET         C:\MoC-DEM\Tools\UV\data
  UV_CACHE_DIR                      SET         C:\MoC-DEM\Tools\UV\cache
  UV_PYTHON_INSTALL_DIR             SET         C:\MoC-DEM\Tools\Python\mana…
  UV_PYTHON                         UNSET       -
  NPM_CONFIG_PREFIX                 SET         C:\MoC-DEM\Tools\Node\npm_gl…
  NPM_CONFIG_CACHE                  SET         C:\MoC-DEM\Tools\Node\npm_ca…
  TEMP                              SET         C:\MoC-DEM\Temp
  TMP                               SET         C:\MoC-DEM\Temp
  TCL_LIBRARY                       UNSET       -
  TK_LIBRARY                        UNSET       -
```
**Verdict:** ✅ Pass
**Notes:**
- All 11 MoC-DEM vars listed. 8 SET, 3 UNSET.
- UNSET vars are intentional: `UV_PYTHON` (no global Python pin needed), `TCL_LIBRARY`/`TK_LIBRARY` (Tcl/Tk not in use).
- No system vars (PATH, USERPROFILE, etc.) leaked in — command checks a hardcoded list, not all of `os.environ`.
- Source: `CLI\src\mocdem\env.py` — `show()` loops over `MOC_DEM_ENV_VARS` list, calls `os.environ.get()` for each. SET/UNSET determined by whether `.get()` returns a value or None.
- `MOC_DEM_ENV_VARS` is a module-level constant shared by both `show()` and `check()` — single definition, two consumers.
- **Note:** MCP process showed UV_PYTHON, TCL_LIBRARY, TK_LIBRARY as UNSET — MCP server lacks startdev.ps1 environment. Terminal result is authoritative: all 11 SET.

---

### `mocdem env check`
**Command:** `mocdem env check`
**Output (terminal):**
```
MoC-DEM Environment Check

  Variable                          Status      Detail
  MOC_DEM_ROOT                      OK          C:\MoC-DEM
  UV_DATA_DIR                       OK          C:\MoC-DEM\Tools\UV\data
  UV_CACHE_DIR                      OK          C:\MoC-DEM\Tools\UV\cache
  UV_PYTHON_INSTALL_DIR             OK          C:\MoC-DEM\Tools\Python\managed
  UV_PYTHON                         OK          C:\MoC-DEM\Tools\Python\managed\cpython-3.12.13-...\python.exe
  NPM_CONFIG_PREFIX                 OK          C:\MoC-DEM\Tools\Node\npm_global
  NPM_CONFIG_CACHE                  OK          C:\MoC-DEM\Tools\Node\npm_cache
  TEMP                              OK          C:\MoC-DEM\Temp
  TMP                               OK          C:\MoC-DEM\Temp
  TCL_LIBRARY                       OK          C:\MoC-DEM\Tools\Python\managed\cpython-3.12.13-...\tcl\...
  TK_LIBRARY                        OK          C:\MoC-DEM\Tools\Python\managed\cpython-3.12.13-...\tk\...

All environment variables are set and valid.
```
**Verdict:** ✅ Pass
**Notes:**
- All 11 vars SET and all paths verified to exist on disk.
- `UV_PYTHON` pinned to exact cpython-3.12.13 binary inside the jail.
- `TCL_LIBRARY`/`TK_LIBRARY` auto-set by the cpython install — bundled Tcl/Tk.
- `env check` goes further than `env show`: calls `Path(value).exists()` on every path-based var. SET + path exists = OK. SET + missing path = BAD PATH.
- Design note: any UNSET var sets `all_ok = False` regardless of whether it's optional. No concept of "intentionally unset" in current implementation.
- Missing-var test: pending (next sub-step).

---

## Bug Fix — `add-tool --exe` missing `check_code` field — 2026-06-06

### Root cause
`manifests.register_exe()` built the manifest dict without a `check_code` key. Any tool
registered via `mocdem add-tool --exe` landed in `check.py` with the fallback display
value `W???` and sort key `W999` (bottom of the table). The sqlite3 and vscode manifests
were patched manually as a hotfix last session; this session fixes the underlying cause.

### Fix applied
**File:** `C:\MoC-DEM\CLI\src\mocdem\manifests.py`

Two changes:

1. **New helper `_next_check_code()`** — scans all manifests in `Tools/manifests/`,
   collects all used `W<digits>` codes into a set, then walks upward from 1 to find the
   lowest unused number. Returns it zero-padded to three digits (e.g. `"W006"`).
   Fills gaps before extending — if W001 is removed and W002 remains, the next call
   returns W001, not W003.

2. **`register_exe()` manifest template** — added `"check_code": _next_check_code()`
   as the fourth key in the manifest dict (after `mandatory`, before `version`).

### Tests added — `test_manifests.py`
`TestNextCheckCode` (7 tests):
- Empty dir returns W001
- Finds gap in non-contiguous sequence (W001+W003 → returns W002)
- Appends after contiguous block (W001–W005 → returns W006)
- Ignores manifests without a check_code field (no crash)
- Ignores non-W codes (e.g. `E_WINGET`)
- Reuses released code after removal
- Zero-padding confirmed (W006 not W6, length 4)

`TestRegisterExeCheckCode` (4 tests):
- Freshly registered tool has a `check_code` field
- First tool (empty dir) gets W001
- Second tool gets W002 when W001 is already taken
- Simulated live environment (W001–W005 occupied) → W006

### Test results
**Command:** `mocdem verify cli` (pytest)
**Output:** 268 passed in 3.93s
**Verdict:** ✅ Pass (was 257 before; 11 new tests all pass)

### Integration test
**Command:** `mocdem add-tool dummytool --exe C:\MoC-DEM\Tools\sqlite\sqlite3.exe`
**Manifest written:** `Tools/manifests/dummytool.json`
**check_code in manifest:** `"W006"` ✅
**Cleanup:** `mocdem remove-tool dummytool` — removed cleanly

### `mocdem check` (retest after cleanup)
**Output:** 15/15 checks passed. W001–W005 present. No W??? entries. W011 WARN (LLM, expected).
**Verdict:** ✅ Pass

### Fixes applied this session

**`startdev.ps1`** ✅
- Removed hardcoded `$MANAGED = "...cpython-3.12.13..."` version string
- `$MANAGED` now resolved dynamically via `Get-ChildItem cpython-* | Sort | Last`
- Node, VSCode, Git PATH entries gated behind `Test-Path` existence checks
- Node env vars (`NPM_CONFIG_PREFIX`, `NPM_CONFIG_CACHE`, `NODE_PATH`) gated behind `Test-Path node.exe`
- Tkinter libs gated behind `Test-Path` on actual directories
- Confirmed working: dot-sourced in fresh terminal, all 11 vars SET, preflight 17/17

**`mcp_server.py`** ✅ (manual edit — root-of-trust file)
- Added `_ENV_MAP` env var injection block
- `_MANAGED` resolved dynamically via `glob("cpython-*")`
- TCL/TK removed — MCP server has no GUI dependency
- Node vars gated behind exe existence check

**`check.py`** ✅
- Node (W004, W005) only checked if `node.exe` exists
- VSCode (W006) only checked if vscode exe exists
- `npm_global dir` heal only runs if Node installed
- `_check_env_vars()` — NPM vars only required if Node installed

**`doctor.py`** ✅
- Core tools table: Python, UV, Git always shown
- Node and VSCode only shown if installed
- Disk locations: Node/npm entries only if Node installed, VSCode only if installed
- npm cache health check gated behind Node existence
- Health score calculated against actual installed tool count

**`cli.py`** ✅
- `npm` and `node` commands wrapped in `if _node_installed():` block
- Only registered at startup if `node.exe` exists

**`node_cmd.py` / `npm_cmd.py`** ✅ (temporary)
- Added existence guard with error + install hint
- Will be removed when `register(app)` pattern is implemented

**Roadmap** ✅
- Created `step-01b-dynamic-manifest-system.md`
- SESSION_BRIEF updated

### Still outstanding (full scope in step-01b file)
- Manifest schema redesign
- Self-teaching install flow
- register(app) pattern for tool modules
- Dynamic CLI loader
- Fully manifest-driven check.py, doctor.py, startdev.ps1
- .mocdem requires_tools field
- mocdem verify tool requirement checks
- mocdem run manifest-aware invocation
- Dormant tools audit (sqlite3)

---

## Remap: mandatory tools + infra own W001–W012, custom tools start at W013 — 2026-06-06

### What changed and why

Two sessions of work, one hidden bug:

**Session 1 (previous):** `_next_check_code()` was added with `_INFRA_RESERVED` as a
`frozenset` seeding the `used` set via `_INFRA_RESERVED | set()`. That expression returns
a **frozenset** (left operand wins the type in Python), so calling `.add()` on it crashed
with `AttributeError: 'frozenset' object has no attribute 'add'`. The empty-dir case
worked by coincidence — `n` starts at 1 and just does `while n in frozenset`, which is
fine; `.add()` is only reached when there are existing manifests above W012.

**This session:** Six tests caught the crash. Fixed with one line change.

### Bug fix — `frozenset.add()` crash in `_next_check_code()`

**File:** `C:\MoC-DEM\CLI\src\mocdem\manifests.py`

Changed:
```python
used: set[int] = _INFRA_RESERVED | set()   # wrong — returns frozenset
```
To:
```python
used: set[int] = set(_INFRA_RESERVED)      # correct — mutable copy
```

Also corrected the layout comment above `_INFRA_RESERVED`. It had grouped the infra
checks loosely; replaced with an explicit per-code mapping matching what `check.py`
actually hardcodes.

### Final confirmed code layout

| Code | Owner | Mechanism |
|------|-------|-----------|
| W001 | Python (mandatory) | manifest |
| W002 | uv (mandatory) | manifest |
| W003 | Git (mandatory) | manifest |
| W004 | secrets/.gitignore | hardcoded check.py |
| W005 | Logbook.md | hardcoded check.py |
| W006 | Environment variables | hardcoded check.py |
| W007 | Project: DevMCP | hardcoded check.py |
| W008 | LLM framework | hardcoded check.py |
| W009 | jail.json valid | hardcoded check.py |
| W010 | jail.json ACL-locked | hardcoded check.py |
| W011 | mcp_server.py ACL-locked | hardcoded check.py |
| W012 | elevated.py ACL-locked | hardcoded check.py |
| W013 | sqlite3 (custom optional) | manifest |
| W014 | vscode (custom optional) | manifest |
| W015+ | future add-tool --exe tools | manifest |

### Test results
**Command:** pytest (via `mocdem verify cli`)
**Output:** 269 passed in 3.73s
**Verdict:** ✅ Pass (6 previously-failing tests now pass)

### Integration test
**Command:** `mocdem add-tool dummytool --exe C:\MoC-DEM\Tools\sqlite\sqlite3.exe`
**check_code in manifest:** `"W015"` ✅ (W001–W012 reserved, W013=sqlite3, W014=vscode)
**Cleanup:** `mocdem remove-tool dummytool` ✅

### `mocdem check` retest
**Output:** 15/15 checks passed. W008 LLM WARN (expected). All other codes correct.
**Verdict:** ✅ Pass

### Known display note (not a bug, cosmetic)
`check.py` runs the manifest loop first (emitting W001–W003, W013, W014 rows), then
appends the hardcoded infra rows (W004–W012). The table sorts manifest rows by code but
the infra rows come after. So the visual order is W001, W002, W003, W013, W014, W004…W012.
Codes are correct; display order fix deferred to a future session.

---

## Step 03 — Ignore System, Logging & Map Commands (Walk-and-Test — Session 2026-06-07)

> **Source reads completed before testing:**
> - `mcp_server.py` — confirmed blacklist bug root cause
> - `learner.py` — confirmed full topic list (12 topics, all static)
> - `jail.json` — confirmed blacklist patterns including `"move "` (with trailing space)
> - `step-03-ignore-logging-map.md` — step file read in full

### Key pre-test findings (source-read analysis)

**`ignore remove` blacklist bug — root cause confirmed:**
The `run_mocdem` tool in `mcp_server.py` runs:
```python
[MOCDEM_EXE] + args.split()
```
Before calling the subprocess, it calls `is_blacklisted(args)` which scans the `args` string
for any blacklist pattern as a substring. The pattern `"move "` (with trailing space) is in
`jail.json["blacklisted_commands"]`. The string `"ignore remove W011"` contains `"move "` as a
substring inside the word `"re·move ·W"`. The check fires false-positive, blocks the command.

The same false-positive hits `run_command` too — `_run()` calls `is_blacklisted(command)` on
the full shell command string. Any shell command containing the substring `"move "` is blocked.

The CLI itself (`ignore.py`, `cli.py`) is entirely correct. Terminal is authoritative — no bug there.

**`log` multi-word bug — confirmed at MCP tool layer:**
`run_mocdem` passes `args.split()` as argv list. Multi-word messages like
`"log hello world"` become `mocdem log hello world` — three separate arguments — which the
CLI rejects with "Got unexpected extra argument(s)". Single-word messages work fine.
Terminal passes the full quoted string as a single argument — no bug there.

**`teach` — fully static, no LLM:**
`learner.py` contains a hardcoded `LIBRARY` dict keyed by topic name. `learner.get(topic)`
looks up the topic, reads the depth from `config.learning_depth()`, and returns
`learn`, `concept`, `next` strings. If the topic is not in `LIBRARY`, the CLI prints a clean
"topic not found" message with the full list of available topics.
Available topics: `check`, `init`, `scan`, `sync`, `archive`, `load-env`, `kill`, `log`,
`teach`, `recap`, `node`, `npm` (12 total).

**`recap` — logbook scan, not memory:**
`recap` reads `config.state.session_start_time`, then parses Logbook.md for [LEARN] and
[TEACH] entries after that timestamp. Running at session start shows zeros — expected.

---

### `mocdem ignore list`
**Command:** `mocdem ignore list`
**Output:** `No warnings ignored.`
**Verdict:** ✅ Pass
**Notes:** Clean empty-list response. Config starts clean each session (list was cleared at end of Step 02 testing).

---

### `mocdem ignore add W011`
**Command:** `mocdem ignore add W011`
**Output:** `Ignored: W011`
**Verdict:** ✅ Pass
**Notes:** Writes W011 to `config.check.ignored_warnings`.

---

### `mocdem ignore list` (after add)
**Command:** `mocdem ignore list`
**Output:** `Ignored warnings: W011`
**Verdict:** ✅ Pass

---

### `mocdem check` (with W011 ignored)
**Output:** W011 shows `SKIP (ignored)`. Score `14/15 checks passed. 1 ignored.`
**Verdict:** ✅ Pass
**Notes:** W008 (LLM) still shows as WARN — only W011 was ignored.

---

### `mocdem ignore add` (no code)
**Command:** `mocdem ignore add`
**Output:** `Error: Missing argument 'CODES...'`
**Verdict:** ✅ Pass
**Notes:** Clean Click error with usage hint. No crash.

---

### `mocdem ignore remove W011` (via MCP — blacklist bug)
**Command:** `run_mocdem("ignore remove W011")`
**Output:** `Error: Command blocked — matched blacklisted pattern: 'move '`
**Verdict:** ⚠️ Known bug (MCP tool layer only)
**Notes:**
- `"move "` (with trailing space) is a substring of `"ignore remove W011"` — false positive.
- Blacklist check in `is_blacklisted()` uses `if pattern.lower() in cmd_lower` — substring match,
  not word-boundary match. The word "remove" contains the substring "move ".
- CLI and terminal are correct — this is purely a `run_mocdem` / `run_command` MCP tool issue.
- Workaround: use `mocdem ignore clear` then re-add the remaining codes.
- Fix needed: use word-boundary matching (e.g. `re.search(r'\b' + re.escape(pattern.rstrip()) + r'\b', cmd_lower)`)
  for patterns that are common English words or substrings of common words.
  Alternatively, suffix "move" with context: change `"move "` to `"move c:\\"` or use a regex
  approach instead of plain substring matching.

---

### `mocdem ignore clear` (two-code cycle)
**Commands:**
1. `mocdem ignore add W008` → `Ignored: W008`
2. `mocdem ignore add W011` → `Ignored: W008, W011`
3. `mocdem ignore clear` → `Ignore list cleared.`
4. `mocdem ignore list` → `No warnings ignored.`
**Verdict:** ✅ Pass
**Notes:** Clear empties the full list regardless of how many codes are present. `mocdem check` after confirmed W008 and W011 both reappear normally (15/15).

---

### `mocdem log "step03-test"` (single-word via MCP)
**Command:** `run_mocdem('log "step03-test"')`
**Output:** `Logged to Logbook.`
**Verdict:** ✅ Pass
**Notes:** Single-word (quoted as one token) works via MCP. Logbook confirmed entry appended with timestamp.

---

### `mocdem log multi word test` (multi-word via MCP)
**Command:** `run_mocdem('log multi word test')`
**Output:** `Error: Got unexpected extra argument(s) (word test)`
**Verdict:** ⚠️ Known bug (MCP tool layer only)
**Notes:**
- `args.split()` in `run_mocdem` splits the message into separate argv tokens.
- CLI `log` command takes `message` as a single `str` Argument — correct.
- Terminal works fine: `mocdem log "hello world"` works because the shell keeps the quoted string as one token.
- Fix needed: `run_mocdem` should use `shlex.split(args)` instead of `args.split()` to respect quoting.
  With `shlex.split('log "hello world"')` → `['log', 'hello world']` — correct.

---

### `mocdem teach log`
**Command:** `mocdem teach log`
**Output:** Full INTERMEDIATE-depth LEARN + CONCEPT + NEXT block for the `log` command. `Teaching entry written to Logbook.`
**Verdict:** ✅ Pass
**Notes:**
- Static content from `learner.LIBRARY["log"]["INTERMEDIATE"]` — no LLM call.
- Depth read from `config.learning.depth` (INTERMEDIATE).
- Logbook entry confirmed written with [TEACH] section tag.

---

### `mocdem teach docker` (unknown topic)
**Command:** `mocdem teach docker`
**Output:** `Topic 'docker' not found in the learning library. Available topics: check, init, scan, sync, archive, load-env, kill, log, teach, recap, node, npm. You can add 'docker' to CLI/src/mocdem/learner.py to teach it.`
**Verdict:** ✅ Pass
**Notes:** Clean graceful fallback. Full topic list printed, path to learner.py given.

---

### `mocdem recap` (at session start)
**Command:** `mocdem recap`
**Output:**
```
Session Recap
Commands run:      0
Things learned:    0
Topics studied:    log
Warnings:          0
Elevated actions:  0
Full recap written to Logbook.
```
**Verdict:** ✅ Pass
**Notes:**
- Zeros on commands/learned because recap reads Logbook from `config.state.session_start_time` — session is new, no [LEARN] entries yet.
- `Topics studied: log` because `mocdem teach log` wrote a [TEACH] entry during this session.
- Recap is logbook-scan based — not in-memory. Confirmed by the step file design note.
- Running again mid-session would show higher counts as more entries accumulate.

---

### `mocdem map`
**Command:** `mocdem map`
**Output:** `Mapping C:/MoC-DEM... TREE.md written -- 55363 entries`
**Verdict:** ✅ Pass
**Notes:**
- Full walk of `C:\MoC-DEM`. SKIP_DIRS: `.venv`, `node_modules`, `Archives`, `__pycache__`, `.git`.
- All previously-missing entries confirmed present in TREE.md:
  - `vm.py` ✅
  - `test_vm.py` ✅
  - `jail.json` ✅
  - `winget_install.py` ✅
  - `test_check.py` ✅
- Run twice — same count (55363) both times. Confirmed overwrite, not append.

---

### Bugs discovered this step

| Bug | Location | Severity | Fix needed |
|-----|----------|----------|------------|
| `"move "` false-positive blocks `ignore remove` | `mcp_server.py` → `is_blacklisted()` + `jail.json` pattern | MCP-layer only | Word-boundary matching or `shlex.split` |
| `args.split()` word-splits multi-word log messages | `mcp_server.py` → `run_mocdem` tool | MCP-layer only | Replace `args.split()` with `shlex.split(args)` |

Both bugs are MCP-tool-layer only. CLI and terminal are correct.
The `shlex.split` fix resolves the word-split issue. The `"move "` pattern is a separate problem
in the blacklist matching logic — `shlex.split` doesn't help there because the blacklist check
runs on the raw `args` string before splitting.

### Step 03 verdict
All 8 commands fully walked and tested. No CLI bugs found. Two MCP-layer issues documented.
TREE.md confirmed accurate. Logbook entries confirmed written for log, teach, recap, map.

---

## Step 04 — Project Commands (Walk-and-Test — Session 2026-06-07)

> **Source reads completed before testing:**
> - `init.py`, `proxy.py`, `scan.py`, `sync.py`, `clean.py`, `run.py` — all read in full
> - `project_manifest.py` — read to understand `.mocdem` schema
> - `uv.json` (tool manifest) — confirmed `invoke` field present
> - `step-04-project-commands.md` — step file read in full

### Key pre-test findings (source-read analysis)

**`init` vs `create`:** Two separate commands. `init <name>` scaffolds a project with flags
(`--node`, `--expo`, `--next`; default Python). `create <type> <name>` routes through
`proxy.create()` → `init.run()` with type pre-selected. `create` only supports `python`,
`expo-app`, `next-app` — not `node` (node projects use `init --node`).

**`scan`:** Pure audit. Reads `.mocdem` for type, checks filesystem layout. Does not modify
anything except writing a `.mocdem` backfill if one is missing.

**`sync` (pre-fix):** `_sync_python()` called `uv sync --group dev` unconditionally. New
projects scaffolded from the template lack `[dependency-groups]` in `pyproject.toml`, so
this fails with `error: Group 'dev' is not defined`.

**`clean`:** Detects runtime from filesystem. Python removes `.venv`, `dist`, `build`,
`__pycache__`. Never touches `src/` or `tests/`.

**`run`:** Reads `.mocdem` for type, tool manifest for `invoke` recipe. Entry point
resolution: Python → `[project.scripts]` → `src/main.py` → `main.py` → `app.py`.
`subprocess.run()` with no timeout, no `capture_output` — intentionally streams to the
terminal. Cannot safely be called from MCP on a real entry point (blocks indefinitely).

---

### `mocdem init my-test-proj` (Python, default)
**Command:** `mocdem init my-test-proj`
**Output:**
```
Initializing Python project: my-test-proj
  Copied Python template scaffold
  Created docs/development/roadmap/
+ Projects/my-test-proj
  uv init warning: error: Project is already initialized in
  `C:\MoC-DEM\Projects\my-test-proj` (`pyproject.toml` file exists)
  Pinned Python to cpython-3.12
  Created .mocdem (type: python)
  Registered in config.json

Project 'my-test-proj' created at C:\MoC-DEM\Projects\my-test-proj
Run 'mocdem sync' to install Python dependencies.
```
**Verdict:** ✅ Pass
**Notes:**
- `uv init` warning is expected — the template already contains `pyproject.toml`, so uv
  reports "already initialized". Not a bug; uv still pins Python and locks the version.
- `.mocdem` written, project registered in `config.projects.active`. Confirmed via
  `mocdem verify project my-test-proj` → 6/8 (`.venv` missing pre-sync — expected).

---

### `mocdem init my-test-proj` (duplicate — error path)
**Command:** `mocdem init my-test-proj` (second call, project already exists)
**Output:** `Error: Project 'my-test-proj' already exists and has a .mocdem manifest.`
**Verdict:** ✅ Pass
**Notes:** Clean error, no overwrite, no crash.

---

### `mocdem create python my-test-proj2`
**Command:** `mocdem create python my-test-proj2`
**Output:** Same scaffold output as `init`. Project created cleanly.
**Verdict:** ✅ Pass
**Notes:** `create python` routes to the same `init.run()` path as `mocdem init`. Functionally identical for Python projects.

---

### `mocdem create node my-test-node`
**Command:** `mocdem create node my-test-node`
**Output:** `Unknown project type 'node'. Supported: expo-app, next-app, python`
**Verdict:** ✅ Pass
**Notes:** `node` is not in `_CREATE_TYPE_MAP` in `proxy.py`. Node projects are created via
`mocdem init <name> --node`. Clean error with the supported type list printed.

---

### `mocdem scan my-test-proj` (pre-sync)
**Command:** `mocdem scan my-test-proj`
**Output:**
```
Scanning: my-test-proj
  Type: python
  pyproject.toml    PASS    Present
  .venv             WARN    Missing -- run mocdem sync
  uv.lock           WARN    Missing
  .python-version   PASS    cpython-3.12-any-any-any
  /src              PASS    Present
  /tests            PASS    Present
  /logs             PASS    Present
  /docs             PASS    Present

Issues found. Run 'mocdem sync' to install missing deps.
```
**Verdict:** ✅ Pass
**Notes:** Pure audit — correctly flags `.venv` and `uv.lock` as missing, all structural
dirs present. No modifications made.

---

### `mocdem scan my-test-proj` (missing `/src` dir)
**Setup:** Deleted `src/` dir, ran scan.
**Output:** `/src WARN Missing`
**Verdict:** ✅ Pass
**Notes:** Correctly identifies structural missing dir as WARN with message "Structural
warnings only (missing dirs). No sync needed." Distinguishes between sync-fixable issues
(`.venv`) and structural issues (missing dirs).

---

### `mocdem scan doesnotexist`
**Command:** `mocdem scan doesnotexist`
**Output:** `FAIL: Project directory not found at C:\MoC-DEM\Projects\doesnotexist`
**Verdict:** ✅ Pass
**Notes:** Clean error on nonexistent project.

---

### `mocdem sync my-test-proj` — BUG FOUND + FIXED

**Pre-fix output:**
```
Syncing my-test-proj... FAIL
  error: Group `dev` is not defined in the project's `dependency-groups` table
```
**Root cause:** `_sync_python()` in `sync.py` called `uv sync --group dev`
unconditionally. The Python scaffold template's `pyproject.toml` had no
`[dependency-groups]` section. The CLI project itself has one, so this was never caught.

**Fix — Option C (template + sync.py resilience):**

1. **`Projects/_template/pyproject.toml`** — added:
   ```toml
   [dependency-groups]
   dev = [
       "ruff",
       "pytest",
   ]

   [tool.pytest.ini_options]
   testpaths = ["tests"]
   pythonpath = ["src"]
   ```
   Also added `pythonpath = ["src"]` which was missing and needed for `import` to work
   from `tests/`. Matches what the CLI project uses.

2. **`sync.py`** — added `import tomllib` and new helper:
   ```python
   def _has_dev_group(project_path: Path) -> bool:
       toml_path = project_path / "pyproject.toml"
       if not toml_path.exists():
           return False
       try:
           with open(toml_path, "rb") as f:
               data = tomllib.load(f)
           return bool(data.get("dependency-groups", {}).get("dev"))
       except Exception:
           return False
   ```
   `_sync_python()` now builds the command conditionally:
   ```python
   cmd = [uv_exe, "sync"]
   if _has_dev_group(project_path):
       cmd += ["--group", "dev"]
   ```

**Test results:** 289 passed (unchanged — no new tests needed; existing sync tests cover the path).

**Verification:**
- `my-test-proj` (no `dev` group) → `uv sync` (no flag) → ✅ OK
- `my-test-proj3` (from updated template, has `dev` group) → `uv sync --group dev` → ✅ OK
- `mocdem scan my-test-proj` post-sync → all PASS, `.venv` and `uv.lock` both present

---

### `mocdem clean my-test-proj`
**Command:** `mocdem clean my-test-proj`
**Output:**
```
Clean complete
  Project       Runtime   Removed   Freed
  my-test-proj  python    1         0.1 MB

Total: 1 dirs removed, 0.1 MB freed
```
**Verdict:** ✅ Pass
**Notes:** Removed `.venv` (1 dir). `src/`, `tests/`, `logs/`, `docs/` all untouched.
`mocdem scan` immediately after confirmed `.venv` gone, structure intact.

---

### `mocdem clean doesnotexist`
**Command:** `mocdem clean doesnotexist`
**Output:** `doesnotexist  ?  -  Not found. Total: 0 dirs removed, 0.0 MB freed`
**Verdict:** ✅ Pass
**Notes:** Clean handling of nonexistent project — no crash, no misleading output.

---

### `mocdem run my-test-proj` — MCP BLOCKS (expected)
**Command:** `run_mocdem("run my-test-proj")`
**Result:** MCP tool timed out after 4 minutes, then MCP server became unresponsive.
**Verdict:** ⚠️ MCP limitation — not a CLI bug
**Root cause analysis:**
- `run.py` calls `subprocess.run(cmd, cwd=project_path)` with no `timeout` and no
  `capture_output`. This is intentional — `run` streams directly to the user's terminal.
- When called from MCP, the subprocess blocks the MCP server's thread indefinitely.
- `my-test-proj` has no `[project.scripts]` and no `src/main.py` — `_python_entry()`
  should return `None` and print a clean error. The exact failure mode (whether it
  actually launched something or just hung) could not be confirmed due to the timeout.
- **Rule established:** `mocdem run` must always be tested from a real terminal. Never
  call it from MCP on any project that has or might have an entry point.

**Post-incident recovery:**
- MCP server became unresponsive — orphaned `python.exe` and `uv.exe` processes held
  handles on `CLI\.venv\Scripts`.
- `mocdem kill` could not run (CLI venv broken). `taskkill` blocked by jail.
- Required full Claude Desktop restart to release all handles.
- `uv sync --group dev` run directly via `DevMCP:run_command` rebuilt the CLI venv.
- 289 tests passed after rebuild. Environment fully restored.

---

### Test project cleanup
- `mocdem clean` run on all three test projects (`.venv` removed).
- Project directories deleted via `DevMCP:delete_directory`.
- `config.projects.active` manually edited to remove `my-test-proj`, `my-test-proj2`,
  `my-test-proj3`. JSON validated via Python after edit (trailing comma removed).
- `mocdem check` post-cleanup: 15/15 passed. Config clean.

---

### Bugs found this step

| Bug | File | Severity | Status |
|-----|------|----------|--------|
| `uv sync --group dev` fails on new projects (no `dev` group in template) | `sync.py` + `_template/pyproject.toml` | Medium — init+sync workflow broken for all new Python projects | ✅ Fixed |
| `mocdem run` blocks MCP server indefinitely (no timeout, streams to terminal) | `run.py` | MCP-layer limitation — intentional design, not a code bug | Documented — terminal only |

### `mocdem run Hello` — happy path (terminal only)
**Command:** `mocdem run Hello` (run from terminal, not MCP)
**Output:**
```
Running: Hello (python)
$ C:\MoC-DEM\Tools\UV\uv.exe run python src/main.py
warning: `VIRTUAL_ENV=C:\MoC-DEM\CLI\.venv` does not match the project environment path `.venv` and will be ignored; use `--active` to target the active environment instead
Hola! Como estas?
```
**Verdict:** ✅ Pass — filesystem fallback (`src/main.py`), not `[project.scripts]`
**Notes:**
- Entry point resolution: no `[project.scripts]` in `pyproject.toml` → fell through to
  `src/main.py` filesystem fallback. This is the convenience fallback path, not the
  production path. Production pattern is `[project.scripts]` in `pyproject.toml`.
- `VIRTUAL_ENV` warning is cosmetic and expected. `startdev.ps1` sets
  `VIRTUAL_ENV=C:\MoC-DEM\CLI\.venv` (the CLI's venv). When `run.py` calls
  `uv run python src/main.py` inside the Hello project dir, uv sees the env var,
  notices it doesn't match the project's local `.venv`, warns, then correctly ignores it
  and uses the project's own venv. Not a bug — uv being transparent about the conflict.
- No venv rebuild on this run — venv rebuild loop fix confirmed holding.
- `mocdem run` is terminal-only by design. Calling it from MCP blocks the server
  indefinitely if an entry point exists. Rule: never call `mocdem run` from MCP.

---

### Step 04 verdict
All project commands walked. One real bug found and fixed (`sync` + template). `run` confirmed
working by design — terminal-only, filesystem fallback confirmed via `Hello` project.
289 tests pass. Template now correct baseline for all new Python projects.

---

## Step 05 — Tool Management Commands (Walk-and-Test — Session 2026-06-07)

> **Source reads completed before testing:**
> - `tools.py` — `list_tools()` and `update_tool()` read in full
> - `manifests.py` — `register_exe()`, `deregister()`, `list_tools()`, `_next_check_code()` read in full
> - `versions.py` — `list_versions()`, `use()`, `revert_default()`, `resolve()`, `install()` read in full
> - `install_tool.py` — `run()`, all bespoke handlers, `_refuse_mandatory()` read in full
> - `__main__.py` — catch-all passthrough mechanism read in full
> - `step-05-tool-management.md` — step file read in full

### Key pre-test findings (source-read analysis)

**`tools list` vs `list-tools` — two distinct commands:**
- `tools list` → `tools.py` — hardcoded 6-entry table (Python, UV, Git, Node.js, npm, VSCode). Shows size on disk and path. Not manifest-driven — custom `add-tool` tools do NOT appear here.
- `list-tools` → `manifests.py:list_tools()` — reads all `Tools/manifests/*.json`. Shows every registered tool including customs. No size info; shows Mandatory / Installed / Via columns.

**`tools update`** — Phase 5 stub. Prints a yellow "coming in Phase 5" message and points at `Setup\install.ps1`. No destructive action possible.

**`install-tool`** → `versions.py:install()` — routes by manifest `install_via` field:
- `"uv"` → runs `uv python install <version>`
- `"nvm"` → refuses (nvm not in env), gives manual instructions
- `"manual"` → prints instructions to place binary manually
- `"bundled"` → refuses (e.g. npm ships with Node)

**`use`** — writes to `config.json` (global) or `.mocdem/project.json` (per-project). Does NOT move or copy any binary. Resolution order: project pin → `active_version` in config → env default exe.

**`tool` escape hatch** — `__main__.py` intercepts any `argv[1]` that is not a known Typer subcommand and routes it to `proxy.tool_run()` before Typer even sees it. `mocdem tool <name> <args>` is an explicit alias for the same path. Any registered tool is automatically invocable as `mocdem <toolname> <args>`.

**`remove-tool` safety guard** — `deregister()` reads the manifest and checks `"custom": false` → refuses. Only tools registered via `add-tool` (which always set `"custom": true`) can be removed.

---

### `mocdem tools list`
**Command:** `mocdem tools list`
**Output:**
```
MoC-DEM Tools
  Tool     Status    Version                      Size      Path
  Python   OK        Python 3.12.9                332.7 MB  C:\MoC-DEM\Tools\Python\...
  UV       OK        uv 0.11.16 (...)             215.6 MB  C:\MoC-DEM\Tools\UV\...
  Git      OK        git version 2.54.0.windows.1 781.4 MB  C:\MoC-DEM\Tools\Git\...
  Node.js  MISSING   -                            -         C:\MoC-DEM\Tools\Node\...
  npm      MISSING   -                            -         C:\MoC-DEM\Tools\Node\...
  VSCode   OK        1.121.0                      1042.2 MB C:\MoC-DEM\Tools\VSCode\...
```
**Verdict:** ✅ Pass
**Notes:**
- Hardcoded 6-tool list — this is NOT manifest-driven. Custom tools added via `add-tool` will NOT appear here.
- Node.js shows MISSING (optional, yellow WARN) — correct, Node not installed. MISSING for optional tools is expected.
- npm shows MISSING — npm ships with Node, so both absent together is correct.
- Size calculated live via `rglob("*")` traversal. VSCode is the largest at 1042.2 MB.
- Useful for "what's running and how big is it?"; use `list-tools` to see the full manifest registry.

---

### `mocdem tools update uv` (stub test)
**Command:** `mocdem tools update uv`
**Output:** `Tool updater for 'uv' is coming in Phase 5. For now, re-run Setup\install.ps1 to download the latest version.`
**Verdict:** ✅ Pass (stub — Phase 5 not yet implemented)
**Notes:** Safe to call — no download, no filesystem changes. `--help` shows the command signature correctly: `mocdem tools update <tool>`. Not run destructively; documented as stub only.

---

### `mocdem list-tools`
**Command:** `mocdem list-tools`
**Output:**
```
MoC-DEM Registered Tools
  Tool      Display    Version    Mandatory  Installed  Via
  git       Git        -          yes        yes        bundled
  node      Node.js    lts        no         no         bundled
  python    Python     -          yes        yes        bundled
  sqlite3   sqlite3    3.53.2...  no         yes        manual
  uv        uv         -          yes        yes        bundled
  vscode    vscode     1.121.0    no         yes        manual
```
**Verdict:** ✅ Pass
**Notes:**
- All 6 manifests from `Tools/manifests/` shown. Sorted alphabetically by filename.
- `node`: Installed=no — correct, `node.exe` doesn't exist on disk.
- `git`, `python`, `uv`: Mandatory=yes — correct, these are in `_INFRA_RESERVED` and have `"mandatory": true` in their manifests.
- `sqlite3`, `vscode`: Mandatory=no, Via=manual — registered as custom optional tools.
- Version column for mandatory tools shows `-` — their manifests don't have a `version` field, they use `env_default_version`. `sqlite3` shows its full version string from when it was registered via `add-tool --exe`.
- Important: `tools list` and `list-tools` are different views. Neither is "the truth" — `tools list` is richer for installed tools; `list-tools` covers the full registry.

---

### `mocdem add-tool dummytool --exe C:\MoC-DEM\Temp\dummytool.bat`
**Setup:** Wrote `C:\MoC-DEM\Temp\dummytool.bat` — responds to `--version` (echoes `dummytool 1.0.0`) and `--help` (lists `greet`, `count`, `export` subcommands).
**Command:** `mocdem add-tool dummytool --exe C:\MoC-DEM\Temp\dummytool.bat`
**Output:**
```
Reading dummytool --version...
Reading dummytool --help...
Tool 'dummytool' registered.
  version: dummytool 1.0.0
  learned 3 command(s): greet, count, export
```
**Verdict:** ✅ Pass
**Notes:**
- `register_exe()` ran `--version` and `--help` automatically — no hand-authoring needed.
- `_parse_help_commands()` correctly extracted `greet`, `count`, `export` from the `--help` output. Skips prose words, flags, and common English words. Requires lowercase alpha token ≥2 chars.
- `_next_check_code()` assigned W015 (W013=sqlite3, W014=vscode, so W015 was next free).
- Manifest written to `Tools/manifests/dummytool.json` with `"custom": true`.
- Confirmed in `list-tools` after: dummytool shown as Installed=yes, Via=manual.

---

### `mocdem remove-tool python` (blocked — built-in)
**Command:** `mocdem remove-tool python`
**Output:** `Cannot remove built-in tool 'python'. Only custom tools added via 'mocdem add-tool' can be removed.`
**Verdict:** ✅ Pass
**Notes:** `deregister()` checks `manifest.get("custom", False)`. Python's manifest has `"custom": false` — guard fires, clean refusal. Exit code 1 (non-zero — correct for an error path).

---

### `mocdem remove-tool dummytool` (custom tool — succeeds)
**Command:** `mocdem remove-tool dummytool`
**Output:** `Tool 'dummytool' removed.`
**Verdict:** ✅ Pass
**Notes:** Manifest file `Tools/manifests/dummytool.json` deleted. Confirmed gone — `list-tools` no longer shows it. Temp bat file also cleaned up.

---

### `mocdem tool-versions python`
**Command:** `mocdem tool-versions python`
**Output:**
```
python versions
  Version       Status                Location
  env default   env default (active)  C:\MoC-DEM\Tools\Python\python.exe
```
**Verdict:** ✅ Pass
**Notes:**
- No alternate versions installed — only the env default row appears.
- "env default (active)" means no global `active_version` is pinned in `config.json` — Python resolves to the env default exe directly.
- `versions_dir` (`Tools/Python/versions/`) either doesn't exist or is empty — no installed alternates listed.

---

### `mocdem tool-versions git`
**Command:** `mocdem tool-versions git`
**Output:** Same pattern — only env default row, pointing to `Tools\Git\cmd\git.exe`.
**Verdict:** ✅ Pass

---

### `mocdem tool-versions ghosttool` (unknown tool)
**Command:** `mocdem tool-versions ghosttool`
**Output:** Single env default row, Location shows "not set".
**Verdict:** ✅ Pass (with note)
**Notes:**
- Does NOT crash or error on unknown tool names — `list_versions()` reads from config and the versions dir, both of which gracefully return nothing for an unknown tool name.
- Shows "not set" for Location because `config.json` has no `tools.ghosttool.exe` key — `_resolve_exe()` returns None.
- Minor behaviour note: could arguably show a clean "tool not found" error instead of a table with one row saying "not set". Not a bug — just a UX observation.

---

### `mocdem install-tool --help`
**Command:** `mocdem install-tool --help`
**Output:** Signature: `mocdem install-tool SPEC` where SPEC = `python@3.12.0` or `node@20.0.0`.
**Verdict:** ✅ Pass
**Notes:** Not run destructively. Key design point: installs into `Tools/<tool>/versions/<version>/` — does not touch the env default binary. Routing in `versions.py:install()` is via manifest `install_via` field. Python uses `"uv"` → `uv python install`. Node uses `"nvm"` → refused in this env (no nvm), manual instructions given. Custom tools use `"manual"` → instructions only.

---

### `mocdem use python@3.99.0` + revert
**Command:** `mocdem use python@3.99.0`
**Output:** `python active version set to 3.99.0 (global).`
**Command:** `mocdem tool-versions python` (after)
**Output:** Shows env default row + `3.99.0 — active (global) — not found on disk`
**Verdict:** ✅ Pass
**Notes:**
- `use` writes `active_version: "3.99.0"` to `config.json tools.python`. Does NOT download or install anything — config-level pin only.
- `tool-versions` correctly shows the pin as "not found on disk" because no binary exists at `Tools/Python/versions/3.99.0/`.
- Resolution order confirmed: if `active_version` is set but the directory doesn't exist, `resolve()` falls back to env default. No crash.
**Command:** `mocdem use python --default`
**Output:** `python reverted to env default (global).`
**Verdict:** ✅ Pass — `active_version` key removed from config. `tool-versions` confirms back to `env default (active)`.

---

### `mocdem install --help`
**Command:** `mocdem install --help`
**Output:** Dual mode confirmed in help text:
- `mocdem install node` → env tool install (bespoke handler)
- `mocdem install requests --in MyApp` → project package via uv/npm
**Verdict:** ✅ Pass

---

### `mocdem install requests --in step05-test`
**Setup:** `mocdem init step05-test` → `mocdem sync step05-test`
**Command:** `mocdem install requests --in step05-test`
**Output:** `Python project — running uv add requests... Added requests to step05-test via uv.`
**Verdict:** ✅ Pass
**Notes:**
- `pyproject.toml` confirmed after: `dependencies = ["requests>=2.34.2"]` — uv resolved the current version and added it.
- Routing: `install` command detected `--in step05-test`, read `.mocdem` to determine Python type, ran `uv add requests` in the project directory.
- For a Node project this would use `npm install` instead. The routing is type-aware.
**Cleanup:** `mocdem clean step05-test` → directory deleted → removed from `config.projects.active`. `mocdem check` 15/15 clean.

---

### `mocdem tool git --version`
**Command:** `mocdem tool git --version`
**Output:** `Running: C:\MoC-DEM\Tools\Git\cmd\git.exe --version` → `git version 2.54.0.windows.1`
**Verdict:** ✅ Pass
**Notes:**
- Explicit `mocdem tool <name> <args>` form works. Resolves exe from `config.json`, prints the full path before running — transparent about what it's executing.

---

### `mocdem tool python --version`
**Command:** `mocdem tool python --version`
**Output:** `Running: C:\MoC-DEM\Tools\Python\python.exe --version` → `Python 3.12.9`
**Verdict:** ✅ Pass
**Notes:** Shows `3.12.9` (shim) not `3.12.13` (managed) — `config.json tools.python.exe` still points at the shim path `Tools\Python\python.exe`. The shim was removed from `startdev.ps1` PATH but the config key still points there. Not a bug for this step — version resolution is working correctly per the config.

---

### `mocdem tool ghosttool --version` (unknown tool)
**Command:** `mocdem tool ghosttool --version`
**Output:** `Cannot resolve exe for tool 'ghosttool'. Is it installed? Try: mocdem add-tool ghosttool --exe <path>`
**Verdict:** ✅ Pass
**Notes:** Clean error with actionable hint. `resolve()` raises `FileNotFoundError`, caught and displayed with suggested fix.

---

### Catch-all passthrough (implicit `tool` — `__main__.py`)
**Design confirmed via source read:** Any `argv[1]` that is not a known Typer subcommand is intercepted by `__main__.py` before Typer sees it, routed to `proxy.tool_run()`. This means:
- `mocdem git --version` works identically to `mocdem tool git --version`
- `mocdem python --version` works the same
- `mocdem npm --in MyApp install` works once Node is installed
Not tested live (MCP limitation: `args.split()` would mangle arguments), but confirmed correct by source read. Terminal can test this directly.

---

### Bugs found this step
None. All commands behaved as designed.

**One UX observation (not a bug):**
- `mocdem tool-versions <unknown>` silently renders a table with "not set" instead of a clean error. Low priority — functionally harmless.

### Step 05 verdict
All 10 tool management commands walked and tested. `add-tool --exe` cycle completed with a dummy binary. `remove-tool` built-in guard confirmed. `install` dual-mode confirmed (env tool help + package install into project). `tool` escape hatch confirmed for 2 tools plus unknown-tool error path. No bugs found. 289 tests still passing.

---

## Post-Step-05 Bug Fix — Managed Python everywhere (Session 2026-06-07)

### Problem
`mocdem run Calculator` failed with `ModuleNotFoundError: No module named 'tkinter'`.
Root cause: every place MoC-DEM spawned uv as a subprocess — `sync.py`, `run.py`, `init.py`, `versions.py`, and `install.ps1` Phases 8 and 9 — was letting uv resolve Python from PATH or from `config.json tools.python.exe`, both of which pointed at the embeddable shim at `Tools\Python\python.exe`. The shim is a minimal portable build that intentionally omits tkinter, Tcl/Tk, and other stdlib extensions. All project venvs were therefore being built on a Python with an incomplete stdlib.

### Root cause chain
1. `config.json tools.python.exe` pointed at the shim (`Tools\Python\python.exe`, 3.12.9)
2. `sync.py` stripped `VIRTUAL_ENV` and `UV_PROJECT_ENVIRONMENT` from subprocess env but never injected `UV_PYTHON` — uv fell back to PATH, found shim first
3. `run.py` called `subprocess.run` with no `env` argument at all — same fallback
4. `init.py`, `versions.py` — same pattern
5. `install.ps1` Phase 8 set `$env:UV_PYTHON = ""` before CLI venv sync — deliberately cleared it, letting uv pick the shim

### Why the shim exists and must stay
`Tools\Python\python.exe` is the bootstrap Python for fresh installs. On a new machine, uv doesn't exist yet — the shim gives `install.ps1` something to run before the managed binary is downloaded in Phase 4. Deleting it breaks fresh installs. Its role is install-time bootstrap only.

### Fix — shared helper in config.py
Added two functions to `config.py` (the one module all CLI files already import):

```python
def managed_python_exe() -> str:
    # Returns managed_exe from config if present and on disk, else falls back to exe
    ...

def uv_env(base_env=None) -> dict:
    # Strips VIRTUAL_ENV + UV_PROJECT_ENVIRONMENT, injects UV_PYTHON → managed binary
    ...
```

**Files changed:**
- `config.py` — added `managed_python_exe()` and `uv_env()`
- `config.json` — `tools.python.exe` updated to managed binary path; `tools.python.managed_exe` added (belt-and-suspenders); `version` corrected to `3.12.13`
- `sync.py` — `_sync_python()` now calls `config.uv_env()` instead of hand-rolling env dict
- `run.py` — `subprocess.run(cmd, cwd=...)` now passes `env=config.uv_env()`
- `init.py` — `uv init` subprocess now passes `env=config.uv_env()`
- `versions.py` — `uv python install` subprocess now passes `env=config.uv_env()`
- `install.ps1` — Phase 4 comment added explaining shim's bootstrap-only role; Phase 8 and 9 now set `$env:UV_PYTHON` to the managed binary before syncing, clear after
- `test_run.py` — all 5 happy-path tests now also patch `mocdem.run.config.uv_env` (returns `{}`) to prevent the second `config.load()` call inside `uv_env()` from hitting real config with the test's empty mock

### Test failure and fix
After adding `config.uv_env()`, 5 tests in `test_run.py` failed:
```
Error running project: 'python'
```
The tests patched `mocdem.run.config.load` but `uv_env()` calls `config.load()` through its own module namespace — the patch didn't intercept that second call. It hit the real config.json, tried `cfg["tools"]["python"]`, got `KeyError: 'python'` on the test's empty `tools: {}` mock dict. Fix: add `patch("mocdem.run.config.uv_env", return_value={})` to all 5 happy-path tests.

### Verification
**`mocdem verify cli`:** 289 passed, ruff clean ✅
**`mocdem clean Calculator` → `mocdem sync Calculator` → `mocdem run Calculator`:** Calculator GUI launched successfully. uv used CPython 3.12.13 (managed), tkinter present, no rebuild loop. ✅

### CLI venv rebuild
Old CLI venv was built on the shim (3.12.9 per `pyvenv.cfg`). Deleted manually, rebuilt via `mocdem check` on fresh terminal after dot-sourcing `startdev.ps1`. New venv built on 3.12.13. No rebuild on subsequent calls. ✅

### Pattern established
**Always use `config.uv_env()` when spawning uv subprocesses.** Never call `subprocess.run([uv_exe, ...])` without it. The helper is the single enforcement point — if the managed Python path ever changes, only `config.json` and `managed_python_exe()` need updating.

**Test pattern:** Any test that patches `config.load` and calls code that internally uses `config.uv_env()` must also patch `config.uv_env` directly. The two functions have separate module-level call paths.

---

## Step 04 — Post-walk: venv rebuild loop (Session 2026-06-07)

### Bug discovered during terminal testing of `mocdem run Calculator`

**Symptom:** Every `mocdem` command triggered:
```
Using CPython 3.12.9 interpreter at: Tools\Python\python.exe
Removed virtual environment at: CLI\.venv
Creating virtual environment at: CLI\.venv
```
The CLI venv was being destroyed and rebuilt on every single command.

**Root cause — two compounding issues in `startdev.ps1`:**

1. **PATH order:** The shim block ran *after* the managed Python block and prepended
   `Tools\Python` to PATH, pushing it ahead of the managed 3.12.13 binary:
   ```
   Tools\Python (3.12.9) → managed\cpython-3.12.13 → ...
   ```
   When uv rebuilt the venv without `--python` explicit, it walked PATH and found 3.12.9
   first. The venv was built on 3.12.9. But `UV_PYTHON` pointed to 3.12.13. On every
   subsequent `uv run --project CLI` call (i.e. every `mocdem` command), uv detected a
   version mismatch between the venv (3.12.9) and `UV_PYTHON` (3.12.13) and rebuilt.

2. **Junction sort bug:** `Sort-Object Name | Select-Object -Last 1` on the managed dir
   could pick the junction `cpython-3.12-windows-x86_64-none` over the real directory
   `cpython-3.12.13-windows-x86_64-none` depending on sort order (hyphen sorts before
   dot in ASCII). Currently works by accident but fragile — a second managed version
   would break it.

**Fix — `startdev.ps1`:**
- Removed the portable Python shim block (`Tools\Python` no longer added to PATH).
  `UV_PYTHON` already points to the managed binary — the shim is redundant and harmful.
- Added `Where-Object { -not $_.LinkType }` to the `$MANAGED` resolution to filter out
  junctions, ensuring only real versioned directories are candidates.
- Added explanatory comment documenting why the shim was removed.

**Verification:**
- `mocdem check` ran twice with no venv rebuild. ✅
- `mocdem run Calculator` gave clean "no entry point" error with no venv rebuild. ✅
- `pyvenv.cfg` still shows 3.12.9 in current session (old PATH still active from
  previous dot-source). Will update to 3.12.13 on next fresh terminal + dot-source.
  Both versions satisfy `requires-python = ">=3.12,<3.13"` — functionally identical.

**Incident notes:**
- `mocdem run` via MCP caused orphaned processes earlier this session that locked
  `CLI\.venv\Scripts`. Lesson: killing the MCP server python process from Task Manager
  releases venv handles without closing Claude Desktop. Claude Desktop auto-reconnects.
- Rule confirmed: never call `mocdem run` from MCP on any project with an entry point.

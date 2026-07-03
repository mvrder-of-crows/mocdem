# Step 23 — Shell & Subprocess Cleanup

## Status
DONE (CLI side) — mcp_server.py portion blocked on manual elevated-terminal edit

## Implementation notes (2026-06-30)
Full audit grep run across `CLI/src/mocdem/` per the step's instructions.
Findings and fixes:

- `kill.py`: replaced `powershell -Command Get-Process` + `taskkill /F` (shell=True)
  with `psutil.process_iter()` / `psutil.Process(pid).kill()`. No more shell-out
  at all in this file. `tests/test_kill.py` rewritten to mock psutil instead of
  subprocess.
- `chat.py`: `run()` no longer shells out via `cmd /c start "title" cmd /k <inner>`;
  now uses `process.spawn_console()`. Dropped the now-unused `subprocess` import.
  Lost the custom window title ("MoC-DEM Chat") as a tradeoff -- acceptable per
  the step's stated goal of eliminating cmd.exe spawns.
- `process.py`: `spawn_detached()`/`spawn_console()` extended with a `cwd` param
  so chat.py didn't need its own ad-hoc subprocess call.
- `restart.py`, `export.py`: remaining `powershell.exe` references are genuine
  justified exceptions (dot-sourcing a `.ps1` is a PowerShell-only language
  feature; closing the parent PowerShell window by name; bootstrap script for a
  target machine with no Python yet) -- annotated with "Step 23 audit note"
  comments explaining why each is not a missed stdlib replacement.
- Confirmed via grep: zero `shell=True` and zero unjustified `powershell` hits
  remain in `CLI/src/mocdem/`. `sync.py`, `map.py`, `observer.py` were already
  clean (no shell-out found).

**Blocked / deferred:** `Projects/DevMCP/mcp_server.py` is root-of-trust
protected (`attrib +R`) and refuses agent writes outright -- the error message
itself says "Modify manually from an elevated terminal: attrib -R, edit,
attrib +R." No staged-file MCP tool was available this session to route around
it. Findings for next manual pass:
  - `get_running_processes()` (~line 1137-1153): shells out to
    `tasklist /FO CSV /NH` with `shell=True`. This IS a clean psutil swap
    (same pattern as kill.py's fix) -- but `psutil` is not yet a dependency of
    the DevMCP project (`Projects/DevMCP/pyproject.toml` has no psutil entry).
    Needs `uv add psutil` in that project first.
  - `_run()`, `launch_app()`, `start_job()`: all use `shell=True` on an
    arbitrary agent-supplied command string (pipes/redirects/&&) -- this is
    load-bearing, not a missed replacement. Justified exception.
  - `screenshot()` / `screenshot_sequence()`: shell out to `powershell -Command`
    running GDI+ (`System.Drawing.Bitmap`/`CopyFromScreen`) to capture the
    screen. No stdlib equivalent; would require a new dependency (e.g. `mss`)
    to remove. Justified exception, flagged for a future step if desired.

Verified: `run_project_check(test)` on CLI/ = 836 passed, 0 failed (191.18s,
includes the 1 lint-timeout retry that was transient). `run_project_check(lint)`
= all checks passed.

## Depends on
Step 20 (process abstraction) — required. Step 21 (security abstraction) —
recommended first (removes the icacls/attrib calls, shrinking the scope here).

## What this step covers
Audit and replace all Windows-specific shell invocations scattered through the
CLI. The primary targets are inline `powershell` subprocess calls that perform
operations Python's stdlib handles cross-platform. After this step, no file in
`CLI/src/mocdem/` spawns `powershell` or `cmd.exe` for filesystem or process
operations.

## Audit targets

### powershell calls to replace with stdlib
| Current pattern | Replacement |
|---|---|
| `powershell Start-Process <exe>` | `process.spawn_detached()` (Step 20) |
| `powershell -Command (Get-Item ...).Length` | `Path.stat().st_size` |
| `powershell -Command Get-ChildItem` | `Path.iterdir()` or `os.listdir()` |
| `powershell -Command Copy-Item` | `shutil.copy2()` |
| `powershell -Command Remove-Item -Recurse` | `shutil.rmtree()` |
| `powershell -Command Expand-Archive` | `zipfile.ZipFile.extractall()` |
| `powershell -Command Invoke-WebRequest` | `requests.get()` (already used) |

### cmd.exe / shell=True calls
- Any `subprocess.run(..., shell=True)` that passes a Windows-style command
  string. Replace with explicit list form or stdlib equivalents.
- `startdev.ps1` and other `.ps1` scripts invoked from Python: audit whether
  these can be replaced with Python logic or need a cross-platform equivalent
  (e.g. a `.sh` counterpart generated alongside the `.ps1`).

### MCP server
`mcp_server.py` may contain `powershell` calls in tool implementations.
These need the same treatment via the staged-file workflow.

## Files to touch (audit first, then fix)
- `CLI/src/mocdem/install_tool.py` — extraction (zip, tar.gz), Start-Process
- `CLI/src/mocdem/sync.py` — any shell=True invocations
- `CLI/src/mocdem/map.py` — directory traversal (should already use pathlib)
- `CLI/src/mocdem/observer.py` — any shell calls
- `CLI/src/mocdem/startdev.py` / `startdev.ps1` — cross-platform startup
- `Projects/DevMCP/mcp_server.py` — staged-file workflow

## Implementation detail
Run a grep for `powershell`, `cmd.exe`, `shell=True` across all Python files
in `CLI/src/mocdem/` at the start of this step to get the full hit list before
writing any code. Fix in dependency order: install/extract first (most
impactful), then map/observer (lower risk), then startdev (most complex —
the `.ps1` may need a sibling `.sh` for Unix).

For archive extraction, prefer `zipfile` for `.zip` and `tarfile` for `.tar.gz`
over shelling out — both are in stdlib, handle paths portably, and avoid the
Windows long-path issues that have bitten `Expand-Archive` in the past.

## Done criteria
- `grep -r "powershell\|shell=True" CLI/src/mocdem/` returns zero hits
  (or any remaining hits are documented with a justification comment).
- Extraction, file copy, and directory operations all use Python stdlib.
- `process.spawn_detached()` is the sole path for detached background launch.
- `run_tests` + `run_ruff_check` pass.

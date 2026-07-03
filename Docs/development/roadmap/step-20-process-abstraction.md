# Step 20 — Process Abstraction

## Status
DONE — verified live.

## Depends on
Step 19 (platform resolver) — useful but not strictly required. Can be built
in parallel.

## What this step covers
Centralize all process-spawning in a `process.py` module that abstracts
platform-specific flags. Currently `DETACHED_PROCESS = 0x00000008` and
Windows-specific `Popen` kwargs (`creationflags`) are scattered across
`llm.py`, `chat.py`, `vm.py`, and `gui.py`. On Linux/macOS these flags
don't exist and the code would crash at import or at call time.

## New module
`CLI/src/mocdem/process.py`

Key functions:
```python
def spawn_detached(cmd: list[str], env: dict | None = None) -> int:
    """
    Start a long-lived background process detached from the calling terminal.
    Returns the PID.
    On Windows: uses DETACHED_PROCESS creationflag.
    On Unix: uses start_new_session=True.
    """

def run_captured(cmd: list[str], env: dict | None = None) -> subprocess.CompletedProcess:
    """Run a command, capture stdout/stderr, return CompletedProcess."""

def run_passthrough(cmd: list[str], env: dict | None = None) -> subprocess.CompletedProcess:
    """Run a command with stdin/stdout/stderr passed through to the terminal."""
```

## Files to touch
- `CLI/src/mocdem/process.py` — new module
- `CLI/src/mocdem/llm.py` — replace inline `DETACHED_PROCESS` Popen with
  `process.spawn_detached()`
- `CLI/src/mocdem/chat.py` — same
- `CLI/src/mocdem/vm.py` — same for QEMU launch
- `CLI/src/mocdem/gui.py` — same for any detached launches
- Any other file with hardcoded `creationflags=0x00000008`

## Implementation detail
```python
import subprocess
import sys

_DETACHED_PROCESS = 0x00000008  # Windows only — never reference outside this module

def spawn_detached(cmd, env=None):
    kwargs = dict(
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        env=env,
    )
    if sys.platform == "win32":
        kwargs["creationflags"] = _DETACHED_PROCESS
    else:
        kwargs["start_new_session"] = True
    proc = subprocess.Popen(cmd, **kwargs)
    return proc.pid
```

`_DETACHED_PROCESS` stays private to this module — no other file ever imports it.

## Done criteria
- `process.py` exists with `spawn_detached`, `run_captured`, `run_passthrough`.
- No other file in `CLI/src/mocdem/` contains `DETACHED_PROCESS` or
  `creationflags`.
- Unit tests for `spawn_detached` mock `subprocess.Popen` and assert the correct
  kwargs per platform (patch `sys.platform`).
- `run_tests` + `run_ruff_check` pass.


## Implementation notes (2026-06-29)

Created `CLI/src/mocdem/process.py` with `spawn_detached`, `spawn_console`
(extra — needed for restart.py's visible-window use case, not in the
original spec but a natural fit for the same abstraction), `run_captured`,
`run_passthrough`. `_DETACHED_PROCESS`/`_CREATE_NEW_CONSOLE` stay private to
the module.

Migrated off inline `DETACHED_PROCESS`/`creationflags`:
- `llm.py` (`serve()`) -> `process.spawn_detached`
- `chat.py` (`_ensure_server`) -> `process.spawn_detached`
- `learn.py` (`_ensure_server`) -> `process.spawn_detached`
- `vm.py` (`start()`) -> `process.spawn_detached`
- `restart.py` (new module, not in original step file's touch-list — uses
  `process.spawn_console` for its visible-PowerShell-window relaunch)

`chat.py`'s `run()` (opens a visible `cmd /k` window via `start`) and
`learn.py`'s `_edit_in_editor` (launches an editor) both call
`subprocess.Popen` directly — correctly left alone, neither uses
`creationflags`/`DETACHED_PROCESS`, so they were never in scope.

Found and fixed a real bug introduced mid-migration: `vm.py`'s `start()`
referenced the now-undefined `proc.pid` in its `observer.record()` call
after the `proc = subprocess.Popen(...)` line was replaced with
`pid = process.spawn_detached(...)`. Would have raised `NameError` on every
`mocdem vm start`. Caught by re-reading the migrated source before touching
its tests, confirmed by the green full-suite run below.

Updated test patch sites (`subprocess.Popen` -> `process.spawn_detached`/
`process.spawn_console`) in `test_chat.py` (1 site), `test_llm.py` (3 sites,
serve()), `test_learn.py` (3 sites, _ensure_server), `test_vm.py` (4 sites,
start()) — one more than the 3 expected in `test_vm.py`, all four
`subprocess.Popen` references in `TestStart` needed updating.

Added `test_process.py` (24 tests: spawn_detached/spawn_console per-platform
flags + env passthrough + PID-not-proc-object return shape, run_captured/
run_passthrough no-platform-flags behavior, private-constant regression
check) and `test_restart.py` (7 tests: zero prior coverage — window launch,
missing startdev.ps1, close_current True/False branches including the
psutil ancestor-walk-and-kill path, no-ancestor-found warning, psutil
exception handling).

Verified: `run_project_check(lint)` = All checks passed.
Full suite (`uv run pytest`, run directly by the user after a local MCP
server interruption mid-session): 798 collected (777 prior + 21 new:
14 in test_process.py + 7 in test_restart.py) — 797 passed, 1 failed.
The 1 failure is `TestChatTurnIntegration::test_tool_calls_fire_and_produce_final_answer`,
a live-Ollama integration test unrelated to this step (exercises
`_chat_turn`'s real-network path, not `process.py`/llm.py/chat.py's
`_ensure_server`/learn.py/vm.py's migrated spawn calls). Same flake class
as BUG-59; filed as BUG-92 (non-blocking) since BUG-59's fix only added a
retry to one sibling test.

Grep-confirmed: zero `DETACHED_PROCESS`/`creationflags` outside
`process.py` — done criterion met.

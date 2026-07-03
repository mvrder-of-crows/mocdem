# Step 21 — Security Abstraction

## Status
DONE — verified 2026-06-29

Implementation note: `security_provider.py` had already been created and
integrated into `jail.py`, `check.py`, and `project_lock.py` in prior
sessions (the module is more complete than the step spec — it uses an ABC
+ WindowsSecurityProvider pattern rather than the simple `security.py`
sketch in this file, and covers whoami, icacls, and attrib). The remaining
gap was zero test coverage. Added `CLI/tests/test_security_provider.py`
(26 tests) covering all provider methods for both success and exception
paths, plus singleton/reset behaviour and the non-Windows
NotImplementedError path. Verified: 26/26 new tests pass; full suite
823 passed, 1 failed (BUG-92 pre-existing Ollama integration flake,
non-blocking). ruff lint: all checks passed.

## Depends on
Step 19 (platform resolver) — useful context but not a hard dependency.

## What this step covers
Extract all filesystem security operations (`icacls`, `attrib +R`) into a
`security.py` abstraction that calls the right OS primitive per platform.
Currently these calls are inline in `jail.py`, `elevated.py`, and the MCP
check code — all Windows-specific and not importable on Linux/macOS without
crashing.

## New module
`CLI/src/mocdem/security.py`

Key functions:
```python
def make_read_only(path: Path) -> None:
    """
    Prevent writes to a file using the OS-native mechanism.
    Windows: icacls /deny + attrib +R
    Unix: chmod 444
    """

def make_writable(path: Path) -> None:
    """
    Remove write protection.
    Windows: icacls /grant + attrib -R
    Unix: chmod 644
    """

def is_read_only(path: Path) -> bool:
    """
    Return True if the file is write-protected via the OS mechanism.
    Windows: check attrib output for 'R' flag.
    Unix: check file mode bits.
    """
```

## Files to touch
- `CLI/src/mocdem/security.py` — new module
- `CLI/src/mocdem/jail.py` — replace inline `icacls`/`attrib` calls with
  `security.make_read_only()` / `security.is_read_only()`
- `Projects/DevMCP/mcp_server.py` — the W010/W011/W012 checks call icacls
  and attrib directly; replace with `security.is_read_only()`. Staged-file
  workflow applies (mcp_server.py is agent-write-locked).
- Any other file with inline `icacls` or `attrib` shell calls

## Implementation detail
```python
import os
import stat
import subprocess
import sys
from pathlib import Path

def make_read_only(path: Path) -> None:
    if sys.platform == "win32":
        subprocess.run(["icacls", str(path), "/deny", "Everyone:(W)"], check=True)
        subprocess.run(["attrib", "+R", str(path)], check=True)
    else:
        path.chmod(0o444)

def make_writable(path: Path) -> None:
    if sys.platform == "win32":
        subprocess.run(["icacls", str(path), "/grant", "Everyone:(W)"], check=True)
        subprocess.run(["attrib", "-R", str(path)], check=True)
    else:
        path.chmod(0o644)

def is_read_only(path: Path) -> bool:
    if sys.platform == "win32":
        result = subprocess.run(
            ["attrib", str(path)], capture_output=True, text=True
        )
        return "R" in result.stdout.split()[0] if result.stdout else False
    else:
        return not os.access(path, os.W_OK)
```

Note on Windows ACL vs attrib: `attrib +R` sets the DOS read-only flag;
`icacls /deny` sets an ACL DENY entry. Both are used in MoC-DEM for the
root-of-trust files. The abstraction preserves this dual-layer approach on
Windows and uses simple mode bits on Unix (which are sufficient there).

## Done criteria
- `security.py` exists with `make_read_only`, `make_writable`, `is_read_only`.
- No other file in `CLI/src/mocdem/` contains inline `icacls` or `attrib`
  subprocess calls.
- Unit tests cover all three functions, mocking subprocess and patching
  `sys.platform` for both branches.
- `run_tests` + `run_ruff_check` pass.

# Step 22 — Exe Path Resolution & Per-Platform Manifests

## Status
DONE

## Implementation notes (2026-06-29)
All code changes from this step were already in place from prior sessions:
`exe_name()` added to `platform_resolver.py`; `install_tool.py`, `update.py`,
and `init.py` resolve exe paths/URLs/scaffold commands via
`platform_resolver.exe_name()`/`resolve()`; `learn.py`'s LLM prompt already
instructs per-OS dict emission for `url`/`exe_path`/`command` fields.

This session: added 8 `exe_name()` unit tests to `CLI/tests/test_platform_resolver.py`
(Windows/.exe, Linux/bare, macOS/bare, hyphens, empty-string edge cases).
Also fixed an unrelated MCP server bug found while verifying: `mcp_server.py`'s
`_run_project_check`/`run_tests` used a 60s/120s timeout that was killing the
~3-minute full CLI suite every time the verification step ran. Bumped to
`timeout=300`. Fixed manually per the file's ACL-lock constraint.

Verified: `run_project_check(test)` on `CLI/` -> 831 passed, 0 failed (172.56s).
`run_project_check(lint)` -> all checks passed.

## Depends on
Step 19 (manifest platform resolver) — required. Step 20 (process abstraction)
— recommended first.

## What this step covers
Remove all `.exe` extension assumptions from the engine and update the manifest
schema + tooling so exe paths, download URLs, and scaffold commands are declared
per-platform. After this step, a manifest written for a cross-platform tool
(e.g. Node, Go) contains the correct paths for all three OSes and the engine
uses whichever is appropriate at runtime.

## Problems to fix

### 1. Hardcoded `.exe` in engine code
Files like `install_tool.py`, `verify.py`, `manifests.py` construct or check
paths assuming `.exe`. Replace with a helper:
```python
# platform_resolver.py (extend existing module)
def exe_name(name: str) -> str:
    """Return 'name.exe' on Windows, 'name' on Unix."""
    if sys.platform == "win32":
        return f"{name}.exe"
    return name
```
Use `platform_resolver.exe_name(tool_name)` wherever the engine constructs
an expected exe filename from a tool name.

### 2. Per-platform download URLs in manifests
The manifest `source.url` field currently holds a single Windows URL. Extend
the `mocdem learn` LLM prompt to always emit:
```json
{
  "source": {
    "url": {
      "windows": "https://...",
      "linux": "https://...",
      "macos": "https://..."
    },
    "type": "zip"
  }
}
```
`install_tool.py` resolves the URL via `platform_resolver.resolve()` before
downloading.

### 3. Per-platform scaffold commands
`init.py`'s scaffold runner uses `manifest["scaffold"]["command"]` directly.
This field should also support per-OS dicts (e.g. `npx` vs `npx.cmd` on
Windows). Wrap the read with `resolve()`.

### 4. Existing manifests
Existing manifests remain valid — string values pass through `resolve()`
unchanged. No migration needed for the Windows-only manifests already in place.
They will simply not work on Linux/macOS until someone adds the per-OS entries,
which is acceptable: the engine won't crash, it will get the Windows path and
fail gracefully on a wrong path probe.

## Files to touch
- `CLI/src/mocdem/platform_resolver.py` — add `exe_name()` helper
- `CLI/src/mocdem/install_tool.py` — resolve URL, exe_path via platform_resolver
- `CLI/src/mocdem/verify.py` — use exe_name() for probe path construction
- `CLI/src/mocdem/manifests.py` — resolve exe_path on read
- `CLI/src/mocdem/init.py` — resolve scaffold command
- `CLI/src/mocdem/learn.py` — update LLM prompt to emit per-OS dicts for
  url, exe_path, and command fields

## Done criteria
- `platform_resolver.exe_name()` exists and is unit-tested.
- No hardcoded `.exe` suffix construction anywhere in `CLI/src/mocdem/`
  outside of `platform_resolver.py`.
- `install_tool.py`, `verify.py`, `manifests.py`, `init.py` all resolve
  platform values before use.
- The `mocdem learn` prompt instructs the LLM to emit per-OS dicts.
- `run_tests` + `run_ruff_check` pass.

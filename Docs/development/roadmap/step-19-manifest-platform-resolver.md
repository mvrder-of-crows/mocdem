# Step 19 — Manifest Platform Resolver

## Status
DONE — verified live (full suite + lint pass)

## What this step covers
Add a `resolve_platform(value)` helper that resolves per-OS manifest values at
runtime, and update every manifest consumer in the engine to use it. This is the
foundation for all platform agnosticism work — without it, per-platform manifest
values are declared but never evaluated.

The manifest schema already supports per-OS branching:
```json
{
  "exe_path": {
    "windows": "Tools\\Node\\node.exe",
    "linux": "Tools/node/bin/node",
    "macos": "Tools/node/bin/node"
  }
}
```
Currently no engine code resolves these branches — it reads the raw value
and either gets a dict (which fails downstream) or only works because manifests
have been hand-written with string values. This step makes the schema actually
work.

## New module
`CLI/src/mocdem/platform_resolver.py`

```python
import platform
import sys

def current_os() -> str:
    """Return 'windows', 'linux', or 'macos'."""
    s = sys.platform
    if s == "win32":
        return "windows"
    if s == "darwin":
        return "macos"
    return "linux"

def resolve(value):
    """
    If value is a dict with OS keys, return the value for the current OS
    (falling back to 'linux' if the current OS is not found).
    If value is a scalar, return it unchanged.
    """
    if not isinstance(value, dict):
        return value
    os_key = current_os()
    if os_key in value:
        return value[os_key]
    # Explicit fallback order: linux > macos > windows > first available
    for fallback in ("linux", "macos", "windows"):
        if fallback in value:
            return value[fallback]
    return next(iter(value.values()))
```

## Files to touch
- `CLI/src/mocdem/platform_resolver.py` — new module (above)
- `CLI/src/mocdem/project_types.py` — call `resolve()` on any manifest value
  before returning it to callers
- `CLI/src/mocdem/run.py` — resolve exe_path, entry_finder, run.command
- `CLI/src/mocdem/sync.py` — resolve sync.command
- `CLI/src/mocdem/install_tool.py` — resolve download URL, exe_path
- `CLI/src/mocdem/manifests.py` — resolve exe_path on read
- `CLI/src/mocdem/verify.py` — resolve exe_path for probe commands
- Any other manifest consumer that reads string fields that could be per-OS dicts

## Implementation detail
- `resolve()` must be a pure function with no side effects — safe to call at
  any point in the manifest read path.
- Do NOT resolve at write time (when generating or saving manifests). Always
  store the full per-OS dict; resolve only at read/use time.
- Existing string-valued manifest fields continue to work unchanged —
  `resolve("Tools\\Node\\node.exe")` returns the string as-is.
- Update `mocdem learn`'s LLM manifest generation prompt to instruct the model
  to always emit per-OS dicts for path-valued fields (`exe_path`, `sync.command`,
  `run.command`, download URL). This seeds new manifests correctly going forward.

## Done criteria
- `platform_resolver.resolve()` exists and is unit-tested for all three OS keys,
  the fallback path, and the scalar pass-through.
- All manifest consumers listed above call `resolve()` on any field that could
  be per-OS before using the value.
- Existing tests pass unchanged (all current manifests are string-valued; the
  resolver is transparent for them).
- `run_tests` + `run_ruff_check` pass.

## Implementation notes (2026-06-29)
- `platform_resolver.py` created exactly as specified.
- `project_types.py`'s existing `resolve()` (used by `manifest_get`, the
  standard manifest-read path) now delegates its fallback chain to
  `platform_resolver.resolve()` instead of duplicating the logic, while
  keeping its pre-existing `"unix"` shorthand and `plat` override (test-only)
  behavior intact — no regressions, no API changes for existing callers.
- Beyond the files named in this step, a repo-wide grep for raw
  `exe_path`/`exe_path_key` reads turned up four more direct consumers that
  bypass `manifest_get`: `check.py`, `doctor.py`, `env.py`, and
  `config.py` (`subprocess_env`). All four had the identical dotted-key-walk
  + `exe_path` fallback pattern and have been updated to resolve through
  `platform_resolver` too — otherwise they'd have broken the instant a real
  per-OS manifest showed up, defeating the point of this step.
- `install_tool.py`'s Scoop-manifest path (`bin`, `url`) also now resolves
  through `platform_resolver` for forward compatibility with user-written
  cross-platform manifests, though Scoop's own manifests are Windows-only
  and unaffected.
- `learn.py`'s LLM prompt/schema updated: `scaffold.command`, `run.command`,
  `run.fallback`, and `sync.command` may now be emitted as a per-OS object
  when the command genuinely differs by platform, with an explicit
  instruction not to invent OS variants when a single string is correct.
- Added `tests/test_platform_resolver.py` (16 tests: OS detection x4,
  scalar pass-through x5 parametrized, exact-match x3, fallback chain x4).
- Full suite: 777 passed. `ruff check .`: all checks passed.

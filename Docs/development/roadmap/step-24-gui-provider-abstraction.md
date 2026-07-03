# Step 24 — GUI Provider Abstraction

## Status
DONE

## Implementation notes (2026-06-30)
Created `CLI/src/mocdem/gui_provider.py`: `GUIError` exception (providers
raise this instead of calling console.print/sys.exit -- error presentation
stays CLI policy, in gui.py), `GUIProvider` ABC (find_window, focus,
click_element, click_at, type_text, set_field, screenshot, tile -- close to
the step file's sketch, with two deliberate refinements: type_text(text)
takes no window arg per spec -- gui.py calls focus() then type_text(),
separating "set focus" from "type into whatever has focus"; tile() returns
bool, not None, so gui.py can report whether the agent window was actually
found and placed), and `WindowsGUIProvider` (the full pywinauto + Win32
implementation, moved verbatim in behavior from the pre-Step-24 gui.py).
`get_provider()` dispatches on `sys.platform` (not a config key -- there's
no "GUI engine" choice the way there's an LLM framework or VM engine),
raising `NotImplementedError` with a clear message on non-Windows; never
crashes on import.

`gui.py` rewritten as a thin CLI/policy dispatch layer: resolves the
provider via `gui_provider.get_provider()`, performs the jail check (the
one piece of policy Step 24 explicitly keeps here -- needs the window's exe
from `provider.find_window()`), handles dry-run short-circuiting, catches
`GUIError` and presents it, and records to Logbook via `observer.record()`.
Grep-confirmed zero `pywinauto`/`win32`/`psutil` imports remain in `gui.py`.

Found and fixed a real pre-existing bug while writing tests: every dry-run
message in gui.py used `f"[dim][dry-run][/dim] Would ..."` -- Rich markup
interprets `[dry-run]` as an (invalid) style tag, not literal text, so the
literal string "dry-run" never actually appeared in any dry-run output, in
any command, since this code was first written (pre-dates Step 24 entirely
-- carried over unchanged from the original gui.py). Fixed by escaping the
bracket (`\\[dry-run]`) in all 7 occurrences. Caught only because this step
added the first-ever test coverage for gui.py (zero existed before, per the
repo-wide health check).

Added `CLI/tests/test_gui.py` (31 tests) covering gui.py's dispatch/policy
layer by mocking `gui_provider.get_provider()` (never pywinauto/win32api
directly, per the step's explicit test guidance) -- jail check, dry-run
short-circuiting, provider delegation arguments, GUIError->exit translation,
Logbook recording, and screenshot's jail-scoped output-path handling.
Added `CLI/tests/test_gui_provider.py` (31 tests) covering
WindowsGUIProvider's actual mechanics (window matching, exe resolution,
element-tree exact/substring matching, click_at bounds-checking and
message-post vs. physical delivery, screenshot, tile with/without an agent
window) by mocking pywinauto/win32api/pyautogui at the point the provider
imports them.

Verified: `run_project_check(test)` on CLI/ = 895 passed, 3 skipped (0
failed -- 898 collected, up from 836 pre-Step-24: +62 new tests).
`run_project_check(lint)` = all checks passed. Live sanity check:
`mocdem gui find-window Notepad` and `mocdem gui focus Notepad --dry-run`
ran cleanly through the new dispatch path with no import errors.

## Depends on
Step 20 (process abstraction), Step 21 (security abstraction),
Step 23 (shell/subprocess cleanup) — all recommended first.

## What this step covers
Extract the Windows-specific GUI automation backend (pywinauto, Win32,
WM_LBUTTONDOWN) into a `gui_provider.py` abstraction with a
`WindowsGUIProvider` as the v1 implementation, mirroring the pattern
established by `llm_provider.py` and `vm_provider.py`. Define the interface
so Linux and macOS backends can be added without touching `gui.py` or the
DevMCP tools.

This step does NOT implement Linux or macOS backends. It restructures the
existing Windows code to sit behind an interface, so adding a backend later
is additive. The same "don't design without a second backend" principle that
applied to `llm_provider.py` v1 applies here — the interface is shaped by
what Windows needs, but cleanly separated.

## New module
`CLI/src/mocdem/gui_provider.py`

```python
from abc import ABC, abstractmethod
from pathlib import Path

class GUIProvider(ABC):
    @abstractmethod
    def find_window(self, partial_title: str) -> dict | None:
        """Return window info dict or None if not found."""

    @abstractmethod
    def focus(self, partial_title: str) -> None:
        """Bring a window to the foreground."""

    @abstractmethod
    def click_element(self, partial_title: str, element: str) -> None:
        """Click a named UI element inside a window."""

    @abstractmethod
    def click_at(self, partial_title: str, x: int, y: int, physical: bool = False) -> None:
        """Click at screen coordinates relative to the window."""

    @abstractmethod
    def type_text(self, text: str) -> None:
        """Type text into the currently focused element."""

    @abstractmethod
    def set_field(self, partial_title: str, field: str, value: str) -> None:
        """Set a named field's value inside a window."""

    @abstractmethod
    def screenshot(self, partial_title: str, out_path: Path) -> Path:
        """Capture the window to a file. Returns the output path."""

    @abstractmethod
    def tile(self, partial_title: str) -> None:
        """Tile the target window left, Claude window right."""


class WindowsGUIProvider(GUIProvider):
    """Windows implementation using pywinauto + Win32 (extracted from gui.py)."""
    # ... move existing implementation here ...


def get_provider() -> GUIProvider:
    """Return the appropriate provider for the current OS."""
    import sys
    if sys.platform == "win32":
        return WindowsGUIProvider()
    raise NotImplementedError(
        f"GUI automation not yet implemented for platform: {sys.platform}. "
        "Contributions welcome — implement GUIProvider and register it here."
    )
```

## Files to touch
- `CLI/src/mocdem/gui_provider.py` — new module (ABC + WindowsGUIProvider)
- `CLI/src/mocdem/gui.py` — thin dispatch layer; all implementation moves to
  `gui_provider.py`. `gui.py` calls `gui_provider.get_provider()` and delegates.
  The jail check (window exe must be inside MoC-DEM root) stays in `gui.py`
  since it's policy, not platform logic.
- Tests — `test_gui.py` should mock `gui_provider.get_provider()` rather than
  patching pywinauto directly, so tests run on all platforms.

## Implementation detail
Move the implementation in phases:
1. Create the ABC and `get_provider()` stub.
2. Move `WindowsGUIProvider` implementation, delegating from existing `gui.py`
   functions.
3. Update `gui.py` to call `get_provider()` and delegate. Keep the jail check
   and logging in `gui.py`.
4. Update tests to mock the provider rather than pywinauto.

Do NOT remove pywinauto from dependencies — it's still the Windows backend.
It should be a conditional/optional import inside `WindowsGUIProvider.__init__`
(imported only when the class is instantiated), so the module is importable on
Linux/macOS without pywinauto installed.

## Done criteria
- `gui_provider.py` exists with `GUIProvider` ABC and `WindowsGUIProvider`.
- `gui.py` contains no direct pywinauto or win32api imports — all Windows
  specifics are inside `gui_provider.py`.
- `get_provider()` raises `NotImplementedError` with a clear message on
  non-Windows (not a crash on import).
- Tests mock the provider interface and pass on all platforms (no pywinauto
  dependency in test suite itself).
- `run_tests` + `run_ruff_check` pass.

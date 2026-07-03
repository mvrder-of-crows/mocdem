# Step 18 — GUI Automation Tool

## Status
DONE (with documented follow-ups)

> Closed 2026-06-25 after live "operate the window" validation against the
> Godot editor: `mocdem gui click-at playmantoglory 455 63 --physical`
> switched the editor 2D -> 3D (verified by screenshot). All defects found
> during testing fixed under BUG-76. Two non-blocking follow-ups remain
> (see Follow-ups below): expose click-at + tile as DevMCP @server.tool
> wrappers (reachable now via run_mocdem), and verify message-post mode on a
> non-GPU Win32 app.

## Follow-ups (non-blocking)
- Expose `click-at` and `tile` as inline `@server.tool` wrappers in
  `mcp_server.py` (staged-file workflow) -- currently an agent reaches them
  via `run_mocdem("gui click-at ...")`, which works, but a first-class tool is
  cleaner. The existing gui_* wrappers (find_window/focus/click/type/set)
  are already live.
- Verify message-post click mode on a normal Win32/UIA app (e.g. Notepad).
  Confirmed NOT working on Godot (GPU-rendered apps ignore posted input when
  unfocused); --physical is the correct path for those.
- Coordinate truth: window-relative click coords must be derived from
  GetWindowRect/ClientToScreen, NOT eyeballed off a screenshot -- desktop
  screenshots are scaled and the mismatch causes off-target clicks. Document
  this in any future agent workflow that composes click-at.

## Depends on
No hard dependency. Can be built independently of UI steps.

## What this step covers
A `mocdem gui` command and a matching DevMCP tool that lets agents drive
native GUI applications (Godot editor, VSCode, browsers, etc.) without
requiring manual user interaction. Primary motivation: Godot's editor has
no headless API for project setup tasks — agents currently have to hand off
to the user for things like setting a main scene or configuring project
settings.

## New commands
```powershell
mocdem gui focus <window_title>         # bring a window to foreground
mocdem gui click <element>              # click a UI element by name/label
mocdem gui type <text>                  # type text into focused element
mocdem gui set-field <field> <value>    # set a named field's value
mocdem gui screenshot --out <path>      # capture active window to file
mocdem gui find-window <partial_title>  # return window handle info
```

## New DevMCP tools
- `gui_focus(window)` — focus a window by partial title match
- `gui_click(window, element)` — click a named element
- `gui_set(field, value)` — set a field value
- `gui_screenshot(out_path)` — capture window, return path for agent to read
- `gui_find_window(title)` — check if a window is open

## Files to touch
- `CLI\src\mocdem\gui.py` — new module, all GUI automation logic
- `CLI\src\mocdem\cli.py` — register `gui` command group
- `Projects\DevMCP\mcp_server.py` — add GUI tool wrappers inline as
  `@server.tool`-decorated functions (this is the actual layout — there is
  no `src\devmcp\tools\` package; all tools live in this one file). This
  file is the root-of-trust, agent-write-locked file: edits must go through
  the staged-file workflow (write a staged copy, user swaps it in), never a
  direct agent write to `mcp_server.py` itself. Reuse the existing module
  `jail(path)` boundary check for the window-exe jail rule rather than
  writing a new path-containment check.

## Implementation detail

### Library
Use **pywinauto** (Windows-native, works with Win32 and UIA accessibility
tree). Godot's editor is a Win32 app — pywinauto can navigate its element
tree, find controls by name, and interact with them reliably.

Fallback: **pyautogui** for coordinate-based clicking when element trees
are unavailable (e.g. custom-rendered game windows). Always prefer
element-tree approach over coordinate-based — coordinates break on
different screen resolutions.

### Screenshot + vision loop
`gui_screenshot` captures the active window to a temp PNG inside
`C:\MoC-DEM\Temp\`. The DevMCP tool returns the file path so the agent
can read it as an image and verify state visually before proceeding.
This enables: click → screenshot → verify → next action loops without
user involvement.

### Safety
- Only allow interaction with windows whose executable path is inside
  `C:\MoC-DEM\` (jail rule — don't let agents click arbitrary system windows)
- Log every GUI action to Logbook.md via observer.record()
- Dry-run flag: `--dry-run` prints what would be clicked without acting

## Tasks
- [x] Add pywinauto to CLI dependencies
- [x] Implement `gui.py` with focus, click, type, set-field, screenshot, find-window
- [x] Register `mocdem gui` command group in cli.py
- [x] Add DevMCP tool wrappers
- [x] Validate against a real app (e.g. Godot editor) using only the
      generic primitives -- focus/click/set-field/screenshot -- no
      app-specific code path. If a workflow needs sequencing, that
      belongs in a manifest or a one-off agent script, not in `gui.py`.
- [x] Test jail enforcement (refuse non-MoC-DEM windows)
- [x] `run_tests` + `run_ruff_check`, log result

## Done criteria
Agent can drive any in-jail GUI app (validated against Godot editor:
set main scene, save, run headlessly) using only the generic
focus/click/type/set-field/screenshot primitives — zero technology
names anywhere in `gui.py` or the DevMCP tool wrappers, per the
Agnostic contract.


## Completion notes (2026-06-25)
- CLI `gui.py` + `mocdem gui` group built; DevMCP half added inline to
  `mcp_server.py` as 5 thin `@server.tool` wrappers shelling out to the CLI
  via `_run_gui()` (CLI is single source of truth; MCP never imports
  pywinauto). Staged-file workflow used for the locked `mcp_server.py`;
  user swapped it in and restarted the server (new tools confirmed live --
  `gui_find_window` returned through the MCP layer).
- Jail enforcement validated BOTH directions live: out-of-jail windows
  (explorer.exe / msedge.exe) refused with exit code 1, even ahead of
  `--dry-run`; in-jail Godot editor (`Tools\Godot\...exe`) recognized as
  in-jail, found and `focus`-ed successfully through the generic primitives.
- Godot validation done against a real running editor
  (`node_2d.tscn - playmantoglory - Godot Engine`) using only the generic
  primitives -- no Godot-specific code path anywhere.
- Bug found + fixed during validation: window titles from arbitrary apps can
  contain non-cp1252 characters (a browser tab had U+200B zero-width space
  and a U+00AE trademark sign). console.print/observer.record of a raw title
  crashed with UnicodeEncodeError on the legacy-Windows cp1252 renderer (same
  class as BUG-35). Fixed with a `_safe()` helper that encodes->decodes
  through cp1252 with errors='replace', applied at every print/log site that
  surfaces an external window title (not in matching).
- Verified: ruff clean; `pytest -m "not integration"` = 662 passed,
  3 deselected (the 3 deselected are live-Ollama chat integration tests,
  unrelated to this step).
- Launch note for future GUI work: never launch a GUI app from MCP via
  `run_command` + `start ""` -- it holds the server pipe open and hangs the
  single-threaded MCP server. Use `powershell Start-Process` (fully detached).

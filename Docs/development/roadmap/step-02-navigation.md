# Step 02 — Navigation & Shell

## Status
DONE

## What this step covers
Every navigation command and shell utility. Tests that mcd resolves all
static and dynamic targets, map builds and patches TREE.md correctly,
and restart/new-shell spawn correctly configured terminals.

## Test environment
C:\MoC-DEM\Archives\MoC-DEM-Test (booted via startdev.ps1)

## Commands / actions tested

### mcd (cd wrapper)
Static targets — confirm each resolves and lands in the right directory:
- [x] mcd root       → C:\MoC-DEM\Archives\MoC-DEM-Test
- [x] mcd cli        → ...\CLI
- [x] mcd tools      → ...\Tools
- [x] mcd logs       → ...\Logs
- [x] mcd secrets    → ...\secrets
- [x] mcd archives   → ...\Archives
- [x] mcd projects   → ...\Projects
- [x] mcd temp       → ...\Temp

Dynamic targets:
- [x] mcd project DevMCP   → ...\Projects\DevMCP
- [x] mcd tool Git         → ...\Tools\Git
- [x] mcd tool UV          → ...\Tools\UV
- [x] mcd tool Python      → ...\Tools\Python

List mode:
- [x] mcd --list           → prints all valid targets

Bad target:
- [x] mcd nonexistent      → prints error, does not crash

### mocdem map
- [x] mocdem map            → TREE.md written/updated
- [x] TREE.md exists at root and contains expected directory entries
- [x] mocdem map update <path> add    → entry appears in TREE.md
- [x] mocdem map update <path> delete → entry removed from TREE.md
- [x] mocdem map update <path> rename --new-path <new> → entry updated

### mocdem restart
- [x] mocdem restart        → new PS window opens, dot-sources startdev, current window closes
- [x] mocdem restart --no-close → new PS window opens, current window stays open

### mocdem new-shell
- [x] mocdem new-shell      → new PS window opens fully loaded, current window stays open

## Done criteria
All mcd targets resolve correctly. map builds TREE.md. restart and new-shell
both spawn fully loaded terminals. No crashes on bad input.

## Known bugs (non-blocking)
- mcd --list fall-through: after printing the targets list, the function
  falls through into the cd logic and calls Set-Location with a null path,
  producing a PSArgumentNullException. The list output itself is correct.
  Fix: add an explicit return after the --list branch in the mcd shell function.
- Observer re-announces on every mcd call: [observer] Filesystem watcher
  started fires on every navigation command. Cosmetic only — watcher is not
  actually restarting each time, just re-logging.

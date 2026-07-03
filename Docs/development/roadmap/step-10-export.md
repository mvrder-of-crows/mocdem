# Step 10 — Export

## Status
TODO

## Depends on
Step 06 complete — LLM installed, manifests exist.
Step 08 complete — TestPy and TestNode projects exist.

## What this step covers
All export modes and flag combinations. Confirms the output zip and exe
are valid, correctly exclude sensitive files, and that the scaffold export
produces a working installer.

## Test environment
C:\MoC-DEM\Archives\MoC-DEM-Test (booted via startdev.ps1)

## Commands / actions tested

### mocdem export (default — all, no tools)
- [ ] mocdem export                        → zip created in Archives\
- [ ] Zip filename follows MoC-DEM-all-<timestamp>.zip pattern
- [ ] Zip does NOT contain: secrets/, Tools/UV/cache, Tools/Python/managed, .venv, Logs
- [ ] Zip DOES contain: config.json, CLI/, Projects/DevMCP, startdev.ps1

### mocdem export scaffold
- [ ] mocdem export scaffold               → zip contains only DevMCP + _template
- [ ] User projects (TestPy, TestNode) NOT included
- [ ] Tools/ NOT included

### mocdem export scaffold --exe
- [ ] mocdem export scaffold --exe         → both .zip and .exe produced
- [ ] .exe is a valid self-extracting Windows installer
- [ ] Double-click .exe → extracts and launches install.ps1 (manual verify)
- [ ] mocdem export scaffold --exe --out MySetup.exe → output filename respected

### mocdem export --out
- [ ] mocdem export --out C:\MoC-DEM\Archives\MoC-DEM-Test\Archives\custom.zip
      → zip at specified path

### mocdem export --with-tools
- [ ] mocdem export --with-tools           → Tools/ included in zip
      (confirm it includes tool configs but NOT LLM models, UV cache, Python managed)

### mocdem export --tools (selective)
- [ ] mocdem export --tools uv,git         → only UV and Git tool dirs included

### mocdem export --skip-tools
- [ ] mocdem export --with-tools --skip-tools vscode  → all tools except VSCode

### mocdem export --with-projects
- [ ] mocdem export --with-projects        → all active projects included

### mocdem export --projects (selective)
- [ ] mocdem export --projects TestPy      → only TestPy included

### mocdem export --skip-projects
- [ ] mocdem export --with-projects --skip-projects TestNode → TestNode excluded

### Mutually exclusive flag enforcement
- [ ] mocdem export --tools uv --skip-tools git   → error: mutually exclusive
- [ ] mocdem export --projects TestPy --skip-projects TestNode → error

### mocdem export (bad mode)
- [ ] mocdem export badmode               → "Unknown mode" error, exit 1

## Done criteria
All export modes produce valid zips. --exe produces a working installer.
Tool and project inclusion/exclusion flags work correctly. Sensitive paths
never appear in output. Mutually exclusive flags are enforced.

# Step 09 — Archive & Git

## Status
DONE (partial — git run passthrough broken BUG-26/27; archive/restore fully confirmed; see TEST_LOG)

## Depends on
Step 08 complete — TestPy and TestNode projects exist and are healthy.

## What this step covers
Archiving and restoring projects. All git operations across projects using
the portable Git. Tests both single-project and multi-project scenarios.

## Test environment
C:\MoC-DEM\Archives\MoC-DEM-Test (booted via startdev.ps1)
TestPy and TestNode projects from step 08 must exist.

## Commands / actions tested

### mocdem archive list
- [ ] mocdem archive list              → shows any existing archives (may be empty)

### mocdem archive project
- [ ] mocdem archive project TestPy    → TestPy zipped to Archives\TestPy_<date>.zip
- [ ] Projects\TestPy\ removed
- [ ] TestPy removed from config.json projects.active
- [ ] mocdem status → TestPy no longer listed
- [ ] mocdem archive list → TestPy_<date>.zip shown
- [ ] mocdem archive project --in TestNode → preferred targeting pattern
- [ ] mocdem archive project TestNode --yes → skips confirmation prompt

### mocdem archive restore
- [ ] mocdem archive restore TestPy           → extracted back to Projects\TestPy\
- [ ] TestPy re-added to config.json projects.active
- [ ] mocdem status → TestPy listed again
- [ ] mocdem scan TestPy → healthy
- [ ] mocdem archive restore TestPy_<date>.zip → also works with full filename
- [ ] mocdem archive restore nonexistent       → clear error

### mocdem git status
- [ ] Init git in TestPy: mocdem git run TestPy init
- [ ] mocdem git status                → shows git status across all projects with git repos
- [ ] Projects without git repo handled gracefully (no crash)

### mocdem git run
- [ ] mocdem git run TestPy init              → git init in TestPy
- [ ] mocdem git run --in TestPy status       → git status in TestPy
- [ ] mocdem git run TestPy add .             → stages all files
- [ ] mocdem git run --in TestPy commit -m "initial commit"
- [ ] mocdem git run TestPy log --oneline     → commit shown
- [ ] mocdem git run nonexistent status       → clear error

### mocdem git pull-all
- [ ] mocdem git pull-all  → pulls on all projects that have a remote
      (may be no-op if no remotes set — confirm no crash)

### Restore TestNode for later steps
- [ ] mocdem archive restore TestNode if it was archived

## Done criteria
Archive and restore round-trip works cleanly. Archived projects removed
from active list and restored back correctly. Git operations run in the
right project directory without cd. Multi-project git status works.

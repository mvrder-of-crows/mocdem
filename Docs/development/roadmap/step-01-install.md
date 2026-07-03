# Step 01 — Install & First Boot

## Status
DONE — tested 2026-06-14 on C:\MoC-DEM\Archives\MoC-DEM-Test
(full results logged in `Docs\TEST_LOG.md`)

## What this step covers
Fresh scaffold install from .exe, first startdev boot, preflight check,
and confirmation that the environment is healthy before any real work begins.

## Test environment
- Install target: C:\MoC-DEM\Archives\MoC-DEM-Test
- Scaffold source: mocdem export scaffold --exe from C:\MoC-DEM

## Commands / actions tested

### install.ps1
- [x] Phase 0: winget detected
- [x] Phase 0b: scaffold_versions.json loaded, tool versions pinned
- [x] Phase 1: non-default root detected, all paths rewritten
- [x] Phase 2: env vars set, secrets/.gitignore created, Projects\VMs created
      (env vars + .gitignore confirmed in output; Projects\VMs creation not
      explicitly echoed — assumed OK, not independently verified)
- [x] Phase 3: UV downloaded and installed (pinned version)
- [x] Phase 4: portable Python extracted, managed cpython installed via uv, DLLs in PATH
- [x] Phase 5: Portable Git downloaded and installed
- [x] Phase 6: Git identity confirmed / set, credential storage chosen, SSH key generated
- [x] Phase 7: CLI uv sync — all 37 packages installed
- [x] Phase 8: DevMCP synced
- [x] Phase 9: VSCode not in bundle — instructions shown (warn only)
- [x] Phase 10: Claude Desktop not found — instructions shown (warn only)
- [x] Phase 11: secrets/.env created
- [x] Phase 12: LLM skipped — correct messaging shown
- [x] Phase 13: password skipped — correct messaging shown, jail lock deferred message shown
- [x] Phase 14: watcher registration attempted (admin skip acceptable)
- [x] Phase 15: desktop shortcut prompt
- [x] Phase 16: verifier passes all critical checks ("All critical checks passed")
      — `jail.py` not listed in verifier's CLI file checklist, but confirmed present
      and functional via `mocdem jail lock` later in this session. Cosmetic gap in
      the verifier's hardcoded file list only — not a real issue.

### startdev.ps1
- [x] Banner renders correctly (no garbled characters)
- [x] UV / Python / Git versions shown in header line
- [x] LLM line NOT shown (Ollama not installed)
- [ ] Claude config sync runs (template copied to %APPDATA%\Claude)
      — not visible in startdev output (silent on success, or skipped since
      Claude Desktop isn't installed). Carry to step-13 for direct verification.
- [x] Preflight check runs automatically
- [x] Watcher starts

### mocdem check
- [x] W000 winget PASS
- [x] W004 secrets/.gitignore PASS
- [x] W005 Logbook.md PASS
- [x] W006 env vars PASS
- [x] W007 DevMCP WARN (no python manifest yet — expected)
- [x] W008 LLM framework WARN (not installed yet — expected)
- [x] W009 jail.json valid PASS
- [x] W010/W011/W012 ACL-locked WARN (no password set yet — expected), then PASS
      after `mocdem jail lock` was run later in this session
- [x] 10/10 checks passed
- [ ] **NEW FINDING:** W001/W002/W003 (Python/uv/Git mandatory manifest checks,
      per the prior session's check-code remap) do not appear at all — only 10
      of the intended 13 codes ran. See TEST_LOG.md "New finding" section.
      Likely missing `Tools/manifests/python.json|uv.json|git.json` in fresh
      scaffolds. Follow up before/during step-06.

### mocdem status
- [x] Shows DevMCP project
- [x] Root, last check, last session shown correctly

### mocdem doctor
- [x] Disk usage shown
- [x] DevMCP project health OK
- [ ] **NEW FINDING:** Tools table is empty (no Python/UV/Git rows), and
      "Environment Health Score: 100% (0/0 tools present)" is misleading.
      Same suspected root cause as the W001-W003 gap above — see TEST_LOG.md.

### mocdem version
- [x] Prints MoC-DEM v1.0.0

## Bonus (step-03 preview, tested this session)
- [x] `mocdem jail lock -f jail -f elevated -f mcp` — elevated auth prompted,
      authenticated, all three root-of-trust files locked successfully.
      Elevated password was already set on this scaffold. Step-03 should still
      run its full alias/variant/unlock/password-change sweep.

## Done criteria
All install phases complete. Verifier passes all critical checks.
startdev boots cleanly. check, status, doctor, version all respond correctly.

**Met, with two follow-up items carried forward (non-blocking for step-02):**
1. Mandatory tool manifests (W001-W003) missing from fresh scaffold — affects
   `check` and `doctor` Tools table/health score. Resolve before/during step-06.
2. Claude Desktop config-sync not directly confirmed — verify in step-13.

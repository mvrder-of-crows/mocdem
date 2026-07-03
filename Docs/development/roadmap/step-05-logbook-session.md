# Step 05 — Logbook, Session & Verify

## Status
DONE (partial — recap inconsistency, verify project misleading errors; see TEST_LOG and SESSION_BRIEF)

## What this step covers
Manual logging, teaching entries, session recap, and targeted verification.
None of these depend on LLM or manifests — they work from day one.

## Test environment
C:\MoC-DEM\Archives\MoC-DEM-Test (booted via startdev.ps1)

## Commands / actions tested

### mocdem log
- [ ] mocdem log "test entry"                        → entry appears in Logbook.md
- [ ] mocdem log "test with context" --context "why" → entry + context in Logbook.md
- [ ] Open Logbook.md and confirm [ACTION] entry format is correct
- [ ] mocdem log ""                                  → error or empty entry handled gracefully

### mocdem teach
- [ ] mocdem teach git              → teaching entry written to Logbook.md
- [ ] mocdem teach uv               → teaching entry written to Logbook.md
- [ ] Open Logbook.md and confirm [LEARN] / [CONCEPT] sections present
- [ ] mocdem teach unknowntopic     → handles gracefully (no crash)

### mocdem recap
- [ ] mocdem recap                  → summarises session activity from Logbook.md
- [ ] Output covers commands run this session
- [ ] Run after several other commands so recap has content to summarise

### mocdem verify
- [ ] mocdem verify cli             → runs pytest + ruff on CLI project → result logged [VERIFY]
- [ ] mocdem verify tools           → invokes all installed tools, confirms they respond
- [ ] mocdem verify config          → reloads config.json, confirms all paths resolve
- [ ] mocdem verify project DevMCP  → confirms dir, registration, runtime health
- [ ] mocdem verify project nonexistent → clear error, exit 1
- [ ] mocdem verify badscope        → "Unknown scope" error, exit 1
- [ ] mocdem verify project         → missing name error, exit 1

## Done criteria
log entries appear correctly in Logbook.md with right format. teach writes
structured learning entries. recap summarises the session meaningfully.
verify covers all four scopes cleanly and logs [VERIFY] entries.

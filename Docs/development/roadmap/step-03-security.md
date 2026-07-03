# Step 03 — Security & Jail

## Status
DONE (with bugs — see below)

## What this step covers
Elevated password setup, change, and reset. Jail file locking and unlocking
with all alias/filename/path variants. Elevated command execution. Confirming
W010-W012 checks reflect actual lock state correctly.

## Test environment
C:\MoC-DEM\Archives\MoC-DEM-Test (booted via mocdem.bat)
Password was already set at start of this step (set during Step 01 bonus jail lock).
Adjusted test order accordingly — see TEST_LOG for details.

## Commands / actions tested

### mocdem jail status (before unlock)
- [x] All three files show "locked (icacls + attrib)" (carried over from Step 01)

### mocdem jail unlock (full)
- [x] mocdem jail unlock → prompts elevated auth → all three unlocked
      NOTE: requires manual icacls workaround first — see BUG-01 below

### mocdem check (after unlock)
- [x] W010, W011, W012 all flip to WARN after unlock

### mocdem jail lock (individual files, all alias/filename variants)
#### elevated.py aliases — all PASS
- [x] mocdem jail lock --file elevated  → only elevated.py locked
- [x] mocdem jail lock -f elevated      → only elevated.py locked
- [x] mocdem jail lock -f elevated.py   → only elevated.py locked
- [x] mocdem jail lock -f elevate       → only elevated.py locked
- [x] mocdem jail unlock -f elevated    → only elevated.py unlocked
- [x] mocdem jail unlock -f elevated.py → only elevated.py unlocked
- [x] mocdem jail unlock -f elevate     → only elevated.py unlocked

#### mcp_server.py aliases — all PASS
- [x] mocdem jail lock -f mcp           → only mcp_server.py locked
- [x] mocdem jail lock -f mcp_server.py → only mcp_server.py locked
- [x] mocdem jail lock -f mcpserver     → only mcp_server.py locked
- [x] mocdem jail unlock -f mcp         → only mcp_server.py unlocked
- [x] mocdem jail unlock -f mcp_server.py → only mcp_server.py unlocked
- [x] mocdem jail unlock -f mcpserver   → only mcp_server.py unlocked

#### jail.json aliases — BLOCKED by BUG-01
- [ ] mocdem jail lock -f jail          → BLOCKED (deadlock bug)
- [ ] mocdem jail lock -f jail.json     → BLOCKED (deadlock bug)
      Re-test after BUG-01 fix.

### mocdem jail lock (combo)
- [x] mocdem jail lock -f elevated -f mcp → elevated.py + mcp_server.py locked, jail.json untouched

### mocdem jail lock (arbitrary path)
- [x] mocdem jail lock -f C:\MoC-DEM\Archives\MoC-DEM-Test\Temp\test.txt → locked
- [x] mocdem jail status → test.txt not shown (only built-ins in status)
- [x] mocdem jail unlock -f C:\MoC-DEM\Archives\MoC-DEM-Test\Temp\test.txt → unlocked
- [x] Temp\test.txt deleted after test

### mocdem elevated set-password / reset-password — BLOCKED by BUG-02
- [ ] mocdem elevated set-password → BLOCKED (positional arg collision)
- [ ] mocdem elevated reset-password → BLOCKED (same bug)
      Re-test after BUG-02 fix.

### mocdem elevated <command> --reason
- [x] mocdem elevated --reason "step-03 test" "echo hello"
      → wrong password → "Authentication failed. Action blocked." ✅
- [x] mocdem elevated --reason "step-03 test" "echo hello"
      → correct password → authenticated → "hello" output shown ✅
- [x] mocdem elevated "echo hello" (no --reason) → "--reason is required" error shown ✅
- [ ] BUG-03: mocdem elevated "echo hello" -r "reason" → -r parsed as subcommand, fails
      Workaround: use --reason before the command. Re-test after BUG-03 fix.

### No password set — jail lock gate
- [x] Manually blanked elevated_password_hash in jail.json
- [x] mocdem jail lock → detected no password → showed ELEVATED PASSWORD SETUP banner
- [x] Valid password entered → "Elevated password set successfully" shown
- [x] Lock proceeded automatically after setup → all three files locked

### mocdem elevated set-password (first-time setup — via gate)
- [x] ELEVATED PASSWORD SETUP banner shown (triggered via jail lock gate above)
- [x] Valid password accepted → hash stored in jail.json
- [x] "Elevated password set successfully" shown
- [ ] Short password (< 8 chars) rejected — NOT TESTED (entered valid password directly)
- [ ] Mismatched confirm rejected — NOT TESTED
      Both can be tested during BUG-02 fix validation.

## Bugs found

### BUG-01 — jail unlock deadlock when jail.json is ACL-locked (CRITICAL)
Every jail operation (`lock`, `unlock`) calls `elevated.is_configured()` which calls
`_load_jail()` which opens `jail.json` for reading. When `jail.json` is ACL-locked
(deny read), this throws `PermissionError` before authentication can even be prompted.
Result: once `jail.json` is locked, the only recovery is a manual `icacls /remove:d`
on `jail.json` before the CLI can function again.
Fix direction: OS-unlock `jail.json` before reading it in `_load_jail()`, or store
the password hash in a small always-readable sidecar (e.g. `secrets/.elevated_hash`)
that is never itself ACL-locked.
Impact: jail.json alias variants untestable until fixed. Manual workaround required
every session when jail.json is locked.

### BUG-02 — elevated set-password / reset-password unreachable (CRITICAL)
`mocdem elevated` has a positional `[COMMAND]` argument (shell command to execute)
AND subcommands (`set-password`, `reset-password`) on the same group. Typer/Click
resolves the positional argument first, consuming `set-password` / `reset-password`
as the shell command to execute rather than routing to the subcommand. Both subcommands
are completely unreachable from the CLI as currently structured.
Fix direction: separate concerns — move password management to its own subgroup
(e.g. `mocdem elevated password set` / `mocdem elevated password reset`), or gate
on whether the first token matches a known subcommand name before treating it as a
shell command.
Impact: password change and reset flows completely untestable until fixed.

### BUG-03 — -r shorthand fails after positional command argument (MEDIUM)
`mocdem elevated "echo hello" -r "reason"` fails with "No such command '-r'".
The positional `[COMMAND]` argument consumes `"echo hello"`, then `-r` is parsed as
a subcommand token. Workaround: place `--reason` before the command:
`mocdem elevated --reason "reason" "echo hello"`.
Fix direction: same root cause as BUG-02 — argument/subcommand collision on the
`elevated` group. Will likely be resolved as part of the BUG-02 fix.

## Done criteria (revised)
Core lock/unlock cycle and alias resolution verified for elevated + mcp variants.
Elevated command execution (auth, rejection, --reason gate) all pass.
No-password jail lock gate works correctly.
Three bugs logged — all in `elevated` CLI routing. Re-test jail.json aliases,
password change/reset, and -r shorthand after fixes are applied.

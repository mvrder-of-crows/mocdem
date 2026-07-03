# [TEMP] MCP Server Hardening & Maturity

## Status
TODO — parked from a long DevMCP server-upgrade session on 2026-06-19/19.
Not part of the official 14-step roadmap numbering; this is infrastructure
work on the MCP server itself, not a CLI feature step. Delete this file
once the items below are done or have been promoted into real bugs/steps.

## Depends on
Nothing blocking — can start anytime. Independent of Step 14 (Docs).

## Context
This session built out a large batch of DevMCP server tools (background
jobs, grep, agnostic quality checks, bug tracker, git checkpoints, inline
Python eval, screenshot + screenshot_sequence) and hardened the blacklist
and root-of-trust checks. Two things remain that matter more than new
features at this point: closing the root-of-trust gap for real, and giving
the server itself some test coverage so future changes don't silently
break earlier tools.

## What this step covers

### 1. Root-of-trust ACL / account separation (the big one) — DONE, VERIFIED
Decided: ACL route. Account separation rejected -- a second Windows account
isn't portable/exportable, fails the Portable contract outright.

Implemented in `CLI/src/mocdem/jail.py` (`mocdem jail lock/unlock/status`)
and `CLI/src/mocdem/elevated.py`:
- [x] icacls deny route chosen over account separation (portability)
- [x] `lock()`/`unlock()` apply/clear attrib +R + icacls /deny on
      mcp_server.py and elevated.py (both safe -- Python source loaded once
      at process start, never re-read)
- [x] jail.json is attrib-only by design, NEVER icacls-denied -- see BUG-47.
      Live testing confirmed the icacls deny set (WD,AD,WEA,D,DC) blocks
      reads too, at the OS level, for every tool tried (Python open(),
      native type/Get-Content) -- not just writes, contrary to what the
      right names suggest. jail.json is live data, read constantly by
      mcp_server.py at startup and (formerly) by every elevated auth check,
      so it gets the softer, read-safe lock instead.
- [x] BUG-47 root cause fixed properly: elevated password hash moved out
      of jail.json into secrets/elevated_auth.json (with one-time migration
      for existing setups), removing the circular dependency where
      unlock() needed to read jail.json before it could check if a
      password was even set.
- [x] `mocdem export --include-secrets` flag added (off by default) since
      secrets/ -- now holding the auth file -- is excluded from exports by
      default; personal full-environment backups can opt in explicitly.
- [x] Full round trip verified live by user: status -> lock -> status ->
      unlock -> status, zero errors, zero manual icacls/attrib intervention
      (2026-06-19).
- [x] Existing attrib -R/+R manual-edit workflow confirmed compatible --
      `mocdem jail` IS that workflow, automated + auth-gated.

Still partial by design for mcp_server.py/elevated.py (self-revocable --
same account can re-run icacls), as documented in jail.py's module
docstring. That ceiling is accepted given the portability constraint; not
a bug, just the honest limit of this approach. jail.json's attrib-only
lock is weaker by necessity (no kernel enforcement) but paired with the
unconditional software-level write-block already in mcp_server.py's own
write_file/str_replace/etc., which doesn't depend on OS state at all.

Remaining loose end: mcp_server.py's is_blacklisted() docstring still
describes the ACL gap as if account separation/icacls were the only two
options -- worth a docstring update pointing at the attrib-only exception
for jail.json, next time that file is unlocked for an edit. Low priority,
purely informational.

### 2. Test suite for mcp_server.py
No automated coverage exists for the server's own tools -- every tool this
session was verified by hand (staged file, compile check, live smoke test).
That doesn't scale.
- [ ] Stand up a tests/ dir for the DevMCP project (pytest, same as CLI)
- [ ] At minimum: smoke tests for is_blacklisted (substring + root-of-trust
      matching), jail() (path escape rejection), the job registry helpers
      (_load_jobs_registry/_save_jobs_registry/_is_pid_running), and
      run_project_check's manifest detection logic
- [ ] Decide how much to mock vs. run for real (subprocess-based tools are
      harder to unit test cleanly -- may need a mix)

### 3. Small tracked bugs from this session
- [ ] BUG-44 -- delete_directory fails on read-only files (any .git dir).
      Fix: onerror handler on shutil.rmtree (chmod + retry pattern).
- [ ] get_running_processes' keyword list (["python","uv","git","claude"])
      misses go/rust/node/qemu -- either drop the filter or derive keywords
      from CFG["tools"] instead of hardcoding.
- [ ] git_checkout with a pathspec (e.g. `git checkout HEAD~1 -- jail.json`)
      could restore an old tracked version of a root-of-trust file if these
      files are ever committed to a repo. Not currently exploitable (not
      tracked), but worth a guard if that changes.
- [ ] Logbook.md will eventually hit the same unbounded-growth problem
      TREE.md had (BUG-style, not yet numbered) -- consider a size cap or
      rotation before it becomes a real problem rather than after.

## Done criteria
Root-of-trust gap has a real answer (ACL or account separation), chosen
deliberately rather than left open by default. mcp_server.py has at least
smoke-level test coverage for its security-relevant logic. The four small
tracked items above are either fixed or formally deferred with a reason.

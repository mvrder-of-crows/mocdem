# Step 12 — Kill & Edge Cases

## Status
TODO

## Depends on
Steps 01-11 complete — full command surface exercised at least once, so
edge cases can be tried against real, populated state (real projects,
tools, manifests, archives, VMs).

## What this step covers
The `kill` command in all its forms, plus a sweep of error paths and bad
input handling across every command group tested so far. The goal is to
make sure MoC-DEM fails *cleanly* — clear messages, correct exit codes,
no crashes, no partial/corrupted state — everywhere a user could plausibly
go wrong.

## Test environment
C:\MoC-DEM\Archives\MoC-DEM-Test (booted via startdev.ps1)

## Commands / actions tested

### mocdem kill --list
- [ ] mocdem kill --list           → lists all MoC-DEM-related running processes
      (ollama, node dev servers, vm qemu processes, watcher, etc.)
- [ ] No matching processes        → empty list, no crash

### mocdem kill (by target name)
- [ ] Start a long-running process (e.g. mocdem run TestNode if it has a dev server,
      or mocdem llm serve)
- [ ] mocdem kill ollama           → process terminated
- [ ] mocdem kill <node project name> → matching node process terminated
- [ ] mocdem kill nonexistent-target → clear "no matching process" message, exit 0 or 1 (confirm which)

### mocdem kill --pid
- [ ] Start a process, note its PID via kill --list or Task Manager
- [ ] mocdem kill --pid <pid>      → process terminated by PID directly
- [ ] mocdem kill --pid 999999     → clear error, no crash (PID doesn't exist)
- [ ] mocdem kill --pid <pid-of-unrelated-system-process> → refused/blocked
      (confirm MoC-DEM doesn't let you kill arbitrary system processes)

### mocdem kill --dry-run
- [ ] mocdem kill --dry-run ollama → shows what WOULD be killed, does not kill it
- [ ] mocdem llm status            → confirm ollama still running after dry-run
- [ ] mocdem kill --dry-run --pid <pid> → shows target, does not kill

### mocdem kill (combined flags)
- [ ] mocdem kill --list --dry-run → sensible behavior (likely same as --list)
- [ ] mocdem kill with no args and nothing running → clear "nothing to kill" message

## Edge cases & bad input sweep
Re-visit each command group with intentionally bad input. For each, confirm:
exit code is non-zero on failure, error message is clear and human-readable,
no stack trace dumped to the user, no partial state changes (config.json,
.mocdem files, manifests left consistent).

### Navigation
- [ ] mcd (no args)                → default behavior confirmed (root? help?)
- [ ] mcd project <nonexistent>    → clear error
- [ ] mocdem map update <bad-path> add → clear error, TREE.md unchanged

### Security
- [ ] mocdem elevated <cmd> (no --reason) → rejected before prompting password
- [ ] mocdem jail lock -f <garbage-name>  → clear "unknown file" error
- [ ] mocdem jail unlock when nothing locked → graceful no-op

### Config/env
- [ ] mocdem config get <deeply.nested.missing.key> → clear error, no crash
- [ ] mocdem config set paths.root C:\Nonsense      → rejected (protected) or validated and rejected
- [ ] mocdem load-env with malformed line in .env   → skipped with warning, rest loads

### Tools
- [ ] mocdem install <fake-tool-name>     → clear "unknown tool" error, nothing downloaded
- [ ] mocdem use python@9.9.9 (nonexistent version) → clear error, no state change
- [ ] mocdem add-tool <name> --exe <nonexistent path> → clear error, no manifest written

### Projects
- [ ] mocdem init <name with invalid characters>  → clear error, no partial directory left behind
- [ ] mocdem run <project> when entry point missing → clear error
- [ ] mocdem clean <project> twice in a row        → second run no-ops cleanly

### Archive/git
- [ ] mocdem archive project <already-archived>   → clear error
- [ ] mocdem git run <project-without-git> status → clear "not a git repo" message, no crash

### LLM
- [ ] mocdem llm pull <nonexistent-model>  → clear error from Ollama surfaced cleanly
- [ ] mocdem llm stop when not running     → graceful no-op
- [ ] mocdem chat when ollama not serving   → clear error or auto-starts serve (confirm which)

### Export
- [ ] mocdem export --projects <nonexistent-project> → clear error, no zip produced
- [ ] mocdem export to a read-only/locked output path → clear error

### VM (if step 11 wasn't deferred)
- [ ] mocdem vm start <name> when already running → clear "already running" message

## Done criteria
kill works in all forms (list, by name, by PID, dry-run) and refuses to
touch unrelated system processes. Every command group has been probed with
at least 2-3 bad inputs and responds with a clear message, correct exit
code, and no corrupted state. No unhandled exceptions/stack traces surfaced
to the user anywhere in the sweep.

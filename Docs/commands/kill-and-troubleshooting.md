# Kill & Troubleshooting

Commands for terminating MoC-DEM-related processes and for diagnosing
environment problems.

---

## mocdem kill

Terminate MoC-DEM-related processes (Ollama, dev servers, VM processes, etc.).

### List running MoC-DEM processes

```
mocdem kill --list
```

Shows all running processes associated with MoC-DEM (Ollama, node dev servers,
QEMU, watcher, etc.). No processes running → empty list, no crash.

### Kill by target name

```
mocdem kill ollama
mocdem kill node
```

Terminates matching MoC-DEM processes by name. Non-matching names produce a
clear "no matching process" message.

### Kill by PID

```
mocdem kill --pid 12345
```

Kills a process directly by PID. Invalid PIDs produce a clear error with no
crash. MoC-DEM will refuse to kill PIDs that don't belong to MoC-DEM processes.

### Dry run (preview without killing)

```
mocdem kill --dry-run ollama
mocdem kill --dry-run --pid 12345
```

Shows what would be killed without actually terminating anything.

---

## mocdem check

Run the full health check. Every session should start here.

```
mocdem check
mocdem check --all       # include suppressed warnings
```

See [Check Codes](../reference/check-codes.md) for the full W-code reference.

---

## mocdem status

High-level environment overview.

```
mocdem status
```

Shows: root, version, last check time, last session, active projects and health,
LLM status.

---

## mocdem doctor

Detailed diagnostic view.

```
mocdem doctor
```

Shows: disk usage per directory, tools table (name, version, path, installed
status), project health for each active project.

---

## mocdem verify

Targeted checks. See [Logbook & Session](logbook-and-session.md) for full
`mocdem verify` documentation.

---

## Common problems

### MCP server not responding

If the DevMCP server disconnects mid-session:

1. Open Task Manager
2. Find the `python.exe` or `uv.exe` process that was running the MCP server
3. End the process
4. Restart Claude Desktop (or re-connect the MCP client)

This happens when a long-running command (test suite, heavy install) ties up
the single-threaded MCP server.

### W-code warnings at startup

Expected W-codes on a fresh install:

- **W007** — DevMCP manifest missing (run `mocdem learn python` to resolve)
- **W008** — LLM framework not installed (run `mocdem install llm` to resolve)
- **W010/W011/W012** — Jail files unlocked (run `mocdem jail lock` to resolve)

Any W-code can be suppressed with `mocdem ignore add W0xx` if you've consciously
accepted the condition.

### "No manifest found" during install

If `mocdem install <tool>` says no manifest was found:

1. Check `mocdem sources list` — confirm the right sources are configured
2. Try a different tool name (e.g. `nodejs` instead of `node`)
3. Create a user manifest manually in `Tools\manifests\user\<tool>.json`
   and retry

### venv or node_modules missing

Run `mocdem sync <project>`. This rebuilds all dependencies from the project's
manifest and lock file.

### check shows missing config paths

Run `mocdem config validate`. If paths have drifted (e.g. you moved the root),
update them with `mocdem config set <key> <new-path>` for unprotected keys, or
edit `config.json` directly (then re-validate) for protected keys.

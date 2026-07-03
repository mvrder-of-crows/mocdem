# Security

Commands for managing the jail, locking root-of-trust files, and running
elevated (privileged) operations.

---

## The jail

The jail is the security boundary of MoC-DEM. No file operation initiated
by the CLI or the MCP server can write outside `config.paths.root` except
paths explicitly listed in `config.allowed_outside_jail`.

Three files are designated as root-of-trust and can be ACL-locked so that
neither agents nor the CLI can modify them:

| File | Alias |
|------|-------|
| `Projects\DevMCP\mcp_server.py` | `mcp`, `mcp_server.py`, `mcpserver` |
| `elevated.py` | `elevated`, `elevated.py`, `elevate` |
| `jail.json` | `jail`, `jail.json` |

---

## mocdem jail status

Shows the current lock state of all three root-of-trust files.

```
mocdem jail status
```

Output shows `locked (icacls + attrib)` or `unlocked` for each file.

---

## mocdem jail lock

Lock one or more root-of-trust files (or any arbitrary path).

```
mocdem jail lock                          # lock all three
mocdem jail lock --file elevated          # lock only elevated.py
mocdem jail lock -f mcp                   # lock only mcp_server.py
mocdem jail lock -f elevated -f mcp       # lock two at once
mocdem jail lock -f C:\MoC-DEM\Temp\sensitive.txt   # lock any path
```

If no elevated password is set, the jail lock wizard runs automatically and
prompts you to set one before locking.

**Known limitation:** Locking `jail.json` directly (`-f jail`) may cause a
deadlock (BUG-01) and is currently blocked. Lock `elevated` and `mcp` instead.

---

## mocdem jail unlock

Unlock one or more files. Requires elevated auth (password prompt).

```
mocdem jail unlock                        # unlock all three
mocdem jail unlock --file elevated        # unlock only elevated.py
mocdem jail unlock -f mcp_server.py       # unlock only mcp_server.py
```

All the same aliases work as for `jail lock`.

---

## mocdem elevated

Run a command with elevated (privileged) auth. Every elevated command requires:

1. A `--reason` flag explaining why the command needs privilege
2. Your elevated password

```
mocdem elevated --reason "reinstall dependency" "pip install --force numpy"
```

Wrong password: `Authentication failed. Action blocked.`  
No `--reason`: rejected immediately with a clear error.

Every elevated action is logged to `Logs\elevated.log` with a timestamp,
the reason given, and the command run.

**Note:** The `-r` short flag for `--reason` is not currently supported (BUG-03).
Always use `--reason`.

---

## mocdem elevated set-password

Set or change the elevated password.

```
mocdem elevated set-password
```

Prompts for the new password and its confirmation. The hash is stored in
`jail.json`.

**Known limitation (BUG-02):** There is a positional argument collision with
`set-password` and `reset-password` subcommands. If this fails, use the
interactive gate: run `mocdem jail lock` with no password set, which will
trigger the first-time setup wizard.

---

## mocdem elevated reset-password

Reset the password. Requires the current password first.

```
mocdem elevated reset-password
```

Same known limitation as `set-password` (BUG-02).

---

## W011 warning — mcp_server.py writable

`mocdem check` emits W011 when `mcp_server.py` is writable (unlocked).
This is a warning, not a hard failure. The ACL lock intentionally blocks
both reads and writes, which causes the MCP server to disconnect when locked
(it can't read its own file). The lock is left disabled by default.

See [Check Codes](../reference/check-codes.md) for how to suppress warnings
you've consciously accepted.

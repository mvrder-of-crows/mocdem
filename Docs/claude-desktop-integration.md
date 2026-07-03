# Claude Desktop Integration

MoC-DEM integrates with Claude Desktop via a local MCP server (`DevMCP`).
This lets Claude interact with the environment directly — reading files, running
`mocdem` commands, checking project health, and writing code — from a Claude
Desktop conversation.

---

## How it works

`startdev.ps1` syncs a Claude Desktop config template into
`%APPDATA%\Claude\claude_desktop_config.json`. This config points the `DevMCP`
MCP server at the current MoC-DEM root.

When you boot from a specific root (e.g. a test scaffold at
`C:\MoC-DEM\Archives\MoC-DEM-Test`), the synced config points Claude at that
root — not the source environment. This means multiple MoC-DEM environments can
coexist on the same machine; just run `startdev.ps1` from whichever root you
want to activate.

---

## First-time setup

1. Install Claude Desktop (it is not bundled with MoC-DEM)
2. Run `startdev.ps1` — the config sync runs automatically
3. Fully quit Claude Desktop (including background/tray)
4. Relaunch Claude Desktop
5. Open a new chat — DevMCP tools should appear in the tool list

---

## Verifying the config

After running `startdev.ps1`, open:

```
%APPDATA%\Claude\claude_desktop_config.json
```

The `DevMCP` entry's `command`, `args`, and `cwd` should all point at the
correct root (matching the `startdev.ps1` you just ran).

---

## Available DevMCP tools

DevMCP exposes these tools to Claude:

| Tool | Description |
|------|-------------|
| `read_file` | Read any file within the jail |
| `write_file` | Write a file within the jail |
| `append_to_file` | Append content to a file |
| `list_files` | List files in a directory |
| `search_files` | Grep for a pattern across files |
| `get_tree` | Return the current TREE.md contents |
| `run_mocdem` | Run any `mocdem` CLI command |
| `run_tests` | Run the CLI test suite |
| `run_ruff_check` | Run lint on the CLI |
| `git_commit` | Stage all changes and commit |
| `git_status` | Run git status in a project |
| `git_log` | Run git log in a project |
| `read_logbook` | Read recent logbook entries |
| `get_session_brief` | Read the current SESSION_BRIEF.md |
| `read_config` | Return the full config.json |
| `list_bugs` | List open bugs from Bugs.json |
| `add_bug` | File a new bug |
| `mark_bug_fixed` | Mark a bug as fixed |
| `heartbeat` | Record a heartbeat (timestamp + action) |
| `orient` | Get an orientation summary for the current environment |
| `screenshot` | Take a screenshot of the desktop |
| `gui_*` | GUI automation commands (click, type, find window) |

---

## Security: the jail

All DevMCP file operations are enforced by the jail — Claude cannot read or
write outside `config.paths.root` except paths explicitly listed in
`config.allowed_outside_jail`.

The three root-of-trust files (`mcp_server.py`, `jail.json`, `elevated.py`)
can be ACL-locked to prevent the agent from modifying them. See
[Security](commands/security.md).

---

## Known limitations

- `mocdem run` cannot be called from MCP (it opens an interactive terminal,
  which the MCP server cannot handle). Use `run_mocdem` with other commands
  instead.
- `mocdem chat` is interactive and cannot be driven via MCP.
- The MCP server is single-threaded. Long-running operations (full test suite,
  heavy installs) block all other MCP requests until they complete. If the
  server stops responding, kill the `python.exe` / `uv.exe` process in Task
  Manager and restart Claude Desktop.
- W011 (mcp_server.py writable): the ACL lock that would protect `mcp_server.py`
  also blocks the server from reading its own file, causing disconnects. The
  lock is left disabled by default.

---

## Switching environments

To point Claude at a different MoC-DEM root:

1. Run `startdev.ps1` from the target root
2. Restart Claude Desktop

The config is overwritten on each `startdev.ps1` run — only one root can be
active at a time in Claude Desktop.

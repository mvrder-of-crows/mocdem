# Command Index

Every `mocdem` command and subcommand, with a one-line description and a link
to its full documentation.

---

## Navigation

| Command | Description | Docs |
|---------|-------------|------|
| `mcd <target>` | Navigate to a named MoC-DEM directory | [navigation](../commands/navigation.md) |
| `mcd --list` | List all valid `mcd` targets | [navigation](../commands/navigation.md) |
| `mocdem map` | Build/refresh TREE.md | [navigation](../commands/navigation.md) |
| `mocdem map update <path> add\|delete\|rename` | Patch a single TREE.md entry | [navigation](../commands/navigation.md) |
| `mocdem restart` | Close current shell, open new startdev session | [navigation](../commands/navigation.md) |
| `mocdem restart --no-close` | Open new session without closing current | [navigation](../commands/navigation.md) |
| `mocdem new-shell` | Open additional startdev session | [navigation](../commands/navigation.md) |

---

## Health & Status

| Command | Description | Docs |
|---------|-------------|------|
| `mocdem check` | Run all W-code preflight checks | [logbook-and-session](../commands/logbook-and-session.md) |
| `mocdem check --all` | Include suppressed warnings | [logbook-and-session](../commands/logbook-and-session.md) |
| `mocdem status` | Environment overview | [logbook-and-session](../commands/logbook-and-session.md) |
| `mocdem doctor` | Disk usage, tools, project health detail | [logbook-and-session](../commands/logbook-and-session.md) |
| `mocdem version` | Show CLI version | — |
| `mocdem verify cli` | Run pytest + ruff on CLI | [logbook-and-session](../commands/logbook-and-session.md) |
| `mocdem verify tools` | Invoke all installed tools | [logbook-and-session](../commands/logbook-and-session.md) |
| `mocdem verify config` | Reload and validate config | [logbook-and-session](../commands/logbook-and-session.md) |
| `mocdem verify project <name>` | Verify a specific project | [logbook-and-session](../commands/logbook-and-session.md) |

---

## Security

| Command | Description | Docs |
|---------|-------------|------|
| `mocdem jail status` | Show lock state of root-of-trust files | [security](../commands/security.md) |
| `mocdem jail lock [-f <file>]` | Lock one or all root-of-trust files | [security](../commands/security.md) |
| `mocdem jail unlock [-f <file>]` | Unlock one or all root-of-trust files | [security](../commands/security.md) |
| `mocdem elevated <cmd> --reason <why>` | Run command with elevated auth | [security](../commands/security.md) |
| `mocdem elevated set-password` | Set or change elevated password | [security](../commands/security.md) |
| `mocdem elevated reset-password` | Reset elevated password | [security](../commands/security.md) |

---

## Config & Environment

| Command | Description | Docs |
|---------|-------------|------|
| `mocdem config show` | Print full config.json | [config-and-env](../commands/config-and-env.md) |
| `mocdem config get <key>` | Read a single config value | [config-and-env](../commands/config-and-env.md) |
| `mocdem config set <key> <value>` | Write a single config value | [config-and-env](../commands/config-and-env.md) |
| `mocdem config validate` | Check all paths in config.json | [config-and-env](../commands/config-and-env.md) |
| `mocdem config edit` | Open config.json in editor | [config-and-env](../commands/config-and-env.md) |
| `mocdem env show` | List all MoC-DEM environment variables | [config-and-env](../commands/config-and-env.md) |
| `mocdem env check` | Verify required env vars are set | [config-and-env](../commands/config-and-env.md) |
| `mocdem load-env` | Load secrets/.env into session | [config-and-env](../commands/config-and-env.md) |
| `mocdem ignore add <code>` | Suppress a W-code warning | [config-and-env](../commands/config-and-env.md) |
| `mocdem ignore remove <code>` | Un-suppress a W-code warning | [config-and-env](../commands/config-and-env.md) |
| `mocdem ignore list` | List suppressed warnings | [config-and-env](../commands/config-and-env.md) |
| `mocdem ignore clear` | Remove all suppressions | [config-and-env](../commands/config-and-env.md) |

---

## Logbook & Session

| Command | Description | Docs |
|---------|-------------|------|
| `mocdem log <message>` | Append a manual logbook entry | [logbook-and-session](../commands/logbook-and-session.md) |
| `mocdem log <msg> --context <why>` | Append entry with context note | [logbook-and-session](../commands/logbook-and-session.md) |
| `mocdem teach <topic>` | Write a learning entry to logbook | [logbook-and-session](../commands/logbook-and-session.md) |
| `mocdem recap` | Summarise current session from logbook | [logbook-and-session](../commands/logbook-and-session.md) |

---

## LLM

| Command | Description | Docs |
|---------|-------------|------|
| `mocdem install llm` | Install Ollama | [llm](../commands/llm.md) |
| `mocdem llm serve` | Start Ollama server in background | [llm](../commands/llm.md) |
| `mocdem llm status` | Show server status and loaded models | [llm](../commands/llm.md) |
| `mocdem llm stop` | Stop Ollama server | [llm](../commands/llm.md) |
| `mocdem llm pull <model>` | Download a model | [llm](../commands/llm.md) |
| `mocdem llm list` | List downloaded models | [llm](../commands/llm.md) |
| `mocdem llm remove <model>` | Delete a downloaded model | [llm](../commands/llm.md) |
| `mocdem llm run <model>` | Interactive Ollama session (terminal only) | [llm](../commands/llm.md) |
| `mocdem ollama <args>` | Direct Ollama passthrough | [llm](../commands/llm.md) |
| `mocdem learn <tool>` | Generate project-type manifest via LLM | [llm](../commands/llm.md) |
| `mocdem chat` | Interactive LLM chat (terminal only) | [llm](../commands/llm.md) |
| `mocdem chat --model <name>` | Chat with a specific model | [llm](../commands/llm.md) |

---

## Tools

| Command | Description | Docs |
|---------|-------------|------|
| `mocdem install <tool>` | Install an environment tool | [tools](../commands/tools.md) |
| `mocdem install <tool> --plan` | Preview install without downloading | [tools](../commands/tools.md) |
| `mocdem install <tool> --yes` | Install without confirmation prompt | [tools](../commands/tools.md) |
| `mocdem install <tool>@<ver>` | Install a specific version | [tools](../commands/tools.md) |
| `mocdem tools list` | List all installed tools | [tools](../commands/tools.md) |
| `mocdem tools update <tool>` | Re-download and update a tool | [tools](../commands/tools.md) |
| `mocdem list-tools` | List all tool manifests | [tools](../commands/tools.md) |
| `mocdem add-tool <name> --exe <path>` | Register an existing exe as a tool | [tools](../commands/tools.md) |
| `mocdem add-tool <name> --from <file>` | Register from a manifest file | [tools](../commands/tools.md) |
| `mocdem remove-tool <name>` | Remove a tool manifest | [tools](../commands/tools.md) |
| `mocdem tool-versions <tool>` | List available versions | [tools](../commands/tools.md) |
| `mocdem install-tool <tool>@<ver>` | Install alternate version | [tools](../commands/tools.md) |
| `mocdem use <tool>@<ver>` | Switch active version globally | [tools](../commands/tools.md) |
| `mocdem use <tool>@<ver> --in <proj>` | Pin version for one project | [tools](../commands/tools.md) |
| `mocdem use <tool> --default` | Revert to environment default | [tools](../commands/tools.md) |
| `mocdem sources list` | List manifest sources | [tools](../commands/tools.md) |
| `mocdem sources add <url>` | Add a manifest source | [tools](../commands/tools.md) |
| `mocdem sources remove <name>` | Remove a manifest source | [tools](../commands/tools.md) |

---

## Projects

| Command | Description | Docs |
|---------|-------------|------|
| `mocdem init <name> [--type <t>]` | Scaffold a new project | [projects](../commands/projects.md) |
| `mocdem create <type> <name>` | Alias for init with different arg order | [projects](../commands/projects.md) |
| `mocdem scan [<name>]` | Check project for drift | [projects](../commands/projects.md) |
| `mocdem sync [<name>]` | Rebuild dependencies | [projects](../commands/projects.md) |
| `mocdem install <pkg> --in <name>` | Add package to a project | [projects](../commands/projects.md) |
| `mocdem run [<name>]` | Run project entry point | [projects](../commands/projects.md) |
| `mocdem set-run <name> <cmd>` | Override project run command | [projects](../commands/projects.md) |
| `mocdem set-tool-cwd <tool> <dir> --in <name>` | Override tool working directory | [projects](../commands/projects.md) |
| `mocdem clean [<name>]` | Remove build artifacts | [projects](../commands/projects.md) |
| `mocdem clean --all` | Clean all active projects | [projects](../commands/projects.md) |

---

## Archive & Git

| Command | Description | Docs |
|---------|-------------|------|
| `mocdem archive list` | List all archives | [archive-and-git](../commands/archive-and-git.md) |
| `mocdem archive project <name>` | Archive and remove a project | [archive-and-git](../commands/archive-and-git.md) |
| `mocdem archive restore <name>` | Restore an archived project | [archive-and-git](../commands/archive-and-git.md) |
| `mocdem git status` | Git status across all projects | [archive-and-git](../commands/archive-and-git.md) |
| `mocdem git run <name> <args>` | Run a git command in a project | [archive-and-git](../commands/archive-and-git.md) |
| `mocdem git pull-all` | Pull all projects with remotes | [archive-and-git](../commands/archive-and-git.md) |

---

## Export & Snapshot

| Command | Description | Docs |
|---------|-------------|------|
| `mocdem export` | Export environment to zip | [export](../commands/export.md) |
| `mocdem export scaffold` | Export minimal installer bundle | [export](../commands/export.md) |
| `mocdem export scaffold --exe` | Export with self-extracting exe | [export](../commands/export.md) |
| `mocdem export --with-tools` | Include tool directories | [export](../commands/export.md) |
| `mocdem export --with-projects` | Include project directories | [export](../commands/export.md) |
| `mocdem export --out <path>` | Custom output path | [export](../commands/export.md) |
| `mocdem snapshot` | Capture manifest state to zip | [export](../commands/export.md) |
| `mocdem restore <zip>` | Restore from snapshot | [export](../commands/export.md) |
| `mocdem restore --verify <zip>` | Diff snapshot vs current (no change) | [export](../commands/export.md) |
| `mocdem handoff` | Generate agent handoff bundle | [export](../commands/export.md) |
| `mocdem handoff --format zip\|prompt` | Handoff as archive or prompt text | [export](../commands/export.md) |

---

## VM

| Command | Description | Docs |
|---------|-------------|------|
| `mocdem vm list` | List all defined VMs and status | [vm](../commands/vm.md) |
| `mocdem vm start <name>` | Start a VM (requires elevated auth) | [vm](../commands/vm.md) |
| `mocdem vm start <name> --headless` | Start VM without display | [vm](../commands/vm.md) |
| `mocdem vm stop <name>` | Graceful shutdown via ACPI | [vm](../commands/vm.md) |
| `mocdem vm kill <name>` | Force-terminate a VM | [vm](../commands/vm.md) |
| `mocdem vm status <name>` | Show VM state and PID | [vm](../commands/vm.md) |

---

## Kill & Troubleshooting

| Command | Description | Docs |
|---------|-------------|------|
| `mocdem kill --list` | List running MoC-DEM processes | [kill](../commands/kill-and-troubleshooting.md) |
| `mocdem kill <target>` | Kill process by name | [kill](../commands/kill-and-troubleshooting.md) |
| `mocdem kill --pid <pid>` | Kill process by PID | [kill](../commands/kill-and-troubleshooting.md) |
| `mocdem kill --dry-run <target>` | Preview without killing | [kill](../commands/kill-and-troubleshooting.md) |

---

## Provider Capabilities

| Command | Description |
|---------|-------------|
| `mocdem provider caps llm` | Show LLM provider capabilities |
| `mocdem provider caps vm` | Show VM provider capabilities |
| `mocdem provider caps gui` | Show GUI provider capabilities |

---

## Contract & Audit

| Command | Description |
|---------|-------------|
| `mocdem contract` | Run full architectural contract audit |
| `mocdem contract --portable` | Portable property check only |
| `mocdem contract --secure` | Secure property check only |
| `mocdem contract --agnostic` | Agnostic property check only |
| `mocdem status --dashboard` | Show self-audit dashboard |

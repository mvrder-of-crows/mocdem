# MoC-DEM
## Mvrder of Crows Development Environment Manager

A portable, secure, and vendor-agnostic development operating system.
Self-contained at `C:\MoC-DEM` — no system pollution, no leakage, no surprises.

---

## Quick Start

```powershell
# First time on a new machine
.\Setup\install.ps1

# Every session
.\startdev.ps1

# Verify environment health
moc-dem check
```

---

## CLI Commands

| Command | Description |
|---|---|
| `moc-dem check` | Pre-flight check — run before every session |
| `moc-dem init <name>` | Scaffold a new project |
| `moc-dem scan [project]` | Audit project health (read-only) |
| `moc-dem sync [project]` | Repair dependency drift via uv sync |
| `moc-dem archive project <name>` | Zip and remove an inactive project |
| `moc-dem archive restore <name>` | Restore an archived project |
| `moc-dem archive list` | List all archives |
| `moc-dem load-env` | Inject secrets into session (in-memory only) |
| `moc-dem log <message>` | Write a manual Logbook entry |
| `moc-dem teach <topic>` | On-demand learning — writes to Logbook |
| `moc-dem recap` | Summarize session learning |
| `moc-dem kill [process]` | Terminate runaway MoC-DEM processes |
| `moc-dem elevated <cmd> --reason <why>` | Run an OS-level command with auth |
| `moc-dem config show` | Print config.json |
| `moc-dem config get <key>` | Get a config value |
| `moc-dem config set <key> <value>` | Update a config value |
| `moc-dem version` | Show version |

---

## Learning Mode

MoC-DEM has a built-in learning system. When enabled, every command you run
writes an explanation to `Logbook.md` — what happened, why, and what to explore next.

```powershell
# Toggle learning mode
moc-dem config set learning.enabled true

# Change depth
moc-dem config set learning.depth BEGINNER   # or INTERMEDIATE / ADVANCED

# Learn about a specific topic
moc-dem teach virtualenv
moc-dem teach git-rebase
moc-dem teach uv

# Summarize your session
moc-dem recap
```

---

## Directory Structure

```
C:\MoC-DEM\
├── config.json          Source of truth — AI-readable environment manifest
├── Logbook.md           Append-only development journal
├── startdev.ps1         Session launcher
├── CLI\                 moc-dem CLI (Python/Typer)
├── Tools\               All binaries (Python, UV, Git, VSCode)
├── Projects\            Active development projects
├── Archives\            Zipped inactive projects
├── secrets\             Git-ignored secrets (never committed)
├── Logs\                Runtime logs + elevated.log
├── Temp\                Scratch space (cleared each session)
└── Setup\               Bootstrap and install scripts
```

---

## Security Model

- **Jail:** All file and terminal access is restricted to `C:\MoC-DEM`
- **Elevated auth:** OS-level commands require password authentication
- **Secrets:** Injected in-memory via `moc-dem load-env` — never persisted
- **Audit trail:** Every action logged to `Logbook.md`; elevated actions also to `Logs/elevated.log`
- **Blacklist:** Dangerous commands (`format`, `reg delete`, `curl`, etc.) are blocked at all times

---

## AI Agent Rules

Any AI agent operating in this environment must:

1. Read `config.json` as the source of truth for all paths
2. Never access paths outside `C:\MoC-DEM` (except `allowed_outside_jail`)
3. Route all elevated commands through `moc-dem elevated`
4. Append to `Logbook.md` after every meaningful action
5. When `learning.enabled` is true, generate LEARN/CONCEPT/NEXT entries
6. Run `moc-dem check` at the start of every session

---

*Built by Mvrder of Crows. Version 1.0.0*

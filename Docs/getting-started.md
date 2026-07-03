# Getting Started

This is a guided first session. It assumes you've run `install.ps1` and have a
working startdev shell open. Follow these steps in order.

---

## 1. Check health

```
mocdem check
```

You should see a table of W-codes. All mandatory checks should be PASS. Some
WARNs are expected at first boot (W007 if no LLM manifest exists yet, W008 if
Ollama isn't installed). See [Check Codes](reference/check-codes.md) for what
each code means and how to resolve it.

---

## 2. See your environment

```
mocdem status
```

Shows: root path, last check time, last session, active projects, LLM status.

```
mocdem doctor
```

Shows: disk usage, project health, installed tools with paths and versions.

---

## 3. Navigate around

MoC-DEM provides `mcd` as a fast navigation shortcut:

```
mcd root        # → C:\MoC-DEM
mcd cli         # → CLI\
mcd tools       # → Tools\
mcd projects    # → Projects\
mcd logs        # → Logs\
mcd secrets     # → secrets\
mcd project DevMCP   # → Projects\DevMCP\
mcd tool Git         # → Tools\Git\
mcd --list           # print all valid targets
```

To see the full directory tree:

```
mocdem map
```

This writes/refreshes `TREE.md` at the root.

---

## 4. Install the LLM

`mocdem learn` and `mocdem chat` require Ollama. Install it:

```
mocdem install llm
mocdem llm serve
mocdem llm pull qwen2.5-coder:7b
```

Then verify:

```
mocdem check          # W008 should now be PASS
mocdem llm status     # should show server running + model loaded
```

---

## 5. Install a language tool

Technology knowledge only enters the system when you explicitly install a tool.
Here's the full flow for Node.js:

```
mocdem install node           # downloads Node.js into Tools\Node\
mocdem learn node             # LLM generates a project-type manifest
```

After `mocdem learn node` completes, a manifest is saved to
`Tools\manifests\project-types\node.json`. The engine now knows how to
scaffold, sync, run, and clean Node projects.

---

## 6. Create your first project

```
mocdem init MyApp             # Python project (default type)
mocdem init MyWebApp --type node   # Node project
```

This creates `Projects\MyApp\` with the full scaffold defined by the manifest
(directory structure, config files, git repo, heartbeat.json, SESSION_BRIEF.md).

Check it appeared:

```
mocdem status                 # MyApp should now be listed
mocdem scan MyApp             # scans for drift, missing files
```

---

## 7. Work in the project

Install packages into a project:

```
mocdem install requests --in MyApp      # uv add (Python)
mocdem install axios --in MyWebApp      # npm install (Node)
```

Run the project:

```
mocdem run MyApp
```

Sync dependencies (rebuild venv / node_modules):

```
mocdem sync MyApp
```

Clean build artifacts:

```
mocdem clean MyApp
```

---

## 8. Log what you did

```
mocdem log "first working project"
```

Appends a timestamped `[ACTION]` entry to `Logbook.md`. The logbook is
append-only and auto-updated by every `mocdem` command.

At the end of a session:

```
mocdem recap
```

Summarises what happened this session from the logbook.

---

## 9. Archive a project (when done)

```
mocdem archive project MyApp
```

Zips `Projects\MyApp\` to `Archives\MyApp_<date>.zip` and removes the live
directory. Restore it later with:

```
mocdem archive restore MyApp
```

---

## What's next

- [Commands → Navigation](commands/navigation.md) — full `mcd` and `map` reference
- [Commands → LLM](commands/llm.md) — all `mocdem llm` and `mocdem chat` options
- [Commands → Projects](commands/projects.md) — full project lifecycle reference
- [Reference → Command Index](reference/command-index.md) — every command in one table

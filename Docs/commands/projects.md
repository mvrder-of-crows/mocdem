# Projects

Commands for creating, running, scanning, syncing, and cleaning projects inside
`Projects\`.

**Prerequisite:** You must have run `mocdem learn <type>` to generate a
project-type manifest before using any command that depends on it (`init`,
`sync`, `run`). See [LLM](llm.md).

---

## mocdem init

Create and scaffold a new project.

```
mocdem init MyApp                      # Python (default type)
mocdem init MyWebApp --type node       # Node.js project
mocdem init MyService --type go        # any type with a manifest
```

What happens:
1. `Projects\<Name>\` is created with the scaffold defined in the manifest
   (directories, config files, git repo, `.mocdem` registration file)
2. `config.json projects.active` is updated
3. `mocdem learn <type>` runs if no manifest exists yet

Running `mocdem init` on an existing project name exits with a clear error.

**Known limitation (BUG-21):** Node project scaffold may create files in a
wrong subdirectory in some configurations. Verify with `mocdem scan` after
`mocdem init --type node`.

---

## mocdem create

Alias for `mocdem init` with an alternative argument order.

```
mocdem create python MyApp
mocdem create node MyWebApp
```

Also supports project-type-specific variants (if the manifest defines a
scaffold template name, e.g. `next-app`):

```
mocdem create next-app MyNextProject
```

---

## mocdem scan

Check a project for drift (missing files, unexpected changes relative to its
manifest).

```
mocdem scan                      # scan all active projects
mocdem scan MyApp                # scan one project (positional)
mocdem scan --in MyApp           # preferred targeting pattern
```

Output shows any drift or missing files. Non-existent project names exit
with a clear error.

---

## mocdem sync

Rebuild a project's dependencies (venv, node_modules, etc.) from its manifest.

```
mocdem sync MyApp                     # auto-detect type from .mocdem
mocdem sync --in MyApp --type python  # force a specific type
mocdem sync                           # sync all active projects
```

For Python: runs `uv sync` (rebuilds the venv).
For Node: runs `npm install`.

Use after `mocdem clean` or after checking out fresh from git.

---

## mocdem install (package into project)

Add a package to a specific project.

```
mocdem install requests --in MyApp        # uv add (Python project)
mocdem install pytest --in MyApp          # uv add
mocdem install axios --in MyWebApp        # npm install (Node project)
```

The `--in <project>` flag is required to distinguish "install a package into a
project" from "install an environment tool." If `--in` is omitted, MoC-DEM
treats the argument as an environment tool name.

---

## mocdem run

Run a project's default entry point (as defined in its manifest).

```
mocdem run MyApp
mocdem run --in MyApp          # preferred targeting pattern
```

Non-existent project names exit with a clear error.

**Note:** `mocdem run` cannot be called from MCP. Use a real terminal.

---

## mocdem set-run

Override the default run command for a project.

```
mocdem set-run MyApp "python -m pytest"
mocdem set-run MyApp "python main.py" --cwd src
mocdem set-run MyApp ""               # clear override; revert to manifest default
```

The override is stored in `Projects\MyApp\.mocdem`.

**Known limitations (BUG-23, BUG-25):** `set-run` clear and `set-tool-cwd`
clear may not work correctly in all cases.

---

## mocdem set-tool-cwd

Override the working directory used when a specific tool runs in a project.

```
mocdem set-tool-cwd python subfolder --in MyApp
mocdem set-tool-cwd python "" --in MyApp     # clear
```

**Known limitation (BUG-24, BUG-25):** The cwd override may double-nest the
path in some configurations. Verify with `mocdem run` after setting.

---

## mocdem clean

Remove build artifacts from a project.

```
mocdem clean MyApp                    # clean one project
mocdem clean --in MyApp               # preferred targeting pattern
mocdem clean --all                    # clean all active projects
```

For Python: removes `.venv`, `__pycache__`, `dist`, `build`.
For Node: removes `node_modules`, `dist`, `build`.

Run `mocdem sync` after `mocdem clean` to restore dependencies.

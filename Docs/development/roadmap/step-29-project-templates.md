# Step 29 — Project Templates via Manifests (mocdem create)

## Status
TODO

## Depends on
Step 19 (manifest platform resolver) — required.
Closes BUG-65 as a major feature, not just a bug fix.

## What this step covers
Elevate `mocdem create` from a bare scaffold runner into a real project factory.
Project-type manifests declare template files, directory structure, devtools
scaffolding (bug tracker, heartbeat), test layout, docs layout, and
post-scaffold commands. The engine reads the manifest and produces a fully
wired project — no technology knowledge in the engine, all of it in the manifest.

Currently `mocdem create` runs a single scaffold command (e.g.
`create-expo-app`) and stops. After this step it:
1. Runs the scaffold command (unchanged).
2. Creates the declared directory structure.
3. Writes template files from the manifest.
4. Initializes the bug tracker and heartbeat (per manifest declaration).
5. Creates a project-local `SESSION_BRIEF.md` from a template.
6. Runs post-scaffold commands declared in the manifest.
7. Initializes a git repo if `git.init` is true in the manifest.

## Manifest schema additions

```json
{
  "name": "python",
  "scaffold": {
    "command": "...",
    "directories": ["src/{project_name}", "tests", "docs/development/roadmap"],
    "files": [
      {
        "path": ".mocdem",
        "content": "{\"type\": \"{project_type}\"}"
      },
      {
        "path": "SESSION_BRIEF.md",
        "template": "session_brief"
      }
    ],
    "devtools": {
      "bug_tracker": true,
      "heartbeat": true
    },
    "post_commands": ["uv init", "uv add pytest ruff"],
    "git": {
      "init": true,
      "initial_commit_message": "Initial scaffold via mocdem create"
    }
  }
}
```

Template names (e.g. `"template": "session_brief"`) reference built-in
templates shipped with MoC-DEM, not hardcoded strings in the engine. Templates
live in `CLI/src/mocdem/templates/` as plain text files with `{variable}`
substitution. The engine never contains template content.

Token substitution:
- `{project_name}` — the name passed to `mocdem create`
- `{project_type}` — the manifest's `name` field
- `{root}` — `config["paths"]["root"]`
- `{projects_dir}` — `config["paths"]["projects"]`

## devtools scaffolding
When `devtools.bug_tracker: true`, the engine copies the reference devtools
implementation into `src/devtools/bugs/` (language-appropriate version:
`store.py`/`cli.py` for Python, `store.js`/`cli.js` for JS/TS). Same for
heartbeat. The devtools source lives in `CLI/src/mocdem/devtools_templates/`
organized by language, referenced by manifest `language` field — not hardcoded.

## Files to touch
- `CLI/src/mocdem/init.py` — major extension of `_run_scaffold()` and
  post-scaffold steps
- `CLI/src/mocdem/templates/` — new directory, built-in templates
  (`session_brief.md`, `readme.md`, etc.)
- `CLI/src/mocdem/devtools_templates/` — new directory, per-language devtools
  source (`python/bugs/store.py`, `python/bugs/cli.py`,
  `js/bugs/store.js`, `js/bugs/cli.js`, etc.)
- `Tools/manifests/project-types/*.json` — add `scaffold.directories`,
  `scaffold.files`, `scaffold.devtools`, `scaffold.post_commands`,
  `scaffold.git` to existing manifests
- `CLI/src/mocdem/learn.py` — update LLM prompt to generate the new
  scaffold schema fields
- `CLI/tests/test_init.py` — extend tests to cover directory creation,
  template file writing, devtools scaffold, git init

## Implementation detail
Do the scaffold steps in order:
1. Run scaffold command (existing behaviour — unchanged).
2. Create declared directories (idempotent — `mkdir -p`).
3. Write template files (substitute tokens, skip if file already exists unless
   `--force` is passed).
4. Copy devtools (if declared) — skip if already present.
5. Run post-scaffold commands in order, from the project root.
6. `git init` + initial commit (if declared).
7. Log everything to Logbook.md.

Never fail silently — if a post-scaffold command fails, report clearly and
skip subsequent commands rather than leaving the project in a half-built state.

## Done criteria
- `mocdem create <name> --type python` produces a project with:
  - Correct directory structure per manifest.
  - Template files written with tokens substituted.
  - Functioning bug tracker and heartbeat (if declared).
  - `SESSION_BRIEF.md` initialized.
  - Git repo initialized with initial commit (if declared).
- No technology names in `init.py` — everything comes from the manifest.
- `mocdem learn` generates manifests with the new scaffold fields populated.
- BUG-65 closed.
- `run_tests` + `run_ruff_check` pass.

# Step 37 — Nested Project Scaffold, Scoped Push, Fix/Upgrade Mechanism

**Scope:** four intertwined features, all product-decided with Sensei
before this file was written:
1. `mocdem init`/`mocdem create` scaffold every new project as
   `Projects/<Name>/<name>/` instead of flat `Projects/<Name>/` — outer
   dir is MoC-DEM's own scaffold, inner dir is whatever the project-type
   manifest scaffolds.
2. A single git repo stays rooted at the **outer** dir (unchanged from
   today — no relocation). A new `.mocdem` config file declares a
   `push_scope` allowlist; pushing filters to that scope instead of
   pushing everything. Default scope is just the inner `<name>/` dir.
3. A durable, versioned fix/upgrade mechanism — `mocdem init <name> --fix`
   and `mocdem project upgrade [<name>] [--all]` — so this and any future
   scaffold-convention change can be retrofitted onto existing projects,
   not just applied to newly-created ones.
4. Per-project git identity, distinct from the environment-wide global
   git config, plus first-class `mocdem project git ...` commands so a
   single project doesn't require dropping into the generic `git run`
   passthrough for everyday commit/push/status/profile work.

**Not in scope:** migrating this session's existing projects (Oshey,
Companion, Playman, etc.) — that happens later, via the fix mechanism
this step builds, at Sensei's discretion per project.

**Standing rule carried over from Step 35/36:** don't hardcode file lists
where a manifest field already exists or should exist. Where this step
introduces a new fixed filename list (the "outer allowlist" below), that's
a deliberate exception — those are MoC-DEM's own convention files, not
project-type content, so they're not manifest material.

**Current-state note (confirmed by reading `cli.py` before writing this
file):** `mocdem git status`/`git pull-all` already exist but operate
across *all* active projects at once, not one. `mocdem git run [--in
<project>] <git-args>` already exists as a raw passthrough — it can do
per-project commit/push/config today, but with no mocdem-level identity
awareness, validation, or output formatting. There is currently **no**
per-project git identity concept at all — git identity is whatever
`git config --global user.name/email` is set environment-wide;
`init.py`'s scaffold-git step silently skips the initial commit if no
global identity is configured, rather than offering a per-project
override. This step adds that missing piece.

---

## Phase 1 — Nested scaffold structure

### New layout
```
Projects/<Name>/                  ← outer: MoC-DEM's own scaffold
  .git/                           ← repo root, UNCHANGED location
  .mocdem                         ← NEW config file (see below)
  SESSION_BRIEF.md
  bugs.json
  heartbeat.json
  docs/development/roadmap/
  <name>/                         ← inner: manifest-scaffolded, lowercased
    src/<name>/
    tests/
    pyproject.toml
    devtools/                    ← BUG-65 bug/heartbeat CLI source
    ...whatever scaffold.directories/scaffold.files declare
```

**Outer allowlist** (files/dirs that stay at outer root, never move to
inner): `.git`, `.mocdem`, `SESSION_BRIEF.md`, `bugs.json`,
`heartbeat.json`, `docs/development/roadmap/`. Everything else a
project-type manifest scaffolds (`scaffold.directories`,
`scaffold.files`, `scaffold.devtools`, `_run_post_commands` output) goes
inner.

### `.mocdem` schema (new file, JSON)
```json
{
  "schema_version": 1,
  "project_name": "Oshey",
  "inner_dir": "oshey",
  "created_at": "2026-07-11T00:00:00Z",
  "push_scope": ["oshey/"],
  "git_identity": null
}
```
`schema_version` is what the Phase 2 migration engine reads/writes —
every future scaffold-convention change bumps this and adds one migration
step. `push_scope` is hand-editable by Sensei: widen to `["."]` for the
whole outer tree, or a custom mix like `["oshey/", "bugs.json"]`.
`git_identity` is `null` by default (falls back to the environment's
global git config, today's behavior, unchanged) or an object
`{"name": "...", "email": "..."}` once set via Phase 3's profile command —
see Phase 3 for how this is actually applied.

### `init.py` changes
- `_scaffold_directories`/`_scaffold_files`/`_scaffold_devtools`/
  `_run_post_commands` all take a `base_dir` param today (implicitly the
  project root) — change every call site to pass
  `project_root / tokens["name"].lower()` instead of `project_root`.
- `_write_session_brief`/bugs.json/heartbeat.json init calls: unchanged,
  still target `project_root` (outer).
- `_git_init_project`: unchanged, still runs at `project_root` (outer) —
  confirm no code assumes `.git` sits next to `pyproject.toml` (grep for
  `project_root / ".git"` assumptions in `git`/`archive`/`handoff`
  modules before touching).
- New: write `.mocdem` (schema above) as the last scaffold step, once the
  inner dir name is known.
- `tokens` dict gains `inner_dir` (== `tokens["name"].lower()`) for
  manifests / post-commands that need to reference it.

**Test:** `test_init.py` — assert fresh `mocdem init Foo --type python`
produces `Projects/Foo/foo/src/foo/`, `Projects/Foo/foo/pyproject.toml`,
`Projects/Foo/.mocdem` (valid JSON, `push_scope == ["foo/"]`,
`git_identity == None`), `Projects/Foo/SESSION_BRIEF.md` (outer, not
duplicated inner), `.git` at `Projects/Foo/.git`.

**→ VERIFY** full suite + ruff. **`git_commit`** "Phase 1: nested
project scaffold structure". **→ heartbeat.**

---

## Phase 2 — Fix/upgrade migration engine

### New module: `project_migrations.py`
```python
class Migration:
    version: int
    description: str
    def applies(self, project_root: Path) -> bool: ...   # idempotency check
    def apply(self, project_root: Path) -> None: ...

MIGRATIONS: list[Migration] = [
    FlattenToNestedMigration(),   # version 1 -- this step's own change
]

def current_version(project_root: Path) -> int:
    """0 if no .mocdem file exists (pre-Step-37 flat project)."""

def pending_migrations(project_root: Path) -> list[Migration]:
    """Every migration with version > current_version(project_root)."""

def upgrade_project(project_root: Path, dry_run: bool = False) -> list[str]:
    """Apply all pending migrations in order, bump schema_version after
    each. Returns a log of what was done. Each migration must be safe to
    interrupt mid-way -- write .mocdem's schema_version only after that
    migration's file moves are confirmed complete."""
```

### `FlattenToNestedMigration` (version 1)
- Detects: no `.mocdem` file at project root (or `schema_version < 1`).
- Applies: `git mv` (or plain move + separate commit if not using git mv)
  everything **not** in the outer allowlist into a new `<name>/`
  subdirectory (`name` = project dir name, lowercased). Writes `.mocdem`
  with `schema_version: 1`, `push_scope: ["<name>/"]`, `git_identity: null`.
- Idempotent: `applies()` returns `False` once `.mocdem` exists with
  `schema_version >= 1` — safe to re-run `--fix` on an already-migrated
  project as a no-op.
- Does **not** touch `.git` — repo root was already at the outer level
  under the old flat layout, so no relocation needed, only the inner
  content actually moves.

**Test:** `test_project_migrations.py` — build a fake flat-layout project
(no `.mocdem`), run `upgrade_project()`, assert final layout matches
Phase 1's nested structure, `.mocdem` written correctly, re-running is a
no-op (returns empty log).

### CLI wiring
- `mocdem init <name> --fix` — routes to `upgrade_project(Projects/<name>)`
  instead of running the normal create flow. Refuses if the project
  doesn't exist yet (point the user at `mocdem init <name>` without
  `--fix` instead).
- **Correction (confirmed by reading `cli.py`):** `mocdem project` is NOT
  a new command group — `project_app` already exists (Step 08, backed by
  `project_cmds.py`) with `list`/`remove`/`scan`/`sync`/`clean`/`run`/
  `set-run`. Add these as new subcommands on the existing `project_app` in
  `cli.py`, implemented in `project_cmds.py` (or a new sibling module
  imported the same way the existing subcommands do), not a new Typer app:
  - `mocdem project upgrade <name>` — same as `init <name> --fix`.
  - `mocdem project upgrade --all` — iterate every dir under
    `Projects/`, call `upgrade_project()` on each, print a per-project
    summary table (migrated / already current / skipped-not-a-project).

**Test:** `test_cli_project.py` — `init --fix` on a flat fixture project
migrates it; `project upgrade --all` against a mix of 2 flat + 1 already-
nested project migrates only the 2 flat ones, reports the third as
already current.

**→ VERIFY** full suite + ruff. **`git_commit`** "Phase 2: migration
engine + init --fix / project upgrade". **→ heartbeat.**

---

## Phase 3 — Scoped push + per-project git identity

### Scoped push mechanism (per Sensei's decision — option B)
- **Single-path `push_scope` (the default case):** `git subtree push
  --prefix=<path> <remote> <branch>`. Preserves real per-commit history
  for that path on the remote — standard, GitHub-friendly.
- **Multi-path `push_scope`:** no native git command filters multiple
  arbitrary paths at once. Clone the outer repo to a disposable temp dir
  (`Temp/`, this project's existing ephemeral-scratch convention),
  run `git-filter-repo` with one `--path <p>` per `push_scope` entry
  against the temp clone, then push the filtered temp clone's result to
  the real remote (force-push, since filter-repo rewrites history — this
  is a derived export, not meant to be rebased onto by anyone else).
  Discard the temp clone after.
- **New tool dependency:** `git-filter-repo` (pip-installable single
  script, not a scoop-bucket binary). Needs a manifest —
  `Tools/manifests/git-filter-repo.json` — sourced via pip/pipx rather
  than the usual scoop pattern; check `install_tool.py`'s existing source
  types for the closest fit (may need a new `source_type: "pip"` if one
  doesn't already exist — grep before assuming).

### Per-project git identity
- `.mocdem`'s `git_identity` field (`null` or `{"name", "email"}`, see
  Phase 1 schema) overrides the environment's global git config for that
  project only — never written to the project's own `.git/config`
  directly (keeps it out of anything that gets pushed/subtree-filtered,
  and keeps the override visible in one place, `.mocdem`).
- Applied via `git -c user.name=<n> -c user.email=<e> <command>` — a
  per-invocation override, not a persistent config write. New helper in
  `project_git.py`:
  ```python
  def git_identity_args(project_root: Path) -> list[str]:
      """Read .mocdem's git_identity; return ['-c', 'user.name=...',
      '-c', 'user.email=...'] if set, else []. Every project-scoped git
      invocation (commit, subtree push, filter-repo's internal commits)
      prepends this."""
  ```
- `git_multi.run_in_project()` (existing, backs `mocdem git run --in`)
  and the new `mocdem project git *` commands below both route through
  this helper — one place decides whether an override applies.

### New first-class `mocdem project git` commands
Distinct from the existing generic `mocdem git run --in <project>`
passthrough — these are validated, project-scoped, identity-aware
wrappers for the common cases, not a raw escape hatch:
- `mocdem project git status <name>` — status for exactly one project
  (today's `mocdem git status` only does all-projects-at-once).
- `mocdem project git commit <name> -m "<msg>"` — commits with
  `git_identity_args()` applied if set.
- `mocdem project git profile <name> [--show | --set-name <n> --set-email <e> | --clear]`
  — read, set, or clear `.mocdem`'s `git_identity`. Bare `--show` (or no
  flag) prints the effective identity (project override if set, else
  "using environment default: <global name> <<global email>>").
- `mocdem project push [<name>] [--full]` — the scoped-push command
  itself (unchanged from the original Phase 3 plan), now also applying
  `git_identity_args()` to any commits filter-repo's internal machinery
  needs to make.

**Test:** `test_project_git.py` —
- `git_identity_args()` returns `[]` when `git_identity` is `null`,
  correct `-c` pairs when set.
- `project git profile --set-name/--set-email` writes `.mocdem`
  correctly; `--show` reflects it; `--clear` resets to `null`.
- `project git commit` invokes git with the identity override present
  when configured, absent when not.
- Single-path `push_scope` → `git subtree push` invoked with correct
  `--prefix` and identity args; multi-path scope → temp clone created,
  filter-repo invoked with matching `--path` args per scope entry and
  identity args applied to its internal commits, temp clone cleaned up
  after. Mock subprocess calls, don't require a real remote.

**→ VERIFY** full suite + ruff. **`git_commit`** "Phase 3: scoped push,
per-project git identity, first-class project git commands".
**→ heartbeat.**

---

## Phase 4 — Docs

- `Docs/commands/projects.md`: document the new nested layout, `.mocdem`
  schema, `mocdem init --fix`, `mocdem project upgrade`/`push`/`git *`.
- `Docs/commands/archive-and-git.md`: add a section distinguishing the
  existing all-projects `mocdem git status`/`pull-all`/`run --in` from
  the new single-project `mocdem project git status`/`commit`/`profile`,
  so the two don't read as redundant.
- `Docs/reference/config-keys.md`: add `.mocdem`'s own key reference
  (separate from the host `config.json` table it already has), including
  `git_identity`.
- Note in both: existing pre-Step-37 projects stay flat until explicitly
  migrated — this is opt-in per project, not automatic. Same for
  `git_identity` — `null` (environment default) until a project
  explicitly sets its own.

**→ `git_commit`** "Phase 4: docs". **→ `session_end`.**

---

## Done criteria
1. `mocdem init Foo --type python` produces the nested layout with a
   valid `.mocdem` (including `git_identity: null`).
2. `mocdem init Foo --fix` on an already-nested project is a verified no-op.
3. `mocdem project upgrade --all` correctly migrates only flat projects
   in a mixed `Projects/` directory.
4. `mocdem project push` with default scope pushes only the inner dir via
   subtree, with real commit history on the (test) remote.
5. `mocdem project push` with a multi-path custom scope produces a
   correctly-filtered remote via the filter-repo fallback.
6. `mocdem project git profile Foo --set-name "X" --set-email "y@z"`
   persists to `.mocdem`; subsequent `project git commit`/`push` for Foo
   use that identity; other projects are unaffected.
7. `mocdem project git status/commit` work correctly scoped to exactly
   one project, distinct from the existing all-projects commands.
8. Full suite + ruff clean after every phase.

## Open implementation questions (resolve during Phase 1/3, not before)
- Exact source-type mechanism for installing `git-filter-repo` via
  `install_tool.py` — may need a new pip-based source type.
- Whether per-project-type manifests need any new field to declare
  additional outer-allowlist exceptions, or whether the fixed list above
  is sufficient for all current project types (python, expo, etc.) —
  check `Companion`'s existing devtools placement (the BUG-65 reference
  implementation) for anything that doesn't cleanly fit "inner" before
  assuming the fixed list is complete.
- Whether `git_identity` should also gate `init.py`'s initial-commit step
  (today: silently skipped if no global identity is configured) — i.e.
  should setting a project's identity via `project git profile` *before*
  first commit let a previously-skipped initial commit happen
  retroactively, or is that out of scope for Step 37 and left as a manual
  `project git commit` afterward? Lean toward the latter (simpler, no
  special-casing) unless Sensei wants the former.

**Update (2026-08-16, latest — Step 38 swap + live smoke test, BUG-156 verified):**
Found on session start that the staged-file swap flagged as pending in the
entry below had already happened (`set_active_project` is live and callable,
so `mcp_server.py` running now is the post-Step-38 build) -- and separately,
BUG-156's `_resolve_devtools_cmd` path-resolution fix is also confirmed live:
`get_last_session(project='Blaqplate')` now returns real heartbeat data
instead of the old "no devtools scaffold found" error.

Ran the smoke test the previous entry called for, using Blaqplate/BlaqplateUI
(the step file's own motivating example) as the real pair:
1. Pre-link: `set_active_project('Blaqplate')` +
   `write_file` into `Projects/BlaqplateUI/...` -> correctly denied
   ("no registered parent/child relationship").
2. `mocdem project link Blaqplate BlaqplateUI --force` (BlaqplateUI had one
   uncommitted change unrelated to this test, `blaqplateui/README.md`,
   forced through since link is metadata-only and never touches files).
   `mocdem project tree Blaqplate` confirmed the registration.
3. Parent->child: `write_file` into `BlaqplateUI` while acting as
   `Blaqplate` -> allowed.
4. Child->parent, no grant: `set_active_project('BlaqplateUI')` +
   `write_file` into `Blaqplate` -> correctly denied ("has not granted
   ... access to write into it").
All three matched `check_write_access()`'s documented rules exactly.
Cleaned up the test file afterward. Ran `mocdem contract`: PORTABLE/SECURE/
AGNOSTIC all PASS, 0 violations, same as pre-test.

Sensei chose to keep the Blaqplate/BlaqplateUI link live rather than unlink
back to pre-test state, since it reflects their actual parent/UI
relationship. Step 38's Done Criteria are now fully and genuinely met
(staged, swapped, restarted, and live-smoke-tested) -- the step file's
"TODO (not started)" header line is stale and should be updated to DONE.

**Next action:** Update the Step 38 step file header from TODO to DONE.
Otherwise open items are unrelated to Step 38: BUG-159 (Twilio signature
validation on `/whatsapp/inbound`), the 7 placeholder Meta template Content
SIDs, and picking the next roadmap step (payment webhook wiring flagged as
a candidate).

---

**Update (2026-08-16, later — Step 38 jail/write-layer wiring):** Closed
the gap flagged at the end of the previous entry below (`jail.py`'s
`check_project_access()`/`guard_project_write()` existed but had zero
callers, so the access rules were correct-and-tested but not actually
gating anything).

Investigated first rather than bolting the call onto something
convenient: audited every existing lock-check call site (`clean.py`,
`sync.py`, `project_cmds.py`, `doctor.py`) and found all of them are
single-actor (CLI always operates as "the user, on project X," never
"as project A writing into project B") -- `check_write_access()`'s own
self-access short-circuit would make wiring it there a permanent no-op.
The one place a write can genuinely land in a different project's
directory than the one currently in focus is DevMCP's own file tools
(`write_file`/`str_replace`/`append_to_file`/`insert_lines`/
`create_directory`/`delete_file`/`delete_directory`/`move_file`/
`copy_file`/`patch_file`/`search_and_replace` in `mcp_server.py`) --
flagged this to Sensei as real added scope (root-of-trust file +
no existing "acting project" concept to gate on) before touching
anything; Sensei chose to build it properly rather than skip DevMCP.

Built, staged (not yet live -- `mcp_server.py` is root-of-trust):
- `_ACTIVE_PROJECT` (session-scoped, in-memory, unset by default -- every
  write behaves exactly as before Step 38 until an agent opts in).
- New tool `set_active_project(name)` -- declares which project the
  session is acting as.
- `_resolve_target_project(path)` -- resolves a path to
  (project_name, relative_path) if it falls under `PROJECTS_DIR`, else
  None (host/Tools/Archives files are never gated).
- `_find_cross_project_denial(path)` -- no-ops unless `_ACTIVE_PROJECT`
  is set AND the target resolves to a *different* registered project;
  otherwise lazily imports `subproject.check_write_access()` (same CLI
  src-path-injection pattern `_build_run_env()` already uses) and
  returns a denial string or None. Fails open on any import/lookup
  exception, matching `project_lock.lock_info()`'s own "can't confirm ->
  don't block" stance.
- Wired `_cross = _find_cross_project_denial(safe); if _cross: return
  _cross` into all 11 write-capable tools listed above, in the same
  position each already checks `_find_project_lock()` -- move_file/
  copy_file check both source and destination.
- Staged at `Projects/DevMCP/devmcp/mcp_server.staged.py`. Diffed
  against the live file: clean, additive-only, no other lines touched.
  `ast.parse()`-verified syntactically valid. Logic verified two ways
  without needing the live server: (1) a standalone reproduction of
  `_resolve_target_project`'s path-splitting against real project paths
  from this host's own `config.json` (`active` list) -- correct
  project-name/relative-path splits, correctly returns None for a
  non-project host path; (2) a synthetic `subproject.link()` between two
  throwaway temp-dir projects, confirming `check_write_access()` itself
  returns the right allow/deny + reason for parent->child and
  child->parent-without-grant, which is what `_find_cross_project_denial`
  delegates to.

**Not done yet:** the actual staged-file swap (`attrib -R`, copy
`mcp_server.staged.py` over `mcp_server.py`, `attrib +R`, restart the
DevMCP server) -- that's Sensei's step, same as every other root-of-trust
change. Once swapped: Step 38's Done Criteria are genuinely met (the CLI
side already returns 0 `mocdem contract` violations from the earlier
entry below). Worth a live smoke test after the swap: `set_active_project`
+ a `write_file` into a path under a *different* project than the one
set, with and without a real `mocdem project link` between them --
Blaqplate/BlaqplateUI already exist on this host as real (unregistered)
projects and are the natural pair to link + test against, being the
step file's own motivating example.

---

**Update (2026-08-16, Step 38 — subproject registration):** Implemented
`CLI/src/mocdem/subproject.py` (was the one missing piece -- `cli.py`'s
`project link/unlink/relink/tree` commands and `init.py`'s
`--subproject-of` wiring already existed on disk from a prior/parallel
session, and `contract.py`'s `check_secure()` already called
`subproject.revalidate_all(cfg)` for the drift-check violation class, but
the module itself didn't exist yet -- every one of those call sites was
dead until this session).

Built per the step file
(`Docs/development/roadmap/step-38-subproject-registration.md`):
`link`/`unlink`/`relink`/`tree`, `check_write_access()` (self > registered
parent-writes-child, blocked only if the child is locked via
`project_lock.lock_info` > registered child-writes-parent, denied by
default, grantable via `permissions.child_can_access_parent` and scoped
by `child_allowed_paths`/`child_denied_paths` reusing push_scope's prefix
syntax > no relationship, denied), `is_override_active()`/
`effective_value()` (mutual-consent override gating -- a child can never
unilaterally activate its own override, only the parent's
`overrides_granted` makes one live), and `revalidate_overrides()`/
`revalidate_all()` (drift re-validation, section 5 -- an active child
override with no matching parent grant is surfaced as a violation, not
silently ignored).

Wrote `CLI/tests/test_subproject.py` (37 tests, all passing first run
against the implementation). Found and fixed one real integration bug
while running the full suite: `revalidate_all()` crashed with
`KeyError: 'projects'` when called from `contract.py::check_secure()`
with a minimal cfg (no `paths.projects`/`projects.active` keys, per
`test_contract.py`'s own `_base_cfg` fixture) -- 11 `test_contract.py`
tests were failing on this before the fix. Fixed by treating a missing
`paths.projects` or empty `projects.active` as "nothing to revalidate"
(`return {}`) rather than crashing, since `check_secure()` may run before/
without a fully populated project registry.

Verified: full CLI suite **1427 passed, 3 skipped, 0 failed** (the
previously-flaky `test_brief_age_computed` timing test passed cleanly
this run too). `ruff check .`: all checks passed. `mocdem contract`:
PORTABLE/SECURE/AGNOSTIC all PASS, 0 violations.

**Known gap, not yet done:** the step file's section 3 says access rules
must be "enforced at the jail/write layer, not just documentation."
`subproject.check_write_access()` exists and is fully tested in
isolation, but nothing in `jail.py` (or wherever writes are actually
gated) calls it yet -- so today it's a correct, tested function with no
caller wiring it into an actual write path. That wiring (plus regression
tests for the wired-in behavior) is the one piece of Step 38 still open.

**Next action:** Wire `subproject.check_write_access()` into the real
write-gating layer (`jail.py` or equivalent) so a parent/child access
decision actually blocks/allows a real write, not just a function call in
isolation. After that, Step 38's own Done Criteria are fully met and it
can be marked DONE in the step file (currently still says "TODO (not
started)" at the top, which is now stale -- update that line too once the
jail wiring lands).

---

**Update (2026-07-12, latest — BUG-141/143/144, DevMCP):** Session opened
interrupted (last heartbeat mid-Phase-3, before this file was updated —
Phase 3 itself was already complete and committed at `63ad2d8`, per the
heartbeat; this file just hadn't caught up). No CLI/Step 37 work done
this session — all work was DevMCP server hygiene, committed to
`mvrder-of-crows/mocdem-devmcp` at `3d81564` and pushed.

**BUG-141** (quick fix): deleted the spurious
`Tools\manifests\project-types\git-filter-repo.json` — nothing in
`projects.active` referenced type "git-filter-repo".

**BUG-143** (git-filter-repo/mocdem subprocess PATH resolution) — root
cause was two-layered:
1. `mcp_server.py`'s `_git()` helper and 5 `MOCDEM_EXE`-invoking tools
   (`run_mocdem`, `install_tool`, `run_step`'s executor, `orient`'s
   check, `_run_gui`) never passed `env=_RUN_ENV`, inheriting the
   server's bare `os.environ` instead.
2. Deeper: `_RUN_ENV` itself was silently PATH-bare even at the one call
   site that already used it, because `config.subprocess_env()`
   transitively imports `mocdem.manifests` → `rich`, and DevMCP's own
   venv (`Projects\DevMCP\.venv`) never had `rich` installed (only CLI's
   venv did) — `subprocess_env()`'s internal exception handling
   swallowed the `ModuleNotFoundError` silently, degrading to a bare
   env with no visible error. Isolated tests via `run_python_inline`
   always looked fine because that tool runs through CLI's venv.
   Fixed via `uv add rich` (now declared in DevMCP's `pyproject.toml`).
   Live-verified: `git --version` and `git filter-repo --version` both
   resolve correctly now via DevMCP's `run_command`.

**BUG-144** (str_replace data loss) — could not force a clean live
repro (two controlled attempts, matching the reported sequence exactly,
both left the file intact). Code audit found why: the "old_str not
found" branch returns before any write is attempted, so that exact
reported symptom isn't reachable through str_replace's own matching
logic. Real, independent gap found instead: both `write_file` and
`str_replace` used non-atomic writes (`open(path, "w")` /
`Path.write_text()`, which truncate on open). Added
`_atomic_write_text()` (temp file + `os.replace()`, retry-with-backoff
on transient Windows `PermissionError`) matching the pattern already
established for `config.save()` under BUG-120. Wired into both tools.
Working theory (unconfirmed): the original data loss came from a
client-side retry racing a still-executing call after one of this
session's own repeated multi-minute server hangs, not from normal
sequential use — plausible given how many hangs this same session hit,
but not provable without reproducing a hang on demand.

**Also flagged, not a code bug:** the staged-file swap workflow
(`mcp_server.staged.py` → manual `attrib`/copy/restart by Sensei) was
unusually rough this session — three separate incidents where the
staged file vanished or a swap didn't take on the first try, each
attributed to process slips on the swap steps rather than a tooling
bug. Worth considering a lighter-weight swap mechanism if this keeps
recurring.

**Next action:** Step 37 Phase 4 (docs — `Docs/commands/projects.md`,
`Docs/commands/archive-and-git.md`, `Docs/reference/config-keys.md`)
is the only remaining Step 37 work. Step 36 Phase 5 (Fedora VM live
verification) remains the longest-standing open item, needs Sensei to
boot the VM. Both are independent of DevMCP; DevMCP itself is clean —
`git status` shows nothing pending, `origin/main` up to date.

---

**Update (2026-07-11, latest — Step 37 Phase 2):** Fix/upgrade migration
engine implemented and committed (`b43d130`).

New `project_migrations.py`: `Migration` base class, `FlattenToNestedMigration`
(version 1) that migrates a flat pre-Step-37 project to the nested layout.
Whole top-level entries move via a single `shutil.move()` — the one
exception is `docs/`, since real projects (confirmed via Companion's
actual layout) have real content under `docs/development/` (`PROFILE_
SCHEMA.md`, `PROJECT_PLAN.md`) alongside `docs/development/roadmap/`
(outer-allowlisted) — that one gets a granular per-file walk. Reuses
`init.py`'s `_is_outer_path()` as the single source of truth for the
allowlist. Idempotent (`applies()` checks `schema_version`) and
interruption-safe (file moves happen before `.mocdem`'s `schema_version`
is bumped).

CLI: `mocdem init <name> --fix` and `mocdem project upgrade <name>/--all`
(extends the existing `project_app`, per the step file's own correction
note — not a new Typer group). `--all` iterates `cfg.projects.active`
(same source `list`/`remove` use), reports migrated/already-current/
skipped in a table.

26 new tests (17 in `test_project_migrations.py`, 9 in `test_project_cmds.py`).
Full suite: **1369 passed, 3 skipped** (the one failure on a bare rerun
is the pre-existing `test_brief_age_computed` timing flake — confirmed
unrelated, passes on rerun). ruff clean. `mocdem contract`: 0 violations.

**Caught and fixed a self-inflicted mistake mid-session:** a `str_replace`
sent right as the DevMCP server hung left 5 lines of an existing test
(`test_project_help_reachable`) orphaned outside their function when the
retry landed differently than expected. Caught via test failure, root-
caused via `git diff` before committing, restored correctly — not just
silently deleted.

**Next action:** Step 37 Phase 3 (scoped push via `git subtree`/
`git-filter-repo`, per-project git identity, first-class `mocdem project
git *` commands) and Phase 4 (docs) not started. Phase 3 has real open
questions the roadmap flags itself — worth reading `step-37-nested-
project-scaffold-and-scoped-push.md`'s "Open implementation questions"
section before starting (`git-filter-repo` install mechanism via
`install_tool.py` needs checking — may need a new pip-based source type).

---

**Update (2026-07-11, latest — content_root() follow-up):** Closed the
gap flagged at the end of the previous update. Committed `c4c2f29`.

Audited every remaining `projects_dir / name` call site:
- **Fixed:** `scan.py` (`_audit_project`'s health checks were checking
  the wrong level for nested projects -- would have reported every
  nested project unhealthy), `status.py` (devtools presence check),
  `cd.py` (`mocdem cd project <n>` now lands at the content root, not
  the outer scaffold shell -- a genuine UX call since outer is now
  mostly `.git`/`.mocdem`/`SESSION_BRIEF.md`).
- **Confirmed no change needed** (verified by inspection): `doctor.py`
  and `verify.py`'s health checks read a `check_paths` manifest key that
  no real manifest declares (pre-existing dead code, unrelated to Step
  37, left alone); `project_cmds.py` is `.mocdem`-first (outer-correct);
  `clean.py` uses `rglob()` from the outer root (already recursive).

New tests: `test_scan.py` (new, 7 tests), `test_cd.py` (new, 5 tests), +1
in `test_status.py`. Full suite: **1341 passed, 3 skipped**. ruff clean.
`mocdem contract`: 0 violations.

**Step 37 Phase 1 is now safe across the whole CLI**, not just the
scaffold-time path.

**Next action:** Sensei to decide on Step 37 Phase 2 (migration engine:
`mocdem init <n> --fix` / `mocdem project upgrade`) or other priorities.
Step file still needs its Phase 2 "New `mocdem project` Typer sub-app"
line corrected to "extend the existing `project_app`/`project_cmds.py`"
before Phase 2 implementation begins (noted, not yet done).

---

**Update (2026-07-11, latest — new session):** BUG-139 fixed + Step 37
Phase 1 (Nested Project Scaffold) implemented and committed (`b9e3f5d`).

**BUG-139** (found live via `orient()`'s health check output): TREE.md had
degraded to 9 stray lines (missing header/footer/entire real structure),
containing only orphaned `.config.json.<random>.tmp` entries. Root cause:
`config.save()`'s atomic-write temp file (BUG-120) fired an `on_created`
event that added it to TREE.md, but the subsequent `os.replace()` never
produced a clean matching removal event -- tmp entries accumulated
forever. Separately, `config.json`'s own replace fired a delete-shaped
watcher event that reactively called `config.load()`, racing the OS
mid-replace and throwing a silently-swallowed `PermissionError`. Fixed:
`observer.py`'s `_skip_path()` was exact-match-only (glob entries like the
existing `"pytest-cache-files-*"` never actually worked at this layer,
only at `map.update()`'s own second-pass gate from BUG-125) -- now reuses
`map.py`'s glob-aware `_matches_skip()`. Added `.config.json.*.tmp` to
`config.json`'s `fs.skip_dirs`. Added `config.json` to the by-name skip
list in `_should_skip()` alongside TREE.md/Logbook.md. 4 new tests
(`test_observer.py::TestSkipPathGlobSupport`). `mocdem map` rebuilt
TREE.md cleanly (125 entries). Live-verified via a real `mocdem config
set` call: no stray tmp file, no permission noise.

**Step 37 Phase 1 (Nested Project Scaffold)** — `mocdem init <n>` now
scaffolds `Projects/<n>/<n_lower>/` instead of flat `Projects/<n>/`: outer
holds `.git`/`.mocdem`/`SESSION_BRIEF.md`/`bugs.json`/`heartbeat.json`/
`docs/development/roadmap/`, inner holds everything manifest-scaffolded
(`src/`, `pyproject.toml`, `conftest.py`, `src/devtools/**`). Key pieces:
- `project_manifest.py`: new `content_root(project_path)` resolver --
  reads `.mocdem`'s `inner_dir`, falls back to `project_path` itself for
  flat/legacy (pre-Step-37 or unmigrated) projects. `write()` extended
  with `schema_version`/`inner_dir`/`push_scope`/`git_identity`,
  backward-compatible (`schema_version` 0 for flat writes -- existing
  projects' `.mocdem` files are untouched until migrated).
- `init.py`: outer `project_path` always created by `run()` itself now;
  `_run_scaffold` creates the tool's own directory (e.g. `uv init`) AT
  `inner_path` by substituting `{project_name}` with `inner_dir`'s name
  when `creates_dir` is set. New `_is_outer_path()`/`_OUTER_ALLOWLIST`
  splits `_scaffold_project_systems` entries between outer and inner --
  confirmed against **Companion's actual on-disk layout** (`src/devtools`
  sits inside `src/` alongside real product source) before assuming the
  split.
- **Real correctness bug found+fixed along the way:** devtools'
  `DEFAULT_STORE` path climb (`bugs.json`/`heartbeat.json` lookup from
  `src/devtools/{bugs,heartbeat}/*.py`) was `parents[3]`, correct for the
  old flat layout but wrong once `bugs.json`/`heartbeat.json` are outer
  while devtools source is inner, one level deeper. Fixed to `parents[4]`
  in both `devtools_templates/python/{bugs,heartbeat}/*.py` and the
  actual-use embedded copy inside `Tools/manifests/project-types/python.json`.
- `sync.py`: fixed a **real breakage this surfaced** -- `sync.py` called
  `_scaffold_project_systems()` with the old 3-arg signature (would have
  raised `TypeError` on every `mocdem sync` run). Now resolves
  `content_root` and passes it correctly; `_sync_project()` runs the sync
  command in `content_root`, not always `project_path`.
- `run.py`: wired `content_root()` into the main `run()` path and
  `_run_with_override()` so entry-point finding and subprocess execution
  target the right directory for both flat and nested projects.
- 7 new end-to-end tests (`test_init.py::TestNestedScaffoldEndToEnd`)
  covering the full `init.run()` flow. ~15 existing test call sites
  updated for new signatures.

Full suite: **1328 passed, 3 skipped**. `ruff check .`: all checks
passed. `mocdem contract`: 0 violations (Portable/Secure/Agnostic).

**KNOWN GAP, flagged not silently left:** `scan.py`, `status.py`,
`doctor.py`, `project_cmds.py`, `clean.py`, `cd.py`, and `verify.py`'s
(currently dead, mismatched-key) runtime-check section all still resolve
a project's path as `projects_dir/name` directly rather than through
`project_manifest.content_root()`. Lower risk than sync/run/verify's core
path (mostly diagnostic/read-only -- worst case under-reports on a nested
project rather than corrupts anything) but still needs the same wiring
before Step 37 can be called safe across the whole CLI. This is also a
genuine gap in the roadmap step file itself (`step-37-nested-project-
scaffold-and-scoped-push.md`'s own Phase 1 definition never mentioned
this ripple effect) -- worth a note in that file before Phase 2 begins.

**Next action:** Sensei to decide: (a) close the content_root() gap in
the remaining 6-7 files first, (b) proceed to Step 37 Phase 2 (migration
engine: `mocdem init <n> --fix` / `mocdem project upgrade`) with the gap
tracked as a follow-up, or (c) something else. Step file:
`Docs\development\roadmap\step-37-nested-project-scaffold-and-scoped-push.md`
(still says "New `mocdem project` Typer sub-app" for Phase 2, which is
stale/wrong per a prior session's note -- needs correcting to "extend the
existing `project_app`/`project_cmds.py`" before Phase 2 implementation
begins).

---

**Update (2026-07-11):** Step 36 (POSIX Portability & Full Bug Sweep)
Phases 1-2 complete and committed. Session opened by discovering ~15 files
of genuinely verified prior-session work sitting uncommitted (BUG-117/
119/120/121/112, Step 35) -- committed separately first (7e930a2) so
nothing was at risk of loss; BUG-117 was found already-fixed in that diff
and marked accordingly.

Phase 1 (572b8bf / cea405b): BUG-133 (root cause: export.py's scaffold
manifest filter bundled the entire Tools/manifests/ dir instead of
mandatory-only), BUG-131 (symptom: restore() now intersects against the
snapshot's captured config.json tools section), BUG-128 (TREE.md excluded
from scaffolds, always native-regenerated), BUG-129 (scoop-bucket excluded
as a source entirely on non-Windows -- confirmed live that patching just
the bin field was insufficient), BUG-132 (stale cross-platform tool
entries scrubbed post-extraction). BUG-111/116 confirmed already fully
implemented from Step 35 -- no code needed, moved to Phase 5 verify-only.

Phase 2 (6832967 / 9eec069): BUG-115 (Sensei chose option (a) -- sudo -n
chattr fallback, non-interactive flag mandatory), BUG-134 (jail.py now
sources icacls/chattr terminology from the active SecurityProvider instead
of hardcoding "icacls"), BUG-130 (proxy.py's GIT_SSH_COMMAND ssh-binary
resolution now branches POSIX via shutil.which instead of a Git-for-
Windows-only path derivation), BUG-118 (elevated.verify_password() +
`mocdem elevated-password verify` -- elevated.py itself is software-write-
blocked for any agent regardless of jail lock state, so Sensei applied
this one manually via a staged-file handoff, same pattern as BUG-103/122).

Jail is currently UNLOCKED (Sensei unlocked it for the elevated.py edit).
Deliberately left unlocked through the rest of Step 36 -- BUG-136 (Phase 4)
needs its own deliberate stop-then-lock repro anyway, so one final lock
pass at the end covers both. `mocdem contract`'s 3 current SECURE
violations (jail.json/elevated.py unlocked) are expected and not a
regression.

Several DevMCP server hangs this session were confirmed by Sensei to be
wifi-related, not BUG-136 recurrences -- noted and dismissed, not logged
as new BUG-136 data points.

Full suite: 1296 passed, 3 skipped, 1 expected environmental failure
(test_verify.py's contract check correctly reflects the unlocked jail).
Ruff: all checks passed.

Next: Phase 3 (test-suite POSIX portability: BUG-114 fixable now,
BUG-126/127 need a live VM traceback, not code yet), then Phase 4
(BUG-117 already fixed this session, BUG-125, BUG-136), then Phase 5
(Fedora VM live verification -- needs Sensei).
Step file: `Docs\development\roadmap\step-36-posix-portability-and-bug-sweep.md`

**Update (2026-07-11, continued):** Step 36 Phases 1-4a complete and
committed. Phase 4's last item, BUG-136, is now root-caused (see below) --
a real, live-tested finding that changes its fix from "timing/race
around restart" to "icacls-deny structurally blocks reads on Windows,
full stop." Implementation of that fix has NOT started yet as of this
update.

**Phase 3 (4ecdb5b / fed3cd8):** BUG-114 fixed (test_contract.py's
_fake_cfg defaulted root to a hardcoded "C:\\MoC-DEM" literal unrelated to
the real tmp_path files were written under -- relative_to() only worked
by coincidence because this machine's pytest tmp_path happens to nest
under C:\MoC-DEM; broke immediately on POSIX). BUG-126/127 deliberately
left uncoded -- still need a live Fedora VM traceback, not written yet.
Also salvaged a second batch of genuinely-verified-but-uncommitted prior
work at the ROOT level (not CLI): BUG-103/122/123 in Projects/DevMCP
(264f6ac) -- same "real work sitting only in the working tree" risk
pattern as the CLI discovery at the start of Phase 1, unrelated to Step
36's own scope but salvaged for the same reason.

**Phase 4a (87a51d5 / c70ddad):** BUG-125 fixed -- map.py's skip_dirs/
skip_contents matching was exact-name-only, so no config entry could ever
catch pytest's own randomly-suffixed lock dirs ("pytest-cache-files-
<hash>", fresh hash every run). Added glob support (_matches_skip, fnmatch
for entries containing glob metacharacters, plain exact-match otherwise) to BOTH the
full-rebuild walk AND the surgical update() path the filesystem watcher
fires live -- the watcher runs independently of a full rebuild and was
still churning TREE.md with add/delete noise for these dirs even after
fixing _walk() alone.

**BUG-136 investigation (this update) -- ROOT CAUSE FOUND, fix not yet
implemented:**

Original bug description (a hang when locking coincided with a server
restart) turned out to be the wrong framing entirely. Live-tested this
session, with the jail server itself as the test subject:

1. Sensei did the deliberate repro: fully stopped DevMCP, ran `mocdem
   jail lock` while stopped (so nothing held mcp_server.py open), then
   tried to start the server back up. **The server failed to connect.**
2. This matched something Sensei recalled from before: icacls, even with
   only nominal write/append/delete rights (WD,AD,WEA,D,DC -- no read
   bits on paper), blocks READS too, in practice, at the OS level.
3. Verified live, empirically, against elevated.py (which was sitting
   icacls+attrib-locked at the time) via run_python_inline:
   - `os.access(path, os.R_OK)` → **True** (nominal permission bits say
     readable)
   - `path.read_text()` → **PermissionError: Permission denied** (the
     real CreateFile-level check disagrees with os.access entirely)
   - Control test on jail.json (attrib-only, no icacls): read succeeds,
     AND write is still correctly blocked -- confirming attrib +R alone
     is fully sufficient for write protection, no icacls needed for that.
   - Control test on elevated.py: write correctly blocked (as expected
     either way).

**Conclusion: this is BUG-47 recurring on a second file.** BUG-47 already
established and fixed this exact defect for jail.json (attrib-only,
icacls never applied, specifically because jail.json needs to stay
readable). The false assumption baked into jail.py's original design was
that mcp_server.py and elevated.py were "safe to icacls-lock" because
they're "Python source loaded once at process start and never re-read
after" -- true for elevated.py's *normal* runtime read pattern, but false
the moment anything (a server restart, an edit, this exact investigation)
needs to read them again. icacls-deny in this environment functions as a
read+write block regardless of which rights are nominally listed, which
means it is only safe on a file NOTHING ever reads at runtime -- and none
of the three root-of-trust files qualify. jail.json is read constantly;
mcp_server.py is read at every server start; elevated.py is read on every
elevated call.

**Decision (discussed and agreed with Sensei this session):**
- Drop icacls entirely from jail.py's lock()/unlock() -- Windows becomes
  attrib-only for all three root-of-trust files, matching BUG-47's
  jail.json treatment exactly. This is a real, deliberate reduction in
  Windows lock strength (attrib is trivially reversible by the file's own
  owner) -- accepted because icacls was never actually delivering
  meaningful extra protection: it wasn't stopping a determined local user
  (who could already just re-lock/unlock), and it was actively breaking
  the ability to read/restart. Giving up a protection that didn't
  functionally exist, in exchange for a system whose own lock mechanism
  can't brick itself, is a straightforward trade.
- Do NOT drop POSIX's chattr in the name of cross-platform symmetry --
  considered and explicitly rejected this session. chattr +i has no
  analogous read-blocking defect (verified against its actual documented
  behavior: kernel-enforced immutable bit blocks writes/renames/deletes,
  reads unaffected) and is strictly stronger than attrib (blocks root
  too, not just the owner). Dropping a working mechanism because a
  different, broken mechanism on a different platform needs to go would
  be matching platforms for symmetry's own sake, not for a real reason.
  BUG-115's sudo -n fallback remains the caveat: the strong POSIX tier
  only actually engages when passwordless sudo for chattr is configured;
  when it isn't, POSIX degrades to chmod-only, roughly attrib-equivalent.
  That's an accepted, honest asymmetry -- each platform gets the
  strongest protection it can actually deliver, which is exactly what the
  SecurityProvider abstraction (BUG-113/134) exists to allow.
- W010-W012 and contract.py's SECURE check need a matching update: report
  attrib-only as the correct, complete locked state on Windows (not a
  degraded WARN-worthy state) -- the checks are currently wrong, not the
  lock. This is a natural extension of BUG-134's "stop hardcoding one
  platform's terminology/assumptions" principle to the check layer, not
  just the lock layer.
- One evidence gap acknowledged, not closed: whether some OTHER icacls
  deny-rights combination (narrower than WD,AD,WEA,D,DC) might block
  writes without blocking reads was discussed but not tested -- icacls is
  blacklisted from agent tool access entirely (elevated-only), and
  Sensei/Claude agreed the fix should proceed without spending further
  time isolating that variable. If a narrower rule is ever found to work,
  reintroducing a scoped icacls option later is not foreclosed by this
  fix; nothing about going attrib-only now is irreversible.

**Where we are in Step 36 exactly, right now:**
- Phases 1, 2, 3, 4a: DONE, committed, all verified on Windows host.
- Phase 4b (BUG-136 fix): root-caused and decided, NOT YET IMPLEMENTED.
  Next action is writing the attrib-only fix into jail.py + the check-
  layer update described above.
- Phase 4 also still owes: staging BUG-136's fix via the established
  staged-file handoff if it touches mcp_server.py itself (it may not --
  the fix is mostly in jail.py/check.py/contract.py, all agent-writable;
  only verify staging is needed if mcp_server.py's own code changes).
- Phase 5 (Fedora VM live verification): not started, needs Sensei.
- Jail lock state right now: jail.json locked (attrib), elevated.py
  locked (icacls+attrib -- will change to attrib-only once BUG-136's fix
  lands), mcp_server.py unlocked (from the repro test).
- BUG-126/127 remain deliberately uncoded pending Phase 5's VM traceback.

Step file: `Docs\development\roadmap\step-36-posix-portability-and-bug-sweep.md`
(NOTE: the step file's original BUG-136 fix_direction section, written
before this investigation, is now superseded by the finding above --
needs updating to match before Phase 5, not urgent before that.)

**Update (2026-07-08):** BUG-119 and BUG-120 fixed and verified this
session (both were pending items from the 2026-07-08 interrupted session's
heartbeat). BUG-119's fix (python.json scaffold.files declares src/main.py;
CLI/tests/test_init.py's TestBug119PythonEntrypointScaffolded) was already
present in the codebase from that interrupted session but never verified or
marked -- confirmed passing this session and marked fixed.

BUG-120 needed a real fix. Root cause: `config.save()` in `config.py` wrote
config.json in-place (open("w") + json.dump()), truncating the file before
rewriting it. During `mocdem init`, the background filesystem watcher thread
fires on_created for every scaffolded file, and each handler calls
map.update() -> config.load(); observer.record() also calls config.load()
first thing. A concurrent load() during save()'s truncation window could
read a partial JSON body and raise JSONDecodeError -- misreported as an
observer/Logbook write failure and repeated on_created errors, one per
subsequent file event in the same scaffold run. Fixed: config.save() now
writes to a temp file in the same directory then atomically renames it onto
config.json via os.replace(), with retry-with-backoff around the replace
itself (Windows can transiently deny it if a reader's handle exists at the
exact rename instant -- confirmed this was a real risk via a concurrent
read/write stress test before adding the retry). Added
CLI/tests/test_config.py (8 tests: round-trip, no leftover temp files,
os.replace used not in-place truncation, same-directory temp file, failed
write doesn't corrupt existing config.json, transient PermissionError
retried, permanent PermissionError raised cleanly with cleanup, and a real
concurrent writer+reader pair that must never see a JSONDecodeError).

Two local DevMCP server hangs occurred mid-session (matches the known
BUG-103 pattern -- orphaned python.exe/uv.exe from spawns); both resolved
by Sensei restarting the server, no data lost, file state re-verified
before resuming each time.

Verified: full suite 1252 passed, 3 skipped, 0 failed (no flaky
thread-exception warnings on the final run). `ruff check .`: all checks
passed. `mocdem contract`: all checks passed (Portable/Secure/Agnostic, 0
violations). Both bugs marked fixed in Bugs.json.

**Next action:** Resume the still-pending items from before this session:
(1) Step 35 docs (`Docs/commands/export.md`, `Docs/installation.md` --
per-platform launcher set, `.desktop`/`.command` artifacts, `--with-history`
flag); (2) Step 35 live-verification, Windows leg + Fedora VM leg (needs
`mocdem jail unlock`, interactive/elevated -- needs Sensei); (3) only after
both legs pass, mark BUG-111 and BUG-116 fixed; (4) live-verify BUG-121's
fix on the Fedora VM against a real PARTIAL chattr-lock state. Session
closed cleanly.

---

**Update (2026-07-07, later):** BUG-121 fixed (Windows-host unit-verified;
live Fedora VM re-verification against a real PARTIAL chattr-lock state
still owed before this can be called fully closed, per this project's own
standing lesson). Root cause: `check.py`'s `_check_file_acl_locked()` -- used
for W011/W012 -- treated `has_deny_write()` OR `has_readonly()` as a full
PASS, silently upgrading an attrib-only/chmod-only partial lock to green
even when `mocdem jail lock` had just reported that same file as PARTIAL
(chattr/icacls failed) in the same session. Added `_check_dual_layer_locked()`
in `check.py`, used only for W011 (mcp_server.py) and W012 (elevated.py) --
requires BOTH layers for `ok=True`, returns an explicit "only PARTIALLY
locked" detail (renders as WARN, not PASS) when just the weaker layer is
present. W010 (jail.json) deliberately untouched -- attrib-only is the
correct fully-locked state for that one file by design (BUG-47). Added 7
regression tests to `test_check.py` covering full/partial/none/missing/
no-provider states plus an end-to-end `check.run()` assertion that a
partial-lock detail reaches the printed table without a false "ACL-locked
[OK]". Full suite: 1218 passed, 3 skipped, 0 failed. `ruff check .`: all
checks passed. Marked fixed in Bugs.json.

**Next action:** Live-verify BUG-121's fix on the Fedora VM (re-run `mocdem
jail lock` to reproduce the real PARTIAL chattr state, confirm `mocdem
check` now shows W011/W012 as WARN with the partial-lock detail, not PASS)
before treating it as fully closed. Then continue down the priority order
from earlier this session: BUG-119 (init doesn't create src/main.py),
BUG-120 (Observer JSON decode error during init), BUG-112 (needs Sensei's
clean-scaffold vs. continuity-snapshot product call), then Step 35
(Docs/development/roadmap/step-35-generative-platform-pipeline.md, not yet
started). BUG-115 (POSIX chattr gap itself) and BUG-122 (DevMCP str_replace
false "File not found" on this file) remain open, lower priority.

---

**Update (2026-07-07, latest):** Mixed verification + bug-hygiene + roadmap-planning
session. No implementation code written yet for BUG-111 -- see Step 35 below.

- **BUG-110 marked FIXED** (was `needs_verification`). Pushed a genuinely
  fresh APE scaffold (built after `mocdem jail unlock`) to the fedora VM via
  the paramiko pattern, had Sensei extract + run it manually (`source
  ./startdev.sh`, `mocdem check` -- 13/13 passed). Pulled config.json/
  jail.json back off the VM and confirmed: zero real backslash path
  separators (the only 4 remaining are \u2014 em-dash escapes in prose,
  not paths), tools.python/uv/git.exe all Linux-shaped
  (cpython-3.12.13-linux-x86_64-gnu, not windows-x86_64-none) and
  confirmed to exist on disk via remote test -f. This closes BUG-110 for
  real per the project's own live-verification standard.
- **BUG-115 and BUG-111 reconfirmed live** via a user-pasted terminal
  transcript from a second fresh fedora install (mocdem jail lock showed
  PARTIAL for elevated.py/mcp_server.py -- chattr "Operation not permitted"
  on both; mocdem check's W000 still WARNs unconditionally on winget with
  a PowerShell-only remediation hint). Neither fixed yet.
- **Four new bugs filed** from the same transcript + a live elevated-auth
  incident:
  - **BUG-118** (LOW) -- no non-destructive way to verify the elevated
    password without triggering a real elevated action. Context: Sensei's
    elevated auth started failing repeatedly after a reset (worked once
    immediately post-reset, then failed on every subsequent attempt with
    the same password). Traced the storage/read code path in elevated.py
    end to end -- secrets/elevated_auth.json is only ever written by
    setup/change/reset, elevated.log showed no unexpected writes between
    the successful and failed attempts, hash on disk was a well-formed
    stable SHA-256. Concluded it was input-capture-level (paste vs. typed
    mismatch, likely an invisible character from clipboard), not a storage
    bug -- confirmed when Sensei reset to a simple, manually-typed password
    and auth started working consistently. BUG-118 tracks adding a
    mocdem elevated-password verify dry-run command so this class of
    issue is diagnosable in one step next time instead of multiple lockout
    cycles.
  - **BUG-119** (MEDIUM) -- mocdem init <name> (Python scaffold) never
    creates src/main.py, so mocdem run <name> fails immediately on a
    brand-new project with a raw FileNotFoundError. Reproduced live on the
    VM (mocdem init mock -> mocdem run mock -> crash).
  - **BUG-120** (MEDIUM) -- Observer threw a JSON decode error
    ("Expecting ':' delimiter: line 213 column 11") trying to write
    Logbook.md during mocdem init mock, then repeated the same error on
    every subsequent fs on_created event in the same operation. Likely
    means the whole init operation went unlogged; cause (what's being
    mis-parsed as JSON) not yet isolated.
  - **BUG-121** (MEDIUM) -- sharper than BUG-115 itself: mocdem check
    reported W011/W012 as PASS immediately after jail lock had explicitly
    reported those exact same two files as PARTIAL (attrib-only, chattr
    failed). The check only verifies the weak attrib layer and silently
    upgrades a partial lock to a green checkmark -- a security check that
    misreports coverage, worse than the underlying POSIX gap.
  - **BUG-122** (LOW) -- DevMCP's own str_replace tool returned "File not
    found" for SESSION_BRIEF.md even though the file demonstrably exists
    and is writable (append_to_file and search_and_replace both worked on
    it immediately after). Worked around with search_and_replace for this
    session's SESSION_BRIEF update. Not yet isolated whether this is
    path-length, file-size (this file is large), or something else
    file-specific -- needs repro on a smaller file to narrow down.
- **BUG-111 decision + Step 35 roadmap file created, no implementation yet.**
  Asked Sensei whether to apply BUG-111's on-file quick-patch (subtractive
  filtering at extraction time) or the full generative-pipeline redesign
  Sensei had already scoped as the correct root-cause fix in an earlier
  session's note on the bug. Sensei chose the full redesign, and asked for
  a roadmap step file before any implementation (per this project's own
  ai_context.agent_rules convention). Wrote
  Docs/development/roadmap/step-35-generative-platform-pipeline.md:
  resolves target platform once in install.py (extraction time, not
  export time -- the APE .com is one universal archive per Step 34's own
  design, so filtering can't happen at export), gates all launcher-file
  writes through a single per-platform table, adds BUG-116's missing
  .desktop/.command launchers on the same mechanism, and gives W000's
  winget check a clean platform-gated skip matching W010-W012's existing
  pattern. Closes BUG-111 and BUG-116 fully; explicitly does NOT close
  BUG-112 (separate product-intent decision still needed from Sensei).
  Full phase breakdown, files-to-touch, and a two-leg (Windows host + fedora
  VM) live-verification plan are in the step file itself -- not duplicated
  here per the "don't put implementation detail in SESSION_BRIEF" rule.

**Next action:** Read Docs/development/roadmap/step-35-generative-platform-pipeline.md
first, then implement it phase by phase. After Step 35's two-leg live
verification passes, mark BUG-111 and BUG-116 fixed. Still separately open
and untouched this session: BUG-112 (needs Sensei's clean-scaffold vs.
continuity-snapshot product call), BUG-115 (POSIX chattr gap itself --
Step 35 does not fix this, it's tracked independently), BUG-121, BUG-119,
BUG-120, BUG-122.

---

**Update (2026-07-06, later):** No code changes this session -- pure
verification/bug-hygiene pass off a user-pasted terminal transcript from the
fresh fedora install at /home/sensei/MoC-DEM (the same clean extraction
BUG-110 was verified against). Findings:
- Confirmed BUG-110's fixed status is solid (already marked fixed with a
  good note from the prior pass -- no action needed).
- **BUG-115 filed** (MEDIUM, new): `mocdem jail lock` on this VM locked
  jail.json fine (attrib-only) but PARTIAL on elevated.py and mcp_server.py
  -- chattr failed with "Operation not permitted" for both. Root-of-trust
  files remain effectively unlocked on POSIX even after a successful,
  authenticated jail lock run. Not fixed yet.
- **BUG-111 reconfirmed** (already open): W000 winget check still fires
  unconditionally on this fresh Linux install with a PowerShell-only
  remediation hint. Second independent live confirmation logged on the bug.
- **BUG-112 reconfirmed** (already open): the same fresh install still
  carries the host's Logbook.md (11.6MB), full SESSION_BRIEF.md history, and
  Windows-oriented config.json fields (projects list, manifest_sources,
  tool_aliases). Second independent live confirmation logged on the bug.
- Also noted but not yet filed as a standalone bug: `mocdem verify cli` on
  this VM showed 26 pytest failures + contract-suite violations (3, then 1
  after the partial jail lock) -- cause not yet diagnosed, no failing-test
  detail was available this session. A watchdog `inotify_buffer` KeyError
  crash during the test run was also observed (background thread, likely a
  stale-watch-on-removed-tmpdir issue, not confirmed to affect test results).
  Flagged for next session -- get the actual failing-test list before filing.

Per explicit instruction this session: no fixes were made. All four bugs
(BUG-111, BUG-112, BUG-115, plus the unfiled 26-failure/contract-violation
item) are left open for a future session to pick up. Session closed cleanly.

**Next action:** Next session should (a) get the actual pytest failure
names + `mocdem contract` violation detail from this fresh Linux install to
either file a precise new bug or confirm they're transport artifacts (same
pattern as the old BUG-94/95/96 cluster), then (b) work through BUG-111,
BUG-112, BUG-115 in whatever priority Sensei sets -- none started.

---

**Update (2026-07-06):** BUG-113 genuinely live-verified this session (it
was marked fixed on 2026-07-05 based on Windows-host mocked tests only --
that was premature per this project's own standing lesson). Fedora VM was
already booted; pushed the changed source files (contract.py,
security_provider.py, and the three touched test files) directly into the
existing stale extraction at /home/sensei/MoC-DEM-test and ran
tests/test_security_provider.py for real on Linux: **47/47 passed, not
mocked.** Also confirmed live that `mocdem contract`'s check_secure()
degrades cleanly under the real POSIX provider instead of crashing.
Committed (4a0eb7a) and pushed to origin.

Running the full suite live on the VM surfaced two things that are NOT
BUG-113 regressions:
- **BUG-114 filed** (LOW): tests/test_contract.py's TestCheckPortable/
  TestCheckAgnostic fixtures hardcode a Windows-literal root path, so
  Path.relative_to() throws on real POSIX tmp_path files -- a test-fixture
  portability gap, unrelated to contract.py's actual production logic.
- test_install_py.py's new BUG-110 tests failed on the VM purely because
  Setup/install.py itself was never pushed this session (only CLI/ files
  were) -- the VM's install.py predates the BUG-110 fix. Not a real bug,
  just an incomplete push; noted so the next session doesn't re-investigate it.

**BUG-110 still cannot be verified live.** The existing fedora extraction
predates the BUG-110 fix entirely -- its config.json permanently has the
pre-fix backslash corruption baked in from the original install run, so
re-running tests against it proves nothing either way. Verifying BUG-110
for real requires a **fresh install run** with the current install.py:
build a new .com via `mocdem export scaffold --ape` (requires `mocdem jail
unlock` first -- elevated, interactive, needs Sensei), push it to the VM,
extract to a clean location, then check config.json for surviving
backslashes / working tool exe paths. Not started -- awaiting jail unlock.

**Next action:** Sensei to run `mocdem jail unlock` (elevated/interactive)
so a fresh APE scaffold can be built and live-tested on the VM for BUG-110.
Once that's done: build .com, push, extract fresh, verify, re-lock jail,
mark BUG-110 fixed. Then BUG-111 (platform-aware export filtering, still
open) and BUG-112 (host dev-history leak into scaffolds, still needs a
product-intent decision from Sensei) remain.

---

**Session close (2026-07-05, clean end):** Confirmed via `get_bug("BUG-110")`
that the fix described just below is real and committed (e96d826, 1189
passed). No further code changes made this closing pass — just verified
state and closing cleanly so the next session can resume without
re-deriving context. **Resume here next session:**
1. BUG-110 is `needs_verification`, not `fixed` — it was originally
   confirmed broken via a live fedora VM run, so per this project's own
   standing lesson it must be re-confirmed fixed the same way (live VM
   re-run), not just via the Windows-host unit tests already passing.
   Sensei needs to boot the fedora VM again for this.
2. One pre-existing unrelated test failure noted in the same fix commit:
   the contract SECURE check fails because jail.json/elevated.py are
   currently unlocked on this host — a separate elevated-auth/lock-state
   item, not part of BUG-110. Worth a `mocdem jail lock` pass (elevated,
   interactive) when convenient.
3. Still open, not yet started: BUG-111 (no platform-aware export
   filtering) and BUG-113 (security_provider has no POSIX implementation
   — crashes `verify cli`/`contract` on Linux). Priority order between
   these two not yet decided with the user.

**Update (2026-07-05, this session):** BUG-110 moved open -> needs_verification.
Discovered the fix (normalize_path_separators + _update_config_tool_paths)
was already written in Setup/install.py from the interrupted session but
uncommitted and untested. Added 16 regression tests, full suite green
(1189 passed, 1 pre-existing unrelated failure), committed e96d826.
NOT closing BUG-110 yet -- needs a live fedora VM re-run to confirm fixed,
same as it was originally confirmed broken live. Also found in this
session: BUG-113 (security_provider has no POSIX implementation, crashes
`verify cli`/`contract` on Linux) and a currently-unlocked jail.json/
elevated.py on this host (pre-existing, needs `mocdem jail lock` --
elevated/interactive, not run automatically). Next action: Sensei boots
the fedora VM again to re-run the installer and confirm BUG-110's fix
holds live; then decide BUG-111/112/113 order.

**Update (2026-07-08, later):** Step 35 status correction — the previous
entry below said "Not started (roadmap file written this session, zero
implementation yet)." That was stale. On resuming Step 35 this session,
`Setup/install.py` and `CLI/src/mocdem/check.py` already had the **full**
Step 35 implementation on disk (PLATFORM_ONLY_FILES gating at extraction
time, `generate_linux_desktop_file()`/`generate_macos_command_file()`,
W000's `platform.system() != "Windows"` clean-skip gate) — plus full
regression test coverage in `test_install_py.py` and `test_check.py`. None
of this had been logged or verified. Likely landed during an earlier
untracked/interrupted session.

This session: ran full verification — CLI suite **1252 passed, 3 skipped,
0 failed**; `ruff check .` clean; `mocdem contract` clean (0 violations).
Also found **BUG-112 was independently already fixed** (2026-07-08 00:12,
same day, separate from this session) with a real product-intent decision
implemented: `mocdem export scaffold` now defaults to clean-scaffold
(excludes host `Bugs.json`/`Logbook.md`/`SESSION_BRIEF.md`), with a new
`--with-history`/`--continuity` flag to opt back into the old
continuity-snapshot behavior. This also wasn't reflected in this file
before now.

Wrote Step 35's docs (the one genuinely-undone item): `Docs/commands/export.md`
(new `--ape` section with the per-platform launcher table, plus a
`--with-history`/`--continuity` section) and `Docs/installation.md` (new
"Linux / macOS (APE installer)" section). Note: hit a "File not found"
error while editing `export.md` — turned out to be the agent mistakenly
calling its own sandbox-local str_replace tool instead of DevMCP's jailed
one, not BUG-122. Corrected via DevMCP's `search_and_replace`; not a new
BUG-122 repro.

**Flagged, not touched:** BUG-121 is marked `fixed` in Bugs.json, but its
own `fixed_note` explicitly says the Fedora VM live-verification against a
real PARTIAL chattr-lock state is still owed — this contradicts the
project's own standing "fixed requires live verification on the real
target platform" lesson (same class as BUG-110/BUG-113's precedent). Left
as-is rather than unilaterally reopened; flagging for Sensei's call.

**Next action:** Step 35 is code-complete, test-complete, and doc-complete.
The only remaining item is the **live verification pass** from the step
file's own plan — needs Sensei for the interactive/elevated parts:
1. Windows host: `mocdem jail unlock` (elevated/interactive), then
   `mocdem export scaffold --ape`, extract to a jail temp root, confirm
   `startdev.ps1`/`MoC-DEM.bat` present, no `startdev.sh`/`.desktop`/`.command`.
2. Fedora VM (boot required — elevated/interactive): push the same `.com`,
   extract to a clean location, confirm `startdev.sh` + `MoC-DEM.desktop`
   present, zero `.ps1`/`.bat` files. Run `mocdem check`, confirm W000
   shows a clean SKIP row (not a WARN with PowerShell hint).
3. Only after both legs pass: mark BUG-111 and BUG-116 fixed with the
   live-verification note (matching the BUG-110 precedent).
4. While the VM is up: also live-verify BUG-121's fix against a real
   PARTIAL chattr-lock state (re-run `mocdem jail lock` on the VM, confirm
   `mocdem check` now shows W011/W012 as WARN with the partial-lock detail).
   Sensei should decide whether BUG-121 stays "fixed" or gets reopened to
   `needs_verification` in the meantime — not changed unilaterally this session.

---

# SESSION_BRIEF
> Update the LIVE section before ending every session. Static sections never change.
> **SESSION LIMIT RULE — mandatory for all agents:**
> Claude has a context/token limit per session. Long sessions can be cut off mid-response with no warning.
> To protect against lost work, agents MUST update the LIVE section of this file after every completed
> step — not just at end of session. "Completed step" means: file written + tests passing.
> If a session ends mid-step, the next agent reads this file and the active step file, sees exactly
> where things stopped, and picks up cleanly. Never leave the LIVE section stale while work is in progress.

---

## STATIC USER — Who you are working with

> Fill this in during your first session. It never changes once set.
> Agents read this to understand how to communicate with and teach the user.

**Background:** _(e.g. beginner, self-taught, professional background)_

**Goal:** _(What the user wants to achieve with MoC-DEM)_

**Topics in progress (priority order):** _(list languages/skills being learned)_

**Levels:**
- _(topic)_: _(level — e.g. beginner, basic, comfortable)_

**How to work with this user:**
- _(communication preferences, teaching style, assumptions to never make)_

---

## STATIC — What this environment is

**MoC-DEM** (Mvrder of Crows Development Environment Manager)
Fully portable, self-contained dev environment. Nothing touches the Windows system —
all tools, projects, and runtimes live inside the jail.

**Orientation (read in this order):**
1. This file — current task and last known state
2. Active step file (see LIVE section) — full detail for the current task only
3. `TREE.md` — live directory structure
4. `config.json` — all paths, rules, and agent instructions

**Key rules:**
- All paths resolve from `config.paths` — never hardcode
- Elevated commands go through `mocdem elevated` — never bypass
- Every meaningful action appends to `Logbook.md`
- Never write outside `config["paths"]["root"]` except `allowed_outside_jail` in config
- Run `mocdem check` before starting any work
- Update the LIVE section before ending every session
- Do NOT read the full roadmap — only read the active step file

**CLI:** `mocdem <command>` — see `config.ai_context.agent_rules` for full rules
**MCP server:** `Projects\DevMCP\mcp_server.py` — jail enforced

---

## STATIC — MoC-DEM architectural contract (mandatory for all agents)

MoC-DEM has three founding properties. Every line of code, every config key,
every manifest file must honour all three. Violating any one of them is a bug,
not a style choice.

### 1. Portable
Runs identically from any path on any Windows machine. No hardcoded paths
anywhere. All paths resolve from `config["paths"]["root"]` at runtime.
The system can be moved to `D:\Work\MoC-DEM` or `E:\MyDev` and work without
any changes.

### 2. Secure
All activity stays within the jail (`config["paths"]["root"]`). No tool,
project, manifest, or config key may reference a path outside the jail except
entries explicitly listed in `config["allowed_outside_jail"]`. Elevated
operations require explicit auth through `mocdem elevated`. The jail is
enforced by `mcp_server.py` and `jail.json`.

### 3. Agnostic
**The system has zero knowledge of any specific technology until the user
introduces it.**

This is the hardest property and the one most easily broken. It means:

- No Python file in `CLI/src/mocdem/` may contain technology names
  (`node`, `npm`, `python`, `uv`, `go`, `rust`, `expo`, etc.) in logic
  branches, function names, fallback lists, or default values.
- No key in `config.json` may encode technology-specific knowledge
  (layout dirs for a specific language, template paths for a specific runtime).
- No manifest may ship with MoC-DEM at install time. The
  `Tools/manifests/project-types/` directory starts empty.

**How technology knowledge enters the system — the only correct path:**
1. User runs `mocdem install <tool>` — tool is downloaded and installed
2. `mocdem learn <tool>` runs automatically — calls the configured local LLM
   (Ollama by default, custom provider optional), generates a fully populated
   project-type manifest, validates it, saves to `Tools/manifests/project-types/<type>.json`
3. From that point, all engine operations (scan, sync, clean, init, check)
   read from that manifest — no hardcoded knowledge anywhere
4. A user who never installs a tool has no manifest for it. The engine
   never references that technology in any file it touches.

**The manifest is the plugin. The CLI is the neutral engine.**
The engine reads manifests and acts on what it finds. It does not contain
manifest content. Ever.

---

**Active step:** Step 36 — POSIX Portability & Full Bug Sweep. Step file
written this session with exact code-level fixes for 16 open bugs, grouped
into 5 phases (root-cause pairs first, mechanical phases before the
VM-only phase). BUG-111/116 confirmed already implemented on disk (Step 35
work — PLATFORM_ONLY_FILES in install.py L255-274, generate_linux_desktop_file()
wired at L1017-1021, W000 skip gate in check.py L424-458) — moved to
Phase 5 verify-only, no code needed. BUG-126/127 deliberately left
un-coded pending a live VM traceback (writing a guessed fix for an unseen
error is the BUG-69 failure mode). BUG-115 deliberately left as a flagged
policy decision (sudo vs. honest WARN) for Sensei, not a code gap.
Zero implementation started yet — next session begins Phase 1
(BUG-133/131 root-cause pair in export.py/snapshot.py).
Step file: `Docs\development\roadmap\step-36-posix-portability-and-bug-sweep.md`

**Superseded:** Step 35 — Generative Per-Target Platform Pipeline. Its own
code/tests/docs are complete (see 2026-07-08 update below); its remaining
live-verification items are now folded into Step 36 Phase 5 rather than
tracked separately.
Step file: `Docs\development\roadmap\step-35-generative-platform-pipeline.md`

**Prior active step:** Step 34 — APE Cross-Platform Installer. Phase 3
fedora VM leg succeeded end-to-end; BUG-96 (CRLF launcher bug) and BUG-110
(config.json path/tool-exe corruption on POSIX) both fixed and **live-verified**
on the VM (see 2026-07-07 update above for BUG-110's live-verification
detail). Step 34 is not being formally closed yet -- its own Phase 3
checklist still has the fedora-leg and BUG-96 mark-fixed boxes unticked in
the step file itself even though both are narratively done; Step 35 spun
off as its own step rather than folding into Step 34 because it's a larger,
separately-scoped redesign (per Sensei's own architecture reframing note on
BUG-111). BUG-113 (security_provider POSIX gap) is already fixed, live-
verified, and closed -- no longer a Step 34 blocker.
Step file: `Docs\development\roadmap\step-34-ape-cross-platform-installer.md`

**Last updated: 2026-07-05 (session continued after interruption, part 2).**

**BUG-113 filed this session (open, not yet fixed):** live fedora VM transcript
(user-pasted terminal output, not a DevMCP-driven run) showed `mocdem verify cli`
and `mocdem contract` both crash with an uncaught `NotImplementedError` from
`security_provider.get_provider()` -- there is no POSIX branch at all, only
`WindowsSecurityProvider`. Unlike `check.py`'s W010-W012 (which correctly
degrade to a WARN on non-Windows), `contract.py`'s `check_secure()` has no
such guard and the whole command dies. Not fixed yet.

**BUG-110 fixed this session (unit-verified on Windows host; NOT yet
re-verified live on the fedora VM -- that's the next real-environment check
needed before marking Phase 3 fully done):**
Root cause confirmed from the same VM transcript: `update_config_path()` in
`Setup/install.py` only swaps the literal root-token substring
(`C:\MoC-DEM` -> `/home/x/MoC-DEM-test`) -- it never touches the backslash
separator between the new root and whatever followed it, so
`"C:\MoC-DEM\Tools"` became `"/home/x/MoC-DEM-test\Tools"` (root correctly
forward-slashed, trailing `\Tools` untouched). This explained the VM's
`mocdem check` W001-W004 failures (python/uv/git/secrets-gitignore) and
`mocdem doctor`'s 0% health score, even though all three tools were
genuinely installed correctly per the install log.

Fix landed in `Setup/install.py`:
1. New `normalize_path_separators(root)` -- POSIX-only, called from
   `phase_extract()` right after the existing root-token rewrite. Walks
   `config.json`/`jail.json` as parsed JSON (not raw text) and replaces
   any remaining `\` with `/` in every string leaf. Safe because every
   string in that schema is a path, a URL, or descriptive text -- never a
   legitimate literal backslash. Deliberately does NOT touch
   `startdev.ps1`/`watcher_start.bat`/`claude_config_template.json`
   (Windows-only files never read on POSIX).
2. New `_update_config_tool_paths()` + `_find_managed_python()` -- after
   `phase_uv`/`phase_python`/`phase_git` actually resolve or install a
   tool, they now write the *real* resolved exe path back into
   `config.json`'s `tools.<tool>.exe` (and `managed_exe`/`managed_dir` for
   python) instead of leaving whatever a Windows-built export template
   guessed. This also fixes the platform-triple mismatch (e.g.
   `cpython-3.12.13-windows-x86_64-none` vs. the real
   `cpython-3.12.13-linux-x86_64-gnu` uv installs) -- pure separator
   normalization alone couldn't have fixed that part.

Verified this session: full CLI suite **1174 passed, 3 skipped, 0 failed**
(including all 35 pre-existing `test_install_py.py` tests, no regressions),
`ruff check .` clean. **Not yet done:** BUG-110's own fix_direction asked
for a dedicated regression test asserting zero backslashes survive in a
POSIX-target config.json and that tools.python/uv/git.exe resolve to files
that actually exist post-install -- this was in progress (about to read
`test_install_py.py` to match its mocking conventions for
`platform.system()`) when the local DevMCP server became unresponsive for
several minutes; picking back up here next session. BUG-110 is NOT marked
fixed in Bugs.json yet -- deliberately left open pending (a) the new
regression tests and (b) a live fedora VM re-run, per the standing lesson
in this file: a fix isn't verified until it's checked on the real target
platform, not just unit-tested on the dev host.

**Next action (session resumes here):**
1. Read `CLI/tests/test_install_py.py` to match existing conventions, add
   BUG-110 regression tests (backslash-free config.json on a simulated
   POSIX target; tools.python/uv/git.exe point at real files).
2. Re-run full suite + ruff; only then call `mark_bug_fixed("BUG-110", ...)`.
3. Live re-verification on the fedora VM is still owed before Phase 3 can
   be called done for BUG-110's part specifically (Windows-host unit tests
   are necessary but not sufficient per this project's own lesson).
4. Then move to BUG-113 (security_provider POSIX gap) and BUG-111
   (platform-aware export filtering) -- both still open, priority order
   not yet decided with the user.

**Last updated: 2026-07-05 (session continued after interruption).**
Sensei booted the fedora VM and ran the `.com` installer interactively — full
success: Python 3.12.13 (linux-x86_64-gnu) installed via uv, git identity
set, CLI + DevMCP `uv sync`'d. Confirms the whole POSIX bootstrap path.

**Real bug found + fixed (BUG-96, reopened then re-closed with actual
verification this time):** `source ./startdev.sh` failed on the VM with
`syntax error near unexpected token $'{\r''`. The 2026-06-30 "fix" only
verified the *generated* root startdev.sh (forced LF by install.py); it never
checked `CLI/ci/startdev.sh`, the committed logic file the wrapper sources —
that file had 209 CRLF line endings (Windows checkout, no line-ending
policy). Fixed: rewrote both files to LF; added `CLI/.gitattributes` forcing
`*.sh` → LF (and `*.ps1`/`*.bat`/`*.cmd` → CRLF) to prevent recurrence.
Committed + pushed (`d55336d`). **Live re-verified on the actual VM** (not
just Windows-side byte checks) via a paramiko push: zero CR bytes remain,
`bash -n` syntax-clean, `source ./startdev.sh` completes end-to-end — env
vars, PATH, mocdem/mcd functions, preflight check, graceful watcher
degradation all working. BUG-96 marked fixed in Bugs.json with this note.

**Second bug found in the same session, same commit:** `test_install_py.py`
gained `TestMainOrdering` — pins that `phase_extract()` must run before
`load_versions()`/`load_sources()`, since on a genuine fresh APE extraction
`Setup/scaffold_versions.json`/`scaffold_sources.json` don't exist until
extraction unpacks them. Was masked before because standalone verification
ran against an already-extracted tree. (This test file diff was already
staged when this session picked up — verified and committed together with
the CRLF fix; full suite 1174 passed / 3 skipped, ruff clean, contract clean.)

**LESSON (carry-forward, same class as the BUG-69 lesson above):** a fix is
not verified just because *a* file involved is checked — verify the file
that's actually executed at runtime, and verify on the real target platform,
not just via static checks on the dev host.

**Update, same session (screenshot from live VM run):** the banner rendered
correctly and `mocdem check` ran (BUG-96 defect genuinely gone — no CRLF
crash), but the check itself showed W001/W002/W003/W004 all FAIL (python,
uv, git, secrets/.gitignore) despite the install log confirming all four
were installed/present correctly. Diagnosed via a fresh paramiko pull of the
VM's actual `config.json`: **new bug, filed as BUG-110** (open, MEDIUM,
NOT YET FIXED). Root cause: `Setup/install.py`'s `update_config_path()` only
rewrites the root-path token; every other path field in config.json still
has Windows backslash separators, and `tools.python.exe`/`tools.uv.exe`/
`tools.git.exe` still point at Windows-only exe names/dirs (e.g.
`cpython-3.12.13-windows-x86_64-none` vs. the real installed
`cpython-3.12.13-linux-x86_64-gnu`). This is the same class of gap as
BUG-96 itself: the Phase 3 "path-rewrite verified" claim was true for a
synthetic fixture, false for the real archived config.json's tool-specific
fields. Two fix directions scoped in BUG-110 (backslash normalization pass
+ having phase_python/phase_uv/phase_git write their own resolved exe paths
post-install instead of relying on template rewrite). Not fixed yet —
needs a design call (string-rewrite patch vs. proper re-resolution) before
implementing; flagged to the user rather than patched unilaterally.

**Update, same session (user caught two more gaps I missed on first pass):**
1. **BUG-111** (filed) — no platform-aware filtering anywhere in the scaffold
   pipeline. `export.py`'s `_should_include()` only filters by `Tools/`/
   `Projects/` folder names, never by OS/extension — `startdev.ps1`,
   `MoC-DEM.bat`, `watcher_start.bat` all shipped into the Linux scaffold
   alongside the correct `startdev.sh`. Same gap: `check.py`'s W000 winget
   check has no `sys.platform` gate at all (unlike W010-W012's ACL checks,
   which ARE correctly platform-gated via security_provider.py's
   NotImplementedError branch — that part is working as designed, not a bug).
2. **BUG-112** (filed) — the scaffold export also ships the *exporting
   host's own private dev-history files* into every fresh install: on the
   fedora VM target, `Bugs.json` (201KB, full host bug tracker),
   `Logbook.md` (11.5MB!, host's entire session logbook), and
   `SESSION_BRIEF.md` (47KB, host's own current task/roadmap state) all
   landed unmodified. Confusing (bugs marked "fixed" were only verified on
   the original Windows host, not the new target) and pure bloat (11MB
   logbook on a fresh install). Root cause: `fs.export_exclude` in
   config.json never lists these files, and there's no scaffold-specific
   override. Needs a design call: is `mocdem export scaffold` meant to be a
   clean fresh-install path (exclude these), or intentionally a
   continuity/handoff snapshot like Step 26/32's tools (keep them, but on a
   different code path from "fresh install for a new platform")?

**Open bug count for Step 34 Phase 3, in priority order to consider:**
- BUG-110 (config.json path-rewrite: backslashes + Windows tool-exe paths survive on POSIX) — narrow, mechanical fix.
- BUG-111 (no platform-aware file/check filtering) — foundational; likely the root cause class that BUG-110 and the .ps1/.bat leakage both stem from.
- BUG-112 (host dev-history files leak into every scaffold) — separate axis (data/privacy/bloat, not platform-format), needs a product-intent decision before implementing.
None of these are fixed yet. BUG-96 is the only one of the four fedora-VM-session findings that's genuinely fixed and live-verified.

**Next action:** awaiting user direction on which of BUG-110/111/112 to
tackle first, and on BUG-112's design question (clean-scaffold vs.
continuity-snapshot intent) before implementing anything for it.

**Last updated:** 2026-07-03 — Phase 3 Windows leg complete. Built the real
installer (`mocdem export scaffold --ape` → 1.7 MB zip + 47.7 MB `.com`;
requires `mocdem jail unlock` first — the critical-jail-file guard correctly
aborts the build when elevated.py is ACL-locked; re-lock afterward or the
SECURE contract check trips). Verified against the real `.com`: valid APE
zip structure (7523 members, `.args`=`/zip/install.py`, install.py member
byte-identical to disk, embedded archive.zip = 281-member scaffold);
extraction to a fresh jail temp root works; config/jail/startdev path-rewrite
correct in both plain and JSON double-backslash forms (C:\MoC-DEM →
D:\Work\MoC-DEM, 43+4+1 refs, zero leftovers, valid JSON). **Real bug found
+ fixed:** `generate_startdev_sh()` wrote CRLF line endings on Windows,
which would break the bash launcher on Linux (fedora leg / BUG-96 closure)
— fixed in `Setup/install.py` with `newline="\n"`; added 3 regression tests
incl. no-CRLF guard (commit `4a6d56f`). Suite 1166 passed, 3 skipped; ruff +
contract clean. Tracking gap noted: Setup/install.py is not git-tracked
(lives at un-versioned root) — flag for follow-up.

**Next action:** Phase 3 fedora VM leg. (1) Sensei boots the fedora QEMU VM
manually (elevated auth is interactive; DevMCP background jobs can't answer
it). SSH: user `sensei`, port 2222, paramiko via `uv run --with paramiko`
(Windows OpenSSH fails silently through DevMCP — Step 25 finding).
(2) Push the built `.com` (`C:\MoC-DEM\Archives\MoC-DEM-scaffold-2026-07-03_14-58.com`)
to the VM via the `Temp\vm_full_push.py` paramiko pattern, `chmod +x`, run
with zero args. (3) Confirm: APE loader boots, install.py runs via `.args`,
extraction + config path-rewrite (forward-slash forms) + startdev.sh
generation (must be LF now — verify no CRLF), directory/secrets scaffold.
Tool downloads (uv/git/python) may be partially TODO-stubbed per Phase 1
POSIX v1 scope — that's acceptable, note which stub. (4) Only after the
fedora run passes: mark BUG-96 fixed in Bugs.json (it's in
`C:\MoC-DEM\Projects\AO\bugs.json` per 2026-07-03 note... verify location).
Then Phase 3 done → update export.md docs (--ape section + caveats + the
unlock/lock footgun) → Step 34 complete.

---

 `security_provider.py` had already been created and wired into `jail.py`, `check.py`, and `project_lock.py` in prior sessions; the remaining gap was zero test coverage. Added `CLI/tests/test_security_provider.py` (26 tests) covering all provider methods for both branches (Windows + non-Windows NotImplementedError), singleton/reset behaviour, and all success/exception paths. Verified: 26/26 new tests pass; full suite 823 passed, 1 failed (BUG-92 pre-existing live-Ollama integration flake, non-blocking). ruff lint: all checks passed. Next roadmap step is 22 (Exe Path Resolution) — step file at `Docs\development\roadmap\step-22-exe-path-resolution.md`., recovered after a mid-session local MCP server interruption (source edits had already landed on disk before the hang; this session finished the test-patch updates, new tests, and verification). Created `process.py` with `spawn_detached`/`spawn_console`/`run_captured`/`run_passthrough`; migrated `llm.py` (`serve()`), `chat.py`/`learn.py` (`_ensure_server`), `vm.py` (`start()`), and the new `restart.py` module off inline `DETACHED_PROCESS`/`creationflags`. Found and fixed a real bug introduced mid-migration: `vm.py`'s `start()` referenced the now-undefined `proc.pid` after the `subprocess.Popen` call was replaced with `pid = process.spawn_detached(...)` — would have raised `NameError` on every `mocdem vm start`. Updated `subprocess.Popen` test-patch sites in `test_chat.py` (1), `test_llm.py` (3), `test_learn.py` (3), `test_vm.py` (4 — one more than expected). Added `test_process.py` (24 tests) and `test_restart.py` (7 tests, previously zero coverage). Verified: `run_project_check(lint)` = All checks passed; full suite (`uv run pytest`, run directly by the user) = 798 collected (777 prior + 21 new), 797 passed, 1 failed. The 1 failure (`TestChatTurnIntegration::test_tool_calls_fire_and_produce_final_answer`) is an unrelated pre-existing live-Ollama integration flake — same class as BUG-59, filed as BUG-92 (non-blocking, LOW). Grep-confirmed: zero `DETACHED_PROCESS`/`creationflags` outside `process.py`. Step file `step-20-process-abstraction.md` Status set to DONE with implementation notes appended.

**Prior (2026-06-29, later):** Step 19 (Manifest Platform Resolver) implemented and verified live. Created `platform_resolver.py` (`current_os()` + `resolve()`, exactly per step file spec — fallback order linux > macos > windows > first available, scalar pass-through for existing string manifests). Wired it through every manifest consumer that reads `exe_path`/`exe_path_key`/`run.command`/`sync.command`/`bin`/`url` etc.: `project_types.py` (its existing `resolve()` — the standard path via `manifest_get` — now delegates its fallback chain to the new module instead of duplicating it, keeping the pre-existing `"unix"` shorthand and test-only `plat` override intact), `run.py`, `sync.py`, `manifests.py` (`exe_for()` + `list_tools()`), `verify.py`, `install_tool.py` (Scoop `bin`/`url` fields, for forward-compat with cross-platform user manifests). A repo-wide grep also turned up four more direct `exe_path` consumers not named in the step file that had the identical bug — `check.py`, `doctor.py`, `env.py`, `config.py` (`subprocess_env`) — all fixed too, since leaving them unresolved would have defeated the point of the step the moment a real per-OS manifest appeared. `learn.py`'s LLM prompt/schema updated so `scaffold.command`/`run.command`/`run.fallback`/`sync.command` may be emitted as a per-OS object when genuinely platform-dependent, with an explicit instruction not to invent variants when a single string is correct. Added `tests/test_platform_resolver.py` (16 tests: OS detection, scalar pass-through, exact match x3, fallback chain x4). Verified: full CLI suite 777 passed (0 failed); `ruff check .` — all checks passed. Step file `step-19-manifest-platform-resolver.md` Status set to DONE with implementation notes appended.

**Prior (2026-06-29, earlier):** Step 17 (modern UI) implemented and verified live. User picked the accent color from 3 rendered options (cyan/terminal-green/amber) -> amber `#e0a85f` on near-black `#0a0a0c`; kept the `❭ you`/`❭ assistant` prefix glyph over `>`/`#` alternatives. `chat.py` `_APP_CSS` rewritten as an f-string off 5 shared constants (`_ACCENT`/`_BG`/`_SURFACE`/`_MUTED`/`_ERROR`) replacing Textual's default `$accent`/`$success`/`$warning`/`$primary-darken-*`; added a border-top divider above `#input-area`; restyled `ConfirmationWidget`; brought the rest of `ChatApp`'s Rich-markup (status bar, notices, errors, tool lines, on_mount banner, model-switch messages) onto the same palette for full consistency, not just the lines the step file named explicitly. Verified: `run_project_check(lint)` = All checks passed; `run_project_check(test)` = 758 passed, 3 skipped (same 761-item count as before -- no regressions, styling-only change). Live-verified via `DevMCP:launch_app` + `DevMCP:screenshot` on a running `mocdem chat` session — amber prefixes/model-name/status line all render correctly. Step file `step-17-modern-ui.md` Status set to DONE, all tasks ticked. Logged to `Docs\TEST_LOG.md`.

**Prior (2026-06-28):** BUG-89 fixed (mcp_server.staged.py swapped into mcp_server.py: project-scoped session_end()/get_last_session(), Status line in orient(project=...) HEARTBEAT section, INTERRUPTED SESSION DETECTED warning). Verified via full CLI suite: 761 passed, 0 failed; ruff lint clean. No dedicated regression test added for the new interruption-detection path itself (relies on full-suite pass + prior live confirmation on Piwork) -- flag for follow-up test coverage if this area gets touched again.

**Side-fix same session:** `Projects\DevMCP\pyproject.toml` was missing `[tool.pytest.ini_options] pythonpath = ["src"]`, so any pytest run inside Projects\DevMCP failed at collection (`ModuleNotFoundError: devtools`) before even reaching test discovery. Added the pythonpath entry. Unrelated to BUG-89; found while trying to verify it. Note: Projects\DevMCP itself still has no test files of its own (only the bug-enforcement conftest plugin) -- the 761-test suite lives in CLI, a separate project.

**Prior (2026-06-26):** BUG-81 fixed (proxy tool_run SSH silent no-op). 35 proxy tests passing.

**Step 18 — DONE (with non-blocking follow-ups).**
- Reopened after the first "DONE" because live testing revealed find/focus
  worked but no primitive could actually CHANGE window state. Now genuinely
  validated: `mocdem gui click-at playmantoglory 455 63 --physical` switched
  the live Godot editor 2D -> 3D (screenshot-confirmed).
- BUG-76 (cluster) found + fixed in gui.py + cli.py:
  - click/set-field rewrote `child_window()` (crashed on the UIAWrapper that
    _find_window returns) -> `_find_element()` descendants() search.
  - Added `mocdem gui click-at <win> <x> <y>`: message-post default
    (PostMessage WM_LBUTTONDOWN/UP to win.handle -- no cursor move, no focus
    steal; works for normal Win32/UIA, ignored by GPU apps) + `--physical`
    (pyautogui; reliable for GPU apps like Godot).
  - Added `mocdem gui tile <win>`: SW_RESTORE then win32gui.MoveWindow to put
    target on left half + Claude window on right half (observability while
    --physical drives the target). Restore-before-move was essential
    (maximized windows ignore MoveWindow).
  - All window ops HWND-direct via win32 (UIAWrapper lacks click/move_window).
    Declared pywin32 dep.
- KEY FINDINGS (carry-forward for any GUI agent workflow):
  - Godot / GPU-rendered apps expose ~no UIA tree -> element-tree
    click/set-field can't drive them; use click-at --physical.
  - Message-post click is ignored by Godot when unfocused; fine for normal
    Win32 apps.
  - True click coords MUST come from GetWindowRect/ClientToScreen, NOT
    eyeballed off a screenshot (desktop screenshots are scaled -> off-target).
- Verified: ruff clean; pytest -m "not integration" = 662 passed, 3 deselected.
- FOLLOW-UPS (non-blocking, in step file): expose click-at + tile as DevMCP
  @server.tool wrappers (currently reachable via run_mocdem); verify
  message-post mode on a non-GPU app (e.g. Notepad).
- Operational note (carry-forward): launch GUI apps from MCP via
  `powershell Start-Process` (fully detached). Never run_command + `start ""`
  (hangs the single-threaded MCP server).

---

**Step 30 — Self-Audit Dashboard. DONE.**
Step file: `Docs\development\roadmap\step-30-self-audit-dashboard.md`
Commit: `66e276f` (2026-07-02)

What was done:
- `status.py`: 8 new `_section_*()` data collectors + `render_dashboard()`.
- Full suite: 1024 passed, 3 skipped, 0 failed.

---

**Step 31 — Tool Install Plan Preview. DONE.**
Step file: `Docs\development\roadmap\step-31-tool-install-plan-preview.md`
Commit: `d7d8b0f` (2026-07-02)

What was done:
- `install_tool.py`: Added `_resolve_sources()`, `_describe_rollback()`,
  `_plan_from_manifest()`, `plan()`, `render_plan()`. Updated `run()` to accept
  `show_plan=False, yes=False`.
- `cli.py install`: Added `--plan` and `--yes/-y` flags.
- `test_install_tool.py`: 40 new tests. `test_cli_multi_tool.py` updated.
- Full suite: **1064 passed, 3 skipped, 0 failed**.
- NOTE: `mcp_server.py` install_tool DevMCP tool added (2026-07-03) — passes --yes automatically, show_plan_only=True for preview. Staged-file workflow applied.

---

**Step 32 — Agent Handoff Bundles. DONE.**
Step file: `Docs\development\roadmap\step-32-agent-handoff-bundles.md`
Commit: `0f4ad15` (2026-07-02)

What was done:
- `handoff.py` (NEW): full state collection + bundle generation.
- `cli.py`: `mocdem handoff [--out <path>] [--format md|zip|prompt]`.
- `test_handoff.py` (NEW): 47 tests across 11 classes.
- Full suite: **1111 passed, 3 skipped, 0 failed**.

---

**Active step:** Step 33 — Docs. **DONE.**
Step file: `Docs\development\roadmap\step-33-docs.md`
Completed: 2026-07-02 (docs written to disk, no CLI changes)

What was written:

```
Docs/
  index.md                           overview, philosophy, key concepts, quick start
  installation.md                    install.ps1 phases, startdev, verifier
  getting-started.md                 guided first session
  commands/
    navigation.md                    mcd, map, restart, new-shell
    security.md                      jail, elevated
    config-and-env.md                config, env, load-env, ignore
    logbook-and-session.md           log, teach, recap, verify, check, status, doctor
    llm.md                           llm, learn, chat
    tools.md                         install, add-tool, remove-tool, sources, use
    projects.md                      init, create, scan, sync, run, clean
    archive-and-git.md               archive, git
    export.md                        export, snapshot, handoff
    vm.md                            vm list/start/stop/kill/status
    kill-and-troubleshooting.md      kill, common problems
  claude-desktop-integration.md      Claude Desktop + MCP wiring
  reference/
    command-index.md                 every command in one table
    config-keys.md                   every config.json key
    check-codes.md                   every W0xx code with resolution steps
```

All known bugs and limitations from step files carried into docs as caveats.
Known-untested areas (steps 04-13 had unchecked boxes) documented as specified
but not end-to-end verified in the test scaffold.

**Roadmap complete.** Steps 01-33 all DONE.

**Next action:** Remaining fixable bugs closed (BUG-86, BUG-98, BUG-99 — see below). Open bugs that remain:
- BUG-87 (MEDIUM): pgvector DLL incompatible with PG18 — upstream packaging issue
- BUG-93 (LOW): mcp_server.py tasklist → psutil — **FIXED** (2026-07-02)
- BUG-97 (LOW): CI mirror of startdev.sh can silently go stale — infrastructure issue
Options: formal test scaffold (Steps 04-13), new feature, or work on BUG-100/101 in Piwork (moved to C:\MoC-DEM\Projects\AO\bugs.json — 2026-07-03).

---

**Bug fixes (2026-07-02):** BUG-86, BUG-98, BUG-99 — commit b90be98.

- **BUG-86**: Added `_normalize_manifest()` to `learn.py` — rewrites `None` → `""` for
  all command/fallback/check string fields in LLM-generated manifests.
- **BUG-98**: Extended `subprocess_env()` in `config.py` to iterate over `path_entries`
  from each tool manifest (resolves dotted config key refs like `tools.node.global_prefix`
  and literal paths). Removed hardcoded npm_global block.
- **BUG-99**: Added `env_set: {"GOROOT": "$dir"}` to `go.json`. Added generic `env_vars`
  injection into `extra_env` in `install_tool.py`. Removed hardcoded GOROOT check.
- Tests: 22 new regression tests. Suite: **1132 passed, 3 skipped, 0 failed**.

---

**Prior (2026-07-02):** Step 29 — Project Templates via Manifests. **DONE.**
Step file: `Docs\\development\\roadmap\\step-29-project-templates.md`
Commit: `c3a0a88` (2026-07-02). BUG-65 closed.

What was done:
- `init.py`: Wired `_scaffold_directories`, `_scaffold_files` (list schema),
  `_scaffold_devtools`, `_run_post_commands` into `run()`. Shared `tokens` dict.
  `_git_init_project` now accepts optional `message` from `scaffold.git.initial_commit_message`.
- `python.json`: Added `language`, `scaffold.directories`, `scaffold.git`, files `[]`.
- `learn.py`: Updated `_SCHEMA` + prompt rules for all new scaffold fields.
- `test_init.py`: 35 new tests. Full suite: **993 passed, 3 skipped**.

**Next action:** Step 30 — Self-Audit Dashboard
(`Docs\\development\\roadmap\\step-30-self-audit-dashboard.md`). Read step file first.

---

**Prior (2026-07-01, latest):** Step 27 — Contract Test Suite. **DONE.**
Step file: `Docs\development\roadmap\step-27-contract-test-suite.md` — Status set to DONE, full implementation notes appended.

What was done this session (2026-07-01, latest):
- Built `mocdem contract` (`CLI/src/mocdem/contract.py`): three doctrine
  checks -- Portable (no hardcoded paths), Secure (jail lock state +
  manifest boundary scan), Agnostic (no technology names in engine logic).
  Uses Python's `ast` module (not grep) so docstrings and Typer `help=`
  kwargs are never flagged, only string literals in actual logic. Wired
  as a third row (alongside pytest/ruff) into `mocdem verify cli`.
- Narrowed the step file's literal Agnostic blocklist: removed
  python/uv/git (this CLI's own bootstrap dependencies, consistently
  treated as baked-in infra everywhere already -- see BUG-51) and
  ollama/qemu (documented v1-single-backend exceptions from Step 21/24 --
  BUG-53/BUG-54), with matching file-level exemptions for the concrete
  single-backend files (llm.py, vm.py, gui_provider.py, chat.py, teach.py,
  learn.py, learner.py). Switched from whole-word-substring to exact-match
  literal comparison after the first live run produced 139 hits that were
  almost all help-text/console-message noise, not real dispatch-table
  violations -- exact-match narrowed it to 2 genuine ones.
- **Two real, pre-existing Agnostic violations found and filed** (not
  silently ignored or blind-rewritten mid-audit): BUG-98 (config.py's
  `subprocess_env()` hardcodes a node-specific npm_global PATH injection
  despite its own docstring claiming pure manifest-driven behaviour) and
  BUG-99 (install_tool.py's generic install engine special-cases `go` for
  GOROOT despite its own docstring claiming no tool names are hardcoded).
  Both annotated `# agnostic-ok` referencing the bug number, with a clear
  manifest-driven fix direction already scoped in each bug (path_entries /
  env_set -- both mechanisms already exist elsewhere in the codebase).
- 4 genuine `C:\MoC-DEM` literals found in export.py's installer-script
  generation (target machine has no config.json yet at that point, so
  there's no root to resolve from) -- annotated `# agnostic-ok`, matches
  export.py's own pre-existing Step 23 "justified PowerShell exception"
  audit note.
- Added `CLI/tests/test_contract.py` (27 tests). Full suite: 940 passed,
  3 skipped. `ruff check .`: all checks passed. Live-verified:
  `mocdem contract` and `mocdem contract --agnostic` both clean;
  `mocdem verify cli` shows all three rows (pytest/ruff/contract) passing.
- Deferred, non-blocking: the step file's suggested `run_contract_check`
  DevMCP tool in `mcp_server.py` was not built (root-of-trust file, needs
  the staged-file workflow; not required by Done Criteria). `mocdem
  contract` is fully usable standalone via `run_mocdem` in the meantime.

**Next action:** (this step done — see Step 28 block above)

---

**Active step:** Step 28 — Provider Capability Registry. **DONE.**
Step file: `Docs\\development\\roadmap\\step-28-provider-capability-registry.md`
Commit: `a24222a` (2026-07-02)

What was done:
- `provider_caps.py` (NEW): `ProviderCapabilityError`, `requires()`, `show()`.
- `llm_provider.py`: `LLMProvider` ABC + `OllamaProvider` (5-cap dict) + `get_provider()` factory.
- `vm_provider.py`: abstract `capabilities` in `VMProvider`; `QemuProvider` impl (4-cap dict).
- `gui_provider.py`: abstract `capabilities` in `GUIProvider`; `WindowsGUIProvider` impl (4-cap dict).
- `gui.py`: `requires(provider, "supports_physical_click")` guard in `click_at()` for `--physical`.
- `cli.py`: `provider_app` subapp; `mocdem provider caps <llm|vm|gui>` command.
- `test_provider_caps.py` (NEW): 21 tests — requires() pass/fail cases + show() output.
- Full suite: **961 passed, 3 skipped, 0 failed**. ruff: all checks passed.

**Next action:** (done — see Step 30 block below)

---

**Prior (2026-07-01, earlier):** Step 26 — Snapshot/Restore. **DONE.**
Step file: `Docs\development\roadmap\step-26-snapshot-restore.md` — Status set to DONE, implementation notes appended.

What was done this session (2026-07-01, latest):
- Built `mocdem snapshot` / `mocdem restore` (manifest-only v1, per the step
  file's own recommendation). New module `CLI/src/mocdem/snapshot.py`:
  `snapshot()`, `verify()` (read-only diff), `restore()` (writes + re-installs
  tools from captured manifests). Registered in `cli.py`.
- Archive layout matches spec: config.json, tools/manifests/** (flat tool
  manifests + project-types/ both via one rglob), projects/registry/**
  (.mocdem files), state/SESSION_BRIEF.md, state/Bugs.json, state/roadmap/*.md,
  state/logbook-tail.md (last 200 lines, informational only -- never diffed
  or restored, since Logbook.md is append-only).
- restore() maps each flat tool manifest to a re-install call; project-type
  manifests (nested under project-types/) are excluded since they describe
  scaffolding, not an installable binary. Confirms before overwrite unless
  --force.
- **Real bug found via live verification (not caught by unit tests):**
  roadmap step files were captured through `read_text()` + `writestr()`,
  which silently normalizes CRLF -> LF on read, while every other archive
  entry uses raw `zf.write()`. A live `mocdem snapshot` against the real
  CRLF roadmap files followed by `mocdem restore --verify` showed all 33
  roadmap files as CHANGED despite zero real changes. Fixed by switching
  roadmap capture to `zf.write()` for byte-for-byte consistency. Re-verified
  live: 90/90 files UNCHANGED.
- Verified: `CLI/tests/test_snapshot.py` (12 new tests). Full suite: 913
  passed, 3 skipped, 0 failed. `ruff check .`: all checks passed. Live
  `mocdem snapshot` -> 90 files captured; `mocdem restore --verify` -> 90/90
  unchanged.
- A real snapshot archive from this session is kept at
  `Archives\moc-dem-snapshot-20260701T005440.zip` as the first genuine
  environment backup (the earlier CRLF-bug snapshot was deleted).

**Next action:** Move to the next undone roadmap step (27 onward —
contract test suite, provider capability registry, project templates,
self-audit dashboard, tool-install plan preview, agent handoff bundles,
then Step 33 docs last). Read the relevant step file before starting.

---

**Prior (2026-07-01, earlier):** Step 25 — Cross-Platform Validation. **SUBSTANTIALLY COMPLETE.**
Step file: `Docs\development\roadmap\step-25-cross-platform-validation.md` — Status set to SUBSTANTIALLY COMPLETE, full completion notes appended.

What was done this session (2026-06-30, later):
- Pushed CLI source to the `fedora` QEMU VM (already running, `hostfwd=tcp::2222-:22`) via a paramiko-based push/exec script run through `uv run --with paramiko` — the Windows OpenSSH client (`ssh.exe`/`ssh-keygen.exe`/`scp.exe`) failed silently (exit 255, zero output) every time it was spawned via DevMCP's process tools specifically (not when Sensei ran the same binaries directly in his own terminal); root cause undiagnosed, paramiko sidesteps it cleanly and is now the recommended method for any future DevMCP-to-VM work.
- Guest-side fixes needed before any test could run (VM/environment gaps, not code bugs): enabled `sshd` (`sudo systemctl enable --now sshd`); fixed DNS (`systemd-resolved` was preferring an unreachable IPv6 server over the working IPv4 QEMU usernet forwarder — `sudo resolvectl dns enp0s1 8.8.8.8 1.1.1.1`, will reset on VM reboot).
- **Real bug found and fixed:** `pyproject.toml` declared `pywinauto`/`pyautogui`/`pywin32` as unconditional dependencies (only ever lazily imported inside `gui_provider.py`'s `WindowsGUIProvider`, per Step 24's existing try/except guard). `pywin32` has no Linux wheel at all, so `uv sync` failed outright on Linux before any test could even collect. Fixed by adding `; sys_platform == 'win32'` to all three. Committed (f9ee7d0).
- Linux test run (after the fix): 838 passed, 57 failed, 3 deselected. Investigated and categorized every failure: ~50 are transport artifacts from this session's minimal source copy (root-of-trust `elevated.py` excluded, `Tools/manifests/` not copied, missing `.cache` dir) — confirmed not real bugs by re-running the same tests on Windows (still 895 passed, 3 skipped, lint clean — zero regression from the dependency fix). 3 genuine findings filed: BUG-94 (test_gui_provider.py needs a `skipif(sys.platform != "win32")` marker, LOW), BUG-95 (export.py packages 0 files in a Linux test_export.py run — masks the critical-jail-file abort check, MEDIUM, needs a clean re-run to fully isolate from transport gaps), BUG-96 (no startdev.sh / Linux bootstrap equivalent, LOW, explicitly deferred).
- Static audit confirmed clean: zero pywinauto/win32 imports outside gui_provider.py; zero genuine hardcoded `C:\` path bugs in CLI/src; all `.ps1` references in justified contexts.

**Update (2026-07-01): BUG-95 CLOSED — fixed and verified on both platforms.**
Root cause: `_longpath()` in `export.py` unconditionally applied the Windows
`\\?\` long-path prefix regardless of platform. On POSIX this corrupts
`lp_root` (backslashes are literal filename chars there, not separators), so
`rglob()`/`.exists()` against it silently fail -- this single bug explained
BOTH symptoms: the critical-jail-file abort check never firing, and the
scaffold `config.json` rewrite being skipped (causing the bare `KeyError`).
Fix: gated the `\\?\` prefix behind `sys.platform == "win32"`; also gated the
Windows-only post-export deploy instructions (install.ps1/startdev.ps1/
C:\MoC-DEM) behind the same check, with a neutral BUG-96-pointing message
elsewhere. **Verified on Windows:** full suite 901 passed, 3 skipped, 0
failed, ruff clean. **Verified on Linux:** after the fedora VM was rebooted
(wiping `/tmp`), pushed a fresh CLI tree via paramiko (script:
`Temp\vm_full_push.py`; elevated.py intentionally skipped -- ACL-locked
against reads, not needed for export tests) and ran
`uv run pytest tests/test_export.py`: **17 passed, 0 failed.** BUG-95 marked
fixed in Bugs.json.

Step 25 (Cross-Platform Validation) is now fully complete -- BUG-95 was its
last open item.

**Next action:** Move to Step 26 — Snapshot/Restore
(`Docs\development\roadmap\step-26-snapshot-restore.md`). Read that step
file before starting any implementation work.

---

**Prior (2026-06-30, earlier):** Step 24 — GUI Provider Abstraction. **DONE.**
Step file: `Docs\development\roadmap\step-24-gui-provider-abstraction.md` — Status set to DONE, implementation notes appended.

What was done that session:
- Created `gui_provider.py`: `GUIError` exception, `GUIProvider` ABC (find_window/focus/click_element/click_at/type_text/set_field/screenshot/tile), `WindowsGUIProvider` (pywinauto + Win32 implementation moved verbatim from the old gui.py), `get_provider()` dispatching on `sys.platform` (raises `NotImplementedError` on non-Windows, never crashes on import).
- Rewrote `gui.py` as a thin CLI/policy dispatch layer: jail check, dry-run short-circuiting, GUIError->exit translation, Logbook recording. Grep-confirmed zero pywinauto/win32/psutil imports remain in gui.py.
- Found and fixed a real pre-existing bug while adding test coverage: every dry-run message in gui.py used `[dim][dry-run][/dim]` Rich markup, which silently swallowed the literal "dry-run" text (invalid style tag) in every gui dry-run command since the code was first written -- predates Step 24, only surfaced because this step added the first-ever gui.py test coverage. Fixed all 7 occurrences with a bracket escape.
- Added `test_gui.py` (31 tests, mocks `gui_provider.get_provider()` per the step's explicit guidance -- never pywinauto/win32api directly) and `test_gui_provider.py` (31 tests, exercises WindowsGUIProvider's actual mechanics by mocking pywinauto/win32api/pyautogui at the import point).
- Verified: `run_project_check(test)` = 895 passed, 3 skipped, 0 failed (898 collected, +62 vs. pre-Step-24's 836). `run_project_check(lint)` = all checks passed. Live sanity check via `mocdem gui find-window`/`mocdem gui focus --dry-run` confirmed no import errors in the new dispatch path.
- Checkpointed before starting (`git_checkpoint` on CLI, commit 8824dcf) in case the refactor needed a clean revert; not needed.

**Next action:** Move to Step 25 — Cross-Platform Validation (`Docs\development\roadmap\step-25-cross-platform-validation.md`).

**Prior (2026-06-30, earlier):** Step 23 — Shell/Subprocess Cleanup. DONE on the CLI side; `mcp_server.py` portion blocked/deferred (root-of-trust write refusal — filed BUG-93). `kill.py` rewritten off PowerShell `Get-Process`/`taskkill` onto `psutil`; `chat.py`'s `run()` off `cmd /c start` onto `process.spawn_console()` (gained a `cwd` param); `restart.py`/`export.py`'s remaining PowerShell calls audit-noted as justified exceptions. Zero `shell=True`/unjustified `powershell` hits left in `CLI/src/mocdem/`. Verified: 836 passed, lint clean.

**Prior (2026-06-29, earlier):** Step 17 — Modern terminal-chic UI redesign.
Step file: `Docs\development\roadmap\step-17-modern-ui.md`
Status: **DONE — verified live.** Amber `#e0a85f` / near-black `#0a0a0c`
palette locked in with user; `❭ you`/`❭ assistant` prefixes; ConfirmationWidget,
status bar, and input-area divider restyled to match. Next roadmap step is 18 onward (18 is itself already DONE —
see the 19-32 block below for what's actually next).

**Prior (2026-06-26):** Step 16 (model picker) — DONE, fully verified. User
chose session-only mid-chat model switching. Switches do not persist to
config.json; the same conversation history is preserved and used normally on
the next LLM call with the newly selected in-session model. Added visible
Textual `Select` picker, `/model` slash command, unknown-model warning, and
tests covering parser, slash command, picker, and history preservation.
Verification: `run_project_check(test)` = 686 passed, 3 skipped;
`run_project_check(lint)` = All checks passed. Live Ollama reply smoke test:
DONE.

**Prior (2026-06-25):** Fixed BUG-40. Observer filesystem-watcher startup announcement now uses a Temp-backed session marker, so repeated mcd/mocdem cd calls only announce once per startdev session. Verified with live two-call cd probe, test_observer.py regression, ruff lint, and full CLI suite: 665 passed.

**Last action — verified-fix pass (2026-06-23):** User flagged BUG-34, 33, 68, 69 as fixed-but-unverified. Findings:
- **BUG-33** — already correctly marked fixed + verified (no action).
- **BUG-34** — fix in place (map.py update() existence guard); 3 existing tests in test_map.py pass. Marked fixed.
- **BUG-68** — tree-collapse fix in place (map.py _build_tree_lines: collapses paths.tools children, skip_contents, and oversized dirs via collapse_threshold) but had ZERO test coverage. Added 5 tests to test_map.py. Marked fixed.
- **BUG-69** — ⚠️ WAS HALF-WIRED: _rotate_logbook_if_needed() existed in observer.py and its docstring claimed record() called it on every append, but the call was MISSING — rotation never actually ran (Logbook.md already ~100MB per W005). Wired the call into top of record(); created test_observer.py (5 tests). Archives go to `paths.logbook_archive_dir` (config key, default `Logs/logbooks/Logbook-<timestamp>.md`) — own subfolder, not dumped flat in Logs/, and not hardcoded inline (per Agnostic/portable contract). Marked fixed. CONFIRMED LIVE: rotation already fired in production — Logbook.md dropped from ~100MB to 27KB, Logs/logbooks/ exists on disk.

Files touched: observer.py (1-line wiring fix), test_map.py (+5 tests), test_observer.py (new, +5 tests). Full suite: 606 passed, 3 skipped.

LESSON REINFORCED: "fixed" in Bugs.json without a passing regression test is not verified. BUG-69 proves a fix can be fully written, documented, and still never execute. Always confirm the fix path is actually reachable + covered before marking fixed.

---

**Prior session (2026-06-23, earlier):** Resumed interrupted session. Closed Cluster 1 (BUG-06, 08, 09) and Cluster 2 (BUG-11, 16, 35, 36, 39). 593 tests passing.

**Cluster 2 detail:** BUG-11 (verify.py distinguish missing manifest vs not installed), BUG-16 (manifests.py deregister built-in vs unknown), BUG-35 (jail.py non-ASCII arrows in docstring causing MCP pipe UnicodeEncodeError), BUG-36 (init.py name validation before scaffold), BUG-39 (startdev.ps1 mcd null-path guard before Set-Location). All marked fixed, logged. Two root causes (BUG-43 expo init):
1. `init.py` `_run_scaffold()` only swapped `tokens[0]` with the resolved exe
   when the command *started* with the tool name. Expo manifest has `tool="npx"`
   but `command="create-expo-app …"` — so npx was never prepended. Fixed by
   adding a prepend branch: when `exe` resolves but `tokens[0] != tool_name`,
   prepend the exe instead of replacing.
2. `create-expo-app` prompts interactively for SDK version when run without
   flags, stalling the subprocess with no stdin. Fixed by adding `--yes` to the
   expo manifest scaffold command (`create-expo-app {project_name} --yes`).
   Verified: live `mocdem init Expotest --type expo` completed successfully
   (user confirmed in terminal). `test_init.py`: 4/4 passed. BUG-43 marked
   fixed in Bugs.json, logged to Logbook.md.

**What was built / fixed this session — full Agnostic-violations cluster (2026-06-22):**
- **BUG-56** (LOW) — removed the legacy npm/node/uv/go/cargo →
  entry_finder tool-name inference dict from `run.py`. Manifests must now
  declare `run.entry_finder` explicitly. Migrated `python.json`/`php.json`
  + `test_run.py` fixtures to declare it; updated `learn.py`'s LLM
  manifest-generation schema/prompt to document the field for future
  generated manifests.
- **BUG-55** — `sync.py`'s `_sync_project()` was passing
  `env=config.uv_env()` to every project type's sync command (stripping
  VIRTUAL_ENV, injecting UV_PYTHON) even for npm/composer/php syncs that
  have nothing to do with uv. Swapped to `config.subprocess_env()`, the
  generic tool-agnostic env builder. `uv_env()` itself stays in
  `config.py`, reserved for code that explicitly shells out to uv.
- **BUG-10** — removed hardcoded "node"/"npm" curated-essay topics from
  `learner.py`'s `LIBRARY` (the engine-command topics like check/sync
  stay, since they document MoC-DEM's own behavior). Added
  `learn.generate_teach_content()`: generates LEARN/CONCEPT/NEXT content
  on demand via the configured LLM, gated on the topic matching a tool
  the user has actually installed. `teach.py`'s resolution order is now:
  static LIBRARY → installed-tool LLM generation → "not found, install it
  first."
- **BUG-51** — audited every "mandatory" consumer (check.py, env.py,
  doctor.py, verify.py, manifests.py); all were already manifest-driven.
  The real violation was narrower: `install_tool.py` had a hardcoded
  `MANDATORY: set[str] = {"python", "uv", "git"}` constant, and
  `uninstall.py` imported it for a redundant early-exit check that
  duplicated its own already-correct manifest-driven check a few lines
  later. Replaced with `install_tool.is_mandatory(tool)` (reads the
  tool's own manifest's `mandatory` field); removed `uninstall.py`'s
  redundant hardcoded-set check entirely.
- **BUG-53** — created `llm_provider.py`: connection-resolution
  abstraction keyed by `config.tools.llm.framework` (matches the
  convention `check.py`'s `_check_llm_framework` already used). Exposes
  `framework`/`connection`/`api_url`/`env_vars`/`process_marker`/
  `exe_path`, all reading `cfg["tools"]["llm"][framework(cfg)]`
  generically instead of a hardcoded `"ollama"` key. Migrated `llm.py`
  (`_ollama_exe`/`_ollama_env`/`_api_url`/`_process_is_ollama`/
  `_pid_path`), `chat.py` (`_chat`/`_ensure_server`/`_chat_turn`), and
  `learn.py` (`_generate`/`_ensure_server`/`generate_teach_content`) off
  their independent hardcoded `cfg["tools"]["llm"]["ollama"]` lookups.
  v1 scope note (documented in the module): connection resolution is
  abstracted; the wire protocol (`/api/chat`, `/api/generate`,
  `tool_calls` shape) stays Ollama/OpenAI-compatible-style since
  designing a true protocol-agnostic interface needs a second real
  backend to design against, not a guess.
- **BUG-54** — created `vm_provider.py`: `VMProvider` ABC
  (`exe_path`, `build_command`) with `QemuProvider` as the v1
  implementation, keyed by `config.tools.vm.engine` (a field that
  already existed in config but was never actually read). `QemuProvider`
  delegates to `vm.py`'s existing `_qemu_exe()`/`_build_qemu_args()`
  (module-attribute access, not bound imports) so `vm.py`'s existing test
  suite, which patches those names directly, keeps working unchanged.
  `start()` now resolves its exe and builds its launch command via
  `vm_provider.get_provider(cfg)`. The QMP graceful-shutdown protocol
  stays QEMU-specific in `vm.py`'s `stop()` — same "don't design an
  interface without a second backend" reasoning as BUG-53.
- **BUG-57** — see Last action above.

**Next actions:**
1. Step 16 (model picker) — DONE, fully verified incl. live Ollama smoke test.
   Move to remaining mid-roadmap steps (17 onward) next; docs (now Step 33)
   moved to run last.
2. Step 33 — Docs (renamed/renumbered from Step 14, now last in sequence) —
   TODO, not started.
3. `test_write_config_key` in `test_install_tool.py` — fixed (BUG-60/61).
4. Remaining open bugs: BUG-70 (mcp_server blacklist false-positive, LOW),
   BUG-74 (godot install hash mismatch, MEDIUM), BUG-79 (node.json {exe}
   placeholder never substituted, MEDIUM). BUG-81 (git SSH passthrough)
   fixed 2026-06-26.

**⚠️ W011 (known limitation):** `mcp_server.py` ACL-lock is intentionally disabled. `icacls /deny` blocks both reads AND writes, causing the MCP server to disconnect when locked (can't read its own file). No workaround found yet via ACL — left unlocked deliberately. May revisit with an alternative approach (e.g. file watcher, copy-on-run, shadow file). Do not attempt to re-lock without a solution to the read-block issue.

**⚠️ Open bugs:** Bug tracking in `Bugs.json` — use DevMCP tools.
BUG-13 fixed (confirmed 2026-06-22, was stale in this file — no action needed).
BUG-43 fixed 2026-06-23 (expo init — init.py prepend fix + --yes flag in manifest).
BUG-34, 68, 69 fixed/verified 2026-06-23 (test coverage added; BUG-69 was half-wired). BUG-33 already fixed.
All 7 original CRITICAL bugs fixed. BUG-41 deferred.

**Roadmap order (current):**
01 install (DONE) → 02 navigation (DONE) → 03 security/jail (DONE) → 04 config/env (DONE) →
05 logbook/session (DONE) → 06 LLM install & learn (DONE) → 07 tool management (DONE) →
08 project lifecycle (DONE) → 09 archive & git (DONE) → 10 export (DONE) → 11 VM (DONE) →
12 kill & edge cases (DONE) → 13 Claude Desktop & MCP (DONE) → 15 MCP bridge (DONE) →
16 model picker (DONE) → 17 modern UI (DONE) → 18 GUI automation (DONE) → 19-32 (provider
abstractions, validation, snapshot/restore, contract tests, templates, dashboards, etc.) →
**33 docs (renumbered from 14 — now runs last, after every other step)**

---

### Cross-project note (carry-forward) — 2026-06-25
- **BUG-72 fixed:** `mocdem create`'s project-systems scaffold (BUG-65) now
  also writes a project-local `SESSION_BRIEF.md` and an initialized
  `heartbeat.json` for every new python-type project — not just the
  devtools library code. Backfilled onto **Playman** (`Projects\Playman`),
  which now has its own `SESSION_BRIEF.md` — that file is canonical for
  Playman's state going forward, not this one. Companion already had both
  files (hand-built before the automation existed) so no backfill needed there.

### Cross-project note (carry-forward) — 2026-06-22
- New project **Companion** scaffolded (`Projects\Companion`, python) — a
  disclosed AI-companion app. Has its own roadmap (step-01..07), PROJECT_PLAN.md,
  and its own SESSION_BRIEF.md. Building project-local **bug tracker**
  (`src/companion/bugs/`: JSON store + CLI + pytest "fixed-needs-passing-test"
  enforcement via @pytest.mark.bug) and project-local **heartbeat**
  (`src/companion/heartbeat/`: single overwritten snapshot mirroring the host
  heartbeat). These two are the reference implementation for BUG-65.
- **BUG-65 (scaffold, feature):** `mocdem create` should scaffold every new
  project with its own bug + heartbeat system, like Companion now has. MUST stay
  Agnostic — templates declared per project-type manifest, NOT hardcoded Python
  in the engine. See Bugs.json.
- **BUG-64 (git):** `mocdem create` leaves a project with no git repo + `mocdem
  tool` passthrough mangles backslash path args. Hit while setting up Companion.
- **BUG-66 (install):** `mocdem install` rolls back successful extraction for
  server-class tools (postgres) — wrong exe name (postgresql.exe vs
  postgres.exe) + fatal bare-probe post-install check. Workaround: manual
  download/extract.
- **BUG-67 (install, WILL BUILD):** `mocdem install` should support
  multi-archive / multi-component tool installs (GCC, Postgres+pgvector). User
  flagged we will build this. Manifest gains an ordered 'components' list with
  per-component source + extract-dest + file-overlay mappings. Stay Agnostic.

### Known issues (carry-forward)
- `mocdem run` must never be called from MCP
- **`mocdem ollama` passthrough** — only works if ollama registered via `add-tool`. Use `mocdem llm *` instead. Working as designed.
- `Tools\Php` dir still on disk (orphan — manifest gone, inference can't catch it retroactively). User will handle manually.
- **MCP server test timeout (fixed 2026-06-29):** `run_project_check(test)` and `run_tests` previously used a 60s/120s timeout, killing the full CLI suite (~3 min) every time. Fixed manually in `Projects\DevMCP\mcp_server.py`: `_run_project_check` now passes `timeout=300` for `test`/`retest_failed` checks; `run_tests` alias also uses `timeout=300`. `mcp_server.py` is ACL-locked — any future timeout changes must be made manually (`attrib -R`, edit, `attrib +R`). If the server disconnects mid-test, kill orphaned `python.exe`/`uv.exe` in Task Manager before retrying.

---

### Critical rules (carry-forward)
- Do NOT read/list/search into `C:\MoC-DEM\Archives\MoC-DEM-Test\` unless the active task specifically requires it.
- `project_types.py` is the single point of access for project-type manifests
- The manifest is the plugin. The CLI is the neutral engine.
- Nothing exists in the system until the user introduces it via activity
- `mocdem learn` runs automatically inside `mocdem install` / `mocdem add-tool`
- LLM provider is abstracted — engine never calls Ollama, OpenAI, or Anthropic directly
- API keys live in `secrets/` only — never in `config.json`
- Never call `mocdem run` from MCP
- Kill MCP Python process from Task Manager to free venv handles
- `elevated.py` is a root-of-trust file — unlock with `attrib -R` manually, edit, re-lock immediately
- When running scaffold/install commands that may prompt for input (e.g. `create-expo-app`, `npm init`), always pass the non-interactive flag (`--yes`, `-y`, `--defaults`, etc.) to avoid stalling the subprocess. Check `--help` if unsure which flag applies.


**Update (2026-07-11, later still):** Correction to Step 36 Phase 4b's
status above -- it said "NOT YET IMPLEMENTED," which was stale. Verified
by reading source directly (not just this file): `jail.py` and `check.py`
DO fully implement the decided BUG-136 fix (attrib-only for all three
root-of-trust files on Windows, no icacls), with matching regression
tests in `test_jail.py`/`test_check.py`. Full suite: 1309 passed, 3
skipped. Remaining, confirmed still genuinely undone: `contract.py`'s
`check_secure()` still hard-requires an icacls deny ACE on `elevated.py`,
contradicting `jail.py`'s new behavior. `mocdem contract` currently shows
0 violations only by coincidence -- `elevated.py` is carrying a stale
icacls ACE left over from before the fix landed (the new `lock()`/
`unlock()` code never applies or clears icacls anymore, so an old ACE
just persists silently until touched). A real unlock->lock cycle under
the new code will make the stale ACE disappear and `contract.py` will
then start reporting a false violation. `test_contract.py`'s own tests
still assert the old requirement too. Logged as an update to BUG-136
(stayed open, note appended) rather than a new bug, since it's the same
underlying fix, incompletely applied.

**Next action for Step 36 Phase 4b specifically:** update `contract.py`'s
`check_secure()` to drop the `has_deny_write` requirement for
`elevated.py` (attrib-only is correct there per `jail.py`'s own
docstring), update `test_contract.py` to match, then do a real
unlock/lock cycle to confirm `mocdem contract` still passes -- for the
right reason this time, not a stale ACE. Then the rest of Phase 4b's
original checklist (VERIFY, commit, update step-36 file's BUG-136
section, Phase 5 VM verification) still applies.

**Also found while checking this (relevant to Step 37, not Step 36):**
`mocdem project` is NOT a new command group -- it already exists
(`project_app` in `cli.py`, backed by `project_cmds.py`), with `list`,
`remove`, `scan`, `sync`, `clean`, `run`, `set-run` from Step 08. Step
37's roadmap file currently says "New `mocdem project` Typer sub-app" --
that's stale/wrong and needs correcting to "extend the existing
`project_app`/`project_cmds.py`" before Step 37 implementation begins.
Not fixed yet in the step-37 file as of this note.

**Update (2026-07-11, final):** Step 36 Phase 4b is now genuinely
complete -- the "next action" flagged in the update just above
(contract.py's check_secure() still requiring an icacls deny ACE on
elevated.py) has been done. `contract.py` updated: elevated.py's check
now requires attrib-lock only, and mcp_server.py's check was strengthened
from an existence-only, informational check to a real attrib-lock
verification (it was the file the original hang was actually reproduced
on, so there's no reason to check it less strictly than the other two).
3 new tests in test_contract.py. Full suite: 1311 passed, 3 skipped (1
known pre-existing unrelated flake). Ruff clean. Commits: CLI 80e68c9
(jail.py/check.py) + f4e0191 (contract.py completion).

**BUG-136 marked fixed in the tracker**, live-verified four independent
ways: `mocdem jail status` shows all three root-of-trust files "locked
(attrib)", no icacls anywhere; the live DevMCP server itself ran
throughout this verification with mcp_server.py in that exact locked
state (the original repro scenario, now clean); `mocdem check` shows
W011/W012 both PASS with "attrib +R [OK]" (previously WARN); `mocdem
contract` shows SECURE: PASS, 0 violations. The step-36 file's BUG-136
section has been rewritten to match (old "race condition" framing kept
in a collapsed `<details>` block for history, actual root cause and fix
documented above it).

**Step 36 status, all phases:**
- Phase 1 (export/install POSIX pipeline): DONE.
- Phase 2 (security POSIX layer): DONE.
- Phase 3 (test-suite POSIX portability): DONE for BUG-114; BUG-126/127
  still deliberately uncoded, need a live Fedora VM traceback.
- Phase 4 (standalone): DONE -- BUG-117 (found already-fixed), BUG-125,
  BUG-136 all complete.
- Phase 5 (Fedora VM live verification): NOT STARTED. Needs Sensei to
  boot the VM. This is the only remaining work in Step 36: verify
  111/116/128/129/132/115/130/134 (the POSIX-behavior bugs marked
  needs_verification, not fixed, until this runs) on real Linux, plus get
  real tracebacks for 126/127 and write their fixes live, plus the VM's
  own DNS-persistence item (BUG-124).

Step file: `Docs\development\roadmap\step-36-posix-portability-and-bug-sweep.md`

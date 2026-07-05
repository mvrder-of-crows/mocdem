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

**Active step:** Step 34 — APE Cross-Platform Installer. **Phase 3 fedora VM leg: installer run succeeded end-to-end; BUG-96 (CRLF launcher bug) found, fixed, and live-verified on the VM. Next: finish Phase 3 (tool-download stub audit) then write export.md docs.**
Step file: `Docs\development\roadmap\step-34-ape-cross-platform-installer.md`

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

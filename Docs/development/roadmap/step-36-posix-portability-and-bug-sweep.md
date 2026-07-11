# Step 36 — POSIX Portability & Full Bug Sweep

**Scope:** 16 of 18 open MoC-DEM environment bugs. Out of scope: BUG-87
(pgvector/PG18 — upstream packaging, not our code, documented as a caveat
only) and BUG-109 (GND-prototype project, separate tracker).

**Standing rule:** a POSIX fix is `needs_verification` until it passes on
the real Fedora VM. Windows-host unit tests are necessary, not sufficient
(BUG-96/110/113 precedent). Phase 5 is the only phase that turns
`needs_verification` into `fixed`.

**Session-limit rule:** heartbeat at every phase boundary and mid-Phase-1
(the largest phase). Each phase ends in one commit, so an interrupted
session always resumes at a clean, self-consistent point.

---

## Pre-flight
1. `run_mocdem check` — confirm 29/29, W011 PASS.
2. `git_status` CLI — must be clean.
3. `git_checkpoint` CLI — revert point for the whole sweep.

**→ heartbeat**

---

## Phase 1 — Export/Install platform pipeline

### BUG-133 (root cause) — export bundles entire `Tools/manifests/`
**File:** `CLI/src/mocdem/export.py`, `_should_include()`, L436-438.

Current:
```python
if tool_name == "manifests":
    return True
return False
```
This matches on `parts[1] == "manifests"`, true for every file under the
dir — no filtering by which tool a manifest belongs to.

Fix:
```python
if tool_name == "manifests":
    # Only bundle mandatory tool manifests (python/uv/git today), read
    # from each manifest's own "mandatory" field (same field check.py's
    # _load_manifests already respects) -- never the whole directory.
    if len(parts) < 3:
        return False                      # bare Tools/manifests/ dir entry
    if parts[2] in ("user", "project-types"):
        return False                      # never bundle these subtrees
    manifest_path = self._root / "Tools" / "manifests" / parts[2]
    try:
        data = json.loads(manifest_path.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return False
    return bool(data.get("mandatory", False))
return False
```
No hardcoded `{"python","uv","git"}` set — reads the manifest's own field,
so a future `mandatory: true` tool ships automatically.

**Test:** `test_export.py` — seed fake `Tools/manifests/` with
`python.json` (`mandatory: true`) and `node.json` (`mandatory: false`),
assert only python.json included; assert `project-types/*` excluded.

### BUG-131 — restore reinstalls every manifest found
**File:** `CLI/src/mocdem/snapshot.py`, `restore()`, ~L274-298.

Insert immediately after `restored_tools` is first assembled, before the
reinstall loop:
```python
# Only reinstall tools genuinely part of the captured environment --
# present in the snapshot's own config.json "tools" section -- not
# merely any manifest filename that rode along in Tools/manifests/.
archived_cfg = json.loads(
    (restore_root / "config.json").read_text(encoding="utf-8")
)
live_tool_keys = set(archived_cfg.get("tools", {}).keys())
restored_tools = [t for t in restored_tools if t.lower() in live_tool_keys]
```
Then print the final `restored_tools` list and require confirmation
(unless `--force`) before the reinstall loop runs.

**Test:** `test_snapshot.py` — archive with `config.json["tools"]` =
`{python, uv, git}` but `Tools/manifests/` containing `node.json` too;
assert `restore()` never attempts to reinstall node.

**Both fixed in the same commit** — two halves of one defect (over-bundle
at capture vs. blind-trust at restore).

### BUG-111 + BUG-116 — ALREADY IMPLEMENTED, verify-only
Confirmed on disk this session:
- `Setup/install.py` L255-274: `PLATFORM_ONLY_FILES` dict +
  `_FILE_PLATFORMS` inverted lookup, built at import time.
- `Setup/install.py` L437+, wired at L1017-1021: `generate_linux_desktop_file()`
  called when `_os() == "Linux"`.
- `CLI/src/mocdem/check.py` L424-458: W000 winget row omitted entirely on
  non-Windows (no PASS/WARN/FAIL row at all — "Step 35 / BUG-111" comment
  at L425).

**No code to write.** Move both to Phase 5's verification checklist:
confirm zero `.ps1`/`.bat` in a Linux extraction, `.desktop` present,
W000 shows a clean skip (no row) in `mocdem check` output on the VM.

### BUG-128 — TREE.md not in path-rewrite targets
**File:** `Setup/install.py`, `phase_extract()`.

Preferred fix (per the bug's own second fix_direction option — simpler
and more robust than rewriting a Windows-built tree in place): **don't
bundle TREE.md in the export archive at all.** Add `TREE.md` to
`export.py`'s scaffold exclusion list, and add a post-extract step in
`phase_extract()` that runs `mocdem map` fresh on the target once paths
are known-correct. This means TREE.md is never trusted cross-platform —
it's always native-generated.

**Test:** `test_install_py.py` — assert a fresh extraction either has no
TREE.md until `mocdem map` runs, or that `mocdem map`'s output contains
zero `C:` tokens post-extract on a simulated POSIX target.

### BUG-129 — scoop-bucket Windows binaries extracted wholesale on POSIX
**File:** `CLI/src/mocdem/install_tool.py`, source/asset resolution
(~L193-208, ~L395-410).

**Strengthened finding overrides the original fix_direction:** patching
just the `bin` field (option a) is insufficient — scoop manifests describe
Windows *download URLs*, so the wrong-platform archive gets extracted
regardless of what the bin field says (confirmed: `mocdem install node` on
the VM extracted `node.exe`, `nodevars.bat`, `install_tools.bat`). The only
sufficient fix is **option (b): exclude scoop-bucket as a source entirely
on non-Windows.**

Fix, in the manifest-source resolution loop:
```python
if source_type == "scoop-bucket" and platform.system() != "Windows":
    continue  # scoop-bucket is Windows-only; never a valid POSIX source
```
Also update `check.py`'s `_has_alternate_install_provider()` to stop
counting `scoop-bucket` as a viable non-Windows provider (it currently
overcounts, which is why W000's WARN-vs-FAIL logic can be wrong on POSIX
too).

**Test:** `test_install_tool.py` — simulate POSIX platform, assert
scoop-bucket source is skipped in resolution; `test_check.py` — assert
`_has_alternate_install_provider()` returns `False` on POSIX when
scoop-bucket is the only configured source.

### BUG-132 — stale Windows `vm` (qemu.exe) entry survives extraction
**File:** `Setup/install.py`, `phase_extract()`, near
`_update_config_tool_paths()`.

Generalize the BUG-110 pattern: after python/uv/git are re-resolved,
revalidate every remaining `config["tools"]` entry — if its `exe` path
doesn't exist on the current platform, drop the entry (it repopulates
naturally when the user installs that tool on the target).
```python
def _scrub_stale_tool_entries(cfg: dict) -> dict:
    """Drop any tools.* entry whose exe path doesn't exist on this
    platform (BUG-132) -- e.g. a Windows qemu.exe entry surviving a
    POSIX extraction. python/uv/git are already freshly re-resolved by
    _update_config_tool_paths and are exempt from this check."""
    exempt = {"python", "uv", "git"}
    for name in list(cfg.get("tools", {}).keys()):
        if name in exempt:
            continue
        exe = cfg["tools"][name].get("exe", "")
        if exe and not Path(exe).exists():
            del cfg["tools"][name]
    return cfg
```
Call this at the end of `phase_extract()`, after the config is loaded and
before it's written back.

**Test:** `test_install_py.py` — config with a Windows `vm.exe` path on a
simulated POSIX extraction; assert the entry is dropped.

**→ VERIFY:** `run_project_check(test)` + `run_ruff_check` on CLI.
**→ `git_commit`** "Phase 1: export/install POSIX platform pipeline —
BUG-133/131/128/129/132 (111/116 verify-only)".
**→ heartbeat — critical checkpoint, largest phase.**

---

## Phase 2 — Security POSIX layer

### BUG-115 — chattr Operation-not-permitted on POSIX root-of-trust files
**File:** `security_provider.py`, `POSIXSecurityProvider`.

This is a genuine capability limitation, not a pure code bug — a normal
user process can't set `chattr +i` without `CAP_LINUX_IMMUTABLE`, and
MoC-DEM's own elevated-password layer doesn't grant real OS capabilities.
**Needs a policy decision before implementing — flagging for Sensei:**
(a) shell out via `sudo chattr` when available (adds a sudo dependency +
prompt), or (b) fall back to chmod-only with an honest **WARN**, not a
silent PASS (matches BUG-121's already-landed `_check_dual_layer_locked()`
on the check side — this is the lock side's counterpart). **Recommend (b)**
as the default — no new privilege escalation surface — with the fix:
```python
# In POSIXSecurityProvider.lock():
try:
    subprocess.run(["chattr", "+i", str(path)], check=True, capture_output=True)
    return LockResult(ok=True, layer="chattr+chmod")
except subprocess.CalledProcessError:
    # Immutable bit needs root; chmod-only is the honest fallback --
    # never silently report full lock when only the weak layer applied.
    return LockResult(ok=False, layer="chmod-only",
                       detail="chattr requires root; only chmod 0444 applied")
```
`jail_status_label()` (Phase 2's BUG-134 fix, below) must surface
`layer="chmod-only"` as a visible partial-lock state, not blend it into a
generic PASS.

### BUG-134 — jail.py hardcodes icacls terminology on POSIX
**File:** `security_provider.py` (new methods), `jail.py` (consumers).

Add to `SecurityProvider` ABC + both implementations:
```python
def strong_lock_name(self) -> str: ...          # "icacls" / "chattr"
def manual_lock_fallback_text(self, path, user) -> str: ...
```
In `jail.py`: rename `_set_icacls_deny`/`_clear_icacls_deny`/
`_has_icacls_deny` → `_set_strong_deny`/`_clear_strong_deny`/
`_has_strong_deny` (behavior unchanged, delegates to `get_provider()`
either way). Replace every hardcoded `"icacls"`/`"attrib +R"` literal in
`jail_status_label()`, docstrings, the non-interactive fallback message,
and `observer.record()`'s logged action text with calls through
`provider.strong_lock_name()` / `provider.manual_lock_fallback_text()`.

**Test:** `test_jail.py` — assert POSIX provider's status label says
"chattr", not "icacls"; assert fallback text is a real POSIX command.

### BUG-130 — GIT_SSH_COMMAND injection Windows-only
**File:** `CLI/src/mocdem/proxy.py`, the BUG-81 ssh-binary resolution.

Current: derives `<git_exe>/../../usr/bin/ssh.exe` — a Git-for-Windows
layout assumption that silently no-ops on POSIX (`_ssh_exe.exists()` is
just `False`).

Fix:
```python
import shutil

if platform.system() == "Windows":
    _ssh_exe = git_install_dir / "usr" / "bin" / "ssh.exe"
else:
    resolved = shutil.which("ssh")
    _ssh_exe = Path(resolved) if resolved else None

if _ssh_exe and _ssh_exe.exists():
    env["GIT_SSH_COMMAND"] = (
        f'"{_ssh_exe}" -i "{jailed_key}" '
        f'-o UserKnownHostsFile="{known_hosts}" -o BatchMode=yes'
    )
```
Same `GIT_SSH_COMMAND` construction either branch — only the binary
resolution differs.

**Test:** `test_proxy.py` — mock `shutil.which('ssh')` returning
`/usr/bin/ssh` on a simulated POSIX platform; assert `GIT_SSH_COMMAND` is
set with the jailed key and `BatchMode=yes`.

### BUG-118 — no non-destructive elevated-password verify
**File:** `elevated.py`, `cli.py`.

Add `mocdem elevated-password verify`:
```python
def verify_password() -> bool:
    """Prompt once, hash, compare to stored hash. Never performs an
    elevated action; never writes FAILED_AUTH (BUG-118) -- logs a
    distinct VERIFY_CHECK tag instead, keeping the real audit trail clean."""
    entered = getpass.getpass("Elevated password: ")
    stored_hash = _load_stored_hash()
    matches = hashlib.sha256(entered.encode()).hexdigest() == stored_hash
    _log_elevated_event("VERIFY_CHECK", matched=matches)
    return matches
```
Wire as a `cli.py` subcommand under the existing `elevated` app; print
`"✓ matches"` / `"✗ does not match"`, exit 0/1.

**Test:** `test_elevated.py` — correct password → True, VERIFY_CHECK
logged; wrong password → False, VERIFY_CHECK logged; assert no
FAILED_AUTH entries from this path either way.

**→ VERIFY** full suite + ruff. **`git_commit`** "Phase 2: security POSIX
layer — BUG-134/130/118 (BUG-115 policy-gated, see note)".
**→ heartbeat.**

---

## Phase 3 — Test-suite POSIX portability

Must land before Phase 5 or the VM run drowns in false failures
(BUG-94/95/96-class confusion).

### BUG-114 — test_contract.py hardcoded Windows root
**File:** `CLI/tests/test_contract.py`, shared fixture/`_cfg()` builder in
`TestCheckPortable`/`TestCheckAgnostic`.

Fix:
```python
# Before: cfg["paths"]["root"] = "C:\\MoC-DEM"  (hardcoded, breaks POSIX)
cfg["paths"]["root"] = str(tmp_path)   # or tmp_path.as_posix()
```
Every file written by the test must live under `tmp_path` so
`f.relative_to(cfg["paths"]["root"])` always succeeds regardless of
platform.

### BUG-126 — winget hard-fail tests: `KeyError: 'meta'` on Linux
**Status: undiagnosed** — only a summary line was seen, no traceback.
**Do not guess a fix.** First action in Phase 5 test-leg: re-run
`uv run pytest tests/test_check.py -k winget_missing -v` on the VM, get
the real traceback, then patch based on what's actually missing (likely a
manifest fixture missing a `meta` key that `check.run()`'s manifest-load
path expects). Patch + regression test written live once root-caused.

### BUG-127 — `test_cache_displaced_evicts_prior` FileNotFoundError on Linux
**Status: undiagnosed** — same treatment. First action: re-run
`uv run pytest tests/test_versions.py::test_cache_displaced_evicts_prior -v`
on the VM. Likely the test assumes `Tools/.cache/demo` exists without the
fixture creating it — confirm via traceback before patching.

**→ VERIFY** (BUG-114 only, on Windows host — 126/127 need the VM).
**`git_commit`** "Phase 3: BUG-114 fixture fix; 126/127 flagged
undiagnosed for Phase 5 live traceback".
**→ heartbeat.**

---

## Phase 4 — Standalone bugs

### BUG-117 — init.py misses tool_exe_keys alias
**File:** `CLI/src/mocdem/init.py`, `_check_tool_installed()`.

One-line fix — this file already has the correct resolver a few hundred
lines down:
```python
# Before:
#   exe = cfg["tools"].get(tool, {}).get("exe")
# After:
exe = _resolve_tool_exe(tool, cfg)   # reuses tool_exe_keys alias map,
                                       # same helper proxy.py/sync.py/run.py
                                       # already use
```
**Test:** `test_init.py` — manifest declaring `tool="npm"` aliased via
`tool_exe_keys` to `tools.node.npm`; assert `_check_tool_installed`
returns True.

### BUG-125 — TREE.md noise from pytest/ruff cache dirs
**File:** sync's ignore-pattern list (wherever `fs.export_exclude`-style
ignore globs live for the map/sync diff — likely `map.py` or `sync.py`).

Add outright ignore patterns:
```python
SYNC_IGNORE_GLOBS += [
    ".pytest_cache", "pytest-cache-files-*", ".ruff_cache",
]
```
These are ephemeral build artifacts — never tracked/diffed, not
fuzzy-renamed.

**Test:** `test_sync.py`/`test_map.py` — assert a randomly-named
`pytest-cache-files-<hash>` dir produces zero rename/missing-path entries
across two successive syncs.

### BUG-136 — jail lock hangs DevMCP connection post-restart [FIXED]
**STATUS: this section is superseded by the actual investigation and fix,
done live on 2026-07-11. Original framing below (kept for history) turned
out to be entirely wrong — this was never a race condition.**

<details>
<summary>Original planning (superseded, kept for history)</summary>

**File:** `mcp_server.py` — root-of-trust, needs the staged-file workflow
(same as BUG-103/122).

Root cause not yet determined between two candidates (old process still
holding the file vs. inherently unsafe to lock a live-held file). Fix
direction requires a **deliberate, controlled repro**, not a guess:
1. Stop DevMCP fully (not just restart).
2. Confirm via process enumeration that nothing holds `mcp_server.py` open.
3. Lock, restart, confirm clean → isolates whether full-stop is sufficient.
4. If yes: the fix is procedural — `mocdem jail lock` should verify no
   process holds a handle on `mcp_server.py` before applying the deny ACE,
   and refuse with a clear error if one does.

**Data point (2026-07-11):** an unrelated DevMCP hang occurred mid-session
during this very planning pass (plain grep calls, no jail lock involved) —
logged here as a supplementary occurrence for whoever investigates BUG-136,
not as a root-cause claim; the two hangs may or may not share a cause.
*(Correction, later the same session: these hangs were confirmed by
Sensei to be wifi-related, not BUG-136 — dismissed, not a real data point.)*

</details>

**ACTUAL ROOT CAUSE (found via the deliberate repro above, done live with
Sensei):** not a race condition at all. Sensei ran the exact repro: fully
stopped DevMCP, ran `mocdem jail lock` while stopped (so nothing held
`mcp_server.py` open), then tried to restart — **the server failed to
connect.** This matched something Sensei recalled: icacls's deny ACE
blocks reads too, in practice, even with only nominal write/append/delete
rights listed (no read bits on paper).

Confirmed empirically via `run_python_inline` against `elevated.py`
(icacls+attrib-locked at the time):
- `os.access(path, os.R_OK)` → **True** (nominal permission bits say
  readable)
- `path.read_text()` → **`PermissionError: Permission denied`** (the real
  `CreateFile`-level check disagrees with `os.access()` entirely)
- Control test on `jail.json` (attrib-only, no icacls): read succeeds,
  AND write is still correctly blocked — proving `attrib +R` alone is
  fully sufficient for write protection, no icacls needed for that.

**This is BUG-47 recurring on a second/third file.** BUG-47 already
established and fixed this exact defect for `jail.json` (attrib-only,
icacls never applied, specifically because it needs to stay readable).
The false assumption in `jail.py`'s original design was that
`mcp_server.py`/`elevated.py` were "safe to icacls-lock" because they're
"read once at process start and never again" — true for their *normal*
runtime read pattern, false the moment anything (a restart, an edit)
needs to read them again. icacls-deny functions as a read+write block
regardless of which rights are nominally listed — safe only on a file
NOTHING ever reads at runtime. None of the three root-of-trust files
qualify: `jail.json` is read constantly, `mcp_server.py` at every server
start, `elevated.py` on every elevated call.

**Decision (discussed and agreed with Sensei):**
- Drop icacls entirely — Windows becomes **attrib-only for all three
  files**, matching `jail.json`'s existing BUG-47 treatment exactly. A
  real, deliberate reduction in Windows lock strength, accepted because
  icacls was never delivering meaningful extra protection (didn't stop a
  determined local user, actively broke reads/restarts).
- Explicitly did **NOT** drop POSIX's `chattr` for cross-platform
  symmetry — considered and rejected. `chattr +i` has no equivalent
  read-blocking defect (kernel-enforced immutable bit blocks
  writes/renames/deletes, reads unaffected) and is strictly stronger than
  attrib (blocks root too). Dropping a working mechanism because a
  different, broken mechanism on a different platform needs to go would
  be symmetry for its own sake, not a real reason. BUG-115's `sudo -n`
  fallback is the accepted caveat: the POSIX strong tier only actually
  engages when passwordless sudo for chattr is configured.
- `check.py`'s W010–W012 and `contract.py`'s SECURE check both updated to
  treat Windows attrib-only as the correct, complete locked state (not
  WARN-worthy) — the checks were wrong, not the lock.

**Implementation (all in agent-writable files — no `mcp_server.py` source
change needed, so no staged-file handoff was required for this one):**
- `jail.py`: `lock()`/`unlock()` gain a `platform.system() == "Windows"`
  branch that treats every file like `jail.json`'s existing attrib-only
  path; `_lock_status()` reports attrib-only as `locked (attrib)` on
  Windows, never `partial`. Module docstring rewritten to document the
  per-platform policy (see file for full text).
- `check.py`: `_check_dual_layer_locked()` gains the same platform
  branch — Windows: `readonly` alone → PASS; POSIX: unchanged dual-layer
  requirement (BUG-121's fix stays valid there, since chattr has no
  read-blocking defect to route around).
- `contract.py`: `check_secure()`'s `elevated.py` and `mcp_server.py`
  checks both require attrib-lock only, no `has_deny_write()`.
  `mcp_server.py`'s check was strengthened from existence-only to a real
  lock-state check in the same pass (previously permissive/informational
  only, per a stale W011-is-a-WARN comment that no longer applied).

**LIVE-VERIFIED four independent ways** (2026-07-11): `mocdem jail
status` shows all three files `locked (attrib)`, no icacls anywhere; the
live DevMCP server itself ran throughout this verification with
`mcp_server.py` in that exact locked state — the original repro scenario,
now clean; `mocdem check` shows W011/W012 both `PASS` with `attrib +R
[OK]`; `mocdem contract` shows `SECURE: PASS, 0 violations`.

Regression tests added/updated in `test_jail.py`, `test_check.py`,
`test_contract.py`. Full suite green modulo one known pre-existing
unrelated flake. **Marked fixed in the tracker** — this is a genuine
Windows-host fix, not something that needs Phase 5 VM verification (the
POSIX side of this, chattr, was untouched and already covered by
BUG-115's own verification path).

**→ VERIFY** (117/125/136 on Windows host). **`git_commit`** "Phase 4:
BUG-117/125/136 complete".
**→ heartbeat.**

---

## Phase 5 — Fedora VM live verification (needs Sensei)

1. Boot VM; `mocdem jail unlock` (elevated).
2. Push fresh `.com` via paramiko pattern; extract clean.
3. **Confirm Phase 1:** Linux launcher set only [111/116 verify-only];
   only mandatory manifests present [133/131]; no scoop-bucket Windows
   binaries for any installed tool [129]; `TREE.md` has no `C:` node
   [128]; no stale `vm` entry [132]; `mocdem check` W000 shows clean skip.
4. **Confirm Phase 2:** `jail lock` — either sudo succeeds or an honest
   WARN, never silent PASS [115]; `jail status` says "chattr" not
   "icacls" [134]; git-over-SSH works through the jailed key [130];
   `mocdem elevated-password verify` behaves correctly [118].
5. **Confirm Phase 3:** full suite on the VM — get real tracebacks for
   126/127, patch live, re-run to green; confirm 114 passes.
6. **BUG-136:** manual `mcp_server.py` swap; deliberate stop→lock→restart
   repro per the fix above.
7. Re-lock jail; `git_push`.

**Only after each leg passes:** `mark_bug_fixed` per bug, live-verification
note. **→ `session_end`.**

---

## Rationale summary
- **Root before symptom:** 133→131, 111→116 (already done), 115→134.
- **Two bugs (126/127) deliberately left un-coded** — writing a guessed
  fix for an unseen traceback is how BUG-69-class "fixed but never
  actually reachable" bugs happen. Real traceback first, always.
- **One bug (115) deliberately left as a flagged decision, not a fix** —
  it's a capability/policy question (sudo vs. honest WARN), not a code gap.
- **Mechanical phases (1-4) before the only-Sensei phase (5)** so a session
  death loses only re-run time, never unrecoverable state — every phase is
  independently committed.

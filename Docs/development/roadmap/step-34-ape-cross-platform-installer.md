# Step 34 — APE Cross-Platform Installer

## Status
TODO

## Depends on
Step 10 (export) — hard dependency (extends `mocdem export`).
Step 19 (manifest platform resolver) — pattern reuse (per-OS dictionaries
for scaffold tool sources in install.py).
Step 25 (cross-platform validation) — the fedora VM + paramiko push workflow
is the verification harness for this step.
Closes: **BUG-96** (no Linux/macOS bootstrap equivalent of install.ps1).

## What this step covers
A single platform-agnostic installer executable, built via
`mocdem export scaffold --ape`, that runs on Windows, Linux, and macOS
(x86-64) from one file with zero runtime dependencies on the target machine.

The mechanism is Cosmopolitan libc's **Actually Portable Executable (APE)**
format. Key facts this design relies on:

1. An APE binary is simultaneously a valid Windows PE, a Unix
   self-bootstrapping script, and — critically — **a valid ZIP archive**.
   Files appended to the binary with any zip tool are readable at runtime
   via `/zip/...` paths.
2. Justine Tunney ships **Actually Portable Python** (`python.com`) — a
   full CPython 3.11 built with cosmocc. One file, full stdlib
   (`zipfile`, `urllib`, `shutil`, `ctypes`), runs on all target OSes.
3. Therefore the bootstrap executable IS Python. No C is compiled at
   export time, no cosmocc toolchain is needed on the export machine,
   and the chicken-and-egg problem (install.py needs Python; a fresh
   machine has none) dissolves.

The existing IExpress `--exe` path stays untouched as the Windows-native
option. `--ape` is a parallel output format.

## Architecture

### Build time (on the exporting machine)
```
mocdem export scaffold --ape
  1. Build archive.zip            (existing export path, zero changes)
  2. Copy cached python.com  ->   Archives/MoC-DEM-installer.com
  3. zipfile.ZipFile(installer, "a"):
       append  .args             ("/zip/install.py" — APE default-argv file)
       append  install.py        (from Setup/install.py)
       append  archive.zip       (the scaffold export)
  4. Done. One file, ~35 MB + archive size.
```

### Run time (on the target machine)
```
Windows: rename to .exe (or ship pre-renamed), double-click
POSIX:   chmod +x MoC-DEM-installer.com && ./MoC-DEM-installer.com

  python.com boots -> reads /zip/.args -> runs /zip/install.py:
    1. Detect platform (sys.platform)
    2. Prompt install dir  [C:\MoC-DEM]  /  [~/MoC-DEM]
    3. zipfile-extract /zip/archive.zip -> dest
    4. Root-path rewrite in config.json / startdev.* / MoC-DEM.bat
       (port of install.ps1's Update-ConfigPath)
    5. Download scaffold tools pinned by Setup/scaffold_versions.json,
       per-OS source URLs (platform-resolver dictionary pattern)
    6. Write startdev.ps1 (win32) or startdev.sh (posix)  <- BUG-96 fix
    7. Print next-steps banner
```

## python.com acquisition and caching
- python.com is **baked-in bootstrap infrastructure**, same doctrine class
  as python/uv/git (BUG-51) — it may be referenced by name in export.py
  with an `# agnostic-ok` annotation, but its download URL and cached
  path MUST come from config, never hardcoded:
  ```json
  "export": {
    "ape_runtime": {
      "path": "Tools/APE/python.com",
      "url": "<pinned release URL>",
      "sha256": "<pinned hash>"
    }
  }
  ```
- `--ape` errors with clear acquisition instructions if the cached file
  is missing or fails the hash check. Auto-download is a nice-to-have,
  not required for v1 (user can download once manually).
- Pin an exact release. Do NOT float "latest" — APE loader behaviour and
  the `.args` convention must be verified against one known build.

**ACQUIRED (2026-07-03):** Runtime is in place. Source: `ahgamut/superconfigure`
release `z0.0.65`, asset `pypack1.zip` (the archive's internal binary is
named `pypack1`, not literally `python.com` — this is normal, APE doesn't
care about filename). Live-verified: copied to `.exe` and ran
`--version` -> `Python 3.11.4`. Cached at `Tools/APE/python.com`
(48,147,915 bytes). SHA256:
`a3242f1cde7476db93923760e51995296e0449c13ebb6537cc98f72c852acc2b`.
`config.json`'s `export.ape_runtime` block is now fully populated (path,
source, release_tag, asset, url, sha256, verified_version, acquired).
`Tools/APE` added to `fs.export_exclude` — the cached runtime rides along
in the `.ape` build via `_build_ape_installer`, not as ordinary export
payload. Phase 0 spike (below) can now proceed.

## Phase 0 — Spike (do this FIRST, before any porting work)
Two load-bearing assumptions must be verified with a hello-world before
anything else is built. If either fails, the design changes.

- [x] **`.args` auto-run**: append `.args` containing `/zip/install.py`
      plus a trivial `install.py` (print platform, exit) to a copy of
      python.com using Python's `zipfile` in append mode. Run it on
      Windows. Expected: it prints and exits without needing CLI args.
      If `.args` is not honoured by the pinned build, fallback designs
      (in order): a wrapper `.py` at a path python.com auto-runs, or
      shipping a one-line launcher script per platform (worst case).
- [x] **zipfile-append validity**: confirm the appended binary still
      boots at all (i.e. Python's `zipfile` append preserved a store the
      APE loader accepts). The docs demonstrate the `zip` CLI; append
      mode should be equivalent since the trailing central directory is
      rewritten correctly — but verify, don't assume.
- [x] Push the same spiked binary to the fedora VM (paramiko workflow,
      `Temp\vm_full_push.py` pattern), `chmod +x`, run. Expected: same
      output. Note whether the APE loader self-installs (~/.ape) or
      self-modifies the header — document whichever happens.

**WINDOWS RESULTS (2026-07-03) — CONFIRMED, with one major correction to
the original design assumption:**

- A bare `__main__.py` at the zip root is **NOT** auto-run when the APE
  is invoked with zero arguments. CPython's normal "run a zip as a
  script" convention (`python archive.zip`) does not trigger just
  because the running executable IS the zip — with no `.args` present,
  invoking `spike.exe` with no arguments silently drops into the REPL
  and exits immediately on empty/closed stdin (no error, no output, no
  script executed). Confirmed via marker-file absence. Explicitly
  passing the script path (`spike.exe /zip/__main__.py`) DOES run it
  correctly, proving the file and interpreter both work — only the
  zero-argument auto-run path was the gap.
- **`.args` DOES work and is the correct mechanism.** A `.args` file at
  the zip root containing `/zip/__main__.py` (one path per line, no
  quoting needed) makes `spike.exe` with **zero arguments** run that
  script automatically. Verified via `zipfile.ZipFile(path, "a")` append
  — confirmed the resulting store is valid and the loader honors it.
  **`.args` completely overrides any CLI arguments passed at invocation**
  — `spike.exe somethingelse.py` still ran the `.args`-specified script,
  not `somethingelse.py`. This is actually desirable for a shipped
  installer (guarantees `install.py` always runs regardless of how the
  person double-clicks or invokes it) but means there is no easy way to
  pass flags through argv to an `.args`-launched script; any
  runtime configuration (e.g. `--skip-claude`) must be read some other
  way (env var, or prompted interactively) if needed post-ship.
- **CRITICAL correction to Phase 1's OS-detection design:** inside this
  Cosmopolitan CPython 3.11 build, `sys.platform` reports `'linux'` and
  `os.name` reports `'posix'` **even when actually running on Windows**.
  Only `platform.system()` (returns `'Windows'`) and
  `platform.platform()` (returns e.g.
  `'Windows-10.0-Cosmopolitan_4.0.2_MODE=x86_64'`) correctly report the
  true host OS. This makes sense in hindsight — Cosmopolitan presents a
  POSIX-shaped runtime layer uniformly across hosts, and this build's
  `sys.platform` reflects that layer, not the underlying OS. **install.py
  MUST use `platform.system()` for its OS branch, never `sys.platform`
  or `os.name`.** This is the opposite of every other file in this
  codebase (which correctly uses `sys.platform == "win32"` because they
  run under the *host's own* Python, not this embedded one) — the
  distinction matters and should be commented clearly in install.py to
  prevent a future agent from "fixing" it to match convention.
  No `cosmo` module is available in this build (`ImportError`) — do not
  rely on the `cosmo`-specific introspection some Cosmopolitan docs
  mention.
- Marker-file round trip (write a file, read it back after exit)
  confirmed working — filesystem writes from inside the APE reach the
  real host filesystem normally, at the process's actual cwd, not some
  virtualized location.
- Note: `platform.platform()` reported
  `'Windows-10.0-Cosmopolitan_4.0.2_MODE=x86_64'` even though the test
  host is actually Windows 11 — this is a known OS-level quirk (Windows
  keeps `10.0` as the reported NT major.minor version string for
  compatibility on Windows 11; the build number is what actually
  distinguishes them, not major.minor). Irrelevant to install.py's
  design since it only needs `platform.system() == 'Windows'`, which is
  correct on both.

Fedora VM leg: **DONE (2026-07-03).** VM booted manually by Sensei
(elevated auth must be answered interactively — DevMCP background jobs
cannot do this; confirmed as a hard requirement, not a bug). SSH login
username is `sensei` (not previously recorded anywhere in MoC-DEM config
— worth noting for any future VM-touching step file). Pushed a spiked
`spike_linux` binary (python.com + appended `__main__.py` + `.args`) via
paramiko (`uv run --with paramiko`, since Windows OpenSSH fails silently
through DevMCP per the Step 25 finding) to `/tmp/ape_test/` on the VM,
`chmod 755`, ran with zero arguments over SSH `exec_command`.

**Results — all confirmed:**
- `.args` auto-run works identically on Linux: zero-argument invocation
  ran `/zip/__main__.py` automatically, exit status 0, marker file
  written and read back correctly.
- **The Windows `sys.platform` anomaly is confirmed Windows-specific.**
  On real Linux, `sys.platform` correctly reports `'linux'` and
  `platform.system()` correctly reports `'Linux'` — both agree, unlike
  on Windows where `sys.platform`/`os.name` were wrong. This means
  `platform.system()` is the one thing that is correct on **both**
  platforms and confirms the Phase 1 design decision: install.py must
  use `platform.system()` universally for its OS branch, never
  `sys.platform`/`os.name`.
- `platform.platform()` on the VM: `'Linux-7.0.12-201.fc44.x86_64-...'`
  (Fedora 44, kernel 7.0.12) — consistent, sane.
- **APE self-install artifact confirmed:** first run created
  `~/.ape-1.10` (9249 bytes, executable, owned by the invoking user) in
  the SSH user's home directory. This is Cosmopolitan's documented APE
  loader helper — used to execute APE binaries without relying on
  `binfmt_misc` registration for the `MZqFpD` magic on the host. It is
  small, one-time-per-user, and non-destructive, but **install.py's
  documentation/UX should mention this** so a first-time Linux/macOS
  recipient isn't alarmed by an unexpected dotfile appearing in their
  home directory. No modification to the binary itself was observed
  (`md5sum` of the pushed file was stable across the session).

**Phase 0 is now fully complete — all three checklist items done.**
Ready to proceed to Phase 1 (porting `install.ps1` → `Setup/install.py`).

## Phase 1 — Port install.ps1 -> Setup/install.py
The real work of this step. install.py is **generated-for-target
installer source**, the same justified-exception category as
_BOOTSTRAP_PS1 (Step 23 audit note): hardcoded default paths like
`C:\MoC-DEM` / `~/MoC-DEM` inside it are `# agnostic-ok` — there is no
config.json on the target yet.

Constraints:
- Pure stdlib only. It runs under Cosmopolitan CPython 3.11 — assume
  nothing pip-installable, no Rich, no requests. `urllib.request`,
  `zipfile`, `shutil`, `hashlib`, `platform`, `subprocess` only.
- Must be runnable standalone too (`python install.py` next to an
  extracted zip) — detect whether `/zip/archive.zip` exists (APE mode)
  or fall back to a sibling `archive.zip` / already-extracted tree.
  This keeps it testable without rebuilding the binary every iteration.
- Windows branch must reach functional parity with install.ps1:
  - [x] Root auto-detect / prompt, dir creation
  - [x] archive extraction (long-path safe: use `\\?\` prefix on win32
        only — see BUG-95 lesson in export.py's `_longpath`)
  - [x] Update-ConfigPath port (single- and double-backslash forms)
  - [x] scaffold tool downloads pinned by scaffold_versions.json
  - [x] Claude Desktop config template step (port, keep -SkipClaude
        equivalent flag)
  - [x] Git identity setup prompt (port, keep -SkipGitSetup equivalent)
  - [x] verify.ps1 equivalent checks or explicit deferral note
- POSIX branch (v1 scope — BUG-96 closure, not full parity):
  - [x] Extraction + root-path rewrite (forward-slash forms)
  - [x] startdev.sh generation
  - [x] scaffold tool downloads where per-OS URLs exist; where a tool
        has no POSIX source yet, print a clear TODO line instead of
        failing the whole install
- scaffold tool sources: extend scaffold_versions.json (or a sibling
  `scaffold_sources.json`) with per-OS URL dictionaries using the exact
  fallback semantics of `platform_resolver.resolve()` — do not invent a
  second resolution convention. install.py vendors a minimal copy of
  the resolver logic (it cannot import the CLI package — nothing is
  installed yet).


**PHASE 1 COMPLETE (2026-07-03):** Setup/install.py written (pure stdlib,
importable, APE+standalone mode detection). scaffold_sources.json added for
per-OS URLs. 25 unit tests in CLI/tests/test_install_py.py; full suite
1157 passed, 3 skipped, ruff clean. Committed b2ac149.
Ready to proceed to Phase 2 (export.py _build_ape_installer + --ape flag).

## Phase 2 — export.py integration
- [x] `_build_ape_installer(zip_path, ape_path, root)` in export.py:
      copy cached runtime, hash-check it, zipfile-append `.args` +
      `Setup/install.py` + `archive.zip`, report size.
- [x] `--ape` flag in cli.py export command, parallel to `--exe`.
      `--exe --ape` together is allowed (builds both from the one zip).
- [x] Output naming: default `MoC-DEM-<mode>-<ts>.com`; if `--out`
      ends in `.com` or `.exe`, honour it (an APE runs under either
      extension — `.exe` is friendlier for Windows recipients).
- [x] Post-export deploy instructions: replace the BUG-96 "not
      available yet" branch with real POSIX instructions
      (`chmod +x`, `./file`), keep the Windows block.
- [x] observer.record + Logbook entry, matching the `--exe` pattern.

**PHASE 2 COMPLETE (2026-07-03):** Committed `64cd11b`. All checklist items
done. `_build_ape_installer` + `--ape` flag + output-naming + POSIX deploy
instructions + observer `--ape` suffix all landed. Fixed a real collision
bug found during integration: `--ape --out X.com` wrote the zip to `X.com`
then clobbered it with the python.com runtime copy — output-path resolution
rewritten with explicit `--ape` handling (derives a distinct `.zip`,
parallel to `--exe --out X.exe`), replacing the brittle
`"ape_path" not in dir()` guard. Also fixed missing module imports in
test_export.py (shutil/zipfile/pytest) that would have failed the WIP
`TestBuildApeInstaller` tests at collection. Tests: `TestBuildApeInstaller`
(5) + `TestApeOutputNaming` (4, new) — full suite 1166 passed, 3 skipped,
0 failed; ruff clean; `mocdem contract` clean. Ready for Phase 3.

## Phase 3 — Live verification (Done gate)
- [x] Full cycle on Windows host: `mocdem export scaffold --ape`,
      copy the .com to a temp dir OUTSIDE the jail... **no** — outside
      the jail violates Secure. Use a jail temp dir posing as a fresh
      root, run the installer, confirm extraction + config rewrite +
      startdev generation. (True fresh-machine test: user runs it
      manually outside the jail and reports back — the engine itself
      never writes outside the jail.)
- [ ] Full cycle on fedora VM: push installer via paramiko, run,
      confirm extraction, config rewrite, startdev.sh. Tool downloads
      may be partially TODO-stubbed per Phase 1 scope.
- [ ] Mark BUG-96 fixed in Bugs.json only after the fedora run passes.

**WINDOWS LEG COMPLETE (2026-07-03).** Built the real installer:
`mocdem export scaffold --ape` → 1.7 MB scaffold zip + 47.7 MB `.com`
(the export requires `mocdem jail unlock` first — the critical-jail-file
guard correctly ABORTS the build when `elevated.py` is ACL-locked and
unreadable; always `mocdem jail lock` afterward, and note that leaving it
unlocked trips the SECURE contract check — foreseeable footgun, document
in export.md).

Verified against the real `.com`:
- **APE structure valid:** opens as a zip after append (7523 members);
  `.args` = `/zip/install.py\n`; `install.py` member byte-identical to
  `Setup/install.py` on disk; embedded `archive.zip` is a valid 281-member
  scaffold (config.json, Setup/install.py, scaffold_versions.json present).
- **Extraction:** `install.extract_archive()` unpacked all 281 files to a
  fresh jail temp root (config.json, jail.json, startdev.ps1, CLI tree,
  Setup/install.py all present).
- **Path rewrite:** `install.update_config_path()` rewrote a non-default
  root (`C:\MoC-DEM` → `D:\Work\MoC-DEM`) across config.json (43 JSON
  double-backslash refs), jail.json (4), startdev.ps1 (1 plain form) with
  zero leftovers and config.json still valid JSON.

**REAL BUG FOUND AND FIXED (not a code-review nit — live verification
catch):** `generate_startdev_sh()` wrote the bash launcher via
`Path.write_text`, which emits CRLF on Windows. A CRLF bash script fails
on Linux/macOS (`/usr/bin/env: 'bash\r': No such file or directory`) —
this would have broken the fedora VM leg (the whole BUG-96 closure). Fixed
in `Setup/install.py` by writing with `newline="\n"`. Added
`TestGenerateStartdevSh` (3 tests, incl. an explicit no-CRLF regression
guard) — commit `4a6d56f`. Same CRLF-normalization class as the Step 26
snapshot bug.

**Tracking gap noted:** `Setup/install.py` is not git-tracked (lives at the
un-versioned root, outside the CLI repo). The CRLF fix is on disk and rides
into export archives, but the installer source has no version history of its
own. Flag for follow-up (root-level git init, or move install.py under the
CLI repo).

Suite after fix: 1166 passed, 3 skipped; ruff + `mocdem contract` clean.

## Follow-ups (post-Phase-3, non-blocking)

**Retire / port the Windows-only PowerShell bootstrap layer.**
Surfaced 2026-07-03 (root `mocdem` repo now on GitHub — Linguist shows
~67% PowerShell because the root repo's only "code" is the `Setup/*.ps1`
scripts; the Python engine lives in the `mocdem-cli` submodule and is
counted separately). The percentage is accurate but points at a real
tension: MoC-DEM's identity is *portable*, yet its bootstrap/launcher
shell layer is still Windows-only PowerShell. The engine (mocdem-cli) is
already OS-agnostic (Steps 19/24/25 provider abstractions); this is the
last Windows-bound piece.

The `.ps1` files split into two groups:
- **`Setup/install.ps1`** (46 KB — the bulk of the PowerShell weight):
  this is precisely what Step 34's `install.py` replaces. Once the
  Phase 3 fedora leg proves `install.py` on Linux, `install.ps1` becomes
  redundant except as an optional "native Windows, no-APE" path. Decide:
  retire it, or keep + clearly label it legacy/Windows-only.
- **`startdev.ps1`, `export_scaffold.ps1`, `verify.ps1`,
  `write_startdev.ps1`, `make_banner.ps1`** — session launcher + helpers,
  still Windows-only. `startdev.sh` already exists (generated by
  install.py, sources `CLI/ci/startdev.sh`), so the launcher story is
  partially ported; `verify.sh` / a POSIX `export_scaffold` equivalent do
  not exist yet. Port or explicitly scope-defer each.

Action: after Phase 3 passes and `install.py` is proven cross-platform,
evaluate retiring `install.ps1` and porting the remaining `.ps1` helpers,
to close the Windows-only bootstrap gap that BUG-96 opened. Not a Step 34
blocker — Step 34's Done criteria are met by `install.py` reaching Windows
parity + POSIX v1 scope; this is the *next* increment of the same
portability arc. Consider filing as its own step/bug rather than expanding
Step 34's scope.

## Known caveats (document in export.md docs, do not silently ignore)
- Some AV products flag APE headers as suspicious (unusual MZ stub).
- WSL's binfmt_misc registration for Windows .exe can misroute APE
  binaries; known upstream issue, note the workaround (run via the
  ape loader or disable the binfmt entry).
- macOS Gatekeeper: unsigned binary — user must chmod +x and may need
  right-click-open / `xattr -d com.apple.quarantine`.
- ARM64 (Apple Silicon / Linux aarch64): newer python.com fat builds
  include aarch64 but this is less battle-tested; out of scope for v1
  verification (no ARM hardware available). Note it, don't claim it.
- The embedded archive rides inside the binary: scaffold-only exports
  keep this reasonable (~tens of MB). `--ape` with full `all` exports
  is allowed but warn about size.

## Files to touch
- `Setup/install.py` — NEW (the port; the bulk of this step)
- `CLI/src/mocdem/export.py` — `_build_ape_installer()`, `--ape` wiring,
  deploy-instructions branch update
- `CLI/src/mocdem/cli.py` — `--ape` flag
- `config.json` — `export.ape_runtime` block (path/url/sha256)
- `Setup/scaffold_versions.json` schema — per-OS source URLs (or new
  `scaffold_sources.json`)
- `CLI/tests/test_export.py` — `_build_ape_installer` tests (mock the
  runtime file; assert zip members `.args`/`install.py`/`archive.zip`
  present and `.args` content correct)
- `CLI/tests/test_install_py.py` — NEW: install.py unit tests (path
  rewrite both slash forms, platform branch selection, standalone-mode
  fallback detection). install.py must be importable for this — keep
  logic in functions, `if __name__ == "__main__"` entry.
- `Docs/commands/export.md` — `--ape` section + caveats

## Done criteria
- Phase 0 spike results recorded in this file (pass, or design revised).
- `mocdem export scaffold --ape` produces a single .com that passes the
  Phase 3 checks on BOTH the Windows host and the fedora VM.
- install.py reaches Windows parity checklist; POSIX reaches v1 scope.
- BUG-96 closed with the fedora run as evidence.
- No hardcoded python.com URL/path in export.py — config-driven, with
  `# agnostic-ok` annotations only on the justified installer-source
  literals, matching the Step 27 contract-test conventions
  (`mocdem contract` must stay clean).
- Unit tests added per Files-to-touch; full suite + ruff + contract pass.

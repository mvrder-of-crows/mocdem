# Step 35 — Generative Per-Target Platform Pipeline

## Status
TODO

## Depends on
Step 34 (APE Cross-Platform Installer) — hard dependency. This step
reframes part of Step 34's output rather than replacing it: the APE
build mechanism, `.args` bootstrap, and `install.py`'s existing
`platform.system()` OS-detection are all kept as-is.

## Closes
- **BUG-111** (no platform-aware file/check filtering) — full fix.
- **BUG-116** (no Linux/macOS launcher equivalent to `MoC-DEM.bat`) —
  full fix, same mechanism.
- **BUG-112** (host dev-history files leak into every scaffold) —
  partial: this step removes Windows-shaped defaults from the
  generative path, but BUG-112 is a separate axis (data/privacy/bloat
  vs. platform-format) and still needs its own product-intent decision
  (clean-scaffold vs. continuity-snapshot) before its remaining piece
  is closed. Do not mark BUG-112 fixed off this step alone.

## Root-cause reframing (why this is its own step, not a BUG-111 patch)
Recorded on BUG-111 by Sensei (2026-07-06): the fault isn't "wrong
files leak through and need filtering after the fact" — it's that
MoC-DEM was built **Windows-first**, so Windows became the implicit
default artifact set. `.ps1`/`.bat`/`MoC-DEM.bat` are generated
unconditionally by the export/install pipeline, and every other
platform's support was bolted on afterward as a series of exclusions
and special cases (this is visible in the repo's own GitHub language
stats skewing PowerShell, despite the engine itself — Steps 19/24/25 —
being genuinely OS-agnostic).

The correct fix is **generative, not subtractive**: the scaffold/
install pipeline should have **no default platform** at all. It
determines the target platform first, then only ever generates the
artifacts that platform needs:
- Windows target → `.ps1`/`.bat`/`MoC-DEM.bat`, winget check active
- Linux/macOS target → `.sh` launcher + a real double-clickable
  equivalent (BUG-116 — `.desktop` file on Linux; a `.command` script
  on macOS), winget check skipped outright (not attempted-then-WARNed)

This is explicitly **not** "flip the default to Linux instead of
Windows." There is no default. Platform is resolved once, early, and
every downstream artifact-generation call reads that resolved value —
nothing is ever written and then filtered out.

## Two points in the pipeline where this applies

### 1. Extraction time (`Setup/install.py`) — the real fix location
Per BUG-111's own investigation note, the APE `.com` is a single
universal archive built once and extracted on any OS — filtering
cannot happen at *export* time (one archive serves all platforms by
design; this is the whole point of Step 34). It must happen at
**install/extraction time**, after `platform.system()` resolves the
real target.

- `install.py` currently always generates `startdev.sh` (POSIX) via
  `generate_startdev_sh()` and separately the archive already contains
  `startdev.ps1`/`MoC-DEM.bat`/`watcher_start.bat` as static payload
  files copied verbatim during extraction — those Windows-shaped files
  land on every target regardless of `platform.system()`'s result.
- New: after `platform.system()` resolves, install.py generates
  **only** the launcher set for that OS:
  - Windows: `startdev.ps1` (existing generator, keep), `MoC-DEM.bat`
    (existing static copy, keep), skip `startdev.sh`.
  - POSIX (Linux/macOS): `startdev.sh` (existing generator, keep,
    already LF-safe per BUG-96), skip `startdev.ps1`/`MoC-DEM.bat`/
    `watcher_start.bat`, and generate the BUG-116 double-click
    launcher for the resolved OS (`.desktop` for Linux, `.command` for
    macOS — detect via `platform.system() == 'Darwin'` vs `'Linux'`).
- The Windows-shaped files that used to always extract from
  `archive.zip` as static payload should either (a) not be written to
  disk at all on a non-Windows target, or (b) be written then deleted
  as part of the platform-resolution step if extraction order makes
  skip-on-write impractical. Prefer (a) — check `platform.system()`
  before each file-write call in the extraction loop, not after.

### 2. Check time (`CLI/src/mocdem/check.py`) — the winget gate
`_check_winget()` (W000) currently has no platform gate at all and
always attempts `winget --version`, catching the resulting
`FileNotFoundError` on non-Windows and downgrading to WARN. This is
the same "attempt then apologize" pattern as the file-leakage issue,
just in the check layer instead of the install layer.

- Add an early `platform.system() != "Windows"` guard at the top of
  the W000 check (or wherever it's dispatched from `run()`). On a
  non-Windows host, render a clean row — status `SKIP` or `N/A`, detail
  `"Not applicable on this platform"` — and return immediately, without
  ever invoking `winget`.
- This matches how W010–W012 (ACL-lock checks) already correctly
  gate via `security_provider.get_provider()`'s `NotImplementedError`
  branch (Step 21, intentional v1 scope) — W000 should follow the same
  shape, not remain the odd one out.

## What this step does NOT do
- Does not touch `export.py`'s `_should_include()` — per the reframing,
  filtering-at-export was the wrong mechanism (one archive, many
  targets). `_should_include()`'s existing `Tools/`/`Projects/` folder
  filtering is unrelated and stays as-is.
- Does not implement BUG-112's clean-scaffold-vs-continuity-snapshot
  decision. That's a separate product call.
- Does not add macOS as a genuinely tested target — `.command` launcher
  generation is written per the same `platform.system()` branch as
  Linux, but per Step 34's own caveats, no macOS hardware is available
  for live verification. Note this the same way Step 34 noted ARM64:
  implemented, not verified live.

## Implementation detail

1. **`install.py` — centralize the platform resolution.** It already
   calls `platform.system()` per Step 34 Phase 1's documented
   correction (never `sys.platform`/`os.name` inside the Cosmopolitan
   runtime). Ensure this resolves **once**, early, into a single
   variable/constant passed through the rest of the install flow —
   not re-called ad hoc at each site, to guarantee every artifact
   decision agrees on the same resolved platform even if
   `platform.system()` were ever to behave inconsistently mid-process.
2. **Extraction-time file selection.** Wherever `install.py` iterates
   the extracted archive members (or the static payload copy step),
   add a small allow/deny table keyed by resolved platform:
   ```python
   PLATFORM_ONLY_FILES = {
       "Windows": {"startdev.ps1", "MoC-DEM.bat", "watcher_start.bat"},
       "Linux": {"startdev.sh"},   # + generated .desktop
       "Darwin": {"startdev.sh"},  # + generated .command
   }
   ```
   Skip writing any file in another platform's set. Keep this table in
   `install.py` itself (no config.json dependency — matches the
   existing "installer source is generated-for-target, hardcoded
   defaults here are `# agnostic-ok`" doctrine already established for
   this file in Step 34).
3. **BUG-116 launcher generation.** New `generate_linux_desktop_file()`
   / `generate_macos_command_file()` functions alongside the existing
   `generate_startdev_sh()`, following the same LF-write-safety pattern
   (BUG-96 lesson — always `newline="\n"`, never rely on platform
   default). `.desktop` file: `Type=Application`, `Exec=` pointing at
   the extracted root's `startdev.sh` (or a small wrapper that opens a
   terminal and sources it, since `.desktop` double-click does not
   attach a visible terminal by default — needs a `terminal=true` field
   or an explicit `x-terminal-emulator -e` wrapper; verify which on the
   fedora VM). `.command` file: a `#!/bin/bash` script that `cd`s to
   the install root and sources `startdev.sh`, `chmod +x` at write
   time (macOS Finder runs `.command` files in Terminal.app
   automatically when executable).
4. **`check.py` W000 gate.** Small, isolated change — add the
   `platform.system() != "Windows"` early-return with a clean SKIP row,
   matching W010–W012's existing degrade-cleanly convention.
5. **Regression tests:**
   - `test_install_py.py`: assert a simulated POSIX-target extraction
     writes zero `.ps1`/`.bat` files and a Windows-target extraction
     writes zero `.sh` files (this is the exact test BUG-111's own
     fix_direction already specified — implement it here). Assert the
     `.desktop`/`.command` file is written on the correct platform
     branch with correct content and `newline="\n"`.
   - `test_check.py`: assert W000 returns a clean SKIP/N/A row on a
     mocked non-Windows `platform.system()`, and that `winget` is never
     invoked (mock/spy assertion, not just output-string assertion).

## Files to touch
- `Setup/install.py` — platform resolution centralization,
  `PLATFORM_ONLY_FILES` extraction gating, `generate_linux_desktop_file()`,
  `generate_macos_command_file()`.
- `CLI/src/mocdem/check.py` — W000 platform gate.
- `CLI/tests/test_install_py.py` — new platform-filtering + launcher-
  generation tests.
- `CLI/tests/test_check.py` — new W000 gate test.
- `Docs/commands/export.md` / `Docs/installation.md` — document the
  per-platform launcher set and the BUG-116 `.desktop`/`.command` files
  (mention they're new artifacts a recipient will see that didn't exist
  before).

## Verification plan (per this project's standing lesson — live, not just unit-tested)
1. Windows host: build a fresh `.com` (`mocdem export scaffold --ape`,
   needs `mocdem jail unlock` first), extract to a jail temp root,
   confirm `startdev.ps1`/`MoC-DEM.bat` present, `startdev.sh` and no
   `.desktop`/`.command` file present.
2. Fedora VM (already up and warm from the BUG-110/115 sessions): push
   the same fresh `.com`, extract to a clean location, confirm
   `startdev.sh` + `.desktop` file present, zero `.ps1`/`.bat` files on
   disk. Run `mocdem check` and confirm W000 shows a clean SKIP row,
   not a WARN with a PowerShell remediation hint.
3. Only after both legs pass: mark BUG-111 and BUG-116 fixed in
   `Bugs.json` with the live-verification note (matching the BUG-110
   precedent — "fixed" requires the real target platform, not just
   Windows-host unit tests).

## Done criteria
- `install.py` resolves platform once and gates all launcher-file
  writes through a single table — no file for another platform ever
  touches disk on extraction.
- W000 skips cleanly on non-Windows with no attempted `winget` call.
- BUG-116's `.desktop`/`.command` files generated on the correct
  platform branch, LF-safe, executable where required.
- New regression tests pass; full suite + ruff + `mocdem contract`
  clean.
- Live-verified on both Windows host and the fedora VM per the
  Verification plan above; BUG-111 and BUG-116 marked fixed only after
  both legs pass.
- BUG-112 explicitly NOT marked fixed by this step — flag it back to
  Sensei separately once its own product-intent decision is made.

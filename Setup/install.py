#!/usr/bin/env python3
"""
MoC-DEM Bootstrap Installer  --  cross-platform (Windows + Linux/macOS v1).

Runs as an APE (Actually Portable Executable via python.com) or standalone:
  APE mode:    ./MoC-DEM-installer.com            (Windows rename to .exe optional)
               chmod +x MoC-DEM-installer.com && ./MoC-DEM-installer.com   (POSIX)
  Standalone:  python install.py                  (next to archive.zip, or extracted)

IMPORTANT -- OS detection in this file:
  Always use platform.system(), NEVER sys.platform or os.name.
  Cosmopolitan CPython (python.com) reports sys.platform='linux' even on Windows.
  platform.system() is the only correct cross-platform check here.
  See Phase 0 spike notes in step-34-ape-cross-platform-installer.md.

APE note for Linux/macOS first run:
  Cosmopolitan's APE loader writes ~/.ape-* (~9 KB) on first invocation.
  This is expected, one-time-per-user, and non-destructive. Users may be
  surprised by it -- the post-install banner mentions this.
"""

from __future__ import annotations

import hashlib
import json
import os
import platform
import shutil
import subprocess
import sys
import tarfile
import tempfile
import textwrap
import time
import urllib.request
import zipfile
from pathlib import Path
from typing import Optional

# ---------------------------------------------------------------------------
# OS detection helpers -- always use these, never sys.platform directly
# ---------------------------------------------------------------------------

def _os() -> str:
    """Return 'Windows', 'Linux', or 'Darwin'."""
    return platform.system()


def is_windows() -> bool:
    return _os() == "Windows"


def is_posix() -> bool:
    return _os() in ("Linux", "Darwin")


# ---------------------------------------------------------------------------
# Console helpers
# ---------------------------------------------------------------------------

_USE_COLOR = sys.stdout.isatty()

_CYAN   = "\033[96m"
_GREEN  = "\033[92m"
_YELLOW = "\033[93m"
_RED    = "\033[91m"
_GRAY   = "\033[90m"
_RESET  = "\033[0m"


def _c(code: str, text: str) -> str:
    return f"{code}{text}{_RESET}" if _USE_COLOR else text


def header(text: str) -> None:
    print()
    print(_c(_CYAN, f"  >> {text}"))
    print()


def ok(text: str) -> None:
    print(_c(_GREEN,  f"     [OK]   {text}"))


def warn(text: str) -> None:
    print(_c(_YELLOW, f"     [WARN] {text}"))


def fail(text: str) -> None:
    print(_c(_RED,    f"     [FAIL] {text}"))


def info(text: str) -> None:
    print(_c(_GRAY,   f"     [INFO] {text}"))


def step(text: str) -> None:
    print(f"     [...] {text}")


# ---------------------------------------------------------------------------
# Mode detection -- APE vs standalone
# ---------------------------------------------------------------------------

def detect_archive() -> Optional[Path]:
    """
    Return the path to archive.zip.

    APE mode:    /zip/archive.zip  (embedded in the APE binary)
    Standalone:  archive.zip next to this script, or already-extracted tree
                 (caller handles the latter).
    Returns None if no archive is found (assume already-extracted tree).
    """
    ape_path = Path("/zip/archive.zip")
    if ape_path.exists():
        return ape_path

    sibling = Path(__file__).resolve().parent / "archive.zip"
    if sibling.exists():
        return sibling

    return None


# ---------------------------------------------------------------------------
# Path rewriting (port of Update-ConfigPath from install.ps1)
# ---------------------------------------------------------------------------

def update_config_path(file_path: Path, old_root: str, new_root: str) -> None:
    """Replace all occurrences of old_root with new_root in a file.

    Handles both the plain form (C:\\MoC-DEM) and the JSON-escaped double-
    backslash form (C:\\\\MoC-DEM), mirroring install.ps1's Update-ConfigPath.
    On POSIX, only forward-slash forms are relevant but the function is
    safe to call regardless -- the double-backslash replacement will no-op.
    """
    if not file_path.exists():
        return
    try:
        content = file_path.read_text(encoding="utf-8", errors="replace")
    except OSError:
        return

    # JSON double-backslash form first (avoids double-escaping)
    old_double = old_root.replace("\\", "\\\\")
    new_double = new_root.replace("\\", "\\\\")
    content = content.replace(old_double, new_double)
    content = content.replace(old_root, new_root)

    try:
        file_path.write_text(content, encoding="utf-8")
    except OSError as exc:
        warn(f"Could not rewrite {file_path.name}: {exc}")


def _load_config(root: Path) -> Optional[dict]:
    config_path = root / "config.json"
    if not config_path.exists():
        return None
    try:
        return json.loads(config_path.read_text(encoding="utf-8-sig"))
    except Exception:
        return None


def _save_config(root: Path, cfg: dict) -> None:
    (root / "config.json").write_text(json.dumps(cfg, indent=2), encoding="utf-8")


def normalize_path_separators(root: Path) -> None:
    """
    BUG-110: on POSIX targets, config.json/jail.json can still contain
    backslash path separators left over from a Windows-built export
    template. update_config_path() only swaps the *root* token itself
    (e.g. 'C:\\MoC-DEM' -> '/home/x/MoC-DEM') -- it never touches the
    separator between the new root and whatever followed it, so a value
    like 'C:\\MoC-DEM\\Tools' becomes '/home/x/MoC-DEM\\Tools': the root
    is correctly forward-slashed but the trailing '\\Tools' survives
    untouched, and Path(...).exists() then fails on POSIX because the
    backslash is treated as a literal filename character, not a separator.

    Every string value in config.json/jail.json's schema is a filesystem
    path, a URL, or plain descriptive text -- none legitimately contain a
    literal backslash on POSIX -- so walking the parsed JSON structure and
    replacing '\\' with '/' in every string leaf is safe here. This does
    NOT touch startdev.ps1 / watcher_start.bat / claude_config_template.json,
    which are Windows-only artifacts never read on POSIX.
    """
    if not is_posix():
        return

    def _walk(node):
        if isinstance(node, dict):
            return {k: _walk(v) for k, v in node.items()}
        if isinstance(node, list):
            return [_walk(v) for v in node]
        if isinstance(node, str):
            return node.replace("\\", "/")
        return node

    for name in ("config.json", "jail.json"):
        path = root / name
        if not path.exists():
            continue
        try:
            data = json.loads(path.read_text(encoding="utf-8-sig"))
        except Exception as exc:
            warn(f"Could not parse {name} for path normalization: {exc}")
            continue
        try:
            path.write_text(json.dumps(_walk(data), indent=2), encoding="utf-8")
        except OSError as exc:
            warn(f"Could not write normalized {name}: {exc}")


def _update_config_tool_paths(root: Path, updates: dict) -> None:
    """
    BUG-110: merge actually-resolved tool paths into config.json's 'tools'
    section after a phase installs (or finds) a tool, so config.json
    reflects what is REALLY on disk on this platform rather than whatever
    a Windows-built export template guessed (wrong separators, wrong
    platform triple in managed-Python's directory name, etc). Safe to call
    on any platform -- on Windows this just re-confirms already-correct
    values.
    """
    cfg = _load_config(root)
    if cfg is None:
        return
    tools_cfg = cfg.setdefault("tools", {})
    for tool, fields in updates.items():
        tools_cfg.setdefault(tool, {}).update(fields)
    try:
        _save_config(root, cfg)
    except OSError as exc:
        warn(f"Could not update config.json tool paths for {list(updates)}: {exc}")


def _scrub_stale_tool_entries(root: Path) -> None:
    """
    BUG-132: drop any config.json tools.* entry whose exe path doesn't exist
    on this platform -- e.g. a Windows "vm": {"exe": ".../qemu-system-x86_64.exe"}
    entry surviving a POSIX extraction. python/uv/git are exempt since
    _update_config_tool_paths already re-resolves them freshly right before
    this runs; every other tool's stale entry is simply removed rather than
    rewritten, since it repopulates naturally the next time the user
    installs that tool on this platform.
    """
    cfg = _load_config(root)
    if cfg is None:
        return
    exempt = {"python", "uv", "git"}
    tools_cfg = cfg.get("tools", {})
    dropped = []
    for name in list(tools_cfg.keys()):
        if name in exempt:
            continue
        exe = tools_cfg[name].get("exe", "")
        if exe and not Path(exe).exists():
            del tools_cfg[name]
            dropped.append(name)
    if dropped:
        try:
            _save_config(root, cfg)
            ok(f"Dropped stale tool entries not valid on this platform: {', '.join(dropped)} (BUG-132)")
        except OSError as exc:
            warn(f"Could not scrub stale tool entries {dropped}: {exc}")


# ---------------------------------------------------------------------------
# Archive extraction (long-path safe on Windows)
# ---------------------------------------------------------------------------

def _longpath(p: Path) -> Path:
    """Apply Windows long-path prefix; no-op on POSIX."""
    if is_windows():
        return Path("\\\\?\\" + str(p.resolve()))
    return p


# Step 35 / BUG-111: the APE .com is one universal archive extracted on any
# OS -- filtering per-target platform cannot happen at export time (that
# would require a different archive per platform, defeating Step 34's whole
# design). It must happen here, at extraction time, once platform.system()
# resolves the real target. This table is the single source of truth for
# which launcher files belong to which platform; no config.json dependency
# (matches this file's existing "generated-for-target, hardcoded defaults
# are # agnostic-ok" doctrine from Step 34).
PLATFORM_ONLY_FILES = {
    "Windows": {"startdev.ps1", "MoC-DEM.bat", "watcher_start.bat"},
    "Linux": {"startdev.sh"},
    "Darwin": {"startdev.sh"},
}

# Inverted view of PLATFORM_ONLY_FILES: filename -> set of platforms it's
# valid on. Built once at import time. Needed because a file can belong to
# more than one platform (startdev.sh is valid on both Linux and Darwin) --
# iterating PLATFORM_ONLY_FILES per-platform-not-current would wrongly
# collect a file via one of its OTHER valid platforms (e.g. Darwin's entry
# would mark startdev.sh for skipping even when the current platform is
# Linux, since Linux != Darwin). Inverting first and checking membership
# avoids that double-counting entirely.
_FILE_PLATFORMS: dict = {}
for _plat, _files in PLATFORM_ONLY_FILES.items():
    for _f in _files:
        _FILE_PLATFORMS.setdefault(_f, set()).add(_plat)


def _platform_skip_files() -> set:
    """Every filename that does NOT belong to this platform -- these must
    never be written to disk during extraction."""
    current = _os()
    return {f for f, plats in _FILE_PLATFORMS.items() if current not in plats}


def extract_archive(archive: Path, dest: Path, skip_names: Optional[set] = None) -> None:
    """Extract archive.zip to dest, long-path safe on Windows.

    skip_names -- if given, any member whose basename matches an entry in
    this set is never written to disk at all. Checked before each write,
    not filtered after (Step 35 -- BUG-111 fix: a file for another platform
    should never touch disk, not be written-then-cleaned-up).
    """
    skip_names = skip_names or set()
    dest.mkdir(parents=True, exist_ok=True)
    dest_lp = _longpath(dest)
    with zipfile.ZipFile(archive) as zf:
        for member in zf.infolist():
            if not member.is_dir() and Path(member.filename).name in skip_names:
                continue
            target = dest_lp / member.filename
            if member.is_dir():
                target.mkdir(parents=True, exist_ok=True)
            else:
                target.parent.mkdir(parents=True, exist_ok=True)
                with zf.open(member) as src, open(target, "wb") as dst:
                    shutil.copyfileobj(src, dst)


# ---------------------------------------------------------------------------
# Download helper
# ---------------------------------------------------------------------------

def download_file(url: str, dest: Path, label: str) -> bool:
    """Download url to dest with a simple progress display. Returns True on success."""
    step(f"Downloading {label}...")
    dest.parent.mkdir(parents=True, exist_ok=True)
    try:
        with urllib.request.urlopen(url, timeout=120) as resp:
            total = int(resp.headers.get("Content-Length", 0))
            downloaded = 0
            chunk = 65536
            start = time.monotonic()
            with open(dest, "wb") as f:
                while True:
                    data = resp.read(chunk)
                    if not data:
                        break
                    f.write(data)
                    downloaded += len(data)
                    elapsed = time.monotonic() - start
                    speed = (downloaded / 1_048_576 / elapsed) if elapsed > 0 else 0
                    mb = downloaded / 1_048_576
                    if total:
                        pct = int(downloaded / total * 100)
                        print(
                            f"\r     {mb:.1f} MB / {total/1_048_576:.1f} MB"
                            f"  {pct}%  {speed:.1f} MB/s   ",
                            end="", flush=True,
                        )
                    else:
                        print(f"\r     {mb:.1f} MB  {speed:.1f} MB/s   ", end="", flush=True)
            print()
        elapsed = time.monotonic() - start
        mb = downloaded / 1_048_576
        speed = mb / elapsed if elapsed > 0 else 0
        ok(f"Downloaded {label}  ({mb:.1f} MB at avg {speed:.1f} MB/s)")
        return True
    except Exception as exc:
        print()
        fail(f"Failed to download {label}: {exc}")
        return False


# ---------------------------------------------------------------------------
# Version helpers
# ---------------------------------------------------------------------------

def _extract_semver(raw: str) -> Optional[str]:
    """Extract X.Y.Z from a version string like 'uv 0.11.16 (...)' or 'Python 3.12.13'."""
    import re
    m = re.search(r"(\d+\.\d+\.\d+)", raw)
    return m.group(1) if m else None


def _resolve_source_url(
    sources: dict,
    tool: str,
    version: Optional[str],
    platform_key: str,
) -> Optional[str]:
    """
    Resolve a per-OS download URL from scaffold_sources.json.

    Mirrors platform_resolver fallback semantics:
      exact key → first non-null from [linux, macos, windows] → None
    Substitutes {version} with the pinned version string when present.
    """
    tool_sources = sources.get(tool, {})
    url = tool_sources.get(platform_key)
    if not url:
        return None
    if version and "{version}" in url:
        url = url.replace("{version}", version)
    return url


# ---------------------------------------------------------------------------
# startdev.sh generation (POSIX only -- closes BUG-96 for v1)
# ---------------------------------------------------------------------------

_STARTDEV_SH_NOTICE = """\
# NOTE: This file was generated by install.py.
# The canonical content lives in CLI/ci/startdev.sh -- do not edit this copy.
# Re-run install.py to regenerate, or source CLI/ci/startdev.sh directly.
"""


def generate_startdev_sh(root: Path) -> Path:
    """Write root/startdev.sh as a thin wrapper sourcing CLI/ci/startdev.sh."""
    target = root / "startdev.sh"
    content = textwrap.dedent(f"""\
        #!/usr/bin/env bash
        # MoC-DEM Session Launcher -- root wrapper (generated by install.py).
        # All logic lives in CLI/ci/startdev.sh. Edit that file, not this one.
        #
        # Usage: source ./startdev.sh

        if [[ "${{BASH_SOURCE[0]}}" == "${{0}}" ]]; then
            echo "startdev.sh must be sourced, not executed: run 'source ./startdev.sh'" >&2
            exit 1
        fi

        export MOC_DEM_ROOT
        MOC_DEM_ROOT="$(cd "$(dirname "${{BASH_SOURCE[0]}}")" && pwd)"

        # shellcheck source=CLI/ci/startdev.sh
        source "$MOC_DEM_ROOT/CLI/ci/startdev.sh"
    """)
    # Write with explicit LF newlines. A bash script with CRLF line endings
    # fails on Linux/macOS ("/usr/bin/env: 'bash\r': No such file or
    # directory"). Path.write_text uses os.linesep in text mode, which is
    # CRLF on Windows -- so we must force LF here regardless of the host the
    # installer runs on. (Same CRLF-normalization class as the Step 26
    # snapshot archive bug.)
    with open(target, "w", encoding="utf-8", newline="\n") as f:
        f.write(content)
    target.chmod(0o755)
    return target


# ---------------------------------------------------------------------------
# BUG-116: double-click launchers for POSIX targets (Linux .desktop, macOS
# .command). Windows already has this via MoC-DEM.bat (static payload file).
# Same LF-write-safety pattern as generate_startdev_sh -- always explicit
# newline="\n", never rely on the host's os.linesep default (BUG-96 lesson).
# ---------------------------------------------------------------------------

def generate_linux_desktop_file(root: Path) -> Path:
    """Write root/MoC-DEM.desktop -- BUG-116 double-click launcher for Linux.

    .desktop files do not attach a visible terminal by default when launched
    from a file manager; Terminal=true tells the desktop environment to open
    one so startdev.sh's prompts/output are visible. (Verify this live on
    the fedora VM -- terminal-attach behavior can vary by desktop environment.)
    """
    target = root / "MoC-DEM.desktop"
    content = textwrap.dedent(f"""\
        [Desktop Entry]
        Type=Application
        Name=MoC-DEM
        Comment=Launch the MoC-DEM development environment session
        Exec=bash -c "cd '{root}' && source ./startdev.sh; exec bash"
        Path={root}
        Terminal=true
        Categories=Development;
    """)
    with open(target, "w", encoding="utf-8", newline="\n") as f:
        f.write(content)
    target.chmod(0o755)
    return target


def generate_macos_command_file(root: Path) -> Path:
    """Write root/MoC-DEM.command -- BUG-116 double-click launcher for macOS.

    macOS Finder runs executable .command files in Terminal.app automatically
    -- no Terminal=true-style flag needed, just the executable bit (BUG-96-
    style LF write + chmod at write time, same as startdev.sh).
    """
    target = root / "MoC-DEM.command"
    content = textwrap.dedent(f"""\
        #!/bin/bash
        # MoC-DEM Session Launcher -- double-click entry point (generated by install.py).
        cd "{root}" || exit 1
        source ./startdev.sh
        exec bash
    """)
    with open(target, "w", encoding="utf-8", newline="\n") as f:
        f.write(content)
    target.chmod(0o755)
    return target


# ---------------------------------------------------------------------------
# Phase helpers
# ---------------------------------------------------------------------------

def prompt_yn(question: str) -> bool:
    try:
        ans = input(f"  {question} (y/n): ").strip().lower()
        return ans == "y"
    except (EOFError, KeyboardInterrupt):
        return False


def _run(args: list, cwd: Optional[Path] = None, env: Optional[dict] = None) -> int:
    result = subprocess.run(args, cwd=cwd, env=env)
    return result.returncode


def _run_capture(args: list, cwd: Optional[Path] = None) -> tuple[int, str]:
    result = subprocess.run(args, cwd=cwd, capture_output=True, text=True)
    return result.returncode, (result.stdout + result.stderr).strip()


# ---------------------------------------------------------------------------
# Phase 0: scaffold_versions.json + scaffold_sources.json
# ---------------------------------------------------------------------------

def load_versions(root: Path) -> dict:
    p = root / "Setup" / "scaffold_versions.json"
    if not p.exists():
        info("No scaffold_versions.json -- tools will be downloaded at latest versions.")
        return {}
    try:
        data = json.loads(p.read_text(encoding="utf-8"))
        pinned = {k: v for k, v in data.items() if not k.startswith("_")}
        ok(f"scaffold_versions.json loaded -- {len(pinned)} tool version(s) pinned")
        for k, v in pinned.items():
            info(f"  {k}: {v}")
        return pinned
    except Exception as exc:
        warn(f"scaffold_versions.json could not be parsed -- falling back to latest ({exc})")
        return {}


def load_sources(root: Path) -> dict:
    p = root / "Setup" / "scaffold_sources.json"
    if not p.exists():
        return {}
    try:
        data = json.loads(p.read_text(encoding="utf-8"))
        return {k: v for k, v in data.items() if not k.startswith("_")}
    except Exception:
        return {}


# ---------------------------------------------------------------------------
# Phase 1: Root detection and archive extraction
# ---------------------------------------------------------------------------

DEFAULT_ROOT_WINDOWS = "C:\\MoC-DEM"
DEFAULT_ROOT_POSIX   = os.path.expanduser("~/MoC-DEM")


def detect_root(archive: Optional[Path]) -> Path:
    """
    Determine the install root.

    - If archive is None (standalone next to extracted tree): the root is the
      parent of Setup/ (i.e. where install.py lives / two dirs up in APE mode).
    - If archive exists: prompt the user for an install dir.
    """
    # Standalone mode: install.py is at <root>/Setup/install.py
    if archive is None:
        candidate = Path(__file__).resolve().parent.parent
        if (candidate / "config.json").exists():
            ok(f"Existing root detected at {candidate}")
            return candidate

    default = DEFAULT_ROOT_WINDOWS if is_windows() else DEFAULT_ROOT_POSIX
    print()
    print(f"  Install directory  [{default}]: ", end="", flush=True)
    try:
        ans = input().strip()
    except (EOFError, KeyboardInterrupt):
        ans = ""
    root_str = ans if ans else default
    return Path(root_str).expanduser().resolve()


def phase_extract(archive: Path, root: Path, pinned_root: str = DEFAULT_ROOT_WINDOWS) -> None:
    """Extract archive and rewrite paths if root != default."""
    header("Extracting archive")
    if root.exists() and (root / "config.json").exists():
        ok(f"Root already exists at {root} -- skipping extraction")
    else:
        step(f"Extracting to {root} ...")
        extract_archive(archive, root, skip_names=_platform_skip_files())
        ok(f"Extracted to {root}")

    # Rewrite paths if non-default root
    if str(root) != pinned_root:
        info(f"Non-default root -- rewriting paths from '{pinned_root}' to '{root}'...")
        rewrite_targets = [
            root / "config.json",
            root / "jail.json",
            root / "startdev.ps1",
            root / "watcher_start.bat",
            root / "Setup" / "claude_config_template.json",
            root / "SESSION_BRIEF.md",
        ]
        if is_posix():
            rewrite_targets.append(root / "startdev.sh")
        for f in rewrite_targets:
            update_config_path(f, pinned_root, str(root))
        ok(f"All paths rewritten from '{pinned_root}' to '{root}'")
        if is_posix():
            normalize_path_separators(root)
            ok("Backslash path separators normalized for POSIX (BUG-110)")
        _scrub_stale_tool_entries(root)
    else:
        ok("Default root confirmed -- no path rewriting needed")


# ---------------------------------------------------------------------------
# Phase 2: Required directories and secrets
# ---------------------------------------------------------------------------

def phase_dirs(root: Path) -> None:
    header("Required directories and secrets")
    # Runtime directories that are git-ignored (never committed) and not
    # shipped in scaffold archives, so they must be created on every install
    # or the first process that writes into them fails on a fresh machine.
    dirs = [
        root / "Temp",
        root / "Archives",
        root / "Downloads",
        # Logs tree -- observer sessions, background jobs, logbook rotation.
        # None of these are in git or the scaffold archive; a fresh install
        # has no Logs/ at all until something lazily creates it (or errors).
        root / "Logs",
        root / "Logs" / "sessions",
        root / "Logs" / "jobs",
        root / "Logs" / "logbooks",
        # Projects/ explicitly (not merely as a side effect of Projects/VMs),
        # plus the VM store which is export-excluded.
        root / "Projects",
        root / "Projects" / "VMs",
        root / "Tools" / "UV" / "data",
        root / "Tools" / "UV" / "cache",
        root / "Tools" / "Python" / "managed",
    ]
    for d in dirs:
        d.mkdir(parents=True, exist_ok=True)
    ok("Core directories verified")

    secrets_dir = root / "secrets"
    secrets_dir.mkdir(exist_ok=True)
    gitignore = secrets_dir / ".gitignore"
    if not gitignore.exists():
        gitignore.write_text("*\n", encoding="utf-8")
        ok("secrets/.gitignore created")
    else:
        ok("secrets/.gitignore already exists")

    env_file = secrets_dir / ".env"
    if not env_file.exists():
        env_file.write_text(
            "# MoC-DEM secrets -- KEY=VALUE format\n"
            "# This file is git-ignored. Never commit it.\n",
            encoding="utf-8",
        )
        ok("secrets/.env created (empty template)")
    else:
        ok("secrets/.env already exists")


# ---------------------------------------------------------------------------
# Phase 3: UV
# ---------------------------------------------------------------------------

def _uv_exe(root: Path) -> Path:
    if is_windows():
        return root / "Tools" / "UV" / "uv.exe"
    return root / "Tools" / "UV" / "uv"


def phase_uv(root: Path, versions: dict, sources: dict) -> Optional[Path]:
    header("UV (Python package manager)")
    uv = _uv_exe(root)

    if uv.exists():
        rc, ver = _run_capture([str(uv), "--version"])
        ok(f"UV already present: {ver}")
        _update_config_tool_paths(root, {"uv": {"exe": str(uv)}})
        return uv

    warn("UV not found in bundle -- downloading now (required).")
    raw_ver = versions.get("uv", "")
    semver  = _extract_semver(raw_ver) if raw_ver else None

    platform_key = "windows" if is_windows() else ("macos" if _os() == "Darwin" else "linux")
    url = _resolve_source_url(sources, "uv", semver, platform_key)
    if not url:
        fail(f"No UV download URL for {platform_key} in scaffold_sources.json.")
        info("TODO: Download UV manually from https://github.com/astral-sh/uv/releases")
        return None

    tmp = root / "Temp" / "uv_download"
    uv.parent.mkdir(parents=True, exist_ok=True)

    if url.endswith(".zip"):
        tmp_zip = root / "Temp" / "uv.zip"
        if not download_file(url, tmp_zip, "UV"):
            return None
        step("Extracting UV...")
        with zipfile.ZipFile(tmp_zip) as zf:
            zf.extractall(root / "Tools" / "UV")
        tmp_zip.unlink(missing_ok=True)
        # uv may be nested; find it
        if not uv.exists():
            for found in (root / "Tools" / "UV").rglob("uv.exe" if is_windows() else "uv"):
                shutil.copy2(found, uv)
                break
    elif url.endswith((".tar.gz", ".tgz")):
        tmp_tgz = root / "Temp" / "uv.tar.gz"
        if not download_file(url, tmp_tgz, "UV"):
            return None
        step("Extracting UV...")
        uv.parent.mkdir(parents=True, exist_ok=True)
        with tarfile.open(tmp_tgz, "r:gz") as tf:
            tf.extractall(root / "Temp" / "uv_extract")
        tmp_tgz.unlink(missing_ok=True)
        for found in (root / "Temp" / "uv_extract").rglob("uv"):
            shutil.copy2(found, uv)
            uv.chmod(0o755)
            break
        shutil.rmtree(root / "Temp" / "uv_extract", ignore_errors=True)

    if uv.exists():
        ok(f"UV installed to {uv}")
        _update_config_tool_paths(root, {"uv": {"exe": str(uv)}})
        return uv
    fail("UV installation failed. MoC-DEM cannot continue without UV.")
    return None


# ---------------------------------------------------------------------------
# Phase 4: Managed Python via uv
# ---------------------------------------------------------------------------

def _find_managed_python(managed_dir: Path) -> Optional[Path]:
    """
    Locate the actual installed managed-Python executable under managed_dir.

    uv names the install directory after the real platform triple (e.g.
    cpython-3.12.13-linux-x86_64-gnu vs. cpython-3.12.13-windows-x86_64-none)
    -- this is only known after uv actually installs it, and can differ from
    whatever a Windows-built export template guessed. See BUG-110.
    """
    if not managed_dir.exists():
        return None
    rel = "python.exe" if is_windows() else "bin/python3"
    candidates = sorted(managed_dir.glob(f"cpython-*/{rel}"))
    return candidates[-1] if candidates else None


def phase_python(root: Path, uv: Path, versions: dict) -> None:
    header("Python")
    raw_ver  = versions.get("python", "")
    semver   = _extract_semver(raw_ver) if raw_ver else None
    target   = f"cpython-{semver}" if semver else "cpython-3.12"
    info(f"Using pinned Python version: {semver}" if semver else "Using latest CPython 3.12.x")

    step(f"Installing managed Python ({target}) via uv...")
    info("This downloads ~21 MB and may take 1-2 minutes -- please wait...")
    managed_dir = root / "Tools" / "Python" / "managed"
    env = os.environ.copy()
    env["UV_PYTHON_INSTALL_DIR"] = str(managed_dir)
    _run([str(uv), "python", "install", target], env=env)
    ok("Managed Python installed")

    # Re-resolve the real exe path uv just installed -- never trust a
    # Windows-built template's tools.python.exe on a different platform
    # (BUG-110: wrong platform triple + backslash separators otherwise
    # survive into config.json unchanged).
    python_exe = _find_managed_python(managed_dir)
    if python_exe and python_exe.exists():
        ok(f"Managed Python resolved at {python_exe}")
        _update_config_tool_paths(root, {
            "python": {
                "exe": str(python_exe),
                "managed_exe": str(python_exe),
                "managed_dir": str(managed_dir),
            }
        })
    else:
        warn("Could not locate the managed Python executable after install -- "
             "config.json's tools.python.exe may still point at a stale/template path (BUG-110).")


# ---------------------------------------------------------------------------
# Phase 5: Git
# ---------------------------------------------------------------------------

def _git_exe(root: Path) -> Path:
    if is_windows():
        return root / "Tools" / "Git" / "cmd" / "git.exe"
    # POSIX: system git
    system_git = shutil.which("git")
    return Path(system_git) if system_git else root / "Tools" / "Git" / "bin" / "git"


def phase_git(root: Path, versions: dict, sources: dict) -> Optional[Path]:
    header("Git")

    if is_posix():
        git = shutil.which("git")
        if git:
            rc, ver = _run_capture([git, "--version"])
            ok(f"System git found: {ver}")
            _update_config_tool_paths(root, {"git": {"exe": git}})
            return Path(git)
        warn("git not found on PATH.")
        info("TODO (POSIX): Install git via your package manager:")
        info("  Ubuntu/Debian:  sudo apt install git")
        info("  Fedora:         sudo dnf install git")
        info("  macOS:          brew install git  or  xcode-select --install")
        info("Then re-run install.py.")
        return None

    # Windows
    git_exe = _git_exe(root)
    if git_exe.exists():
        rc, ver = _run_capture([str(git_exe), "--version"])
        ok(f"Git already present: {ver}")
        _update_config_tool_paths(root, {"git": {"exe": str(git_exe)}})
        return git_exe

    warn("Git not found in bundle -- downloading now (required).")
    raw_ver = versions.get("git", "")
    semver  = _extract_semver(raw_ver) if raw_ver else None
    url     = _resolve_source_url(sources, "git", semver, "windows")
    if not url:
        fail("No Git download URL for windows in scaffold_sources.json.")
        return None

    tmp_installer = root / "Temp" / "PortableGit.exe"
    if not download_file(url, tmp_installer, "Portable Git"):
        return None

    step("Extracting Portable Git (self-extracting archive)...")
    git_dir = root / "Tools" / "Git"
    git_dir.mkdir(parents=True, exist_ok=True)
    _run([str(tmp_installer), f"-o{git_dir}", "-y"])
    tmp_installer.unlink(missing_ok=True)

    if git_exe.exists():
        ok(f"Git installed to {git_dir}")
        _update_config_tool_paths(root, {"git": {"exe": str(git_exe)}})
        return git_exe
    fail("Git extraction failed. Place PortableGit manually into Tools/Git/.")
    return None


# ---------------------------------------------------------------------------
# Phase 6: Git identity (interactive)
# ---------------------------------------------------------------------------

def phase_git_identity(git: Optional[Path], skip: bool = False) -> None:
    header("Git Account Setup")
    if skip or git is None:
        info("Git account setup skipped.")
        return

    rc, existing_name  = _run_capture([str(git), "config", "--global", "user.name"])
    rc2, existing_email = _run_capture([str(git), "config", "--global", "user.email"])

    if existing_name and existing_email:
        ok(f"Git already configured: {existing_name} <{existing_email}>")
        if not prompt_yn("Update Git identity?"):
            _finalize_git_config(git)
            return

    print()
    print("  Git Identity Setup")
    print("  This is used for all commits and pushes.")
    print()
    try:
        name  = input("  Your full name: ").strip()
        email = input("  Your email (must match GitHub/GitLab): ").strip()
    except (EOFError, KeyboardInterrupt):
        warn("Git identity skipped (non-interactive). Run: git config --global user.name/email later.")
        return

    if name and email:
        _run([str(git), "config", "--global", "user.name",  name])
        _run([str(git), "config", "--global", "user.email", email])
        ok(f"Git identity set: {name} <{email}>")
    else:
        warn("Empty input -- skipped. Run: git config --global user.name/email later.")

    _finalize_git_config(git)


def _finalize_git_config(git: Path) -> None:
    _run([str(git), "config", "--global", "init.defaultBranch", "main"])
    ok("Default branch set to 'main'")
    if is_windows():
        _run([str(git), "config", "--global", "core.autocrlf", "true"])
        ok("Line endings configured for Windows (autocrlf=true)")
    else:
        _run([str(git), "config", "--global", "core.autocrlf", "input"])
        ok("Line endings configured for POSIX (autocrlf=input)")


# ---------------------------------------------------------------------------
# Phase 7: CLI sync
# ---------------------------------------------------------------------------

def phase_cli_sync(root: Path, uv: Optional[Path]) -> None:
    header("MoC-DEM CLI")
    cli_path = root / "CLI"
    if not uv or not (cli_path / "pyproject.toml").exists():
        warn("CLI sync skipped -- uv or CLI/pyproject.toml not found.")
        return
    step("Running uv sync in CLI/...")
    env = os.environ.copy()
    env["UV_PYTHON_INSTALL_DIR"] = str(root / "Tools" / "Python" / "managed")
    _run([str(uv), "sync", "--project", str(cli_path)], env=env)
    ok("CLI dependencies installed")


# ---------------------------------------------------------------------------
# Phase 8: Active projects
# ---------------------------------------------------------------------------

def phase_projects(root: Path, uv: Optional[Path]) -> None:
    header("Active Projects")
    config_path = root / "config.json"
    if not config_path.exists() or not uv:
        info("Skipping active project sync.")
        return
    try:
        cfg = json.loads(config_path.read_text(encoding="utf-8"))
    except Exception:
        info("Could not read config.json -- skipping project sync.")
        return
    active = cfg.get("projects", {}).get("active", [])
    if not active:
        info("No active projects to sync.")
        return
    env = os.environ.copy()
    env["UV_PYTHON_INSTALL_DIR"] = str(root / "Tools" / "Python" / "managed")
    for project in active:
        p = root / "Projects" / project
        if (p / "pyproject.toml").exists():
            step(f"Syncing {project}...")
            _run([str(uv), "sync", "--project", str(p)], env=env)
            ok(f"{project} synced")
        elif p.exists():
            info(f"{project} present but no pyproject.toml -- skipping")
        # else: not in this export, silently skip


# ---------------------------------------------------------------------------
# Phase 9: Claude Desktop (Windows only for v1)
# ---------------------------------------------------------------------------

def phase_claude(root: Path, skip: bool = False) -> None:
    header("Claude Desktop")
    if skip:
        info("Claude Desktop setup skipped (--skip-claude).")
        return
    if is_posix():
        info("TODO (POSIX): Claude Desktop config path varies by distro/packaging.")
        info("Manually copy Setup/claude_config_template.json into your Claude Desktop config.")
        return

    # Windows
    appdata       = os.environ.get("APPDATA", "")
    localappdata  = os.environ.get("LOCALAPPDATA", "")
    claude_exe    = Path(localappdata) / "AnthropicClaude" / "Claude.exe"
    config_dir    = Path(appdata) / "Claude"
    config_file   = config_dir / "claude_desktop_config.json"
    template_file = root / "Setup" / "claude_config_template.json"

    if not claude_exe.exists():
        warn("Claude Desktop not found.")
        if prompt_yn("Open Claude Desktop download page in browser?"):
            import webbrowser
            webbrowser.open("https://claude.ai/download")
        else:
            info("Install from https://claude.ai/download, then re-run install.py.")
        return

    ok("Claude Desktop found")
    config_dir.mkdir(parents=True, exist_ok=True)

    if not template_file.exists():
        warn(f"Template not found at {template_file} -- skipping config merge.")
        return

    try:
        template = json.loads(template_file.read_text(encoding="utf-8"))
    except Exception as exc:
        warn(f"Could not read template: {exc}")
        return

    if config_file.exists():
        try:
            existing = json.loads(config_file.read_text(encoding="utf-8"))
        except Exception:
            existing = {}
        existing.setdefault("mcpServers", {}).update(template.get("mcpServers", {}))
        if template.get("systemPrompt"):
            existing["systemPrompt"] = template["systemPrompt"]
        config_file.write_text(json.dumps(existing, indent=2), encoding="utf-8")
        ok("DevMCP merged into claude_desktop_config.json")
    else:
        shutil.copy2(template_file, config_file)
        ok("claude_desktop_config.json created")
    info("Restart Claude Desktop to activate the DevMCP server.")


# ---------------------------------------------------------------------------
# Phase 10: startdev.sh (POSIX only)
# ---------------------------------------------------------------------------

def phase_startdev_sh(root: Path) -> None:
    if not is_posix():
        return
    header("Session Launcher (startdev.sh)")
    target = generate_startdev_sh(root)
    ok(f"startdev.sh written to {target}")
    info("Usage: source ./startdev.sh   (must be sourced, not executed)")

    # BUG-116: also generate this platform's double-click launcher.
    if _os() == "Linux":
        desktop = generate_linux_desktop_file(root)
        ok(f"Desktop launcher written to {desktop} (BUG-116)")
    elif _os() == "Darwin":
        command = generate_macos_command_file(root)
        ok(f"Command launcher written to {command} (BUG-116)")


# ---------------------------------------------------------------------------
# Phase 11: Verification stub
# ---------------------------------------------------------------------------

def phase_verify(root: Path) -> None:
    header("Verification")
    verify_ps1 = root / "Setup" / "verify.ps1"
    if is_windows() and verify_ps1.exists():
        step("Running verify.ps1...")
        _run(["powershell", "-ExecutionPolicy", "Bypass", "-File", str(verify_ps1), "-Root", str(root)])
    else:
        info("Verification: run 'mocdem check' after activating the session launcher.")
        if is_windows():
            info("  . .\\startdev.ps1  (note the dot-space)")
        else:
            info("  source ./startdev.sh")
        info("  mocdem check")


# ---------------------------------------------------------------------------
# Banner
# ---------------------------------------------------------------------------

def print_banner(root: Path) -> None:
    os.system("cls" if is_windows() else "clear")
    print()
    print("  ================================================================")
    print("    MoC-DEM Bootstrap Installer")
    print("    Mvrder of Crows Development Environment Manager")
    print("  ================================================================")
    print()
    print(f"  Target root : {root}")
    print(f"  Platform    : {_os()}")
    print(f"  Time        : {time.strftime('%Y-%m-%d %H:%M:%S')}")
    print()


def print_done(root: Path) -> None:
    print()
    print("  ================================================================")
    print("    MoC-DEM installation complete!")
    print()
    if is_windows():
        print("    Next steps:")
        print(f"      Option A: Double-click MoC-DEM.bat in {root}")
        print("      Option B: Open PowerShell, cd to the root, then:")
        print("                . .\\startdev.ps1   (note the dot-space prefix)")
    else:
        print("    Next steps:")
        print(f"      cd {root}")
        print("      source ./startdev.sh")
        if _os() == "Linux":
            print()
            print("    Note: A small ~/.ape-* file (~9 KB) was created by the APE")
            print("    loader on first run. This is expected and non-destructive.")
    print()
    print("    Then run: mocdem check")
    print("  ================================================================")
    print()


# ---------------------------------------------------------------------------
# Main entry point
# ---------------------------------------------------------------------------

def main(
    skip_claude: bool = False,
    skip_git_setup: bool = False,
) -> int:
    """
    Run the full installer. Returns 0 on success, non-zero on failure.
    Designed to be importable for testing -- logic in functions, not at
    module level.
    """
    archive = detect_archive()

    # If no archive and no extracted config.json nearby, we can't proceed.
    # detect_root() will handle prompting appropriately.
    root = detect_root(archive)
    print_banner(root)

    # Phase 1: Extract + path rewrite (only when archive is present).
    # MUST run before loading Setup/*.json -- on a fresh APE install the
    # Setup/ directory does not exist until extraction unpacks it. Loading
    # the version/source manifests first (as an earlier revision did) made
    # load_versions()/load_sources() always read nothing on a clean machine,
    # silently dropping version pinning and per-OS download URLs and then
    # failing phase_uv on every platform where UV wasn't already bundled.
    # Surfaced by the Step 34 fedora VM leg (a true fresh extraction);
    # masked on Windows because prior runs used an already-extracted tree.
    if archive is not None:
        phase_extract(archive, root)

    # Phase 0: version/source manifests (now that Setup/ exists on disk)
    header("Version manifests")
    versions = load_versions(root)
    sources  = load_sources(root)

    # Phase 2: Dirs + secrets
    phase_dirs(root)

    # Phase 3-4: UV + Python
    uv = phase_uv(root, versions, sources)
    if uv is None:
        fail("UV is required. Install it manually and re-run.")
        return 1
    phase_python(root, uv, versions)

    # Phase 5: Git
    git = phase_git(root, versions, sources)

    # Phase 6: Git identity
    phase_git_identity(git, skip=skip_git_setup)

    # Phase 7: CLI
    phase_cli_sync(root, uv)

    # Phase 8: Active projects
    phase_projects(root, uv)

    # Phase 9: Claude Desktop
    phase_claude(root, skip=skip_claude)

    # Phase 10: startdev.sh (POSIX)
    phase_startdev_sh(root)

    # Phase 11: Verify
    phase_verify(root)

    print_done(root)
    return 0


if __name__ == "__main__":
    import argparse

    parser = argparse.ArgumentParser(description="MoC-DEM Bootstrap Installer")
    parser.add_argument("--skip-claude",    action="store_true", help="Skip Claude Desktop setup")
    parser.add_argument("--skip-git-setup", action="store_true", help="Skip Git identity prompts")
    args = parser.parse_args()

    sys.exit(main(skip_claude=args.skip_claude, skip_git_setup=args.skip_git_setup))

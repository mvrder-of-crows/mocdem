# MoC-DEM Bootstrap Installer
# Run this after unzipping MoC-DEM to a new machine.
# Automatically downloads and installs any missing tools (except VSCode).
# Prompts for Git account setup to enable pushing/pulling from day one.
#
# Usage:
#   .\Setup\install.ps1                       (root auto-detected from script location)
#   .\Setup\install.ps1 -Root "D:\MoC-DEM"   (explicit override — rarely needed)

param (
    [string]$Root      = "",   # auto-derived below; pass explicitly to override
    [switch]$SkipClaude,
    [switch]$SkipGitSetup
)

# ---------------------------------------------------------------------------
# Auto-derive root from install.ps1's own location.
# install.ps1 always lives at <root>\Setup\install.ps1, so the root is one
# level up from $PSScriptRoot. This means you never need to pass -Root, even
# when installing to a non-default path like C:\Dick or D:\Work\MoC-DEM.
# An explicit -Root argument still overrides this (e.g. for scripted deploys).
# ---------------------------------------------------------------------------
if (-not $Root) {
    $Root = Split-Path $PSScriptRoot -Parent
}

$ErrorActionPreference = "Continue"

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

function Header($text) {
    Write-Host ""
    Write-Host "  >> $text" -ForegroundColor Cyan
    Write-Host ""
}

function OK($text)   { Write-Host "     [OK]   $text" -ForegroundColor Green }
function WARN($text) { Write-Host "     [WARN] $text" -ForegroundColor Yellow }
function FAIL($text) { Write-Host "     [FAIL] $text" -ForegroundColor Red }
function INFO($text) { Write-Host "     [INFO] $text" -ForegroundColor DarkGray }
function STEP($text) { Write-Host "     [...] $text"  -ForegroundColor White }

function Update-ConfigPath($filePath, $oldRoot, $newRoot) {
    if (-not (Test-Path $filePath)) { return }
    $content = Get-Content $filePath -Raw

    # Replace both forms of the old root path:
    #   1. Single-backslash form  -- appears in .ps1, .bat, plain text files
    #   2. Double-backslash form  -- appears in JSON files (backslash is escaped as \\)
    # We do the double-backslash replacement first so we don't double-escape.
    $oldDouble = $oldRoot.Replace("\", "\\")
    $newDouble = $newRoot.Replace("\", "\\")
    $content = $content.Replace($oldDouble, $newDouble)   # JSON form  (C:\\MoC-DEM)
    $content = $content.Replace($oldRoot,   $newRoot)     # plain form (C:\MoC-DEM)

    Set-Content $filePath $content -Encoding UTF8
}

function Download-File($url, $dest, $label) {
    STEP "Downloading $label..."
    try {
        $request    = [System.Net.HttpWebRequest]::Create($url)
        $response   = $request.GetResponse()
        $total      = $response.ContentLength
        $stream     = $response.GetResponseStream()
        $output     = [System.IO.File]::Create($dest)
        $buffer     = New-Object byte[] 81920
        $read       = 0
        $downloaded = 0
        $timer      = [System.Diagnostics.Stopwatch]::StartNew()
        while (($read = $stream.Read($buffer, 0, $buffer.Length)) -gt 0) {
            $output.Write($buffer, 0, $read)
            $downloaded += $read
            $elapsed = $timer.Elapsed.TotalSeconds
            $speed   = if ($elapsed -gt 0) { [math]::Round($downloaded / 1MB / $elapsed, 1) } else { 0 }
            $mb      = [math]::Round($downloaded / 1MB, 1)
            if ($total -gt 0) {
                $pct = [int](($downloaded / $total) * 100)
                $tot = [math]::Round($total / 1MB, 1)
                Write-Progress -Activity "Downloading $label" -Status "$mb MB / $tot MB  |  $speed MB/s" -PercentComplete $pct
            } else {
                Write-Progress -Activity "Downloading $label" -Status "$mb MB  |  $speed MB/s"
            }
        }
        $output.Close()
        $stream.Close()
        $timer.Stop()
        Write-Progress -Activity "Downloading $label" -Completed
        $totalMb  = [math]::Round($downloaded / 1MB, 1)
        $avgSpeed = [math]::Round($downloaded / 1MB / $timer.Elapsed.TotalSeconds, 1)
        OK "Downloaded $label  ($totalMb MB at avg $avgSpeed MB/s)"
        return $true
    } catch {
        FAIL "Failed to download ${label}: $_"
        return $false
    }
}

function Prompt-YesNo($question) {
    $ans = Read-Host "  $question (y/n)"
    return $ans.Trim().ToLower() -eq "y"
}

# ---------------------------------------------------------------------------
# Banner
# ---------------------------------------------------------------------------

Clear-Host
Write-Host ""
Write-Host "  ================================================================" -ForegroundColor DarkRed
Write-Host "    MoC-DEM Bootstrap Installer" -ForegroundColor Red
Write-Host "    Mvrder of Crows Development Environment Manager" -ForegroundColor DarkGray
Write-Host "  ================================================================" -ForegroundColor DarkRed
Write-Host ""
Write-Host "  Target root : $Root" -ForegroundColor White
Write-Host "  Time        : $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')" -ForegroundColor DarkGray
Write-Host ""

if (-not (Test-Path $Root)) {
    FAIL "Root directory '$Root' does not exist. Did you unzip MoC-DEM here?"
    exit 1
}

# ---------------------------------------------------------------------------
# Phase 0: winget
# winget is a hard dependency. Check before anything else runs.
# ---------------------------------------------------------------------------

Header "Phase 0: winget (required dependency)"

function Test-Winget {
    try {
        $result = winget --version 2>&1
        return ($LASTEXITCODE -eq 0 -or ($result -and $result.ToString().Trim() -ne ""))
    } catch {
        return $false
    }
}

function Install-Winget {
    STEP "Attempting to install winget via App Installer (requires internet)..."
    try {
        # App Installer (which ships winget) is available via the MS Store or direct download.
        # The direct URI triggers MS Store install silently on modern Windows 10/11.
        $appInstallerUrl = "https://aka.ms/getwinget"
        Start-Process $appInstallerUrl
        Write-Host ""
        WARN "The Microsoft Store or browser has been opened to install App Installer (winget)."
        Write-Host "  Complete the installation, then press Enter to continue." -ForegroundColor Yellow
        Read-Host "  Press Enter once winget is installed"

        if (Test-Winget) {
            $ver = (winget --version 2>$null).ToString().Trim()
            OK "winget $ver detected after install"
            return $true
        } else {
            FAIL "winget still not found after installation attempt."
            return $false
        }
    } catch {
        FAIL "Could not open winget install URL: $_"
        return $false
    }
}

if (Test-Winget) {
    $wingetVer = (winget --version 2>$null).ToString().Trim()
    OK "winget $wingetVer found"
} else {
    WARN "winget not found on this machine."
    Write-Host ""
    Write-Host "  winget is required by MoC-DEM for dynamic tool installation." -ForegroundColor Yellow
    Write-Host "  Without it, 'mocdem install <tool>' will not function." -ForegroundColor DarkGray
    Write-Host ""

    if (Prompt-YesNo "Install winget now?") {
        $wingetOk = Install-Winget
        if (-not $wingetOk) {
            FAIL "Cannot continue without winget. Install it manually from https://aka.ms/getwinget, then re-run install.ps1."
            exit 1
        }
    } else {
        FAIL "winget is required. Cannot continue without it."
        Write-Host "  Install winget from: https://aka.ms/getwinget" -ForegroundColor Yellow
        Write-Host "  Then re-run: .\Setup\install.ps1" -ForegroundColor Yellow
        exit 1
    }
}

# ---------------------------------------------------------------------------
# Phase 0b: Scaffold version lock
# scaffold_versions.json is written by `mocdem export scaffold` to record the
# exact tool versions that were installed at export time. When present, every
# tool phase reads from it instead of fetching "latest", giving reproducible
# installs. When absent (manual install or old scaffold), phases fall back to
# their normal latest-fetch behaviour -- nothing breaks.
# ---------------------------------------------------------------------------

$versionsFile = "$Root\Setup\scaffold_versions.json"
$pinnedVersions = @{}

if (Test-Path $versionsFile) {
    try {
        $raw = Get-Content $versionsFile -Raw | ConvertFrom-Json
        foreach ($prop in $raw.PSObject.Properties) {
            if (-not $prop.Name.StartsWith("_")) {
                $pinnedVersions[$prop.Name] = $prop.Value
            }
        }
        $toolCount = $pinnedVersions.Count
        OK "scaffold_versions.json loaded -- $toolCount tool version(s) pinned"
        foreach ($kv in $pinnedVersions.GetEnumerator()) {
            INFO "  $($kv.Key): $($kv.Value)"
        }
    } catch {
        WARN "scaffold_versions.json found but could not be parsed -- falling back to latest versions"
        $pinnedVersions = @{}
    }
} else {
    INFO "No scaffold_versions.json found -- tools will be downloaded at latest versions"
}

# ---------------------------------------------------------------------------
# Phase 1: Path Configuration
# ---------------------------------------------------------------------------

Header "Phase 1: Path Configuration"

$defaultRoot = "C:\MoC-DEM"
$configPath  = "$Root\config.json"

if (-not (Test-Path $configPath)) {
    FAIL "config.json not found at $configPath. Is this a valid MoC-DEM installation?"
    exit 1
}

if ($Root -ne $defaultRoot) {
    INFO "Non-default root detected -- rewriting all paths..."
    foreach ($file in @(
        $configPath,
        "$Root\jail.json",
        "$Root\startdev.ps1",
        "$Root\watcher_start.bat",
        "$Root\Setup\claude_config_template.json",
        "$Root\PROGRESS.md",
        "$Root\SESSION_BRIEF.md"
    )) {
        Update-ConfigPath $file $defaultRoot $Root
    }
    OK "All paths rewritten from '$defaultRoot' to '$Root'"
} else {
    OK "Default root confirmed -- no path rewriting needed"
}

# ---------------------------------------------------------------------------
# Phase 2: Environment Variables
# ---------------------------------------------------------------------------

Header "Phase 2: Environment Variables"

$env:MOC_DEM_ROOT          = $Root
$env:UV_DATA_DIR           = "$Root\Tools\UV\data"
$env:UV_CACHE_DIR          = "$Root\Tools\UV\cache"
$env:UV_PYTHON_INSTALL_DIR = "$Root\Tools\Python\managed"
$env:TMP                   = "$Root\Temp"
$env:TEMP                  = "$Root\Temp"

$env:PATH = "$Root\Tools\UV;" +
            "$Root\Tools\Python;" +
            "$Root\Tools\Git\cmd;" +
            "$Root\Tools\Git\bin;" +
            $env:PATH

OK "Base environment variables set"

# Ensure required dirs exist
@(
    "$Root\Temp",
    "$Root\Archives",
    "$Root\Projects\VMs",
    "$Root\Tools\UV\data", "$Root\Tools\UV\cache",
    "$Root\Tools\Python\managed"
) | ForEach-Object {
    if (-not (Test-Path $_)) { New-Item -ItemType Directory -Path $_ | Out-Null }
}

# Ensure secrets/.gitignore exists with wildcard (blocks all secrets from git)
$secretsDir = "$Root\secrets"
if (-not (Test-Path $secretsDir)) { New-Item -ItemType Directory $secretsDir | Out-Null }
$gitignorePath = "$secretsDir\.gitignore"
if (-not (Test-Path $gitignorePath)) {
    Set-Content $gitignorePath "*" -Encoding UTF8
    OK "secrets/.gitignore created"
} else {
    OK "secrets/.gitignore already exists"
}

# ---------------------------------------------------------------------------
# Phase 3: UV
# ---------------------------------------------------------------------------

Header "Phase 3: UV (Python package manager)"

$uvExe = "$Root\Tools\UV\uv.exe"

if (Test-Path $uvExe) {
    $uvVer = (& $uvExe --version 2>$null) -replace "uv ", ""
    OK "UV $uvVer already present"
} else {
    WARN "UV not found in bundle -- downloading now (required)."
    if ($true) {
        # Use pinned version from scaffold_versions.json if available.
        # UV version strings from --version look like "uv 0.5.21 (abc1234 2025-01-01)"
        # The GitHub release tag matches the semver part: e.g. "0.5.21"
        if ($pinnedVersions.ContainsKey("uv")) {
            $rawUvVer = $pinnedVersions["uv"]
            # Extract semver from "uv X.Y.Z (...)" if needed
            if ($rawUvVer -match "uv\s+([\d]+\.[\d]+\.[\d]+)") { $rawUvVer = $Matches[1] }
            $uvUrl = "https://github.com/astral-sh/uv/releases/download/$rawUvVer/uv-x86_64-pc-windows-msvc.zip"
            INFO "Using pinned UV version: $rawUvVer"
        } else {
            $uvUrl = "https://github.com/astral-sh/uv/releases/latest/download/uv-x86_64-pc-windows-msvc.zip"
        }
        $uvZip = "$Root\Temp\uv.zip"
        $uvDir = "$Root\Tools\UV"

        if (Download-File $uvUrl $uvZip "UV") {
            STEP "Extracting UV..."
            Expand-Archive $uvZip -DestinationPath $uvDir -Force
            if (-not (Test-Path $uvExe)) {
                Get-ChildItem "$uvDir" -Recurse -Filter "uv.exe" | ForEach-Object {
                    Copy-Item $_.FullName $uvExe -Force
                }
            }
            Remove-Item $uvZip -Force -ErrorAction SilentlyContinue
            if (Test-Path $uvExe) {
                OK "UV installed to $uvExe"
            } else {
                FAIL "UV extraction failed. MoC-DEM cannot continue without UV."
                exit 1
            }
        } else {
            FAIL "UV download failed. Cannot continue."
            exit 1
        }
    } else {
        FAIL "UV is required. Re-run install.ps1 when ready."
        exit 1
    }
}

# ---------------------------------------------------------------------------
# Phase 4: Python (portable embeddable + managed full build)
# ---------------------------------------------------------------------------

Header "Phase 4: Python"

# Tools\Python\python.exe is the embeddable (minimal) Python used ONLY as an
# install-time bootstrap -- it gives uv something to run before the managed
# CPython build is downloaded. It intentionally lacks tkinter, Tcl/Tk, and
# other stdlib extensions. Do NOT delete it; fresh installs need it.
# All project and CLI venvs are built on the managed binary (cpython-3.12.x)
# which uv downloads in this phase and which includes the full stdlib.
$pythonExe = "$Root\Tools\Python\python.exe"

if (Test-Path $pythonExe) {
    $pyVer = (& $pythonExe --version 2>$null)
    OK "Portable Python found: $pyVer"
} else {
    WARN "Portable Python not found in bundle -- downloading now (required)."
    if ($true) {
        $pyUrl = "https://www.python.org/ftp/python/3.12.9/python-3.12.9-embed-amd64.zip"
        $pyZip = "$Root\Temp\python.zip"
        $pyDir = "$Root\Tools\Python"

        if (Download-File $pyUrl $pyZip "Python 3.12 (embeddable)") {
            STEP "Extracting Python..."
            if (-not (Test-Path $pyDir)) { New-Item -ItemType Directory $pyDir | Out-Null }
            Expand-Archive $pyZip -DestinationPath $pyDir -Force
            Remove-Item $pyZip -Force -ErrorAction SilentlyContinue
            $pth = Get-ChildItem $pyDir -Filter "python*._pth" | Select-Object -First 1
            if ($pth) {
                $content = Get-Content $pth.FullName -Raw
                $content = $content -replace "#import site", "import site"
                Set-Content $pth.FullName $content
            }
            OK "Portable Python extracted to $pyDir"
        }
    } else {
        WARN "Skipping portable Python. uv will use its managed Python instead."
    }
}

# Install managed Python via uv (full build -- includes tkinter, ssl, all stdlib).
# Use the pinned version from scaffold_versions.json when available so the new
# machine gets the exact same CPython build that was running at export time.
# Python version strings look like "Python 3.12.13" or the managed dir name
# "cpython-3.12.13-windows-x86_64-none" -- we extract just "3.12.13".
$uvPythonTarget = "cpython-3.12"   # fallback: latest 3.12.x
if ($pinnedVersions.ContainsKey("python")) {
    $rawPyVer = $pinnedVersions["python"]
    if ($rawPyVer -match "([\d]+\.[\d]+\.[\d]+)") {
        $uvPythonTarget = "cpython-$($Matches[1])"
        INFO "Using pinned Python version: $($Matches[1])"
    }
}
STEP "Installing managed Python ($uvPythonTarget) via uv (full build)..."
INFO "This downloads ~21 MB and may take 1-2 minutes -- please wait..."
$env:UV_PYTHON = ""
$uvTimer = [System.Diagnostics.Stopwatch]::StartNew()
& $uvExe python install $uvPythonTarget 2>&1 | ForEach-Object { INFO $_ }
$uvTimer.Stop()
$elapsed = [math]::Round($uvTimer.Elapsed.TotalSeconds)
INFO "Python install completed in ${elapsed}s"

# Locate managed Python and set TCL/TK env vars for tkinter support
$managedPython = Get-ChildItem "$Root\Tools\Python\managed" -Filter "cpython-3.12.*-windows-x86_64-none" -Directory |
                 Sort-Object Name -Descending | Select-Object -First 1

if ($managedPython) {
    $mp = $managedPython.FullName
    $env:UV_PYTHON   = "$mp\python.exe"
    $env:PATH        = "$mp;" + "$mp\DLLs;" + "$mp\Scripts;" + $env:PATH
    OK "Managed Python: $mp"
    OK "DLLs added to PATH -- tkinter fully supported"
} else {
    WARN "Could not locate managed Python directory. TCL/TK env vars not set."
}

# ---------------------------------------------------------------------------
# Phase 5: Git
# ---------------------------------------------------------------------------

Header "Phase 5: Git"

$gitExe = "$Root\Tools\Git\cmd\git.exe"

if (Test-Path $gitExe) {
    $gitVer = (& $gitExe --version 2>$null)
    OK "Git already present: $gitVer"
} else {
    WARN "Git not found in bundle -- downloading now (required)."
    if ($true) {
        STEP "Fetching latest Git for Windows release info..."
        try {
            $release = Invoke-RestMethod "https://api.github.com/repos/git-for-windows/git/releases/latest"
            $asset   = $release.assets | Where-Object { $_.name -like "*PortableGit*64-bit*7z*" } | Select-Object -First 1
            $gitUrl  = if ($asset) { $asset.browser_download_url } else {
                "https://github.com/git-for-windows/git/releases/download/v2.47.1.windows.1/PortableGit-2.47.1-64-bit.7z.exe"
            }
        } catch {
            $gitUrl = "https://github.com/git-for-windows/git/releases/download/v2.47.1.windows.1/PortableGit-2.47.1-64-bit.7z.exe"
        }

        $gitInstaller = "$Root\Temp\PortableGit.exe"
        $gitDir       = "$Root\Tools\Git"

        if (Download-File $gitUrl $gitInstaller "Portable Git") {
            STEP "Extracting Portable Git..."
            if (-not (Test-Path $gitDir)) { New-Item -ItemType Directory $gitDir | Out-Null }
            Start-Process -FilePath $gitInstaller -ArgumentList "-o`"$gitDir`" -y" -Wait -NoNewWindow
            Remove-Item $gitInstaller -Force -ErrorAction SilentlyContinue
            if (Test-Path $gitExe) {
                OK "Git installed to $gitDir"
            } else {
                FAIL "Git extraction failed. Please manually extract PortableGit into $gitDir"
            }
        }
    } else {
        WARN "Git skipped. Version control will not work until Git is installed."
    }
}

# ---------------------------------------------------------------------------
# Phase 6: Git Account Setup
# ---------------------------------------------------------------------------

Header "Phase 6: Git Account Setup"

if (-not $SkipGitSetup -and (Test-Path $gitExe)) {
    $existingName  = & $gitExe config --global user.name  2>$null
    $existingEmail = & $gitExe config --global user.email 2>$null

    if ($existingName -and $existingEmail) {
        OK "Git already configured: $existingName <$existingEmail>"
        if (-not (Prompt-YesNo "Update Git identity?")) {
            $skipGitIdentity = $true
        }
    }

    if (-not $skipGitIdentity) {
        Write-Host ""
        Write-Host "  Git Identity Setup" -ForegroundColor Cyan
        Write-Host "  This is used for all commits and pushes." -ForegroundColor DarkGray
        Write-Host ""
        $gitName  = Read-Host "  Your full name (e.g. Adetobi)"
        $gitEmail = Read-Host "  Your email (must match your GitHub/GitLab account)"
        if ($gitName -and $gitEmail) {
            & $gitExe config --global user.name  $gitName
            & $gitExe config --global user.email $gitEmail
            OK "Git identity set: $gitName <$gitEmail>"
        } else {
            WARN "Skipped -- empty input. Run: git config --global user.name/email later."
        }
    }

    & $gitExe config --global init.defaultBranch main 2>$null
    OK "Default branch set to 'main'"
    & $gitExe config --global core.autocrlf true 2>$null
    OK "Line endings configured for Windows (autocrlf=true)"

    Write-Host ""
    Write-Host "  Credential Storage" -ForegroundColor Cyan
    Write-Host "    [1] Windows Credential Manager (recommended)" -ForegroundColor White
    Write-Host "    [2] Store in plain text file" -ForegroundColor White
    Write-Host "    [3] Skip" -ForegroundColor DarkGray
    Write-Host ""
    $credChoice = Read-Host "  Choice (1/2/3)"
    switch ($credChoice.Trim()) {
        "1" { & $gitExe config --global credential.helper manager; OK "Credentials: Windows Credential Manager" }
        "2" { & $gitExe config --global credential.helper store;   WARN "Credentials stored in plain text at ~/.git-credentials" }
        default { INFO "Credential storage skipped." }
    }

    Write-Host ""
    if (Prompt-YesNo "Set up an SSH key for GitHub/GitLab? (recommended for passwordless push)") {
        $sshDir     = "$Root\secrets\keys"
        $sshKeyPath = "$sshDir\id_ed25519"
        if (-not (Test-Path $sshDir)) { New-Item -ItemType Directory $sshDir | Out-Null }

        if (Test-Path $sshKeyPath) {
            OK "SSH key already exists at $sshKeyPath"
        } else {
            $sshEmail = Read-Host "  Email for SSH key (press Enter to use $gitEmail)"
            if (-not $sshEmail) { $sshEmail = $gitEmail }
            $sshKeygen = "$Root\Tools\Git\usr\bin\ssh-keygen.exe"
            if (Test-Path $sshKeygen) {
                & $sshKeygen -t ed25519 -C $sshEmail -f $sshKeyPath -N '""' 2>$null
                OK "SSH key generated at $sshKeyPath"
                Write-Host ""
                Write-Host "  Add this public key to GitHub -> Settings -> SSH Keys:" -ForegroundColor Yellow
                Get-Content "$sshKeyPath.pub" | Write-Host -ForegroundColor White
                Write-Host ""
                Read-Host "  Press Enter once you have added the key to continue"
            } else {
                WARN "ssh-keygen not found. Skipping SSH key generation."
            }
        }

        $sshConfig = "$Root\secrets\keys\config"
        if (-not (Test-Path $sshConfig)) {
            Set-Content $sshConfig "Host github.com`n    HostName github.com`n    User git`n    IdentityFile $sshKeyPath`n`nHost gitlab.com`n    HostName gitlab.com`n    User git`n    IdentityFile $sshKeyPath`n"
            OK "SSH config written to $sshConfig"
        }
    }
} elseif ($SkipGitSetup) {
    INFO "Git account setup skipped (--SkipGitSetup)"
} else {
    WARN "Git not found -- skipping account setup."
}

# ---------------------------------------------------------------------------
# Phase 7: CLI
# ---------------------------------------------------------------------------

Header "Phase 7: MoC-DEM CLI"

$cliPath = "$Root\CLI"
if ((Test-Path $uvExe) -and (Test-Path "$cliPath\pyproject.toml")) {
    STEP "Running uv sync in CLI/..."
    # Use the managed Python explicitly so the CLI venv is built on the full
    # CPython build (with tkinter, Tcl/Tk, complete stdlib) -- never the shim.
    # $managedPython was resolved in Phase 4; fall back to empty string if
    # Phase 4 was skipped (uv will resolve its own managed Python in that case).
    $cliPython = if ($managedPython) { "$($managedPython.FullName)\python.exe" } else { "" }
    $env:UV_PYTHON = $cliPython
    & $uvExe sync --project $cliPath 2>&1 | ForEach-Object { INFO $_ }
    $env:UV_PYTHON = ""
    OK "CLI dependencies installed"
} else {
    WARN "CLI sync skipped -- uv or CLI/pyproject.toml not found"
}

# ---------------------------------------------------------------------------
# Phase 9: Active Projects
# ---------------------------------------------------------------------------

Header "Phase 8: Active Projects"

$configJson     = Get-Content $configPath -Raw | ConvertFrom-Json
$activeProjects = $configJson.projects.active

if ($activeProjects.Count -eq 0) {
    INFO "No active projects to sync."
} else {
    foreach ($project in $activeProjects) {
        $projectPath = "$Root\Projects\$project"
        if (Test-Path "$projectPath\pyproject.toml") {
            STEP "Syncing $project..."
            $env:UV_PYTHON = if ($managedPython) { "$($managedPython.FullName)\python.exe" } else { "" }
            & $uvExe sync --project $projectPath 2>&1 | Out-Null
            $env:UV_PYTHON = ""
            OK "$project synced"
        } elseif (Test-Path $projectPath) {
            INFO "$project present but no pyproject.toml -- skipping uv sync"
        } else {
            # Project listed in config but not in this export -- silently skip.
            # Scaffold exports only include scaffold_projects; other projects are
            # user-created and must be cloned/restored separately.
        }
    }
}

# ---------------------------------------------------------------------------
# Phase 10: VSCode
# ---------------------------------------------------------------------------

Header "Phase 9: VSCode"

$vscodeExe = "$Root\Tools\VSCode\bin\code.cmd"
$vscodeDir = "$Root\Tools\VSCode"

if (Test-Path $vscodeExe) {
    OK "VSCode already present at $vscodeDir"
} else {
    WARN "VSCode not found in bundle."
    Write-Host ""
    Write-Host "  To install VSCode (portable) into MoC-DEM:" -ForegroundColor Yellow
    Write-Host "    1. Go to: https://code.visualstudio.com/download" -ForegroundColor White
    Write-Host "       Click '.zip' under Windows x64" -ForegroundColor DarkGray
    Write-Host "    2. Extract the ZIP contents into: $vscodeDir\" -ForegroundColor White
    Write-Host "    3. Create the data folder:        $vscodeDir\data\" -ForegroundColor White
    Write-Host "    4. Re-run install.ps1 to confirm detection." -ForegroundColor White
    Write-Host ""
    INFO "VSCode is optional -- all other tools work without it."
}

# ---------------------------------------------------------------------------
# Phase 11: Claude Desktop
# ---------------------------------------------------------------------------

Header "Phase 10: Claude Desktop"

if (-not $SkipClaude) {
    $claudeConfigDir  = "$env:APPDATA\Claude"
    $claudeConfigFile = "$claudeConfigDir\claude_desktop_config.json"
    $templateFile     = "$Root\Setup\claude_config_template.json"
    $claudeExe        = "$env:LOCALAPPDATA\AnthropicClaude\Claude.exe"

    if (Test-Path $claudeExe) {
        OK "Claude Desktop found"
        if (-not (Test-Path $claudeConfigDir)) { New-Item -ItemType Directory $claudeConfigDir | Out-Null }
        if (Test-Path $claudeConfigFile) {
            $existing = Get-Content $claudeConfigFile -Raw | ConvertFrom-Json
            $template = Get-Content $templateFile     -Raw | ConvertFrom-Json
            # Merge mcpServers
            foreach ($srv in $template.mcpServers.PSObject.Properties) {
                $existing.mcpServers | Add-Member -NotePropertyName $srv.Name -NotePropertyValue $srv.Value -Force
            }
            # Merge systemPrompt (always overwrite -- template is source of truth)
            if ($template.systemPrompt) {
                $existing | Add-Member -NotePropertyName "systemPrompt" -NotePropertyValue $template.systemPrompt -Force
            }
            $existing | ConvertTo-Json -Depth 10 | Set-Content $claudeConfigFile -Encoding UTF8
            OK "DevMCP merged into claude_desktop_config.json"
        } else {
            Copy-Item $templateFile $claudeConfigFile
            OK "claude_desktop_config.json created"
        }
        INFO "Restart Claude Desktop to activate the DevMCP server"
    } else {
        WARN "Claude Desktop not found."
        if (Prompt-YesNo "Open Claude Desktop download page in browser?") {
            Start-Process "https://claude.ai/download"
        } else {
            INFO "Install Claude Desktop from https://claude.ai/download, then re-run install.ps1."
        }
    }
} else {
    INFO "Claude Desktop setup skipped (--SkipClaude)"
}

# ---------------------------------------------------------------------------
# Phase 12: Secrets
# ---------------------------------------------------------------------------

Header "Phase 11: Secrets"

$secretsDir = "$Root\secrets"
if (-not (Test-Path $secretsDir)) { New-Item -ItemType Directory $secretsDir | Out-Null }

$envFile = "$secretsDir\.env"
if (-not (Test-Path $envFile)) {
    Set-Content $envFile "# MoC-DEM secrets -- KEY=VALUE format`n# This file is git-ignored. Never commit it.`n"
    OK "secrets/.env created (empty template)"
} else {
    OK "secrets/.env already exists"
}

# ---------------------------------------------------------------------------
# Phase 13: LLM Framework
# ---------------------------------------------------------------------------

Header "Phase 12: LLM Framework"

INFO "An LLM framework enables AI commands in MoC-DEM. Ollama is the default."
INFO "You can skip this now and run 'mocdem install llm' at any time."
Write-Host ""

$llmDir      = "$Root\Tools\LLM"
$llmModels   = "$llmDir\models"
$ollamaUrl   = "https://github.com/ollama/ollama/releases/latest/download/ollama-windows-amd64.exe"

if (-not (Test-Path $llmDir))    { New-Item -ItemType Directory $llmDir    | Out-Null }
if (-not (Test-Path $llmModels)) { New-Item -ItemType Directory $llmModels | Out-Null }

function Test-LLMExe($exePath) {
    if (-not (Test-Path $exePath)) { return $false }
    try {
        $result = & $exePath --version 2>&1
        return $LASTEXITCODE -eq 0 -or ($result -and $result.ToString().Trim() -ne "")
    } catch {
        return $false
    }
}

function Find-ExeInZip($zipPath, $extractDir) {
    if (Test-Path $extractDir) { Remove-Item $extractDir -Recurse -Force }
    New-Item -ItemType Directory $extractDir | Out-Null
    Expand-Archive $zipPath -DestinationPath $extractDir -Force

    $exes = Get-ChildItem $extractDir -Recurse -Filter "*.exe"

    $installerLike = $exes | Where-Object {
        $_.Name -match "(?i)(setup|install|installer)" -or $_.Length -gt 150MB
    }
    if ($installerLike) {
        return @{ error = "Installer exe detected inside zip. Installer exes break jail compliance. Use a portable exe instead." }
    }

    if ($exes.Count -eq 0) {
        return @{ error = "No .exe found inside the zip." }
    }

    if ($exes.Count -eq 1) {
        return @{ exe = $exes[0].FullName }
    }

    Write-Host ""
    Write-Host "  Multiple exes found inside the zip:" -ForegroundColor Yellow
    for ($i = 0; $i -lt $exes.Count; $i++) {
        $rel = $exes[$i].FullName.Replace($extractDir, "").TrimStart("\")
        Write-Host "    [$($i+1)] $rel" -ForegroundColor White
    }
    $pick = Read-Host "  Which one is the framework exe? (number)"
    $idx  = [int]$pick - 1
    if ($idx -ge 0 -and $idx -lt $exes.Count) {
        return @{ exe = $exes[$idx].FullName }
    }
    return @{ error = "Invalid selection." }
}

# --- Check if already present and valid ---
$existingExes = Get-ChildItem $llmDir -Filter "*.exe" -ErrorAction SilentlyContinue |
                Where-Object { $_.Name -notmatch "(?i)(setup|install)" }

if ($existingExes) {
    $candidate = $existingExes | Select-Object -First 1
    if (Test-LLMExe $candidate.FullName) {
        OK "LLM framework already present: $($candidate.Name)"
        $llmConfigured = $true
    }
}

if (-not $llmConfigured) {
    if (-not (Prompt-YesNo "Set up an LLM framework now?")) {
        WARN "LLM framework skipped. Run 'mocdem install llm' when you are ready."
        $llmConfigured = $true  # soft skip -- not a failure
    }
}

while (-not $llmConfigured) {
    Write-Host "  How would you like to set up an LLM framework?" -ForegroundColor Cyan
    Write-Host "    [1] Auto-download Ollama (recommended)" -ForegroundColor White
    Write-Host "    [2] I already have a framework exe" -ForegroundColor White
    Write-Host "    [3] Provide a download URL" -ForegroundColor White
    Write-Host "    [4] I will place the exe manually" -ForegroundColor DarkGray
    Write-Host "    [5] Skip for now" -ForegroundColor DarkGray
    Write-Host ""
    $choice = Read-Host "  Choice (1/2/3/4/5)"

    switch ($choice.Trim()) {

        "1" {
            $dest = "$llmDir\ollama.exe"
            if (Download-File $ollamaUrl $dest "Ollama") {
                if (Test-LLMExe $dest) {
                    OK "Ollama installed at $dest"
                    $llmConfigured = $true
                } else {
                    WARN "Ollama download succeeded but exe did not respond. Try again or skip."
                    Remove-Item $dest -Force -ErrorAction SilentlyContinue
                }
            } else {
                WARN "Download failed. Check your internet connection and try again."
            }
        }

        "2" {
            $exePath = Read-Host "  Full path to your framework exe"
            $exePath = $exePath.Trim().Trim('"')
            if (Test-LLMExe $exePath) {
                $destName = Split-Path $exePath -Leaf
                $dest     = "$llmDir\$destName"
                Copy-Item $exePath $dest -Force
                OK "Copied $destName to $llmDir"
                $llmConfigured = $true
            } else {
                WARN "Could not verify that exe (--version failed or file not found). Try again."
            }
        }

        "3" {
            $url  = Read-Host "  Download URL"
            $url  = $url.Trim()
            $name = ($url -split "[/?]" | Where-Object { $_ -match "\." } | Select-Object -Last 1)
            if (-not $name) { $name = "framework_download" }
            $tmpPath    = "$Root\Temp\$name"
            $extractDir = "$Root\Temp\llm_extract"

            if (Download-File $url $tmpPath $name) {
                if ($name -match "\.zip$") {
                    STEP "Extracting zip..."
                    $result = Find-ExeInZip $tmpPath $extractDir
                    if ($result.error) {
                        WARN $result.error
                        Remove-Item $tmpPath    -Force -Recurse -ErrorAction SilentlyContinue
                        Remove-Item $extractDir -Force -Recurse -ErrorAction SilentlyContinue
                    } else {
                        $destName = Split-Path $result.exe -Leaf
                        $dest     = "$llmDir\$destName"
                        Move-Item $result.exe $dest -Force
                        Remove-Item $tmpPath    -Force -Recurse -ErrorAction SilentlyContinue
                        Remove-Item $extractDir -Force -Recurse -ErrorAction SilentlyContinue
                        if (Test-LLMExe $dest) {
                            OK "Framework installed at $dest"
                            $llmConfigured = $true
                        } else {
                            WARN "Exe found but --version failed. Try a different source."
                            Remove-Item $dest -Force -ErrorAction SilentlyContinue
                        }
                    }
                } elseif ($name -match "\.exe$") {
                    $dest = "$llmDir\$name"
                    Move-Item $tmpPath $dest -Force
                    if (Test-LLMExe $dest) {
                        OK "Framework installed at $dest"
                        $llmConfigured = $true
                    } else {
                        WARN "Exe downloaded but --version failed. Try a different source."
                        Remove-Item $dest -Force -ErrorAction SilentlyContinue
                    }
                } else {
                    WARN "Downloaded file is neither .exe nor .zip. Cannot proceed with this URL."
                    Remove-Item $tmpPath -Force -ErrorAction SilentlyContinue
                }
            }
        }

        "4" {
            Write-Host ""
            Write-Host "  Place your framework exe inside:" -ForegroundColor Yellow
            Write-Host "    $llmDir\" -ForegroundColor White
            Write-Host ""
            Write-Host "  Any portable .exe is accepted (e.g. ollama.exe, llama-server.exe)." -ForegroundColor DarkGray
            Write-Host "  Do NOT place an installer exe here -- portable exes only." -ForegroundColor DarkGray
            Write-Host ""
            Read-Host "  Press Enter when the file is in place (Ctrl+C to cancel)"

            $placed = Get-ChildItem $llmDir -Filter "*.exe" -ErrorAction SilentlyContinue |
                      Where-Object { $_.Name -notmatch "(?i)(setup|install)" }
            if ($placed) {
                $candidate = $placed | Select-Object -First 1
                if (Test-LLMExe $candidate.FullName) {
                    OK "Framework detected and verified: $($candidate.Name)"
                    $llmConfigured = $true
                } else {
                    WARN "$($candidate.Name) did not respond to --version. Try a valid portable exe."
                }
            } else {
                WARN "No exe found in $llmDir."
            }
        }

        "5" {
            WARN "LLM framework skipped. Run 'mocdem install llm' when you are ready."
            $llmConfigured = $true  # soft skip
        }

        default {
            WARN "Invalid choice. Please enter 1, 2, 3, 4, or 5."
        }
    }
}

OK "LLM models directory: $llmModels"

# ---------------------------------------------------------------------------
# Phase 13: Elevated Password
# ---------------------------------------------------------------------------

Header "Phase 13: Elevated Password"

if (Prompt-YesNo "Set up elevated (sudo) password now?") {
    $uvExeElev = "$Root\Tools\UV\uv.exe"
    $cliElev   = "$Root\CLI"
    if ((Test-Path $uvExeElev) -and (Test-Path "$cliElev\pyproject.toml")) {
        & $uvExeElev run --project $cliElev python -c "from mocdem.elevated import setup_password; setup_password()"

        # After password is set, apply baseline attrib +R protection to the three
        # critical jail files. attrib +R doesn't need elevation and is accepted by
        # mocdem check (W010-W012) as a valid lock. Users can upgrade to full
        # icacls locking at any time via: mocdem jail lock
        $jailFiles = @(
            "$Root\jail.json",
            "$Root\Projects\DevMCP\mcp_server.py",
            "$Root\CLI\src\mocdem\elevated.py"
        )
        $anyLocked = $false
        foreach ($f in $jailFiles) {
            if (Test-Path $f) {
                attrib +R $f 2>$null
                OK "Locked (attrib +R): $(Split-Path $f -Leaf)"
                $anyLocked = $true
            } else {
                WARN "Not found, skipping lock: $f"
            }
        }
        if ($anyLocked) {
            INFO "Jail files locked with attrib +R. For stronger icacls protection, run: mocdem jail lock"
        }
    } else {
        INFO "CLI not ready yet -- run 'mocdem elevated set-password' after setup completes."
    }
} else {
    INFO "Skipping. Run 'mocdem elevated set-password' any time to configure."
    INFO "Jail files will be locked automatically after password is set."
}

# ---------------------------------------------------------------------------
# Phase 14: Filesystem Watcher (Task Scheduler)
# ---------------------------------------------------------------------------

Header "Phase 14: Filesystem Watcher"

$watcherBat  = "$Root\watcher_start.bat"
$taskName    = "MoC-DEM-Watcher"
$taskExists  = schtasks /query /tn $taskName 2>$null

if ($taskExists) {
    OK "Task Scheduler entry '$taskName' already registered"
} elseif (Test-Path $watcherBat) {
    STEP "Registering watcher as a Task Scheduler login task..."

    # schtasks /create requires admin. Attempt it and catch access denied gracefully.
    $result = schtasks /create `
        /tn  $taskName `
        /tr  "`"$watcherBat`"" `
        /sc  onlogon `
        /ru  $env:USERNAME `
        /rl  highest `
        /f `
        /delay 0001:00 2>&1

    $resultStr = $result -join " "

    if ($resultStr -match "(?i)(access is denied|cannot be completed|error)") {
        WARN "Task Scheduler registration requires admin rights -- skipping auto-register."
        INFO "The watcher will not auto-start on login."
        INFO "To register it manually, run this once as Administrator:"
        INFO "  schtasks /create /tn MoC-DEM-Watcher /tr `"$watcherBat`" /sc onlogon /ru $env:USERNAME /rl highest /f"
        INFO "Or just run watcher_start.bat manually at the start of each session."
    } elseif (schtasks /query /tn $taskName 2>$null) {
        # Add restart-on-failure via XML patch
        $xml = (schtasks /query /tn $taskName /xml 2>$null) -join "`n"
        if ($xml -and $xml -notmatch "RestartOnFailure") {
            $patch = $xml -replace "</Settings>", @"
  <RestartOnFailure>
    <Interval>PT1M</Interval>
    <Count>99</Count>
  </RestartOnFailure>
</Settings>
"@
            $tmpXml = "$Root\Temp\watcher_task.xml"
            Set-Content $tmpXml $patch -Encoding UTF8
            schtasks /create /tn $taskName /xml $tmpXml /f 2>&1 | Out-Null
            Remove-Item $tmpXml -Force -ErrorAction SilentlyContinue
        }
        OK "Task '$taskName' registered -- watcher will start on next login"
        if (Prompt-YesNo "Start the watcher now without waiting for next login?") {
            Start-Process -FilePath $watcherBat -WindowStyle Hidden
            OK "Watcher launched"
        }
    } else {
        WARN "Task registration failed for an unknown reason. Run watcher_start.bat manually to start the watcher."
    }
} else {
    WARN "watcher_start.bat not found at $watcherBat -- skipping watcher registration"
    INFO "Re-run install.ps1 after setup completes if needed."
}

# ---------------------------------------------------------------------------
# Phase 15: Desktop Shortcut
# ---------------------------------------------------------------------------

Header "Phase 15: Desktop Shortcut"

$launcherBat = "$Root\MoC-DEM.bat"
if (Test-Path $launcherBat) {
    $desktopPath  = [System.Environment]::GetFolderPath("Desktop")
    $shortcutPath = "$desktopPath\MoC-DEM.lnk"

    $createShortcut = $false
    if (Test-Path $shortcutPath) {
        if (Prompt-YesNo "A MoC-DEM shortcut already exists on your desktop. Overwrite?") {
            $createShortcut = $true
        } else {
            INFO "Shortcut creation skipped -- existing shortcut kept."
        }
    } else {
        if (Prompt-YesNo "Create a desktop shortcut for MoC-DEM?") {
            $createShortcut = $true
        } else {
            INFO "Shortcut skipped. Run MoC-DEM.bat directly from $Root at any time."
        }
    }

    if ($createShortcut) {
        try {
            $shell    = New-Object -ComObject WScript.Shell
            $shortcut = $shell.CreateShortcut($shortcutPath)
            $shortcut.TargetPath       = $launcherBat
            $shortcut.WorkingDirectory = $Root
            $shortcut.Description      = "Open MoC-DEM development session"
            $shortcut.IconLocation     = "powershell.exe,0"
            $shortcut.Save()
            OK "Desktop shortcut created: $shortcutPath"
        } catch {
            WARN "Could not create desktop shortcut: $_"
        }
    }
} else {
    WARN "MoC-DEM.bat not found at $launcherBat -- shortcut skipped."
}

# ---------------------------------------------------------------------------
# Phase 16: Final Verification
# ---------------------------------------------------------------------------

Header "Phase 16: Final Verification"

& "$Root\Setup\verify.ps1" -Root $Root

# ---------------------------------------------------------------------------
# Done
# ---------------------------------------------------------------------------

Write-Host ""
Write-Host "  ================================================================" -ForegroundColor DarkGreen
Write-Host "    MoC-DEM installation complete!" -ForegroundColor Green
Write-Host ""
Write-Host "    Next steps:" -ForegroundColor White
Write-Host "      Option A: Double-click MoC-DEM.bat (or the desktop shortcut)" -ForegroundColor Cyan
Write-Host "      Option B: Open PowerShell, cd $Root, then:" -ForegroundColor Cyan
Write-Host "                . .\startdev.ps1   (note the dot-space prefix)" -ForegroundColor Cyan
Write-Host ""
Write-Host "      Then run: mocdem check" -ForegroundColor Cyan
Write-Host "      At end of session: mocdem recap" -ForegroundColor Cyan
Write-Host ""
Write-Host "    If any tool was skipped, re-run install.ps1 after fixing it." -ForegroundColor DarkGray
Write-Host "  ================================================================" -ForegroundColor DarkGreen
Write-Host ""

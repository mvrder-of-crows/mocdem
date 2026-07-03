# MoC-DEM Session Launcher
# Run this script to initialize your development environment for the session.
# Usage: . .\startdev.ps1  (dot-source to load functions into current session)

$ROOT = "C:\MoC-DEM"

# --- Scaffold essentials (always required) ---
$env:MOC_DEM_ROOT          = $ROOT
$env:UV_DATA_DIR           = "$ROOT\Tools\UV\data"
$env:UV_CACHE_DIR          = "$ROOT\Tools\UV\cache"
$env:UV_PYTHON_INSTALL_DIR = "$ROOT\Tools\Python\managed"
$env:TMP                   = "$ROOT\Temp"
$env:TEMP                  = "$ROOT\Temp"

# --- UV (always required) ---
$env:PATH = "$ROOT\Tools\UV;" + $env:PATH

# --- Managed Python (resolve dynamically — never hardcode the version string) ---
# Filter out junctions (.LinkType) so only the real versioned directory is selected.
# This prevents the cpython-3.12-* junction from sorting above cpython-3.12.13-*.
$MANAGED = Get-ChildItem "$ROOT\Tools\Python\managed" -Directory -Filter "cpython-*" -ErrorAction SilentlyContinue |
           Where-Object { -not $_.LinkType } |
           Sort-Object Name | Select-Object -Last 1 -ExpandProperty FullName

if ($MANAGED) {
    $env:UV_PYTHON = "$MANAGED\python.exe"
    $env:PATH      = "$MANAGED;" + "$MANAGED\DLLs;" + "$MANAGED\Scripts;" + $env:PATH
}

# NOTE: Tools\Python\python.exe (3.12.9 shim) intentionally excluded from PATH.
# UV_PYTHON points to the managed binary above. The shim caused uv to rebuild
# the CLI venv on every mocdem call (PATH-resolved 3.12.9 vs venv's 3.12.13 mismatch).

# --- Manifest-driven tool injection ---
# Read all manifests from Tools\manifests\. For each tool whose exe exists:
# set its declared env_vars and inject its path_entries into PATH.
# Adding a new tool never requires editing this file — drop a manifest and go.
#
# Concept — why PowerShell reads JSON directly:
#   startdev.ps1 runs before the Python CLI is available (it IS the bootstrap).
#   We can't call `mocdem` here to read manifests — that would be circular.
#   PowerShell's ConvertFrom-Json handles this natively with zero dependencies.

$configRaw   = Get-Content "$ROOT\config.json" -Raw | ConvertFrom-Json
$manifestDir = "$ROOT\Tools\manifests"

function Resolve-DottedKey($obj, [string]$key) {
    # Walk a dotted path like "tools.git.cmd_dir" into a parsed JSON object.
    # Returns $null if any segment is missing.
    $node = $obj
    foreach ($part in $key.Split(".")) {
        if ($null -eq $node) { return $null }
        $node = $node.$part
    }
    return $node
}

Get-ChildItem "$manifestDir\*.json" | ForEach-Object {
    $m = Get-Content $_.FullName -Raw | ConvertFrom-Json

    # Resolve exe from the manifest's exe_path_key (dotted key into config.json)
    $exe = $null
    if ($m.exe_path_key) { $exe = Resolve-DottedKey $configRaw $m.exe_path_key }
    if (-not $exe -and $m.exe_path) { $exe = $m.exe_path }

    # Skip entirely if the exe doesn't exist on disk
    if (-not $exe -or -not (Test-Path $exe)) { return }

    # Set env vars declared by this manifest
    foreach ($var in $m.env_vars) {
        $val = $null
        if ($var.value_path_key) { $val = Resolve-DottedKey $configRaw $var.value_path_key }
        elseif ($var.value)      { $val = $var.value }
        if ($var.key -and $null -ne $val) {
            [System.Environment]::SetEnvironmentVariable($var.key, $val, "Process")
        }
    }

    # Inject path_entries into PATH (prepend so manifest-declared dirs take priority)
    foreach ($entry in $m.path_entries) {
        $dir = Resolve-DottedKey $configRaw $entry
        if ($dir) {
            # If the resolved value is a file rather than a directory, use its parent.
            # This lets manifests point at exe keys (e.g. tools.node.exe) without
            # needing a separate dir key in config.json.
            if ((Test-Path $dir) -and (-not (Test-Path $dir -PathType Container))) {
                $dir = Split-Path $dir -Parent
            }
            if ($dir -and (Test-Path $dir)) {
                $env:PATH = "$dir;" + $env:PATH
            }
        }
    }
}

# --- VSCode shell function (generated only if installed) ---
# VSCode needs a wrapper function rather than a plain PATH entry because it
# requires --user-data-dir to stay portable (no writes outside the jail).
$vscodeCfg = $configRaw.tools.vscode
if ($vscodeCfg -and $vscodeCfg.exe -and (Test-Path $vscodeCfg.exe)) {
    $vscodeExe     = $vscodeCfg.exe
    $vscodeDataDir = $vscodeCfg.data_dir
    $codeBlock     = [scriptblock]::Create("& `"$vscodeExe`" --user-data-dir `"$vscodeDataDir`" `$args")
    Set-Item -Path Function:code -Value $codeBlock
}

# --- moc-dem CLI alias (mocdem and moc-dem both work) ---
# IMPORTANT: $ROOT must be baked into the scriptblock at dot-source time, not
# captured as a live reference. If left as a live variable, calling `mocdem`
# from any other session (e.g. after exporting to C:\Dick) will resolve $ROOT
# from that session's scope — pointing at the wrong environment entirely.
# $ExecutionContext.InvokeCommand.NewScriptBlock expands the string at definition
# time, so the function body contains the literal path, not a variable lookup.
$_uvExe  = "$ROOT\Tools\UV\uv.exe"
$_cliDir = "$ROOT\CLI"
$_mocdemBlock = $ExecutionContext.InvokeCommand.NewScriptBlock("& `"$_uvExe`" run --project `"$_cliDir`" mocdem `$args")
Set-Item -Path Function:mocdem -Value $_mocdemBlock
Set-Alias -Name moc-dem -Value mocdem

# --- mcd: navigate to named MoC-DEM locations ---
# mocdem cd resolves the name to an absolute path (stdout only).
# We call uv directly here (not via the mocdem function) so that stdout and
# stderr stay cleanly separated — the mocdem wrapper collapses them via 2>&1.
# uv's own warnings always go to stderr and never contaminate the captured path.
# Same bake-at-dot-source pattern as mocdem above.
$_mcdBlock = $ExecutionContext.InvokeCommand.NewScriptBlock("
    `$path = & `"$_uvExe`" run --project `"$_cliDir`" mocdem cd @args
    if (`$LASTEXITCODE -ne 0) { return }
    if (-not `$path -or `$path.Trim() -eq '') { return }
    Set-Location `$path
")
Set-Item -Path Function:mcd -Value $_mcdBlock

# --- Temp cleanup from last session ---
if (Test-Path "$ROOT\Temp\*") {
    Remove-Item "$ROOT\Temp\*" -Recurse -Force -ErrorAction SilentlyContinue
}

Clear-Host

# --- Banner (loaded from banner.txt — corruption-proof) ---
if (Test-Path "$ROOT\banner.txt") {
    $bannerLines = [System.IO.File]::ReadAllLines("$ROOT\banner.txt", [System.Text.Encoding]::UTF8)
    $bannerLines[0..2] | ForEach-Object { Write-Host $_ -ForegroundColor DarkRed }
    $bannerLines[3..4] | ForEach-Object { Write-Host $_ -ForegroundColor Red }
    if ($bannerLines.Count -gt 5) {
        $bannerLines[5..($bannerLines.Count - 1)] | ForEach-Object { Write-Host $_ -ForegroundColor DarkRed }
    }
} else {
    Write-Host "  MoC-DEM  --  Mvrder of Crows Development Environment Manager" -ForegroundColor Red
}

Write-Host ""
Write-Host "  Mvrder of Crows Development Environment Manager" -ForegroundColor Gray
Write-Host "  Root: $ROOT" -ForegroundColor DarkGray
Write-Host ""

# --- Core tool version summary (UV, Python, Git always; VSCode if present) ---
$coreSummary = @()

$uvVer  = (& "$ROOT\Tools\UV\uv.exe" --version 2>$null) -replace "^uv ", "uv "
$pyVer  = (& "$ROOT\Tools\UV\uv.exe" run --project "$ROOT\CLI" python --version 2>$null) -replace "^Python ", "Python "
$gitVer = (& "$ROOT\Tools\Git\cmd\git.exe" --version 2>$null) -replace "^git version ", "Git "

if ($uvVer)  { $coreSummary += $uvVer }
if ($pyVer)  { $coreSummary += $pyVer }
if ($gitVer) { $coreSummary += $gitVer }

$vscodeCfg2 = $configRaw.tools.vscode
if ($vscodeCfg2 -and $vscodeCfg2.exe -and (Test-Path $vscodeCfg2.exe)) {
    $vsVer = (& $vscodeCfg2.exe --version 2>$null | Select-Object -First 1)
    if ($vsVer) { $coreSummary += "VSCode $vsVer" }
}

Write-Host "  $($coreSummary -join '  |  ')" -ForegroundColor DarkGray

# --- LLM model line (only if a model is configured AND the exe is present) ---
$llmCfg = $configRaw.tools.llm
if ($llmCfg -and $llmCfg.chosen_model -and $llmCfg.framework) {
    $framework  = $llmCfg.framework
    $model      = $llmCfg.chosen_model
    $backendCfg = $llmCfg.$framework
    $llmExe     = if ($backendCfg -and $backendCfg.exe) { $backendCfg.exe } else { "" }
    if ($llmExe -and (Test-Path $llmExe)) {
        Write-Host "  LLM: $framework / $model" -ForegroundColor DarkGray
    }
}

# --- Claude config sync ---
$templateFile     = "$ROOT\Setup\claude_config_template.json"
$claudeConfigDir  = "$env:APPDATA\Claude"
$claudeConfigFile = "$claudeConfigDir\claude_desktop_config.json"

if (Test-Path $templateFile) {
    $templateTime = (Get-Item $templateFile).LastWriteTime
    $needsUpdate  = (-not (Test-Path $claudeConfigFile)) -or
                    ($templateTime -gt (Get-Item $claudeConfigFile).LastWriteTime)

    if ($needsUpdate) {
        if (-not (Test-Path $claudeConfigDir)) { New-Item -ItemType Directory $claudeConfigDir | Out-Null }
        $template = Get-Content $templateFile -Raw | ConvertFrom-Json

        if (Test-Path $claudeConfigFile) {
            $existing = Get-Content $claudeConfigFile -Raw | ConvertFrom-Json
            foreach ($srv in $template.mcpServers.PSObject.Properties) {
                $existing.mcpServers | Add-Member -NotePropertyName $srv.Name -NotePropertyValue $srv.Value -Force
            }
            if ($template.systemPrompt) {
                $existing | Add-Member -NotePropertyName "systemPrompt" -NotePropertyValue $template.systemPrompt -Force
            }
            $existing | ConvertTo-Json -Depth 10 | Set-Content $claudeConfigFile -Encoding UTF8
        } else {
            Copy-Item $templateFile $claudeConfigFile
        }
        Write-Host "  [claude] Config updated -- restart Claude Desktop to apply." -ForegroundColor DarkYellow
    }
}

# --- Run preflight check ---
Write-Host "  Running preflight check..." -ForegroundColor DarkYellow
mocdem check

Write-Host ""
Write-Host "  Type mocdem --help to see all commands." -ForegroundColor DarkGray
Write-Host ""

# --- Filesystem watcher health check ---
$watcherRunning = Get-WmiObject Win32_Process -Filter "CommandLine LIKE '%mocdem.watcher%'" -ErrorAction SilentlyContinue
if (-not $watcherRunning) {
    Write-Host "  [watcher] Not running -- starting now..." -ForegroundColor DarkYellow
    Start-Process -FilePath "$ROOT\watcher_start.bat" -WindowStyle Hidden
    Write-Host "  [watcher] Started. TREE.md will auto-update every 10s." -ForegroundColor DarkGray
} else {
    Write-Host "  [watcher] Running (PID $($watcherRunning.ProcessId))." -ForegroundColor DarkGray
}
Write-Host ""

# This script writes startdev.ps1 using UTF-8 without BOM
# so Unicode box-drawing characters render correctly.
# Run: powershell -ExecutionPolicy Bypass -File C:\Dev\MoC-DEM\Setup\write_startdev.ps1

$ROOT_PLACEHOLDER = "C:\MoC-DEM"
$outPath = Split-Path -Parent $MyInvocation.MyCommand.Path | Split-Path -Parent
$outPath = "$outPath\startdev.ps1"

$content = @'
# MoC-DEM Session Launcher
# Run this script to initialize your development environment for the session.

# Auto-detect root from script location so this works regardless of where MoC-DEM lives
$ROOT = Split-Path -Parent $MyInvocation.MyCommand.Path

# --- CRITICAL: set MOC_DEM_ROOT first so CLI can find config.json ---
$env:MOC_DEM_ROOT = $ROOT

# --- Python / UV ---
$env:UV_PYTHON             = ""
$env:UV_DATA_DIR           = "$ROOT\Tools\UV\data"
$env:UV_CACHE_DIR          = "$ROOT\Tools\UV\cache"
$env:UV_PYTHON_INSTALL_DIR = "$ROOT\Tools\Python\managed"

# --- Node.js ---
$env:NPM_CONFIG_PREFIX = "$ROOT\Tools\Node\npm_global"
$env:NPM_CONFIG_CACHE  = "$ROOT\Tools\Node\npm_cache"
$env:NODE_PATH         = "$ROOT\Tools\Node\npm_global\node_modules"

# --- General ---
$env:TMP  = "$ROOT\Temp"
$env:TEMP = "$ROOT\Temp"

# --- PATH ---
$env:PATH = "$ROOT\Tools\UV;"  +
            "$ROOT\Tools\Python;" +
            "$ROOT\Tools\Git\cmd;" +
            "$ROOT\Tools\Git\bin;" +
            "$ROOT\Tools\Node;" +
            "$ROOT\Tools\Node\npm_global\bin;" +
            $env:PATH

# --- VSCode function ---
function code {
    & "$ROOT\Tools\VSCode\bin\code.cmd" --user-data-dir "$ROOT\Tools\VSCode\data" $args
}

# --- moc-dem CLI alias ---
function moc-dem {
    & "$ROOT\Tools\UV\uv.exe" run --project "$ROOT\CLI" mocdem $args
}

# --- Temp cleanup from last session ---
if (Test-Path "$ROOT\Temp\*") {
    Remove-Item "$ROOT\Temp\*" -Recurse -Force -ErrorAction SilentlyContinue
}

Clear-Host
Write-Host ""
Write-Host "  ███╗   ███╗ ██████╗  ██████╗       ██████╗ ███████╗███╗   ███╗" -ForegroundColor DarkRed
Write-Host "  ████╗ ████║██╔═══██╗██╔════╝ ──── ██╔══██╗██╔════╝████╗ ████║" -ForegroundColor DarkRed
Write-Host "  ██╔████╔██║██║   ██║██║           ██║  ██║█████╗  ██╔████╔██║" -ForegroundColor Red
Write-Host "  ██║╚██╔╝██║██║   ██║██║           ██║  ██║██╔══╝  ██║╚██╔╝██║" -ForegroundColor Red
Write-Host "  ██║ ╚═╝ ██║╚██████╔╝╚██████╗      ██████╔╝███████╗██║ ╚═╝ ██║" -ForegroundColor DarkRed
Write-Host "  ╚═╝     ╚═╝ ╚═════╝  ╚═════╝      ╚═════╝ ╚══════╝╚═╝     ╚═╝" -ForegroundColor DarkRed
Write-Host ""
Write-Host "  Mvrder of Crows Development Environment Manager" -ForegroundColor Gray
Write-Host "  Root: $ROOT" -ForegroundColor DarkGray
Write-Host ""

# --- Tool version summary ---
$uvVer = if (Test-Path "$ROOT\Tools\UV\uv.exe") {
    (& "$ROOT\Tools\UV\uv.exe" --version 2>$null) -replace "uv ", ""
} else { "not found" }

$nodeVer = if (Test-Path "$ROOT\Tools\Node\node.exe") {
    (& "$ROOT\Tools\Node\node.exe" --version 2>$null)
} else { "not found" }

$gitVer = if (Test-Path "$ROOT\Tools\Git\cmd\git.exe") {
    (& "$ROOT\Tools\Git\cmd\git.exe" --version 2>$null) -replace "git version ", ""
} else { "not found" }

Write-Host "  uv $uvVer  |  node $nodeVer  |  git $gitVer" -ForegroundColor DarkGray
Write-Host ""

# --- Run preflight check ---
Write-Host "  Running preflight check..." -ForegroundColor DarkYellow
moc-dem check

Write-Host ""
Write-Host "  Type moc-dem --help to see all commands." -ForegroundColor DarkGray
Write-Host ""
'@

# Write without BOM using .NET directly
[System.IO.File]::WriteAllText($outPath, $content, [System.Text.UTF8Encoding]::new($false))
Write-Host "startdev.ps1 written to $outPath (UTF-8, no BOM)" -ForegroundColor Green

# MoC-DEM Scaffold Exporter
# Creates a clean, portable zip of the MoC-DEM scaffold.
# Includes: all tools, CLI, DevMCP, Setup, config, startdev, banner.
# Excludes: all projects except DevMCP, all .venv folders, Temp, Logs, secrets.
#
# Usage:
#   .\Setup\export_scaffold.ps1
#   .\Setup\export_scaffold.ps1 -OutDir "D:\Backups"

param (
    [string]$Root   = "C:\MoC-DEM",
    [string]$OutDir = "C:\MoC-DEM\Archives"
)

$ErrorActionPreference = "Continue"

function OK($t)   { Write-Host "  [OK]   $t" -ForegroundColor Green }
function WARN($t) { Write-Host "  [WARN] $t" -ForegroundColor Yellow }
function STEP($t) { Write-Host "  [...] $t"  -ForegroundColor White }
function INFO($t) { Write-Host "  [INFO] $t" -ForegroundColor DarkGray }

$timestamp  = Get-Date -Format "yyyy-MM-dd_HH-mm"
$zipName    = "MoC-DEM-scaffold-$timestamp.zip"
$zipPath    = "$OutDir\$zipName"
$stagingDir = "$Root\Temp\scaffold_export"

Write-Host ""
Write-Host "  MoC-DEM Scaffold Exporter" -ForegroundColor Cyan
Write-Host "  Root    : $Root" -ForegroundColor DarkGray
Write-Host "  Output  : $zipPath" -ForegroundColor DarkGray
Write-Host ""

# --- Clean staging dir ---
if (Test-Path $stagingDir) { Remove-Item $stagingDir -Recurse -Force }
New-Item -ItemType Directory $stagingDir | Out-Null

# --- What to include ---
# NOTE: Docs\development\ and Docs\TEST_LOG.md are intentionally excluded --
# they are internal dev/roadmap files, not part of the user environment.
$includes = @(
    "config.json",
    "startdev.ps1",
    "MoC-DEM.bat",
    "banner.txt",
    "README.md",
    "PROGRESS.md",
    "SESSION_BRIEF.md",
    "CLI",
    "Setup",
    "Tools",
    "Archives",
    "Projects\DevMCP",
    "Projects\_template",
    "Docs\MoCOS-vision.md"
)

# --- What to exclude (relative path fragments) ---
$excludePatterns = @(
    "\.venv",
    "\\Temp\\",
    "\\Logs\\",
    "\\secrets\\",
    "__pycache__",
    "\.pyc$",
    "\\node_modules\\"
)

STEP "Staging files..."

foreach ($item in $includes) {
    $src  = "$Root\$item"
    $dest = "$stagingDir\$item"

    if (-not (Test-Path $src)) {
        WARN "Not found, skipping: $item"
        continue
    }

    $destParent = Split-Path $dest -Parent
    if (-not (Test-Path $destParent)) {
        New-Item -ItemType Directory -Path $destParent -Force | Out-Null
    }

    if (Test-Path $src -PathType Container) {
        # Copy directory, filtering exclusions
        Get-ChildItem $src -Recurse | ForEach-Object {
            $relativePath = $_.FullName.Substring($src.Length)
            $skip = $false
            foreach ($pattern in $excludePatterns) {
                if ($_.FullName -match $pattern) { $skip = $true; break }
            }
            if ($skip) { return }

            $destPath = "$dest$relativePath"
            if ($_.PSIsContainer) {
                if (-not (Test-Path $destPath)) {
                    New-Item -ItemType Directory -Path $destPath -Force | Out-Null
                }
            } else {
                $destFileParent = Split-Path $destPath -Parent
                if (-not (Test-Path $destFileParent)) {
                    New-Item -ItemType Directory -Path $destFileParent -Force | Out-Null
                }
                Copy-Item $_.FullName $destPath -Force
            }
        }
        OK "Staged: $item"
    } else {
        Copy-Item $src $dest -Force
        OK "Staged: $item"
    }
}

# --- Ensure Projects folder exists in staging ---
$projectsDir = "$stagingDir\Projects"
if (-not (Test-Path $projectsDir)) {
    New-Item -ItemType Directory $projectsDir | Out-Null
}

# --- Create empty placeholder dirs that install.ps1 expects ---
@(
    "$stagingDir\Temp",
    "$stagingDir\Logs\sessions",
    "$stagingDir\secrets"
) | ForEach-Object {
    if (-not (Test-Path $_)) { New-Item -ItemType Directory $_ | Out-Null }
}

# --- Write .gitignore to secrets ---
Set-Content "$stagingDir\secrets\.gitignore" "*`n!.gitignore`n"

# --- Zip it ---
if (-not (Test-Path $OutDir)) { New-Item -ItemType Directory $OutDir | Out-Null }

STEP "Creating zip: $zipName ..."
Compress-Archive -Path "$stagingDir\*" -DestinationPath $zipPath -Force

# --- Cleanup staging ---
Remove-Item $stagingDir -Recurse -Force

$sizeMB = [math]::Round((Get-Item $zipPath).Length / 1MB, 1)
OK "Done! Scaffold zip created: $zipPath ($sizeMB MB)"

Write-Host ""
Write-Host "  To deploy on a new machine:" -ForegroundColor Yellow
Write-Host "    1. Extract zip to C:\MoC-DEM (or any folder)" -ForegroundColor White
Write-Host "    2. Run: .\Setup\install.ps1" -ForegroundColor Cyan
Write-Host "    3. Double-click MoC-DEM.bat  -- OR -- . .\startdev.ps1" -ForegroundColor Cyan
Write-Host ""

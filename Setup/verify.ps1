# MoC-DEM Standalone Verifier
# Run this independently to check environment health without starting a session.
# Usage: .\Setup\verify.ps1

param (
    [string]$Root = "C:\MoC-DEM"
)

$pass = "[PASS]"
$warn = "[WARN]"
$fail = "[FAIL]"
$ok   = $true

function Check($label, $condition, $detail, $level = "fail") {
    if ($condition) {
        Write-Host "  $pass $label" -ForegroundColor Green
        if ($detail) { Write-Host "       $detail" -ForegroundColor DarkGray }
    } else {
        $col = if ($level -eq "warn") { "Yellow" } else { "Red" }
        $tag = if ($level -eq "warn") { $warn } else { $fail }
        Write-Host "  $tag $label" -ForegroundColor $col
        if ($detail) { Write-Host "       $detail" -ForegroundColor $col }
        if ($level -eq "fail") { $script:ok = $false }
    }
}

Write-Host ""
Write-Host "  MoC-DEM Environment Verifier" -ForegroundColor Cyan
Write-Host "  Root: $Root"
Write-Host "  Time: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
Write-Host ""

# ---------------------------------------------------------------------------
Write-Host "  Core Tools" -ForegroundColor DarkCyan
# ---------------------------------------------------------------------------

Check "Python"  (Test-Path "$Root\Tools\Python\python.exe")    "$Root\Tools\Python\python.exe"
Check "UV"      (Test-Path "$Root\Tools\UV\uv.exe")            "$Root\Tools\UV\uv.exe"
Check "Git"     (Test-Path "$Root\Tools\Git\cmd\git.exe")      "$Root\Tools\Git\cmd\git.exe"
Check "VSCode"  (Test-Path "$Root\Tools\VSCode\bin\code.cmd")  "$Root\Tools\VSCode\bin\code.cmd"  "warn"

# ---------------------------------------------------------------------------
Write-Host ""
Write-Host "  Directory Structure" -ForegroundColor DarkCyan
# ---------------------------------------------------------------------------

Check "Projects/"   (Test-Path "$Root\Projects")   ""
Check "Archives/"   (Test-Path "$Root\Archives")   ""
Check "secrets/"    (Test-Path "$Root\secrets")    ""
Check "Logs/"       (Test-Path "$Root\Logs")       ""
Check "Temp/"       (Test-Path "$Root\Temp")       ""
Check "CLI/"        (Test-Path "$Root\CLI")        ""
Check "config.json" (Test-Path "$Root\config.json") ""
Check "Logbook.md"  (Test-Path "$Root\Logbook.md")  "" "warn"
Check "PROGRESS.md" (Test-Path "$Root\PROGRESS.md") "" "warn"

# ---------------------------------------------------------------------------
Write-Host ""
Write-Host "  Security" -ForegroundColor DarkCyan
# ---------------------------------------------------------------------------

$gi   = "$Root\secrets\.gitignore"
$giOk = (Test-Path $gi) -and ((Get-Content $gi -Raw) -match "\*")
Check "secrets/.gitignore" $giOk "Must exist and contain wildcard *"

# ---------------------------------------------------------------------------
Write-Host ""
Write-Host "  CLI" -ForegroundColor DarkCyan
# ---------------------------------------------------------------------------

Check "CLI/pyproject.toml" (Test-Path "$Root\CLI\pyproject.toml") ""
Check "CLI/.venv"          (Test-Path "$Root\CLI\.venv")          "Run: uv sync in CLI/ if missing" "warn"

$modules = @("cli","config","observer","learner","check","init","scan",
             "sync","archive","env","log","kill","elevated","jail","teach","recap")
foreach ($m in $modules) {
    Check "mocdem\$m.py" (Test-Path "$Root\CLI\src\mocdem\$m.py") ""
}

# ---------------------------------------------------------------------------
Write-Host ""
if ($ok) {
    Write-Host "  All critical checks passed." -ForegroundColor Green
} else {
    Write-Host "  Critical checks failed. Run Setup\install.ps1 to repair." -ForegroundColor Red
}
Write-Host ""

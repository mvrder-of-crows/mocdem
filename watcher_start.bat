@echo off
:: watcher_start.bat
:: Launches the MoC-DEM filesystem watcher as a detached background process.
:: Called by Task Scheduler on login. Safe to run manually too.
::
:: The watcher polls C:\MoC-DEM every 10 seconds and patches TREE.md
:: automatically for any file/directory changes.

setlocal

set MOC_DEM_ROOT=C:\MoC-DEM
set UV_EXE=C:\MoC-DEM\Tools\UV\uv.exe
set CLI_DIR=C:\MoC-DEM\CLI
set LOG_FILE=C:\MoC-DEM\Logs\watcher.log

:: Run via uv inside the CLI project so it uses the correct venv + deps.
:: Start minimised and detached so it doesn't leave a console window open.
start "MoC-DEM Watcher" /min "%UV_EXE%" run --project "%CLI_DIR%" python -m mocdem.watcher >> "%LOG_FILE%" 2>&1

echo MoC-DEM watcher started. Log: %LOG_FILE%
endlocal

@echo off
:: MoC-DEM Session Launcher
:: Double-click this file to open a PowerShell dev session with MoC-DEM loaded.
:: Works from any install path — never hardcodes C:\MoC-DEM.

set "ROOT=%~dp0"
if "%ROOT:~-1%"=="\" set "ROOT=%ROOT:~0,-1%"
set "MOCDEM_ROOT=%ROOT%"

powershell.exe -NoExit -ExecutionPolicy Bypass -Command "Set-Location $env:MOCDEM_ROOT; . \"$env:MOCDEM_ROOT\startdev.ps1\""

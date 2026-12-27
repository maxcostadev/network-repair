@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0src\setup.ps1" -Action Uninstall
pause

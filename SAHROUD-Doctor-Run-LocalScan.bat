@echo off
setlocal
cd /d "%~dp0"
if not exist "doctor\SAHROUD-Doctor-LocalScan.ps1" (
  echo Script file not found. Make sure the repository folder is complete.
  pause
  exit /b 1
)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0doctor\SAHROUD-Doctor-LocalScan.ps1"
if errorlevel 1 (
  echo The scan exited with an error. Review the PowerShell message above.
  pause
)
endlocal

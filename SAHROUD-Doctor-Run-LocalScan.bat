@echo off
setlocal
set "SCRIPT=%~dp0SAHROUD-Doctor-LocalScan.ps1"

rem Support both separate downloads in one folder and the repository folder layout.
if not exist "%SCRIPT%" set "SCRIPT=%~dp0doctor\SAHROUD-Doctor-LocalScan.ps1"

if not exist "%SCRIPT%" (
  echo PowerShell scan script was not found.
  echo Download SAHROUD-Doctor-LocalScan.ps1 and keep it in the same folder as this BAT file,
  echo or keep the repository folder layout with the script inside the doctor subfolder.
  pause
  exit /b 1
)

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%SCRIPT%"
if errorlevel 1 (
  echo The scan exited with an error. Review the PowerShell message above.
  pause
)
endlocal

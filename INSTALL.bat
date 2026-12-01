@echo off
cd /d "%~dp0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0install-logged.ps1"
set "rc=%ERRORLEVEL%"
echo Installer exit code: %rc%
pause
exit /b %rc%

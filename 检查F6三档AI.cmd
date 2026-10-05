@echo off
setlocal
cd /d "%~dp0"
if not exist ".local\F6" mkdir ".local\F6"
powershell -NoProfile -ExecutionPolicy Bypass -File tools\checks\run_headless_check.ps1 -Script res://tools/headless/run_f6_tests.gd -EvidencePath res://.local/F6/manual_tests.md -LogPath "%CD%\.local\F6\manual_engine.log"
set "SGS_F6_EXIT=%errorlevel%"
echo.
echo F6 checks finished. Evidence: .local/F6/manual_tests.md
echo Exit code: %SGS_F6_EXIT%
if /i not "%~1"=="--no-pause" pause
exit /b %SGS_F6_EXIT%

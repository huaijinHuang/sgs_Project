@echo off
chcp 65001 >nul
setlocal
cd /d "%~dp0"
if not exist ".local\F5" mkdir ".local\F5"
powershell -NoProfile -ExecutionPolicy Bypass -File "tools\checks\run_headless_check.ps1" -Script res://tools/headless/run_f5_tests.gd -EvidencePath res://.local/F5/manual_tests.md -LogPath "%CD%\.local\F5\manual_tests.log"
set "f5ExitCode=%ERRORLEVEL%"
echo.
echo F5 检查完成，退出码：%f5ExitCode%
if /i not "%~1"=="--no-pause" pause
exit /b %f5ExitCode%

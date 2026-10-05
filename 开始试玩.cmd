@echo off
setlocal
chcp 65001 >nul
cd /d "%~dp0"
set "SGS_RESOLVED_GODOT="
for /f "usebackq delims=" %%G in (`powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\resolve_godot.ps1" -Gui`) do set "SGS_RESOLVED_GODOT=%%G"
if not defined SGS_RESOLVED_GODOT exit /b 2
start "" "%SGS_RESOLVED_GODOT%" --path "%~dp0."
exit /b %errorlevel%

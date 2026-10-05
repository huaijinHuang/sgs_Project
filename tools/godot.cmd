@echo off
setlocal
chcp 65001 >nul
set "SGS_RESOLVED_GODOT="
for /f "usebackq delims=" %%G in (`powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0resolve_godot.ps1"`) do set "SGS_RESOLVED_GODOT=%%G"
if not defined SGS_RESOLVED_GODOT exit /b 2
for %%D in ("%~dp0..") do set "SGS_PROJECT_ROOT=%%~fD"
"%SGS_RESOLVED_GODOT%" --path "%SGS_PROJECT_ROOT%" %*
exit /b %errorlevel%

@echo off
setlocal
set "SGS_GODOT_EXE=%~dp0..\.tools\godot\Godot_v4.7.2-stable_win64_console.exe"
if not exist "%SGS_GODOT_EXE%" (
    echo Godot 4.7.2 was not found in the project portable directory.
    echo See the environment guide in the project delivery documents.
    exit /b 2
)
"%SGS_GODOT_EXE%" %*
exit /b %errorlevel%

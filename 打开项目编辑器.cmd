@echo off
setlocal
chcp 65001 >nul
call "%~dp0tools\godot.cmd" --editor --path "%~dp0."
set "SGS_EDITOR_EXIT_CODE=%errorlevel%"
if not "%SGS_EDITOR_EXIT_CODE%"=="0" (
    echo 编辑器启动或运行失败，请查看上面的报错信息。
    if /i not "%~1"=="--no-pause" pause
)
exit /b %SGS_EDITOR_EXIT_CODE%

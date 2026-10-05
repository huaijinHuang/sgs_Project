@echo off
setlocal
chcp 65001 >nul
pushd "%~dp0."
if errorlevel 1 exit /b 2
set "SGS_RESULT_DIR=%CD%\.local\environment-check"
if not exist "%SGS_RESULT_DIR%" mkdir "%SGS_RESULT_DIR%"
if not exist "%SGS_RESULT_DIR%" goto failed
echo 正在检查 Godot 版本...
call "%CD%\tools\godot.cmd" --version
if not "%ERRORLEVEL%"=="0" goto failed
echo.
echo 正在检查基础牌表...
powershell -NoProfile -ExecutionPolicy Bypass -File "%CD%\tools\checks\run_headless_check.ps1" -Script res://tools/headless/run_deck_check.gd -EvidencePath "%SGS_RESULT_DIR%\deck-check.md" -LogPath "%SGS_RESULT_DIR%\deck-engine.log"
if not "%ERRORLEVEL%"=="0" goto failed
if not exist "%SGS_RESULT_DIR%\deck-check.md" goto failed
echo.
echo 正在运行首批基础功能测试...
powershell -NoProfile -ExecutionPolicy Bypass -File "%CD%\tools\checks\run_headless_check.ps1" -Script res://tools/headless/run_f1_tests.gd -EvidencePath "%SGS_RESULT_DIR%\f1-tests.md" -LogPath "%SGS_RESULT_DIR%\f1-engine.log"
if not "%ERRORLEVEL%"=="0" goto failed
if not exist "%SGS_RESULT_DIR%\f1-tests.md" goto failed
echo.
echo 检查全部通过。结果保存在：%SGS_RESULT_DIR%
popd
if /i not "%~1"=="--no-pause" pause
exit /b 0

:failed
echo.
echo 检查失败，请查看上面的报错信息。不要将本次结果记为通过。
popd
if /i not "%~1"=="--no-pause" pause
exit /b 1

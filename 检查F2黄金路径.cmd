@echo off
setlocal
chcp 65001 >nul
pushd "%~dp0."
if errorlevel 1 exit /b 2
set "SGS_RESULT_DIR=%CD%\.tools\environment-check"
if not exist "%SGS_RESULT_DIR%" mkdir "%SGS_RESULT_DIR%"
if not exist "%SGS_RESULT_DIR%" goto failed
if not exist "%CD%\.tools\godot\Godot_v4.7.2-stable_win64_console.exe" goto failed

echo 正在运行 F2「黄金路径」测试（含 F1 全量回归）...
echo 检查脚本会同时扫描引擎 stdout 与 stderr：发现 SCRIPT ERROR / Parse Error 即判失败。
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File "%CD%\tools\checks\run_headless_check.ps1" ^
  -Script "res://tools/headless/run_f2_tests.gd" ^
  -EvidencePath "%SGS_RESULT_DIR%\f2-tests.md" ^
  -LogPath "%SGS_RESULT_DIR%\f2-engine.log"
if not "%ERRORLEVEL%"=="0" goto failed
if not exist "%SGS_RESULT_DIR%\f2-tests.md" goto failed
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

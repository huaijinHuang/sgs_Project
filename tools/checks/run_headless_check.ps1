## GDScript 无界面检查包装脚本（PowerShell）。
##
## 背景（F2 审计 H-1）：引擎的 SCRIPT ERROR 与 Parse Error 写在 stderr，
## GDScript 内部无法读取自身 stderr，因此「断言被运行期错误静默跳过」这类问题
## 不会被测试框架发现（退出码仍为 0）。本包装脚本同时扫描 stdout 与 stderr，
## 出现脚本错误即判定失败，并把完整输出落到日志文件。
##
## 用法：
##   pwsh -NoProfile -File tools/checks/run_headless_check.ps1 `
##       -Script res://tools/headless/run_f2_tests.gd `
##       -EvidencePath <证据输出路径> -LogPath <引擎输出日志>
##
## 退出码：0 = 引擎退出码 0 且未发现脚本错误；1 = 失败（含发现脚本错误）。

param(
    [Parameter(Mandatory = $true)][string]$Script,
    [string]$EvidencePath = "",
    [string]$LogPath = ""
)

$ErrorActionPreference = "Continue"
$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
$godot = Join-Path $projectRoot ".tools\godot\Godot_v4.7.2-stable_win64_console.exe"
if (-not (Test-Path $godot)) {
    Write-Host "找不到便携 Godot：$godot（见环境安装与运行指南）"
    exit 2
}

$arguments = @("--headless", "--path", $projectRoot)
if ($LogPath -ne "") {
    $arguments += @("--log-file", $LogPath)
}
$arguments += @("--script", $Script)
if ($EvidencePath -ne "") {
    $arguments += @("--", $EvidencePath)
}

$output = & $godot @arguments 2>&1
$engineExit = $LASTEXITCODE
$text = ($output | Out-String)

if ($LogPath -ne "") {
    $logDir = Split-Path -Parent $LogPath
    if ($logDir -ne "" -and -not (Test-Path $logDir)) {
        New-Item -ItemType Directory -Path $logDir -Force | Out-Null
    }
    $text | Set-Content -Path $LogPath -Encoding UTF8
}

# 引擎启动期的用户数据目录与证书库告警与规则代码无关，不计入脚本错误。
$scriptErrors = $output | Select-String -Pattern "SCRIPT ERROR|Parse Error|Compile Error"
$summary = $output | Select-String -Pattern "套件数|通过用例|运行期错误|结论"

foreach ($line in $summary) {
    Write-Host $line.ToString()
}

$plainExit = $engineExit
if ($null -eq $plainExit) { $plainExit = 0 }

if ($scriptErrors.Count -gt 0) {
    Write-Host ""
    Write-Host "发现 $($scriptErrors.Count) 条脚本错误："
    foreach ($line in $scriptErrors | Select-Object -First 20) {
        Write-Host ("  " + $line.ToString().Trim())
    }
    Write-Host ""
    Write-Host "结论：失败（存在脚本错误）。不要把本次结果记为通过。"
    exit 1
}

if ($plainExit -ne 0) {
    Write-Host ""
    Write-Host "结论：失败（引擎退出码 $plainExit）。不要把本次结果记为通过。"
    exit $plainExit
}

Write-Host ""
Write-Host "结论：通过（引擎退出码 0 且无脚本错误）。"
exit 0

param(
    [string]$SdkPath = "$env:LOCALAPPDATA/Android/Sdk",
    [string]$Avd = 'SGS_Android15',
    [switch]$Headless
)
$ErrorActionPreference = 'Stop'
$projectPath = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$emulatorPath = Join-Path $SdkPath 'emulator/emulator.exe'
if (-not (Test-Path -LiteralPath $emulatorPath)) { throw "Android emulator not found: $emulatorPath" }
$available = & $emulatorPath -list-avds
if ($available -notcontains $Avd) { throw "AVD '$Avd' not found. Create it with tools/android/prepare_emulator.ps1 first." }
$logPath = Join-Path $projectPath '.local/android/logs'
New-Item -ItemType Directory -Force -Path $logPath | Out-Null
$arguments = @('-avd', $Avd, '-port', '5556', '-no-snapshot', '-no-boot-anim', '-gpu', 'host', '-no-audio')
if ($Headless) { $arguments += '-no-window' }
$windowStyle = if ($Headless) { 'Hidden' } else { 'Normal' }
Start-Process -FilePath $emulatorPath -ArgumentList $arguments -WindowStyle $windowStyle -RedirectStandardOutput (Join-Path $logPath 'emulator_stdout.txt') -RedirectStandardError (Join-Path $logPath 'emulator_stderr.txt') -PassThru | Select-Object Id
Write-Output 'Device serial: emulator-5556. Use adb -s emulator-5556 for this test device.'

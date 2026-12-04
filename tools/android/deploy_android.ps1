param(
    [string]$SdkPath = "$env:LOCALAPPDATA/Android/Sdk",
    [string]$Serial = 'emulator-5556',
    [string]$ApkPath = '',
    [string]$PackageName = '',
    [switch]$ValidateOnly
)
$ErrorActionPreference = 'Stop'
$projectPath = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$adbPath = Join-Path $SdkPath 'platform-tools/adb.exe'
if (-not (Test-Path -LiteralPath $adbPath)) {
    $SdkPath = Join-Path $env:USERPROFILE 'AppData/Local/Android/Sdk'
    $adbPath = Join-Path $SdkPath 'platform-tools/adb.exe'
}
if ([string]::IsNullOrWhiteSpace($ApkPath)) {
    $baseline = Get-Content -Raw -Encoding UTF8 -LiteralPath (Join-Path $projectPath 'releases/android/当前基线.json') | ConvertFrom-Json
    $ApkPath = Join-Path $projectPath $baseline.apk_path
    if ((Get-FileHash -LiteralPath $ApkPath -Algorithm SHA256).Hash -ne $baseline.sha256) { throw 'Current mobile baseline APK hash mismatch.' }
    Write-Output ("Current mobile baseline: {0}" -f $baseline.baseline_id)
    if (-not $PackageName) { $PackageName = $baseline.package_name }
}
if (-not [IO.Path]::IsPathRooted($ApkPath)) { $ApkPath = Join-Path $projectPath $ApkPath }
if (-not (Test-Path -LiteralPath $ApkPath)) { throw 'APK not found. Read releases/android/移动版更新交接.md for the current archived release.' }
if ($ValidateOnly) {
    Get-Item -LiteralPath $ApkPath | Select-Object FullName, Length
    return
}
# Native Android SDK tools can reject non-ASCII paths on Windows.
# Install a hash-verified temporary copy; keep the archived release unchanged.
$installHash = (Get-FileHash -LiteralPath $ApkPath -Algorithm SHA256).Hash
$installRoot = Join-Path ([IO.Path]::GetTempPath()) 'sgs-android-install'
New-Item -ItemType Directory -Force -Path $installRoot | Out-Null
$installPath = Join-Path $installRoot ("sgs-{0}.apk" -f $installHash.Substring(0, 16).ToLowerInvariant())
Copy-Item -LiteralPath $ApkPath -Destination $installPath -Force
if ((Get-FileHash -LiteralPath $installPath -Algorithm SHA256).Hash -ne $installHash) { throw 'APK installation staging hash mismatch.' }
& $adbPath start-server
$deadline = (Get-Date).AddSeconds(60)
do {
    $connected = & $adbPath -s $Serial get-state 2>$null
    if ($connected -eq 'device') {
        $booted = & $adbPath -s $Serial shell getprop sys.boot_completed 2>$null
        if ($booted -eq '1') { break }
    }
    Start-Sleep -Seconds 1
} while ((Get-Date) -lt $deadline)
if ($connected -ne 'device' -or $booted -ne '1') { throw "Device $Serial is not ready." }
& $adbPath -s $Serial install -r $installPath
if ($LASTEXITCODE -ne 0) { throw 'APK installation failed.' }
if (-not $PackageName) {
    $aaptPath = Get-ChildItem -Path (Join-Path $SdkPath 'build-tools/*/aapt.exe') | Sort-Object FullName -Descending | Select-Object -First 1 -ExpandProperty FullName
    $badging = & $aaptPath dump badging $installPath
    $packageLine = $badging | Select-String "^package: name='([^']+)'" | Select-Object -First 1
    if ($null -eq $packageLine) { throw 'Could not resolve APK package name.' }
    $PackageName = $packageLine.Matches[0].Groups[1].Value
}
if ($Serial -like 'emulator-*') {
    & $adbPath -s $Serial shell settings put system accelerometer_rotation 0
    & $adbPath -s $Serial shell settings put system user_rotation 1
}
& $adbPath -s $Serial shell am start -W -n "$PackageName/com.godot.game.GodotAppLauncher"
if ($LASTEXITCODE -ne 0) { throw 'App launch failed.' }
Write-Output "Installed and launched on $Serial"

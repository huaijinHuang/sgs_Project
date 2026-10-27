param(
    [string]$SdkPath = "$env:LOCALAPPDATA/Android/Sdk",
    [string]$Avd = 'SGS_Android15'
)
$ErrorActionPreference = 'Stop'
if ($Avd -notmatch '^[a-zA-Z0-9_-]+$') { throw 'Use only letters, numbers, underscores and hyphens in the AVD name.' }
$projectPath = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$toolPath = Join-Path $SdkPath 'cmdline-tools/latest/bin'
if (-not (Test-Path (Join-Path $toolPath 'avdmanager.bat'))) { $toolPath = Join-Path $projectPath '.local/android/tooling/cmdline-tools/bin' }
if (-not (Test-Path (Join-Path $toolPath 'avdmanager.bat'))) { throw 'Install Android SDK Command-line Tools in Android Studio SDK Manager first.' }
$env:JAVA_HOME = 'C:\Program Files\Android\Android Studio\jbr'
$env:ANDROID_HOME = $SdkPath
$env:JDK_JAVA_OPTIONS = '--enable-native-access=ALL-UNNAMED -Djava.net.preferIPv4Stack=true'
$imageId = 'system-images;android-35;default;x86_64'
if (-not (Test-Path (Join-Path $SdkPath 'system-images/android-35/default/x86_64/system.img'))) {
    & (Join-Path $toolPath 'sdkmanager.bat') "--sdk_root=$SdkPath" --install $imageId
    if ($LASTEXITCODE -ne 0) { throw 'Android system image installation failed.' }
}
$available = & (Join-Path $SdkPath 'emulator/emulator.exe') -list-avds
if ($available -notcontains $Avd) {
    'no' | & (Join-Path $toolPath 'avdmanager.bat') create avd --name $Avd --package $imageId --device pixel_5
    if ($LASTEXITCODE -ne 0) { throw 'AVD creation failed.' }
}
Write-Output "AVD ready: $Avd"

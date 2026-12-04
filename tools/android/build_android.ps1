param(
    [string]$OutputPath = 'builds/android/legacy-prototype/sgs-android-prototype.apk',
    [switch]$LegacyPrototype
)
$ErrorActionPreference = 'Stop'
$projectPath = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
if (-not $LegacyPrototype) {
    if ($PSBoundParameters.ContainsKey('OutputPath')) {
        & (Join-Path $PSScriptRoot 'build_mobile.ps1') -OutputPath $OutputPath
    } else {
        & (Join-Path $PSScriptRoot 'build_mobile.ps1')
    }
    return
}
$enginePath = & (Join-Path $projectPath 'tools/resolve_godot.ps1')
if (-not [IO.Path]::IsPathRooted($OutputPath)) {
    $OutputPath = Join-Path $projectPath $OutputPath
}
$OutputPath = [IO.Path]::GetFullPath($OutputPath)
$archiveRoot = [IO.Path]::GetFullPath((Join-Path $projectPath 'releases/android')) + [IO.Path]::DirectorySeparatorChar
if ($OutputPath.StartsWith($archiveRoot, [StringComparison]::OrdinalIgnoreCase)) { throw 'Historical builds cannot overwrite archived mobile releases.' }
Write-Warning 'Building the historical Codex prototype. This is not the current mobile release.'
New-Item -ItemType Directory -Force -Path (Split-Path $OutputPath) | Out-Null
$logPath = Join-Path $projectPath '.local/android/logs'
New-Item -ItemType Directory -Force -Path $logPath | Out-Null
$previousJavaOptions = $env:JDK_JAVA_OPTIONS
try {
    $env:JDK_JAVA_OPTIONS = '--enable-native-access=ALL-UNNAMED'
    & $enginePath --headless --path $projectPath --log-file (Join-Path $logPath 'export.log') --export-debug 'Android Legacy Prototype' $OutputPath
    if ($LASTEXITCODE -ne 0) { throw "Android export failed ($LASTEXITCODE). See .local/android/logs/export.log" }
} finally {
    $env:JDK_JAVA_OPTIONS = $previousJavaOptions
}
if (-not (Test-Path -LiteralPath $OutputPath)) { throw 'Godot did not produce an APK.' }
Get-Item -LiteralPath $OutputPath | Select-Object FullName, Length, LastWriteTime
Get-FileHash -LiteralPath $OutputPath -Algorithm SHA256

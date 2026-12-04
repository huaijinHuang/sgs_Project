param(
    [string]$ReleaseManifest = 'releases/android/发布/v1.7_20261129/版本信息.json',
    [string]$OutputPath = 'builds/android/yunyuansha-android-v1.7.apk'
)
$ErrorActionPreference = 'Stop'
$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$stage = & (Join-Path $PSScriptRoot 'prepare_mobile.ps1') -ReleaseManifest $ReleaseManifest
$engine = & (Join-Path $projectRoot 'tools/resolve_godot.ps1')
if (-not [IO.Path]::IsPathRooted($OutputPath)) { $OutputPath = Join-Path $projectRoot $OutputPath }
$OutputPath = [IO.Path]::GetFullPath($OutputPath)
$archiveRoot = [IO.Path]::GetFullPath((Join-Path $projectRoot 'releases/android')) + [IO.Path]::DirectorySeparatorChar
if ($OutputPath.StartsWith($archiveRoot, [StringComparison]::OrdinalIgnoreCase)) { throw 'Rebuilds must not overwrite archived mobile releases.' }
$logRoot = Join-Path (Split-Path $stage) ((Split-Path $stage -Leaf) + '-logs')
New-Item -ItemType Directory -Force -Path $logRoot, (Split-Path $OutputPath) | Out-Null
$oldOptions = $env:JDK_JAVA_OPTIONS
try {
    $env:JDK_JAVA_OPTIONS = '--enable-native-access=ALL-UNNAMED'
    & $engine --headless --path $stage --log-file (Join-Path $logRoot 'import.log') --editor --import --quit
    if ($LASTEXITCODE -ne 0) { throw 'Mobile source import failed.' }
    # Android SDK ZIP tools on Windows require an ASCII output path.
    $stagedApk = Join-Path (Split-Path $stage) ((Split-Path $stage -Leaf) + '.apk')
    & $engine --headless --path $stage --log-file (Join-Path $logRoot 'export.log') --export-debug 'Android Mobile' $stagedApk
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $stagedApk)) { throw "Mobile export failed. See $logRoot" }
    Copy-Item -LiteralPath $stagedApk -Destination $OutputPath -Force
} finally { $env:JDK_JAVA_OPTIONS = $oldOptions }
Get-Item -LiteralPath $OutputPath | Select-Object FullName, Length
Get-FileHash -LiteralPath $OutputPath -Algorithm SHA256
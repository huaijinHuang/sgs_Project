param([string]$ReleaseManifest = 'releases/android/发布/v1.7_20261129/版本信息.json')
$ErrorActionPreference = 'Stop'
$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
if (-not [IO.Path]::IsPathRooted($ReleaseManifest)) { $ReleaseManifest = Join-Path $projectRoot $ReleaseManifest }
$release = Get-Content -LiteralPath $ReleaseManifest -Raw -Encoding UTF8 | ConvertFrom-Json
$archive = Join-Path (Split-Path $ReleaseManifest) $release.source_archive
if ((Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash -ne $release.source_sha256) { throw 'Mobile source archive hash mismatch.' }
# Fresh staging avoids stale files and keeps both the PC source and archived v4 untouched.
$stage = Join-Path $projectRoot ('.local/android/prepared/mobile-' + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force -Path $stage | Out-Null
Add-Type -AssemblyName System.IO.Compression.FileSystem
[IO.Compression.ZipFile]::ExtractToDirectory($archive, $stage)
if (-not (Test-Path -LiteralPath (Join-Path $stage 'project.godot'))) { throw 'Archive does not contain a Godot project.' }
Write-Output $stage
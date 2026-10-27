param(
    [ValidateSet('Phone', 'WidePhone', 'Tablet')]
    [string]$Device = 'WidePhone',
    [switch]$LegacyPrototype
)
$ErrorActionPreference = 'Stop'
$projectPath = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
if (-not $LegacyPrototype) {
    $stage = & (Join-Path $PSScriptRoot 'prepare_mobile.ps1')
    $enginePath = & (Join-Path $projectPath 'tools/resolve_godot.ps1') -Gui
    $dimensions = @{ Phone = '1280x720'; WidePhone = '1200x540'; Tablet = '1200x900' }[$Device]
    & $enginePath --path $stage -- --mobile-preview "--preview-size=$dimensions"
    return
}
Write-Warning 'Previewing the historical Codex prototype, not the current mobile baseline.'
$enginePath = & (Join-Path $projectPath 'tools/resolve_godot.ps1') -Gui
$dimensions = @{ Phone = '1280x720'; WidePhone = '1200x540'; Tablet = '1200x900' }[$Device]
& $enginePath --path $projectPath -- --mobile-preview "--preview-size=$dimensions"

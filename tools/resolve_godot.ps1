## Print the real Godot executable, never a PATH wrapper pointing at another checkout.
param([switch]$Gui)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
$projectRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$engineName = if ($Gui) { 'Godot_v4.7.2-stable_win64.exe' } else { 'Godot_v4.7.2-stable_win64_console.exe' }

try {
    if ($env:SGS_GODOT_EXE) {
        $candidate = $env:SGS_GODOT_EXE
        if (-not [System.IO.Path]::IsPathRooted($candidate)) {
            $candidate = Join-Path $projectRoot $candidate
        }
        if (-not (Test-Path -LiteralPath $candidate -PathType Leaf) -or
            [System.IO.Path]::GetExtension($candidate) -ne '.exe') {
            throw "SGS_GODOT_EXE must point to an existing Godot .exe: $candidate"
        }
        Write-Output (Resolve-Path -LiteralPath $candidate).Path
        exit 0
    }

    $candidates = @((Join-Path $projectRoot ".tools\godot\$engineName"))
    $gitEntry = Join-Path $projectRoot '.git'
    if (Test-Path -LiteralPath $gitEntry -PathType Leaf) {
        $gitPointer = (Get-Content -LiteralPath $gitEntry -Raw -Encoding UTF8).Trim()
        if ($gitPointer -match '^gitdir:\s*(.+)$') {
            $gitDir = $Matches[1]
            if (-not [System.IO.Path]::IsPathRooted($gitDir)) {
                $gitDir = Join-Path $projectRoot $gitDir
            }
            $commonPointer = Join-Path $gitDir 'commondir'
            if (Test-Path -LiteralPath $commonPointer -PathType Leaf) {
                $commonDir = (Get-Content -LiteralPath $commonPointer -Raw -Encoding UTF8).Trim()
                if (-not [System.IO.Path]::IsPathRooted($commonDir)) {
                    $commonDir = Join-Path $gitDir $commonDir
                }
                $commonDir = (Resolve-Path -LiteralPath $commonDir).Path
                $mainRoot = Split-Path -Parent $commonDir
                $candidates += Join-Path $mainRoot ".tools\godot\$engineName"
            }
        }
    }
    foreach ($candidate in $candidates | Select-Object -Unique) {
        if (Test-Path -LiteralPath $candidate -PathType Leaf) {
            Write-Output (Resolve-Path -LiteralPath $candidate).Path
            exit 0
        }
    }
    throw ('Godot 4.7.2 was not found. Install it in .tools\godot in this checkout or the main checkout, ' +
        'or set SGS_GODOT_EXE to the real executable. Searched: ' + ($candidates -join '; '))
} catch {
    [Console]::Error.WriteLine($_.Exception.Message)
    exit 2
}

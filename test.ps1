param([string]$GodotPath)
$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath $PSScriptRoot
if (-not $GodotPath) {
    $found = Get-Command godot,godot4 -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($found) { $GodotPath = $found.Source }
    else { $GodotPath = Join-Path $env:USERPROFILE 'Downloads\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64_console.exe' }
}
& $GodotPath --headless --path $PSScriptRoot --editor --import --quit
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
foreach ($suite in @('tests/expedition_tests.gd')) {
    & $GodotPath --headless --path $PSScriptRoot --script $suite
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}

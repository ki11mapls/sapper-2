param([string]$GodotPath)
$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath $PSScriptRoot
if (-not $GodotPath) {
    $candidate = Join-Path $PSScriptRoot 'build\repository-review\Godot_v4.7.2-stable_win64_console.exe'
    if (Test-Path -LiteralPath $candidate -PathType Leaf) { $GodotPath = $candidate }
}
if (-not $GodotPath) {
    $found = Get-Command godot,godot4 -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($found) { $GodotPath = $found.Source }
    else { $GodotPath = Join-Path $env:USERPROFILE 'Downloads\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64_console.exe' }
}
if (-not (Test-Path -LiteralPath $GodotPath -PathType Leaf)) {
    throw 'Укажите путь: .\test.ps1 -GodotPath C:\Tools\Godot_console.exe'
}
$testRuntime = Join-Path $PSScriptRoot 'build\gdd-tests-runtime'
$savedRoaming = $env:APPDATA
$savedLocal = $env:LOCALAPPDATA
try {
    $env:APPDATA = Join-Path $testRuntime 'Roaming'
    $env:LOCALAPPDATA = Join-Path $testRuntime 'Local'
    New-Item -ItemType Directory -Force -Path $env:APPDATA,$env:LOCALAPPDATA | Out-Null
    & $GodotPath --headless --path $PSScriptRoot --audio-driver Dummy --script res://blockout3d/verify.gd --log-file (Join-Path $testRuntime 'tests.log')
    if ($LASTEXITCODE -ne 0) { throw "Проверки завершились с кодом $LASTEXITCODE" }
} finally {
    $env:APPDATA = $savedRoaming
    $env:LOCALAPPDATA = $savedLocal
}

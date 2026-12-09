param([string]$GodotPath)
$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath $PSScriptRoot
if (-not $GodotPath) {
    $candidate = Join-Path $PSScriptRoot 'build\repository-review\Godot_v4.7.2-stable_win64.exe'
    if (Test-Path -LiteralPath $candidate -PathType Leaf) { $GodotPath = $candidate }
}
if (-not $GodotPath) {
    $found = Get-Command godot,godot4 -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($found) { $GodotPath = $found.Source }
}
if (-not $GodotPath) {
    $candidate = Join-Path $env:USERPROFILE 'Downloads\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64.exe'
    if (Test-Path -LiteralPath $candidate -PathType Leaf) { $GodotPath = $candidate }
}
if (-not $GodotPath -or -not (Test-Path -LiteralPath $GodotPath -PathType Leaf)) {
    throw 'Укажите путь: .\launch.ps1 -GodotPath C:\Tools\Godot.exe'
}
& $GodotPath --path $PSScriptRoot

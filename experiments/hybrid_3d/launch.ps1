param([string]$GodotPath, [switch]$Capture, [switch]$Rebake)
$ErrorActionPreference = 'Stop'
$gameRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..'))
if (-not $GodotPath) { $GodotPath = $env:GODOT_PATH }
if (-not $GodotPath) {
    $found = Get-Command godot,godot4 -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($found) { $GodotPath = $found.Source }
}
if (-not $GodotPath) {
    foreach ($candidate in @(
        (Join-Path $gameRoot 'build\repository-review\Godot_v4.7.2-stable_win64_console.exe'),
        (Join-Path $env:USERPROFILE 'Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe'),
        (Join-Path $env:USERPROFILE 'Downloads\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64.exe')
    )) {
        if (Test-Path -LiteralPath $candidate -PathType Leaf) { $GodotPath = $candidate; break }
    }
}
if (-not $GodotPath -or -not (Test-Path -LiteralPath $GodotPath -PathType Leaf)) {
    throw 'Укажите путь к Godot 4.7: .\experiments\hybrid_3d\launch.ps1 -GodotPath C:\Tools\Godot.exe'
}
$outputDirectory = Join-Path $gameRoot 'build\hybrid_3d'
New-Item -ItemType Directory -Path $outputDirectory -Force | Out-Null
$arguments = @('--path', $gameRoot, '--rendering-method', 'gl_compatibility', '--audio-driver', 'Dummy', '--log-file', (Join-Path $outputDirectory 'runtime.log'), 'res://experiments/hybrid_3d/main.tscn')
$userArguments = @()
if ($Capture) { $userArguments += '--capture-hybrid' }
if ($Rebake) { $userArguments += '--rebake-hybrid' }
if ($userArguments.Count -gt 0) { $arguments += @('--') + $userArguments }
$savedRoaming = $env:APPDATA
$savedLocal = $env:LOCALAPPDATA
try {
    $env:APPDATA = Join-Path $outputDirectory 'runtime\Roaming'
    $env:LOCALAPPDATA = Join-Path $outputDirectory 'runtime\Local'
    New-Item -ItemType Directory -Path $env:APPDATA,$env:LOCALAPPDATA -Force | Out-Null
    & $GodotPath @arguments | Out-Host
    if ($LASTEXITCODE -ne 0) { throw "Godot завершился с кодом $LASTEXITCODE" }
} finally {
    $env:APPDATA = $savedRoaming
    $env:LOCALAPPDATA = $savedLocal
}

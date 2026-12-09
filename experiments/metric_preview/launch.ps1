param([string]$GodotPath)
$ErrorActionPreference='Stop'
$gameRoot=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..'))
if (-not $GodotPath) { $GodotPath=Join-Path $gameRoot 'build\repository-review\Godot_v4.7.2-stable_win64_console.exe' }
if (-not (Test-Path -LiteralPath $GodotPath -PathType Leaf)) { throw 'Укажите путь к Godot через -GodotPath.' }
$outputDirectory=Join-Path $gameRoot 'build\metric-marsh'
New-Item -ItemType Directory -Path $outputDirectory -Force | Out-Null
$savedRoaming=$env:APPDATA
$savedLocal=$env:LOCALAPPDATA
try {
    $env:APPDATA=Join-Path $outputDirectory 'runtime\Roaming'
    $env:LOCALAPPDATA=Join-Path $outputDirectory 'runtime\Local'
    New-Item -ItemType Directory -Path $env:APPDATA,$env:LOCALAPPDATA -Force | Out-Null
    & $GodotPath --path $gameRoot --rendering-method gl_compatibility --audio-driver Dummy --log-file (Join-Path $outputDirectory 'runtime.log') res://experiments/metric_preview/main.tscn
    if ($LASTEXITCODE -ne 0) { throw "Godot завершился с кодом $LASTEXITCODE" }
} finally {
    $env:APPDATA=$savedRoaming
    $env:LOCALAPPDATA=$savedLocal
}

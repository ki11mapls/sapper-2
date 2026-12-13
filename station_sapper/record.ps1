param([string]$GodotPath, [switch]$Explore, [int]$QuitAfter = 0)
$ErrorActionPreference = 'Stop'
if (!$GodotPath) {
    $cmd = Get-Command godot,godot4 -ErrorAction SilentlyContinue | Select-Object -First 1
    $GodotPath = $cmd.Source
}
if (!$GodotPath) {
    $GodotPath = "$HOME\Downloads\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64.exe"
}
if (!(Test-Path -LiteralPath $GodotPath -PathType Leaf)) {
    throw 'Specify -GodotPath with the path to Godot 4.7.'
}
$scene = if ($Explore) { 'level' } else { 'game' }
$options = @('--path', (Split-Path -Parent $PSScriptRoot), '--disable-vsync', '--max-fps', '120')
if ($QuitAfter -gt 0) { $options += @('--quit-after', $QuitAfter) }
& $GodotPath @options "res://station_sapper/$scene.tscn"

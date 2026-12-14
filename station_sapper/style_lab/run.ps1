param(
    [ValidateSet('play','capture','motion','bench')][string]$Mode = 'play',
    [string]$GodotPath
)
$ErrorActionPreference = 'Stop'
if (!$GodotPath) {
    $GodotPath = (Get-Command godot,godot4 -ErrorAction SilentlyContinue | Select-Object -First 1).Source
}
if (!$GodotPath) {
    $GodotPath = "$HOME\Downloads\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64_console.exe"
}
$project = (Resolve-Path "$PSScriptRoot\..\..").Path
$options = @('--path',$project,'--rendering-method','forward_plus','--rendering-driver','vulkan','--resolution','1440x900')
if ($Mode -eq 'bench') { $options += '--disable-vsync' }
$options += @('res://station_sapper/style_lab/lab.tscn','--',$Mode)
& $GodotPath @options

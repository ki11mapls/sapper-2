param([string]$GodotPath, [switch]$Capture)
$ErrorActionPreference='Stop'
$gameRoot=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..'))
if(-not $GodotPath){
    $found=Get-Command godot,godot4 -ErrorAction SilentlyContinue | Select-Object -First 1
    if($found){$GodotPath=$found.Source}
}
if(-not $GodotPath){$GodotPath=Join-Path $env:USERPROFILE 'Downloads\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64.exe'}
if(-not (Test-Path -LiteralPath $GodotPath -PathType Leaf)){throw 'Specify -GodotPath C:\Tools\Godot.exe'}
$runtime=Join-Path $gameRoot 'art\production\sandbox_02\run_001\runtime'
$savedRoaming=$env:APPDATA
$savedLocal=$env:LOCALAPPDATA
try {
    $env:APPDATA=Join-Path $runtime 'Roaming'
    $env:LOCALAPPDATA=Join-Path $runtime 'Local'
    New-Item -ItemType Directory -Force $env:APPDATA,$env:LOCALAPPDATA | Out-Null
    $arguments=@('--path',$gameRoot,'--rendering-method','gl_compatibility','res://tests/art_sandbox_02/asset_gallery.tscn')
    if($Capture){$arguments+=@('--','--capture-gallery')}
    # Piping keeps PowerShell waiting for the Windows GUI executable to finish.
    & $GodotPath @arguments | Out-Host
    if($LASTEXITCODE -ne 0){throw "Godot exited with code $LASTEXITCODE"}
} finally {
    $env:APPDATA=$savedRoaming
    $env:LOCALAPPDATA=$savedLocal
}

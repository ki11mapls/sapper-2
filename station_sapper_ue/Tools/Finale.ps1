param(
    [ValidateSet('Approach','DoorInspection')]
    [string]$Stage='Approach',
    [switch]$Review,
    [switch]$Replay,
    [string]$Engine="$HOME\Epic Games\UE_5.9\Engine"
)
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$project=Join-Path $root 'Station.uproject'
$editor=Join-Path $Engine 'Binaries\Win64\UnrealEditor-Cmd.exe'
if(!(Test-Path -LiteralPath "$root\Binaries\Win64\UnrealEditor-Station.dll")){
    & "$root\Station.ps1" Build -Engine $Engine
}
if(!$Review -and !$Replay){
    & $editor $project -game -windowed -ResX=1600 -ResY=900 -nosplash "-Finale=$Stage"
    exit $LASTEXITCODE
}
$start=Get-Date
$extra=@()
$log=Join-Path $root 'Saved\Logs\DoorReview.log'
if($Replay){
    $extra+='-DoorReplay'
    $log=Join-Path $root 'Saved\Logs\DoorReplay.log'
}
& $editor $project '/Game/Station/Valley?Parallel48=test' -game -windowed -RenderOffscreen -ForceRes -ResX=1600 -ResY=900 -nosplash -nop4 -unattended -NoLiveCoding -corelimit=6 -UseFixedTimeStep -fps=15 -ParallelTest=Coda -DeterministicAudio "-abslog=$log" '-ExecCmds=DisableAllScreenMessages,r.Streaming.PoolSize 650' @extra
if($LASTEXITCODE -ne 0){throw "Unreal exit $LASTEXITCODE"}
$checks=@('blocked mirror at 0/3','blocked mirror at 1/3','blocked mirror at 2/3','miss ignored','reflection confirmed','FTEST main menu verified')
if($Replay){$checks+='control restored at 1/3','FTEST loaded 2/3','FTEST loaded 3/3','mirror back at 3/3'}
foreach($check in $checks){
    if(!(Select-String -LiteralPath $log -SimpleMatch $check -Quiet)){throw "Missing $check. See $log"}
}
$ends=@(Select-String -LiteralPath $log -SimpleMatch 'FTEST main menu verified')
if($ends.Count -ne (1+[int]$Replay.IsPresent)){throw "Missing return to menu. See $log"}
$shots="$root\Saved\Screenshots\WindowsEditor"
foreach($name in 'Door','Repeat','Two','Ready','Action','Mirror','Detail','Monologue','Title','Fade','Black'){
    $file=Get-Item -LiteralPath "$shots\F6_$name.png"
    if($file.LastWriteTime -lt $start){throw "Missing current $name screenshot"}
}
Write-Output "Finale passed. See $log and $shots"

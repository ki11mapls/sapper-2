param([switch]$Profile)
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
$dir=Join-Path $root 'Saved\Release48\Windows\Station'
$exe=Join-Path $dir 'Binaries\Win64\Station.exe'
$proof=Join-Path $root ('Saved\Parallel48\Test_'+(Get-Date -Format yyyyMMdd_HHmmss))
New-Item -ItemType Directory -Force -Path $proof | Out-Null
if(Get-Process -Name Station -ErrorAction SilentlyContinue){throw 'Station already open'}
$render='-windowed -ResX=1920 -ResY=1080 -ForceRes -benchmark -fps=20'
$logic='-nullrhi -NoSound -benchmark -fps=30'
$prefs=Join-Path $proof 'P48SettingsTest'
New-Item -ItemType Directory -Path $prefs | Out-Null
$settings="$logic -P48Isolated `"-UserDir=$prefs`" `"-GAMEUSERSETTINGSINI=$prefs\GameUserSettings.ini`""
function Invoke-ParallelScenario([string]$Case,[string]$Mode,[string[]]$Expected,[string]$Shots=''){
    $dest=Join-Path $proof $Case
    New-Item -ItemType Directory -Force -Path $dest|Out-Null
    $log=Join-Path $dest 'Game.log'
    $start=Get-Date
    $process=Start-Process -FilePath $exe -ArgumentList "$Mode -nosplash -nop4 -unattended -corelimit=6 `"-abslog=$log`"" -PassThru -WindowStyle Hidden
    if(!$process.WaitForExit(480000)){throw "$Case still running PID $($process.Id). Review log before continuing."}
    if($process.ExitCode -ne 0 -or (Select-String -Path $log -Pattern 'Fatal error:|: Error: |Ensure condition failed|Failed to compile Material' -Quiet)){throw "$Case runtime failure $log"}
    foreach($line in $Expected){
        if(!(Select-String -Path $log -Pattern $line -Quiet)){throw "$Case missing $line"}
    }
    if($Shots){
        $images=Get-ChildItem "$dir\Saved\Screenshots\Windows" -File -Filter $Shots|Where-Object LastWriteTime -ge $start
        if(!$images){throw "$Case missing screenshots"}
        $images|Copy-Item -Destination $dest
    }
    Write-Output "$Case OK $log"
}
Invoke-ParallelScenario 'Exercise' "$render -ParallelTest=Exercise -Primary" @('P48 UI complete=1 paused=1 resumed=1 save=1','P48 pause verified checks=255','ROUTE done=1 stage=6 step=38 failed=0 .*matched=8 .*examined=4') 'P48_*.png'
Invoke-ParallelScenario 'Resume' "$logic -ParallelTest=Resume" 'P48 resume complete=1 stage=6 open=1.0'
Invoke-ParallelScenario 'Alternate' "$logic -StationRoute -Alternate" 'ROUTE done=1 stage=6 step=40 failed=0 .*matched=8 .*examined=4'
Invoke-ParallelScenario 'Ignore' "$render -ParallelTest=Ignore" 'P48 ignore complete=1 warning=1 lost=1 retry=1' 'P48_*.png'
Invoke-ParallelScenario 'Restart' "$logic -ParallelTest=Restart" 'P48 restart complete=1 trips=4'
Invoke-ParallelScenario 'Preferences' "$settings -ParallelTest=Preferences" 'P48 preferences verified Preferences'
Invoke-ParallelScenario 'ReadPrefs' "$settings -ParallelTest=ReadPrefs" 'P48 preferences verified ReadPrefs'
Invoke-ParallelScenario 'Widgets' '-windowed -ResX=1280 -ResY=720 -ForceRes -benchmark -fps=30 -StationWidgets' @('RADIO fit=100.00','RADIO accepted=1') 'Widget*.png'
if($Profile){
    foreach($q in 'High','Medium','Low'){& "$PSScriptRoot\Profile.ps1" -Quality $q}
    python -X utf8 "$PSScriptRoot\stats.py"
    if($LASTEXITCODE){throw 'Metrics failed'}
}

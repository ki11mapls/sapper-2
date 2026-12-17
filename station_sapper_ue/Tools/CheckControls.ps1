param([string]$Build='Saved\Release48\Windows',[string]$Output='Saved\Parallel48\Controls')
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
$dir=Join-Path $root $Build
$destination=Join-Path $root $Output
New-Item -ItemType Directory -Force -Path $destination | Out-Null
$exe=Join-Path $dir 'Station.exe'
$images=Join-Path $dir 'Station\Saved\Screenshots\Windows'
foreach($case in 'Controls','Widgets'){
    $log=Join-Path $root "Saved\Input-$case.log"
    $size=if($case -eq 'Controls'){'-ResX=1920 -ResY=1080'}else{'-ResX=1280 -ResY=720'}
    $start=Get-Date
    $p=Start-Process -FilePath $exe -ArgumentList "-windowed $size -ForceRes -Station$case -benchmark -fps=30 -unattended -nosplash `"-abslog=$log`"" -Wait -PassThru -WindowStyle Hidden
    Write-Output "$case exit $($p.ExitCode)"
    if($p.ExitCode -ne 0 -or (Select-String -Path $log -Pattern 'Fatal error:|LogWindows: Error:|Ensure condition failed' -Quiet)){throw "$case runtime failure"}
    $report=Get-Content $log |Select-String 'CONTROL frame=|RADIO fit=|RADIO accepted=' |ForEach-Object Line
    $report
    if($case -eq 'Controls'){
        $frames=48,82,113,130,180,193,218,272,286,345,365,388
        $expected='frame=48 .*clip=0','frame=82 speed=179.5 .*clip=2','frame=130 speed=430.0 .*clip=1','frame=180 .*tool=1 scan=1.00 .*body=StationBody','frame=193 .*clip=1 .*scan=0.00','frame=218 .*flags=1','frame=272 .*phase=1','frame=286 .*phase=2','frame=365 .*page=1','frame=388 .*page=2'
        foreach($frame in 48,82,130){
            $line=$report -match "frame=$frame "
            if(!$line -or !($line[0] -match 'yaw=([-0-9.]+) aim=([-0-9.]+)')){throw "No cursor reading at $frame"}
            if([Math]::Abs([double]$Matches[1]-[double]$Matches[2]) -gt 3){throw "Cursor mismatch at $frame"}
        }
        $prefix='Control'
    }else{
        $frames=0,1,2
        $expected='RADIO fit=100.00','RADIO accepted=1'
        $prefix='Widget'
    }
    foreach($n in $frames){
        $file=Get-Item (Join-Path $images "$prefix$n.png")
        if($file.LastWriteTime -lt $start){throw "Stale image $file"}
        Copy-Item -LiteralPath $file.FullName -Destination $destination
    }
    foreach($match in $expected){if(!($report -match $match)){throw "$case missing $match"}}
}

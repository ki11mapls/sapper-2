$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
$dir=Join-Path $root 'Saved\Release\Windows\Station'
$exe=Join-Path $dir 'Binaries\Win64\Station.exe'
foreach($case in 'Primary','Alternate','Widgets'){
    $log=Join-Path $root "Saved\Final-$case.log"
    $mode=if($case -eq 'Widgets'){'-windowed -ResX=1280 -ResY=720 -ForceRes -StationWidgets'}else{"-nullrhi -NoSound -benchmark -fps=30 -StationRoute -$case"}
    $p=Start-Process -FilePath $exe -ArgumentList "$mode -unattended `"-abslog=$log`"" -Wait -PassThru -WindowStyle Hidden
    Write-Output "$case exit $($p.ExitCode)"
    if($p.ExitCode -ne 0){throw "$case exited $($p.ExitCode)"}
    if(Select-String -Path $log -Pattern 'Fatal error:|LogWindows: Error:' -Quiet){throw "$case runtime failure"}
    if($case -eq 'Widgets'){
        Copy-Item "$dir\Saved\Screenshots\Windows\Widget*.png" "$root\Reference"
    }else{
        foreach($expected in 'ROUTE reset=1','ROUTE throw=1 cleared=1','ROUTE throw=4 cleared=1','ROUTE done=1'){
            if(!(Select-String -Path $log -Pattern $expected -Quiet)){throw "$case missing $expected"}
        }
    }
}
foreach($q in 'High','Medium','Low'){& "$PSScriptRoot\Profile.ps1" -Quality $q}
Copy-Item "$root\Saved\Profile_High\View*.png" "$root\Reference"
python "$PSScriptRoot\stats.py"

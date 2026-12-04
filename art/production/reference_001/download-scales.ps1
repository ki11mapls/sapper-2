$ErrorActionPreference='Stop'
. "$PSScriptRoot\api-helpers.ps1"
$p='projects/prj_ca49dbf625224f68b35ecbb66fb266b3'
foreach($scale in @(1,4,8)){
    $job=(Read "scale-$scale-queued.json").job
    $status=Call GET "$p/jobs/$($job.id)" $null
    Save "scale-$scale-result.json" $status
    if($status.job.state -ne 'succeeded'){throw "Scale $scale job state: $($status.job.state)"}
    Invoke-WebRequest -Uri "$api/$p/jobs/$($job.id)/outputs/0" -OutFile "$PSScriptRoot\sapper_$($scale)x.png" -TimeoutSec 30
    $status.job | Select-Object id,state,result | ConvertTo-Json -Depth 20
}

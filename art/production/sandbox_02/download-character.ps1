$ErrorActionPreference='Stop'
. "$PSScriptRoot\api-helpers.ps1"
$p='projects/prj_ca49dbf625224f68b35ecbb66fb266b3'
foreach($size in @(48,64,96,128)){
    $job=(Read "canvas-$size-queued.json").job
    $s=Call GET "$p/jobs/$($job.id)" $null
    Save "canvas-$size-result.json" $s
    if($s.job.state -ne 'succeeded'){throw "Canvas $size not ready"}
    $output="C:\Users\Admin\sapper\assets\art_tests\sandbox_02\character_$size.png"
    Invoke-WebRequest -Uri "$api/$p/jobs/$($job.id)/outputs/0" -OutFile $output -TimeoutSec 30
    if((Get-FileHash $output -Algorithm SHA256).Hash.ToLower() -ne $s.job.result.outputs[0].sha256){throw 'SHA mismatch'}
}

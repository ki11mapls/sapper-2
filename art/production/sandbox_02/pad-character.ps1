$ErrorActionPreference='Stop'
. "$PSScriptRoot\api-helpers.ps1"
$p='projects/prj_ca49dbf625224f68b35ecbb66fb266b3'
foreach($size in @(48,64,96,128)){
    $job=(Read "thumb-$size-queued.json").job
    $s=Call GET "$p/jobs/$($job.id)" $null
    Save "thumb-$size-result.json" $s
    if($s.job.state -ne 'succeeded'){throw "Thumbnail $size not ready"}
    $image=$s.job.result.outputs[0]
    $x=[int][Math]::Floor(($size-$image.width)/2)
    $y=[int][Math]::Floor(($size-$image.height)/2)
    $name="canvas-$size"
    if(-not (Test-Path "$PSScriptRoot\$name-queued.json")){
        $body=@{kind='local_process';request=@{operation='compose_layers';inputs=@(@{role='layer';ref=@{kind='job_output';jobId=$job.id;outputIndex=0}});recipe=@{version=1;canvas=@($size,$size);layers=@(@{inputOrdinal=0;offset=@($x,$y)})}}}
        Save "$name-input.json" $body
        Save "$name-queued.json" (Call POST "$p/jobs" $body "bushwhacker-sandbox02-$name")
    }
}

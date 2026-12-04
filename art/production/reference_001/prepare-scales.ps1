$ErrorActionPreference='Stop'
. "$PSScriptRoot\api-helpers.ps1"
$p='projects/prj_ca49dbf625224f68b35ecbb66fb266b3'
$revision=(Read 'asset-result.json').revisions[0]
foreach($scale in @(1,4,8)){
    $name="scale-$scale-queued.json"
    if(-not (Test-Path "$PSScriptRoot\$name")){
        $body=@{kind='local_process';request=@{operation='make_thumbnail';inputs=@(@{role='source';ref=@{kind='revision';revisionId=$revision.id;fileKey='image'}});recipe=@{version=1;maxSize=48*$scale}}}
        Save $name (Call POST "$p/jobs" $body "bushwhacker-reference-001-local-scale-$scale")
    }
    $job=(Read $name).job
    Write-Output "Scale $scale job: $($job.id)"
}

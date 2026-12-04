$ErrorActionPreference='Stop'
. "$PSScriptRoot\api-helpers.ps1"
$p='projects/prj_ca49dbf625224f68b35ecbb66fb266b3'
if(-not (Test-Path "$PSScriptRoot\jobs-before.json")){Save 'jobs-before.json' (Call GET "$p/jobs" $null)}
Save 'project-before.json' (Call GET $p $null)
Save 'providers-before.json' (Call GET 'settings/providers' $null)
$health=Call GET 'health' $null
Save 'health.json' $health
if(-not $health.worker.online -or -not $health.python.ok){throw 'Studio unhealthy'}
foreach($size in @(48,64,96,128)){
    $name="thumb-$size"
    if(-not (Test-Path "$PSScriptRoot\$name-queued.json")){
        $body=@{kind='local_process';request=@{operation='make_thumbnail';inputs=@(@{role='source';ref=@{kind='revision';revisionId='rev_dfcba03b4b904c5e88df8f8adaaf2316';fileKey='raw'}});recipe=@{version=1;maxSize=$size}}}
        Save "$name-input.json" $body
        Save "$name-queued.json" (Call POST "$p/jobs" $body "bushwhacker-sandbox02-$name")
    }
}

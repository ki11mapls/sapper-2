$ErrorActionPreference='Stop'
. "$PSScriptRoot\api-helpers.ps1"
$p='projects/prj_ca49dbf625224f68b35ecbb66fb266b3'
$health=Call GET 'health' $null
Save 'health.json' $health
if(-not $health.worker.online -or -not $health.python.ok){throw 'Studio not ready'}
if(-not (Test-Path "$PSScriptRoot\jobs-before.json")){Save 'jobs-before.json' (Call GET "$p/jobs" $null)}
Save 'providers-before.json' (Call GET 'settings/providers?for=creation' $null)
$current=Call GET $p $null
Save 'project-before.json' $current
Save 'assets-before.json' (Call GET "$p/assets" $null)
$current.style.payload.camera.projection=@{kind='three_quarter';cellSize=@(32,32);tiltDeg=45}
Save 'style-update.json' (Call PUT "$p/style" @{payload=$current.style.payload;expectedActiveStyleRevisionId=$current.project.activeStyleRevisionId})
Save 'project-after.json' (Call GET $p $null)
$palettes=Read 'palettes.json'
foreach($entry in $palettes.PSObject.Properties){
    $name=$entry.Name
    if(Test-Path "$PSScriptRoot\$name-queued.json"){continue}
    $body=@{kind='local_process';request=@{operation='apply_palette';inputs=@(@{role='source';ref=@{kind='revision';revisionId='rev_dfcba03b4b904c5e88df8f8adaaf2316';fileKey='image'}});recipe=@{version=1;metric='srgb8_squared';tieBreak='lowest_index';dither=$false;colors=@($entry.Value)}}}
    Save "$name-input.json" $body
    Save "$name-queued.json" (Call POST "$p/jobs" $body "bushwhacker-direction-002-$name")
}
(Read 'project-after.json').style.payload.camera | ConvertTo-Json -Depth 10

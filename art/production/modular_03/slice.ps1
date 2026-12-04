$ErrorActionPreference='Stop'
. "$PSScriptRoot\api-helpers.ps1"
$p='projects/prj_ca49dbf625224f68b35ecbb66fb266b3'
foreach($e in (Read 'manifest.json')){
 $n=$e.key;if(-not(Test-Path "$PSScriptRoot\$n-detail.json")){continue}
 if(Test-Path "$PSScriptRoot\$n-slice.json"){continue}
 $r=(Read "$n-detail.json").revisions[0]
 $recipe=@{version=1;grid=@{rows=$e.rows;columns=$e.columns;cell=@($e.cell,$e.cell);margin=@(0,0);spacing=@(0,0);traversal='row_major'};frameIds=@($e.frames);durationMs=@($e.frames|ForEach-Object{125});pivot=@([int]($e.cell/2),[int]($e.cell-8));emptyCells=@()}
 $body=@{kind='local_process';request=@{operation='slice_grid';inputs=@(@{role='source';ref=@{kind='revision';revisionId=$r.id;fileKey='image'}});recipe=$recipe}}
 Save "$n-slice.json" (Call POST "$p/jobs" $body "bushwhacker-modular03-slice-$n")
}

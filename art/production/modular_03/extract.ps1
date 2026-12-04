$ErrorActionPreference='Stop'
. "$PSScriptRoot\api-helpers.ps1"
$p='projects/prj_ca49dbf625224f68b35ecbb66fb266b3'
$regions=Get-Content -Raw 'C:\Users\Admin\sapper\assets\art_tests\modular_03\regions.json'|ConvertFrom-Json
foreach($e in (Read 'manifest.json')){
 if(-not(Test-Path "$PSScriptRoot\$($e.key)-detail.json")){continue}
 $r=(Read "$($e.key)-detail.json").revisions[0]
 $ref=@{kind='revision';revisionId=$r.id;fileKey='image'}
 if($e.key -eq 'sapper'){$ref=@{kind='revision';revisionId=(Read 'sapper-correction-status.json').job.result.revisionIds[0];fileKey='image'}}
 if($e.key -eq 'furniture'){$ref=@{kind='job_output';jobId=(Read 'furniture-clean.json').job.id;outputIndex=0}}
 for($i=0;$i -lt $e.frames.Count;$i++){
  $name="$($e.key)_$($e.frames[$i])";if(Test-Path "$PSScriptRoot\$name-crop.json"){continue}
  $rect=$regions.($e.key)[$i]
  $body=@{kind='local_process';request=@{operation='compose_layers';inputs=@(@{role='layer';ref=$ref});recipe=@{version=1;canvas=@($rect[2],$rect[3]);layers=@(@{inputOrdinal=0;offset=@(-$rect[0],-$rect[1])})}}}
  Save "$name-crop.json" (Call POST "$p/jobs" $body "bushwhacker-modular03-extract-$name")
 }
}

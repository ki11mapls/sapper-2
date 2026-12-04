$ErrorActionPreference='Stop'
. "$PSScriptRoot\api-helpers.ps1"
$p='projects/prj_ca49dbf625224f68b35ecbb66fb266b3'
foreach($e in (Read 'manifest.json')){
 $n=$e.key;$v=Read "$n-preview.json"
 if($v.destination.profileId -ne 'codex-local' -or $v.plan.parts.Count -ne 1 -or $v.plan.sources.Count -ne 2){throw 'Unexpected plan'}
 if(-not(Test-Path "$PSScriptRoot\$n-asset.json")){Save "$n-asset.json" (Call POST "$p/assets" @{family='item';kind='misc';name="Modular03_$n"})}
 if(-not(Test-Path "$PSScriptRoot\$n-queued.json")){
  $body=@{kind='generation';request=@{plan=$v.plan;planDigest=$v.digest;targetAssetId=(Read "$n-asset.json").asset.id}}
  Save "$n-submission.json" $body
  Save "$n-queued.json" (Call POST "$p/jobs" $body "bushwhacker-modular03-$n")
 }
 Write-Output "$n $((Read "$n-queued.json").job.id)"
}

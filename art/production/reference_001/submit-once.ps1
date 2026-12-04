$ErrorActionPreference='Stop'
. "$PSScriptRoot\api-helpers.ps1"
if(Test-Path "$PSScriptRoot\queued.json"){throw 'Already submitted. Poll the saved job; no additional generation authorized.'}
$preview=Read 'preview.json'
if($preview.digest -ne '9bb41686d87f7bbca3f0e6563223754c19df6cdb9d7f49b4d765037b145a64d1'){throw 'Approved preview changed'}
if($preview.destination.profileId -ne 'codex-local' -or $preview.plan.params.variants -ne 1 -or $preview.plan.limits.maxSubmissions -ne 1){throw 'Only one codex-local image authorized'}
$p='projects/'+$preview.plan.projectId
if(-not (Test-Path "$PSScriptRoot\asset.json")){
    Save 'asset.json' (Call POST "$p/assets" @{family='character';kind='base';name='Sapper reference 001 - pending art review'})
}
$asset=(Read 'asset.json').asset
$body=@{kind='generation';request=@{plan=$preview.plan;planDigest=$preview.digest;targetAssetId=$asset.id}}
Save 'submission.json' $body
# Keep this same key and body if the HTTP response is ambiguous.
$key='bushwhacker-reference-001-user-approved-single-codex'
Save 'submission-key.json' @{idempotencyKey=$key}
$queued=Call POST "$p/jobs" $body $key
Save 'queued.json' $queued
$queued.job | Select-Object id,state,stage | ConvertTo-Json

$ErrorActionPreference='Stop'
if(Test-Path -LiteralPath "$PSScriptRoot\simulated-queued.json"){throw 'Test already submitted. Inspect the saved job ID instead of creating another asset.'}
. "$PSScriptRoot\api-helpers.ps1"
$project = Read 'project.json'
$p = "projects/$($project.project.id)"
$preview = Read 'simulated-preview.json'
if($preview.destination.profileId -ne 'simulated' -or -not $preview.destination.simulated){throw 'Only simulated submission is authorized'}
$asset = (Call POST "$p/assets" @{family='character';kind='base';name='SMOKE_TEST_ONLY_sapper_48'}).asset
Save 'simulated-asset.json' $asset
$queued = Call POST "$p/jobs" @{kind='generation';request=@{plan=$preview.plan;planDigest=$preview.digest;targetAssetId=$asset.id}} 'bushwhacker-stage1-simulated-001'
Save 'simulated-queued.json' $queued
Write-Output ($queued | ConvertTo-Json -Depth 30)

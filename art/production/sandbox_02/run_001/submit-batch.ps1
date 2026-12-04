$ErrorActionPreference='Stop'
. "$PSScriptRoot\api-helpers.ps1"
$p='projects/prj_ca49dbf625224f68b35ecbb66fb266b3'
$health=Call GET 'health' $null
Save 'health-before.json' $health
if(-not $health.ok -or -not $health.worker.online -or -not $health.python.ok){throw 'Studio is not ready'}
$project=Call GET $p $null
Save 'project-before.json' $project
Save 'providers-before.json' (Call GET 'settings/providers' $null)
$profiles=Call GET 'settings/providers?for=creation' $null
$profile=$profiles.profiles | Where-Object id -eq 'codex-local'
if(-not $profile -or $profile.unavailable){throw 'codex-local not ready'}
if(-not (Test-Path "$PSScriptRoot\jobs-before.json")){Save 'jobs-before.json' (Call GET "$p/jobs" $null)}
$manifest=Get-Content -Raw -LiteralPath "$PSScriptRoot\..\environment\manifest.json" | ConvertFrom-Json
if($manifest.assets.Count -ne 11){throw 'Only the prepared eleven-asset pack is authorized'}
# Validate all saved previews before any submission. Do not edit plan/digest.
foreach($entry in $manifest.assets){
    $preview=Get-Content -Raw -LiteralPath "$PSScriptRoot\..\environment\$($entry.key)-preview.json" | ConvertFrom-Json
    if($preview.destination.profileId -ne 'codex-local' -or $preview.plan.parts.Count -ne 1 -or $preview.plan.limits.maxSubmissions -ne 1){throw 'Unexpected provider or variant count'}
    if($preview.plan.styleRevisionId -ne $project.project.activeStyleRevisionId){throw 'Saved style is stale; inspect a fresh preview first'}
    if($preview.plan.prompt.compiled -match 'few colors'){throw 'Outdated palette restriction'}
}
$assets=(Call GET "$p/assets" $null).assets
$index=@()
foreach($entry in $manifest.assets){
    $name=$entry.key
    $preview=Get-Content -Raw -LiteralPath "$PSScriptRoot\..\environment\$name-preview.json" | ConvertFrom-Json
    if(-not (Test-Path "$PSScriptRoot\$name-asset.json")){
        $family=if($entry.type -eq 'surface'){'texture'}else{'map'}
        $kind=if($entry.type -eq 'surface'){'material'}else{'object'}
        $assetName="AS02_001_$name"
        $asset=$assets | Where-Object name -eq $assetName | Select-Object -First 1
        if(-not $asset){$asset=(Call POST "$p/assets" @{family=$family;kind=$kind;name=$assetName}).asset}
        Save "$name-asset.json" @{asset=$asset}
    }
    $asset=(Read "$name-asset.json").asset
    if(-not (Test-Path "$PSScriptRoot\$name-queued.json")){
        $body=@{kind='generation';request=@{plan=$preview.plan;planDigest=$preview.digest;targetAssetId=$asset.id}}
        Save "$name-submission.json" $body
        $key="bushwhacker-as02-environment-001-$name"
        Save "$name-key.json" @{idempotencyKey=$key}
        Save "$name-queued.json" (Call POST "$p/jobs" $body $key)
    }
    $job=(Read "$name-queued.json").job
    $index+=@{key=$name;title=$entry.title;assetId=$asset.id;jobId=$job.id;pixels=$entry.pixels;world_units=$entry.world_units;type=$entry.type}
    Save 'batch-index.json' $index
    Write-Output "$name $($job.id) $($job.state)"
}
Save 'authorization.json' @{scope='eleven prepared environment assets';userInstruction='генерируй';optionalCompositionSubmitted=$false;automaticApproval=$false;idempotency='fixed per asset; never change key on an ambiguous response'}

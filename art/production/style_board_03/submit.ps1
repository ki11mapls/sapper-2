$ErrorActionPreference='Stop'
. "$PSScriptRoot\api-helpers.ps1"
$p='projects/prj_ca49dbf625224f68b35ecbb66fb266b3'
foreach($name in @('dugout','pump_station')){
    $preview=Read "$name-preview.json"
    if($preview.destination.profileId -ne 'codex-local' -or $preview.plan.parts.Count -ne 1){throw 'Unexpected plan'}
    if(-not (Test-Path "$PSScriptRoot\$name-asset.json")){Save "$name-asset.json" (Call POST "$p/assets" @{family='map';kind='scene';name="StyleBoard03_$name"})}
    if(-not (Test-Path "$PSScriptRoot\$name-queued.json")){
        $body=@{kind='generation';request=@{plan=$preview.plan;planDigest=$preview.digest;targetAssetId=(Read "$name-asset.json").asset.id}}
        Save "$name-submission.json" $body
        Save "$name-queued.json" (Call POST "$p/jobs" $body "bushwhacker-style-board-03-$name")
    }
    (Read "$name-queued.json").job | Select-Object id,state
}

# PREVIEWS ONLY. No POST /jobs, no asset approval, no provider settings changes.
$ErrorActionPreference='Stop'
. "$PSScriptRoot\api-helpers.ps1"
$p='projects/prj_ca49dbf625224f68b35ecbb66fb266b3'
$summaries=@()
foreach($file in Get-ChildItem "$PSScriptRoot\environment\*-input.json"){
    $inputArt=Get-Content -Raw -LiteralPath $file.FullName | ConvertFrom-Json
    $preview=Call POST "$p/generation-plans" $inputArt
    $output=$file.FullName.Replace('-input.json','-preview.json')
    $preview | ConvertTo-Json -Depth 80 | Set-Content -LiteralPath $output -Encoding utf8
    $summaries+=@{key=$file.BaseName.Replace('-input','');operation=$preview.plan.operation;profile=$preview.destination.profileId;
                 digest=$preview.digest;parts=$preview.plan.parts.Count;estimate=$preview.plan.limits.estimate;logicalSize=$preview.plan.params.logicalSize}
}
Save 'environment-preview-index.json' $summaries
$summaries | Select-Object key,operation,profile,parts | Format-Table

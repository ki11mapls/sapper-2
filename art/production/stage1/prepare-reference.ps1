# Preview only. This script NEVER submits a generation job.
$ErrorActionPreference='Stop'
. "$PSScriptRoot\api-helpers.ps1"
$p='projects/'+(Read 'project.json').project.id
$brief=(Get-Content -Raw -LiteralPath "$PSScriptRoot\reference-brief.txt").Trim()
if($brief.Length -gt 2000){throw "Brief exceeds API limit: $($brief.Length)"}
$inputArt=@{operation='generate_asset';providerProfileId='codex-local';language='en';brief=$brief;params=@{family='character';kind='base';logicalSize=@(48,48);transparent=$true;variants=1}}
Save 'reference-input.json' $inputArt
$preview=Call POST "$p/generation-plans" $inputArt
Save 'reference-preview.json' $preview
$preview | ConvertTo-Json -Depth 50

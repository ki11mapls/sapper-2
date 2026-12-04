$ErrorActionPreference='Stop'
. "$PSScriptRoot\api-helpers.ps1"
$p='projects/prj_ca49dbf625224f68b35ecbb66fb266b3'
foreach($name in @('character-board','concept-board')){
 $id=(Read "$name-upload.json").upload.id
 $u=Call GET "$p/uploads/$id" $null
 if($u.upload.status -ne 'ready'){throw 'Reference not ready'}
}
foreach($entry in (Read 'manifest.json')){
 $n=$entry.key
 $v=Call POST "$p/generation-plans" (Read "$n-input.json")
 Save "$n-preview.json" $v
 Write-Output "$n provider=$($v.destination.profileId) refs=$($v.plan.sources.Count) parts=$($v.plan.parts.Count)"
}

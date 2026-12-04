$ErrorActionPreference='Stop'
. "$PSScriptRoot\api-helpers.ps1"
$p='projects/prj_ca49dbf625224f68b35ecbb66fb266b3'
$h=Call GET 'health' $null
if(-not $h.worker.online -or -not $h.python.ok){throw 'Studio unavailable'}
Save 'project.json' (Call GET $p $null)
Save 'assets-before.json' (Call GET "$p/assets" $null)
foreach($name in @('dugout','pump_station')){
    $preview=Call POST "$p/generation-plans" (Read "$name-input.json")
    Save "$name-preview.json" $preview
    $preview | Select-Object destination,digest,@{Name='prompt';Expression={$_.plan.prompt.compiled}},@{Name='limits';Expression={$_.plan.limits}} | ConvertTo-Json -Depth 15
}

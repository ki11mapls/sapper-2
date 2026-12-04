$ErrorActionPreference='Stop'
. "$PSScriptRoot\api-helpers.ps1"
$p='projects/prj_ca49dbf625224f68b35ecbb66fb266b3'
Save 'jobs-after.json' (Call GET "$p/jobs" $null)
Save 'project-after.json' (Call GET $p $null)
Save 'providers-after.json' (Call GET 'settings/providers' $null)
Save 'assets-after.json' (Call GET "$p/assets" $null)
$submissions=0
$cost=@()
foreach($entry in (Read 'batch-index.json')){
    $job=(Read "$($entry.key)-status.json").job
    if($job.state -ne 'succeeded'){throw "Incomplete $($entry.key): $($job.state)"}
    $submissions+=$job.summary.submissions
    $cost+=@($job.summary.cost)
}
Save 'cost-summary.json' @{submissions=$submissions;costEntries=$cost;optionalCompositionSubmitted=$false;currencyAmount=$null}
Write-Output "Verified $submissions real submissions for eleven environment assets."

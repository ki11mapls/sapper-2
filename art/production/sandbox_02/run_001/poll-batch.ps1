param([int]$Seconds=0)
$ErrorActionPreference='Stop'
. "$PSScriptRoot\api-helpers.ps1"
$p='projects/prj_ca49dbf625224f68b35ecbb66fb266b3'
$deadline=(Get-Date).AddSeconds($Seconds)
do {
    $rows=@()
    foreach($entry in (Read 'batch-index.json')){
        $s=Call GET "$p/jobs/$($entry.jobId)" $null
        Save "$($entry.key)-status.json" $s
        $rows+=@{key=$entry.key;id=$entry.jobId;state=$s.job.state;stage=$s.job.stage;submissions=$s.job.summary.submissions;error=$s.job.error}
    }
    Save 'batch-status.json' $rows
    $active=@($rows | Where-Object {$_.state -in @('queued','running')})
    if($active.Count -eq 0 -or (Get-Date) -ge $deadline){break}
    Start-Sleep -Seconds 8
} while((Get-Date) -lt $deadline)
$rows | Select-Object key,state,stage,submissions | Format-Table
$rows | Where-Object error | ConvertTo-Json -Depth 15

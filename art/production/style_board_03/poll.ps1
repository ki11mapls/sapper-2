param([int]$Seconds=40)
$ErrorActionPreference='Stop'
. "$PSScriptRoot\api-helpers.ps1"
$p='projects/prj_ca49dbf625224f68b35ecbb66fb266b3'
$end=(Get-Date).AddSeconds($Seconds)
do {
    $rows=@()
    foreach($name in @('dugout','pump_station')){
        $job=(Read "$name-queued.json").job
        $s=Call GET "$p/jobs/$($job.id)" $null
        Save "$name-status.json" $s
        $rows+=@{name=$name;state=$s.job.state;stage=$s.job.stage}
        if($s.job.state -eq 'succeeded' -and -not (Test-Path "$PSScriptRoot\$name-detail.json")){
            $detail=Call GET "$p/assets/$((Read "$name-asset.json").asset.id)" $null
            Save "$name-detail.json" $detail
            $r=$detail.revisions | Where-Object {$_.id -in $s.job.result.revisionIds} | Select-Object -First 1
            foreach($file in $r.files){
                if($file.role -eq 'raw'){$out="$PSScriptRoot\$name-original.png"}
                elseif($file.role -in @('normalized','view')){$out="C:\Users\Admin\sapper\assets\art_tests\style_board_03\$name.png"}
                else{continue}
                Invoke-WebRequest -Uri "$api/$p/media/$($file.id)" -OutFile $out -TimeoutSec 30
            }
        }
    }
    if(@($rows | Where-Object {$_.state -in @('queued','running')}).Count -eq 0){break}
    if((Get-Date) -ge $end){break}
    Start-Sleep -Seconds 8
}while((Get-Date) -lt $end)
$rows | Format-Table

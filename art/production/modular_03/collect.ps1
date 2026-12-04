param([int]$Seconds=40)
$ErrorActionPreference='Stop'
. "$PSScriptRoot\api-helpers.ps1"
$p='projects/prj_ca49dbf625224f68b35ecbb66fb266b3';$end=(Get-Date).AddSeconds($Seconds)
do{
 $rows=@()
 foreach($e in (Read 'manifest.json')){
  $n=$e.key;$j=(Read "$n-queued.json").job;$s=Call GET "$p/jobs/$($j.id)" $null;Save "$n-status.json" $s
  $rows+=@{key=$n;state=$s.job.state;stage=$s.job.stage}
  if($s.job.state -eq 'succeeded' -and -not(Test-Path "$PSScriptRoot\$n-detail.json")){
   $d=Call GET "$p/assets/$((Read "$n-asset.json").asset.id)" $null;Save "$n-detail.json" $d
   $r=$d.revisions | Where-Object {$_.id -in $s.job.result.revisionIds} | Select-Object -First 1
   foreach($f in $r.files){if($f.role -eq 'raw'){$out="$PSScriptRoot\$n-original.png"}elseif($f.role -in @('view','normalized')){$out="C:\Users\Admin\sapper\assets\art_tests\modular_03\$n.png"}else{continue};Invoke-WebRequest -Uri "$api/$p/media/$($f.id)" -OutFile $out -TimeoutSec 30}
  }
 }
 Save 'status.json' $rows
 if(-not @($rows|Where-Object {$_.state -in @('queued','running')}).Count -or (Get-Date)-ge $end){break}
 Start-Sleep -Seconds 8
}while((Get-Date)-lt $end)
$rows|ForEach-Object {"$($_.key): $($_.state)"}

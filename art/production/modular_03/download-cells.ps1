$ErrorActionPreference='Stop'
. "$PSScriptRoot\api-helpers.ps1"
$p='projects/prj_ca49dbf625224f68b35ecbb66fb266b3'
$dest='C:\Users\Admin\sapper\assets\art_tests\modular_03\cells'
New-Item -ItemType Directory -Force $dest|Out-Null
$count=0
foreach($e in (Read 'manifest.json')){foreach($frame in $e.frames){
 $name="$($e.key)_$frame"
 if(Test-Path "$dest\$name.png"){$count++;continue}
 $j=(Read "$name-crop.json").job;$s=Call GET "$p/jobs/$($j.id)" $null
 if($s.job.state -ne 'succeeded'){throw "Crop not ready: $name"}
 Invoke-WebRequest -Uri "$api/$p/jobs/$($j.id)/outputs/0" -OutFile "$dest\$name.png" -TimeoutSec 30
 $count++
}}
Write-Output "$count separate sprites/tiles downloaded."

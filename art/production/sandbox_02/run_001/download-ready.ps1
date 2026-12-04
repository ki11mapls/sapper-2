$ErrorActionPreference='Stop'
. "$PSScriptRoot\api-helpers.ps1"
$p='projects/prj_ca49dbf625224f68b35ecbb66fb266b3'
$dest='C:\Users\Admin\sapper\assets\art_tests\sandbox_02\environment_001'
New-Item -ItemType Directory -Force $dest,"$PSScriptRoot\raw" | Out-Null
$ready=@()
foreach($entry in (Read 'batch-index.json')){
    $name=$entry.key
    $status=Read "$name-status.json"
    if($status.job.state -ne 'succeeded'){continue}
    $detail=Call GET "$p/assets/$($entry.assetId)" $null
    Save "$name-detail.json" $detail
    $revision=$detail.revisions | Where-Object { $_.id -in $status.job.result.revisionIds } | Select-Object -First 1
    if(-not $revision){throw 'Successful job has no matching published revision'}
    if($revision.status -ne 'candidate' -or $detail.asset.approvedRevisionId){throw 'Unexpected approval state'}
    $file=$revision.files | Where-Object { $_.role -in @('view','normalized') } | Select-Object -First 1
    if(-not $file){throw "No normalized image for $name"}
    $raw=$revision.files | Where-Object role -eq 'raw' | Select-Object -First 1
    foreach($part in @(@{file=$file;path="$dest\$name.png"},@{file=$raw;path="$PSScriptRoot\raw\$name.png"})){
        if(-not $part.file){throw "Missing media for $name"}
        if(-not (Test-Path -LiteralPath $part.path)){
            Invoke-WebRequest -Uri "$api/$p/media/$($part.file.id)" -OutFile $part.path -TimeoutSec 30
        }
        if((Get-FileHash -LiteralPath $part.path -Algorithm SHA256).Hash.ToLower() -ne $part.file.sha256){throw 'Media SHA-256 mismatch'}
    }
    $ready+=@{key=$name;title=$entry.title;assetId=$entry.assetId;revisionId=$revision.id;jobId=$entry.jobId;type=$entry.type;
              path="res://assets/art_tests/sandbox_02/environment_001/$name.png";pixels=$entry.pixels;world_units=$entry.world_units;
              fileId=$file.id;sha256=$file.sha256;payload=$revision.payload;technicalReport=$revision.technicalReport}
}
Save 'ready-index.json' $ready
$ready | ConvertTo-Json -Depth 80 | Set-Content -LiteralPath "$dest\environment-index.json" -Encoding utf8
Write-Output "Downloaded and verified $($ready.Count) / 11 candidate assets. Raw originals retained."

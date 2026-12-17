param([ValidateSet('Low','Medium','High')][string]$Quality='High',[string]$Resolution='1920x1080')
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
$dir=Join-Path $root 'Saved\Release48\Windows\Station'
$exe=Join-Path $dir 'Binaries\Win64\Station.exe'
$size=$Resolution.Split('x')
$q=@{Low=0;Medium=1;High=2}[$Quality]
$commands=('ViewDistance','Shadow','AntiAliasing','Effects','PostProcess','Texture','GlobalIllumination','Reflection','Foliage','Shading' | ForEach-Object {"sg.$($_)Quality $q"}) -join ','
$run=Join-Path $root "Saved\Parallel48\Profile_$Quality"
New-Item -ItemType Directory -Force -Path $run | Out-Null
$started=Get-Date
$process=Start-Process -FilePath $exe -ArgumentList "-windowed -ResX=$($size[0]) -ResY=$($size[1]) -ForceRes -nosplash -unattended -StationReview -csvCaptureFrames=720 -csvGpuStats -csvNoProcessingThread `"-GAMEUSERSETTINGSINI=$run\GameUserSettings.ini`" `"-ExecCmds=$commands,r.ScreenPercentage 100`" `"-abslog=$run\Game.log`"" -PassThru -Wait -WindowStyle Hidden
if($process.ExitCode -ne 0){throw "Player exited $($process.ExitCode)"}
if(!(Select-String -Path "$run\Game.log" -Pattern 'REVIEW frame=510' -Quiet)){throw 'Capture did not complete'}
Get-ChildItem "$dir\Saved\Screenshots\Windows" -Filter 'View*.png' | Where-Object LastWriteTime -ge $started | Copy-Item -Destination $run
$csv=Get-ChildItem "$dir\Saved\Profiling\CSV" -Filter *.csv |Sort-Object LastWriteTime -Descending|Select-Object -First 1
if(!$csv -or $csv.LastWriteTime -lt $started){throw "Missing current CSV"}
if($csv){Copy-Item -LiteralPath $csv.FullName -Destination "$run\frames.csv"}
Get-Content "$run\Game.log" |Select-String 'REVIEW |STATION_READY' | ForEach-Object Line

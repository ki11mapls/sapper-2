param(
    [ValidateSet('Build','Play','Editor','Review','Route','Package','Import')]
    [string]$Task='Play',
    [string]$Engine="$HOME\Epic Games\UE_5.9\Engine",
    [string]$Archive="$PSScriptRoot\Saved\Release48",
    [string]$Godot="$HOME\Downloads\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64_console.exe"
)
$ErrorActionPreference='Stop'
$project=Join-Path $PSScriptRoot 'Station.uproject'
$editor=Join-Path $Engine 'Binaries\Win64\UnrealEditor-Cmd.exe'
function Assert-StationExit {
    if($LASTEXITCODE -ne 0){throw "Exit $LASTEXITCODE"}
}
if($Task -eq 'Build' -or !(Test-Path "$PSScriptRoot\Binaries\Win64\UnrealEditor-Station.dll")){
    & "$Engine\Build\BatchFiles\Build.bat" StationEditor Win64 Development "-Project=$project" -WaitMutex -MaxParallelActions=2 -NoHotReloadFromIDE
    Assert-StationExit
}
switch($Task){
    'Editor' { & "$Engine\Binaries\Win64\UnrealEditor.exe" $project }
    'Play' { & $editor $project -game -windowed -ResX=1920 -ResY=1080 -nosplash }
    'Review' { & $editor $project -game -windowed -ForceRes -ResX=1920 -ResY=1080 -StationReview -unattended -NoLiveCoding -corelimit=6 }
    'Route' {
        foreach($variant in 'Primary','Alternate'){
            & $editor $project -game -nullrhi -NoSound -benchmark -fps=30 -StationRoute "-$variant" -NoLiveCoding -unattended
            Assert-StationExit
            $log=Get-ChildItem "$PSScriptRoot\Saved\Logs" -Filter 'Station*.log' | Sort-Object LastWriteTime -Descending | Select-Object -First 1
            if(!(Select-String -Path $log.FullName -Pattern 'ROUTE done=1' -Quiet)){throw "$variant route failed"}
        }
    }
    'Import' {
        if(Test-Path "$PSScriptRoot\Content\Station\Valley.umap"){throw 'Use a fresh destination for full import. Existing map preserved.'}
        & $Godot --path "$PSScriptRoot\.." --resolution 1920x1080 --script station_sapper_ue/Tools/export.gd
        Assert-StationExit
        Copy-Item "$PSScriptRoot\Saved\Scene\world.json","$PSScriptRoot\..\station_sapper\free.json","$PSScriptRoot\..\station_sapper\dialogue\station.json" "$PSScriptRoot\Content\Data"
        & $Godot --headless --path "$PSScriptRoot\.." --script station_sapper_ue/Tools/staging.gd
        Assert-StationExit
        Get-ChildItem "$PSScriptRoot\..\station_sapper\audio\clips" -Filter *.ogg |ForEach-Object {
            ffmpeg -loglevel error -y -i $_.FullName -c:a pcm_s16le "$PSScriptRoot\Saved\Scene\$($_.BaseName).wav"
            Assert-StationExit
        }
        & $Godot --headless --path "$PSScriptRoot\.." --script station_sapper_ue/Tools/orion.gd
        Assert-StationExit
        & $Godot --headless --path "$PSScriptRoot\.." --script station_sapper_ue/Tools/bench.gd
        Assert-StationExit
        foreach($script in 'import_assets','mesh_settings','create_map','ground','instances','patina','animation','staging','orion','bench'){
            & $editor $project -run=pythonscript "-script=$PSScriptRoot\Tools\$script.py" -nullrhi -unattended -nop4 -NoSound -NoShaderCompile -corelimit=3
            Assert-StationExit
        }
        # Landscape edit layers require a full editor with rendering enabled.
        foreach($script in 'valley_map','valley_layout'){
            & $editor $project "-ExecutePythonScript=$PSScriptRoot\Tools\$script.py" -unattended -NoLiveCoding -nop4 -NoSound -corelimit=4
            Assert-StationExit
        }
    }
    'Package' {
        & "$Engine\Build\BatchFiles\RunUAT.bat" BuildCookRun "-project=$project" -nop4 -platform=Win64 -clientconfig=Development -build -cook -stage -pak -archive "-archivedirectory=$Archive" -unattended "-ubtargs=-NoHotReloadFromIDE -MaxParallelActions=2" "-additionalcookeroptions=-corelimit=4"
        Assert-StationExit
    }
}

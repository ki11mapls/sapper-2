$ErrorActionPreference = 'Stop'
if (Test-Path -LiteralPath (Join-Path $PSScriptRoot 'project.json')) { throw 'Stage 1 is already initialized. Read project.json; do not overwrite live style by rerunning setup.' }
$api = 'http://127.0.0.1:3000/api/v1'
function Save($name, $value) { $value | ConvertTo-Json -Depth 80 | Set-Content -LiteralPath (Join-Path $PSScriptRoot $name) -Encoding utf8 }
function Call($method, $path, $body) {
    $args = @{Method=$method; Uri="$api/$path"; TimeoutSec=30}
    if ($null -ne $body) { $args.ContentType='application/json'; $args.Body=[Text.Encoding]::UTF8.GetBytes(($body | ConvertTo-Json -Depth 80 -Compress)) }
    Invoke-RestMethod @args
}
Save 'health.json' (Call GET 'health' $null)
$projects = Call GET 'projects' $null
Save 'projects-before.json' $projects
Save 'providers.json' (Call GET 'settings/providers?for=creation' $null)
Save 'export-profiles.json' (Call GET 'export-profiles' $null)
$project = $projects.projects | Where-Object name -eq 'BUSHWHACKER' | Select-Object -First 1
if (-not $project) { $project = (Call POST 'projects' @{name='BUSHWHACKER'}).project }
$pidArt = $project.id
$current = Call GET "projects/$pidArt" $null
Save 'project-before-style.json' $current
Save 'assets-before.json' (Call GET "projects/$pidArt/assets" $null)
$payload = $current.style.payload
$payload.camera.projection = @{kind='top_down';cellSize=@(32,32);tiltDeg=0}
$payload.camera.directions = @('N','E','S','W')
$payload.camera.scroll = 'free'
$payload.scale.logicalResolution = @(640,360)
$payload.scale.characterHeightPx = 32
$payload.scale.familySizes.character = @(48,48)
$payload.palette = @{name='BUSHWHACKER swamp military';policy='guided';colors=@()}
$colors = @('#1A1A17','#2E3328','#4A5541','#7A6A53','#9C8F7A','#C3B99F','#8B3A36','#D46A4F')
for($i=0;$i -lt $colors.Count;$i++){ $payload.palette.colors += @{index=$i;hex=$colors[$i]} }
$payload.lighting.shadow = 'none'
$payload.lighting.notes = 'Dim overcast swamp daylight. Damp worn materials. No baked ground shadow. Strict overhead camera 90 degrees to ground; tiltDeg=0 means pure overhead.'
$payload.outline = @{widthPx=1;policy='selective'}
$payload.detailDensity = 'high'
$payload.transparency = 'binary'
$payload.briefLanguage = 'en'
Save 'style-update.json' (Call PUT "projects/$pidArt/style" @{payload=$payload;expectedActiveStyleRevisionId=$current.project.activeStyleRevisionId})
Save 'project.json' (Call GET "projects/$pidArt" $null)
$testInput = @{operation='generate_asset';providerProfileId='simulated';language='en';brief='PIPELINE SMOKE TEST ONLY. Single military swamp sapper, strict overhead 90 degree top-down view, facing screen south, transparent background. No isometric or three-quarter view. This simulated placeholder is not approved production artwork.';params=@{family='character';kind='base';logicalSize=@(48,48);transparent=$true;variants=1}}
Save 'simulated-input.json' $testInput
Save 'simulated-preview.json' (Call POST "projects/$pidArt/generation-plans" $testInput)
Write-Output "Project: $pidArt"
Get-Content (Join-Path $PSScriptRoot 'simulated-preview.json')

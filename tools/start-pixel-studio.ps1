param([int]$Port = 3000)
$ErrorActionPreference = 'Stop'
$gameRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$studio = Join-Path $gameRoot 'build\tools\pixel-studio'
$python = Join-Path $studio 'python\.venv\Scripts\python.exe'
if (-not (Test-Path -LiteralPath $python -PathType Leaf)) { throw 'Pixel Studio ещё не установлен в build/tools/pixel-studio.' }
$url = "http://127.0.0.1:$Port"
try {
    $health = Invoke-RestMethod -Uri "$url/api/v1/health" -TimeoutSec 2
    if ($health.ok -and $health.python.ok -and $health.worker.online) { Write-Output "Pixel Studio уже работает: $url"; return }
} catch { }
$node = (Get-Command node.exe -ErrorAction Stop).Source
$runtime = Join-Path $gameRoot 'build\tools\pixel-studio-runtime'
New-Item -ItemType Directory -Path $runtime -Force | Out-Null
$savedPython = $env:PIXEL_STUDIO_PYTHON
$savedData = $env:PIXEL_STUDIO_DATA_DIR
$savedTelemetry = $env:NEXT_TELEMETRY_DISABLED
try {
    $env:PIXEL_STUDIO_PYTHON = $python
    $env:PIXEL_STUDIO_DATA_DIR = Join-Path $gameRoot 'build\tools\pixel-studio-data'
    $env:NEXT_TELEMETRY_DISABLED = '1'
    Push-Location -LiteralPath $studio
    try {
        & $node --import tsx scripts/migrate.ts
        if ($LASTEXITCODE -ne 0) { throw 'Не удалось подготовить базу Pixel Studio.' }
    } finally { Pop-Location }
    $worker = Start-Process -FilePath $node -ArgumentList @('--import','tsx','src/worker/main.ts') -WorkingDirectory $studio -WindowStyle Hidden -RedirectStandardOutput (Join-Path $runtime 'worker.log') -RedirectStandardError (Join-Path $runtime 'worker-error.log') -PassThru
    $web = Start-Process -FilePath $node -ArgumentList @('node_modules/next/dist/bin/next','dev','--hostname','127.0.0.1','--port',"$Port") -WorkingDirectory $studio -WindowStyle Hidden -RedirectStandardOutput (Join-Path $runtime 'web.log') -RedirectStandardError (Join-Path $runtime 'web-error.log') -PassThru
    @{worker=$worker.Id;web=$web.Id;url=$url} | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $runtime 'processes.json') -Encoding UTF8
    Write-Output "Pixel Studio запускается: $url"
} finally {
    $env:PIXEL_STUDIO_PYTHON = $savedPython
    $env:PIXEL_STUDIO_DATA_DIR = $savedData
    $env:NEXT_TELEMETRY_DISABLED = $savedTelemetry
}

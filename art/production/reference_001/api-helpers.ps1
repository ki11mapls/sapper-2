$api='http://127.0.0.1:3000/api/v1'
function Read($name){ Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot $name) | ConvertFrom-Json }
function Save($name,$value){ $value | ConvertTo-Json -Depth 80 | Set-Content -LiteralPath (Join-Path $PSScriptRoot $name) -Encoding utf8 }
function Call($method,$path,$body,$key){
    $args=@{Method=$method;Uri="$api/$path";TimeoutSec=30}
    if($null -ne $body){$args.ContentType='application/json';$args.Body=[Text.Encoding]::UTF8.GetBytes(($body|ConvertTo-Json -Depth 80 -Compress))}
    if($key){$args.Headers=@{'Idempotency-Key'=$key}}
    Invoke-RestMethod @args
}

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
Set-Location $PSScriptRoot
docker compose up -d --build
for ($i=0; $i -lt 60; $i++) {
    try {
        $null = Invoke-RestMethod http://127.0.0.1:18000/health
        $null = Invoke-RestMethod http://127.0.0.1:13000/api/datasources/proxy/uid/logs/ready
        break
    } catch { Start-Sleep 2 }
}
1..12 | ForEach-Object {
    Invoke-RestMethod 'http://127.0.0.1:18000/'
    Invoke-RestMethod 'http://127.0.0.1:18000/hello/DevOps'
    Start-Sleep 1
}
Start-Sleep 8
$metrics = (Invoke-RestMethod 'http://127.0.0.1:19090/api/v1/query?query=visits_requests_total').data.result
$logs = (Invoke-RestMethod 'http://127.0.0.1:13000/api/datasources/proxy/uid/logs/loki/api/v1/query_range?query=%7Bapp%3D%22visits%22%7D').data.result
$traces = (Invoke-RestMethod 'http://127.0.0.1:16686/api/traces?service=visits').data
if (!$metrics -or !$logs -or !$traces) { throw 'Missing telemetry' }
Write-Host 'Grafana http://127.0.0.1:13000/d/visits/visits'
Write-Host 'Jaeger http://127.0.0.1:16686'

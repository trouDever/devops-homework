# запускаем из папки проекта в powershell 7
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
Set-Location $PSScriptRoot
New-Item -ItemType Directory -Force .lab | Out-Null
$env:KUBECONFIG = "$PWD\.lab\config"
$helm = if (Test-Path ..\..\work\windows-amd64\helm.exe) {
    (Resolve-Path ..\..\work\windows-amd64\helm.exe).Path
} else { 'helm' }
docker build -t visits:1 .
if ((docker ps -a --format '{{.Names}}') -contains 'visits-k3s') {
    docker start visits-k3s
} else {
    docker run -d --name visits-k3s --privileged --memory=3500m -p 127.0.0.1:16443:6443 -p 127.0.0.1:18081:30081 rancher/k3s:v1.32.3-k3s1 server --disable traefik --disable metrics-server --disable servicelb --node-name visits
}
for ($i=0; $i -lt 60; $i++) {
    try {
        $config = docker exec visits-k3s cat /etc/rancher/k3s/k3s.yaml 2>$null
        if ($config -match 'server: https://127.0.0.1:6443') { break }
    } catch {}
    Start-Sleep 2
}
if (!($config -match 'server: https://127.0.0.1:6443')) { throw 'No local kubeconfig' }
$config.Replace('127.0.0.1:6443','127.0.0.1:16443') | Set-Content $env:KUBECONFIG
for ($i=0; $i -lt 60; $i++) {
    try {
        if ((kubectl get --raw=/readyz 2>$null) -eq 'ok') { break }
    } catch {}
    Start-Sleep 2
}
kubectl wait --for=condition=Ready node/visits --timeout=180s
docker save visits:1 -o .lab/app.tar
docker cp .lab/app.tar visits-k3s:/tmp/app.tar
docker exec visits-k3s ctr images import /tmp/app.tar
[string[]]$chart = if (Test-Path ../../work/cloudnative-pg-0.23.2.tgz) {
    @('../../work/cloudnative-pg-0.23.2.tgz')
} else { @('cloudnative-pg','--repo','https://cloudnative-pg.github.io/charts','--version','0.23.2') }
& $helm upgrade --install cnpg @chart -n cnpg-system --create-namespace --wait --timeout 8m
& $helm upgrade --install visits ./chart -n visits --create-namespace
kubectl -n visits wait --for=condition=Ready cluster.postgresql.cnpg.io/visits-db --timeout=10m
kubectl -n visits rollout status deployment/visits --timeout=5m
kubectl -n visits get pods -L role
Invoke-RestMethod http://127.0.0.1:18081/
$job = 'check-' + (Get-Date -Format yyyyMMddHHmmss)
kubectl -n visits create job $job --from=cronjob/visits-backup
kubectl -n visits wait --for=condition=complete job/$job --timeout=5m
kubectl -n visits logs job/$job

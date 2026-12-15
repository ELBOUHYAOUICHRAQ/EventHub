
$ErrorActionPreference = "Stop"

$root = (Resolve-Path "$PSScriptRoot/..").Path

$services = [ordered]@{
    "event-service"   = 8081
    "booking-service" = 8082
    "payment-service" = 8083
    "query-service"   = 8084
    "api-gateway"     = 8080
}

foreach ($service in $services.GetEnumerator()) {

    $name = $service.Key
    $port = $service.Value

    $running = Get-NetTCPConnection `
        -LocalPort $port `
        -State Listen `
        -ErrorAction SilentlyContinue

    if ($running) {
        Write-Host "Port $port occupied - skipping $name" `
            -ForegroundColor Yellow
        continue
    }

    $command = @"
Set-Location '$root'
. .\scripts\load-env.ps1

`$env:PAYMENT_PROVIDER_URL = 'http://127.0.0.1:8090'
`$env:PAYMENT_PROVIDER_SCENARIO = 'SUCCESS'

Set-Location 'backend/$name'

`$Host.UI.RawUI.WindowTitle = '$name - $port'

.\mvnw.cmd spring-boot:run
"@

    Start-Process powershell.exe -ArgumentList @(
        "-NoExit",
        "-ExecutionPolicy", "Bypass",
        "-Command", $command
    )

    Write-Host "Starting $name on port $port" `
        -ForegroundColor Green

    Start-Sleep -Seconds 3
}

Write-Host ""
Write-Host "All service startup commands launched" `
    -ForegroundColor Green

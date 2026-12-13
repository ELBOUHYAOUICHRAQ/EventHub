
# EventHub - Automatic Services Startup
# Author: Ichraq Elbouhyaoui

$ErrorActionPreference = "Stop"

$root = (Resolve-Path "$PSScriptRoot/..").Path

$services = @(
    @{Name="api-gateway"; Port=8080},
    @{Name="event-service"; Port=8081},
    @{Name="booking-service"; Port=8082},
    @{Name="payment-service"; Port=8083},
    @{Name="query-service"; Port=8084}
)

foreach ($service in $services) {

    $name = $service.Name
    $port = $service.Port

    $running = Get-NetTCPConnection `
        -LocalPort $port `
        -State Listen `
        -ErrorAction SilentlyContinue

    if ($running) {
        Write-Host "$name : port $port already in use" `
            -ForegroundColor Yellow
        continue
    }

    $path = Join-Path $root "backend/$name"

    if (-not (Test-Path "$path/mvnw.cmd")) {
        Write-Host "$name : Maven Wrapper missing" `
            -ForegroundColor Red
        continue
    }

    $command = @"
`$Host.UI.RawUI.WindowTitle = '$name - Port $port'
Set-Location '$root'
. .\scripts\load-env.ps1
Set-Location '$path'
.\mvnw.cmd spring-boot:run
"@

    $encoded = [Convert]::ToBase64String(
        [Text.Encoding]::Unicode.GetBytes($command)
    )

    Start-Process powershell.exe -ArgumentList @(
        "-NoExit",
        "-ExecutionPolicy",
        "Bypass",
        "-EncodedCommand",
        $encoded
    )

    Write-Host "Starting $name on port $port" `
        -ForegroundColor Green

    Start-Sleep -Seconds 2
}

Write-Host ""
Write-Host "Startup commands launched." `
    -ForegroundColor Cyan

Write-Host "Wait for services to finish starting."

$root = Split-Path -Parent $PSScriptRoot

$services = @(
    "api-gateway",
    "event-service",
    "booking-service",
    "payment-service",
    "query-service"
)

foreach ($service in $services) {

    $command = @"
Set-Location '$root'
. .\scripts\load-env.ps1
`$env:QUERY_CONSUMER_ENABLED = 'true'
`$env:SPRING_PROFILES_INCLUDE = 'observability'
Set-Location 'backend\$service'
.\mvnw.cmd spring-boot:run
"@

    $encoded = [Convert]::ToBase64String(
        [Text.Encoding]::Unicode.GetBytes($command)
    )

    Start-Process powershell.exe -ArgumentList @(
        "-NoExit",
        "-EncodedCommand",
        $encoded
    )

    Write-Host "Starting $service" -ForegroundColor Cyan
}

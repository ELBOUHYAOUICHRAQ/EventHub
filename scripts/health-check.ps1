
$services = @(
    @{Name="API Gateway"; Port=8080},
    @{Name="Event Service"; Port=8081},
    @{Name="Booking Service"; Port=8082},
    @{Name="Payment Service"; Port=8083},
    @{Name="Query Service"; Port=8084}
)

Write-Host "===== EventHub Health Check =====" `
    -ForegroundColor Cyan

foreach ($service in $services) {

    $name = $service.Name
    $port = $service.Port

    $response = curl.exe -s --max-time 5 `
        "http://127.0.0.1:$port/actuator/health"

    if ($LASTEXITCODE -ne 0) {
        Write-Host "$name : OFFLINE" `
            -ForegroundColor Red
        continue
    }

    try {
        $health = $response | ConvertFrom-Json

        if ($health.status -eq "UP") {
            Write-Host "$name : UP" `
                -ForegroundColor Green
        }
        else {
            Write-Host "$name : $($health.status)" `
                -ForegroundColor Red
        }
    }
    catch {
        Write-Host "$name : INVALID RESPONSE" `
            -ForegroundColor Yellow
    }
}

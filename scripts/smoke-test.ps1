$services = [ordered]@{
    "api-gateway"     = 8080
    "event-service"   = 8081
    "booking-service" = 8082
    "payment-service" = 8083
    "query-service"   = 8084
}

$results = foreach ($service in $services.Keys) {

    $port = $services[$service]

    try {
        $health = Invoke-RestMethod `
            -Uri "http://localhost:$port/actuator/health" `
            -TimeoutSec 10 `
            -ErrorAction Stop

        [PSCustomObject]@{
            Service = $service
            Port = $port
            Status = $health.status
        }
    }
    catch {
        [PSCustomObject]@{
            Service = $service
            Port = $port
            Status = "DOWN"
        }
    }
}

$results | Format-Table -AutoSize

if ($results | Where-Object { $_.Status -ne "UP" }) {
    exit 1
}

exit 0
